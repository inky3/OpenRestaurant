
-- The recipe book: what is on the menu, how to cook it, changing it, new dishes, and
-- recipes to buy. The attribute BookOpen of the player opens it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Money = require(Shared:WaitForChild("Money"))
local DishPhoto = require(Shared:WaitForChild("DishPhoto"))
local FoodPicture = require(Shared:WaitForChild("FoodPicture"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local IngredientCatalog = require(Shared:WaitForChild("IngredientCatalog"))
local Look = require(Shared:WaitForChild("Look"))
local RestaurantKinds = require(Shared:WaitForChild("RestaurantKinds"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("RestaurantManagementFunction")

local PAGE = Look.CREAM -- of cards on a white page
local COVER = Look.BLUE
local INK = Look.INK
local FADED = Look.MUTED
local GREEN = Look.GREEN
local YELLOW = Look.YELLOW
local RED = Look.RED

local restaurant -- data from the server
local tab = "Menu" -- or "Shop"
local selectedId -- RecipeId or ShopId of the dish on the right page
local draft -- { RecipeId, Name, Price, Method, Quantities } while editing; no RecipeId is a new dish
local busy = false

local create = Look.Create
local render, startDraft

local function makeButton(name, text, color, properties, parent, callback)
    local button = Look.Button(parent, text, color, { Name = name, Size = properties.Size or UDim2.new(), TextSize = 17 }, callback, 44)

    for key, value in pairs(properties) do
        button[key] = value
    end

    -- The edge would lie over a text at the bottom.
    if properties.TextYAlignment then
        button.UIGradient:Destroy()
    end

    return button
end

local gui = create("ScreenGui", {
    Name = "RecipeBookUI",
    ResetOnSpawn = false,
    DisplayOrder = 4,
}, player:WaitForChild("PlayerGui"))

local TABS = {
    { Name = "MenuTab", Label = "My menu", Icon = "📖" },
    { Name = "ShopTab", Label = "Buy", Icon = "🛒" },
    GameConfig.CUSTOM_DISHES and { Name = "NewDish", Label = "New dish", Icon = "✏️" } or nil,
}

local window = Look.Window(gui, "Book", UDim2.new(0.95, 0, 0.93, 0), Vector2.new(1080, 700), TABS, function(name)
    tab, selectedId, draft = name == "ShopTab" and "Shop" or "Menu", nil, nil

    if name == "NewDish" then
        startDraft()
    else
        render()
    end
end)

local function makePage(name, position, size)
    return create("ScrollingFrame", {
        Name = name,
        Position = position,
        Size = size,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 6,
        ScrollBarImageColor3 = COVER,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, window.Content)
end

local function addPadding(parent, size)
    create("UIPadding", {
        PaddingTop = UDim.new(0, size), PaddingBottom = UDim.new(0, size),
        PaddingLeft = UDim.new(0, size), PaddingRight = UDim.new(0, size),
    }, parent)
end

local list = makePage("List", UDim2.fromOffset(8, 6), UDim2.new(0.58, -12, 1, -12))
local paper = Look.Card(window.Content, { Name = "Paper", Size = UDim2.new(0.42, -10, 1, -20), Position = UDim2.new(0.58, 0, 0, 10) })
local page = makePage("Page", UDim2.new(), UDim2.fromScale(1, 1))
page.Parent = paper
addPadding(list, 6)
addPadding(page, 14)
create("UIGridLayout", {
    CellSize = UDim2.fromOffset(160, 176),
    CellPadding = UDim2.fromOffset(10, 10),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, list)
create("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, page)

local function clear(parent)
    for _, child in ipairs(parent:GetChildren()) do
        if child:IsA("GuiObject") then
            child:Destroy()
        end
    end
end

-- A line on the right page
local function addText(text, size, color, font)
    return create("TextLabel", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Text = text,
        TextSize = size,
        TextColor3 = color or INK,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        Font = font or size >= 17 and Look.FONT or Look.BODY,
    }, page)
end

local function addWideButton(name, text, color, callback)
    return makeButton(name, text, color, { Size = UDim2.new(1, 0, 0, 48) }, page, callback)
end

local function showProblem(text)
    local label = page:FindFirstChild("Problem") or addText("", 15, RED, Look.FONT)
    label.Name = "Problem"
    label.LayoutOrder = -2
    label.Text = text
    page.CanvasPosition = Vector2.new(0, 0)
end

-- Sends a change to the server, and shows the new book or the problem.
local function request(action, data)
    if busy then
        return false
    end

    busy = true
    data.RestaurantId = restaurant.RestaurantId

    local called, success, result = pcall(function()
        return remote:InvokeServer(action, data)
    end)

    busy = false

    if not called or not success then
        showProblem(called and tostring(result) or "No connection. Try again.")
        return false
    end

    restaurant = result[1]
    return true
end

---------------------------------------------------------------- left page

local function getDishes()
    if tab == "Menu" then
        return restaurant.Menu
    end

    -- What guests here like comes first.
    local dishes = {}

    for _, isPopular in ipairs({ true, false }) do
        for _, dish in ipairs(restaurant.RecipeShop) do
            if dish.IsPopular == isPopular then
                table.insert(dishes, dish)
            end
        end
    end

    return dishes
end

local function getId(dish)
    return dish.ShopId or dish.RecipeId
end

local function getSelected()
    local dishes = getDishes()

    for _, dish in ipairs(dishes) do
        if getId(dish) == selectedId then
            return dish
        end
    end

    return dishes[1]
end

local function addCard(dish, order)
    local isSelected = dish == getSelected() and not draft
    local card = create("TextButton", { Name = "Dish_" .. getId(dish), Text = "", BackgroundColor3 = Look.WHITE, LayoutOrder = order }, list)

    Look.Round(card, 14)
    Look.Stroke(card, isSelected and COVER or Look.LINE, isSelected and 4 or 2)
    card.Activated:Connect(function()
        selectedId = getId(dish)
        draft = nil
        render()
    end)

    local function addLabel(text, size, y, height, color)
        return create("TextLabel", {
            Position = UDim2.new(0, 6, 0, y),
            Size = UDim2.new(1, -12, 0, height),
            BackgroundTransparency = 1,
            Text = text,
            TextSize = size,
            TextColor3 = color or INK,
            TextWrapped = true,
            Font = Look.FONT,
        }, card)
    end

    DishPhoto(card, dish, UDim2.new(1, -10, 0, 106), UDim2.fromOffset(5, 4))
    addLabel(dish.Name, 16, 110, 36)

    if tab == "Menu" then
        addLabel(dish.IsSoldOut and "SOLD OUT" or Money(dish.Price) .. (dish.IsNew and "   ✨ NEW" or ""), 16, 148, 20,
            dish.IsSoldOut and RED or FADED)

        -- The best that the player cooked it so far
        if dish.BestStars then
            addLabel(string.rep("★", dish.BestStars) .. string.rep("☆", 3 - dish.BestStars), 18, 88, 22, Look.YELLOW)
        end
    else
        addLabel(dish.IsOnMenu and "✓ On your menu" or dish.IsBought and "Yours" or "🔒 " .. Money(dish.Cost), 16, 148, 20,
            dish.IsOnMenu and GREEN or FADED)
    end
end

---------------------------------------------------------------- right page

local function addPhotoFrame(recipe)
    local frame = create("Frame", {
        Name = "Preview",
        Size = UDim2.new(1, 0, 0, 200),
        BackgroundColor3 = PAGE,
        LayoutOrder = -1, -- on top, also when it is made again
    }, page)
    Look.Round(frame, 12)

    if #recipe.Ingredients > 0 then
        DishPhoto(frame, recipe, UDim2.fromScale(1, 1), UDim2.new())
    end

    return frame
end

local function addIngredientGrid()
    local frame = create("Frame", {
        Name = "Ingredients",
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, page)
    create("UIGridLayout", {
        CellSize = UDim2.fromOffset(84, 92),
        CellPadding = UDim2.fromOffset(6, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, frame)

    return frame
end

local function getStars(count)
    return string.rep("★", count) .. string.rep("☆", 5 - count)
end

startDraft = function(dish)
    draft = { Name = "", Price = "", Method = "Fresh", Quantities = {} }

    if dish then
        draft = { RecipeId = dish.RecipeId, Name = dish.Name, Price = tostring(dish.Price), Method = dish.Method, Quantities = {} }

        for _, item in ipairs(dish.Ingredients) do
            draft.Quantities[item.IngredientId] = item.Quantity
        end
    end

    render()
end

local function renderDish(dish)
    addPhotoFrame(dish)
    addText(dish.Name, 26, INK)

    if dish.IsPopular then
        addText("❤️ Guests come here for dishes like this", 14, COVER)
    end

    addText("Difficulty  " .. getStars(dish.Difficulty) .. "\nTaste  " .. getStars(math.floor(dish.Taste + 0.5)), 15, FADED)

    if tab == "Shop" then
        addText("“" .. dish.Idea .. "”", 16, INK, Look.BODY)
        addText("Sells for about " .. Money(dish.FairPrice), 15, FADED)

        if dish.Asked and not dish.IsOnMenu then
            addText("🙋 " .. dish.Asked .. (dish.Asked == 1 and " guest" or " guests") .. " asked for this", 15, COVER)
        end

        if dish.IsOnMenu then
            addText("✓ This dish is on your menu", 16, GREEN, Look.FONT)
            return
        end

        if not dish.IsBought then
            addText(#dish.Ingredients .. " secret ingredients. Buy the recipe to see them.", 15, FADED)
        end

        addWideButton("Buy", dish.IsBought and "PUT IT ON THE MENU" or "BUY FOR " .. Money(dish.Cost), GREEN, function()
            if request("BuyRecipe", { ShopId = dish.ShopId }) then
                tab = "Menu"
                selectedId = restaurant.Menu[#restaurant.Menu].RecipeId
                render()
            end
        end)

        return
    end

    addText("Price " .. Money(dish.Price) .. "   (a fair price is " .. Money(dish.FairPrice) .. ")\nIngredients cost " .. Money(dish.IngredientCost) .. " a dish", 15, FADED)
    addText("INGREDIENTS", 17, COVER)

    local grid = addIngredientGrid()

    for _, item in ipairs(dish.Ingredients) do
        local tile = makeButton("Has_" .. item.IngredientId, item.Name .. " x" .. item.Quantity, PAGE, {
            TextSize = 12, TextYAlignment = Enum.TextYAlignment.Bottom, AutoButtonColor = false,
        }, grid, function() end)
        FoodPicture(tile, item.IngredientId, UDim2.new(1, -8, 1, -30), UDim2.fromOffset(4, 2))
    end

    addText("HOW TO COOK IT", 17, COVER)

    for index, step in ipairs(dish.Steps) do
        addText(index .. ".  " .. step, 15)
    end

    addWideButton("Edit", GameConfig.CUSTOM_DISHES and "✏️ CHANGE THIS DISH" or "✏️ CHANGE THE PRICE", YELLOW, function()
        startDraft(dish)
    end)
    addWideButton("Delete", "TAKE IT OFF THE MENU", RED, function()
        if request("DeleteRecipe", { RecipeId = dish.RecipeId }) then
            render()
        end
    end)
end

local function getDraftRecipe()
    local recipe = { Name = draft.Name, Method = draft.Method, Ingredients = {} }

    for _, ingredient in ipairs(IngredientCatalog.All) do
        local quantity = draft.Quantities[ingredient.Id]

        if quantity then
            table.insert(recipe.Ingredients, { IngredientId = ingredient.Id, Quantity = quantity })
        end
    end

    return recipe
end

local function addInput(name, text, placeholder)
    local input = create("TextBox", {
        Name = name,
        Size = UDim2.new(1, 0, 0, 42),
        BackgroundColor3 = PAGE,
        Text = text,
        PlaceholderText = placeholder,
        PlaceholderColor3 = FADED,
        TextColor3 = INK,
        TextSize = 17,
        Font = Look.FONT,
        ClearTextOnFocus = false,
    }, page)
    Look.Round(input, 10)

    input.FocusLost:Connect(function()
        draft[name] = input.Text
    end)

    return input
end

-- How a dish is cooked and what is in it. onChanged is called after every change.
local function addDishInputs(onChanged)
    addText("HOW IS IT COOKED?", 17, COVER)

    local methods = create("Frame", {
        Name = "Methods",
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
    }, page)
    create("UIGridLayout", { CellSize = UDim2.fromOffset(84, 34), CellPadding = UDim2.fromOffset(6, 6) }, methods)

    for _, method in ipairs(GameConfig.COOKING_METHODS) do
        makeButton("Method_" .. method, method == "Fresh" and "No heat" or method,
            draft.Method == method and YELLOW or PAGE, {}, methods, function()
                draft.Method = method

                for _, button in ipairs(methods:GetChildren()) do
                    if button:IsA("TextButton") then
                        button.BackgroundColor3 = button.Name == "Method_" .. method and YELLOW or PAGE
                    end
                end

                onChanged()
            end)
    end

    addText("WHAT IS IN IT?  Click to add, − to take out.", 17, COVER)
    addText("Guests here mostly order " .. RestaurantKinds.Get(restaurant.Kind).Popular.Text .. ".", 13, FADED)

    local grid = addIngredientGrid()

    for order, ingredient in ipairs(IngredientCatalog.All) do
        local id = ingredient.Id
        local tile, less

        local function update()
            local quantity = draft.Quantities[id]
            tile.Text = ingredient.Name .. (quantity and " x" .. quantity or "")
            tile.BackgroundColor3 = quantity and YELLOW or PAGE
            less.Visible = quantity ~= nil
        end

        local function change(step)
            local quantity = math.clamp((draft.Quantities[id] or 0) + step, 0, GameConfig.MAX_PORTIONS)
            draft.Quantities[id] = quantity > 0 and quantity or nil
            update()
            onChanged()
        end

        tile = makeButton("Add_" .. id, "", PAGE, {
            TextSize = 12, TextYAlignment = Enum.TextYAlignment.Bottom, LayoutOrder = order,
        }, grid, function()
            change(1)
        end)
        FoodPicture(tile, id, UDim2.new(1, -8, 1, -30), UDim2.fromOffset(4, 2))
        less = makeButton("Remove_" .. id, "−", RED, {
            Size = UDim2.fromOffset(26, 26), Position = UDim2.new(1, -28, 0, 2), TextSize = 20, ZIndex = 3,
        }, tile, function()
            change(-1)
        end)
        update()
    end
end

local function renderDraft()
    local preview = addPhotoFrame(getDraftRecipe())

    local function updatePreview()
        preview:Destroy()
        preview = addPhotoFrame(getDraftRecipe())
    end

    local nameInput = GameConfig.CUSTOM_DISHES and addInput("Name", draft.Name, "Name of the dish")
    local priceInput = addInput("Price", draft.Price, "Price")

    if GameConfig.CUSTOM_DISHES then
        addDishInputs(updatePreview)
    end

    addWideButton("Save", draft.RecipeId and "SAVE THE CHANGES" or "ADD IT TO THE MENU", GREEN, function()
        draft.Name, draft.Price = nameInput and nameInput.Text or draft.Name, priceInput.Text
        local price = tonumber((draft.Price:gsub("[^%d%.]", "")))
        local recipe = getDraftRecipe()

        if #recipe.Ingredients == 0 then
            showProblem("Choose at least one ingredient.")
            return
        elseif not price or price ~= math.floor(price) or price < 1 then
            showProblem("Enter a whole number as the price.")
            return
        end

        if request(draft.RecipeId and "UpdateRecipe" or "CreateRecipe", {
            RecipeId = draft.RecipeId, Name = draft.Name, Method = draft.Method, Price = price,
            Ingredients = recipe.Ingredients,
        }) then
            selectedId = draft.RecipeId or restaurant.Menu[#restaurant.Menu].RecipeId
            draft = nil
            render()
        end
    end)
    addWideButton("Cancel", "CANCEL", PAGE, function()
        draft = nil
        render()
    end)
end

---------------------------------------------------------------- the book

window.Close.Activated:Connect(function()
    player:SetAttribute("BookOpen", nil)
end)

local unlockButton = Look.Button(window.Frame, "UNLOCK ALL DISHES", Look.SAND, {
    Name = "UnlockAll", Size = UDim2.fromOffset(190, 38), Position = UDim2.new(1, -440, 0, 10), TextSize = 16,
}, function()
    if request("SkipLessons", {}) then
        render()
    end
end)

render = function()
    window.Title.Text = tab == "Shop" and "🛒  Buy recipes" or "📖  My menu (" .. #restaurant.Menu .. ")"
    window.Wallet.Text = "👛 " .. Money(restaurant.PlayerCash)
    window.Show(draft and not draft.RecipeId and "NewDish" or tab .. "Tab", COVER)
    unlockButton.Visible = restaurant.HasLessons and RunService:IsStudio() -- only for testing

    clear(list)
    clear(page)
    page.CanvasPosition = Vector2.new(0, 0)

    for index, dish in ipairs(getDishes()) do
        addCard(dish, index)
    end

    if draft then
        renderDraft()
    elseif getSelected() then
        renderDish(getSelected())
    else
        addText("Your menu is empty. Get a dish from BUY.", 17)
    end
end

local function update()
    if not player:GetAttribute("BookOpen") then
        window.Frame.Visible = false
        return
    end

    local called, success, result = pcall(function()
        return remote:InvokeServer("GetData")
    end)

    if not called or not success or not result[1] then
        player:SetAttribute("BookOpen", nil) -- no restaurant yet
        return
    end

    restaurant = result[1]
    draft = nil
    window.Frame.Visible = true
    render()
end

player:GetAttributeChangedSignal("BookOpen"):Connect(update)

UserInputService.InputBegan:Connect(function(input, handled)
    if input.KeyCode == Enum.KeyCode.R and not handled
        and not player:GetAttribute("Editing") and not player:GetAttribute("CloseUp") then
        player:SetAttribute("BookOpen", not player:GetAttribute("BookOpen") or nil)
    end
end)
