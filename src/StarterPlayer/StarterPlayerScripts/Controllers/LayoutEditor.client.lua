
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Money = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Money"))
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local FurnitureCatalog = require(Shared:WaitForChild("FurnitureCatalog"))
local Photo = require(Shared:WaitForChild("Photo"))
local LayoutRules = require(Shared:WaitForChild("LayoutRules"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("RestaurantManagementFunction")

local MAX_FLOORS = 200 -- one drag

local BACKGROUND = Color3.fromRGB(45, 35, 75)
local PANEL = Color3.fromRGB(88, 74, 138)
local ACCENT = Color3.fromRGB(255, 196, 61)
local TEXT = Color3.fromRGB(255, 255, 255)
local GREEN = Color3.fromRGB(84, 214, 134)
local RED = Color3.fromRGB(255, 120, 112)

local editing = false
local busy = false
local restaurant -- data from the server
local model
local localParts -- grid lines and ghost
local ghost, arrow

-- What the ghost shows: { Id, X, Z, R, Uid }. Uid is set when moving placed furniture.
local selection

-- "Furniture", "Floors", "Roofs" or "Walls"
local tab = "Furniture"
local floorBrush = "Oak" -- nil removes
local roofBrush = "Slate" -- nil removes
local wallBrush = "Wall" -- nil removes
local paperBrush = "Cream"
local storey = 1 -- the one being edited
local dragFrom, dragTo -- grid points { X, Z } while building floors or walls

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

local openButton = makeButton("🔨 BUILD [B]", UDim2.fromOffset(150, 44),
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
    Size = UDim2.new(1, 0, 0, 224),
    Position = UDim2.new(0, 0, 1, -224),
    BackgroundColor3 = BACKGROUND,
    BorderSizePixel = 0,
    Active = true, -- clicks on the panel do not reach the grid
    Visible = false,
}, gui)

local function makeRow(y)
    local row = create("Frame", {
        Size = UDim2.new(1, -20, 0, 38),
        Position = UDim2.fromOffset(10, y),
        BackgroundTransparency = 1,
    }, panel)
    create("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        Padding = UDim.new(0, 8),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, row)

    return row
end

local tabRow = makeRow(6)
local tools = makeRow(50)

local TOOL_SIZE = UDim2.new(0.2, -7, 1, 0)
local placeButton = makeButton("PLACE", TOOL_SIZE, UDim2.new(), GREEN, tools)
local rotateButton = makeButton("ROTATE (R)", TOOL_SIZE, UDim2.new(), ACCENT, tools)
local cancelButton = makeButton("CANCEL", TOOL_SIZE, UDim2.new(), PANEL, tools)
local sellButton = makeButton("SELL", TOOL_SIZE, UDim2.new(), RED, tools)

local shop = create("ScrollingFrame", {
    Size = UDim2.new(1, -20, 0, 122),
    Position = UDim2.fromOffset(10, 96),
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
    elseif tab == "Floors" then
        status.Text = "Wallet " .. Money(restaurant.PlayerCash) .. "  •  Drag over the ground to "
            .. (floorBrush and "lay " .. BuildCatalog.Get("Floors", floorBrush).Name:lower() or "remove the floor")
    elseif tab == "Roofs" then
        status.Text = "Wallet " .. Money(restaurant.PlayerCash) .. "  •  Drag to "
            .. (roofBrush and "lay a " .. BuildCatalog.Get("Roofs", roofBrush).Name:lower() or "remove the roof")
            .. ". You see it when you are done."
    elseif tab == "Walls" then
        status.Text = "Wallet " .. Money(restaurant.PlayerCash) .. "  •  Drag along the grid lines to "
            .. (wallBrush and "build: " .. BuildCatalog.Get("Walls", wallBrush).Name:lower() .. ", "
                .. BuildCatalog.Get("Papers", paperBrush).Name:lower() or "remove walls")
            .. ". Closed rooms get a roof."
    elseif not selection then
        status.Text = "Wallet " .. Money(restaurant.PlayerCash)
            .. "  •  Pick something to buy, or click furniture to move it"
    else
        local item = FurnitureCatalog.Get(selection.Id)
        status.Text = item.Name .. (selection.Uid
            and "  •  Click a new spot, or sell it for " .. Money(math.floor(item.Price / 2))
            or "  •  " .. Money(item.Price) .. "  •  Click a spot to place it")
    end
end

local function getProblem()
    local allowed, problem = LayoutRules.CanPlace(
        restaurant.Building, selection.Id, selection.X, selection.Z, selection.R, selection.Uid
    )

    if not allowed then
        return problem
    end
end

local function getFloor()
    return model:GetAttribute("Center") + Vector3.new(
        0, LayoutRules.FLOOR_HEIGHT + (storey - 1) * LayoutRules.STOREY_HEIGHT, 0
    )
end

-- The first and last Z of the lot on this storey
local function getZRange()
    local _, _, rows = LayoutRules.GetLot(restaurant.Building.Level)
    local base = (storey - 1) * LayoutRules.STOREY_STEP

    return base + 1, base + rows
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
    local minX, maxX = LayoutRules.GetLot(restaurant.Building.Level)
    local minZ, maxZ = getZRange()

    selection.X = math.clamp(math.floor(cellX - width / 2 + 0.5) + 1, minX, maxX - width + 1)
    selection.Z = math.clamp(math.floor(cellZ - depth / 2 + 0.5) + 1, minZ, maxZ - depth + 1)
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
        (point.Z - floor.Z) / LayoutRules.CELL + LayoutRules.ROWS / 2 + (storey - 1) * LayoutRules.STOREY_STEP
end

local setRoofHidden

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

    -- The server may have redrawn the roof.
    task.delay(0.2, function()
        if editing then
            setRoofHidden(true)
        end
    end)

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
        local _, maxX = LayoutRules.GetLot(restaurant.Building.Level)
        local _, maxZ = getZRange()
        selection.X = math.min(selection.X, maxX - width + 1)
        selection.Z = math.min(selection.Z, maxZ - depth + 1)
        updateGhost()
    end
end

local function selectPlaced(cellX, cellZ)
    local uid = LayoutRules.GetUidAt(
        restaurant.Building, math.floor(cellX) + 1, math.floor(cellZ) + 1
    )

    for _, entry in ipairs(restaurant.Building.Furniture) do
        if entry.Uid == uid and LayoutRules.SplitZ(entry.Z) ~= storey then
            showHelp("Move the stairs from the floor below")
            return
        elseif entry.Uid == uid then
            select({ Uid = uid, Id = entry.Id, X = entry.X, Z = entry.Z, R = entry.R })
            return
        end
    end
end

-- Hides the roof and everything above the storey being edited. Parts are redrawn after
-- changes, so this runs again each time.
setRoofHidden = function(hidden)
    for _, name in ipairs({ "Floors", "Walls", "Roof", "Furniture" }) do
        local folder = model:FindFirstChild(name)

        for _, child in ipairs(folder and folder:GetChildren() or {}) do
            local childStorey = child:GetAttribute("Storey")
            local isHidden = hidden and (childStorey > storey or name == "Roof" and childStorey == storey)
            local parts = child:GetDescendants()
            table.insert(parts, child)

            for _, part in ipairs(parts) do
                if part:IsA("BasePart") then
                    part.LocalTransparencyModifier = isHidden and 1 or 0
                elseif part:IsA("SurfaceGui") then
                    part.Enabled = not isHidden
                end
            end
        end
    end
end

---------------------------------------------------------------- floors and walls

local function getDragCells()
    local minX, maxX = LayoutRules.GetLot(restaurant.Building.Level)
    local minZ, maxZ = getZRange()
    local fromX = math.clamp(math.floor(math.min(dragFrom.X, dragTo.X)) + 1, minX, maxX)
    local toX = math.clamp(math.floor(math.max(dragFrom.X, dragTo.X)) + 1, minX, maxX)
    local fromZ = math.clamp(math.floor(math.min(dragFrom.Z, dragTo.Z)) + 1, minZ, maxZ)
    local toZ = math.clamp(math.floor(math.max(dragFrom.Z, dragTo.Z)) + 1, minZ, maxZ)
    local cells = {}

    for x = fromX, toX do
        for z = fromZ, toZ do
            if #cells < MAX_FLOORS then
                table.insert(cells, { X = x, Z = z })
            end
        end
    end

    return cells
end

-- A straight line of cell edges, along the longer side of the drag. A click without a
-- drag takes the edge closest to the pointer.
local function getDragEdges()
    local lengthX, lengthZ = math.abs(dragTo.X - dragFrom.X), math.abs(dragTo.Z - dragFrom.Z)
    local alongX = lengthX >= lengthZ

    if math.max(lengthX, lengthZ) < 0.6 then
        alongX = math.abs(dragFrom.Z - math.floor(dragFrom.Z + 0.5))
            <= math.abs(dragFrom.X - math.floor(dragFrom.X + 0.5))
    end

    local first = alongX and math.min(dragFrom.X, dragTo.X) or math.min(dragFrom.Z, dragTo.Z)
    local last = alongX and math.max(dragFrom.X, dragTo.X) or math.max(dragFrom.Z, dragTo.Z)
    local line = math.floor((alongX and dragFrom.Z or dragFrom.X) + 0.5) + 1
    local firstCell, lastCell = math.floor(first) + 1, math.floor(last) + 1

    -- One tile is too narrow for a player.
    if wallBrush == "Door" then
        lastCell = math.max(lastCell, firstCell + 1)
    end

    local occupied = LayoutRules.GetOccupied(restaurant.Building)
    local edges = {}

    for cell = firstCell, lastCell do
        local edge = alongX and { X = cell, Z = line, Side = "N" } or { X = line, Z = cell, Side = "W" }

        if LayoutRules.CanBuildWall(restaurant.Building, edge.X, edge.Z, edge.Side, wallBrush, occupied) then
            table.insert(edges, edge)
        end
    end

    return edges
end

local previews = {}

local function clearPreview()
    for _, part in ipairs(previews) do
        part:Destroy()
    end

    previews = {}
end

local makeLocalPart

local function showPreview()
    clearPreview()

    if not dragFrom then
        return
    end

    local floor = getFloor()

    if tab ~= "Walls" then
        local brush = tab == "Roofs" and roofBrush or tab == "Floors" and floorBrush

        for _, cell in ipairs(getDragCells()) do
            local x, z = LayoutRules.GetCellCenter(cell.X, cell.Z)
            table.insert(previews, makeLocalPart({
                Size = Vector3.new(LayoutRules.CELL - 0.1, 0.1, LayoutRules.CELL - 0.1),
                Position = floor + Vector3.new(x, 0.1, z),
                Color = brush and GREEN or RED,
                Transparency = 0.4,
            }))
        end
    else
        for _, edge in ipairs(getDragEdges()) do
            local x, z = LayoutRules.GetCellCenter(edge.X, edge.Z)
            local isFront = edge.Side == "N"
            table.insert(previews, makeLocalPart({
                Size = isFront and Vector3.new(LayoutRules.CELL, 4, 0.5) or Vector3.new(0.5, 4, LayoutRules.CELL),
                Position = floor + Vector3.new(
                    isFront and x or x - LayoutRules.CELL / 2, 2, isFront and z - LayoutRules.CELL / 2 or z
                ),
                Color = wallBrush and GREEN or RED,
                Transparency = 0.3,
            }))
        end
    end
end

local function finishDrag()
    if not dragFrom then
        return
    end

    local cells = tab ~= "Walls" and getDragCells()
    local edges = tab == "Walls" and getDragEdges()
    dragFrom, dragTo = nil, nil
    clearPreview()

    local success

    if cells then
        success = tab == "Roofs" and request("BuildRoof", { Cells = cells, Id = roofBrush })
            or tab == "Floors" and request("BuildFloor", { Cells = cells, Id = floorBrush })
    elseif edges and #edges > 0 then
        success = request("BuildWalls", { Edges = edges, Kind = wallBrush, Paper = paperBrush })
    end

    if success then
        showHelp()
    end
end

local function stopEditing()
    editing = false
    player:SetAttribute("Editing", nil)
    selection = nil
    dragFrom, dragTo = nil, nil
    previews = {}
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

makeLocalPart = function(properties)
    properties.Anchored = true
    properties.CanCollide = false
    properties.CanTouch = false
    properties.CanQuery = false
    properties.CastShadow = false

    return create("Part", properties, localParts)
end

-- Middle of the lot, its width and its depth in studs
local function getLotArea()
    local minX, maxX, maxZ = LayoutRules.GetLot(restaurant.Building.Level)
    local fromX, fromZ = LayoutRules.GetCellCenter(minX, 1)
    local toX, toZ = LayoutRules.GetCellCenter(maxX, maxZ)

    return getFloor() + Vector3.new((fromX + toX) / 2, 0, (fromZ + toZ) / 2),
        toX - fromX + LayoutRules.CELL, toZ - fromZ + LayoutRules.CELL
end

local function drawGrid()
    local middle, width, depth = getLotArea()
    middle = middle + Vector3.new(0, 0.06, 0)

    for x = 0, width, LayoutRules.CELL do
        makeLocalPart({
            Size = Vector3.new(0.08, 0.05, depth),
            Position = middle + Vector3.new(x - width / 2, 0, 0),
            Color = TEXT,
            Transparency = 0.5,
        })
    end

    for z = 0, depth, LayoutRules.CELL do
        makeLocalPart({
            Size = Vector3.new(width, 0.05, 0.08),
            Position = middle + Vector3.new(0, 0, z - depth / 2),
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

local showTab

-- Redraws the grid and moves the camera to this storey.
local function showStorey(newStorey)
    storey = newStorey
    selection = nil
    dragFrom, dragTo = nil, nil
    previews = {}

    if localParts then
        localParts:Destroy()
    end

    localParts = create("Folder", { Name = "LayoutEditor" }, Workspace)
    drawGrid()
    ghost = makeLocalPart({ Material = Enum.Material.SmoothPlastic })
    arrow = makeLocalPart({ Size = Vector3.new(0.6, 0.3, 1.6), Color = ACCENT, Material = Enum.Material.Neon })
    setRoofHidden(true)

    local camera = Workspace.CurrentCamera
    camera.CameraType = Enum.CameraType.Scriptable

    -- Far enough to see the whole lot above the panel.
    local middle, width, depth = getLotArea()
    local distance = math.max(width, depth) * 0.95 + 8
    camera.CFrame = CFrame.lookAt(
        middle + Vector3.new(0, distance, -distance * 0.5), middle + Vector3.new(0, 0, -depth * 0.12)
    )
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
    player:SetAttribute("Editing", true)
    showStorey(1)
    openButton.Visible = false
    panel.Visible = true
    status.Visible = true
    ProximityPromptService.Enabled = false

    showTab("Furniture")
end

local function clearShop()
    for _, child in ipairs(shop:GetChildren()) do
        if child:IsA("TextButton") then
            child:Destroy()
        end
    end
end

-- model is for the picture, or nil.
local function addShopButton(text, color, callback, itemModel)
    local button = makeButton(text, UDim2.fromOffset(124, 112), UDim2.new(), color, shop)
    button.Activated:Connect(callback)

    if itemModel then
        button.TextYAlignment = Enum.TextYAlignment.Bottom
        button.TextSize = 13
        Photo(button, itemModel:Clone(), UDim2.new(1, -8, 1, -38), UDim2.fromOffset(4, 2))
    end
end

local function toColor(rgb)
    return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

showTab = function(name)
    tab = name
    dragFrom, dragTo = nil, nil
    clearPreview()
    clearShop()
    select(nil)

    if name == "Furniture" then
        local pictures = ReplicatedStorage:WaitForChild("FurnitureModels")

        for _, item in ipairs(FurnitureCatalog.All) do
            if (item.Level or 1) <= restaurant.Building.Level then
                addShopButton(item.Name .. "\n" .. Money(item.Price), PANEL, function()
                    local minZ, maxZ = getZRange()
                    select({ Id = item.Id, X = 1, Z = minZ, R = 0 })
                    moveGhost(LayoutRules.COLUMNS / 2, (minZ + maxZ) / 2)
                end, pictures:FindFirstChild(item.Id))
            end
        end
    elseif name == "Floors" then
        addShopButton("REMOVE", RED, function()
            floorBrush = nil
            showHelp()
        end)

        for _, floor in ipairs(BuildCatalog.Floors) do
            addShopButton(floor.Name .. "\n" .. Money(floor.Price), toColor(floor.Color), function()
                floorBrush = floor.Id
                showHelp()
            end)
        end
    elseif name == "Roofs" then
        addShopButton("REMOVE", RED, function()
            roofBrush = nil
            showHelp()
        end)

        for _, roof in ipairs(BuildCatalog.Roofs) do
            addShopButton(roof.Name .. "\n" .. Money(roof.Price), toColor(roof.Color), function()
                roofBrush = roof.Id
                showHelp()
            end)
        end
    else
        addShopButton("REMOVE", RED, function()
            wallBrush = nil
            showHelp()
        end)

        for _, wall in ipairs(BuildCatalog.Walls) do
            addShopButton(wall.Name .. "\n" .. Money(wall.Price), ACCENT, function()
                wallBrush = wall.Id
                showHelp()
            end)
        end

        for _, paper in ipairs(BuildCatalog.Papers) do
            addShopButton(paper.Name, toColor(paper.Color), function()
                paperBrush = paper.Id
                wallBrush = wallBrush or "Wall"
                showHelp()
            end)
        end
    end
end

local TAB_SIZE = UDim2.new(1 / 6, -7, 1, 0)

for _, entry in ipairs({ { "FURNITURE", "Furniture" }, { "FLOOR", "Floors" }, { "WALLS", "Walls" }, { "ROOF", "Roofs" } }) do
    makeButton(entry[1], TAB_SIZE, UDim2.new(), PANEL, tabRow).Activated:Connect(function()
        showTab(entry[2])
    end)
end

local storeyButton = makeButton("LEVEL 1", TAB_SIZE, UDim2.new(), ACCENT, tabRow)
storeyButton.Activated:Connect(function()
    if restaurant.Building.Storeys == 1 then
        showHelp("Buy a second floor in MANAGE > Settings")
        return
    end

    showStorey(storey % restaurant.Building.Storeys + 1)
    storeyButton.Text = "LEVEL " .. storey
    showTab(tab)
end)

local doneButton = makeButton("DONE", TAB_SIZE, UDim2.new(), GREEN, tabRow)
doneButton.Modal = true -- frees the mouse in first person

local function open()
    startEditing()
    storeyButton.Text = "LEVEL 1"
end

openButton.Activated:Connect(open)
UserInputService.InputBegan:Connect(function(input, handled)
    if input.KeyCode == Enum.KeyCode.B and not handled and not editing then
        open()
    end
end)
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
    local isMouse = input.UserInputType == Enum.UserInputType.MouseMovement

    if not editing or busy or not (isMouse or input.UserInputType == Enum.UserInputType.Touch) then
        return
    end

    local x, z = getGridPoint(input.Position)

    if not x then
        return
    end

    if dragFrom then
        dragTo = { X = x, Z = z }
        showPreview()
    elseif selection and not handled and isMouse then
        moveGhost(x, z)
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

    if tab ~= "Furniture" then
        dragFrom = { X = x, Z = z }
        dragTo = dragFrom
        showPreview()
    elseif not selection then
        selectPlaced(x, z)
    else
        moveGhost(x, z)

        -- On touch there is no hover, so a tap only moves the ghost and PLACE confirms.
        if isMouse then
            place()
        end
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if editing and (input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch) then
        finishDrag()
    end
end)
