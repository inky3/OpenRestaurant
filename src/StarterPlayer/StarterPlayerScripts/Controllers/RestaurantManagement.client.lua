
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local RestaurantKinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RestaurantKinds"))
local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local LayoutRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LayoutRules"))
local FoodPicture = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FoodPicture"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild(
    "RestaurantManagementFunction"
)

local COLORS = {
    Background = Color3.fromRGB(255, 250, 240),
    Panel = Color3.fromRGB(255, 255, 255),
    Sidebar = Color3.fromRGB(255, 232, 204),
    Accent = Color3.fromRGB(224, 88, 28),
    Text = Color3.fromRGB(45, 35, 75),
    Muted = Color3.fromRGB(108, 96, 130),
    Green = Color3.fromRGB(22, 138, 82),
    Red = Color3.fromRGB(210, 54, 54),
}

local TAB_COLORS = {
    Overview = Color3.fromRGB(38, 116, 210),
    Menu = Color3.fromRGB(224, 88, 28),
    Staff = Color3.fromRGB(134, 76, 190),
    Collect = Color3.fromRGB(22, 138, 82),
    Sales = Color3.fromRGB(10, 128, 140),
    Settings = Color3.fromRGB(96, 92, 120),
}

local TAB_ICONS = { Overview = "📊", Menu = "🍽", Staff = "👩‍🍳", Collect = "💰", Sales = "🧾", Settings = "⚙" }

-- The buttons over the game are brighter, with dark text.
local HUD = {
    Ink = Color3.fromRGB(45, 35, 75),
    Yellow = Color3.fromRGB(255, 206, 74),
    Orange = Color3.fromRGB(255, 158, 74),
    Green = Color3.fromRGB(84, 214, 134),
    Red = Color3.fromRGB(255, 120, 112),
    White = Color3.fromRGB(255, 255, 255),
}

local selectedTab = "Overview"
local restaurantData
local selectedRestaurant
local catalog = {}
local busy = false

local function invoke(action, data)
    local callSuccess, requestSuccess, result = pcall(function()
        return remote:InvokeServer(action, data)
    end)

    if not callSuccess then
        warn("[ManagementUI] Request error:", requestSuccess)
        return false, "Connection error"
    end

    if not requestSuccess then
        return false, result
    end

    return true, result
end

local function refreshData()
    local success, result = invoke("GetData")

    if success then
        restaurantData = result
        selectedRestaurant = result[1]
    else
        warn("[ManagementUI] Could not load restaurants:", result)
    end
end

local function refreshCatalog()
    local success, result = invoke("GetCatalog")

    if success then
        catalog = result
    else
        warn("[ManagementUI] Could not load catalog:", result)
    end
end

local function create(class, properties, parent)
    local object = Instance.new(class)

    for key, value in pairs(properties) do
        object[key] = value
    end

    object.Parent = parent
    return object
end

local function corner(object, radius)
    create("UICorner", {
        CornerRadius = UDim.new(0, radius or 8)
    }, object)
end

local function makeText(parent, text, size, color, font)
    return create("TextLabel", {
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = color or COLORS.Text,
        TextSize = (size or 13) + 2, -- the sizes below were too small to read
        Font = font or Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
    }, parent)
end

local gui = create("ScreenGui", {
    Name = "RestaurantManagementUI",
    ResetOnSpawn = false,
    DisplayOrder = 2, -- over the cooking hints
}, player:WaitForChild("PlayerGui"))

local openButton = create("TextButton", {
    Name = "ManageButton",
    Size = UDim2.fromOffset(150, 44),
    Position = UDim2.new(0, 24, 1, -68),
    BackgroundColor3 = HUD.Orange,
    Text = "📋 MANAGE [M]",
    TextColor3 = HUD.Ink,
    TextSize = 17,
    Font = Enum.Font.GothamBold,
}, gui)
corner(openButton, 12)

local window = create("Frame", {
    Name = "ManagementWindow",
    Size = UDim2.new(0.88, 0, 0.82, 0),
    Position = UDim2.fromScale(0.5, 0.5),
    AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = COLORS.Background,
    Visible = false,
}, gui)
corner(window, 12)

