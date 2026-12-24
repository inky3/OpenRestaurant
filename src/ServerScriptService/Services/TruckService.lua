-- The trucks that bring orders to everybody. They live at the warehouse at the edge of the
-- town, never disappear, and drive on the right side of the roads.
--
-- A job is { Model, Speed, ReadyAt, OnArrive, OnDone }. Priority goes first and then the
-- closest one, but whoever waits long moves up.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LayoutRules = require(ReplicatedStorage.Shared.LayoutRules)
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
local STOP_AHEAD = 9 -- from the middle of the shop front, in the direction of the truck
local YARD_X = -EDGE - 25

local jobs = {}
local trucks = {}

---------------------------------------------------------------- the way, in points { x, z } in the middle of the roads

-- Where a truck stands: { x, z, directionX, directionZ }. The shop is on its right.
local DIRECTIONS = { { 1, 0 }, { 0, 1 }, { -1, 0 }, { 0, -1 } }

-- From crossing to crossing, never back. first is { x, z, directionX, directionZ }: a crossing
-- and the way the truck comes in. isEnd(x, z, direction) says if it may leave there that way.
-- Returns the crossings where it turns, the last one included if it turns there.
local function findCrossings(first, isEnd)
    local queue = { { X = first[1], Z = first[2], Direction = { first[3], first[4] } } }
    local seen = {}
    local index = 1

    while queue[index] do
        local state = queue[index]
        index += 1

        for _, direction in ipairs(DIRECTIONS) do
            local isBack = direction[1] == -state.Direction[1] and direction[2] == -state.Direction[2]

            if not isBack then
                local nextState = {
                    X = state.X + direction[1] * SPACING, Z = state.Z + direction[2] * SPACING, Direction = direction, From = state,
                }

                if isEnd(state.X, state.Z, direction) then
                    local way = {}

                    while nextState.From do
                        local from = nextState.From

                        if from.Direction[1] ~= nextState.Direction[1] or from.Direction[2] ~= nextState.Direction[2] then
                            table.insert(way, 1, { from.X, from.Z })
                        end

                        nextState = from
                    end

                    return way
                end

                local key = nextState.X .. "," .. nextState.Z .. "," .. direction[1] .. "," .. direction[2]

                if math.abs(nextState.X) <= EDGE and math.abs(nextState.Z) <= EDGE and not seen[key] then
                    seen[key] = true
                    table.insert(queue, nextState)
                end
            end
        end
    end
end

-- The next crossing after a stop, with step 1, or the last one before it, with step -1
local function getCrossing(stop, step)
    local far = SPACING / 2 - step * STOP_AHEAD

    return stop[1] + stop[3] * step * far, stop[2] + stop[4] * step * far
end

local function join(first, crossings, last)
    local way = { first }

    for _, crossing in ipairs(crossings) do
        table.insert(way, crossing)
    end

    for _, point in ipairs(last) do
        table.insert(way, point)
    end

    return way
end

-- from is nil while the truck is in the yard, west of the town.
local function getWayTo(from, stop)
    local x, z = getCrossing(stop, -1)

    local function isEnd(crossingX, crossingZ, direction)
        return crossingX == x and crossingZ == z and direction[1] == stop[3] and direction[2] == stop[4]
    end

    if from then
        local nextX, nextZ = getCrossing(from, 1)

        return join(from, findCrossings({ nextX, nextZ, from[3], from[4] }, isEnd), { stop })
    end

    -- Out of the yard, and along the edge to the closer side
    local side = stop[2] < 0 and -1 or 1
    local crossings = findCrossings({ -EDGE, side * SPACING / 2, 0, side }, isEnd)

    table.insert(crossings, 1, { -EDGE, 0 })

    return join({ YARD_X, 0 }, crossings, { stop })
end

local function getWayHome(from)
    local x, z = getCrossing(from, 1)

    -- Along the edge towards the yard
    return join(from, findCrossings({ x, z, from[3], from[4] }, function(crossingX, crossingZ, direction)
        return crossingX == -EDGE and crossingZ * direction[2] == -SPACING / 2
    end), { { -EDGE, 0 }, { YARD_X, 0 } })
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
    local place = LayoutRules.ToWorld(model, STOP_AHEAD, 0, -SPACING / 2)
    local direction = LayoutRules.ToDirection(model, 1, 0)

    return { place.X, place.Z, direction.X, direction.Z }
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
