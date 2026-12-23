
-- Size is { width, depth } in grid cells, with the front facing the entrance.
-- Items with a Template come from KitchenModels.rbxm, the others from PartModels.
-- Station is the cooking step a player can do there. Level is the restaurant level
-- that unlocks the item.
-- Special stations do one thing: recipes that want one use it if the restaurant has it,
-- and otherwise the ordinary station for that step. See KitchenRules.
-- Pan is where the food lies, from the middle of the counter top.
-- SkillZone is the part of the skill check slider that is gold; the other zones grow with it.
local FurnitureCatalog = {
    { Id = "Stairs", Name = "Stairs", Category = "Decor", Price = 500, Size = { 2, 6 }, Level = 2 },
    { Id = "Cashier", Name = "Cashier", Category = "Dining", Price = 250, Size = { 2, 1 },
        Station = "Cashier" },
    { Id = "BillCounter", Name = "Bill printer", Category = "Kitchen", Price = 200, Size = { 2, 1 },
        Station = "Bills", Level = 3 },
    { Id = "Fridge", Name = "Fridge", Category = "Kitchen", Price = 600, Size = { 2, 2 },
        Station = "Storage", Template = "Fridge", Yaw = 90 },
    { Id = "PrepCounter", Name = "Prep counter", Category = "Kitchen", Price = 300, Size = { 2, 1 },
        Station = "Prep", SkillZone = 0.045, Pan = { -0.5, 0.16, 0 } },
    { Id = "Stove", Name = "Stove", Category = "Kitchen", Price = 800, Size = { 2, 2 },
        Station = "Stove", Template = "stove", Scale = 0.8,
        SkillZone = 0.04, -- a better stove could get more
        Pan = { -0.7, 0.25, -0.7 },
        Extra = { Template = "Frying Pan", Scale = 0.45, Position = { -0.7, 3, -0.7 } } },
    { Id = "NoodlePot", Name = "Noodle pot", Category = "Kitchen", Price = 500, Size = { 2, 1 },
        Station = "Stove", Special = true, SkillZone = 0.04, Pan = { 0, 0.95, 0 } },
    { Id = "Oven", Name = "Oven", Category = "Kitchen", Price = 700, Size = { 2, 1 },
        Station = "Stove", Special = true, SkillZone = 0.04, Pan = { 0, -0.85, -0.55 } },
    { Id = "Microwave", Name = "Microwave", Category = "Kitchen", Price = 350, Size = { 2, 1 },
        Station = "Stove", Special = true, SkillZone = 0.04, Pan = { -0.3, 0.35, -0.2 } },
    { Id = "CoffeeMachine", Name = "Espresso machine", Category = "Kitchen", Price = 600, Size = { 2, 1 },
        Station = "Stove", Special = true, SkillZone = 0.04, Pan = { 0, 0.2, -0.55 } },
    { Id = "Grinder", Name = "Coffee grinder", Category = "Kitchen", Price = 250, Size = { 2, 1 },
        Station = "Prep", Special = true, SkillZone = 0.045, Pan = { -0.5, 0.16, 0 } },
    { Id = "DisplayCase", Name = "Cake display", Category = "Kitchen", Price = 320, Size = { 2, 1 },
        Station = "Storage", Special = true },
    { Id = "PlateCounter", Name = "Plate counter", Category = "Kitchen", Price = 200, Size = { 2, 1 },
        Station = "Plate" },
    { Id = "Sink", Name = "Sink", Category = "Kitchen", Price = 250, Size = { 2, 1 } },
    { Id = "Counter", Name = "Counter", Category = "Kitchen", Price = 150, Size = { 2, 1 } },
    { Id = "RiceCounter", Name = "Rice cooker", Category = "Kitchen", Price = 350, Size = { 2, 1 },
        Extra = { Template = "ZOFLR Rice Cooker XL", Scale = 0.8, Yaw = 180, Position = { 0, 3, 0 } } },
    { Id = "Shelf", Name = "Shelf", Category = "Kitchen", Price = 200, Size = { 2, 1 } },

    { Id = "CafeTable", Name = "Cafe table (4 seats)", Category = "Dining", Price = 500, Size = { 4, 4 },
        Seats = 4, Template = "restaurant table & chairs for cafe", Scale = 0.93 },
    { Id = "SmallTable", Name = "Small table (2 seats)", Category = "Dining", Price = 300, Size = { 4, 2 },
        Seats = 2 },
    -- Shared: people who do not know each other sit next to each other here.
    { Id = "BarCounter", Name = "Bar counter (2 stools)", Category = "Dining", Price = 280, Size = { 2, 2 },
        Seats = 2, Shared = true },
    { Id = "Lantern", Name = "Red lantern", Category = "Decor", Price = 90, Size = { 1, 1 } },

    { Id = "Plant", Name = "Plant", Category = "Decor", Price = 60, Size = { 1, 1 } },
    { Id = "FloorLamp", Name = "Floor lamp", Category = "Decor", Price = 90, Size = { 1, 1 } },
    { Id = "MenuBoard", Name = "Menu board", Category = "Decor", Price = 80, Size = { 1, 1 } },
    { Id = "HalfWall", Name = "Half wall", Category = "Decor", Price = 50, Size = { 1, 1 } },
}

local byId = {}

for _, item in ipairs(FurnitureCatalog) do
    byId[item.Id] = item
end

return {
    All = FurnitureCatalog,

    Get = function(id)
        return byId[id]
    end,
}
