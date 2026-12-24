
-- The ingredients of a restaurant, in portions. Pure rules, so tests can run it directly.
-- A stock is [ingredient id] = portions; the one of a restaurant is saved in
-- profile.Inventory.Ingredients.
local Stock = {
    START = 10, -- of everything for a new standard dish
    MAX = 200, -- of one ingredient
}

function Stock.Of(profile)
    return profile.Inventory.Ingredients
end

function Stock.CanMake(stock, recipe)
    for _, item in ipairs(recipe.Ingredients) do
        if (stock[item.IngredientId] or 0) < item.Quantity then
            return false
        end
    end

    return true
end

-- Returns false, and takes nothing, if there is not enough.
function Stock.Take(stock, id, quantity)
    if (stock[id] or 0) < quantity then
        return false
    end

    stock[id] -= quantity

    return true
end

-- Everything for one dish at once
function Stock.TakeAll(stock, recipe)
    if not Stock.CanMake(stock, recipe) then
        return false
    end

    for _, item in ipairs(recipe.Ingredients) do
        stock[item.IngredientId] -= item.Quantity
    end

    return true
end

function Stock.Add(stock, delivery)
    for id, quantity in pairs(delivery) do
        stock[id] = (stock[id] or 0) + quantity
    end
end

-- A new dish comes with the ingredients for the first guests.
function Stock.AddFirst(profile, recipe)
    local stock = Stock.Of(profile)

    for _, item in ipairs(recipe.Ingredients) do
        stock[item.IngredientId] = math.max(stock[item.IngredientId] or 0, Stock.START * item.Quantity)
    end
end

-- How many dishes on the menu cannot be made
function Stock.CountSoldOut(profile)
    local count = 0

    for _, recipe in ipairs(profile.Menu.Items) do
        count += (Stock.CanMake(Stock.Of(profile), recipe) and 0 or 1)
    end

    return count
end

return Stock
