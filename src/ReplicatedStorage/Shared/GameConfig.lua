
local GameConfig = {
    -- Server
    MAX_PLAYERS = 20,

    -- Restaurant
    MAX_RESTAURANT_FLOORS = 3,
    STARTING_LAND_DEEDS = 1,

    -- Game information
    GAME_NAME = "Open Restaurant",
    DATA_VERSION = 1,
}

return table.freeze(GameConfig)
