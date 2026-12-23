
-- What a player can open first. Each kind has its own layout and standard menu; after
-- that every restaurant can grow into anything.
-- See LayoutRules for the building format. Dishes unlock from first to last.
local RestaurantKinds = {}

-- Calls callback("x,z") for a block of cells.
local function forCells(minX, maxX, minZ, maxZ, callback)
    for x = minX, maxX do
        for z = minZ, maxZ do
            callback(x .. "," .. z)
        end
    end
end

-- furniture: { { Id, X, Z }, ... }
local function newBuilding(furniture)
    local building = { Level = 1, Storeys = 1, Floors = {}, Roofs = {}, Walls = {}, Furniture = {} }

    for uid, item in ipairs(furniture) do
        building.Furniture[uid] = { Uid = uid, Id = item[1], X = item[2], Z = item[3], R = 0 }
    end

    return building
end

-- Walls at the back and at the sides of a kitchen.
local function addKitchenWalls(building, minX, maxX, minZ, maxZ, paper)
    for x = minX, maxX do
        building.Walls[x .. "," .. maxZ + 1 .. ",N"] = { Kind = "Wall", Paper = paper }
    end

    for z = minZ, maxZ do
        building.Walls[minX .. "," .. z .. ",W"] = { Kind = "Wall", Paper = paper }
        building.Walls[maxX + 1 .. "," .. z .. ",W"] = { Kind = "Wall", Paper = paper }
    end
end

-- A covered counter with tables outside
local function buildThai()
    local building = newBuilding({
        { "Fridge", 9, 9 }, { "Stove", 11, 9 }, { "PrepCounter", 13, 10 }, { "PlateCounter", 15, 10 },
        { "Counter", 10, 6 }, { "Cashier", 12, 6 }, { "Counter", 14, 6 },
        { "SmallTable", 9, 2 }, { "SmallTable", 17, 2 }, { "SmallTable", 17, 6 },
        { "Plant", 9, 1 }, { "Plant", 20, 1 }, { "Plant", 17, 10 },
        { "MenuBoard", 9, 5 }, { "FloorLamp", 20, 5 },
    })

    forCells(9, 20, 1, 7, function(cell)
        building.Floors[cell] = "Stone"
    end)
    forCells(9, 16, 6, 10, function(cell)
        building.Floors[cell] = "Oak"
        building.Roofs[cell] = "Slate"
    end)
    addKitchenWalls(building, 9, 16, 9, 10, "Sage")

    for x = 9, 16 do
        building.Walls[x .. ",6,N"] = { Kind = "Awning", Paper = "Sage" }
    end

    return building
end

-- A street bar: guests sit on stools at the counter, right in front of the cook
local function buildRamen()
    local building = newBuilding({
        { "Fridge", 9, 9 }, { "Stove", 11, 9 }, { "PrepCounter", 13, 10 }, { "PlateCounter", 15, 10 },
        { "Counter", 17, 10 },
        { "BarCounter", 9, 5 }, { "BarCounter", 11, 5 }, { "Cashier", 13, 6 },
        { "BarCounter", 15, 5 }, { "BarCounter", 17, 5 },
        { "Lantern", 9, 3 }, { "Lantern", 18, 3 }, { "MenuBoard", 11, 2 }, { "Plant", 20, 1 }, { "Plant", 9, 1 },
    })

    forCells(9, 20, 1, 6, function(cell)
        building.Floors[cell] = "Stone"
    end)
    forCells(9, 18, 7, 10, function(cell)
        building.Floors[cell] = "Walnut"
        building.Roofs[cell] = "Slate"
    end)
    addKitchenWalls(building, 9, 18, 9, 10, "Wood")

    for x = 9, 18 do
        building.Walls[x .. ",7,N"] = { Kind = "Awning", Paper = "Red" }
    end

    return building
end

