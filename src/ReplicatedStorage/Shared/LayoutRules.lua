
-- The building grid of a plot. The server and the layout editor use the same rules.
--
-- A building is { Level, Storeys, Furniture, Floors, Roofs, Walls }:
--   Furniture  list of { Uid, Id, X, Z, R }. X and Z are the lowest cell the item
--              covers, R is the number of quarter turns.
--   Floors     ["x,z"] = floor id
--   Roofs      ["x,z"] = roof id. Closed rooms get a roof without this.
--   Walls      ["x,z,N"] or ["x,z,W"] = { Kind, Paper }. N is the edge at the front
--              of a cell (towards the street), W the edge at its low-X side.
-- X = 1, Z = 1 is a front corner of the plot. Smaller levels use the front middle of it.
--
-- Upper storeys use the same grid with 100 added to Z per storey: Z = 101 is the front
-- row of the second storey. Storeys is how many the player has bought.
local BuildCatalog = require(script.Parent.BuildCatalog)
local FurnitureCatalog = require(script.Parent.FurnitureCatalog)

-- Furniture and walls are designed for 2-stud cells and enlarged by this.
local SCALE = 1.25

local LayoutRules = {
    SCALE = SCALE,
    CELL = 2 * SCALE,
    COLUMNS = 20,
    ROWS = 20,
    FLOOR_HEIGHT = 0.6, -- above the middle of the plot
    MAX_ITEMS = 250,
    WALL_HEIGHT = 10, -- before scaling: 12.5 studs, and Roblox counts 0.28 meters for a stud, so 3.5 meters
    STOREY_HEIGHT = 10.6 * SCALE, -- the floor above is the rest
    STOREY_STEP = 100, -- added to Z per storey
    STOREY_LEVEL = 2, -- from here more storeys can be bought
    STOREY_PRICES = { 0, 25000, 300000 },
    TABLE_ORDER_LEVEL = 3, -- from here customers order at the table and bills are printed
    LEVELS = {
        { Name = "Food stand", Columns = 12, Rows = 10, Price = 0 },
        { Name = "Small restaurant", Columns = 16, Rows = 12, Price = 2500 },
        { Name = "Restaurant", Columns = 18, Rows = 16, Price = 7000 },
        { Name = "Big restaurant", Columns = 20, Rows = 20, Price = 15000 },
    },
}

-- Where customers appear, in studs from the middle of the plot
LayoutRules.STREET_Z = -(LayoutRules.ROWS * LayoutRules.CELL / 2 + 3)

local COLUMNS, ROWS, CELL = LayoutRules.COLUMNS, LayoutRules.ROWS, LayoutRules.CELL
local STEP = LayoutRules.STOREY_STEP

-- Always free and open, so customers can get in.
local ENTRANCE = { MinX = 10, MaxX = 11, Z = 1 }

local STATION_NAMES = {
    Cashier = "a cashier",
    Bills = "a bill printer",
    Storage = "a fridge",
    Prep = "a prep counter",
    Stove = "a stove",
    Plate = "a plate counter",
}

local function key(x, z)
    return x .. "," .. z
end

local function isWhole(value)
    return type(value) == "number" and value == math.floor(value) and math.abs(value) < 1000
end

-- The storey (1 to 3) and the Z within that storey
function LayoutRules.SplitZ(z)
    return math.floor((z - 1) / STEP) + 1, (z - 1) % STEP + 1
end

-- Height above the first storey's floor, in studs
function LayoutRules.GetHeight(z)
    return (LayoutRules.SplitZ(z) - 1) * LayoutRules.STOREY_HEIGHT
end

-- The cells a level may use: minX, maxX, maxZ (minZ is always 1)
function LayoutRules.GetLot(level)
    local size = LayoutRules.LEVELS[level]
    local minX = (COLUMNS - size.Columns) / 2 + 1

    return minX, minX + size.Columns - 1, size.Rows
end

function LayoutRules.TakesTableOrders(level)
    return level >= LayoutRules.TABLE_ORDER_LEVEL
end

function LayoutRules.GetFootprint(id, r)
    local size = FurnitureCatalog.Get(id).Size

    if r % 2 == 1 then
        return size[2], size[1]
    end

    return size[1], size[2]
end

-- Position from the middle of the plot, in studs.
function LayoutRules.GetCenter(id, x, z, r)
    local width, depth = LayoutRules.GetFootprint(id, r)
    local _, inStorey = LayoutRules.SplitZ(z)

    return (x - 1 + width / 2 - COLUMNS / 2) * CELL, (inStorey - 1 + depth / 2 - ROWS / 2) * CELL
end

