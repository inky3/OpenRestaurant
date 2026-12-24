
-- What a player can open. All are the templates, each with its own layout and standard menu.
-- Custom is for those who build everything themselves. Place is for the first name.
-- See LayoutRules for the building format. Dishes unlock from first to last. Specials
-- are the special stations in its layout. Popular is what most guests come for: dishes with
-- one of its Ingredients, and with Drinks also any drink.
local RestaurantKinds = {}

-- Calls callback("x,z") for a block of cells.
local function forCells(minX, maxX, minZ, maxZ, callback)
    for x = minX, maxX do
        for z = minZ, maxZ do
            callback(x .. "," .. z)
        end
    end
end

-- furniture: { { Id, X, Z, R }, ... }
local function newBuilding(furniture)
    local building = { Level = 1, Storeys = 1, Floors = {}, Roofs = {}, Walls = {}, Furniture = {} }

    for uid, item in ipairs(furniture) do
        building.Furniture[uid] = { Uid = uid, Id = item[1], X = item[2], Z = item[3], R = item[4] or 0 }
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
        { "Fridge", 5, 9 }, { "Stove", 7, 9 }, { "PrepCounter", 9, 10 }, { "PlateCounter", 11, 10 },
        { "Counter", 6, 6 }, { "Cashier", 8, 6 }, { "ServingCase", 10, 6 },
        { "SmallTable", 5, 2 }, { "SmallTable", 13, 2 }, { "SmallTable", 13, 6 },
        { "Plant", 5, 1 }, { "Plant", 16, 1 }, { "Plant", 13, 10 },
        { "MenuBoard", 5, 5 }, { "FloorLamp", 16, 5 },
    })

    forCells(5, 16, 1, 7, function(cell)
        building.Floors[cell] = "Stone"
    end)
    forCells(5, 12, 6, 10, function(cell)
        building.Floors[cell] = "Oak"
        building.Roofs[cell] = "Slate"
    end)
    addKitchenWalls(building, 5, 12, 9, 10, "Sage")

    for x = 5, 12 do
        building.Walls[x .. ",6,N"] = { Kind = "Awning", Paper = "Sage" }
    end

    return building
end

-- A street bar: guests sit on stools at the counter, right in front of the cook
local function buildRamen()
    local building = newBuilding({
        { "Fridge", 5, 9 }, { "Stove", 7, 9 }, { "PrepCounter", 9, 10 }, { "PlateCounter", 11, 10 },
        { "NoodlePot", 13, 10 },
        { "BarCounter", 5, 5 }, { "BarCounter", 7, 5 }, { "Cashier", 9, 6 },
        { "BarCounter", 11, 5 }, { "BarCounter", 13, 5 },
        { "Lantern", 5, 3 }, { "Lantern", 14, 3 }, { "MenuBoard", 7, 2 }, { "Plant", 16, 1 }, { "Plant", 5, 1 },
    })

    forCells(5, 16, 1, 6, function(cell)
        building.Floors[cell] = "Stone"
    end)
    forCells(5, 14, 7, 10, function(cell)
        building.Floors[cell] = "Walnut"
        building.Roofs[cell] = "Slate"
    end)
    addKitchenWalls(building, 5, 14, 9, 10, "Wood")

    for x = 5, 14 do
        building.Walls[x .. ",7,N"] = { Kind = "Awning", Paper = "Red" }
    end

    return building
end

-- A small bright room with windows, and tables outside
local function buildCafe()
    local building = newBuilding({
        { "Fridge", 5, 9 }, { "Stove", 7, 9 }, { "PrepCounter", 9, 10 }, { "PlateCounter", 11, 10 },
        { "CoffeeMachine", 13, 10 },
        { "Grinder", 5, 7, 2 }, { "Microwave", 7, 7, 2 }, { "Cashier", 9, 7 }, { "DisplayCase", 11, 7 },
        { "BarCounter", 5, 5, 3 }, { "SmallTable", 5, 2 }, { "SmallTable", 13, 2 },
        { "Plant", 14, 5 }, { "Plant", 16, 5 }, { "MenuBoard", 9, 1 },
    })

    forCells(5, 16, 1, 4, function(cell)
        building.Floors[cell] = "Terracotta"
    end)
    forCells(5, 14, 5, 10, function(cell)
        building.Floors[cell] = "WhiteTile"
        building.Roofs[cell] = "RedTile"
    end)
    addKitchenWalls(building, 5, 14, 5, 10, "Rose")

    for x = 5, 14 do
        local kind = (x == 10 or x == 11) and "Door" or "Window"
        building.Walls[x .. ",5,N"] = { Kind = kind, Paper = "Rose" }
    end

    return building
