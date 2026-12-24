-- Building. The toolbar at the bottom has MY THINGS (bought, but not used), the SHOP and SAVE
-- EDIT, and a click on anything in the restaurant picks it up. Nothing is paid while building:
-- the bill on the right adds everything up, and it is paid at once when the player saves.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BuildBill = require(Shared:WaitForChild("BuildBill"))
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local FitScreen = require(Shared:WaitForChild("FitScreen"))
local FurnitureCatalog = require(Shared:WaitForChild("FurnitureCatalog"))
local LayoutRules = require(Shared:WaitForChild("LayoutRules"))
local Look = require(Shared:WaitForChild("Look"))
local Money = require(Shared:WaitForChild("Money"))
local Photo = require(Shared:WaitForChild("Photo"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("RestaurantManagementFunction")

local MAX_FLOORS = 200 -- one drag

local COLOR = Look.ORANGE -- of all windows for building
local GREEN = Color3.fromRGB(84, 214, 134) -- in the world: this is allowed
local RED = Color3.fromRGB(255, 120, 112)
local BILL_WIDTH = 236
local CENTER = Enum.TextXAlignment.Center
local RIGHT = Enum.TextXAlignment.Right

-- The tabs of the shop. Category is the one in FurnitureCatalog.
local TABS = {
    { Name = "Tab_Kitchen", Label = "Kitchen", Icon = "🍳", Category = "Kitchen" },
    { Name = "Tab_Tables", Label = "Tables", Icon = "🍽️", Category = "Dining" },
    { Name = "Tab_Decoration", Label = "Decoration", Icon = "🌿", Category = "Decor" },
    { Name = "Tab_Floors", Label = "Floors", Icon = "🔲" },
    { Name = "Tab_Walls", Label = "Walls", Icon = "🧱" },
    { Name = "Tab_Roofs", Label = "Roofs", Icon = "🏠" },
    { Name = "Tab_Bigger", Label = "Bigger", Icon = "📐" },
}

-- What the Decoration tab can show, see Group in FurnitureCatalog
local GROUPS = { "All", "Cozy", "Lights", "Plants", "Chairs", "Japan", "More" }

local editing = false
local busy = false
local isChanged = false -- since building started
local closedHere = false -- the restaurant was closed to build, so it opens again afterwards
local restaurant -- data from the server
local model
local localParts -- grid lines and ghost
local ghost, arrow, ghostItem

-- What the ghost shows: { Id, X, Z, R, Uid, Stored }. Uid is set when moving placed
-- furniture, and Stored is the uid of something from the storage.
local selection

-- What a click does: "New" places the selection, "Move" picks up furniture, and "Floors",
-- "Roofs" and "Walls" build with the brush. nil while a window is open.
local mode
local openTab = TABS[1]
local openGroup = "All" -- of the decoration
local brush -- the id of a floor, roof or wall; nil removes
local paperBrush = "Cream"
local storey = 1 -- the one being edited
local dragFrom, dragTo -- grid points { X, Z } while building floors or walls

local create, addLabel = Look.Create, Look.Text
local openShop, openThings, openBill, showWorld

local gui = create("ScreenGui", {
    Name = "LayoutEditorUI",
    ResetOnSpawn = false,
    DisplayOrder = 1,
}, player:WaitForChild("PlayerGui"))

local function clear(parent)
    for _, child in ipairs(parent:GetChildren()) do
        if child:IsA("GuiObject") then
            child:Destroy()
        end
    end
end

-- One sentence at the top: what to do now, or what went wrong
local status = addLabel(gui, "", 18, Look.WHITE, {
    Name = "Status",
    Position = UDim2.new(0.5, 0, 0, 8),
    AnchorPoint = Vector2.new(0.5, 0),
    Size = UDim2.new(1, -40, 0, 52),
    BackgroundTransparency = 0,
    BackgroundColor3 = Look.INK,
    TextWrapped = true,
    TextXAlignment = CENTER,
    Visible = false,
})
create("UISizeConstraint", { MaxSize = Vector2.new(600, 52) }, status)
Look.Round(status, 14)
FitScreen(status)

local function makeScroll(parent, position, size)
    return create("ScrollingFrame", {
        Position = position,
        Size = size,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 6,
        ScrollBarImageColor3 = COLOR,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, parent)
end

local function makeCardGrid(parent, position, size)
    local scroll = makeScroll(parent, position, size)
    create("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingLeft = UDim.new(0, 3), PaddingBottom = UDim.new(0, 8) }, scroll)
    create("UIGridLayout", {
        CellSize = UDim2.fromOffset(126, 142), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder,
    }, scroll)

    return scroll
end

---------------------------------------------------------------- the windows

local WINDOW_SIZE, WINDOW_MAX = UDim2.new(0.95, 0, 0.93, 0), Vector2.new(1080, 700)

local shopWindow = Look.Window(gui, "BuildMenu", WINDOW_SIZE, WINDOW_MAX, TABS, function(name)
    for _, tab in ipairs(TABS) do
        openTab = tab.Name == name and tab or openTab
    end

    openShop()
end)
local note = addLabel(shopWindow.Content, "", 15, Look.MUTED, {
    Name = "Note", Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -BILL_WIDTH - 38, 0, 38), TextWrapped = true,
})
local groupRow = create("Frame", {
    Name = "Groups", Position = UDim2.fromOffset(14, 50), Size = UDim2.new(1, -BILL_WIDTH - 38, 0, 36), BackgroundTransparency = 1,
}, shopWindow.Content)
local shop = makeCardGrid(shopWindow.Content, UDim2.fromOffset(12, 50), UDim2.new(1, -BILL_WIDTH - 34, 1, -58))
local shopBill = Look.Card(shopWindow.Content, {
    Name = "ShopBill", Size = UDim2.new(0, BILL_WIDTH, 1, -20), Position = UDim2.new(1, -BILL_WIDTH - 10, 0, 10),
})

local thingsWindow = Look.Window(gui, "Things", WINDOW_SIZE, WINDOW_MAX)
thingsWindow.Title.Text = "🧰  My things"
local things = makeCardGrid(thingsWindow.Content, UDim2.fromOffset(12, 12), UDim2.new(1, -24, 1, -20))
local nothing = addLabel(thingsWindow.Content, "", 19, Look.MUTED, {
    Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -80, 1, 0), TextWrapped = true, TextXAlignment = CENTER,
})

local billWindow = Look.Window(gui, "BillWindow", WINDOW_SIZE, Vector2.new(760, 700))
billWindow.Title.Text = "🧾  The bill"
local billList = makeScroll(billWindow.Content, UDim2.fromOffset(12, 10), UDim2.new(1, -24, 1, -86))
create("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, billList)
create("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 12) }, billList)

-- The bill while the player looks at the restaurant
local worldBill = Look.Card(gui, {
    Name = "Bill", Size = UDim2.fromOffset(BILL_WIDTH, 356), Position = UDim2.new(1, -12, 0, 12), AnchorPoint = Vector2.new(1, 0), Visible = false,
    Active = true, -- a click on it is not a click on the ground
})
FitScreen(worldBill)

---------------------------------------------------------------- the buttons at the bottom

-- bottom and right: how much room to leave there
local function makeRow(name, height, bottom, right)
    local row = create("Frame", {
        Name = name,
        Size = UDim2.new(1, -20 - right, 0, height),
        Position = UDim2.new(0.5, -right / 2, 1, -bottom),
        AnchorPoint = Vector2.new(0.5, 1),
        BackgroundTransparency = 1,
        Visible = false,
    }, gui)
    create("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        HorizontalAlignment = Enum.HorizontalAlignment.Center,
        Padding = UDim.new(0, 10),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, row)
    FitScreen(row)

    return row
end

-- What it does is connected further down.
local function makeButton(parent, name, text, width, color)
    local button = Look.Button(parent, text, color, { Name = name, Size = UDim2.new(0, width, 1, 0), TextSize = 18 }, function() end, 58)
    Look.Stroke(button, Look.WHITE, 3)

    return button
end

-- While nothing is in the hand
local toolbar = makeRow("Toolbar", 58, 12, 0)
local thingsButton = makeButton(toolbar, "ThingsButton", "", 180, Look.BLUE)
local shopButton = makeButton(toolbar, "ShopButton", "🛒 SHOP", 150, Look.ORANGE)
local storeyButton = makeButton(toolbar, "Storey", "", 140, Look.PURPLE)
local saveButton = makeButton(toolbar, "SaveEdit", "💾 SAVE EDIT", 180, Look.GREEN)
local exitButton = makeButton(toolbar, "Exit", "✖ EXIT", 120, Look.RED)

-- While something is
local tools = makeRow("Tools", 58, 12, 0)
local placeButton = makeButton(tools, "Place", "✔ PLACE", 120, Look.GREEN)
local rotateButton = makeButton(tools, "Rotate", "🔄 ROTATE [R]", 150, Look.BLUE)
local upgradeButton = makeButton(tools, "UpgradeButton", "", 230, Look.PURPLE)
local storeButton = makeButton(tools, "Store", "🧰 PUT AWAY", 150, Look.TEAL)
local sellButton = makeButton(tools, "Sell", "", 120, Look.RED)
local cancelButton = makeButton(tools, "Cancel", "", 170, Look.GRAY)

-- They free the mouse in first person.
shopButton.Modal = true
cancelButton.Modal = true

-- Wall colors, above the buttons
local papers = makeRow("Papers", 44, 82, BILL_WIDTH + 12) -- not over the bill

---------------------------------------------------------------- questions

local ask = Look.Card(gui, {
    Name = "CloseFirst",
    Size = UDim2.fromOffset(440, 190),
    Position = UDim2.fromScale(0.5, 0.45),
    AnchorPoint = Vector2.new(0.5, 0.5),
    Active = true,
    Visible = false,
})
FitScreen(ask)
local askLabel = addLabel(ask, "", 19, nil, {
    Position = UDim2.fromOffset(20, 14), Size = UDim2.new(1, -40, 0, 92), TextWrapped = true, TextXAlignment = CENTER,
})
local onYes, onNo

local askYes = Look.Button(ask, "", Look.GREEN, {
    Name = "Yes", Size = UDim2.new(0.5, -26, 0, 52), Position = UDim2.new(0, 20, 1, -68), Modal = true,
}, function()
    onYes()
end)
local askNo = Look.Button(ask, "", Look.SAND, { Name = "No", Size = UDim2.new(0.5, -26, 0, 52), Position = UDim2.new(0.5, 6, 1, -68) }, function()
    onNo()
end)

local function askPlayer(text, yes, no, whenYes, whenNo)
    askLabel.Text, askYes.Text, askNo.Text = text, yes, no
    onYes, onNo = whenYes, whenNo
    askYes.Visible = true
    ask.Visible = true
end

---------------------------------------------------------------- the bill

local function getBill()
    return BuildBill.Compare(restaurant.BuildingBefore or restaurant.Building, restaurant.Building)
end

-- Money back has a plus.
local function formatCost(amount)
    return amount < 0 and "+" .. Money(-amount) or Money(amount)
end

-- What every category costs, and the total
local function fillBill(panel, bill)
    local y = 44
    local isTooMuch = bill.Total > restaurant.PlayerCash

    clear(panel)
    addLabel(panel, "🧾 BILL", 20, COLOR, { Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -28, 0, 30) })

    for _, tab in ipairs(TABS) do
        local amount = bill.Categories[tab.Label]

        if amount then
            addLabel(panel, tab.Icon .. " " .. tab.Label, 16, nil, { Position = UDim2.fromOffset(14, y), Size = UDim2.new(1, -28, 0, 24) })
            addLabel(panel, formatCost(amount), 16, amount < 0 and Look.GREEN or nil, {
                Position = UDim2.fromOffset(14, y), Size = UDim2.new(1, -28, 0, 24), TextXAlignment = RIGHT,
            })
            y += 25
        end
    end

    if #bill.Lines == 0 then
        addLabel(panel, "Nothing to pay yet. You pay when you save.", 15, Look.MUTED, {
            Position = UDim2.fromOffset(14, y), Size = UDim2.new(1, -28, 0, 44), TextWrapped = true,
        })
    end

    create("Frame", { Size = UDim2.new(1, -28, 0, 2), Position = UDim2.new(0, 14, 1, -124), BackgroundColor3 = Look.LINE, BorderSizePixel = 0 }, panel)
    addLabel(panel, "Total", 20, nil, { Position = UDim2.new(0, 14, 1, -118), Size = UDim2.new(1, -28, 0, 30) })
    addLabel(panel, formatCost(bill.Total), 24, isTooMuch and Look.RED or bill.Total < 0 and Look.GREEN or nil, {
        Name = "Total", Position = UDim2.new(0, 14, 1, -118), Size = UDim2.new(1, -28, 0, 30), TextXAlignment = RIGHT,
    })
    addLabel(panel, (isTooMuch and "Too much! " or "") .. "You have " .. Money(restaurant.PlayerCash), 14, isTooMuch and Look.RED or Look.MUTED, {
        Position = UDim2.new(0, 14, 1, -88), Size = UDim2.new(1, -28, 0, 20),
    })
    Look.Button(panel, "SEE EVERY ITEM", #bill.Lines > 0 and COLOR or Look.SAND, {
        Name = "SeeBill", Size = UDim2.new(1, -28, 0, 44), Position = UDim2.new(0, 14, 1, -58), TextSize = 17,
    }, function()
        if #bill.Lines > 0 then
            openBill()
        end
    end)
end

local function updateBill()
    local bill = getBill()

    fillBill(worldBill, bill)
    fillBill(shopBill, bill)
    shopWindow.Wallet.Text = "👛 " .. Money(restaurant.PlayerCash)
    thingsButton.Text = "🧰 MY THINGS (" .. #restaurant.Building.Storage .. ")"
end

---------------------------------------------------------------- what to do now

local function showHelp(problem)
    status.BackgroundColor3 = problem and Look.RED or Look.INK
    status.Visible = problem ~= nil or mode ~= nil

    if problem then
        status.Text = problem
        return
    end

    if selection and selection.Uid then
        status.Text = FurnitureCatalog.Get(selection.Id).Name .. ": click a new spot, or press a button"
    elseif mode == "New" then
        local item = FurnitureCatalog.Get(selection.Id)
        status.Text = "Click to place: " .. item.Name .. (selection.Stored and "" or " for " .. Money(item.Price))
    elseif mode == "Move" then
        status.Text = "Get something from the SHOP, or click something here to move it"
    elseif mode == "Walls" then
        status.Text = (brush and "Drag along the lines to build: " .. BuildCatalog.Get("Walls", brush).Name
            .. " (" .. BuildCatalog.Get("Papers", paperBrush).Name:lower() .. ")"
            or "Drag along walls to remove them") .. ". Closed rooms get a roof"
    elseif mode then
        status.Text = (brush and "Drag over the ground to lay: " .. BuildCatalog.Get(mode, brush).Name
            or "Drag over the ground to remove it")
            .. (mode == "Roofs" and ". You see roofs when you finish" or "")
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

-- On the plan, like every position here. inWorld is where that is.
local function getFloor()
    return Vector3.new(0, LayoutRules.FLOOR_HEIGHT + (storey - 1) * LayoutRules.STOREY_HEIGHT, 0)
end

local function inWorld(position)
    return LayoutRules.GetFrame(model, position.X, position.Y, position.Z)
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

    local isHolding = selection ~= nil or mode ~= "Move"

    toolbar.Visible = mode ~= nil and not isHolding
    tools.Visible = mode ~= nil and isHolding
    worldBill.Visible = mode ~= nil
    papers.Visible = mode == "Walls" and brush ~= nil
    placeButton.Visible = selection ~= nil and UserInputService.TouchEnabled == true
    rotateButton.Visible = selection ~= nil
    sellButton.Visible = entry ~= nil
    storeButton.Visible = entry ~= nil
    upgradeButton.Visible = price ~= nil
    cancelButton.Text = entry and "✖ PUT IT BACK [Q]" or "✔ DONE [Q]"

    if entry then
        sellButton.Text = "SELL\n+" .. Money(BuildBill.GetSellPrice(entry))
    end

    if price then
        upgradeButton.Text = "⬆ UPGRADE FOR " .. Money(price) .. "\n" .. FurnitureCatalog.TIERS[(entry.Tier or 1) + 1].Text
        upgradeButton.TextSize = 14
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
    ghost.CFrame = inWorld(center + Vector3.new(0, 0.12, 0))
    ghost.Color = getProblem() and RED or GREEN
    ghostItem:PivotTo(inWorld(center) * turn)

    local size = FurnitureCatalog.Get(selection.Id).Size
    arrow.CFrame = inWorld(center + Vector3.new(0, 0.4, 0)) * turn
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
    local height = LayoutRules.ToWorld(model, 0, getFloor().Y, 0).Y

    if ray.Direction.Y >= 0 then
        return nil
    end

    local point = LayoutRules.ToPlan(model, ray.Origin + ray.Direction * ((height - ray.Origin.Y) / ray.Direction.Y))

    return point.X / LayoutRules.CELL + LayoutRules.COLUMNS / 2,
        point.Z / LayoutRules.CELL + LayoutRules.ROWS / 2 + (storey - 1) * LayoutRules.STOREY_STEP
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
    isChanged = true
    updateBill()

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
        Id = current.Id, Uid = current.Stored, X = current.X, Z = current.Z, R = current.R,
    }) then
        if current.Stored then
            showWorld()
            return
        end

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
                CFrame = inWorld(floor + Vector3.new(x, 0.1, z)),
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
                CFrame = inWorld(floor + Vector3.new(
                    isFront and x or x - LayoutRules.CELL / 2, 2, isFront and z - LayoutRules.CELL / 2 or z
                )),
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
            CFrame = inWorld(middle + Vector3.new(x - width / 2, 0, 0)),
            Color = Look.WHITE,
            Transparency = 0.5,
        })
    end

    for z = 0, depth, LayoutRules.CELL do
        makeLocalPart({
            Size = Vector3.new(width, 0.05, 0.08),
            CFrame = inWorld(middle + Vector3.new(0, 0, z - depth / 2)),
            Color = Look.WHITE,
            Transparency = 0.5,
        })
    end
