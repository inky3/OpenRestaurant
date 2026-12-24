
local GameConfig = {
    -- Shown in the corner of the screen, to see which code Studio is running
    VERSION = "24 Dec, 14:29",

    -- Server
    MAX_PLAYERS = 20,

    -- Restaurant
    STARTING_LAND_DEEDS = 1,
    PROFILES = 2, -- restaurants that a player can have, one open at a time
    -- What a new profile starts with. The dearest template costs 6,450 to build, so this
    -- is enough to build one like it and to buy food.
    TEMPLATE_CASH = 1000,
    CUSTOM_CASH = 7500,

    -- Menu
    CUSTOM_DISHES = false, -- players making and changing dishes, for the next update
    COOKING_METHODS = { "Fresh", "Fry", "Boil", "Grill", "Bake", "Brew", "Heat" },
    MAX_MENU_ITEMS = 30,
    MAX_PORTIONS = 5,
}

return table.freeze(GameConfig)
