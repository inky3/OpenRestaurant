
-- What is always on the screen: the buttons at the bottom, and money, stars and the delivery
-- at the top right. The buttons only tell the other windows to open, with attributes of the
-- player: WantsToBuild, BookOpen and ManageTab.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FitScreen = require(Shared:WaitForChild("FitScreen"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Look = require(Shared:WaitForChild("Look"))
local Money = require(Shared:WaitForChild("Money"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remote = ReplicatedStorage:WaitForChild("RestaurantManagementFunction")

local INK = Color3.fromRGB(45, 35, 75)
local WHITE = Color3.fromRGB(255, 255, 255)
local YELLOW = Color3.fromRGB(255, 206, 74)
local GREEN = Color3.fromRGB(64, 196, 116)
local RED = Color3.fromRGB(240, 92, 88)

local FONT = Enum.Font.FredokaOne

-- Key is what does the same on a keyboard.
local BUTTONS = {
    { Id = "Build", Icon = "🔨", Key = "B", Color = Color3.fromRGB(255, 158, 74) },
    { Id = "Recipes", Icon = "📖", Key = "R", Color = Color3.fromRGB(80, 160, 246) },
    { Id = "Order", Icon = "🚚", Color = Color3.fromRGB(46, 184, 184) },
    { Id = "Staff", Icon = "👩‍🍳", Color = Color3.fromRGB(162, 112, 236) },
    { Id = "Goals", Icon = "🎯", Color = Color3.fromRGB(242, 104, 150) },
    { Id = "Manage", Icon = "📋", Key = "M", Color = Color3.fromRGB(94, 104, 190) },
}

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

local gui = create("ScreenGui", { Name = "HudUI", ResetOnSpawn = false, DisplayOrder = 1 }, playerGui)

---------------------------------------------------------------- the buttons

local bar = create("Frame", {
    Name = "Bar",
    Size = UDim2.fromOffset(604, 80),
    Position = UDim2.new(0.5, 0, 1, -12),
    AnchorPoint = Vector2.new(0.5, 1),
    BackgroundTransparency = 1,
    Visible = false,
}, gui)
create("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    HorizontalAlignment = Enum.HorizontalAlignment.Center,
    Padding = UDim.new(0, 8),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, bar)
FitScreen(bar)

local function addButton(name, icon, text, color, callback)
    local button = create("TextButton", {
        Name = name,
        Size = UDim2.new(0, 78, 1, 0),
        BackgroundColor3 = color,
        Text = "",
    }, bar)
    round(button, 16)
    Look.Stroke(button, WHITE, 3)
    Look.Edge(button, 80)

    create("TextLabel", {
        Name = "Icon",
        Size = UDim2.new(1, 0, 0, 46),
        Position = UDim2.fromOffset(0, 4),
        BackgroundTransparency = 1,
        Text = icon,
        TextSize = 34,
        Font = FONT,
    }, button)
    local label = create("TextLabel", {
        Name = "Label",
        Size = UDim2.new(1, 0, 0, 22),
        Position = UDim2.new(0, 0, 1, -28),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = WHITE,
        TextStrokeColor3 = INK,
        TextStrokeTransparency = 0.4,
        TextSize = 16,
        Font = FONT,
    }, button)
    local badge = create("TextLabel", {
        Name = "Badge",
        Size = UDim2.fromOffset(34, 24),
        Position = UDim2.new(1, -22, 0, -8),
        BackgroundColor3 = RED,
        Text = "",
        TextColor3 = WHITE,
        TextSize = 15,
        Font = FONT,
        Visible = false,
    }, button)
    round(badge, 12)

    button.Activated:Connect(callback)

    return button, label
end

local function getModel()
    local restaurants = workspace:FindFirstChild("Restaurants")

    return restaurants and restaurants:FindFirstChild("Restaurant_" .. player.UserId)
end

local busy = false

local openButton, openLabel = addButton("ToggleButton", "🟢", "Open", GREEN, function()
    local model = getModel()

    if busy or not model then
        return
    end

    busy = true

    local called, success, problem = pcall(function()
        return remote:InvokeServer("ToggleOpen", {
            RestaurantId = model:GetAttribute("RestaurantId"), IsOpen = not model:GetAttribute("IsOpen"),
        })
    end)

    busy = false

    if not called or not success then
        player:SetAttribute("ManageProblem", called and tostring(problem) or "Connection error. Try again")
        player:SetAttribute("ManageTab", "Home")
    end
end)

for _, data in ipairs(BUTTONS) do
    local hasKeyboard = UserInputService.KeyboardEnabled and data.Key

    addButton(data.Id, data.Icon, data.Id .. (hasKeyboard and " [" .. data.Key .. "]" or ""), data.Color, function()
        if data.Id == "Build" then
            player:SetAttribute("WantsToBuild", true)
        elseif data.Id == "Recipes" then
            player:SetAttribute("BookOpen", true)
        else
            player:SetAttribute("ManageTab", data.Id == "Manage" and "Home" or data.Id)
        end
    end)
end

---------------------------------------------------------------- money, stars and the delivery

local money = create("Frame", {
    Name = "Money",
    Size = UDim2.fromOffset(268, 128),
    Position = UDim2.new(1, -12, 0, 8),
    AnchorPoint = Vector2.new(1, 0),
    BackgroundTransparency = 1,
    Visible = false,
}, gui)
FitScreen(money)

local function addPill(name, color, x, y, width)
    local pill = create("TextLabel", {
        Name = name,
        Size = UDim2.fromOffset(width, 36),
        Position = UDim2.fromOffset(x, y),
        BackgroundColor3 = color,
        Text = "",
        TextColor3 = INK,
        TextSize = 18,
        Font = FONT,
    }, money)
    round(pill, 18)
    Look.Stroke(pill, WHITE, 3)

    return pill
end

local walletPill = addPill("Wallet", YELLOW, 0, 0, 168)
local starPill = addPill("Stars", WHITE, 178, 0, 90)
local tillPill = addPill("Till", WHITE, 0, 44, 268)
local deliveryPill = addPill("Delivery", Color3.fromRGB(150, 226, 226), 0, 88, 268)

-- In first person the mouse only turns the camera.
local mouseHint = create("TextLabel", {
    Name = "MouseHint",
    Size = UDim2.fromOffset(300, 24),
    Position = UDim2.new(0, 16, 1, -34),
    BackgroundTransparency = 1,
    Text = "ALT / OPTION: use the mouse",
    TextColor3 = WHITE,
    TextStrokeTransparency = 0.3,
    TextSize = 15,
    TextXAlignment = Enum.TextXAlignment.Left,
    Font = Enum.Font.GothamBold,
    Visible = false,
}, gui)

create("TextLabel", {
    Name = "Version",
    Size = UDim2.fromOffset(200, 16),
    Position = UDim2.new(1, -8, 1, -4),
    AnchorPoint = Vector2.new(1, 1),
    BackgroundTransparency = 1,
    Text = "Version " .. GameConfig.VERSION,
    TextXAlignment = Enum.TextXAlignment.Right,
    TextColor3 = WHITE,
    TextStrokeTransparency = 0.5,
    TextSize = 13,
    Font = Enum.Font.GothamBold,
}, gui)

---------------------------------------------------------------- keeping it up to date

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

local function isManaging()
    local management = playerGui:FindFirstChild("RestaurantManagementUI")

    return management ~= nil and management.ManagementWindow.Visible
end

local function getDeliveryText(model)
    if model:GetAttribute("Delivery") == "Box" then
        return "📦 At the cashier"
    end

    local seconds, stops = model:GetAttribute("DeliverySeconds"), model:GetAttribute("DeliveryStops") or 0

    if model:GetAttribute("Delivery") ~= "Truck" or not seconds then
        return nil
    end

    return string.format("🚚 about %d:%02d", math.floor(seconds / 60), seconds % 60)
        .. (stops > 0 and "   " .. stops .. (stops == 1 and " stop" or " stops") .. " first" or "")
end

local function setBadge(name, text)
    local badge = bar[name].Badge

    badge.Text = text or ""
    badge.Visible = text ~= nil
end

local function update()
    local model = getModel()
    -- They would lie over the other windows.
    local isBusy = player:GetAttribute("Editing") or player:GetAttribute("CloseUp")
        or player:GetAttribute("BookOpen") or isManaging()
    local isShown = model ~= nil and not isBusy

    bar.Visible = isShown
    money.Visible = isShown
    mouseHint.Visible = UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter

    if not model then
        return
    end

    local isOpen = model:GetAttribute("IsOpen")
    local balance = model:GetAttribute("Balance") or 0
    local applicants = model:GetAttribute("Applicants") or 0
    local soldOut = model:GetAttribute("SoldOut") or 0
    local deliveryText = getDeliveryText(model)

    openButton.BackgroundColor3 = isOpen and RED or GREEN
    openButton.Icon.Text = isOpen and "🔴" or "🟢"
    openLabel.Text = isOpen and "Close" or "Open"
    walletPill.Text = "👛 " .. Money(player:GetAttribute("Cash") or 0)
    tillPill.Text = "💰 Till: " .. Money(balance)
    tillPill.BackgroundColor3 = balance > 0 and Color3.fromRGB(150, 236, 176) or WHITE
    starPill.Text = string.format("⭐ %.1f", model:GetAttribute("Stars") or 0)
    deliveryPill.Text = deliveryText or ""
    deliveryPill.Visible = deliveryText ~= nil
    setBadge("Staff", applicants > 0 and "🔔" .. applicants or nil)
    setBadge("Order", soldOut > 0 and not deliveryText and "!" or nil)
    setBadge("Goals", player:GetAttribute("GoalsDone"))
    hideFreePlots()
end

task.spawn(function()
    while true do
        update()
        task.wait(0.25)
    end
end)
