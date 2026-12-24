
-- Ingredients that the owner orders: a van brings them, the driver carries a box to the
-- cashier, and whoever has time puts it away.
--
-- profile.Inventory is { Ingredients, OnTheWay, Box }. OnTheWay is paid and in the van, Box
-- stands at the cashier; both are stocks (see Stock) or nil. They are saved, so nothing is
-- lost when somebody leaves in the middle.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local IngredientCatalog = require(ReplicatedStorage.Shared.IngredientCatalog)
local LayoutRules = require(ReplicatedStorage.Shared.LayoutRules)
local Money = require(ReplicatedStorage.Shared.Money)
local PartModels = require(ReplicatedStorage.Shared.PartModels)
local Looks = require(script.Parent.Looks)
local Npc = require(script.Parent.Npc)
local RestaurantProfileService = require(script.Parent.RestaurantProfileService)
local Sounds = require(script.Parent.Sounds)
local Stock = require(script.Parent.Stock)

local DeliveryService = {
    -- Set by KitchenService
    OnCollectRequested = nil, -- (player, model)
    OnMessage = nil, -- (model, text), for the owner
}

local PACKING_SECONDS = 8
local ROAD_Z = -40.5 -- the lane in front of the plot, from its middle
local STOP_X = 9
local FAR = 120 -- studs to drive on both sides
local NEAR = 24 -- from here the van is slow
local FAST, SLOW = 42, 16 -- studs a second
local VAN_HEIGHT = 0.12 -- of the road
local WALK_SPEED = 12
local UNLOAD_SECONDS = 1.5
local CARRY_ANIMATION = "rbxassetid://507768375"

local carriers = setmetatable({}, { __mode = "k" }) -- [restaurant model] = who has the box
local soldOut = setmetatable({}, { __mode = "k" }) -- [restaurant model] = dishes at the last look

local function getProfile(model)
    return RestaurantProfileService:GetRestaurant(model:GetAttribute("RestaurantId"))
end

---------------------------------------------------------------- the box at the cashier

local function findCashier(model)
    for _, station in ipairs(CollectionService:GetTagged("KitchenStation")) do
        if station:GetAttribute("Step") == "Cashier" and station:IsDescendantOf(model) then
            return station
        end
    end
end

local function findBox(model)
    local cashier = findCashier(model)

    return cashier and cashier:FindFirstChild("DeliveryBox"), cashier
end

local function addBox(model, cashier)
    local box = PartModels.DeliveryBox()
    local scale = LayoutRules.SCALE

    box.Name = "DeliveryBox"

    for _, part in ipairs(box:GetChildren()) do
        local place = part.CFrame

        part.CanCollide = false
        part.CanQuery = false
        part.Size = part.Size * scale
        part.CFrame = cashier.CFrame * CFrame.new(-0.9 * scale, 0, 0.4 * scale)
            * (place - place.Position + place.Position * scale)
    end

    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = "CollectPrompt"
    prompt.ActionText = "Put the ingredients away"
    prompt.ObjectText = "Delivery"
    prompt.KeyboardKeyCode = Enum.KeyCode.F -- E is the cashier
    prompt.UIOffset = Vector2.new(0, -80)
    prompt.HoldDuration = 0.6
    prompt.RequiresLineOfSight = false
    prompt.MaxActivationDistance = 11
    prompt.Parent = box:FindFirstChildWhichIsA("BasePart")
    prompt.Triggered:Connect(function(player)
        DeliveryService.OnCollectRequested(player, model)
    end)

    box.Parent = cashier
end

-- Shows what the profile says. The cashier may be new, moved or sold.
local function updateBox(model)
    local profile = getProfile(model)
    local box, cashier = findBox(model)
    local hasBox = profile ~= nil and profile.Inventory.Box ~= nil

    if not hasBox or carriers[model] then
        if box then
            box:Destroy()
        end
    elseif not box and cashier then
        addBox(model, cashier)
    end

    model:SetAttribute("Delivery", hasBox and "Box" or profile and profile.Inventory.OnTheWay and "Van" or nil)
end

-- From the van to the cashier
local function arrive(profile)
    local inventory = profile.Inventory

    inventory.Box = inventory.Box or {}
    Stock.Add(inventory.Box, inventory.OnTheWay)
    inventory.OnTheWay = nil
end

-- Into the fridge. Returns what it was, or nil if there is no box.
function DeliveryService:Collect(model)
    local profile = getProfile(model)
    local box = profile and profile.Inventory.Box

    if not box then
        return nil
    end

    Stock.Add(Stock.Of(profile), box)
    profile.Inventory.Box = nil
    carriers[model] = nil
    updateBox(model)

    return box
