
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LayoutRules = require(ReplicatedStorage.Shared.LayoutRules)

local RestaurantProfileTemplate = require(
    script.Parent:WaitForChild("RestaurantProfileTemplate")
)

local NameFilter = require(script.Parent:WaitForChild("NameFilter"))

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

-- Puts the item on the first free spot that can be reached.
local function addFurniture(layout, id)
    local uid = 1

    for _, entry in ipairs(layout) do
        uid = math.max(uid, entry.Uid + 1)
    end

    for z = 1, LayoutRules.ROWS do
        for x = 1, LayoutRules.COLUMNS do
            local entry = { Uid = uid, Id = id, X = x, Z = z, R = 0 }

            if LayoutRules.CanPlace(layout, id, x, z, 0) and LayoutRules.FindPath(layout, entry) then
                table.insert(layout, entry)
                return
            end
        end
    end
end

-- Reopens the player's saved restaurant, or creates their first one.
function RestaurantProfileService:CreateRestaurant(player, plot, playerProfile)
    local profile = playerProfile.Restaurants[1]

    if not profile then
        profile = deepCopy(RestaurantProfileTemplate)
        profile.Identity.RestaurantId = HttpService:GenerateGUID(false)
        profile.Identity.Name = player.Name .. "'s Restaurant"
        profile.Identity.OwnerUserId = player.UserId
        profile.Identity.CreatedAt = os.time()
        playerProfile.Restaurants[1] = profile
    end

    -- Version 1 had fixed furniture that was not saved.
    if profile.DataVersion < 2 then
        profile.Building = deepCopy(RestaurantProfileTemplate.Building)
        profile.DataVersion = 3
    end

    -- Version 2 had no bills, so existing restaurants get the furniture for free.
    if profile.DataVersion < 3 then
        addFurniture(profile.Building.Furniture, "Cashier")
        addFurniture(profile.Building.Furniture, "BillCounter")
        profile.DataVersion = 3
    end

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