function LayoutRules.GetCellCenter(x, z)
    local _, inStorey = LayoutRules.SplitZ(z)

    return (x - 0.5 - COLUMNS / 2) * CELL, (inStorey - 0.5 - ROWS / 2) * CELL
end

---------------------------------------------------------------- from the plan to the world

-- On the plan every restaurant has its front at -Z. In the world it faces the way its owner
-- came from: Facing is how many quarter turns, so 0 is -Z, 1 is -X, 2 is +Z and 3 is +X.
function LayoutRules.Turn(turns, x, z)
    for _ = 1, turns do
        x, z = z, -x
    end

    return x, z
end

-- The side of the plot where somebody stands
function LayoutRules.GetFacing(center, position)
    local x, z = position.X - center.X, position.Z - center.Z

    if math.abs(x) > math.abs(z) then
        return x < 0 and 1 or 3
    end

    return z > 0 and 2 or 0
end

local function getFacing(model)
    return model:GetAttribute("Facing") or 0
end

-- From studs on the plan to a point in the world, and back. model is the restaurant.
function LayoutRules.ToWorld(model, x, y, z)
    x, z = LayoutRules.Turn(getFacing(model), x, z)

    return model:GetAttribute("Center") + Vector3.new(x, y, z)
end

function LayoutRules.ToPlan(model, position)
    local offset = position - model:GetAttribute("Center")
    local x, z = LayoutRules.Turn((4 - getFacing(model)) % 4, offset.X, offset.Z)

    return Vector3.new(x, offset.Y, z)
end

-- Like ToWorld, but only the direction
function LayoutRules.ToDirection(model, x, z)
    x, z = LayoutRules.Turn(getFacing(model), x, z)

    return Vector3.new(x, 0, z)
end

-- The CFrame of something that is not turned on the plan
function LayoutRules.GetFrame(model, x, y, z)
    return CFrame.new(LayoutRules.ToWorld(model, x, y, z)) * CFrame.Angles(0, math.rad(getFacing(model) * 90), 0)
end

---------------------------------------------------------------- furniture

-- ["x,z"] = Uid
function LayoutRules.GetOccupied(building, ignoredUid)
    local occupied = {}

    for _, entry in ipairs(building.Furniture) do
        if entry.Uid ~= ignoredUid then
            local width, depth = LayoutRules.GetFootprint(entry.Id, entry.R)

            for x = entry.X, entry.X + width - 1 do
                for z = entry.Z, entry.Z + depth - 1 do
                    occupied[key(x, z)] = entry.Uid

                    -- Stairs also need a hole in the floor above.
                    if entry.Id == "Stairs" then
                        occupied[key(x, z + STEP)] = entry.Uid
                    end
                end
            end
        end
    end

    return occupied
end

function LayoutRules.GetUidAt(building, x, z)
    return LayoutRules.GetOccupied(building)[key(x, z)]
end

function LayoutRules.CanPlace(building, id, x, z, r, ignoredUid)
    local item = type(id) == "string" and FurnitureCatalog.Get(id)

    if not item or not isWhole(x) or not isWhole(z) or not isWhole(r) or r < 0 or r > 3 then
        return false, "Invalid placement"
    end

    if (item.Level or 1) > building.Level then
        return false, "You need a " .. LayoutRules.LEVELS[item.Level].Name:lower() .. " for this"
    end

    local width, depth = LayoutRules.GetFootprint(id, r)
    local minX, maxX, maxZ = LayoutRules.GetLot(building.Level)

    local storey, inStorey = LayoutRules.SplitZ(z)

    if x < minX or x + width - 1 > maxX or inStorey + depth - 1 > maxZ
        or storey < 1 or storey > building.Storeys then
        return false, "That is outside your lot"
    end

    if id == "Stairs" and storey == building.Storeys then
        return false, "Buy a floor above this one first"
    end

    if x <= ENTRANCE.MaxX and x + width - 1 >= ENTRANCE.MinX and z <= ENTRANCE.Z then
        return false, "Keep the entrance clear"
    end

    local occupied = LayoutRules.GetOccupied(building, ignoredUid)

    for cellX = x, x + width - 1 do
        for cellZ = z, z + depth - 1 do
            if occupied[key(cellX, cellZ)] then
                return false, "Something is already there"
            end

            if (cellX > x and building.Walls[key(cellX, cellZ) .. ",W"])
                or (cellZ > z and building.Walls[key(cellX, cellZ) .. ",N"]) then
                return false, "There is a wall in the way"
            end

            if storey > 1 and not building.Floors[key(cellX, cellZ)] then
                return false, "Lay a floor here first"
            end

            if id == "Stairs" then
                local above = key(cellX, cellZ + STEP)

                if occupied[above] or (cellX > x and building.Walls[above .. ",W"])
                    or (cellZ > z and building.Walls[above .. ",N"]) then
                    return false, "Something is in the way on the floor above"
                end
            end
        end
    end

    return true
