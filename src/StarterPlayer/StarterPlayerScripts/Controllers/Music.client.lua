
-- Quiet background music, one track after the other, and the buttons for music and sounds.
-- All are free APM tracks.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local FitScreen = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FitScreen"))

local ON_COLOR, OFF_COLOR = Color3.fromRGB(255, 255, 255), Color3.fromRGB(120, 116, 136)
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

-- A round button that is grey while something is off. onChanged gets if it is on.
local function addButton(name, icon, x, onChanged)
    local isPressed = true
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

    button.Activated:Connect(function()
        isPressed = not isPressed
        button.BackgroundColor3 = isPressed and ON_COLOR or OFF_COLOR
        button.TextTransparency = isPressed and 0 or 0.6
        onChanged(isPressed)
    end)

    FitScreen(button)
end

addButton("Music", "🎵", 12, function(isPressed)
    isOn = isPressed

    if sound then
        sound.Volume = isOn and VOLUME or 0
    end
end)

-- Cooking, guests and everything else, see Sounds on the server
addButton("Sounds", "🔊", 60, function(isPressed)
    SoundService:WaitForChild("Effects").Volume = isPressed and 1 or 0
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