-- A small bright room with windows, and tables outside
local function buildCafe()
    local building = newBuilding({
        { "Fridge", 9, 9 }, { "Stove", 11, 9 }, { "PrepCounter", 13, 10 }, { "PlateCounter", 15, 10 },
        { "CoffeeMachine", 17, 10 },
        { "Counter", 9, 7 }, { "Counter", 11, 7 }, { "Cashier", 13, 7 }, { "DisplayCase", 15, 7 },
        { "SmallTable", 9, 5 }, { "SmallTable", 9, 2 }, { "SmallTable", 17, 2 },
        { "Plant", 18, 5 }, { "Plant", 20, 5 }, { "MenuBoard", 13, 2 },
    })

    forCells(9, 20, 1, 4, function(cell)
        building.Floors[cell] = "Terracotta"
    end)
    forCells(9, 18, 5, 10, function(cell)
        building.Floors[cell] = "WhiteTile"
        building.Roofs[cell] = "RedTile"
    end)
    addKitchenWalls(building, 9, 18, 5, 10, "Rose")

    for x = 9, 18 do
        local kind = (x == 14 or x == 15) and "Door" or "Window"
        building.Walls[x .. ",5,N"] = { Kind = kind, Paper = "Rose" }
    end

    return building
end

RestaurantKinds.All = {
    {
        Id = "Thai",
        Name = "Made to order",
        Description = "Fried rice, basil chicken, tom yum. A food stand with tables outside.",
        Color = Color3.fromRGB(74, 190, 120),
        Pictures = { "rice", "egg", "chili" },
        Build = buildThai,
        Dishes = {
            { Name = "Iced Water", Method = "Fresh", Ingredients = { "water", "ice" },
                Tip = "Take both from the fridge, put them together at the plate counter, then serve." },
            { Name = "Fried Egg on Rice", Method = "Fry", Ingredients = { "egg", "rice" },
                Tip = "Put the food in the pan. Press E when the marker is in the green zone, and take it off when READY." },
            { Name = "Thai Iced Tea", Method = "Fresh", Ingredients = { "tea", "milk", "ice" },
                Tip = "The bill ticks off every ingredient. Check it before you leave the fridge." },
            { Name = "Tomato Cheese Salad", Method = "Fresh", Ingredients = { "tomato", "cheese", "onion", "basil" },
                Tip = "Some food has to be cut. Tap E at the prep counter until everything is chopped." },
            { Name = "Chicken Fried Rice", Method = "Fry", Ingredients = { "chicken", "rice", "egg", "garlic" },
                Tip = "Chop first, then fry. Harder dishes need more hits in the green zone, and customers pay extra for them." },
            { Name = "Iced Lime Water", Method = "Fresh", Ingredients = { "lime", "water", "ice" },
                Tip = "Drinks are quick. Serve them first when many customers are waiting." },
            { Name = "Tom Yum Noodles", Method = "Boil", Ingredients = { "shrimp", "noodle", "chili", "garlic" },
                Tip = "Boiling takes longer. Customers do not like raw shrimp!" },
            { Name = "Basil Chicken Rice", Method = "Fry", Ingredients = { "chicken", "basil", "chili", "garlic", "rice" },
                Tip = "Ingredients that go well together taste better, and better taste means more stars." },
            { Name = "Grilled Beef", Method = "Grill", Ingredients = { "beef", "onion", "garlic" },
                Tip = "Beef is expensive, so this dish earns more. Burnt beef earns bad reviews." },
            { Name = "Margherita Pizza", Method = "Bake", Ingredients = { "flour", "tomato", "cheese", "basil" },
                Tip = "Baking is the slowest. Next, create a dish of your own in MANAGE > Menu!" },
        },
    },
    {
        Id = "Ramen",
        Name = "Ramen bar",
        Description = "Hot bowls at a street counter. Guests sit right in front of you.",
        Color = Color3.fromRGB(240, 90, 80),
        Pictures = { "noodle", "pork", "seaweed" },
        Build = buildRamen,
        Dishes = {
            { Name = "Iced Green Tea", Method = "Fresh", Ingredients = { "tea", "water", "ice" },
                Tip = "Take everything from the fridge, put it together at the plate counter, then serve." },
            { Name = "Simple Ramen", Method = "Boil", Ingredients = { "noodle", "egg" },
                Tip = "Put the food in the pan. Press E when the marker is in the green zone, and take it off when READY." },
            { Name = "Seaweed Ramen", Method = "Boil", Ingredients = { "noodle", "seaweed", "egg" },
                Tip = "The bill ticks off every ingredient. Check it before you leave the fridge." },
            { Name = "Pork Ramen", Method = "Boil", Ingredients = { "pork", "noodle", "egg", "garlic" },
                Tip = "Some food has to be cut. Tap E at the prep counter until everything is chopped." },
            { Name = "Seaweed Egg Rice", Method = "Fry", Ingredients = { "rice", "egg", "seaweed" },
                Tip = "The bill says how to cook. Frying is faster than boiling." },
            { Name = "Iced Lime Tea", Method = "Fresh", Ingredients = { "lime", "tea", "ice" },
                Tip = "Drinks are quick. Serve them first when many customers are waiting." },
            { Name = "Spicy Pork Ramen", Method = "Boil", Ingredients = { "pork", "noodle", "chili", "garlic" },
                Tip = "Harder dishes need more hits in the green zone, and customers pay extra for them." },
            { Name = "Shrimp Ramen", Method = "Boil", Ingredients = { "shrimp", "noodle", "seaweed", "garlic" },
                Tip = "Ingredients that go well together taste better, and better taste means more stars." },
            { Name = "Grilled Pork Rice", Method = "Grill", Ingredients = { "pork", "rice", "onion", "garlic" },
                Tip = "Do not leave the grill alone. Burnt pork earns bad reviews." },
            { Name = "Big Bowl Special", Method = "Boil", Ingredients = { "pork", "beef", "noodle", "egg", "garlic" },
                Tip = "Your best bowl. Next, create a dish of your own in MANAGE > Menu!" },
        },
    },
    {
        Id = "Cafe",
        Name = "Cafe",
        Description = "Coffee, pancakes and cake in a bright little room.",
        Color = Color3.fromRGB(255, 150, 180),
        Pictures = { "coffee", "strawberry", "chocolate" },
        Build = buildCafe,
        Dishes = {
            { Name = "Iced Milk", Method = "Fresh", Ingredients = { "milk", "ice" },
                Tip = "Take both from the fridge, put them together at the plate counter, then serve." },
            { Name = "Egg Toast", Method = "Fry", Ingredients = { "flour", "egg" },
                Tip = "Put the food in the pan. Press E when the marker is in the green zone, and take it off when READY." },
            { Name = "Iced Coffee", Method = "Fresh", Ingredients = { "coffee", "milk", "ice" },
                Tip = "The bill ticks off every ingredient. Check it before you leave the fridge." },
            { Name = "Strawberry Milk", Method = "Fresh", Ingredients = { "strawberry", "milk", "ice" },
                Tip = "Some food has to be cut. Tap E at the prep counter until everything is chopped." },
            { Name = "Pancakes", Method = "Fry", Ingredients = { "flour", "milk", "egg" },
                Tip = "Customers pay extra when you hit the green zone every time." },
            { Name = "Hot Chocolate", Method = "Boil", Ingredients = { "chocolate", "milk" },
                Tip = "The bill says how to cook. Boiling takes longer than frying." },
            { Name = "Strawberry Pancakes", Method = "Fry", Ingredients = { "flour", "milk", "egg", "strawberry" },
                Tip = "Harder dishes need more hits in the green zone. Chop first, then fry." },
            { Name = "Cheese Tomato Toast", Method = "Bake", Ingredients = { "flour", "cheese", "tomato" },
                Tip = "Baking is the slowest. Serve a drink to someone else while you wait." },
            { Name = "Mocha", Method = "Fresh", Ingredients = { "coffee", "chocolate", "milk", "ice" },
                Tip = "Ingredients that go well together taste better, and better taste means more stars." },
            { Name = "Chocolate Cake", Method = "Bake", Ingredients = { "flour", "egg", "milk", "chocolate", "strawberry" },
                Tip = "Your best cake. Next, create a dish of your own in MANAGE > Menu!" },
        },
    },
}

local byId = {}

for _, kind in ipairs(RestaurantKinds.All) do
    byId[kind.Id] = kind
end

RestaurantKinds.DEFAULT = "Thai"

function RestaurantKinds.Get(id)
    return byId[id]
end

return RestaurantKinds
