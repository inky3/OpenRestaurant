-- The management window: the day, ordering, goals, staff, money and settings. The buttons that
-- open it are in Hud.client.lua.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeliveryRules = require(Shared:WaitForChild("DeliveryRules"))
local DishPhoto = require(Shared:WaitForChild("DishPhoto"))
local FoodPicture = require(Shared:WaitForChild("FoodPicture"))
local HiringRules = require(Shared:WaitForChild("HiringRules"))
local InviteFriends = require(Shared:WaitForChild("InviteFriends"))
local Look = require(Shared:WaitForChild("Look"))
local Money = require(Shared:WaitForChild("Money"))
local Rankings = require(Shared:WaitForChild("Rankings"))
local RestaurantKinds = require(Shared:WaitForChild("RestaurantKinds"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("RestaurantManagementFunction")

local TABS = {
    { Name = "Tab_Home", Page = "Home", Label = "Home", Icon = "🏠", Color = Look.INDIGO },
    { Name = "Tab_Order", Page = "Order", Label = "Order", Icon = "🚚", Color = Look.TEAL },
    { Name = "Tab_Staff", Page = "Staff", Label = "Staff", Icon = "👩‍🍳", Color = Look.PURPLE },
    { Name = "Tab_Hire", Page = "Hire", Label = "Hire", Icon = "🤝", Color = Look.ORANGE },
    { Name = "Tab_Money", Page = "Money", Label = "Money", Icon = "💰", Color = Look.GREEN },
    { Name = "Tab_Goals", Page = "Goals", Label = "Goals", Icon = "🎯", Color = Look.PINK },
    { Name = "Tab_Settings", Page = "Settings", Label = "Settings", Icon = "⚙️", Color = Look.GRAY },
}

local ORDER_STEP = 5 -- portions
local FULL_STOCK = 20 -- what FILL UP goes for
local LOW_STOCK = 5
local MAX_SALES = 10 -- in the list
local MAX_BEST = 5 -- dishes
local SIDE = 270 -- width of the panel on the right

local CENTER = Enum.TextXAlignment.Center
local RIGHT = Enum.TextXAlignment.Right

local selectedTab = TABS[1]
local selectedRestaurant -- data from the server
local busy = false

local cart = {} -- [ingredient id] = portions to order
local deliverySpeed = "Regular" -- one of DeliveryRules.SPEEDS
local shownPerson -- the key of the employee on the right
local wish = { Skill = 0, OnlyGood = false } -- for the agency, see HiringRules
local talkingTo -- the id of the person whose card comes first

local create, addLabel = Look.Create, Look.Text
local render, showTab

---------------------------------------------------------------- the server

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
        selectedRestaurant = result[1]
    else
        warn("[ManagementUI] Could not load restaurants:", result)
    end
end

---------------------------------------------------------------- the window

local gui = create("ScreenGui", {
    Name = "RestaurantManagementUI",
    ResetOnSpawn = false,
    DisplayOrder = 2, -- over the cooking hints
}, player:WaitForChild("PlayerGui"))

local window = Look.Window(gui, "ManagementWindow", UDim2.new(0.95, 0, 0.93, 0), Vector2.new(1080, 700), TABS, function(name)
    showTab(name:sub(5))
end)

local function makeScroll(name)
    local scroll = create("ScrollingFrame", {
        Name = name,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 6,
        CanvasSize = UDim2.fromOffset(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, window.Content)
    create("UIPadding", {
        PaddingTop = UDim.new(0, 3), PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 12), PaddingBottom = UDim.new(0, 8),
    }, scroll)
    create("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)

    return scroll
end

local body = makeScroll("Body")
local sidePanel = Look.Card(window.Content, {
    Name = "SidePanel", Size = UDim2.new(0, SIDE, 1, -20), Position = UDim2.new(1, -SIDE - 10, 0, 10),
})
local side = makeScroll("Side")
side.Parent = sidePanel
side.Size = UDim2.new(1, -16, 1, -16)
side.Position = UDim2.fromOffset(10, 8)

local function clear(parent)
    for _, child in ipairs(parent:GetChildren()) do
        if child:IsA("GuiObject") then
            child:Destroy()
        end
    end
end

-- A row without a color, to put things next to each other
local function addRow(parent, height)
    return create("Frame", { Size = UDim2.new(1, 0, 0, height), BackgroundTransparency = 1 }, parent)
end

local function addTitle(parent, text)
    return addLabel(parent, text, 18, selectedTab.Color, { Size = UDim2.new(1, 0, 0, 24) })
end

-- A text that takes as many lines as it needs
local function addNote(parent, text, color)
    return addLabel(parent, text, 15, color or Look.MUTED, {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
    })
end

-- Shown at the top, because the bottom of a long page is off screen.
local function showProblem(text)
    local previous = body:FindFirstChild("Problem")

    if previous then
        previous:Destroy()
    end

    Look.Round(addLabel(body, "⚠️  " .. text, 17, Look.WHITE, {
        Name = "Problem", LayoutOrder = -1, Size = UDim2.new(1, 0, 0, 44), TextWrapped = true, TextXAlignment = CENTER,
        BackgroundTransparency = 0, BackgroundColor3 = Look.RED,
    }), 12)
    body.CanvasPosition = Vector2.new(0, 0)
end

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

---------------------------------------------------------------- pieces for several pages

-- Cards next to each other. The row grows when there are more.
local function addGrid(parent, cellSize)
    local grid = create("Frame", {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
    }, parent)
    create("UIGridLayout", {
        CellSize = cellSize, CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder,
    }, grid)

    return grid
end

-- Buttons that share the width. buttons: { Name, Text, Color, IsOff, Callback }
local function addButtons(parent, height, buttons)
    local row = addRow(parent, height)

    for index, data in ipairs(buttons) do
        Look.Button(row, data.Text, data.IsOff and Look.SAND or data.Color, {
            Name = data.Name or data.Text,
            Size = UDim2.new(1 / #buttons, index < #buttons and -8 or 0, 1, 0),
            Position = UDim2.fromScale((index - 1) / #buttons, 0),
            TextSize = data.TextSize or 16,
        }, data.Callback, height)
    end

    return row
end

-- Big buttons with a picture. tiles: { Icon, Title, Info, Color, Callback }
local function addTiles(parent, tiles)
    local row = addRow(parent, 78)

    for index, data in ipairs(tiles) do
        local tile = Look.Button(row, "", data.Color, {
            Name = data.Title,
            Size = UDim2.new(1 / #tiles, index < #tiles and -10 or 0, 1, 0),
            Position = UDim2.fromScale((index - 1) / #tiles, 0),
        }, data.Callback, 78)

        addLabel(tile, data.Icon, 36, nil, { Position = UDim2.fromOffset(14, 0), Size = UDim2.new(0, 46, 1, -6) })
        addLabel(tile, data.Title, 22, Look.WHITE, { Position = UDim2.fromOffset(68, 12), Size = UDim2.new(1, -72, 0, 28) })
        addLabel(tile, data.Info, 14, Look.WHITE, { Position = UDim2.fromOffset(68, 40), Size = UDim2.new(1, -72, 0, 20) })
    end
end

-- A bar that is filled from 0 to 1. properties: Size and Position
local function addBar(parent, part, color, properties)
    local track = create("Frame", { Name = "Track", BackgroundColor3 = Look.SAND }, nil)

    for key, value in pairs(properties) do
        track[key] = value
    end

    Look.Round(track, 8)
    Look.Round(create("Frame", {
        Name = "Fill", Size = UDim2.fromScale(math.clamp(part, 0.03, 1), 1), BackgroundColor3 = color,
    }, track), 8)
    track.Parent = parent

    return track
end

local function getRestaurantModel()
    local restaurants = workspace:FindFirstChild("Restaurants")

    return restaurants and restaurants:FindFirstChild("Restaurant_" .. player.UserId)
end

---------------------------------------------------------------- Home

-- What guests think, and how to do better
local RATINGS = {
    { Key = "Taste", Icon = "🍲", Name = "Food", Tip = "Hit gold and green when you cook, or hire a better chef." },
    { Key = "Service", Icon = "⏱️", Name = "Speed", Tip = "Guests wait too long. Hire staff, or upgrade your stove." },
    { Key = "Price", Icon = "🏷️", Name = "Prices", Tip = "Lower your prices in the recipe book." },
    { Key = "Decoration", Icon = "🌿", Name = "Looks", Tip = "Build more decoration. Different things count more." },
    { Key = "Variety", Icon = "📖", Name = "Choice", Tip = "Put more dishes on the menu." },
    { Key = "Creativity", Icon = "✨", Name = "Recipes", Tip = "Dishes with more ingredients impress guests." },
}

local function collectAll()
    if selectedRestaurant.Balance > 0 then
        act("Collect", { Amount = selectedRestaurant.Balance })
    else
        showProblem("The till is empty. Serve some guests first.")
    end
end

local function addRating(grid, rating, value)
    local color = value >= 4 and Look.GREEN or value >= 2.5 and Look.ORANGE or Look.RED
    local word = value >= 4 and "Great" or value >= 2.5 and "Okay" or "Bad"
    local tile = create("Frame", { BackgroundColor3 = Look.CREAM }, grid)
    Look.Round(tile, 10)

    addLabel(tile, rating.Icon, 26, nil, { Size = UDim2.new(0, 48, 1, 0), TextXAlignment = CENTER })
    addLabel(tile, rating.Name, 17, nil, { Position = UDim2.fromOffset(50, 8), Size = UDim2.new(1, -56, 0, 22) })
    addLabel(tile, value == 0 and "New" or word, 16, value == 0 and Look.MUTED or color, {
        Position = UDim2.fromOffset(50, 8), Size = UDim2.new(1, -62, 0, 22), TextXAlignment = RIGHT,
    })
    addBar(tile, value / 5, value == 0 and Look.LINE or color, { Position = UDim2.fromOffset(50, 36), Size = UDim2.new(1, -62, 0, 14) })
end

local MEDALS = { "🥇", "🥈", "🥉", "4", "5" }

local function renderRankings()
    local rankings = Rankings.Get()
    local row = addRow(body, 218)
    local columns = {
        { Title = "⭐ Best rated here", List = rankings.Rated, Empty = "Nobody has served " .. Rankings.MIN_REVIEWS .. " guests yet" },
        { Title = "💰 Richest here", List = rankings.Rich, Empty = "" },
    }

    for index, column in ipairs(columns) do
        local card = Look.Card(row, { Size = UDim2.new(0.5, index == 1 and -10 or 0, 1, -4), Position = UDim2.new((index - 1) / 2, 0, 0, 2) })

        addLabel(card, column.Title, 19, selectedTab.Color, { Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -20, 0, 28) })

        if #column.List == 0 then
            addLabel(card, column.Empty, 15, Look.MUTED, { Position = UDim2.fromOffset(14, 40), Size = UDim2.new(1, -28, 0, 28) })
        end

        for place, entry in ipairs(column.List) do
            local y = 8 + place * 33
            local isMe = entry.UserId == player.UserId

            addLabel(card, MEDALS[place], 20, nil, { Position = UDim2.fromOffset(12, y), Size = UDim2.fromOffset(30, 28), TextXAlignment = CENTER })
            addLabel(card, entry.Name, 17, isMe and selectedTab.Color or nil, {
                Position = UDim2.fromOffset(50, y), Size = UDim2.new(1, -170, 0, 28), TextTruncate = Enum.TextTruncate.AtEnd,
            })
            addLabel(card, index == 1 and string.format("%.1f", entry.Value) or Money(entry.Value), 17, nil, {
                Position = UDim2.new(1, -120, 0, y), Size = UDim2.fromOffset(106, 28), TextXAlignment = RIGHT,
            })
        end
    end
end

local function renderHome()
    local restaurant = selectedRestaurant
    local ratings = restaurant.Ratings

    addTiles(body, {
        { Icon = restaurant.IsOpen and "🔴" or "🟢", Title = restaurant.IsOpen and "CLOSE" or "OPEN",
            Info = restaurant.IsOpen and "You are open" or "Let guests in",
            Color = restaurant.IsOpen and Look.RED or Look.GREEN, Callback = function()
                act("ToggleOpen", { IsOpen = not restaurant.IsOpen })
            end },
        { Icon = "💰", Title = "TAKE " .. Money(restaurant.Balance), Info = "From the till", Color = Look.ORANGE, Callback = collectAll },
        { Icon = "🔁", Title = "SWITCH", Info = "Your other profile", Color = Look.BLUE, Callback = function()
            window.Frame.Visible = false
            player:SetAttribute("Switching", restaurant.RestaurantId)
        end },
    })

    if ratings.Cap then
        addNote(body, "🔒 To get 2 stars or more, unlock a new recipe in the recipe book [R]")
    end

    local card = Look.Card(body, { Size = UDim2.new(1, 0, 0, 160) })
    local full = math.floor(restaurant.Stars + 0.5)

    addLabel(card, string.format("%.1f", restaurant.Stars), 58, nil, {
        Position = UDim2.fromOffset(0, 16), Size = UDim2.fromOffset(196, 62), TextXAlignment = CENTER,
    })
    addLabel(card, string.rep("★", full) .. string.rep("☆", 5 - full), 28, Color3.fromRGB(240, 164, 20), {
        Position = UDim2.fromOffset(0, 80), Size = UDim2.fromOffset(196, 32), TextXAlignment = CENTER,
    })
    addLabel(card, ratings.ReviewCount .. (ratings.ReviewCount == 1 and " guest" or " guests"), 15, Look.MUTED, {
        Position = UDim2.fromOffset(0, 114), Size = UDim2.fromOffset(196, 22), TextXAlignment = CENTER,
    })

    local holder = create("Frame", {
        Position = UDim2.fromOffset(196, 12), Size = UDim2.new(1, -198, 1, -20), BackgroundTransparency = 1,
    }, card)
    local grid = addGrid(holder, UDim2.new(1 / 3, -10, 0, 63))
    local worst

    for _, rating in ipairs(RATINGS) do
        local value = ratings[rating.Key]

        addRating(grid, rating, value)

        if value > 0 and (not worst or value < ratings[worst.Key]) then
            worst = rating
        end
    end

    local tip = ratings.ReviewCount == 0 and "Nobody has visited you yet. More stars bring more guests."
        or worst and ratings[worst.Key] < 4 and worst.Name .. ": " .. worst.Tip
        or "Guests love it here. Keep going!"

    Look.Round(addLabel(body, "💡  " .. tip, 17, nil, {
        Size = UDim2.new(1, 0, 0, 44), TextWrapped = true, TextXAlignment = CENTER,
        BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(255, 232, 160),
    }), 12)
    renderRankings()
end

---------------------------------------------------------------- Order

local function addOrderCard(grid, item, maximum, onChanged)
    local isLow = item.Have <= LOW_STOCK
    local card = Look.Card(grid, { Name = "Order_" .. item.Id })
    card.UIStroke.Color = isLow and Look.RED or Look.LINE

    FoodPicture(card, item.Id, UDim2.new(1, -30, 0, 62), UDim2.fromOffset(15, 4))
    addLabel(card, item.Name, 16, nil, { Position = UDim2.fromOffset(2, 66), Size = UDim2.new(1, -4, 0, 20), TextXAlignment = CENTER })
    addLabel(card, item.Have == 0 and "None left!" or item.Have .. " left", 14, isLow and Look.RED or Look.MUTED, {
        Position = UDim2.fromOffset(2, 86), Size = UDim2.new(1, -4, 0, 18), TextXAlignment = CENTER,
    })

    local amount = addLabel(card, "", 18, nil, { Position = UDim2.new(0, 0, 1, -44), Size = UDim2.new(1, 0, 0, 34), TextXAlignment = CENTER })

    local function showQuantity()
        local quantity = cart[item.Id] or 0

        amount.Text = quantity > 0 and "+" .. quantity or Money(item.Price)
        amount.TextColor3 = quantity > 0 and Look.GREEN or Look.MUTED
        amount.TextSize = quantity > 0 and 18 or 15
    end

    showQuantity()

    for _, change in ipairs({ -ORDER_STEP, ORDER_STEP }) do
        Look.Button(card, change > 0 and "+" or "−", change > 0 and Look.GREEN or Look.SAND, {
            Name = change > 0 and "More" or "Less",
            Size = UDim2.fromOffset(34, 36),
            Position = change > 0 and UDim2.new(1, -39, 1, -44) or UDim2.new(0, 5, 1, -44),
            TextSize = 26,
        }, function()
            local quantity = math.clamp((cart[item.Id] or 0) + change, 0, maximum - item.Have)

            cart[item.Id] = quantity > 0 and quantity or nil
            showQuantity()
            onChanged()
        end)
    end
end

local function renderOrder()
    local restaurant = selectedRestaurant
    local model = getRestaurantModel()
    local delivery = model and model:GetAttribute("Delivery")
    local speedButtons = {}
    local showTotal

    if delivery == "Box" then
        addNote(side, "📦 A box is at the cashier. Put it away [F], or let your staff do it.", Look.INK)
    end

    addButtons(side, 42, { { Name = "FillUp", Text = "🧺 FILL UP TO " .. FULL_STOCK, Color = Look.ORANGE, Callback = function()
        for _, item in ipairs(restaurant.Ingredients) do
            local missing = math.ceil((FULL_STOCK - item.Have) / ORDER_STEP) * ORDER_STEP
            cart[item.Id] = missing > 0 and missing or nil
        end

        render()
    end } })

    for _, speed in ipairs(DeliveryRules.SPEEDS) do
        local button = Look.Button(side, "", Look.SAND, { Name = "Speed_" .. speed.Id, Size = UDim2.new(1, 0, 0, 44) }, function()
            deliverySpeed = speed.Id
            showTotal()
        end)
        addLabel(button, speed.Icon, 22, nil, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0, 34, 1, -4) })
        speedButtons[speed] = {
            Button = button,
            addLabel(button, speed.Id, 17, nil, { Position = UDim2.fromOffset(46, 2), Size = UDim2.new(1, -50, 0, 20) }),
            addLabel(button, speed.Text, 13, nil, { Position = UDim2.fromOffset(46, 20), Size = UDim2.new(1, -50, 0, 17) }),
            addLabel(button, "", 18, nil, { Name = "Fee", Position = UDim2.new(1, -92, 0, 0), Size = UDim2.new(0, 82, 1, -4), TextXAlignment = RIGHT }),
        }
    end

    local receipt = addRow(side, 44)
    local names = addLabel(receipt, "Food\nDelivery", 15, Look.MUTED, { Size = UDim2.fromScale(1, 1) })
    local prices = addLabel(receipt, "", 16, nil, { Name = "Prices", Size = UDim2.fromScale(1, 1), TextXAlignment = RIGHT })

    local orderButton = Look.Button(side, "", Look.GREEN, { Name = "ORDER", Size = UDim2.new(1, 0, 0, 54), TextSize = 22 }, function()
        local items = {}

        for _, item in ipairs(restaurant.Ingredients) do
            items[item.Id] = cart[item.Id]
        end

        act("OrderIngredients", { Items = items, Speed = deliverySpeed }, function()
            cart = {}
        end)
    end)

    showTotal = function()
        local food, weight = 0, 0

        for _, item in ipairs(restaurant.Ingredients) do
            food += (cart[item.Id] or 0) * item.Price
            weight += (cart[item.Id] or 0) * item.Weight
        end

        for speed, parts in pairs(speedButtons) do
            local isChosen = speed.Id == deliverySpeed

            parts.Button.BackgroundColor3 = isChosen and selectedTab.Color or Look.SAND
            parts[3].Text = Money(DeliveryRules.GetFee(weight, speed))

            for _, label in ipairs(parts) do
                label.TextColor3 = isChosen and Look.WHITE or Look.INK
            end
        end

        local fee = food > 0 and DeliveryRules.GetFee(weight, DeliveryRules.GetSpeed(deliverySpeed)) or 0

        names.Text = string.format("Food\nDelivery (%.1f kg)", weight)
        prices.Text = Money(food) .. "\n" .. Money(fee)
        orderButton.Text = delivery == "Truck" and "🚚 ON THE WAY" or "ORDER  " .. Money(food + fee)
        orderButton.BackgroundColor3 = food > 0 and not delivery and Look.GREEN or Look.GRAY
    end

    showTotal()

    local grid = addGrid(body, UDim2.fromOffset(118, 152))

    for _, item in ipairs(restaurant.Ingredients) do
        addOrderCard(grid, item, restaurant.MaxStock, showTotal)
    end
end

---------------------------------------------------------------- Goals

local function renderGoals()
    local goals = selectedRestaurant.Goals
    local row = addRow(body, 238)
    local done = 0

    for index, goal in ipairs(goals.List) do
        local card = Look.Card(row, {
            Size = UDim2.new(1 / #goals.List, -10, 1, -4), Position = UDim2.new((index - 1) / #goals.List, 0, 0, 2),
        })
        card.UIStroke.Color = goal.IsDone and Look.GREEN or Look.LINE
        done += (goal.IsDone and 1 or 0)

        addLabel(card, goal.IsDone and "✅" or goal.Icon, 52, nil, { Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 62), TextXAlignment = CENTER })
        addLabel(card, goal.Text, 18, nil, {
            Position = UDim2.fromOffset(12, 78), Size = UDim2.new(1, -24, 0, 48), TextWrapped = true, TextXAlignment = CENTER,
        })

        local track = addBar(card, goal.Count / goal.Target, goal.IsDone and Look.GREEN or selectedTab.Color, {
            Position = UDim2.fromOffset(18, 134), Size = UDim2.new(1, -36, 0, 24),
        })
        addLabel(track, goal.Count .. " / " .. goal.Target, 16, nil, { Size = UDim2.fromScale(1, 1), TextXAlignment = CENTER, ZIndex = 2 })

        Look.Round(addLabel(card, goal.IsDone and "PAID" or "+" .. Money(goal.Reward), 22, goal.IsDone and Look.GREEN or Look.INK, {
            Position = UDim2.new(0.5, 0, 1, -56), AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(140, 42), TextXAlignment = CENTER,
            BackgroundTransparency = 0, BackgroundColor3 = goal.IsDone and Look.CREAM or Look.YELLOW,
        }), 21)
    end

    Look.Round(addLabel(body, done == #goals.List and "🎉  All done for today. See you tomorrow!"
        or "🎁  Finish all three for another " .. Money(goals.Bonus), 19, Look.WHITE, {
        Size = UDim2.new(1, -10, 0, 48), TextXAlignment = CENTER, BackgroundTransparency = 0, BackgroundColor3 = selectedTab.Color,
    }), 14)
    addNote(body, string.format("New goals in %d h %d min", math.floor(goals.SecondsLeft / 3600), math.floor(goals.SecondsLeft % 3600 / 60)))
        .TextXAlignment = CENTER
end

---------------------------------------------------------------- Staff and Hire

-- The picture of somebody who is in the restaurant, or a face if they are not there.
local function addPhoto(parent, key, fallback, size, position)
    local model = getRestaurantModel()
    local npc

    for _, child in ipairs(model and model:GetChildren() or {}) do
        if key and child:GetAttribute("Key") == key then
            npc = child
        end
    end

    local head = npc and npc:FindFirstChild("Head")

    if not head then
        addLabel(parent, fallback, 44, nil, { Size = size, Position = position, TextXAlignment = CENTER })
        return
    end

    local frame = create("ViewportFrame", {
        Size = size, Position = position, BackgroundTransparency = 1, Ambient = Color3.fromRGB(190, 190, 190),
    }, parent)
    local copy = npc:Clone()
    local root = copy:FindFirstChild("HumanoidRootPart")
    local target = head.Position + Vector3.new(0, 0.1, 0)

    copy.Parent = frame
    frame.CurrentCamera = create("Camera", {
        FieldOfView = 40,
        CFrame = CFrame.lookAt(target + root.CFrame.LookVector * 4.2 + Vector3.new(0, 0.3, 0), target),
    }, frame)
end

local function addTrait(parent, trait, properties)
    local label = addLabel(parent, (trait.Good and "👍 " or "👎 ") .. trait.Text, 14, trait.Good and Color3.fromRGB(24, 122, 62) or Color3.fromRGB(180, 46, 46), {
        BackgroundTransparency = 0, BackgroundColor3 = trait.Good and Color3.fromRGB(218, 244, 226) or Color3.fromRGB(253, 224, 220),
        TextXAlignment = CENTER,
    })

    for key, value in pairs(properties) do
        label[key] = value
    end

    Look.Round(label, 8)
end

local function addDetails(person, index)
    local restaurant = selectedRestaurant
    local top = addRow(side, 92)
    local isSad = person.Mood == "Unhappy" or person.Mood == "Angry"

    addPhoto(top, person.Key, "🙂", UDim2.fromOffset(88, 92), UDim2.new())
    addLabel(top, person.Name, 22, nil, { Position = UDim2.fromOffset(94, 4), Size = UDim2.new(1, -94, 0, 26) })
    addLabel(top, person.Face .. " " .. person.Mood, 16, isSad and Look.RED or Look.GREEN, { Position = UDim2.fromOffset(94, 30), Size = UDim2.new(1, -94, 0, 20) })
    addLabel(top, person.Reason, 14, Look.MUTED, { Position = UDim2.fromOffset(94, 50), Size = UDim2.new(1, -94, 0, 36), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })

    local facts = addRow(side, 40)

    for place, fact in ipairs({ { "Skill", person.Skill }, { "Speed", person.Speed } }) do
        local box = create("Frame", { Size = UDim2.new(0.5, -4, 1, 0), Position = UDim2.new((place - 1) / 2, (place - 1) * 4, 0, 0), BackgroundColor3 = Look.CREAM }, facts)
        Look.Round(box, 10)
        addLabel(box, fact[1], 13, Look.MUTED, { Position = UDim2.fromOffset(10, 2), Size = UDim2.new(1, -20, 0, 16) })
        addLabel(box, fact[2], 16, nil, { Position = UDim2.fromOffset(10, 17), Size = UDim2.new(1, -20, 0, 20) })
    end

    for _, trait in ipairs(person.Traits) do
        addTrait(side, trait, { Size = UDim2.new(1, 0, 0, 26) })
    end

    addTitle(side, "JOBS")

    local jobs = addGrid(side, UDim2.new(0.5, -5, 0, 40))

    for _, role in ipairs(restaurant.Roles) do
        local isOn = person.Roles[role.Id]

        Look.Button(jobs, role.Icon .. " " .. role.Id, isOn and Look.GREEN or Look.SAND, { Name = "Job_" .. role.Id }, function()
            act("SetRole", { Index = index, Role = role.Id, IsOn = not isOn })
        end, 40)
    end

    addTitle(side, "PAY")

    local pay = addRow(side, 42)

    for _, change in ipairs({ -restaurant.WageStep, restaurant.WageStep }) do
        Look.Button(pay, change > 0 and "+" or "−", change > 0 and Look.GREEN or Look.RED, {
            Name = change > 0 and "PayMore" or "PayLess", Size = UDim2.fromOffset(52, 42), TextSize = 26,
            Position = change > 0 and UDim2.new(1, -52, 0, 0) or UDim2.new(),
        }, function()
            act("SetWage", { Index = index, Wage = person.Wage + change })
        end)
    end

    addLabel(pay, Money(person.Wage) .. " a minute", 18, nil, { Size = UDim2.new(1, 0, 0, 24), TextXAlignment = CENTER })
    addLabel(pay, "wants " .. Money(person.AskedWage), 14, person.Wage < person.AskedWage and Look.RED or Look.MUTED, {
        Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, 0, 0, 18), TextXAlignment = CENTER,
    })

    addButtons(side, 38, { { Text = "LET GO", IsOff = true, Callback = function()
        act("Fire", { Index = index })
    end } })
end

local function isPlaceOpen(place)
    return selectedRestaurant.Stars >= place.Stars and selectedRestaurant.Building.Storeys >= place.Storey
end

-- Like "⭐ 2 stars" or "Floor 2", only what is still missing. A list of lines.
local function getMissing(place)
    local missing = {}

    if selectedRestaurant.Building.Storeys < place.Storey then
        table.insert(missing, "🏢 Floor " .. place.Storey)
    end

    if selectedRestaurant.Stars < place.Stars then
        table.insert(missing, "⭐ " .. place.Stars .. " stars")
    end

    return missing
end

local function addPerson(grid, person, index, isShown)
    local card = create("TextButton", { Name = "Person_" .. index, BackgroundColor3 = Look.WHITE, Text = "" }, grid)
    local icons = {}

    Look.Round(card, 14)
    Look.Stroke(card, isShown and selectedTab.Color or Look.LINE, isShown and 4 or 2)
    card.Activated:Connect(function()
        shownPerson = person.Key
        render()
    end)

    for _, role in ipairs(selectedRestaurant.Roles) do
        if person.Roles[role.Id] then
            table.insert(icons, role.Icon)
        end
    end

    addPhoto(card, person.Key, "🙂", UDim2.new(1, -12, 0, 84), UDim2.fromOffset(6, 4))
    addLabel(card, person.Face, 22, nil, { Position = UDim2.new(1, -32, 0, 4), Size = UDim2.fromOffset(28, 28), TextXAlignment = CENTER, ZIndex = 2 })
    addLabel(card, person.Name, 17, nil, { Position = UDim2.fromOffset(2, 90), Size = UDim2.new(1, -4, 0, 22), TextXAlignment = CENTER })
    addLabel(card, table.concat(icons, " "), 20, nil, { Position = UDim2.fromOffset(2, 112), Size = UDim2.new(1, -4, 0, 28), TextXAlignment = CENTER })
end

local function renderFriends()
    local model = getRestaurantModel()
    local others = Players:GetPlayers()

    addTitle(body, "FRIENDS WHO HELP")
    addNote(body, "A friend can cook here and gets 30% of what they serve."
        .. (#others == 1 and " Nobody else is on this server." or ""))
    addButtons(body, 42, { { Name = "Invite", Text = "👥 INVITE FRIENDS", Color = Look.BLUE, Callback = function()
        if not InviteFriends() then
            showProblem("Roblox does not let this account invite friends")
        end
    end } })

    for _, other in ipairs(others) do
        if other ~= player and model then
            local isHelper = model:GetAttribute("Helper_" .. other.UserId) == true

            addButtons(body, 42, { {
                Text = (isHelper and "REMOVE " or "ADD ") .. other.DisplayName, Color = isHelper and Look.RED or Look.GREEN,
                Callback = function()
                    act("SetHelper", { UserId = other.UserId, IsHelper = not isHelper })
                end,
            } })
        end
    end
end

local function renderStaff()
    local restaurant = selectedRestaurant
    local employees = restaurant.Employees
    local shown

    for index, person in ipairs(employees) do
        shown = person.Key == shownPerson and index or shown
    end

    shown = shown or 1

    local grid = addGrid(body, UDim2.fromOffset(118, 146))

    for index, person in ipairs(employees) do
        addPerson(grid, person, index, index == shown)
    end

    for _ = 1, restaurant.Hiring.Room do
        local card = Look.Button(grid, "", Look.SAND, { Name = "FreePlace" }, function()
            showTab("Hire")
        end, 146)
        addLabel(card, "+", 60, selectedTab.Color, { Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 60), TextXAlignment = CENTER })
        addLabel(card, "HIRE", 20, nil, { Position = UDim2.fromOffset(0, 92), Size = UDim2.new(1, 0, 0, 24), TextXAlignment = CENTER })
    end

    for _, place in ipairs(HiringRules.PLACES) do
        if not isPlaceOpen(place) then
            local card = create("Frame", { Name = "Locked", BackgroundColor3 = Color3.fromRGB(222, 214, 226) }, grid)
            Look.Round(card, 14)
            addLabel(card, "🔒", 36, nil, { Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 50), TextXAlignment = CENTER })
            addLabel(card, table.concat(getMissing(place), "\n"), 16, nil, {
                Position = UDim2.fromOffset(0, 76), Size = UDim2.new(1, 0, 0, 52), TextXAlignment = CENTER,
            })
        end
    end

    if #employees > 0 then
        local wages = 0

        for _, person in ipairs(employees) do
            wages += person.Wage
        end

        addNote(body, "💰 Wages: " .. Money(wages) .. " a minute while you are open. Your money pays them for "
            .. math.floor((restaurant.PlayerCash + restaurant.Balance) / wages) .. " minutes.")
    end

    renderFriends()

    if employees[shown] then
        addDetails(employees[shown], shown)
    else
        addLabel(side, "👋", 60, nil, { Size = UDim2.new(1, 0, 0, 90), TextXAlignment = CENTER })
        addLabel(side, "You work alone", 22, nil, { Size = UDim2.new(1, 0, 0, 28), TextXAlignment = CENTER })
        addNote(side, "Staff can cook, serve, clean and take orders, also while you do something else.").TextXAlignment = CENTER
        addButtons(side, 48, { { Name = "FindSomebody", Text = "FIND SOMEBODY", Color = Look.GREEN, Callback = function()
            showTab("Hire")
        end } })
    end
end

local SOURCES = { WalkIn = "🚶 Came by", Poster = "📜 Saw your poster", Online = "🌐 Saw your ad", Agency = "🔔 From the agency" }

local function addApplicant(person)
    local card = Look.Card(body, { Size = UDim2.new(1, 0, 0, 126) })

    if person.Id == talkingTo then
        card.UIStroke.Color = selectedTab.Color
        card.UIStroke.Thickness = 4
    end

    addPhoto(card, person.Id, "🔔", UDim2.fromOffset(110, 118), UDim2.fromOffset(6, 4))
    addLabel(card, person.Name, 24, nil, { Position = UDim2.fromOffset(122, 14), Size = UDim2.new(0.5, -130, 0, 28) })
    addLabel(card, SOURCES[person.Source], 14, Look.MUTED, { Position = UDim2.fromOffset(122, 42), Size = UDim2.new(0.5, -130, 0, 20) })
    addLabel(card, "Skill: " .. person.Skill, 17, nil, { Position = UDim2.fromOffset(122, 66), Size = UDim2.new(0.5, -130, 0, 22) })
    addLabel(card, Money(person.AskedWage) .. " a minute", 17, nil, { Position = UDim2.fromOffset(122, 88), Size = UDim2.new(0.5, -130, 0, 22) })

    for place, trait in ipairs(person.Traits) do
        addTrait(card, trait, { Position = UDim2.new(0.4, 0, 0, 14 + (place - 1) * 34), Size = UDim2.new(0.6, -168, 0, 28) })
    end

    local canPay = person.Advance <= selectedRestaurant.PlayerCash

    Look.Button(card, "HIRE  " .. Money(person.Advance), canPay and Look.GREEN or Look.SAND, { Name = "HIRE", Size = UDim2.fromOffset(140, 54), Position = UDim2.new(1, -154, 0, 12), TextSize = 20 }, function()
        act("Hire", { Id = person.Id })
    end)
    Look.Button(card, "NO, THANKS", Look.SAND, { Name = "Decline", Size = UDim2.fromOffset(140, 40), Position = UDim2.new(1, -154, 0, 74), TextSize = 16 }, function()
        act("Decline", { Id = person.Id })
    end)
end

-- Good and Fast are 1 to 3.
local WAYS = {
    { Id = "Poster", Icon = "📜", Name = "Poster", Good = 1, Fast = 1 },
    { Id = "Online", Icon = "🌐", Name = "Online ad", Good = 2, Fast = 3 },
    { Id = "Agency", Icon = "🔎", Name = "Agency", Good = 3, Fast = 1 },
}

local function addWay(row, way, place)
    local card = Look.Card(row, { Name = "Way_" .. way.Id, Size = UDim2.new(1 / #WAYS, -8, 1, -4), Position = UDim2.new((place - 1) / #WAYS, 0, 0, 2) })
    local wanted = way.Id == "Agency" and wish or nil
    local running = selectedRestaurant.Hiring[way.Id] -- seconds left, or nil

    addLabel(card, way.Icon, 40, nil, { Position = UDim2.fromOffset(12, 8), Size = UDim2.fromOffset(52, 50) })
    addLabel(card, way.Name, 21, nil, { Position = UDim2.fromOffset(68, 8), Size = UDim2.new(1, -72, 0, 50) })

    for line, fact in ipairs({ { "Skill", way.Good }, { "How often", way.Fast } }) do
        addLabel(card, fact[1], 15, Look.MUTED, { Position = UDim2.fromOffset(14, 38 + line * 24), Size = UDim2.new(1, -28, 0, 22) })
        addLabel(card, string.rep("★", fact[2]) .. string.rep("☆", 3 - fact[2]), 20, Look.ORANGE, {
            Position = UDim2.fromOffset(14, 38 + line * 24), Size = UDim2.new(1, -28, 0, 22), TextXAlignment = RIGHT,
        })
    end

    if running then
        Look.Round(addLabel(card, "🟢 " .. math.ceil(running / 60) .. " min left", 19, Look.GREEN, {
            Position = UDim2.fromOffset(12, 118), Size = UDim2.new(1, -24, 0, 42), TextXAlignment = CENTER,
            BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(218, 244, 226),
        }), 12)
        return
    end

    for line, plan in ipairs(HiringRules[way.Id].Plans) do
        local price = HiringRules.GetPrice(way.Id, plan.Minutes, wanted)
        local canPay = price <= selectedRestaurant.PlayerCash

        Look.Button(card, plan.Minutes .. " min   " .. Money(price), canPay and Look.GREEN or Look.SAND, {
            Name = way.Id .. "_" .. plan.Minutes, Position = UDim2.fromOffset(12, 76 + line * 42), Size = UDim2.new(1, -24, 0, 37),
        }, function()
            act("StartHiring", { Way = way.Id, Minutes = plan.Minutes, Wish = wanted })
        end)
    end
end

local function addWishes()
    local jobs = { { Text = "Any job", Color = selectedTab.Color, IsOff = wish.Role ~= nil, Callback = function()
        wish.Role = nil
        render()
    end } }
    local skills = {}

    for _, role in ipairs(selectedRestaurant.Roles) do
        table.insert(jobs, { Text = role.Icon .. " " .. role.Id, Color = selectedTab.Color, IsOff = wish.Role ~= role.Id, Callback = function()
            wish.Role = role.Id
            render()
        end })
    end

    for _, skill in ipairs(HiringRules.SKILL_WISHES) do
        table.insert(skills, { Text = skill.Name, Color = selectedTab.Color, IsOff = wish.Skill ~= skill.Least, Callback = function()
            wish.Skill = skill.Least
            render()
        end })
    end

    table.insert(skills, { Text = "No bad traits", Color = selectedTab.Color, IsOff = not wish.OnlyGood, Callback = function()
        wish.OnlyGood = not wish.OnlyGood
        render()
    end })

    addTitle(body, "🔎 WHO SHOULD THE AGENCY FIND?")
    addButtons(body, 40, jobs)
    addButtons(body, 40, skills)
    addNote(body, "More wishes cost more and take longer.")
end

local function renderHire()
    local hiring = selectedRestaurant.Hiring

    addNote(body, "💰 You pay the first 10 minutes when you hire somebody. After that wages come from the till, and without money nobody works.")

    if hiring.Room == 0 then
        for _, place in ipairs(HiringRules.PLACES) do
            if not isPlaceOpen(place) then
                addTitle(body, "Your team is full. Next place:  " .. table.concat(getMissing(place), "  +  "))
                break
            end
        end
    end

    for _, isFirst in ipairs({ true, false }) do
        for _, person in ipairs(hiring.People) do
            if (person.Id == talkingTo) == isFirst then
                addApplicant(person)
            end
        end
    end

    if #hiring.People == 0 then
        addNote(body, "Nobody is asking for a job right now. Wait for somebody to come by, or look for people:")
    else
        addTitle(body, "LOOK FOR MORE PEOPLE")
    end

    local row = addRow(body, 250)

    for place, way in ipairs(WAYS) do
        addWay(row, way, place)
    end

    if not hiring.Agency then
        addWishes()
    end
end

---------------------------------------------------------------- Money

local COSTS = {
    { Id = "Food", Icon = "🥕", Name = "Food" }, { Id = "Delivery", Icon = "🚚", Name = "Delivery" },
    { Id = "Staff", Icon = "👩‍🍳", Name = "Wages" }, { Id = "Ads", Icon = "📣", Name = "Job ads" },
    { Id = "Friends", Icon = "🤝", Name = "Friends" },
}

local function addDishPhoto(parent, name, size, position)
    for _, dish in ipairs(selectedRestaurant.Menu) do
        if dish.Name == name then
            DishPhoto(parent, dish, size, position)
            return
        end
    end

    addLabel(parent, "🍽️", 24, nil, { Size = size, Position = position, TextXAlignment = CENTER }) -- not on the menu any more
end

-- Three big numbers
local function addNumbers(profit)
    local row = addRow(body, 84)
    local numbers = {
        { Icon = profit < 0 and "📉" or "📈", Text = "Profit today", Value = (profit > 0 and "+" or "") .. Money(profit), Color = profit < 0 and Look.RED or Look.GREEN },
        { Icon = "👛", Text = "Your wallet", Value = Money(selectedRestaurant.PlayerCash), Color = Look.INK },
        { Icon = "💰", Text = "In the till", Value = Money(selectedRestaurant.Balance), Color = Look.INK },
    }

    for index, number in ipairs(numbers) do
        local card = Look.Card(row, { Size = UDim2.new(1 / 3, index < 3 and -10 or 0, 1, -4), Position = UDim2.new((index - 1) / 3, 0, 0, 2) })

        addLabel(card, number.Icon, 36, nil, { Position = UDim2.fromOffset(12, 0), Size = UDim2.new(0, 48, 1, 0) })
        addLabel(card, number.Text, 15, Look.MUTED, { Position = UDim2.fromOffset(66, 12), Size = UDim2.new(1, -70, 0, 20) })
        addLabel(card, number.Value, 28, number.Color, { Name = "Value", Position = UDim2.fromOffset(66, 32), Size = UDim2.new(1, -70, 0, 34) })

        if index == 3 then
            Look.Button(card, "TAKE", Look.ORANGE, { Name = "TAKE", Size = UDim2.fromOffset(78, 48), Position = UDim2.new(1, -90, 0, 16), TextSize = 19 }, collectAll)
        end
    end
end

-- What came in and went out today, as bars that can be compared
local function addFlow(panel, today)
    local lines = { { Icon = "🍽️", Name = "Sales", Amount = today.Sales, Color = Look.GREEN, Sign = "+" } }
    local most = math.max(today.Sales, 1)

    for _, cost in ipairs(COSTS) do
        local amount = today.Costs[cost.Id] or 0

        if amount > 0 then
            table.insert(lines, { Icon = cost.Icon, Name = cost.Name, Amount = amount, Color = Look.RED, Sign = "−" })
            most = math.max(most, amount)
        end
    end

    for index, line in ipairs(lines) do
        local y = 8 + index * 34

        addLabel(panel, line.Icon, 20, nil, { Position = UDim2.fromOffset(12, y), Size = UDim2.fromOffset(30, 26) })
        addLabel(panel, line.Name, 16, nil, { Position = UDim2.fromOffset(44, y), Size = UDim2.fromOffset(76, 26) })
        addBar(panel, line.Amount / most, line.Color, { Position = UDim2.fromOffset(122, y + 4), Size = UDim2.new(1, -224, 0, 18) })
        addLabel(panel, line.Sign .. Money(line.Amount), 17, line.Color, { Position = UDim2.new(1, -96, 0, y), Size = UDim2.fromOffset(84, 26), TextXAlignment = RIGHT })
    end
end

local function addBestDishes(panel, today)
    local best = {}

    for name, sold in pairs(today.Dishes) do
        table.insert(best, { Name = name, Count = sold.Count, Amount = sold.Amount })
    end

    table.sort(best, function(a, b)
        if a.Amount ~= b.Amount then
            return a.Amount > b.Amount
        end

        return a.Name < b.Name
    end)

    if #best == 0 then
        addLabel(panel, "Nothing sold yet today", 16, Look.MUTED, { Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 1, -50), TextXAlignment = CENTER })
    end

    for index = 1, math.min(#best, MAX_BEST) do
        local dish = best[index]
        local y = 2 + index * 40

        addDishPhoto(panel, dish.Name, UDim2.fromOffset(38, 38), UDim2.fromOffset(10, y))
        addLabel(panel, dish.Name, 16, nil, { Position = UDim2.fromOffset(54, y), Size = UDim2.new(1, -200, 0, 38), TextTruncate = Enum.TextTruncate.AtEnd })
        addLabel(panel, dish.Count .. "×", 16, Look.MUTED, { Position = UDim2.new(1, -146, 0, y), Size = UDim2.fromOffset(44, 38), TextXAlignment = RIGHT })
        addLabel(panel, "+" .. Money(dish.Amount), 17, Look.GREEN, { Position = UDim2.new(1, -96, 0, y), Size = UDim2.fromOffset(84, 38), TextXAlignment = RIGHT })
    end
end

local function addSale(sale)
    local card = Look.Card(body, { Size = UDim2.new(1, 0, 0, 50) })
    local color = sale.Stars >= 4 and Look.GREEN or sale.Stars >= 2.5 and Look.ORANGE or Look.RED

    addDishPhoto(card, sale.Dish, UDim2.fromOffset(46, 46), UDim2.fromOffset(10, 2))
    addLabel(card, sale.Dish, 17, nil, { Position = UDim2.fromOffset(66, 5), Size = UDim2.new(1, -260, 0, 22) })
    addLabel(card, sale.Comment, 14, Look.MUTED, { Position = UDim2.fromOffset(66, 26), Size = UDim2.new(1, -260, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd })
    Look.Round(addLabel(card, string.format("★ %.1f", sale.Stars), 16, Look.WHITE, {
        Position = UDim2.new(1, -184, 0, 11), Size = UDim2.fromOffset(66, 28), TextXAlignment = CENTER,
        BackgroundTransparency = 0, BackgroundColor3 = color,
    }), 14)
    addLabel(card, "+" .. Money(sale.Amount), 19, Look.GREEN, { Position = UDim2.new(1, -112, 0, 0), Size = UDim2.new(0, 98, 1, 0), TextXAlignment = RIGHT })
end

local function renderMoney()
    local restaurant = selectedRestaurant
    local today = restaurant.Today
    local profit = today.Sales

    for _, amount in pairs(today.Costs) do
        profit -= amount
    end

    addNumbers(profit)

    local row = addRow(body, 254)

    for index, title in ipairs({ "In and out today", "Best dishes today" }) do
        local panel = Look.Card(row, { Size = UDim2.new(0.5, index == 1 and -10 or 0, 1, -4), Position = UDim2.new((index - 1) / 2, 0, 0, 2) })

        addLabel(panel, title, 19, selectedTab.Color, { Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -20, 0, 28) })

        if index == 1 then
            addFlow(panel, today)
        else
            addBestDishes(panel, today)
        end
    end

    addTitle(body, "LAST SALES")

    for index = #restaurant.SalesHistory, math.max(1, #restaurant.SalesHistory - MAX_SALES + 1), -1 do
        addSale(restaurant.SalesHistory[index])
    end

    addNote(body, string.format("Since you opened: %d dishes, %s earned, %s paid.",
        restaurant.TotalOrders, Money(restaurant.TotalRevenue), Money(restaurant.TotalExpenses)))
end

---------------------------------------------------------------- Settings

local function renderSettings()
    local restaurant = selectedRestaurant

    addTitle(body, "NAME OF YOUR RESTAURANT")

    local row = addRow(body, 46)
    local nameInput = create("TextBox", {
        Size = UDim2.new(1, -170, 1, 0),
        BackgroundColor3 = Look.WHITE,
        Text = restaurant.Name,
        PlaceholderText = "Restaurant name",
        TextColor3 = Look.INK,
        PlaceholderColor3 = Look.MUTED,
        TextSize = 18,
        Font = Look.FONT,
        ClearTextOnFocus = false,
    }, row)
    Look.Round(nameInput, 12)
    Look.Button(row, "SAVE", Look.GREEN, { Name = "SaveName", Size = UDim2.new(0, 160, 0, 46), Position = UDim2.new(1, -160, 0, 0) }, function()
        act("Rename", { Name = nameInput.Text })
    end)

    addTitle(body, "START AGAIN")
    addNote(body, "You have: " .. RestaurantKinds.Get(restaurant.Kind).Name
        .. ". Starting again empties this profile, and then you choose what to open. Your other profile does not change.")

    local isSure = false

    addButtons(body, 48, { { Name = "StartOver", Text = "START THIS ONE OVER", Color = Look.RED, Callback = function()
        if not isSure then
            isSure = true
            body:FindFirstChild("StartOver", true).Text = "SURE? The building, money, menu, staff and stars will be gone. Click again."
        elseif restaurant.IsOpen then
            showProblem("Close the restaurant and let the customers leave first")
        else
            window.Frame.Visible = false
            player:SetAttribute("StartingOver", restaurant.Slot)
            player:SetAttribute("Switching", restaurant.RestaurantId) -- last: this one opens the choice
        end
    end } })

    if RunService:IsStudio() then
        addTitle(body, "ONLY IN STUDIO")
        addButtons(body, 48, { { Text = "+ 100,000G TO TEST WITH", Color = Look.ORANGE, Callback = function()
            act("TestMoney", {})
        end } })
    end
end

---------------------------------------------------------------- showing it

local RENDER = {
    Home = renderHome, Order = renderOrder, Goals = renderGoals, Staff = renderStaff, Hire = renderHire, Money = renderMoney, Settings = renderSettings,
}

render = function()
    local page = selectedTab.Page
    local hasSide = selectedRestaurant ~= nil and (page == "Order" or page == "Staff")

    clear(body)
    clear(side)
    sidePanel.Visible = hasSide
    body.Size = UDim2.new(1, hasSide and -SIDE - 26 or -16, 1, -16)
    body.Position = UDim2.fromOffset(12, 8)
    body.ScrollBarImageColor3 = selectedTab.Color
    side.ScrollBarImageColor3 = selectedTab.Color
    window.Title.Text = selectedTab.Icon .. "  " .. (page == "Home" and selectedRestaurant and selectedRestaurant.Name or selectedTab.Label)
    window.Wallet.Text = "👛 " .. Money(selectedRestaurant and selectedRestaurant.PlayerCash or 0)
    window.Show(selectedTab.Name, selectedTab.Color)

    if not selectedRestaurant then
        addNote(body, "You don't own a restaurant yet. Claim a plot to get started.")
        return
    end

    RENDER[page]()
end

showTab = function(page)
    for _, tab in ipairs(TABS) do
        if tab.Page == page then
            selectedTab = tab
        end
    end

    body.CanvasPosition = Vector2.new(0, 0)
    side.CanvasPosition = Vector2.new(0, 0)
    render()
end

local function openWindow(page)
    refreshData()

    window.Frame.Visible = true
    showTab(page)

    local problem = player:GetAttribute("ManageProblem")

    if problem then
        player:SetAttribute("ManageProblem", nil)
        showProblem(problem)
    end
end

player:GetAttributeChangedSignal("ManageTab"):Connect(function()
    local page = player:GetAttribute("ManageTab")

    if page then
        player:SetAttribute("ManageTab", nil)
        openWindow(page)
    end
end)

-- Talking to somebody who wants a job
ReplicatedStorage:WaitForChild("KitchenEvent").OnClientEvent:Connect(function(kind, id)
    if kind == "Applicant" then
        talkingTo = id
        openWindow("Hire")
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

UserInputService.InputBegan:Connect(function(input, handled)
    if input.KeyCode == Enum.KeyCode.LeftAlt then
        freeMouse.Visible = not freeMouse.Visible
    elseif input.KeyCode == Enum.KeyCode.M and not handled and not player:GetAttribute("Editing") then
        if window.Frame.Visible then
            window.Frame.Visible = false
        else
            openWindow("Home")
        end
    end
end)

window.Close.Activated:Connect(function()
    window.Frame.Visible = false
end)

-- While it is open: somebody may come for a job, and the truck may arrive.
task.spawn(function()
    local applicants, delivery

    while true do
        local model = getRestaurantModel()

        if model then
            local count = model:GetAttribute("Applicants") or 0
            local isNews = selectedTab.Page == "Hire" and count ~= applicants
                or selectedTab.Page == "Order" and model:GetAttribute("Delivery") ~= delivery
            local badge = window.Tabs.Tab_Hire.Badge

            badge.Text = tostring(count)
            badge.Visible = count > 0

            if isNews and window.Frame.Visible and not busy then
                refreshAndRender()
            end

            applicants, delivery = count, model:GetAttribute("Delivery")
        end

        task.wait(0.25)
    end
end)

print("[ManagementUI] Restaurant management interface loaded")
