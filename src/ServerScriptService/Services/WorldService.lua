
-- The town around the plots: roads, a square in the middle where players appear, trees,
-- lamps, buildings at the edge and people who walk around.
--
-- The town is a grid of blocks. Block 0,0 is the square; the others hold one plot each.
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Looks = require(script.Parent.Looks)
local Npc = require(script.Parent.Npc)

local WorldService = {
    RINGS = 3,
    SPACING = 90, -- from block to block
}

local RINGS, SPACING = WorldService.RINGS, WorldService.SPACING
local BLOCK_SIZE = 72 -- with the pavement; the rest is road
local ROAD_WIDTH = SPACING - BLOCK_SIZE
local TOWN_SIZE = (2 * RINGS + 1) * SPACING + ROAD_WIDTH
local PAVEMENT_TOP = 0.4

local WALKERS = 14
local WALK_LINE = 33 -- where people walk, from the middle of a block

local Material = Enum.Material

local STONE = Color3.fromRGB(206, 200, 190)
local TRUNK = Color3.fromRGB(116, 80, 54)
local DARK = Color3.fromRGB(52, 54, 66)

local LEAVES = {
    Color3.fromRGB(94, 170, 84), Color3.fromRGB(122, 190, 90), Color3.fromRGB(240, 160, 180),
}

local HOUSES = {
    Color3.fromRGB(246, 178, 126), Color3.fromRGB(148, 196, 214), Color3.fromRGB(240, 212, 136),
    Color3.fromRGB(226, 146, 146), Color3.fromRGB(170, 206, 164), Color3.fromRGB(190, 172, 218),
}

local folder

local function add(size, position, color, material, shape, turn)
    local part = Instance.new("Part")
    part.Size = Vector3.new(size[1], size[2], size[3])
    part.CFrame = CFrame.new(position[1], position[2], position[3])

    if turn then
        part.CFrame = part.CFrame * CFrame.Angles(0, math.rad(turn), 0)
    end

    if shape == Enum.PartType.Cylinder then
        -- Upright; size is { height, diameter, diameter }.
        part.CFrame = part.CFrame * CFrame.Angles(0, 0, math.rad(90))
    end

    part.Color = color
    part.Material = material or Material.SmoothPlastic
    part.TopSurface = Enum.SurfaceType.Smooth
    part.BottomSurface = Enum.SurfaceType.Smooth
    part.Shape = shape or Enum.PartType.Block
    part.Anchored = true
    part.Parent = folder

    return part
end

