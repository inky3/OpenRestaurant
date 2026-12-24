
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Money = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Money"))
local RestaurantKinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RestaurantKinds"))
local FoodPicture = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FoodPicture"))
local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local HiringRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HiringRules"))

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

local TABS = {
    { Name = "Home", Icon = "🏠", Color = Color3.fromRGB(38, 116, 210) },
    { Name = "Order", Icon = "🚚", Color = Color3.fromRGB(10, 128, 140) },
    { Name = "Staff", Icon = "👩‍🍳", Color = Color3.fromRGB(134, 76, 190) },
    { Name = "Hire", Icon = "🤝", Color = Color3.fromRGB(224, 88, 28) },
    { Name = "Money", Icon = "💰", Color = Color3.fromRGB(22, 138, 82) },
    { Name = "Settings", Icon = "⚙", Color = Color3.fromRGB(96, 92, 120) },
}

-- The buttons over the game are brighter, with dark text.
local HUD = {
    Ink = Color3.fromRGB(45, 35, 75),
    Yellow = Color3.fromRGB(255, 206, 74),
    Orange = Color3.fromRGB(255, 158, 74),
    Green = Color3.fromRGB(84, 214, 134),
    Red = Color3.fromRGB(255, 120, 112),
    White = Color3.fromRGB(255, 255, 255),
}

local selectedTab = TABS[1]
local restaurantData
local selectedRestaurant
local busy = false
local MAX_SALES = 20 -- in the list
local ORDER_STEP = 5 -- portions
local FULL_STOCK = 20 -- what FILL UP goes for
local LOW_STOCK = 5

local cart = {} -- [ingredient id] = portions to order
local wish = { Skill = 0, OnlyGood = false } -- for the agency, see HiringRules
local talkingTo -- the id of the person whose card comes first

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
    11,
    COLORS.Accent,
    Enum.Font.GothamBold
)
title.Position = UDim2.fromOffset(14, 18)
title.Size = UDim2.new(1, -25, 0, 28)

