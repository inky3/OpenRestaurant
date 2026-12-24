
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local event = ReplicatedStorage:WaitForChild("KitchenEvent")

local Money = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Money"))
local DishPhoto = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DishPhoto"))
local FitScreen = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FitScreen"))
local FoodPicture = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FoodPicture"))

local FurnitureCatalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FurnitureCatalog"))
local IngredientCatalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("IngredientCatalog"))
local LayoutRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LayoutRules"))
local SkillCheck = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SkillCheck"))

local TOAST_SECONDS = 4
local MANY_DIRTY_SEATS = 3
local RESULT_SECONDS = 0.8

local BACKGROUND = Color3.fromRGB(45, 35, 75)
local PANEL = Color3.fromRGB(88, 74, 138)
local ACCENT = Color3.fromRGB(255, 196, 61)
local TEXT = Color3.fromRGB(255, 255, 255)
local GREEN = Color3.fromRGB(84, 214, 134)
local RED = Color3.fromRGB(255, 120, 112)
local PAPER = Color3.fromRGB(255, 252, 242)
local INK = Color3.fromRGB(45, 35, 60)

local STEP_NAMES = {
    Storage = "fridge", Prep = "prep counter", Stove = "stove", Plate = "plate counter", Case = "display case",
}

local isPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local status = { Queue = {} } -- the last one from the server
local statusAt = 0
local highlight, highlightTarget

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

local gui = create("ScreenGui", {
    Name = "CookingUI",
    ResetOnSpawn = false,
}, player:WaitForChild("PlayerGui"))

local function makeLabel(properties, parent)
    local label = create("TextLabel", {
        BackgroundColor3 = BACKGROUND,
        TextColor3 = TEXT,
        TextSize = 15,
        TextWrapped = true,
        Font = Enum.Font.GothamBold,
    }, parent)

    for key, value in pairs(properties) do
        label[key] = value
    end

    return label
end

local function makeButton(text, size, color, parent, callback)
    local button = create("TextButton", {
        Size = size,
        BackgroundColor3 = color,
        Text = text,
        TextColor3 = color == PANEL and TEXT or BACKGROUND,
        TextSize = 14,
        TextWrapped = true,
        Font = Enum.Font.GothamBold,
    }, parent)
    round(button, 8)
    button.Activated:Connect(callback)

    return button
end

---------------------------------------------------------------- hint, message, bill

local hint = makeLabel({
    Size = UDim2.fromOffset(360, 54),
    TextSize = 18,
    Position = UDim2.new(0.5, 0, 0, 8),
    AnchorPoint = Vector2.new(0.5, 0),
    Font = Enum.Font.FredokaOne,
}, gui)
round(hint, 14)
FitScreen(hint)

local toastLabel = makeLabel({
    Size = UDim2.fromOffset(380, 54),
    TextSize = 16,
    Position = UDim2.new(0.5, 0, 0, 68),
    AnchorPoint = Vector2.new(0.5, 0),
    BackgroundColor3 = ACCENT,
    TextColor3 = BACKGROUND,
    Font = Enum.Font.FredokaOne,
    Visible = false,
}, gui)
round(toastLabel, 14)
FitScreen(toastLabel)

