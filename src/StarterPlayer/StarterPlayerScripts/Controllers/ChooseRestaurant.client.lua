
-- Choosing which restaurant to open: when a plot is claimed (ClaimingPlot, set by the
-- server), and to switch later (Switching is the open restaurant, set by the management
-- window). There is one save for every kind.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FoodPicture = require(Shared:WaitForChild("FoodPicture"))
local RestaurantKinds = require(Shared:WaitForChild("RestaurantKinds"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("RestaurantManagementFunction")

local CREAM = Color3.fromRGB(255, 250, 240)
local INK = Color3.fromRGB(45, 35, 75)
local WHITE = Color3.fromRGB(255, 255, 255)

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

local function addText(parent, text, size, height, color)
    return create("TextLabel", {
        Size = UDim2.new(1, 0, 0, height),
        BackgroundTransparency = 1,
        Text = text,
        TextSize = size,
        TextColor3 = color or INK,
        TextWrapped = true,
        Font = Enum.Font.GothamBold,
    }, parent)
end

local gui = create("ScreenGui", {
    Name = "ChooseRestaurantUI",
    ResetOnSpawn = false,
    DisplayOrder = 5,
    Enabled = false,
}, player:WaitForChild("PlayerGui"))

local window = create("Frame", {
    Size = UDim2.new(0.94, 0, 0.94, 0),
    Position = UDim2.fromScale(0.5, 0.5),
    AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = CREAM,
}, gui)
create("UISizeConstraint", { MaxSize = Vector2.new(1080, 660) }, window)
round(window, 18)

local title = addText(window, "", 26, 40)
title.Position = UDim2.fromOffset(0, 14)
local subtitle = addText(window, "", 15, 40, Color3.fromRGB(122, 108, 145))
subtitle.Position = UDim2.fromOffset(0, 52)

local cancel = create("TextButton", {
    Size = UDim2.fromOffset(40, 40),
    Position = UDim2.new(1, -52, 0, 12),
    BackgroundColor3 = Color3.fromRGB(214, 57, 57),
    Text = "X",
    TextColor3 = WHITE,
    TextSize = 18,
    Font = Enum.Font.GothamBold,
}, window)
round(cancel, 10)

local busy = false
local cards = {} -- [kind] = { Progress, Button }

-- Returns success and the answer.
local function request(action, data)
    local called, success, result = pcall(function()
        return remote:InvokeServer(action, data)
    end)

    if not called then
        return false, "Connection error. Try again"
    end

    return success, result
end

cancel.Activated:Connect(function()
    player:SetAttribute("Switching", nil)

    if player:GetAttribute("ClaimingPlot") then
        request("CancelClaim", {})
    end
end)

local function choose(kind)
    if busy then
        return
    end

    busy = true

    local restaurantId = player:GetAttribute("Switching")
    local success, problem = request(
        restaurantId and "SwitchRestaurant" or "ClaimPlot", { RestaurantId = restaurantId, Kind = kind.Id }
    )

    busy = false

    if success then
        player:SetAttribute("Switching", nil)
    else
        subtitle.Text = tostring(problem)
        subtitle.TextColor3 = Color3.fromRGB(214, 57, 57)
    end
end

local list = create("ScrollingFrame", {
    Size = UDim2.new(1, -24, 1, -106),
    Position = UDim2.fromOffset(12, 96),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 6,
    CanvasSize = UDim2.new(),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, window)
create("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4) }, list)
create("UIGridLayout", {
    CellSize = UDim2.new(0.25, -14, 0, 236),
    CellPadding = UDim2.fromOffset(12, 14),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, list)

for _, kind in ipairs(RestaurantKinds.All) do
    local card = create("Frame", { BackgroundColor3 = WHITE }, list)
    round(card, 14)
    create("UIStroke", { Color = kind.Color, Thickness = 3 }, card)

    local shelf = create("Frame", {
        Size = UDim2.new(1, -16, 0, 70),
        Position = UDim2.fromOffset(8, 8),
        BackgroundColor3 = kind.Color:Lerp(WHITE, 0.6),
    }, card)
    round(shelf, 10)

    for place, id in ipairs(kind.Pictures) do
        FoodPicture(shelf, id, UDim2.new(1 / 3, 0, 1, 0), UDim2.fromScale((place - 1) / 3, 0))
    end

    addText(card, kind.Name, 18, 26).Position = UDim2.fromOffset(0, 82)

    local description = addText(card, kind.Description, 13, 0, Color3.fromRGB(92, 80, 118))
    description.Position = UDim2.fromOffset(10, 108)
    description.Size = UDim2.new(1, -20, 0, 40)
    description.TextYAlignment = Enum.TextYAlignment.Top
    description.Font = Enum.Font.GothamMedium

    local button = create("TextButton", {
        Name = "Choose_" .. kind.Id,
        Size = UDim2.new(1, -20, 0, 42),
        Position = UDim2.new(0, 10, 1, -50),
        BackgroundColor3 = kind.Color,
        Text = "",
        TextColor3 = INK,
        TextSize = 17,
        Font = Enum.Font.GothamBold,
    }, card)
    round(button, 10)
    button.Modal = true -- frees the mouse in first person
    button.Activated:Connect(function()
        choose(kind)
    end)

    local progress = addText(card, "", 13, 38, Color3.fromRGB(122, 108, 145))
    progress.Position = UDim2.new(0, 0, 1, -88)
    cards[kind.Id] = { Progress = progress, Button = button }
end

local function getOpenKind()
    local restaurants = workspace:FindFirstChild("Restaurants")
    local model = restaurants and restaurants:FindFirstChild("Restaurant_" .. player.UserId)

    return model and model:GetAttribute("Kind")
end

local function isChoosing()
    return player:GetAttribute("Switching") ~= nil or player:GetAttribute("ClaimingPlot") ~= nil
end

local function update()
    gui.Enabled = false

    if not isChoosing() then
        return
    end

    -- [kind] = { Name, Stars, Served }
    local success, saves = request("GetSaves", {})

    if not success then
        warn("[ChooseRestaurant]", saves)
        saves = {}
    end

    if not isChoosing() then
        return -- cancelled in the meantime
    end

    local isSwitching = player:GetAttribute("Switching") ~= nil
    local openKind = isSwitching and getOpenKind()

    for _, kind in ipairs(RestaurantKinds.All) do
        local save, card = saves[kind.Id], cards[kind.Id]

        card.Progress.Text = save and string.format("%s\n⭐ %.1f   🍽️ %d served", save.Name, save.Stars, save.Served) or "✨ New"
        card.Button.Text = kind.Id == openKind and "OPEN NOW" or save and "CONTINUE" or "START"
        card.Button.Active = kind.Id ~= openKind
        card.Button.BackgroundTransparency = kind.Id == openKind and 0.6 or 0
    end

    title.Text = isSwitching and "Which restaurant do you want to open?" or "What do you want to open here?"
    subtitle.Text = "Each one keeps its own progress. Only one is open at a time, and your wallet is shared."
    subtitle.TextColor3 = Color3.fromRGB(122, 108, 145)
    gui.Enabled = true
end

player:GetAttributeChangedSignal("ClaimingPlot"):Connect(update)
player:GetAttributeChangedSignal("Switching"):Connect(update)
update()
