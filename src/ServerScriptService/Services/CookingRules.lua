
-- Pure rules: no Roblox objects here, so tests can run it directly.
local IngredientCatalog = require(script.Parent.IngredientCatalog)

local CookingRules = {}

CookingRules.PATIENCE_SECONDS = 180

local BASE_TASTE = 2.5
local GOOD_PAIR_BONUS = 0.4
local BAD_PAIR_PENALTY = 1
local MAX_FAIR_PRICE = 400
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
}

local BAD_PAIRS = {
    milk = { "beef", "chicken", "shrimp", "chili", "garlic", "onion", "basil", "tomato" },
    cheese = { "shrimp" },
}

local function isPair(pairsById, a, b)
    return (pairsById[a] and table.find(pairsById[a], b))
        or (pairsById[b] and table.find(pairsById[b], a))
end

-- What a chef does for one bill.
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

    -- Ingredients are free for now, so the cap stops giant dishes from printing money.
    return math.min(20 + cost * 3, MAX_FAIR_PRICE)
end

-- 1 to 5: how good the recipe is when cooked perfectly.
function CookingRules.GetTaste(recipe)
    local items = recipe.Ingredients
    local taste = BASE_TASTE

    if #items == 1 then
        taste -= 0.5
    end

    for i, item in ipairs(items) do
        if recipe.Method == "Fresh"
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
-- Works for one review and for a restaurant's ratings. 0 means never rated.
function CookingRules.GetStars(ratings)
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
-- decorCount and menuSize describe the restaurant.
function CookingRules.Review(recipe, price, quality, waitSeconds, decorCount, menuSize)
    local review = {
        Taste = math.max(1, CookingRules.GetTaste(recipe) * (0.4 + 0.6 * quality)),
        Service = math.clamp(5 - 4 * waitSeconds / CookingRules.PATIENCE_SECONDS, 1, 5),
        Price = math.clamp(
            5 - 4 * (price / CookingRules.GetFairPrice(recipe) - 0.9) / 0.7, 1, 5
        ),
    }

    review.Decoration = math.min(1 + decorCount * 0.3, 5)
    review.Variety = math.min(1 + menuSize * 0.8, 5)
    review.Creativity = math.min(1 + #recipe.Ingredients * 0.8, 5)

    review.Overall = CookingRules.GetStars(review)
    review.Tip = review.Overall >= HAPPY_STARS and math.floor(price * 0.15) or 0

    if quality < 0.4 then
        review.Comment = "Who cooked this?!"
    elseif review.Taste < 2 then
        review.Comment = "That combination is awful..."
    elseif review.Overall >= HAPPY_STARS then
        review.Comment = "Delicious!"
    elseif review.Price <= math.min(review.Taste, review.Service) then
        review.Comment = "A bit pricey."
    elseif review.Service <= review.Taste then
        review.Comment = "Good, but slow."
    else
        review.Comment = "It could taste better."
    end

    return review
end

-- A customer who left without eating only rates what they saw (nil = unchanged).
function CookingRules.AddReview(ratings, review)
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

return CookingRules
