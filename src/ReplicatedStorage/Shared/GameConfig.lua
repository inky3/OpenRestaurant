
local GameConfig = {
    -- Shown in the corner of the screen, to see which code Studio is running
    VERSION = "23 Dec, 16:39",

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
