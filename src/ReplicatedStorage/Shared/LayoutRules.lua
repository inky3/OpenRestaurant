
-- The restaurant grid. The server and the layout editor use the same rules.
-- A layout is a list of { Uid, Id, X, Z, R }: X and Z are the lowest cell the item
-- covers (X = 1, Z = 1 is the front corner), R is the number of quarter turns.
local FurnitureCatalog = require(script.Parent.FurnitureCatalog)

local LayoutRules = {
    CELL = 2,
    COLUMNS = 20,
    ROWS = 16,
    FLOOR_HEIGHT = 1.5, -- above the middle of the plot
    MAX_ITEMS = 80,
}

local COLUMNS, ROWS, CELL = LayoutRules.COLUMNS, LayoutRules.ROWS, LayoutRules.CELL

-- Always free, so the restaurant can be entered.
local ENTRANCE = { MinX = 10, MaxX = 11, MaxZ = 2 }

local STATION_NAMES = {
    Cashier = "a cashier",
    Bills = "a bill printer",
    Storage = "a fridge",
    Prep = "a prep counter",
    Stove = "a stove",
    Plate = "a plate counter",
}

local function key(x, z)
    return (z - 1) * COLUMNS + x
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

local function getCellCenter(x, z)
    return (x - 0.5 - COLUMNS / 2) * CELL, (z - 0.5 - ROWS / 2) * CELL
end

-- [cell] = Uid
function LayoutRules.GetOccupied(layout, ignoredUid)
    local occupied = {}

    for _, entry in ipairs(layout) do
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

function LayoutRules.GetUidAt(layout, x, z)
    return LayoutRules.GetOccupied(layout)[key(x, z)]
end

local function isWhole(value)
    return type(value) == "number" and value == math.floor(value)
end

function LayoutRules.CanPlace(layout, id, x, z, r, ignoredUid)
    if type(id) ~= "string" or not FurnitureCatalog.Get(id)
        or not isWhole(x) or not isWhole(z) or not isWhole(r) or r < 0 or r > 3 then
        return false, "Invalid placement"
    end

    local width, depth = LayoutRules.GetFootprint(id, r)

    if x < 1 or z < 1 or x + width - 1 > COLUMNS or z + depth - 1 > ROWS then
        return false, "That is outside the restaurant"
    end

    if x <= ENTRANCE.MaxX and x + width - 1 >= ENTRANCE.MinX and z <= ENTRANCE.MaxZ then
        return false, "Keep the entrance clear"
    end

    local occupied = LayoutRules.GetOccupied(layout, ignoredUid)

    for cellX = x, x + width - 1 do
        for cellZ = z, z + depth - 1 do
            if occupied[key(cellX, cellZ)] then
                return false, "Something is already there"
            end
        end
    end

    return true
end

-- Walks from the entrance (or from fromX, fromZ in studs) to the free cell beside the item that is closest to the
-- target (the item's middle by default). Returns { { X, Z }, ... } in studs from the
-- middle of the plot, only the corners, or nil if there is no way.
function LayoutRules.FindPath(layout, entry, targetX, targetZ, fromX, fromZ)
    local occupied = LayoutRules.GetOccupied(layout)
    local width, depth = LayoutRules.GetFootprint(entry.Id, entry.R)

    if not targetX then
        targetX, targetZ = LayoutRules.GetCenter(entry.Id, entry.X, entry.Z, entry.R)
    end

    local start = { X = ENTRANCE.MaxX, Z = 1 }

    if fromX then
        start.X = math.clamp(math.floor(fromX / CELL + COLUMNS / 2) + 1, 1, COLUMNS)
        start.Z = math.clamp(math.floor(fromZ / CELL + ROWS / 2) + 1, 1, ROWS)
    end

    local queue = { start }
    local seen = { [key(start.X, start.Z)] = true }
    local best, bestDistance
    local index = 1

    while queue[index] do
        local cell = queue[index]
        index += 1

        local insideX = cell.X >= entry.X and cell.X < entry.X + width
        local insideZ = cell.Z >= entry.Z and cell.Z < entry.Z + depth
        local besideX = cell.X == entry.X - 1 or cell.X == entry.X + width
        local besideZ = cell.Z == entry.Z - 1 or cell.Z == entry.Z + depth

        if (insideX and besideZ) or (insideZ and besideX) then
            local x, z = getCellCenter(cell.X, cell.Z)
            local distance = (x - targetX) ^ 2 + (z - targetZ) ^ 2

            if not best or distance < bestDistance then
                best, bestDistance = cell, distance
            end
        end

        for _, step in ipairs({ { 0, 1 }, { 1, 0 }, { -1, 0 }, { 0, -1 } }) do
            local x, z = cell.X + step[1], cell.Z + step[2]

            if x >= 1 and z >= 1 and x <= COLUMNS and z <= ROWS
                and not seen[key(x, z)] and not occupied[key(x, z)] then
                seen[key(x, z)] = true
                table.insert(queue, { X = x, Z = z, From = cell, StepX = step[1] })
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
            local x, z = getCellCenter(cell.X, cell.Z)
            table.insert(path, 1, { X = x, Z = z })
        end

        lastStepX = cell.StepX
        cell = cell.From
    end

    return path
end

-- What stops this layout from opening, or nil.
function LayoutRules.GetProblem(layout)
    local reachable = {}
    local hasTable = false

    for _, entry in ipairs(layout) do
        local item = FurnitureCatalog.Get(entry.Id)

        if (item.Station or item.Seats) and LayoutRules.FindPath(layout, entry) then
            if item.Station then
                reachable[item.Station] = true
            else
                hasTable = true
            end
        end
    end

    for _, station in ipairs({ "Cashier", "Bills", "Storage", "Prep", "Stove", "Plate" }) do
        if not reachable[station] then
            return "Your kitchen needs " .. STATION_NAMES[station] .. " you can walk to"
        end
    end

    if not hasTable then
        return "Your restaurant needs a table customers can walk to"
    end
end

return LayoutRules
