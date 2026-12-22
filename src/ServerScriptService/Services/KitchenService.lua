
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CookingRules = require(script.Parent.CookingRules)
local CustomerService = require(script.Parent.CustomerService)
local IngredientCatalog = require(script.Parent.IngredientCatalog)

local KitchenService = {}

local MAX_STATION_DISTANCE = 16

-- Part: a part name in the building that RestaurantService creates.
local STATIONS = {
    Storage = { Part = "FridgeStation", Action = "Take order & ingredients" },
    Prep = { Part = "PrepBoard", Action = "Chop", Hint = "Chop at the prep board" },
    Stove = { Part = "StoveStation", Action = "Cook", Hint = "Cook at the stove" },
    Plate = { Part = "PlateStack", Action = "Plate up", Hint = "Plate up at the plate stack" },
}

local HEAT = {
    Fry = { Seconds = 7, ZoneCenter = 0.7, ZoneWidth = 0.24 },
    Boil = { Seconds = 8, ZoneCenter = 0.5, ZoneWidth = 0.3 },
    Grill = { Seconds = 7, ZoneCenter = 0.8, ZoneWidth = 0.2 },
    Bake = { Seconds = 9, ZoneCenter = 0.6, ZoneWidth = 0.22 },
}

local event

-- [player] = { Order, Model, Steps, Index, Scores, Token, Minigame, Plate }
local jobs = {}

local function getStation(model, step)
    return model:FindFirstChild(STATIONS[step].Part, true)
end

local function toast(player, text)
    event:FireClient(player, "Toast", text)
end

local function getHint(job)
    local step = job.Steps[job.Index]

    return step == "Serve" and "Serve the customer" or STATIONS[step].Hint
end

local function sendStatus(player)
    local job = jobs[player]

    if not job then
        event:FireClient(player, "Status", nil)
        return
    end

    local step = job.Steps[job.Index]
    local target = job.Order.Customer

    if step ~= "Serve" then
        target = getStation(job.Model, step)

        -- Appliances: highlight the model, not the invisible part inside it.
        if target.Parent ~= job.Model then
            target = target.Parent
        end
    end

    event:FireClient(player, "Status", {
        Dish = job.Order.Recipe.Name,
        Text = getHint(job),
        Target = target,
    })
end

local function clearJob(player)
    local job = jobs[player]
    jobs[player] = nil

    if job and job.Plate then
        job.Plate:Destroy()
    end

    if player.Parent then
        sendStatus(player)
    end
end

local function getQuality(job)
    if #job.Scores == 0 then
        return 1
    end

    local total = 0

    for _, score in ipairs(job.Scores) do
        total += score
    end

    return total / #job.Scores
end

