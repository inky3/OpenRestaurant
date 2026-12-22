
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local event = ReplicatedStorage:WaitForChild("KitchenEvent")

local ACTION = "KitchenMinigame"
local TOAST_SECONDS = 4

local BACKGROUND = Color3.fromRGB(28, 27, 25)
local PANEL = Color3.fromRGB(62, 58, 52)
local ACCENT = Color3.fromRGB(190, 145, 91)
local TEXT = Color3.fromRGB(242, 235, 221)
local GREEN = Color3.fromRGB(104, 166, 119)
local RED = Color3.fromRGB(190, 95, 85)

local function create(class, properties, parent)
    local object = Instance.new(class)

    for key, value in pairs(properties) do
        object[key] = value
    end

    object.Parent = parent
    return object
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
        AnchorPoint = Vector2.new(0.5, 0),
    }, parent)

    for key, value in pairs(properties) do
        label[key] = value
    end

    create("UICorner", { CornerRadius = UDim.new(0, 8) }, label)
    return label
end

local ticket = makeLabel({
    Size = UDim2.fromOffset(300, 52),
    Position = UDim2.new(0.5, 0, 0, 8),
    Visible = false,
}, gui)

local toastLabel = makeLabel({
    Size = UDim2.fromOffset(340, 44),
    Position = UDim2.new(0.5, 0, 0, 68),
    BackgroundColor3 = ACCENT,
    TextColor3 = BACKGROUND,
    Visible = false,
}, gui)

local highlight

local panel = create("Frame", {
    Size = UDim2.fromOffset(340, 170),
    Position = UDim2.new(0.5, 0, 1, -190),
    AnchorPoint = Vector2.new(0.5, 0),
    BackgroundColor3 = BACKGROUND,
    Visible = false,
}, gui)
create("UICorner", { CornerRadius = UDim.new(0, 12) }, panel)

local title = makeLabel({
    Size = UDim2.new(1, -20, 0, 44),
    Position = UDim2.new(0.5, 0, 0, 6),
    BackgroundTransparency = 1,
}, panel)

local bar = create("Frame", {
    Size = UDim2.new(1, -40, 0, 26),
    Position = UDim2.fromOffset(20, 56),
    BackgroundColor3 = PANEL,
    BorderSizePixel = 0,
}, panel)

local zone = create("Frame", {
    AnchorPoint = Vector2.new(0.5, 0),
    BackgroundColor3 = GREEN,
    BorderSizePixel = 0,
}, bar)

local marker = create("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Size = UDim2.new(0, 6, 1, 12),
    BackgroundColor3 = TEXT,
    BorderSizePixel = 0,
}, bar)

local button = create("TextButton", {
    Size = UDim2.new(1, -40, 0, 58),
    Position = UDim2.fromOffset(20, 98),
    BackgroundColor3 = ACCENT,
    TextColor3 = BACKGROUND,
    TextSize = 18,
    Font = Enum.Font.GothamBold,
    AutoButtonColor = false,
}, panel)
create("UICorner", { CornerRadius = UDim.new(0, 8) }, button)

local presses = 0
local holding = false
local currentToken

local function press()
    presses += 1
    holding = true
end

button.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        press()
    end
end)

-- Listened to globally, so letting go outside the button also counts.
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        holding = false
    end
end)

local function setZone(center, width)
    zone.Position = UDim2.fromScale(center, 0)
    zone.Size = UDim2.fromScale(width, 1)
end

-- Both games return a score from 0 to 1, or nil if the order was cancelled.
local function playChop(info)
    local total = 0

    button.Text = "CHOP!  (tap or Space)"

    for index, name in ipairs(info.Items) do
        local center = 0.2 + math.random() * 0.6
        local width = 0.2
        local elapsed = 0
        local position = 0
        local seen = presses

        title.Text = string.format(
            "Chop %s  %d/%d\nStop the line in the green zone", name, index, #info.Items
        )
        setZone(center, width)

        while presses == seen do
            elapsed += RunService.RenderStepped:Wait()

            if currentToken ~= info.Token then
                return nil
            end

            -- Bounces 0 -> 1 -> 0
            position = 1 - math.abs(1 - (elapsed * 1.1) % 2)
            marker.Position = UDim2.fromScale(position, 0.5)
        end

        local miss = math.max(0, math.abs(position - center) - width / 2)
        local score = math.max(0, 1 - miss * 4)
        total += score

        marker.BackgroundColor3 = score == 1 and GREEN or RED
        task.wait(0.2)
        marker.BackgroundColor3 = TEXT
    end

    return total / #info.Items
