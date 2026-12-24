
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildBill = require(ReplicatedStorage.Shared.BuildBill)
local BuildCatalog = require(ReplicatedStorage.Shared.BuildCatalog)
local FurnitureCatalog = require(ReplicatedStorage.Shared.FurnitureCatalog)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local LayoutRules = require(ReplicatedStorage.Shared.LayoutRules)
local Money = require(ReplicatedStorage.Shared.Money)
local RestaurantKinds = require(ReplicatedStorage.Shared.RestaurantKinds)

local RestaurantProfileTemplate = require(
    script.Parent:WaitForChild("RestaurantProfileTemplate")
)

local CookingRules = require(script.Parent:WaitForChild("CookingRules"))
local EmployeeRules = require(script.Parent:WaitForChild("EmployeeRules"))
local NameFilter = require(script.Parent:WaitForChild("NameFilter"))
local StandardMenu = require(script.Parent:WaitForChild("StandardMenu"))
local Stock = require(script.Parent:WaitForChild("Stock"))

local MAX_TRANSACTIONS = 50
local PLOT_SHIFT = 4 -- cells, see moveToSmallPlot

local RestaurantProfileService = {}

local ProfilesById = {}
local RestaurantIdsByOwner = {}

local function deepCopy(original)
    local copy = {}

    for key, value in pairs(original) do
        if type(value) == "table" then
            copy[key] = deepCopy(value)
        else
            copy[key] = value
        end
    end

    return copy
end

-- Gives an older restaurant a special station: a spare counter becomes one, or it goes to
-- a free place.
local function addSpecial(building, id)
    for _, entry in ipairs(building.Furniture) do
        if entry.Id == id then
            return
        end
    end

    for _, entry in ipairs(building.Furniture) do
        if entry.Id == "Counter" then
            entry.Id = id

            -- A counter towards the guests has the cook behind it.
            if entry.R == 0 and entry.Z < 9 then
                entry.R = 2
            end

            return
        end
    end

    local uid = 1

    for _, entry in ipairs(building.Furniture) do
        uid = math.max(uid, entry.Uid + 1)
    end

    -- The kitchen is at the back.
    for z = LayoutRules.ROWS, 1, -1 do
        for x = 1, LayoutRules.COLUMNS do
            if LayoutRules.CanPlace(building, id, x, z, 0) then
                local entry = { Uid = uid, Id = id, X = x, Z = z, R = 0 }
                table.insert(building.Furniture, entry)

                if LayoutRules.FindPath(building, entry) and not LayoutRules.GetProblem(building) then
                    return
                end

                table.remove(building.Furniture)
            end
        end
    end
end

-- Before version 7 plots had 28 x 28 cells, with the entrance 4 cells further. What does
-- not fit on the plot any more is taken away. Returns its full price.
local function moveToSmallPlot(building)
    local minX, maxX, maxZ = LayoutRules.GetLot(building.Level)
    local furniture = {}
    local refund = 0

    for _, entry in ipairs(building.Furniture) do
        local width, depth = LayoutRules.GetFootprint(entry.Id, entry.R)
        local _, inStorey = LayoutRules.SplitZ(entry.Z)

        entry.X -= PLOT_SHIFT

        if entry.X >= minX and entry.X + width - 1 <= maxX and inStorey + depth - 1 <= maxZ then
            table.insert(furniture, entry)
        else
            refund += FurnitureCatalog.Get(entry.Id).Price
        end
    end

    building.Furniture = furniture

    for _, group in ipairs({ "Floors", "Roofs", "Walls" }) do
        local pieces = {}

        for place, piece in pairs(building[group] or {}) do
            local x, z, side = place:match("^(%d+),(%d+),?(%a?)$")
            x, z = tonumber(x) - PLOT_SHIFT, tonumber(z)

            local fits

            if group == "Walls" then
                fits = LayoutRules.CanBuildWall(building, x, z, side, nil, {})
            else
                fits = LayoutRules.CanBuildFloor(building, x, z)
            end

            if fits then
                pieces[x .. "," .. z .. (group == "Walls" and "," .. side or "")] = piece
            else
                refund += BuildCatalog.Get(group, group == "Walls" and piece.Kind or piece).Price
            end
        end

        building[group] = building[group] and pieces
    end

    return refund
end

