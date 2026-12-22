local RestaurantProfileTemplate = {
    DataVersion = 3,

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
        -- See LayoutRules. This is what a new restaurant starts with.
        Furniture = {
            { Uid = 1, Id = "Fridge", X = 1, Z = 15, R = 0 },
            { Uid = 2, Id = "Stove", X = 4, Z = 15, R = 0 },
            { Uid = 3, Id = "PrepCounter", X = 6, Z = 16, R = 0 },
            { Uid = 4, Id = "PlateCounter", X = 8, Z = 16, R = 0 },
            { Uid = 5, Id = "Sink", X = 10, Z = 16, R = 0 },
            { Uid = 6, Id = "RiceCounter", X = 4, Z = 11, R = 0 },
            { Uid = 7, Id = "Shelf", X = 1, Z = 11, R = 3 },
            { Uid = 8, Id = "HalfWall", X = 8, Z = 11, R = 1 },
            { Uid = 9, Id = "HalfWall", X = 8, Z = 12, R = 1 },
            { Uid = 10, Id = "HalfWall", X = 8, Z = 13, R = 1 },
            { Uid = 11, Id = "CafeTable", X = 14, Z = 2, R = 0 },
            { Uid = 12, Id = "CafeTable", X = 14, Z = 8, R = 0 },
            { Uid = 13, Id = "CafeTable", X = 3, Z = 3, R = 0 },
            { Uid = 14, Id = "SmallTable", X = 15, Z = 14, R = 0 },
            { Uid = 15, Id = "Plant", X = 1, Z = 1, R = 0 },
            { Uid = 16, Id = "Plant", X = 20, Z = 1, R = 0 },
            { Uid = 17, Id = "Plant", X = 20, Z = 16, R = 0 },
            { Uid = 18, Id = "FloorLamp", X = 13, Z = 16, R = 0 },
            { Uid = 19, Id = "MenuBoard", X = 8, Z = 1, R = 0 },
            { Uid = 20, Id = "Cashier", X = 8, Z = 3, R = 0 },
            { Uid = 21, Id = "BillCounter", X = 6, Z = 11, R = 2 },
        },
    },

    Ratings = {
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