end

-- For the staff: the part to walk to, if there is a box that nobody has yet
function DeliveryService:FindBox(model)
    local profile = getProfile(model)

    return profile and profile.Inventory.Box and not carriers[model] and findCashier(model) or nil
end

-- The box goes along with the character until it is collected or put back.
function DeliveryService:PickUp(model, npc)
    if carriers[model] or not getProfile(model).Inventory.Box then
        return false
    end

    carriers[model] = npc
    updateBox(model)
    DeliveryService:Carry(npc)

    return true
end

function DeliveryService:PutBack(model)
    carriers[model] = nil
    updateBox(model)
end

-- A box in both hands, only for the eyes
function DeliveryService:Carry(npc)
    local root = npc:FindFirstChild("HumanoidRootPart")
    local box = PartModels.DeliveryBox()

    for _, part in ipairs(box:GetChildren()) do
        local weld = Instance.new("Weld")

        part.Name = "CarriedBox"
        part.Anchored = false
        part.CanCollide = false
        part.CanQuery = false
        part.Massless = true
        weld.Part0 = root
        weld.Part1 = part
        weld.C0 = CFrame.new(0, -0.6, -1.3) * part.CFrame
        weld.Parent = part
        part.Parent = npc
    end

    box:Destroy()

    local track = Npc.LoadAnimation(npc:FindFirstChildOfClass("Humanoid"), CARRY_ANIMATION)
    track.Priority = Enum.AnimationPriority.Action -- over the walking arms
    track:Play()
end

function DeliveryService:LetGo(npc)
    for _, child in ipairs(npc:GetChildren()) do
        if child.Name == "CarriedBox" then
            child:Destroy()
        end
    end

    local humanoid = npc:FindFirstChildOfClass("Humanoid")

    if humanoid then
        Npc.LoadAnimation(humanoid, CARRY_ANIMATION):Stop()
    end
end

---------------------------------------------------------------- the van

-- All parts hang on the first one, which is anchored and moves like a character.
local function createVan(model)
    local van = PartModels.Van()
    local root = van:FindFirstChildWhichIsA("BasePart")

    for _, part in ipairs(van:GetChildren()) do
        part.CanCollide = false

        if part ~= root then
            local weld = Instance.new("Weld")
            weld.Part0 = root
            weld.Part1 = part
            weld.C0 = part.CFrame -- the root is at the origin
            weld.Parent = part
            part.Anchored = false
            part.Massless = true
        end
    end

    van.Name = "Van"
    van.Parent = model

    return van, root
end

local function bring(model, profile)
    local center = model:GetAttribute("Center")
    local van, root = createVan(model)

    local function toRoad(x)
        local position = Vector3.new(center.X + x, VAN_HEIGHT, center.Z + ROAD_Z)

        return CFrame.lookAt(position, position + Vector3.new(1, 0, 0))
    end

    root.CFrame = toRoad(STOP_X - FAR)
    CollectionService:AddTag(root, "Npc") -- players see it move smoothly, see Npcs.client.lua

    if not Npc.Move(van, root, toRoad(STOP_X - NEAR), (FAR - NEAR) / FAST)
        or not Npc.Move(van, root, toRoad(STOP_X), NEAR / SLOW) then
        return
    end

    Sounds.Play(root, "Ready")

    -- The driver gets out on the side of the shop.
    local door = center + Vector3.new(STOP_X, 3.5, ROAD_Z + 5)
    local npc, humanoid = Npc.Create(model, "Courier", door, WALK_SPEED, Looks.Courier())

    DeliveryService:Carry(npc)
    Npc.Say(npc, "📦 Delivery!")

    local cashier
    for _, entry in ipairs(profile.Building.Furniture) do
        cashier = cashier or entry.Id == "Cashier" and entry
    end

    local path = cashier and LayoutRules.FindPath(profile.Building, cashier)
    local points = { center + Vector3.new(LayoutRules.CELL / 2, 3.5, LayoutRules.STREET_Z) }

    for _, point in ipairs(path and Npc.ToPoints(center, path) or {}) do
        table.insert(points, point)
    end

    if not Npc.Walk(npc, humanoid, points) then
        return
    end

    task.wait(UNLOAD_SECONDS)

    if not model:IsDescendantOf(Workspace) then
        return
    end

    DeliveryService:LetGo(npc)
    arrive(profile)
    updateBox(model)
    Npc.Say(npc, "👋 Enjoy!")
    DeliveryService.OnMessage(model, "Your ingredients are at the cashier. Put them away [F]")

    local back = {}

    for index = #points, 1, -1 do
        table.insert(back, points[index])
    end

    table.insert(back, door)
    Npc.Walk(npc, humanoid, back)
    npc:Destroy()

    if Npc.Move(van, root, toRoad(STOP_X + NEAR), NEAR / SLOW) then
        Npc.Move(van, root, toRoad(STOP_X + FAR), (FAR - NEAR) / FAST)
    end

    van:Destroy()