create("UISizeConstraint", {
    MinSize = Vector2.new(320, 360),
    MaxSize = Vector2.new(1050, 760),
}, window)

local sidebar = create("Frame", {
    Size = UDim2.new(0, 165, 1, 0),
    BackgroundColor3 = COLORS.Sidebar,
}, window)
corner(sidebar, 12)

local title = makeText(
    sidebar,
    "OPEN RESTAURANT",
    14,
    COLORS.Accent,
    Enum.Font.GothamBold
)
title.Position = UDim2.fromOffset(14, 18)
title.Size = UDim2.new(1, -25, 0, 28)

local subtitle = makeText(
    sidebar,
    "BUSINESS MANAGEMENT",
    9,
    COLORS.Muted
)
subtitle.Position = UDim2.fromOffset(14, 45)
subtitle.Size = UDim2.new(1, -25, 0, 20)

local content = create("Frame", {
    Position = UDim2.new(0, 180, 0, 0),
    Size = UDim2.new(1, -190, 1, 0),
    BackgroundTransparency = 1,
}, window)

local heading = makeText(
    content,
    "Overview",
    23,
    COLORS.Text,
    Enum.Font.GothamBold
)
heading.Position = UDim2.fromOffset(0, 18)
heading.Size = UDim2.new(1, -55, 0, 38)

local closeButton = create("TextButton", {
    Size = UDim2.fromOffset(36, 36),
    Position = UDim2.new(1, -42, 0, 16),
    BackgroundColor3 = COLORS.Red,
    Text = "X",
    TextColor3 = COLORS.Background,
    TextSize = 16,
    Font = Enum.Font.GothamBold,
}, content)
corner(closeButton, 8)
closeButton.Modal = true -- frees the mouse in first person while it is on screen

