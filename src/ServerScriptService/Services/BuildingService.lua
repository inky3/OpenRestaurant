
-- Floors, walls and roofs that players build on their plot.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildCatalog = require(ReplicatedStorage.Shared.BuildCatalog)
local LayoutRules = require(ReplicatedStorage.Shared.LayoutRules)
local FurnitureService = require(script.Parent.FurnitureService)
local Npc = require(script.Parent.Npc)

local BuildingService = {}

local CELL = LayoutRules.CELL
local SCALE = LayoutRules.SCALE
local WALL_HEIGHT = LayoutRules.WALL_HEIGHT -- before scaling, like all sizes in drawWall
local WALL_THICKNESS = 0.4
local MAX_PIECES = LayoutRules.COLUMNS * LayoutRules.ROWS
local LIGHT_EVERY = 5 -- cells

local TRIM = Color3.fromRGB(74, 45, 31)
local DEFAULT_ROOF = "Slate"

local function toColor(rgb)
    return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function addPart(parent, name, size, cframe, color, material)
    local part = Instance.new("Part")
    part.Name = name
    part.Size = size
    part.CFrame = cframe
    part.Color = color
    part.Material = material
    part.TopSurface = Enum.SurfaceType.Smooth
    part.BottomSurface = Enum.SurfaceType.Smooth
    part.Anchored = true
    part.Parent = parent

    return part
end

local function newFolder(model, name)
    local old = model:FindFirstChild(name)

    if old then
        old:Destroy()
    end

    local folder = Instance.new("Folder")
    folder.Name = name

    return folder
end

-- Calls callback(firstX, lastX, z, value) for every run of equal cells in a row of the
-- storey, so a big floor needs few parts.
local function forEachRun(cells, storey, callback)
    local base = (storey - 1) * LayoutRules.STOREY_STEP

    for z = base + 1, base + LayoutRules.ROWS do
        local first, value

        for x = 1, LayoutRules.COLUMNS + 1 do
            local current = cells[x .. "," .. z]

            if current ~= value then
                if value then
                    callback(first, x - 1, z, value)
                end

                first, value = x, current
            end
        end
    end
end

local function getRunFrame(model, firstX, lastX, z, height)
    local fromX, cellZ = LayoutRules.GetCellCenter(firstX, z)
    local toX = LayoutRules.GetCellCenter(lastX, z)

    return LayoutRules.GetFrame(
        model, (fromX + toX) / 2, height + LayoutRules.GetHeight(z), cellZ
    ), (lastX - firstX + 1) * CELL
end

-- ["x,z"] = true for every cell of the floor above that stairs come up through
local function getStairHoles(building)
    local holes = {}

    for _, entry in ipairs(building.Furniture) do
        if entry.Id == "Stairs" then
            local width, depth = LayoutRules.GetFootprint(entry.Id, entry.R)

            for x = entry.X, entry.X + width - 1 do
                for z = entry.Z, entry.Z + depth - 1 do
                    holes[x .. "," .. z + LayoutRules.STOREY_STEP] = true
                end
            end
        end
    end

    return holes
end

local function drawFloors(model, building)
    local folder = newFolder(model, "Floors")
    local holes = getStairHoles(building)
    local cells = {}

    for place, id in pairs(building.Floors) do
        cells[place] = not holes[place] and id or nil
    end

    for storey = 1, building.Storeys do
        -- Upper floors are thicker, because they are also the ceiling below.
        local thickness = storey == 1 and 0.2 or LayoutRules.STOREY_HEIGHT - WALL_HEIGHT * SCALE

        forEachRun(cells, storey, function(firstX, lastX, z, id)
            local floor = BuildCatalog.Get("Floors", id)
            local frame, length = getRunFrame(
                model, firstX, lastX, z, LayoutRules.FLOOR_HEIGHT - thickness / 2
            )

            addPart(folder, "Floor", Vector3.new(length, thickness, CELL), frame,
                toColor(floor.Color), Enum.Material[floor.Material]):SetAttribute("Storey", storey)
        end)
    end

    folder.Parent = model