local bill = create("Frame", {
    Size = UDim2.fromOffset(250, 0),
    AutomaticSize = Enum.AutomaticSize.Y,
    Position = UDim2.new(1, -12, 0.5, 0),
    AnchorPoint = Vector2.new(1, 0.5),
    BackgroundColor3 = PAPER,
    Visible = false,
}, gui)
round(bill, 6)
FitScreen(bill)
create("UIPadding", {
    PaddingTop = UDim.new(0, 10),
    PaddingBottom = UDim.new(0, 12),
    PaddingLeft = UDim.new(0, 12),
    PaddingRight = UDim.new(0, 12),
}, bill)
create("UIListLayout", {
    Padding = UDim.new(0, 4),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, bill)

local billTime

local function addBillText(text, size, color, font)
    return makeLabel({
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Text = text,
        TextSize = size,
        TextColor3 = color or INK,
        TextXAlignment = Enum.TextXAlignment.Left,
        Font = font or Enum.Font.GothamMedium,
    }, bill)
end

local function getSecondsLeft()
    return math.max(0, math.ceil(status.Bill.SecondsLeft - (os.clock() - statusAt)))
end

local function showBill()
    for _, child in ipairs(bill:GetChildren()) do
        if child:IsA("TextLabel") then
            child:Destroy()
        end
    end

    local data = status.Bill
    bill.Visible = data ~= nil
    billTime = nil

    if not data then
        return
    end

    addBillText(data.SecondsLeft and "BILL #" .. data.Number .. "   " .. Money(data.Price) or "FOR THE DISPLAY CASE", 14)

    -- What this customer ordered, and which dish is next
    for index, name in ipairs(data.Dishes) do
        local isNow = index == data.Position
        addBillText((isNow and "👉 " or index < data.Position and "✓ " or "    ") .. name, isNow and 18 or 14,
            index < data.Position and Color3.fromRGB(60, 130, 80) or INK, Enum.Font.GothamBold)
    end

    addBillText(data.Method == "Fresh" and "Serve fresh" or "Method: " .. data.Method, 13)
    billTime = data.SecondsLeft and addBillText("", 13) or nil
    addBillText("- - - - - - - - - - - -", 13)

    for _, line in ipairs(data.Lines) do
        addBillText(
            (line.Done and "✓ " or "☐ ") .. line.Name .. "\n   " .. line.State,
            13, line.Done and Color3.fromRGB(60, 130, 80) or INK
        )
    end

    addBillText("- - - - - - - - - - - -", 13)
    addBillText("👉 " .. data.Text, 15, Color3.fromRGB(170, 95, 30), Enum.Font.GothamBold)

    -- The other bills they picked
    for index, waiting in ipairs(status.Queue) do
        addBillText((index == 1 and "NEXT  " or "          ") .. (waiting.SecondsLeft and "#" .. waiting.Number .. " " or "") .. waiting.Dish,
            13, Color3.fromRGB(120, 100, 130), Enum.Font.GothamBold)
    end

    if data.Tip then
        addBillText("NEW: " .. data.Tip, 13, Color3.fromRGB(50, 105, 130), Enum.Font.GothamMedium)
    end
end

---------------------------------------------------------------- fridge and bill list

local window = create("Frame", {
    Size = UDim2.new(0.9, 0, 0.7, 0),
    Position = UDim2.fromScale(0.5, 0.5),
    AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = BACKGROUND,
    Visible = false,
}, gui)
create("UISizeConstraint", { MaxSize = Vector2.new(600, 460) }, window)
FitScreen(window)
round(window, 12)

local windowTitle = makeLabel({
    Size = UDim2.new(1, -70, 0, 40),
    Position = UDim2.fromOffset(14, 6),
    BackgroundTransparency = 1,
    TextXAlignment = Enum.TextXAlignment.Left,
}, window)

local function closeWindow()
    window.Visible = false
    gui.DisplayOrder = 0
end

local closeButton = makeButton("X", UDim2.fromOffset(36, 36), PANEL, window, closeWindow)
closeButton.Position = UDim2.new(1, -44, 0, 8)
closeButton.Modal = true -- frees the mouse in first person while it is on screen

local grid = create("ScrollingFrame", {
    Size = UDim2.new(1, -24, 1, -60),
    Position = UDim2.fromOffset(12, 50),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 5,
    CanvasSize = UDim2.new(),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, window)
local gridLayout = create("UIGridLayout", {
    CellPadding = UDim2.fromOffset(8, 8),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, grid)

local takeAllButton = makeButton("TAKE ALL ON THE BILL", UDim2.fromOffset(190, 36), GREEN, window, function()
    event:FireServer("TakeAll")
end)
takeAllButton.Position = UDim2.new(1, -244, 0, 8)

-- Only for the owner, at the cashier
local tillButton = makeButton("", UDim2.fromOffset(190, 36), GREEN, window, function()
    event:FireServer("CollectTill")
    closeWindow()
end)
tillButton.Name = "CollectTill"
tillButton.Position = UDim2.new(1, -244, 0, 8)

-- After picking one or more bills
local startButton = makeButton("COOK", UDim2.fromOffset(100, 36), ACCENT, window, closeWindow)
startButton.Position = UDim2.new(1, -352, 0, 8)
startButton.Name = "StartCooking"

local openWindow -- "Fridge", "Bills", "Cashier" or "Case"
local hasPicked = false -- a bill, and the server has not answered yet

-- What is in the fridge: for the menu, the rest, and what they never had
local fridgeTab = "Menu"
local LOW = 5 -- portions
local showFridge, showToast -- below
local fridgeTabs = {}

for index, info in ipairs({ { "Menu", "ON YOUR MENU" }, { "Other", "NOT USED" }, { "Locked", "🔒 LOCKED" } }) do
    local button = makeButton(info[2], UDim2.new(1 / 3, -14, 0, 32), PANEL, window, function()
        fridgeTab = info[1]
        showFridge()
    end)
    button.Name = "Fridge" .. info[1]
    button.Position = UDim2.new((index - 1) / 3, 10, 0, 48)
    fridgeTabs[info[1]] = button
end

local GRID_SIZE, GRID_POSITION = grid.Size, grid.Position

local function clearGrid(title, cellSize)
    for _, child in ipairs(grid:GetChildren()) do
        if child:IsA("TextButton") then
            child:Destroy()
        end
    end

    for _, button in pairs(fridgeTabs) do
        button.Visible = openWindow == "Fridge"
    end

    -- The groups of the fridge need a line of their own.
    local tabsHeight = openWindow == "Fridge" and 38 or 0
    grid.Size = GRID_SIZE - UDim2.fromOffset(0, tabsHeight)
    grid.Position = GRID_POSITION + UDim2.fromOffset(0, tabsHeight)
    startButton.Visible = false
    windowTitle.Text = title
    gridLayout.CellSize = cellSize
    window.Visible = true
    gui.DisplayOrder = 3 -- over the money and the buttons
end

function showFridge()
    openWindow = "Fridge"
    tillButton.Visible = false
    clearGrid("FRIDGE", UDim2.fromOffset(98, 122))

    local needed = {}

    for _, line in ipairs(status.Bill and status.Bill.Lines or {}) do
        if line.IsMissing and not line.Special then
            needed[line.Id] = true
        end
    end

    takeAllButton.Visible = next(needed) ~= nil

    local counts = { Menu = 0, Other = 0, Locked = 0 }

    for _, ingredient in ipairs(IngredientCatalog.All) do
        local id = ingredient.Id
        local left = status.Stock and status.Stock[id]
        local group = (needed[id] or status.OnMenu and status.OnMenu[id]) and "Menu" or left and "Other" or "Locked"
        left = left or 0
        counts[group] += 1

        if group == fridgeTab then
            local isLocked = group == "Locked"
            local button = makeButton(
                isLocked and "???" or left == 0 and ingredient.Name .. "\nEMPTY" or ingredient.Name .. "\n" .. left .. (left <= LOW and " left!" or ""),
                UDim2.new(), needed[id] and (left > 0 and GREEN or RED) or group == "Menu" and left <= LOW and (left == 0 and RED or ACCENT) or PANEL, grid,
                function()
                    if isLocked then
                        showToast("You never had this. Unlock a recipe that needs it")
                    else
                        event:FireServer("TakeIngredient", id)
                    end
                end
            )

            -- What the bill needs, then what runs out first
            button.LayoutOrder = needed[id] and 0 or group == "Menu" and 1 + math.min(left, 1000) or 1
            button.TextYAlignment = Enum.TextYAlignment.Bottom

            local picture = FoodPicture(button, id, UDim2.new(1, -8, 1, -40), UDim2.fromOffset(4, 2))

            if isLocked then
                picture.ImageColor3 = Color3.new(0, 0, 0)
            end
        end
    end

    for name, button in pairs(fridgeTabs) do
        button.BackgroundColor3 = name == fridgeTab and ACCENT or PANEL
        button.TextColor3 = name == fridgeTab and INK or TEXT
        button.Text = ({ Menu = "ON YOUR MENU", Other = "NOT USED", Locked = "🔒 LOCKED" })[name] .. " (" .. counts[name] .. ")"
    end
end

local function formatTime(seconds)
    return string.format("%d:%02d", math.floor(seconds / 60), math.floor(seconds % 60))
end

-- Each bill is a paper card: number, dish, what goes in, and how long is left.
local function addBillCard(data, order)
    local card = makeButton("", UDim2.new(), PAPER, grid, function()
        hasPicked = true
        event:FireServer("TakeBill", data.Number) -- the server sends the bills again
    end)
    card.Name = "Bill_" .. data.Number
    card.LayoutOrder = order

    local left = data.SecondsLeft / data.Patience
    local color = left > 0.6 and GREEN or left > 0.25 and ACCENT or RED

    local function addText(text, size, position, area, font)
        return makeLabel({
            Text = text,
            TextSize = size,
            Position = position,
            Size = area,
            BackgroundTransparency = 1,
            TextColor3 = INK,
            TextXAlignment = Enum.TextXAlignment.Left,
            Font = font or Enum.Font.GothamBold,
        }, card)
    end

    local number = makeLabel({
        Text = "#" .. data.Number,
        TextSize = 18,
        Position = UDim2.fromOffset(10, 10),
        Size = UDim2.fromOffset(48, 30),
        BackgroundColor3 = color,
    }, card)
    number.TextColor3 = INK
    round(number, 8)

    addText(table.concat(data.Dishes, "\n+ "), #data.Dishes > 1 and 14 or 18, UDim2.fromOffset(68, 4), UDim2.new(1, -78, 0, 44))
    addText((data.Method == "Fresh" and "No cooking" or data.Method) .. "   " .. Money(data.Price), 14,
        UDim2.fromOffset(12, 48), UDim2.new(1, -24, 0, 18), Enum.Font.GothamMedium)

    for index, id in ipairs(data.Ingredients) do
        if index <= 5 then
            FoodPicture(card, id, UDim2.new(0.19, 0, 0, 46), UDim2.new((index - 1) * 0.19, 8, 0, 64))
        end
    end

    -- Time bar
    local bar = create("Frame", {
        Size = UDim2.new(1, -86, 0, 12),
        Position = UDim2.new(0, 12, 1, -24),
        BackgroundColor3 = Color3.fromRGB(226, 216, 200),
    }, card)
    round(bar, 6)
    round(create("Frame", {
        Size = UDim2.fromScale(math.clamp(left, 0.03, 1), 1),
        BackgroundColor3 = color,
    }, bar), 6)
    addText(formatTime(data.SecondsLeft), 16, UDim2.new(1, -66, 1, -30), UDim2.fromOffset(60, 24))

    if data.Taken then
        local taken = addText(data.Place and (data.Place == 1 and "✓ YOURS  •  cook this first" or "✓ YOURS  •  number " .. data.Place) or "A friend is on it. Join in?", 13, UDim2.new(0, 12, 1, -46), UDim2.new(1, -24, 0, 18))
        taken.TextColor3 = Color3.fromRGB(130, 70, 170)
    end
end

-- data: { Bills, Till }. Till is the money in it, or nil if this player cannot take it.
local function showBills(data)
    openWindow = data.Till and "Cashier" or "Bills"
    takeAllButton.Visible = false
    tillButton.Visible = data.Till ~= nil
    clearGrid("PICK UP TO 5 BILLS", UDim2.new(0.5, -10, 0, 164))

    if data.Till then
        tillButton.Text = data.Till > 0 and "💰 COLLECT " .. Money(data.Till) or "The till is empty"
        tillButton.BackgroundColor3 = data.Till > 0 and GREEN or PANEL
    end

    local isMine, isFree = false, false

    for index, bill in ipairs(data.Bills) do
        addBillCard(bill, index)
        isMine = isMine or bill.Place ~= nil
        isFree = isFree or not bill.Taken
    end

    startButton.Visible = isMine

    -- Nothing left to pick
    if hasPicked and not isFree then
        closeWindow()
    end

    hasPicked = false
end

-- data: see CaseService:Describe. Green dishes can be cooked now.
local function showCase(data)
    openWindow = "Case"
    takeAllButton.Visible = false
    tillButton.Visible = false
    clearGrid("DISPLAY CASE  •  cook " .. data.Batch .. " at once, guests buy them to take away", UDim2.fromOffset(150, 168))

    for index, entry in ipairs(data.Inside) do
        makeButton("IN THE CASE\n\n" .. entry.Name .. "\n" .. entry.Left .. " left, " .. Money(entry.Price) .. " each",
            UDim2.new(), ACCENT, grid, function() end).LayoutOrder = index
    end

    for index, dish in ipairs(data.Dishes) do
        local button = makeButton(dish.Recipe.Name .. "\n" .. (dish.CanCook and "COOK " .. data.Batch or dish.Problem),
            UDim2.new(), dish.CanCook and GREEN or PANEL, grid, function()
                event:FireServer("CookForCase", dish.RecipeId)

                if dish.CanCook then
                    closeWindow()
                end
            end)

        button.LayoutOrder = 10 + index
        button.TextYAlignment = Enum.TextYAlignment.Bottom
        DishPhoto(button, dish.Recipe, UDim2.new(1, -8, 1, -52), UDim2.fromOffset(4, 2))
    end
end

local throwButton = makeButton("THROW AWAY", UDim2.fromOffset(130, 38), RED, gui, function()
    event:FireServer("ThrowAway")
end)
throwButton.Position = UDim2.new(0, 12, 0.4, 0) -- phones have their own buttons in the lower corners
FitScreen(throwButton)
throwButton.Visible = false

---------------------------------------------------------------- where to go

-- After closing, the last customers still want their food.
local function isBusy(model)
    return model:GetAttribute("IsOpen") or model:GetAttribute("KitchenBills") > 0
        or model:GetAttribute("WaitingOrders") > 0
end

local function getWorkplace()
    local restaurants = Workspace:FindFirstChild("Restaurants")

    if not restaurants then
        return nil
    end

    local own = restaurants:FindFirstChild("Restaurant_" .. player.UserId)

    if not own or not isBusy(own) then
        for _, model in ipairs(restaurants:GetChildren()) do
            if model:GetAttribute("Helper_" .. player.UserId) and isBusy(model) then
                return model
            end
        end
    end

    return own
end

-- special: see FurnitureCatalog; nil is an ordinary station
local function findStation(ownerUserId, step, special)
    local character = player.Character
    local position = character and character:GetPivot().Position or Vector3.new(0, 0, 0)
    local best, bestDistance

    for _, station in ipairs(CollectionService:GetTagged("KitchenStation")) do
        if station:GetAttribute("OwnerUserId") == ownerUserId
            and station:GetAttribute("Step") == step
            and station:GetAttribute("Special") == special then
            local distance = (station.Position - position).Magnitude

            if not best or distance < bestDistance then
                best, bestDistance = station, distance
            end
        end
    end

    return best and best.Parent
end

-- Small restaurants have their bills at the cashier.
local function findBills(ownerUserId)
    return findStation(ownerUserId, "Bills") or findStation(ownerUserId, "Cashier")
end

-- nil while somebody carries it
local function findBox(ownerUserId)
    local cashier = findStation(ownerUserId, "Cashier")

    return cashier and cashier:FindFirstChild("DeliveryBox", true)
end

local function findDirtyDish(ownerUserId)
    for _, part in ipairs(CollectionService:GetTagged("DirtyDish")) do
        if part:GetAttribute("OwnerUserId") == ownerUserId then
            return part.Parent
        end
    end
end

-- Returns the hint and what to highlight.
local function getHint()
    local data = status.Bill

    if data then
        local target = data.Customer

        if data.Step ~= "Serve" then
            target = data.Step and findStation(data.OwnerUserId, data.Step, data.Special)
        end

        local place = data.Special and FurnitureCatalog.Get(data.Special).Name:lower() or STEP_NAMES[data.Step]

        return place and "Go to the " .. place .. "\n" .. data.Text or data.Text, target
    end

    local model = getWorkplace()

    if not model then
        return "Walk onto a free plot and hold E to claim it"
    end

    local owner = model:GetAttribute("OwnerUserId")

    if owner == player.UserId and model:GetAttribute("MenuSize") == 0 then
        return "Add your first dish to the recipe book [R]"
    elseif (model:GetAttribute("DirtySeats") or 0) >= MANY_DIRTY_SEATS then
        return "Clear the dirty tables, or guests cannot sit down", findDirtyDish(owner)
    elseif model:GetAttribute("Delivery") == "Box" and findBox(owner) then
        return "Put the ingredients away [F]\nThe box is at the cashier", findBox(owner)
    elseif model:GetAttribute("KitchenBills") > 0 then
        return "Take a bill", findBills(owner)
    elseif model:GetAttribute("WaitingOrders") > 0 then
        return "New order!\nPrint the bill at the cashier", findStation(owner, "Cashier")
    elseif not model:GetAttribute("IsOpen") then
        return (model:GetAttribute("Visitors") or 0) > 0 and "Closed. The last customers are still here"
            or owner ~= player.UserId and "The restaurant is closed"
            or model:GetAttribute("Problem") and model:GetAttribute("Problem") .. "\nPress BUILD"
            or "Decorate first if you like: BUILD\nThen press OPEN to let customers in"
    elseif (model:GetAttribute("DirtySeats") or 0) > 0 then
        return "Clear the dirty table", findDirtyDish(owner)
    end

    local soldOut = model:GetAttribute("SoldOut") or 0

    if soldOut > 0 then
        return model:GetAttribute("Delivery") == "Truck" and "The truck with your ingredients is on its way"
            or "Sold out: " .. soldOut .. (soldOut == 1 and " dish" or " dishes") .. "\nPress ORDER to buy ingredients"
    end

    return "Waiting for customers..."
end

local function setHighlight(target)
    if target == highlightTarget and (not highlight or highlight.Parent) then
        return
    end

    if highlight then
        highlight:Destroy()
        highlight = nil
    end

    highlightTarget = target

    if target then
        highlight = create("Highlight", {
            FillColor = target.Name == "Customer" and GREEN or ACCENT,
            FillTransparency = 0.6,
            OutlineColor = TEXT,
        }, target)
    end
end

-- Only the customer whose food is ready gets a Serve button.
local function updateServePrompts()
    local data = status.Bill
    local restaurants = Workspace:FindFirstChild("Restaurants")

    for _, model in ipairs(restaurants and restaurants:GetChildren() or {}) do
        for _, npc in ipairs(model:GetChildren()) do
            local root = npc.Name == "Customer" and npc:FindFirstChild("HumanoidRootPart")
            local prompt = root and root:FindFirstChild("ServePrompt")

            if prompt then
                prompt.Enabled = data ~= nil and data.Step == "Serve" and data.Customer == npc
            end
        end
    end
end

local function refresh()
    updateServePrompts()

    -- The layout editor has its own text in the same place.
    -- In the close-up view the text and the highlight would cover the food.
    local editing = player:GetAttribute("Editing") == true or player:GetAttribute("CloseUp") == true
    local text, target = getHint()

    hint.Text = text
    hint.Visible = not editing
    setHighlight(not editing and target or nil)

    if billTime then
        billTime.Text = "Time left: " .. formatTime(getSecondsLeft())
        billTime.TextColor3 = getSecondsLeft() < 45 and Color3.fromRGB(190, 60, 50) or INK
    end
end

-- Hides a roof while the player is under it. Otherwise the camera has to stay below.
local function updateRoofs()
    local character = player.Character
    local restaurants = Workspace:FindFirstChild("Restaurants")

    if not character or not restaurants or player:GetAttribute("Editing") then
        return
    end

    local position = character:GetPivot().Position

    for _, model in ipairs(restaurants:GetChildren()) do
        local roof = model:FindFirstChild("Roof")
        local parts = roof and roof:GetChildren() or {}
        local isUnder = false

        for _, part in ipairs(parts) do
            local offset = part.CFrame:PointToObjectSpace(position)

            isUnder = isUnder or part.Name == "RoofPart" and offset.Y < 0
                and math.abs(offset.X) < part.Size.X / 2 and math.abs(offset.Z) < part.Size.Z / 2
        end

        for _, part in ipairs(parts) do
            part.LocalTransparencyModifier = isUnder and 1 or 0
        end
    end
end

local toastId = 0

function showToast(text)
    toastId += 1
    local id = toastId

    toastLabel.Text = text
    toastLabel.Visible = true

    task.delay(TOAST_SECONDS, function()
        if toastId == id then
            toastLabel.Visible = false
        end
    end)
end

---------------------------------------------------------------- close-up view

local focus -- the station the camera is looking at
local focusAt = 0

-- The skill check: black is a miss, then red, yellow, green, and gold is perfect.
local slider = create("Frame", {
    Size = UDim2.new(0.8, 0, 0, 34),
    Position = UDim2.new(0.5, 0, 1, -140),
    AnchorPoint = Vector2.new(0.5, 0),
    BackgroundColor3 = SkillCheck.MISS.Color,
    ClipsDescendants = false,
    Visible = false,
}, gui)
create("UISizeConstraint", { MaxSize = Vector2.new(420, 34) }, slider)
FitScreen(slider)
round(slider, 8)

create("UIStroke", { Color = TEXT, Thickness = 2 }, slider)

-- One frame per zone; the gold one is on top.
local zones = {}

for index, zone in ipairs(SkillCheck.ZONES) do
    zones[index] = create("Frame", {
        AnchorPoint = Vector2.new(0.5, 0),
        BackgroundColor3 = zone.Color,
        BorderSizePixel = 0,
        ZIndex = 6 - index,
    }, slider)
end

local marker = create("Frame", {
    Size = UDim2.new(0, 6, 1, 12),
    AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BorderSizePixel = 0,
    ZIndex = 7,
}, slider)

-- Stays for a moment after the slider is gone.
local resultLabel = makeLabel({
    Size = UDim2.fromOffset(300, 40),
    Position = UDim2.new(0.5, 0, 1, -214),
    AnchorPoint = Vector2.new(0.5, 0),
    BackgroundTransparency = 1,
    TextStrokeTransparency = 0.2,
    TextSize = 30,
    Text = "",
}, gui)
FitScreen(resultLabel)

local checkLabel = makeLabel({
    Size = UDim2.new(1, 0, 0, 22),
    Position = UDim2.fromOffset(0, -28),
    BackgroundTransparency = 1,
    TextStrokeTransparency = 0.3,
    TextSize = 16,
}, slider)

-- A dot for every check so far, and what they add up to
local trailLabel = makeLabel({
    Name = "Trail",
    Size = UDim2.fromOffset(420, 30),
    Position = UDim2.new(0.5, 0, 1, -252),
    AnchorPoint = Vector2.new(0.5, 0),
    RichText = true,
    TextSize = 18,
    Visible = false,
}, gui)
round(trailLabel, 10)
FitScreen(trailLabel)

local shownTrail

local function updateTrail()
    local trail = focus:GetAttribute("Trail") or ""
    local danger = focus:GetAttribute("Step") == "Stove" and focus:GetAttribute("Danger") or 0
    trailLabel.Visible = trail ~= ""

    if trail .. danger == shownTrail then
        return
    end

    shownTrail = trail .. danger
    local text, points, count = "", 0, 0

    for name in trail:gmatch("[^,]+") do
        for _, zone in ipairs({ SkillCheck.MISS, table.unpack(SkillCheck.ZONES) }) do
            if zone.Name == name then
                local dot = zone == SkillCheck.MISS and "❌ "
                    or string.format('<font color="#%s">●</font> ', zone.Color:ToHex())
                text = text .. dot
                points += zone.Points
                count += 1
            end
        end
    end

    if danger >= SkillCheck.BURN_DANGER then
        text = text .. "  🔥 BURNT!"
    elseif danger >= SkillCheck.OVERCOOK_DANGER then
        text = text .. "  OVERCOOKED   🔥 It is about to burn!"
    elseif count > 0 then
        text = text .. "  " .. SkillCheck.GetGrade(points / count).Name
            .. (danger > 0 and "   ⚠ Too much red overcooks it" or "")
    end

    trailLabel.Text = text
end

local resultAt = 0
local shownCheck -- the check whose slider was on screen last
local pressedFor -- the check that was already answered

local function showResult(zone)
    resultAt = os.clock()
    resultLabel.Text = zone.Name
    resultLabel.TextColor3 = zone.Points > 0 and zone.Color or RED
end

local function useFocus()
    local now = Workspace:GetServerTimeNow()
    local from = focus:GetAttribute("CheckFrom")

    if from then
        if now < from or from == pressedFor or now > focus:GetAttribute("CheckUntil") then
            return
        end

        pressedFor = from
        showResult(SkillCheck.GetZone(
            from, focus:GetAttribute("CheckCenter"), focus:GetAttribute("SkillZone"), now
        ))
    end

    event:FireServer("Use", now)
end

local useButton = makeButton("", UDim2.fromOffset(260, 60), ACCENT, gui, useFocus)
useButton.AnchorPoint = Vector2.new(0.5, 0)
useButton.Position = UDim2.new(0.5, 0, 1, -90)
useButton.TextSize = 20
useButton.Modal = true
FitScreen(useButton)
useButton.Visible = false

-- The cards on the left: what goes in here next, and the rest of the menu. They fall into
-- the pan, on the board or on the plate. The slots at the bottom show what is in already.
local CARD, CARD_GAP, MAX_CARDS = 84, 8, 9
local SLOT = 56
local KEYS = { Prep = "Prep", Stove = "Heat" } -- of the lines that belong to a step
local ingredientsById = {}

for _, ingredient in ipairs(IngredientCatalog.All) do
    ingredientsById[ingredient.Id] = ingredient
end

local cookView = create("Frame", {
    Name = "CookView", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false,
}, gui)
local endFocus -- below
local isAdding = false -- the cards are there

local backButton = makeButton("‹ BACK", UDim2.fromOffset(120, 42), Color3.fromRGB(255, 255, 255), cookView, function()
    endFocus()
end)
backButton.Name = "Back"
backButton.Modal = true -- frees the mouse in first person
backButton.TextColor3 = INK
backButton.Position = UDim2.new(0, 14, 0.5, -164)
FitScreen(backButton)

local cards = create("Frame", {
    Name = "Cards", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 20),
    Size = UDim2.fromOffset(CARD * 3 + CARD_GAP * 2, CARD * 3 + CARD_GAP * 2), BackgroundTransparency = 1,
}, cookView)
create("UIGridLayout", {
    CellSize = UDim2.fromOffset(CARD, CARD), CellPadding = UDim2.fromOffset(CARD_GAP, CARD_GAP), SortOrder = Enum.SortOrder.LayoutOrder,
}, cards)
FitScreen(cards)

local slots = create("Frame", {
    Name = "Slots", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(300, 84),
    BackgroundColor3 = Color3.fromRGB(150, 206, 150),
}, cookView)
round(slots, 14)
create("UIStroke", { Color = Color3.fromRGB(104, 164, 108), Thickness = 3 }, slots)
FitScreen(slots)

local function addCard(id, line, order)
    local ingredient = ingredientsById[id]
    local left = status.Stock and status.Stock[id] or 0
    local isNext = line ~= nil and line.Place == focus:GetAttribute("Step")
    local card = makeButton(ingredient.Name, UDim2.new(), isNext and Color3.fromRGB(255, 246, 226) or Color3.fromRGB(120, 112, 140), cards, function()
        event:FireServer("AddItem", id)
    end)

    card.Name = "Card_" .. id
    card.LayoutOrder = order
    card.TextColor3 = isNext and INK or TEXT
    card.TextSize = 13
    card.TextWrapped = true
    card.TextYAlignment = Enum.TextYAlignment.Bottom

    if isNext then
        create("UIStroke", { Color = ACCENT, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
    end

    FoodPicture(card, id, UDim2.new(1, -8, 1, -20), UDim2.fromOffset(4, 0))

    local badge = makeLabel({
        Name = "Count", Text = line and line.Place and not line.IsMissing and "✋" or tostring(left), TextSize = 14,
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(38, 24),
        BackgroundColor3 = left == 0 and RED or Color3.fromRGB(176, 104, 66), ZIndex = 3,
    }, card)
    round(badge, 12)
end

local function clear(frame)
    for _, child in ipairs(frame:GetChildren()) do
        if child:IsA("GuiObject") then
            child:Destroy()
        end
    end
end

local function showCookView()
    local data = status.Bill
    local step = focus and focus:GetAttribute("Step")
    local todo, rest, mine = {}, {}, {}
    local isOnBill = {}
    local isCutting = false

    clear(cards)
    clear(slots)

    for _, line in ipairs(data and data.Lines or {}) do
        isOnBill[line.Id] = true
        isCutting = isCutting or line.OnBoard

        if line.Place == step then
            table.insert(todo, line)
        end

        if step == "Plate" or line[KEYS[step]] then
            table.insert(mine, line)
        end
    end

    -- While a skill check is on, there is only the board or the pan.
    isAdding = focus ~= nil and #todo > 0 and data.Step == step and data.Special == focus:GetAttribute("Special")
        and not isCutting
    cookView.Visible = isAdding
    throwButton.Visible = status.Holding and not isAdding -- it is in the same place

    if not isAdding then
        return
    end

    for index, line in ipairs(todo) do
        addCard(line.Id, line, index)
    end

    for _, ingredient in ipairs(IngredientCatalog.All) do
        if status.OnMenu and status.OnMenu[ingredient.Id] and not isOnBill[ingredient.Id] and #todo + #rest < MAX_CARDS then
            table.insert(rest, ingredient.Id)
            addCard(ingredient.Id, nil, #todo + #rest)
        end
    end

    local width = #mine * (SLOT + 8) + 60 + 84

    slots.Size = UDim2.fromOffset(width, 84)

    for index, line in ipairs(mine) do
        local isIn = step == "Plate" and line.Done or step == "Stove" and line.Place ~= "Stove" and line.Place ~= "Prep"
            or step == "Prep" and line.Place ~= "Prep"
        local slot = create("Frame", {
            Name = "Slot_" .. line.Id, Position = UDim2.fromOffset(12 + (index - 1) * (SLOT + 8), 14), Size = UDim2.fromOffset(SLOT, SLOT),
            BackgroundColor3 = isIn and Color3.fromRGB(255, 246, 226) or Color3.fromRGB(120, 176, 124),
        }, slots)
        round(slot, 10)

        local picture = FoodPicture(slot, line.Id, UDim2.new(1, -6, 1, -6), UDim2.fromOffset(3, 3))
        picture.ImageColor3 = isIn and Color3.new(1, 1, 1) or Color3.new(0, 0, 0)
        picture.ImageTransparency = isIn and 0 or 0.6
    end

    makeLabel({
        Text = "→", TextSize = 30, BackgroundTransparency = 1, TextColor3 = INK,
        Position = UDim2.fromOffset(12 + #mine * (SLOT + 8), 14), Size = UDim2.fromOffset(40, SLOT),
    }, slots)
    DishPhoto(slots, { Name = data.Dish, Method = data.Method, Ingredients = data.Ingredients }, UDim2.fromOffset(80, 80), UDim2.new(1, -86, 0, 2))
end

local function updateSlider()
    local from = focus:GetAttribute("CheckFrom")
    local now = Workspace:GetServerTimeNow()
    local isOpen = from ~= nil and from ~= pressedFor and now >= from and now <= focus:GetAttribute("CheckUntil")
    slider.Visible = isOpen
    useButton.Visible = isOpen or not isAdding
    updateTrail()

    if focus:GetAttribute("Step") == "Prep" then
        useButton.Text = isOpen and isPhone and "CUT!" or "CUT!  (click or E)" or "..."
    else
        useButton.Text = isOpen and (isPhone and "NOW!" or "NOW!  (click or E)")
            or focus:GetAttribute("IsReady") and (isPhone and "TAKE OFF" or "TAKE OFF  (click or E)") or "COOKING..."
    end

    if isOpen then
        if from ~= shownCheck then
            shownCheck = from
            checkLabel.Text = focus:GetAttribute("CheckText")

            -- They end at the edge of the slider.
            for index, zone in ipairs(SkillCheck.ZONES) do
                local half = zone.Width * focus:GetAttribute("SkillZone") / 2
                local left = math.max(0, focus:GetAttribute("CheckCenter") - half)
                local right = math.min(1, focus:GetAttribute("CheckCenter") + half)
                zones[index].Size = UDim2.fromScale(right - left, 1)
                zones[index].Position = UDim2.fromScale((left + right) / 2, 0)
            end
        end

        marker.Position = UDim2.fromScale(SkillCheck.GetPosition(from, now), 0.5)
    elseif shownCheck and shownCheck ~= pressedFor then
        -- Too late
        pressedFor = shownCheck
        showResult(SkillCheck.MISS)
    end

    if os.clock() - resultAt > RESULT_SECONDS then
        resultLabel.Text = ""
    end
end

-- In the close-up view E is ours: the time of the press has to be known, and it must not
-- start something at the furniture next to it.
local function setCloseUp(isCloseUp)
    ProximityPromptService.Enabled = not isCloseUp
    player:SetAttribute("CloseUp", isCloseUp or nil)
    gui.DisplayOrder = isCloseUp and 3 or 0
end

function endFocus()
    if focus then
        isAdding = false
        cookView.Visible = false
        throwButton.Visible = status.Holding
        setCloseUp(false)
        focus = nil
        useButton.Visible = false
        slider.Visible = false
        trailLabel.Visible = false
        resultLabel.Text = ""
        Workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
    end
end

local function startFocus(station)
    if focus == station or player:GetAttribute("Editing") then
        return
    end

    endFocus()
    focus = station
    focusAt = os.clock()
    closeWindow()
    setCloseUp(true)
    showCookView()

    local camera = Workspace.CurrentCamera
    local pan = (station:GetAttribute("Pan") or Vector3.new(0, 0, 0)) * LayoutRules.SCALE
    local target = (station.CFrame * CFrame.new(pan)).Position
    camera.CameraType = Enum.CameraType.Scriptable
    TweenService:Create(camera, TweenInfo.new(0.35), {
        CFrame = CFrame.lookAt((station.CFrame * CFrame.new(pan.X, 5, pan.Z - 3)).Position, target),
    }):Play()

    task.spawn(function()
        while focus == station do
            updateSlider()
            task.wait()
        end
    end)
end

-- E or a click anywhere works the food, like the button.
UserInputService.InputBegan:Connect(function(input, handled)
    if focus and (slider.Visible or not isAdding) and not handled and (input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch
        or input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonX) then
        useFocus()
    end
end)

-- Walking away, or being done here, gives the normal camera back.
task.spawn(function()
    while true do
        task.wait(0.05)

        if focus and os.clock() - focusAt > 0.5 then
            local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
            local isDone = status.Bill and (status.Bill.Step ~= focus:GetAttribute("Step")
                or status.Bill.Special ~= focus:GetAttribute("Special"))

            if isDone or not humanoid or humanoid.Health <= 0 or not focus:IsDescendantOf(Workspace)
                or humanoid.MoveDirection.Magnitude > 0 then
                endFocus()
            end
        end
    end
end)

event.OnClientEvent:Connect(function(kind, data)
    if kind == "Toast" then
        showToast(data)
    elseif kind == "Status" then
        status = data
        statusAt = os.clock()
        throwButton.Visible = data.Holding
        showBill()
        refresh()

        if focus then
            showCookView()
        end

        if window.Visible and openWindow == "Fridge" then
            -- Close by itself when everything on the bill is taken.
            local isMissing = false

            for _, line in ipairs(data.Bill and data.Bill.Lines or {}) do
                isMissing = isMissing or line.IsMissing
            end

            if data.Bill and not isMissing then
                closeWindow()
            else
                showFridge()
            end
        end
    elseif kind == "OpenFridge" then
        fridgeTab = "Menu"
        showFridge()
    elseif kind == "OpenBills" then
        showBills(data)
    elseif kind == "OpenCase" then
        showCase(data)
    elseif kind == "Focus" then
        startFocus(data)
    end
end)

task.spawn(function()
    while true do
        refresh()
        updateRoofs()

        if window.Visible and player.Character then
            -- Walking away closes the window.
            local model = getWorkplace()
            local owner = status.Bill and status.Bill.OwnerUserId or model and model:GetAttribute("OwnerUserId")
            local furniture = owner and (openWindow == "Fridge" and findStation(owner, "Storage")
                or openWindow == "Case" and findStation(owner, "Case")
                or openWindow == "Cashier" and findStation(owner, "Cashier") or findBills(owner))

            if not furniture or (furniture:GetPivot().Position
                - player.Character:GetPivot().Position).Magnitude > 18 then
                closeWindow()
            end
        end

        task.wait(0.5)
    end
end)

local function warnIfNotSaving()
    if player:GetAttribute("SaveDisabled") then
        showToast("Saving is off this session. Progress will be lost when you leave.")
    end
end

player:GetAttributeChangedSignal("SaveDisabled"):Connect(warnIfNotSaving)
warnIfNotSaving()
