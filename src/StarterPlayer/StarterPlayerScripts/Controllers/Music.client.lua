
-- Quiet background music, one track after the other. All are free APM tracks.
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")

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

local button = Instance.new("TextButton")
button.Size = UDim2.fromOffset(88, 32)
button.Position = UDim2.fromOffset(12, 8)
button.BackgroundColor3 = Color3.fromRGB(28, 27, 25)
button.TextColor3 = Color3.fromRGB(242, 235, 221)
button.TextSize = 13
button.Font = Enum.Font.GothamBold
button.Text = "MUSIC ON"
button.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = button

button.Activated:Connect(function()
    isOn = not isOn
    button.Text = isOn and "MUSIC ON" or "MUSIC OFF"

    if sound then
        sound.Volume = isOn and VOLUME or 0
    end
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
