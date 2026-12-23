
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CustomerService = require(script.Parent.CustomerService)
local DishModel = require(script.Parent.DishModel)
local IngredientCatalog = require(script.Parent.IngredientCatalog)
local KitchenRules = require(script.Parent.KitchenRules)
local LayoutRules = require(ReplicatedStorage.Shared.LayoutRules)
local PlayerProfileService = require(script.Parent.PlayerProfileService)
local RestaurantProfileService = require(script.Parent.RestaurantProfileService)
local StandardMenu = require(script.Parent.StandardMenu)

local KitchenService = {}

local SCALE = LayoutRules.SCALE
local MAX_STATION_DISTANCE = 18
local MAX_ITEMS = 10
local HELPER_SHARE = 0.3 -- part of each sale a helping player earns
local CUT_COOLDOWN = 0.12
local MAX_PAPERS = 6

local BOARD_OFFSET = CFrame.new(-0.5 * SCALE, 0.16 * SCALE, 0)
local PAN_OFFSET = CFrame.new(-0.7 * SCALE, 0.25 * SCALE, -0.7 * SCALE)

local ACTIONS = {
    Cashier = "Print bills",
    Bills = "Take a bill",
    Storage = "Open the fridge",
    Prep = "Chop",
    Stove = "Put in the pan",
    Plate = "Put on a plate",
}

local event

-- [player] = { Order, Items, Plate, Tool, Station }
-- Order is the bill they follow. Items are in their hands, Plate is a list or nil.
local cooks = {}

-- [station] = { Item, Cuts, CutAt }
local boards = {}

-- [station] = { Method, Entries = { { Item, From, Heat } }, Doneness }
local pans = {}

local function getCook(player)
    local cook = cooks[player]

    if not cook then
        cook = { Items = {} }
        cooks[player] = cook
    end

    return cook
end

local function toast(player, text)
    event:FireClient(player, "Toast", text)
end

local function canCook(player, model)
    return model:GetAttribute("OwnerUserId") == player.UserId
        or model:GetAttribute("Helper_" .. player.UserId) == true
end

local function getModel(station)
    return Workspace.Restaurants:FindFirstChild(
        "Restaurant_" .. station:GetAttribute("OwnerUserId")
    )
end

local function getProfile(model)
    return RestaurantProfileService:GetRestaurant(model:GetAttribute("RestaurantId"))
end

local function isNear(player, station)
    local character = player.Character

    return character ~= nil and station:IsDescendantOf(Workspace)
        and (character:GetPivot().Position - station.Position).Magnitude <= MAX_STATION_DISTANCE
end

---------------------------------------------------------------- what the player sees

local function updateHands(player)
    local cook = getCook(player)

    if cook.Tool then
        cook.Tool:Destroy()
        cook.Tool = nil
    end

    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local items = cook.Plate or cook.Items

    if not humanoid or #items == 0 then
        return
    end

    local container = "Tray"

    if cook.Plate then
        container = DishModel.GetContainer(cook.Plate)
    end

    cook.Tool = DishModel.CreateTool(cook.Plate and "Dish" or "Ingredients", items, container)
    cook.Tool.Parent = player:FindFirstChildOfClass("Backpack")
    humanoid:EquipTool(cook.Tool)
end

local function getPlaces(player, cook)
    local places = {
        Hands = cook.Items, Plate = cook.Plate or {}, Board = {}, Pan = {}, Friends = {},
    }
    local model = cook.Order.Model

    for station, board in pairs(boards) do
        if getModel(station) == model then
            table.insert(places.Board, board.Item)
        end
    end

    for station, pan in pairs(pans) do
        if getModel(station) == model then
            for _, entry in ipairs(pan.Entries) do
                table.insert(places.Pan, entry.Item)
            end
        end
    end

    for other, otherCook in pairs(cooks) do
        if other ~= player and otherCook.Order == cook.Order then
            for _, items in ipairs({ otherCook.Items, otherCook.Plate or {} }) do
                for _, item in ipairs(items) do
                    table.insert(places.Friends, item)
                end
            end
        end
    end

    return places
end

