
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild(
    "RestaurantManagementFunction"
)

local COLORS = {
    Background = Color3.fromRGB(28, 27, 25),
    Panel = Color3.fromRGB(42, 40, 36),
    Sidebar = Color3.fromRGB(33, 31, 28),
    Accent = Color3.fromRGB(190, 145, 91),
    Text = Color3.fromRGB(242, 235, 221),
    Muted = Color3.fromRGB(160, 153, 140),
    Green = Color3.fromRGB(104, 166, 119),
    Red = Color3.fromRGB(190, 95, 85),
}

local selectedTab = "Overview"
local restaurantData
local selectedRestaurant
local catalog = {}
local quantities = {}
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
        TextSize = size or 14,
        Font = font or Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
    }, parent)
end

local gui = create("ScreenGui", {
    Name = "RestaurantManagementUI",
    ResetOnSpawn = false,
}, player:WaitForChild("PlayerGui"))

local openButton = create("TextButton", {
    Name = "ManageButton",
    Size = UDim2.fromOffset(150, 44),
    Position = UDim2.new(0, 24, 1, -68),
    BackgroundColor3 = COLORS.Accent,
    Text = "MANAGE",
    TextColor3 = COLORS.Background,
    TextSize = 14,
    Font = Enum.Font.GothamBold,
}, gui)
corner(openButton, 8)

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
    BackgroundColor3 = COLORS.Panel,
    Text = "X",
    TextColor3 = COLORS.Text,
    TextSize = 16,
    Font = Enum.Font.GothamBold,
}, content)
corner(closeButton, 8)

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

local function card(label, value)
    local frame = create("Frame", {
        Size = UDim2.new(1, 0, 0, 70),
        BackgroundColor3 = COLORS.Panel,
    }, body)
    corner(frame, 8)

    local labelText = makeText(frame, label, 11, COLORS.Muted)
    labelText.Position = UDim2.fromOffset(14, 8)
    labelText.Size = UDim2.new(1, -28, 0, 20)

    local valueText = makeText(
        frame,
        tostring(value),
        19,
        COLORS.Text,
        Enum.Font.GothamBold
    )
    valueText.Position = UDim2.fromOffset(14, 29)
    valueText.Size = UDim2.new(1, -28, 0, 30)
end

local function message(text)
    local label = makeText(body, text, 13, COLORS.Muted)
    label.Size = UDim2.new(1, 0, 0, 60)
    label.TextWrapped = true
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

local function purchase(ingredient)
    if busy or not selectedRestaurant then
        return
    end

    busy = true

    local quantity = quantities[ingredient.Id] or 1

    local success, result = invoke("PurchaseIngredient", {
        RestaurantId = selectedRestaurant.RestaurantId,
        IngredientId = ingredient.Id,
        Quantity = quantity,
    })

    busy = false

    if not success then
        warn("[Shop] Purchase failed:", result)
        message("Purchase failed: " .. tostring(result))
        return
    end

    refreshData()

    local purchaseData = result.Purchase

    print(
        "[Shop] Purchased",
        purchaseData.Ingredient,
        "x" .. purchaseData.Quantity,
        "Total:",
        purchaseData.TotalCost
    )

    render()
end

local function renderOverview()
    local restaurant = selectedRestaurant

    card("RESTAURANT", restaurant.Name)
    card("BUSINESS BALANCE", "฿" .. restaurant.Balance)
    card("BUSINESS STATUS", restaurant.IsOpen and "OPEN" or "CLOSED")
    card("TOTAL REVENUE", "฿" .. restaurant.TotalRevenue)
    card("TOTAL EXPENSES", "฿" .. restaurant.TotalExpenses)
    card("TOTAL ORDERS", restaurant.TotalOrders)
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
            warn("[Settings] Rename failed:", result)
        end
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
                warn("[Settings] Status update failed:", result)
            end
        end
    )
end

