
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CookingRules = require(script.Parent.CookingRules)
local CustomerService = require(script.Parent.CustomerService)
local DishModel = require(script.Parent.DishModel)
local FurnitureService = require(script.Parent.FurnitureService)
local IngredientCatalog = require(script.Parent.IngredientCatalog)
local PlayerProfileService = require(script.Parent.PlayerProfileService)

local KitchenService = {}

local MAX_STATION_DISTANCE = 16
local SECONDS_PER_DISH = 30
local HELPER_SHARE = 0.3 -- part of each sale a helping player earns

local STATIONS = {
    Storage = { Action = "Take order & ingredients" },
    Prep = { Action = "Chop", Hint = "Chop at the prep counter" },
    Stove = { Action = "Cook", Hint = "Cook at the stove" },
    Plate = { Action = "Plate up", Hint = "Plate up at the plate counter" },
}

local HEAT = {
    Fry = { Seconds = 7, ZoneCenter = 0.7, ZoneWidth = 0.24 },
    Boil = { Seconds = 8, ZoneCenter = 0.5, ZoneWidth = 0.3 },
    Grill = { Seconds = 7, ZoneCenter = 0.8, ZoneWidth = 0.2 },
    Bake = { Seconds = 9, ZoneCenter = 0.6, ZoneWidth = 0.22 },
}

local event

-- [player] = { Order, Steps, Index, Scores, Token, Minigame, Plate }
local jobs = {}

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
        -- Highlight the furniture, not the invisible part inside it.
        local character = player.Character
        local station = FurnitureService:FindStation(
            job.Order.Model:GetAttribute("OwnerUserId"),
            step,
            character and character:GetPivot().Position or Vector3.new(0, 0, 0)
        )
        target = station and station.Parent
    end

    event:FireClient(player, "Status", {
        Dish = job.Order.Recipe.Name,
        Text = getHint(job),
        Target = target,
    })
end

local function canCook(player, model)
    return model:GetAttribute("OwnerUserId") == player.UserId
        or model:GetAttribute("Helper_" .. player.UserId) == true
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

    local tool = DishModel.Create(job.Order.Recipe, getQuality(job))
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

local function startMinigame(player, job, station)
    local step = station:GetAttribute("Step")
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
    job.Minigame = { Station = station, ReadyAt = os.clock() + minSeconds }

    event:FireClient(player, "Minigame", info)
end

local function onStation(player, station)
    local step = station:GetAttribute("Step")
    local model = Workspace.Restaurants:FindFirstChild(
        "Restaurant_" .. station:GetAttribute("OwnerUserId")
    )

    if not model or not canCook(player, model) then
        toast(player, "Ask the owner to add you as a helper: MANAGE > Staff")
        return
    end

    local job = jobs[player]

    if not job then
        if step ~= "Storage" then
            toast(player, "Take an order at the fridge first")
            return
        end

        local order = CustomerService:TakeNextOrder(model, SECONDS_PER_DISH)

        if not order then
            toast(player, model:GetAttribute("IsOpen")
                and "No orders waiting"
                or "The restaurant is closed. The owner opens it in MANAGE > Settings")
            return
        end

        jobs[player] = {
            Order = order,
            Steps = CookingRules.GetSteps(order.Recipe),
            Index = 2, -- "Storage" is done
            Scores = {},
            Token = 0,
        }
        sendStatus(player)
        return
    end

    if job.Order.Model ~= model then
        toast(player, "Finish your order in the other restaurant first")
    elseif job.Steps[job.Index] ~= step then
        toast(player, "Next: " .. getHint(job))
    elseif step == "Plate" then
        advance(player, job)
    else
        startMinigame(player, job, station)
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

    local station = minigame.Station
    local character = player.Character

    if not character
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

    local isHelper = order.Model:GetAttribute("OwnerUserId") ~= player.UserId
    local review = CustomerService:Serve(order, getQuality(job), isHelper and HELPER_SHARE or 0)
    clearJob(player)

    local profile = PlayerProfileService:GetProfile(player)

    if review and isHelper and profile then
        profile.Economy.Cash += review.Cut
        toast(player, string.format(
            "%.1f ★  %s  You earned ฿%d", review.Overall, review.Comment, review.Cut
        ))
        return
    end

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

local function setUpStation(station)
    local step = station:GetAttribute("Step")

    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = "StationPrompt"
    prompt.ActionText = STATIONS[step].Action
    prompt.ObjectText = step
    prompt.KeyboardKeyCode = Enum.KeyCode.E
    prompt.RequiresLineOfSight = false
    prompt.MaxActivationDistance = 8
    prompt.Parent = station

    prompt.Triggered:Connect(function(player)
        onStation(player, station)
    end)
end

local function welcomeOwner(model)
    local owner = Players:GetPlayerByUserId(model:GetAttribute("OwnerUserId"))

    if owner then
        toast(owner, "Welcome to your restaurant!")
    end
end

-- Gives the order back, so someone else can cook it.
function KitchenService:DropJob(player)
    local job = jobs[player]

    if job then
        clearJob(player)
        CustomerService:ReleaseOrder(job.Order)
    end
end

-- Helpers are only for this visit; nothing is saved.
function KitchenService:SetHelper(model, player, isHelper)
    model:SetAttribute("Helper_" .. player.UserId, isHelper or nil)

    if isHelper then
        toast(player, "You can now cook at " .. model:GetAttribute("RestaurantName")
            .. " and earn " .. HELPER_SHARE * 100 .. "% of each dish you serve")
        return
    end

    local job = jobs[player]

    if job and job.Order.Model == model then
        KitchenService:DropJob(player)
        toast(player, "You are no longer a helper here")
    end
end

function KitchenService:Init()
    event = Instance.new("RemoteEvent")
    event.Name = "KitchenEvent"
    event.Parent = ReplicatedStorage

    event.OnServerEvent:Connect(onMinigameResult)

    CustomerService.OnServeRequested = onServeRequested
    CustomerService.OnOrderCancelled = onOrderCancelled

    CollectionService:GetInstanceAddedSignal("KitchenStation"):Connect(setUpStation)
    Workspace.Restaurants.ChildAdded:Connect(welcomeOwner)

    Players.PlayerRemoving:Connect(function(player)
        KitchenService:DropJob(player)
    end)

    print("[Kitchen] Service initialized")
end

return KitchenService
