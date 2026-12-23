
-- Moves the knife when somebody cuts, and lets bits of food fly. CutCount, IsCutting and
-- Pan are attributes of the station; see KitchenService.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local LayoutRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LayoutRules"))

local STROKES = 3
local STROKE_SECONDS = 0.13
local BITS = 12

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

CollectionService:GetInstanceAddedSignal("KitchenStation"):Connect(onStation)

for _, station in ipairs(CollectionService:GetTagged("KitchenStation")) do
    onStation(station)
end