local body = create("ScrollingFrame", {
    Position = UDim2.fromOffset(0, 68),
    Size = UDim2.new(1, -8, 1, -82),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 5,
    ScrollBarImageColor3 = COLORS.Accent,
    CanvasSize = UDim2.fromOffset(0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, content)

create("UIPadding", {
    PaddingRight = UDim.new(0, 10),
    PaddingBottom = UDim.new(0, 12),
}, body)

create("UIListLayout", {
    Padding = UDim.new(0, 10),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, body)

local function clearBody()
    for _, child in ipairs(body:GetChildren()) do
        if child:IsA("GuiObject") then
            child:Destroy()
        end
    end
end

-- color marks what the card is about, like money or a warning.
local function card(label, value, color)
    local frame = create("Frame", {
        Size = UDim2.new(1, 0, 0, 70),
        BackgroundColor3 = COLORS.Panel,
    }, body)
    corner(frame, 8)

    corner(create("Frame", {
        Size = UDim2.new(0, 8, 1, -16),
        Position = UDim2.fromOffset(8, 8),
        BackgroundColor3 = color or TAB_COLORS[selectedTab],
        BorderSizePixel = 0,
    }, frame), 4)

    local labelText = makeText(frame, label, 11, COLORS.Muted)
    labelText.Position = UDim2.fromOffset(26, 8)
    labelText.Size = UDim2.new(1, -28, 0, 20)

    local valueText = makeText(
        frame,
        tostring(value),
        21,
        color or COLORS.Text,
        Enum.Font.GothamBold
    )
    valueText.Position = UDim2.fromOffset(26, 29)
    valueText.Size = UDim2.new(1, -28, 0, 30)
end

local function message(text)
    local label = makeText(body, text, 13, COLORS.Muted)
    label.Size = UDim2.new(1, 0, 0, 0)
    label.AutomaticSize = Enum.AutomaticSize.Y
    label.TextWrapped = true
end

-- Shown at the top, because the bottom of a long tab is off screen.
local function showProblem(text)
    local previous = body:FindFirstChild("Problem")

    if previous then
        previous:Destroy()
    end

    local label = makeText(body, text, 14, COLORS.Red, Enum.Font.GothamBold)
    label.Name = "Problem"
    label.LayoutOrder = -1
    label.Size = UDim2.new(1, 0, 0, 40)
    label.TextWrapped = true
    body.CanvasPosition = Vector2.new(0, 0)
end

local function sectionLabel(text)
    local label = makeText(
        body,
        text,
        12,
        COLORS.Accent,
        Enum.Font.GothamBold
    )
    label.Size = UDim2.new(1, 0, 0, 25)
end

local function textInput(initialText, placeholder)
    local input = create("TextBox", {
        Size = UDim2.new(1, 0, 0, 42),
        BackgroundColor3 = COLORS.Panel,
        Text = initialText or "",
        PlaceholderText = placeholder or "",
        TextColor3 = COLORS.Text,
        PlaceholderColor3 = COLORS.Muted,
        TextSize = 14,
        Font = Enum.Font.Gotham,
        ClearTextOnFocus = false,
    }, body)
    corner(input, 7)

    return input
end

local function actionButton(text, color, callback)
    local button = create("TextButton", {
        Size = UDim2.new(1, 0, 0, 42),
        BackgroundColor3 = color or COLORS.Accent,
        Text = text,
        TextColor3 = COLORS.Background,
        TextSize = 13,
        Font = Enum.Font.GothamBold,
    }, body)
    corner(button, 7)

    button.MouseButton1Click:Connect(callback)

    return button
end

local render

local function refreshAndRender()
    refreshData()
    render()
end

local function renderOverview()
    local restaurant = selectedRestaurant

    card("RESTAURANT", restaurant.Name)
    card("MONEY IN THE TILL", "฿" .. restaurant.Balance, COLORS.Green)
    card("BUSINESS STATUS", restaurant.IsOpen and "OPEN" or "CLOSED",
        restaurant.IsOpen and COLORS.Green or COLORS.Red)

    local ratings = restaurant.Ratings

    local function rating(key)
        return ratings[key] > 0 and string.format("%.1f", ratings[key]) or "–"
    end

    card(
        string.format(
            "taste %s • service %s • price %s • decor %s • variety %s • creativity %s",
            rating("Taste"), rating("Service"), rating("Price"),
            rating("Decoration"), rating("Variety"), rating("Creativity")
        ),
        string.format("%.1f / 5 ★  (%d visits)", restaurant.Stars, ratings.ReviewCount)
    )
    message("More stars bring more customers. Unhappy customers, and those who find no free table, cost you stars.")

    card("TOTAL REVENUE", "฿" .. restaurant.TotalRevenue, COLORS.Green)
    card("TOTAL EXPENSES", "฿" .. restaurant.TotalExpenses, COLORS.Red)
    card("TOTAL ORDERS", restaurant.TotalOrders)
end

local function act(action, data)
    if busy then
        return
    end

    busy = true
    data.RestaurantId = selectedRestaurant.RestaurantId
    local success, result = invoke(action, data)
    busy = false

    if success then
        refreshAndRender()
    else
        showProblem(tostring(result))
    end
end

local function renderSettings()
    local restaurant = selectedRestaurant

    sectionLabel("RESTAURANT IDENTITY")

    local nameInput = textInput(
        restaurant.Name,
        "Restaurant name"
    )

    actionButton("SAVE RESTAURANT NAME", COLORS.Accent, function()
        local success, result = invoke("Rename", {
            RestaurantId = restaurant.RestaurantId,
            Name = nameInput.Text,
        })

        if success then
            refreshAndRender()
        else
            showProblem("Could not rename: " .. tostring(result))
        end
    end)

    local level = restaurant.Building.Level
    local nextLevel = LayoutRules.LEVELS[level + 1]

    sectionLabel("SIZE: " .. string.upper(LayoutRules.LEVELS[level].Name))

    if nextLevel then
        message(string.format(
            "%s: %d x %d tiles, so room for more tables.%s", nextLevel.Name, nextLevel.Columns, nextLevel.Rows,
            level + 1 == LayoutRules.TABLE_ORDER_LEVEL
                and " Customers order at the table, so you will need a bill printer." or ""
        ))
        actionButton("UPGRADE FOR ฿" .. nextLevel.Price, COLORS.Accent, function()
            act("Upgrade", {})
        end)
    end

    local storeyPrice = LayoutRules.STOREY_PRICES[restaurant.Building.Storeys + 1]

    if storeyPrice and level >= LayoutRules.STOREY_LEVEL then
        message("Another floor gives you room for more tables, and 2 more chefs. Build stairs to reach it.")
        actionButton(
            "BUY FLOOR " .. restaurant.Building.Storeys + 1 .. " FOR ฿" .. storeyPrice,
            COLORS.Accent,
            function()
                act("BuyStorey", {})
            end
        )
    elseif storeyPrice then
        message("From a small restaurant on, you can also buy a second and a third floor.")
    end

    sectionLabel("ANOTHER KIND OF RESTAURANT")
    message("Start again as a made-to-order stand, a ramen bar or a cafe. Close the restaurant first.")
    actionButton("START OVER...", COLORS.Red, function()
        window.Visible = false
        player:SetAttribute("ChoosingKind", restaurant.RestaurantId)
    end)

    sectionLabel("BUSINESS STATUS")

    actionButton(
        restaurant.IsOpen and "CLOSE RESTAURANT" or "OPEN RESTAURANT",
        restaurant.IsOpen and COLORS.Red or COLORS.Green,
        function()
            local success, result = invoke("ToggleOpen", {
                RestaurantId = restaurant.RestaurantId,
                IsOpen = not restaurant.IsOpen,
            })

            if success then
                refreshAndRender()
            else
                showProblem(tostring(result))
            end
        end
    )
end

local function renderStaff()
    local restaurant = selectedRestaurant

    card("PERSONAL WALLET", "฿" .. restaurant.PlayerCash)
    sectionLabel("YOUR CHEFS")

    if #restaurant.Employees == 0 then
        message("No chefs yet. A chef cooks and serves on their own, and earns a share of each sale. You cook better and faster.")
    end

    for index, chef in ipairs(restaurant.Employees) do
        card(chef.Traits, string.format("%s • skill %d%% • earns %d%%", chef.Name, chef.Skill, chef.Share))
        actionButton("LET " .. string.upper(chef.Name) .. " GO", COLORS.Red, function()
            act("FireChef", { Index = index })
        end)
    end

    sectionLabel("LOOKING FOR WORK")

    for index, chef in ipairs(restaurant.Candidates) do
        card(chef.Traits, string.format("%s • skill %d%% • earns %d%%", chef.Name, chef.Skill, chef.Share))
        actionButton("HIRE FOR ฿" .. chef.Fee, COLORS.Green, function()
            act("HireChef", { Index = index })
        end)
    end

    actionButton("MEET NEW PEOPLE (฿20)", COLORS.Accent, function()
        act("RefreshChefs", {})
    end)

    sectionLabel("FRIENDS WHO CAN COOK HERE")

    local model = workspace.Restaurants:FindFirstChild("Restaurant_" .. player.UserId)
    local others = Players:GetPlayers()

    if #others == 1 then
        message("Nobody else is on this server. Helpers earn 30% of each dish they serve.")
    end

    for _, other in ipairs(others) do
        if other ~= player and model then
            local isHelper = model:GetAttribute("Helper_" .. other.UserId) == true

            actionButton(
                (isHelper and "REMOVE " or "ADD ") .. other.DisplayName,
                isHelper and COLORS.Red or COLORS.Green,
                function()
                    act("SetHelper", { UserId = other.UserId, IsHelper = not isHelper })
                end
            )
        end
    end
end

local function renderCollect()
    local restaurant = selectedRestaurant

    card("RESTAURANT BALANCE", "฿" .. restaurant.Balance, COLORS.Green)
    card("PERSONAL WALLET", "฿" .. (restaurant.PlayerCash or 0))

    sectionLabel("COLLECT EARNINGS")
    message("Transfer money earned by this restaurant into your personal wallet. Deposits are not available.")

    local amountInput = textInput(tostring(restaurant.Balance), "Enter whole amount")

    actionButton("COLLECT EARNINGS", COLORS.Green, function()
        if busy then
            return
        end

        local amount = tonumber(amountInput.Text)

        if not amount
            or amount ~= amount
            or amount == math.huge
            or amount == -math.huge
            or amount ~= math.floor(amount)
            or amount < 1 then
            showProblem("Enter a valid positive whole-number amount.")
            return
        end

        if amount > restaurant.Balance then
            showProblem("Not enough restaurant funds.")
            return
        end

        busy = true

        local success, result = invoke("Collect", {
            RestaurantId = restaurant.RestaurantId,
            Amount = amount,
        })

        busy = false

        if not success then
            warn("[Collect] Failed:", result)
            showProblem("Collection failed: " .. tostring(result))
            return
        end

        refreshData()
        render()

        print("[Collect] Successfully collected ฿" .. amount)
    end)

    sectionLabel("COLLECTION HISTORY")

    local transactions = restaurant.Transactions or {}
    local found = false

    for index = #transactions, 1, -1 do
        local transaction = transactions[index]

        if transaction.Type == "Collection" then
            found = true

            local dateText = os.date(
                "%d %b %Y, %H:%M",
                transaction.Timestamp
            )

            card(
                "COLLECTED • " .. dateText,
                "฿" .. transaction.Amount
            )
        end
    end

    if not found then
        message("No collections yet.")
    end
end

local function renderMenu()
    local restaurant = selectedRestaurant
    local quantities = {} -- [ingredient id] = portions

    if restaurant.HasLessons then
        sectionLabel("STANDARD MENU")
        message("Serve the newest dish well to unlock the next one. Each dish teaches you something new.")
        actionButton("SKIP THE LESSONS AND UNLOCK ALL", COLORS.Accent, function()
            act("SkipLessons", {})
        end)
    end

    sectionLabel("CREATE NEW DISH")
    message("Pick 1 to " .. GameConfig.MAX_PORTIONS .. " portions of each ingredient. Customers judge the combination, the cooking and the price.")
    message("Guests here mostly order " .. RestaurantKinds.Get(restaurant.Kind).Popular.Text .. ".")

    local nameInput = textInput("", "Dish name")
    local priceInput = textInput("", "Selling price (฿)")

    local methodIndex = 1
    local methodButton

    methodButton = actionButton("COOKING METHOD: Fresh (no heat)", COLORS.Accent, function()
        methodIndex = methodIndex % #GameConfig.COOKING_METHODS + 1
        methodButton.Text = "COOKING METHOD: " .. GameConfig.COOKING_METHODS[methodIndex]
    end)

    sectionLabel("AVAILABLE INGREDIENTS")

    local availableCount = 0

    for _, ingredient in ipairs(catalog) do
        local stock = restaurant.Inventory[ingredient.Id] or 0

        if stock > 0 then
            availableCount += 1

            local row = create("Frame", {
                Size = UDim2.new(1, 0, 0, 62),
                BackgroundColor3 = COLORS.Panel,
            }, body)
            corner(row, 7)

            local ingredientName = makeText(
                row,
                ingredient.Name,
                13,
                COLORS.Text,
                Enum.Font.GothamBold
            )
            ingredientName.Position = UDim2.fromOffset(70, 5)
            ingredientName.Size = UDim2.new(0.58, -12, 0, 24)

            local stockText = makeText(
                row,
                "1 portion = " .. ingredient.PortionSize .. " " .. ingredient.Unit,
                10,
                COLORS.Muted
            )
            stockText.Position = UDim2.fromOffset(70, 30)
            FoodPicture(row, ingredient.Id, UDim2.fromOffset(56, 58), UDim2.fromOffset(6, 2))
            stockText.Size = UDim2.new(0.58, -12, 0, 20)

            -- - 0 +
            local quantity = 0
            local quantityText = makeText(row, "0", 16, COLORS.Text, Enum.Font.GothamBold)
            quantityText.Position = UDim2.new(1, -84, 0.5, -17)
            quantityText.Size = UDim2.fromOffset(32, 34)
            quantityText.TextXAlignment = Enum.TextXAlignment.Center

            for _, step in ipairs({ -1, 1 }) do
                local stepButton = create("TextButton", {
                    Name = (step > 0 and "Add_" or "Remove_") .. ingredient.Id,
                    Position = UDim2.new(1, step > 0 and -48 or -124, 0.5, -18),
                    Size = UDim2.fromOffset(36, 36),
                    BackgroundColor3 = COLORS.Accent,
                    Text = step > 0 and "+" or "-",
                    TextColor3 = COLORS.Background,
                    TextSize = 20,
                    Font = Enum.Font.GothamBold,
                }, row)
                corner(stepButton, 6)

                stepButton.MouseButton1Click:Connect(function()
                    quantity = math.clamp(quantity + step, 0, GameConfig.MAX_PORTIONS)
                    quantityText.Text = tostring(quantity)
                    quantities[ingredient.Id] = quantity > 0 and quantity or nil
                end)
            end
        end
    end

    if availableCount == 0 then
        message("You have no ingredients in stock.")
    else
        actionButton("CREATE RECIPE", COLORS.Green, function()
            if busy then
                return
            end

            local price = tonumber(priceInput.Text)
            local ingredients = {}

            for ingredientId, quantity in pairs(quantities) do
                table.insert(ingredients, {
                    IngredientId = ingredientId,
                    Quantity = quantity,
                })
            end

            if #ingredients == 0 then
                showProblem("Choose at least one ingredient.")
                return
            end

            if not price or price ~= math.floor(price) or price < 1 then
                showProblem("Enter a valid whole-number selling price.")
                return
            end

            busy = true

            local success, result = invoke("CreateRecipe", {
                RestaurantId = restaurant.RestaurantId,
                Name = nameInput.Text,
                Method = GameConfig.COOKING_METHODS[methodIndex],
                Price = price,
                Ingredients = ingredients,
            })

            busy = false

            if not success then
                showProblem("Could not create recipe: " .. tostring(result))
                return
            end

            refreshData()
            render()
            print("[Menu] Recipe created successfully")
        end)
    end

    sectionLabel("YOUR MENU")

    local recipes = restaurant.Menu or {}

    if #recipes == 0 then
        message("Your menu is empty. Create your first dish above.")
    else
        for _, recipe in ipairs(recipes) do
            local frame = create("Frame", {
                Size = UDim2.new(1, 0, 0, 76),
                BackgroundColor3 = COLORS.Panel,
            }, body)
            corner(frame, 8)

            local recipeName = makeText(
                frame,
                recipe.Name,
                14,
                COLORS.Text,
                Enum.Font.GothamBold
            )
            recipeName.Position = UDim2.fromOffset(12, 8)
            recipeName.Size = UDim2.new(1, -115, 0, 24)

            local details = { "Fair price ฿" .. (recipe.FairPrice or "?"), recipe.Method }
            for _, ingredient in ipairs(recipe.Ingredients or {}) do
                table.insert(
                    details,
                    ingredient.Name .. " x" .. ingredient.Quantity
                )
            end

            local detailText = makeText(
                frame,
                table.concat(details, " • "),
                10,
                COLORS.Muted
            )
            detailText.Position = UDim2.fromOffset(12, 35)
            detailText.Size = UDim2.new(1, -125, 0, 28)
            detailText.TextTruncate = Enum.TextTruncate.AtEnd

            local priceInput = create("TextBox", {
                Position = UDim2.new(1, -82, 0, 8),
                Size = UDim2.fromOffset(70, 26),
                BackgroundColor3 = COLORS.Background,
                Text = "฿" .. recipe.Price,
                TextColor3 = COLORS.Accent,
                TextSize = 13,
                Font = Enum.Font.GothamBold,
            }, frame)
            corner(priceInput, 5)

            priceInput.FocusLost:Connect(function()
                local digits = priceInput.Text:gsub("[^%d%.]", "")
                local price = tonumber(digits)

                if price and price ~= recipe.Price then
                    local success, result = invoke("SetRecipePrice", {
                        RestaurantId = restaurant.RestaurantId,
                        RecipeId = recipe.RecipeId,
                        Price = price,
                    })

                    if success then
                        recipe.Price = price
                    else
                        showProblem(tostring(result))
                    end
                end

                priceInput.Text = "฿" .. recipe.Price
            end)

            local deleteButton = create("TextButton", {
                Position = UDim2.new(1, -82, 0, 39),
                Size = UDim2.fromOffset(70, 27),
                BackgroundColor3 = COLORS.Red,
                Text = "DELETE",
                TextColor3 = COLORS.Background,
                TextSize = 10,
                Font = Enum.Font.GothamBold,
            }, frame)
            corner(deleteButton, 5)

            deleteButton.MouseButton1Click:Connect(function()
                if busy then
                    return
                end

                busy = true
                local success, result = invoke("DeleteRecipe", {
                    RestaurantId = restaurant.RestaurantId,
                    RecipeId = recipe.RecipeId,
                })
                busy = false

                if not success then
                    showProblem("Could not delete recipe: " .. tostring(result))
                    return
                end

                refreshData()
                render()
            end)
        end
    end
end

local function renderSales()
    local sales = selectedRestaurant.SalesHistory

    if #sales == 0 then
        message("No sales yet. Open your restaurant and serve a customer.")
    end

    for index = #sales, 1, -1 do
        local sale = sales[index]

        card(
            string.format("%s • %.1f ★ • %s", sale.Dish, sale.Stars, sale.Comment),
            "฿" .. sale.Amount
        )
    end
end

render = function()
    clearBody()
    heading.Text = TAB_ICONS[selectedTab] .. "  " .. selectedTab
    heading.TextColor3 = TAB_COLORS[selectedTab]
    body.ScrollBarImageColor3 = TAB_COLORS[selectedTab]

    for _, child in ipairs(sidebar:GetChildren()) do
        if child:IsA("TextButton") then
            local color = TAB_COLORS[child.Name]
            child.BackgroundColor3 = child.Name == selectedTab and color or COLORS.Panel
            child.TextColor3 = child.Name == selectedTab and COLORS.Background or color
        end
    end

    if not selectedRestaurant then
        message("You don't own a restaurant yet. Claim a plot to get started.")
        return
    end

    if selectedTab == "Overview" then
        renderOverview()
    elseif selectedTab == "Settings" then
        renderSettings()
    elseif selectedTab == "Staff" then
        renderStaff()
    elseif selectedTab == "Collect" then
        renderCollect()
    elseif selectedTab == "Menu" then
        renderMenu()
    else
        renderSales()
    end
end

local tabs = {
    "Overview",
    "Menu",
    "Staff",
    "Collect",
    "Sales",
    "Settings",
}

for index, tab in ipairs(tabs) do
    local button = create("TextButton", {
        Name = tab,
        Position = UDim2.fromOffset(10, 82 + (index - 1) * 50),
        Size = UDim2.new(1, -20, 0, 44),
        BackgroundColor3 = COLORS.Panel,
        Text = TAB_ICONS[tab] .. "  " .. tab,
        TextColor3 = TAB_COLORS[tab],
        TextSize = 16,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, sidebar)
    corner(button, 10)

    create("UIPadding", {
        PaddingLeft = UDim.new(0, 10),
    }, button)

    button.MouseButton1Click:Connect(function()
        selectedTab = tab
        render()
    end)
end

local function openWindow()
    refreshData()
    refreshCatalog()

    selectedTab = "Overview"
    window.Visible = true
    render()
end

openButton.MouseButton1Click:Connect(openWindow)

-- In first person the mouse only turns the camera. Alt gives it back until the next Alt.
local freeMouse = create("TextButton", {
    Name = "FreeMouse",
    Size = UDim2.new(),
    BackgroundTransparency = 1,
    Text = "",
    Modal = true,
    Visible = false,
}, gui)

local mouseHint = makeText(gui, "ALT / OPTION: use the mouse", 13, HUD.White, Enum.Font.GothamBold)
mouseHint.Size = UDim2.fromOffset(300, 24)
mouseHint.Position = UDim2.new(0, 24, 1, -148)
mouseHint.TextStrokeTransparency = 0.3
mouseHint.Visible = false

UserInputService.InputBegan:Connect(function(input, handled)
    if input.KeyCode == Enum.KeyCode.LeftAlt then
        freeMouse.Visible = not freeMouse.Visible
    elseif input.KeyCode == Enum.KeyCode.M and not handled and not player:GetAttribute("Editing") then
        if window.Visible then
            window.Visible = false
        else
            openWindow()
        end
    end
end)

closeButton.MouseButton1Click:Connect(function()
    window.Visible = false
end)

---------------------------------------------------------------- always on screen

local toggleButton = create("TextButton", {
    Name = "ToggleButton",
    Size = UDim2.fromOffset(150, 44),
    Position = UDim2.new(0, 344, 1, -68),
    TextColor3 = HUD.Ink,
    TextSize = 17,
    Font = Enum.Font.GothamBold,
    Visible = false,
}, gui)
corner(toggleButton, 12)

-- Wallet, till and stars
local money = create("Frame", {
    Size = UDim2.fromOffset(470, 40),
    Position = UDim2.new(0, 24, 1, -118),
    BackgroundTransparency = 1,
}, gui)
create("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 8),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, money)

local function makePill(name, width, color, order)
    local pill = create("TextButton", {
        Name = name,
        Size = UDim2.new(0, width, 1, 0),
        BackgroundColor3 = color,
        LayoutOrder = order,
        AutoButtonColor = false,
        Text = "",
        TextColor3 = HUD.Ink,
        TextSize = 18,
        Font = Enum.Font.GothamBold,
    }, money)
    corner(pill, 20)

    return pill
end

local walletPill = makePill("Wallet", 160, HUD.Yellow, 1)
local tillPill = makePill("Till", 200, HUD.White, 2)
local starPill = makePill("Stars", 94, HUD.White, 3)

create("TextLabel", {
    Name = "Version",
    Size = UDim2.fromOffset(200, 16),
    Position = UDim2.new(1, -8, 1, -4),
    AnchorPoint = Vector2.new(1, 1),
    BackgroundTransparency = 1,
    Text = "Version " .. GameConfig.VERSION,
    TextXAlignment = Enum.TextXAlignment.Right,
    TextColor3 = HUD.White,
    TextStrokeTransparency = 0.5,
    TextSize = 13,
    Font = Enum.Font.GothamBold,
}, gui)

-- Signs and prompts of free plots are only for players without a restaurant.
local function hideFreePlots()
    for _, plot in ipairs(workspace.RestaurantPlots:GetChildren()) do
        local sign, prompt = plot:FindFirstChild("PlotSign"), plot:FindFirstChild("ClaimPrompt")

        if sign and prompt then
            sign.Enabled = false
            prompt.Enabled = false
        end
    end
end

local function getModel()
    local restaurants = workspace:FindFirstChild("Restaurants")

    return restaurants and restaurants:FindFirstChild("Restaurant_" .. player.UserId)
end

-- 500000 is ฿500,000
local function formatMoney(amount)
    local digits = tostring(math.floor(amount)):reverse():gsub("(%d%d%d)", "%1,"):reverse()

    return "฿" .. (digits:gsub("^,", ""))
end

toggleButton.MouseButton1Click:Connect(function()
    local model = getModel()

    if busy or not model then
        return
    end

    busy = true
    local success, result = invoke("ToggleOpen", {
        RestaurantId = model:GetAttribute("RestaurantId"),
        IsOpen = not model:GetAttribute("IsOpen"),
    })
    busy = false

    if not success then
        refreshData()
        refreshCatalog()
        selectedTab = "Settings"
        window.Visible = true
        render()
        showProblem(tostring(result))
    end
end)

task.spawn(function()
    while true do
        local model = getModel()
        local isEditing = player:GetAttribute("Editing") == true or player:GetAttribute("CloseUp") == true

        openButton.Visible = not isEditing
        mouseHint.Visible = UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
        toggleButton.Visible = model ~= nil and not isEditing
        money.Visible = model ~= nil and not isEditing

        if model then
            local isOpen = model:GetAttribute("IsOpen")

            toggleButton.Text = isOpen and "🔴 CLOSE" or "🟢 OPEN"
            toggleButton.BackgroundColor3 = isOpen and HUD.Red or HUD.Green
            local balance = model:GetAttribute("Balance") or 0
            local stars = model:GetAttribute("Stars") or 0

            walletPill.Text = "👛 " .. formatMoney(player:GetAttribute("Cash") or 0)
            tillPill.Text = "💰 Till " .. formatMoney(balance)
            tillPill.BackgroundColor3 = balance > 0 and HUD.Green or HUD.White
            starPill.Text = string.format("⭐ %.1f", stars)
            hideFreePlots()
        end

        task.wait(0.25)
    end
end)

print("[ManagementUI] Restaurant management interface loaded")
