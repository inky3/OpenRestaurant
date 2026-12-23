-- A new restaurant is a food stand: a covered counter with tables outside.
local floors, roofs, walls = {}, {}, {}

for x = 9, 20 do
    for z = 1, 7 do
        floors[x .. "," .. z] = "Stone"
    end
end

for x = 9, 16 do
    for z = 6, 10 do
        floors[x .. "," .. z] = "Oak"
        roofs[x .. "," .. z] = "Slate"
    end

    walls[x .. ",11,N"] = { Kind = "Wall", Paper = "Sage" }
end

for x = 9, 16 do
    walls[x .. ",6,N"] = { Kind = "Awning", Paper = "Sage" }
end

for z = 9, 10 do
    walls["9," .. z .. ",W"] = { Kind = "Wall", Paper = "Sage" }
    walls["17," .. z .. ",W"] = { Kind = "Wall", Paper = "Sage" }
end

local RestaurantProfileTemplate = {
    DataVersion = 4,

    Identity = {
        RestaurantId = "",
        Name = "New Restaurant",
        OwnerUserId = 0,
        PlotId = 0,
        CreatedAt = 0,
    },

    Business = {
        Balance = 0,
        TotalRevenue = 0,
        TotalExpenses = 0,
        TotalOrders = 0,
        TotalCustomers = 0,
        IsOpen = false,
    },

    Menu = {
        Items = {},
    },

    Inventory = {
        Ingredients = {},
    },

    Employees = {},

    SalesHistory = {},
    Transactions = {},

    Settings = {
        OpeningHour = 8,
        ClosingHour = 22,
        CurrencySymbol = "฿",
    },

    Building = {
        -- See LayoutRules for the format.
        Level = 1,
        Storeys = 1,
        Floors = floors,
        Roofs = roofs,
        Walls = walls,
        Furniture = {
            { Uid = 1, Id = "Fridge", X = 9, Z = 9, R = 0 },
            { Uid = 2, Id = "Stove", X = 11, Z = 9, R = 0 },
            { Uid = 3, Id = "PrepCounter", X = 13, Z = 10, R = 0 },
            { Uid = 4, Id = "PlateCounter", X = 15, Z = 10, R = 0 },
            { Uid = 5, Id = "Counter", X = 10, Z = 6, R = 0 },
            { Uid = 6, Id = "Cashier", X = 12, Z = 6, R = 0 },
            { Uid = 7, Id = "Counter", X = 14, Z = 6, R = 0 },
            { Uid = 8, Id = "SmallTable", X = 9, Z = 2, R = 0 },
            { Uid = 9, Id = "SmallTable", X = 17, Z = 2, R = 0 },
            { Uid = 10, Id = "SmallTable", X = 17, Z = 6, R = 0 },
            { Uid = 11, Id = "Plant", X = 9, Z = 1, R = 0 },
            { Uid = 12, Id = "Plant", X = 20, Z = 1, R = 0 },
            { Uid = 13, Id = "Plant", X = 17, Z = 10, R = 0 },
            { Uid = 14, Id = "MenuBoard", X = 9, Z = 5, R = 0 },
            { Uid = 15, Id = "FloorLamp", X = 20, Z = 5, R = 0 },
        },
    },

    Ratings = {
        Stars = 0,
        Taste = 0,
        Service = 0,
        Cleanliness = 0,
        Price = 0,
        Creativity = 0,
        Decoration = 0,
        Variety = 0,
        ReviewCount = 0,
    },
}

return RestaurantProfileTemplate
