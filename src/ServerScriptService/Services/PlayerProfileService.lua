
local Players = game:GetService("Players")

local PlayerProfileTemplate = require(script.Parent.PlayerProfileTemplate)

local PlayerProfileService = {}

local Profiles = {}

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

function PlayerProfileService:GetProfile(player)
    return Profiles[player]
end

function PlayerProfileService:LoadProfile(player)
    if Profiles[player] then
        return Profiles[player]
    end

    local profile = deepCopy(PlayerProfileTemplate)
    Profiles[player] = profile

    print("[PlayerProfile] Loaded:", player.Name)
    print("Cash:", profile.Economy.Cash)
    print("Land Deeds:", profile.Land.Deeds)

    return profile
end

function PlayerProfileService:ReleaseProfile(player)
    if Profiles[player] then
        Profiles[player] = nil
        print("[PlayerProfile] Released:", player.Name)
    end
end

function PlayerProfileService:Init()
    Players.PlayerAdded:Connect(function(player)
        self:LoadProfile(player)
    end)

    Players.PlayerRemoving:Connect(function(player)
        self:ReleaseProfile(player)
    end)

    for _, player in Players:GetPlayers() do
        self:LoadProfile(player)
    end

    print("[PlayerProfile] Service initialized")
end

return PlayerProfileService
