
-- Choosing a profile, and what to open in a new one: when a plot is claimed (ClaimingPlot,
-- set by the server), and later (set by the management window: Switching is the open
-- restaurant, and StartingOver is its slot if it starts again).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FoodPicture = require(Shared:WaitForChild("FoodPicture"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Look = require(Shared:WaitForChild("Look"))
local Money = require(Shared:WaitForChild("Money"))
local RestaurantKinds = require(Shared:WaitForChild("RestaurantKinds"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("RestaurantManagementFunction")

local WHITE = Look.WHITE

local create = Look.Create

local function addText(parent, text, size, height, color)
    return Look.Text(parent, text, size, color, {
        Size = UDim2.new(1, 0, 0, height), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center,
    })
end

local gui = create("ScreenGui", {
    Name = "ChooseRestaurantUI",
    ResetOnSpawn = false,
    DisplayOrder = 5,
    Enabled = false,
}, player:WaitForChild("PlayerGui"))

local window = Look.Window(gui, "Choose", UDim2.new(0.95, 0, 0.95, 0), Vector2.new(1080, 660))
local title = window.Title
local subtitle = addText(window.Content, "", 16, 44, Look.MUTED)
window.Wallet.Visible = false -- every profile has its own
window.Show(nil, Look.INDIGO)
window.Frame.Visible = true -- the whole gui is turned on and off instead

local back = Look.Button(window.Frame, "← BACK", Look.SAND, {
    Name = "Back", Size = UDim2.fromOffset(110, 42), Position = UDim2.new(1, -176, 0, 17), Visible = false,
}, function() end)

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

window.Close.Activated:Connect(function()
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
        subtitle.TextColor3 = Look.RED
    end
end

local function makeList(cellWidth, cellHeight)
    local list = create("ScrollingFrame", {
        Size = UDim2.new(1, -24, 1, -52),
        Position = UDim2.fromOffset(12, 44),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 6,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, window.Content)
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
    local card = Look.Card(list, { Name = "Card" })
    card.UIStroke.Color = kind.Color
    card.UIStroke.Thickness = 3

    local shelf = create("Frame", {
        Size = UDim2.new(1, -16, 0, 70),
        Position = UDim2.fromOffset(8, 8),
        BackgroundColor3 = kind.Color:Lerp(WHITE, 0.6),
    }, card)
    Look.Round(shelf, 10)

    for place, picture in ipairs(kind.Pictures) do
        FoodPicture(shelf, picture, UDim2.new(1 / 3, 0, 1, 0), UDim2.fromScale((place - 1) / 3, 0))
    end

    addText(card, name, 19, 26).Position = UDim2.fromOffset(0, 82)

    local description = addText(card, text, 14, 0, Look.MUTED)
    description.Position = UDim2.fromOffset(10, 108)
    description.Size = UDim2.new(1, -20, 1, -188)
    description.TextYAlignment = Enum.TextYAlignment.Top
    description.Font = Look.BODY

    addText(card, note, 14, 20, Look.INK).Position = UDim2.new(0, 0, 1, -76)

    Look.Button(card, buttonText, callback and Look.GREEN or Look.SAND, {
        Name = "Choose_" .. id, Size = UDim2.new(1, -20, 0, 46), Position = UDim2.new(0, 10, 1, -54), TextSize = 18,
    }, callback or function() end)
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
    subtitle.TextColor3 = Look.MUTED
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
