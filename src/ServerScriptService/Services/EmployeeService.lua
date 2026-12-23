
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CookingRules = require(script.Parent.CookingRules)
local CustomerService = require(script.Parent.CustomerService)
local DishModel = require(script.Parent.DishModel)
local EmployeeRules = require(script.Parent.EmployeeRules)
local FurnitureService = require(script.Parent.FurnitureService)
local LayoutRules = require(ReplicatedStorage.Shared.LayoutRules)
local Npc = require(script.Parent.Npc)
local RestaurantProfileService = require(script.Parent.RestaurantProfileService)

local EmployeeService = {}

local WALK_SPEED = 11
local STANDING_HEIGHT = LayoutRules.FLOOR_HEIGHT + 3
local SECONDS_PER_DISH = 45 -- with walking, for a chef with normal speed
local BURNT_QUALITY = 0.15
local CANDIDATE_COUNT = 3
local REFRESH_PRICE = 20
local CARRY_ANIMATION = "rbxassetid://507768375"

-- A player who cooks well is faster than a chef.
local WORK = {
    Cashier = { Seconds = 2, Text = "🧾 Printing the bills" },
    Bills = { Seconds = 1, Text = "📝 Reading the bill" },
    Storage = { Seconds = 3, Text = "🧺 Getting ingredients" },
    Prep = { Seconds = 6, Text = "🔪 Chopping" },
    Stove = { Seconds = 9, Text = "🔥 Cooking" },
    Plate = { Seconds = 3, Text = "🍽 Plating" },
}

-- [restaurant profile] = { candidate, ... }. Not saved.
local candidates = setmetatable({}, { __mode = "k" })

local function findEntry(layout, uid)
    for _, entry in ipairs(layout) do
        if entry.Uid == uid then
            return entry
        end
    end
end

-- Walks next to the furniture that the part belongs to.
local function walkTo(model, profile, npc, humanoid, part)
    local building = profile.Building
    local entry = findEntry(building.Furniture, part:GetAttribute("Uid"))

    if not entry then
        return false
    end

    local center = model:GetAttribute("Center")
    local from = npc:GetPivot().Position - center
    local to = part.Position - center
    local path = LayoutRules.FindPath(building, entry, to.X, to.Z, from.X, from.Z, from.Y)
        or LayoutRules.FindPath(building, entry, to.X, to.Z)

    if not path then
        return false
    end

    local points = {}

    for _, corner in ipairs(path) do
        table.insert(points, center + Vector3.new(corner.X, STANDING_HEIGHT + corner.Y, corner.Z))
    end

    return Npc.Walk(npc, humanoid, points)
end

local function cook(model, profile, employee, npc, humanoid, order)
    local stats = EmployeeRules.GetStats(employee)
    local quality = math.clamp(stats.Quality + (math.random() - 0.5) * 0.1, 0, 1)

    for _, step in ipairs(CookingRules.GetSteps(order.Recipe)) do
        local station = step == "Bills"
            and not LayoutRules.TakesTableOrders(profile.Building.Level) and "Cashier" or step
        local part = step == "Serve" and order.Seat
            or FurnitureService:FindStation(
                model:GetAttribute("OwnerUserId"), station, npc:GetPivot().Position
            )

        if not part or not walkTo(model, profile, npc, humanoid, part)
            or not CustomerService:IsWaiting(order) then
            return
        end

        if step == "Serve" then
            CustomerService:Serve(order, quality, stats.Share)
            return
        end

        Npc.Say(npc, WORK[step].Text)
        task.wait(WORK[step].Seconds / stats.Speed)

        if step == "Stove" and math.random() < stats.BurnChance then
            quality = BURNT_QUALITY
            Npc.Say(npc, "😱 It burned!")
            task.wait(1)
        elseif step == "Plate" and npc:IsDescendantOf(Workspace) then
            humanoid:EquipTool(DishModel.CreateChefDish(order.Recipe, quality))

            local track = Npc.LoadAnimation(humanoid, CARRY_ANIMATION)
            track.Priority = Enum.AnimationPriority.Action -- over the walking arms
            track:Play()
        end
    end
end

local function printBills(model, profile, npc, humanoid)
    local cashier = FurnitureService:FindStation(
        model:GetAttribute("OwnerUserId"), "Cashier", npc:GetPivot().Position
    )

    if cashier and walkTo(model, profile, npc, humanoid, cashier) then
        Npc.Say(npc, WORK.Cashier.Text)
        task.wait(WORK.Cashier.Seconds)
        CustomerService:PrintBills(model)
    end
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