end

-- The other kinds share two shapes. style: { Floor, Kitchen, Paper, Awning, Roof, Cooker,
-- Decor }. Cooker is the special station at the back, Mixer is "Mixer" where they need dough, and Decor is more furniture.
local function addDecor(furniture, style)
    for _, item in ipairs(style.Decor) do
        table.insert(furniture, item)
    end

    return newBuilding(furniture)
end

-- An open kitchen under an awning, with tables on the terrace
local function buildTerrace(style)
    local building = addDecor({
        { "Fridge", 5, 9 }, { "Stove", 7, 9 }, { "PrepCounter", 9, 10 }, { "PlateCounter", 11, 10 },
        { style.Cooker, 13, 10 },
        { style.Mixer or "Counter", 5, 7, style.Mixer and 2 }, { "Counter", 7, 7 }, { "Cashier", 9, 7 }, { "ServingCase", 11, 7 },
        { "SmallTable", 5, 2 }, { "SmallTable", 13, 2 }, { "SmallTable", 5, 4 }, { "SmallTable", 13, 4 },
    }, style)

    forCells(5, 16, 1, 6, function(cell)
        building.Floors[cell] = style.Floor
    end)
    forCells(5, 14, 7, 10, function(cell)
        building.Floors[cell] = style.Kitchen
        building.Roofs[cell] = style.Roof
    end)
    addKitchenWalls(building, 5, 14, 9, 10, style.Paper)

    for x = 5, 14 do
        building.Walls[x .. ",7,N"] = { Kind = "Awning", Paper = style.Awning }
    end

    return building
end

-- A room with windows and a bar, and two tables outside
local function buildRoom(style)
    local building = addDecor({
        { "Fridge", 5, 9 }, { "Stove", 7, 9 }, { "PrepCounter", 9, 10 }, { "PlateCounter", 11, 10 },
        { style.Cooker, 13, 10 },
        { style.Mixer or "Counter", 5, 7, style.Mixer and 2 }, { "Counter", 7, 7 }, { "Cashier", 9, 7 }, { "ServingCase", 11, 7 },
        { "BarCounter", 5, 5, 3 }, { "SmallTable", 5, 2 }, { "SmallTable", 13, 2 },
    }, style)

    forCells(5, 16, 1, 4, function(cell)
        building.Floors[cell] = style.Floor
    end)
    forCells(5, 14, 5, 10, function(cell)
        building.Floors[cell] = style.Kitchen
        building.Roofs[cell] = style.Roof
    end)
    addKitchenWalls(building, 5, 14, 5, 10, style.Paper)

    for x = 5, 14 do
        local kind = (x == 10 or x == 11) and "Door" or "Window"
        building.Walls[x .. ",5,N"] = { Kind = kind, Paper = style.Paper }
    end

    return building
end

-- What the first dishes teach, for all kinds
local TIPS = {
    Drink = "Take both from the fridge. At the plate counter, tap them onto the plate, then serve.",
    Heat = "Take the food from the fridge, then tap it to put it on the heat. Press E when the marker is in the gold or green zone, and take it off when READY.",
    Cut = "Some food has to be cut. Every cut is a skill check: press E in the gold or green zone.",
    Red = "Watch out for red: too many red hits overcook the food, however good the rest was.",
    Hard = "Harder dishes cook longer and have more skill checks.",
    Pay = "Customers pay extra for good cooking, and most of all for gold.",
    Last = "Your best dish. Next, buy new recipes in the recipe book!",
}