local function givePlate(player, job)
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")

    if not humanoid then
        return
    end

    local tool = Instance.new("Tool")
    tool.Name = job.Order.Recipe.Name
    tool.CanBeDropped = false

    local handle = Instance.new("Part")
    handle.Name = "Handle"
    handle.Size = Vector3.new(0.4, 0.2, 0.4)
    handle.Transparency = 1
    handle.CanCollide = false
    handle.Massless = true
    handle.Parent = tool

    local function add(size, offset, color, shape)
        local part = Instance.new("Part")
        part.Shape = shape
        part.Size = size
        part.Color = color
        part.Material = Enum.Material.SmoothPlastic
        part.CanCollide = false
        part.Massless = true
        part.CFrame = handle.CFrame * offset

        local weld = Instance.new("WeldConstraint")
        weld.Part0 = handle
        weld.Part1 = part
        weld.Parent = part

        part.Parent = tool
    end

    -- Boiled dishes come in a bowl, everything else on a flat plate.
    local height = job.Order.Recipe.Method == "Boil" and 0.7 or 0.2

    add(Vector3.new(height, 2.4, 2.4), CFrame.Angles(0, 0, math.rad(90)),
        Color3.fromRGB(245, 245, 240), Enum.PartType.Cylinder)

    -- Badly cooked food looks burnt.
    local burnt = (1 - getQuality(job)) * 0.85
    local pieces = {}

    for _, item in ipairs(job.Order.Recipe.Ingredients) do
        for _ = 1, math.min(item.Quantity, 3) do
            table.insert(pieces, IngredientCatalog.Get(item.IngredientId).Color)
        end
    end

    for index, color in ipairs(pieces) do
        local angle = index * 2.4
        local radius = 0.8 * math.sqrt((index - 1) / #pieces)

        add(
            Vector3.new(0.5, 0.5, 0.5),
            CFrame.new(math.cos(angle) * radius, height / 2 + 0.15, math.sin(angle) * radius),
            color:Lerp(Color3.fromRGB(25, 20, 18), burnt),
            Enum.PartType.Ball
        )
    end

    tool.Parent = player:FindFirstChildOfClass("Backpack")
    humanoid:EquipTool(tool)
    job.Plate = tool
end

local function advance(player, job)
    job.Index += 1
    job.Minigame = nil

    if job.Steps[job.Index] == "Serve" then
        givePlate(player, job)
    end

    sendStatus(player)
end

local function startMinigame(player, job, step)
    local info = { Token = job.Token + 1 }
    local minSeconds

    if step == "Prep" then
        info.Kind = "Chop"
        info.Items = {}

        for _, item in ipairs(job.Order.Recipe.Ingredients) do
            if IngredientCatalog.Get(item.IngredientId).Chop then
                table.insert(info.Items, item.Name)
                table.insert(info.Items, item.Name)
            end
        end

        minSeconds = #info.Items * 0.15
    else
        local heat = HEAT[job.Order.Recipe.Method]
        info.Kind = "Heat"
        info.Method = job.Order.Recipe.Method
        info.Seconds = heat.Seconds
        info.ZoneCenter = heat.ZoneCenter
        info.ZoneWidth = heat.ZoneWidth
        minSeconds = heat.Seconds * 0.8
    end

    job.Token = info.Token
    job.Minigame = { Step = step, ReadyAt = os.clock() + minSeconds }

    event:FireClient(player, "Minigame", info)
end

local function onStation(player, model, step)
    if model:GetAttribute("OwnerUserId") ~= player.UserId then
        toast(player, "This is not your kitchen")
        return
    end

    local job = jobs[player]

    if not job then
        if step ~= "Storage" then
            toast(player, "Take an order at the fridge first")
            return
        end

        local order = CustomerService:TakeNextOrder(model)

        if not order then
            toast(player, model:GetAttribute("IsOpen")
                and "No orders waiting"
                or "Open your restaurant first: MANAGE > Settings")
            return
        end

        jobs[player] = {
            Order = order,
            Model = model,
            Steps = CookingRules.GetSteps(order.Recipe),
            Index = 2, -- "Storage" is done
            Scores = {},
            Token = 0,
        }
        sendStatus(player)
        return
    end

    if job.Steps[job.Index] ~= step then
        toast(player, "Next: " .. getHint(job))
    elseif step == "Plate" then
        advance(player, job)
    else
        startMinigame(player, job, step)
    end
end

-- shortcut: the client reports its own score. A cheater can only cook perfectly,
-- not set the payment. Score on the server if leaderboards or trading are added.
local function onMinigameResult(player, token, score)
    local job = jobs[player]
    local minigame = job and job.Minigame

    if not minigame or token ~= job.Token
        or type(score) ~= "number" or score ~= score
        or os.clock() < minigame.ReadyAt then
        return
    end

    local station = getStation(job.Model, minigame.Step)
    local character = player.Character

    if not station or not character
        or (character:GetPivot().Position - station.Position).Magnitude > MAX_STATION_DISTANCE then
        job.Minigame = nil
        toast(player, "Stay at the station while you cook")
        return
    end

    table.insert(job.Scores, math.clamp(score, 0, 1))
    advance(player, job)
end

local function onServeRequested(player, order)
    local job = jobs[player]

    if not job or job.Order ~= order then
        toast(player, job and "This dish is for another customer" or "Cook this order first")
        return
    end

    if job.Steps[job.Index] ~= "Serve" then
        toast(player, "Next: " .. getHint(job))
        return
    end

    local review = CustomerService:Serve(order, getQuality(job))
    clearJob(player)

    if review then
        toast(player, string.format(
            "%.1f ★  %s  +฿%d%s",
            review.Overall,
            review.Comment,
            order.Price,
            review.Tip > 0 and " (tip ฿" .. review.Tip .. ")" or ""
        ))
    end
end

local function onOrderCancelled(order)
    for player, job in pairs(jobs) do
        if job.Order == order then
            clearJob(player)
            toast(player, "The customer got tired of waiting and left")
            return
        end
    end
end

local function setUpKitchen(model)
    for step, station in pairs(STATIONS) do
        local prompt = Instance.new("ProximityPrompt")
        prompt.Name = "StationPrompt"
        prompt.ActionText = station.Action
        prompt.ObjectText = step
        prompt.KeyboardKeyCode = Enum.KeyCode.E
        prompt.RequiresLineOfSight = false
        prompt.MaxActivationDistance = 8
        prompt.Parent = getStation(model, step)

        prompt.Triggered:Connect(function(player)
            onStation(player, model, step)
        end)
    end

    local owner = Players:GetPlayerByUserId(model:GetAttribute("OwnerUserId"))

    if owner then
        toast(owner, "Create a dish in MANAGE > Menu, then open in MANAGE > Settings")
    end
end

function KitchenService:Init()
    event = Instance.new("RemoteEvent")
    event.Name = "KitchenEvent"
    event.Parent = ReplicatedStorage

    event.OnServerEvent:Connect(onMinigameResult)

    CustomerService.OnServeRequested = onServeRequested
    CustomerService.OnOrderCancelled = onOrderCancelled

    Workspace.Restaurants.ChildAdded:Connect(setUpKitchen)

    Players.PlayerRemoving:Connect(function(player)
        jobs[player] = nil
    end)

    print("[Kitchen] Service initialized")
end

return KitchenService
