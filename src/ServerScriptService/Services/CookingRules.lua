
-- Pure rules: no Roblox objects here, so tests can run it directly.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local IngredientCatalog = require(ReplicatedStorage.Shared.IngredientCatalog)

local CookingRules = {}

CookingRules.PATIENCE_SECONDS = 240

local BASE_TASTE = 3
local GOOD_PAIR_BONUS = 0.4
local BAD_PAIR_PENALTY = 1
local FAIR_BASE, FAIR_FACTOR = 12, 2.3 -- the ingredients are about a third of the price
local MAX_FAIR_PRICE = 400
local FAST_SECONDS = 80 -- up to here the service is perfect

-- How far one visit moves the restaurant's stars towards what the customer thought.
-- About 50 good visits lead to 2.5 stars, and bad ones count double.
local STARS_UP = 0.02
local STARS_DOWN = 0.04
local STARS_MIN_STEP = 0.002 -- so that 5 stars can be reached, with perfect visits only
local SPOILED_QUALITY = 0.4 -- below this the food is raw or burnt
local CARELESS_QUALITY = 0.6 -- up to here nobody gives a tip
local SPOILED_PAY = 0.5 -- part of the price
local CARELESS_PAY = 0.75
local BAD_VISIT_STEP = 0.03 -- at least this many stars are lost
local STARS_CAP = 1.9 -- until there is a dish on the menu that did not come for free
local ASK_STEP = 0.02 -- lost when somebody asks for a dish that is not on the menu
local HAPPY_STARS = 3.8 -- tips from here; reachable with one good dish on the menu

local WEIGHTS = { Taste = 2, Service = 2, Price = 2, Decoration = 1, Variety = 1, Creativity = 1 }

local GOOD_PAIRS = {
    egg = { "rice", "flour", "tomato", "milk", "noodle", "onion" },
    rice = { "chicken", "beef", "shrimp", "garlic" },
    cheese = { "tomato", "beef", "flour", "milk", "egg" },
    flour = { "milk", "tomato" },
    garlic = { "chicken", "beef", "shrimp", "chili", "noodle", "tomato" },
    basil = { "chicken", "beef", "shrimp", "chili", "garlic", "tomato" },
    onion = { "beef", "chicken", "tomato" },
    noodle = { "shrimp", "chicken", "beef" },
    chili = { "chicken", "beef", "shrimp" },
    ice = { "water", "tea", "milk", "lime" },
    lime = { "water", "tea", "shrimp", "chili" },
    tea = { "milk", "water" },
    pork = { "noodle", "rice", "garlic", "chili", "onion", "egg", "basil" },
    seaweed = { "noodle", "rice", "egg", "shrimp" },
    coffee = { "milk", "ice", "chocolate" },
    chocolate = { "milk", "flour", "strawberry" },
    strawberry = { "milk", "flour", "ice" },
    cake = { "strawberry", "chocolate", "coffee" },
    pasta = { "tomato", "cheese", "basil", "garlic", "shrimp", "egg", "pork", "mushroom", "chicken" },
    mushroom = { "cheese", "garlic", "beef", "rice", "potato", "milk", "onion", "flour" },
    potato = { "beef", "garlic", "cheese", "milk", "salmon", "onion", "chicken" },
    lettuce = { "tomato", "chicken", "bun", "onion", "corn", "pork", "avocado" },
    corn = { "tomato", "beans", "chili", "beef" },
    beans = { "beef", "rice", "chili", "tortilla", "onion" },
    avocado = { "tomato", "onion", "lime", "chicken", "shrimp", "egg", "salmon" },
    kimchi = { "rice", "pork", "egg", "noodle", "beef", "onion", "garlic" },
    salmon = { "rice", "seaweed", "lime", "garlic" },
    tortilla = { "cheese", "chicken", "beef", "onion", "avocado", "shrimp", "chili" },
    bun = { "beef", "cheese", "chicken", "onion", "tomato", "pork" },
    cola = { "ice", "lime" },
}

local BAD_PAIRS = {
    milk = { "beef", "chicken", "shrimp", "chili", "garlic", "onion", "basil", "tomato", "lime" },
    cheese = { "shrimp", "ice" },
}

