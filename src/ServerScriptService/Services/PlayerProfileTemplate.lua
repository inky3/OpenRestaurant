
local PlayerProfileTemplate = {
    DataVersion = 1,

    -- The wallet. While a restaurant is open this is the wallet of its save, which has a
    -- Slot. Otherwise it is what the player earned by helping others.
    Economy = {
        Cash = 0,
    },

    -- Plots belong to one server, so this is reset on every join.
    Land = {
        Deeds = 1,
        OwnedPlotIds = {},
    },

    -- Restaurant profiles. They are saved here and placed again when a plot is claimed.
    Restaurants = {},

    Settings = {
        MusicEnabled = true,
        SoundEnabled = true,
    },
}

return PlayerProfileTemplate
