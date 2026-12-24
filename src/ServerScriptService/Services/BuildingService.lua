
-- Floors, walls and roofs that players build on their plot.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Money = require(ReplicatedStorage.Shared.Money)
local BuildCatalog = require(ReplicatedStorage.Shared.BuildCatalog)
local LayoutRules = require(ReplicatedStorage.Shared.LayoutRules)
local FurnitureService = require(script.Parent.FurnitureService)
local Npc = require(script.Parent.Npc)

local BuildingService = {}

local CELL = LayoutRules.CELL
local SCALE = LayoutRules.SCALE
local WALL_HEIGHT = 9 -- before scaling, like all sizes in drawWall
local WALL_THICKNESS = 0.4
local MAX_PIECES = LayoutRules.COLUMNS * LayoutRules.ROWS
local REFUND_SHARE = 0.5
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

local function getRunFrame(center, firstX, lastX, z, height)
    local fromX, cellZ = LayoutRules.GetCellCenter(firstX, z)
    local toX = LayoutRules.GetCellCenter(lastX, z)

    return CFrame.new(center + Vector3.new(
        (fromX + toX) / 2, height + LayoutRules.GetHeight(z), cellZ
    )), (lastX - firstX + 1) * CELL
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
    local center = model:GetAttribute("Center")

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
                center, firstX, lastX, z, LayoutRules.FLOOR_HEIGHT - thickness / 2
            )

            addPart(folder, "Floor", Vector3.new(length, thickness, CELL), frame,
                toColor(floor.Color), Enum.Material[floor.Material]):SetAttribute("Storey", storey)
        end)
    end

    folder.Parent = model
end

local GLASS = Color3.fromRGB(190, 222, 226)
local PAPER = Color3.fromRGB(255, 246, 226)
local BULBS = {
    Color3.fromRGB(255, 214, 120), Color3.fromRGB(255, 140, 130), Color3.fromRGB(130, 210, 180), Color3.fromRGB(150, 170, 255),
}

