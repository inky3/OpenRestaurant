
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CookingRules = require(script.Parent.CookingRules)
local FurnitureCatalog = require(ReplicatedStorage.Shared.FurnitureCatalog)
local LayoutRules = require(ReplicatedStorage.Shared.LayoutRules)
local Npc = require(script.Parent.Npc)
local RestaurantProfileService = require(script.Parent.RestaurantProfileService)

local CustomerService = {
    -- KitchenService sets these.
    OnServeRequested = nil, -- (player, order)
    OnOrderCancelled = nil, -- (order)
    OnOrdersChanged = nil, -- (model)
}

local WALK_SPEED = 10
local EATING_SECONDS = 6
local MAX_SALES_HISTORY = 50
-- At once. More than the cooks can serve only frustrates.
local MAX_CUSTOMERS = 6
local EXTRA_CUSTOMERS_PER_CHEF = 2
local MAX_WAITING_ORDERS = 3 -- nobody joins a longer queue
local SIT_ANIMATION = "rbxassetid://2506281703"

local OUTSIDE = Vector3.new(1, 3.5, -29)
local STANDING_HEIGHT = 4.5

local COLORS = {
    Color3.fromRGB(198, 83, 70), Color3.fromRGB(70, 120, 180),
    Color3.fromRGB(90, 150, 100), Color3.fromRGB(230, 180, 80),
    Color3.fromRGB(130, 95, 160), Color3.fromRGB(60, 65, 80),
}

-- [restaurant model] = { Orders, TakenSeats, NextCustomerAt, LastNumber }
local states = {}

