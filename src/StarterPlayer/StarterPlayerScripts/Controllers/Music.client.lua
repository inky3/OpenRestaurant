
-- Quiet background music, one track after the other. All are free APM tracks.
local SoundService = game:GetService("SoundService")

local VOLUME = 0.12
local LOAD_SECONDS = 15

local TRACKS = {
    "rbxassetid://1837070127", -- Prima Bossa Nova
    "rbxassetid://1842241530", -- Lazy Sunday
    "rbxassetid://1837768517", -- Bossa Me (a)
}

while true do
    for _, id in ipairs(TRACKS) do
        local sound = Instance.new("Sound")
        sound.Name = "Music"
        sound.SoundId = id
        sound.Volume = VOLUME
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
