-- The trucks that bring orders to everybody. They live at the warehouse at the edge of the
-- town, never disappear, and drive on the right side of the roads.
--
-- A job is { Model, Speed, ReadyAt, OnArrive, OnDone }. Priority goes first and then the
-- closest one, but whoever waits long moves up.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PartModels = require(ReplicatedStorage.Shared.PartModels)
local Npc = require(script.Parent.Npc)
local WorldService = require(script.Parent.WorldService)

local TruckService = {}

local TRUCKS = 2
local BUSY = 3 -- from this many waiting orders on, the second truck helps
local MOVE_UP_SECONDS = 60
local FAST, SLOW = 42, 16 -- studs a second
local NEAR = 24 -- from here to the stop it is slow
local HEIGHT = 0.12 -- of the road

-- For the time that players see: a stop with the way to it, and the way of the driver
local STOP_SECONDS = 30
local WALK_SECONDS = 8

local SPACING = WorldService.SPACING
local EDGE = (WorldService.RINGS + 0.5) * SPACING -- the road around the town
local LANE = 4.5 -- from the middle of the road
local CORNER = 4 -- studs that a truck cuts off
local STOP_X = 9 -- from the middle of the plot
local YARD_X = -EDGE - 25

local jobs = {}
local trucks = {}

---------------------------------------------------------------- the way, in points { x, z } in the middle of the roads

-- A road along X that is close to both, but is neither of them. That way no truck turns
-- around on the road.
local function getOtherRow(a, b)
    local best

    for row = -EDGE, EDGE, SPACING do
        if row ~= a and row ~= b
            and (not best or math.abs(row - a) + math.abs(row - b) < math.abs(best - a) + math.abs(best - b)) then
            best = row
        end
    end

    return best
end

-- Trucks stop in front of a shop on their way east. stop is nil while one is in the yard.
local function getWayTo(from, stop)
    if not from then
        return { { YARD_X, 0 }, { -EDGE, 0 }, { -EDGE, stop[2] }, stop }
    end

    local east = from[1] - STOP_X + SPACING / 2 -- the next crossing
    local west = stop[1] - STOP_X - SPACING / 2 -- the last one before the stop

    if from[2] == stop[2] and stop[1] > from[1] then
        return { from, stop }
    elseif east <= west and from[2] ~= stop[2] then
        return { from, { east, from[2] }, { east, stop[2] }, stop }
    end

    local row = getOtherRow(from[2], stop[2])

    return { from, { east, from[2] }, { east, row }, { west, row }, { west, stop[2] }, stop }
end

local function getWayHome(from)
    local east = from[1] - STOP_X + SPACING / 2
    local row = getOtherRow(from[2], 0)

    return { from, { east, from[2] }, { east, row }, { -EDGE, row }, { -EDGE, 0 }, { YARD_X, 0 } }
end

