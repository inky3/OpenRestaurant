
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CookingRules = require(script.Parent.CookingRules)
local LayoutRules = require(ReplicatedStorage.Shared.LayoutRules)
local RestaurantProfileService = require(script.Parent.RestaurantProfileService)

local CustomerService = {
    -- KitchenService sets these.
    OnServeRequested = nil, -- (player, order)
    OnOrderCancelled = nil, -- (order)
}

local WALK_SPEED = 10
local EATING_SECONDS = 6
local MAX_SALES_HISTORY = 50
local MAX_CUSTOMERS = 6 -- at once; more than one cook can serve only frustrates
local WALK_ANIMATION = "rbxassetid://507777826"
local SIT_ANIMATION = "rbxassetid://2506281703"

local OUTSIDE = Vector3.new(1, 3.5, -29)
local STANDING_HEIGHT = 4.5

local COLORS = {
    Color3.fromRGB(198, 83, 70), Color3.fromRGB(70, 120, 180),
    Color3.fromRGB(90, 150, 100), Color3.fromRGB(230, 180, 80),
    Color3.fromRGB(130, 95, 160), Color3.fromRGB(60, 65, 80),
}
local SKIN_COLORS = {
    Color3.fromRGB(240, 205, 175), Color3.fromRGB(205, 155, 115),
    Color3.fromRGB(150, 100, 70), Color3.fromRGB(95, 65, 45),
}

-- [restaurant model] = { Orders, TakenSeats, NextCustomerAt }
local states = {}

