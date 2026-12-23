
-- The dishes every restaurant starts with. They unlock one at a time, and each one
-- teaches something new. profile.Lesson is the number of the newest dish.
local HttpService = game:GetService("HttpService")

local CookingRules = require(script.Parent.CookingRules)
local IngredientCatalog = require(script.Parent.IngredientCatalog)

local PASS_QUALITY = 0.5

local DISHES = {
    { Name = "Iced Water", Method = "Fresh", Ingredients = { "water", "ice" },
        Tip = "Take both from the fridge, put them together at the plate counter, then serve." },
    { Name = "Thai Iced Tea", Method = "Fresh", Ingredients = { "tea", "milk", "ice" },
        Tip = "The bill ticks off every ingredient. Check it before you leave the fridge." },
    { Name = "Iced Lime Water", Method = "Fresh", Ingredients = { "lime", "water", "ice" },
        Tip = "Some food has to be cut. Tap E at the prep counter until it is chopped." },
    { Name = "Tomato Cheese Salad", Method = "Fresh", Ingredients = { "tomato", "cheese", "onion", "basil" },
        Tip = "You can carry everything at once and chop it one after the other." },
    { Name = "Fried Egg on Rice", Method = "Fry", Ingredients = { "egg", "rice" },
        Tip = "Put the food in the pan with E. Take it off with F as soon as it says READY." },
    { Name = "Chicken Fried Rice", Method = "Fry", Ingredients = { "chicken", "rice", "egg", "garlic" },
        Tip = "Chop first, then fry. Put everything in the pan quickly, so it is ready together." },
    { Name = "Tom Yum Noodles", Method = "Boil", Ingredients = { "shrimp", "noodle", "chili", "garlic" },
        Tip = "Boiling takes longer. Customers do not like raw shrimp!" },
    { Name = "Basil Chicken Rice", Method = "Fry", Ingredients = { "chicken", "basil", "chili", "garlic", "rice" },
        Tip = "Ingredients that go well together taste better, and better taste means more stars." },
    { Name = "Grilled Beef", Method = "Grill", Ingredients = { "beef", "onion", "garlic" },
        Tip = "Beef is expensive, so this dish earns more. Burnt beef earns bad reviews." },
    { Name = "Margherita Pizza", Method = "Bake", Ingredients = { "flour", "tomato", "cheese", "basil" },
        Tip = "Baking is the slowest. Next, create a dish of your own in MANAGE > Menu!" },
}

local StandardMenu = {}

local function add(profile, index)
    local dish = DISHES[index]
    local recipe = {
        RecipeId = HttpService:GenerateGUID(false),
        Standard = index,
        Name = dish.Name,
        Method = dish.Method,
        Ingredients = {},
        CreatedAt = os.time(),
    }

    for _, id in ipairs(dish.Ingredients) do
        table.insert(recipe.Ingredients, {
            IngredientId = id,
            Name = IngredientCatalog.Get(id).Name,
            Quantity = 1,
        })
    end

    recipe.FairPrice = math.floor(CookingRules.GetFairPrice(recipe))
    recipe.Price = recipe.FairPrice
    table.insert(profile.Menu.Items, recipe)

    return recipe
end

-- For new restaurants, and for those from before the standard menu.
function StandardMenu.Start(profile)
    if not profile.Lesson then
        profile.Lesson = 1
        add(profile, 1)
    end
end

function StandardMenu.IsFinished(profile)
    return profile.Lesson > #DISHES
end

-- What the newest dish teaches, or nil for any other dish.
function StandardMenu.GetTip(profile, recipe)
    if recipe.Standard and recipe.Standard == profile.Lesson then
        return DISHES[recipe.Standard].Tip
    end
end

-- Returns the dish that was unlocked, or nil.
function StandardMenu.OnServed(profile, recipe, quality)
    if recipe.Standard ~= profile.Lesson or quality < PASS_QUALITY then
        return nil
    end

    profile.Lesson += 1

    if not StandardMenu.IsFinished(profile) then
        return add(profile, profile.Lesson)
    end
end

-- Unlocks everything that is left.
function StandardMenu.Skip(profile)
    for index = profile.Lesson + 1, #DISHES do
        add(profile, index)
    end

    profile.Lesson = #DISHES + 1
end

-- Deleting the newest dish ends the lessons.
function StandardMenu.OnDeleted(profile, recipe)
    if recipe.Standard == profile.Lesson then
        profile.Lesson = #DISHES + 1
    end
end

return StandardMenu
