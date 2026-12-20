
local IngredientCatalog = {
    {
        Id = "flour",
        Name = "Wheat Flour",
        Category = "Dry Goods",
        Description = "A basic ingredient for dough and pastries.",
        Price = 25,
        Unit = "kg",
        Icon = "🌾",
    },
    {
        Id = "rice",
        Name = "Rice",
        Category = "Grains",
        Description = "A staple ingredient for many dishes.",
        Price = 35,
        Unit = "kg",
        Icon = "🍚",
    },
    {
        Id = "egg",
        Name = "Egg",
        Category = "Dairy & Eggs",
        Description = "Useful for baking, sauces and breakfast.",
        Price = 8,
        Unit = "piece",
        Icon = "🥚",
    },
    {
        Id = "milk",
        Name = "Milk",
        Category = "Dairy & Eggs",
        Description = "A versatile ingredient for drinks and cooking.",
        Price = 30,
        Unit = "liter",
        Icon = "🥛",
    },
    {
        Id = "beef",
        Name = "Beef",
        Category = "Meat",
        Description = "A protein ingredient for hearty dishes.",
        Price = 120,
        Unit = "kg",
        Icon = "🥩",
    },
    {
        Id = "chicken",
        Name = "Chicken",
        Category = "Meat",
        Description = "A versatile everyday protein.",
        Price = 75,
        Unit = "kg",
        Icon = "🍗",
    },
    {
        Id = "tomato",
        Name = "Tomato",
        Category = "Vegetables",
        Description = "Fresh tomatoes for sauces and salads.",
        Price = 20,
        Unit = "kg",
        Icon = "🍅",
    },
    {
        Id = "cheese",
        Name = "Cheese",
        Category = "Dairy & Eggs",
        Description = "Adds richness to meals and snacks.",
        Price = 95,
        Unit = "kg",
        Icon = "🧀",
    },
}

local byId = {}

for _, ingredient in ipairs(IngredientCatalog) do
    byId[ingredient.Id] = ingredient
end

return {
    All = IngredientCatalog,

    Get = function(id)
        return byId[id]
    end,
}
