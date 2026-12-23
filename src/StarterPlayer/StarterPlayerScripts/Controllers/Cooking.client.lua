
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local event = ReplicatedStorage:WaitForChild("KitchenEvent")
local remote = ReplicatedStorage:WaitForChild("RestaurantManagementFunction")

local FoodPicture = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FoodPicture"))

local SkillCheck = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SkillCheck"))

local TOAST_SECONDS = 4
local RESULT_SECONDS = 0.5

local BACKGROUND = Color3.fromRGB(45, 35, 75)
local PANEL = Color3.fromRGB(88, 74, 138)
local ACCENT = Color3.fromRGB(255, 196, 61)
local TEXT = Color3.fromRGB(255, 255, 255)
local GREEN = Color3.fromRGB(84, 214, 134)
local RED = Color3.fromRGB(255, 120, 112)
local PAPER = Color3.fromRGB(255, 252, 242)
local INK = Color3.fromRGB(45, 35, 60)

local STEP_NAMES = {
    Storage = "fridge", Prep = "prep counter", Stove = "stove", Plate = "plate counter",
}

local status = {} -- the last one from the server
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
    TextSize = 17,
    Position = UDim2.new(0.5, 0, 0, 8),
    AnchorPoint = Vector2.new(0.5, 0),
}, gui)
round(hint, 8)

local toastLabel = makeLabel({
    Size = UDim2.fromOffset(380, 54),
    TextSize = 16,
    Position = UDim2.new(0.5, 0, 0, 68),
    AnchorPoint = Vector2.new(0.5, 0),
    BackgroundColor3 = ACCENT,
    TextColor3 = BACKGROUND,
    Visible = false,
}, gui)
round(toastLabel, 8)

local bill = create("Frame", {
    Size = UDim2.fromOffset(250, 0),
    AutomaticSize = Enum.AutomaticSize.Y,
    Position = UDim2.new(1, -12, 0.5, 0),
    AnchorPoint = Vector2.new(1, 0.5),
    BackgroundColor3 = PAPER,
    Visible = false,
}, gui)
round(bill, 6)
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

    addBillText("BILL #" .. data.Number .. "   ฿" .. data.Price, 14)

    -- What this customer ordered, and which dish is next
    for index, name in ipairs(data.Dishes) do
        local isNow = index == data.Position
        addBillText((isNow and "➜ " or index < data.Position and "✓ " or "    ") .. name, isNow and 18 or 14,
            index < data.Position and Color3.fromRGB(60, 130, 80) or INK, Enum.Font.GothamBold)
    end

    addBillText(data.Method == "Fresh" and "Serve fresh" or "Method: " .. data.Method, 13)
    billTime = addBillText("", 13)
    addBillText("- - - - - - - - - - - -", 13)

    for _, line in ipairs(data.Lines) do
        addBillText(
            (line.Done and "✓ " or "☐ ") .. line.Name .. "\n   " .. line.State,
            13, line.Done and Color3.fromRGB(60, 130, 80) or INK
        )
    end

    addBillText("- - - - - - - - - - - -", 13)
    addBillText("➜ " .. data.Text, 15, Color3.fromRGB(170, 95, 30), Enum.Font.GothamBold)

    if data.Tip then
        addBillText("NEW: " .. data.Tip, 13, Color3.fromRGB(50, 105, 130), Enum.Font.GothamMedium)
    end
end

---------------------------------------------------------------- fridge and bill list

local window = create("Frame", {
    Size = UDim2.new(0.9, 0, 0.6, 0),
    Position = UDim2.fromScale(0.5, 0.5),
    AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = BACKGROUND,
    Visible = false,
}, gui)
create("UISizeConstraint", { MaxSize = Vector2.new(600, 460) }, window)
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

local openWindow -- "Fridge" or "Bills"

local function clearGrid(title, cellSize)
    for _, child in ipairs(grid:GetChildren()) do
        if child:IsA("TextButton") then
            child:Destroy()
        end
    end

    windowTitle.Text = title
    gridLayout.CellSize = cellSize
    window.Visible = true
    gui.DisplayOrder = 3 -- over the money and the buttons
end

local catalog