local function sendStatus(player)
    local cook = getCook(player)
    local status = { Holding = #cook.Items > 0 or cook.Plate ~= nil }
    local order = cook.Order

    if order then
        local step, text, lines = KitchenRules.GetGuide(order.Recipe, getPlaces(player, cook))

        status.Bill = {
            Number = order.Number,
            Dish = order.Recipe.Name,
            Method = order.Recipe.Method,
            Lines = lines,
            Step = step,
            Text = text,
            Tip = StandardMenu.GetTip(getProfile(order.Model), order.Recipe),
            Customer = order.Customer,
            OwnerUserId = order.Model:GetAttribute("OwnerUserId"),
            SecondsLeft = CustomerService:GetSecondsLeft(order),
        }
    end

    event:FireClient(player, "Status", status)
end

-- Friends share the board and the pan, so their guides change too.
local function sendStatusToKitchen(model)
    for player, cook in pairs(cooks) do
        if cook.Order and cook.Order.Model == model then
            sendStatus(player)
        end
    end
end

---------------------------------------------------------------- bills

local function addPaper(folder, station, order, offset)
    local paper = Instance.new("Part")
    paper.Size = Vector3.new(0.55, 0.75, 0.03) * SCALE
    paper.Color = Color3.fromRGB(252, 250, 240)
    paper.Material = Enum.Material.SmoothPlastic
    paper.Anchored = true
    paper.CanCollide = false
    paper.CanQuery = false
    paper.CFrame = station.CFrame * offset

    local gui = Instance.new("SurfaceGui")
    gui.Face = Enum.NormalId.Front
    gui.CanvasSize = Vector2.new(110, 150)
    gui.Parent = paper

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.TextColor3 = Color3.fromRGB(40, 36, 32)
    label.TextScaled = true
    label.Font = Enum.Font.Code
    label.Text = "#" .. order.Number .. "\n" .. order.Recipe.Name
    label.Parent = gui

    paper.Parent = folder
end

-- New bills lie at the cashier, printed ones hang in the kitchen.
local function showBills(model)
    for _, station in ipairs(CollectionService:GetTagged("KitchenStation")) do
        local step = station:GetAttribute("Step")

        if (step == "Cashier" or step == "Bills") and getModel(station) == model then
            local hasBills = station:GetAttribute("HasBills")
            local old = station:FindFirstChild("Papers")

            if old then
                old:Destroy()
            end

            local folder = Instance.new("Folder")
            folder.Name = "Papers"
            local count = 0

            for _, order in ipairs(CustomerService:GetOrders(model)) do
                if order.Printed == hasBills and count < MAX_PAPERS then
                    local x = -1.5 + count * 0.6
                    count += 1
                    addPaper(folder, station, order, step == "Bills"
                        and CFrame.new(x * SCALE, 1.15 * SCALE, -0.1 * SCALE)
                        or CFrame.new(x * SCALE, 0.05 * SCALE, -0.6 * SCALE) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(math.rad(90), 0, 0))
                end
            end

            folder.Parent = station
        end
    end
end

local function stopFollowing(player)
    local cook = getCook(player)
    local order = cook.Order
    cook.Order = nil

    if not order then
        return
    end

    for _, other in pairs(cooks) do
        if other.Order == order then
            return
        end
    end

    -- Nobody has this bill any more, so it goes back on the rail.
    CustomerService:ReleaseOrder(order)
end

local function takeBill(player, number)
    local cook = getCook(player)
    local station = cook.Station

    if not station or not station:GetAttribute("HasBills") or not isNear(player, station) then
        return
    end

    local model = getModel(station)

    if not model or not canCook(player, model) then
        return
    end

    for _, order in ipairs(CustomerService:GetOrders(model)) do
        if order.Number == number and order.Printed and not order.ByChef then
            if cook.Order ~= order then
                stopFollowing(player)
                cook.Order = order
                CustomerService:TakeOrder(order)
            end

            sendStatusToKitchen(model)
            return
        end
    end

    toast(player, "That bill is gone")
end

---------------------------------------------------------------- stations

local function takeIngredient(player, id)
    local cook = getCook(player)
    local station = cook.Station

    if type(id) ~= "string" or not IngredientCatalog.Get(id)
        or not station or station:GetAttribute("Step") ~= "Storage" or not isNear(player, station) then
        return
    end

    if #cook.Items >= MAX_ITEMS then
        toast(player, "Your hands are full")
        return
    end

    local quantity = 1

    for _, wanted in ipairs(cook.Order and cook.Order.Recipe.Ingredients or {}) do
        if wanted.IngredientId == id then
            quantity = wanted.Quantity
        end
    end

    for _, item in ipairs(cook.Items) do
        if item.Id == id then
            toast(player, "You already have that")
            return
        end
    end

    table.insert(cook.Items, { Id = id, Quantity = quantity, Chopped = false, Heat = 0 })
    updateHands(player)
    sendStatus(player)
end

local function showKnife(station)
    local knife = station.Parent:FindFirstChild("Knife")

    if knife then
        local rest = knife:GetAttribute("Rest") or knife:GetPivot()
        knife:SetAttribute("Rest", rest)
        knife:PivotTo(station.CFrame * BOARD_OFFSET * CFrame.new(0, 0.7, 0) * CFrame.Angles(0, math.rad(90), 0))

        task.delay(0.07, function()
            knife:PivotTo(station.CFrame * BOARD_OFFSET * CFrame.new(0, 0.15, 0) * CFrame.Angles(0, math.rad(90), 0))
        end)
        task.delay(0.4, function()
            if not boards[station] then
                knife:PivotTo(rest)
            end
        end)
    end
end

local function chop(player, station)
    local cook = getCook(player)
    local board = boards[station]

    if not board then
        for index, item in ipairs(cook.Items) do
            if IngredientCatalog.Get(item.Id).Chop and not item.Chopped then
                table.remove(cook.Items, index)
                boards[station] = { Item = item, Cuts = 0, CutAt = 0 }
                DishModel.ShowOn(station, { item }, BOARD_OFFSET)
                updateHands(player)
                return
            end
        end

        toast(player, "You have nothing to chop")
        return
    end

    if os.clock() - board.CutAt < CUT_COOLDOWN then
        return
    end

    if #cook.Items >= MAX_ITEMS then
        toast(player, "Your hands are full")
        return
    end

    board.CutAt = os.clock()
    board.Cuts += 1
    showKnife(station)

    if board.Cuts < KitchenRules.CUTS then
        DishModel.ShowOn(station, { board.Item }, BOARD_OFFSET, board.Cuts + 1)
        return
    end

    board.Item.Chopped = true
    boards[station] = nil
    DishModel.ShowOn(station, {}, BOARD_OFFSET)
    table.insert(cook.Items, board.Item)
    updateHands(player)
end

local function getHeat(pan, entry)
    return entry.Heat + (os.clock() - entry.From) / KitchenRules.COOK_SECONDS[pan.Method]
end

-- Updates how the food in the pan looks. Returns true if something changed.
local function updatePan(station)
    local pan = pans[station]
    local items = {}
    local hottest = 0
    local looks = {}

    for _, entry in ipairs(pan and pan.Entries or {}) do
        entry.Item.Heat = getHeat(pan, entry)
        entry.Item.Method = pan.Method
        hottest = math.max(hottest, entry.Item.Heat)
        table.insert(items, entry.Item)
        table.insert(looks, entry.Item.Id .. KitchenRules.GetDoneness(entry.Item.Heat))
    end

    local label = station.PanSign.Label
    station.PanSign.Enabled = pan ~= nil

    if pan then
        local doneness = KitchenRules.GetDoneness(hottest)
        label.Text = pan.Method .. "  •  " .. doneness
        label.BackgroundColor3 = doneness == "READY" and Color3.fromRGB(104, 166, 119)
            or hottest > 1 and Color3.fromRGB(190, 70, 60)
            or Color3.fromRGB(62, 58, 52)
        station.Smoke.Enabled = hottest > 1.6
    else
        station.Smoke.Enabled = false
    end

    local look = table.concat(looks, ",")

    if look == station:GetAttribute("Look") then
        return false
    end

    station:SetAttribute("Look", look)
    DishModel.ShowOn(station, items, PAN_OFFSET)

    return true
end

local function putInPan(player, station)
    local cook = getCook(player)
    local method = cook.Order and cook.Order.Recipe.Method
    local pan = pans[station]

    if not method then
        toast(player, "Take a bill first")
        return
    elseif method == "Fresh" then
        toast(player, "This dish is served fresh, without cooking")
        return
    elseif pan and pan.Method ~= method then
        toast(player, "Something else is cooking here")
        return
    end

    for index, item in ipairs(cook.Items) do
        if item.Heat < 1 then
            table.remove(cook.Items, index)

            if not pan then
                pan = { Method = method, Entries = {} }
                pans[station] = pan
            end

            table.insert(pan.Entries, { Item = item, Heat = item.Heat, From = os.clock() })
            updatePan(station)
            updateHands(player)
            return
        end
    end

    toast(player, pan and "Press F to take the food off" or "You have nothing to cook")
end

local function takeOffPan(player, station)
    local cook = getCook(player)
    local pan = pans[station]

    if not pan then
        toast(player, "The pan is empty")
        return
    elseif #cook.Items + #pan.Entries > MAX_ITEMS then
        toast(player, "Your hands are full")
        return
    end

    updatePan(station)

    for _, entry in ipairs(pan.Entries) do
        table.insert(cook.Items, entry.Item)
    end

    pans[station] = nil
    updatePan(station)
    updateHands(player)
end

local function putOnPlate(player)
    local cook = getCook(player)
    local item = table.remove(cook.Items, 1)

    if not item then
        toast(player, cook.Plate and "Serve it at the table" or "You have no food to put on a plate")
        return
    end

    cook.Plate = cook.Plate or {}
    table.insert(cook.Plate, item)
    updateHands(player)
end

local function onStation(player, station, isSecondAction)
    local model = getModel(station)

    if not model or not canCook(player, model) then
        toast(player, "Ask the owner to add you as a helper: MANAGE > Staff")
        return
    end

    local step = station:GetAttribute("Step")
    local cook = getCook(player)
    cook.Station = station

    if step == "Cashier" and not station:GetAttribute("HasBills") then
        local count = CustomerService:PrintBills(model)
        toast(player, count > 0 and count .. " printed in the kitchen" or "No new orders")
    elseif station:GetAttribute("HasBills") then
        local bills = {}

        for _, order in ipairs(CustomerService:GetOrders(model)) do
            if order.Printed and not order.ByChef then
                table.insert(bills, {
                    Number = order.Number,
                    Dish = order.Recipe.Name,
                    Method = order.Recipe.Method,
                    Taken = order.Taken,
                    SecondsLeft = CustomerService:GetSecondsLeft(order),
                })
            end
        end

        if #bills == 0 then
            toast(player, model:GetAttribute("WaitingOrders") > 0
                and "Print the new orders at the cashier first" or "No bills yet")
        else
            event:FireClient(player, "OpenBills", bills)
        end
    elseif step == "Storage" then
        event:FireClient(player, "OpenFridge")
    elseif step == "Prep" then
        chop(player, station)
    elseif step == "Stove" and isSecondAction then
        takeOffPan(player, station)
    elseif step == "Stove" then
        putInPan(player, station)
    elseif step == "Plate" then
        putOnPlate(player)
    end

    sendStatusToKitchen(model)
    sendStatus(player)
end

---------------------------------------------------------------- serving

local function onServeRequested(player, order)
    local cook = getCook(player)

    if not canCook(player, order.Model) then
        toast(player, "Ask the owner to add you as a helper: MANAGE > Staff")
        return
    elseif not cook.Plate then
        toast(player, "Bring a plate with " .. order.Recipe.Name)
        return
    end

    local isHelper = order.Model:GetAttribute("OwnerUserId") ~= player.UserId
    local quality, problem = KitchenRules.Judge(order.Recipe, cook.Plate)
    local review = CustomerService:Serve(order, quality, isHelper and HELPER_SHARE or 0, problem)

    if not review then
        return
    end

    cook.Plate = nil
    updateHands(player)

    for other, otherCook in pairs(cooks) do
        if otherCook.Order == order then
            otherCook.Order = nil
            sendStatus(other)
        end
    end

    sendStatus(player)

    local restaurant = getProfile(order.Model)
    local unlocked = StandardMenu.OnServed(restaurant, order.Recipe, quality)

    if unlocked then
        order.Model:SetAttribute("MenuSize", #restaurant.Menu.Items)
    end

    local text = string.format("%.1f ★  %s", review.Overall, review.Comment)
    local profile = PlayerProfileService:GetProfile(player)

    if isHelper and profile then
        profile.Economy.Cash += review.Cut
        toast(player, text .. "  You earned ฿" .. review.Cut)
    else
        toast(player, text .. "  +฿" .. order.Price
            .. (review.Tip > 0 and " (tip ฿" .. review.Tip .. ")" or "")
            .. (unlocked and "\nNew dish: " .. unlocked.Name .. "!" or ""))
    end
end

local function onOrderCancelled(order)
    for player, cook in pairs(cooks) do
        if cook.Order == order then
            cook.Order = nil
            sendStatus(player)
            toast(player, "The customer got tired of waiting and left")
        end
    end
end

---------------------------------------------------------------- set-up

local function addPrompt(station, name, action, key, offset)
    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = name
    prompt.ActionText = action
    prompt.ObjectText = ""
    prompt.KeyboardKeyCode = key
    prompt.RequiresLineOfSight = false
    prompt.MaxActivationDistance = 10
    prompt.UIOffset = offset
    prompt.Parent = station

    return prompt
end

local function setUpStation(station)
    local step = station:GetAttribute("Step")

    addPrompt(station, "StationPrompt", ACTIONS[station:GetAttribute("HasBills") and "Bills" or step], Enum.KeyCode.E, Vector2.new(0, 0))
        .Triggered:Connect(function(player)
            onStation(player, station, false)
        end)

    if step == "Stove" then
        local prompt = addPrompt(station, "TakeOffPrompt", "Take the food off", Enum.KeyCode.F, Vector2.new(0, 80))
        prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
        prompt.Triggered:Connect(function(player)
            onStation(player, station, true)
        end)

        local sign = Instance.new("BillboardGui")
        sign.Name = "PanSign"
        sign.Size = UDim2.fromOffset(150, 30)
        sign.StudsOffset = Vector3.new(0, 2.6, 0)
        sign.AlwaysOnTop = true
        sign.MaxDistance = 60
        sign.Enabled = false

        local label = Instance.new("TextLabel")
        label.Name = "Label"
        label.Size = UDim2.fromScale(1, 1)
        label.TextColor3 = Color3.fromRGB(250, 246, 236)
        label.TextSize = 14
        label.Font = Enum.Font.GothamBold
        label.Parent = sign
        sign.Parent = station

        local smoke = Instance.new("Smoke")
        smoke.Color = Color3.fromRGB(60, 58, 56)
        smoke.Opacity = 0.25
        smoke.RiseVelocity = 4
        smoke.Size = 1
        smoke.Enabled = false
        smoke.Parent = station
    end

    station.Destroying:Connect(function()
        boards[station] = nil
        pans[station] = nil
    end)
end

-- Clears the player's hands and gives the bill back.
function KitchenService:DropJob(player)
    local cook = getCook(player)

    stopFollowing(player)
    cook.Items = {}
    cook.Plate = nil
    updateHands(player)
    sendStatus(player)
end

-- Helpers are only for this visit; nothing is saved.
function KitchenService:SetHelper(model, player, isHelper)
    model:SetAttribute("Helper_" .. player.UserId, isHelper or nil)

    if isHelper then
        toast(player, "You can now cook at " .. model:GetAttribute("RestaurantName")
            .. " and earn " .. HELPER_SHARE * 100 .. "% of each dish you serve")
        return
    end

    local order = getCook(player).Order

    if order and order.Model == model then
        KitchenService:DropJob(player)
        toast(player, "You are no longer a helper here")
    end
end

function KitchenService:Init()
    event = Instance.new("RemoteEvent")
    event.Name = "KitchenEvent"
    event.Parent = ReplicatedStorage

    event.OnServerEvent:Connect(function(player, action, value)
        if action == "TakeBill" then
            takeBill(player, value)
        elseif action == "TakeIngredient" then
            takeIngredient(player, value)
        elseif action == "ThrowAway" then
            local cook = getCook(player)
            cook.Items = {}
            cook.Plate = nil
            updateHands(player)
            sendStatus(player)
        end
    end)

    CustomerService.OnServeRequested = onServeRequested
    CustomerService.OnOrderCancelled = onOrderCancelled
    CustomerService.OnOrdersChanged = showBills
    CustomerService.OnNoSeat = function(model)
        local owner = Players:GetPlayerByUserId(model:GetAttribute("OwnerUserId"))

        if owner then
            toast(owner, "A customer left angry: there was no free table")
        end
    end

    CollectionService:GetInstanceAddedSignal("KitchenStation"):Connect(setUpStation)

    Workspace.Restaurants.ChildAdded:Connect(function(model)
        local owner = Players:GetPlayerByUserId(model:GetAttribute("OwnerUserId"))

        if owner then
            toast(owner, "Welcome to your restaurant!")
        end
    end)

    local function onPlayer(player)
        player.CharacterAdded:Connect(function()
            updateHands(player)
        end)
    end

    Players.PlayerAdded:Connect(onPlayer)

    for _, player in ipairs(Players:GetPlayers()) do
        onPlayer(player)
    end

    Players.PlayerRemoving:Connect(function(player)
        if cooks[player] then
            stopFollowing(player)
            cooks[player] = nil
        end
    end)

    task.spawn(function()
        while true do
            task.wait(0.25)

            for station in pairs(pans) do
                if updatePan(station) then
                    sendStatusToKitchen(getModel(station))
                end
            end

            -- A helper's bill ends when the owner leaves the game.
            for player, cook in pairs(cooks) do
                if cook.Order and not cook.Order.Model:IsDescendantOf(Workspace) then
                    cook.Order = nil
                    sendStatus(player)
                end
            end
        end
    end)

    print("[Kitchen] Service initialized")
end

return KitchenService