local function pick(list)
    return list[math.random(#list)]
end

local function getState(model)
    local state = states[model]

    if not state then
        state = { Orders = {}, TakenSeats = {}, NextCustomerAt = 0 }
        states[model] = state
    end

    return state
end

local function createCustomer(model, position)
    local skin, shirt, trousers = pick(SKIN_COLORS), pick(COLORS), pick(COLORS)

    local description = Instance.new("HumanoidDescription")
    description.HeadColor = skin
    description.LeftArmColor = skin
    description.RightArmColor = skin
    description.TorsoColor = shirt
    description.LeftLegColor = trousers
    description.RightLegColor = trousers

    local npc = Players:CreateHumanoidModelFromDescriptionAsync(
        description, Enum.HumanoidRigType.R15
    )
    npc.Name = "Customer"

    local humanoid = npc:FindFirstChildOfClass("Humanoid")
    humanoid.WalkSpeed = WALK_SPEED
    humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None

    local bubble = Instance.new("BillboardGui")
    bubble.Name = "Bubble"
    bubble.Size = UDim2.fromOffset(190, 48)
    bubble.StudsOffset = Vector3.new(0, 2.6, 0)
    bubble.MaxDistance = 70
    bubble.AlwaysOnTop = true
    bubble.Enabled = false
    bubble.Parent = npc:FindFirstChild("Head")

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundColor3 = Color3.fromRGB(255, 252, 244)
    label.TextColor3 = Color3.fromRGB(45, 40, 35)
    label.TextSize = 14
    label.TextWrapped = true
    label.Font = Enum.Font.GothamBold
    label.Parent = bubble

    npc:PivotTo(CFrame.new(position))
    npc.Parent = model

    -- Creating the character yields, so the restaurant may be gone by now.
    if npc:IsDescendantOf(Workspace) then
        npc.HumanoidRootPart:SetNetworkOwner(nil)
    end

    return npc, humanoid
end

local function say(npc, text)
    local head = npc:FindFirstChild("Head")

    if head then
        head.Bubble.TextLabel.Text = text
        head.Bubble.Enabled = true
    end
end

local function loadAnimation(humanoid, id)
    local animation = Instance.new("Animation")
    animation.AnimationId = id

    local track = humanoid:FindFirstChildOfClass("Animator"):LoadAnimation(animation)
    track.Looped = true

    return track
end

-- Returns false if the restaurant was removed on the way.
local function walk(npc, humanoid, points)
    if not npc:IsDescendantOf(Workspace) then
        return false
    end

    local track = loadAnimation(humanoid, WALK_ANIMATION)
    track:Play()

    for _, point in ipairs(points) do
        local deadline = os.clock() + 7
        humanoid:MoveTo(point)

        while npc:IsDescendantOf(Workspace) do
            local offset = npc:GetPivot().Position - point

            if Vector3.new(offset.X, 0, offset.Z).Magnitude < 1 then
                break
            end

            if os.clock() > deadline then
                npc:PivotTo(CFrame.new(point))
                break
            end

            task.wait(0.1)
        end
    end

    track:Stop()

    return npc:IsDescendantOf(Workspace)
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

local function removeOrder(order)
    local orders = getState(order.Model).Orders
    local index = table.find(orders, order)

    if index then
        table.remove(orders, index)
    end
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
        local left = math.ceil(
            CookingRules.PATIENCE_SECONDS - (os.clock() - order.CreatedAt)
        )

        if left <= 0 then
            break
        end

        say(npc, order.Recipe.Name .. "  ฿" .. order.Price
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

    local npc, humanoid = createCustomer(model, outside)

    if not walk(npc, humanoid, wayIn) then
        return
    end

    seat:Sit(humanoid)

    local sitTrack = loadAnimation(humanoid, SIT_ANIMATION)
    sitTrack:Play()

    local recipe = chooseDish(profile.Menu.Items)

    if recipe then
        local order = {
            Recipe = recipe,
            Price = recipe.Price,
            Model = model,
            Customer = npc,
            CreatedAt = os.clock(),
            Taken = false,
            Review = nil,
        }

        table.insert(getState(model).Orders, order)
        waitForFood(npc, order)

        if not npc:IsDescendantOf(Workspace) then
            return
        end

        if order.Review then
            say(npc, string.format("%.1f ★  %s", order.Review.Overall, order.Review.Comment))
            task.wait(EATING_SECONDS)
        else
            CookingRules.AddReview(profile.Ratings, { Service = 1 })
            CustomerService.OnOrderCancelled(order)
            say(npc, "😡 Too slow! I'm leaving.")
            task.wait(2)
        end
    elseif #profile.Menu.Items > 0 then
        CookingRules.AddReview(profile.Ratings, { Price = 1 })
        say(npc, "💸 Too expensive!")
        task.wait(3)
    end

    if not npc:IsDescendantOf(Workspace) then
        return
    end

    sitTrack:Stop()
    humanoid.Sit = false
    task.wait(0.2)
    npc:PivotTo(CFrame.new(wayOut[1]))
    walk(npc, humanoid, wayOut)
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

    if customers >= MAX_CUSTOMERS then
        return
    end

    local seat, path = findSeat(model, profile.Building.Furniture)

    if not seat then
        return
    end

    -- Better ratings bring customers sooner: about 24 s apart at 1 star, 12 s at 5 stars.
    local ratings = profile.Ratings
    local stars = ratings.ReviewCount > 0
        and (ratings.Taste + ratings.Service + ratings.Price) / 3
        or 3

    state.NextCustomerAt = os.clock() + (27 - 3 * stars) * (0.8 + math.random() * 0.4)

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

-- The oldest order nobody is cooking yet.
function CustomerService:TakeNextOrder(model)
    for _, order in ipairs(getState(model).Orders) do
        if not order.Taken then
            order.Taken = true
            return order
        end
    end
end

-- Pays the restaurant. Returns the review, or nil if the customer is already gone.
function CustomerService:Serve(order, quality)
    local profile = RestaurantProfileService:GetRestaurant(
        order.Model:GetAttribute("RestaurantId")
    )

    if not profile or order.Review or not table.find(getState(order.Model).Orders, order) then
        return nil
    end

    local review = CookingRules.Review(
        order.Recipe, order.Price, quality, os.clock() - order.CreatedAt
    )
    local amount = order.Price + review.Tip

    order.Review = review

    local business = profile.Business
    business.Balance += amount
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