end

local function showMessageBriefly(text)
    status.Text = text
    status.BackgroundColor3 = Look.RED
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
    storeyButton.Text = "🏢 FLOOR " .. storey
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
        Size = Vector3.new(0.7, 0.3, 1.6), Color = Look.YELLOW, Material = Enum.Material.Neon, Transparency = 1,
    })
    setRoofHidden(true)

    local camera = Workspace.CurrentCamera
    camera.CameraType = Enum.CameraType.Scriptable

    -- Far enough to see the whole lot above the buttons.
    local middle, width, depth = getLotArea()
    local distance = math.max(width, depth) * 0.9 + 8
    camera.CFrame = CFrame.lookAt(
        LayoutRules.ToWorld(model, middle.X, middle.Y + distance, middle.Z - distance * 0.5),
        LayoutRules.ToWorld(model, middle.X, middle.Y, middle.Z - depth * 0.06)
    )
end

---------------------------------------------------------------- choosing

-- Closes the windows. Without a mode, a click picks something up.
local function startMode(newMode, newBrush, newSelection)
    mode, brush = newMode, newBrush
    shopWindow.Frame.Visible = false
    thingsWindow.Frame.Visible = false
    billWindow.Frame.Visible = false
    select(newSelection)
end

showWorld = function()
    startMode("Move")