RestaurantKinds.All = {
    {
        Id = "Thai",
        Name = "Thai food",
        Place = "Thai Kitchen",
        Description = "Fried rice, basil chicken and tom yum at a food stand.",
        Color = Color3.fromRGB(74, 190, 120),
        Pictures = { "rice", "egg", "chili" },
        Build = buildThai,
        Specials = {},
        Popular = { Text = "rice and noodle dishes", Ingredients = { "rice", "noodle" } },
        Dishes = {
            { Name = "Iced Water", Method = "Fresh", Ingredients = { "water", "ice" },
                Tip = "Take both from the fridge. At the plate counter, tap them onto the plate, then serve." },
            { Name = "Fried Egg on Rice", Method = "Fry", Ingredients = { "egg", "rice" },
                Tip = "Take the food from the fridge, then tap it to put it on the heat. Press E when the marker is in the gold or green zone, and take it off when READY." },
            { Name = "Thai Iced Tea", Method = "Fresh", Ingredients = { "tea", "milk", "ice" },
                Tip = "The bill ticks off every ingredient. Check it before you leave the fridge." },
            { Name = "Tomato Cheese Salad", Method = "Fresh", Ingredients = { "tomato", "cheese", "onion", "basil" },
                Tip = "Some food has to be cut. Every cut is a skill check: press E in the gold or green zone." },
            { Name = "Chicken Fried Rice", Method = "Fry", Ingredients = { "chicken", "rice", "egg", "garlic" },
                Tip = "Chop first, then fry. Harder dishes cook longer and have more skill checks." },
            { Name = "Tom Yum Noodles", Method = "Boil", Ingredients = { "shrimp", "noodle", "chili", "garlic" },
                Tip = "Boiling takes longer. Customers do not like raw shrimp!" },
            { Name = "Basil Chicken Rice", Method = "Fry", Ingredients = { "chicken", "basil", "chili", "garlic", "rice" },
                Tip = "Ingredients that go well together taste better. Next, buy new recipes in the recipe book!" },
        },
    },
    {
        Id = "Ramen",
        Name = "Japanese food",
        Place = "Ramen Bar",
        Description = "Ramen and sushi, right in front of your guests.",
        Color = Color3.fromRGB(240, 90, 80),
        Pictures = { "noodle", "salmon", "seaweed" },
        Build = buildRamen,
        Specials = { "NoodlePot" },
        Popular = { Text = "ramen and sushi", Ingredients = { "noodle", "salmon" } },
        Dishes = {
            { Name = "Iced Green Tea", Method = "Fresh", Ingredients = { "tea", "water", "ice" },
                Tip = "Take everything from the fridge, put it together at the plate counter, then serve." },
            { Name = "Simple Ramen", Method = "Boil", Ingredients = { "noodle", "egg" },
                Tip = "Take the food from the fridge, then tap it to put it on the heat. Press E when the marker is in the gold or green zone, and take it off when READY." },
            { Name = "Seaweed Ramen", Method = "Boil", Ingredients = { "noodle", "seaweed", "egg" },
                Tip = "The bill ticks off every ingredient. Check it before you leave the fridge." },
            { Name = "Pork Ramen", Method = "Boil", Ingredients = { "pork", "noodle", "egg", "garlic" },
                Tip = "Some food has to be cut. Every cut is a skill check: press E in the gold or green zone." },
            { Name = "Iced Lime Tea", Method = "Fresh", Ingredients = { "lime", "tea", "ice" },
                Tip = "Drinks are quick. Serve them first when many customers are waiting." },
            { Name = "Spicy Pork Ramen", Method = "Boil", Ingredients = { "pork", "noodle", "chili", "garlic" },
                Tip = "Harder dishes cook longer and have more skill checks." },
            { Name = "Big Bowl Special", Method = "Boil", Ingredients = { "pork", "beef", "noodle", "egg", "garlic" },
                Tip = TIPS.Red },
            { Name = "Salmon Sushi", Method = "Boil", Ingredients = { "rice", "salmon", "seaweed" },
                Tip = "Only the rice is boiled. Cut the salmon and put it on raw. Next, buy new recipes in the recipe book!" },
        },
    },
    {
        Id = "Italian",
        Name = "Italian food",
        Place = "Trattoria",
        Description = "Pizza from the oven and fresh pasta on a sunny terrace.",
        Color = Color3.fromRGB(96, 180, 90),
        Pictures = { "pasta", "tomato", "cheese" },
        Build = function()
            return buildTerrace({
                Floor = "Terracotta", Kitchen = "WhiteTile", Paper = "Mustard", Awning = "Red", Roof = "RedTile", Cooker = "Oven", Mixer = "Mixer",
                Decor = { { "FlowerBed", 9, 2, 1 }, { "FlowerBed", 12, 2, 3 }, { "Plant", 9, 5 }, { "Plant", 12, 5 } },
            })
        end,
        Specials = { "Oven" },
        Popular = { Text = "pizza and pasta", Ingredients = { "pasta", "flour" } },
        Dishes = {
            { Name = "Iced Water", Method = "Fresh", Ingredients = { "water", "ice" }, Tip = TIPS.Drink },
            { Name = "Garlic Bread", Method = "Bake", Ingredients = { "flour", "garlic" }, Tip = TIPS.Heat },
            { Name = "Caprese", Method = "Fresh", Ingredients = { "tomato", "cheese", "basil" }, Tip = TIPS.Cut },
            { Name = "Tomato Pasta", Method = "Boil", Ingredients = { "pasta", "tomato", "basil" }, Tip = TIPS.Hard },
            { Name = "Mushroom Pizza", Method = "Bake", Ingredients = { "flour", "tomato", "cheese", "mushroom" }, Tip = TIPS.Pay },
            { Name = "Carbonara", Method = "Boil", Ingredients = { "pasta", "egg", "pork", "cheese" }, Tip = TIPS.Red },
            { Name = "Seafood Pasta", Method = "Boil", Ingredients = { "pasta", "shrimp", "garlic", "chili", "tomato" }, Tip = TIPS.Last },
        },
    },
    {
        Id = "European",
        Name = "European food",
        Place = "Bistro",
        Description = "Steak, salmon and stew in a cosy bistro with a bar.",
        Color = Color3.fromRGB(110, 140, 220),
        Pictures = { "potato", "beef", "mushroom" },
        Build = function()
            return buildRoom({
                Floor = "Stone", Kitchen = "Walnut", Paper = "Navy", Roof = "Slate", Cooker = "Oven",
                Decor = { { "Bookshelf", 7, 5 }, { "FloorLamp", 14, 5 }, { "MenuBoard", 9, 1 }, { "FlowerBed", 12, 1 } },
            })
        end,
        Specials = { "Oven" },
        Popular = { Text = "steak, salmon and potatoes", Ingredients = { "potato", "beef", "salmon" } },
        Dishes = {
            { Name = "Iced Water", Method = "Fresh", Ingredients = { "water", "ice" }, Tip = TIPS.Drink },
            { Name = "Roast Potatoes", Method = "Bake", Ingredients = { "potato", "garlic" }, Tip = TIPS.Heat },
            { Name = "Green Salad", Method = "Fresh", Ingredients = { "lettuce", "tomato", "onion" }, Tip = TIPS.Cut },
            { Name = "Mushroom Cream Soup", Method = "Boil", Ingredients = { "mushroom", "milk", "potato" }, Tip = TIPS.Hard },
            { Name = "Steak and Potatoes", Method = "Grill", Ingredients = { "beef", "potato", "garlic" }, Tip = TIPS.Pay },
            { Name = "Grilled Salmon", Method = "Grill", Ingredients = { "salmon", "lime", "potato" }, Tip = TIPS.Red },
            { Name = "Beef Stew", Method = "Boil", Ingredients = { "beef", "potato", "onion", "mushroom" }, Tip = TIPS.Last },
        },
    },
    {
        Id = "Mexican",
        Name = "Mexican food",
        Place = "Taqueria",
        Description = "Tacos, burritos and guacamole on a colourful terrace.",
        Color = Color3.fromRGB(255, 150, 60),
        Pictures = { "tortilla", "avocado", "chili" },
        Build = function()
            return buildTerrace({
                Floor = "Terracotta", Kitchen = "Oak", Paper = "Rose", Awning = "Mustard", Roof = "Straw", Cooker = "Counter",
                Decor = { { "Plant", 9, 2 }, { "Plant", 12, 2 }, { "Lantern", 9, 4 }, { "Lantern", 12, 4 } },
            })
        end,
        Specials = {},
        Popular = { Text = "tacos and burritos", Ingredients = { "tortilla" } },
        Dishes = {
            { Name = "Iced Lime Water", Method = "Fresh", Ingredients = { "lime", "water", "ice" }, Tip = TIPS.Cut },
            { Name = "Cheese Quesadilla", Method = "Fry", Ingredients = { "tortilla", "cheese" }, Tip = TIPS.Heat },
            { Name = "Guacamole", Method = "Fresh", Ingredients = { "avocado", "onion", "lime" }, Tip = TIPS.Cut },
            { Name = "Chicken Tacos", Method = "Fry", Ingredients = { "tortilla", "chicken", "onion" }, Tip = TIPS.Hard },
            { Name = "Chili con Carne", Method = "Boil", Ingredients = { "beef", "beans", "chili", "corn" }, Tip = TIPS.Red },
            { Name = "Shrimp Tacos", Method = "Fry", Ingredients = { "tortilla", "shrimp", "avocado", "chili" }, Tip = TIPS.Pay },
            { Name = "Beef Burrito", Method = "Fry", Ingredients = { "tortilla", "beef", "beans", "rice" }, Tip = TIPS.Last },
        },
    },
    {
        Id = "American",
        Name = "American food",
        Place = "Burger Diner",
        Description = "Burgers, fries and shakes in a neon diner.",
        Color = Color3.fromRGB(230, 80, 90),
        Pictures = { "bun", "beef", "cola" },
        Build = function()
            return buildRoom({
                Floor = "Stone", Kitchen = "WhiteTile", Paper = "Red", Roof = "Slate", Cooker = "Counter",
                Decor = { { "NeonSign", 7, 5 }, { "Plant", 14, 5 }, { "MenuBoard", 9, 1 }, { "Plant", 16, 1 } },
            })
        end,
        Specials = {},
        Popular = { Text = "burgers and fries", Ingredients = { "bun", "potato" } },
        Dishes = {
            { Name = "Iced Cola", Method = "Fresh", Ingredients = { "cola", "ice" }, Tip = TIPS.Drink },
            { Name = "Cheese Fries", Method = "Fry", Ingredients = { "potato", "cheese" }, Tip = TIPS.Heat },
            { Name = "Corn Salad", Method = "Fresh", Ingredients = { "lettuce", "tomato", "corn" }, Tip = TIPS.Cut },
            { Name = "Hamburger", Method = "Grill", Ingredients = { "bun", "beef", "onion" }, Tip = TIPS.Hard },
            { Name = "Chocolate Shake", Method = "Fresh", Ingredients = { "chocolate", "milk", "ice" }, Tip = TIPS.Pay },
            { Name = "Cheeseburger", Method = "Grill", Ingredients = { "bun", "beef", "cheese", "lettuce" }, Tip = TIPS.Pay },
            { Name = "Chicken Burger", Method = "Fry", Ingredients = { "bun", "chicken", "lettuce", "tomato" }, Tip = TIPS.Red },
            { Name = "Big Bacon Burger", Method = "Grill", Ingredients = { "bun", "beef", "pork", "cheese", "tomato" }, Tip = TIPS.Last },
        },
    },
    {
        Id = "Korean",
        Name = "Korean food",
        Place = "Korean Grill",
        Description = "Kimchi, barbecue and spicy noodles under red lanterns.",
        Color = Color3.fromRGB(190, 90, 200),
        Pictures = { "kimchi", "rice", "pork" },
        Build = function()
            return buildTerrace({
                Floor = "Stone", Kitchen = "Walnut", Paper = "Wood", Awning = "Navy", Roof = "Slate", Cooker = "NoodlePot",
                Decor = { { "Lantern", 9, 3 }, { "Lantern", 12, 3 }, { "MenuBoard", 9, 5 }, { "Plant", 12, 5 } },
            })
        end,
        Specials = { "NoodlePot" },
        Popular = { Text = "kimchi and barbecue", Ingredients = { "kimchi", "pork" } },
        Dishes = {
            { Name = "Iced Barley Tea", Method = "Fresh", Ingredients = { "tea", "ice" }, Tip = TIPS.Drink },
            { Name = "Kimchi Fried Rice", Method = "Fry", Ingredients = { "kimchi", "rice", "egg" }, Tip = TIPS.Heat },
            { Name = "Beef Gimbap", Method = "Boil", Ingredients = { "rice", "seaweed", "beef" }, Tip = TIPS.Cut },
            { Name = "Kimchi Soup", Method = "Boil", Ingredients = { "kimchi", "pork", "onion" }, Tip = TIPS.Hard },
            { Name = "Pork Barbecue", Method = "Grill", Ingredients = { "pork", "garlic", "lettuce" }, Tip = TIPS.Pay },
            { Name = "Spicy Ramyeon", Method = "Boil", Ingredients = { "noodle", "kimchi", "egg", "chili" }, Tip = TIPS.Red },
            { Name = "Bibimbap", Method = "Fry", Ingredients = { "rice", "beef", "egg", "mushroom", "kimchi" }, Tip = TIPS.Last },
        },
    },
    {
        Id = "Cafe",
        Name = "Cafe",
        Place = "Cafe",
        Description = "Coffee, pancakes and cake in a bright little room.",
        Color = Color3.fromRGB(255, 150, 180),
        Pictures = { "coffee", "strawberry", "chocolate" },
        Build = buildCafe,
        Specials = { "CoffeeMachine", "Grinder", "Microwave", "DisplayCase" },
        Popular = { Text = "drinks, cake and other bakery (with flour)", Ingredients = { "cake", "flour" }, Drinks = true },
        Dishes = {
            { Name = "Iced Milk", Method = "Fresh", Ingredients = { "milk", "ice" },
                Tip = "Take both from the fridge. At the plate counter, tap them onto the plate, then serve." },
            { Name = "Slice of Cake", Method = "Fresh", Ingredients = { "cake" },
                Tip = "The cake is ready: take it from the cake display, put it on a plate, and serve." },
            { Name = "Egg Toast", Method = "Fry", Ingredients = { "flour", "egg" },
                Tip = "Take the food from the fridge, then tap it to put it on the heat. Press E when the marker is in the gold or green zone, and take it off when READY." },
            { Name = "Iced Coffee", Method = "Brew", Ingredients = { "coffee", "milk", "ice" },
                Tip = "Grind the beans, then brew them in the espresso machine. Milk and ice are added on the plate." },
            { Name = "Strawberry Milk", Method = "Fresh", Ingredients = { "strawberry", "milk", "ice" },
                Tip = "Some food has to be cut. Every cut is a skill check: press E in the gold or green zone." },
            { Name = "Pancakes", Method = "Fry", Ingredients = { "flour", "milk", "egg" },
                Tip = "Customers pay extra for good cooking, and most of all for gold." },
            { Name = "Hot Chocolate", Method = "Heat", Ingredients = { "chocolate", "milk" },
                Tip = "Heat it up in the microwave." },
            { Name = "Strawberry Pancakes", Method = "Fry", Ingredients = { "flour", "milk", "egg", "strawberry" },
                Tip = "Harder dishes cook longer. Next, buy new recipes in the recipe book!" },
        },
    },
}

