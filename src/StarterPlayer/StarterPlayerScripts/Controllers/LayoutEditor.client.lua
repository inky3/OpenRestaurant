
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FurnitureCatalog = require(Shared:WaitForChild("FurnitureCatalog"))
local LayoutRules = require(Shared:WaitForChild("LayoutRules"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("RestaurantManagementFunction")

local CAMERA_OFFSET = Vector3.new(0, 50, -24)

local BACKGROUND = Color3.fromRGB(28, 27, 25)
local PANEL = Color3.fromRGB(62, 58, 52)
local ACCENT = Color3.fromRGB(190, 145, 91)
local TEXT = Color3.fromRGB(242, 235, 221)
local GREEN = Color3.fromRGB(104, 166, 119)
local RED = Color3.fromRGB(190, 95, 85)

local editing = false
local busy = false
local restaurant -- data from the server
local model
local localParts -- grid lines and ghost
local ghost, arrow

-- What the ghost shows: { Id, X, Z, R, Uid }. Uid is set when moving placed furniture.
local selection

local function create(class, properties, parent)
    local object = Instance.new(class)

    for key, value in pairs(properties) do
        object[key] = value
    end

    object.Parent = parent
    return object
end

local gui = create("ScreenGui", {
    Name = "LayoutEditorUI",
    ResetOnSpawn = false,
}, player:WaitForChild("PlayerGui"))

local function makeButton(text, size, position, color, parent)
    local button = create("TextButton", {
        Size = size,
        Position = position,
        BackgroundColor3 = color,
        Text = text,
        TextColor3 = color == PANEL and TEXT or BACKGROUND,
        TextSize = 14,
        TextWrapped = true,
        Font = Enum.Font.GothamBold,
    }, parent)
    create("UICorner", { CornerRadius = UDim.new(0, 8) }, button)

    return button
end

local openButton = makeButton("EDIT LAYOUT", UDim2.fromOffset(150, 44),
    UDim2.new(0, 184, 1, -68), ACCENT, gui)

local status = create("TextLabel", {
    Size = UDim2.new(1, -40, 0, 48),
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 8),
    BackgroundColor3 = BACKGROUND,
    TextColor3 = TEXT,
    TextSize = 15,
    TextWrapped = true,
    Font = Enum.Font.GothamBold,
    Visible = false,
}, gui)
create("UISizeConstraint", { MaxSize = Vector2.new(560, 48) }, status)
create("UICorner", { CornerRadius = UDim.new(0, 8) }, status)

local panel = create("Frame", {
    Size = UDim2.new(1, 0, 0, 132),
    Position = UDim2.new(0, 0, 1, -132),
    BackgroundColor3 = BACKGROUND,
    BorderSizePixel = 0,
    Active = true, -- clicks on the panel do not reach the grid
    Visible = false,
}, gui)

local tools = create("Frame", {
    Size = UDim2.new(1, -20, 0, 44),
    Position = UDim2.fromOffset(10, 8),
    BackgroundTransparency = 1,
}, panel)
create("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 8),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, tools)

local TOOL_SIZE = UDim2.new(0.2, -7, 1, 0)
local placeButton = makeButton("PLACE", TOOL_SIZE, UDim2.new(), GREEN, tools)
local rotateButton = makeButton("ROTATE (R)", TOOL_SIZE, UDim2.new(), ACCENT, tools)
local cancelButton = makeButton("CANCEL", TOOL_SIZE, UDim2.new(), PANEL, tools)
local sellButton = makeButton("SELL", TOOL_SIZE, UDim2.new(), RED, tools)
local doneButton = makeButton("DONE", TOOL_SIZE, UDim2.new(), ACCENT, tools)

local shop = create("ScrollingFrame", {
    Size = UDim2.new(1, -20, 0, 68),
    Position = UDim2.fromOffset(10, 58),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 5,
    ScrollingDirection = Enum.ScrollingDirection.X,
    CanvasSize = UDim2.new(),
    AutomaticCanvasSize = Enum.AutomaticSize.X,
}, panel)
create("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 8),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, shop)

local function showHelp(problem)
    status.TextColor3 = problem and RED or TEXT

    if problem then
        status.Text = problem
    elseif not selection then
        status.Text = "Wallet ฿" .. restaurant.PlayerCash
            .. "  •  Pick something to buy, or click furniture to move it"
    else
        local item = FurnitureCatalog.Get(selection.Id)
        status.Text = item.Name .. (selection.Uid
            and "  •  Click a new spot, or sell it for ฿" .. math.floor(item.Price / 2)
            or "  •  ฿" .. item.Price .. "  •  Click a spot to place it")
    end
end

local function getProblem()
    local allowed, problem = LayoutRules.CanPlace(
        restaurant.Layout, selection.Id, selection.X, selection.Z, selection.R, selection.Uid
    )

    if not allowed then
        return problem
    end
end

local function getFloor()
    return model:GetAttribute("Center") + Vector3.new(0, LayoutRules.FLOOR_HEIGHT, 0)
end

local function updateGhost()
    local visible = selection ~= nil

    placeButton.Visible = visible
    rotateButton.Visible = visible
    cancelButton.Visible = visible
    sellButton.Visible = visible and selection.Uid ~= nil
    ghost.Transparency = visible and 0.55 or 1
    arrow.Transparency = visible and 0 or 1

    if not visible then
        return
    end

    local width, depth = LayoutRules.GetFootprint(selection.Id, selection.R)
    local x, z = LayoutRules.GetCenter(selection.Id, selection.X, selection.Z, selection.R)
    local center = getFloor() + Vector3.new(x, 0, z)
    local color = getProblem() and RED or GREEN

    ghost.Size = Vector3.new(width * LayoutRules.CELL, 4, depth * LayoutRules.CELL)
    ghost.CFrame = CFrame.new(center + Vector3.new(0, 2, 0))
    ghost.Color = color

    -- The arrow shows which way the front faces.
    local size = FurnitureCatalog.Get(selection.Id).Size
    arrow.CFrame = CFrame.new(center + Vector3.new(0, 4.1, 0))
        * CFrame.Angles(0, math.rad(selection.R * 90), 0)
        * CFrame.new(0, 0, -size[2] * LayoutRules.CELL / 2)
end

local function select(newSelection)
    selection = newSelection
    updateGhost()
    showHelp()
end

-- Keeps the ghost's middle under the pointer and inside the grid.
local function moveGhost(cellX, cellZ)
    local width, depth = LayoutRules.GetFootprint(selection.Id, selection.R)

    selection.X = math.clamp(
        math.floor(cellX - width / 2 + 0.5) + 1, 1, LayoutRules.COLUMNS - width + 1
    )
    selection.Z = math.clamp(
        math.floor(cellZ - depth / 2 + 0.5) + 1, 1, LayoutRules.ROWS - depth + 1
    )
    updateGhost()
end

-- Grid position under a screen point, counted in cells from the front corner.
local function getGridPoint(position)
    local ray = Workspace.CurrentCamera:ScreenPointToRay(position.X, position.Y)
    local floor = getFloor()

    if ray.Direction.Y >= 0 then
        return nil
    end

    local point = ray.Origin + ray.Direction * ((floor.Y - ray.Origin.Y) / ray.Direction.Y)

    return (point.X - floor.X) / LayoutRules.CELL + LayoutRules.COLUMNS / 2,
        (point.Z - floor.Z) / LayoutRules.CELL + LayoutRules.ROWS / 2
end

local function request(action, data)
    if busy then
        return false
    end

    busy = true
    data.RestaurantId = restaurant.RestaurantId

    local called, success, result = pcall(function()
        return remote:InvokeServer(action, data)
    end)

    busy = false

    if not called or not success then
        showHelp(called and tostring(result) or "Connection error")
        return false
    end

    restaurant = result[1]
    return true
end

local function place()
    if not selection then
        return
    end

    local problem = getProblem()

    if problem then
        showHelp(problem)
        return
    end

    local current = selection

    if current.Uid then
        if request("MoveFurniture", {
            Uid = current.Uid, X = current.X, Z = current.Z, R = current.R,
        }) then
            select(nil)
        end
    elseif request("PlaceFurniture", {
        Id = current.Id, X = current.X, Z = current.Z, R = current.R,
    }) then
        -- Keep the item selected, so several can be placed in a row.
        select(current)
    end
end

local function rotate()
    if selection then
        selection.R = (selection.R + 1) % 4

        local width, depth = LayoutRules.GetFootprint(selection.Id, selection.R)
        selection.X = math.min(selection.X, LayoutRules.COLUMNS - width + 1)
        selection.Z = math.min(selection.Z, LayoutRules.ROWS - depth + 1)
        updateGhost()
    end
end

local function selectPlaced(cellX, cellZ)
    local uid = LayoutRules.GetUidAt(
        restaurant.Layout, math.floor(cellX) + 1, math.floor(cellZ) + 1
    )

    for _, entry in ipairs(restaurant.Layout) do
        if entry.Uid == uid then
            select({ Uid = uid, Id = entry.Id, X = entry.X, Z = entry.Z, R = entry.R })
            return
        end
    end
end

local function setRoofHidden(hidden)
    for _, part in ipairs(model:GetChildren()) do
        if part:IsA("BasePart") and (part.Name:match("^Roof") or part.Name:match("^Ceiling")) then
            part.LocalTransparencyModifier = hidden and 1 or 0
        end
    end
end

local function stopEditing()
    editing = false
    selection = nil
    localParts:Destroy()
    panel.Visible = false
    status.Visible = false
    openButton.Visible = true
    ProximityPromptService.Enabled = true
    Workspace.CurrentCamera.CameraType = Enum.CameraType.Custom

    if model.Parent then
        setRoofHidden(false)
    end
end

local function makeLocalPart(properties)
    properties.Anchored = true
    properties.CanCollide = false
    properties.CanTouch = false
    properties.CanQuery = false
    properties.CastShadow = false

    return create("Part", properties, localParts)
end

local function drawGrid()
    local width = LayoutRules.COLUMNS * LayoutRules.CELL
    local depth = LayoutRules.ROWS * LayoutRules.CELL
    local floor = getFloor() + Vector3.new(0, 0.05, 0)

    for column = 0, LayoutRules.COLUMNS do
        makeLocalPart({
            Size = Vector3.new(0.08, 0.05, depth),
            Position = floor + Vector3.new(column * LayoutRules.CELL - width / 2, 0, 0),
            Color = TEXT,
            Transparency = 0.5,
        })
    end

    for row = 0, LayoutRules.ROWS do
        makeLocalPart({
            Size = Vector3.new(width, 0.05, 0.08),
            Position = floor + Vector3.new(0, 0, row * LayoutRules.CELL - depth / 2),
            Color = TEXT,
            Transparency = 0.5,
        })
    end
end

local function showMessageBriefly(text)
    status.Text = text
    status.TextColor3 = RED
    status.Visible = true

    task.delay(3, function()
        if not editing then
            status.Visible = false
        end
    end)
end

local function startEditing()
    if editing or busy then
        return
    end

    busy = true
    local called, success, result = pcall(function()
        return remote:InvokeServer("GetData")
    end)
    busy = false

    restaurant = called and success and result[1]
    model = Workspace:WaitForChild("Restaurants"):FindFirstChild("Restaurant_" .. player.UserId)

    if not restaurant or not model then
        showMessageBriefly("Claim a plot first")
        return
    end

    if restaurant.IsOpen then
        showMessageBriefly("Close your restaurant first: MANAGE > Settings")
        return
    end

    editing = true
    localParts = create("Folder", { Name = "LayoutEditor" }, Workspace)
    drawGrid()
    ghost = makeLocalPart({ Material = Enum.Material.SmoothPlastic })
    arrow = makeLocalPart({ Size = Vector3.new(0.6, 0.3, 1.6), Color = ACCENT, Material = Enum.Material.Neon })

    setRoofHidden(true)
    openButton.Visible = false
    panel.Visible = true
    status.Visible = true
    ProximityPromptService.Enabled = false

    local camera = Workspace.CurrentCamera
    camera.CameraType = Enum.CameraType.Scriptable
    camera.CFrame = CFrame.lookAt(getFloor() + CAMERA_OFFSET, getFloor() + Vector3.new(0, 0, -3))

    select(nil)
end

for _, item in ipairs(FurnitureCatalog.All) do
    local button = makeButton(item.Name .. "\n฿" .. item.Price,
        UDim2.fromOffset(120, 58), UDim2.new(), PANEL, shop)

    button.Activated:Connect(function()
        select({ Id = item.Id, X = 1, Z = 1, R = 0 })
        moveGhost(LayoutRules.COLUMNS / 2, LayoutRules.ROWS / 2)
    end)
end

openButton.Activated:Connect(startEditing)
doneButton.Activated:Connect(stopEditing)
placeButton.Activated:Connect(place)
rotateButton.Activated:Connect(rotate)
cancelButton.Activated:Connect(function()
    select(nil)
end)
sellButton.Activated:Connect(function()
    if selection and selection.Uid and request("SellFurniture", { Uid = selection.Uid }) then
        select(nil)
    end
end)

UserInputService.InputChanged:Connect(function(input, handled)
    if editing and selection and not handled and not busy
        and input.UserInputType == Enum.UserInputType.MouseMovement then
        local x, z = getGridPoint(input.Position)

        if x then
            moveGhost(x, z)
        end
    end
end)

UserInputService.InputBegan:Connect(function(input, handled)
    if not editing or handled or busy then
        return
    end

    if input.KeyCode == Enum.KeyCode.R then
        rotate()
        return
    end

    local isMouse = input.UserInputType == Enum.UserInputType.MouseButton1

    if not isMouse and input.UserInputType ~= Enum.UserInputType.Touch then
        return
    end

    local x, z = getGridPoint(input.Position)

    if not x then
        return
    end

    if not selection then
        selectPlaced(x, z)
    else
        moveGhost(x, z)

        -- On touch there is no hover, so a tap only moves the ghost and PLACE confirms.
        if isMouse then
            place()
        end
    end
end)