end

-- A picture (a model, a color or an icon) of something that can be built
local function addPicture(parent, picture, size, position)
    if typeof(picture) == "Color3" then
        Look.Round(create("Frame", { Size = size, Position = position, BackgroundColor3 = picture }, parent), 10)
    elseif type(picture) == "string" then
        addLabel(parent, picture, 40, nil, { Size = size, Position = position, TextXAlignment = CENTER })
    elseif picture then
        Photo(parent, picture:Clone(), size, position)
    end
end

-- text is under the name: the price or what is missing.
local function addCard(parent, name, text, color, picture, callback, extra)
    local card = create("TextButton", {
        Name = "Card_" .. name, BackgroundColor3 = callback and Look.WHITE or Color3.fromRGB(226, 218, 226), Text = "", AutoButtonColor = callback ~= nil,
    }, parent)
    Look.Round(card, 14)
    Look.Stroke(card, Look.LINE, 2)

    addPicture(card, picture, UDim2.new(1, -20, 1, -72), UDim2.fromOffset(10, 8))
    addLabel(card, name, 15, nil, {
        Position = UDim2.new(0, 4, 1, -62), Size = UDim2.new(1, -8, 0, 34), TextWrapped = true, TextXAlignment = CENTER, Font = Look.FONT,
    })
    addLabel(card, text, callback and 17 or 14, color, { Position = UDim2.new(0, 4, 1, -28), Size = UDim2.new(1, -8, 0, 22), TextXAlignment = CENTER })

    if extra then
        addLabel(card, extra, 14, Look.GREEN, { Position = UDim2.new(1, -66, 0, 4), Size = UDim2.fromOffset(60, 20), TextXAlignment = RIGHT, ZIndex = 2 })
    end

    if callback then
        card.Activated:Connect(callback)
    end