local function showFridge()
    if not catalog then
        local called, success, result = pcall(function()
            return remote:InvokeServer("GetCatalog")
        end)

        if not called or not success then
            return
        end

        catalog = result
    end

    openWindow = "Fridge"
    clearGrid("FRIDGE", UDim2.fromOffset(98, 112))

    local needed = {}

    for _, line in ipairs(status.Bill and status.Bill.Lines or {}) do
        if line.IsMissing then
            needed[line.Id] = true
        end
    end

    takeAllButton.Visible = next(needed) ~= nil

    for _, ingredient in ipairs(catalog) do
        local button = makeButton(
            ingredient.Name,
            UDim2.new(), needed[ingredient.Id] and GREEN or PANEL, grid,
            function()
                event:FireServer("TakeIngredient", ingredient.Id)
            end
        )
        button.LayoutOrder = needed[ingredient.Id] and 0 or 1
        button.TextYAlignment = Enum.TextYAlignment.Bottom
        FoodPicture(button, ingredient.Id, UDim2.new(1, -8, 1, -26), UDim2.fromOffset(4, 2))
    end
end

local function formatTime(seconds)
    return string.format("%d:%02d", math.floor(seconds / 60), math.floor(seconds % 60))
end

-- Each bill is a paper card: number, dish, what goes in, and how long is left.
local function addBillCard(data, order)
    local card = makeButton("", UDim2.new(), PAPER, grid, function()
        event:FireServer("TakeBill", data.Number)
        closeWindow()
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
    addText((data.Method == "Fresh" and "No cooking" or data.Method) .. "   ฿" .. data.Price, 14,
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
        local taken = addText(data.IsMine and "You are cooking this" or "A friend is on it. Join in?", 13, UDim2.new(0, 12, 1, -46), UDim2.new(1, -24, 0, 18))
        taken.TextColor3 = Color3.fromRGB(130, 70, 170)
    end
end

local function showBills(bills)
    openWindow = "Bills"
    takeAllButton.Visible = false
    clearGrid("BILLS  •  the most urgent one is first", UDim2.new(0.5, -10, 0, 164))

    for index, data in ipairs(bills) do
        addBillCard(data, index)
    end
end

local throwButton = makeButton("THROW AWAY", UDim2.fromOffset(130, 38), RED, gui, function()
    event:FireServer("ThrowAway")
end)
throwButton.Position = UDim2.new(1, -142, 1, -60)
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

local function findStation(ownerUserId, step)
    local character = player.Character
    local position = character and character:GetPivot().Position or Vector3.new(0, 0, 0)
    local best, bestDistance

    for _, station in ipairs(CollectionService:GetTagged("KitchenStation")) do
        if station:GetAttribute("OwnerUserId") == ownerUserId
            and station:GetAttribute("Step") == step then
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

-- Returns the hint and what to highlight.
local function getHint()
    local data = status.Bill

    if data then
        local target = data.Customer

        if data.Step ~= "Serve" then
            target = data.Step and findStation(data.OwnerUserId, data.Step)
        end

        return STEP_NAMES[data.Step] and "Go to the " .. STEP_NAMES[data.Step] .. "\n" .. data.Text or data.Text, target
    end

    local model = getWorkplace()

    if not model then
        return "Walk onto a free plot and hold E to claim it"
    end

    local owner = model:GetAttribute("OwnerUserId")

    if owner == player.UserId and model:GetAttribute("MenuSize") == 0 then
        return "Create your first dish: MANAGE > Menu"
    elseif model:GetAttribute("KitchenBills") > 0 then
        return "Take a bill", findBills(owner)
    elseif model:GetAttribute("WaitingOrders") > 0 then
        return "New order!\nPrint the bill at the cashier", findStation(owner, "Cashier")
    elseif not model:GetAttribute("IsOpen") then
        return (model:GetAttribute("Visitors") or 0) > 0 and "Closed. The last customers are still here"
            or owner == player.UserId and "Press OPEN to let customers in" or "The restaurant is closed"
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
            local offset = part.Position - position

            isUnder = isUnder or part.Name == "RoofPart" and offset.Y > 0
                and math.abs(offset.X) < part.Size.X / 2 and math.abs(offset.Z) < part.Size.Z / 2
        end

        for _, part in ipairs(parts) do
            part.LocalTransparencyModifier = isUnder and 1 or 0
        end
    end
end

local toastId = 0

local function showToast(text)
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

-- The skill check: press when the marker is in the green zone.
local slider = create("Frame", {
    Size = UDim2.new(0.8, 0, 0, 34),
    Position = UDim2.new(0.5, 0, 1, -140),
    AnchorPoint = Vector2.new(0.5, 0),
    BackgroundColor3 = BACKGROUND,
    Visible = false,
}, gui)
create("UISizeConstraint", { MaxSize = Vector2.new(420, 34) }, slider)
round(slider, 8)

local zone = create("Frame", {
    AnchorPoint = Vector2.new(0.5, 0),
    BackgroundColor3 = GREEN,
    BorderSizePixel = 0,
}, slider)
round(zone, 6)

local marker = create("Frame", {
    Size = UDim2.new(0, 6, 1, 12),
    AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BorderSizePixel = 0,
    ZIndex = 2,
}, slider)

local resultLabel = makeLabel({
    Size = UDim2.new(1, 0, 0, 34),
    Position = UDim2.fromOffset(0, -62),
    BackgroundTransparency = 1,
    TextStrokeTransparency = 0.3,
    TextSize = 26,
    Text = "",
}, slider)

local roundLabel = makeLabel({
    Size = UDim2.new(1, 0, 0, 22),
    Position = UDim2.fromOffset(0, -24),
    BackgroundTransparency = 1,
    TextStrokeTransparency = 0.3,
    TextSize = 16,
}, slider)

local resultAt = 0
local pressedFor -- the check that was already answered

local function useFocus()
    local now = Workspace:GetServerTimeNow()
    local from = focus:GetAttribute("CheckFrom")

    if from then
        if now < from or from == pressedFor then
            return
        end

        local isHit = SkillCheck.IsHit(
            from, focus:GetAttribute("CheckCenter"), focus:GetAttribute("SkillZone"), now
        )
        pressedFor = from
        resultAt = os.clock()
        resultLabel.Text = isHit and "PERFECT!" or "MISS"
        resultLabel.TextColor3 = isHit and GREEN or RED
    end

    event:FireServer("Use", now)
end

local useButton = makeButton("", UDim2.fromOffset(260, 60), ACCENT, gui, useFocus)
useButton.AnchorPoint = Vector2.new(0.5, 0)
useButton.Position = UDim2.new(0.5, 0, 1, -90)
useButton.TextSize = 20
useButton.Modal = true
useButton.Visible = false

local function updateSlider()
    local from = focus:GetAttribute("CheckFrom")
    slider.Visible = from ~= nil

    if focus:GetAttribute("Step") == "Prep" then
        useButton.Text = "CHOP  (click or E)"
    else
        useButton.Text = from and "NOW!  (click or E)"
            or focus:GetAttribute("IsReady") and "TAKE OFF  (click or E)" or "COOKING..."
    end

    if from then
        -- The marker stops where it was pressed until the next check starts.
        if from ~= pressedFor then
            marker.Position = UDim2.fromScale(SkillCheck.GetPosition(from, Workspace:GetServerTimeNow()), 0.5)
        end

        roundLabel.Text = "Round " .. focus:GetAttribute("CheckRound") .. " of " .. focus:GetAttribute("CheckRounds")
        zone.Size = UDim2.fromScale(focus:GetAttribute("SkillZone"), 1)
        zone.Position = UDim2.fromScale(focus:GetAttribute("CheckCenter"), 0)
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

local function endFocus()
    if focus then
        setCloseUp(false)
        focus = nil
        useButton.Visible = false
        slider.Visible = false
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
    setCloseUp(true)
    useButton.Visible = true

    local camera = Workspace.CurrentCamera
    local target = station.Position
    camera.CameraType = Enum.CameraType.Scriptable
    TweenService:Create(camera, TweenInfo.new(0.35), {
        CFrame = CFrame.lookAt((station.CFrame * CFrame.new(0, 5.2, -3.4)).Position, target),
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
    if focus and not handled and (input.UserInputType == Enum.UserInputType.MouseButton1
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
            local isDone = status.Bill and status.Bill.Step ~= focus:GetAttribute("Step")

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

        if window.Visible and openWindow == "Fridge" then
            -- Close by itself when everything on the bill is taken.
            if data.Bill and data.Bill.Step ~= "Storage" then
                closeWindow()
            else
                showFridge()
            end
        end
    elseif kind == "OpenFridge" then
        showFridge()
    elseif kind == "OpenBills" then
        showBills(data)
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
                or openWindow == "Bills" and findBills(owner))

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
