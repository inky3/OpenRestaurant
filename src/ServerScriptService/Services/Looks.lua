
-- What people look like: free characters by Roblox, with their own body, hair and clothes.
-- A look is { Description, Pieces }. Pieces are extra parts, see Npc:
--   { body part, size, offset, color, shape, material }, measured in heads or upper bodies.
local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")

local Looks = {}

local BUNDLES = {
    125, 126, 127, 128, 129, 130, -- Oakley, John, Casey, Claire, Serena, Lin
    337, -- City Life Woman
    572, 573, -- Summer, Oliver
    605, 606, 607, 608, -- Dennis, Cindy, Lindsey, Kenneth
    687, 722, 741, -- Skyler, Denny, Linlin
}

local WHITE = Color3.fromRGB(248, 246, 240)

local CHEF_PIECES = {
    { "Head", { 1.1, 0.42 }, { 0, 0.62, 0 }, WHITE, "Cylinder", "Fabric" },
    { "Head", { 1.34, 0.5 }, { 0, 1.02, 0 }, WHITE, "Cylinder", "Fabric" },
}

local COURIER_PIECES = {
    { "Head", { 1.05, 0.3, 1.05 }, { 0, 0.5, 0 }, Color3.fromRGB(46, 150, 92), "Cylinder", "Fabric" },
    { "Head", { 0.8, 0.07, 0.5 }, { 0, 0.4, -0.66 }, Color3.fromRGB(46, 150, 92), nil, "Fabric" },
}

local people = {} -- HumanoidDescriptions
local isLoading = true
local lastPerson = 0

local function loadPerson(bundleId)
    local bundle = AssetService:GetBundleDetailsAsync(bundleId)

    for _, item in ipairs(bundle.Items) do
        -- The other outfit in a bundle is only its head.
        if item.Type == "UserOutfit" and item.Name == bundle.Name then
            table.insert(people, Players:GetHumanoidDescriptionFromOutfitIdAsync(item.Id))
        end
    end
end

task.spawn(function()
    for _, bundleId in ipairs(BUNDLES) do
        local success, problem = pcall(loadPerson, bundleId)

        if not success then
            print("[Looks] Bundle", bundleId, "did not load:", problem)
        end
    end

    isLoading = false
    print("[Looks] Loaded", #people, "of", #BUNDLES, "characters")
end)

-- Yields until the first person is there.
local function getDescription()
    while #people == 0 and isLoading do
        task.wait(0.2)
    end

    if #people > 0 then
        -- In turn, so that twins do not sit next to each other.
        lastPerson = lastPerson % #people + 1

        return people[lastPerson]:Clone()
    end

    -- Without the free characters: a plain one in a random shirt.
    local description = Instance.new("HumanoidDescription")
    description.TorsoColor = Color3.fromHSV(math.random(), 0.6, 0.9)

    return description
end

-- description: from an earlier look, for the same person in other clothes, or nil
function Looks.Random(description)
    return { Description = description or getDescription(), Pieces = {} }
end

function Looks.Chef(description)
    description = description and description:Clone() or getDescription()
    -- They would stick out of the hat.
    description.HairAccessory = ""
    description.HatAccessory = ""

    return { Description = description, Pieces = CHEF_PIECES }
end

-- Somebody with a cap in the color of the van
function Looks.Courier()
    return { Description = getDescription(), Pieces = COURIER_PIECES }
end

return Looks