RestaurantKinds.Custom = {
    Id = "Custom",
    Name = "Street food",
    Place = "Street Food",
    Description = "Empty land and more money. Build it all yourself, and sell easy street food.",
    Color = Color3.fromRGB(255, 206, 74),
    Pictures = { "pork", "egg", "noodle" },
    Build = function()
        return newBuilding({})
    end,
    Specials = {},
    Popular = { Text = "rice, noodles and grilled pork", Ingredients = { "rice", "noodle", "pork" } },
    Dishes = {
        { Name = "Iced Water", Method = "Fresh", Ingredients = { "water", "ice" }, Tip = TIPS.Drink },
        { Name = "Thai Omelette Rice", Method = "Fry", Ingredients = { "egg", "rice" }, Tip = TIPS.Heat },
        { Name = "Egg Noodle Soup", Method = "Boil", Ingredients = { "noodle", "egg" },
            Tip = "The bill ticks off every ingredient. Check it before you leave the fridge." },
        { Name = "Grilled Pork Skewers", Method = "Grill", Ingredients = { "pork", "garlic" }, Tip = TIPS.Cut },
        { Name = "Iced Lime Tea", Method = "Fresh", Ingredients = { "tea", "lime", "ice" },
            Tip = "Drinks are quick. Serve them first when many customers are waiting." },
        { Name = "Garlic Pork Rice", Method = "Fry", Ingredients = { "pork", "garlic", "rice" }, Tip = TIPS.Red },
        { Name = "Basil Pork Rice", Method = "Fry", Ingredients = { "pork", "basil", "chili", "rice" }, Tip = TIPS.Last },
    },
}

local byId = { Custom = RestaurantKinds.Custom }

for _, kind in ipairs(RestaurantKinds.All) do
    byId[kind.Id] = kind
end

RestaurantKinds.DEFAULT = "Thai"

function RestaurantKinds.Get(id)
    return byId[id]
end

return RestaurantKinds