end

-- lockedText: why it cannot be bought yet, or nil
local function addShopCard(name, price, picture, callback, extra, lockedText)
    local isTooMuch = getBill().Total + price > restaurant.PlayerCash

    addCard(shop, name, lockedText or Money(price), (lockedText or isTooMuch) and Look.RED or Look.GREEN, picture, not lockedText and callback or nil, extra)
end

local function toColor(rgb)
    return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function addFurnitureCards(category)
    local pictures = ReplicatedStorage:WaitForChild("FurnitureModels")

    for _, item in ipairs(FurnitureCatalog.All) do
        if item.Category == category and pictures:FindFirstChild(item.Id) -- see "Cozy" in FurnitureCatalog
            and (category ~= "Decor" or openGroup == "All" or openGroup == (item.Group or "More")) then
            local isLocked = (item.Level or 1) > restaurant.Building.Level

            addShopCard(item.Name, item.Price, pictures:FindFirstChild(item.Id), function()
                local minZ, maxZ = getZRange()

                startMode("New", nil, { Id = item.Id, X = 1, Z = minZ, R = 0 })
                moveGhost(LayoutRules.COLUMNS / 2, (minZ + maxZ) / 2)
            end, item.Decor and "✨ +" .. item.Decor, isLocked and "🔒 More space")
        end
    end