-- Saves have a Slot, their number in the choice of profiles. Older ones get the next one.
local function findSave(playerProfile, slot)
    for index, profile in ipairs(playerProfile.Restaurants) do
        profile.Slot = profile.Slot or index
    end

    for index, profile in ipairs(playerProfile.Restaurants) do
        if profile.Slot == slot then
            return profile, index
        end
    end
end

-- Players from before there were profiles can have more restaurants than others.
function RestaurantProfileService:IsSlot(playerProfile, slot)
    return type(slot) == "number" and slot == math.floor(slot) and slot >= 1
        and slot <= math.max(GameConfig.PROFILES, #playerProfile.Restaurants)
end

function RestaurantProfileService:HasSave(playerProfile, slot)
    return findSave(playerProfile, slot) ~= nil
end

-- For the choice of profiles: { Kind, Name, Stars, Served, Cash } for every slot, or false
function RestaurantProfileService:DescribeSaves(playerProfile)
    local saves = {}

    for slot = 1, math.max(GameConfig.PROFILES, #playerProfile.Restaurants) do
        local profile = findSave(playerProfile, slot)

        saves[slot] = profile and {
            Kind = profile.Kind or RestaurantKinds.DEFAULT,
            Name = profile.Identity.Name,
            Stars = profile.Ratings.Stars or 0,
            Served = profile.Business.TotalOrders,
            Staff = #profile.Employees,
            Cash = profile.Economy and profile.Economy.Cash or 0,
        } or false
    end

    return saves
end

-- Everything in it is gone, the money too.
function RestaurantProfileService:DeleteSave(playerProfile, slot)
    local _, index = findSave(playerProfile, slot)

    if index then
        table.remove(playerProfile.Restaurants, index)
        playerProfile.Economy = { Cash = 0 }
    end
end

-- Reopens the player's save in this slot, or starts a new one of this kind.
function RestaurantProfileService:CreateRestaurant(player, plot, playerProfile, slot, kind)
    local profile = findSave(playerProfile, slot)

    if not profile then
        profile = deepCopy(RestaurantProfileTemplate)
        profile.Slot = slot
        profile.Kind = kind
        profile.Economy = {
            Cash = kind == RestaurantKinds.Custom.Id and GameConfig.CUSTOM_CASH or GameConfig.TEMPLATE_CASH,
        }
        profile.Building = RestaurantKinds.Get(kind).Build()
        profile.Identity.RestaurantId = HttpService:GenerateGUID(false)
        profile.Identity.Name = player.Name .. "'s " .. RestaurantKinds.Get(kind).Place
        profile.Identity.OwnerUserId = player.UserId
        profile.Identity.CreatedAt = os.time()
        table.insert(playerProfile.Restaurants, profile)
    end

    -- Every profile has its own wallet. What was earned without one comes along, and that is
    -- also the wallet from before there were profiles.
    profile.Economy = profile.Economy or { Cash = 0 }
    profile.Economy.Slot = slot

    if not playerProfile.Economy.Slot then
        profile.Economy.Cash += playerProfile.Economy.Cash
    end

    playerProfile.Economy = profile.Economy

    -- Older versions had another grid, so those restaurants start again as a stand.
    profile.Kind = profile.Kind or RestaurantKinds.DEFAULT

    if profile.DataVersion < 4 then
        profile.Building = RestaurantKinds.Get(profile.Kind).Build()
        profile.DataVersion = 7 -- the smaller plot
    end

    -- They left in the middle of building, without paying.
    profile.Building = profile.BuildingBefore or profile.Building
    profile.BuildingBefore = nil
    profile.Building.Storage = profile.Building.Storage or {}
    profile.Building.Storeys = profile.Building.Storeys or 1

    if profile.DataVersion < 7 then
        playerProfile.Economy.Cash += moveToSmallPlot(profile.Building)
    end

    -- Since version 6 every restaurant has the special stations of its kind.
    if profile.DataVersion < 6 then
        for _, id in ipairs(RestaurantKinds.Get(profile.Kind).Specials) do
            addSpecial(profile.Building, id)
        end
    end

    profile.Building.Roofs = profile.Building.Roofs
        or profile.Building.Level == 1 and RestaurantKinds.Get(profile.Kind).Build().Roofs or {}
    profile.Inventory = profile.Inventory or {}
    profile.Inventory.Ingredients = profile.Inventory.Ingredients or {}

    -- Since version 9 dishes are cheaper and staff costs more.
    if profile.DataVersion < 9 then
        for _, recipe in ipairs(profile.Menu.Items) do
            recipe.Price = CookingRules.GetNewPrice(recipe)
        end

        for _, employee in ipairs(profile.Employees) do
            EmployeeRules.Upgrade(employee)
            employee.Wage = math.max(employee.Wage, EmployeeRules.GetAskedWage(employee))
        end
    end

    StandardMenu.Start(profile)

    -- Before version 8 ingredients were free.
    if profile.DataVersion < 8 then
        for _, recipe in ipairs(profile.Menu.Items) do
            Stock.AddFirst(profile, recipe)
        end
    end

    profile.Case = profile.Case or {}
    profile.DishStars = profile.DishStars or {}
    CookingRules.UpdateCap(profile)
    profile.DataVersion = 9
    profile.Ratings.Stars = profile.Ratings.Stars or 0

    local restaurantId = profile.Identity.RestaurantId
    profile.Identity.PlotId = plot:GetAttribute("PlotId") or 0
    profile.Business.IsOpen = false

    ProfilesById[restaurantId] = profile

    RestaurantIdsByOwner[player.UserId] =
        RestaurantIdsByOwner[player.UserId] or {}

    table.insert(
        RestaurantIdsByOwner[player.UserId],
        restaurantId
    )

    print("[RestaurantProfile] Created:", profile.Identity.Name)
    print("[RestaurantProfile] ID:", restaurantId)

    return profile
end

-- While the player builds, BuildingBefore is the building that was paid for.
function RestaurantProfileService:StartEdit(profile)
    profile.BuildingBefore = profile.BuildingBefore or deepCopy(profile.Building)
end

function RestaurantProfileService:CancelEdit(profile)
    profile.Building = profile.BuildingBefore or profile.Building
    profile.BuildingBefore = nil
end

-- Pays for all changes. Returns the bill, or nil and what is wrong.
function RestaurantProfileService:SaveEdit(profile)
    local bill = BuildBill.Compare(profile.BuildingBefore, profile.Building)

    if bill.Total > profile.Economy.Cash then
        return nil, "You need " .. Money(bill.Total - profile.Economy.Cash) .. " more in your wallet"
    end

    profile.Economy.Cash -= bill.Total
    profile.BuildingBefore = nil

    return bill
end

-- One-way transfer: restaurant to owner. The caller checks the amount.
function RestaurantProfileService:Collect(profile, playerProfile, amount)
    profile.Business.Balance -= amount
    playerProfile.Economy.Cash += amount

    profile.Transactions = profile.Transactions or {}
    table.insert(profile.Transactions, {
        Type = "Collection",
        Amount = amount,
        Timestamp = os.time(),
        PlayerUserId = profile.Identity.OwnerUserId,
    })

    if #profile.Transactions > MAX_TRANSACTIONS then
        table.remove(profile.Transactions, 1)
    end
end

function RestaurantProfileService:GetRestaurant(restaurantId)
    return ProfilesById[restaurantId]
end

function RestaurantProfileService:UpdateRestaurantName(
    player,
    restaurantId,
    newName
)
    local profile = ProfilesById[restaurantId]

    if not profile then
        return false, "Restaurant not found"
    end

    if profile.Identity.OwnerUserId ~= player.UserId then
        return false, "You do not own this restaurant"
    end

    local name, problem = NameFilter(player, newName, 3, 40)

    if not name then
        return false, problem
    end

    profile.Identity.Name = name

    print("[RestaurantProfile] Renamed:", name)

    return true, profile
end

function RestaurantProfileService:GetOwnedRestaurants(player)
    local restaurants = {}
    local ids = RestaurantIdsByOwner[player.UserId] or {}

    for _, restaurantId in ipairs(ids) do
        local profile = ProfilesById[restaurantId]

        if profile then
            table.insert(restaurants, profile)
        end
    end

    return restaurants
end

function RestaurantProfileService:RemoveRestaurant(restaurantId)
    local profile = ProfilesById[restaurantId]

    if not profile then
        return
    end

    local ownerId = profile.Identity.OwnerUserId
    local ids = RestaurantIdsByOwner[ownerId] or {}

    for index, id in ipairs(ids) do
        if id == restaurantId then
            table.remove(ids, index)
            break
        end
    end

    ProfilesById[restaurantId] = nil
end

return RestaurantProfileService
