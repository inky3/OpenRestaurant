
-- Size is { width, depth } in grid cells, with the front facing the entrance.
-- Items with a Template come from KitchenModels.rbxm, the others from PartModels.
-- Station is the cooking step a player can do there. Level is the restaurant level
-- that unlocks the item.
-- Special stations do one thing: recipes that want one use it if the restaurant has it,
-- and otherwise the ordinary station for that step. See KitchenRules.
-- Pan is where the food lies, from the middle of the counter top.
-- SkillZone is the part of the skill check slider that is gold; the other zones grow with it.
-- Everything with a SkillZone can be upgraded, see TIERS.
-- Decor is how much an item does for the looks of the place, see GetDecor.
-- Group is where decoration is in the build menu, "More" if there is none.
local FurnitureCatalog = {
    { Id = "Stairs", Name = "Stairs", Category = "Stairs", Price = 500, Size = { 2, 6 }, Level = 2 },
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
        SkillZone = 0.04,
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
    { Id = "Mixer", Name = "Mixer", Category = "Kitchen", Price = 450, Size = { 2, 1 },
        Station = "Prep", Special = true, SkillZone = 0.055, Pan = { 0, 0.35, -0.25 } },
    -- Guests without a table buy from its front, see CaseService.
    { Id = "ServingCase", Name = "Display case", Category = "Kitchen", Price = 600, Size = { 2, 1 },
        Station = "Case" },
    { Id = "DisplayCase", Name = "Cake cabinet", Category = "Kitchen", Price = 320, Size = { 2, 1 },
        Station = "Storage", Special = true },
    { Id = "PlateCounter", Name = "Plate counter", Category = "Kitchen", Price = 200, Size = { 2, 1 },
        Station = "Plate", Pan = { 0.55, 0.12, -0.45 } },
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
    { Id = "BistroTable", Name = "Bistro table (2 seats)", Category = "Dining", Price = 360, Size = { 4, 2 },
        Seats = 2, Decor = 0.5 },
    { Id = "FancyTable", Name = "Candle table (2 seats)", Category = "Dining", Price = 520, Size = { 4, 2 },
        Seats = 2, Decor = 1 },
    { Id = "Booth", Name = "Diner booth (4 seats)", Category = "Dining", Price = 680, Size = { 4, 2 },
        Seats = 4, Decor = 0.5 },
    { Id = "PicnicTable", Name = "Picnic table (4 seats)", Category = "Dining", Price = 600, Size = { 4, 2 },
        Seats = 4 },
    { Id = "TatamiTable", Name = "Tatami table (4 seats)", Category = "Dining", Price = 760, Size = { 4, 2 },
        Seats = 4, Decor = 1 },
    { Id = "SushiBar", Name = "Sushi bar (2 stools)", Category = "Dining", Price = 380, Size = { 2, 2 },
        Seats = 2, Shared = true, Decor = 0.5 },
    { Id = "Lantern", Name = "Red lantern", Category = "Decor", Group = "Lights", Price = 90, Size = { 1, 1 }, Decor = 1 },

    -- These are only in CozyModels2, so they are in the shop once that is imported.
    { Id = "CatBasket", Name = "Sleepy cat", Category = "Decor", Group = "Cozy", Price = 420, Size = { 1, 1 }, Decor = 2.5 },
    { Id = "Teddy", Name = "Teddy bear", Category = "Decor", Group = "Cozy", Price = 320, Size = { 1, 1 }, Decor = 2 },
    { Id = "MushroomLamp", Name = "Mushroom lamp", Category = "Decor", Group = "Cozy", Price = 300, Size = { 1, 1 }, Decor = 2 },
    { Id = "CloudLamp", Name = "Cloud lamp", Category = "Decor", Group = "Cozy", Price = 360, Size = { 1, 1 }, Decor = 2 },
    { Id = "CakeStand", Name = "Party cake", Category = "Decor", Group = "Cozy", Price = 480, Size = { 1, 1 }, Decor = 2.5 },
    { Id = "GiantDonut", Name = "Giant donut", Category = "Decor", Group = "Cozy", Price = 520, Size = { 1, 1 }, Decor = 2.5 },
    { Id = "FlowerCart", Name = "Flower cart", Category = "Decor", Group = "Cozy", Price = 950, Size = { 2, 1 }, Decor = 3.5 },
    { Id = "BreadShelf", Name = "Bread shelf", Category = "Decor", Group = "Cozy", Price = 700, Size = { 2, 1 }, Decor = 3 },
    { Id = "CandyShelf", Name = "Candy bar", Category = "Decor", Group = "Cozy", Price = 850, Size = { 2, 1 }, Decor = 3.5 },
    { Id = "BeanBag", Name = "Bean bag", Category = "Decor", Group = "Cozy", Price = 180, Size = { 1, 1 }, Decor = 1 },
    { Id = "Snowman", Name = "Snowman", Category = "Decor", Group = "Cozy", Price = 260, Size = { 1, 1 }, Decor = 1.5 },
    { Id = "Pumpkins", Name = "Pumpkins", Category = "Decor", Group = "Cozy", Price = 240, Size = { 1, 1 }, Decor = 1.5 },
    { Id = "CocoaMug", Name = "Giant cocoa", Category = "Decor", Group = "Cozy", Price = 400, Size = { 1, 1 }, Decor = 2 },
    { Id = "Monstera", Name = "Big leaf plant", Category = "Decor", Group = "Cozy", Price = 190, Size = { 1, 1 }, Decor = 1.5 },
    { Id = "Birdhouse", Name = "Birdhouse", Category = "Decor", Group = "Cozy", Price = 230, Size = { 1, 1 }, Decor = 1.5 },
    { Id = "DuckTub", Name = "Duck bath", Category = "Decor", Group = "Cozy", Price = 780, Size = { 2, 1 }, Decor = 3 },

    { Id = "Plant", Name = "Plant", Category = "Decor", Group = "Plants", Price = 60, Size = { 1, 1 }, Decor = 1 },
    { Id = "FloorLamp", Name = "Floor lamp", Category = "Decor", Group = "Lights", Price = 90, Size = { 1, 1 }, Decor = 1 },
    { Id = "MenuBoard", Name = "Menu board", Category = "Decor", Price = 80, Size = { 1, 1 }, Decor = 1 },
    { Id = "HalfWall", Name = "Half wall", Category = "Decor", Price = 50, Size = { 1, 1 }, Decor = 0.5 },
    { Id = "FlowerBed", Name = "Flower bed", Category = "Decor", Group = "Plants", Price = 120, Size = { 2, 1 }, Decor = 1 },
    { Id = "Bookshelf", Name = "Bookshelf", Category = "Decor", Price = 260, Size = { 2, 1 }, Decor = 1.5 },
    { Id = "LuckyCat", Name = "Lucky cat", Category = "Decor", Group = "Japan", Price = 350, Size = { 1, 1 }, Decor = 2 },
    { Id = "NeonSign", Name = "Neon sign", Category = "Decor", Group = "Lights", Price = 500, Size = { 2, 1 }, Decor = 2 },
    { Id = "Jukebox", Name = "Jukebox", Category = "Decor", Price = 900, Size = { 2, 1 }, Decor = 3 },
    { Id = "Aquarium", Name = "Aquarium", Category = "Decor", Price = 1200, Size = { 2, 1 }, Decor = 4 },
    { Id = "Fountain", Name = "Fountain", Category = "Decor", Price = 2500, Size = { 2, 2 }, Decor = 5 },
    { Id = "PaperLamp", Name = "Paper lamp", Category = "Decor", Group = "Lights", Price = 130, Size = { 1, 1 }, Decor = 1 },
    { Id = "MoonLamp", Name = "Moon lamp", Category = "Decor", Group = "Lights", Price = 280, Size = { 1, 1 }, Decor = 1.5 },
    { Id = "StreetLamp", Name = "Street lamp", Category = "Decor", Group = "Lights", Price = 200, Size = { 1, 1 }, Decor = 1 },
    { Id = "PartyLights", Name = "Party lights", Category = "Decor", Group = "Lights", Price = 240, Size = { 2, 1 }, Decor = 1.5 },
    { Id = "RosePot", Name = "Roses", Category = "Decor", Group = "Plants", Price = 110, Size = { 1, 1 }, Decor = 1 },
    { Id = "Sunflowers", Name = "Sunflowers", Category = "Decor", Group = "Plants", Price = 120, Size = { 1, 1 }, Decor = 1 },
    { Id = "Lavender", Name = "Lavender", Category = "Decor", Group = "Plants", Price = 150, Size = { 2, 1 }, Decor = 1 },
    { Id = "Tulips", Name = "Tulips", Category = "Decor", Group = "Plants", Price = 150, Size = { 2, 1 }, Decor = 1 },
    { Id = "FlowerArch", Name = "Flower arch", Category = "Decor", Group = "Plants", Price = 480, Size = { 2, 1 }, Decor = 2 },
    { Id = "CherryTree", Name = "Cherry tree", Category = "Decor", Group = "Plants", Price = 900, Size = { 2, 2 }, Decor = 3 },
    { Id = "Armchair", Name = "Armchair", Category = "Decor", Group = "Chairs", Price = 200, Size = { 1, 1 }, Decor = 1 },
    { Id = "Sofa", Name = "Sofa", Category = "Decor", Group = "Chairs", Price = 380, Size = { 2, 1 }, Decor = 1.5 },
    { Id = "RockingChair", Name = "Rocking chair", Category = "Decor", Group = "Chairs", Price = 230, Size = { 1, 1 }, Decor = 1 },
    { Id = "Torii", Name = "Red gate", Category = "Decor", Group = "Japan", Price = 1100, Size = { 4, 1 }, Decor = 3.5 },
    { Id = "KoiPond", Name = "Koi pond", Category = "Decor", Group = "Japan", Price = 1500, Size = { 2, 2 }, Decor = 4 },
    { Id = "ZenGarden", Name = "Zen garden", Category = "Decor", Group = "Japan", Price = 600, Size = { 2, 2 }, Decor = 2.5 },
    { Id = "Bamboo", Name = "Bamboo", Category = "Decor", Group = "Japan", Price = 220, Size = { 2, 1 }, Decor = 1 },
    { Id = "StoneLantern", Name = "Stone lantern", Category = "Decor", Group = "Japan", Price = 260, Size = { 1, 1 }, Decor = 1.5 },
    { Id = "Daruma", Name = "Lucky doll", Category = "Decor", Group = "Japan", Price = 280, Size = { 1, 1 }, Decor = 1.5 },
    { Id = "FoldingScreen", Name = "Folding screen", Category = "Decor", Group = "Japan", Price = 300, Size = { 2, 1 }, Decor = 1.5 },
    { Id = "SakeBarrels", Name = "Sake barrels", Category = "Decor", Group = "Japan", Price = 360, Size = { 2, 1 }, Decor = 2 },
    { Id = "PaperUmbrella", Name = "Paper umbrella", Category = "Decor", Group = "Japan", Price = 240, Size = { 1, 1 }, Decor = 1.5 },
    { Id = "Candles", Name = "Candle stand", Category = "Decor", Group = "Lights", Price = 110, Size = { 1, 1 }, Decor = 1 },
    { Id = "GardenLight", Name = "Garden light", Category = "Decor", Group = "Lights", Price = 60, Size = { 1, 1 }, Decor = 0.5 },
    { Id = "TikiTorch", Name = "Torch", Category = "Decor", Group = "Lights", Price = 120, Size = { 1, 1 }, Decor = 1 },
    { Id = "ArcLamp", Name = "Big arc lamp", Category = "Decor", Group = "Lights", Price = 220, Size = { 2, 1 }, Decor = 1.5 },
    { Id = "LavaLamp", Name = "Lava lamp", Category = "Decor", Group = "Lights", Price = 150, Size = { 1, 1 }, Decor = 1 },
    { Id = "DiscoBall", Name = "Disco ball", Category = "Decor", Group = "Lights", Price = 450, Size = { 1, 1 }, Decor = 2 },
    { Id = "Cactus", Name = "Cactus", Category = "Decor", Group = "Plants", Price = 120, Size = { 1, 1 }, Decor = 1 },
    { Id = "Barrel", Name = "Wooden barrel", Category = "Decor", Price = 90, Size = { 1, 1 }, Decor = 0.5 },
    { Id = "Bench", Name = "Garden bench", Category = "Decor", Group = "Chairs", Price = 160, Size = { 2, 1 }, Decor = 1 },
    { Id = "Parasol", Name = "Parasol", Category = "Decor", Price = 220, Size = { 1, 1 }, Decor = 1.5 },
    { Id = "Bonsai", Name = "Bonsai", Category = "Decor", Group = "Plants", Price = 300, Size = { 1, 1 }, Decor = 2 },
    { Id = "KimchiJars", Name = "Clay jars", Category = "Decor", Price = 280, Size = { 2, 1 }, Decor = 1.5 },
    { Id = "ChristmasTree", Name = "Christmas tree", Category = "Decor", Group = "Plants", Price = 450, Size = { 2, 2 }, Decor = 3 },
    { Id = "WineRack", Name = "Wine rack", Category = "Decor", Price = 420, Size = { 2, 1 }, Decor = 2 },
    { Id = "Clock", Name = "Grandfather clock", Category = "Decor", Price = 600, Size = { 1, 1 }, Decor = 2 },
    { Id = "GumballMachine", Name = "Gumball machine", Category = "Decor", Price = 380, Size = { 1, 1 }, Decor = 2 },
    { Id = "ArcadeMachine", Name = "Arcade machine", Category = "Decor", Price = 1000, Size = { 1, 1 }, Decor = 3 },
    { Id = "Fireplace", Name = "Fireplace", Category = "Decor", Price = 1400, Size = { 2, 1 }, Decor = 4 },
    { Id = "ElephantStatue", Name = "Elephant statue", Category = "Decor", Price = 1800, Size = { 2, 2 }, Decor = 4 },
    { Id = "Piano", Name = "Piano", Category = "Decor", Price = 3000, Size = { 2, 2 }, Decor = 5 },
}