local function addTree(x, z)
    local color = LEAVES[math.random(#LEAVES)]
    local height = 7 + math.random() * 2

    add({ height, 1.2, 1.2 }, { x, PAVEMENT_TOP + height / 2, z }, TRUNK, Material.Wood, Enum.PartType.Cylinder)
    add({ 7, 7, 7 }, { x, height + 2, z }, color, Material.Grass, Enum.PartType.Ball).CanCollide = false
    add({ 5, 5, 5 }, { x + 1.2, height + 5, z - 0.8 }, color, Material.Grass, Enum.PartType.Ball).CanCollide = false
end

local function addLamp(x, z)
    add({ 11, 0.5, 0.5 }, { x, 5.5, z }, DARK, Material.Metal, Enum.PartType.Cylinder)
    add({ 1.6, 1.6, 1.6 }, { x, 11.4, z }, Color3.fromRGB(255, 236, 190), Material.Neon, Enum.PartType.Ball)
end

local function addBench(x, z, turn)
    add({ 6, 0.4, 1.8 }, { x, 2, z }, TRUNK, Material.WoodPlanks, nil, turn)
    add({ 5, 1.4, 1.2 }, { x, 1.1, z }, DARK, Material.Metal, nil, turn)
end

local function buildRoads()
    add({ TOWN_SIZE + 500, 1, TOWN_SIZE + 500 }, { 0, -0.45, 0 }, Color3.fromRGB(132, 190, 104), Material.Grass)
    add({ TOWN_SIZE, 1, TOWN_SIZE }, { 0, -0.38, 0 }, Color3.fromRGB(84, 86, 98), Material.Asphalt)

    for index = -RINGS - 1, RINGS do
        local offset = (index + 0.5) * SPACING

        add({ 0.6, 0.04, TOWN_SIZE }, { offset, 0.14, 0 }, Color3.fromRGB(255, 212, 92))
        add({ TOWN_SIZE, 0.04, 0.6 }, { 0, 0.16, offset }, Color3.fromRGB(255, 212, 92))
    end

    -- Zebra crossings from the square to the four plots next to it
    for index = -3, 3 do
        for _, side in ipairs({ -1, 1 }) do
            add({ 1.4, 0.04, ROAD_WIDTH - 1 }, { index * 2.6, 0.2, side * SPACING / 2 }, Color3.new(1, 1, 1))
            add({ ROAD_WIDTH - 1, 0.04, 1.4 }, { side * SPACING / 2, 0.2, index * 2.6 }, Color3.new(1, 1, 1))
        end
    end
end

local function buildSquare()
    add({ 60, 0.3, 60 }, { 0, 0.5, 0 }, Color3.fromRGB(238, 214, 180), Material.Pavement)
    add({ 0.3, 40, 40 }, { 0, 0.55, 0 }, Color3.fromRGB(232, 150, 110), Material.Brick, Enum.PartType.Cylinder)

    -- Fountain
    local water = Color3.fromRGB(110, 200, 240)
    add({ 2, 18, 18 }, { 0, 1.6, 0 }, STONE, Material.Marble, Enum.PartType.Cylinder)
    add({ 0.2, 16, 16 }, { 0, 2.6, 0 }, water, Material.Glass, Enum.PartType.Cylinder)
    add({ 6, 2, 2 }, { 0, 4, 0 }, STONE, Material.Marble, Enum.PartType.Cylinder)
    add({ 0.8, 8, 8 }, { 0, 6.6, 0 }, STONE, Material.Marble, Enum.PartType.Cylinder)
    local jet = add({ 1.2, 1.2, 1.2 }, { 0, 7.4, 0 }, water, Material.Glass, Enum.PartType.Ball)

    local spray = Instance.new("ParticleEmitter")
    spray.Color = ColorSequence.new(Color3.fromRGB(210, 240, 255))
    spray.Rate = 40
    spray.Lifetime = NumberRange.new(1, 1.4)
    spray.Speed = NumberRange.new(9, 12)
    spray.SpreadAngle = Vector2.new(25, 25)
    spray.Acceleration = Vector3.new(0, -24, 0)
    spray.Size = NumberSequence.new(0.5)
    spray.Parent = jet

    for _, corner in ipairs({ { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } }) do
        addTree(corner[1] * 25, corner[2] * 25)
        addTree(corner[1] * 25, corner[2] * 16)
        addLamp(corner[1] * 16, corner[2] * 25)
        addBench(corner[1] * 22, corner[2] * 8, 90)

        local spawn = Instance.new("SpawnLocation")
        spawn.Size = Vector3.new(8, 0.2, 8)
        -- They look away from the fountain, towards the shops.
        spawn.CFrame = CFrame.lookAt(
            Vector3.new(corner[1] * 12, 0.75, corner[2] * 12), Vector3.new(corner[1] * 12, 0.75, corner[2] * 40)
        )
        spawn.Anchored = true
        spawn.Neutral = true
        spawn.Transparency = 1
        spawn.CanCollide = false
        spawn.Parent = folder
    end
end

-- Where the trucks live, see TruckService. x is the edge of the town.
local function buildWarehouse(x)
    local green = Color3.fromRGB(46, 150, 92)

    add({ 30, 1, 52 }, { x - 15, -0.36, 0 }, Color3.fromRGB(110, 112, 122), Material.Concrete)
    add({ 36, 22, 60 }, { x - 48, 11, 0 }, Color3.fromRGB(236, 232, 222), Material.Concrete)
    add({ 38, 2, 62 }, { x - 48, 22, 0 }, green, Material.Metal)

    for _, z in ipairs({ -18, 0, 18 }) do
        add({ 0.6, 11, 12 }, { x - 30, 5.5, z }, Color3.fromRGB(150, 156, 164), Material.DiamondPlate)
        add({ 5, 0.6, 14 }, { x - 28, 12, z }, green, Material.Metal)
    end

    local board = add({ 0.4, 6, 46 }, { x - 29.9, 17.5, 0 }, green)
    local gui = Instance.new("SurfaceGui")
    gui.Face = Enum.NormalId.Right
    gui.CanvasSize = Vector2.new(1380, 180)
    gui.Parent = board

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.TextColor3 = Color3.new(1, 1, 1)
    label.TextSize = 130
    label.Font = Enum.Font.FredokaOne
    label.Text = "FRESH FOOD WAREHOUSE"
    label.Parent = gui
end

local function addHouse(x, z)
    local height = math.random(45, 110)
    local width = math.random(48, 66)

    add({ width, height, width }, { x, height / 2, z }, HOUSES[math.random(#HOUSES)])
    add({ width + 4, 3, width + 4 }, { x, height, z }, STONE, Material.Concrete)

    for level = 14, height - 10, 14 do
        add({ width + 0.6, 5, width - 12 }, { x, level, z }, Color3.fromRGB(196, 228, 240), Material.Glass)
        add({ width - 12, 5, width + 0.6 }, { x, level, z }, Color3.fromRGB(196, 228, 240), Material.Glass)
    end
end

-- A few big houses, so the town does not end in nothing
local function buildEdge()
    local distance = TOWN_SIZE / 2 + 45

    for index = -RINGS, RINGS do
        for side = 1, 4 do
            local along = index * SPACING + math.random(-10, 10)

            if side == 2 and index == 0 then
                buildWarehouse(-TOWN_SIZE / 2)
            else
                addHouse(
                    side == 1 and distance or side == 2 and -distance or along,
                    side == 3 and distance or side == 4 and -distance or along
                )
            end
        end
    end
end

---------------------------------------------------------------- people

-- A corner of a block: { X, Z } is the block, SideX and SideZ are -1 or 1.
local function toPosition(corner)
    return Vector3.new(
        corner.X * SPACING + corner.SideX * WALK_LINE, PAVEMENT_TOP + 3, corner.Z * SPACING + corner.SideZ * WALK_LINE
    )
end

-- Along the block, or over the road to the next one
local function getNextCorner(corner)
    local nextCorner = { X = corner.X, Z = corner.Z, SideX = corner.SideX, SideZ = corner.SideZ }
    local axis, side = "X", "SideX"

    if math.random() < 0.5 then
        axis, side = "Z", "SideZ"
    end

    if math.random() < 0.4 and math.abs(corner[axis] + corner[side]) <= RINGS then
        nextCorner[axis] = corner[axis] + corner[side]
    end

    nextCorner[side] = -corner[side]

    return nextCorner
end

local function stroll()
    local corner = {
        X = math.random(-RINGS, RINGS), Z = math.random(-RINGS, RINGS),
        SideX = math.random(2) * 2 - 3, SideZ = math.random(2) * 2 - 3,
    }
    local npc, humanoid = Npc.Create(folder, "Walker", toPosition(corner), math.random(8, 12), Looks.Random())

    while npc:IsDescendantOf(Workspace) do
        corner = getNextCorner(corner)
        Npc.Walk(npc, humanoid, { toPosition(corner) })
        task.wait(math.random() * 2)
    end
end

function WorldService:GetBlockPosition(x, z)
    return Vector3.new(x * SPACING, 0, z * SPACING)
end

function WorldService:Init()
    -- An empty Roblox place has its own ground and spawn.
    for _, child in ipairs(Workspace:GetChildren()) do
        if child:IsA("SpawnLocation") or child.Name == "Baseplate" then
            child:Destroy()
        end
    end

    folder = Instance.new("Folder")
    folder.Name = "World"

    buildRoads()

    for x = -RINGS, RINGS do
        for z = -RINGS, RINGS do
            local center = WorldService:GetBlockPosition(x, z)
            add({ BLOCK_SIZE, PAVEMENT_TOP, BLOCK_SIZE }, { center.X, PAVEMENT_TOP / 2, center.Z }, STONE, Material.Concrete)

            if x ~= 0 or z ~= 0 then
                addTree(center.X + 34.5, center.Z - 16)
                addTree(center.X - 34.5, center.Z + 16)
                addLamp(center.X - 34.5, center.Z - 34.5)
            end
        end
    end

    buildSquare()
    buildEdge()
    folder.Parent = Workspace

    Lighting.ClockTime = 14.5
    Lighting.Brightness = 2.5

    local colors = Instance.new("ColorCorrectionEffect")
    colors.Saturation = 0.15
    colors.Contrast = 0.05
    colors.Parent = Lighting

    for _ = 1, WALKERS do
        task.spawn(function()
            local success, problem = pcall(stroll)

            if not success then
                warn("[World]", problem)
            end
        end)
    end

    print("[World] Service initialized")
end

return WorldService
