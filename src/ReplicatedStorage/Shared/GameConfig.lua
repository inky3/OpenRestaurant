
local GameConfig = {
    -- Server
    MAX_PLAYERS = 20,

    -- Restaurant
    STARTING_LAND_DEEDS = 1,

    -- Menu
    COOKING_METHODS = { "Fresh", "Fry", "Boil", "Grill", "Bake", "Brew", "Heat" },
    MAX_MENU_ITEMS = 30,
    MAX_PORTIONS = 5,
}

return table.freeze(GameConfig)
