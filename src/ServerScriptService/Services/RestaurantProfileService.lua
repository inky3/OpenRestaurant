
local HttpService = game:GetService("HttpService")

local RestaurantProfileTemplate = require(
    script.Parent:WaitForChild("RestaurantProfileTemplate")
)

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

function RestaurantProfileService:CreateRestaurant(player, plot)
    local restaurantId = HttpService:GenerateGUID(false)
    local profile = deepCopy(RestaurantProfileTemplate)

    profile.Identity.RestaurantId = restaurantId
    profile.Identity.Name = player.Name .. "'s Restaurant"
    profile.Identity.OwnerUserId = player.UserId
    profile.Identity.PlotId = plot:GetAttribute("PlotId") or 0
    profile.Identity.CreatedAt = os.time()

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

    if type(newName) ~= "string" then
        return false, "Invalid restaurant name"
    end

    newName = newName:match("^%s*(.-)%s*$")

    if #newName < 3 or #newName > 30 then
        return false, "Name must be 3–30 characters"
    end

    profile.Identity.Name = newName

    print("[RestaurantProfile] Renamed:", newName)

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