for _, sweet in ipairs({ "milk", "coffee", "chocolate", "strawberry" }) do
    BAD_PAIRS[sweet] = BAD_PAIRS[sweet] or { "beef", "chicken", "shrimp", "chili", "garlic", "onion", "rice", "noodle" }
    table.insert(BAD_PAIRS[sweet], "pork")
    table.insert(BAD_PAIRS[sweet], "seaweed")
    table.insert(BAD_PAIRS[sweet], "salmon")
    table.insert(BAD_PAIRS[sweet], "kimchi")
end

local function isPair(pairsById, a, b)
    return (pairsById[a] and table.find(pairsById[a], b))
        or (pairsById[b] and table.find(pairsById[b], a))
end

-- Coffee has to be brewed, whatever the player chose.
function CookingRules.GetMethod(method, ingredients)
    for _, item in ipairs(ingredients) do
        if item.IngredientId == "coffee" and method == "Fresh" then
            return "Brew"
        end
    end

    return method
end

-- How many dishes one customer orders at most, for a cook who has served this many.
function CookingRules.GetMaxDishes(served)
    return served < 10 and 1 or served < 40 and 2 or 3
end

function CookingRules.IsDrink(recipe)
    for _, item in ipairs(recipe.Ingredients) do
        if not IngredientCatalog.Get(item.IngredientId).Drink then
            return false
        end
    end

    return true
end

-- Is this what guests of such a restaurant come for? popular is from RestaurantKinds.
function CookingRules.IsPopular(recipe, popular)
    if popular.Drinks and CookingRules.IsDrink(recipe) then
        return true
    end

    for _, item in ipairs(recipe.Ingredients) do
        if table.find(popular.Ingredients, item.IngredientId) then
            return true
        end
    end

    return false
end

-- What a chef does for one dish.
function CookingRules.GetSteps(recipe)
    local steps = { "Bills", "Storage" }

    for _, item in ipairs(recipe.Ingredients) do
        if IngredientCatalog.Get(item.IngredientId).Chop then
            table.insert(steps, "Prep")
            break
        end
    end

    if recipe.Method ~= "Fresh" then
        table.insert(steps, "Stove")
    end

    table.insert(steps, "Plate")
    table.insert(steps, "Serve")

    return steps
end

function CookingRules.GetFairPrice(recipe)
    local cost = 0

    for _, item in ipairs(recipe.Ingredients) do
        local ingredient = IngredientCatalog.Get(item.IngredientId)
        cost += ingredient.Price * ingredient.PortionSize * item.Quantity
    end

    return math.min(FAIR_BASE + cost * FAIR_FACTOR, MAX_FAIR_PRICE)
end

-- A price from before DataVersion 9, when the fair price was 20 + 3 * the ingredients
function CookingRules.GetNewPrice(recipe)
    local fair = CookingRules.GetFairPrice(recipe)
    local oldFair = math.min(20 + (fair - FAIR_BASE) / FAIR_FACTOR * 3, MAX_FAIR_PRICE)

    return math.floor(recipe.Price * fair / oldFair + 0.5)
end

-- 1 to 5: how good the recipe is when cooked perfectly.
function CookingRules.GetTaste(recipe)
    local items = recipe.Ingredients
    local taste = BASE_TASTE

    -- One plain ingredient is dull, but a cake is a dish by itself.
    if #items == 1 and items[1].IngredientId ~= "cake" then
        taste -= 0.5
    end

    for i, item in ipairs(items) do
        if (recipe.Method == "Fresh" or recipe.Method == "Brew")
            and IngredientCatalog.Get(item.IngredientId).NeedsCooking then
            return 1
        end

        for j = i + 1, #items do
            if isPair(GOOD_PAIRS, item.IngredientId, items[j].IngredientId) then
                taste += GOOD_PAIR_BONUS
            elseif isPair(BAD_PAIRS, item.IngredientId, items[j].IngredientId) then
                taste -= BAD_PAIR_PENALTY
            end
        end
    end

    return math.clamp(taste, 1, 5)
end

-- The food, the wait and the price matter twice as much as the rest.
-- This is what one customer thinks; a restaurant's own stars are in Ratings.Stars.
function CookingRules.GetOverall(ratings)
    local total, weights = 0, 0

    for key, weight in pairs(WEIGHTS) do
        if ratings[key] > 0 then
            total += ratings[key] * weight
            weights += weight
        end
    end

    return weights > 0 and total / weights or 3
end