end

-- Floors, roofs or walls
local function addBrushCards(group)
    addCard(shop, "Remove", "Half back", Look.MUTED, "🧹", function()
        startMode(group, nil)
    end)

    for _, piece in ipairs(BuildCatalog[group]) do
        addShopCard(piece.Name, piece.Price, piece.Color and toColor(piece.Color) or piece.Icon, function()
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
            openShop()
        else
            note.Text = status.Text
        end
    end

    if size then
        addShopCard(size.Name .. "\n" .. size.Columns .. " x " .. size.Rows .. " tiles", size.Price, "📐", function()
            buy("Upgrade")
        end)
    end

    if storeyPrice then
        local isLocked = building.Level < LayoutRules.STOREY_LEVEL

        addShopCard("Floor " .. building.Storeys + 1, storeyPrice, "🏢", function()
            buy("BuyStorey")
        end, "+ staff", isLocked and "🔒 More space")
    end

    addFurnitureCards("Stairs")
end

local NOTES = {
    Kitchen = "Every kitchen needs a fridge, a prep counter, a stove and a plate counter. Click one in your restaurant to upgrade it.",
    Tables = "More seats, more guests. You also need one cashier.",
    Floors = "Choose a floor, then drag over the ground.",
    Walls = "Choose a wall, then drag along the lines. A closed room gets a roof by itself.",
    Roofs = "Choose a roof, then drag over the ground.",
}

local function getNote()
    local building = restaurant.Building

    if openTab.Label == "Decoration" then
        local _, word = FurnitureCatalog.GetDecor(building)
        return "Your place looks: " .. word .. ". Nice places get better ratings. Different things count more than many of the same."
    elseif openTab.Label == "Bigger" then
        return "You have: " .. LayoutRules.LEVELS[building.Level].Name:lower() .. ", floors: " .. building.Storeys .. "."
            .. (building.Level + 1 == LayoutRules.TABLE_ORDER_LEVEL and " In the next size guests order at the table, so you need a bill printer." or "")
            .. (building.Storeys > 1 and " You need stairs to go up." or "")
    end

    return NOTES[openTab.Label]
end

openShop = function()
    startMode(nil)
    clear(shop)

    local hasGroups = openTab.Category == "Decor"

    groupRow.Visible = hasGroups
    shop.Position = UDim2.fromOffset(12, hasGroups and 92 or 50)
    shop.Size = UDim2.new(1, -BILL_WIDTH - 34, 1, hasGroups and -100 or -58)

    for _, group in ipairs(GROUPS) do
        local button = groupRow:FindFirstChild("Group_" .. group)

        button.BackgroundColor3 = group == openGroup and COLOR or Look.SAND
        button.TextColor3 = group == openGroup and Look.WHITE or Look.INK
    end

    if openTab.Category then
        addFurnitureCards(openTab.Category)
    elseif openTab.Label == "Bigger" then
        addSizeCards()
    else
        addBrushCards(openTab.Label)
    end

    note.Text = getNote()
    shop.CanvasPosition = Vector2.new(0, 0)
    shopWindow.Title.Text = "🛒  Shop"
    shopWindow.Show(openTab.Name, COLOR)
    shopWindow.Frame.Visible = true
end

-- What was bought, but is not in the restaurant
openThings = function()
    startMode(nil)
    clear(things)

    for _, entry in ipairs(restaurant.Building.Storage) do
        local item = FurnitureCatalog.Get(entry.Id)

        addCard(things, item.Name, "PLACE", Look.GREEN, ReplicatedStorage.FurnitureModels:FindFirstChild(entry.Id), function()
            local minZ, maxZ = getZRange()

            startMode("New", nil, { Id = entry.Id, Stored = entry.Uid, X = 1, Z = minZ, R = 0 })
            moveGhost(LayoutRules.COLUMNS / 2, (minZ + maxZ) / 2)
        end, (entry.Tier or 1) > 1 and "⬆ " .. FurnitureCatalog.TIERS[entry.Tier].Name or nil)
    end

    nothing.Text = #restaurant.Building.Storage == 0
        and "Nothing here.\n\nClick something in your restaurant and press PUT AWAY. It waits here until you need it again." or ""
    thingsWindow.Wallet.Text = "👛 " .. Money(restaurant.PlayerCash)
    thingsWindow.Show(nil, Look.BLUE)
    thingsWindow.Frame.Visible = true
end

local WHAT = {
    New = { Text = "New", Color = Look.BLUE }, Upgrade = { Text = "Upgrade", Color = Look.PURPLE }, Sold = { Text = "Sold", Color = Look.GREEN },
}

local function getPicture(line)
    if line.Category == "Floors" or line.Category == "Roofs" or line.Category == "Walls" then
        local piece = BuildCatalog.Get(line.Category, line.Id)

        return piece.Color and toColor(piece.Color) or piece.Icon
    end

    return line.Id and ReplicatedStorage.FurnitureModels:FindFirstChild(line.Id) or "📐"
end

local function addBillLine(line)
    local row = Look.Card(billList, { Name = "Line", Size = UDim2.new(1, 0, 0, 50) })
    local what = WHAT[line.What]

    addPicture(row, getPicture(line), UDim2.fromOffset(42, 38), UDim2.fromOffset(12, 6))
    addLabel(row, line.Name, 17, nil, { Position = UDim2.fromOffset(66, 0), Size = UDim2.new(1, -330, 1, 0) })
    Look.Round(addLabel(row, what.Text, 14, Look.WHITE, {
        Position = UDim2.new(1, -262, 0, 12), Size = UDim2.fromOffset(78, 26), TextXAlignment = CENTER, BackgroundTransparency = 0, BackgroundColor3 = what.Color,
    }), 13)
    addLabel(row, "× " .. line.Count, 17, Look.MUTED, { Position = UDim2.new(1, -176, 0, 0), Size = UDim2.new(0, 56, 1, 0), TextXAlignment = RIGHT })
    addLabel(row, formatCost(line.Amount), 18, line.Amount < 0 and Look.GREEN or nil, {
        Position = UDim2.new(1, -112, 0, 0), Size = UDim2.new(0, 98, 1, 0), TextXAlignment = RIGHT,
    })
end

local finish

-- Every item, and the button that pays
openBill = function()
    local bill = getBill()
    local isTooMuch = bill.Total > restaurant.PlayerCash

    startMode(nil)
    clear(billList)

    for _, tab in ipairs(TABS) do
        local amount = bill.Categories[tab.Label]

        if amount then
            local title = addLabel(billList, tab.Icon .. "  " .. tab.Label, 19, COLOR, { Size = UDim2.new(1, 0, 0, 30) })
            addLabel(title, formatCost(amount), 19, COLOR, { Size = UDim2.new(1, -14, 1, 0), TextXAlignment = RIGHT })

            for _, line in ipairs(bill.Lines) do
                if line.Category == tab.Label then
                    addBillLine(line)
                end
            end
        end
    end

    local old = billWindow.Content:FindFirstChild("Pay")

    if old then
        old:Destroy()
    end

    Look.Button(billWindow.Content, isTooMuch and "YOU NEED " .. Money(bill.Total - restaurant.PlayerCash) .. " MORE"
        or bill.Total < 0 and "GET " .. Money(-bill.Total) .. " AND SAVE" or "PAY " .. Money(bill.Total) .. " AND SAVE",
        isTooMuch and Look.GRAY or Look.GREEN, {
            Name = "Pay", Size = UDim2.new(1, -28, 0, 56), Position = UDim2.new(0, 14, 1, -68), TextSize = 24,
        }, function()
            if not isTooMuch then
                finish("SaveEdit")
            end
        end)
    billList.CanvasPosition = Vector2.new(0, 0)
    billWindow.Wallet.Text = "👛 " .. Money(restaurant.PlayerCash)
    billWindow.Show(nil, COLOR)
    billWindow.Frame.Visible = true
end

create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, groupRow)

