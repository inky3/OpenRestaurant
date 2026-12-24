
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CookingRules = require(script.Parent.CookingRules)
local DishModel = require(ReplicatedStorage.Shared.DishModel)
local FurnitureCatalog = require(ReplicatedStorage.Shared.FurnitureCatalog)
local LayoutRules = require(ReplicatedStorage.Shared.LayoutRules)
local RestaurantKinds = require(ReplicatedStorage.Shared.RestaurantKinds)
local Funnel = require(script.Parent.Funnel)
local GoalService = require(script.Parent.GoalService)
local Ledger = require(script.Parent.Ledger)
local Looks = require(script.Parent.Looks)
local Npc = require(script.Parent.Npc)
local RecipeShop = require(script.Parent.RecipeShop)
local RestaurantProfileService = require(script.Parent.RestaurantProfileService)
local Sounds = require(script.Parent.Sounds)
local StandardMenu = require(script.Parent.StandardMenu)
local Stock = require(script.Parent.Stock)

local CustomerService = {
    -- KitchenService sets these.
    OnServeRequested = nil, -- (player, order)
    OnCleanRequested = nil, -- (player, model, seat)
    OnOrderCancelled = nil, -- (order)
    OnOrdersChanged = nil, -- (model)
    OnNoSeat = nil, -- (model)
    OnAskedInVain = nil, -- (model, name of the dish)
}

local WALK_SPEED = 12
local EATING_SECONDS = 6
local BITES = 3 -- that can be heard
local HAPPY_STARS = 4
local MAX_SALES_HISTORY = 50
local DRINK_CHANCE = 0.45 -- to go with the food
local SECOND_DISH_CHANCE = 0.3
local LESSON_CHANCE = 0.45 -- how often a customer picks the dish the player is learning
local RARE_LESSON_CHANCE = 0.25 -- the same for a dish that is not popular here
local POPULAR_CHANCE = 0.85 -- how often a customer picks what the restaurant is known for
local PAIR_CHANCE = 0.4 -- two friends who share a table
local SEAT_PATIENCE_SECONDS = 20
local ORDER_SECONDS = 2
local ASK_CHANCE = 0.1 -- that somebody comes for a dish from the recipe shop
local ASK_AFTER_ORDERS = 10 -- not while everything is new
local ASK_SECONDS = 2.5
local CASHIER_ORDER_SECONDS = 0.8
local CASHIER_PATIENCE = 15 -- seconds that guests wait longer when somebody greeted them

local QUEUE_SECONDS = 60
local QUEUE_GAP = 3.5 -- studs
local SEAT_REACH = 1.8 * LayoutRules.CELL -- from where they stand to the seat

-- Dishes in front of a seat, in the measures of PartModels
local DISH_SCALE = 0.42
local DISH_DISTANCE = 1.95
local DISH_PLACES = { 0, -0.85, 0.85 }

-- How customers feel while they wait: { part of the time that is left, face, color }
local MOODS = {
    { 0.6, "😊", Color3.fromRGB(150, 210, 150) },
    { 0.25, "😐", Color3.fromRGB(245, 205, 110) },
    { 0, "😠", Color3.fromRGB(235, 120, 100) },
}

-- Queue is the customers in line for the cashier, the first one first.
-- [restaurant model] = { Orders, Queue, TakenSeats, NextCustomerAt, LastNumber, AtCashier, Visitors, WaitingForSeat, WantedDish, Dishes, OrderedAt, DirtySeats, Planned }
-- Planned is [customer] = the dishes they are about to order.
-- TakenSeats is [seat] = the party of the customer. Friends are in the same party.
-- WantedDish is what the next customer will order, or nil.
-- Visitors, WaitingForSeat and Dishes (ordered so far) are counts. OrderedAt is
-- [recipe id] = the count when it was ordered last.
-- DirtySeats is [seat] = { Models, IsClaimed }. Nobody sits there before it is clean.
-- AtCashier is the seat of the customer who is ordering there.
local states = {}

