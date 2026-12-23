
local GameConfig = {
    -- Shown in the corner of the screen, to see which code Studio is running
    VERSION = "23 Dec, 17:37",

    -- Server
    MAX_PLAYERS = 20,

    -- Restaurant
    STARTING_LAND_DEEDS = 1,
    CHANGE_KIND_PRICE = 1500,

    -- Menu
    CUSTOM_DISHES = false, -- players making and changing dishes, for the next update
    COOKING_METHODS = { "Fresh", "Fry", "Boil", "Grill", "Bake", "Brew", "Heat" },
    MAX_MENU_ITEMS = 30,
    MAX_PORTIONS = 5,
}

return table.freeze(GameConfig)