-- Moves the way to the right lane and rounds the corners.
-- Returns { { x, z, directionX, directionZ }, ... }
local function toLanes(way)
    local legs = {}

    for index = 2, #way do
        local x, z = way[index][1] - way[index - 1][1], way[index][2] - way[index - 1][2]
        local length = math.abs(x) + math.abs(z) -- all roads are straight

        table.insert(legs, { X = x / length, Z = z / length })
    end

    -- The right side of the direction x, z is -z, x.
    local first = legs[1]
    local points = { { way[1][1] - first.Z * LANE, way[1][2] + first.X * LANE, first.X, first.Z } }

    for index = 2, #legs do
        local from, to = legs[index - 1], legs[index]
        local x = way[index][1] - (from.Z + to.Z) * LANE
        local z = way[index][2] + (from.X + to.X) * LANE

        table.insert(points, { x - from.X * CORNER, z - from.Z * CORNER, from.X, from.Z })
        table.insert(points, { x + to.X * CORNER, z + to.Z * CORNER, from.X + to.X, from.Z + to.Z })
    end

    local last = legs[#legs]
    table.insert(points, { way[#way][1] - last.Z * LANE, way[#way][2] + last.X * LANE, last.X, last.Z })

    return points
end

-- Pure, for the test
TruckService.GetWayTo, TruckService.GetWayHome, TruckService.ToLanes = getWayTo, getWayHome, toLanes

---------------------------------------------------------------- driving

local function getSteps(truck, points)
    local steps = {}
    local x, z = truck.X, truck.Z

    local function add(toX, toZ, point, speed)
        local distance = math.sqrt((toX - x) ^ 2 + (toZ - z) ^ 2)

        if distance > 0.5 then
            table.insert(steps, { X = toX, Z = toZ, DirectionX = point[3], DirectionZ = point[4], Seconds = distance / speed })
            x, z = toX, toZ
        end
    end

    for index, point in ipairs(points) do
        if index == #points then
            local distance = math.sqrt((point[1] - x) ^ 2 + (point[2] - z) ^ 2)

            if distance > NEAR then
                add(point[1] - point[3] * NEAR, point[2] - point[4] * NEAR, point, FAST)
            end

            add(point[1], point[2], point, SLOW)
        else
            add(point[1], point[2], point, FAST)
        end
    end

    return steps
end

local function drive(truck, way)
    local steps = getSteps(truck, toLanes(way))
    local seconds = 0

    for _, step in ipairs(steps) do
        seconds += step.Seconds
    end

    truck.ArrivesAt = os.clock() + seconds

    for _, step in ipairs(steps) do
        local position = Vector3.new(step.X, HEIGHT, step.Z)

        Npc.Move(truck.Van, truck.Root, CFrame.lookAt(
            position, position + Vector3.new(step.DirectionX, 0, step.DirectionZ)
        ), step.Seconds)
        truck.X, truck.Z = step.X, step.Z
    end
end

local function getStop(model)
    local center = model:GetAttribute("Center")

    return { center.X + STOP_X, center.Z - SPACING / 2 }
end

local function getRank(job)
    return job.Speed.Rank + math.floor(math.max(os.clock() - job.ReadyAt, 0) / MOVE_UP_SECONDS)
end

local function isReady(job)
    return os.clock() >= job.ReadyAt
end

local function countReady()
    local count = 0

    for _, job in ipairs(jobs) do
        count += (isReady(job) and 1 or 0)
    end

    return count
end

-- Takes the next job off the list, or returns nil.
local function takeJob(truck)
    if truck.Number > 1 and countReady() < BUSY then
        return nil
    end

    local best, bestRank, bestDistance

    for index = #jobs, 1, -1 do
        local job = jobs[index]

        if not job.Model:IsDescendantOf(Workspace) then
            table.remove(jobs, index) -- the owner has left, see DeliveryService
        elseif isReady(job) then
            local stop = getStop(job.Model)
            local rank = getRank(job)
            local distance = math.abs(stop[1] - truck.X) + math.abs(stop[2] - truck.Z)

            if not best or rank > bestRank or rank == bestRank and distance < bestDistance then
                best, bestRank, bestDistance = job, rank, distance
            end
        end
    end

    if best then
        table.remove(jobs, table.find(jobs, best))
    end

    return best
end

local function deliver(truck, job)
    local stop = getStop(job.Model)

    truck.Job = job
    drive(truck, getWayTo(truck.Stop, stop))
    truck.Stop = stop

    if job.Model:IsDescendantOf(Workspace) then
        job.OnArrive(truck.Root)
    end
end

local function work(truck)
    while truck.Van:IsDescendantOf(Workspace) do
        local job = takeJob(truck)

        if job then
            local success, problem = pcall(deliver, truck, job)

            if not success then
                warn("[Truck]", problem)
            end

            truck.Job = nil
            job.OnDone()
        elseif truck.Stop then
            drive(truck, getWayHome(truck.Stop))
            truck.Stop = nil
            truck.X, truck.Z = truck.Park.Position.X, truck.Park.Position.Z
            Npc.Move(truck.Van, truck.Root, truck.Park, 1)
        else
            task.wait(0.5)
        end
    end
end

-- All parts hang on the first one, which is anchored and moves like a character.
local function createTruck(number, folder)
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

    local z = LANE + (number - 1) * 9
    local position = Vector3.new(YARD_X, HEIGHT, z)

    van.Name = "Truck"
    root.CFrame = CFrame.lookAt(position, position + Vector3.new(1, 0, 0))
    van.Parent = folder
    CollectionService:AddTag(root, "Npc") -- players see it move smoothly, see Npcs.client.lua

    return { Number = number, Van = van, Root = root, Park = root.CFrame, X = YARD_X, Z = z }
end

---------------------------------------------------------------- for DeliveryService

-- onArrive(root) runs while the truck stands in front of the shop, and the truck waits for
-- it. onDone runs after that, whatever went wrong. Neither runs if the shop is gone before.
function TruckService:Add(model, speed, onArrive, onDone)
    table.insert(jobs, {
        Model = model, Speed = speed, ReadyAt = os.clock() + speed.Seconds, OnArrive = onArrive, OnDone = onDone,
    })
end

-- About how many seconds until the order of this restaurant is there, and how many stops
-- come first. nil if there is none.
function TruckService:Estimate(model)
    local mine
    local isDriving = false

    for _, truck in ipairs(trucks) do
        if truck.Job and truck.Job.Model == model then
            return math.max(truck.ArrivesAt - os.clock(), 0) + WALK_SECONDS, 0
        end

        isDriving = isDriving or truck.Number == 1 and truck.Job ~= nil
    end

    for _, job in ipairs(jobs) do
        mine = mine or job.Model == model and job
    end

    if not mine then
        return nil
    end

    local stops = isDriving and isReady(mine) and 1 or 0

    for _, job in ipairs(jobs) do
        if job ~= mine and job.ReadyAt <= math.max(mine.ReadyAt, os.clock()) and getRank(job) >= getRank(mine) then
            stops += 1
        end
    end

    return math.max(mine.ReadyAt - os.clock(), 0) + (stops + 1) * STOP_SECONDS, stops
end

function TruckService:Init()
    local folder = Instance.new("Folder")
    folder.Name = "Trucks"
    folder.Parent = Workspace

    for number = 1, TRUCKS do
        trucks[number] = createTruck(number, folder)
        task.spawn(work, trucks[number])
    end

    print("[Truck] Service initialized")
end

return TruckService