local function renderShop()
    sectionLabel("INGREDIENT SHOP")
    message("Purchase ingredients for your restaurant. Prices are charged to your business balance.")

    for _, ingredient in ipairs(catalog) do
        local frame = create("Frame", {
            Size = UDim2.new(1, 0, 0, 112),
            BackgroundColor3 = COLORS.Panel,
        }, body)
        corner(frame, 8)

        local icon = makeText(frame, ingredient.Icon, 25)
        icon.Position = UDim2.fromOffset(12, 10)
        icon.Size = UDim2.fromOffset(38, 35)

        local name = makeText(
            frame,
            ingredient.Name,
            14,
            COLORS.Text,
            Enum.Font.GothamBold
        )
        name.Position = UDim2.fromOffset(55, 8)
        name.Size = UDim2.new(1, -65, 0, 22)

        local description = makeText(
            frame,
            ingredient.Description,
            10,
            COLORS.Muted
        )
        description.Position = UDim2.fromOffset(55, 31)
        description.Size = UDim2.new(1, -65, 0, 20)
        description.TextTruncate = Enum.TextTruncate.AtEnd

        local price = makeText(
            frame,
            "฿" .. ingredient.Price .. " / " .. ingredient.Unit,
            11,
            COLORS.Accent,
            Enum.Font.GothamBold
        )
        price.Position = UDim2.fromOffset(12, 65)
        price.Size = UDim2.new(0.42, 0, 0, 25)

        local quantity = quantities[ingredient.Id] or 1

        local quantityLabel = makeText(
            frame,
            "Qty: " .. quantity,
            11,
            COLORS.Text
        )
        quantityLabel.Position = UDim2.new(0.43, 0, 0, 65)
        quantityLabel.Size = UDim2.new(0.22, 0, 0, 25)
        quantityLabel.TextXAlignment = Enum.TextXAlignment.Center

        local minus = create("TextButton", {
            Position = UDim2.new(0.65, 0, 0, 65),
            Size = UDim2.fromOffset(27, 27),
            BackgroundColor3 = COLORS.Background,
            Text = "-",
            TextColor3 = COLORS.Text,
            TextSize = 16,
            Font = Enum.Font.GothamBold,
        }, frame)
        corner(minus, 5)

        local plus = create("TextButton", {
            Position = UDim2.new(0.65, 31, 0, 65),
            Size = UDim2.fromOffset(27, 27),
            BackgroundColor3 = COLORS.Background,
            Text = "+",
            TextColor3 = COLORS.Text,
            TextSize = 16,
            Font = Enum.Font.GothamBold,
        }, frame)
        corner(plus, 5)

        minus.MouseButton1Click:Connect(function()
            quantities[ingredient.Id] = math.max(1, quantity - 1)
            render()
        end)

        plus.MouseButton1Click:Connect(function()
            quantities[ingredient.Id] = math.min(100, quantity + 1)
            render()
        end)

        local buy = create("TextButton", {
            Position = UDim2.new(1, -88, 0, 65),
            Size = UDim2.fromOffset(76, 27),
            BackgroundColor3 = COLORS.Accent,
            Text = "BUY",
            TextColor3 = COLORS.Background,
            TextSize = 11,
            Font = Enum.Font.GothamBold,
        }, frame)
        corner(buy, 5)

        buy.MouseButton1Click:Connect(function()
            purchase(ingredient)
        end)
    end
end

local function renderInventory()
    sectionLabel("RESTAURANT STOCK")

    local foundStock = false

    for _, ingredient in ipairs(catalog) do
        local stock = selectedRestaurant.Inventory[ingredient.Id] or 0

        if stock > 0 then
            foundStock = true
            card(
                ingredient.Icon .. "  " .. ingredient.Name,
                tostring(stock) .. " " .. ingredient.Unit
            )
        end
    end

    if not foundStock then
        message("Your inventory is empty. Visit the Shop to purchase ingredients.")
    end
end

