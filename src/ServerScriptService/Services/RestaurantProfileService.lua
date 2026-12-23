
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RestaurantKinds = require(ReplicatedStorage.Shared.RestaurantKinds)

local RestaurantProfileTemplate = require(
    script.Parent:WaitForChild("RestaurantProfileTemplate")
)

local NameFilter = require(script.Parent:WaitForChild("NameFilter"))
local StandardMenu = require(script.Parent:WaitForChild("StandardMenu"))

local MAX_TRANSACTIONS = 50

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

-- Reopens the player's saved restaurant, or creates their first one.
local function replaceCounter(building, id)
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
end

function RestaurantProfileService:CreateRestaurant(player, plot, playerProfile)
    local profile = playerProfile.Restaurants[1]

    if not profile then
        local kind = playerProfile.NextKind or RestaurantKinds.DEFAULT

        profile = deepCopy(RestaurantProfileTemplate)
        profile.Kind = kind
        profile.Building = RestaurantKinds.Get(kind).Build()
        profile.Identity.RestaurantId = HttpService:GenerateGUID(false)
        profile.Identity.Name = player.Name .. "'s Restaurant"
        profile.Identity.OwnerUserId = player.UserId
        profile.Identity.CreatedAt = os.time()
        playerProfile.Restaurants[1] = profile
    end

    -- Older versions had another grid, so those restaurants start again as a stand.
    profile.Kind = profile.Kind or RestaurantKinds.DEFAULT

    if profile.DataVersion < 4 then
        profile.Building = RestaurantKinds.Get(profile.Kind).Build()
        profile.DataVersion = 4
    end

    -- Version 5 has special kitchen stations. Spare counters become those of this kind.
    if profile.DataVersion < 5 then
        for _, id in ipairs(RestaurantKinds.Get(profile.Kind).Specials) do
            replaceCounter(profile.Building, id)
        end

        profile.DataVersion = 5
    end

    profile.Building.Storeys = profile.Building.Storeys or 1
    profile.Building.Roofs = profile.Building.Roofs
        or profile.Building.Level == 1 and RestaurantKinds.Get(profile.Kind).Build().Roofs or {}
    StandardMenu.Start(profile)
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

-- A new beginning on the same plot. The name, the money and the history stay.
function RestaurantProfileService:StartOver(profile, kind)
    profile.Kind = kind
    profile.Building = RestaurantKinds.Get(kind).Build()
    profile.Menu.Items = {}
    profile.Lesson = nil
    profile.Employees = {}
    profile.Ratings = deepCopy(RestaurantProfileTemplate.Ratings)
    StandardMenu.Start(profile)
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