end

local GLASS = Color3.fromRGB(190, 222, 226)
local PAPER = Color3.fromRGB(255, 246, 226)
local LAMP = Color3.fromRGB(255, 226, 170)
local SHUTTER = Color3.fromRGB(70, 122, 104)
local LEAVES = Color3.fromRGB(72, 132, 68)
local FLOWERS = { Color3.fromRGB(240, 92, 110), Color3.fromRGB(255, 200, 80), Color3.fromRGB(250, 160, 200) }
local BULBS = {
    Color3.fromRGB(255, 214, 120), Color3.fromRGB(255, 140, 130), Color3.fromRGB(130, 210, 180), Color3.fromRGB(150, 170, 255),
}

-- The two leaves of a door. They always stand open, so nobody gets stuck. draw gets
-- place(x, y): a spot on the leaf, and sign: on which side the hinges are.
local function forEachLeaf(ends, draw)
    for side, isEnd in ipairs(ends) do
        if isEnd then
            local sign = side == 1 and -1 or 1
            local hinge = CFrame.new(sign * 0.95, 0, 0.1) * CFrame.Angles(0, math.rad(sign * 78), 0)

            draw(function(x, y)
                return hinge * CFrame.new(-sign * 0.95 + x, y, 0)
            end, sign)
        end
    end
end

-- { from, to } are the heights of the glass
local WINDOWS = {
    Window = { 2.8, 7 }, BigWindow = { 1, 8.4 }, ShutterWindow = { 2.8, 7 }, FlowerWindow = { 2.8, 7 }, StainedGlass = { 1.8, 8 },
}

