-- Building: the menu in the middle of the screen shows everything there is. Choosing
-- something closes it, then it can be placed as often as the player likes, and CANCEL
-- brings the menu back for the next thing.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Money = require(Shared:WaitForChild("Money"))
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

-- The tabs of the menu. Category is the one in FurnitureCatalog.
local TABS = {
    { Name = "Kitchen", Icon = "🍳", Category = "Kitchen" },
    { Name = "Tables", Icon = "🍽", Category = "Dining" },
    { Name = "Decoration", Icon = "🌿", Category = "Decor" },
    { Name = "Floors", Icon = "🔲" },
    { Name = "Walls", Icon = "🧱" },
    { Name = "Roofs", Icon = "🏠" },
    { Name = "Bigger", Icon = "📐" },
}

-- What the Decoration tab can show, see Group in FurnitureCatalog
local GROUPS = { "All", "Lights", "Plants", "Chairs", "Japan", "More" }

local editing = false
local busy = false
local closedHere = false -- the restaurant was closed to build, so it opens again afterwards
local restaurant -- data from the server
local model
local localParts -- grid lines and ghost
local ghost, arrow, ghostItem

-- What the ghost shows: { Id, X, Z, R, Uid }. Uid is set when moving placed furniture.
local selection

-- What a click does: "New" places the selection, "Move" picks up furniture, and "Floors",
-- "Roofs" and "Walls" build with the brush. nil while the menu is open.
local mode
local openTab = TABS[1]
local openGroup = "All" -- of the decoration
local brush -- the id of a floor, roof or wall; nil removes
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
    DisplayOrder = 1,
}, player:WaitForChild("PlayerGui"))

local function round(object, radius)
    create("UICorner", { CornerRadius = UDim.new(0, radius) }, object)
end

local function makeButton(text, size, color, parent)
    local button = create("TextButton", {
        Size = size,
        BackgroundColor3 = color,
        Text = text,
        TextColor3 = (color == PANEL or color == BACKGROUND) and TEXT or BACKGROUND,
        TextSize = 16,
        TextWrapped = true,
        Font = Enum.Font.GothamBold,
    }, parent)
    round(button, 10)

    return button
end

local function makeLabel(text, size, position, area, parent)
    return create("TextLabel", {
        Size = area,
        Position = position,
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = TEXT,
        TextSize = size,
        TextWrapped = true,
        Font = Enum.Font.GothamBold,
    }, parent)
end

local openButton = makeButton("🔨 BUILD [B]", UDim2.fromOffset(150, 44), ACCENT, gui)
openButton.Position = UDim2.new(0, 184, 1, -68)

-- One sentence at the top: what to do now, or what went wrong
local status = makeLabel("", 17, UDim2.new(0.5, 0, 0, 8), UDim2.new(1, -40, 0, 52), gui)
status.AnchorPoint = Vector2.new(0.5, 0)
status.BackgroundTransparency = 0
status.BackgroundColor3 = BACKGROUND
status.Visible = false
create("UISizeConstraint", { MaxSize = Vector2.new(620, 52) }, status)
round(status, 10)

---------------------------------------------------------------- the menu

local menu = create("Frame", {
    Name = "BuildMenu",
    Size = UDim2.new(0.92, 0, 0.78, 0),
    Position = UDim2.fromScale(0.5, 0.53),
    AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = BACKGROUND,
    Active = true, -- clicks on the menu do not reach the grid
    Visible = false,
}, gui)
create("UISizeConstraint", { MaxSize = Vector2.new(940, 600) }, menu)
round(menu, 16)

local menuTitle = makeLabel("WHAT DO YOU WANT TO BUILD?", 22, UDim2.fromOffset(20, 10), UDim2.new(1, -260, 0, 36), menu)
menuTitle.TextXAlignment = Enum.TextXAlignment.Left
local walletLabel = makeLabel("", 19, UDim2.new(1, -230, 0, 10), UDim2.fromOffset(210, 36), menu)
walletLabel.TextXAlignment = Enum.TextXAlignment.Right
walletLabel.TextColor3 = ACCENT

