-- A picture of a finished dish. recipe needs a Method and Ingredients.
local DishModel = require(script.Parent.DishModel)
local Photo = require(script.Parent.Photo)

return function(parent, recipe, size, position)
    recipe.Name = recipe.Name or "Dish"

    local items = DishModel.GetChefItems(recipe)

    return Photo(parent, DishModel.CreateTool("Dish", items, DishModel.GetContainer(items)), size, position)
end