-- What hangs in a doorway, for one cell. add(size, place, color, material) returns the part,
-- and ends is { left, right }: where the doorway ends, and so the hinges are.
local DOORS = {
    Door = function() end,

    WoodDoor = function(add, color, ends)
        forEachLeaf(ends, function(place, sign)
            add({ 1.9, 7.2, 0.2 }, place(0, 3.65), color, Enum.Material.Wood)
            add({ 1.3, 2.4, 0.26 }, place(0, 5.4), color:Lerp(PAPER, 0.25), Enum.Material.Wood)
            add({ 1.3, 2.4, 0.26 }, place(0, 2), color:Lerp(PAPER, 0.25), Enum.Material.Wood)
            add({ 0.2, 0.2, 0.5 }, place(-sign * 0.75, 3.7), BULBS[1], Enum.Material.Metal)
        end)
    end,

    GlassDoor = function(add, color, ends)
        forEachLeaf(ends, function(place, sign)
            add({ 1.7, 6.7, 0.1 }, place(0, 3.65), GLASS, Enum.Material.Glass).Transparency = 0.6

            for _, x in ipairs({ -0.9, 0.9 }) do
                add({ 0.16, 7.2, 0.2 }, place(x, 3.65), color, Enum.Material.Metal)
            end

            for _, y in ipairs({ 0.2, 7.15 }) do
                add({ 1.9, 0.3, 0.2 }, place(0, y), color, Enum.Material.Metal)
            end

            add({ 0.12, 1.6, 0.5 }, place(-sign * 0.65, 3.7), BULBS[1], Enum.Material.Metal)
        end)
    end,

    PaintedDoor = function(add, color, ends)
        forEachLeaf(ends, function(place, sign)
            add({ 1.9, 3.9, 0.2 }, place(0, 2), color, Enum.Material.Wood)
            add({ 1.9, 0.4, 0.2 }, place(0, 7.05), color, Enum.Material.Wood)
            add({ 1.4, 3, 0.1 }, place(0, 5.4), GLASS, Enum.Material.Glass).Transparency = 0.5
            add({ 1.4, 0.12, 0.16 }, place(0, 5.4), PAPER, Enum.Material.Wood)
            add({ 0.12, 3, 0.16 }, place(0, 5.4), PAPER, Enum.Material.Wood)
            add({ 1.3, 2.6, 0.26 }, place(0, 1.9), color:Lerp(PAPER, 0.25), Enum.Material.Wood)
            add({ 0.2, 0.2, 0.5 }, place(-sign * 0.75, 3.6), BULBS[1], Enum.Material.Metal)

            for _, x in ipairs({ -0.82, 0.82 }) do
                add({ 0.26, 3, 0.2 }, place(x, 5.4), color, Enum.Material.Wood)
            end
        end)
    end,

    BarnDoor = function(add, color, ends)
        forEachLeaf(ends, function(place)
            add({ 1.9, 7.2, 0.14 }, place(0, 3.65), color, Enum.Material.WoodPlanks)

            for _, y in ipairs({ 0.25, 3.65, 7.05 }) do
                add({ 1.9, 0.3, 0.26 }, place(0, y), PAPER, Enum.Material.Wood)
            end

            for _, x in ipairs({ -0.82, 0.82 }) do
                add({ 0.26, 7.1, 0.26 }, place(x, 3.65), PAPER, Enum.Material.Wood)
            end

            for _, y in ipairs({ 1.95, 5.35 }) do
                for _, turn in ipairs({ 64, -64 }) do
                    add({ 3.5, 0.24, 0.22 }, place(0, y) * CFrame.Angles(0, 0, math.rad(turn)), PAPER, Enum.Material.Wood)
                end
            end
        end)
    end,

    -- Pushed to the sides
    SlidingDoor = function(add, _, ends)
        for side, isEnd in ipairs(ends) do
            if isEnd then
                local center = side == 1 and -0.6 or 0.6

                add({ 0.8, 7.2, 0.08 }, CFrame.new(center, 3.7, 0), PAPER, Enum.Material.Fabric)

                for _, x in ipairs({ -0.36, 0, 0.36 }) do
                    add({ x == 0 and 0.06 or 0.1, 7.3, 0.18 }, CFrame.new(center + x, 3.7, 0), TRIM, Enum.Material.Wood)
                end

                for _, y in ipairs({ 0.1, 1.9, 3.7, 5.5, 7.3 }) do
                    add({ 0.8, 0.1, 0.16 }, CFrame.new(center, y, 0), TRIM, Enum.Material.Wood)
                end
            end
        end
    end,

    BeadCurtain = function(add, color)
        for number, x in ipairs({ -0.8, -0.4, 0, 0.4, 0.8 }) do
            for bead = 0, 3 do
                local beadColor = (number + bead) % 2 == 0 and color or BULBS[(number + bead) % #BULBS + 1]
                add({ 0.16, 0.9, 0.16 }, CFrame.new(x, 6.9 - bead * 1.1 - number % 2 * 0.3, 0), beadColor, Enum.Material.SmoothPlastic)
            end

            add({ 0.05, 4.4, 0.05 }, CFrame.new(x, 5.2, 0), TRIM, Enum.Material.Fabric)
        end
    end,

    Saloon = function(add, color)
        add({ 1.8, 0.24, 0.2 }, CFrame.new(0, 5.2, 0), color, Enum.Material.Wood)
        add({ 1.8, 0.24, 0.2 }, CFrame.new(0, 2.2, 0), color, Enum.Material.Wood)

        for _, x in ipairs({ -0.84, 0.84 }) do
            add({ 0.16, 3.2, 0.2 }, CFrame.new(x, 3.7, 0), color, Enum.Material.Wood)
        end

        for number = 0, 5 do
            add({ 1.6, 0.36, 0.08 }, CFrame.new(0, 2.6 + number * 0.45, 0) * CFrame.Angles(math.rad(30), 0, 0),
                color:Lerp(PAPER, 0.12), Enum.Material.Wood)
        end
    end,

    -- Curtains over the upper half
    Noren = function(add, color)
        add({ 2, 0.16, 0.16 }, CFrame.new(0, 7.2, 0), TRIM, Enum.Material.Wood)
        add({ 1.86, 2.7, 0.08 }, CFrame.new(0, 5.85, 0), color, Enum.Material.Fabric)
        add({ 0.9, 0.9, 0.12 }, CFrame.new(0, 5.8, 0), PAPER, Enum.Material.Fabric)
        add({ 0.5, 0.5, 0.16 }, CFrame.new(0, 5.8, 0) * CFrame.Angles(0, 0, math.rad(45)), color, Enum.Material.Fabric)
    end,
}

-- ends: { left, right }, true where there is no wall of the same kind next to it. hasRoof: if
-- there is a roof on one of its sides. out: 1 or -1, the direction of the street
local function drawWall(folder, base, wall, index, ends, hasRoof, out)
    local paper = BuildCatalog.Get("Papers", wall.Paper)
    local color, material = toColor(paper.Color), Enum.Material[paper.Material]

    -- from and to are heights
    local function piece(from, to, thickness, pieceColor, pieceMaterial)
        return addPart(folder, wall.Kind, Vector3.new(CELL, (to - from) * SCALE, thickness * SCALE),
            base * CFrame.new(0, (from + to) / 2 * SCALE, 0), pieceColor or color, pieceMaterial or material)
    end

    -- A detail that nobody bumps into. place is without the scale.
    local function extra(size, place, extraColor, extraMaterial)
        local part = addPart(folder, wall.Kind, Vector3.new(size[1], size[2], size[3]) * SCALE,
            base * (place - place.Position + place.Position * SCALE), extraColor, extraMaterial)
        part.CanCollide = false

        return part
    end

    local function light(part, range)
        local lamp = Instance.new("PointLight")
        lamp.Color = Color3.fromRGB(255, 216, 160)
        lamp.Range = range
        lamp.Parent = part
    end

    local window = WINDOWS[wall.Kind]

    if wall.Kind == "Wall" then
        piece(0, WALL_HEIGHT, WALL_THICKNESS)
    elseif wall.Kind == "LampWall" then
        piece(0, WALL_HEIGHT, WALL_THICKNESS)

        for _, z in ipairs({ -1, 1 }) do
            extra({ 0.4, 0.9, 0.12 }, CFrame.new(0, 6, z * 0.25), TRIM, Enum.Material.Wood)
            extra({ 0.14, 0.14, 0.5 }, CFrame.new(0, 5.8, z * 0.45), BULBS[1], Enum.Material.Metal)

            local bulb = extra({ 0.5, 0.75, 0.5 }, CFrame.new(0, 6.3, z * 0.7), LAMP, Enum.Material.Neon)

            if index % 2 == 0 then
                light(bulb, 10)
            end
        end
    elseif window then
        local from, to = window[1], window[2]

        piece(0, from, WALL_THICKNESS)
        piece(to, WALL_HEIGHT, WALL_THICKNESS)
        piece(from - 0.1, from + 0.15, WALL_THICKNESS + 0.3, TRIM, Enum.Material.Wood)
        piece(to - 0.1, to + 0.1, WALL_THICKNESS + 0.1, TRIM, Enum.Material.Wood)

        if wall.Kind == "StainedGlass" then
            local height = (to - from - 0.25) / 4

            for number = 0, 7 do
                local column, row = number % 2, math.floor(number / 2)
                extra({ 0.92, height - 0.08, 0.12 }, CFrame.new(column - 0.5, from + 0.15 + (row + 0.5) * height, 0),
                    BULBS[(number + row + index * 2) % #BULBS + 1], Enum.Material.Glass).Transparency = 0.25
            end

            piece(from, to, 0.06, TRIM, Enum.Material.Glass).Transparency = 0.8
        else
            piece(from + 0.15, to - 0.1, 0.12, GLASS, Enum.Material.Glass).Transparency = 0.6
        end

        if wall.Kind == "BigWindow" then
            extra({ 0.12, to - from, 0.24 }, CFrame.new(-0.94, (from + to) / 2, 0), TRIM, Enum.Material.Wood)
            extra({ 2, 0.12, 0.2 }, CFrame.new(0, to - 1.6, 0), TRIM, Enum.Material.Wood)
        elseif wall.Kind == "ShutterWindow" then
            extra({ 0.1, to - from, 0.2 }, CFrame.new(0, (from + to) / 2, 0), PAPER, Enum.Material.Wood)
            extra({ 2, 0.1, 0.2 }, CFrame.new(0, (from + to) / 2, 0), PAPER, Enum.Material.Wood)

            for side, isWindowEnd in ipairs(ends) do
                if isWindowEnd then
                    local x = side == 1 and -1.45 or 1.45

                    extra({ 0.9, to - from, 0.14 }, CFrame.new(x, (from + to) / 2, out * 0.3), SHUTTER, Enum.Material.Wood)

                    for number = 1, 5 do
                        extra({ 0.7, 0.42, 0.2 }, CFrame.new(x, from + number * 0.7, out * 0.3), SHUTTER:Lerp(PAPER, 0.2), Enum.Material.Wood)
                    end
                end
            end
        elseif wall.Kind == "FlowerWindow" then
            extra({ 1.9, 0.6, 0.7 }, CFrame.new(0, from - 0.3, out * 0.6), TRIM, Enum.Material.Wood)
            extra({ 1.8, 0.4, 0.6 }, CFrame.new(0, from + 0.15, out * 0.6), LEAVES, Enum.Material.Grass)

            for number, x in ipairs({ -0.7, -0.25, 0.2, 0.65 }) do
                extra({ 0.32, 0.32, 0.32 }, CFrame.new(x, from + 0.45 + number % 2 * 0.12, out * (0.5 + number % 2 * 0.2)),
                    FLOWERS[(index + number) % #FLOWERS + 1], Enum.Material.SmoothPlastic).Shape = Enum.PartType.Ball
            end
        end
    elseif wall.Kind == "GlassWall" then
        piece(0, 0.5, WALL_THICKNESS)
        piece(7.8, WALL_HEIGHT, WALL_THICKNESS)
        piece(0.5, 7.8, 0.12, GLASS, Enum.Material.Glass).Transparency = 0.7
        extra({ 0.14, 7.3, 0.3 }, CFrame.new(-0.93, 4.15, 0), color, material)
    elseif wall.Kind == "Shoji" then
        piece(0, 1.4, WALL_THICKNESS * 0.6, TRIM, Enum.Material.Wood)
        piece(1.4, 7.6, 0.12, PAPER, Enum.Material.Fabric)
        piece(7.6, WALL_HEIGHT, WALL_THICKNESS)
        piece(7.4, 7.6, WALL_THICKNESS + 0.1, TRIM, Enum.Material.Wood)

        for _, x in ipairs({ -0.93, 0 }) do
            extra({ 0.12, 6.1, 0.24 }, CFrame.new(x, 4.45, 0), TRIM, Enum.Material.Wood)
        end

        for _, y in ipairs({ 2.9, 4.4, 5.9 }) do
            extra({ 2, 0.1, 0.2 }, CFrame.new(0, y, 0), TRIM, Enum.Material.Wood)
        end
    elseif DOORS[wall.Kind] then
        piece(7.6, WALL_HEIGHT, WALL_THICKNESS)
        piece(7.4, 7.6, WALL_THICKNESS + 0.2, TRIM, Enum.Material.Wood)
        DOORS[wall.Kind](extra, color, ends)
    elseif wall.Kind == "Fence" then
        for _, x in ipairs({ -0.67, 0, 0.67 }) do
            extra({ 0.42, 2.6, 0.14 }, CFrame.new(x, 1.4, 0), color, material).CanCollide = true
            extra({ 0.3, 0.3, 0.14 }, CFrame.new(x, 2.7, 0) * CFrame.Angles(0, 0, math.rad(45)), color, material)
        end

        for _, y in ipairs({ 0.9, 2.1 }) do
            extra({ 2, 0.24, 0.1 }, CFrame.new(0, y, 0.12), color, material)
        end
    elseif wall.Kind == "FairyLights" then
        extra({ 2, 0.06, 0.06 }, CFrame.new(0, 7.5, 0), TRIM, Enum.Material.Fabric)

        for number, x in ipairs({ -0.75, -0.25, 0.25, 0.75 }) do
            local bulb = extra({ 0.24, 0.3, 0.24 }, CFrame.new(x, 7.2 - number % 2 * 0.25, 0),
                BULBS[(index + number) % #BULBS + 1], Enum.Material.Neon)

            if number == 2 and index % 3 == 0 then
                light(bulb, 12)
            end
        end

        for side, isEnd in ipairs(ends) do
            if isEnd then
                extra({ 0.24, 7.8, 0.24 }, CFrame.new(side == 1 and -0.9 or 0.9, 3.9, 0), TRIM, Enum.Material.Wood)
            end
        end
    elseif wall.Kind == "HangingLamps" then
        local top = WALL_HEIGHT - 0.1

        extra({ 0.06, top - 7.6, 0.06 }, CFrame.new(0, (top + 7.6) / 2, 0), TRIM, Enum.Material.Metal)
        extra({ 0.5, 0.3, 0.5 }, CFrame.new(0, 7.65, 0), color, material)
        extra({ 1.1, 0.4, 1.1 }, CFrame.new(0, 7.3, 0), color, material)

        local bulb = extra({ 0.6, 0.6, 0.6 }, CFrame.new(0, 7, 0), LAMP, Enum.Material.Neon)
        bulb.Shape = Enum.PartType.Ball

        if index % 2 == 0 then
            light(bulb, 14)
        end

        -- Without a ceiling they hang from a beam.
        if not hasRoof then
            extra({ 2, 0.2, 0.2 }, CFrame.new(0, top, 0), TRIM, Enum.Material.Wood)

            for side, isEnd in ipairs(ends) do
                if isEnd then
                    extra({ 0.24, top, 0.24 }, CFrame.new(side == 1 and -0.9 or 0.9, top / 2, 0), TRIM, Enum.Material.Wood)
                end
            end
        end
    else
        -- Awning: stripes that slope towards the street
        local stripe = index % 2 == 0 and Color3.fromRGB(246, 242, 232) or color
        piece(7.7, 7.9, 0.2, TRIM, Enum.Material.Wood)

        if hasRoof then
            piece(7.9, WALL_HEIGHT, WALL_THICKNESS) -- up to the roof, or there is a gap
        end

        addPart(folder, wall.Kind, Vector3.new(CELL, 0.12 * SCALE, 3.4 * SCALE),
            base * CFrame.new(0, 7.25 * SCALE, -1.5 * SCALE) * CFrame.Angles(math.rad(-18), 0, 0),
            stripe, Enum.Material.Fabric)

        for side, isEnd in ipairs(ends) do
            if isEnd then
                addPart(folder, wall.Kind, Vector3.new(0.3, 7.8, 0.3) * SCALE,
                    base * CFrame.new((side == 1 and -0.85 or 0.85) * SCALE, 3.9 * SCALE, 0), TRIM, Enum.Material.Wood)
            end
        end
    end

    -- Skirting board
    if wall.Kind == "Wall" or wall.Kind == "LampWall" or window then
        piece(0, 0.35, WALL_THICKNESS + 0.12, TRIM, Enum.Material.Wood)
    end
end

-- ["x,z"] = true for closed rooms, and for the roofs that players laid
local function getRoofed(building, storey)
    local roofed = LayoutRules.GetIndoor(building, storey)

    for place in pairs(building.Roofs) do
        if LayoutRules.SplitZ(tonumber(place:match(",(%d+)$"))) == storey then
            roofed[place] = true
        end
    end

    return roofed
end

local function drawWalls(model, building)
    local folder = newFolder(model, "Walls")

    local roofs = {}

    for storey = 1, building.Storeys do
        for place in pairs(getRoofed(building, storey)) do
            roofs[place] = true
        end
    end

    for id, wall in pairs(building.Walls) do
        local x, z, side = id:match("^(%d+),(%d+),(%a)$")
        x, z = tonumber(x), tonumber(z)

        local offsetX, offsetZ = LayoutRules.GetCellCenter(x, z)
        local base = LayoutRules.GetFrame(model,
            offsetX - (side == "W" and CELL / 2 or 0),
            LayoutRules.FLOOR_HEIGHT + LayoutRules.GetHeight(z),
            offsetZ - (side == "N" and CELL / 2 or 0)
        )

        if side == "W" then
            base = base * CFrame.Angles(0, math.rad(90), 0)
        end

        local function isEnd(step)
            local neighbour = building.Walls[side == "N" and (x + step) .. "," .. z .. ",N"
                or x .. "," .. (z - step) .. ",W"]

            return not neighbour or neighbour.Kind ~= wall.Kind
        end

        local piece = Instance.new("Model")
        piece.Name = "WallPiece"
        piece:SetAttribute("Storey", (LayoutRules.SplitZ(z)))
        piece.Parent = folder

        local isInside = roofs[x .. "," .. z]
        local isInsideBefore = roofs[side == "N" and x .. "," .. z - 1 or x - 1 .. "," .. z]

        drawWall(piece, base, wall, side == "N" and x or z, { isEnd(-1), isEnd(1) }, isInside or isInsideBefore,
            isInsideBefore and not isInside and 1 or -1)
    end

    Npc.LetThrough(folder)
    folder.Parent = model
end

-- Closed rooms get a roof by themselves; players can lay more. The layout editor hides this folder.
local function drawRoof(model, building)
    local folder = newFolder(model, "Roof")
    local height = LayoutRules.FLOOR_HEIGHT + WALL_HEIGHT * SCALE

    local holes = getStairHoles(building)

    for storey = 1, building.Storeys do
        local indoor = getRoofed(building, storey)
        local covered = {}

        for place in pairs(indoor) do
            local x, z = place:match("^(%d+),(%d+)$")
            local above = x .. "," .. math.floor(tonumber(z) + LayoutRules.STOREY_STEP)

            -- The floor above is roof enough.
            covered[place] = not holes[above]
                and not (storey < building.Storeys and building.Floors[above])
                and (building.Roofs[place] or DEFAULT_ROOF) or nil
        end

        -- 1 if there is no roof at all in the row next to it, or 0
        local function isEdge(firstX, lastX, z)
            for x = firstX, lastX do
                if covered[x .. "," .. z] then
                    return 0
                end
            end

            return 1
        end

        forEachRun(covered, storey, function(firstX, lastX, z, id)
            local roof = BuildCatalog.Get("Roofs", id)
            local frame, length = getRunFrame(model, firstX, lastX, z, height + 0.25)
            local front, back = isEdge(firstX, lastX, z - 1), isEdge(firstX, lastX, z + 1)

            -- It hangs over the walls on all sides.
            addPart(folder, "RoofPart", Vector3.new(length + 1, 0.5, CELL + (front + back) * 0.5),
                frame * CFrame.new(0, 0, (back - front) * 0.25),
                toColor(roof.Color), Enum.Material[roof.Material]):SetAttribute("Storey", storey)
        end)

        forEachRun(indoor, storey, function(firstX, lastX, z)
            local _, inStorey = LayoutRules.SplitZ(z)

            for x = firstX, lastX do
                if inStorey % LIGHT_EVERY == 3 and x % LIGHT_EVERY == 3
                    and not holes[x .. "," .. z + LayoutRules.STOREY_STEP] then
                    local lampX, lampZ = LayoutRules.GetCellCenter(x, z)
                    local lamp = addPart(folder, "Lamp", Vector3.new(1.6, 0.25, 1.6),
                        LayoutRules.GetFrame(model,
                            lampX, height - 0.12 + LayoutRules.GetHeight(z), lampZ
                        ), Color3.fromRGB(255, 226, 176), Enum.Material.Neon)
                    lamp:SetAttribute("Storey", storey)

                    local light = Instance.new("PointLight")
                    light.Color = Color3.fromRGB(255, 222, 176)
                    light.Range = 18
                    light.Parent = lamp
                end
            end
        end)
    end

    folder.Parent = model
end

function BuildingService:Build(model, building)
    drawFloors(model, building)
    drawWalls(model, building)
    drawRoof(model, building)
    FurnitureService:Build(model, building)
end

-- Nothing here takes money. The player pays for all changes at once, see BuildBill.

-- group is "Floors" or "Roofs". cells: { { X, Z }, ... }. id nil removes them.
function BuildingService:BuildCells(model, building, group, cells, id)
    local piece = type(id) == "string" and BuildCatalog.Get(group, id)
    local placed = building[group]

    if type(cells) ~= "table" or #cells > MAX_PIECES or (id ~= nil and not piece) then
        return false, "Invalid piece"
    end

    local occupied = LayoutRules.GetOccupied(building)
    local changes = {}

    for _, cell in ipairs(cells) do
        if type(cell) ~= "table" or not LayoutRules.CanBuildFloor(building, cell.X, cell.Z) then
            return false, "That is outside your lot"
        end

        local place = cell.X .. "," .. cell.Z

        if group == "Floors" and not id and occupied[place] and LayoutRules.SplitZ(cell.Z) > 1 then
            return false, "Move the furniture off that floor first"
        end

        changes[place] = true
    end

    for place in pairs(changes) do
        placed[place] = id
    end

    drawFloors(model, building)
    drawWalls(model, building) -- what is above an awning
    drawRoof(model, building)

    return true
end

-- edges: { { X, Z, Side }, ... }. kind nil removes the walls.
function BuildingService:BuildWalls(model, building, edges, kind, paper)
    local wall = type(kind) == "string" and BuildCatalog.Get("Walls", kind)

    if type(edges) ~= "table" or #edges > MAX_PIECES or (kind ~= nil and not wall)
        or (wall and (type(paper) ~= "string" or not BuildCatalog.Get("Papers", paper))) then
        return false, "Invalid wall"
    end

    local occupied = LayoutRules.GetOccupied(building)
    local changes = {}

    for _, edge in ipairs(edges) do
        if type(edge) ~= "table"
            or not LayoutRules.CanBuildWall(building, edge.X, edge.Z, edge.Side, kind, occupied) then
            return false, "A wall cannot go there"
        end

        changes[edge.X .. "," .. edge.Z .. "," .. edge.Side] = true
    end

    for place in pairs(changes) do
        building.Walls[place] = wall and { Kind = kind, Paper = paper } or nil
    end

    drawWalls(model, building)
    drawRoof(model, building)

    return true
end

-- Stairs make a hole in the floor and the roof above them.
function BuildingService:RedrawFloors(model, building)
    drawFloors(model, building)
    drawRoof(model, building)
end

function BuildingService:BuyStorey(building)
    if not LayoutRules.STOREY_PRICES[building.Storeys + 1] then
        return false, "You already have the highest building"
    elseif building.Level < LayoutRules.STOREY_LEVEL then
        return false, "You need a " .. LayoutRules.LEVELS[LayoutRules.STOREY_LEVEL].Name:lower() .. " first"
    end

    building.Storeys += 1

    return true
end

function BuildingService:Upgrade(model, building)
    if not LayoutRules.LEVELS[building.Level + 1] then
        return false, "You already have the biggest restaurant"
    end

    building.Level += 1
    model:SetAttribute("Level", building.Level)

    -- The cashier works differently in bigger restaurants.
    FurnitureService:Build(model, building)

    return true
end

return BuildingService