end

---------------------------------------------------------------- floors and walls

function LayoutRules.CanBuildFloor(building, x, z)
    local minX, maxX, maxZ = LayoutRules.GetLot(building.Level)

    if not isWhole(x) or not isWhole(z) then
        return false
    end

    local storey, inStorey = LayoutRules.SplitZ(z)

    return x >= minX and x <= maxX and inStorey <= maxZ and storey >= 1 and storey <= building.Storeys
end

-- The back and the high-X side of the lot are edges of the next cell.
function LayoutRules.CanBuildWall(building, x, z, side, kind, occupied)
    if not isWhole(x) or not isWhole(z) or (side ~= "N" and side ~= "W") then
        return false
    end

    local minX, maxX, maxZ = LayoutRules.GetLot(building.Level)
    local lastX = side == "W" and maxX + 1 or maxX
    local lastZ = side == "N" and maxZ + 1 or maxZ

    local storey, inStorey = LayoutRules.SplitZ(z)

    if x < minX or x > lastX or inStorey > lastZ or storey < 1 or storey > building.Storeys then
        return false
    end

    if side == "N" and z == ENTRANCE.Z and x >= ENTRANCE.MinX and x <= ENTRANCE.MaxX
        and kind and BuildCatalog.Get("Walls", kind).Blocks then
        return false
    end

    occupied = occupied or LayoutRules.GetOccupied(building)

    local uid = occupied[key(x, z)]
    local other = side == "N" and occupied[key(x, z - 1)] or side == "W" and occupied[key(x - 1, z)]

    return not uid or uid ~= other
end

-- The wall between two neighbouring cells, or nil
local function getWallBetween(building, x, z, otherX, otherZ)
    if x ~= otherX then
        return building.Walls[key(math.max(x, otherX), z) .. ",W"]
    end

    return building.Walls[key(x, math.max(z, otherZ)) .. ",N"]
end

local STEPS = { { 0, 1 }, { 1, 0 }, { -1, 0 }, { 0, -1 } }

-- ["x,z"] = true for every cell of the storey in a closed room. Those get a roof.
function LayoutRules.GetIndoor(building, storey)
    local base = (storey - 1) * STEP
    local outside = { [key(0, base)] = true }
    local queue = { { 0, base } }
    local index = 1

    while queue[index] do
        local x, z = queue[index][1], queue[index][2]
        index += 1

        for _, step in ipairs(STEPS) do
            local nextX, nextZ = x + step[1], z + step[2]
            local wall = getWallBetween(building, x, z, nextX, nextZ)

            if nextX >= 0 and nextZ >= base and nextX <= COLUMNS + 1 and nextZ <= base + ROWS + 1
                and not outside[key(nextX, nextZ)]
                and not (wall and BuildCatalog.Get("Walls", wall.Kind).Closes) then
                outside[key(nextX, nextZ)] = true
                table.insert(queue, { nextX, nextZ })
            end
        end
    end

    local indoor = {}

    for x = 1, COLUMNS do
        for z = base + 1, base + ROWS do
            indoor[key(x, z)] = not outside[key(x, z)] or nil
        end
    end

    return indoor
end

---------------------------------------------------------------- walking

local function isBlocked(building, x, z, otherX, otherZ)
    local wall = getWallBetween(building, x, z, otherX, otherZ)

    return wall ~= nil and BuildCatalog.Get("Walls", wall.Kind).Blocks
end

-- Joins the cells at the bottom and the top of every stairs, both ways.
local function getStairLinks(building)
    local links = {}

    for _, entry in ipairs(building.Furniture) do
        if entry.Id == "Stairs" then
            local width, depth = LayoutRules.GetFootprint("Stairs", entry.R)
            local alongZ = entry.R % 2 == 0
            -- Rotation 0 starts at low Z, rotation 3 at high X.
            local startsLow = entry.R == 0 or entry.R == 1

            for lane = 0, (alongZ and width or depth) - 1 do
                local function getCell(isBottom)
                    local low = isBottom == startsLow

                    if alongZ then
                        return entry.X + lane, low and entry.Z - 1 or entry.Z + depth,
                            entry.X + lane, low and entry.Z or entry.Z + depth - 1
                    end

                    return low and entry.X - 1 or entry.X + width, entry.Z + lane,
                        low and entry.X or entry.X + width - 1, entry.Z + lane
                end

                local bottomX, bottomZ, stepX, stepZ = getCell(true)
                local topX, topZ, lastX, lastZ = getCell(false)

                if not isBlocked(building, bottomX, bottomZ, stepX, stepZ)
                    and not isBlocked(building, topX, topZ + STEP, lastX, lastZ + STEP) then
                    links[key(bottomX, bottomZ)] = { topX, topZ + STEP }
                    links[key(topX, topZ + STEP)] = { bottomX, bottomZ }
                end
            end
        end
    end

    return links