end

local function playHeat(info)
    local heat, elapsed, good = 0, 0, 0
    local low = info.ZoneCenter - info.ZoneWidth / 2
    local high = info.ZoneCenter + info.ZoneWidth / 2

    button.Text = "HOLD FOR HEAT  (or Space)"
    setZone(info.ZoneCenter, info.ZoneWidth)

    while elapsed < info.Seconds do
        local delta = RunService.RenderStepped:Wait()

        if currentToken ~= info.Token then
            return nil
        end

        elapsed += delta
        heat = math.clamp(heat + (holding and 0.6 or -0.45) * delta, 0, 1)

        if heat >= low and heat <= high then
            good += delta
        elseif heat > high then
            good -= delta -- burning
        end

        marker.Position = UDim2.fromScale(heat, 0.5)
        marker.BackgroundColor3 = heat > high and RED or TEXT
        title.Text = string.format(
            "%s: keep the heat in the green zone\n%.0fs%s",
            info.Method,
            math.ceil(info.Seconds - elapsed),
            heat > high and "  BURNING!" or ""
        )
    end

    marker.BackgroundColor3 = TEXT

    -- 70% of the time in the zone is perfect, because heating up takes a while.
    return math.clamp(good / (info.Seconds * 0.7), 0, 1)
end

local function endMinigame()
    currentToken = nil
    holding = false
    panel.Visible = false
    ProximityPromptService.Enabled = true
    ContextActionService:UnbindAction(ACTION)
end

local function startMinigame(info)
    currentToken = info.Token
    holding = false
    marker.BackgroundColor3 = TEXT
    panel.Visible = true
    ProximityPromptService.Enabled = false

    -- High priority, so Space does not also jump.
    ContextActionService:BindActionAtPriority(ACTION, function(_, state)
        if state == Enum.UserInputState.Begin then
            press()
        elseif state == Enum.UserInputState.End then
            holding = false
        end

        return Enum.ContextActionResult.Sink
    end, false, 3000, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)

    local score

    if info.Kind == "Chop" then
        score = playChop(info)
    else
        score = playHeat(info)
    end

    if score and currentToken == info.Token then
        endMinigame()
        event:FireServer(info.Token, score)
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

local currentStatus

local function showStatus(status)
    if not status then
        endMinigame()
    end

    currentStatus = status

    if highlight then
        highlight:Destroy()
        highlight = nil
    end

    if status and status.Target then
        highlight = create("Highlight", {
            FillColor = ACCENT,
            FillTransparency = 0.6,
            OutlineColor = TEXT,
        }, status.Target)
    end

    if status then
        ticket.Text = status.Dish .. "\n➜ " .. status.Text
    end
end

event.OnClientEvent:Connect(function(kind, data)
    if kind == "Toast" then
        showToast(data)
    elseif kind == "Status" then
        showStatus(data)
    elseif kind == "Minigame" then
        startMinigame(data)
    end
end)

-- What to do next while no order is being cooked.
local function getHint()
    local restaurants = Workspace:FindFirstChild("Restaurants")
    local model = restaurants and restaurants:FindFirstChild("Restaurant_" .. player.UserId)

    if not model then
        return "Walk onto a free plot and hold E to claim it"
    elseif model:GetAttribute("MenuSize") == 0 then
        return "Create your first dish: MANAGE > Menu"
    elseif not model:GetAttribute("IsOpen") then
        return "Open for business: MANAGE > Settings"
    elseif model:GetAttribute("WaitingOrders") > 0 then
        return "Orders waiting: " .. model:GetAttribute("WaitingOrders") .. "\n➜ Take one at the fridge"
    end

    return "Waiting for customers..."
end

task.spawn(function()
    while true do
        if not currentStatus then
            ticket.Text = getHint()
        end

        -- The layout editor has its own text in the same place.
        ticket.Visible = Workspace.CurrentCamera.CameraType ~= Enum.CameraType.Scriptable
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