local function pick(list)
    return list[math.random(#list)]
end

local function getState(model)
    local state = states[model]

    if not state then
        state = {
            Orders = {}, Queue = {}, TakenSeats = {}, DirtySeats = {}, Planned = {}, NextCustomerAt = 0, LastNumber = 0,
            Visitors = 0, WaitingForSeat = 0, Dishes = 0, OrderedAt = {},
        }
        states[model] = state
    end

    return state
end

-- Removes and returns a random dish: mostly a popular one, and one of those that were
-- not ordered for the longest time.
local function takeDish(dishes, state, popular)
    local wanted = {}
    local wantsPopular = math.random() < POPULAR_CHANCE

    for _, recipe in ipairs(dishes) do
        if CookingRules.IsPopular(recipe, popular) == wantsPopular then
            table.insert(wanted, recipe)
        end
    end

    if #wanted == 0 then
        wanted = table.clone(dishes)
    end

    table.sort(wanted, function(a, b)
        return (state.OrderedAt[a.RecipeId] or 0) < (state.OrderedAt[b.RecipeId] or 0)
    end)

    local recipe = wanted[math.random(math.ceil(#wanted / 2))]
    table.remove(dishes, table.find(dishes, recipe))

    return recipe
end

-- The stock without what goes into the bills that nobody has started to cook
local function getStockLeft(profile, state)
    local left = table.clone(Stock.Of(profile))

    for _, order in ipairs(state.Orders) do
        for index = order.Served + (order.Taken and 2 or 1), #order.Recipes do
            Stock.TakeAll(left, order.Recipes[index])
        end
    end

    for _, recipes in pairs(state.Planned) do
        for _, recipe in ipairs(recipes) do
            Stock.TakeAll(left, recipe)
        end
    end

    return left
end

local function hasAnythingLeft(profile, state)
    local left = getStockLeft(profile, state)

    for _, recipe in ipairs(profile.Menu.Items) do
        if Stock.CanMake(left, recipe) then
            return true
        end
    end

    return false
end

-- What one customer orders: food (or just a drink where those are popular), and later in
-- the game also a drink, which comes first, or more food. wantedDish is on it for sure. Only what is in stock.
-- Returns an empty list if everything is too expensive.
local function chooseDishes(profile, state, wantedDish)
    local food, drinks = {}, {}
    local isOrdered = {}
    local lesson
    local popular = RestaurantKinds.Get(profile.Kind).Popular
    local left = getStockLeft(profile, state)

    for _, order in ipairs(state.Orders) do
        for _, recipe in ipairs(order.Recipes) do
            isOrdered[recipe] = true
        end
    end

    for _, recipe in ipairs(profile.Menu.Items) do
        local budget = CookingRules.GetFairPrice(recipe) * (1 + math.random() * 0.6)

        if Stock.CanMake(left, recipe) and (recipe == wantedDish or recipe.Price <= budget) then
            table.insert(CookingRules.IsDrink(recipe) and drinks or food, recipe)

            if StandardMenu.IsLesson(profile, recipe) and not isOrdered[recipe]
                and state.OrderedAt[recipe.RecipeId] ~= state.Dishes -- not twice in a row
                and math.random() < (CookingRules.IsPopular(recipe, popular) and LESSON_CHANCE or RARE_LESSON_CHANCE) then
                lesson = recipe
            end
        end
    end

    local first = wantedDish and (table.find(food, wantedDish) or table.find(drinks, wantedDish)) and wantedDish or lesson
    local chosen = {}
    local maximum = CookingRules.GetMaxDishes(profile.Business.TotalOrders)

    if first and CookingRules.IsDrink(first) then
        table.insert(chosen, first)
        drinks = {}
    elseif first then
        table.remove(food, table.find(food, first))
        table.insert(chosen, first)
    end

    local isEnough = first ~= nil and not CookingRules.IsDrink(first)
        or popular.Drinks and #drinks > 0 and math.random() < 0.5 -- only a drink

    if #food > 0 and not isEnough and #chosen < maximum then
        table.insert(chosen, takeDish(food, state, popular))
    end

    if #drinks > 0 and (#chosen == 0 or #chosen < maximum and math.random() < DRINK_CHANCE) then
        table.insert(chosen, 1, takeDish(drinks, state, popular))
    end

    if #food > 0 and #chosen < maximum and math.random() < SECOND_DISH_CHANCE then
        table.insert(chosen, takeDish(food, state, popular))
    end

    -- Two dishes may need the last portion of the same thing.
    local possible = {}

    for _, recipe in ipairs(chosen) do
        if Stock.TakeAll(left, recipe) then
            state.Dishes += 1
            state.OrderedAt[recipe.RecipeId] = state.Dishes
            table.insert(possible, recipe)
        end
    end

    return possible
end

local function getNames(recipes)
    local names = {}

    for _, recipe in ipairs(recipes) do
        table.insert(names, recipe.Name)
    end

    return table.concat(names, " + ")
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

local function putReadyAway(order)
    if order.Ready then
        order.Ready.Model:Destroy()
        order.Ready = nil
    end
end

local function removeOrder(order)
    local orders = getState(order.Model).Orders
    local index = table.find(orders, order)

    if index then
        putReadyAway(order)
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
    prompt.RequiresLineOfSight = false
    prompt.MaxActivationDistance = 11
    prompt.Parent = npc.HumanoidRootPart

    prompt.Triggered:Connect(function(player)
        CustomerService.OnServeRequested(player, order)
    end)

    while npc:IsDescendantOf(Workspace) and not order.Review do
        local left = getSecondsLeft(order) / CookingRules.PATIENCE_SECONDS

        if left <= 0 then
            break
        end

        for _, mood in ipairs(MOODS) do
            if left > mood[1] then
                Npc.ShowMood(npc, mood[2], mood[3])
                break
            end
        end

        task.wait(0.5)
    end

    prompt:Destroy()
    removeOrder(order)
end

-- Recipe and Price are the dish that has to come next. Served counts the ones before it.
local function createOrder(model, npc, seat, recipes, isPrinted)
    local state = getState(model)
    state.LastNumber += 1

    local order = {
        Number = state.LastNumber,
        Recipes = recipes,
        Served = 0,
        Recipe = recipes[1],
        Price = recipes[1].Price,
        Model = model,
        Customer = npc,
        Seat = seat,
        CreatedAt = os.clock() + (model:GetAttribute("HasCashier") and CASHIER_PATIENCE or 0),
        OnTable = {}, -- { Plate, Model } of every dish they got
        Printed = isPrinted,
        Taken = false,
        ByChef = false,
        Review = nil,
    }

    state.Planned[npc] = nil
    table.insert(state.Orders, order)
    onOrdersChanged(model)

    return order
end

-- Puts a dish on the table in front of the seat, the first one in the middle.
local function showOnTable(model, seat, place, plate, grade, isDirty)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Include
    params.FilterDescendantsInstances = { model.Furniture }

    local above = seat.CFrame * CFrame.new(
        DISH_PLACES[place] * LayoutRules.SCALE, 5, -DISH_DISTANCE * LayoutRules.SCALE
    )
    local top = Workspace:Raycast(above.Position, Vector3.new(0, -5, 0), params)

    if not top then
        return nil
    end

    return DishModel.PutDown(
        seat, plate, grade, above - above.Position + top.Position + Vector3.new(0, 0.08, 0),
        DISH_SCALE * LayoutRules.SCALE, isDirty
    )
end

-- What is left after the meal. The seat is not free before somebody clears it.
local function leaveDirty(model, order)
    local seat = order.Seat
    local models = {}

    for place, served in ipairs(order.OnTable) do
        if served.Model then
            served.Model:Destroy()
            table.insert(models, showOnTable(model, seat, place, served.Plate, nil, true))
        end
    end

    if #models == 0 then
        return
    end

    getState(model).DirtySeats[seat] = { Models = models, IsClaimed = false }

    local part = models[1]:FindFirstChildWhichIsA("BasePart")
    part:SetAttribute("OwnerUserId", model:GetAttribute("OwnerUserId"))

    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = "CleanPrompt"
    prompt.ActionText = "Clear the table"
    prompt.HoldDuration = 0.6
    prompt.RequiresLineOfSight = false
    prompt.MaxActivationDistance = 9
    prompt.Parent = part
    CollectionService:AddTag(part, "DirtyDish")

    prompt.Triggered:Connect(function(player)
        CustomerService.OnCleanRequested(player, model, seat)
    end)
end

local function toPoints(model, path)
    return Npc.ToPoints(model, path)
end

-- In front of the entrance. x is how far along the street.
local function getOutside(model, x)
    return LayoutRules.ToWorld(model, LayoutRules.CELL / 2 + x, 3.5, LayoutRules.STREET_Z)
end

local function reverse(path)
    local result = {}

    for _, corner in ipairs(path) do
        table.insert(result, 1, corner)
    end

    return result
end

-- The path to the customers' side of a cashier, and the direction on the plan from there to
-- the cashier.
local function findCashierPath(building)
    for _, entry in ipairs(building.Furniture) do
        if entry.Id == "Cashier" then
            local x, z = LayoutRules.GetCenter(entry.Id, entry.X, entry.Z, entry.R)
            local angle = math.rad(entry.R * 90)
            local path = LayoutRules.FindPath(
                building, entry, x - math.sin(angle) * LayoutRules.CELL, z - math.cos(angle) * LayoutRules.CELL
            )

            if path then
                return path, Vector3.new(math.sin(angle), 0, math.cos(angle))
            end
        end
    end
end

local function leave(model, npc, humanoid, wayOut)
    local points = toPoints(model, wayOut)
    table.insert(points, getOutside(model, 0))
    Npc.Walk(npc, humanoid, points)
    npc:Destroy()
end

local function leaveQueue(state, npc)
    local place = table.find(state.Queue, npc)

    if place then
        table.remove(state.Queue, place)
    end
end

-- Returns the order, or nil after the customer has left.
local function orderAtCashier(model, building, npc, humanoid, seat, recipes, complaint)
    local state = getState(model)
    local deadline = os.clock() + QUEUE_SECONDS

    table.insert(state.Queue, npc)

    -- One at a time; the others stand in line along the street.
    while (state.AtCashier or state.Queue[1] ~= npc) and os.clock() < deadline
        and npc:IsDescendantOf(Workspace) do
        local place = table.find(state.Queue, npc)

        Npc.ShowMood(npc, MOODS[1][2], MOODS[1][3])
        Npc.Walk(npc, humanoid, {
            getOutside(model, -place * QUEUE_GAP),
        })
        Npc.Face(npc, LayoutRules.ToDirection(model, 1, 0))
        task.wait(0.5)
    end

    leaveQueue(state, npc)

    local path, toCashier = findCashierPath(building)

    if not path or state.AtCashier then
        npc:Destroy()
        return nil
    end

    state.AtCashier = seat

    local order

    if Npc.Walk(npc, humanoid, toPoints(model, path)) then
        Npc.Face(npc, LayoutRules.ToDirection(model, toCashier.X, toCashier.Z))
        Npc.Say(npc, #recipes > 0 and getNames(recipes) .. ", please!" or complaint)
        task.wait(model:GetAttribute("HasCashier") and CASHIER_ORDER_SECONDS or ORDER_SECONDS)

        if #recipes > 0 and npc:IsDescendantOf(Workspace) then
            order = createOrder(model, npc, seat, recipes, true)
        end
    end

    state.AtCashier = nil

    if not order then
        leave(model, npc, humanoid, reverse(path))
    end

    return order
end

-- Returns a random free seat that can be reached, and its furniture. Friends sit
-- together. Strangers never share a table, but they do share a bar.
local function findSeat(model, building, party)
    local takenSeats = getState(model).TakenSeats
    local dirtySeats = getState(model).DirtySeats
    local partyAt = {}
    local withFriend = {}
    local isShared = {}
    local seats = {}

    -- The owner may have left the game while this customer was waiting.
    if not model:IsDescendantOf(Workspace) then
        return nil
    end

    for _, entry in ipairs(building.Furniture) do
        isShared[entry.Uid] = FurnitureCatalog.Get(entry.Id).Shared
    end

    for seat, other in pairs(takenSeats) do
        local uid = seat:GetAttribute("Uid")

        if other == party or not isShared[uid] then
            partyAt[uid] = other
        end
    end

    for _, descendant in ipairs(model.Furniture:GetDescendants()) do
        if descendant:GetAttribute("CustomerSeat")
            and not takenSeats[descendant] and not dirtySeats[descendant] and not descendant.Occupant then
            local other = partyAt[descendant:GetAttribute("Uid")]

            if other == party then
                table.insert(withFriend, descendant)
            elseif not other then
                table.insert(seats, descendant)
            end
        end
    end

    if #withFriend > 0 then
        seats = withFriend
    end

    while #seats > 0 do
        local seat = table.remove(seats, math.random(#seats))
        local offset = LayoutRules.ToPlan(model, seat.Position)

        for _, entry in ipairs(building.Furniture) do
            if entry.Uid == seat:GetAttribute("Uid") then
                local path = LayoutRules.FindPath(building, entry, offset.X, offset.Z)
                local last = path and path[#path]

                -- Not through the table to its other side
                if last and math.abs(last.X - offset.X) <= SEAT_REACH
                    and math.abs(last.Z - offset.Z) <= SEAT_REACH then
                    return seat, entry
                end
            end
        end
    end
end

-- Waits at the street for a table. Returns the seat, now taken, and its furniture,
-- or nil after the customer has left.
local function waitForSeat(model, building, ratings, npc, humanoid, party)
    local state = getState(model)
    local seat, entry = findSeat(model, building, party)

    if not seat then
        local deadline = os.clock() + SEAT_PATIENCE_SECONDS
        local spot = getOutside(model, 3 + state.WaitingForSeat % 8 * 2.5)

        state.WaitingForSeat += 1
        Npc.Walk(npc, humanoid, { spot })

        while not seat and os.clock() < deadline and model:GetAttribute("IsOpen")
            and npc:IsDescendantOf(Workspace) do
            Npc.Say(npc, deadline - os.clock() > SEAT_PATIENCE_SECONDS / 2
                and "Any free table?" or "😤 No table?!")
            task.wait(0.5)
            seat, entry = findSeat(model, building, party)
        end

        state.WaitingForSeat -= 1
    end

    if seat then
        state.TakenSeats[seat] = party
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

local function visit(model, profile, visitor, party, wantedDish)
    local building = profile.Building
    local npc, humanoid = Npc.Create(
        model, "Customer", getOutside(model, 0), WALK_SPEED, Looks.Random()
    )
    visitor.Npc = npc

    local seat, entry = waitForSeat(model, building, profile.Ratings, npc, humanoid, party)

    if not seat then
        return
    end

    visitor.Seat = seat

    local seatOffset = LayoutRules.ToPlan(model, seat.Position)

    local recipes = chooseDishes(profile, getState(model), wantedDish)
    local atTable = LayoutRules.TakesTableOrders(building.Level)
    local order

    getState(model).Planned[npc] = recipes

    -- Somebody else may have ordered the last dish while they walked in.
    local complaint = hasAnythingLeft(profile, getState(model)) and "💸 Too expensive!" or "😕 All sold out!"

    if #recipes == 0 and #profile.Menu.Items > 0 then
        CookingRules.AddReview(profile.Ratings, { Price = complaint == "💸 Too expensive!" and 1 or nil })
    end

    if not atTable then
        order = orderAtCashier(model, building, npc, humanoid, seat, recipes, complaint)

        if not order then
            return
        end
    end

    local wayIn = LayoutRules.FindPath(building, entry, seatOffset.X, seatOffset.Z)
    local from = LayoutRules.ToPlan(model, npc:GetPivot().Position)
    local path = not atTable
        and LayoutRules.FindPath(building, entry, seatOffset.X, seatOffset.Z, from.X, from.Z, from.Y) or wayIn

    if not Npc.Walk(npc, humanoid, toPoints(model, path)) then
        return
    end

    Npc.SitOn(npc, seat)

    -- The restaurant may have closed for good while they sat down.
    if not npc:IsDescendantOf(Workspace) then
        return
    end

    Npc.Say(npc, "")

    if atTable and #recipes > 0 then
        order = createOrder(model, npc, seat, recipes, false)
    end

    if order then
        waitForFood(npc, order)

        if not npc:IsDescendantOf(Workspace) then
            return
        end

        if order.Review then
            Npc.Say(npc, string.format("%.1f ★  %s", order.Review.Overall, order.Review.Comment))

            for _ = 1, BITES do
                -- Drinks come first, so this one is food if there is any.
                if not CookingRules.IsDrink(recipes[#recipes]) then
                    Sounds.Play(seat, "Eat")
                end

                task.wait(EATING_SECONDS / BITES)
            end
        else
            CookingRules.AddReview(profile.Ratings, { Service = 1 })
            CustomerService.OnOrderCancelled(order)
            Npc.Say(npc, "😡 Too slow! I'm leaving.")
            task.wait(2)
        end
    else
        Npc.Say(npc, complaint)
        task.wait(3)
    end

    if not npc:IsDescendantOf(Workspace) then
        return
    end

    if order then
        leaveDirty(model, order)
    end

    local wayOut = reverse(wayIn)
    Npc.Say(npc, "")
    Npc.StandUp(npc, seat, toPoints(model, wayOut)[1])
    leave(model, npc, humanoid, wayOut)
end

local function spawnCustomer(model, profile, party, wantedDish)
    local state = getState(model)
    state.Visitors += 1

    task.spawn(function()
        local visitor = {}
        local success, problem = pcall(visit, model, profile, visitor, party, wantedDish)

        state.Visitors -= 1
        leaveQueue(state, visitor.Npc)

        if visitor.Npc then
            state.Planned[visitor.Npc] = nil
        end

        if visitor.Seat then
            Npc.StandUp(nil, visitor.Seat)
            state.TakenSeats[visitor.Seat] = nil

            if state.AtCashier == visitor.Seat then
                state.AtCashier = nil
            end
        end

        if not success then
            warn("[Customer]", problem)

            if visitor.Npc then
                visitor.Npc:Destroy()
            end
        end
    end)
end

-- A recipe from the shop that is not on the menu, or nil
local function getWish(profile)
    local missing, popular = {}, {}

    for _, idea in ipairs(RecipeShop.All) do
        local isHere = false
        local ingredients = {}

        for index, id in ipairs(idea.Ingredients) do
            ingredients[index] = { IngredientId = id }
        end

        for _, recipe in ipairs(profile.Menu.Items) do
            isHere = isHere or recipe.ShopId == idea.Id
        end

        if not isHere then
            local isPopular = CookingRules.IsPopular({ Ingredients = ingredients }, RestaurantKinds.Get(profile.Kind).Popular)
            table.insert(isPopular and popular or missing, idea)
        end
    end

    -- First what fits this kind of restaurant
    return #popular > 0 and pick(popular) or #missing > 0 and pick(missing) or nil
end

-- Somebody walks up to the cashier, asks for a dish they do not have here, and leaves.
local function ask(model, profile, idea)
    local path, toCashier = findCashierPath(profile.Building)

    if not path then
        return
    end

    local npc, humanoid = Npc.Create(model, "Shopper", getOutside(model, 0), WALK_SPEED, Looks.Random())

    if Npc.Walk(npc, humanoid, toPoints(model, path)) then
        Npc.Face(npc, LayoutRules.ToDirection(model, toCashier.X, toCashier.Z))
        Npc.Say(npc, "🤔 Do you have " .. idea.Name .. "?")
        task.wait(ASK_SECONDS)
    end

    if npc:IsDescendantOf(Workspace) then
        profile.Asked = profile.Asked or {}
        profile.Asked[idea.Id] = (profile.Asked[idea.Id] or 0) + 1
        CookingRules.OnAskedInVain(profile.Ratings)
        CustomerService.OnAskedInVain(model, idea.Name)
        Npc.Say(npc, "😕 No? What a pity.")
        leave(model, npc, humanoid, reverse(path))
    end
end

local function trySpawn(model, profile)
    local state = getState(model)

    if #profile.Menu.Items == 0 or os.clock() < state.NextCustomerAt or not hasAnythingLeft(profile, state) then
        return
    end

    local wantedDish = state.WantedDish
    state.WantedDish = nil

    if not wantedDish and profile.Business.TotalOrders >= ASK_AFTER_ORDERS and math.random() < ASK_CHANCE then
        local wish = getWish(profile)

        if wish then
            task.spawn(ask, model, profile, wish)
        end
    end

    local party = {}
    local isPair = not wantedDish and math.random() < PAIR_CHANCE

    -- No limit: the stars decide how many come, and too few tables cost stars.
    state.NextCustomerAt = os.clock() + CookingRules.GetCustomerInterval(profile.Ratings.Stars)
        * (0.8 + math.random() * 0.4) * (isPair and 2 or 1)
    spawnCustomer(model, profile, party, wantedDish)

    if isPair then
        task.delay(1, function()
            if model:IsDescendantOf(Workspace) and model:GetAttribute("IsOpen") then
                spawnCustomer(model, profile, party)
            end
        end)
    end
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

function CustomerService:GetTakenSeats(model)
    return getState(model).TakenSeats
end

function CustomerService:GetDirtySeats(model)
    return getState(model).DirtySeats
end

-- For cleaners: a dirty seat that nobody else is going to, or nil
function CustomerService:ClaimDirtySeat(model)
    for seat, dirt in pairs(getState(model).DirtySeats) do
        if not dirt.IsClaimed then
            dirt.IsClaimed = true
            return seat
        end
    end
end

-- Returns false if it was clean already.
function CustomerService:Clean(model, seat)
    local dirt = getState(model).DirtySeats[seat]

    if not dirt then
        return false
    end

    for _, dish in ipairs(dirt.Models) do
        dish:Destroy()
    end

    getState(model).DirtySeats[seat] = nil
    Sounds.Play(seat, "Clean")

    return true
end

-- A cleaner did not get there.
function CustomerService:ReleaseDirtySeat(model, seat)
    local dirt = getState(model).DirtySeats[seat]

    if dirt then
        dirt.IsClaimed = false
    end
end

-- How many orders there were so far
function CustomerService:CountOrders(model)
    return getState(model).LastNumber
end

-- A finished dish waits on the plate counter until a waiter takes it. See Serve for dish.
function CustomerService:SetReady(order, dish, counter)
    local place = (order.Number % 3 - 1) * 1.2

    dish.Model = DishModel.PutDown(
        counter, dish.Plate, dish.Grade and dish.Grade.Name,
        counter.CFrame * CFrame.new(place * LayoutRules.SCALE, 0.15, -0.55 * LayoutRules.SCALE), DISH_SCALE * LayoutRules.SCALE
    )
    order.Ready = dish
    order.Taken = true
    order.ByChef = true -- nobody else starts to cook it
    onOrdersChanged(order.Model)
end

-- For waiters: an order whose dish is ready and that nobody else is bringing, or nil
function CustomerService:TakeReady(model)
    for _, order in ipairs(getState(model).Orders) do
        if order.Ready and not order.Ready.IsCarried then
            order.Ready.IsCarried = true
            return order
        end
    end
end

function CustomerService:GetQueue(model)
    return getState(model).Queue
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
    local stock = Stock.Of(RestaurantProfileService:GetRestaurant(model:GetAttribute("RestaurantId")))

    for _, order in ipairs(getState(model).Orders) do
        if order.Printed and not order.Taken and Stock.CanMake(stock, order.Recipe) then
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
        putReadyAway(order)
        order.Taken = false
        order.ByChef = false
        onOrdersChanged(order.Model)
    end
end

-- Pays the restaurant. dish is { Plate, Quality, Problem, Grade, Share, OnServed }: Plate is
-- the food items, Quality 0 to 1, Problem the customer's complaint or nil, Grade one of
-- SkillCheck.GRADES or nil, Share (0 to 1) goes to the friend who cooked it, and
-- OnServed(review) is called at the end. The last three can be nil.
-- Returns the review, or nil if the customer is already gone. After the last dish the
-- order has a Review; before that, its Recipe is the next one.
function CustomerService:Serve(order, dish)
    local profile = RestaurantProfileService:GetRestaurant(
        order.Model:GetAttribute("RestaurantId")
    )

    if not profile or order.Review or not CustomerService:IsWaiting(order) then
        return nil
    end

    local review = CookingRules.Review(
        order.Recipe, order.Price, dish.Quality, os.clock() - order.CreatedAt,
        (FurnitureCatalog.GetDecor(profile.Building)), #profile.Menu.Items, not dish.Problem and dish.Grade and dish.Grade.Bonus or 0
    )
    local amount = review.Paid + review.Tip + review.SkillBonus

    review.Comment = dish.Problem or review.Comment
    review.Cut = math.floor(amount * (dish.Share or 0))
    putReadyAway(order)
    table.insert(order.OnTable, {
        Plate = dish.Plate,
        Model = showOnTable(order.Model, order.Seat, #order.OnTable + 1, dish.Plate, dish.Grade and dish.Grade.Name),
    })

    Sounds.Play(order.Seat, "Plate")

    local payer = order.Customer:FindFirstChild("HumanoidRootPart")

    if payer then
        Sounds.Play(payer, "Pay")

        if review.Tip > 0 then
            task.delay(0.7, function()
                Sounds.Play(payer, "Tip")
            end)
        end
    end

    local business = profile.Business
    business.Balance += amount - review.Cut
    Ledger.Sell(profile, order.Recipe.Name, amount)

    if review.Cut > 0 then
        Ledger.Pay(profile, "Friends", review.Cut)
    end

    business.TotalOrders += 1

    CookingRules.AddReview(profile.Ratings, review)

    local owner = Players:GetPlayerByUserId(profile.Identity.OwnerUserId)
    GoalService:Count(owner, "Sell")
    Funnel.Reach(owner, "Sold a dish")

    if business.TotalOrders >= 10 then
        Funnel.Reach(owner, "Sold 10 dishes")
    end

    if review.Overall >= HAPPY_STARS then
        GoalService:Count(owner, "Happy")
    end

    if review.Tip > 0 then
        GoalService:Count(owner, "Tip")
    end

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

    order.Served += 1
    local nextRecipe = order.Recipes[order.Served + 1]

    if nextRecipe then
        order.Recipe = nextRecipe
        order.Price = nextRecipe.Price
        order.CreatedAt = os.clock() -- happy again, for now
        onOrdersChanged(order.Model)
    else
        business.TotalCustomers += 1
        order.Review = review
        removeOrder(order) -- at once, so nobody can take this bill again
    end

    if dish.OnServed then
        dish.OnServed(review)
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
                    model:SetAttribute("Reviews", profile.Ratings.ReviewCount)
                    model:SetAttribute("Balance", profile.Business.Balance)
                    model:SetAttribute("Visitors", getState(model).Visitors)
                    Sounds.Ambience(model.Ambience, getState(model).Visitors)

                    local dirtyCount = 0

                    for seat in pairs(getState(model).DirtySeats) do
                        if seat:IsDescendantOf(model) then
                            dirtyCount += 1
                        else
                            getState(model).DirtySeats[seat] = nil -- sold with its dishes
                        end
                    end

                    model:SetAttribute("DirtySeats", dirtyCount)

                    if model:GetAttribute("IsOpen") then
                        trySpawn(model, profile)
                    end
                end
            end
        end
    end)

    print("[Customer] Service initialized")
end

return CustomerService
