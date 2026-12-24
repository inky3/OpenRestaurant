
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Money = require(ReplicatedStorage.Shared.Money)
local CaseService = require(script.Parent.CaseService)
local CookingRules = require(script.Parent.CookingRules)
local CustomerService = require(script.Parent.CustomerService)
local DeliveryService = require(script.Parent.DeliveryService)
local GoalService = require(script.Parent.GoalService)
local HiringService = require(script.Parent.HiringService)
local DishModel = require(ReplicatedStorage.Shared.DishModel)
local EmployeeRules = require(script.Parent.EmployeeRules)
local FurnitureCatalog = require(ReplicatedStorage.Shared.FurnitureCatalog)
local IngredientCatalog = require(ReplicatedStorage.Shared.IngredientCatalog)
local KitchenRules = require(script.Parent.KitchenRules)
local LayoutRules = require(ReplicatedStorage.Shared.LayoutRules)
local PlayerProfileService = require(script.Parent.PlayerProfileService)
local RestaurantProfileService = require(script.Parent.RestaurantProfileService)
local SkillCheck = require(ReplicatedStorage.Shared.SkillCheck)
local Sounds = require(script.Parent.Sounds)
local StandardMenu = require(script.Parent.StandardMenu)
local Stock = require(script.Parent.Stock)

local KitchenService = {}

local SCALE = LayoutRules.SCALE
local MAX_STATION_DISTANCE = 18
local MAX_ITEMS = 10
local MAX_BILLS = 5
local HELPER_SHARE = 0.3 -- part of each sale a helping player earns
local CUT_GAP = 0.35 -- between two cuts
local CUT_PATIENCE = 3600 -- the food on the board waits
local LATE_SECONDS = 0.4 -- a press at the last moment still has to reach the server
local MAX_PAPERS = 3
local MAX_LAG_SECONDS = 1
local DRAWER_SECONDS = 1.5
local FILL_SECONDS = 8 -- the heat waits this long for the next ingredient
local CUT_ANIMATION = "rbxassetid://522635514"


local ACTIONS = {
    Cashier = "Open the cashier",
    Bills = "Take a bill",
    Storage = "Open the fridge",
    Prep = "Chop",
    Stove = "Cook",
    Plate = "Put on a plate",
    Case = "Cook for the display case",
}

local event

-- [player] = { Order, Queue, Items, Plate, Tool, Station }
-- Order is the bill they follow, and Queue the ones they picked for later, the next one first. Items are in their hands, Plate is a list or nil.
local cooks = {}

-- [station] = { Item, Cuts, CutAt }
local boards = {}

-- What the prompt of a special station says
local SPECIAL_ACTIONS = {
    NoodlePot = "Boil noodles",
    Oven = "Bake",
    Microwave = "Heat up",
    CoffeeMachine = "Brew coffee",
    Grinder = "Grind coffee",
    Mixer = "Mix the dough",
    DisplayCase = "Take cake",
}

local SIGN_COLOR = Color3.fromRGB(255, 250, 240)
local OVERCOOKED_COLOR = Color3.fromRGB(255, 110, 90)

-- [station] = { Method, Entries = { { Item, From, Heat, Seconds } }, Danger }
-- Seconds is how long it takes to be ready. See SkillCheck for Danger.
local pans = {}

local function getCook(player)
    local cook = cooks[player]

    if not cook then
        cook = { Items = {}, Queue = {} }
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

    local container, grade = "Tray", nil

    if cook.Plate then
        container = DishModel.GetContainer(cook.Plate)
        grade = KitchenRules.GetGrade(cook.Plate)
    end

    cook.Tool = DishModel.CreateTool(cook.Plate and "Dish" or "Ingredients", items, container, grade and grade.Name)
    cook.Tool.Parent = player:FindFirstChildOfClass("Backpack")
    humanoid:EquipTool(cook.Tool)
end

-- Everybody sees the food fly from one part to the other. offset is from the target.
local function fly(items, from, to, offset)
    if from and to and #items > 0 then
        event:FireAllClients("Fly", { Items = table.clone(items), From = from, To = to, Offset = offset })
    end
end

local function getRoot(player)
    return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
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

local function getPanOffset(station)
    return CFrame.new(station:GetAttribute("Pan") * SCALE)
end

local function getSpecials(model)
    return KitchenRules.GetSpecials(getProfile(model).Building.Furniture)
end

-- See KitchenRules.GetGuide. The player has to have a bill.
local function getGuide(player)
    local cook = getCook(player)
    local order = cook.Order

    return KitchenRules.GetGuide(order.Recipe, getPlaces(player, cook), getSpecials(order.Model))
end

local function getDishNames(order)
    local names = {}

    for index = order.Served + 1, #order.Recipes do
        table.insert(names, order.Recipes[index].Name)
    end

    return names
end

