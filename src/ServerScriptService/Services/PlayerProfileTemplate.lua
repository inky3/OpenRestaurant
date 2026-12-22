
local PlayerProfileTemplate = {
    DataVersion = 1,

    Economy = {
        Cash = 2000,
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
