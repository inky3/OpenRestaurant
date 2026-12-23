
-- Every sound effect in one place. rbxasset files come with Roblox, the others are
-- free ones from the Creator Store.
local Debris = game:GetService("Debris")

local SOUNDS = {
    OpenFridge = { Id = "rbxassetid://9118124760" }, -- Refrigerator Door Open 2
    Pay = { Id = "rbxassetid://7112275565" }, -- Cash Register (Kaching)
    Tip = { Id = "rbxassetid://9125509503", Speed = 1.6 }, -- coin
    Ready = { Id = "rbxassetid://9114132512", Speed = 1.3 }, -- Door Chime 10
    PickUp = { Id = "rbxasset://sounds/volume_slider.ogg", Speed = 1.3 },
    Plate = { Id = "rbxasset://sounds/volume_slider.ogg", Speed = 0.8 },
    Chop = { Id = "rbxasset://sounds/action_jump_land.mp3", Speed = 1.7 },
    Stir = { Id = "rbxasset://sounds/action_jump.mp3", Speed = 1.3 },
    Hit = { Id = "rbxasset://sounds/volume_slider.ogg", Speed = 1.9 },
    Miss = { Id = "rbxasset://sounds/volume_slider.ogg", Speed = 0.5 },
    IntoPan = { Id = "rbxasset://sounds/impact_water.mp3", Speed = 1.4 },
}

local Sounds = {}

function Sounds.Play(part, name)
    local sound = Instance.new("Sound")
    sound.Name = name
    sound.SoundId = SOUNDS[name].Id
    sound.PlaybackSpeed = SOUNDS[name].Speed or 1
    sound.RollOffMaxDistance = 60
    sound.Parent = part
    sound:Play()
    Debris:AddItem(sound, 6)
end

return Sounds