local function renderCollect()
    local restaurant = selectedRestaurant

    card("RESTAURANT BALANCE", "฿" .. restaurant.Balance)
    card("PERSONAL WALLET", "฿" .. (restaurant.PlayerCash or 0))

    sectionLabel("COLLECT EARNINGS")
    message("Transfer money earned by this restaurant into your personal wallet. Deposits are not available.")

    local amountInput = textInput("", "Enter whole amount")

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
            message("Enter a valid positive whole-number amount.")
            return
        end

        if amount > restaurant.Balance then
            message("Not enough restaurant funds.")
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
            message("Collection failed: " .. tostring(result))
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
    local ingredientInputs = {}

    sectionLabel("CREATE NEW DISH")
    message("Choose ingredients from your current stock. Enter the amount used per serving. Empty fields are ignored.")

    local nameInput = textInput("", "Dish name")
    local priceInput = textInput("", "Selling price (฿)")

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
                ingredient.Icon .. "  " .. ingredient.Name,
                13,
                COLORS.Text,
                Enum.Font.GothamBold
            )
            ingredientName.Position = UDim2.fromOffset(12, 5)
            ingredientName.Size = UDim2.new(0.58, -12, 0, 24)

            local stockText = makeText(
                row,
                "Stock: " .. tostring(stock) .. " " .. ingredient.Unit,
                10,
                COLORS.Muted
            )
            stockText.Position = UDim2.fromOffset(12, 30)
            stockText.Size = UDim2.new(0.58, -12, 0, 20)

            local quantityInput = create("TextBox", {
                Position = UDim2.new(1, -112, 0.5, -17),
                Size = UDim2.fromOffset(98, 34),
                BackgroundColor3 = COLORS.Background,
                Text = "",
                PlaceholderText = "Amount",
                TextColor3 = COLORS.Text,
                PlaceholderColor3 = COLORS.Muted,
                TextSize = 12,
                Font = Enum.Font.Gotham,
                ClearTextOnFocus = false,
            }, row)
            corner(quantityInput, 6)

            ingredientInputs[ingredient.Id] = quantityInput
        end
    end

    if availableCount == 0 then
        message("You have no ingredients in stock. Visit the Shop first.")
    else
        actionButton("CREATE RECIPE", COLORS.Green, function()
            if busy then
                return
            end

            local price = tonumber(priceInput.Text)
            local ingredients = {}

            for ingredientId, input in pairs(ingredientInputs) do
                local raw = input.Text:gsub(",", ".")
                if raw ~= "" then
                    local quantity = tonumber(raw)

                    if not quantity or quantity <= 0 then
                        message("Ingredient amounts must be positive numbers.")
                        return
                    end

                    table.insert(ingredients, {
                        IngredientId = ingredientId,
                        Quantity = quantity,
                    })
                end
            end

            if #ingredients == 0 then
                message("Choose at least one ingredient.")
                return
            end

            if not price or price ~= math.floor(price) or price < 1 then
                message("Enter a valid whole-number selling price.")
                return
            end

            busy = true

            local success, result = invoke("CreateRecipe", {
                RestaurantId = restaurant.RestaurantId,
                Name = nameInput.Text,
                Price = price,
                Ingredients = ingredients,
            })

            busy = false

            if not success then
                message("Could not create recipe: " .. tostring(result))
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

            local details = {}
            for _, ingredient in ipairs(recipe.Ingredients or {}) do
                table.insert(
                    details,
                    ingredient.Name .. " " .. tostring(ingredient.Quantity) .. " " .. ingredient.Unit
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

            local priceText = makeText(
                frame,
                "฿" .. tostring(recipe.Price),
                13,
                COLORS.Accent,
                Enum.Font.GothamBold
            )
            priceText.Position = UDim2.new(1, -105, 0, 8)
            priceText.Size = UDim2.fromOffset(92, 22)
            priceText.TextXAlignment = Enum.TextXAlignment.Right

            local deleteButton = create("TextButton", {
                Position = UDim2.new(1, -82, 0, 39),
                Size = UDim2.fromOffset(70, 27),
                BackgroundColor3 = COLORS.Red,
                Text = "DELETE",
                TextColor3 = COLORS.Text,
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
                    message("Could not delete recipe: " .. tostring(result))
                    return
                end

                refreshData()
                render()
            end)
        end
    end
end

local function renderPlaceholder(tab)
    if tab == "Sales" then
        message("No transactions recorded yet. Sales history will appear when customers start ordering.")
    end
end

render = function()
    clearBody()
    heading.Text = selectedTab

    if not selectedRestaurant then
        message("You don't own a restaurant yet. Claim a plot to get started.")
        return
    end

    if selectedTab == "Overview" then
        renderOverview()
    elseif selectedTab == "Settings" then
        renderSettings()
    elseif selectedTab == "Shop" then
        renderShop()
    elseif selectedTab == "Inventory" then
        renderInventory()
    elseif selectedTab == "Collect" then
        renderCollect()
    elseif selectedTab == "Menu" then
        renderMenu()
    else
        renderPlaceholder(selectedTab)
    end
end

local tabs = {
    "Overview",
    "Settings",
    "Shop",
    "Inventory",
    "Collect",
    "Menu",
    "Sales",
}

for index, tab in ipairs(tabs) do
    local button = create("TextButton", {
        Position = UDim2.fromOffset(10, 82 + (index - 1) * 45),
        Size = UDim2.new(1, -20, 0, 38),
        BackgroundColor3 = COLORS.Sidebar,
        Text = tab,
        TextColor3 = COLORS.Text,
        TextSize = 12,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, sidebar)

    create("UIPadding", {
        PaddingLeft = UDim.new(0, 10),
    }, button)

    button.MouseButton1Click:Connect(function()
        selectedTab = tab
        render()
    end)
end

openButton.MouseButton1Click:Connect(function()
    refreshData()
    refreshCatalog()

    selectedTab = "Overview"
    window.Visible = true
    render()
end)

closeButton.MouseButton1Click:Connect(function()
    window.Visible = false
end)

print("[ManagementUI] Restaurant management interface loaded")
