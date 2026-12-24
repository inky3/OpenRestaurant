
-- Moves the knife when somebody cuts, turns the whisk of the mixer, and lets food fly. CutCount, IsCutting and
-- Pan are attributes of the station; see KitchenService.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LayoutRules = require(Shared:WaitForChild("LayoutRules"))
local PartModels = require(Shared:WaitForChild("PartModels"))

local STROKES = 3
local STROKE_SECONDS = 0.13
local BITS = 12
local FLIGHT_SECONDS = 0.38
local FLIGHT_GAP = 0.07
local FLIGHT_HEIGHT = 2.2
local WHISK_TURNS = 14 -- radians for each stroke

local function makeBits(station)
    local spot = Instance.new("Part")
    spot.Name = "CutSpot"
    spot.Size = Vector3.new(0.6, 0.1, 0.6)
    spot.Transparency = 1
    spot.Anchored = true
    spot.CanCollide = false
    spot.CanQuery = false

    local bits = Instance.new("ParticleEmitter")
    bits.Name = "Bits"
    bits.Enabled = false
    bits.Lifetime = NumberRange.new(0.3, 0.5)
    bits.Speed = NumberRange.new(5, 8)
    bits.SpreadAngle = Vector2.new(50, 50)
    bits.Acceleration = Vector3.new(0, -30, 0)
    bits.Size = NumberSequence.new(0.16)
    bits.Parent = spot
    spot.Parent = station

    return bits
end

local function onStation(station)
    if station:GetAttribute("Step") ~= "Prep" then
        return
    end

    local knife = station.Parent:FindFirstChild("Knife") -- the grinder has none
    local whisk = station.Parent:FindFirstChild("Whisk")
    local whiskRest = whisk and whisk:GetPivot()
    local rest -- where the knife lies, while it is in use
    local bits
    local lastCut = 0

    local function getBoard()
        return station.CFrame * CFrame.new(station:GetAttribute("Pan") * LayoutRules.SCALE)
    end

    -- height is above the board; along goes over the food.
    local function moveKnife(height, along)
        if knife then
            rest = rest or knife:GetPivot()
            knife:PivotTo(getBoard() * CFrame.new(along, height, 0) * CFrame.Angles(0, math.rad(90), 0))
        end
    end

    local function putDown()
        if rest then
            knife:PivotTo(rest)
            rest = nil
        end
    end

    station:GetAttributeChangedSignal("IsCutting"):Connect(function()
        if station:GetAttribute("IsCutting") then
            moveKnife(0.8, 0.4)
        end
    end)

    station:GetAttributeChangedSignal("CutCount"):Connect(function()
        lastCut += 1
        local cut = lastCut
        local time = 0

        bits = bits or makeBits(station)
        bits.Parent.CFrame = getBoard()

        local food = station:FindFirstChild("Food")
        local piece = food and food:FindFirstChildWhichIsA("BasePart")
        bits.Color = ColorSequence.new(piece and piece.Color or Color3.fromRGB(110, 70, 45))
        bits:Emit(BITS)

        while time < STROKES * STROKE_SECONDS and cut == lastCut and station:IsDescendantOf(workspace) do
            local stroke = time / STROKE_SECONDS

            if whisk then
                whisk:PivotTo(whiskRest * CFrame.Angles(0, stroke * WHISK_TURNS, 0))
            end

            moveKnife(0.15 + 0.7 * math.abs(math.cos(stroke * math.pi)), 0.4 - 0.8 * stroke / STROKES)
            time += RunService.RenderStepped:Wait()
        end

        if cut ~= lastCut then
            return
        elseif station:GetAttribute("IsCutting") then
            moveKnife(0.8, 0.4)
        else
            putDown()
        end
    end)
end

-- data: { Items, From, To, Offset }. From and To are parts, which may move.
local function fly(data, item, wait)
    task.wait(wait)

    if not data.From or not data.To then
        return -- too far away to be here
    end

    -- Untouched food still looks like it does in the fridge.
    local model = (item.Chopped or item.Heat > 0) and PartModels.Food[item.Id]() or PartModels.Raw[item.Id]()
    local start = data.From.Position + Vector3.new(0, 0.8, 0)
    local time = 0

    for _, part in ipairs(model:GetDescendants()) do
        if part:IsA("BasePart") then
            part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
        end
    end

    model.WorldPivot = CFrame.new()
    model:ScaleTo(LayoutRules.SCALE)
    model.Parent = workspace

    while time < FLIGHT_SECONDS and data.To:IsDescendantOf(workspace) do
        local part = time / FLIGHT_SECONDS
        local target = data.Offset and data.To.CFrame * data.Offset or data.To.Position

        model:PivotTo(CFrame.new(start:Lerp(target, part) + Vector3.new(0, math.sin(part * math.pi) * FLIGHT_HEIGHT, 0))
            * CFrame.Angles(part * 6, part * 4, 0))
        time += RunService.RenderStepped:Wait()
    end

    model:Destroy()
end

ReplicatedStorage:WaitForChild("KitchenEvent").OnClientEvent:Connect(function(kind, data)
    if kind == "Fly" then
        for index, item in ipairs(data.Items) do
            task.spawn(fly, data, item, (index - 1) * FLIGHT_GAP)
        end
    end
end)

CollectionService:GetInstanceAddedSignal("KitchenStation"):Connect(onStation)

for _, station in ipairs(CollectionService:GetTagged("KitchenStation")) do
    onStation(station)
end
