
-- Quiet background music, one track after the other, and the round buttons at the top left:
-- music, sounds and inviting friends.
-- All are free APM tracks.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FitScreen = require(Shared:WaitForChild("FitScreen"))
local InviteFriends = require(Shared:WaitForChild("InviteFriends"))
local Look = require(Shared:WaitForChild("Look"))

local ON_COLOR, OFF_COLOR = Look.CREAM, Look.GRAY
local VOLUME = 0.12
local LOAD_SECONDS = 15

local TRACKS = {
    "rbxassetid://1837070127", -- Prima Bossa Nova
    "rbxassetid://1842241530", -- Lazy Sunday
    "rbxassetid://1837768517", -- Bossa Me (a)
}

local isOn = true
local sound

local gui = Instance.new("ScreenGui")
gui.Name = "MusicUI"
gui.ResetOnSpawn = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local function addButton(name, icon, x, onPressed)
    local button = Instance.new("TextButton")
    button.Name = name
    button.Size = UDim2.fromOffset(40, 40)
    button.Position = UDim2.fromOffset(x, 8)
    button.BackgroundColor3 = ON_COLOR
    button.TextSize = 20
    button.Text = icon
    button.Font = Enum.Font.GothamBold
    button.Parent = gui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0.5, 0)
    corner.Parent = button

    Look.Stroke(button, Look.WOOD, 3)

    button.Activated:Connect(function()
        onPressed(button)
    end)

    FitScreen(button)
end

-- Grey while something is off. onChanged gets if it is on.
local function addSwitch(name, icon, x, onChanged)
    local isOnNow = true

    addButton(name, icon, x, function(button)
        isOnNow = not isOnNow
        button.BackgroundColor3 = isOnNow and ON_COLOR or OFF_COLOR
        button.TextTransparency = isOnNow and 0 or 0.6
        onChanged(isOnNow)
    end)
end

addSwitch("Music", "🎵", 12, function(isPressed)
    isOn = isPressed

    if sound then
        sound.Volume = isOn and VOLUME or 0
    end
end)

-- Cooking, guests and everything else, see Sounds on the server
addSwitch("Sounds", "🔊", 60, function(isPressed)
    SoundService:WaitForChild("Effects").Volume = isPressed and 1 or 0
end)

addButton("Invite", "👥", 108, function()
    InviteFriends()
end)

while true do
    for _, id in ipairs(TRACKS) do
        sound = Instance.new("Sound")
        sound.Name = "Music"
        sound.SoundId = id
        sound.Volume = isOn and VOLUME or 0
        sound.Parent = SoundService

        local deadline = os.clock() + LOAD_SECONDS

        while not sound.IsLoaded and os.clock() < deadline do
            task.wait(0.5)
        end

        -- A track that does not load is skipped.
        if sound.IsLoaded then
            sound:Play()
            sound.Ended:Wait()
        end

        sound:Destroy()
    end
end
