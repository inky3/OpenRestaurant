
-- Furniture and food built from plain parts, so nothing has to be uploaded.
-- Furniture stands on y = 0 around the origin, with its front facing -Z.
-- Raw is how an ingredient looks in the fridge, Food how it looks prepared.
local CozyModels = require(script.Parent.CozyModels)

local PartModels = { Furniture = {}, Food = {}, Raw = {}, Served = {}, Dishware = {} }

local Furniture, Food, Raw = PartModels.Furniture, PartModels.Food, PartModels.Raw

local Material = Enum.Material

local WOOD = Color3.fromRGB(143, 96, 58)
local DARK_WOOD = Color3.fromRGB(74, 45, 31)
local PANEL = Color3.fromRGB(62, 84, 78)
local STONE = Color3.fromRGB(214, 209, 200)
local STEEL = Color3.fromRGB(168, 174, 178)
local BLACK = Color3.fromRGB(38, 38, 40)
local WHITE = Color3.fromRGB(245, 245, 240)
local BRASS = Color3.fromRGB(196, 160, 96)
local LEAF = Color3.fromRGB(62, 118, 62)

-- turn: optional { x, y, z } in degrees
local function add(parent, size, position, color, material, turn, shape)
    local part = Instance.new("Part")
    part.Size = Vector3.new(size[1], size[2], size[3])
    part.CFrame = CFrame.new(position[1], position[2], position[3])

    if turn then
        part.CFrame = part.CFrame
            * CFrame.Angles(math.rad(turn[1]), math.rad(turn[2]), math.rad(turn[3]))
    end

    part.Color = color
    part.Material = material or Material.SmoothPlastic
    part.TopSurface = Enum.SurfaceType.Smooth
    part.BottomSurface = Enum.SurfaceType.Smooth
    part.Anchored = true

    if shape then
        part.Shape = shape
    end

    part.Parent = parent

    return part
end

-- Upright cylinder
local function disc(parent, diameter, height, position, color, material)
    return add(parent, { height, diameter, diameter }, position, color, material,
        { 0, 0, 90 }, Enum.PartType.Cylinder)
end

local function ball(parent, diameter, position, color, material)
    return add(parent, { diameter, diameter, diameter }, position, color, material,
        nil, Enum.PartType.Ball)
end

---------------------------------------------------------------- furniture

local COUNTER_TOP = 3

local function counter(topColor, topMaterial)
    local model = Instance.new("Model")

    add(model, { 3.8, 0.3, 1.5 }, { 0, 0.15, 0.1 }, BLACK)
    add(model, { 3.96, 2.45, 1.75 }, { 0, 1.52, 0.08 }, PANEL, Material.Wood)
    add(model, { 4, 0.25, 2 }, { 0, COUNTER_TOP - 0.125, 0 }, topColor or STONE, topMaterial or Material.Marble)

    for _, x in ipairs({ -0.98, 0.98 }) do
        add(model, { 1.8, 2.1, 0.08 }, { x, 1.5, -0.83 }, PANEL:Lerp(WHITE, 0.12), Material.Wood)
        add(model, { 0.6, 0.08, 0.1 }, { x, 2.3, -0.91 }, BRASS, Material.Metal)
    end

    return model
end

function Furniture.Counter()
    return counter()
end

Furniture.RiceCounter = Furniture.Counter

function Furniture.PrepCounter()
    local model = counter(WOOD, Material.WoodPlanks)

    add(model, { 1.9, 0.14, 1.2 }, { -0.5, 3.07, 0 }, Color3.fromRGB(222, 190, 140), Material.Wood)
    local knife = Instance.new("Model")
    knife.Name = "Knife"
    add(knife, { 0.8, 0.03, 0.18 }, { 0.75, 3.02, -0.1 }, STEEL, Material.Metal, { 0, 25, 0 })
    add(knife, { 0.45, 0.1, 0.13 }, { 1.3, 3.05, -0.36 }, BLACK, nil, { 0, 25, 0 })
    knife.Parent = model

    return model
end

function Furniture.Cashier()
    local model = counter(WOOD, Material.WoodPlanks)

    -- Till with a sloping screen
    add(model, { 1.3, 0.35, 1 }, { 1, 3.18, 0.35 }, BLACK)
    add(model, { 1.2, 0.8, 0.1 }, { 1, 3.75, 0.3 }, BLACK, nil, { 15, 0, 0 })
    add(model, { 1.05, 0.65, 0.04 }, { 1, 3.76, 0.37 }, Color3.fromRGB(120, 190, 200), Material.Neon, { 15, 0, 0 })
    -- Bell
    disc(model, 0.45, 0.06, { -1.6, 3.03, 0.55 }, DARK_WOOD, Material.Wood)
    ball(model, 0.34, { -1.6, 3.12, 0.55 }, BRASS, Material.Metal)

    return model
end

function Furniture.BillCounter()
    local model = counter()

    -- Printer
    add(model, { 0.9, 0.55, 0.8 }, { 1.3, 3.28, 0.35 }, BLACK)
    add(model, { 0.6, 0.35, 0.03 }, { 1.3, 3.7, 0.25 }, WHITE, nil, { -10, 0, 0 })
    -- Rail that the bills hang from
    for _, x in ipairs({ -1.9, 1.9 }) do
        add(model, { 0.1, 1.7, 0.1 }, { x, 3.85, 0 }, STEEL, Material.Metal)
    end
    add(model, { 3.9, 0.14, 0.12 }, { 0, 4.6, 0 }, STEEL, Material.Metal)

    return model
end

function Furniture.PlateCounter()
    local model = counter()

    for index = 1, 6 do
        disc(model, 1.3, 0.05, { -1.05, 2.96 + index * 0.09, 0 }, WHITE)
        disc(model, 0.8, 0.04, { -1.05, 2.92 + index * 0.09, 0 }, STONE)
    end

    for index = 1, 4 do
        disc(model, 0.8, 0.16, { 0.25, 2.92 + index * 0.17, 0.2 }, index % 2 == 0 and WHITE or PANEL)
    end

    -- Cutlery pot
    disc(model, 0.5, 0.7, { 1.3, 3.35, 0.2 }, DARK_WOOD, Material.Wood)
    for _, offset in ipairs({ -0.12, 0, 0.12 }) do
        add(model, { 0.06, 0.9, 0.06 }, { 1.3 + offset, 3.8, 0.2 }, STEEL, Material.Metal, { 0, 0, -offset * 60 })
    end

    return model
end

function Furniture.Sink()
    local model = counter(STEEL, Material.Metal)

    add(model, { 1.9, 0.03, 1.2 }, { -0.6, 3.01, -0.1 }, STEEL:Lerp(BLACK, 0.55), Material.Metal)
    disc(model, 0.22, 0.03, { -0.6, 3.03, -0.1 }, BLACK, Material.Metal)
    -- Tap
    disc(model, 0.16, 0.95, { -0.6, 3.47, 0.72 }, STEEL, Material.Metal)
    add(model, { 0.14, 0.14, 0.8 }, { -0.6, 3.92, 0.38 }, STEEL, Material.Metal)
    add(model, { 0.14, 0.26, 0.14 }, { -0.6, 3.8, 0.05 }, STEEL, Material.Metal)
    -- Drying rack with plates
    add(model, { 1.2, 0.1, 1.3 }, { 1.15, 3.05, 0 }, BLACK, Material.Metal)
    for index = 0, 3 do
        add(model, { 0.06, 0.95, 0.95 }, { 0.75 + index * 0.27, 3.55, 0 }, WHITE, nil, nil, Enum.PartType.Cylinder)
    end

    return model
end

function Furniture.Shelf()
    local model = Instance.new("Model")

    for _, x in ipairs({ -1.85, 1.85 }) do
        for _, z in ipairs({ -0.75, 0.75 }) do
            add(model, { 0.16, 6.4, 0.16 }, { x, 3.2, z }, BLACK, Material.Metal)
        end
    end

    for _, y in ipairs({ 0.6, 2.4, 4.2, 6 }) do
        add(model, { 3.9, 0.14, 1.7 }, { 0, y, 0 }, WOOD, Material.WoodPlanks)
    end

    -- Crates, sacks and jars
    add(model, { 1.5, 1, 1.2 }, { -0.95, 1.17, 0 }, WOOD:Lerp(WHITE, 0.25), Material.WoodPlanks)
    add(model, { 1.1, 1.2, 0.9 }, { 0.9, 1.27, 0 }, Color3.fromRGB(214, 196, 160), Material.Fabric, { 0, 12, 0 })
    for index, color in ipairs({
        Color3.fromRGB(214, 58, 45), Color3.fromRGB(236, 200, 110),
        Color3.fromRGB(110, 140, 70), Color3.fromRGB(150, 95, 60),
    }) do
        local x = -1.35 + (index - 1) * 0.88
        disc(model, 0.6, 0.85, { x, 2.9, 0 }, color)
        disc(model, 0.64, 0.14, { x, 3.39, 0 }, BLACK, Material.Metal)
    end
    add(model, { 1.2, 0.9, 1.1 }, { -1, 4.72, 0 }, Color3.fromRGB(186, 146, 100), Material.Cardboard)
    disc(model, 1.2, 0.5, { 0.8, 4.52, 0 }, STEEL, Material.Metal)

    return model
end

-- Only its smooth version is used, see FurnitureService. The block version is in KitchenModels.
function Furniture.CafeTable()
    local model = Instance.new("Model")

    disc(model, 1.9, 0.2, { 0, 0.1, 0 }, DARK_WOOD, Material.Wood)
    disc(model, 0.5, 2.8, { 0, 1.5, 0 }, DARK_WOOD, Material.Wood)
    disc(model, 3.5, 0.34, { 0, 2.95, 0 }, WOOD, Material.Wood)

    for index = 0, 3 do
        local turn = CFrame.Angles(0, index * math.pi / 2, 0)

        local function addPart(size, x, y, z, color)
            local part = add(model, size, { 0, 0, 0 }, color, Material.Wood)
            part.CFrame = turn * CFrame.new(x, y, z)
        end

        for _, x in ipairs({ -0.62, 0.62 }) do
            addPart({ 0.22, 1.6, 0.22 }, x, 0.8, 2.15, DARK_WOOD)
            addPart({ 0.22, 3.2, 0.22 }, x, 1.6, 3.35, DARK_WOOD)
        end

        addPart({ 1.65, 0.3, 1.55 }, 0, 1.62, 2.75, PANEL)
        addPart({ 1.5, 0.75, 0.2 }, 0, 2.95, 3.38, PANEL)

        local seat = Instance.new("Seat")
        seat.Size = Vector3.new(1.5, 0.1, 1.5)
        seat.CFrame = turn * CFrame.new(0, 1.8, 2.75)
        seat.Transparency = 1
        seat.Anchored = true
        seat.CanCollide = false
        seat.Parent = model
    end

    return model
end

-- For dough. The whisk turns while somebody mixes, see KitchenEffects.
function Furniture.Mixer()
    local model = counter()
    local red = Color3.fromRGB(214, 70, 70)

    add(model, { 1.1, 0.24, 1.7 }, { 0, 3.12, 0.1 }, red, Material.Metal)
    add(model, { 0.7, 1.5, 0.5 }, { 0, 3.9, 0.65 }, red, Material.Metal)
    add(model, { 0.8, 0.66, 1.7 }, { 0, 4.85, 0.05 }, red, Material.Metal)
    disc(model, 1.2, 0.12, { 0, 3.3, -0.25 }, STEEL, Material.Metal)

    for index = 0, 11 do -- the bowl
        local side = add(model, { 0.36, 0.6, 0.06 }, { 0, 0, 0 }, STEEL, Material.Metal)
        side.CFrame = CFrame.new(0, 3.6, -0.25) * CFrame.Angles(0, index * math.pi / 6, 0) * CFrame.new(0, 0, 0.62) * CFrame.Angles(0.2, 0, 0)
    end

    local whisk = Instance.new("Model")
    whisk.Name = "Whisk"
    disc(whisk, 0.12, 0.5, { 0, 4.35, -0.25 }, STEEL, Material.Metal)
    for index = 0, 2 do
        add(whisk, { 0.5, 0.6, 0.05 }, { 0, 3.95, -0.25 }, STEEL, Material.Metal, { 0, index * 60, 0 }).Transparency = 0.35
    end
    whisk.WorldPivot = CFrame.new(0, 4.35, -0.25)
    whisk.Parent = model

    return model
end

-- Guests buy from its front (-Z). CaseService puts the dishes on the two shelves.
function Furniture.ServingCase()
    local model = Instance.new("Model")

    add(model, { 3.96, 1.7, 1.86 }, { 0, 0.85, 0 }, WHITE, Material.Wood)
    add(model, { 4, 0.2, 1.96 }, { 0, 1.72, 0 }, WOOD, Material.Wood)
    add(model, { 3.7, 1.6, 1.7 }, { 0, 2.6, 0 }, Color3.fromRGB(214, 238, 246), Material.Glass).Transparency = 0.8
    add(model, { 3.7, 0.06, 1.6 }, { 0, 2.6, 0 }, Color3.fromRGB(190, 226, 236), Material.Glass).Transparency = 0.4
    add(model, { 4, 0.2, 1.96 }, { 0, 3.45, 0 }, WOOD, Material.Wood)
    add(model, { 3.4, 0.08, 0.1 }, { 0, 3.33, -0.7 }, Color3.fromRGB(255, 236, 200), Material.Neon)

    for _, x in ipairs({ -1.9, 1.9 }) do
        add(model, { 0.14, 1.6, 1.8 }, { x, 2.6, 0 }, WOOD, Material.Wood)
    end

    return model
end

function Furniture.SmallTable()
    local model = Instance.new("Model")

    disc(model, 2, 0.15, { 0, 0.08, 0 }, BLACK, Material.Metal)
    disc(model, 0.3, 2.9, { 0, 1.5, 0 }, BLACK, Material.Metal)
    disc(model, 3.3, 0.2, { 0, 3, 0 }, WOOD, Material.Wood)
    disc(model, 0.4, 0.45, { 0, 3.3, 0 }, WHITE)
    ball(model, 0.55, { 0, 3.7, 0 }, Color3.fromRGB(222, 120, 130))

    for _, side in ipairs({ -1, 1 }) do
        local x = side * 2.75

        for _, legX in ipairs({ -0.7, 0.7 }) do
            for _, legZ in ipairs({ -0.7, 0.7 }) do
                add(model, { 0.16, 1.6, 0.16 }, { x + legX, 0.8, legZ }, DARK_WOOD, Material.Wood)
            end
        end

        add(model, { 1.7, 0.2, 1.7 }, { x, 1.65, 0 }, PANEL, Material.Fabric)
        add(model, { 0.16, 2, 1.6 }, { x + side * 0.8, 2.7, 0 }, DARK_WOOD, Material.Wood)

        -- Seats face -Z, so turn them towards the table.
        local seat = Instance.new("Seat")
        seat.Size = Vector3.new(1.5, 0.1, 1.5)
        seat.CFrame = CFrame.new(x, 1.78, 0) * CFrame.Angles(0, math.rad(side * 90), 0)
        seat.Transparency = 1
        seat.Anchored = true
        seat.CanCollide = false
        seat.Parent = model
    end

    return model
end

-- Guests sit in front (-Z), the cook stands behind it.
function Furniture.BarCounter()
    local model = Instance.new("Model")
    local red = Color3.fromRGB(196, 54, 44)

    add(model, { 4, 2.8, 1.5 }, { 0, 1.4, 1.1 }, DARK_WOOD, Material.WoodPlanks)
    add(model, { 4, 0.25, 2 }, { 0, 2.9, 0.95 }, WOOD, Material.Wood)
    add(model, { 4, 0.3, 0.1 }, { 0, 2.4, 0.3 }, red)

    for _, x in ipairs({ -1, 1 }) do
        -- Stool
        disc(model, 1, 0.12, { x, 0.06, -1 }, BLACK, Material.Metal)
        disc(model, 0.22, 1.5, { x, 0.85, -1 }, STEEL, Material.Metal)
        disc(model, 1.3, 0.25, { x, 1.65, -1 }, red, Material.Fabric)

        local seat = Instance.new("Seat")
        seat.Size = Vector3.new(1.2, 0.1, 1.2)
        seat.CFrame = CFrame.new(x, 1.78, -1) * CFrame.Angles(0, math.rad(180), 0)
        seat.Transparency = 1
        seat.Anchored = true
        seat.CanCollide = false
        seat.Parent = model
    end

    return model
end

function Furniture.DisplayCase()
    local model = Instance.new("Model")
    local pink = Color3.fromRGB(244, 168, 184)

    add(model, { 3.96, 1.4, 1.8 }, { 0, 0.7, 0 }, WHITE, Material.Wood)
    add(model, { 3.96, 0.25, 1.86 }, { 0, 1.35, 0 }, pink)
    add(model, { 3.9, 1.7, 1.7 }, { 0, 2.3, 0 }, Color3.fromRGB(210, 236, 244), Material.Glass).Transparency = 0.7
    add(model, { 4, 0.15, 1.9 }, { 0, 3.2, 0 }, WHITE)

    -- Cakes and buns
    for index = 0, 2 do
        local x = -1.25 + index * 1.25
        disc(model, 0.9, 0.5, { x, 1.75, 0 }, index == 1 and Color3.fromRGB(110, 68, 48) or WHITE)
        disc(model, 0.92, 0.12, { x, 2.03, 0 }, index == 2 and Color3.fromRGB(250, 210, 110) or pink)
        ball(model, 0.24, { x, 2.2, 0 }, Color3.fromRGB(220, 50, 60))
    end

    return model
end

function Furniture.CoffeeMachine()
    local model = counter()

    add(model, { 1.9, 1.3, 1.2 }, { -0.4, 3.75, 0.2 }, Color3.fromRGB(214, 70, 70), Material.Metal)
    add(model, { 2, 0.2, 1.3 }, { -0.4, 4.45, 0.2 }, STEEL, Material.Metal)
    add(model, { 1.7, 0.12, 0.9 }, { -0.4, 3.1, -0.45 }, STEEL, Material.Metal)

    for _, x in ipairs({ -0.85, 0.05 }) do
        add(model, { 0.3, 0.3, 0.4 }, { x, 3.85, -0.55 }, BLACK)
        disc(model, 0.4, 0.36, { x, 3.35, -0.55 }, WHITE)
        disc(model, 0.44, 0.4, { x, 4.72, 0.2 }, WHITE)
    end

    return model
end

function Furniture.NoodlePot()
    local model = counter()

    -- Burner, a big pot with an open top, and two noodle baskets on its edge
    add(model, { 2.4, 0.2, 1.7 }, { 0, 3.1, 0 }, BLACK, Material.Metal)
    disc(model, 1.9, 0.95, { 0, 3.65, 0 }, STEEL, Material.Metal)
    disc(model, 1.7, 0.06, { 0, 4.12, 0 }, Color3.fromRGB(232, 206, 150), Material.Glass)
    for _, x in ipairs({ -1, 1 }) do
        disc(model, 0.5, 0.5, { x * 0.62, 4.1, 0.45 }, STEEL, Material.DiamondPlate)
        add(model, { 0.9, 0.1, 0.1 }, { x * 1.25, 4.4, 0.45 }, DARK_WOOD, Material.Wood, { 0, 0, x * 18 })
    end
    -- Bowls
    for index = 0, 2 do
        disc(model, 0.75, 0.16, { 1.55, 3.08 + index * 0.14, -0.5 }, index % 2 == 0 and WHITE or Color3.fromRGB(196, 54, 44))
    end

    return model
end

