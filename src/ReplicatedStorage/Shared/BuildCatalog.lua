
-- Floors, roofs, walls and wallpaper that players can build with. Prices are per piece.
local BuildCatalog = {
    Floors = {
        { Id = "Oak", Name = "Oak planks", Price = 5, Color = { 168, 124, 82 }, Material = "WoodPlanks" },
        { Id = "Walnut", Name = "Walnut planks", Price = 6, Color = { 96, 64, 46 }, Material = "WoodPlanks" },
        { Id = "WhiteTile", Name = "White tiles", Price = 6, Color = { 232, 232, 226 }, Material = "CeramicTiles" },
        { Id = "Terracotta", Name = "Terracotta", Price = 6, Color = { 190, 110, 78 }, Material = "CeramicTiles" },
        { Id = "Stone", Name = "Stone paving", Price = 5, Color = { 150, 148, 142 }, Material = "Cobblestone" },
        { Id = "Marble", Name = "Marble", Price = 12, Color = { 236, 232, 226 }, Material = "Marble" },
        { Id = "RedCarpet", Name = "Red carpet", Price = 8, Color = { 146, 44, 48 }, Material = "Fabric" },
        { Id = "GreenCarpet", Name = "Green carpet", Price = 8, Color = { 52, 92, 74 }, Material = "Fabric" },
    },

    Roofs = {
        { Id = "Slate", Name = "Slate roof", Price = 8, Color = { 92, 66, 56 }, Material = "Slate" },
        { Id = "RedTile", Name = "Red roof", Price = 8, Color = { 170, 72, 54 }, Material = "Brick" },
        { Id = "GreenTile", Name = "Green roof", Price = 8, Color = { 70, 112, 84 }, Material = "Slate" },
        { Id = "Wood", Name = "Wooden roof", Price = 8, Color = { 150, 108, 70 }, Material = "WoodPlanks" },
        { Id = "Straw", Name = "Straw roof", Price = 6, Color = { 208, 176, 106 }, Material = "Grass" },
    },

    -- Blocks: nobody can walk through. Closes: counts as a side of a room.
    Walls = {
        { Id = "Wall", Name = "Wall", Price = 15, Blocks = true, Closes = true },
        { Id = "Window", Name = "Window", Price = 25, Blocks = true, Closes = true },
        { Id = "Door", Name = "Doorway", Price = 20, Blocks = false, Closes = true },
        { Id = "Awning", Name = "Awning", Price = 20, Blocks = false, Closes = false },
    },

    Papers = {
        { Id = "Cream", Name = "Cream", Color = { 228, 218, 196 }, Material = "SmoothPlastic" },
        { Id = "Sage", Name = "Sage green", Color = { 142, 164, 136 }, Material = "SmoothPlastic" },
        { Id = "Navy", Name = "Navy", Color = { 48, 66, 96 }, Material = "SmoothPlastic" },
        { Id = "Rose", Name = "Rose", Color = { 214, 158, 152 }, Material = "SmoothPlastic" },
        { Id = "Red", Name = "Red", Color = { 206, 58, 48 }, Material = "SmoothPlastic" },
        { Id = "Mustard", Name = "Mustard", Color = { 214, 168, 78 }, Material = "SmoothPlastic" },
        { Id = "Brick", Name = "Brick", Color = { 160, 84, 66 }, Material = "Brick" },
        { Id = "Wood", Name = "Wood panels", Color = { 132, 90, 58 }, Material = "WoodPlanks" },
        { Id = "Concrete", Name = "Concrete", Color = { 158, 158, 154 }, Material = "Concrete" },
    },
}

local byId = {}

for group, list in pairs(BuildCatalog) do
    byId[group] = {}

    for _, entry in ipairs(list) do
        byId[group][entry.Id] = entry
    end
end

-- group is "Floors", "Roofs", "Walls" or "Papers"
function BuildCatalog.Get(group, id)
    return byId[group][id]
end

return BuildCatalog
