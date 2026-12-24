
-- Choosing a profile, and what to open in a new one: when a plot is claimed (ClaimingPlot,
-- set by the server), and later (set by the management window: Switching is the open
-- restaurant, and StartingOver is its slot if it starts again).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FitScreen = require(Shared:WaitForChild("FitScreen"))
local FoodPicture = require(Shared:WaitForChild("FoodPicture"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Money = require(Shared:WaitForChild("Money"))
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
FitScreen(window)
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

local back = create("TextButton", {
    Size = UDim2.fromOffset(92, 40),
    Position = UDim2.fromOffset(12, 12),
    BackgroundColor3 = WHITE,
    Text = "← BACK",
    TextColor3 = INK,
    TextSize = 15,
    Font = Enum.Font.GothamBold,
    Visible = false,
}, window)
round(back, 10)

local busy = false
local slot -- the profile that was chosen, while the player chooses what to open in it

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

local function stop()
    player:SetAttribute("StartingOver", nil)
    player:SetAttribute("Switching", nil)
end

cancel.Activated:Connect(function()
    stop()

    if player:GetAttribute("ClaimingPlot") then
        request("CancelClaim", {})
    end
end)

-- kind: nil for a profile that has a restaurant already
local function choose(chosenSlot, kind)
    if busy then
        return
    end

    busy = true

    local restaurantId = player:GetAttribute("Switching")
    local success, problem = request(
        player:GetAttribute("StartingOver") and "StartOver" or restaurantId and "SwitchRestaurant" or "ClaimPlot",
        { RestaurantId = restaurantId, Slot = chosenSlot, Kind = kind and kind.Id }
    )

    busy = false

    if success then
        stop()
    else
        subtitle.Text = tostring(problem)
        subtitle.TextColor3 = Color3.fromRGB(214, 57, 57)
    end
end

local function makeList(cellWidth, cellHeight)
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
        CellSize = UDim2.new(cellWidth, -14, 0, cellHeight),
        CellPadding = UDim2.fromOffset(12, 14),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, list)

    return list
end

-- A card with food on a shelf, a title, a text and a button
local function addCard(list, id, kind, name, text, note, buttonText, callback)
    local card = create("Frame", { Name = "Card", BackgroundColor3 = WHITE }, list)
    round(card, 14)
    create("UIStroke", { Color = kind.Color, Thickness = 3 }, card)

    local shelf = create("Frame", {
        Size = UDim2.new(1, -16, 0, 70),
        Position = UDim2.fromOffset(8, 8),
        BackgroundColor3 = kind.Color:Lerp(WHITE, 0.6),
    }, card)
    round(shelf, 10)

    for place, picture in ipairs(kind.Pictures) do
        FoodPicture(shelf, picture, UDim2.new(1 / 3, 0, 1, 0), UDim2.fromScale((place - 1) / 3, 0))
    end

    addText(card, name, 18, 26).Position = UDim2.fromOffset(0, 82)

    local description = addText(card, text, 13, 0, Color3.fromRGB(92, 80, 118))
    description.Position = UDim2.fromOffset(10, 108)
    description.Size = UDim2.new(1, -20, 1, -188)
    description.TextYAlignment = Enum.TextYAlignment.Top
    description.Font = Enum.Font.GothamMedium

    addText(card, note, 13, 20, Color3.fromRGB(122, 108, 145)).Position = UDim2.new(0, 0, 1, -76)

    local button = create("TextButton", {
        Name = "Choose_" .. id,
        Size = UDim2.new(1, -20, 0, 42),
        Position = UDim2.new(0, 10, 1, -50),
        BackgroundColor3 = kind.Color,
        Text = buttonText,
        TextColor3 = INK,
        TextSize = 17,
        Font = Enum.Font.GothamBold,
        BackgroundTransparency = callback and 0 or 0.6,
        Active = callback ~= nil,
    }, card)
    round(button, 10)
    button.Modal = true -- frees the mouse in first person

    if callback then
        button.Activated:Connect(callback)
    end
end

local profiles = makeList(0.5, 268)
local kinds = makeList(0.2, 256)

for _, kind in ipairs({ RestaurantKinds.Custom, table.unpack(RestaurantKinds.All) }) do
    local isCustom = kind == RestaurantKinds.Custom

    addCard(kinds, kind.Id, kind, isCustom and "✏️ Build your own" or kind.Name, kind.Description,
        "👛 " .. Money(isCustom and GameConfig.CUSTOM_CASH or GameConfig.TEMPLATE_CASH)
            .. (isCustom and ", empty land" or ", ready to open"), "START", function()
        choose(slot, kind)
    end)
end

local function show(newTitle, text)
    title.Text = newTitle
    subtitle.Text = text
    subtitle.TextColor3 = Color3.fromRGB(122, 108, 145)
    profiles.Visible = slot == nil
    kinds.Visible = slot ~= nil
    back.Visible = slot ~= nil and not player:GetAttribute("StartingOver")
end

local function showKinds(chosenSlot)
    slot = chosenSlot
    show("What do you want to open?", player:GetAttribute("StartingOver")
        and "Your old restaurant is gone as soon as you press START. Until then you can still close this."
        or "Take a finished restaurant, or build your own from nothing. It opens when you say so.")
end

local function isChoosing()
    return player:GetAttribute("Switching") ~= nil or player:GetAttribute("ClaimingPlot") ~= nil
end

local NEW = { Color = Color3.fromRGB(150, 200, 240), Pictures = {} }

local function showProfiles()
    -- For every slot { Kind, Name, Stars, Served, Staff, Cash }, or false
    local success, saves = request("GetSaves", {})

    if not success then
        warn("[ChooseRestaurant]", saves)
        saves = {}
    end

    if not isChoosing() then
        return -- cancelled in the meantime
    end

    slot = nil

    for _, card in ipairs(profiles:GetChildren()) do
        if card.Name == "Card" then
            card:Destroy()
        end
    end

    local restaurants = workspace:FindFirstChild("Restaurants")
    local model = restaurants and restaurants:FindFirstChild("Restaurant_" .. player.UserId)
    local openSlot = player:GetAttribute("Switching") and model and model:GetAttribute("Slot")

    for number, save in ipairs(saves) do
        if save then
            local isOpen = number == openSlot

            addCard(profiles, number, RestaurantKinds.Get(save.Kind), save.Name, string.format(
                "%s\n⭐ %.1f   🍽️ %d served   👩‍🍳 %d staff", RestaurantKinds.Get(save.Kind).Name, save.Stars, save.Served, save.Staff
            ), "👛 " .. Money(save.Cash), isOpen and "YOU ARE HERE" or "PLAY", not isOpen and function()
                choose(number)
            end or nil)
        else
            addCard(profiles, number, NEW, "Profile " .. number, "Nothing here yet.\nStart a new restaurant with its own money.",
                "✨ New", "NEW RESTAURANT", function()
                showKinds(number)
            end)
        end
    end

    show("Choose a profile", "Each profile is a restaurant with its own money, staff and stars. One is open at a time.")
end

back.Activated:Connect(showProfiles)

local function update()
    gui.Enabled = false

    if not isChoosing() then
        return
    end

    if player:GetAttribute("StartingOver") then
        showKinds(player:GetAttribute("StartingOver"))
    else
        showProfiles()
    end

    gui.Enabled = isChoosing()
end

player:GetAttributeChangedSignal("ClaimingPlot"):Connect(update)
player:GetAttributeChangedSignal("Switching"):Connect(update)
update()
