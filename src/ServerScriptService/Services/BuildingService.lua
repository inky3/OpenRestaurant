
-- Floors, walls and roofs that players build on their plot.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildCatalog = require(ReplicatedStorage.Shared.BuildCatalog)
local LayoutRules = require(ReplicatedStorage.Shared.LayoutRules)
local FurnitureService = require(script.Parent.FurnitureService)
local Npc = require(script.Parent.Npc)

local BuildingService = {}

local CELL = LayoutRules.CELL
local WALL_HEIGHT = 9
local WALL_THICKNESS = 0.4
local MAX_PIECES = LayoutRules.COLUMNS * LayoutRules.ROWS
local REFUND_SHARE = 0.5
local LIGHT_EVERY = 5 -- cells

local TRIM = Color3.fromRGB(74, 45, 31)
local ROOF = Color3.fromRGB(92, 66, 56)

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

-- Calls callback(firstX, lastX, z, value) for every run of equal cells in a row,
-- so a big floor needs few parts.
local function forEachRun(cells, callback)
    for z = 1, LayoutRules.ROWS do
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

    return CFrame.new(center + Vector3.new((fromX + toX) / 2, height, cellZ)), (lastX - firstX + 1) * CELL
end

local function drawFloors(model, building)
    local folder = newFolder(model, "Floors")
    local center = model:GetAttribute("Center")

    forEachRun(building.Floors, function(firstX, lastX, z, id)
        local floor = BuildCatalog.Get("Floors", id)
        local frame, length = getRunFrame(center, firstX, lastX, z, LayoutRules.FLOOR_HEIGHT - 0.1)

        addPart(folder, "Floor", Vector3.new(length, 0.2, CELL), frame,
            toColor(floor.Color), Enum.Material[floor.Material])
    end)

    folder.Parent = model
end

-- hasPosts: { left, right }, only for awnings
local function drawWall(folder, base, wall, index, hasPosts)
    local paper = BuildCatalog.Get("Papers", wall.Paper)
    local color, material = toColor(paper.Color), Enum.Material[paper.Material]

    -- from and to are heights
    local function piece(from, to, thickness, pieceColor, pieceMaterial)
        return addPart(folder, wall.Kind, Vector3.new(CELL, to - from, thickness),
            base * CFrame.new(0, (from + to) / 2, 0), pieceColor or color, pieceMaterial or material)
    end

    if wall.Kind == "Wall" then
        piece(0, WALL_HEIGHT, WALL_THICKNESS)
    elseif wall.Kind == "Window" then
        piece(0, 2.8, WALL_THICKNESS)
        piece(7, WALL_HEIGHT, WALL_THICKNESS)
        piece(2.7, 2.95, WALL_THICKNESS + 0.3, TRIM, Enum.Material.Wood)
        piece(6.9, 7.1, WALL_THICKNESS + 0.1, TRIM, Enum.Material.Wood)
        piece(2.95, 6.9, 0.12, Color3.fromRGB(190, 222, 226), Enum.Material.Glass).Transparency = 0.6
    elseif wall.Kind == "Door" then
        piece(7.6, WALL_HEIGHT, WALL_THICKNESS)
        piece(7.4, 7.6, WALL_THICKNESS + 0.2, TRIM, Enum.Material.Wood)
    else
        -- Awning: stripes that slope towards the street
        local stripe = index % 2 == 0 and Color3.fromRGB(246, 242, 232) or color
        piece(7.7, 7.9, 0.2, TRIM, Enum.Material.Wood)
        addPart(folder, wall.Kind, Vector3.new(CELL, 0.12, 3.4),
            base * CFrame.new(0, 7.25, -1.5) * CFrame.Angles(math.rad(-18), 0, 0),
            stripe, Enum.Material.Fabric)

        for side, hasPost in ipairs(hasPosts) do
            if hasPost then
                addPart(folder, wall.Kind, Vector3.new(0.3, 7.8, 0.3),
                    base * CFrame.new(side == 1 and -0.85 or 0.85, 3.9, 0), TRIM, Enum.Material.Wood)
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
            LayoutRules.FLOOR_HEIGHT,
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

        drawWall(folder, base, wall, side == "N" and x or z, { isEnd(-1), isEnd(1) })
    end

    Npc.LetThrough(folder)
    folder.Parent = model
end

-- Closed rooms get a roof by themselves. The layout editor hides this folder.
local function drawRoof(model, building)
    local folder = newFolder(model, "Roof")
    local center = model:GetAttribute("Center")
    local height = LayoutRules.FLOOR_HEIGHT + WALL_HEIGHT

    forEachRun(LayoutRules.GetIndoor(building), function(firstX, lastX, z)
        local frame, length = getRunFrame(center, firstX, lastX, z, height + 0.25)
        addPart(folder, "RoofPart", Vector3.new(length + 1, 0.5, CELL), frame, ROOF, Enum.Material.Slate)

        if z % LIGHT_EVERY == 3 then
            for x = firstX, lastX do
                if x % LIGHT_EVERY == 3 then
                    local lampX, lampZ = LayoutRules.GetCellCenter(x, z)
                    local lamp = addPart(folder, "Lamp", Vector3.new(1.6, 0.25, 1.6),
                        CFrame.new(center + Vector3.new(lampX, height - 0.12, lampZ)),
                        Color3.fromRGB(255, 226, 176), Enum.Material.Neon)
                    local light = Instance.new("PointLight")
                    light.Color = Color3.fromRGB(255, 222, 176)
                    light.Range = 18
                    light.Parent = lamp
                end
            end
        end
    end)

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
        return false, "You need ฿" .. cost .. " in your wallet"
    end

    playerProfile.Economy.Cash -= cost

    return true
end

-- cells: { { X, Z }, ... }. id nil removes the floor.
function BuildingService:BuildFloor(model, building, playerProfile, cells, id)
    local floor = type(id) == "string" and BuildCatalog.Get("Floors", id)

    if type(cells) ~= "table" or #cells > MAX_PIECES or (id ~= nil and not floor) then
        return false, "Invalid floor"
    end

    local changes = {}
    local cost = 0

    for _, cell in ipairs(cells) do
        if type(cell) ~= "table" or not LayoutRules.CanBuildFloor(building, cell.X, cell.Z) then
            return false, "That is outside your lot"
        end

        local place = cell.X .. "," .. cell.Z
        local old = building.Floors[place]

        if old ~= id and not changes[place] then
            changes[place] = true
            cost += (floor and floor.Price or 0)
                - (old and math.floor(BuildCatalog.Get("Floors", old).Price * REFUND_SHARE) or 0)
        end
    end

    local success, problem = pay(playerProfile, cost)

    if not success then
        return false, problem
    end

    for place in pairs(changes) do
        building.Floors[place] = id
    end

    drawFloors(model, building)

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
