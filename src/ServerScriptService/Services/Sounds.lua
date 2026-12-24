
-- Every sound effect in one place. rbxasset files come with Roblox, the others are
-- free ones from the Creator Store. With several Ids, a random one is played.
local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")

-- Players can turn all of them off for themselves, see Hud.client.lua.
local group = Instance.new("SoundGroup")
group.Name = "Effects"
group.Parent = SoundService

local SOUNDS = {
    OpenFridge = { Id = "rbxassetid://9118124760" }, -- Refrigerator Door Open 2
    Pay = { Id = "rbxassetid://7112275565" }, -- Cash Register (Kaching)
    Tip = { Id = "rbxassetid://9125509503", Speed = 1.6 }, -- coin
    Ready = { Id = "rbxassetid://9114132512", Speed = 1.3 }, -- Door Chime 10
    PickUp = { Id = "rbxasset://sounds/volume_slider.ogg", Speed = 1.3 },
    -- Plates Moving Dishes 4, 11, 7 and 16
    Plate = { Ids = { "rbxassetid://9117656325", "rbxassetid://9117657069", "rbxassetid://9117656598" } },
    Clean = { Id = "rbxassetid://9117657689" },
    -- Fork On Plate 5, 6, 26, 27, 36, 42
    Eat = { Volume = 0.3, Ids = {
        "rbxassetid://9114527458", "rbxassetid://9114527459", "rbxassetid://9114528509",
        "rbxassetid://9114528512", "rbxassetid://9114528973", "rbxassetid://9114529471",
    } },
    -- Chop Carrots 2, 6, 7, 15, 21
    Chop = { Ids = {
        "rbxassetid://9113800168", "rbxassetid://9113800310", "rbxassetid://9113800372",
        "rbxassetid://9113800686", "rbxassetid://9113801156",
    } },
    -- Spatula Scraping Grill 12 and 17
    Stir = { Ids = { "rbxassetid://9119451309", "rbxassetid://9119451481" } },
    Hit = { Id = "rbxasset://sounds/volume_slider.ogg", Speed = 1.9 },
    Miss = { Id = "rbxasset://sounds/volume_slider.ogg", Speed = 0.5 },
    IntoPan = { Id = "rbxassetid://9125720578" }, -- Pan Rattle Movement On Stove

    -- For Loop
    Fry = { Id = "rbxassetid://9114542867" }, -- Fry Or Sizzle 1
    -- Water Boil 2, without lighting the gas at the start and turning it off at the end
    Boil = { Id = "rbxassetid://9120500158", Region = NumberRange.new(5, 14) },
    Talk = { Id = "rbxassetid://9112875348" }, -- Spago Bar Area 1, a full restaurant
    Clinks = { Id = "rbxassetid://9112862766" }, -- Restaurant Ambience 2, glasses and cutlery
}

local DISTANCE = 60 -- studs

-- [cooking method] = the sound. The microwave is quiet.
local COOKING = { Fry = "Fry", Grill = "Fry", Bake = "Fry", Boil = "Boil", Brew = "Boil" }
local COOKING_VOLUME = 0.4
local FULL_HOUSE = 8 -- guests
local TALK_VOLUME, CLINKS_VOLUME = 0.35, 0.3

local Sounds = {}

function Sounds.Play(part, name)
    local data = SOUNDS[name]
    local sound = Instance.new("Sound")
    sound.Name = name
    sound.SoundId = data.Id or data.Ids[math.random(#data.Ids)]
    sound.PlaybackSpeed = data.Speed or 1
    sound.Volume = data.Volume or 0.5
    sound.SoundGroup = group
    sound.RollOffMaxDistance = DISTANCE
    sound.Parent = part
    sound:Play()
    Debris:AddItem(sound, 6)
end

-- A sound that goes on until the volume is 0. Can be called again at any time.
function Sounds.Loop(part, name, volume)
    local sound = part:FindFirstChild(name)

    if not sound then
        if volume == 0 then
            return
        end

        sound = Instance.new("Sound")
        sound.Name = name
        sound.SoundId = SOUNDS[name].Id
        sound.Looped = true
        sound.SoundGroup = group
        sound.RollOffMaxDistance = DISTANCE

        if SOUNDS[name].Region then
            sound.PlaybackRegionsEnabled = true
            sound.PlaybackRegion = SOUNDS[name].Region
            sound.LoopRegion = SOUNDS[name].Region
        end

        sound.Parent = part
    end

    sound.Volume = volume
    sound.Playing = volume > 0
end

-- Food on the heat. method is a cooking method, or nil when the pan is empty.
function Sounds.Cook(station, method)
    local name = COOKING[method or ""]

    Sounds.Loop(station, "Fry", name == "Fry" and COOKING_VOLUME or 0)
    Sounds.Loop(station, "Boil", name == "Boil" and COOKING_VOLUME or 0)
end

-- What a restaurant sounds like: the more guests, the louder.
function Sounds.Ambience(part, guests)
    local volume = math.min(guests, FULL_HOUSE) / FULL_HOUSE

    Sounds.Loop(part, "Talk", volume * TALK_VOLUME)
    Sounds.Loop(part, "Clinks", volume * CLINKS_VOLUME)
end

return Sounds