end

-- Walks from the entrance (or from fromX, fromZ, fromY in studs) to the free cell beside the
-- item that is closest to the target (the item's middle by default).
-- Returns { { X, Z, Y }, ... } in studs from the middle of the plot, only the corners
-- (Y is the height of the storey), or nil if there is no way.
function LayoutRules.FindPath(building, entry, targetX, targetZ, fromX, fromZ, fromY)
    local occupied = LayoutRules.GetOccupied(building)
    local minX, maxX, maxZ = LayoutRules.GetLot(building.Level)

    if not targetX then
        targetX, targetZ = LayoutRules.GetCenter(entry.Id, entry.X, entry.Z, entry.R)
    end

    local start = { X = ENTRANCE.MaxX, Z = ENTRANCE.Z }

    if fromX then
        start.X = math.clamp(math.floor(fromX / CELL + COLUMNS / 2) + 1, minX, maxX)
        start.Z = math.clamp(math.floor(fromZ / CELL + ROWS / 2) + 1, 1, maxZ)
            + math.clamp(
                math.floor((fromY - LayoutRules.FLOOR_HEIGHT) / LayoutRules.STOREY_HEIGHT), 0, building.Storeys - 1
            ) * STEP
    end

    local links = getStairLinks(building)
    local queue = { start }
    local seen = { [key(start.X, start.Z)] = true }
    local best, bestDistance
    local index = 1

    local function canStand(x, z)
        local storey, inStorey = LayoutRules.SplitZ(z)

        return x >= minX and x <= maxX and storey >= 1 and inStorey <= maxZ
            and not occupied[key(x, z)]
            and (storey == 1 or building.Floors[key(x, z)] ~= nil)
    end

    while queue[index] do
        local cell = queue[index]
        index += 1

        local link = links[key(cell.X, cell.Z)]

        if link and canStand(link[1], link[2]) and not seen[key(link[1], link[2])] then
            seen[key(link[1], link[2])] = true
            table.insert(queue, { X = link[1], Z = link[2], From = cell, StepX = "stairs" })
        end

        for _, step in ipairs(STEPS) do
            local x, z = cell.X + step[1], cell.Z + step[2]

            if not isBlocked(building, cell.X, cell.Z, x, z) then
                if occupied[key(x, z)] == entry.Uid then
                    local centerX, centerZ = LayoutRules.GetCellCenter(cell.X, cell.Z)
                    local distance = (centerX - targetX) ^ 2 + (centerZ - targetZ) ^ 2

                    if not best or distance < bestDistance then
                        best, bestDistance = cell, distance
                    end
                elseif not seen[key(x, z)] and canStand(x, z) then
                    seen[key(x, z)] = true
                    table.insert(queue, { X = x, Z = z, From = cell, StepX = step[1] })
                end
            end
        end
    end

    if not best then
        return nil
    end

    local path = {}
    local cell = best
    local lastStepX

    while cell do
        if cell == best or cell == start or cell.StepX ~= lastStepX then
            local x, z = LayoutRules.GetCellCenter(cell.X, cell.Z)
            table.insert(path, 1, { X = x, Z = z, Y = LayoutRules.GetHeight(cell.Z) })
        end

        lastStepX = cell.StepX
        cell = cell.From
    end

    return path
end

-- What stops this building from opening, or nil.
function LayoutRules.GetProblem(building)
    local reachable = {}
    local hasTable = false

    for _, entry in ipairs(building.Furniture) do
        local item = FurnitureCatalog.Get(entry.Id)

        if (item.Station or item.Seats) and LayoutRules.FindPath(building, entry) then
            if item.Station then
                reachable[item.Station] = reachable[item.Station] or not item.Special
            else
                hasTable = true
            end
        end
    end

    for _, station in ipairs({ "Cashier", "Bills", "Storage", "Prep", "Stove", "Plate" }) do
        if not reachable[station]
            and (station ~= "Bills" or LayoutRules.TakesTableOrders(building.Level)) then
            return "You need " .. STATION_NAMES[station] .. " you can walk to"
        end
    end

    if not hasTable then
        return "You need a table customers can walk to"
    end
end

return LayoutRules
