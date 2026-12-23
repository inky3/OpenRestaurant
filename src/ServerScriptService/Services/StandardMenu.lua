
-- The dishes every restaurant starts with. They unlock one at a time, and each one
-- teaches something new. profile.Lesson is the number of the newest dish.
local HttpService = game:GetService("HttpService")

local CookingRules = require(script.Parent.CookingRules)
local IngredientCatalog = require(script.Parent.IngredientCatalog)

local PASS_QUALITY = 0.5

local DISHES = {
    { Name = "Iced Water", Method = "Fresh", Ingredients = { "water", "ice" },
        Tip = "Take both from the fridge, put them together at the plate counter, then serve." },
    { Name = "Fried Egg on Rice", Method = "Fry", Ingredients = { "egg", "rice" },
        Tip = "Put the food in the pan. Press E when the marker is in the green zone, and take it off when READY." },
    { Name = "Thai Iced Tea", Method = "Fresh", Ingredients = { "tea", "milk", "ice" },
        Tip = "The bill ticks off every ingredient. Check it before you leave the fridge." },
    { Name = "Tomato Cheese Salad", Method = "Fresh", Ingredients = { "tomato", "cheese", "onion", "basil" },
        Tip = "Some food has to be cut. Tap E at the prep counter until everything is chopped." },
    { Name = "Chicken Fried Rice", Method = "Fry", Ingredients = { "chicken", "rice", "egg", "garlic" },
        Tip = "Chop first, then fry. Three good hits in the green zone make it taste perfect." },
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

local function has(profile, index)
    for _, recipe in ipairs(profile.Menu.Items) do
        if recipe.Standard == index then
            return true
        end
    end

    return false
end

-- Unlocks the first dish from index on that is not on the menu. Returns it, or nil.
local function unlockFrom(profile, index)
    while DISHES[index] and has(profile, index) do
        index += 1
    end

    profile.Lesson = index

    if DISHES[index] then
        return add(profile, index)
    end
end

-- For new restaurants, and for those from before the standard menu or with its old order.
function StandardMenu.Start(profile)
    if not profile.Lesson then
        unlockFrom(profile, 1)
        return
    end

    local hasOldOrder = false

    for _, recipe in ipairs(profile.Menu.Items) do
        if recipe.Standard and DISHES[recipe.Standard].Name ~= recipe.Name then
            hasOldOrder = true

            for index, dish in ipairs(DISHES) do
                if dish.Name == recipe.Name then
                    recipe.Standard = index
                    break
                end
            end
        end
    end

    if hasOldOrder and not StandardMenu.IsFinished(profile) then
        unlockFrom(profile, 1)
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

    return unlockFrom(profile, profile.Lesson + 1)
end

-- Unlocks everything that is left.
function StandardMenu.Skip(profile)
    for index = profile.Lesson + 1, #DISHES do
        if not has(profile, index) then
            add(profile, index)
        end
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
