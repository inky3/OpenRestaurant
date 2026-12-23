
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local PlayerProfileTemplate = require(script.Parent.PlayerProfileTemplate)

local PlayerProfileService = {}

local AUTOSAVE_SECONDS = 180
local ATTEMPTS = 3
local STUDIO_CASH = 500000

local Profiles = {}
local loading = {}
local saveDisabled = {}
local savesRunning = 0

local store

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

local function withRetries(callback)
    local success, result

    for attempt = 1, ATTEMPTS do
        success, result = pcall(callback)

        if success then
            break
        end

        if attempt < ATTEMPTS then
            task.wait(attempt)
        end
    end

    return success, result
end

-- shortcut: no session lock, so a very fast server hop can load the previous save.
-- Add one (e.g. ProfileStore) before items are traded or bought with Robux.
local function save(player, profile)
    if saveDisabled[player] then
        return
    end

    savesRunning += 1

    local success, result = withRetries(function()
        store:SetAsync("Player_" .. player.UserId, profile)
    end)

    savesRunning -= 1

    if not success then
        warn("[PlayerProfile] Save failed for", player.Name, result)
    end
end

function PlayerProfileService:GetProfile(player)
    return Profiles[player]
end

function PlayerProfileService:LoadProfile(player)
    if Profiles[player] or loading[player] then
        return
    end

    loading[player] = true

    local success, saved = withRetries(function()
        return store:GetAsync("Player_" .. player.UserId)
    end)

    loading[player] = nil

    if not player.Parent then
        return
    end

    if not success then
        -- Saving now would overwrite real progress with a new profile.
        warn("[PlayerProfile] Load failed, saving is off for", player.Name, saved)
        saveDisabled[player] = true
        player:SetAttribute("SaveDisabled", true)
    end

    local profile = success and saved or deepCopy(PlayerProfileTemplate)
    profile.Land = {
        Deeds = GameConfig.STARTING_LAND_DEEDS,
        OwnedPlotIds = {},
    }

    -- Enough to try every upgrade while testing. Never happens in the real game.
    if RunService:IsStudio() then
        profile.Economy.Cash = math.max(profile.Economy.Cash, STUDIO_CASH)
    end

    Profiles[player] = profile
    print("[PlayerProfile] Loaded:", player.Name)
end

function PlayerProfileService:ReleaseProfile(player)
    local profile = Profiles[player]
    Profiles[player] = nil

    if profile then
        save(player, profile)
        print("[PlayerProfile] Released:", player.Name)
    end

    saveDisabled[player] = nil
end

function PlayerProfileService:Init()
    local success, result = pcall(function()
        return DataStoreService:GetDataStore("PlayerData_v1")
    end)

    -- An unpublished place has no DataStore. Loading then fails and saving stays off.
    if success then
        store = result
    end

    Players.PlayerAdded:Connect(function(player)
        self:LoadProfile(player)
    end)

    Players.PlayerRemoving:Connect(function(player)
        self:ReleaseProfile(player)
    end)

    for _, player in ipairs(Players:GetPlayers()) do
        task.spawn(function()
            self:LoadProfile(player)
        end)
    end

    -- For the wallet on the player's screen
    task.spawn(function()
        while true do
            task.wait(1)

            for player, profile in pairs(Profiles) do
                player:SetAttribute("Cash", profile.Economy.Cash)
            end
        end
    end)

    task.spawn(function()
        while true do
            task.wait(AUTOSAVE_SECONDS)

            for _, player in ipairs(Players:GetPlayers()) do
                if Profiles[player] then
                    save(player, Profiles[player])
                end
            end
        end
    end)

    game:BindToClose(function()
        for _, player in ipairs(Players:GetPlayers()) do
            task.spawn(function()
                self:ReleaseProfile(player)
            end)
        end

        while savesRunning > 0 do
            task.wait()
        end
    end)

    print("[PlayerProfile] Service initialized")
end

return PlayerProfileService
