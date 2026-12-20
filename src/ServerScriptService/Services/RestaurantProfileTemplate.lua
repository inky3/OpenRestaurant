
local RestaurantProfileTemplate = {
    DataVersion = 1,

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
    SalesHistory = {},
    Transactions = {},

    Settings = {
        OpeningHour = 8,
        ClosingHour = 22,
        CurrencySymbol = "฿",
    },

    Building = {
        Floors = 1,
        Furniture = {},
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
