
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CookingRules = require(script.Parent.CookingRules)
local CustomerService = require(script.Parent.CustomerService)
local DeliveryService = require(script.Parent.DeliveryService)
local DishModel = require(ReplicatedStorage.Shared.DishModel)
local EmployeeRules = require(script.Parent.EmployeeRules)
local FurnitureService = require(script.Parent.FurnitureService)
local HiringRules = require(ReplicatedStorage.Shared.HiringRules)
local KitchenRules = require(script.Parent.KitchenRules)
local LayoutRules = require(ReplicatedStorage.Shared.LayoutRules)
local Ledger = require(script.Parent.Ledger)
local Looks = require(script.Parent.Looks)
local Money = require(ReplicatedStorage.Shared.Money)
local Npc = require(script.Parent.Npc)
local PlayerProfileService = require(script.Parent.PlayerProfileService)
local RestaurantProfileService = require(script.Parent.RestaurantProfileService)
local Sounds = require(script.Parent.Sounds)
local Stock = require(script.Parent.Stock)

-- What the staff does. Everybody can have several jobs (see EmployeeRules.ROLES), but does
-- one thing at a time. Nobody is needed: without them the player does it.
local EmployeeService = {}

local WALK_SPEED = 11
local STANDING_HEIGHT = LayoutRules.FLOOR_HEIGHT + 3
local SECONDS_PER_DISH = 55 -- with walking, at normal speed
local BURNT_QUALITY = 0.15
local PAY_SECONDS = 15 -- wages are for a minute, but paid in small parts
local CARRY_ANIMATION = "rbxassetid://507768375"

-- A player who cooks well is much faster than a chef.
local PACE = 1.35 -- times the seconds below
local WORK = {
    Bills = { Seconds = 1, Text = "📝 Reading the bill" },
    Storage = { Seconds = 3, Text = "🧺 Getting ingredients", Sound = "OpenFridge" },
    Prep = { Seconds = 6, Text = "🔪 Chopping", Sound = "Chop" },
    Stove = { Seconds = 9, Text = "🔥 Cooking", Sound = "IntoPan" },
    Plate = { Seconds = 3, Text = "🍽 Plating", Sound = "Plate" },
    Print = { Seconds = 2, Text = "🧾 Printing the bills" },
    Unpack = { Seconds = 2, Text = "📦 Putting it away" },
    Clean = { Seconds = 3, Text = "🧽 Cleaning" },
}

-- [employee] = HumanoidDescription, so that they stay the same person. Not saved.
local descriptions = setmetatable({}, { __mode = "k" })

local keys = setmetatable({}, { __mode = "k" }) -- [employee] = see GetKey
local lastKey = 0

local function findEntry(layout, uid)
    for _, entry in ipairs(layout) do
        if entry.Uid == uid then
            return entry
        end
    end
end

local function leaveTill(worker)
    if worker.IsAtTill then
        worker.IsAtTill = false
        worker.Model:SetAttribute("HasCashier", nil)
    end
end

-- worker is { Model, Profile, Employee, Npc, Humanoid, IsAtTill }.
--
-- Walks next to the furniture with this id, as close as possible to the target in studs
-- on the plan.
local function walkTo(worker, uid, targetX, targetZ)
    leaveTill(worker)

    local building = worker.Profile.Building
    local entry = findEntry(building.Furniture, uid)

    if not entry then
        return false
    end

    local from = LayoutRules.ToPlan(worker.Model, worker.Npc:GetPivot().Position)
    local path = LayoutRules.FindPath(building, entry, targetX, targetZ, from.X, from.Z, from.Y)
        or LayoutRules.FindPath(building, entry, targetX, targetZ)

    if not path then
        return false
    end

    return Npc.Walk(worker.Npc, worker.Humanoid, Npc.ToPoints(worker.Model, path))
end

local function walkToPart(worker, part)
    local offset = LayoutRules.ToPlan(worker.Model, part.Position)

    return walkTo(worker, part:GetAttribute("Uid"), offset.X, offset.Z)
end

local function findStation(worker, step, special)
    return FurnitureService:FindStation(
        worker.Model:GetAttribute("OwnerUserId"), step, worker.Npc:GetPivot().Position, special
    )
end

-- station: the part they work at, or nil. Better ones are faster. method: how they cook.
local function doWork(worker, name, station, method)
    Npc.Say(worker.Npc, WORK[name].Text)

    if WORK[name].Sound then
        Sounds.Play(station or worker.Npc:FindFirstChild("HumanoidRootPart"), WORK[name].Sound)
    end

    if method then
        Sounds.Cook(station, method)
    end

    task.wait(WORK[name].Seconds * PACE / EmployeeRules.GetStats(worker.Employee).Speed
        / (station and station:GetAttribute("Speed") or 1))

    if method then
        Sounds.Cook(station)
    end