end

local function deliver(model, profile)
    task.wait(PACKING_SECONDS)

    if not model:IsDescendantOf(Workspace) then
        return -- it is in the save, and at the cashier next time
    end

    local success, problem = pcall(bring, model, profile)

    if not success then
        warn("[Delivery]", problem)
    end

    -- Whatever went wrong on the way, it was paid.
    if model:IsDescendantOf(Workspace) and profile.Inventory.OnTheWay then
        arrive(profile)
        updateBox(model)
    end
end

---------------------------------------------------------------- ordering

-- wanted comes from the player: [ingredient id] = portions. Paid from the wallet, and the
-- rest from the till. Returns success and the problem.
function DeliveryService:Order(model, profile, playerProfile, wanted)
    if profile.Inventory.OnTheWay then
        return false, "The van is already on its way. Wait until it has been here"
    elseif type(wanted) ~= "table" then
        return false, "Choose what you need"
    end

    local order = {}
    local cost = 0

    for id, quantity in pairs(wanted) do
        local ingredient = type(id) == "string" and IngredientCatalog.Get(id)

        if not ingredient or type(quantity) ~= "number" or quantity ~= math.floor(quantity)
            or quantity < 1 or quantity > Stock.MAX then
            return false, "Choose what you need"
        elseif quantity + (Stock.Of(profile)[id] or 0) > Stock.MAX then
            return false, "There is no room for that much " .. ingredient.Name:lower()
        end

        order[id] = quantity
        cost += quantity * IngredientCatalog.GetPortionPrice(id)
    end

    if cost == 0 then
        return false, "Choose what you need"
    end

    local economy, business = playerProfile.Economy, profile.Business

    if economy.Cash + business.Balance < cost then
        return false, "You need " .. Money(cost) .. " in your wallet and your till"
    end

    local fromTill = math.max(0, cost - economy.Cash)

    economy.Cash -= (cost - fromTill)
    business.Balance -= fromTill
    business.TotalExpenses += cost
    profile.Inventory.OnTheWay = order
    updateBox(model)

    task.spawn(deliver, model, profile)

    return true
end

-- What the owner sees in the order menu: everything that is on the menu
function DeliveryService:Describe(profile)
    local needed = {}
    local list = {}

    for _, recipe in ipairs(profile.Menu.Items) do
        for _, item in ipairs(recipe.Ingredients) do
            needed[item.IngredientId] = true
        end
    end

    for _, ingredient in ipairs(IngredientCatalog.All) do
        if needed[ingredient.Id] then
            table.insert(list, {
                Id = ingredient.Id,
                Name = ingredient.Name,
                Price = IngredientCatalog.GetPortionPrice(ingredient.Id),
                Have = Stock.Of(profile)[ingredient.Id] or 0,
            })
        end
    end

    return list
end

function DeliveryService:Init()
    Workspace.Restaurants.ChildAdded:Connect(function(model)
        local profile = getProfile(model)

        -- The owner left while the van was on its way.
        if profile and profile.Inventory.OnTheWay then
            arrive(profile)
        end
    end)

    task.spawn(function()
        while true do
            task.wait(1)

            for _, model in ipairs(Workspace.Restaurants:GetChildren()) do
                local profile = getProfile(model)

                if profile then
                    if carriers[model] and not carriers[model]:IsDescendantOf(Workspace) then
                        carriers[model] = nil
                    end

                    local count = Stock.CountSoldOut(profile)

                    updateBox(model)
                    model:SetAttribute("SoldOut", count)

                    if count > (soldOut[model] or 0) and not profile.Inventory.OnTheWay and not profile.Inventory.Box then
                        DeliveryService.OnMessage(model, count .. (count == 1 and " dish is" or " dishes are")
                            .. " sold out. Order ingredients: MANAGE > Order")
                    end

                    soldOut[model] = count
                end
            end
        end
    end)

    print("[Delivery] Service initialized")
end

return DeliveryService
