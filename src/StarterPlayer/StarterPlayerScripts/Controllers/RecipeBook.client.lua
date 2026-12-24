
-- The recipe book: what is on the menu, how to cook it, changing it, new dishes, and
-- recipes to buy. The attribute BookOpen of the player opens it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Money = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Money"))
local DishModel = require(Shared:WaitForChild("DishModel"))
local FoodPicture = require(Shared:WaitForChild("FoodPicture"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local IngredientCatalog = require(Shared:WaitForChild("IngredientCatalog"))
local Photo = require(Shared:WaitForChild("Photo"))
local RestaurantKinds = require(Shared:WaitForChild("RestaurantKinds"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("RestaurantManagementFunction")

local PAPER = Color3.fromRGB(255, 250, 238)
local PAGE = Color3.fromRGB(246, 234, 212)
local COVER = Color3.fromRGB(150, 74, 58)
local INK = Color3.fromRGB(62, 44, 40)
local FADED = Color3.fromRGB(140, 116, 100)
local WHITE = Color3.fromRGB(255, 255, 255)
local GREEN = Color3.fromRGB(84, 190, 120)
local YELLOW = Color3.fromRGB(255, 200, 80)
local RED = Color3.fromRGB(226, 96, 88)

local restaurant -- data from the server
local tab = "Menu" -- or "Shop"
local selectedId -- RecipeId or ShopId of the dish on the right page
local draft -- { RecipeId, Name, Price, Method, Quantities } while editing; no RecipeId is a new dish
local busy = false

local function create(class, properties, parent)
    local object = Instance.new(class)

    for key, value in pairs(properties) do
        object[key] = value
    end

    object.Parent = parent
    return object
end

local function round(object, radius)
    create("UICorner", { CornerRadius = UDim.new(0, radius) }, object)
end

local function makeButton(name, text, color, properties, parent, callback)
    local button = create("TextButton", {
        Name = name,
        BackgroundColor3 = color,
        Text = text,
        TextColor3 = (color == COVER or color == RED) and WHITE or INK,
        TextSize = 15,
        TextWrapped = true,
        Font = Enum.Font.GothamBold,
    }, parent)

    for key, value in pairs(properties) do
        button[key] = value
    end

    round(button, 8)
    button.Activated:Connect(callback)

    return button
end

local gui = create("ScreenGui", {
    Name = "RecipeBookUI",
    ResetOnSpawn = false,
    DisplayOrder = 4,
}, player:WaitForChild("PlayerGui"))

local openButton = makeButton("BookButton", "📖 RECIPES [R]", PAPER, {
    Size = UDim2.fromOffset(160, 44),
    Position = UDim2.new(0, 504, 1, -68),
    TextSize = 17,
}, gui, function()
    player:SetAttribute("BookOpen", true)
end)

local window = create("Frame", {
    Name = "Book",
    Size = UDim2.new(0.92, 0, 0.86, 0),
    Position = UDim2.fromScale(0.5, 0.5),
    AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = COVER,
    Visible = false,
}, gui)
create("UISizeConstraint", { MaxSize = Vector2.new(1080, 740) }, window)
round(window, 14)

local function makePage(name, position, size)
    return create("ScrollingFrame", {
        Name = name,
        Position = position,
        Size = size,
        BackgroundColor3 = PAPER,
        BorderSizePixel = 0,
        ScrollBarThickness = 6,
        ScrollBarImageColor3 = COVER,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, window)
end

local function addPadding(parent, size)
    create("UIPadding", {
        PaddingTop = UDim.new(0, size), PaddingBottom = UDim.new(0, size),
        PaddingLeft = UDim.new(0, size), PaddingRight = UDim.new(0, size),
    }, parent)
end

local list = makePage("List", UDim2.fromOffset(12, 60), UDim2.new(0.55, -18, 1, -72))
local page = makePage("Page", UDim2.new(0.55, 0, 0, 60), UDim2.new(0.45, -12, 1, -72))
addPadding(list, 12)
addPadding(page, 14)
create("UIGridLayout", {
    CellSize = UDim2.fromOffset(150, 176),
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
        Font = font or Enum.Font.GothamMedium,
    }, page)
end

local function addWideButton(name, text, color, callback)
    return makeButton(name, text, color, { Size = UDim2.new(1, 0, 0, 44) }, page, callback)
end

local function showProblem(text)
    local label = page:FindFirstChild("Problem") or addText("", 15, RED, Enum.Font.GothamBold)
    label.Name = "Problem"
    label.LayoutOrder = -2
    label.Text = text
    page.CanvasPosition = Vector2.new(0, 0)
end

-- recipe needs a Method and Ingredients.
local function addDishPhoto(parent, recipe, size, position)
    recipe.Name = recipe.Name or "Dish"

    local items = DishModel.GetChefItems(recipe)

    return Photo(parent, DishModel.CreateTool("Dish", items, DishModel.GetContainer(items)), size, position)
end

local render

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
    local card = makeButton("Dish_" .. getId(dish), "", isSelected and YELLOW or PAGE, { LayoutOrder = order }, list, function()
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
            Font = Enum.Font.GothamBold,
        }, card)
    end

    addDishPhoto(card, dish, UDim2.new(1, -10, 0, 106), UDim2.fromOffset(5, 4))
    addLabel(dish.Name, 14, 110, 36)

    if tab == "Menu" then
        addLabel(dish.IsSoldOut and "SOLD OUT" or Money(dish.Price) .. (dish.IsNew and "   ✨ NEW" or ""), 14, 148, 20,
            dish.IsSoldOut and Color3.fromRGB(200, 60, 50) or FADED)
    else
        addLabel(dish.IsOnMenu and "✓ On your menu" or dish.IsBought and "Yours" or "🔒 " .. Money(dish.Cost), 14, 148, 20,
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
    round(frame, 12)

    if #recipe.Ingredients > 0 then
        addDishPhoto(frame, recipe, UDim2.fromScale(1, 1), UDim2.new())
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

local function startDraft(dish)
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
    addText(dish.Name, 24, INK, Enum.Font.GothamBold)

    if dish.IsPopular then
        addText("❤️ Guests come here for dishes like this", 14, COVER)
    end

    addText("Difficulty  " .. getStars(dish.Difficulty) .. "\nTaste  " .. getStars(math.floor(dish.Taste + 0.5)), 15, FADED)

    if tab == "Shop" then
        addText("“" .. dish.Idea .. "”", 16, INK, Enum.Font.GothamMedium)
        addText("Sells for about " .. Money(dish.FairPrice), 15, FADED)

        if dish.IsOnMenu then
            addText("✓ This dish is on your menu", 16, GREEN, Enum.Font.GothamBold)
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
    addText("INGREDIENTS", 14, COVER, Enum.Font.GothamBold)

    local grid = addIngredientGrid()

    for _, item in ipairs(dish.Ingredients) do
        local tile = makeButton("Has_" .. item.IngredientId, item.Name .. " x" .. item.Quantity, PAGE, {
            TextSize = 12, TextYAlignment = Enum.TextYAlignment.Bottom, AutoButtonColor = false,
        }, grid, function() end)
        FoodPicture(tile, item.IngredientId, UDim2.new(1, -8, 1, -30), UDim2.fromOffset(4, 2))
    end

    addText("HOW TO COOK IT", 14, COVER, Enum.Font.GothamBold)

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
        Font = Enum.Font.GothamBold,
        ClearTextOnFocus = false,
    }, page)
    round(input, 8)

    input.FocusLost:Connect(function()
        draft[name] = input.Text
    end)

    return input
end

-- How a dish is cooked and what is in it. onChanged is called after every change.
local function addDishInputs(onChanged)
    addText("HOW IS IT COOKED?", 14, COVER, Enum.Font.GothamBold)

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

    addText("WHAT IS IN IT?  Click to add, − to take out.", 14, COVER, Enum.Font.GothamBold)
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

local function makeTab(name, x, width, callback)
    return makeButton(name, "", PAPER, {
        Size = UDim2.fromOffset(width, 38), Position = UDim2.fromOffset(x, 11),
    }, window, callback)
end

local menuTab = makeTab("MenuTab", 12, 150, function()
    tab, selectedId, draft = "Menu", nil, nil
    render()
end)
local shopTab = makeTab("ShopTab", 170, 170, function()
    tab, selectedId, draft = "Shop", nil, nil
    render()
end)
local newTab = makeTab("NewDish", 348, 130, function()
    tab = "Menu"
    startDraft()
end)
newTab.Text = "+ NEW DISH"
newTab.Visible = GameConfig.CUSTOM_DISHES

local unlockButton = makeTab("UnlockAll", 486, 160, function()
    if request("SkipLessons", {}) then
        render()
    end
end)
unlockButton.Text = "UNLOCK ALL DISHES"
unlockButton.TextSize = 13

local closeButton = makeButton("Close", "X", RED, {
    Size = UDim2.fromOffset(38, 38), Position = UDim2.new(1, -50, 0, 11), Modal = true, -- frees the mouse
}, window, function()
    player:SetAttribute("BookOpen", nil)
end)
closeButton.TextSize = 18

render = function()
    menuTab.Text = "MY MENU (" .. #restaurant.Menu .. ")"
    shopTab.Text = "🛒 BUY RECIPES"
    menuTab.BackgroundColor3 = tab == "Menu" and YELLOW or PAPER
    shopTab.BackgroundColor3 = tab == "Shop" and YELLOW or PAPER
    unlockButton.Visible = restaurant.HasLessons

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
        addText("Your menu is empty. Get a dish from BUY RECIPES.", 17)
    end
end

local function update()
    if not player:GetAttribute("BookOpen") then
        window.Visible = false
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
    window.Visible = true
    render()
end

player:GetAttributeChangedSignal("BookOpen"):Connect(update)

UserInputService.InputBegan:Connect(function(input, handled)
    if input.KeyCode == Enum.KeyCode.R and not handled
        and not player:GetAttribute("Editing") and not player:GetAttribute("CloseUp") then
        player:SetAttribute("BookOpen", not player:GetAttribute("BookOpen") or nil)
    end
end)

task.spawn(function()
    while true do
        local restaurants = workspace:FindFirstChild("Restaurants")

        openButton.Visible = restaurants ~= nil and restaurants:FindFirstChild("Restaurant_" .. player.UserId) ~= nil
            and not player:GetAttribute("Editing") and not player:GetAttribute("CloseUp")
        task.wait(0.25)
    end
end)