end

local function takePlate(worker, dish)
    if not worker.Npc:IsDescendantOf(Workspace) then
        return
    end

    worker.Humanoid:EquipTool(DishModel.CreateTool(
        "Dish", dish.Plate, DishModel.GetContainer(dish.Plate), dish.Grade and dish.Grade.Name
    ))

    local track = Npc.LoadAnimation(worker.Humanoid, CARRY_ANIMATION)
    track.Priority = Enum.AnimationPriority.Action -- over the walking arms
    track:Play()
end

local function putPlateAway(npc, humanoid)
    local plate = npc:FindFirstChildOfClass("Tool")

    if plate then
        plate:Destroy()

        for _, track in ipairs(humanoid:FindFirstChildOfClass("Animator"):GetPlayingAnimationTracks()) do
            track:Stop()
        end
    end
end

-- From the hands to the guest. Returns true if they got it.
local function serve(worker, order, dish)
    Npc.Say(worker.Npc, "🍽 " .. order.Recipe.Name)

    local isServed = walkToPart(worker, order.Seat) and CustomerService:Serve(order, dish) ~= nil

    putPlateAway(worker.Npc, worker.Humanoid)

    return isServed
end

-- Every job below does one piece of work and returns true, or returns false if there was
-- nothing to do.

local function bringDish(worker)
    local order = CustomerService:TakeReady(worker.Model)

    if not order then
        return false
    end

    local dish = order.Ready
    local counter = findStation(worker, "Plate")

    if not counter or not walkToPart(worker, counter) or order.Ready ~= dish then
        dish.IsCarried = false
        return false
    end

    dish.Model:Destroy()
    takePlate(worker, dish)

    local isServed = serve(worker, order, dish)

    CustomerService:ReleaseOrder(order) -- there may be another dish on the bill

    return isServed
end

local function printBills(worker)
    local cashier = worker.Model:GetAttribute("WaitingOrders") > 0 and findStation(worker, "Cashier")

    if not cashier or not walkToPart(worker, cashier) then
        return false
    end

    doWork(worker, "Print")

    return CustomerService:PrintBills(worker.Model) > 0
end

-- Returns the finished dish, or nil if something came in between.
local function cook(worker, order)
    local stats = EmployeeRules.GetStats(worker.Employee)
    local grade = EmployeeRules.RollGrade(stats.Skill)
    local dish = {
        Plate = DishModel.GetChefItems(order.Recipe), Quality = grade.Quality, Grade = grade,
    }

    for _, step in ipairs(CookingRules.GetSteps(order.Recipe)) do
        if step == "Serve" then
            return dish
        end

        local place = step == "Bills"
            and not LayoutRules.TakesTableOrders(worker.Profile.Building.Level) and "Cashier" or step
        local part = findStation(worker, place, KitchenRules.GetSpecial(order.Recipe, step))

        if not part or not walkToPart(worker, part) or not CustomerService:IsWaiting(order) then
            return nil
        end

        -- Somebody may have been faster.
        if step == "Storage" and not Stock.TakeAll(Stock.Of(worker.Profile), order.Recipe) then
            return nil
        end

        doWork(worker, step, part, step == "Stove" and order.Recipe.Method or nil)

        if step == "Stove" and math.random() < stats.BurnChance then
            dish = { Plate = DishModel.GetChefItems(order.Recipe, true), Quality = BURNT_QUALITY, Problem = "It is burnt." }
            Npc.Say(worker.Npc, "😱 It burned!")
            task.wait(1)
        end
    end
end

local function cookOrder(worker)
    local hasWaiter = EmployeeRules.HasRole(worker.Profile.Employees, "Waiter", worker.Employee)

    -- Without another waiter chefs also bring what is still on the counter.
    if not hasWaiter and bringDish(worker) then
        return true
    end

    local order = CustomerService:TakeNextOrder(
        worker.Model, SECONDS_PER_DISH / EmployeeRules.GetStats(worker.Employee).Speed
    )

    if not order then
        return not EmployeeRules.HasRole(worker.Profile.Employees, "Cashier") and printBills(worker)
    end

    local success, dish = pcall(cook, worker, order)
    local counter = findStation(worker, "Plate")

    if not success then
        warn("[Employee]", dish)
        dish = nil
    end

    if dish and hasWaiter and counter and CustomerService:IsWaiting(order) then
        CustomerService:SetReady(order, dish, counter)
        return true
    elseif dish then
        takePlate(worker, dish)
        serve(worker, order, dish)
    end

    -- If it was not served, or if there is another dish on the bill, someone can cook it.
    CustomerService:ReleaseOrder(order)

    return dish ~= nil