local tabRow = create("Frame", {
    Size = UDim2.new(1, -32, 0, 44),
    Position = UDim2.fromOffset(16, 52),
    BackgroundTransparency = 1,
}, menu)
create("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 6),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, tabRow)

local note = makeLabel("", 14, UDim2.fromOffset(20, 98), UDim2.new(1, -40, 0, 38), menu)
note.TextXAlignment = Enum.TextXAlignment.Left
note.TextColor3 = Color3.fromRGB(206, 196, 236)

local groupRow = create("Frame", {
    Name = "Groups",
    Size = UDim2.new(1, -32, 0, 32),
    Position = UDim2.fromOffset(16, 138),
    BackgroundTransparency = 1,
}, menu)
create("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 6),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, groupRow)

local shop = create("ScrollingFrame", {
    Size = UDim2.new(1, -32, 1, -214),
    Position = UDim2.fromOffset(16, 140),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 7,
    CanvasSize = UDim2.new(),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, menu)
create("UIGridLayout", {
    CellSize = UDim2.fromOffset(140, 150),
    CellPadding = UDim2.fromOffset(10, 10),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, shop)

local moveButton = makeButton("✋ MOVE, UPGRADE OR SELL", UDim2.new(0.42, -20, 0, 48), ACCENT, menu)
moveButton.Position = UDim2.new(0, 16, 1, -62)
local storeyButton = makeButton("FLOOR 1", UDim2.new(0.16, -8, 0, 48), PANEL, menu)
storeyButton.Name = "Storey"
storeyButton.Position = UDim2.new(0.42, 4, 1, -62)
local doneButton = makeButton("✔ FINISH BUILDING", UDim2.new(0.42, -20, 0, 48), GREEN, menu)
doneButton.Position = UDim2.new(0.58, 4, 1, -62)
doneButton.Modal = true -- frees the mouse in first person

---------------------------------------------------------------- the buttons while placing

local tools = create("Frame", {
    Name = "Tools",
    Size = UDim2.new(1, -20, 0, 56),
    Position = UDim2.new(0, 10, 1, -70),
    BackgroundTransparency = 1,
    Visible = false,
}, gui)
create("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    HorizontalAlignment = Enum.HorizontalAlignment.Center,
    Padding = UDim.new(0, 10),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, tools)

local placeButton = makeButton("✔ PLACE", UDim2.new(0, 120, 1, 0), GREEN, tools)
local rotateButton = makeButton("🔄 ROTATE [R]", UDim2.new(0, 140, 1, 0), ACCENT, tools)
local upgradeButton = makeButton("", UDim2.new(0, 230, 1, 0), Color3.fromRGB(150, 210, 255), tools)
local sellButton = makeButton("", UDim2.new(0, 130, 1, 0), RED, tools)
local cancelButton = makeButton("", UDim2.new(0, 180, 1, 0), PANEL, tools)
cancelButton.Name = "Cancel"
cancelButton.Modal = true

-- Wall colors, above the buttons
local papers = create("Frame", {
    Name = "Papers",
    Size = UDim2.new(1, -20, 0, 44),
    Position = UDim2.new(0.5, 0, 1, -124),
    AnchorPoint = Vector2.new(0.5, 0),
    BackgroundTransparency = 1,
    Visible = false,
}, gui)
create("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    HorizontalAlignment = Enum.HorizontalAlignment.Center,
    Padding = UDim.new(0, 8),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, papers)
create("UISizeConstraint", { MaxSize = Vector2.new(1050, 44) }, papers)

---------------------------------------------------------------- closing first

local ask = create("Frame", {
    Name = "CloseFirst",
    Size = UDim2.fromOffset(420, 180),
    Position = UDim2.fromScale(0.5, 0.45),
    AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = BACKGROUND,
    Active = true,
    Visible = false,
}, gui)
round(ask, 16)
local askLabel = makeLabel("", 18, UDim2.fromOffset(20, 16), UDim2.new(1, -40, 0, 84), ask)
local askYes = makeButton("CLOSE AND BUILD", UDim2.new(0.5, -26, 0, 48), GREEN, ask)
askYes.Position = UDim2.new(0, 20, 1, -64)
askYes.Modal = true
local askNo = makeButton("NOT NOW", UDim2.new(0.5, -26, 0, 48), PANEL, ask)
askNo.Position = UDim2.new(0.5, 6, 1, -64)

---------------------------------------------------------------- what to do now

local function showHelp(problem)
    status.TextColor3 = problem and RED or TEXT
    status.Visible = problem ~= nil or mode ~= nil

    if problem then
        status.Text = problem
        return
    end

    local wallet = Money(restaurant.PlayerCash)

    if selection and selection.Uid then
        status.Text = FurnitureCatalog.Get(selection.Id).Name .. ": click a new spot, or use a button below"
    elseif mode == "New" then
        local item = FurnitureCatalog.Get(selection.Id)
        status.Text = "Click to place: " .. item.Name .. " for " .. Money(item.Price) .. ". You have " .. wallet
    elseif mode == "Move" then
        status.Text = "Click something to move, upgrade or sell it"
    elseif mode == "Walls" then
        status.Text = (brush and "Drag along the lines to build: " .. BuildCatalog.Get("Walls", brush).Name
            .. " (" .. BuildCatalog.Get("Papers", paperBrush).Name:lower() .. ")"
            or "Drag along walls to remove them") .. ". Closed rooms get a roof. You have " .. wallet
    elseif mode then
        status.Text = (brush and "Drag over the ground to lay: " .. BuildCatalog.Get(mode, brush).Name
            or "Drag over the ground to remove it")
            .. (mode == "Roofs" and ". You see roofs when you finish" or "") .. ". You have " .. wallet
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

-- Furniture that is being moved is hidden where it stood.
local function setPickedUp(uid, isPickedUp)
    local placed = model.Furniture:FindFirstChild("Item_" .. uid)

    for _, descendant in ipairs(placed and placed:GetDescendants() or {}) do
        if descendant:IsA("BasePart") then
            descendant.LocalTransparencyModifier = isPickedUp and 1 or 0
        end
    end
end

local function updateTools()
    local entry = selection and selection.Entry
    local price = entry and FurnitureCatalog.GetUpgradePrice(entry)

    tools.Visible = mode ~= nil
    papers.Visible = mode == "Walls" and brush ~= nil
    placeButton.Visible = selection ~= nil and UserInputService.TouchEnabled == true
    rotateButton.Visible = selection ~= nil
    sellButton.Visible = entry ~= nil
    upgradeButton.Visible = price ~= nil
    cancelButton.Text = entry and "✖ PUT IT BACK [Q]" or "✖ CANCEL [Q]\nback to the menu"

    if entry then
        sellButton.Text = "SELL\n+" .. Money(math.floor(FurnitureCatalog.GetValue(entry) / 2))
    end

    if price then
        upgradeButton.Text = "⬆ UPGRADE FOR " .. Money(price) .. "\n" .. FurnitureCatalog.TIERS[(entry.Tier or 1) + 1].Text
        upgradeButton.TextSize = 13
    end
end

local function updateGhost()
    local visible = selection ~= nil

    ghost.Transparency = visible and 0.4 or 1
    arrow.Transparency = visible and 0 or 1

    if not visible then
        return
    end

    local width, depth = LayoutRules.GetFootprint(selection.Id, selection.R)
    local x, z = LayoutRules.GetCenter(selection.Id, selection.X, selection.Z, selection.R)
    local center = getFloor() + Vector3.new(x, 0, z)
    local turn = CFrame.Angles(0, math.rad(selection.R * 90), 0)

    -- A green or red plate under the furniture, and an arrow where its front is
    ghost.Size = Vector3.new(width * LayoutRules.CELL, 0.2, depth * LayoutRules.CELL)
    ghost.CFrame = CFrame.new(center + Vector3.new(0, 0.12, 0))
    ghost.Color = getProblem() and RED or GREEN
    ghostItem:PivotTo(CFrame.new(center) * turn)

    local size = FurnitureCatalog.Get(selection.Id).Size
    arrow.CFrame = CFrame.new(center + Vector3.new(0, 0.4, 0)) * turn
        * CFrame.new(0, 0, -size[2] * LayoutRules.CELL / 2 - 0.9)
end

local function select(newSelection)
    if selection and selection.Uid then
        setPickedUp(selection.Uid, false)
    end

    if ghostItem then
        ghostItem:Destroy()
        ghostItem = nil
    end

    selection = newSelection

    if selection then
        ghostItem = ReplicatedStorage:WaitForChild("FurnitureModels")[selection.Id]:Clone()

        for _, part in ipairs(ghostItem:GetDescendants()) do
            if part:IsA("BasePart") then
                part.Anchored = true
                part.CanCollide = false
                part.CanQuery = false
            end
        end

        ghostItem.Parent = localParts
    end

    if selection and selection.Uid then
        setPickedUp(selection.Uid, true)
    end

    updateGhost()
    updateTools()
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

local function invoke(action, data)
    local called, success, result = pcall(function()
        return remote:InvokeServer(action, data)
    end)

    if not called then
        return false, "Connection error"
    end

    return success, result
end

local function request(action, data)
    if busy then
        return false
    end

    busy = true
    data.RestaurantId = restaurant.RestaurantId
    local success, result = invoke(action, data)
    busy = false

    if not success then
        showHelp(tostring(result))
        return false
    end

    restaurant = result[1]

    -- The server may have redrawn the roof.
    task.delay(0.2, function()
        if editing then
            setRoofHidden(true)

            if selection and selection.Uid then
                setPickedUp(selection.Uid, true)
            end
        end
    end)

    return true
end

local function findEntry(uid)
    for _, entry in ipairs(restaurant.Building.Furniture) do
        if entry.Uid == uid then
            return entry
        end
    end
end

local function pickUp(uid)
    local entry = findEntry(uid)

    if not entry then
        return
    elseif LayoutRules.SplitZ(entry.Z) ~= storey then
        showHelp("Move the stairs from the floor below")
        return
    end

    select({ Uid = uid, Id = entry.Id, X = entry.X, Z = entry.Z, R = entry.R, Entry = entry })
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
        updateGhost() -- the same thing again, until CANCEL
        showHelp()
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
    local kind = brush and BuildCatalog.Get("Walls", brush)

    if kind and kind.Closes and not kind.Blocks then
        lastCell = math.max(lastCell, firstCell + 1)
    end

    local occupied = LayoutRules.GetOccupied(restaurant.Building)
    local edges = {}

    for cell = firstCell, lastCell do
        local edge = alongX and { X = cell, Z = line, Side = "N" } or { X = line, Z = cell, Side = "W" }

        if LayoutRules.CanBuildWall(restaurant.Building, edge.X, edge.Z, edge.Side, brush, occupied) then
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

    if mode ~= "Walls" then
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
                Color = brush and GREEN or RED,
                Transparency = 0.3,
            }))
        end
    end
end

local function finishDrag()
    if not dragFrom then
        return
    end

    local cells = mode ~= "Walls" and getDragCells()
    local edges = mode == "Walls" and getDragEdges()
    dragFrom, dragTo = nil, nil
    clearPreview()

    local success

    if cells then
        success = request(mode == "Roofs" and "BuildRoof" or "BuildFloor", { Cells = cells, Id = brush })
    elseif edges and #edges > 0 then
        success = request("BuildWalls", { Edges = edges, Kind = brush, Paper = paperBrush })
    end

    if success then
        showHelp()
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

-- Redraws the grid and moves the camera to this storey.
local function showStorey(newStorey)
    storey = newStorey
    storeyButton.Text = "FLOOR " .. storey
    selection, ghostItem = nil, nil
    dragFrom, dragTo = nil, nil
    previews = {}

    if localParts then
        localParts:Destroy()
    end

    localParts = create("Folder", { Name = "LayoutEditor" }, Workspace)
    drawGrid()
    ghost = makeLocalPart({ Material = Enum.Material.Neon, Transparency = 1 })
    arrow = makeLocalPart({
        Size = Vector3.new(0.7, 0.3, 1.6), Color = ACCENT, Material = Enum.Material.Neon, Transparency = 1,
    })
    setRoofHidden(true)

    local camera = Workspace.CurrentCamera
    camera.CameraType = Enum.CameraType.Scriptable

    -- Far enough to see the whole lot above the buttons.
    local middle, width, depth = getLotArea()
    local distance = math.max(width, depth) * 0.9 + 8
    camera.CFrame = CFrame.lookAt(
        middle + Vector3.new(0, distance, -distance * 0.5), middle + Vector3.new(0, 0, -depth * 0.06)
    )
end

---------------------------------------------------------------- choosing

local openMenu

local function startMode(newMode, newBrush, newSelection)
    mode, brush = newMode, newBrush
    menu.Visible = false
    select(newSelection)
end

-- A picture (a model, or a color), a name, and the price or what is missing
local function addCard(name, price, picture, callback, extra, isLocked)
    local card = makeButton("", UDim2.new(), PANEL, shop)
    card.Name = "Card_" .. name
    card.AutoButtonColor = not isLocked

    if typeof(picture) == "Color3" then
        round(create("Frame", {
            Size = UDim2.new(1, -20, 1, -72), Position = UDim2.fromOffset(10, 10), BackgroundColor3 = picture,
        }, card), 8)
    elseif type(picture) == "string" then
        makeLabel(picture, 42, UDim2.fromOffset(0, 8), UDim2.new(1, 0, 1, -66), card)
    else
        Photo(card, picture:Clone(), UDim2.new(1, -8, 1, -58), UDim2.fromOffset(4, 2))
    end

    makeLabel(name, 14, UDim2.new(0, 4, 1, -56), UDim2.new(1, -8, 0, 32), card)

    local bottom = makeLabel(type(price) == "number" and Money(price) or price, 14, UDim2.new(0, 4, 1, -25), UDim2.new(1, -8, 0, 20), card)
    bottom.TextSize = type(price) == "number" and 14 or 12
    bottom.TextColor3 = (isLocked or type(price) == "number" and price > restaurant.PlayerCash) and RED or ACCENT

    if extra then
        local badge = makeLabel(extra, 13, UDim2.new(1, -58, 0, 4), UDim2.fromOffset(54, 20), card)
        badge.TextColor3 = GREEN
    end

    if not isLocked then
        card.Activated:Connect(callback)
    end
end

local function toColor(rgb)
    return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function addFurnitureCards(category)
    local pictures = ReplicatedStorage:WaitForChild("FurnitureModels")

    for _, item in ipairs(FurnitureCatalog.All) do
        if item.Category == category
            and (category ~= "Decor" or openGroup == "All" or openGroup == (item.Group or "More")) then
            local isLocked = (item.Level or 1) > restaurant.Building.Level

            addCard(item.Name, isLocked and "Needs more space" or item.Price, pictures:FindFirstChild(item.Id), function()
                local minZ, maxZ = getZRange()

                startMode("New", nil, { Id = item.Id, X = 1, Z = minZ, R = 0 })
                moveGhost(LayoutRules.COLUMNS / 2, (minZ + maxZ) / 2)
            end, item.Decor and "✨ +" .. item.Decor, isLocked)
        end
    end
end

-- Floors, roofs or walls
local function addBrushCards(group)
    addCard("Remove", "Half price back", "🧹", function()
        startMode(group, nil)
    end)

    for _, piece in ipairs(BuildCatalog[group]) do
        addCard(piece.Name, piece.Price, piece.Color and toColor(piece.Color) or piece.Icon, function()
            startMode(group, piece.Id)
        end)
    end
end

local function addSizeCards()
    local building = restaurant.Building
    local size = LayoutRules.LEVELS[building.Level + 1]
    local storeyPrice = LayoutRules.STOREY_PRICES[building.Storeys + 1]

    local function buy(action)
        if request(action, {}) then
            showStorey(storey)
            openMenu()
        else
            note.Text = status.Text
        end
    end

    if size then
        addCard(size.Name .. "\n" .. size.Columns .. " x " .. size.Rows .. " tiles", size.Price, "📐", function()
            buy("Upgrade")
        end)
    end

    if storeyPrice then
        local isLocked = building.Level < LayoutRules.STOREY_LEVEL

        addCard("Floor " .. building.Storeys + 1 .. "\n+2 staff", isLocked and "Needs more space" or storeyPrice, "🏢", function()
            buy("BuyStorey")
        end, nil, isLocked)
    end

    addFurnitureCards("Stairs")
end

local NOTES = {
    Kitchen = "Every kitchen needs a fridge, a prep counter, a stove and a plate counter. Better stations: MOVE, UPGRADE OR SELL.",
    Tables = "More seats, more guests. You also need one cashier.",
    Floors = "Choose a floor, then drag over the ground.",
    Walls = "Choose a wall, then drag along the lines. A closed room gets a roof by itself.",
    Roofs = "Choose a roof, then drag over the ground.",
}

local function getNote()
    local building = restaurant.Building

    if openTab.Name == "Decoration" then
        local _, word = FurnitureCatalog.GetDecor(building)
        return "Your place looks: " .. word .. ". Nice places get better ratings. Different things count more than many of the same."
    elseif openTab.Name == "Bigger" then
        return "You have: " .. LayoutRules.LEVELS[building.Level].Name:lower() .. ", floors: " .. building.Storeys .. "."
            .. (building.Level + 1 == LayoutRules.TABLE_ORDER_LEVEL and " In the next size guests order at the table, so you need a bill printer." or "")
            .. (building.Storeys > 1 and " You need stairs to go up." or "")
    end

    return NOTES[openTab.Name]
end

openMenu = function()
    mode, brush = nil, nil
    select(nil)

    for _, child in ipairs(shop:GetChildren()) do
        if child:IsA("TextButton") then
            child:Destroy()
        end
    end

    for _, child in ipairs(tabRow:GetChildren()) do
        if child:IsA("TextButton") then
            local isOpen = child.Name == "Tab_" .. openTab.Name

            child.BackgroundColor3 = isOpen and ACCENT or PANEL
            child.TextColor3 = isOpen and BACKGROUND or TEXT
        end
    end

    local hasGroups = openTab.Category == "Decor"

    groupRow.Visible = hasGroups
    shop.Position = UDim2.fromOffset(16, hasGroups and 180 or 140)
    shop.Size = UDim2.new(1, -32, 1, hasGroups and -254 or -214)

    for _, group in ipairs(GROUPS) do
        local isOpen = group == openGroup
        local button = groupRow:FindFirstChild("Group_" .. group)

        button.BackgroundColor3 = isOpen and TEXT or PANEL
        button.TextColor3 = isOpen and BACKGROUND or TEXT
    end

    if openTab.Category then
        addFurnitureCards(openTab.Category)
    elseif openTab.Name == "Bigger" then
        addSizeCards()
    else
        addBrushCards(openTab.Name)
    end

    walletLabel.Text = "👛 " .. Money(restaurant.PlayerCash)
    note.Text = getNote()
    storeyButton.Visible = restaurant.Building.Storeys > 1
    shop.CanvasPosition = Vector2.new(0, 0)
    menu.Visible = true
end

for _, tab in ipairs(TABS) do
    local button = makeButton(tab.Icon .. " " .. tab.Name, UDim2.new(1 / #TABS, -6, 1, 0), PANEL, tabRow)
    button.Name = "Tab_" .. tab.Name
    button.TextSize = 14
    button.Activated:Connect(function()
        openTab = tab
        openMenu()
    end)
end

for _, group in ipairs(GROUPS) do
    local button = makeButton(group, UDim2.new(1 / #GROUPS, -6, 1, 0), PANEL, groupRow)
    button.Name = "Group_" .. group
    button.TextSize = 14
    button.Activated:Connect(function()
        openGroup = group
        openMenu()
    end)
end

for _, paper in ipairs(BuildCatalog.Papers) do
    local button = makeButton(paper.Name, UDim2.new(1 / #BuildCatalog.Papers, -8, 1, 0), toColor(paper.Color), papers)
    button.Name = "Paper_" .. paper.Id
    button.TextSize = 12
    button.TextColor3 = TEXT
    button.TextStrokeTransparency = 0.4
    button.Activated:Connect(function()
        paperBrush = paper.Id
        showHelp()
    end)
end

-- Puts back what is in the hand, or goes back to the menu.
local function cancel()
    dragFrom, dragTo = nil, nil
    clearPreview()

    if mode == "Move" and selection then
        select(nil)
    elseif mode then
        openMenu()
    end
end

---------------------------------------------------------------- starting and finishing

local function getModel()
    return Workspace:WaitForChild("Restaurants"):FindFirstChild("Restaurant_" .. player.UserId)
end

local function startEditing()
    local success, result = invoke("GetData")

    restaurant = success and result[1]
    model = getModel()

    if not restaurant or not model then
        showMessageBriefly("Claim a plot first")
        return
    end

    editing = true
    player:SetAttribute("Editing", true)
    openButton.Visible = false
    ProximityPromptService.Enabled = false
    showStorey(1)
    openMenu()
end

local function stopEditing()
    select(nil)
    editing = false
    mode = nil
    player:SetAttribute("Editing", nil)
    dragFrom, dragTo = nil, nil
    previews = {}
    localParts:Destroy()
    menu.Visible = false
    tools.Visible = false
    papers.Visible = false
    status.Visible = false
    openButton.Visible = true
    ProximityPromptService.Enabled = true
    Workspace.CurrentCamera.CameraType = Enum.CameraType.Custom

    if model.Parent then
        setRoofHidden(false)
    end

    if closedHere then
        closedHere = false

        local success, problem = invoke("ToggleOpen", { RestaurantId = restaurant.RestaurantId, IsOpen = true })

        if not success then
            showMessageBriefly("Still closed: " .. tostring(problem))
        end
    end
end

local function isInUse(place)
    return place:GetAttribute("IsOpen") or (place:GetAttribute("Visitors") or 0) > 0
end

-- Nobody can build around guests, so this closes the restaurant and waits for them.
local function open()
    if editing or busy or ask.Visible then
        return
    end

    local place = getModel()

    if place and isInUse(place) then
        askLabel.Text = "Guests cannot be here while you build. Close now, and start when the last ones have finished?"
        askYes.Visible = true
        ask.Visible = true
        return
    end

    startEditing()
end

askYes.Activated:Connect(function()
    local place = getModel()

    askYes.Visible = false

    if place:GetAttribute("IsOpen") then
        closedHere = invoke("ToggleOpen", { RestaurantId = place:GetAttribute("RestaurantId"), IsOpen = false }) == true
    end

    while ask.Visible and place.Parent and isInUse(place) do
        askLabel.Text = "Closed. Waiting for the last guests: " .. (place:GetAttribute("Visitors") or 0)
            .. "\nServe them, and building starts by itself."
        task.wait(0.5)
    end

    if ask.Visible then
        ask.Visible = false
        startEditing()
    end
end)

askNo.Activated:Connect(function()
    ask.Visible = false

    if closedHere then
        closedHere = false
        invoke("ToggleOpen", { RestaurantId = getModel():GetAttribute("RestaurantId"), IsOpen = true })
    end
end)

openButton.Activated:Connect(open)

-- The management window has a button for this too.
player:GetAttributeChangedSignal("WantsToBuild"):Connect(function()
    if player:GetAttribute("WantsToBuild") then
        player:SetAttribute("WantsToBuild", nil)
        open()
    end
end)

doneButton.Activated:Connect(stopEditing)
placeButton.Activated:Connect(place)
rotateButton.Activated:Connect(rotate)
cancelButton.Activated:Connect(cancel)

moveButton.Activated:Connect(function()
    startMode("Move")
end)

storeyButton.Activated:Connect(function()
    showStorey(storey % restaurant.Building.Storeys + 1)
    openMenu()
end)

sellButton.Activated:Connect(function()
    if selection and selection.Uid and request("SellFurniture", { Uid = selection.Uid }) then
        select(nil)
    end
end)

upgradeButton.Activated:Connect(function()
    local uid = selection and selection.Uid

    if uid and request("UpgradeFurniture", { Uid = uid }) then
        pickUp(uid)
    end
end)

UserInputService.InputChanged:Connect(function(input, handled)
    local isMouse = input.UserInputType == Enum.UserInputType.MouseMovement

    if not mode or busy or not (isMouse or input.UserInputType == Enum.UserInputType.Touch) then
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
    if handled then
        return
    elseif input.KeyCode == Enum.KeyCode.B and not editing then
        open()
        return
    elseif not mode or busy then
        return
    elseif input.KeyCode == Enum.KeyCode.R then
        rotate()
        return
    elseif input.KeyCode == Enum.KeyCode.Q or input.UserInputType == Enum.UserInputType.MouseButton2 then
        cancel()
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

    if mode ~= "New" and mode ~= "Move" then
        dragFrom = { X = x, Z = z }
        dragTo = dragFrom
        showPreview()
    elseif not selection then
        pickUp(LayoutRules.GetUidAt(restaurant.Building, math.floor(x) + 1, math.floor(z) + 1))
    else
        moveGhost(x, z)

        -- On touch there is no hover, so a tap only moves the ghost and PLACE confirms.
        if isMouse then
            place()
        end
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if mode and (input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch) then
        finishDrag()
    end
end)
