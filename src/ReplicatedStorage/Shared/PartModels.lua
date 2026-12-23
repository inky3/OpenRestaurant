
-- Furniture and food built from plain parts, so nothing has to be uploaded.
-- Furniture stands on y = 0 around the origin, with its front facing -Z.
-- Raw is how an ingredient looks in the fridge, Food how it looks prepared.
local PartModels = { Furniture = {}, Food = {}, Raw = {} }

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

function Furniture.Stairs()
    local model = Instance.new("Model")
    local rise, run, steps = 9.6, 12, 14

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

function Furniture.HalfWall()
    local model = Instance.new("Model")

    add(model, { 2, 3.4, 0.5 }, { 0, 1.7, 0 }, Color3.fromRGB(226, 216, 194))
    add(model, { 2, 0.4, 0.62 }, { 0, 0.2, 0 }, DARK_WOOD, Material.Wood)
    add(model, { 2, 0.2, 0.8 }, { 0, 3.5, 0 }, DARK_WOOD, Material.Wood)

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

return PartModels
