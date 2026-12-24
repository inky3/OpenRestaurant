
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
        { Id = "Tatami", Name = "Tatami mats", Price = 10, Color = { 190, 196, 132 }, Material = "Fabric" },
        { Id = "Bamboo", Name = "Bamboo floor", Price = 8, Color = { 214, 186, 122 }, Material = "WoodPlanks" },
        { Id = "BlackTile", Name = "Black tiles", Price = 8, Color = { 52, 54, 60 }, Material = "CeramicTiles" },
        { Id = "BlueTile", Name = "Blue tiles", Price = 8, Color = { 92, 146, 186 }, Material = "CeramicTiles" },
        { Id = "Pebbles", Name = "Pebbles", Price = 6, Color = { 196, 190, 178 }, Material = "Pebble" },
        { Id = "GreenCarpet", Name = "Green carpet", Price = 8, Color = { 52, 92, 74 }, Material = "Fabric" },
    },

    Roofs = {
        { Id = "Slate", Name = "Slate roof", Price = 8, Color = { 92, 66, 56 }, Material = "Slate" },
        { Id = "RedTile", Name = "Red roof", Price = 8, Color = { 170, 72, 54 }, Material = "Brick" },
        { Id = "GreenTile", Name = "Green roof", Price = 8, Color = { 70, 112, 84 }, Material = "Slate" },
        { Id = "Wood", Name = "Wooden roof", Price = 8, Color = { 150, 108, 70 }, Material = "WoodPlanks" },
        { Id = "BlueTile", Name = "Japanese roof", Price = 10, Color = { 58, 72, 96 }, Material = "Slate" },
        { Id = "Straw", Name = "Straw roof", Price = 6, Color = { 208, 176, 106 }, Material = "Grass" },
    },

    -- Blocks: nobody can walk through. Closes: counts as a side of a room. What does not
    -- block but closes is a door.
    Walls = {
        { Id = "Wall", Name = "Wall", Price = 15, Icon = "🧱", Blocks = true, Closes = true },
        { Id = "Window", Name = "Window", Price = 25, Icon = "🖼", Blocks = true, Closes = true },
        { Id = "BigWindow", Name = "Big window", Price = 40, Icon = "🌇", Blocks = true, Closes = true },
        { Id = "ShutterWindow", Name = "Window with shutters", Price = 40, Icon = "🏠", Blocks = true, Closes = true },
        { Id = "FlowerWindow", Name = "Window with flowers", Price = 50, Icon = "🌷", Blocks = true, Closes = true },
        { Id = "StainedGlass", Name = "Colorful window", Price = 60, Icon = "🌈", Blocks = true, Closes = true },
        { Id = "LampWall", Name = "Wall with lamps", Price = 45, Icon = "💡", Blocks = true, Closes = true },
        { Id = "GlassWall", Name = "Glass wall", Price = 45, Icon = "🪟", Blocks = true, Closes = true },
        { Id = "Shoji", Name = "Japanese paper wall", Price = 40, Icon = "🏯", Blocks = true, Closes = true },
        { Id = "Door", Name = "Doorway", Price = 20, Icon = "🚪", Blocks = false, Closes = true },
        { Id = "WoodDoor", Name = "Wooden door", Price = 60, Icon = "🚪", Blocks = false, Closes = true },
        { Id = "GlassDoor", Name = "Glass door", Price = 80, Icon = "🚪", Blocks = false, Closes = true },
        { Id = "Saloon", Name = "Saloon door", Price = 60, Icon = "🤠", Blocks = false, Closes = true },
        { Id = "Noren", Name = "Japanese curtain door", Price = 50, Icon = "🎏", Blocks = false, Closes = true },
        { Id = "PaintedDoor", Name = "Door with a window", Price = 70, Icon = "🚪", Blocks = false, Closes = true },
        { Id = "BarnDoor", Name = "Barn door", Price = 70, Icon = "🐴", Blocks = false, Closes = true },
        { Id = "SlidingDoor", Name = "Japanese sliding door", Price = 70, Icon = "⛩", Blocks = false, Closes = true },
        { Id = "BeadCurtain", Name = "Bead curtain", Price = 50, Icon = "📿", Blocks = false, Closes = true },
        { Id = "Awning", Name = "Awning", Price = 20, Icon = "🎪", Blocks = false, Closes = false },
        { Id = "Fence", Name = "Garden fence", Price = 12, Icon = "🏡", Blocks = true, Closes = false },
        { Id = "FairyLights", Name = "Fairy lights", Price = 35, Icon = "✨", Blocks = false, Closes = false },
        { Id = "HangingLamps", Name = "Hanging lamps", Price = 45, Icon = "🛎", Blocks = false, Closes = false },
    },

    Papers = {
        { Id = "Cream", Name = "Cream", Color = { 228, 218, 196 }, Material = "SmoothPlastic" },
        { Id = "Sage", Name = "Sage green", Color = { 142, 164, 136 }, Material = "SmoothPlastic" },
        { Id = "Navy", Name = "Navy", Color = { 48, 66, 96 }, Material = "SmoothPlastic" },
        { Id = "Rose", Name = "Rose", Color = { 214, 158, 152 }, Material = "SmoothPlastic" },
        { Id = "Red", Name = "Red", Color = { 206, 58, 48 }, Material = "SmoothPlastic" },
        { Id = "Mustard", Name = "Mustard", Color = { 214, 168, 78 }, Material = "SmoothPlastic" },
        { Id = "Sakura", Name = "Sakura", Color = { 244, 190, 206 }, Material = "SmoothPlastic" },
        { Id = "White", Name = "White", Color = { 246, 246, 242 }, Material = "SmoothPlastic" },
        { Id = "Black", Name = "Black", Color = { 46, 46, 50 }, Material = "SmoothPlastic" },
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
