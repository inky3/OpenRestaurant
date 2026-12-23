
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CookingRules = require(script.Parent.CookingRules)
local FurnitureCatalog = require(ReplicatedStorage.Shared.FurnitureCatalog)
local LayoutRules = require(ReplicatedStorage.Shared.LayoutRules)
local Npc = require(script.Parent.Npc)
local RestaurantProfileService = require(script.Parent.RestaurantProfileService)
local StandardMenu = require(script.Parent.StandardMenu)

local CustomerService = {
    -- KitchenService sets these.
    OnServeRequested = nil, -- (player, order)
    OnOrderCancelled = nil, -- (order)
    OnOrdersChanged = nil, -- (model)
    OnNoSeat = nil, -- (model)
}

local WALK_SPEED = 12
local EATING_SECONDS = 6
local MAX_SALES_HISTORY = 50
local LESSON_CHANCE = 0.7 -- how often a customer picks the dish the player is learning
local SEAT_PATIENCE_SECONDS = 20
local SIT_ANIMATION = "rbxassetid://2506281703"

local OUTSIDE = Vector3.new(LayoutRules.CELL / 2, 3.5, LayoutRules.STREET_Z)
local STANDING_HEIGHT = LayoutRules.FLOOR_HEIGHT + 3
local QUEUE_SECONDS = 60

local COLORS = {
    Color3.fromRGB(198, 83, 70), Color3.fromRGB(70, 120, 180),
    Color3.fromRGB(90, 150, 100), Color3.fromRGB(230, 180, 80),
    Color3.fromRGB(130, 95, 160), Color3.fromRGB(60, 65, 80),
}

-- [restaurant model] = { Orders, TakenSeats, NextCustomerAt, LastNumber, AtCashier, Visitors, WaitingForSeat, WantedDish }
-- WantedDish is what the next customer will order, or nil.
-- Visitors and WaitingForSeat are counts.
-- AtCashier is the seat of the customer who is ordering there.
local states = {}

