
-- The dishes a restaurant starts with, see RestaurantKinds. They unlock one at a time, and each one
-- teaches something new. profile.Lesson is the number of the newest dish.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CookingRules = require(script.Parent.CookingRules)
local IngredientCatalog = require(ReplicatedStorage.Shared.IngredientCatalog)
local RestaurantKinds = require(ReplicatedStorage.Shared.RestaurantKinds)

local PASS_QUALITY = 0.5
local START_DISHES = 4

local function getDishes(profile)
    return RestaurantKinds.Get(profile.Kind).Dishes
end

local StandardMenu = {}

local function add(profile, index)
    local dish = getDishes(profile)[index]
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

    recipe.Price = math.floor(CookingRules.GetFairPrice(recipe))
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
    while getDishes(profile)[index] and has(profile, index) do
        index += 1
    end

    profile.Lesson = index

    if getDishes(profile)[index] then
        return add(profile, index)
    end
end

-- For new restaurants, and for those from before the standard menu or with its old order.
-- They start with a few dishes, so that customers do not all order the same.
function StandardMenu.Start(profile)
    local hasOldOrder = false

    for _, recipe in ipairs(profile.Menu.Items) do
        local dish = recipe.Standard and getDishes(profile)[recipe.Standard]
        recipe.Method = CookingRules.GetMethod(recipe.Method, recipe.Ingredients)

        if recipe.Standard and (not dish or dish.Name ~= recipe.Name) then
            hasOldOrder = true
            recipe.Standard = nil -- some are no longer standard dishes

            for index, standard in ipairs(getDishes(profile)) do
                if standard.Name == recipe.Name then
                    recipe.Standard = index
                    break
                end
            end
        end
    end

    profile.Lesson = profile.Lesson or 1

    if profile.Lesson < START_DISHES then
        for index = hasOldOrder and 1 or profile.Lesson, START_DISHES - 1 do
            if not has(profile, index) then
                add(profile, index)
            end
        end

        unlockFrom(profile, START_DISHES)
    elseif hasOldOrder and not StandardMenu.IsFinished(profile) then
        unlockFrom(profile, 1)
    end
end

-- Dishes of the old kind are the player's own now, unless the new kind has them too.
function StandardMenu.OnKindChanged(profile)
    for _, recipe in ipairs(profile.Menu.Items) do
        recipe.Standard = nil

        for index, dish in ipairs(getDishes(profile)) do
            if dish.Name == recipe.Name then
                recipe.Standard = index
            end
        end
    end

    StandardMenu.Start(profile)
end

function StandardMenu.IsFinished(profile)
    return profile.Lesson > #getDishes(profile)
end

function StandardMenu.IsLesson(profile, recipe)
    return recipe.Standard ~= nil and recipe.Standard == profile.Lesson
end

-- What a new dish teaches, or nil for any other dish. The first ones are new together.
function StandardMenu.GetTip(profile, recipe)
    if StandardMenu.IsLesson(profile, recipe) or recipe.Standard and recipe.Standard < START_DISHES
        and profile.Lesson == START_DISHES then
        return getDishes(profile)[recipe.Standard].Tip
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
    for index = profile.Lesson + 1, #getDishes(profile) do
        if not has(profile, index) then
            add(profile, index)
        end
    end

    profile.Lesson = #getDishes(profile) + 1
end

-- { [number] = dish } for the unlocked standard dishes that were taken off the menu
function StandardMenu.GetMissing(profile)
    local missing = {}

    for index, dish in ipairs(getDishes(profile)) do
        if index < profile.Lesson and not has(profile, index) then
            missing[index] = dish
        end
    end

    return missing
end

-- Returns false if there is no such dish.
function StandardMenu.Restore(profile, index)
    if not StandardMenu.GetMissing(profile)[index] then
        return false
    end

    add(profile, index)
    return true
end

-- A dish that the player changed is their own from now on. The next lesson starts.
function StandardMenu.OnEdited(profile, recipe)
    if recipe.Standard == profile.Lesson then
        unlockFrom(profile, profile.Lesson + 1)
    end
end

-- Deleting the newest dish ends the lessons.
function StandardMenu.OnDeleted(profile, recipe)
    if recipe.Standard == profile.Lesson then
        profile.Lesson = #getDishes(profile) + 1
    end
end

return StandardMenu