function Furniture.Oven()
    local model = counter()

    -- The door covers the cupboard doors; the food is behind its glass.
    add(model, { 3.5, 2.2, 0.12 }, { 0, 1.55, -0.92 }, Color3.fromRGB(60, 62, 70), Material.Metal)
    add(model, { 2.6, 1.3, 0.1 }, { 0, 1.75, -0.96 }, Color3.fromRGB(255, 170, 90), Material.Neon)
    add(model, { 2.7, 1.4, 0.06 }, { 0, 1.75, -1.02 }, BLACK, Material.Glass).Transparency = 0.35
    add(model, { 2.8, 0.12, 0.16 }, { 0, 2.62, -1.08 }, STEEL, Material.Metal)
    for index = -1, 1 do
        ball(model, 0.22, { index * 0.7, 2.86, -1 }, STEEL, Material.Metal)
    end

    return model
end

function Furniture.Microwave()
    local model = counter()
    local shell = Color3.fromRGB(236, 238, 242)

    add(model, { 2.6, 0.12, 1.5 }, { 0, 3.1, 0 }, shell)
    add(model, { 2.6, 0.12, 1.5 }, { 0, 4.4, 0 }, shell)
    add(model, { 0.12, 1.3, 1.5 }, { -1.24, 3.75, 0 }, shell)
    add(model, { 2.6, 1.3, 0.12 }, { 0, 3.75, 0.7 }, shell)
    add(model, { 0.7, 1.3, 1.5 }, { 0.95, 3.75, 0 }, shell)
    disc(model, 1.2, 0.06, { -0.3, 3.2, -0.1 }, Color3.fromRGB(190, 220, 230), Material.Glass)
    add(model, { 1.8, 1.16, 0.06 }, { -0.3, 3.75, -0.74 }, BLACK, Material.Glass).Transparency = 0.6
    -- Clock and buttons
    add(model, { 0.5, 0.24, 0.05 }, { 0.95, 4.1, -0.77 }, Color3.fromRGB(90, 230, 150), Material.Neon)
    for index = 0, 2 do
        add(model, { 0.45, 0.12, 0.05 }, { 0.95, 3.8 - index * 0.2, -0.77 }, Color3.fromRGB(150, 154, 164))
    end

    return model
end

function Furniture.Grinder()
    local model = counter(WOOD, Material.WoodPlanks)
    local red = Color3.fromRGB(214, 70, 70)

    -- Body, bean hopper and cup. The beans are ground on the left, like food is chopped.
    add(model, { 0.9, 1.1, 0.9 }, { -0.5, 3.6, 0.35 }, red, Material.Metal)
    disc(model, 0.85, 0.7, { -0.5, 4.5, 0.35 }, Color3.fromRGB(200, 220, 226), Material.Glass).Transparency = 0.5
    disc(model, 0.7, 0.45, { -0.5, 4.38, 0.35 }, Color3.fromRGB(82, 48, 32))
    disc(model, 0.9, 0.12, { -0.5, 4.9, 0.35 }, BLACK)
    add(model, { 0.4, 0.2, 0.4 }, { -0.5, 3.6, -0.25 }, BLACK)
    -- Sacks of beans
    for index, x in ipairs({ 0.9, 1.45 }) do
        add(model, { 0.6, 0.75, 0.5 }, { x, 3.37, index * 0.2 }, Color3.fromRGB(150, 104, 66), Material.Fabric)
        add(model, { 0.4, 0.14, 0.4 }, { x, 3.8, index * 0.2 }, Color3.fromRGB(120, 80, 50), Material.Fabric)
    end

    return model
end

function Furniture.Lantern()
    local model = Instance.new("Model")
    local red = Color3.fromRGB(232, 62, 48)

    disc(model, 1.2, 0.2, { 0, 0.1, 0 }, STONE, Material.Slate)
    disc(model, 0.24, 6.2, { 0, 3.1, 0 }, DARK_WOOD, Material.Wood)
    add(model, { 1.7, 0.2, 0.2 }, { 0, 6.1, -0.4 }, DARK_WOOD, Material.Wood, { 0, 90, 0 })

    local paper = ball(model, 1.4, { 0, 4.9, -0.95 }, red, Material.Neon)
    disc(model, 0.8, 0.2, { 0, 5.6, -0.95 }, BLACK)
    disc(model, 0.8, 0.2, { 0, 4.2, -0.95 }, BLACK)

    local light = Instance.new("PointLight")
    light.Color = Color3.fromRGB(255, 140, 90)
    light.Range = 12
    light.Parent = paper

    return model
end

function Furniture.Stairs()
    local model = Instance.new("Model")
    local rise, run, steps = 10.6, 12, 14 -- rise: LayoutRules.STOREY_HEIGHT without the scale

    for index = 1, steps do
        local height = rise * index / steps
        local z = -run / 2 + run * (index - 0.5) / steps
        add(model, { 3.6, 0.25, run / steps + 0.25 }, { 0, height - 0.12, z }, WOOD, Material.WoodPlanks).CanCollide = false
        add(model, { 3.4, rise / steps, 0.1 }, { 0, height - rise / steps / 2 - 0.1, z - run / steps / 2 }, DARK_WOOD, Material.Wood).CanCollide = false
    end

    -- Everyone walks on this smooth slope instead of bumping up the steps.
    local angle = math.deg(math.atan(rise / run))
    local length = math.sqrt(rise * rise + run * run)
    add(model, { 3.6, 0.4, length }, { 0, rise / 2 - 0.2, 0 }, WOOD, nil, { -angle, 0, 0 }).Transparency = 1

    for _, x in ipairs({ -1.88, 1.88 }) do
        add(model, { 0.16, 0.5, length }, { x, rise / 2 - 0.2, 0 }, DARK_WOOD, Material.Wood, { -angle, 0, 0 })
        add(model, { 0.16, 0.16, length }, { x, rise / 2 + 2.8, 0 }, DARK_WOOD, Material.Wood, { -angle, 0, 0 })

        for index = 0, 4 do
            local part = index / 4
            add(model, { 0.12, 3, 0.12 }, { x, rise * part + 1.3, -run / 2 + 0.2 + (run - 0.4) * part }, BLACK, Material.Metal)
        end
    end

    return model
end

function Furniture.Plant()
    local model = Instance.new("Model")

    disc(model, 1.3, 1.2, { 0, 0.6, 0 }, Color3.fromRGB(190, 105, 75), Material.Slate)
    disc(model, 1.45, 0.2, { 0, 1.2, 0 }, Color3.fromRGB(205, 120, 88), Material.Slate)
    disc(model, 1.1, 0.06, { 0, 1.29, 0 }, DARK_WOOD, Material.Ground)
    disc(model, 0.2, 1.3, { 0, 1.9, 0 }, WOOD, Material.Wood)

    for _, leaf in ipairs({
        { 1.5, 0, 3.4, 0 }, { 1.1, 0.4, 2.7, 0.25 }, { 1.1, -0.4, 2.8, -0.2 },
        { 1, 0.1, 2.7, -0.45 }, { 0.9, -0.15, 4.1, 0.1 },
    }) do
        ball(model, leaf[1], { leaf[2], leaf[3], leaf[4] },
            LEAF:Lerp(WHITE, leaf[1] % 0.4 * 0.3), Material.Grass)
    end

    return model
end

function Furniture.FloorLamp()
    local model = Instance.new("Model")

    disc(model, 1.3, 0.15, { 0, 0.08, 0 }, BLACK, Material.Metal)
    disc(model, 0.14, 5.4, { 0, 2.8, 0 }, BRASS, Material.Metal)
    disc(model, 1.5, 1.1, { 0, 5.8, 0 }, Color3.fromRGB(240, 222, 186), Material.Fabric)

    local bulb = disc(model, 1.3, 0.06, { 0, 5.24, 0 }, Color3.fromRGB(255, 225, 170), Material.Neon)
    local light = Instance.new("PointLight")
    light.Color = Color3.fromRGB(255, 220, 170)
    light.Range = 14
    light.Parent = bulb

    return model
end

function Furniture.MenuBoard()
    local model = Instance.new("Model")

    add(model, { 1.8, 3.4, 0.14 }, { 0, 1.7, -0.35 }, WOOD, Material.Wood, { 12, 0, 0 })
    add(model, { 1.8, 3.4, 0.14 }, { 0, 1.7, 0.35 }, WOOD, Material.Wood, { -12, 0, 0 })

    local board = add(model, { 1.5, 2.9, 0.06 }, { 0, 1.78, -0.45 }, BLACK, Material.Slate, { 12, 0, 0 })
    local gui = Instance.new("SurfaceGui")
    gui.Face = Enum.NormalId.Front
    gui.CanvasSize = Vector2.new(300, 580)
    gui.Parent = board

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.TextColor3 = WHITE
    label.TextSize = 54
    label.Font = Enum.Font.IndieFlower
    label.Text = "TODAY'S\nMENU\n~\nfresh &\nhomemade"
    label.Parent = gui

    return model
end