-- What an upgraded station is like. An entry in a building has its Tier, or nil for 1.
-- Zone is times the SkillZone, and Speed is for cooking and for the staff.
local TIERS = {
    { Name = "Basic", Zone = 1, Speed = 1 },
    { Name = "Better", Zone = 1.25, Speed = 1.15, Text = "Gold zone 25% wider, 15% faster" },
    { Name = "Best", Zone = 1.5, Speed = 1.3, Text = "Gold zone 50% wider, 30% faster" },
}
local TIER_PRICE = 1.5 -- times the price of the item, for each tier

local MAX_SAME_DECOR = 3 -- more of the same thing does not look any better
local FLOOR_DECOR, WALL_DECOR = 0.02, 0.05

-- { at least, word }, the best one first
local DECOR_WORDS = { { 13, "Beautiful" }, { 9, "Nice" }, { 5, "Okay" }, { 0, "Plain" } }

local byId = {}

for _, item in ipairs(FurnitureCatalog) do
    byId[item.Id] = item
end

return {
    All = FurnitureCatalog,

    TIERS = TIERS,

    Get = function(id)
        return byId[id]
    end,

    -- What the next tier costs, or nil
    GetUpgradePrice = function(entry)
        local tier = entry.Tier or 1

        return byId[entry.Id].SkillZone and TIERS[tier + 1] and math.floor(byId[entry.Id].Price * TIER_PRICE * tier) or nil
    end,

    -- What the player paid for it, with upgrades
    GetValue = function(entry)
        local value = byId[entry.Id].Price

        for tier = 1, (entry.Tier or 1) - 1 do
            value += math.floor(byId[entry.Id].Price * TIER_PRICE * tier)
        end

        return value
    end,

    -- How nice a building looks, as points and as a word
    GetDecor = function(building)
        local points = 0
        local counts = {}

        for _ in pairs(building.Floors) do
            points += FLOOR_DECOR
        end

        for _ in pairs(building.Walls) do
            points += WALL_DECOR
        end

        for _, entry in ipairs(building.Furniture) do
            counts[entry.Id] = (counts[entry.Id] or 0) + 1

            if counts[entry.Id] <= MAX_SAME_DECOR then
                points += (byId[entry.Id].Decor or 0)
            end
        end

        for _, word in ipairs(DECOR_WORDS) do
            if points >= word[1] then
                return points, word[2]
            end
        end
    end,
}
