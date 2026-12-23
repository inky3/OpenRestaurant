
-- Ideas that players can buy for their recipe book. All of them go well together.
-- Pure data, so tests can run it directly.
local RecipeShop = {
    { Id = "GarlicPorkRice", Name = "Garlic Pork Rice", Method = "Fry", Price = 300,
        Ingredients = { "pork", "garlic", "rice" }, Idea = "Sweet garlic and crispy pork. A classic." },
    { Id = "OmeletteRice", Name = "Omelette Rice", Method = "Fry", Price = 400,
        Ingredients = { "egg", "onion", "tomato", "rice" }, Idea = "A soft omelette over warm rice." },
    { Id = "ShrimpFriedRice", Name = "Shrimp Fried Rice", Method = "Fry", Price = 500,
        Ingredients = { "shrimp", "rice", "egg", "garlic" }, Idea = "The seafood favourite of every street stand." },
    { Id = "ChiliBeefBasil", Name = "Chili Beef Basil Rice", Method = "Fry", Price = 900,
        Ingredients = { "beef", "chili", "basil", "garlic", "rice" }, Idea = "Hot, green and full of flavour." },
    { Id = "TomYumRice", Name = "Tom Yum Rice Soup", Method = "Boil", Price = 1000,
        Ingredients = { "shrimp", "chili", "lime", "garlic", "rice" }, Idea = "Sour and spicy, for a rainy day." },
    { Id = "LimeIceTea", Name = "Lime Iced Tea", Method = "Fresh", Price = 200,
        Ingredients = { "lime", "tea", "water", "ice" }, Idea = "A tall glass that goes with everything." },

    { Id = "Onigiri", Name = "Seaweed Rice Ball", Method = "Boil", Price = 300,
        Ingredients = { "rice", "seaweed", "egg" }, Idea = "A small snack next to a big bowl." },
    { Id = "ShrimpRamen", Name = "Shrimp Ramen", Method = "Boil", Price = 500,
        Ingredients = { "shrimp", "noodle", "seaweed", "garlic" }, Idea = "The sea in a bowl." },
    { Id = "ChickenRamen", Name = "Chicken Shoyu Ramen", Method = "Boil", Price = 900,
        Ingredients = { "chicken", "noodle", "egg", "seaweed", "garlic" }, Idea = "Clear soup, tender chicken." },
    { Id = "BeefNoodles", Name = "Fried Beef Noodles", Method = "Fry", Price = 700,
        Ingredients = { "beef", "noodle", "chili", "garlic" }, Idea = "Noodles from a very hot pan." },
    { Id = "TomatoNoodles", Name = "Tomato Basil Noodles", Method = "Boil", Price = 600,
        Ingredients = { "tomato", "garlic", "basil", "noodle" }, Idea = "Noodles that dream of Italy." },

    { Id = "HotMocha", Name = "Mocha", Method = "Brew", Price = 300,
        Ingredients = { "coffee", "chocolate", "milk" }, Idea = "Coffee for people who like chocolate." },
    { Id = "IcedMocha", Name = "Iced Mocha", Method = "Brew", Price = 400,
        Ingredients = { "coffee", "chocolate", "milk", "ice" }, Idea = "The same, for hot days." },
    { Id = "BerryChocoMilk", Name = "Berry Choco Milk", Method = "Fresh", Price = 300,
        Ingredients = { "strawberry", "chocolate", "milk" }, Idea = "Pink and brown and very sweet." },
    { Id = "PartyCake", Name = "Party Cake", Method = "Fresh", Price = 500,
        Ingredients = { "cake", "strawberry", "chocolate" }, Idea = "A slice from the display with a lot on top." },
    { Id = "ChocolateMuffin", Name = "Chocolate Muffin", Method = "Bake", Price = 700,
        Ingredients = { "flour", "milk", "egg", "chocolate" }, Idea = "Warm from the oven." },
    { Id = "Pizza", Name = "Tomato Cheese Pizza", Method = "Bake", Price = 900,
        Ingredients = { "flour", "tomato", "cheese", "basil" }, Idea = "Everyone orders pizza." },
}

local byId = {}

for _, idea in ipairs(RecipeShop) do
    byId[idea.Id] = idea
end

return {
    All = RecipeShop,

    Get = function(id)
        return byId[id]
    end,
}