local subtitle = makeText(
    sidebar,
    "YOUR BUSINESS",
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
    "",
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
        BackgroundColor3 = color or selectedTab.Color,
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

    button.Activated:Connect(callback)

    return button
end

local render

local function refreshAndRender()
    refreshData()
    render()
end

-- onDone runs before the window shows the news. Can be nil.
local function act(action, data, onDone)
    if busy then
        return
    end

    busy = true
    data.RestaurantId = selectedRestaurant.RestaurantId
    local success, result = invoke(action, data)
    busy = false

    if success then
        if onDone then
            onDone()
        end

        refreshAndRender()
    else
        showProblem(tostring(result))
    end
end

-- A row of big buttons. tiles: { Icon, Title, Text, Color, Callback }. Returns the last one.
local function tileRow(tiles)
    local row = create("Frame", { Size = UDim2.new(1, 0, 0, 104), BackgroundTransparency = 1 }, body)
    local tile

    for index, data in ipairs(tiles) do
        tile = create("TextButton", {
            Name = data.Title,
            Size = UDim2.new(1 / #tiles, -8, 1, 0),
            Position = UDim2.new((index - 1) / #tiles, 0, 0, 0),
            BackgroundColor3 = data.Color,
            Text = "",
        }, row)
        corner(tile, 12)
        tile.Activated:Connect(data.Callback)

        local icon = makeText(tile, data.Icon, 26, COLORS.Background)
        icon.Position = UDim2.fromOffset(12, 6)
        icon.Size = UDim2.fromOffset(40, 38)

        local name = makeText(tile, data.Title, 16, COLORS.Background, Enum.Font.GothamBold)
        name.Name = "Title"
        name.Position = UDim2.fromOffset(12, 44)
        name.Size = UDim2.new(1, -20, 0, 24)

        local text = makeText(tile, data.Text, 12, COLORS.Background)
        text.Position = UDim2.fromOffset(12, 68)
        text.Size = UDim2.new(1, -20, 0, 28)
        text.TextWrapped = true
    end

    return tile
end

-- What guests think, and how to do better
local RATINGS = {
    { Key = "Taste", Name = "Food", Tip = "Hit gold and green when you cook, or hire a better chef." },
    { Key = "Service", Name = "Speed", Tip = "Guests wait too long. Hire staff, or upgrade your stove." },
    { Key = "Price", Name = "Prices", Tip = "Lower your prices in the recipe book." },
    { Key = "Decoration", Name = "Looks", Tip = "Add decoration: BUILD > Decoration. Different things count more." },
    { Key = "Variety", Name = "Choice", Tip = "Put more dishes on the menu." },
    { Key = "Creativity", Name = "Recipes", Tip = "Dishes with more ingredients impress guests." },
}

local showTab

local function toggleOpen()
    act("ToggleOpen", { IsOpen = not selectedRestaurant.IsOpen })
end

local function collectAll()
    if selectedRestaurant.Balance > 0 then
        act("Collect", { Amount = selectedRestaurant.Balance })
    else
        showProblem("The till is empty. Serve some guests first.")
    end
end

local function renderRatings()
    local ratings = selectedRestaurant.Ratings

    sectionLabel(string.format("WHAT GUESTS THINK: %.1f / 5 ★   (%d visits)", selectedRestaurant.Stars, ratings.ReviewCount))

    if ratings.ReviewCount == 0 then
        message("Nobody has visited you yet. More stars bring more guests.")
        return
    end

    local worst

    for _, rating in ipairs(RATINGS) do
        local value = ratings[rating.Key]
        local color = value >= 4 and COLORS.Green or value >= 2.5 and COLORS.Accent or COLORS.Red
        local row = create("Frame", { Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1 }, body)

        makeText(row, rating.Name, 13, COLORS.Text, Enum.Font.GothamBold).Size = UDim2.new(0, 90, 1, 0)

        local bar = create("Frame", {
            Size = UDim2.new(1, -200, 0, 12),
            Position = UDim2.new(0, 96, 0.5, -6),
            BackgroundColor3 = COLORS.Sidebar,
        }, row)
        corner(bar, 6)
        corner(create("Frame", { Size = UDim2.fromScale(math.clamp(value / 5, 0.02, 1), 1), BackgroundColor3 = color }, bar), 6)

        local word = makeText(row, value == 0 and "New" or value >= 4 and "Great" or value >= 2.5 and "Okay" or "Bad", 13, color, Enum.Font.GothamBold)
        word.Position = UDim2.new(1, -92, 0, 0)
        word.Size = UDim2.new(0, 90, 1, 0)

        if value > 0 and (not worst or value < ratings[worst.Key]) then
            worst = rating
        end
    end

    if worst and ratings[worst.Key] < 4 then
        message("💡 " .. worst.Tip)
    end
end

local function getOrderText()
    local soldOut = 0

    for _, dish in ipairs(selectedRestaurant.Menu) do
        soldOut += (dish.IsSoldOut and 1 or 0)
    end

    return soldOut > 0 and "⚠ Sold out: " .. soldOut .. (soldOut == 1 and " dish" or " dishes") or "Ingredients for your dishes"
end

local function getDelivery()
    local restaurants = workspace:FindFirstChild("Restaurants")
    local model = restaurants and restaurants:FindFirstChild("Restaurant_" .. player.UserId)

    return model and model:GetAttribute("Delivery")
end

local function renderOrder()
    local restaurant = selectedRestaurant
    local delivery = getDelivery()
    local isOnTheWay = delivery == "Van"

    local orderTile = tileRow({
        { Icon = "🧺", Title = "FILL UP", Text = FULL_STOCK .. " portions of everything", Color = COLORS.Accent, Callback = function()
            for _, item in ipairs(restaurant.Ingredients) do
                local missing = math.ceil((FULL_STOCK - item.Have) / ORDER_STEP) * ORDER_STEP
                cart[item.Id] = missing > 0 and missing or nil
            end

            render()
        end },
        { Icon = "🚚", Title = "ON THE WAY",
            Text = isOnTheWay and "The van brings it to your cashier" or "You have " .. Money(restaurant.PlayerCash) .. " + " .. Money(restaurant.Balance) .. " in the till",
            Color = COLORS.Muted, Callback = function()
            local items = {}

            for _, item in ipairs(restaurant.Ingredients) do
                items[item.Id] = cart[item.Id]
            end

            act("OrderIngredients", { Items = items }, function()
                cart = {}
            end)
        end },
    })

    local function showTotal()
        local total = 0

        for _, item in ipairs(restaurant.Ingredients) do
            total += (cart[item.Id] or 0) * item.Price
        end

        if not isOnTheWay then
            orderTile.Title.Text = "ORDER FOR " .. Money(total)
            orderTile.BackgroundColor3 = total > 0 and COLORS.Green or COLORS.Muted
        end
    end

    showTotal()

    if delivery == "Box" then
        message("📦 A box is waiting at the cashier. Put it away [F], or let your staff do it.")
    else
        message("One portion is for one dish. Click + for what you need, then ORDER. A van brings it to your shop.")
    end

    for _, item in ipairs(restaurant.Ingredients) do
        local row = create("Frame", { Name = "Order_" .. item.Id, Size = UDim2.new(1, 0, 0, 54), BackgroundColor3 = COLORS.Panel }, body)
        corner(row, 8)
        FoodPicture(row, item.Id, UDim2.fromOffset(50, 50), UDim2.fromOffset(6, 2))

        local name = makeText(row, item.Name, 15, COLORS.Text, Enum.Font.GothamBold)
        name.Position = UDim2.fromOffset(66, 5)
        name.Size = UDim2.new(1, -330, 0, 24)

        local isLow = item.Have <= LOW_STOCK
        local have = makeText(row, item.Have == 0 and "None left!" or item.Have .. " left" .. (isLow and ", running low" or ""), 13,
            isLow and COLORS.Red or COLORS.Muted, isLow and Enum.Font.GothamBold or nil)
        have.Position = UDim2.fromOffset(66, 28)
        have.Size = UDim2.new(1, -330, 0, 20)

        local price = makeText(row, "", 13, COLORS.Muted)
        price.Position = UDim2.new(1, -256, 0, 0)
        price.Size = UDim2.new(0, 90, 1, 0)

        local amount = makeText(row, "", 17, nil, Enum.Font.GothamBold)
        amount.Position = UDim2.new(1, -108, 0, 0)
        amount.Size = UDim2.new(0, 52, 1, 0)
        amount.TextXAlignment = Enum.TextXAlignment.Center

        local function showQuantity()
            local quantity = cart[item.Id] or 0

            price.Text = quantity > 0 and Money(quantity * item.Price) or Money(item.Price) .. " each"
            amount.Text = tostring(quantity)
            amount.TextColor3 = quantity > 0 and COLORS.Green or COLORS.Muted
        end

        showQuantity()

        for index, change in ipairs({ -ORDER_STEP, ORDER_STEP }) do
            local button = create("TextButton", {
                Name = change > 0 and "More" or "Less",
                Size = UDim2.fromOffset(44, 38),
                Position = UDim2.new(1, index == 1 and -156 or -52, 0, 8),
                BackgroundColor3 = change > 0 and COLORS.Green or COLORS.Sidebar,
                Text = change > 0 and "+" or "−",
                TextColor3 = change > 0 and COLORS.Background or COLORS.Text,
                TextSize = 24,
                Font = Enum.Font.GothamBold,
            }, row)
            corner(button, 8)
            button.Activated:Connect(function()
                local quantity = math.clamp((cart[item.Id] or 0) + change, 0, restaurant.MaxStock - item.Have)

                cart[item.Id] = quantity > 0 and quantity or nil
                showQuantity()
                showTotal()
            end)
        end
    end
end

local function renderHome()
    local restaurant = selectedRestaurant

    tileRow({
        { Icon = restaurant.IsOpen and "🔴" or "🟢", Title = restaurant.IsOpen and "CLOSE" or "OPEN",
            Text = restaurant.IsOpen and "You are open now" or "Let guests in",
            Color = restaurant.IsOpen and COLORS.Red or COLORS.Green, Callback = toggleOpen },
        { Icon = "💰", Title = "TAKE " .. Money(restaurant.Balance), Text = "From the till to your wallet",
            Color = COLORS.Green, Callback = collectAll },
        { Icon = "🔨", Title = "BUILD", Text = "Furniture, walls, more space", Color = COLORS.Accent, Callback = function()
            window.Visible = false
            player:SetAttribute("WantsToBuild", true)
        end },
    })
    tileRow({
        { Icon = "📖", Title = "RECIPES", Text = #restaurant.Menu .. " dishes on the menu", Color = Color3.fromRGB(38, 116, 210), Callback = function()
            window.Visible = false
            player:SetAttribute("BookOpen", true)
        end },
        { Icon = "🚚", Title = "ORDER", Text = getOrderText(), Color = Color3.fromRGB(196, 110, 20), Callback = function()
            showTab("Order")
        end },
        { Icon = "👩‍🍳", Title = "STAFF", Text = #restaurant.Employees == 0 and "Nobody yet. Find somebody!" or #restaurant.Employees .. " people work here",
            Color = Color3.fromRGB(134, 76, 190), Callback = function()
            showTab(#restaurant.Employees == 0 and "Hire" or "Staff")
        end },
        { Icon = "🔁", Title = "SWITCH", Text = "Play your other profile", Color = Color3.fromRGB(10, 128, 140), Callback = function()
            window.Visible = false
            player:SetAttribute("Switching", restaurant.RestaurantId)
        end },
    })
    renderRatings()
end

local function renderSettings()
    local restaurant = selectedRestaurant

    sectionLabel("NAME OF YOUR RESTAURANT")

    local nameInput = textInput(restaurant.Name, "Restaurant name")

    actionButton("SAVE NAME", COLORS.Accent, function()
        act("Rename", { Name = nameInput.Text })
    end)

    sectionLabel("START AGAIN")
    message("You have: " .. RestaurantKinds.Get(restaurant.Kind).Name
        .. ". Starting again empties this profile, and then you choose what to open. Your other profile does not change.")

    local startOverButton

    startOverButton = actionButton("START THIS ONE OVER", COLORS.Red, function()
        if startOverButton.Text == "START THIS ONE OVER" then
            startOverButton.Text = "SURE? The building, money, menu, staff and stars will be gone. Click again."
        elseif restaurant.IsOpen then
            showProblem("Close the restaurant and let the customers leave first")
        else
            window.Visible = false
            player:SetAttribute("StartingOver", restaurant.Slot)
            player:SetAttribute("Switching", restaurant.RestaurantId) -- last: this one opens the choice
        end
    end)

    if RunService:IsStudio() then
        sectionLabel("ONLY IN STUDIO")
        actionButton("+ 100,000G TO TEST WITH", COLORS.Accent, function()
            act("TestMoney", {})
        end)
    end
end

-- A card that grows with its lines
local function staffCard()
    local frame = create("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = COLORS.Panel,
    }, body)
    corner(frame, 8)
    create("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, frame)
    create("UIPadding", {
        PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10),
        PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12),
    }, frame)

    return frame
end

local function staffLine(frame, text, size, color, font)
    local label = makeText(frame, text, size, color or COLORS.Text, font)
    label.Size = UDim2.new(1, 0, 0, size + 6)
    label.TextWrapped = true

    return label
end

-- A row of buttons that share the width. buttons: { Text, Color, IsOn, Callback }
local function staffButtons(frame, buttons)
    local row = create("Frame", { Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1 }, frame)

    for index, data in ipairs(buttons) do
        local button = create("TextButton", {
            Size = UDim2.new(1 / #buttons, -6, 1, 0),
            Position = UDim2.fromScale((index - 1) / #buttons, 0),
            BackgroundColor3 = data.IsOn and data.Color or COLORS.Sidebar,
            Text = data.Text,
            TextColor3 = data.IsOn and COLORS.Background or COLORS.Text,
            TextSize = 13,
            Font = Enum.Font.GothamBold,
        }, row)
        corner(button, 7)
        button.Activated:Connect(data.Callback)
    end
end

-- What somebody is like: skill, speed, and every trait with what it does
local function describePerson(frame, person)
    staffLine(frame, "Skill: " .. person.Skill .. "   (as a chef: " .. person.Cooking .. ")", 14)

    for _, trait in ipairs(person.Traits) do
        local row = create("Frame", { Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1 }, frame)
        local name = makeText(row, trait.Name, 13, COLORS.Background, Enum.Font.GothamBold)
        name.Size = UDim2.new(0, 112, 1, 0)
        name.BackgroundTransparency = 0
        name.BackgroundColor3 = trait.Good and COLORS.Green or COLORS.Red
        name.TextXAlignment = Enum.TextXAlignment.Center
        corner(name, 6)

        local effect = makeText(row, trait.Text, 13, trait.Good and COLORS.Green or COLORS.Red)
        effect.Position = UDim2.fromOffset(122, 0)
        effect.Size = UDim2.new(1, -122, 1, 0)
    end
end

local function renderStaff()
    local restaurant = selectedRestaurant

    if #restaurant.Employees == 0 then
        message("Nobody works here yet.")
        actionButton("🤝 HIRE SOMEBODY", COLORS.Accent, function()
            showTab("Hire")
        end)
    else
        message("Good pay makes people happy and fast. Bad pay makes them slow. "
            .. "Wages come from the till while you are open, or else from your wallet.")
    end

    for index, person in ipairs(restaurant.Employees) do
        local frame = staffCard()
        local jobs = {}

        staffLine(frame, person.Name .. "   " .. person.Face .. " " .. person.Mood, 18, nil, Enum.Font.GothamBold)
        staffLine(frame, "Mood: " .. person.Mood .. ", " .. person.Reason .. "   •   Works: " .. person.Speed, 14,
            (person.Mood == "Unhappy" or person.Mood == "Angry") and COLORS.Red or COLORS.Muted)
        describePerson(frame, person)

        for _, role in ipairs(restaurant.Roles) do
            table.insert(jobs, {
                Text = role.Icon .. " " .. role.Id, Color = COLORS.Accent, IsOn = person.Roles[role.Id],
                Callback = function()
                    act("SetRole", { Index = index, Role = role.Id, IsOn = not person.Roles[role.Id] })
                end,
            })
        end

        staffLine(frame, "JOBS   (click to turn on or off, one person can do several)", 12, COLORS.Muted, Enum.Font.GothamBold)
        staffButtons(frame, jobs)

        for _, role in ipairs(restaurant.Roles) do
            if person.Roles[role.Id] then
                staffLine(frame, role.Icon .. " " .. role.Text, 13, COLORS.Muted)
            end
        end

        staffLine(frame, "WAGE: " .. Money(person.Wage) .. " a minute   (wants " .. Money(person.AskedWage) .. ")", 14, nil, Enum.Font.GothamBold)
        staffButtons(frame, {
            { Text = "− " .. Money(restaurant.WageStep), Color = COLORS.Red, IsOn = true, Callback = function()
                act("SetWage", { Index = index, Wage = person.Wage - restaurant.WageStep })
            end },
            { Text = "+ " .. Money(restaurant.WageStep), Color = COLORS.Green, IsOn = true, Callback = function()
                act("SetWage", { Index = index, Wage = person.Wage + restaurant.WageStep })
            end },
            { Text = "LET GO", IsOn = false, Callback = function()
                act("Fire", { Index = index })
            end },
        })
    end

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

local SOURCES = { WalkIn = "🚶 Came by", Poster = "📜 Saw your poster", Online = "🌐 Saw your ad", Agency = "🔔 From the agency" }

local function addPerson(person)
    local frame = staffCard()

    if person.Id == talkingTo then
        create("UIStroke", { Color = COLORS.Accent, Thickness = 3 }, frame)
    end

    staffLine(frame, person.Name, 18, nil, Enum.Font.GothamBold)
    staffLine(frame, SOURCES[person.Source] .. "   •   wants " .. Money(person.AskedWage) .. " a minute", 14, COLORS.Muted)
    describePerson(frame, person)
    staffButtons(frame, {
        { Text = "HIRE", Color = COLORS.Green, IsOn = true, Callback = function()
            act("Hire", { Id = person.Id })
        end },
        { Text = "NO, THANKS", IsOn = false, Callback = function()
            act("Decline", { Id = person.Id })
        end },
    })
end

-- One button for every plan, or how long it still goes on
local function addPlans(frame, way, secondsLeft, wanted)
    if secondsLeft then
        staffLine(frame, "🟢 Running: " .. math.ceil(secondsLeft / 60) .. " min left", 14, COLORS.Green, Enum.Font.GothamBold)
        return
    end

    local buttons = {}

    for _, plan in ipairs(HiringRules[way].Plans) do
        local price = HiringRules.GetPrice(way, plan.Minutes, wanted)

        table.insert(buttons, {
            Text = plan.Minutes .. " min: " .. Money(price), IsOn = price <= selectedRestaurant.PlayerCash, Color = COLORS.Green,
            Callback = function()
                act("StartHiring", { Way = way, Minutes = plan.Minutes, Wish = wanted })
            end,
        })
    end

    staffButtons(frame, buttons)
end

local function addWishes(frame)
    local jobs = { { Text = "Any job", Color = COLORS.Accent, IsOn = wish.Role == nil, Callback = function()
        wish.Role = nil
        render()
    end } }
    local skills = {}

    for _, role in ipairs(selectedRestaurant.Roles) do
        table.insert(jobs, { Text = role.Icon .. " " .. role.Id, Color = COLORS.Accent, IsOn = wish.Role == role.Id, Callback = function()
            wish.Role = role.Id
            render()
        end })
    end

    for _, skill in ipairs(HiringRules.SKILL_WISHES) do
        table.insert(skills, { Text = skill.Name, Color = COLORS.Accent, IsOn = wish.Skill == skill.Least, Callback = function()
            wish.Skill = skill.Least
            render()
        end })
    end

    table.insert(skills, { Text = "No bad traits", Color = COLORS.Accent, IsOn = wish.OnlyGood, Callback = function()
        wish.OnlyGood = not wish.OnlyGood
        render()
    end })

    staffButtons(frame, jobs)
    staffButtons(frame, skills)
end

local function renderHire()
    local hiring = selectedRestaurant.Hiring

    sectionLabel("WHO WANTS TO WORK HERE   (room for " .. hiring.Room .. " more)")

    if #hiring.People == 0 then
        message("Nobody right now. Sometimes people come by and wave in front of your restaurant. For better ones, look for them here.")
    end

    for _, isFirst in ipairs({ true, false }) do
        for _, person in ipairs(hiring.People) do
            if (person.Id == talkingTo) == isFirst then
                addPerson(person)
            end
        end
    end

    sectionLabel("LOOK FOR PEOPLE   (you have " .. Money(selectedRestaurant.PlayerCash) .. ")")

    local poster = staffCard()
    staffLine(poster, "📜 Poster", 18, nil, Enum.Font.GothamBold)
    staffLine(poster, "Cheap, but people rarely come. Beginners, a little better than who comes by.", 14, COLORS.Muted)
    addPlans(poster, "Poster", hiring.Poster)

    local online = staffCard()
    staffLine(online, "🌐 Online ad", 18, nil, Enum.Font.GothamBold)
    staffLine(online, "People come often, and many know the work.", 14, COLORS.Muted)
    addPlans(online, "Online", hiring.Online)

    local agency = staffCard()
    staffLine(agency, "🔎 Agency", 18, nil, Enum.Font.GothamBold)
    staffLine(agency, "Say who you want. More wishes cost more and take longer, and they may find nobody.", 14, COLORS.Muted)

    if not hiring.Agency then
        addWishes(agency)
    end

    addPlans(agency, "Agency", hiring.Agency, wish)
end

local function renderMoney()
    local restaurant = selectedRestaurant

    tileRow({ { Icon = "💰", Title = "TAKE " .. Money(restaurant.Balance), Text = "From the till to your wallet",
        Color = COLORS.Green, Callback = collectAll } })
    card("YOUR WALLET", Money(restaurant.PlayerCash))
    card("EARNED SO FAR  •  " .. restaurant.TotalOrders .. " dishes", Money(restaurant.TotalRevenue), COLORS.Green)
    card("PAID FOR STAFF, FRIENDS AND INGREDIENTS", Money(restaurant.TotalExpenses), COLORS.Red)

    sectionLabel("LAST SALES")

    if #restaurant.SalesHistory == 0 then
        message("No sales yet. Open your restaurant and serve a guest.")
    end

    for index = #restaurant.SalesHistory, math.max(1, #restaurant.SalesHistory - MAX_SALES + 1), -1 do
        local sale = restaurant.SalesHistory[index]

        card(string.format("%s  •  %.1f ★  •  %s", sale.Dish, sale.Stars, sale.Comment), Money(sale.Amount))
    end
end

local RENDER = {
    Home = renderHome, Order = renderOrder, Staff = renderStaff, Hire = renderHire, Money = renderMoney, Settings = renderSettings,
}

render = function()
    clearBody()
    heading.Text = selectedTab.Icon .. "  " .. (selectedTab.Name == "Home" and selectedRestaurant and selectedRestaurant.Name or selectedTab.Name)
    heading.TextColor3 = selectedTab.Color
    body.ScrollBarImageColor3 = selectedTab.Color

    for _, tab in ipairs(TABS) do
        local button = sidebar["Tab_" .. tab.Name]

        button.BackgroundColor3 = tab == selectedTab and tab.Color or COLORS.Panel
        button.TextColor3 = tab == selectedTab and COLORS.Background or tab.Color
    end

    if not selectedRestaurant then
        message("You don't own a restaurant yet. Claim a plot to get started.")
        return
    end

    RENDER[selectedTab.Name]()
end

showTab = function(name)
    for _, tab in ipairs(TABS) do
        if tab.Name == name then
            selectedTab = tab
        end
    end

    body.CanvasPosition = Vector2.new(0, 0)
    render()
end

for index, tab in ipairs(TABS) do
    local button = create("TextButton", {
        Name = "Tab_" .. tab.Name,
        Position = UDim2.fromOffset(10, 82 + (index - 1) * 56),
        Size = UDim2.new(1, -20, 0, 48),
        BackgroundColor3 = COLORS.Panel,
        Text = tab.Icon .. "  " .. tab.Name,
        TextColor3 = tab.Color,
        TextSize = 17,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, sidebar)
    corner(button, 10)

    create("UIPadding", {
        PaddingLeft = UDim.new(0, 10),
    }, button)

    button.Activated:Connect(function()
        showTab(tab.Name)
    end)
end

local function openWindow()
    refreshData()

    window.Visible = true
    showTab("Home")
end

openButton.MouseButton1Click:Connect(openWindow)

-- Talking to somebody who wants a job
ReplicatedStorage:WaitForChild("KitchenEvent").OnClientEvent:Connect(function(kind, id)
    if kind == "Applicant" then
        talkingTo = id
        refreshData()
        window.Visible = true
        showTab("Hire")
    end
end)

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
        window.Visible = true
        showTab("Home")
        showProblem(tostring(result))
    end
end)

task.spawn(function()
    local applicants = 0

    while true do
        local model = getModel()
        local isEditing = player:GetAttribute("Editing") == true or player:GetAttribute("CloseUp") == true

        -- They would lie over the window.
        isEditing = isEditing or window.Visible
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

            walletPill.Text = "👛 " .. Money(player:GetAttribute("Cash") or 0)
            tillPill.Text = "💰 Till " .. Money(balance)
            tillPill.BackgroundColor3 = balance > 0 and HUD.Green or HUD.White
            starPill.Text = string.format("⭐ %.1f", stars)

            local count = model:GetAttribute("Applicants") or 0

            openButton.Text = count > 0 and "🔔 MANAGE (" .. count .. ")" or "📋 MANAGE [M]"
            sidebar.Tab_Hire.Text = count > 0 and "🤝  Hire  🔔" .. count or "🤝  Hire"

            if count ~= applicants and window.Visible and selectedTab.Name == "Hire" and not busy then
                refreshData()
                render()
            end

            applicants = count
            hideFreePlots()
        end

        task.wait(0.25)
    end
end)

print("[ManagementUI] Restaurant management interface loaded")