local function pick(list)
    return list[math.random(#list)]
end

local function getState(model)
    local state = states[model]

    if not state then
        state = {
            Orders = {}, TakenSeats = {}, NextCustomerAt = 0, LastNumber = 0,
            Visitors = 0, WaitingForSeat = 0,
        }
        states[model] = state
    end

    return state
end

local function chooseDish(profile)
    local affordable = {}

    for _, recipe in ipairs(profile.Menu.Items) do
        local budget = CookingRules.GetFairPrice(recipe) * (1 + math.random() * 0.6)

        if recipe.Price <= budget and StandardMenu.GetTip(profile, recipe)
            and math.random() < LESSON_CHANCE then
            return recipe
        elseif recipe.Price <= budget then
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
    prompt.MaxActivationDistance = 11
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

local function createOrder(model, npc, seat, recipe, isPrinted)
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
        Printed = isPrinted,
        Taken = false,
        ByChef = false,
        Review = nil,
    }

    table.insert(state.Orders, order)
    onOrdersChanged(model)

    return order
end

local function toPoints(model, path)
    local center = model:GetAttribute("Center")
    local points = {}

    for _, corner in ipairs(path) do
        table.insert(points, center + Vector3.new(corner.X, STANDING_HEIGHT + corner.Y, corner.Z))
    end

    return points
end

local function reverse(path)
    local result = {}

    for _, corner in ipairs(path) do
        table.insert(result, 1, corner)
    end

    return result
end

-- The path to the customers' side of a cashier.
local function findCashierPath(building)
    for _, entry in ipairs(building.Furniture) do
        if entry.Id == "Cashier" then
            local x, z = LayoutRules.GetCenter(entry.Id, entry.X, entry.Z, entry.R)
            local angle = math.rad(entry.R * 90)
            local path = LayoutRules.FindPath(
                building, entry, x - math.sin(angle) * LayoutRules.CELL, z - math.cos(angle) * LayoutRules.CELL
            )

            if path then
                return path
            end
        end
    end
end

local function leave(model, npc, humanoid, wayOut)
    local points = toPoints(model, wayOut)
    table.insert(points, model:GetAttribute("Center") + OUTSIDE)
    Npc.Walk(npc, humanoid, points)
    npc:Destroy()
end

-- Returns the order, or nil after the customer has left.
local function orderAtCashier(model, building, npc, humanoid, seat, recipe)
    local state = getState(model)
    local deadline = os.clock() + QUEUE_SECONDS

    -- One at a time; the others wait at the street.
    while state.AtCashier and os.clock() < deadline and npc:IsDescendantOf(Workspace) do
        Npc.Say(npc, "Waiting in line...")
        task.wait(0.5)
    end

    local path = findCashierPath(building)

    if not path or state.AtCashier then
        npc:Destroy()
        return nil
    end

    state.AtCashier = seat

    local order

    if Npc.Walk(npc, humanoid, toPoints(model, path)) then
        Npc.Say(npc, recipe and recipe.Name .. ", please!" or "💸 Too expensive!")
        task.wait(2)

        if recipe and npc:IsDescendantOf(Workspace) then
            order = createOrder(model, npc, seat, recipe, true)
        end
    end

    state.AtCashier = nil

    if not order then
        leave(model, npc, humanoid, reverse(path))
    end

    return order
end

-- Returns a random free seat that can be reached, and its furniture.
local function findSeat(model, building)
    local takenSeats = getState(model).TakenSeats
    local center = model:GetAttribute("Center")
    local seats = {}

    -- The owner may have left the game while this customer was waiting.
    if not model:IsDescendantOf(Workspace) then
        return nil
    end

    for _, descendant in ipairs(model.Furniture:GetDescendants()) do
        if descendant:GetAttribute("CustomerSeat")
            and not takenSeats[descendant] and not descendant.Occupant then
            table.insert(seats, descendant)
        end
    end

    while #seats > 0 do
        local seat = table.remove(seats, math.random(#seats))
        local offset = seat.Position - center

        for _, entry in ipairs(building.Furniture) do
            if entry.Uid == seat:GetAttribute("Uid") then
                if LayoutRules.FindPath(building, entry, offset.X, offset.Z) then
                    return seat, entry
                end
            end
        end
    end
end

-- Waits at the street for a table. Returns the seat, now taken, and its furniture,
-- or nil after the customer has left.
local function waitForSeat(model, building, ratings, npc, humanoid)
    local state = getState(model)
    local seat, entry = findSeat(model, building)

    if not seat then
        local deadline = os.clock() + SEAT_PATIENCE_SECONDS
        local spot = model:GetAttribute("Center") + OUTSIDE + Vector3.new(3 + state.WaitingForSeat % 8 * 2.5, 0, 0)

        state.WaitingForSeat += 1
        Npc.Walk(npc, humanoid, { spot })

        while not seat and os.clock() < deadline and model:GetAttribute("IsOpen")
            and npc:IsDescendantOf(Workspace) do
            Npc.Say(npc, deadline - os.clock() > SEAT_PATIENCE_SECONDS / 2
                and "Is there a free table?" or "😤 Still no table?!")
            task.wait(0.5)
            seat, entry = findSeat(model, building)
        end

        state.WaitingForSeat -= 1
    end

    if seat then
        state.TakenSeats[seat] = true
        return seat, entry
    end

    if npc:IsDescendantOf(Workspace) and model:GetAttribute("IsOpen") then
        CookingRules.AddReview(ratings, { Service = 1 })
        CustomerService.OnNoSeat(model)
        Npc.Say(npc, "😡 No free table! I'm leaving.")
        task.wait(2)
    end

    npc:Destroy()
end

local function visit(model, profile, visitor, wantedDish)
    local building = profile.Building
    local center = model:GetAttribute("Center")
    local npc, humanoid = Npc.Create(
        model, "Customer", center + OUTSIDE, WALK_SPEED, pick(COLORS), pick(COLORS)
    )
    local seat, entry = waitForSeat(model, building, profile.Ratings, npc, humanoid)

    if not seat then
        return
    end

    visitor.Seat = seat

    local seatOffset = seat.Position - center

    local recipe = chooseDish(profile)

    if recipe and wantedDish and table.find(profile.Menu.Items, wantedDish) then
        recipe = wantedDish
    end

    local atTable = LayoutRules.TakesTableOrders(building.Level)
    local order

    if not recipe and #profile.Menu.Items > 0 then
        CookingRules.AddReview(profile.Ratings, { Price = 1 })
    end

    if not atTable then
        order = orderAtCashier(model, building, npc, humanoid, seat, recipe)

        if not order then
            return
        end
    end

    local wayIn = LayoutRules.FindPath(building, entry, seatOffset.X, seatOffset.Z)
    local from = npc:GetPivot().Position - center
    local path = not atTable
        and LayoutRules.FindPath(building, entry, seatOffset.X, seatOffset.Z, from.X, from.Z, from.Y) or wayIn

    if not Npc.Walk(npc, humanoid, toPoints(model, path)) then
        return
    end

    seat:Sit(humanoid)

    local sitTrack = Npc.LoadAnimation(humanoid, SIT_ANIMATION)
    sitTrack:Play()

    if atTable and recipe then
        order = createOrder(model, npc, seat, recipe, false)
    end

    if order then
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
    else
        Npc.Say(npc, "💸 Too expensive!")
        task.wait(3)
    end

    if not npc:IsDescendantOf(Workspace) then
        return
    end

    sitTrack:Stop()
    humanoid.Sit = false
    task.wait(0.2)

    local wayOut = reverse(wayIn)
    npc:PivotTo(CFrame.new(toPoints(model, wayOut)[1]))
    leave(model, npc, humanoid, wayOut)
end

local function trySpawn(model)
    local profile = RestaurantProfileService:GetRestaurant(model:GetAttribute("RestaurantId"))
    local state = getState(model)

    if not profile or #profile.Menu.Items == 0 or os.clock() < state.NextCustomerAt then
        return
    end

    -- No limit: the stars decide how many come, and too few tables cost stars.
    state.NextCustomerAt = os.clock()
        + CookingRules.GetCustomerInterval(profile.Ratings.Stars) * (0.8 + math.random() * 0.4)
    state.Visitors += 1

    local wantedDish = state.WantedDish
    state.WantedDish = nil

    task.spawn(function()
        local visitor = {}
        local success, problem = pcall(visit, model, profile, visitor, wantedDish)

        state.Visitors -= 1

        if visitor.Seat then
            state.TakenSeats[visitor.Seat] = nil

            if state.AtCashier == visitor.Seat then
                state.AtCashier = nil
            end
        end

        if not success then
            warn("[Customer]", problem)
        end
    end)
end

-- Sends a customer right away, for the dish if there is one, so the owner can try it.
function CustomerService:InviteNow(model, dish)
    local state = getState(model)
    state.NextCustomerAt = 0
    state.WantedDish = dish
end

function CustomerService:HasCustomers(model)
    return getState(model).Visitors > 0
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

-- Floors and walls count a little too.
local function countDecor(building)
    local count = 0

    for _ in pairs(building.Floors) do
        count += 0.02
    end

    for _ in pairs(building.Walls) do
        count += 0.05
    end

    for _, entry in ipairs(building.Furniture) do
        if FurnitureCatalog.Get(entry.Id).Category == "Decor" and entry.Id ~= "Stairs" then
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
        countDecor(profile.Building), #profile.Menu.Items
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
                local profile = RestaurantProfileService:GetRestaurant(model:GetAttribute("RestaurantId"))

                -- For the money and stars on the player's screen
                if profile then
                    model:SetAttribute("Stars", profile.Ratings.Stars)
                    model:SetAttribute("Balance", profile.Business.Balance)
                end

                if model:GetAttribute("IsOpen") then
                    trySpawn(model)
                end
            end
        end
    end)

    print("[Customer] Service initialized")
end

return CustomerService
