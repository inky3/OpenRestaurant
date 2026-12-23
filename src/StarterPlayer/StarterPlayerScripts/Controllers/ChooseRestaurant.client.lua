
-- Choosing what to open: once for new players (NeedsKind, set by the server), and again
-- from the settings (ChoosingKind is the restaurant and ChoosingAction is "ChangeKind" or
-- "StartOver", both set by the management window).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FoodPicture = require(Shared:WaitForChild("FoodPicture"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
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
    Size = UDim2.new(0.94, 0, 0.86, 0),
    Position = UDim2.fromScale(0.5, 0.5),
    AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = CREAM,
}, gui)
create("UISizeConstraint", { MaxSize = Vector2.new(860, 480) }, window)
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
cancel.Activated:Connect(function()
    player:SetAttribute("ChoosingKind", nil)
end)

local busy = false

local function choose(kind)
    if busy then
        return
    end

    busy = true

    local restaurantId = player:GetAttribute("ChoosingKind")
    local called, success, problem = pcall(function()
        return remote:InvokeServer(
            restaurantId and player:GetAttribute("ChoosingAction") or "ChooseKind", { RestaurantId = restaurantId, Kind = kind.Id }
        )
    end)

    busy = false

    if called and success then
        player:SetAttribute("ChoosingKind", nil)
    else
        subtitle.Text = called and tostring(problem) or "Connection error. Try again"
        subtitle.TextColor3 = Color3.fromRGB(214, 57, 57)
    end
end

for index, kind in ipairs(RestaurantKinds.All) do
    local card = create("Frame", {
        Size = UDim2.new(1 / 3, -20, 1, -118),
        Position = UDim2.new((index - 1) / 3, 10, 0, 100),
        BackgroundColor3 = WHITE,
    }, window)
    round(card, 14)
    create("UIStroke", { Color = kind.Color, Thickness = 3 }, card)

    local shelf = create("Frame", {
        Size = UDim2.new(1, -16, 0, 100),
        Position = UDim2.fromOffset(8, 8),
        BackgroundColor3 = kind.Color:Lerp(WHITE, 0.6),
    }, card)
    round(shelf, 10)

    for place, id in ipairs(kind.Pictures) do
        FoodPicture(shelf, id, UDim2.new(1 / 3, 0, 1, 0), UDim2.fromScale((place - 1) / 3, 0))
    end

    addText(card, kind.Name, 20, 34).Position = UDim2.fromOffset(0, 114)

    local description = addText(card, kind.Description, 14, 0, Color3.fromRGB(92, 80, 118))
    description.Position = UDim2.fromOffset(12, 150)
    description.Size = UDim2.new(1, -24, 1, -212)
    description.TextYAlignment = Enum.TextYAlignment.Top
    description.Font = Enum.Font.GothamMedium

    local button = create("TextButton", {
        Name = "Choose_" .. kind.Id,
        Size = UDim2.new(1, -24, 0, 46),
        Position = UDim2.new(0, 12, 1, -56),
        BackgroundColor3 = kind.Color,
        Text = "OPEN THIS",
        TextColor3 = INK,
        TextSize = 17,
        Font = Enum.Font.GothamBold,
    }, card)
    round(button, 10)
    button.Modal = true -- frees the mouse in first person
    button.Activated:Connect(function()
        choose(kind)
    end)
end

local function update()
    local isOpen = player:GetAttribute("ChoosingKind") ~= nil
    local isRestart = isOpen and player:GetAttribute("ChoosingAction") == "StartOver"

    gui.Enabled = isOpen or player:GetAttribute("NeedsKind") == true
    cancel.Visible = isOpen
    title.Text = isRestart and "Start over with..." or isOpen and "What do you want to be known for?"
        or "What do you want to open?"
    subtitle.Text = isRestart and "Your layout, menu, chefs and stars will be gone. Your money and name stay."
        or isOpen and "฿" .. GameConfig.CHANGE_KIND_PRICE .. ". You keep everything, and get new dishes and machines."
        or "You can sell something else later."
    subtitle.TextColor3 = isRestart and Color3.fromRGB(214, 57, 57) or Color3.fromRGB(122, 108, 145)
end

player:GetAttributeChangedSignal("NeedsKind"):Connect(update)
player:GetAttributeChangedSignal("ChoosingKind"):Connect(update)
update()