end

local function cleanTable(worker)
    local seat = CustomerService:ClaimDirtySeat(worker.Model)

    if not seat then
        return false
    end

    if walkToPart(worker, seat) then
        doWork(worker, "Clean")

        return CustomerService:Clean(worker.Model, seat)
    end

    CustomerService:ReleaseDirtySeat(worker.Model, seat)

    return false
end

-- From the cashier to the fridge. Everybody does this, whatever their jobs are.
local function putAway(worker)
    local cashier = DeliveryService:FindBox(worker.Model)

    if not cashier or not walkToPart(worker, cashier) or not DeliveryService:PickUp(worker.Model, worker.Npc) then
        return false
    end

    Npc.Say(worker.Npc, WORK.Unpack.Text)

    local fridge = findStation(worker, "Storage")
    local isDone = fridge ~= nil and walkToPart(worker, fridge)

    if isDone then
        doWork(worker, "Unpack", fridge)
        DeliveryService:Collect(worker.Model)
    else
        DeliveryService:PutBack(worker.Model)
    end

    DeliveryService:LetGo(worker.Npc)

    return isDone
end

-- Stands behind the cashier. Guests notice HasCashier, see CustomerService.
local function workAtTill(worker)
    local model = worker.Model

    for _, entry in ipairs(worker.Profile.Building.Furniture) do
        if entry.Id == "Cashier" then
            local x, z = LayoutRules.GetCenter(entry.Id, entry.X, entry.Z, entry.R)
            local angle = math.rad(entry.R * 90)
            local behind = Vector3.new(math.sin(angle), 0, math.cos(angle))

            local wasThere = worker.IsAtTill

            if walkTo(worker, entry.Uid, x + behind.X * LayoutRules.CELL, z + behind.Z * LayoutRules.CELL) then
                worker.IsAtTill = true
                model:SetAttribute("HasCashier", true)

                if not wasThere then
                    Npc.Face(worker.Npc, LayoutRules.ToDirection(model, -behind.X, -behind.Z))
                end

                if model:GetAttribute("WaitingOrders") > 0 then
                    doWork(worker, "Print")
                    CustomerService:PrintBills(model)
                end

                local count = CustomerService:CountOrders(model)
                local isNew = wasThere and count > worker.OrderCount
                worker.OrderCount = count

                return isNew
            end

            return false
        end
    end

    return false
end

-- The most urgent first. Whoever has nothing else to do stands at the till.
local JOBS = { { "Waiter", bringDish }, { "Cleaner", cleanTable }, { "Chef", cookOrder }, { "Cashier", workAtTill } }

local function doNextJob(worker)
    if putAway(worker) then
        return true
    end

    for _, job in ipairs(JOBS) do
        if worker.Employee.Roles[job[1]] and job[2](worker) then
            return true
        end
    end

    return false
end

local function isEmployed(profile, employee)
    return table.find(profile.Employees, employee) ~= nil
end

-- Until they leave, or need other clothes
local function work(model, profile, employee, index)
    local isChef = employee.Roles.Chef

    -- They start in a row at the entrance.
    local x, z = LayoutRules.GetCellCenter(LayoutRules.COLUMNS / 2 + 1, index)

    descriptions[employee] = descriptions[employee] or Looks.Random().Description

    local look = isChef and Looks.Chef(descriptions[employee]) or Looks.Random(descriptions[employee])
    local npc, humanoid = Npc.Create(
        model, "Staff", LayoutRules.ToWorld(model, x, STANDING_HEIGHT, z), WALK_SPEED,
        look
    )
    npc:SetAttribute("Key", EmployeeService:GetKey(employee)) -- for the picture in the staff window

    local worker = { Model = model, Profile = profile, Employee = employee, Npc = npc, Humanoid = humanoid }

    while npc:IsDescendantOf(Workspace) and isEmployed(profile, employee) and employee.Roles.Chef == isChef do
        humanoid.WalkSpeed = WALK_SPEED * EmployeeRules.GetStats(employee).Speed

        -- Without money nobody works, but they stay and wait for it.
        local success, isDone = true, false

        if not employee.IsUnpaid then
            success, isDone = pcall(doNextJob, worker)
        end

        if not success then
            warn("[Employee]", isDone)
        elseif isDone then
            EmployeeRules.OnJobDone(employee)
        end

        if employee.IsUnpaid or not employee.Roles.Cashier then
            leaveTill(worker)
        end

        local _, face = EmployeeRules.GetMood(employee)
        Npc.Say(npc, employee.Name .. " " .. (employee.IsUnpaid and "💸 No pay, no work!" or face))
        task.wait(1)
    end

    npc:Destroy()
    leaveTill(worker)
