-- See RestaurantKinds for Kind, Building and the first dishes. Slot and Economy (the
-- wallet) are set by RestaurantProfileService.
local RestaurantProfileTemplate = {
    DataVersion = 9,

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
    Case = {}, -- see CaseService
    DishStars = {}, -- [RecipeId] = 0 to 3, the best that a player made

    SalesHistory = {},
    Transactions = {},

    Settings = {
        OpeningHour = 8,
        ClosingHour = 22,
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