local function pick(list)
    return list[math.random(#list)]
end

local function getState(model)
    local state = states[model]

    if not state then
        state = { Orders = {}, TakenSeats = {}, NextCustomerAt = 0, LastNumber = 0 }
        states[model] = state
    end

    return state
end

local function chooseDish(menu)
    local affordable = {}

    for _, recipe in ipairs(menu) do
        local budget = CookingRules.GetFairPrice(recipe) * (1 + math.random() * 0.6)

        if recipe.Price <= budget then
            table.insert(affordable, recipe)
        end
    end

    if #affordable > 0 then
        return pick(affordable)
    end
end

-- Bills start at the cashier (WaitingOrders) and hang in the kitchen once they are
-- printed (KitchenBills). The hints on the player's screen use both counts.
local function onOrdersChanged(model)
    local waiting, bills = 0, 0

    for _, order in ipairs(getState(model).Orders) do
        if not order.Printed then
            waiting += 1
        elseif not order.Taken then
            bills += 1
        end
    end

    model:SetAttribute("WaitingOrders", waiting)
    model:SetAttribute("KitchenBills", bills)
    CustomerService.OnOrdersChanged(model)
end

local function removeOrder(order)
    local orders = getState(order.Model).Orders
    local index = table.find(orders, order)

    if index then
        table.remove(orders, index)
        onOrdersChanged(order.Model)
    end
end

local function getSecondsLeft(order)
    return CookingRules.PATIENCE_SECONDS - (os.clock() - order.CreatedAt)
end

local function waitForFood(npc, order)
    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = "ServePrompt"
    prompt.ActionText = "Serve"
    prompt.ObjectText = order.Recipe.Name
    prompt.RequiresLineOfSight = false
    prompt.MaxActivationDistance = 9
    prompt.Parent = npc.HumanoidRootPart

    prompt.Triggered:Connect(function(player)
        CustomerService.OnServeRequested(player, order)
    end)

    while npc:IsDescendantOf(Workspace) and not order.Review do
        local left = math.ceil(getSecondsLeft(order))

        if left <= 0 then
            break
        end

        Npc.Say(npc, order.Recipe.Name .. "  ฿" .. order.Price
            .. "\n" .. (left > 30 and "🙂 " or "😠 ") .. left .. "s")
        task.wait(0.5)
    end

    prompt:Destroy()
    removeOrder(order)
end

local function visit(model, profile, seat, path)
    local center = model:GetAttribute("Center")
    local outside = center + OUTSIDE
    local wayIn, wayOut = {}, { outside }

    for _, corner in ipairs(path) do
        local point = center + Vector3.new(corner.X, STANDING_HEIGHT, corner.Z)
        table.insert(wayIn, point)
        table.insert(wayOut, 1, point)
    end

    local npc, humanoid = Npc.Create(
        model, "Customer", outside, WALK_SPEED, pick(COLORS), pick(COLORS)
    )

    if not Npc.Walk(npc, humanoid, wayIn) then
        return
    end

    seat:Sit(humanoid)

    local sitTrack = Npc.LoadAnimation(humanoid, SIT_ANIMATION)
    sitTrack:Play()

    local recipe = chooseDish(profile.Menu.Items)

    if recipe then
        local state = getState(model)
        state.LastNumber += 1

        local order = {
            Number = state.LastNumber,
            Recipe = recipe,
            Price = recipe.Price,
            Model = model,
            Customer = npc,
            Seat = seat,
            CreatedAt = os.clock(),
            Printed = false,
            Taken = false,
            ByChef = false,
            Review = nil,
        }

        table.insert(state.Orders, order)
        onOrdersChanged(model)
        waitForFood(npc, order)

        if not npc:IsDescendantOf(Workspace) then
            return
        end

        if order.Review then
            Npc.Say(npc, string.format("%.1f ★  %s", order.Review.Overall, order.Review.Comment))
            task.wait(EATING_SECONDS)
        else
            CookingRules.AddReview(profile.Ratings, { Service = 1 })
            CustomerService.OnOrderCancelled(order)
            Npc.Say(npc, "😡 Too slow! I'm leaving.")
            task.wait(2)
        end
    elseif #profile.Menu.Items > 0 then
        CookingRules.AddReview(profile.Ratings, { Price = 1 })
        Npc.Say(npc, "💸 Too expensive!")
        task.wait(3)
    end

    if not npc:IsDescendantOf(Workspace) then
        return
    end

    sitTrack:Stop()
    humanoid.Sit = false
    task.wait(0.2)
    npc:PivotTo(CFrame.new(wayOut[1]))
    Npc.Walk(npc, humanoid, wayOut)
    npc:Destroy()
end

-- Returns a random free seat that can be reached, and the path to it.
local function findSeat(model, layout)
    local takenSeats = getState(model).TakenSeats
    local center = model:GetAttribute("Center")
    local seats = {}

    for _, descendant in ipairs(model.Furniture:GetDescendants()) do
        if descendant:GetAttribute("CustomerSeat")
            and not takenSeats[descendant] and not descendant.Occupant then
            table.insert(seats, descendant)
        end
    end

    while #seats > 0 do
        local seat = table.remove(seats, math.random(#seats))
        local offset = seat.Position - center

        for _, entry in ipairs(layout) do
            if entry.Uid == seat:GetAttribute("Uid") then
                local path = LayoutRules.FindPath(layout, entry, offset.X, offset.Z)

                if path then
                    return seat, path
                end
            end
        end
    end
end

local function trySpawn(model)
    local profile = RestaurantProfileService:GetRestaurant(model:GetAttribute("RestaurantId"))
    local state = getState(model)

    if not profile or #profile.Menu.Items == 0 or os.clock() < state.NextCustomerAt then
        return
    end

    local customers = 0

    for _ in pairs(state.TakenSeats) do
        customers += 1
    end

    if model:GetAttribute("WaitingOrders") + model:GetAttribute("KitchenBills") >= MAX_WAITING_ORDERS
        or customers >= MAX_CUSTOMERS + EXTRA_CUSTOMERS_PER_CHEF * #profile.Employees then
        return
    end

    local seat, path = findSeat(model, profile.Building.Furniture)

    if not seat then
        return
    end

    -- Better ratings bring customers sooner: about 24 s apart at 1 star, 12 s at 5 stars.
    -- Chefs bring more, because they can serve them.
    local seconds = (27 - 3 * CookingRules.GetStars(profile.Ratings)) / (1 + 0.3 * #profile.Employees)

    state.NextCustomerAt = os.clock() + seconds * (0.8 + math.random() * 0.4)

    state.TakenSeats[seat] = true

    task.spawn(function()
        local success, problem = pcall(visit, model, profile, seat, path)
        state.TakenSeats[seat] = nil

        if not success then
            warn("[Customer]", problem)
        end
    end)
end

function CustomerService:HasCustomers(model)
    return next(getState(model).TakenSeats) ~= nil
end

function CustomerService:GetOrders(model)
    return getState(model).Orders
end

function CustomerService:GetSecondsLeft(order)
    return getSecondsLeft(order)
end

-- Sends the new bills to the kitchen. Returns how many.
function CustomerService:PrintBills(model)
    local count = 0

    for _, order in ipairs(getState(model).Orders) do
        if not order.Printed then
            order.Printed = true
            count += 1
        end
    end

    if count > 0 then
        onOrdersChanged(model)
    end

    return count
end

function CustomerService:TakeOrder(order)
    order.Taken = true
    onOrdersChanged(order.Model)
end

-- For chefs. The oldest free bill that can still be cooked in time, or else the newest one.
-- Always taking the oldest would mean every customer leaves just before the food comes.
function CustomerService:TakeNextOrder(model, secondsNeeded)
    local chosen

    for _, order in ipairs(getState(model).Orders) do
        if order.Printed and not order.Taken then
            chosen = order

            if getSecondsLeft(order) >= secondsNeeded then
                break
            end
        end
    end

    if chosen then
        chosen.ByChef = true
        CustomerService:TakeOrder(chosen)
    end

    return chosen
end

function CustomerService:IsWaiting(order)
    return table.find(getState(order.Model).Orders, order) ~= nil
end

function CustomerService:ReleaseOrder(order)
    if CustomerService:IsWaiting(order) then
        order.Taken = false
        order.ByChef = false
        onOrdersChanged(order.Model)
    end
end

local function countDecor(layout)
    local count = 0

    for _, entry in ipairs(layout) do
        if FurnitureCatalog.Get(entry.Id).Category == "Decor" then
            count += 1
        end
    end

    return count
end

-- Pays the restaurant, minus the share (0 to 1) of whoever cooked it.
-- problem is the customer's complaint, or nil.
-- Returns the review, or nil if the customer is already gone.
function CustomerService:Serve(order, quality, share, problem)
    local profile = RestaurantProfileService:GetRestaurant(
        order.Model:GetAttribute("RestaurantId")
    )

    if not profile or order.Review or not CustomerService:IsWaiting(order) then
        return nil
    end

    local review = CookingRules.Review(
        order.Recipe, order.Price, quality, os.clock() - order.CreatedAt,
        countDecor(profile.Building.Furniture), #profile.Menu.Items
    )
    local amount = order.Price + review.Tip

    review.Comment = problem or review.Comment
    review.Cut = math.floor(amount * share)
    order.Review = review

    local business = profile.Business
    business.Balance += amount - review.Cut
    business.TotalExpenses += review.Cut
    business.TotalRevenue += amount
    business.TotalOrders += 1
    business.TotalCustomers += 1

    CookingRules.AddReview(profile.Ratings, review)

    table.insert(profile.SalesHistory, {
        Dish = order.Recipe.Name,
        Amount = amount,
        Stars = review.Overall,
        Comment = review.Comment,
        Timestamp = os.time(),
    })

    if #profile.SalesHistory > MAX_SALES_HISTORY then
        table.remove(profile.SalesHistory, 1)
    end

    return review
end

function CustomerService:Init()
    task.spawn(function()
        while true do
            task.wait(1)

            for model in pairs(states) do
                if not model:IsDescendantOf(Workspace) then
                    states[model] = nil
                end
            end

            for _, model in ipairs(Workspace.Restaurants:GetChildren()) do
                if model:GetAttribute("IsOpen") then
                    trySpawn(model)
                end
            end
        end
    end)

    print("[Customer] Service initialized")
end

return CustomerService