function Furniture.FlowerBed()
    local model = Instance.new("Model")

    add(model, { 3.7, 1, 1.3 }, { 0, 0.5, 0 }, WOOD, Material.WoodPlanks)
    add(model, { 3.5, 0.1, 1.1 }, { 0, 1, 0 }, DARK_WOOD, Material.Ground)

    local colors = { Color3.fromRGB(236, 86, 110), Color3.fromRGB(255, 206, 84), Color3.fromRGB(246, 240, 250), Color3.fromRGB(170, 110, 210) }

    for index = 0, 9 do
        local x, z = -1.5 + index % 5 * 0.75, index < 5 and -0.28 or 0.28
        local height = 0.5 + index * 3 % 4 * 0.12

        disc(model, 0.08, height, { x, 1 + height / 2, z }, LEAF)
        ball(model, 0.42, { x, 1.1 + height, z }, colors[index % #colors + 1])
        ball(model, 0.2, { x, 1.12 + height, z - 0.14 }, Color3.fromRGB(255, 226, 120))
        add(model, { 0.5, 0.05, 0.2 }, { x, 1.25, z }, LEAF, Material.Grass, { 0, index * 40, 15 })
    end

    return model
end

function Furniture.Bookshelf()
    local model = Instance.new("Model")

    add(model, { 3.7, 5.6, 0.1 }, { 0, 2.8, 0.6 }, DARK_WOOD, Material.Wood)

    for _, x in ipairs({ -1.8, 1.8 }) do
        add(model, { 0.14, 5.6, 1.2 }, { x, 2.8, 0.05 }, WOOD, Material.Wood)
    end

    local colors = { Color3.fromRGB(176, 62, 54), Color3.fromRGB(60, 104, 130), Color3.fromRGB(220, 178, 90), PANEL, Color3.fromRGB(232, 222, 204) }

    for level = 0, 3 do
        local bottom = 0.1 + level * 1.8

        add(model, { 3.6, 0.14, 1.2 }, { 0, bottom, 0.05 }, WOOD, Material.Wood)

        for index = 0, level < 3 and 10 or -1 do
            local height = 1.05 + (index * 7 + level * 3) % 5 * 0.09

            if (index + level * 4) % 9 ~= 5 then
                add(model, { 0.24, height, 0.8 }, { -1.55 + index * 0.3, bottom + 0.07 + height / 2, 0.05 }, colors[(index + level) % #colors + 1])
            end
        end
    end

    return model
end

function Furniture.LuckyCat()
    local model = Instance.new("Model")
    local gold = Color3.fromRGB(255, 200, 66)
    local red = Color3.fromRGB(214, 52, 48)

    disc(model, 1.6, 1.9, { 0, 0.95, 0 }, DARK_WOOD, Material.Wood)
    disc(model, 1.4, 0.16, { 0, 1.98, 0 }, red, Material.Fabric)
    ball(model, 1.3, { 0, 2.6, 0 }, WHITE)
    ball(model, 1.1, { 0, 3.55, 0 }, WHITE)
    disc(model, 0.95, 0.12, { 0, 3.1, 0 }, red)
    ball(model, 0.24, { 0, 3.02, -0.52 }, gold, Material.Metal)

    for _, side in ipairs({ -1, 1 }) do
        add(model, { 0.32, 0.4, 0.16 }, { side * 0.36, 4.06, 0 }, WHITE, nil, { 0, 0, side * -25 })
        add(model, { 0.17, 0.24, 0.17 }, { side * 0.36, 4.05, -0.02 }, Color3.fromRGB(240, 150, 150), nil, { 0, 0, side * -25 })
        ball(model, 0.13, { side * 0.22, 3.68, -0.5 }, BLACK)
        ball(model, 0.4, { side * 0.36, 2.12, -0.42 }, WHITE)
    end

    ball(model, 0.1, { 0, 3.5, -0.55 }, Color3.fromRGB(230, 120, 120))
    add(model, { 0.32, 1.3, 0.32 }, { -0.66, 3.3, -0.1 }, WHITE, nil, { 0, 0, 90 }, Enum.PartType.Cylinder).Size = Vector3.new(1.3, 0.34, 0.34)
    ball(model, 0.42, { -0.66, 3.95, -0.14 }, WHITE)
    add(model, { 0.5, 0.7, 0.1 }, { 0.22, 2.55, -0.64 }, gold, Material.Metal, { 0, 0, 10 })

    return model
end

function Furniture.NeonSign()
    local model = Instance.new("Model")

    for _, x in ipairs({ -1.5, 1.5 }) do
        disc(model, 0.16, 3.4, { x, 1.7, 0 }, BLACK, Material.Metal)
        add(model, { 0.5, 0.12, 1.2 }, { x, 0.06, 0 }, BLACK, Material.Metal)
    end

    local board = add(model, { 3.6, 2, 0.2 }, { 0, 4.3, 0 }, Color3.fromRGB(44, 32, 62))
    local pink, blue = Color3.fromRGB(255, 92, 170), Color3.fromRGB(92, 220, 255)

    for _, y in ipairs({ 3.4, 5.2 }) do
        add(model, { 3.4, 0.1, 0.1 }, { 0, y, -0.14 }, pink, Material.Neon)
    end

    for _, x in ipairs({ -1.7, 1.7 }) do
        add(model, { 0.1, 1.9, 0.1 }, { x, 4.3, -0.14 }, pink, Material.Neon)
    end

    local gui = Instance.new("SurfaceGui")
    gui.Face = Enum.NormalId.Front
    gui.CanvasSize = Vector2.new(360, 200)
    gui.LightInfluence = 0
    gui.Parent = board

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.TextColor3 = blue
    label.TextSize = 92
    label.Font = Enum.Font.FredokaOne
    label.Text = "EAT ♥"
    label.Parent = gui

    local light = Instance.new("PointLight")
    light.Color = pink
    light.Range = 12
    light.Parent = board

    return model
end

function Furniture.Jukebox()
    local model = Instance.new("Model")
    local red = Color3.fromRGB(178, 44, 52)
    local yellow = Color3.fromRGB(255, 206, 92)

    add(model, { 2.6, 3.4, 1.4 }, { 0, 1.7, 0.1 }, red)
    add(model, { 1.4, 2.6, 2.6 }, { 0, 3.4, 0.1 }, red, nil, { 0, 90, 0 }, Enum.PartType.Cylinder)
    add(model, { 0.1, 2.1, 2.1 }, { 0, 3.4, -0.62 }, yellow, Material.Neon, { 0, 90, 0 }, Enum.PartType.Cylinder)
    add(model, { 0.12, 1.7, 1.7 }, { 0, 3.4, -0.66 }, Color3.fromRGB(70, 44, 60), nil, { 0, 90, 0 }, Enum.PartType.Cylinder)
    add(model, { 0.14, 1.1, 1.1 }, { 0, 3.4, -0.7 }, BLACK, nil, { 0, 90, 0 }, Enum.PartType.Cylinder)
    add(model, { 0.16, 0.36, 0.36 }, { 0, 3.4, -0.72 }, yellow, nil, { 0, 90, 0 }, Enum.PartType.Cylinder)

    for _, x in ipairs({ -1.15, 1.15 }) do
        add(model, { 0.18, 3.1, 0.18 }, { x, 1.7, -0.64 }, Color3.fromRGB(110, 230, 180), Material.Neon)
    end

    add(model, { 1.8, 1.2, 0.1 }, { 0, 1.1, -0.62 }, BRASS, Material.Metal)

    for index = -3, 3 do
        add(model, { 0.08, 1, 0.06 }, { index * 0.24, 1.1, -0.69 }, BLACK)
    end

    add(model, { 1.9, 0.3, 0.3 }, { 0, 2.1, -0.7 }, WHITE, nil, { -30, 0, 0 })

    return model
end

function Furniture.Aquarium()
    local model = Instance.new("Model")

    add(model, { 3.7, 2, 1.5 }, { 0, 1, 0 }, DARK_WOOD, Material.Wood)
    add(model, { 3.6, 0.2, 1.4 }, { 0, 2.1, 0 }, Color3.fromRGB(230, 206, 150), Material.Sand)
    -- The back is what makes it look full of water: glass hides other glass in Roblox.
    add(model, { 3.6, 1.9, 0.08 }, { 0, 3.05, 0.66 }, Color3.fromRGB(64, 160, 214), Material.Neon)
    add(model, { 3.6, 1.9, 1.4 }, { 0, 3.05, 0 }, Color3.fromRGB(140, 216, 246), Material.Glass).Transparency = 0.7
    add(model, { 3.76, 0.2, 1.56 }, { 0, 4.08, 0 }, BLACK)

    local orange = Color3.fromRGB(255, 140, 46)

    for index, spot in ipairs({ { -1, 3.2, -0.2 }, { 0.3, 2.8, 0.1 }, { 1.1, 3.5, -0.1 } }) do
        local color = index == 2 and Color3.fromRGB(255, 220, 80) or orange
        ball(model, 0.36, spot, color)
        ball(model, 0.28, { spot[1] - 0.14, spot[2], spot[3] }, color)
        add(model, { 0.06, 0.34, 0.34 }, { spot[1] + 0.26, spot[2], spot[3] }, WHITE, nil, { 0, 0, 0 }).Size = Vector3.new(0.2, 0.32, 0.06)
    end

    for index = 0, 4 do
        add(model, { 0.12, 0.8 + index % 3 * 0.3, 0.06 }, { -1.5 + index * 0.72, 2.6 + index % 3 * 0.15, 0.4 }, LEAF, Material.Grass, { 0, index * 30, index * 4 - 8 })
    end

    local light = Instance.new("PointLight")
    light.Color = Color3.fromRGB(150, 220, 255)
    light.Range = 10
    light.Parent = model:GetChildren()[3]

    return model
end

function Furniture.Fountain()
    local model = Instance.new("Model")
    local water = Color3.fromRGB(110, 200, 240)

    disc(model, 3.8, 1, { 0, 0.5, 0 }, STONE, Material.Marble)
    disc(model, 3.3, 0.06, { 0, 1.02, 0 }, water, Material.Neon)
    disc(model, 0.7, 2.2, { 0, 2, 0 }, STONE, Material.Marble)
    disc(model, 2, 0.3, { 0, 3.1, 0 }, STONE, Material.Marble)
    disc(model, 1.7, 0.06, { 0, 3.27, 0 }, water, Material.Neon)
    local top = ball(model, 0.6, { 0, 3.6, 0 }, STONE, Material.Marble)

    local spray = Instance.new("ParticleEmitter")
    spray.Color = ColorSequence.new(Color3.fromRGB(210, 240, 255))
    spray.Rate = 20
    spray.Lifetime = NumberRange.new(0.6, 0.8)
    spray.Speed = NumberRange.new(4, 5)
    spray.SpreadAngle = Vector2.new(25, 25)
    spray.Acceleration = Vector3.new(0, -16, 0)
    spray.Size = NumberSequence.new(0.25)
    spray.Parent = top

    return model
end

local GOLDEN = Color3.fromRGB(255, 200, 66)

local function addLight(part, color, range)
    local light = Instance.new("PointLight")
    light.Color = color
    light.Range = range
    light.Parent = part
end

-- The rest of these two is in CozyModels2.
local function lampOf(size, y, color)
    return function()
        local model = Instance.new("Model")
        addLight(ball(model, size, { 0, y, 0 }, color, Material.Neon), color, 14)
        return model
    end
end

Furniture.MushroomLamp = lampOf(0.6, 2, Color3.fromRGB(255, 176, 120))
Furniture.CloudLamp = lampOf(0.6, 3.5, Color3.fromRGB(255, 240, 200))

function Furniture.Candles()
    local model = Instance.new("Model")

    disc(model, 1.1, 0.14, { 0, 0.07, 0 }, BRASS, Material.Metal)
    disc(model, 0.14, 3.6, { 0, 1.9, 0 }, BRASS, Material.Metal)
    add(model, { 1.5, 0.12, 0.12 }, { 0, 3.2, 0 }, BRASS, Material.Metal)

    for index, x in ipairs({ -0.7, 0, 0.7 }) do
        local top = index == 2 and 3.75 or 3.3
        disc(model, 0.34, 0.08, { x, top, 0 }, BRASS, Material.Metal)
        disc(model, 0.2, 0.7, { x, top + 0.38, 0 }, WHITE)
        local flame = ball(model, 0.2, { x, top + 0.86, 0 }, Color3.fromRGB(255, 190, 80), Material.Neon)

        if index == 2 then
            addLight(flame, Color3.fromRGB(255, 180, 90), 12)
        end
    end

    return model
end

function Furniture.GardenLight()
    local model = Instance.new("Model")

    disc(model, 0.7, 0.1, { 0, 0.05, 0 }, STONE, Material.Slate)
    disc(model, 0.22, 1.5, { 0, 0.8, 0 }, BLACK, Material.Metal)
    addLight(disc(model, 0.5, 0.5, { 0, 1.75, 0 }, Color3.fromRGB(255, 232, 180), Material.Neon), Color3.fromRGB(255, 226, 170), 10)
    disc(model, 0.95, 0.12, { 0, 2.05, 0 }, BLACK, Material.Metal)

    return model
end

function Furniture.TikiTorch()
    local model = Instance.new("Model")
    local bamboo = Color3.fromRGB(196, 160, 92)

    disc(model, 1, 0.2, { 0, 0.1, 0 }, STONE, Material.Slate)
    disc(model, 0.24, 4.4, { 0, 2.3, 0 }, bamboo, Material.Wood)

    for _, y in ipairs({ 1.3, 2.5, 3.7 }) do
        disc(model, 0.32, 0.1, { 0, y, 0 }, DARK_WOOD, Material.Wood)
    end

    disc(model, 0.62, 0.3, { 0, 4.4, 0 }, DARK_WOOD, Material.Wood)
    disc(model, 0.8, 0.8, { 0, 4.9, 0 }, bamboo, Material.Wood)

    local flame = ball(model, 0.55, { 0, 5.4, 0 }, Color3.fromRGB(255, 160, 60), Material.Neon)
    ball(model, 0.34, { 0, 5.78, 0 }, Color3.fromRGB(255, 206, 96), Material.Neon)
    addLight(flame, Color3.fromRGB(255, 160, 80), 14)

    return model
end

-- Hangs over the place in front of it
function Furniture.ArcLamp()
    local model = Instance.new("Model")

    disc(model, 1.5, 0.24, { -1.1, 0.12, 0 }, STONE, Material.Marble)

    local x, y = -1.1, 0.2

    for index = 0, 9 do
        local turn = math.rad(90 - index * 12)
        local length = index == 0 and 3.6 or 0.52
        add(model, { length + 0.05, 0.12, 0.12 }, { x + math.cos(turn) * length / 2, y + math.sin(turn) * length / 2, 0 },
            BRASS, Material.Metal, { 0, 0, math.deg(turn) })
        x += math.cos(turn) * length
        y += math.sin(turn) * length
    end

    disc(model, 0.5, 0.3, { x, y - 0.1, 0 }, BRASS, Material.Metal)
    disc(model, 1.7, 0.7, { x, y - 0.55, 0 }, WHITE)
    addLight(disc(model, 1.5, 0.06, { x, y - 0.92, 0 }, Color3.fromRGB(255, 228, 176), Material.Neon), Color3.fromRGB(255, 220, 170), 16)

    return model
end

function Furniture.LavaLamp()
    local model = Instance.new("Model")
    local pink = Color3.fromRGB(255, 96, 140)

    disc(model, 1.5, 0.16, { 0, 2.1, 0 }, WOOD, Material.Wood)
    disc(model, 0.22, 2, { 0, 1.05, 0 }, DARK_WOOD, Material.Wood)
    disc(model, 1.1, 0.12, { 0, 0.06, 0 }, DARK_WOOD, Material.Wood)
    disc(model, 0.72, 0.4, { 0, 2.38, 0 }, STEEL, Material.Metal)
    disc(model, 0.62, 1.5, { 0, 3.3, 0 }, Color3.fromRGB(120, 70, 180), Material.Glass).Transparency = 0.55
    disc(model, 0.5, 0.26, { 0, 4.16, 0 }, STEEL, Material.Metal)

    local blob = ball(model, 0.42, { 0, 2.86, 0 }, pink, Material.Neon)
    ball(model, 0.32, { 0.08, 3.4, 0 }, pink, Material.Neon)
    ball(model, 0.22, { -0.08, 3.82, 0 }, pink, Material.Neon)
    addLight(blob, Color3.fromRGB(255, 120, 190), 11)

    return model
end

function Furniture.DiscoBall()
    local model = Instance.new("Model")
    local center = Vector3.new(0, 4.6, 0)
    local colors = { Color3.fromRGB(255, 150, 210), Color3.fromRGB(150, 210, 255), WHITE, Color3.fromRGB(255, 226, 140) }

    disc(model, 1.5, 0.2, { 0, 0.1, 0 }, BLACK, Material.Metal)
    disc(model, 0.16, 3.6, { 0, 1.9, 0 }, STEEL, Material.Metal)

    local mirror = ball(model, 1.7, { center.X, center.Y, center.Z }, STEEL, Material.Metal)

    for row = -2, 2 do
        for index = 0, 7 do
            local up, turn = row * 32, index * 45 + row * 20
            local tile = add(model, { 0.36, 0.36, 0.06 }, { 0, 0, 0 }, colors[(index + row) % #colors + 1], Material.Neon)
            tile.CFrame = CFrame.new(center) * CFrame.Angles(0, math.rad(turn), 0) * CFrame.Angles(math.rad(up), 0, 0) * CFrame.new(0, 0, -0.85)
        end
    end

    addLight(mirror, Color3.fromRGB(230, 170, 255), 18)

    return model
end

function Furniture.Cactus()
    local model = Instance.new("Model")
    local green = Color3.fromRGB(86, 150, 78)

    disc(model, 1.3, 1, { 0, 0.5, 0 }, Color3.fromRGB(214, 120, 70), Material.Slate)
    disc(model, 1.34, 0.2, { 0, 0.7, 0 }, Color3.fromRGB(80, 170, 190))
    disc(model, 1.1, 0.06, { 0, 1.02, 0 }, Color3.fromRGB(230, 206, 150), Material.Sand)
    disc(model, 0.7, 2.8, { 0, 2.4, 0 }, green)
    ball(model, 0.7, { 0, 3.8, 0 }, green)

    for _, arm in ipairs({ { -1, 2.3, 0.9 }, { 1, 2.8, 0.7 } }) do
        local x = arm[1] * 0.62
        add(model, { 0.5, 0.4, 0.4 }, { arm[1] * 0.4, arm[2], 0 }, green, nil, nil, Enum.PartType.Cylinder)
        ball(model, 0.42, { x, arm[2], 0 }, green)
        disc(model, 0.4, arm[3], { x, arm[2] + arm[3] / 2, 0 }, green)
        ball(model, 0.4, { x, arm[2] + arm[3], 0 }, green)
    end

    ball(model, 0.36, { 0.1, 4.2, 0 }, Color3.fromRGB(240, 96, 150))

    return model
end

function Furniture.Barrel()
    local model = Instance.new("Model")

    disc(model, 1.5, 2.2, { 0, 1.1, 0 }, WOOD, Material.WoodPlanks)
    disc(model, 1.7, 1.1, { 0, 1.1, 0 }, WOOD, Material.WoodPlanks)

    for _, y in ipairs({ 0.35, 1.85 }) do
        disc(model, 1.58, 0.14, { 0, y, 0 }, BLACK, Material.Metal)
    end

    disc(model, 1.3, 0.04, { 0, 2.21, 0 }, DARK_WOOD, Material.Wood)

    return model
end

function Furniture.Bench()
    local model = Instance.new("Model")

    for _, z in ipairs({ -0.4, 0, 0.4 }) do
        add(model, { 3.7, 0.14, 0.34 }, { 0, 1.5, z }, WOOD, Material.Wood)
    end

    for _, y in ipairs({ 2.2, 2.8 }) do
        add(model, { 3.7, 0.4, 0.12 }, { 0, y, 0.7 }, WOOD, Material.Wood, { 8, 0, 0 })
    end

    for _, x in ipairs({ -1.6, 1.6 }) do
        add(model, { 0.16, 1.5, 1.2 }, { x, 0.75, 0 }, BLACK, Material.Metal)
        add(model, { 0.16, 1.7, 0.14 }, { x, 2.2, 0.62 }, BLACK, Material.Metal, { 8, 0, 0 })
    end

    return model
end

function Furniture.Parasol()
    local model = Instance.new("Model")

    disc(model, 1.5, 0.3, { 0, 0.15, 0 }, STONE, Material.Slate)
    disc(model, 0.18, 7, { 0, 3.6, 0 }, WHITE)

    for index = 0, 7 do
        local color = index % 2 == 0 and Color3.fromRGB(232, 76, 66) or WHITE
        local part = add(model, { 1.75, 0.08, 2.1 }, { 0, 0, 0 }, color, Material.Fabric)
        part.CFrame = CFrame.new(0, 6.9, 0) * CFrame.Angles(0, math.rad(index * 45), 0)
            * CFrame.Angles(math.rad(-24), 0, 0) * CFrame.new(0, 0, -1.05)
    end

    ball(model, 0.34, { 0, 7.1, 0 }, BRASS, Material.Metal)

    return model
end

function Furniture.Bonsai()
    local model = Instance.new("Model")

    add(model, { 1.7, 1.9, 1.3 }, { 0, 0.95, 0 }, DARK_WOOD, Material.Wood)
    add(model, { 1.5, 0.45, 1 }, { 0, 2.12, 0 }, Color3.fromRGB(56, 88, 120))
    add(model, { 1.3, 0.05, 0.8 }, { 0, 2.36, 0 }, LEAF, Material.Grass)
    disc(model, 0.26, 0.8, { 0, 2.7, 0 }, WOOD, Material.Wood)
    add(model, { 0.22, 0.9, 0.22 }, { 0.2, 3.3, 0 }, WOOD, Material.Wood, { 0, 0, -32 })
    add(model, { 0.18, 0.7, 0.18 }, { -0.25, 3.1, 0 }, WOOD, Material.Wood, { 0, 0, 46 })

    for _, leaf in ipairs({ { 0.5, 3.85, 1.1 }, { 0.15, 4.05, 0.9 }, { -0.6, 3.45, 0.9 }, { 0.85, 3.7, 0.7 }, { -0.3, 3.6, 0.6 } }) do
        ball(model, leaf[3], { leaf[1], leaf[2], 0 }, LEAF:Lerp(WHITE, leaf[3] % 0.4 * 0.4), Material.Grass)
    end

    return model
end

function Furniture.KimchiJars()
    local model = Instance.new("Model")

    for index, jar in ipairs({ { -1.05, 0.15, 1.5 }, { 0.3, 0.1, 1.2 }, { 1.3, -0.1, 0.9 } }) do
        local x, z, size = jar[1], jar[2], jar[3]
        local brown = index == 2 and Color3.fromRGB(128, 74, 50) or Color3.fromRGB(104, 60, 42)
        disc(model, size * 0.75, size * 0.3, { x, size * 0.15, z }, brown)
        disc(model, size, size * 0.75, { x, size * 0.6, z }, brown)
        disc(model, size * 0.8, size * 0.25, { x, size * 1.05, z }, brown)
        disc(model, size * 0.92, size * 0.12, { x, size * 1.22, z }, brown:Lerp(BLACK, 0.3))
        disc(model, size * 0.3, size * 0.12, { x, size * 1.32, z }, brown:Lerp(BLACK, 0.3))
    end

    return model
end

function Furniture.ChristmasTree()
    local model = Instance.new("Model")
    local green = Color3.fromRGB(38, 104, 62)
    local colors = { Color3.fromRGB(226, 52, 52), GOLDEN, Color3.fromRGB(80, 160, 240) }

    disc(model, 0.6, 1.2, { 0, 0.6, 0 }, DARK_WOOD, Material.Wood)

    for level = 0, 6 do
        local width = 3.7 - level * 0.52
        disc(model, width, 0.55, { 0, 1.3 + level * 0.8, 0 }, green, Material.Grass)
        disc(model, width * 0.8, 0.5, { 0, 1.75 + level * 0.8, 0 }, green:Lerp(LEAF, 0.4), Material.Grass)

        for index = 0, 4 - math.floor(level / 2) do
            local turn = index * 6.28 / (5 - math.floor(level / 2)) + level
            ball(model, 0.26, { math.cos(turn) * width * 0.5, 1.2 + level * 0.8, math.sin(turn) * width * 0.5 },
                colors[(index + level) % 3 + 1], Material.Neon)
        end
    end

    local star = add(model, { 0.6, 0.6, 0.16 }, { 0, 7.35, 0 }, GOLDEN, Material.Neon, { 0, 0, 45 })
    add(model, { 0.6, 0.6, 0.16 }, { 0, 7.35, 0 }, GOLDEN, Material.Neon)
    addLight(star, GOLDEN, 14)

    for index, gift in ipairs({ { -1.3, -1.3, 0.8 }, { 1.2, -1.4, 0.65 } }) do
        add(model, { gift[3], gift[3], gift[3] }, { gift[1], gift[3] / 2, gift[2] }, colors[index])
        add(model, { gift[3] + 0.04, gift[3] + 0.04, 0.14 }, { gift[1], gift[3] / 2, gift[2] }, WHITE)
        add(model, { 0.14, gift[3] + 0.04, gift[3] + 0.04 }, { gift[1], gift[3] / 2, gift[2] }, WHITE)
    end

    return model
end

function Furniture.WineRack()
    local model = Instance.new("Model")

    add(model, { 3.7, 5, 0.1 }, { 0, 2.5, 0.6 }, DARK_WOOD, Material.Wood)

    for index = 0, 5 do
        add(model, { 3.7, 0.12, 1.2 }, { 0, 0.06 + index * 0.98, 0.05 }, WOOD, Material.Wood)
    end

    for index = 0, 5 do
        add(model, { 0.12, 5, 1.2 }, { -1.8 + index * 0.72, 2.5, 0.05 }, WOOD, Material.Wood)
    end

    for row = 0, 4 do
        for column = 0, 4 do
            if (row * 3 + column * 2) % 7 ~= 3 then
                local color = (row + column) % 3 == 0 and Color3.fromRGB(110, 30, 44) or Color3.fromRGB(34, 66, 44)
                local x, y = -1.44 + column * 0.72, 0.42 + row * 0.98
                add(model, { 0.9, 0.44, 0.44 }, { x, y, 0.1 }, color, nil, { 0, 90, 0 }, Enum.PartType.Cylinder)
                add(model, { 0.4, 0.18, 0.18 }, { x, y, -0.5 }, color, nil, { 0, 90, 0 }, Enum.PartType.Cylinder)
            end
        end
    end

    return model
end

function Furniture.Clock()
    local model = Instance.new("Model")

    add(model, { 1.7, 0.6, 1.2 }, { 0, 0.3, 0 }, DARK_WOOD, Material.Wood)
    add(model, { 1.3, 3.4, 0.9 }, { 0, 2.3, 0 }, WOOD, Material.Wood)
    add(model, { 0.9, 2.6, 0.06 }, { 0, 2.3, -0.46 }, BLACK)
    add(model, { 0.08, 1.7, 0.06 }, { 0, 2.6, -0.5 }, BRASS, Material.Metal)
    add(model, { 0.08, 0.6, 0.6 }, { 0, 1.7, -0.5 }, BRASS, Material.Metal, { 0, 90, 0 }, Enum.PartType.Cylinder)
    add(model, { 1.7, 1.7, 1.1 }, { 0, 4.8, 0 }, DARK_WOOD, Material.Wood)
    add(model, { 0.08, 1.4, 1.4 }, { 0, 4.8, -0.56 }, WHITE, nil, { 0, 90, 0 }, Enum.PartType.Cylinder)
    add(model, { 0.08, 0.5, 0.04 }, { 0, 5, -0.62 }, BLACK)
    add(model, { 0.4, 0.08, 0.04 }, { 0.16, 4.8, -0.62 }, BLACK)
    add(model, { 1.2, 0.4, 0.9 }, { 0, 5.8, 0 }, DARK_WOOD, Material.Wood)
    ball(model, 0.36, { 0, 6.15, 0 }, BRASS, Material.Metal)

    return model
end

function Furniture.GumballMachine()
    local model = Instance.new("Model")
    local red = Color3.fromRGB(212, 44, 48)
    local colors = { red, GOLDEN, Color3.fromRGB(80, 170, 240), Color3.fromRGB(110, 200, 110), Color3.fromRGB(240, 130, 190) }

    disc(model, 1.3, 0.2, { 0, 0.1, 0 }, red, Material.Metal)
    disc(model, 0.4, 1.6, { 0, 1, 0 }, STEEL, Material.Metal)
    disc(model, 1.2, 1, { 0, 2.2, 0 }, red, Material.Metal)
    add(model, { 0.1, 0.5, 0.5 }, { 0, 2.3, -0.6 }, STEEL, Material.Metal, { 0, 90, 0 }, Enum.PartType.Cylinder)
    add(model, { 0.5, 0.26, 0.2 }, { 0, 1.9, -0.56 }, BLACK)

    for index = 0, 23 do
        local turn, level = index * 2.4, math.floor(index / 8)
        ball(model, 0.42, { math.cos(turn) * (0.5 - level * 0.06), 2.95 + level * 0.32, math.sin(turn) * (0.5 - level * 0.06) }, colors[index % 5 + 1])
    end

    ball(model, 1.7, { 0, 3.4, 0 }, Color3.fromRGB(220, 240, 250), Material.Glass).Transparency = 0.75
    disc(model, 0.9, 0.24, { 0, 4.25, 0 }, red, Material.Metal)

    return model
end

function Furniture.ArcadeMachine()
    local model = Instance.new("Model")
    local purple = Color3.fromRGB(84, 52, 160)
    local cyan = Color3.fromRGB(92, 220, 255)

    add(model, { 1.8, 2.6, 1.5 }, { 0, 1.3, 0.1 }, purple)
    add(model, { 1.8, 2.8, 0.9 }, { 0, 4, 0.4 }, purple)
    add(model, { 1.8, 0.3, 0.8 }, { 0, 2.7, -0.4 }, BLACK, nil, { -12, 0, 0 })
    add(model, { 1.5, 1.3, 0.08 }, { 0, 3.75, -0.1 }, Color3.fromRGB(30, 40, 90), Material.Neon, { -8, 0, 0 })
    add(model, { 1.8, 0.7, 1.1 }, { 0, 5.2, 0.2 }, Color3.fromRGB(255, 92, 170), Material.Neon)

    -- A little game on the screen
    for index, dot in ipairs({ { -0.4, 4.1 }, { 0, 4.1 }, { 0.4, 4.1 }, { -0.2, 3.85 }, { 0.2, 3.85 }, { 0.05, 3.35 } }) do
        add(model, { 0.18, 0.13, 0.05 }, { dot[1], dot[2], -0.17 }, index == 6 and GOLDEN or cyan, Material.Neon)
    end

    disc(model, 0.08, 0.4, { -0.45, 3, -0.45 }, STEEL, Material.Metal)
    ball(model, 0.24, { -0.45, 3.25, -0.45 }, Color3.fromRGB(226, 52, 52))

    for index = 0, 2 do
        disc(model, 0.2, 0.12, { 0.1 + index * 0.28, 2.9, -0.45 }, index == 1 and GOLDEN or cyan, Material.Neon)
    end

    for _, x in ipairs({ -0.92, 0.92 }) do
        add(model, { 0.06, 5.2, 0.1 }, { x, 2.7, -0.62 }, cyan, Material.Neon)
    end

    return model
end

function Furniture.Fireplace()
    local model = Instance.new("Model")
    local brick = Color3.fromRGB(150, 82, 66)

    for _, x in ipairs({ -1.45, 1.45 }) do
        add(model, { 0.85, 3, 1.4 }, { x, 1.5, 0.1 }, brick, Material.Brick)
    end

    add(model, { 3.75, 1, 1.4 }, { 0, 3, 0.1 }, brick, Material.Brick)
    add(model, { 2.4, 3, 0.2 }, { 0, 1.5, 0.7 }, BLACK, Material.Brick)
    add(model, { 3.75, 0.2, 1.7 }, { 0, 0.1, 0 }, STONE, Material.Slate)
    add(model, { 3.9, 0.24, 1.7 }, { 0, 3.6, 0 }, DARK_WOOD, Material.Wood)
    add(model, { 2.4, 2.4, 1 }, { 0, 4.9, 0.3 }, brick, Material.Brick)

    for index, turn in ipairs({ 20, -24, 90 }) do
        add(model, { 1.5, 0.3, 0.3 }, { 0, 0.4 + index * 0.12, 0.1 }, DARK_WOOD, Material.Wood, { 0, turn, 0 }, Enum.PartType.Cylinder)
    end

    local glow = add(model, { 0.9, 0.5, 0.5 }, { 0, 0.6, 0.1 }, Color3.fromRGB(255, 130, 40), Material.Neon)
    local fire = Instance.new("Fire")
    fire.Size = 3
    fire.Heat = 4
    fire.Parent = glow
    addLight(glow, Color3.fromRGB(255, 150, 70), 16)

    for index, x in ipairs({ -1.2, -0.5, 1.1 }) do
        disc(model, 0.3, index * 0.2 + 0.2, { x, 3.82 + index * 0.1, 0 }, index == 2 and BRASS or WHITE)
    end

    return model
end

function Furniture.ElephantStatue()
    local model = Instance.new("Model")
    local gray = Color3.fromRGB(176, 178, 186)
    local red = Color3.fromRGB(178, 44, 60)

    disc(model, 3.8, 0.6, { 0, 0.3, 0 }, STONE, Material.Marble)
    disc(model, 3.4, 0.2, { 0, 0.7, 0 }, GOLDEN, Material.Metal)

    for _, x in ipairs({ -0.6, 0.6 }) do
        for _, z in ipairs({ -0.5, 0.9 }) do
            disc(model, 0.7, 1.4, { x, 1.5, z }, gray)
        end
    end

    ball(model, 2.3, { 0, 2.8, 0.3 }, gray)
    ball(model, 2, { 0, 2.8, 0.8 }, gray)
    ball(model, 1.5, { 0, 3.6, -0.9 }, gray)
    add(model, { 2.2, 0.16, 1.6 }, { 0, 3.95, 0.5 }, red, Material.Fabric)

    for _, x in ipairs({ -1, 1 }) do
        add(model, { 0.12, 1.4, 1.2 }, { x * 1.12, 3.1, 0.5 }, red, Material.Fabric)
        add(model, { 0.13, 0.14, 1.2 }, { x * 1.13, 2.5, 0.5 }, GOLDEN, Material.Metal)
        add(model, { 0.16, 1.3, 1.3 }, { x * 0.85, 3.6, -0.75 }, gray:Lerp(BLACK, 0.12), nil, { 0, x * 50, 0 }, Enum.PartType.Cylinder)
        add(model, { 0.8, 0.16, 0.16 }, { x * 0.32, 3.05, -1.65 }, WHITE, nil, { 0, 80, 20 }, Enum.PartType.Cylinder)
        ball(model, 0.16, { x * 0.42, 3.85, -1.5 }, BLACK)
    end

    -- The trunk is up, for good luck.
    for index = 0, 5 do
        ball(model, 0.55 - index * 0.05, { 0, 3.3 + math.max(0, index - 1) * 0.3, -1.6 - math.min(index, 3) * 0.16 }, gray)
    end

    ball(model, 0.4, { 0, 4.4, -0.9 }, GOLDEN, Material.Metal)

    return model
end

function Furniture.Piano()
    local model = Instance.new("Model")
    local black = Color3.fromRGB(28, 26, 32)

    add(model, { 3.6, 0.6, 2 }, { 0, 2.3, 0 }, black)
    disc(model, 2.6, 0.6, { -0.5, 2.3, 0.7 }, black)
    add(model, { 3.6, 0.14, 0.7 }, { 0, 2.36, -1.25 }, black)
    add(model, { 3.3, 0.08, 0.5 }, { 0, 2.46, -1.25 }, WHITE)

    for index = 0, 13 do
        if index % 7 ~= 2 and index % 7 ~= 6 then
            add(model, { 0.1, 0.08, 0.3 }, { -1.5 + index * 0.23, 2.52, -1.15 }, black)
        end
    end

    -- The lid stands open.
    add(model, { 0.1, 2.6, 2.6 }, { -0.1, 3.5, 0.6 }, black, nil, { 0, 0, -58 })
    add(model, { 0.06, 1.3, 0.06 }, { 0.9, 3.1, 0.2 }, BRASS, Material.Metal)
    add(model, { 1.2, 0.7, 0.06 }, { 0, 2.95, -0.8 }, black, nil, { 14, 0, 0 })
    add(model, { 0.8, 0.5, 0.04 }, { 0, 2.98, -0.86 }, WHITE, nil, { 14, 0, 0 })

    for _, leg in ipairs({ { -1.5, -0.9 }, { 1.5, -0.9 }, { -0.5, 1.4 } }) do
        disc(model, 0.26, 2, { leg[1], 1, leg[2] }, black)
    end

    return model
end

---------------------------------------------------------------- tables with chairs

-- Guests sit on it. turn is where they look, in degrees: 0 is the front.
local function addSeat(model, x, z, turn)
    local seat = Instance.new("Seat")
    seat.Size = Vector3.new(1.5, 0.1, 1.5)
    seat.CFrame = CFrame.new(x, 1.78, z) * CFrame.Angles(0, math.rad(turn), 0)
    seat.Transparency = 1
    seat.Anchored = true
    seat.CanCollide = false
    seat.Parent = model
end

function Furniture.BistroTable()
    local model = Instance.new("Model")
    local green = Color3.fromRGB(52, 112, 92)

    disc(model, 1.9, 0.15, { 0, 0.08, 0 }, BLACK, Material.Metal)
    disc(model, 0.24, 2.9, { 0, 1.5, 0 }, BLACK, Material.Metal)
    disc(model, 3.3, 0.2, { 0, 3, 0 }, WHITE, Material.Marble)
    disc(model, 3.4, 0.08, { 0, 2.92, 0 }, BRASS, Material.Metal)
    disc(model, 0.36, 0.5, { 0, 3.35, 0 }, Color3.fromRGB(150, 200, 214), Material.Glass)
    disc(model, 0.05, 0.6, { 0, 3.7, 0 }, LEAF)
    ball(model, 0.4, { 0, 4.05, 0 }, Color3.fromRGB(255, 206, 84))

    for _, side in ipairs({ -1, 1 }) do
        local x = side * 2.75

        for _, legX in ipairs({ -0.6, 0.6 }) do
            for _, legZ in ipairs({ -0.6, 0.6 }) do
                add(model, { 0.1, 1.65, 0.1 }, { x + legX, 0.8, legZ }, green, Material.Metal)
            end
        end

        disc(model, 1.7, 0.16, { x, 1.67, 0 }, green, Material.Metal)
        add(model, { 0.1, 1.9, 0.1 }, { x + side * 0.78, 2.6, -0.6 }, green, Material.Metal)
        add(model, { 0.1, 1.9, 0.1 }, { x + side * 0.78, 2.6, 0.6 }, green, Material.Metal)

        for _, y in ipairs({ 2.5, 3, 3.5 }) do
            add(model, { 0.08, 0.14, 1.3 }, { x + side * 0.78, y, 0 }, green, Material.Metal)
        end

        addSeat(model, x, 0, side * 90)
    end

    return model
end

function Furniture.FancyTable()
    local model = Instance.new("Model")
    local velvet = Color3.fromRGB(150, 36, 58)

    disc(model, 2.6, 2.8, { 0, 1.4, 0 }, WHITE, Material.Fabric)
    disc(model, 3.3, 0.24, { 0, 2.98, 0 }, WHITE, Material.Fabric)
    disc(model, 3.36, 0.1, { 0, 2.84, 0 }, BRASS, Material.Fabric)
    disc(model, 0.5, 0.1, { 0, 3.14, 0 }, BRASS, Material.Metal)
    disc(model, 0.16, 0.8, { 0, 3.5, 0 }, WHITE)
    addLight(ball(model, 0.18, { 0, 4, 0 }, Color3.fromRGB(255, 190, 90), Material.Neon), Color3.fromRGB(255, 180, 90), 9)

    for _, side in ipairs({ -1, 1 }) do
        local x = side * 2.75

        for _, legZ in ipairs({ -0.65, 0.65 }) do
            add(model, { 0.16, 1.5, 0.16 }, { x - 0.65, 0.75, legZ }, BRASS, Material.Metal)
            add(model, { 0.16, 4.2, 0.16 }, { x + side * 0.8, 2.1, legZ }, BRASS, Material.Metal)
        end

        add(model, { 1.7, 0.3, 1.7 }, { x, 1.6, 0 }, velvet, Material.Fabric)
        add(model, { 0.2, 1.9, 1.3 }, { x + side * 0.76, 3, 0 }, velvet, Material.Fabric)
        ball(model, 0.22, { x + side * 0.8, 4.25, -0.65 }, BRASS, Material.Metal)
        ball(model, 0.22, { x + side * 0.8, 4.25, 0.65 }, BRASS, Material.Metal)
        addSeat(model, x, 0, side * 90)
    end

    return model
end

function Furniture.Booth()
    local model = Instance.new("Model")
    local red = Color3.fromRGB(214, 62, 66)

    add(model, { 0.5, 2.8, 0.5 }, { 0, 1.4, 0 }, STEEL, Material.Metal)
    add(model, { 1.6, 0.14, 1.6 }, { 0, 0.07, 0 }, STEEL, Material.Metal)
    add(model, { 3, 0.2, 3.7 }, { 0, 3, 0 }, WHITE)
    add(model, { 3.06, 0.12, 3.76 }, { 0, 3, 0 }, STEEL, Material.Metal)
    -- Ketchup, mustard and napkins
    disc(model, 0.24, 0.6, { 0.3, 3.4, 1.4 }, red)
    disc(model, 0.24, 0.6, { -0.05, 3.4, 1.4 }, Color3.fromRGB(250, 196, 60))
    add(model, { 0.4, 0.5, 0.3 }, { -0.5, 3.35, 1.4 }, STEEL, Material.Metal)

    for _, side in ipairs({ -1, 1 }) do
        local x = side * 2.75

        add(model, { 1.9, 1.3, 3.8 }, { x + side * 0.1, 0.65, 0 }, WHITE)
        add(model, { 1.9, 0.4, 3.8 }, { x + side * 0.1, 1.5, 0 }, red, Material.Fabric)
        add(model, { 0.4, 2.7, 3.8 }, { x + side * 0.98, 2.9, 0 }, red, Material.Fabric)
        add(model, { 0.46, 0.14, 3.86 }, { x + side * 0.98, 4.3, 0 }, STEEL, Material.Metal)

        for index = -2, 2 do
            add(model, { 0.06, 2.3, 0.08 }, { x + side * 0.76, 2.95, index * 0.76 }, WHITE, Material.Fabric)
        end

        addSeat(model, x, -0.95, side * 90)
        addSeat(model, x, 0.95, side * 90)
    end

    return model
end

function Furniture.PicnicTable()
    local model = Instance.new("Model")
    local light = Color3.fromRGB(196, 146, 92)

    for index = -1, 1 do
        add(model, { 0.96, 0.18, 3.9 }, { index, 3.01, 0 }, light, Material.Wood)
    end

    for _, z in ipairs({ -1.4, 1.4 }) do
        add(model, { 5.6, 0.2, 0.24 }, { 0, 1.5, z }, WOOD, Material.Wood)
        add(model, { 0.24, 3.4, 0.24 }, { -0.95, 1.5, z }, WOOD, Material.Wood, { 0, 0, -28 })
        add(model, { 0.24, 3.4, 0.24 }, { 0.95, 1.5, z }, WOOD, Material.Wood, { 0, 0, 28 })
    end

    for _, side in ipairs({ -1, 1 }) do
        for _, z in ipairs({ -1.4, 1.4 }) do
            add(model, { 0.24, 1.5, 0.24 }, { side * 2.75, 0.75, z }, WOOD, Material.Wood)
        end

        add(model, { 0.7, 0.18, 3.9 }, { side * 2.38, 1.66, 0 }, light, Material.Wood)
        add(model, { 0.7, 0.18, 3.9 }, { side * 3.12, 1.66, 0 }, light, Material.Wood)
        addSeat(model, side * 2.75, -0.95, side * 90)
        addSeat(model, side * 2.75, 0.95, side * 90)
    end

    return model
end

local TATAMI = Color3.fromRGB(190, 196, 132)
local PAPER = Color3.fromRGB(255, 240, 212)
local INDIGO = Color3.fromRGB(44, 62, 110)
local VERMILION = Color3.fromRGB(214, 62, 40)

-- Guests sit on cushions, with their legs in the space under the table.
function Furniture.TatamiTable()
    local model = Instance.new("Model")

    add(model, { 3, 0.2, 3.9 }, { 0, 3, 0 }, DARK_WOOD, Material.Wood)
    add(model, { 2.6, 0.4, 3.5 }, { 0, 2.7, 0 }, DARK_WOOD, Material.Wood)
    add(model, { 0.5, 2.6, 3 }, { 0, 1.3, 0 }, DARK_WOOD, Material.Wood)
    -- Tea
    disc(model, 0.6, 0.45, { 0, 3.32, 1.3 }, Color3.fromRGB(70, 92, 84))
    ball(model, 0.18, { 0, 3.6, 1.3 }, BLACK)
    add(model, { 0.35, 0.12, 0.12 }, { 0.4, 3.4, 1.3 }, Color3.fromRGB(70, 92, 84), nil, { 0, 0, 30 })

    for _, side in ipairs({ -1, 1 }) do
        local x = side * 2.85

        add(model, { 2.2, 1.35, 3.9 }, { x, 0.68, 0 }, WOOD, Material.WoodPlanks)
        add(model, { 2.2, 0.12, 3.9 }, { x, 1.4, 0 }, TATAMI, Material.Fabric)
        add(model, { 0.14, 0.13, 3.9 }, { x - side * 1.05, 1.41, 0 }, INDIGO, Material.Fabric)

        for _, z in ipairs({ -0.95, 0.95 }) do
            add(model, { 1.5, 0.24, 1.5 }, { x - side * 0.1, 1.58, z }, z < 0 and VERMILION or INDIGO, Material.Fabric)
            addSeat(model, side * 2.75, z, side * 90)
        end
    end

    return model
end

-- Like the bar counter, with fish behind glass
function Furniture.SushiBar()
    local model = Instance.new("Model")
    local light = Color3.fromRGB(222, 184, 132)

    add(model, { 4, 2.8, 1.5 }, { 0, 1.4, 1.1 }, light, Material.WoodPlanks)
    add(model, { 4, 0.25, 2 }, { 0, 2.9, 0.95 }, light:Lerp(WHITE, 0.25), Material.Wood)
    add(model, { 4, 0.12, 0.1 }, { 0, 2.3, 0.3 }, VERMILION)
    add(model, { 3.6, 0.1, 0.8 }, { 0, 3.08, 1.45 }, STEEL, Material.Metal)

    for index, color in ipairs({ Color3.fromRGB(250, 140, 96), Color3.fromRGB(196, 48, 58), Color3.fromRGB(255, 226, 214),
        Color3.fromRGB(250, 140, 96), Color3.fromRGB(255, 214, 120) }) do
        add(model, { 0.5, 0.24, 0.6 }, { -1.8 + index * 0.6, 3.25, 1.45 }, color)
    end

    add(model, { 3.7, 0.7, 0.9 }, { 0, 3.45, 1.45 }, Color3.fromRGB(200, 230, 236), Material.Glass).Transparency = 0.7

    for _, x in ipairs({ -1, 1 }) do
        disc(model, 1, 0.12, { x, 0.06, -1 }, DARK_WOOD, Material.Wood)
        disc(model, 0.3, 1.5, { x, 0.85, -1 }, DARK_WOOD, Material.Wood)
        disc(model, 1.3, 0.25, { x, 1.65, -1 }, INDIGO, Material.Fabric)
        addSeat(model, x, -1, 180)
    end

    return model
end

---------------------------------------------------------------- chairs, only to look at

function Furniture.Armchair()
    local model = Instance.new("Model")
    local color = Color3.fromRGB(72, 132, 130)

    add(model, { 1.8, 0.9, 1.7 }, { 0, 0.85, 0 }, color, Material.Fabric)
    add(model, { 1.2, 0.35, 1.4 }, { 0, 1.45, -0.12 }, color:Lerp(WHITE, 0.2), Material.Fabric)
    add(model, { 1.8, 2, 0.45 }, { 0, 2.1, 0.66 }, color, Material.Fabric, { 8, 0, 0 })

    for _, x in ipairs({ -0.78, 0.78 }) do
        add(model, { 0.36, 1.5, 1.6 }, { x, 1.25, 0 }, color, Material.Fabric)
        add(model, { 0.16, 0.5, 0.16 }, { x, 0.25, -0.65 }, WOOD, Material.Wood)
        add(model, { 0.16, 0.5, 0.16 }, { x, 0.25, 0.65 }, WOOD, Material.Wood)
    end

    return model
end

function Furniture.Sofa()
    local model = Instance.new("Model")
    local color = Color3.fromRGB(216, 150, 72)

    add(model, { 3.8, 1, 1.7 }, { 0, 0.8, 0 }, color, Material.Fabric)
    add(model, { 3.8, 2, 0.5 }, { 0, 2, 0.65 }, color, Material.Fabric, { 8, 0, 0 })

    for _, x in ipairs({ -0.78, 0.78 }) do
        add(model, { 1.5, 0.35, 1.35 }, { x, 1.45, -0.12 }, color:Lerp(WHITE, 0.2), Material.Fabric)
    end

    for _, x in ipairs({ -1.75, 1.75 }) do
        add(model, { 0.4, 1.6, 1.7 }, { x, 1.2, 0 }, color, Material.Fabric)
        disc(model, 0.18, 0.35, { x, 0.18, -0.6 }, DARK_WOOD, Material.Wood)
        disc(model, 0.18, 0.35, { x, 0.18, 0.6 }, DARK_WOOD, Material.Wood)
    end

    add(model, { 0.9, 0.9, 0.3 }, { -1.05, 2, 0.2 }, Color3.fromRGB(80, 130, 180), Material.Fabric, { 14, 0, 12 })
    add(model, { 0.9, 0.9, 0.3 }, { 1.05, 2, 0.2 }, WHITE, Material.Fabric, { 14, 0, -12 })

    return model
end

function Furniture.RockingChair()
    local model = Instance.new("Model")

    add(model, { 1.5, 0.14, 1.4 }, { 0, 1.6, 0 }, WOOD, Material.Wood, { 5, 0, 0 })

    for _, x in ipairs({ -0.7, 0.7 }) do
        add(model, { 0.14, 0.14, 1.2 }, { x, 0.1, 0 }, DARK_WOOD, Material.Wood)
        add(model, { 0.14, 0.14, 0.5 }, { x, 0.2, -0.78 }, DARK_WOOD, Material.Wood, { 24, 0, 0 })
        add(model, { 0.14, 0.14, 0.5 }, { x, 0.2, 0.78 }, DARK_WOOD, Material.Wood, { -24, 0, 0 })
        add(model, { 0.14, 2.3, 0.14 }, { x, 1.25, -0.6 }, WOOD, Material.Wood)
        add(model, { 0.14, 3.9, 0.14 }, { x, 2.1, 0.66 }, WOOD, Material.Wood, { 8, 0, 0 })
        add(model, { 0.2, 0.12, 1.5 }, { x, 2.4, 0 }, WOOD, Material.Wood)
    end

    for index = -2, 2 do
        add(model, { 0.12, 2, 0.08 }, { index * 0.25, 2.8, 0.78 }, WOOD, Material.Wood, { 8, 0, 0 })
    end

    add(model, { 1.5, 0.35, 0.12 }, { 0, 3.9, 0.92 }, WOOD, Material.Wood, { 8, 0, 0 })
    add(model, { 1.2, 0.2, 1.1 }, { 0, 1.76, -0.05 }, Color3.fromRGB(196, 74, 70), Material.Fabric, { 5, 0, 0 })

    return model
end

---------------------------------------------------------------- lights

function Furniture.StreetLamp()
    local model = Instance.new("Model")
    local iron = Color3.fromRGB(44, 58, 56)

    disc(model, 1.2, 0.3, { 0, 0.15, 0 }, iron, Material.Metal)
    disc(model, 0.7, 0.7, { 0, 0.6, 0 }, iron, Material.Metal)
    disc(model, 0.24, 6.4, { 0, 3.9, 0 }, iron, Material.Metal)
    add(model, { 1.5, 0.12, 0.12 }, { 0, 6.3, 0 }, iron, Material.Metal)
    disc(model, 0.7, 0.14, { 0, 7.1, 0 }, iron, Material.Metal)

    local lamp = add(model, { 0.8, 1, 0.8 }, { 0, 7.65, 0 }, PAPER, Material.Neon)
    add(model, { 1.1, 0.14, 1.1 }, { 0, 8.2, 0 }, iron, Material.Metal)
    add(model, { 0.6, 0.3, 0.6 }, { 0, 8.4, 0 }, iron, Material.Metal)
    addLight(lamp, Color3.fromRGB(255, 220, 160), 18)

    return model
end

function Furniture.MoonLamp()
    local model = Instance.new("Model")

    disc(model, 1.3, 0.16, { 0, 0.08, 0 }, WOOD, Material.Wood)

    for index = 0, 2 do
        add(model, { 0.12, 2.6, 0.12 }, { math.cos(index * 2.1) * 0.45, 1.3, math.sin(index * 2.1) * 0.45 }, WOOD, Material.Wood)
    end

    local moon = ball(model, 1.8, { 0, 3.3, 0 }, Color3.fromRGB(255, 236, 190), Material.Neon)
    ball(model, 0.5, { 0.35, 3.7, -0.66 }, Color3.fromRGB(240, 212, 156), Material.Neon)
    ball(model, 0.4, { -0.4, 3.1, -0.68 }, Color3.fromRGB(240, 212, 156), Material.Neon)
    addLight(moon, Color3.fromRGB(255, 230, 180), 16)

    return model
end

-- Colorful paper lanterns on a line between two poles
function Furniture.PartyLights()
    local model = Instance.new("Model")
    local colors = { Color3.fromRGB(255, 120, 130), Color3.fromRGB(255, 206, 84), Color3.fromRGB(110, 200, 170), Color3.fromRGB(150, 140, 240) }

    for _, x in ipairs({ -1.85, 1.85 }) do
        disc(model, 0.9, 0.2, { x, 0.1, 0 }, STONE, Material.Slate)
        disc(model, 0.18, 7, { x, 3.5, 0 }, WOOD, Material.Wood)
    end

    for index, color in ipairs(colors) do
        local x = -2.05 + index * 0.82
        local y = 6 + math.abs(index - 2.5) * 0.35
        local lantern = ball(model, 0.76, { x, y - 0.4, 0 }, color, Material.Neon)

        add(model, { 0.9, 0.05, 0.05 }, { x, y + 0.08, 0 }, BLACK, nil, { 0, 0, (index - 2.5) * 13 })

        if index % 2 == 0 then
            addLight(lantern, color:Lerp(WHITE, 0.4), 12)
        end
    end

    return model
end

function Furniture.PaperLamp()
    local model = Instance.new("Model")

    add(model, { 1.5, 0.2, 1.5 }, { 0, 0.1, 0 }, DARK_WOOD, Material.Wood)

    local paper = add(model, { 1.1, 3, 1.1 }, { 0, 1.75, 0 }, PAPER, Material.Neon)
    add(model, { 1.5, 0.2, 1.5 }, { 0, 3.35, 0 }, DARK_WOOD, Material.Wood)

    for _, x in ipairs({ -0.6, 0.6 }) do
        for _, z in ipairs({ -0.6, 0.6 }) do
            add(model, { 0.14, 3.2, 0.14 }, { x, 1.75, z }, DARK_WOOD, Material.Wood)
        end
    end

    for _, y in ipairs({ 1.1, 2.4 }) do
        add(model, { 1.24, 0.08, 1.24 }, { 0, y, 0 }, DARK_WOOD, Material.Wood)
    end

    addLight(paper, Color3.fromRGB(255, 214, 150), 13)

    return model
end

function Furniture.StoneLantern()
    local model = Instance.new("Model")
    local grey = Color3.fromRGB(150, 152, 146)

    disc(model, 1.8, 0.4, { 0, 0.2, 0 }, grey, Material.Slate)
    disc(model, 0.8, 2, { 0, 1.4, 0 }, grey, Material.Slate)
    disc(model, 1.5, 0.35, { 0, 2.5, 0 }, grey, Material.Slate)

    local fire = add(model, { 0.8, 0.8, 0.8 }, { 0, 3.1, 0 }, Color3.fromRGB(255, 200, 110), Material.Neon)

    for _, x in ipairs({ -0.5, 0.5 }) do
        for _, z in ipairs({ -0.5, 0.5 }) do
            add(model, { 0.28, 0.9, 0.28 }, { x, 3.1, z }, grey, Material.Slate)
        end
    end

    add(model, { 1.95, 0.3, 1.95 }, { 0, 3.7, 0 }, grey, Material.Slate)
    add(model, { 1.4, 0.35, 1.4 }, { 0, 4, 0 }, grey, Material.Slate)
    ball(model, 0.6, { 0, 4.4, 0 }, grey, Material.Slate)
    add(model, { 1, 0.06, 0.5 }, { -0.3, 3.88, -0.6 }, LEAF, Material.Grass)
    addLight(fire, Color3.fromRGB(255, 190, 100), 13)

    return model
end

---------------------------------------------------------------- flowers

-- A pot, with what grows out of it at y = 1.3
local function pot(color)
    local model = Instance.new("Model")

    disc(model, 1.2, 0.3, { 0, 0.15, 0 }, color:Lerp(BLACK, 0.15))
    disc(model, 1.4, 0.9, { 0, 0.7, 0 }, color)
    disc(model, 1.6, 0.22, { 0, 1.2, 0 }, color:Lerp(WHITE, 0.15))
    disc(model, 1.35, 0.06, { 0, 1.32, 0 }, DARK_WOOD, Material.Ground)

    return model
end

function Furniture.RosePot()
    local model = pot(Color3.fromRGB(236, 236, 230))

    ball(model, 1.7, { 0, 2.1, 0 }, LEAF, Material.Grass)
    ball(model, 1.2, { 0.1, 2.9, 0.05 }, LEAF:Lerp(WHITE, 0.08), Material.Grass)

    for index = 0, 10 do
        local turn, height = index * 2.4, index / 10
        local reach = 0.86 - height * 0.4

        ball(model, 0.46, { math.cos(turn) * reach, 1.75 + height * 1.6, math.sin(turn) * reach },
            index % 3 == 0 and Color3.fromRGB(255, 150, 170) or Color3.fromRGB(214, 44, 66))
    end

    return model
end

function Furniture.Sunflowers()
    local model = pot(Color3.fromRGB(96, 150, 200))

    for index, flower in ipairs({ { -0.45, 3.4, -0.1 }, { 0.42, 3.9, 0.1 }, { 0.05, 2.7, -0.4 } }) do
        local x, y, z = flower[1], flower[2], flower[3]

        add(model, { 0.12, y - 1.3, 0.12 }, { x * 0.8, 1.3 + (y - 1.3) / 2, z }, LEAF, nil, { 0, 0, -x * 8 })
        add(model, { 0.6, 0.05, 0.3 }, { x + 0.2, y - 0.9, z }, LEAF, Material.Grass, { 0, index * 50, 20 })

        for petal = 0, 5 do
            add(model, { 1.05, 0.26, 0.06 }, { x, y, z - 0.06 }, GOLDEN, nil, { 0, 0, petal * 30 })
        end

        disc(model, 0.46, 0.14, { x, y, z - 0.1 }, DARK_WOOD).CFrame = CFrame.new(x, y, z - 0.12) * CFrame.Angles(0, math.rad(90), 0)
    end

    return model
end

-- Rows of flowers in a long planter. bloom(x, z, index) adds one.
local function planter(color, bloom)
    local model = Instance.new("Model")

    add(model, { 3.7, 1, 1.3 }, { 0, 0.5, 0 }, color)
    add(model, { 3.8, 0.16, 1.4 }, { 0, 0.98, 0 }, color:Lerp(WHITE, 0.2))
    add(model, { 3.4, 0.06, 1 }, { 0, 1.06, 0 }, DARK_WOOD, Material.Ground)

    for index = 0, 13 do
        bloom(model, -1.5 + index % 7 * 0.5, index < 7 and -0.25 or 0.25, index)
    end

    return model
end

function Furniture.Lavender()
    return planter(Color3.fromRGB(206, 200, 190), function(model, x, z, index)
        local height = 0.9 + index * 5 % 7 * 0.08

        add(model, { 0.06, height, 0.06 }, { x, 1.05 + height / 2, z }, LEAF:Lerp(WHITE, 0.3))
        add(model, { 0.2, 0.75, 0.2 }, { x, 1.05 + height + 0.25, z }, Color3.fromRGB(150, 112, 214), Material.Grass)
        add(model, { 0.13, 0.3, 0.13 }, { x, 1.05 + height + 0.7, z }, Color3.fromRGB(178, 146, 232), Material.Grass)
    end)
end

function Furniture.Tulips()
    local colors = { Color3.fromRGB(238, 74, 84), Color3.fromRGB(255, 200, 70), Color3.fromRGB(250, 150, 190) }

    return planter(Color3.fromRGB(120, 84, 60), function(model, x, z, index)
        local height = 0.8 + index * 3 % 5 * 0.08
        local color = colors[index % 3 + 1]

        add(model, { 0.08, height, 0.08 }, { x, 1.05 + height / 2, z }, LEAF)
        add(model, { 0.1, 0.7, 0.24 }, { x + 0.12, 1.35, z }, LEAF, Material.Grass, { 0, index * 40, -14 })
        ball(model, 0.4, { x, 1.1 + height, z }, color)
        add(model, { 0.3, 0.26, 0.3 }, { x, 1.24 + height, z }, color, nil, { 0, 45, 0 })
    end)
end

function Furniture.FlowerArch()
    local model = Instance.new("Model")
    local colors = { Color3.fromRGB(255, 176, 196), WHITE, Color3.fromRGB(240, 110, 140) }

    for _, x in ipairs({ -1.75, 1.75 }) do
        add(model, { 0.2, 6, 0.2 }, { x, 3, -0.4 }, WHITE, Material.Wood)
        add(model, { 0.2, 6, 0.2 }, { x, 3, 0.4 }, WHITE, Material.Wood)
    end

    for index = 0, 8 do
        local turn = math.rad(index * 22.5)
        add(model, { 0.9, 0.2, 1 }, { -math.cos(turn) * 1.75, 5.9 + math.sin(turn) * 1.5, 0 }, WHITE, Material.Wood, { 0, 0, 90 - index * 22.5 })
    end

    for index = 0, 24 do
        local along = index / 24
        local x, y

        if along < 0.3 then
            x, y = -1.75, along / 0.3 * 5.6 + 0.3
        elseif along > 0.7 then
            x, y = 1.75, (1 - along) / 0.3 * 5.6 + 0.3
        else
            local turn = (along - 0.3) / 0.4 * math.pi
            x, y = -math.cos(turn) * 1.75, 5.9 + math.sin(turn) * 1.55
        end

        ball(model, 0.62, { x, y, index % 2 * 0.5 - 0.25 }, LEAF:Lerp(WHITE, index % 3 * 0.1), Material.Grass)
        ball(model, 0.42, { x + (index % 3 - 1) * 0.12, y + 0.1, -0.52 }, colors[index % 3 + 1])
    end

    return model
end

function Furniture.CherryTree()
    local model = Instance.new("Model")
    local pink = Color3.fromRGB(255, 182, 206)

    disc(model, 3.4, 0.3, { 0, 0.15, 0 }, STONE, Material.Slate)
    disc(model, 3, 0.1, { 0, 0.32, 0 }, LEAF, Material.Grass)
    disc(model, 0.7, 3, { 0, 1.8, 0 }, DARK_WOOD, Material.Wood)
    add(model, { 0.4, 2.2, 0.4 }, { -0.7, 3.9, 0 }, DARK_WOOD, Material.Wood, { 0, 0, 38 })
    add(model, { 0.4, 2.2, 0.4 }, { 0.7, 4, 0.2 }, DARK_WOOD, Material.Wood, { 10, 0, -36 })

    for index, cloud in ipairs({ { 0, 6.3, 0, 3 }, { -1.3, 5.2, 0.1, 2.3 }, { 1.3, 5.3, 0.2, 2.3 }, { 0.1, 5.2, -1.1, 2.1 },
        { -0.1, 5.3, 1.2, 2.1 }, { -0.8, 6.6, -0.6, 1.6 }, { 0.9, 6.7, 0.5, 1.6 } }) do
        ball(model, cloud[4], { cloud[1], cloud[2], cloud[3] }, pink:Lerp(WHITE, index % 3 * 0.22), Material.Grass)
    end

    for index = 0, 9 do
        add(model, { 0.2, 0.04, 0.16 }, { math.cos(index * 2.4) * (0.6 + index * 0.1), 0.4, math.sin(index * 2.4) * (0.6 + index * 0.1) },
            pink, nil, { 0, index * 50, 0 })
    end

    return model
end

---------------------------------------------------------------- Japan

function Furniture.Torii()
    local model = Instance.new("Model")

    for _, x in ipairs({ -2.6, 2.6 }) do
        disc(model, 1, 0.6, { x, 0.3, 0 }, BLACK, Material.Slate)
        disc(model, 0.62, 7, { x, 3.6, 0 }, VERMILION, Material.Wood)
    end

    add(model, { 6.4, 0.5, 0.45 }, { 0, 5.6, 0 }, VERMILION, Material.Wood)
    add(model, { 7.2, 0.5, 0.6 }, { 0, 7.2, 0 }, VERMILION, Material.Wood)
    add(model, { 7.6, 0.3, 0.9 }, { 0, 7.6, 0 }, BLACK, Material.Wood)
    add(model, { 0.5, 1.2, 0.3 }, { 0, 6.4, 0 }, VERMILION, Material.Wood)
    add(model, { 0.9, 1.1, 0.2 }, { 0, 6.4, -0.25 }, BLACK, Material.Wood)
    add(model, { 0.6, 0.8, 0.06 }, { 0, 6.4, -0.36 }, GOLDEN)
    -- Rope with paper
    add(model, { 4.7, 0.2, 0.2 }, { 0, 5, 0 }, Color3.fromRGB(226, 206, 150), Material.Fabric)

    for index = -2, 2 do
        add(model, { 0.3, 0.5, 0.04 }, { index * 0.9, 4.7, 0 }, WHITE, Material.Fabric, { 0, 0, index % 2 == 0 and 8 or -8 })
    end

    return model
end

function Furniture.KoiPond()
    local model = Instance.new("Model")

    disc(model, 3.7, 0.3, { 0, 0.15, 0 }, Color3.fromRGB(60, 80, 84), Material.Slate)

    local water = disc(model, 3.2, 0.12, { 0, 0.34, 0 }, Color3.fromRGB(70, 160, 190), Material.Glass)
    water.Transparency = 0.25

    for index = 0, 13 do
        local turn = index * 0.4488
        ball(model, 0.7 + index * 7 % 5 * 0.07, { math.cos(turn) * 1.68, 0.3, math.sin(turn) * 1.68 },
            STONE:Lerp(BLACK, 0.2 + index % 3 * 0.12), Material.Slate)
    end

    for index, fish in ipairs({ { -0.6, 0.3, 30 }, { 0.5, -0.4, 160 }, { 0.3, 0.7, 260 } }) do
        local color = index == 2 and Color3.fromRGB(255, 214, 90) or Color3.fromRGB(250, 110, 50)
        add(model, { 0.9, 0.12, 0.3 }, { fish[1], 0.4, fish[2] }, WHITE, nil, { 0, fish[3], 0 })
        add(model, { 0.45, 0.13, 0.31 }, { fish[1], 0.4, fish[2] }, color, nil, { 0, fish[3], 0 })
    end

    disc(model, 0.7, 0.05, { -0.7, 0.43, -0.7 }, LEAF, Material.Grass)
    ball(model, 0.34, { -0.7, 0.55, -0.7 }, Color3.fromRGB(255, 170, 200))
    disc(model, 0.5, 0.05, { 1, 0.43, 0.5 }, LEAF, Material.Grass)
    -- Bamboo spout
    add(model, { 0.2, 1.8, 0.2 }, { -1.5, 0.9, 1.2 }, Color3.fromRGB(140, 170, 80), Material.Wood)
    add(model, { 0.18, 0.18, 1.3 }, { -1.35, 1.6, 0.75 }, Color3.fromRGB(150, 180, 90), Material.Wood, { -12, 0, 0 })

    return model
end

function Furniture.ZenGarden()
    local model = Instance.new("Model")
    local sand = Color3.fromRGB(236, 226, 204)

    add(model, { 3.8, 0.3, 3.8 }, { 0, 0.15, 0 }, sand, Material.Sand)

    for _, side in ipairs({ -1.85, 1.85 }) do
        add(model, { 3.9, 0.5, 0.2 }, { 0, 0.25, side }, DARK_WOOD, Material.Wood)
        add(model, { 0.2, 0.5, 3.9 }, { side, 0.25, 0 }, DARK_WOOD, Material.Wood)
    end

    for index = -5, 5 do
        add(model, { 3.5, 0.05, 0.1 }, { 0, 0.32, index * 0.32 }, sand:Lerp(DARK_WOOD, 0.18), Material.Sand)
    end

    for index = 1, 2 do
        disc(model, 1.5 + index * 0.4, 0.02 + (3 - index) * 0.02, { -0.7, 0.34, -0.5 }, index == 1 and sand or sand:Lerp(DARK_WOOD, 0.18), Material.Sand)
    end

    ball(model, 1.2, { -0.7, 0.6, -0.5 }, Color3.fromRGB(110, 112, 110), Material.Slate)
    ball(model, 0.7, { -0.1, 0.45, -0.8 }, Color3.fromRGB(134, 134, 130), Material.Slate)
    ball(model, 0.9, { 1, 0.5, 0.9 }, Color3.fromRGB(96, 98, 98), Material.Slate)
    ball(model, 0.8, { 1.3, 0.5, 0.4 }, LEAF, Material.Grass)
    -- Rake
    add(model, { 0.1, 0.1, 2 }, { -1.2, 0.5, 0.9 }, WOOD, Material.Wood, { 0, 24, 0 })
    add(model, { 0.8, 0.1, 0.1 }, { -0.8, 0.5, 1.7 }, WOOD, Material.Wood, { 0, 24, 0 })

    return model
end

function Furniture.Bamboo()
    local model = Instance.new("Model")
    local green = Color3.fromRGB(116, 168, 76)

    add(model, { 3.7, 0.9, 1.3 }, { 0, 0.45, 0 }, BLACK, Material.Slate)
    add(model, { 3.5, 0.1, 1.1 }, { 0, 0.9, 0 }, STONE, Material.Pebble)

    for index = 0, 6 do
        local x, z = -1.5 + index * 0.5, index % 2 * 0.5 - 0.25
        local height = 4.6 + index * 5 % 4 * 0.5

        disc(model, 0.24, height, { x, 0.9 + height / 2, z }, green:Lerp(WHITE, index % 3 * 0.08), Material.Wood)

        for ring = 1, 4 do
            disc(model, 0.3, 0.06, { x, 0.9 + ring * height / 5, z }, green:Lerp(BLACK, 0.25))
        end

        for leaf = 0, 3 do
            add(model, { 0.9, 0.04, 0.2 }, { x + (leaf % 2 - 0.5) * 0.6, height - leaf * 0.7 + 0.5, z }, green:Lerp(LEAF, 0.4),
                Material.Grass, { 0, leaf * 70 + index * 30, leaf % 2 == 0 and 24 or -24 })
        end
    end

    return model
end

-- A round doll that brings luck, on a stand
function Furniture.Daruma()
    local model = Instance.new("Model")

    add(model, { 1.8, 1.9, 1.5 }, { 0, 0.95, 0 }, DARK_WOOD, Material.Wood)
    add(model, { 1.3, 0.2, 1.2 }, { 0, 2, 0 }, INDIGO, Material.Fabric)
    ball(model, 1.7, { 0, 2.85, 0 }, VERMILION)
    ball(model, 1.15, { 0, 3, -0.36 }, Color3.fromRGB(250, 222, 196))

    for _, side in ipairs({ -1, 1 }) do
        ball(model, 0.34, { side * 0.25, 3.12, -0.84 }, WHITE)
        ball(model, 0.16, { side * 0.25, 3.12, -0.98 }, BLACK)
        add(model, { 0.4, 0.12, 0.1 }, { side * 0.27, 3.4, -0.78 }, BLACK, nil, { 0, 0, side * 16 })
        add(model, { 0.34, 0.08, 0.1 }, { side * 0.22, 2.82, -0.88 }, BLACK, nil, { 0, 0, side * -14 })
        add(model, { 0.1, 0.6, 0.1 }, { side * 0.5, 2.4, -0.62 }, GOLDEN, nil, { 20, 0, side * 20 })
    end

    return model
end

function Furniture.FoldingScreen()
    local model = Instance.new("Model")

    for index = 0, 3 do
        local turn = index % 2 == 0 and 24 or -24
        local x = -1.44 + index * 0.96

        add(model, { 1, 5, 0.08 }, { x, 2.6, 0 }, PAPER, Material.Fabric, { 0, turn, 0 })
        add(model, { 1.04, 0.16, 0.14 }, { x, 0.18, 0 }, DARK_WOOD, Material.Wood, { 0, turn, 0 })
        add(model, { 1.04, 0.16, 0.14 }, { x, 5.1, 0 }, DARK_WOOD, Material.Wood, { 0, turn, 0 })
        ball(model, 0.44, { x, 2.6 + index % 3 * 0.6, -0.06 }, Color3.fromRGB(255, 160, 190))
        ball(model, 0.32, { x + 0.14, 3.1 + index % 2 * 0.7, -0.08 }, Color3.fromRGB(255, 200, 216))
    end

    for index = 0, 4 do
        add(model, { 0.12, 5.1, 0.12 }, { -1.92 + index * 0.96, 2.62, index % 2 == 0 and 0.2 or -0.2 }, DARK_WOOD, Material.Wood)
    end

    add(model, { 3.4, 0.1, 0.06 }, { 0, 2.4, -0.12 }, WOOD, Material.Wood, { 0, 0, 9 })

    return model
end

function Furniture.SakeBarrels()
    local model = Instance.new("Model")
    local straw = Color3.fromRGB(232, 218, 176)

    add(model, { 3.8, 0.3, 1.8 }, { 0, 0.15, 0 }, DARK_WOOD, Material.Wood)

    for index, place in ipairs({ { -1, 1.1 }, { 1, 1.1 }, { 0, 2.8 } }) do
        local x, y = place[1], place[2]

        disc(model, 1.7, 1.6, { x, y, 0 }, straw, Material.Fabric)
        disc(model, 1.76, 0.12, { x, y + 0.55, 0 }, WOOD, Material.Fabric)
        disc(model, 1.76, 0.12, { x, y - 0.55, 0 }, WOOD, Material.Fabric)
        add(model, { 0.9, 0.8, 0.1 }, { x, y, -0.82 }, index == 3 and VERMILION or WHITE)
        add(model, { 0.4, 0.4, 0.06 }, { x, y, -0.88 }, index == 3 and WHITE or VERMILION, nil, { 0, 0, 45 })
    end

    return model
end

-- A paper umbrella
function Furniture.PaperUmbrella()
    local model = Instance.new("Model")

    disc(model, 1.4, 0.3, { 0, 0.15, 0 }, DARK_WOOD, Material.Wood)
    disc(model, 0.18, 6.6, { 0, 3.4, 0 }, DARK_WOOD, Material.Wood)

    for index = 0, 11 do
        local part = add(model, { 1.12, 0.06, 2.1 }, { 0, 0, 0 }, index % 4 == 3 and WHITE or VERMILION, Material.Fabric)
        part.CFrame = CFrame.new(0, 6.5, 0) * CFrame.Angles(0, math.rad(index * 30), 0)
            * CFrame.Angles(math.rad(-20), 0, 0) * CFrame.new(0, 0, -1.05)
    end

    ball(model, 0.34, { 0, 6.7, 0 }, BLACK)

    return model
end

---------------------------------------------------------------- walls

function Furniture.HalfWall()
    local model = Instance.new("Model")

    add(model, { 2, 3.4, 0.5 }, { 0, 1.7, 0 }, Color3.fromRGB(226, 216, 194))
    add(model, { 2, 0.4, 0.62 }, { 0, 0.2, 0 }, DARK_WOOD, Material.Wood)
    add(model, { 2, 0.2, 0.8 }, { 0, 3.5, 0 }, DARK_WOOD, Material.Wood)

    return model
end

---------------------------------------------------------------- deliveries

-- Open box with vegetables on top, resting on y = 0
function PartModels.DeliveryBox()
    local model = Instance.new("Model")
    local card = Color3.fromRGB(196, 150, 98)

    add(model, { 1.5, 0.9, 1.1 }, { 0, 0.45, 0 }, card)
    add(model, { 1.52, 0.14, 1.12 }, { 0, 0.5, 0 }, Color3.fromRGB(46, 150, 92))
    add(model, { 1.36, 0.04, 0.96 }, { 0, 0.9, 0 }, DARK_WOOD)

    for _, z in ipairs({ -0.72, 0.72 }) do
        add(model, { 1.5, 0.05, 0.4 }, { 0, 0.96, z }, card, nil, { z > 0 and 28 or -28, 0, 0 })
    end

    ball(model, 0.42, { -0.45, 1, 0.1 }, Color3.fromRGB(216, 48, 40))
    ball(model, 0.38, { -0.15, 0.98, -0.22 }, Color3.fromRGB(250, 190, 60))
    ball(model, 0.5, { 0.3, 1, 0.12 }, Color3.fromRGB(150, 206, 96))
    add(model, { 0.14, 0.7, 0.14 }, { 0.55, 1.2, -0.25 }, LEAF, nil, { 0, 0, -18 })
    add(model, { 0.14, 0.7, 0.14 }, { 0.4, 1.2, -0.3 }, LEAF, nil, { 0, 0, -6 })

    return model
end

-- The front is -Z, and y = 0 is the road. The first part is in the middle of everything.
function PartModels.Van()
    local model = Instance.new("Model")
    local green = Color3.fromRGB(46, 150, 92)
    local glass = Color3.fromRGB(70, 100, 120)

    add(model, { 1, 1, 1 }, { 0, 0, 0 }, BLACK).Transparency = 1
    add(model, { 5, 5, 8 }, { 0, 3.9, 1.8 }, WHITE) -- where the food is
    add(model, { 5.04, 0.8, 8.04 }, { 0, 2.6, 1.8 }, green)
    add(model, { 4.8, 2.2, 3.4 }, { 0, 2.5, -3.7 }, green)
    add(model, { 4.6, 2, 2.2 }, { 0, 4.4, -3.1 }, green)
    add(model, { 4.2, 1.8, 0.1 }, { 0, 4.4, -4.3 }, glass, Material.Glass, { -14, 0, 0 })
    add(model, { 4.66, 1.3, 1.5 }, { 0, 4.5, -3 }, glass, Material.Glass)
    add(model, { 5, 0.5, 0.4 }, { 0, 1.4, -5.4 }, BLACK)
    add(model, { 5, 0.5, 0.4 }, { 0, 1.4, 5.8 }, BLACK)

    for _, x in ipairs({ -1.8, 1.8 }) do
        add(model, { 0.8, 0.5, 0.1 }, { x, 2.4, -5.42 }, Color3.fromRGB(255, 240, 190), Material.Neon)
        add(model, { 0.5, 0.7, 0.1 }, { x * 1.2, 2.6, 5.84 }, Color3.fromRGB(230, 60, 50), Material.Neon)
    end

    for _, x in ipairs({ -2.35, 2.35 }) do
        for _, z in ipairs({ -3.6, 3.8 }) do
            add(model, { 0.7, 2, 2 }, { x, 1, z }, BLACK, nil, nil, Enum.PartType.Cylinder)
            add(model, { 0.74, 1, 1 }, { x, 1, z }, STEEL, Material.Metal, nil, Enum.PartType.Cylinder)
        end
    end

    for side, x in ipairs({ -2.53, 2.53 }) do
        local board = add(model, { 0.04, 2, 6.4 }, { x, 4.7, 1.8 }, WHITE)
        local gui = Instance.new("SurfaceGui")
        gui.Face = side == 1 and Enum.NormalId.Left or Enum.NormalId.Right
        gui.CanvasSize = Vector2.new(640, 200)
        gui.Parent = board

        local label = Instance.new("TextLabel")
        label.Size = UDim2.fromScale(1, 1)
        label.BackgroundTransparency = 1
        label.TextColor3 = green
        label.TextSize = 92
        label.Font = Enum.Font.FredokaOne
        label.Text = "FRESH FOOD"
        label.Parent = gui
    end

    return model
end

---------------------------------------------------------------- food
-- One portion of an ingredient, about 0.7 studs wide, resting on y = 0.

local function food(id, build)
    Food[id] = function()
        local model = Instance.new("Model")
        build(model)
        return model
    end
end

food("rice", function(m)
    disc(m, 0.75, 0.14, { 0, 0.07, 0 }, WHITE)
    disc(m, 0.58, 0.14, { 0, 0.2, 0 }, WHITE)
    disc(m, 0.36, 0.1, { 0, 0.31, 0 }, WHITE)
    for index = 1, 6 do
        add(m, { 0.14, 0.06, 0.06 },
            { math.cos(index) * 0.3, 0.16 + index % 3 * 0.06, math.sin(index) * 0.3 },
            STONE, nil, { 0, index * 60, 20 })
    end
end)

food("egg", function(m)
    disc(m, 0.85, 0.07, { 0, 0.05, 0 }, WHITE)
    disc(m, 0.5, 0.07, { 0.28, 0.05, 0.12 }, WHITE)
    ball(m, 0.34, { 0, 0.12, 0 }, Color3.fromRGB(250, 180, 50))
end)

food("noodle", function(m)
    for index = 1, 7 do
        add(m, { 0.8, 0.08, 0.08 }, { 0, 0.04 + index * 0.04, (index % 4 - 1.5) * 0.14 },
            Color3.fromRGB(238, 208, 130), nil, { 0, index * 47, 0 }, Enum.PartType.Cylinder)
    end
end)

food("flour", function(m) -- bread
    add(m, { 0.75, 0.22, 0.5 }, { 0, 0.11, 0 }, Color3.fromRGB(214, 164, 96))
    add(m, { 0.75, 0.42, 0.42 }, { 0, 0.22, 0 }, Color3.fromRGB(196, 138, 72), nil, nil, Enum.PartType.Cylinder)
end)

food("milk", function(m) -- cream
    disc(m, 0.6, 0.08, { 0, 0.04, 0 }, WHITE)
    disc(m, 0.4, 0.1, { 0, 0.12, 0 }, WHITE)
    ball(m, 0.24, { 0, 0.22, 0 }, WHITE)
end)

food("beef", function(m)
    local brown = Color3.fromRGB(112, 58, 42)
    add(m, { 0.75, 0.2, 0.5 }, { 0, 0.1, 0 }, brown)
    for _, x in ipairs({ -0.2, 0, 0.2 }) do
        add(m, { 0.05, 0.02, 0.5 }, { x, 0.21, 0 }, BLACK, nil, { 0, 20, 0 })
    end
end)

food("chicken", function(m)
    local golden = Color3.fromRGB(206, 142, 74)
    ball(m, 0.48, { -0.12, 0.22, 0 }, golden)
    ball(m, 0.34, { 0.1, 0.2, 0 }, golden)
    add(m, { 0.45, 0.1, 0.1 }, { 0.36, 0.2, 0 }, WHITE, nil, nil, Enum.PartType.Cylinder)
    ball(m, 0.15, { 0.58, 0.2, 0 }, WHITE)
end)

food("shrimp", function(m)
    for index = 0, 4 do
        local angle = math.rad(-30 + index * 50)
        ball(m, 0.27 - index * 0.03, { math.cos(angle) * 0.22, 0.13, math.sin(angle) * 0.22 },
            index % 2 == 0 and Color3.fromRGB(246, 140, 104) or Color3.fromRGB(250, 176, 146))
    end
end)

food("tomato", function(m)
    disc(m, 0.55, 0.1, { 0, 0.05, 0 }, Color3.fromRGB(214, 58, 45))
    disc(m, 0.42, 0.04, { 0, 0.1, 0 }, Color3.fromRGB(238, 112, 88))
end)

food("cheese", function(m)
    add(m, { 0.6, 0.06, 0.6 }, { 0, 0.05, 0 }, Color3.fromRGB(250, 196, 70), nil, { 0, 20, 0 })
    add(m, { 0.4, 0.06, 0.4 }, { 0.08, 0.11, 0.05 }, Color3.fromRGB(252, 212, 104), nil, { 0, 50, 0 })
end)

food("garlic", function(m)
    for index = 0, 2 do
        ball(m, 0.18, { math.cos(index * 2.1) * 0.14, 0.09, math.sin(index * 2.1) * 0.14 },
            Color3.fromRGB(240, 230, 200))
    end
end)

food("onion", function(m)
    disc(m, 0.55, 0.08, { 0, 0.04, 0 }, Color3.fromRGB(160, 84, 140))
    disc(m, 0.46, 0.1, { 0, 0.045, 0 }, WHITE)
    disc(m, 0.24, 0.11, { 0, 0.05, 0 }, Color3.fromRGB(196, 140, 184))
end)

food("chili", function(m)
    local red = Color3.fromRGB(204, 28, 28)
    add(m, { 0.4, 0.13, 0.13 }, { 0, 0.07, 0 }, red, nil, nil, Enum.PartType.Cylinder)
    add(m, { 0.26, 0.09, 0.09 }, { 0.28, 0.07, 0.05 }, red, nil, { 0, -25, 0 }, Enum.PartType.Cylinder)
    add(m, { 0.14, 0.05, 0.05 }, { -0.26, 0.07, 0 }, LEAF, nil, nil, Enum.PartType.Cylinder)
end)

food("basil", function(m)
    for index = 0, 2 do
        add(m, { 0.36, 0.04, 0.2 },
            { math.cos(index * 2.1) * 0.16, 0.06 + index * 0.03, math.sin(index * 2.1) * 0.16 },
            LEAF, nil, { 0, -index * 120, 12 })
    end
end)

food("water", function(m)
    disc(m, 0.7, 0.3, { 0, 0.15, 0 }, Color3.fromRGB(150, 205, 235), Material.Glass).Transparency = 0.35
end)

food("tea", function(m)
    disc(m, 0.7, 0.3, { 0, 0.15, 0 }, Color3.fromRGB(206, 104, 40))
end)

food("ice", function(m)
    for index = 0, 2 do
        add(m, { 0.26, 0.26, 0.26 }, { math.cos(index * 2.1) * 0.17, 0.14, math.sin(index * 2.1) * 0.17 },
            Color3.fromRGB(222, 240, 250), Material.Ice, { 10, index * 40, 15 })
    end
end)

food("lime", function(m)
    disc(m, 0.5, 0.09, { 0, 0.05, 0 }, Color3.fromRGB(92, 158, 62))
    disc(m, 0.4, 0.11, { 0, 0.05, 0 }, Color3.fromRGB(206, 226, 140))
end)

food("pork", function(m)
    local pink = Color3.fromRGB(214, 150, 118)
    disc(m, 0.8, 0.12, { 0, 0.06, 0 }, Color3.fromRGB(150, 84, 54))
    disc(m, 0.66, 0.14, { 0, 0.065, 0 }, pink)
    disc(m, 0.3, 0.15, { 0.05, 0.07, 0.05 }, Color3.fromRGB(246, 222, 200))
end)

food("seaweed", function(m)
    for index = -1, 1 do
        add(m, { 0.4, 0.6, 0.04 }, { index * 0.14, 0.32, index * 0.09 }, Color3.fromRGB(34, 62, 44), nil, { 8, index * 10, index * 6 })
    end
end)

food("coffee", function(m)
    disc(m, 0.7, 0.3, { 0, 0.15, 0 }, Color3.fromRGB(104, 62, 40))
end)

food("chocolate", function(m)
    disc(m, 0.7, 0.26, { 0, 0.13, 0 }, Color3.fromRGB(88, 50, 36))
    add(m, { 0.3, 0.1, 0.2 }, { 0.05, 0.3, 0 }, Color3.fromRGB(66, 36, 26), nil, { 0, 30, 0 })
end)

food("strawberry", function(m)
    local red = Color3.fromRGB(230, 50, 66)
    ball(m, 0.4, { -0.16, 0.2, 0 }, red)
    ball(m, 0.36, { 0.2, 0.18, 0.08 }, red)
    add(m, { 0.24, 0.05, 0.24 }, { -0.16, 0.4, 0 }, LEAF)
    add(m, { 0.22, 0.05, 0.22 }, { 0.2, 0.37, 0.08 }, LEAF)
end)

food("cake", function(m)
    local pink = Color3.fromRGB(250, 176, 192)
    add(m, { 0.5, 0.2, 0.7 }, { 0, 0.1, 0 }, Color3.fromRGB(244, 214, 150))
    add(m, { 0.51, 0.07, 0.71 }, { 0, 0.23, 0 }, pink)
    add(m, { 0.5, 0.18, 0.7 }, { 0, 0.35, 0 }, Color3.fromRGB(244, 214, 150))
    add(m, { 0.53, 0.1, 0.73 }, { 0, 0.48, 0 }, WHITE)
    ball(m, 0.2, { 0, 0.6, -0.15 }, Color3.fromRGB(226, 46, 60))
end)

food("pasta", function(m)
    for index = 1, 7 do
        add(m, { 0.8, 0.07, 0.07 }, { 0, 0.04 + index * 0.035, (index % 4 - 1.5) * 0.14 },
            Color3.fromRGB(250, 222, 120), nil, { 0, index * 47, 0 }, Enum.PartType.Cylinder)
    end
end)

local function addMushroom(m, x, z, size)
    disc(m, 0.2 * size, 0.3 * size, { x, 0.15 * size, z }, Color3.fromRGB(238, 226, 206))
    disc(m, 0.52 * size, 0.16 * size, { x, 0.34 * size, z }, Color3.fromRGB(168, 118, 80))
    disc(m, 0.34 * size, 0.1 * size, { x, 0.45 * size, z }, Color3.fromRGB(182, 132, 92))
end

food("mushroom", function(m)
    addMushroom(m, 0, 0, 1)
end)

food("potato", function(m) -- roasted pieces
    for index = 0, 2 do
        add(m, { 0.36, 0.28, 0.28 }, { math.cos(index * 2.1) * 0.22, 0.15, math.sin(index * 2.1) * 0.22 },
            index == 1 and Color3.fromRGB(214, 150, 62) or Color3.fromRGB(240, 190, 92), nil, { index * 12, index * 50, 10 })
    end
end)

food("lettuce", function(m)
    for index = 0, 3 do
        add(m, { 0.5, 0.05, 0.36 }, { math.cos(index * 1.6) * 0.16, 0.08 + index * 0.05, math.sin(index * 1.6) * 0.16 },
            index % 2 == 0 and Color3.fromRGB(134, 196, 84) or Color3.fromRGB(176, 220, 120), nil, { 14, index * 75, 16 })
    end
end)

food("corn", function(m)
    for index = 0, 7 do
        ball(m, 0.17, { math.cos(index * 2.4) * index * 0.045, 0.09, math.sin(index * 2.4) * index * 0.045 },
            index % 3 == 0 and Color3.fromRGB(255, 226, 110) or Color3.fromRGB(250, 204, 60))
    end
end)

food("beans", function(m)
    for index = 0, 6 do
        add(m, { 0.24, 0.14, 0.15 }, { math.cos(index * 2.4) * index * 0.055, 0.08, math.sin(index * 2.4) * index * 0.055 },
            index % 3 == 0 and Color3.fromRGB(150, 52, 48) or Color3.fromRGB(120, 38, 38), nil, { 0, index * 50, 0 }, Enum.PartType.Cylinder)
    end
end)

food("avocado", function(m) -- slices
    for index = -1, 1 do
        local z = index * 0.2
        add(m, { 0.62, 0.1, 0.16 }, { 0, 0.08, z }, Color3.fromRGB(70, 110, 50), nil, { 0, index * 10, 0 })
        add(m, { 0.54, 0.12, 0.13 }, { 0, 0.09, z }, Color3.fromRGB(206, 222, 120), nil, { 0, index * 10, 0 })
    end
end)

food("kimchi", function(m)
    for index = 0, 4 do
        add(m, { 0.4, 0.09, 0.26 }, { math.cos(index * 2.4) * 0.2, 0.06 + index * 0.05, math.sin(index * 2.4) * 0.2 },
            index % 2 == 0 and Color3.fromRGB(224, 84, 46) or Color3.fromRGB(246, 176, 110), nil, { index * 6, index * 55, 10 })
    end
end)

food("salmon", function(m)
    local orange = Color3.fromRGB(250, 138, 96)
    add(m, { 0.78, 0.18, 0.42 }, { 0, 0.09, 0 }, orange)
    for _, x in ipairs({ -0.26, -0.04, 0.18 }) do
        add(m, { 0.05, 0.02, 0.42 }, { x, 0.185, 0 }, Color3.fromRGB(255, 208, 180), nil, { 0, 24, 0 })
    end
end)

food("tortilla", function(m)
    disc(m, 0.9, 0.06, { 0, 0.03, 0 }, Color3.fromRGB(244, 212, 140))
    for index = 0, 4 do
        disc(m, 0.13, 0.02, { math.cos(index * 2.4) * 0.26, 0.065, math.sin(index * 2.4) * 0.26 }, Color3.fromRGB(206, 154, 84))
    end
end)

local BUN = Color3.fromRGB(220, 150, 72)

food("bun", function(m)
    disc(m, 0.8, 0.16, { 0, 0.08, 0 }, BUN)
    disc(m, 0.76, 0.06, { 0, 0.18, 0 }, Color3.fromRGB(250, 226, 170))
    disc(m, 0.8, 0.14, { 0, 0.28, 0 }, BUN)
    disc(m, 0.6, 0.12, { 0, 0.4, 0 }, BUN)
end)

food("cola", function(m)
    disc(m, 0.7, 0.3, { 0, 0.15, 0 }, Color3.fromRGB(66, 34, 28))
end)

---------------------------------------------------------------- raw ingredients
-- About 0.9 studs, resting on y = 0, seen from -Z.

local function raw(id, build)
    Raw[id] = function()
        local model = Instance.new("Model")
        build(model)
        return model
    end
end

local function bottle(m, liquid, cap)
    disc(m, 0.42, 0.62, { 0, 0.31, 0 }, liquid)
    disc(m, 0.3, 0.12, { 0, 0.67, 0 }, liquid)
    disc(m, 0.17, 0.18, { 0, 0.8, 0 }, liquid)
    disc(m, 0.2, 0.09, { 0, 0.91, 0 }, cap)
    disc(m, 0.435, 0.22, { 0, 0.32, 0 }, WHITE)
end

local function sack(m, color, label)
    add(m, { 0.66, 0.72, 0.42 }, { 0, 0.36, 0 }, color, Material.Fabric)
    add(m, { 0.54, 0.14, 0.3 }, { 0, 0.78, 0 }, color, Material.Fabric)
    add(m, { 0.4, 0.3, 0.02 }, { 0, 0.38, -0.215 }, label)
end

raw("flour", function(m)
    sack(m, Color3.fromRGB(226, 206, 168), Color3.fromRGB(180, 120, 60))
end)

raw("rice", function(m)
    sack(m, Color3.fromRGB(244, 242, 232), Color3.fromRGB(70, 130, 80))
end)

raw("egg", function(m)
    for index, spot in ipairs({ { -0.2, -0.1 }, { 0.2, -0.12 }, { 0, 0.18 } }) do
        local shell = index == 2 and Color3.fromRGB(240, 214, 182) or Color3.fromRGB(226, 184, 144)
        ball(m, 0.38, { spot[1], 0.19, spot[2] }, shell)
        ball(m, 0.31, { spot[1], 0.29, spot[2] }, shell)
    end
end)

raw("milk", function(m)
    add(m, { 0.46, 0.64, 0.46 }, { 0, 0.32, 0 }, WHITE)
    add(m, { 0.47, 0.2, 0.47 }, { 0, 0.28, 0 }, Color3.fromRGB(70, 130, 200))
    add(m, { 0.44, 0.33, 0.33 }, { 0, 0.64, 0 }, WHITE, nil, { 45, 0, 0 })
    add(m, { 0.46, 0.12, 0.05 }, { 0, 0.93, 0 }, WHITE)
end)

raw("beef", function(m)
    add(m, { 0.86, 0.22, 0.56 }, { 0, 0.12, 0 }, Color3.fromRGB(176, 46, 48))
    add(m, { 0.9, 0.18, 0.12 }, { 0, 0.12, 0.28 }, Color3.fromRGB(246, 226, 208))
    for _, x in ipairs({ -0.24, 0.02, 0.27 }) do
        add(m, { 0.05, 0.02, 0.36 }, { x, 0.235, -0.05 }, Color3.fromRGB(240, 196, 186), nil, { 0, 28, 0 })
    end
end)

raw("chicken", function(m)
    local skin = Color3.fromRGB(244, 196, 172)
    ball(m, 0.56, { -0.16, 0.28, 0 }, skin)
    ball(m, 0.42, { 0.08, 0.26, 0 }, skin)
    add(m, { 0.46, 0.13, 0.13 }, { 0.36, 0.25, 0 }, WHITE, nil, nil, Enum.PartType.Cylinder)
    ball(m, 0.17, { 0.58, 0.29, 0 }, WHITE)
    ball(m, 0.17, { 0.58, 0.19, 0 }, WHITE)
end)

raw("shrimp", function(m)
    for index = 0, 5 do
        local angle = math.rad(-40 + index * 44)
        ball(m, 0.36 - index * 0.035, { math.cos(angle) * 0.29, 0.18, math.sin(angle) * 0.29 },
            index % 2 == 0 and Color3.fromRGB(232, 140, 112) or Color3.fromRGB(246, 178, 150))
    end
    add(m, { 0.2, 0.05, 0.24 }, { -0.29, 0.14, -0.06 }, Color3.fromRGB(214, 92, 66), nil, { 0, 40, 0 })
end)

raw("tomato", function(m)
    ball(m, 0.72, { 0, 0.36, 0 }, Color3.fromRGB(216, 48, 40))
    for index = 0, 2 do
        add(m, { 0.36, 0.03, 0.09 }, { 0, 0.72, 0 }, LEAF, nil, { 0, index * 60, 0 })
    end
    disc(m, 0.07, 0.14, { 0, 0.77, 0 }, LEAF)
end)

raw("cheese", function(m)
    local yellow = Color3.fromRGB(250, 196, 70)
    add(m, { 0.8, 0.42, 0.5 }, { 0, 0.21, 0 }, yellow)
    for _, hole in ipairs({ { -0.22, 0.28, 0.13 }, { 0.05, 0.14, 0.1 }, { 0.24, 0.29, 0.15 } }) do
        add(m, { 0.02, hole[3], hole[3] }, { hole[1], hole[2], -0.25 }, Color3.fromRGB(222, 156, 40),
            nil, { 0, 90, 0 }, Enum.PartType.Cylinder)
    end
end)

raw("noodle", function(m)
    for index = 0, 10 do
        add(m, { 0.84, 0.09, 0.09 }, { 0, 0.09 + index % 3 * 0.08, (index % 4 - 1.5) * 0.1 },
            Color3.fromRGB(240, 214, 140), nil, { 0, index % 3 * 3 - 3, 0 }, Enum.PartType.Cylinder)
    end
    add(m, { 0.14, 0.36, 0.5 }, { 0, 0.18, 0 }, Color3.fromRGB(200, 60, 50))
end)

raw("garlic", function(m)
    for index = 0, 4 do
        ball(m, 0.36, { math.cos(index * 1.257) * 0.14, 0.19, math.sin(index * 1.257) * 0.14 },
            Color3.fromRGB(244, 236, 222))
    end
    disc(m, 0.1, 0.34, { 0, 0.48, 0 }, Color3.fromRGB(226, 212, 186))
end)

raw("onion", function(m)
    ball(m, 0.68, { 0, 0.34, 0 }, Color3.fromRGB(150, 70, 126))
    ball(m, 0.36, { 0, 0.58, 0 }, Color3.fromRGB(166, 92, 142))
    disc(m, 0.08, 0.16, { 0, 0.8, 0 }, Color3.fromRGB(196, 160, 110))
end)

raw("chili", function(m)
    for index, spot in ipairs({ { -0.16, 12 }, { 0.04, -8 }, { 0.24, 20 } }) do
        local red = index == 2 and Color3.fromRGB(226, 48, 34) or Color3.fromRGB(196, 26, 26)
        add(m, { 0.56, 0.16, 0.16 }, { 0, 0.09, spot[1] }, red, nil, { 0, spot[2], 0 }, Enum.PartType.Cylinder)
        ball(m, 0.16, { -0.28, 0.09, spot[1] + math.rad(spot[2]) * 0.28 }, red)
        ball(m, 0.12, { 0.3, 0.09, spot[1] - math.rad(spot[2]) * 0.3 }, LEAF)
    end
end)

raw("basil", function(m)
    disc(m, 0.07, 0.5, { 0, 0.25, 0 }, Color3.fromRGB(96, 142, 70))
    for index = 0, 7 do
        local height = 0.32 + index * 0.06
        add(m, { 0.42, 0.05, 0.3 },
            { math.cos(index * 2.4) * 0.2, height, math.sin(index * 2.4) * 0.2 },
            LEAF:Lerp(WHITE, index % 3 * 0.07), nil, { 0, -math.deg(index * 2.4), 22 })
    end
end)

raw("water", function(m)
    bottle(m, Color3.fromRGB(150, 205, 236), Color3.fromRGB(50, 110, 190))
end)

raw("tea", function(m)
    bottle(m, Color3.fromRGB(206, 104, 40), Color3.fromRGB(200, 60, 50))
end)

raw("ice", function(m)
    for index, spot in ipairs({ { -0.2, 0.17, 0 }, { 0.2, 0.17, 0.06 }, { 0, 0.17, 0.36 }, { 0.02, 0.48, 0.08 } }) do
        add(m, { 0.34, 0.34, 0.34 }, spot, Color3.fromRGB(206, 232, 246), Material.Ice, { 0, index * 25, 0 })
    end
end)

raw("lime", function(m)
    ball(m, 0.6, { 0, 0.3, 0 }, Color3.fromRGB(96, 164, 60))
    ball(m, 0.18, { 0.27, 0.3, 0 }, Color3.fromRGB(126, 186, 80))
    disc(m, 0.44, 0.08, { 0.1, 0.04, -0.42 }, Color3.fromRGB(206, 226, 140))
    disc(m, 0.5, 0.06, { 0.1, 0.03, -0.42 }, Color3.fromRGB(92, 158, 62))
end)

raw("pork", function(m)
    add(m, { 0.86, 0.34, 0.56 }, { 0, 0.18, 0 }, Color3.fromRGB(240, 150, 146))
    add(m, { 0.87, 0.07, 0.57 }, { 0, 0.14, 0 }, Color3.fromRGB(252, 226, 216))
    add(m, { 0.87, 0.08, 0.57 }, { 0, 0.35, 0 }, Color3.fromRGB(250, 214, 200))
end)

raw("seaweed", function(m)
    for index = 0, 5 do
        add(m, { 0.86, 0.04, 0.6 }, { 0, 0.05 + index * 0.05, 0 },
            index % 2 == 0 and Color3.fromRGB(30, 56, 42) or Color3.fromRGB(48, 84, 58), nil, { 0, index * 3, 0 })
    end
    add(m, { 0.2, 0.36, 0.64 }, { 0, 0.18, 0 }, Color3.fromRGB(226, 60, 50))
end)

raw("coffee", function(m)
    sack(m, Color3.fromRGB(120, 76, 50), Color3.fromRGB(246, 220, 180))
    for index = 0, 2 do
        ball(m, 0.17, { -0.2 + index * 0.2, 0.09, -0.4 }, Color3.fromRGB(74, 42, 28))
    end
end)

raw("chocolate", function(m)
    local dark = Color3.fromRGB(92, 52, 36)
    add(m, { 0.86, 0.12, 0.6 }, { 0, 0.08, 0 }, dark)
    for x = -1, 1 do
        for z = 0, 1 do
            add(m, { 0.24, 0.08, 0.24 }, { x * 0.28, 0.17, z * 0.28 - 0.14 }, dark:Lerp(WHITE, 0.1))
        end
    end
    add(m, { 0.3, 0.2, 0.64 }, { 0.32, 0.12, 0 }, Color3.fromRGB(226, 60, 70))
end)

raw("strawberry", function(m)
    local red = Color3.fromRGB(230, 44, 62)
    ball(m, 0.58, { 0, 0.44, 0 }, red)
    ball(m, 0.42, { 0, 0.26, 0 }, red)
    for index = 0, 2 do
        add(m, { 0.5, 0.05, 0.14 }, { 0, 0.72, 0 }, LEAF, nil, { 0, index * 60, 0 })
    end
    for index = 0, 5 do
        ball(m, 0.05, { math.cos(index * 1.05) * 0.24, 0.36 + index % 2 * 0.16, math.sin(index * 1.05) * 0.24 },
            Color3.fromRGB(255, 226, 140))
    end
end)

raw("pasta", function(m)
    for index = 0, 12 do
        disc(m, 0.07, 0.86, { math.cos(index * 2.4) * index * 0.014, 0.43, math.sin(index * 2.4) * index * 0.014 },
            index % 3 == 0 and Color3.fromRGB(236, 200, 96) or Color3.fromRGB(250, 222, 120))
    end
    disc(m, 0.46, 0.2, { 0, 0.4, 0 }, Color3.fromRGB(46, 110, 70))
end)

raw("mushroom", function(m)
    addMushroom(m, -0.16, 0, 1.35)
    addMushroom(m, 0.28, -0.14, 0.95)
end)

raw("potato", function(m)
    local skin = Color3.fromRGB(196, 150, 92)
    ball(m, 0.5, { -0.18, 0.25, 0 }, skin)
    ball(m, 0.44, { -0.02, 0.24, 0.02 }, skin)
    ball(m, 0.4, { 0.26, 0.2, -0.16 }, Color3.fromRGB(208, 164, 104))
    for _, spot in ipairs({ { -0.3, 0.34, -0.2 }, { -0.1, 0.4, -0.18 }, { 0.26, 0.28, -0.34 } }) do
        ball(m, 0.06, spot, Color3.fromRGB(140, 100, 60))
    end
end)

raw("lettuce", function(m)
    ball(m, 0.62, { 0, 0.32, 0 }, Color3.fromRGB(176, 220, 120))
    for index = 0, 7 do
        add(m, { 0.4, 0.5, 0.06 }, { math.cos(index * 0.785) * 0.3, 0.3 + index % 2 * 0.08, math.sin(index * 0.785) * 0.3 },
            index % 2 == 0 and Color3.fromRGB(122, 188, 76) or Color3.fromRGB(150, 206, 96), nil, { 0, 90 - index * 45, 0 })
    end
end)

raw("corn", function(m)
    add(m, { 0.8, 0.32, 0.32 }, { 0, 0.18, 0 }, Color3.fromRGB(250, 204, 60), nil, nil, Enum.PartType.Cylinder)
    for index = 0, 6 do
        add(m, { 0.03, 0.335, 0.335 }, { -0.36 + index * 0.12, 0.18, 0 }, Color3.fromRGB(226, 172, 40), nil, nil, Enum.PartType.Cylinder)
    end
    for _, z in ipairs({ -0.12, 0.12 }) do
        add(m, { 0.5, 0.26, 0.1 }, { 0.3, 0.16, z }, LEAF, nil, { 0, z * 150, 0 })
    end
end)

local function can(m, color, label)
    disc(m, 0.52, 0.7, { 0, 0.35, 0 }, color)
    disc(m, 0.54, 0.04, { 0, 0.02, 0 }, STEEL, Material.Metal)
    disc(m, 0.54, 0.04, { 0, 0.7, 0 }, STEEL, Material.Metal)
    disc(m, 0.53, 0.3, { 0, 0.35, 0 }, label)
end

raw("beans", function(m)
    can(m, Color3.fromRGB(120, 38, 38), Color3.fromRGB(246, 230, 196))
end)

raw("avocado", function(m)
    ball(m, 0.5, { -0.2, 0.25, 0.06 }, Color3.fromRGB(62, 92, 48))
    ball(m, 0.34, { -0.2, 0.5, 0.06 }, Color3.fromRGB(66, 98, 50))
    disc(m, 0.5, 0.2, { 0.28, 0.1, -0.12 }, Color3.fromRGB(70, 110, 50))
    disc(m, 0.42, 0.22, { 0.28, 0.1, -0.12 }, Color3.fromRGB(214, 226, 126))
    ball(m, 0.22, { 0.28, 0.2, -0.12 }, Color3.fromRGB(134, 84, 48))
end)

raw("kimchi", function(m)
    disc(m, 0.66, 0.5, { 0, 0.25, 0 }, Color3.fromRGB(110, 62, 44))
    disc(m, 0.54, 0.12, { 0, 0.52, 0 }, Color3.fromRGB(126, 74, 52))
    for index = 0, 3 do
        add(m, { 0.3, 0.1, 0.2 }, { math.cos(index * 1.6) * 0.12, 0.61, math.sin(index * 1.6) * 0.12 },
            index % 2 == 0 and Color3.fromRGB(224, 84, 46) or Color3.fromRGB(246, 176, 110), nil, { 10, index * 60, 8 })
    end
end)

raw("salmon", function(m)
    add(m, { 0.9, 0.28, 0.5 }, { 0, 0.18, 0 }, Color3.fromRGB(250, 138, 96))
    add(m, { 0.91, 0.06, 0.51 }, { 0, 0.03, 0 }, Color3.fromRGB(150, 160, 170))
    for _, x in ipairs({ -0.3, -0.1, 0.1, 0.3 }) do
        add(m, { 0.05, 0.02, 0.5 }, { x, 0.325, 0 }, Color3.fromRGB(255, 208, 180), nil, { 0, 20, 0 })
    end
end)

raw("tortilla", function(m)
    for index = 0, 4 do
        disc(m, 0.86 - index % 2 * 0.04, 0.07, { index % 3 * 0.03, 0.04 + index * 0.075, 0 },
            index % 2 == 0 and Color3.fromRGB(244, 212, 140) or Color3.fromRGB(230, 190, 112))
    end
end)

raw("bun", function(m)
    disc(m, 0.84, 0.18, { 0, 0.09, 0 }, BUN)
    disc(m, 0.8, 0.06, { 0, 0.21, 0 }, Color3.fromRGB(250, 226, 170))
    disc(m, 0.84, 0.18, { 0, 0.33, 0 }, BUN)
    disc(m, 0.66, 0.12, { 0, 0.48, 0 }, BUN)
    for index = 0, 6 do
        add(m, { 0.07, 0.03, 0.04 }, { math.cos(index * 2.4) * index * 0.04, 0.55, math.sin(index * 2.4) * index * 0.04 }, WHITE, nil, { 0, index * 50, 0 })
    end
end)

raw("cola", function(m)
    can(m, Color3.fromRGB(200, 44, 44), WHITE)
end)

-- A slice of cake looks the same before and after.
Raw.cake = Food.cake

---------------------------------------------------------------- finished dishes
-- Bigger and nicer than Food, resting on y = 0. The rest of a dish lies on or around them.

local function served(id, build)
    PartModels.Served[id] = function()
        local model = Instance.new("Model")
        build(model)
        return model
    end
end

served("rice", function(m)
    local mound = add(m, { 1.3, 0.9, 1.3 }, { 0, 0.06, 0 }, WHITE)
    local mesh = Instance.new("SpecialMesh")
    mesh.MeshType = Enum.MeshType.Sphere
    mesh.Parent = mound

    for index = 1, 18 do
        local turn, up = index * 2.4, index / 19
        local out = math.sqrt(1 - up * up)
        add(m, { 0.15, 0.06, 0.06 },
            { math.cos(turn) * out * 0.65, 0.06 + up * 0.45, math.sin(turn) * out * 0.65 },
            index % 3 == 0 and STONE or WHITE, nil, { index * 50, index * 70, 0 })
    end
end)

served("noodle", function(m)
    for index = 1, 26 do
        local turn = index * 2.4
        local out = 0.62 - index * 0.02
        add(m, { 1.5 * math.sqrt(0.75 - out * out), 0.06, 0.06 },
            { math.cos(turn) * out, 0.05 + index * 0.01, math.sin(turn) * out },
            index % 3 == 0 and Color3.fromRGB(226, 188, 104) or Color3.fromRGB(242, 212, 136),
            nil, { 0, 90 - math.deg(turn) + index % 3 * 12, 0 }, Enum.PartType.Cylinder)
    end
end)

served("toast", function(m)
    add(m, { 1.2, 0.16, 1.1 }, { 0, 0.08, 0 }, Color3.fromRGB(164, 104, 52))
    add(m, { 1.04, 0.18, 0.94 }, { 0, 0.08, 0 }, Color3.fromRGB(236, 196, 130))
end)

served("dough", function(m)
    ball(m, 0.8, { 0, 0.34, 0 }, Color3.fromRGB(250, 232, 196))
end)

served("pancakes", function(m)
    for index = 0, 2 do
        disc(m, 1.36, 0.14, { index % 2 * 0.05, 0.07 + index * 0.15, 0 }, Color3.fromRGB(244, 208, 140))
        disc(m, 1.26, 0.15, { index % 2 * 0.05, 0.075 + index * 0.15, 0 }, Color3.fromRGB(204, 134, 62))
    end

    disc(m, 0.8, 0.03, { 0, 0.46, 0 }, Color3.fromRGB(140, 74, 26)) -- syrup
    add(m, { 0.3, 0.12, 0.3 }, { 0, 0.52, 0 }, Color3.fromRGB(252, 226, 120), nil, { 0, 25, 0 })
end)

served("pizza", function(m) -- crust, sauce and cheese
    disc(m, 2, 0.12, { 0, 0.06, 0 }, Color3.fromRGB(222, 164, 88))
    disc(m, 1.76, 0.14, { 0, 0.07, 0 }, Color3.fromRGB(204, 66, 40))
    disc(m, 1.62, 0.16, { 0, 0.08, 0 }, Color3.fromRGB(252, 214, 110))
    for index = 0, 7 do
        disc(m, 0.26, 0.17, { math.cos(index * 2.4) * index * 0.095, 0.085, math.sin(index * 2.4) * index * 0.095 }, Color3.fromRGB(255, 236, 170))
    end
    for index = 0, 3 do -- the cuts
        add(m, { 1.98, 0.02, 0.03 }, { 0, 0.165, 0 }, Color3.fromRGB(176, 110, 56), nil, { 0, index * 45, 0 })
    end
end)

served("fries", function(m)
    for index = 0, 21 do
        local turn = index * 2.4
        add(m, { 0.9, 0.13, 0.13 }, { math.cos(turn) * index * 0.024, 0.08 + (21 - index) * 0.026, math.sin(turn) * index * 0.024 },
            index % 3 == 0 and Color3.fromRGB(232, 172, 70) or Color3.fromRGB(250, 206, 96), nil, { 0, index * 67, index % 5 * 5 - 10 })
    end
end)

served("steak", function(m)
    add(m, { 1.3, 0.24, 0.8 }, { 0, 0.12, 0 }, Color3.fromRGB(116, 62, 44))
    add(m, { 0.9, 0.22, 1 }, { 0.1, 0.12, 0 }, Color3.fromRGB(116, 62, 44))
    for _, x in ipairs({ -0.4, -0.1, 0.2, 0.5 }) do
        add(m, { 0.07, 0.02, 0.78 }, { x, 0.245, 0 }, BLACK, nil, { 0, 28, 0 })
    end
end)

served("fillet", function(m) -- of salmon
    add(m, { 1.4, 0.26, 0.66 }, { 0, 0.13, 0 }, Color3.fromRGB(244, 140, 96))
    add(m, { 1.41, 0.05, 0.67 }, { 0, 0.025, 0 }, Color3.fromRGB(140, 146, 156))
    for _, x in ipairs({ -0.5, -0.25, 0, 0.25, 0.5 }) do
        add(m, { 0.06, 0.02, 0.66 }, { x, 0.265, 0 }, Color3.fromRGB(196, 92, 52), nil, { 0, 24, 0 })
    end
end)

served("sushi", function(m) -- rice with fish and a band of seaweed
    for index = 0, 3 do
        local x, z = index % 2 * 0.72 - 0.36, math.floor(index / 2) * 0.96 - 0.48
        add(m, { 0.44, 0.24, 0.72 }, { x, 0.12, z }, WHITE)
        add(m, { 0.5, 0.12, 0.8 }, { x, 0.3, z }, Color3.fromRGB(250, 138, 96))
        for _, offset in ipairs({ -0.24, 0.02, 0.26 }) do
            add(m, { 0.5, 0.02, 0.05 }, { x, 0.365, z + offset }, Color3.fromRGB(255, 208, 180), nil, { 0, 14, 0 })
        end
        add(m, { 0.52, 0.37, 0.16 }, { x, 0.19, z }, Color3.fromRGB(34, 62, 44))
    end
end)

served("riceRolls", function(m)
    for index = 0, 5 do
        local x, z = (index % 3 - 1) * 0.6, math.floor(index / 3) * 0.7 - 0.35
        disc(m, 0.56, 0.32, { x, 0.16, z }, Color3.fromRGB(34, 62, 44))
        disc(m, 0.48, 0.34, { x, 0.16, z }, WHITE)
        disc(m, 0.2, 0.35, { x, 0.16, z }, index % 2 == 0 and Color3.fromRGB(150, 84, 54) or Color3.fromRGB(250, 190, 70))
    end
end)

-- An open shell along X. The filling goes in at the top, see DishModel.
served("taco", function(m)
    local shell = Color3.fromRGB(240, 192, 100)

    for _, side in ipairs({ -1, 1 }) do
        for index = -4, 4 do -- half a circle of small strips
            local height = 0.64 * math.sqrt(1 - (index / 4.8) ^ 2)
            add(m, { 0.145, height, 0.05 }, { index * 0.14, height / 2 + 0.03, side * 0.14 }, index % 3 == 0 and shell:Lerp(BRASS, 0.3) or shell, nil, { side * 14, 0, 0 })
        end
    end

    add(m, { 1.1, 0.08, 0.16 }, { 0, 0.05, 0 }, shell)
end)

served("burrito", function(m)
    local wrap = Color3.fromRGB(244, 218, 160)

    for _, side in ipairs({ -1, 1 }) do
        add(m, { 1, 0.54, 0.54 }, { side * 0.12, 0.27, side * 0.36 }, wrap, nil, { 0, 12, 0 }, Enum.PartType.Cylinder)
        add(m, { 1.03, 0.4, 0.4 }, { side * 0.12, 0.27, side * 0.36 }, Color3.fromRGB(150, 74, 46), nil, { 0, 12, 0 }, Enum.PartType.Cylinder)
        add(m, { 1.05, 0.16, 0.16 }, { side * 0.12, 0.3, side * 0.4 }, WHITE, nil, { 0, 12, 0 }, Enum.PartType.Cylinder)
        add(m, { 0.06, 0.56, 0.56 }, { side * 0.12 + 0.2, 0.27, side * 0.36 - 0.05 }, Color3.fromRGB(206, 154, 84), nil, { 0, 12, 0 }, Enum.PartType.Cylinder)
    end
end)

-- One layer of a burger, 0.14 high. The colors are for the kinds of food that go on one.
local LAYERS = {
    beef = Color3.fromRGB(104, 56, 40), chicken = Color3.fromRGB(216, 150, 76), pork = Color3.fromRGB(190, 80, 62),
    cheese = Color3.fromRGB(252, 196, 64), tomato = Color3.fromRGB(218, 60, 46), onion = Color3.fromRGB(240, 226, 240),
    lettuce = Color3.fromRGB(134, 200, 84),
}

function PartModels.GetBurgerLayer(id)
    local model = Instance.new("Model")
    local color = LAYERS[id] or LAYERS.lettuce

    if id == "cheese" or id == "lettuce" then
        add(model, { 1.16, 0.08, 1.16 }, { 0, 0.07, 0 }, color, nil, { 0, 45, 0 })
        add(model, { 1.12, 0.08, 1.12 }, { 0, 0.05, 0 }, color, nil, { 0, id == "lettuce" and 12 or 45, 0 })
    else
        disc(model, (id == "beef" or id == "chicken") and 1.32 or 1.2, (id == "beef" or id == "chicken") and 0.2 or 0.12, { 0, 0.07, 0 }, color)
    end

    return CozyModels.Dress(model, "Layer_" .. (LAYERS[id] and id or "lettuce"))
end

served("bunBottom", function(m)
    disc(m, 1.3, 0.2, { 0, 0.1, 0 }, BUN)
    disc(m, 1.24, 0.04, { 0, 0.21, 0 }, Color3.fromRGB(250, 226, 170))
end)

served("bunTop", function(m)
    disc(m, 1.32, 0.14, { 0, 0.07, 0 }, BUN)

    local dome = add(m, { 1.32, 0.72, 1.32 }, { 0, 0.13, 0 }, BUN)
    local mesh = Instance.new("SpecialMesh")
    mesh.MeshType = Enum.MeshType.Sphere
    mesh.Parent = dome

    for index = 1, 12 do
        local turn, out = index * 2.4, math.sqrt(index / 13) * 0.5
        add(m, { 0.1, 0.03, 0.05 }, { math.cos(turn) * out, 0.13 + 0.36 * math.sqrt(1 - (out / 0.66) ^ 2), math.sin(turn) * out },
            Color3.fromRGB(250, 236, 200), nil, { 0, index * 50, 0 })
    end
end)

served("boiledEgg", function(m)
    for _, x in ipairs({ -0.24, 0.24 }) do
        disc(m, 0.44, 0.2, { x, 0.1, 0 }, WHITE)
        disc(m, 0.26, 0.22, { x, 0.1, 0 }, Color3.fromRGB(246, 156, 40))
    end
end)

served("chicken", function(m) -- cut meat, no bones
    for index = 0, 3 do
        add(m, { 0.36, 0.2, 0.24 },
            { math.cos(index * 1.6) * 0.22, 0.11 + index % 2 * 0.05, math.sin(index * 1.6) * 0.22 },
            index % 2 == 0 and Color3.fromRGB(206, 142, 74) or Color3.fromRGB(226, 176, 112),
            nil, { index * 7, index * 50, 8 })
    end
end)

---------------------------------------------------------------- dishware, resting on y = 0

-- A round wall of small blocks, from the radius and height at the bottom to those at the top
local function ring(parent, count, from, to, color)
    local out, up = to[1] - from[1], to[2] - from[2]
    local length = math.sqrt(out * out + up * up)

    for index = 1, count do
        local turn = index * 2 * math.pi / count
        local middle = (from[1] + to[1]) / 2
        local part = add(parent, { length + 0.05, 0.07, 2 * to[1] * math.tan(math.pi / count) + 0.01 },
            { 0, 0, 0 }, color)

        part.CFrame = CFrame.Angles(0, turn, 0) * CFrame.new(middle, (from[2] + to[2]) / 2, 0)
            * CFrame.Angles(0, 0, math.atan(up / out))
    end
end

local function dishware(id, build)
    PartModels.Dishware[id] = function()
        local model = Instance.new("Model")
        build(model)
        return model
    end
end

dishware("Plate", function(m)
    disc(m, 1.62, 0.1, { 0, 0.05, 0 }, WHITE)
    ring(m, 18, { 0.78, 0.07 }, { 1.2, 0.18 }, WHITE:Lerp(STONE, 0.25))
end)

dishware("Bowl", function(m)
    disc(m, 1.1, 0.12, { 0, 0.06, 0 }, WHITE)
    ring(m, 14, { 0.45, 0.1 }, { 0.95, 0.38 }, WHITE)
    ring(m, 14, { 0.95, 0.38 }, { 1.14, 0.78 }, WHITE:Lerp(STONE, 0.25))
end)

dishware("Glass", function(m)
    disc(m, 1.1, 1.6, { 0, 0.8, 0 }, Color3.fromRGB(210, 232, 240), Material.Glass).Transparency = 0.65
    disc(m, 0.96, 0.1, { 0, 0.05, 0 }, Color3.fromRGB(196, 220, 230))
    add(m, { 1.9, 0.1, 0.1 }, { 0.28, 1.15, 0.1 }, Color3.fromRGB(230, 70, 70), nil, { 0, 0, 74 },
        Enum.PartType.Cylinder) -- a straw
end)

dishware("Cup", function(m)
    disc(m, 1.9, 0.08, { 0, 0.04, 0 }, WHITE:Lerp(STONE, 0.25))
    disc(m, 1.2, 0.95, { 0, 0.55, 0 }, WHITE)
    add(m, { 0.36, 0.1, 0.14 }, { 0.72, 0.82, 0 }, WHITE)
    add(m, { 0.36, 0.1, 0.14 }, { 0.72, 0.36, 0 }, WHITE)
    add(m, { 0.1, 0.56, 0.14 }, { 0.88, 0.59, 0 }, WHITE)
end)

local function fork(m, x, y, turn)
    local model = Instance.new("Model")
    add(model, { 0.07, 0.04, 1.1 }, { 0, 0, -0.25 }, STEEL, Material.Metal)
    add(model, { 0.26, 0.04, 0.1 }, { 0, 0, 0.32 }, STEEL, Material.Metal)
    for tine = -1, 1 do
        add(model, { 0.05, 0.04, 0.32 }, { tine * 0.1, 0, 0.5 }, STEEL, Material.Metal)
    end
    for _, part in ipairs(model:GetChildren()) do
        part.CFrame = CFrame.new(x, y, 0) * CFrame.Angles(0, math.rad(turn), 0) * part.CFrame
        part.Parent = m
    end
end

-- What is left in them after the meal
local SAUCE = Color3.fromRGB(150, 92, 44)

local function leftovers(m, y, reach)
    for index, size in ipairs({ 0.62, 0.4, 0.26, 0.2 }) do
        disc(m, size * reach, 0.02 + index * 0.002, { math.cos(index * 2.1) * 0.36 * reach, y, math.sin(index * 2.1) * 0.36 * reach }, SAUCE:Lerp(WHITE, index * 0.12))
    end
    for index = 1, 7 do
        add(m, { 0.12, 0.06, 0.09 },
            { math.cos(index * 2.4) * index * 0.09 * reach, y + 0.03, math.sin(index * 2.4) * index * 0.09 * reach },
            index % 3 == 0 and LEAF or DARK_WOOD, nil, { 0, index * 40, 0 })
    end
end

dishware("DirtyPlate", function(m)
    leftovers(m, 0.11, 1)
    fork(m, 0.3, 0.2, 35)
end)

dishware("DirtyBowl", function(m)
    disc(m, 1.3, 0.04, { 0, 0.22, 0 }, SAUCE)
    leftovers(m, 0.25, 0.7)
    for _, z in ipairs({ -0.1, 0.1 }) do -- chopsticks across the bowl
        add(m, { 2.7, 0.08, 0.08 }, { 0.15, 0.84, z }, DARK_WOOD, Material.Wood, { 0, 20 + z * 40, 0 })
    end
end)

dishware("DirtyGlass", function(m)
    disc(m, 0.94, 0.1, { 0, 0.14, 0 }, SAUCE:Lerp(WHITE, 0.4))
end)

dishware("DirtyCup", function(m)
    disc(m, 1.04, 0.02, { 0, 1.03, 0 }, STONE:Lerp(BLACK, 0.25)) -- the shadow inside
    disc(m, 0.7, 0.03, { 0.08, 1.03, 0 }, STONE:Lerp(BLACK, 0.4))
    disc(m, 0.45, 0.04, { 0.1, 1.03, 0 }, DARK_WOOD)
end)

---------------------------------------------------------------- the smooth ones, if they are there

for group, models in pairs(PartModels) do
    if type(models) == "table" then
        for id, build in pairs(models) do
            models[id] = function()
                return CozyModels.Dress(build(), group .. "_" .. id)
            end
        end
    end
end

return PartModels
