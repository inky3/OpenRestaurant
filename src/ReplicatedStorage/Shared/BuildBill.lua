-- What the changes to a building cost, for the bill on the screen and for the server that
-- takes the money. Moving things and putting them away is free, and selling pays half.
local BuildCatalog = require(script.Parent.BuildCatalog)
local FurnitureCatalog = require(script.Parent.FurnitureCatalog)
local LayoutRules = require(script.Parent.LayoutRules)

local BuildBill = {
    CATEGORIES = { "Kitchen", "Tables", "Decoration", "Floors", "Walls", "Roofs", "Bigger" },
}

local SELL_SHARE = 0.5
local FURNITURE_CATEGORIES = { Kitchen = "Kitchen", Dining = "Tables", Decor = "Decoration", Stairs = "Bigger" }

function BuildBill.GetSellPrice(entry)
    return math.floor(FurnitureCatalog.GetValue(entry) * SELL_SHARE)
end

local function getFurniture(building)
    local byUid = {}

    for _, list in ipairs({ building.Furniture, building.Storage or {} }) do
        for _, entry in ipairs(list) do
            byUid[entry.Uid] = entry
        end
    end

    return byUid
end

local function isSameWall(a, b)
    return a.Kind == b.Kind and a.Paper == b.Paper
end

local function isSame(a, b)
    return a == b
end

-- Returns { Lines, Categories = { [name] = amount }, Total }. A line is { Category, Name,
-- What = "New", "Upgrade" or "Sold", Id (of the furniture or the piece), Count, Amount }, and less than 0 is money back.
function BuildBill.Compare(old, new)
    local bill = { Lines = {}, Categories = {}, Total = 0 }
    local byKey = {}

    local function add(category, name, what, amount, id)
        local key = category .. name .. what
        local line = byKey[key]

        if not line then
            line = { Category = category, Name = name, What = what, Id = id, Count = 0, Amount = 0 }
            byKey[key] = line
            table.insert(bill.Lines, line)
        end

        line.Count += 1
        line.Amount += amount
        bill.Categories[category] = (bill.Categories[category] or 0) + amount
        bill.Total += amount
    end

    local before, after = getFurniture(old), getFurniture(new)

    for uid, entry in pairs(after) do
        local item = FurnitureCatalog.Get(entry.Id)
        local category = FURNITURE_CATEGORIES[item.Category]

        if not before[uid] then
            add(category, item.Name, "New", FurnitureCatalog.GetValue(entry), entry.Id)
        elseif FurnitureCatalog.GetValue(entry) > FurnitureCatalog.GetValue(before[uid]) then
            add(category, item.Name, "Upgrade", FurnitureCatalog.GetValue(entry) - FurnitureCatalog.GetValue(before[uid]), entry.Id)
        end
    end

    for uid, entry in pairs(before) do
        if not after[uid] then
            local item = FurnitureCatalog.Get(entry.Id)
            add(FURNITURE_CATEGORIES[item.Category], item.Name, "Sold", -BuildBill.GetSellPrice(entry), entry.Id)
        end
    end

    local function addPieces(group, compare, getId)
        for place, piece in pairs(new[group]) do
            if not old[group][place] or not compare(piece, old[group][place]) then
                local entry = BuildCatalog.Get(group, getId(piece))
                add(group, entry.Name, "New", entry.Price, entry.Id)
            end
        end

        for place, piece in pairs(old[group]) do
            if not new[group][place] or not compare(piece, new[group][place]) then
                local entry = BuildCatalog.Get(group, getId(piece))
                add(group, entry.Name, "Sold", -math.floor(entry.Price * SELL_SHARE), entry.Id)
            end
        end
    end

    local function getSelf(piece)
        return piece
    end

    addPieces("Floors", isSame, getSelf)
    addPieces("Roofs", isSame, getSelf)
    addPieces("Walls", isSameWall, function(wall)
        return wall.Kind
    end)

    for level = old.Level + 1, new.Level do
        add("Bigger", LayoutRules.LEVELS[level].Name, "New", LayoutRules.LEVELS[level].Price)
    end

    for storey = old.Storeys + 1, new.Storeys do
        add("Bigger", "Floor " .. storey, "New", LayoutRules.STOREY_PRICES[storey])
    end

    table.sort(bill.Lines, function(a, b)
        if a.Category ~= b.Category then
            return table.find(BuildBill.CATEGORIES, a.Category) < table.find(BuildBill.CATEGORIES, b.Category)
        elseif a.Amount ~= b.Amount then
            return a.Amount > b.Amount
        end

        return a.Name .. a.What < b.Name .. b.What
    end)

    return bill
end

return BuildBill