local function sendStatus(player)
    local cook = getCook(player)
    local status = { Holding = #cook.Items > 0 or cook.Plate ~= nil }
    local order = cook.Order

    -- For the fridge window
    if cook.Station and cook.Station:GetAttribute("Step") == "Storage" and cook.Station:IsDescendantOf(Workspace) then
        local profile = getProfile(getModel(cook.Station))
        status.Stock = Stock.Of(profile)
        status.OnMenu = {}

        for _, recipe in ipairs(profile.Menu.Items) do
            for _, item in ipairs(recipe.Ingredients) do
                status.OnMenu[item.IngredientId] = true
            end
        end
    end

    status.Queue = {}

    for _, waiting in ipairs(cook.Queue) do
        table.insert(status.Queue, {
            Number = waiting.Number, Dish = getDishNames(waiting)[1],
            SecondsLeft = not waiting.IsForCase and CustomerService:GetSecondsLeft(waiting) or nil,
        })
    end

    if order then
        local step, text, lines, special = getGuide(player)

        local allNames = {}

        for _, recipe in ipairs(order.Recipes) do
            table.insert(allNames, recipe.Name)
        end

        status.Bill = {
            Number = order.Number,
            Dish = order.Recipe.Name,
            Method = order.Recipe.Method,
            Ingredients = order.Recipe.Ingredients,
            Lines = lines,
            Step = step,
            Special = special,
            Text = text,
            Price = order.Price,
            Position = order.Served + 1,
            Dishes = allNames,
            Tip = StandardMenu.GetTip(getProfile(order.Model), order.Recipe),
            Customer = order.Customer,
            OwnerUserId = order.Model:GetAttribute("OwnerUserId"),
            SecondsLeft = not order.IsForCase and CustomerService:GetSecondsLeft(order) or nil,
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

-- The dishes that are still to come
local function addPaper(folder, station, order, offset)
    local paper = Instance.new("Part")
    paper.Size = Vector3.new(0.85, 1.15, 0.03) * SCALE
    paper.Color = Color3.fromRGB(252, 250, 240)
    paper.Material = Enum.Material.SmoothPlastic
    paper.Anchored = true
    paper.CanCollide = false
    paper.CanQuery = false
    paper.CFrame = station.CFrame * offset

    local gui = Instance.new("SurfaceGui")
    gui.Face = Enum.NormalId.Front
    gui.CanvasSize = Vector2.new(340, 460)
    gui.Parent = paper

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.TextColor3 = Color3.fromRGB(40, 36, 32)
    label.TextScaled = true
    label.Font = Enum.Font.Code
    label.Text = "#" .. order.Number .. "\n" .. table.concat(getDishNames(order), "\n")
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
                    local x = -1.4 + count * 0.95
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
    local orders = cook.Queue
    table.insert(orders, 1, cook.Order)
    cook.Order, cook.Queue = nil, {}

    for _, order in ipairs(orders) do
        local isTaken = false

        for _, other in pairs(cooks) do
            isTaken = isTaken or other.Order == order or table.find(other.Queue, order) ~= nil
        end

        -- Nobody has this bill any more, so it goes back on the rail.
        if not isTaken then
            CustomerService:ReleaseOrder(order)
        end
    end
end

-- This bill is done or gone. The next one the player picked is up.
local function finishBill(cook, order)
    if cook.Order == order then
        cook.Order = table.remove(cook.Queue, 1)
        return true
    end

    local index = table.find(cook.Queue, order)

    if index then
        table.remove(cook.Queue, index)
    end

    return index ~= nil
end

-- Puts one more bill at the end of the player's list. Returns false if it is full.
local function addBill(player, order)
    local cook = getCook(player)

    if #cook.Queue + (cook.Order and 1 or 0) >= MAX_BILLS then
        toast(player, "You already have " .. MAX_BILLS .. " bills. Serve one first")
        return false
    end

    if cook.Order then
        table.insert(cook.Queue, order)
    else
        cook.Order = order
    end

    return true
end

local showBillWindow -- below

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
            if cook.Order ~= order and not table.find(cook.Queue, order) and addBill(player, order) then
                CustomerService:TakeOrder(order)
            end

            sendStatusToKitchen(model)
            showBillWindow(player, station)
            return
        end
    end

    toast(player, "That bill is gone")
end

---------------------------------------------------------------- stations

local function isAtStorage(player)
    local station = getCook(player).Station

    return station and station:GetAttribute("Step") == "Storage" and isNear(player, station)
end

-- Returns a problem for the player, or nil.
local function addToHands(cook, id)
    if #cook.Items >= MAX_ITEMS then
        return "Your hands are full"
    end

    local quantity = 1

    for _, wanted in ipairs(cook.Order and cook.Order.Recipe.Ingredients or {}) do
        if wanted.IngredientId == id then
            quantity = wanted.Quantity
        end
    end

    for _, item in ipairs(cook.Items) do
        if item.Id == id then
            return "You already have that"
        end
    end

    if not Stock.Take(Stock.Of(getProfile(getModel(cook.Station))), id, quantity) then
        return "No " .. IngredientCatalog.Get(id).Name:lower() .. " left. Order more: MANAGE > Order"
    end

    table.insert(cook.Items, { Id = id, Quantity = quantity, Chopped = false, Heat = 0 })
end

local function takeIngredient(player, id)
    if type(id) ~= "string" or not IngredientCatalog.Get(id) or not isAtStorage(player) then
        return
    end

    local special = IngredientCatalog.Get(id).Special

    if special == "DisplayCase" and getSpecials(getModel(getCook(player).Station))[special] then
        toast(player, "Take that from the cake cabinet")
        return
    end

    local problem = addToHands(getCook(player), id)

    if problem then
        toast(player, problem)
        return
    end

    local cook = getCook(player)
    Sounds.Play(cook.Station, "PickUp")
    fly({ cook.Items[#cook.Items] }, cook.Station, getRoot(player))
    updateHands(player)
    sendStatus(player)
end

-- Everything on the bill that is still in this fridge or display.
local function takeAll(player)
    local cook = getCook(player)

    if not cook.Order or not isAtStorage(player) then
        return
    end

    local _, _, lines = getGuide(player)
    local count = 0
    local problem

    for _, line in ipairs(lines) do
        if line.IsMissing and line.Special == cook.Station:GetAttribute("Special") then
            local lineProblem = addToHands(cook, line.Id)

            problem = problem or lineProblem
            count += (lineProblem and 0 or 1)

            if not lineProblem then
                fly({ cook.Items[#cook.Items] }, cook.Station, getRoot(player))
            end
        end
    end

    if problem or count == 0 then
        toast(player, problem or "Nothing on your bill comes from here")
    end

    if count == 0 then
        return
    end

    Sounds.Play(cook.Station, "PickUp")
    updateHands(player)
    sendStatus(player)
end

local function playCutAnimation(player)
    local cook = getCook(player)
    local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
    local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")

    if not animator or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
        return
    end

    -- One track per character: Roblox allows only 256 on one animator.
    if cook.Animator ~= animator then
        local animation = Instance.new("Animation")
        animation.AnimationId = CUT_ANIMATION
        cook.Animator = animator
        cook.CutTrack = animator:LoadAnimation(animation)
        cook.CutTrack.Priority = Enum.AnimationPriority.Action
    end

    cook.CutTrack:Play()
end

-- The slider of the skill check is shared through attributes, so a friend at the same
-- station sees it too. CheckFrom is nil when there is nothing to hit at the moment.
local function openCheck(station, from, seconds, text)
    station:SetAttribute("CheckCenter", 0.2 + math.random() * 0.6)
    station:SetAttribute("CheckText", text)
    station:SetAttribute("CheckUntil", from + seconds)
    station:SetAttribute("CheckFrom", from)
end

-- Counts one check for all food that is part of it. Trail is the names of all zones so
-- far, for the player to see.
local function score(station, items, zone)
    station:SetAttribute("CheckFrom", nil)
    station:SetAttribute("Trail", (station:GetAttribute("Trail") or "") .. zone.Name .. ",")

    for _, item in ipairs(items) do
        item.Checks = (item.Checks or 0) + 1
        item.Hits = (item.Hits or 0) + zone.Points
    end

    Sounds.Play(station, zone == SkillCheck.ZONES[1] and "Tip" or zone.Danger <= 0 and "Hit" or "Miss")
end

-- pressedAt is when the player pressed, on the clock both sides share. Returns the zone
-- they hit, or nil if this was not an answer to a check.
-- shortcut: a cheater can send a perfect time, compare with arrival time if that matters.
local function readPress(station, pressedAt)
    local from = station:GetAttribute("CheckFrom")
    local now = Workspace:GetServerTimeNow()

    if type(pressedAt) ~= "number" or not from or not (pressedAt >= from)
        or pressedAt > station:GetAttribute("CheckUntil")
        or math.abs(now - pressedAt) > MAX_LAG_SECONDS then
        return nil
    end

    return SkillCheck.GetZone(
        from, station:GetAttribute("CheckCenter"), station:GetAttribute("SkillZone"), pressedAt
    )
end

local function askForCut(station)
    openCheck(station, Workspace:GetServerTimeNow() + CUT_GAP, CUT_PATIENCE,
        station:GetAttribute("Special") == "Mixer" and "Mix!" or station:GetAttribute("Special") == "Grinder" and "Grind!" or "Cut!")
end

-- Does the player hold something on the bill that goes in here next?
local function isWanted(player, station)
    local order = getCook(player).Order

    if not order or order.Model ~= getModel(station) then
        return false
    end

    local _, _, lines = getGuide(player)

    for _, line in ipairs(lines) do
        if not line.IsMissing and line.Place == station:GetAttribute("Step") and line.Special == station:GetAttribute("Special") then
            return true
        end
    end

    return false
end

-- Puts the next uncut food on the board. If there is only food for another station, it
-- returns the name of that one.
-- id: only this ingredient, or nil for the first one that fits
local function fillBoard(player, station, id)
    local cook = getCook(player)
    local specials = getSpecials(getModel(station))
    local other

    for index, item in ipairs(cook.Items) do
        local ingredient = IngredientCatalog.Get(item.Id)
        local special = specials[ingredient.Special or ""] and ingredient.Special or nil

        local needsPrep = KitchenRules.NeedsPrep(item.Id, specials) and not item.Chopped and (not id or item.Id == id)

        if needsPrep and special ~= station:GetAttribute("Special") then
            other = FurnitureCatalog.Get(special or "PrepCounter").Name:lower()
        elseif needsPrep then
            table.remove(cook.Items, index)
            fly({ item }, getRoot(player), station, getPanOffset(station).Position)
            boards[station] = { Item = item, Cuts = 0 }
            station:SetAttribute("Trail", nil)
            station:SetAttribute("IsCutting", true)
            DishModel.ShowOn(station, { item }, getPanOffset(station), 1)
            askForCut(station)
            return
        end
    end

    return other
end

-- Every cut is a skill check. pressedAt is nil for the first press at the station.
local function chop(player, station, pressedAt, id)
    local cook = getCook(player)
    local board = boards[station]

    if not board then
        local other = fillBoard(player, station, id)

        if boards[station] then
            Sounds.Play(station, "PickUp")
            updateHands(player)
        else
            toast(player, other and "Use the " .. other .. " for that" or "You have nothing to cut")
        end

        return
    end

    if #cook.Items >= MAX_ITEMS then
        toast(player, "Your hands are full")
        return
    end

    local zone = readPress(station, pressedAt)

    if not zone then
        return
    end

    board.Cuts += 1
    score(station, { board.Item }, zone)
    station:SetAttribute("CutCount", (station:GetAttribute("CutCount") or 0) + 1) -- moves the knife

    if station:GetAttribute("Special") == "Mixer" then
        Sounds.Play(station, "Stir")
    else
        playCutAnimation(player)
        Sounds.Play(station, "Chop")
    end

    if board.Cuts < KitchenRules.CUTS then
        DishModel.ShowOn(station, { board.Item }, getPanOffset(station), board.Cuts + 1)
        askForCut(station)
        return
    end

    board.Item.Chopped = true
    boards[station] = nil
    station:SetAttribute("IsCutting", nil)
    DishModel.ShowOn(station, {}, getPanOffset(station))
    table.insert(cook.Items, board.Item)
    fly({ board.Item }, station, getRoot(player))
    fillBoard(player, station)
    updateHands(player)
end

local function getHeat(entry)
    return entry.Heat + math.max(0, os.clock() - entry.From) / entry.Seconds
end

local function getItems(pan)
    local items = {}

    for _, entry in ipairs(pan.Entries) do
        table.insert(items, entry.Item)
    end

    return items
end

-- Bad hits and misses add up: first the food is overcooked, then it burns.
local function scorePan(station, zone)
    local pan = pans[station]

    score(station, getItems(pan), zone)
    pan.Danger += zone.Danger
    station:SetAttribute("Danger", pan.Danger)

    for _, entry in ipairs(pan.Entries) do
        entry.Item.IsOvercooked = entry.Item.IsOvercooked or pan.Danger >= SkillCheck.OVERCOOK_DANGER
    end

    if pan.Danger >= SkillCheck.BURN_DANGER then
        for _, entry in ipairs(pan.Entries) do
            entry.Heat, entry.From = KitchenRules.BURNT, os.clock()
        end

        Sounds.Play(station, "IntoPan")
    end
end

-- Opens the next slider, if there is one and it can still end before the food is ready.
-- Not pressing is a miss.
local function updateChecks(station)
    local pan = pans[station]
    local now = Workspace:GetServerTimeNow()

    if station:GetAttribute("CheckFrom") then
        if now <= station:GetAttribute("CheckUntil") + LATE_SECONDS then
            return
        end

        scorePan(station, SkillCheck.MISS)
    end

    local secondsLeft = 0

    for _, entry in ipairs(pan.Entries) do
        if entry.From > os.clock() then
            return -- something is still missing in the pan
        end

        secondsLeft = math.max(secondsLeft, (KitchenRules.READY - getHeat(entry)) * entry.Seconds)
    end

    -- Spread over the time that is left
    local free = secondsLeft - pan.ChecksLeft * SkillCheck.OPEN_SECONDS
    local gap = math.max(SkillCheck.MIN_GAP, free / (pan.ChecksLeft + 0.5) * (0.6 + math.random() * 0.6))

    if pan.ChecksLeft > 0 and gap + SkillCheck.OPEN_SECONDS <= secondsLeft then
        pan.ChecksLeft -= 1
        openCheck(station, now + gap, SkillCheck.OPEN_SECONDS, "Skill check!")
    end
end

-- Updates how the food in the pan looks. Returns true if something changed.
local function updatePan(station)
    local pan = pans[station]
    local items = {}
    local hottest = 0
    local coldest = math.huge
    local looks = {}

    for _, entry in ipairs(pan and pan.Entries or {}) do
        entry.Item.Heat = getHeat(entry)
        entry.Item.Method = pan.Method
        hottest = math.max(hottest, entry.Item.Heat)
        coldest = math.min(coldest, entry.Item.Heat)
        table.insert(items, entry.Item)
        table.insert(looks, entry.Item.Id .. KitchenRules.GetDoneness(entry.Item.Heat) .. tostring(entry.Item.IsOvercooked))
    end

    local sign = station.PanSign
    local spot = station.PanSpot
    sign.Enabled = pan ~= nil
    spot.Steam.Enabled = pan ~= nil
    spot.PointLight.Enabled = pan ~= nil
    Sounds.Cook(station, pan and pan.Method)

    if station:FindFirstChild("Pour") then
        station.Pour.Transparency = pan and 0.1 or 1
    end

    spot.Smoke.Enabled = hottest >= KitchenRules.BURNING
    spot.Fire.Enabled = hottest >= KitchenRules.BURNT

    if pan then
        -- Warn about the food that burns first, but it is only READY when all of it is.
        local shown = hottest >= KitchenRules.BURNING and hottest or coldest
        local doneness = KitchenRules.GetDoneness(shown)

        if doneness == "READY" and sign.Label.Text ~= "READY" then
            Sounds.Play(station, "Ready")
        end

        sign.Label.Text = doneness
        sign.Label.TextColor3 = pan.Danger >= SkillCheck.OVERCOOK_DANGER and OVERCOOKED_COLOR or SIGN_COLOR

        station:SetAttribute("IsReady", coldest >= KitchenRules.READY)
        updateChecks(station)
    else
        sign.Label.Text = ""
        station:SetAttribute("CheckFrom", nil)
    end

    local look = table.concat(looks, ",")

    if look == station:GetAttribute("Look") then
        return false
    end

    station:SetAttribute("Look", look)
    DishModel.ShowOn(station, items, getPanOffset(station))

    return true
end

local function takeOffPan(player, station)
    local cook = getCook(player)

    updatePan(station)

    if #cook.Items + #pans[station].Entries > MAX_ITEMS then
        toast(player, "Your hands are full")
        return
    end

    fly(getItems(pans[station]), station, getRoot(player))

    for _, entry in ipairs(pans[station].Entries) do
        table.insert(cook.Items, entry.Item)
    end

    pans[station] = nil
    updatePan(station)
    updateHands(player)
end

-- Tosses the food, which also makes all of it equally hot.
local function stir(station)
    local pan = pans[station]
    local items = {}
    local total = 0

    for _, entry in ipairs(pan.Entries) do
        total += getHeat(entry)
        table.insert(items, entry.Item)
    end

    for _, entry in ipairs(pan.Entries) do
        entry.Heat = total / #pan.Entries
        entry.From = os.clock()
    end

    Sounds.Play(station, "Stir")
    DishModel.ShowOn(station, items, getPanOffset(station) * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 1, 0.3))

    task.delay(0.15, function()
        if pans[station] == pan then
            station:SetAttribute("Look", nil)
            updatePan(station)
        end
    end)
end

-- One key does the next sensible thing: add the food, a skill check, or take it off.
local function useStove(player, station, pressedAt, id)
    local cook = getCook(player)
    local recipe = cook.Order and cook.Order.Recipe
    local method = recipe and recipe.Method
    local pan = pans[station]
    local specials = getSpecials(getModel(station))
    local toCook, unchopped = {}, nil

    for _, item in ipairs(cook.Items) do
        if item.Heat < KitchenRules.READY and recipe and KitchenRules.NeedsHeat(recipe, item.Id) then
            if KitchenRules.NeedsPrep(item.Id, specials) and not item.Chopped then
                unchopped = item
            else
                table.insert(toCook, item)
            end
        end
    end

    if #toCook > 0 and (not pan or pan.Method == method) then
        local best = KitchenRules.GetSpecial(recipe, "Stove")
        best = specials[best or ""] and best or nil

        if station:GetAttribute("Special") ~= best then
            toast(player, "Use the " .. FurnitureCatalog.Get(best or "Stove").Name:lower() .. " for this dish")
            return
        end

        if not pan then
            pan = { Method = method, Entries = {}, Danger = 0, ChecksLeft = KitchenRules.GetChecks(recipe) }
            pans[station] = pan
            station:SetAttribute("Trail", nil)
            station:SetAttribute("Danger", 0)
        end

        -- One at a time. The heat starts with the last one, or when nobody adds more.
        local item = toCook[1]
        local now = os.clock()

        for _, other in ipairs(toCook) do
            item = other.Id == id and other or item
        end

        table.remove(cook.Items, table.find(cook.Items, item))
        table.insert(pan.Entries, {
            Item = item, Heat = item.Heat, From = now,
            Seconds = KitchenRules.GetCookSeconds(recipe) / station:GetAttribute("Speed"),
        })
        fly({ item }, getRoot(player), station, getPanOffset(station).Position)

        local isComplete = true
        local _, _, lines = getGuide(player)

        for _, line in ipairs(lines) do
            isComplete = isComplete and not (line.Heat and line.Place)
        end

        for _, entry in ipairs(pan.Entries) do
            if entry.Item == item or entry.From > now then
                entry.From = isComplete and now or now + FILL_SECONDS
            end
        end

        Sounds.Play(station, "IntoPan")
        updatePan(station)
        updateHands(player)
    elseif pan then
        local coldest, hottest = math.huge, 0

        for _, entry in ipairs(pan.Entries) do
            coldest = math.min(coldest, getHeat(entry))
            hottest = math.max(hottest, getHeat(entry))
        end

        if pressedAt and station:GetAttribute("CheckFrom") then
            local zone = readPress(station, pressedAt)

            if zone then
                scorePan(station, zone)

                if pan.Danger < SkillCheck.BURN_DANGER then
                    stir(station)
                end
            end
        elseif coldest >= KitchenRules.READY or hottest >= KitchenRules.BURNING then
            takeOffPan(player, station)
        end
    elseif not method then
        toast(player, "Take a bill first")
    elseif method == "Fresh" then
        toast(player, "This dish is served fresh, without cooking")
    elseif unchopped then
        toast(player, (unchopped.Id == "flour" and "Mix the " or "Chop the ") .. IngredientCatalog.Get(unchopped.Id).Name:lower() .. " first")
    else
        toast(player, "You have nothing to cook")
    end
end

-- Puts everything that is done on the plate.
---------------------------------------------------------------- serving

-- What the player and their friends see when the dish has been served
local function onServed(player, order, recipe, dish, review)
    for other, otherCook in pairs(cooks) do
        -- The same bill goes on while there are more dishes on it.
        if order.Review and finishBill(otherCook, order) or otherCook.Order == order then
            sendStatus(other)
        end
    end

    local restaurant = getProfile(order.Model)
    local unlocked = StandardMenu.OnServed(restaurant, recipe, dish.Quality)

    if unlocked then
        order.Model:SetAttribute("MenuSize", #restaurant.Menu.Items)
    end

    local text = string.format("%.1f ★  %s", review.Overall, review.Comment)

    if dish.Grade and not dish.Problem then
        text = dish.Grade.Name .. " DISH   " .. text
    end

    local profile = PlayerProfileService:GetProfile(player)

    if dish.Share > 0 and profile then
        profile.Economy.Cash += review.Cut
        toast(player, text .. "  You earned " .. Money(review.Cut))
    else
        toast(player, text .. "  +" .. Money(review.Paid)
            .. (review.IsSpoiled and "  (half price, no tip)" or "")
            .. (review.Tip > 0 and "  tip " .. Money(review.Tip) or "")
            .. (review.SkillBonus > 0 and "  " .. dish.Grade.Name:lower() .. " cooking " .. Money(review.SkillBonus) or "")
            .. (getCook(player).Order and "\nNext: " .. getCook(player).Order.Recipe.Name or "")
            .. (unlocked and "\nNew dish: " .. unlocked.Name .. "!" or ""))
    end
end

-- The plate in the player's hands, for CustomerService:Serve
local function createDish(player, order)
    local plate = getCook(player).Plate
    local recipe = order.Recipe -- serving moves the bill on to the next dish
    local quality, problem, grade = KitchenRules.Judge(recipe, plate)
    local isHelper = order.Model:GetAttribute("OwnerUserId") ~= player.UserId
    local dish = {
        Plate = plate, Quality = quality, Problem = problem, Grade = grade,
        Share = isHelper and HELPER_SHARE or 0,
    }

    dish.OnServed = function(review)
        if player.Parent then
            GoalService:Count(player, "Cook")

            if grade and grade.Name == "PERFECT" and not problem then
                GoalService:Count(player, "Gold")
            end

            onServed(player, order, recipe, dish, review)
        end
    end

    return dish
end

local function emptyPlate(player)
    getCook(player).Plate = nil
    updateHands(player)
    sendStatus(player)
end

local function onServeRequested(player, order)
    if not canCook(player, order.Model) then
        toast(player, "Ask the owner to add you as a helper: MANAGE > Staff")
    elseif not getCook(player).Plate then
        toast(player, "Bring a plate with " .. order.Recipe.Name)
    elseif CustomerService:Serve(order, createDish(player, order)) then
        emptyPlate(player)
    end
end

-- A finished plate stays on the counter if there is somebody who brings it.
local function handToWaiter(player, station)
    local order = getCook(player).Order

    if not order or order.IsForCase or getGuide(player) ~= "Serve"
        or not EmployeeRules.HasRole(getProfile(order.Model).Employees, "Waiter") then
        return
    end

    CustomerService:SetReady(order, createDish(player, order), station)

    for other, otherCook in pairs(cooks) do
        if finishBill(otherCook, order) then
            sendStatus(other)
        end
    end

    emptyPlate(player)
    toast(player, "Your waiter brings it to the guest")
end

-- A complete dish: remembers the best stars for it, and celebrates the first time.
local function showFirstTime(player)
    local cook = getCook(player)
    local order = cook.Order
    local step = order and getGuide(player)

    if step ~= "Serve" and step ~= "Case" then
        return
    end

    local profile = getProfile(order.Model)
    local id = order.Recipe.RecipeId
    local stars = KitchenRules.GetStars(KitchenRules.Judge(order.Recipe, cook.Plate))
    local best = profile.DishStars[id]

    profile.DishStars[id] = math.max(best or 0, stars)

    if not best then
        event:FireClient(player, "FirstTime", { Recipe = order.Recipe, Name = order.Recipe.Name, Stars = stars })
    end
end

-- While something is still missing on the plate, it stands on the counter.
local function showPlate(player, station)
    local cook = getCook(player)

    DishModel.ShowOn(station, {}, getPanOffset(station))

    if cook.Plate and getGuide(player) == "Plate" then
        DishModel.PutDown(station.Food, cook.Plate, nil, station.CFrame * getPanOffset(station), SCALE * 0.7)
    end
end

-- id: only this ingredient, or nil for everything that is prepared
local function putOnPlate(player, station, id)
    local cook = getCook(player)
    local recipe = cook.Order and cook.Order.Recipe
    local plate = cook.Plate or {}
    local left, moved = {}, {}

    for _, item in ipairs(cook.Items) do
        local isWanted = not recipe

        for _, wanted in ipairs(recipe and recipe.Ingredients or {}) do
            isWanted = isWanted or wanted.IngredientId == item.Id
        end

        table.insert(isWanted and (not id or item.Id == id) and (not recipe or KitchenRules.IsPrepared(recipe, item))
            and moved or left, item)
    end

    if #moved == 0 then
        local _, text = nil, "You have no food to put on a plate"

        if recipe then
            _, text = getGuide(player)
        end

        toast(player, text)
        return
    end

    for _, item in ipairs(moved) do
        table.insert(plate, item)
    end

    fly(moved, getRoot(player), station)
    cook.Items = left
    cook.Plate = plate
    Sounds.Play(station, "Plate")
    updateHands(player)
    showFirstTime(player)
    showPlate(player, station)
    handToWaiter(player, station)
end

-- A plate that is done goes into the display case. Otherwise it shows what is in there and
-- what the player can cook for it.
local function useCase(player, station)
    local cook = getCook(player)
    local order = cook.Order
    local model = getModel(station)
    local profile = getProfile(model)

    if order and order.IsForCase and order.Model == model and cook.Plate then
        local quality, problem = KitchenRules.Judge(order.Recipe, cook.Plate)

        if problem then
            toast(player, problem .. " THROW IT AWAY and try again")
            return
        end

        fly(cook.Plate, getRoot(player), station)
        CaseService:Fill(model, profile, order.Recipe, cook.Plate, quality)
        GoalService:Count(player, "Cook")
        cook.Plate = nil
        finishBill(cook, order)
        updateHands(player)
        toast(player, CaseService.BATCH .. "x " .. order.Recipe.Name .. " in the display case. Guests can buy them now")
        return
    elseif cook.Plate or #cook.Items > 0 then
        toast(player, "Your hands are full")
        return
    end

    event:FireClient(player, "OpenCase", CaseService:Describe(profile))
end

-- A bill without a guest, for the display case
local function cookForCase(player, recipeId)
    local cook = getCook(player)
    local station = cook.Station

    if not station or station:GetAttribute("Step") ~= "Case" or not isNear(player, station)
        or not canCook(player, getModel(station)) then
        return
    end

    local recipe, problem = CaseService:GetBatch(getProfile(getModel(station)), recipeId)

    if not recipe then
        toast(player, problem)
        return
    end

    addBill(player, {
        Model = getModel(station), Recipe = recipe, Recipes = { recipe }, Served = 0, Number = 0, Price = recipe.Price,
        IsForCase = true, Taken = true, Printed = true,
    })
    sendStatus(player)
end

-- What the owner can take out at this station, or nil for anyone else and anywhere else
local function getTill(player, station)
    local model = getModel(station)

    if station:GetAttribute("Step") == "Cashier" and model and model:GetAttribute("OwnerUserId") == player.UserId then
        return getProfile(model).Business.Balance
    end
end

-- Every bill that a player can take, the most urgent one first. Place is where it is in
-- the player's own list, or nil.
function showBillWindow(player, station)
    local cook = getCook(player)
    local model = getModel(station)
    local step = station:GetAttribute("Step")
    local bills = {}

    for _, order in ipairs(CustomerService:GetOrders(model)) do
        if order.Printed and not order.ByChef then
            local ids = {}
            local names = getDishNames(order)
            local total = 0

            for index = order.Served + 1, #order.Recipes do
                total += order.Recipes[index].Price
            end

            for _, item in ipairs(order.Recipe.Ingredients) do
                table.insert(ids, item.IngredientId)
            end

            table.insert(bills, {
                Number = order.Number,
                Dish = order.Recipe.Name,
                Dishes = names,
                Method = order.Recipe.Method,
                Taken = order.Taken,
                Place = order == cook.Order and 1 or table.find(cook.Queue, order) and table.find(cook.Queue, order) + 1 or nil,
                SecondsLeft = CustomerService:GetSecondsLeft(order),
                Patience = CookingRules.PATIENCE_SECONDS,
                Price = total,
                Ingredients = ids,
            })
        end
    end

    if #bills == 0 and step == "Bills" then
        toast(player, model:GetAttribute("WaitingOrders") > 0
            and "Print the new orders at the cashier first" or "No bills yet")
    else
        table.sort(bills, function(a, b)
            return a.SecondsLeft < b.SecondsLeft
        end)
        event:FireClient(player, "OpenBills", { Till = getTill(player, station), Bills = bills })
    end
end

-- pressedAt is only for skill checks, see readPress.
local function onStation(player, station, pressedAt)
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
        event:FireClient(player, "OpenBills", { Till = getTill(player, station), Bills = {} })
    elseif station:GetAttribute("HasBills") then
        showBillWindow(player, station)
    elseif step == "Storage" and station:GetAttribute("Special") then
        takeAll(player)
    elseif step == "Storage" then
        Sounds.Play(station, "OpenFridge")
        sendStatus(player)
        event:FireClient(player, "OpenFridge")
    elseif not pressedAt and not boards[station] and isWanted(player, station) then
        Sounds.Play(station, "PickUp") -- they pick from the cards, see addItem
    elseif step == "Prep" then
        chop(player, station, pressedAt)
    elseif step == "Stove" then
        useStove(player, station, pressedAt)
    elseif step == "Case" then
        useCase(player, station)
    elseif step == "Plate" then
        putOnPlate(player, station)
    end

    sendStatusToKitchen(model)
    sendStatus(player)

    if boards[station] or pans[station] or isWanted(player, station) then
        event:FireClient(player, "Focus", station)
    end
end

-- A card in the close-up view: from the hands into the pan, on the board or on the plate.
local function addItem(player, id)
    local cook = getCook(player)
    local station = cook.Station
    local model = station and station:IsDescendantOf(Workspace) and getModel(station)

    if type(id) ~= "string" or not model or not isNear(player, station) or not canCook(player, model)
        or not cook.Order or cook.Order.Model ~= model or boards[station] then
        return
    end

    local step = station:GetAttribute("Step")
    local _, _, lines = getGuide(player)
    local line

    for _, other in ipairs(lines) do
        line = line or other.Id == id and other
    end

    if not line then
        toast(player, "That is not in this dish")
        return
    elseif line.Place ~= step or line.Special ~= station:GetAttribute("Special") then
        toast(player, line.Place and "First " .. line.State or "That is already done")
        return
    end

    if step == "Prep" then
        chop(player, station, nil, id)
    elseif step == "Stove" then
        useStove(player, station, nil, id)
    else
        putOnPlate(player, station, id)
    end

    sendStatusToKitchen(model)
    sendStatus(player)
end

local function onOrderCancelled(order)
    for player, cook in pairs(cooks) do
        if finishBill(cook, order) then
            sendStatus(player)
            toast(player, "The customer got tired of waiting and left")
        end
    end
end

---------------------------------------------------------------- set-up

local function addPrompt(station, name, action, key)
    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = name
    prompt.ActionText = action
    prompt.ObjectText = ""
    prompt.KeyboardKeyCode = key
    prompt.RequiresLineOfSight = false
    prompt.MaxActivationDistance = 10
    prompt.Parent = station

    return prompt
end

-- The drawer of the till slides out for a moment.
local function showDrawer(station)
    local function addPart(size, x, y, z, color, material)
        local part = Instance.new("Part")
        part.Size = size * SCALE
        part.CFrame = station.CFrame * CFrame.new(x * SCALE, y * SCALE, z * SCALE)
        part.Color = color
        part.Material = material
        part.Anchored = true
        part.CanCollide = false
        part.Parent = station
        Debris:AddItem(part, DRAWER_SECONDS)
    end

    addPart(Vector3.new(1.2, 0.2, 0.9), 1, 0.14, 1.2, Color3.fromRGB(40, 38, 44), Enum.Material.SmoothPlastic)

    for index = -1, 1 do
        addPart(Vector3.new(0.32, 0.1, 0.6), 1 + index * 0.36, 0.26, 1.2, Color3.fromRGB(110, 200, 120), Enum.Material.SmoothPlastic)
    end
end

-- Everything in the till goes to the owner's wallet.
local function collectTill(player)
    local station = getCook(player).Station
    local amount = station and isNear(player, station) and getTill(player, station)
    local playerProfile = PlayerProfileService:GetProfile(player)

    if not amount or amount < 1 or not playerProfile then
        return
    end

    RestaurantProfileService:Collect(getProfile(getModel(station)), playerProfile, amount)
    showDrawer(station)
    Sounds.Play(station, "Pay")
    toast(player, "+" .. Money(amount) .. " in your wallet")
end

local function setUpStation(station)
    local step = station:GetAttribute("Step")

    addPrompt(station, "StationPrompt", SPECIAL_ACTIONS[station:GetAttribute("Special") or ""]
        or ACTIONS[step], Enum.KeyCode.E)
        .Triggered:Connect(function(player)
            onStation(player, station)
        end)

    if step == "Stove" then
        local sign = Instance.new("BillboardGui")
        sign.Name = "PanSign"
        sign.Size = UDim2.fromOffset(190, 28)
        sign.StudsOffset = Vector3.new(0, 3, 0)
        sign.AlwaysOnTop = true
        sign.MaxDistance = 60
        sign.Enabled = false

        local label = Instance.new("TextLabel")
        label.Name = "Label"
        label.Size = UDim2.fromScale(1, 1)
        label.BackgroundTransparency = 1
        label.TextColor3 = SIGN_COLOR
        label.TextStrokeTransparency = 0.3
        label.TextSize = 20
        label.Font = Enum.Font.GothamBold
        label.Parent = sign

        sign.Parent = station

        -- Steam, smoke, fire and light come from the pan.
        local spot = Instance.new("Part")
        spot.Name = "PanSpot"
        spot.Size = Vector3.new(0.6, 0.2, 0.6)
        spot.CFrame = station.CFrame * getPanOffset(station)
        spot.Transparency = 1
        spot.Anchored = true
        spot.CanCollide = false
        spot.CanQuery = false

        local steam = Instance.new("Smoke")
        steam.Name = "Steam"
        steam.Color = Color3.fromRGB(255, 255, 255)
        steam.Opacity = 0.06
        steam.RiseVelocity = 2
        steam.Size = 0.2
        steam.Enabled = false
        steam.Parent = spot

        local smoke = Instance.new("Smoke")
        smoke.Color = Color3.fromRGB(60, 58, 56)
        smoke.Opacity = 0.25
        smoke.RiseVelocity = 4
        smoke.Size = 1
        smoke.Enabled = false
        smoke.Parent = spot

        local fire = Instance.new("Fire")
        fire.Size = 2
        fire.Heat = 3
        fire.Enabled = false
        fire.Parent = spot

        local light = Instance.new("PointLight")
        light.Color = Color3.fromRGB(255, 150, 70)
        light.Range = 6
        light.Brightness = 0.5
        light.Enabled = false
        light.Parent = spot
        spot.Parent = station
    end

    if station:GetAttribute("Special") == "CoffeeMachine" then
        -- Coffee that runs into the cup while it brews
        local pour = Instance.new("Part")
        pour.Name = "Pour"
        pour.Size = Vector3.new(0.12, 0.7, 0.12)
        pour.CFrame = station.CFrame * getPanOffset(station) * CFrame.new(0, 0.45, 0)
        pour.Color = Color3.fromRGB(92, 56, 34)
        pour.Material = Enum.Material.SmoothPlastic
        pour.Transparency = 1
        pour.Anchored = true
        pour.CanCollide = false
        pour.CanQuery = false
        pour.Parent = station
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
        elseif action == "AddItem" then
            addItem(player, value)
        elseif action == "TakeAll" then
            takeAll(player)
        elseif action == "CookForCase" then
            cookForCase(player, value)
        elseif action == "CollectTill" then
            collectTill(player)
        elseif action == "Use" then
            -- Pressing in the close-up view. value is when, for the skill check.
            local station = getCook(player).Station
            local step = station and station:GetAttribute("Step")

            if (step == "Prep" or step == "Stove") and isNear(player, station) then
                onStation(player, station, value)
            end
        elseif action == "ThrowAway" then
            local cook = getCook(player)
            cook.Items = {}
            cook.Plate = nil
            updateHands(player)
            sendStatus(player)

            if cook.Station and cook.Station:GetAttribute("Step") == "Plate" and cook.Station:IsDescendantOf(Workspace) then
                showPlate(player, cook.Station)
            end
        end
    end)

    CustomerService.OnServeRequested = onServeRequested
    CustomerService.OnOrderCancelled = onOrderCancelled
    CustomerService.OnCleanRequested = function(player, model, seat)
        if not canCook(player, model) then
            toast(player, "Ask the owner to add you as a helper: MANAGE > Staff")
        elseif CustomerService:Clean(model, seat) then
            GoalService:Count(player, "Clean")
        end
    end
    DeliveryService.OnCollectRequested = function(player, model)
        if not canCook(player, model) then
            toast(player, "Ask the owner to add you as a helper: MANAGE > Staff")
            return
        end

        local box = DeliveryService:Collect(model)

        if not box then
            return
        end

        GoalService:Count(player, "Box")

        local names = {}

        for id, quantity in pairs(box) do
            table.insert(names, "+" .. quantity .. " " .. IngredientCatalog.Get(id).Name)
        end

        Sounds.Play(player.Character.HumanoidRootPart, "PickUp")
        toast(player, "In the fridge: " .. table.concat(names, ", ", 1, math.min(#names, 4))
            .. (#names > 4 and " and more" or ""))
    end
    DeliveryService.OnMessage = function(model, text)
        local owner = Players:GetPlayerByUserId(model:GetAttribute("OwnerUserId"))

        if owner then
            toast(owner, text)
        end
    end
    HiringService.OnMessage = DeliveryService.OnMessage
    GoalService.OnMessage = toast
    HiringService.OnTalk = function(player, personId)
        event:FireClient(player, "Applicant", personId)
    end
    CustomerService.OnOrdersChanged = showBills
    CustomerService.OnAskedInVain = function(model, name)
        DeliveryService.OnMessage(model, "A guest asked for " .. name .. ". Unlock it in the recipe book [R]")
    end
    CustomerService.OnNoSeat = function(model)
        local owner = Players:GetPlayerByUserId(model:GetAttribute("OwnerUserId"))

        if owner then
            toast(owner, next(CustomerService:GetDirtySeats(model)) and "A customer left angry: clear the dirty tables!"
                or "A customer left angry: there was no free table")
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
                    finishBill(cook, cook.Order)
                    sendStatus(player)
                end
            end
        end
    end)

    print("[Kitchen] Service initialized")
end

return KitchenService