-- quality: 0 to 1, how well the cook did at the kitchen stations.
-- decor (points of FurnitureCatalog.GetDecor) and menuSize describe the restaurant. bonus: extra pay for good cooking, as
-- part of the price.
function CookingRules.Review(recipe, price, quality, waitSeconds, decor, menuSize, bonus)
    local review = {
        Taste = math.max(1, CookingRules.GetTaste(recipe) * (0.4 + 0.6 * quality)),
        Service = math.clamp(
            5 - 4 * (waitSeconds - FAST_SECONDS) / (CookingRules.PATIENCE_SECONDS - FAST_SECONDS), 1, 5
        ),
        Price = math.clamp(
            5 - 4 * (price / CookingRules.GetFairPrice(recipe) - 0.9) / 0.7, 1, 5
        ),
    }

    review.Decoration = math.min(1 + decor * 0.3, 5)
    review.Variety = math.min(1 + menuSize * 0.8, 5)
    review.Creativity = math.min(1 + #recipe.Ingredients * 0.8, 5)

    -- However nice the place is, badly cooked food is a bad visit.
    review.Overall = math.max(1, CookingRules.GetOverall(review) * (0.6 + 0.4 * quality))
    review.Paid = price

    if quality <= CARELESS_QUALITY then
        review.Paid = math.floor(price * CARELESS_PAY)
    end

    -- Raw or burnt: a bad review, half the price and nothing extra.
    if quality < SPOILED_QUALITY then
        review.IsSpoiled = true
        review.Overall = 1
        review.Paid = math.floor(price * SPOILED_PAY)
        bonus = 0
    end

    review.Tip = review.Overall >= HAPPY_STARS and quality > CARELESS_QUALITY
        and math.floor(price * 0.15) or 0
    review.SkillBonus = math.floor(price * bonus)

    if review.IsSpoiled then
        review.Comment = "Who cooked this?!"
    elseif quality <= CARELESS_QUALITY then
        review.Comment = "Not cooked with much care."
    elseif review.Taste < 2 then
        review.Comment = "That combination is awful..."
    elseif review.Overall >= HAPPY_STARS then
        review.Comment = "Delicious!"
    elseif review.Price < 3 then
        review.Comment = "A bit pricey."
    elseif review.Service < 3 then
        review.Comment = "Good, but slow."
    elseif review.Overall >= 3 then
        review.Comment = "Pretty good."
    else
        review.Comment = "It could taste better."
    end

    return review
end

-- Seconds until the next customer: 30 at 0 stars, 10 at 2 stars, 5 at 5 stars.
function CookingRules.GetCustomerInterval(stars)
    return 30 / (1 + stars)
end

local function moveStars(stars, overall)
    if overall > stars then
        return math.min(overall, stars + math.max((overall - stars) * STARS_UP, STARS_MIN_STEP))
    end

    return stars + (overall - stars) * STARS_DOWN
end

-- A customer who left without eating only rates what they saw (nil = unchanged), and
-- has no Overall.
function CookingRules.AddReview(ratings, review)
    if review.Overall and not review.IsSpoiled then
        ratings.Stars = math.min(moveStars(ratings.Stars, review.Overall), ratings.Cap or 5)
    else
        ratings.Stars = math.max(0, ratings.Stars - math.max(ratings.Stars * STARS_DOWN, BAD_VISIT_STEP))
    end

    local count = ratings.ReviewCount

    for key in pairs(WEIGHTS) do
        local value = review[key]

        if value and ratings[key] == 0 then
            ratings[key] = value -- 0 means never rated
        elseif value then
            ratings[key] = (ratings[key] * count + value) / (count + 1)
        end
    end

    ratings.ReviewCount = count + 1
end

-- Without a recipe of their own a restaurant stays below 2 stars. Call it when the menu changes.
function CookingRules.UpdateCap(profile)
    local hasOwn = next(profile.BoughtRecipes or {}) ~= nil

    for _, recipe in ipairs(profile.Menu.Items) do
        hasOwn = hasOwn or not recipe.Standard
    end

    profile.Ratings.Cap = not hasOwn and STARS_CAP or nil
    profile.Ratings.Stars = math.min(profile.Ratings.Stars, profile.Ratings.Cap or 5)
end

-- Somebody came for a dish that this restaurant does not have.
function CookingRules.OnAskedInVain(ratings)
    ratings.Stars = math.max(0, ratings.Stars - ASK_STEP)
end

return CookingRules