local function addHat(npc)
    local head = npc:FindFirstChild("Head")

    for _, piece in ipairs({ { 1.3, 0.5, 0.75 }, { 1.6, 0.6, 1.25 } }) do
        local part = Instance.new("Part")
        part.Shape = Enum.PartType.Cylinder
        part.Size = Vector3.new(piece[2], piece[1], piece[1])
        part.Color = Color3.fromRGB(248, 248, 245)
        part.Material = Enum.Material.Fabric
        part.CanCollide = false
        part.Massless = true
        part.CFrame = head.CFrame * CFrame.new(0, piece[3], 0) * CFrame.Angles(0, 0, math.rad(90))

        local weld = Instance.new("WeldConstraint")
        weld.Part0 = head
        weld.Part1 = part
        weld.Parent = part

        part.Parent = npc
    end
end

local function isEmployed(profile, employee)
    return table.find(profile.Employees, employee) ~= nil
end

local function work(model, profile, employee, index)
    -- Chefs start in a row at the entrance.
    local x, z = LayoutRules.GetCellCenter(15, index)
    local start = model:GetAttribute("Center") + Vector3.new(x, STANDING_HEIGHT, z)
    local npc, humanoid = Npc.Create(
        model, "Chef", start, WALK_SPEED * EmployeeRules.GetStats(employee).Speed,
        Color3.fromRGB(245, 245, 242), Color3.fromRGB(50, 52, 60)
    )
    addHat(npc)

    while npc:IsDescendantOf(Workspace) and isEmployed(profile, employee) do
        local order = CustomerService:TakeNextOrder(
            model, SECONDS_PER_DISH / EmployeeRules.GetStats(employee).Speed
        )

        if order then
            local success, problem = pcall(cook, model, profile, employee, npc, humanoid, order)

            if not success then
                warn("[Employee]", problem)
            end

            -- If it was not served, someone else can cook it.
            CustomerService:ReleaseOrder(order)
            putPlateAway(npc, humanoid)
        elseif model:GetAttribute("WaitingOrders") > 0 then
            printBills(model, profile, npc, humanoid)
        else
            Npc.Say(npc, employee.Name)
        end

        task.wait(1)
    end

    npc:Destroy()
end

local function start(model, profile, employee, index)
    task.spawn(function()
        local success, problem = pcall(work, model, profile, employee, index)

        if not success then
            warn("[Employee]", problem)
        end
    end)
end

local function createCandidates(profile)
    candidates[profile] = {}

    for index = 1, CANDIDATE_COUNT do
        candidates[profile][index] = EmployeeRules.CreateCandidate()
    end
end

function EmployeeService:GetCandidates(profile)
    if not candidates[profile] then
        createCandidates(profile)
    end

    return candidates[profile]
end

function EmployeeService:RefreshCandidates(profile, playerProfile)
    if playerProfile.Economy.Cash < REFRESH_PRICE then
        return false, "You need ฿" .. REFRESH_PRICE .. " in your wallet"
    end

    playerProfile.Economy.Cash -= REFRESH_PRICE
    createCandidates(profile)

    return true
end

function EmployeeService:Hire(model, profile, playerProfile, index)
    local list = EmployeeService:GetCandidates(profile)
    local candidate = type(index) == "number" and list[index]

    if not candidate then
        return false, "That person is no longer available"
    end

    local maximum = EmployeeRules.MAX_EMPLOYEES
        + (profile.Building.Storeys - 1) * EmployeeRules.EMPLOYEES_PER_STOREY

    if #profile.Employees >= maximum then
        return false, "You can have " .. maximum .. " chefs"
    end

    if playerProfile.Economy.Cash < candidate.Fee then
        return false, "You need ฿" .. candidate.Fee .. " in your wallet"
    end

    playerProfile.Economy.Cash -= candidate.Fee
    table.remove(list, index)
    table.insert(profile.Employees, candidate)
    start(model, profile, candidate, #profile.Employees)

    return true
end

function EmployeeService:Fire(profile, index)
    if type(index) ~= "number" or not profile.Employees[index] then
        return false, "Chef not found"
    end

    -- The chef's own loop notices and leaves.
    table.remove(profile.Employees, index)

    return true
end

function EmployeeService:Init()
    Workspace.Restaurants.ChildAdded:Connect(function(model)
        local profile = RestaurantProfileService:GetRestaurant(model:GetAttribute("RestaurantId"))

        for index, employee in ipairs(profile and profile.Employees or {}) do
            start(model, profile, employee, index)
        end
    end)

    print("[Employee] Service initialized")
end

return EmployeeService