end

local function start(model, profile, employee, index)
    EmployeeRules.Upgrade(employee)

    task.spawn(function()
        repeat
            local success, problem = pcall(work, model, profile, employee, index)

            if not success then
                warn("[Employee]", problem)
                task.wait(1)
            end
        until not model:IsDescendantOf(Workspace) or not isEmployed(profile, employee)
    end)
end

-- From the till, or else from the owner's wallet
local function payWage(profile, ownerProfile, employee)
    -- Below 0 is what was paid in advance.
    if not employee.IsUnpaid then
        employee.Owed = (employee.Owed or 0) + employee.Wage * PAY_SECONDS / 60
    end

    local amount = math.max(0, math.floor(employee.Owed))
    local business = profile.Business

    if business.Balance >= amount then
        business.Balance -= amount
    elseif ownerProfile and ownerProfile.Economy.Cash >= amount then
        ownerProfile.Economy.Cash -= amount
    else
        employee.IsUnpaid = true
        return
    end

    employee.IsUnpaid = nil
    employee.Owed -= amount
    Ledger.Pay(profile, "Staff", amount)
end

local function payEverybody()
    for _, model in ipairs(Workspace.Restaurants:GetChildren()) do
        local profile = RestaurantProfileService:GetRestaurant(model:GetAttribute("RestaurantId"))
        local owner = Players:GetPlayerByUserId(model:GetAttribute("OwnerUserId"))

        for _, employee in ipairs(profile and profile.Employees or {}) do
            if profile.Business.IsOpen then
                payWage(profile, owner and PlayerProfileService:GetProfile(owner), employee)
            end

            EmployeeRules.UpdateMood(employee)
        end
    end
end

-- A name for this person that nobody else has, as long as the server runs
function EmployeeService:GetKey(employee)
    if not keys[employee] then
        lastKey += 1
        keys[employee] = "Staff" .. lastKey
    end

    return keys[employee]
end

function EmployeeService:GetMaximum(profile)
    return HiringRules.CountPlaces(profile.Ratings.Stars, (profile.BuildingBefore or profile.Building).Storeys)
end

-- person is from HiringService. look is what they look like, or nil.
function EmployeeService:Hire(model, profile, person, look)
    local maximum = EmployeeService:GetMaximum(profile)

    if #profile.Employees >= maximum then
        return false, "You have room for " .. maximum .. " people. Get more stars or another floor"
    end

    -- Who was looked for a job gets it, everybody else what nobody does yet.
    person.Roles = { [person.Job or EmployeeRules.GetFreeRole(profile.Employees)] = true }
    person.Id, person.Source, person.Job = nil, nil, nil
    descriptions[person] = look and look.Description
    table.insert(profile.Employees, person)
    start(model, profile, person, #profile.Employees)

    return true
end

function EmployeeService:Fire(profile, index)
    if type(index) ~= "number" or not profile.Employees[index] then
        return false, "Nobody found"
    end

    -- Their own loop notices and leaves.
    table.remove(profile.Employees, index)

    return true
end

function EmployeeService:SetRole(profile, index, role, isOn)
    local employee = type(index) == "number" and profile.Employees[index]

    if not employee or not EmployeeRules.IsRole(role) then
        return false, "Nobody found"
    end

    local wasOn = employee.Roles[role]
    employee.Roles[role] = isOn or nil

    if next(employee.Roles) == nil then
        employee.Roles[role] = wasOn
        return false, "Everybody needs at least one job"
    end

    return true
end

function EmployeeService:SetWage(profile, index, wage)
    if type(index) ~= "number" or not profile.Employees[index] then
        return false, "Nobody found"
    elseif type(wage) ~= "number" or wage % EmployeeRules.WAGE_STEP ~= 0
        or wage < EmployeeRules.MIN_WAGE or wage > EmployeeRules.MAX_WAGE then
        return false, "Wages go from " .. Money(EmployeeRules.MIN_WAGE) .. " to " .. Money(EmployeeRules.MAX_WAGE)
    end

    profile.Employees[index].Wage = wage

    return true
end

function EmployeeService:Init()
    Workspace.Restaurants.ChildAdded:Connect(function(model)
        local profile = RestaurantProfileService:GetRestaurant(model:GetAttribute("RestaurantId"))

        for index, employee in ipairs(profile and profile.Employees or {}) do
            start(model, profile, employee, index)
        end
    end)

    task.spawn(function()
        while true do
            task.wait(PAY_SECONDS)
            payEverybody()
        end
    end)

    print("[Employee] Service initialized")
end

return EmployeeService