-- What hangs in a doorway, for one cell. add(size, place, color, material) returns the part,
-- and ends is { left, right }: where the doorway ends, and so the hinges are.
local DOORS = {
    Door = function() end,

    -- They always stand open, so nobody gets stuck.
    WoodDoor = function(add, color, ends)
        for side, isEnd in ipairs(ends) do
            if isEnd then
                local sign = side == 1 and -1 or 1
                local hinge = CFrame.new(sign * 0.95, 0, 0.1) * CFrame.Angles(0, math.rad(sign * 78), 0)

                add({ 1.9, 7.2, 0.2 }, hinge * CFrame.new(-sign * 0.95, 3.65, 0), color, Enum.Material.Wood)
                add({ 1.3, 2.4, 0.26 }, hinge * CFrame.new(-sign * 0.95, 5.4, 0), color:Lerp(PAPER, 0.25), Enum.Material.Wood)
                add({ 1.3, 2.4, 0.26 }, hinge * CFrame.new(-sign * 0.95, 2, 0), color:Lerp(PAPER, 0.25), Enum.Material.Wood)
                add({ 0.2, 0.2, 0.5 }, hinge * CFrame.new(-sign * 1.7, 3.7, 0), BULBS[1], Enum.Material.Metal)
            end
        end
    end,

    GlassDoor = function(add, color, ends)
        for side, isEnd in ipairs(ends) do
            if isEnd then
                local sign = side == 1 and -1 or 1
                local hinge = CFrame.new(sign * 0.95, 0, 0.1) * CFrame.Angles(0, math.rad(sign * 78), 0)

                add({ 1.7, 6.7, 0.1 }, hinge * CFrame.new(-sign * 0.95, 3.65, 0), GLASS, Enum.Material.Glass).Transparency = 0.6

                for _, x in ipairs({ -0.9, 0.9 }) do
                    add({ 0.16, 7.2, 0.2 }, hinge * CFrame.new(-sign * 0.95 + x, 3.65, 0), color, Enum.Material.Metal)
                end

                for _, y in ipairs({ 0.2, 7.15 }) do
                    add({ 1.9, 0.3, 0.2 }, hinge * CFrame.new(-sign * 0.95, y, 0), color, Enum.Material.Metal)
                end

                add({ 0.12, 1.6, 0.5 }, hinge * CFrame.new(-sign * 1.6, 3.7, 0), BULBS[1], Enum.Material.Metal)
            end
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

-- ends: { left, right }, true where there is no wall of the same kind next to it
local function drawWall(folder, base, wall, index, ends)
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

    if wall.Kind == "Wall" then
        piece(0, WALL_HEIGHT, WALL_THICKNESS)
    elseif wall.Kind == "Window" then
        piece(0, 2.8, WALL_THICKNESS)
        piece(7, WALL_HEIGHT, WALL_THICKNESS)
        piece(2.7, 2.95, WALL_THICKNESS + 0.3, TRIM, Enum.Material.Wood)
        piece(6.9, 7.1, WALL_THICKNESS + 0.1, TRIM, Enum.Material.Wood)
        piece(2.95, 6.9, 0.12, Color3.fromRGB(190, 222, 226), Enum.Material.Glass).Transparency = 0.6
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
                local light = Instance.new("PointLight")
                light.Color = Color3.fromRGB(255, 216, 160)
                light.Range = 12
                light.Parent = bulb
            end
        end

        for side, isEnd in ipairs(ends) do
            if isEnd then
                extra({ 0.24, 7.8, 0.24 }, CFrame.new(side == 1 and -0.9 or 0.9, 3.9, 0), TRIM, Enum.Material.Wood)
            end
        end
    else
        -- Awning: stripes that slope towards the street
        local stripe = index % 2 == 0 and Color3.fromRGB(246, 242, 232) or color
        piece(7.7, 7.9, 0.2, TRIM, Enum.Material.Wood)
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
    if wall.Kind == "Wall" or wall.Kind == "Window" then
        piece(0, 0.35, WALL_THICKNESS + 0.12, TRIM, Enum.Material.Wood)
    end
end

local function drawWalls(model, building)
    local folder = newFolder(model, "Walls")
    local center = model:GetAttribute("Center")

    for id, wall in pairs(building.Walls) do
        local x, z, side = id:match("^(%d+),(%d+),(%a)$")
        x, z = tonumber(x), tonumber(z)

        local offsetX, offsetZ = LayoutRules.GetCellCenter(x, z)
        local base = CFrame.new(center + Vector3.new(
            offsetX - (side == "W" and CELL / 2 or 0),
            LayoutRules.FLOOR_HEIGHT + LayoutRules.GetHeight(z),
            offsetZ - (side == "N" and CELL / 2 or 0)
        ))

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

        drawWall(piece, base, wall, side == "N" and x or z, { isEnd(-1), isEnd(1) })
    end

    Npc.LetThrough(folder)
    folder.Parent = model
end

-- Closed rooms get a roof by themselves; players can lay more. The layout editor hides this folder.
local function drawRoof(model, building)
    local folder = newFolder(model, "Roof")
    local center = model:GetAttribute("Center")
    local height = LayoutRules.FLOOR_HEIGHT + WALL_HEIGHT * SCALE

    local holes = getStairHoles(building)

    for storey = 1, building.Storeys do
        local indoor = LayoutRules.GetIndoor(building, storey)
        local covered = {}

        for place in pairs(building.Roofs) do
            local z = tonumber(place:match(",(%d+)$"))

            if LayoutRules.SplitZ(z) == storey then
                indoor[place] = true
            end
        end

        for place in pairs(indoor) do
            local x, z = place:match("^(%d+),(%d+)$")
            local above = x .. "," .. math.floor(tonumber(z) + LayoutRules.STOREY_STEP)

            -- The floor above is roof enough.
            covered[place] = not holes[above]
                and not (storey < building.Storeys and building.Floors[above])
                and (building.Roofs[place] or DEFAULT_ROOF) or nil
        end

        forEachRun(covered, storey, function(firstX, lastX, z, id)
            local roof = BuildCatalog.Get("Roofs", id)
            local frame, length = getRunFrame(center, firstX, lastX, z, height + 0.25)
            addPart(folder, "RoofPart", Vector3.new(length + 1, 0.5, CELL), frame,
                toColor(roof.Color), Enum.Material[roof.Material]):SetAttribute("Storey", storey)
        end)

        forEachRun(indoor, storey, function(firstX, lastX, z)
            local _, inStorey = LayoutRules.SplitZ(z)

            for x = firstX, lastX do
                if inStorey % LIGHT_EVERY == 3 and x % LIGHT_EVERY == 3
                    and not holes[x .. "," .. z + LayoutRules.STOREY_STEP] then
                    local lampX, lampZ = LayoutRules.GetCellCenter(x, z)
                    local lamp = addPart(folder, "Lamp", Vector3.new(1.6, 0.25, 1.6),
                        CFrame.new(center + Vector3.new(
                            lampX, height - 0.12 + LayoutRules.GetHeight(z), lampZ
                        )), Color3.fromRGB(255, 226, 176), Enum.Material.Neon)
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

local function pay(playerProfile, cost)
    if cost > playerProfile.Economy.Cash then
        return false, "You need " .. Money(cost) .. " in your wallet"
    end

    playerProfile.Economy.Cash -= cost

    return true
end

-- group is "Floors" or "Roofs". cells: { { X, Z }, ... }. id nil removes them.
function BuildingService:BuildCells(model, building, playerProfile, group, cells, id)
    local piece = type(id) == "string" and BuildCatalog.Get(group, id)
    local placed = building[group]

    if type(cells) ~= "table" or #cells > MAX_PIECES or (id ~= nil and not piece) then
        return false, "Invalid piece"
    end

    local occupied = LayoutRules.GetOccupied(building)
    local changes = {}
    local cost = 0

    for _, cell in ipairs(cells) do
        if type(cell) ~= "table" or not LayoutRules.CanBuildFloor(building, cell.X, cell.Z) then
            return false, "That is outside your lot"
        end

        local place = cell.X .. "," .. cell.Z
        local old = placed[place]

        if group == "Floors" and not id and occupied[place] and LayoutRules.SplitZ(cell.Z) > 1 then
            return false, "Move the furniture off that floor first"
        end

        if old ~= id and not changes[place] then
            changes[place] = true
            cost += (piece and piece.Price or 0)
                - (old and math.floor(BuildCatalog.Get(group, old).Price * REFUND_SHARE) or 0)
        end
    end

    local success, problem = pay(playerProfile, cost)

    if not success then
        return false, problem
    end

    for place in pairs(changes) do
        placed[place] = id
    end

    drawFloors(model, building)
    drawRoof(model, building)

    return true
end

-- edges: { { X, Z, Side }, ... }. kind nil removes the walls.
function BuildingService:BuildWalls(model, building, playerProfile, edges, kind, paper)
    local wall = type(kind) == "string" and BuildCatalog.Get("Walls", kind)

    if type(edges) ~= "table" or #edges > MAX_PIECES or (kind ~= nil and not wall)
        or (wall and (type(paper) ~= "string" or not BuildCatalog.Get("Papers", paper))) then
        return false, "Invalid wall"
    end

    local occupied = LayoutRules.GetOccupied(building)
    local changes = {}
    local cost = 0

    for _, edge in ipairs(edges) do
        if type(edge) ~= "table"
            or not LayoutRules.CanBuildWall(building, edge.X, edge.Z, edge.Side, kind, occupied) then
            return false, "A wall cannot go there"
        end

        local place = edge.X .. "," .. edge.Z .. "," .. edge.Side
        local old = building.Walls[place]
        local same = old and wall and old.Kind == kind and old.Paper == paper

        if (old or wall) and not same and not changes[place] then
            changes[place] = true
            cost += (wall and wall.Price or 0)
                - (old and math.floor(BuildCatalog.Get("Walls", old.Kind).Price * REFUND_SHARE) or 0)
        end
    end

    local success, problem = pay(playerProfile, cost)

    if not success then
        return false, problem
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

function BuildingService:BuyStorey(building, playerProfile)
    local price = LayoutRules.STOREY_PRICES[building.Storeys + 1]

    if not price then
        return false, "You already have the highest building"
    elseif building.Level < LayoutRules.STOREY_LEVEL then
        return false, "You need a " .. LayoutRules.LEVELS[LayoutRules.STOREY_LEVEL].Name:lower() .. " first"
    end

    local success, problem = pay(playerProfile, price)

    if success then
        building.Storeys += 1
    end

    return success, problem
end

function BuildingService:Upgrade(model, building, playerProfile)
    local nextLevel = LayoutRules.LEVELS[building.Level + 1]

    if not nextLevel then
        return false, "You already have the biggest restaurant"
    end

    local success, problem = pay(playerProfile, nextLevel.Price)

    if not success then
        return false, problem
    end

    building.Level += 1
    model:SetAttribute("Level", building.Level)

    -- The cashier works differently in bigger restaurants.
    FurnitureService:Build(model, building)

    return true
end

return BuildingService