for _, group in ipairs(GROUPS) do
    Look.Button(groupRow, group, Look.SAND, { Name = "Group_" .. group, Size = UDim2.new(1 / #GROUPS, -6, 1, 0), TextSize = 16 }, function()
        openGroup = group
        openShop()
    end, 36)
end

for _, paper in ipairs(BuildCatalog.Papers) do
    Look.Button(papers, paper.Name, toColor(paper.Color), {
        Name = "Paper_" .. paper.Id, Size = UDim2.new(1 / #BuildCatalog.Papers, -8, 1, 0), TextSize = 14, TextStrokeTransparency = 0.4,
    }, function()
        paperBrush = paper.Id
        showHelp()
    end, 44)
end

create("UISizeConstraint", { MaxSize = Vector2.new(1050, 44) }, papers)

-- Puts back what is in the hand, or goes back to where it came from.
local function cancel()
    dragFrom, dragTo = nil, nil
    clearPreview()

    if mode == "Move" then
        select(nil)
    elseif selection and selection.Stored then
        openThings()
    elseif mode then
        openShop()
    end
end

---------------------------------------------------------------- starting and finishing

local function getModel()
    return Workspace:WaitForChild("Restaurants"):FindFirstChild("Restaurant_" .. player.UserId)
end

local function startEditing()
    model = getModel()

    if not model then
        showMessageBriefly("Claim a plot first")
        return
    end

    local success, result = invoke("StartEdit", { RestaurantId = model:GetAttribute("RestaurantId") })

    if not success then
        showMessageBriefly(tostring(result))
        return
    end

    restaurant = result[1]
    editing = true
    isChanged = false
    player:SetAttribute("Editing", true)
    ProximityPromptService.Enabled = false
    showStorey(1)
    storeyButton.Visible = restaurant.Building.Storeys > 1
    updateBill()
    showWorld()
end

local function stopEditing()
    editing = false
    startMode(nil)
    player:SetAttribute("Editing", nil)
    dragFrom, dragTo = nil, nil
    previews = {}
    localParts:Destroy()
    status.Visible = false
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

-- action is SaveEdit or CancelEdit.
finish = function(action)
    if request(action, {}) then
        stopEditing()
    else
        local problem = status.Text

        showWorld()
        showHelp(problem)
    end
end

local function isInUse(place)
    return place:GetAttribute("IsOpen") or (place:GetAttribute("Visitors") or 0) > 0
end

local function closeAndWait()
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
end

local function stopWaiting()
    ask.Visible = false

    if closedHere then
        closedHere = false
        invoke("ToggleOpen", { RestaurantId = getModel():GetAttribute("RestaurantId"), IsOpen = true })
    end
end

-- Nobody can build around guests, so this closes the restaurant and waits for them.
local function open()
    if editing or busy or ask.Visible then
        return
    end

    local place = getModel()

    if place and isInUse(place) then
        askPlayer("Guests cannot be here while you build. Close now, and start when the last ones have finished?",
            "CLOSE AND BUILD", "NOT NOW", closeAndWait, stopWaiting)
        return
    end

    startEditing()
end

local function exit()
    if not isChanged then
        finish("CancelEdit")
        return
    end

    askPlayer("Leave without saving? Everything you changed goes back, and you pay nothing.", "LEAVE", "KEEP BUILDING", function()
        ask.Visible = false
        finish("CancelEdit")
    end, function()
        ask.Visible = false
    end)
end

-- The button is in Hud.client.lua.
player:GetAttributeChangedSignal("WantsToBuild"):Connect(function()
    if player:GetAttribute("WantsToBuild") then
        player:SetAttribute("WantsToBuild", nil)
        open()
    end
end)

thingsButton.Activated:Connect(function()
    openThings()
end)
shopButton.Activated:Connect(function()
    openShop()
end)
saveButton.Activated:Connect(function()
    if #getBill().Lines > 0 then
        openBill()
    else
        finish("SaveEdit")
    end
end)
exitButton.Activated:Connect(exit)

for _, window in ipairs({ shopWindow, thingsWindow, billWindow }) do
    window.Close.Activated:Connect(function()
        showWorld()
    end)
end

placeButton.Activated:Connect(place)
rotateButton.Activated:Connect(rotate)
cancelButton.Activated:Connect(cancel)

storeyButton.Activated:Connect(function()
    showStorey(storey % restaurant.Building.Storeys + 1)
    showWorld()
end)

sellButton.Activated:Connect(function()
    if selection and selection.Uid and request("SellFurniture", { Uid = selection.Uid }) then
        select(nil)
    end
end)

storeButton.Activated:Connect(function()
    if selection and selection.Uid and request("StoreFurniture", { Uid = selection.Uid }) then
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
