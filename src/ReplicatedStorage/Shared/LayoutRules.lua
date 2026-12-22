
-- The building grid of a plot. The server and the layout editor use the same rules.
--
-- A building is { Level, Furniture, Floors, Walls }:
--   Furniture  list of { Uid, Id, X, Z, R }. X and Z are the lowest cell the item
--              covers, R is the number of quarter turns.
--   Floors     ["x,z"] = floor id
--   Walls      ["x,z,N"] or ["x,z,W"] = { Kind, Paper }. N is the edge at the front
--              of a cell (towards the street), W the edge at its low-X side.
-- X = 1, Z = 1 is a front corner of the plot. Smaller levels use the front middle of it.
local BuildCatalog = require(script.Parent.BuildCatalog)
local FurnitureCatalog = require(script.Parent.FurnitureCatalog)

local LayoutRules = {
    CELL = 2,
    COLUMNS = 28,
    ROWS = 28,
    FLOOR_HEIGHT = 0.6, -- above the middle of the plot
    MAX_ITEMS = 120,
    TABLE_ORDER_LEVEL = 3, -- from here customers order at the table and bills are printed
    LEVELS = {
        { Name = "Food stand", Columns = 12, Rows = 10, Price = 0, Customers = 4 },
        { Name = "Small restaurant", Columns = 16, Rows = 14, Price = 2500, Customers = 6 },
        { Name = "Restaurant", Columns = 22, Rows = 20, Price = 7000, Customers = 8 },
        { Name = "Big restaurant", Columns = 28, Rows = 28, Price = 15000, Customers = 12 },
    },
}

local COLUMNS, ROWS, CELL = LayoutRules.COLUMNS, LayoutRules.ROWS, LayoutRules.CELL

-- Always free and open, so customers can get in.
local ENTRANCE = { MinX = 14, MaxX = 15, Z = 1 }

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
    return type(value) == "number" and value == math.floor(value) and math.abs(value) < 100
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

    return (x - 1 + width / 2 - COLUMNS / 2) * CELL, (z - 1 + depth / 2 - ROWS / 2) * CELL
end

function LayoutRules.GetCellCenter(x, z)
    return (x - 0.5 - COLUMNS / 2) * CELL, (z - 0.5 - ROWS / 2) * CELL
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

    if x < minX or z < 1 or x + width - 1 > maxX or z + depth - 1 > maxZ then
        return false, "That is outside your lot"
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
        end
    end

    return true
end

---------------------------------------------------------------- floors and walls

function LayoutRules.CanBuildFloor(building, x, z)
    local minX, maxX, maxZ = LayoutRules.GetLot(building.Level)

    return isWhole(x) and isWhole(z) and x >= minX and x <= maxX and z >= 1 and z <= maxZ
end

-- The back and the high-X side of the lot are edges of the next cell.
function LayoutRules.CanBuildWall(building, x, z, side, kind, occupied)
    if not isWhole(x) or not isWhole(z) or (side ~= "N" and side ~= "W") then
        return false
    end

    local minX, maxX, maxZ = LayoutRules.GetLot(building.Level)
    local lastX = side == "W" and maxX + 1 or maxX
    local lastZ = side == "N" and maxZ + 1 or maxZ

    if x < minX or x > lastX or z < 1 or z > lastZ then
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

-- ["x,z"] = true for every cell in a closed room. Those get a roof.
function LayoutRules.GetIndoor(building)
    local outside = { ["0,0"] = true }
    local queue = { { 0, 0 } }
    local index = 1

    while queue[index] do
        local x, z = queue[index][1], queue[index][2]
        index += 1

        for _, step in ipairs(STEPS) do
            local nextX, nextZ = x + step[1], z + step[2]
            local wall = getWallBetween(building, x, z, nextX, nextZ)

            if nextX >= 0 and nextZ >= 0 and nextX <= COLUMNS + 1 and nextZ <= ROWS + 1
                and not outside[key(nextX, nextZ)]
                and not (wall and BuildCatalog.Get("Walls", wall.Kind).Closes) then
                outside[key(nextX, nextZ)] = true
                table.insert(queue, { nextX, nextZ })
            end
        end
    end

    local indoor = {}

    for x = 1, COLUMNS do
        for z = 1, ROWS do
            indoor[key(x, z)] = not outside[key(x, z)] or nil
        end
    end

    return indoor
end

---------------------------------------------------------------- walking

-- Walks from the entrance (or from fromX, fromZ in studs) to the free cell beside the
-- item that is closest to the target (the item's middle by default).
-- Returns { { X, Z }, ... } in studs from the middle of the plot, only the corners,
-- or nil if there is no way.
function LayoutRules.FindPath(building, entry, targetX, targetZ, fromX, fromZ)
    local occupied = LayoutRules.GetOccupied(building)
    local minX, maxX, maxZ = LayoutRules.GetLot(building.Level)

    if not targetX then
        targetX, targetZ = LayoutRules.GetCenter(entry.Id, entry.X, entry.Z, entry.R)
    end

    local start = { X = ENTRANCE.MaxX, Z = ENTRANCE.Z }

    if fromX then
        start.X = math.clamp(math.floor(fromX / CELL + COLUMNS / 2) + 1, minX, maxX)
        start.Z = math.clamp(math.floor(fromZ / CELL + ROWS / 2) + 1, 1, maxZ)
    end

    local queue = { start }
    local seen = { [key(start.X, start.Z)] = true }
    local best, bestDistance
    local index = 1

    while queue[index] do
        local cell = queue[index]
        index += 1

        for _, step in ipairs(STEPS) do
            local x, z = cell.X + step[1], cell.Z + step[2]
            local wall = getWallBetween(building, cell.X, cell.Z, x, z)

            if not wall or not BuildCatalog.Get("Walls", wall.Kind).Blocks then
                if occupied[key(x, z)] == entry.Uid then
                    local centerX, centerZ = LayoutRules.GetCellCenter(cell.X, cell.Z)
                    local distance = (centerX - targetX) ^ 2 + (centerZ - targetZ) ^ 2

                    if not best or distance < bestDistance then
                        best, bestDistance = cell, distance
                    end
                elseif x >= minX and z >= 1 and x <= maxX and z <= maxZ
                    and not seen[key(x, z)] and not occupied[key(x, z)] then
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
            table.insert(path, 1, { X = x, Z = z })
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
                reachable[item.Station] = true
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
