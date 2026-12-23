
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local PlayerProfileTemplate = require(script.Parent.PlayerProfileTemplate)

local PlayerProfileService = {}

local AUTOSAVE_SECONDS = 180
local ATTEMPTS = 3
local LOCK_SECONDS = AUTOSAVE_SECONDS * 2 + 60 -- a lock this old is from a server that crashed
local LOCK_WAIT_SECONDS = 30
local LOCK_CHECK_SECONDS = 3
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

local function disableSaving(player)
    saveDisabled[player] = true
    player:SetAttribute("SaveDisabled", true)
end

-- Each visit locks the save with its own id (profile.Session), so a server that the
-- player has already left can never overwrite newer progress. isLast opens the lock.
local function save(player, profile, isLast)
    if saveDisabled[player] then
        return
    end

    savesRunning += 1

    local sessionId = profile.Session.Id
    local isOurs

    local success, result = withRetries(function()
        store:UpdateAsync("Player_" .. player.UserId, function(old)
            isOurs = old ~= nil and old.Session ~= nil and old.Session.Id == sessionId

            if not isOurs then
                return nil
            end

            local data = deepCopy(profile)
            data.Session = not isLast and { Id = sessionId, At = os.time() } or nil

            return data
        end)
    end)

    savesRunning -= 1

    if not success then
        warn("[PlayerProfile] Save failed for", player.Name, result)
    elseif not isOurs then
        print("[PlayerProfile] Another server has the save of", player.Name)
        disableSaving(player)
    end
end

-- Returns success, and the save (or what went wrong). Waits a little if the player's
-- last server is still saving, then takes over.
local function load(player)
    local waitUntil = os.clock() + LOCK_WAIT_SECONDS
    local success, result, isLocked

    repeat
        success, result = withRetries(function()
            return store:UpdateAsync("Player_" .. player.UserId, function(old)
                local session = old and old.Session
                isLocked = session ~= nil and os.time() - session.At < LOCK_SECONDS
                    and os.clock() < waitUntil

                if isLocked then
                    return nil
                end

                local data = old or deepCopy(PlayerProfileTemplate)
                data.Session = { Id = HttpService:GenerateGUID(false), At = os.time() }

                return data
            end)
        end)

        if success and isLocked then
            task.wait(LOCK_CHECK_SECONDS)
        end
    until not success or not isLocked or not player.Parent

    return success, result
end

function PlayerProfileService:GetProfile(player)
    return Profiles[player]
end

function PlayerProfileService:LoadProfile(player)
    if Profiles[player] or loading[player] then
        return
    end

    loading[player] = true

    local success, saved = load(player)

    loading[player] = nil

    if not player.Parent then
        if success and saved then
            save(player, saved, true)
        end

        return
    end

    if not success then
        -- Saving now would overwrite real progress with a new profile.
        warn("[PlayerProfile] Load failed, saving is off for", player.Name, saved)
        disableSaving(player)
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
    -- New players choose what to open first.
    player:SetAttribute("NeedsKind", #profile.Restaurants == 0 and not profile.NextKind or nil)
    print("[PlayerProfile] Loaded:", player.Name)
end

function PlayerProfileService:ReleaseProfile(player)
    local profile = Profiles[player]
    Profiles[player] = nil

    if profile then
        save(player, profile, true)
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
