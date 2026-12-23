
-- Characters that customers and chefs share: creating, walking, talking.
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local WALK_ANIMATION = "rbxassetid://507777826"

local SKIN_COLORS = {
    Color3.fromRGB(240, 205, 175), Color3.fromRGB(205, 155, 115),
    Color3.fromRGB(150, 100, 70), Color3.fromRGB(95, 65, 45),
}

local BUBBLE_COLOR = Color3.fromRGB(255, 252, 244)

local NPC_GROUP = "Npc"
local BUILDING_GROUP = "Building"
local CLERK_GROUP = "Clerk"

PhysicsService:RegisterCollisionGroup(NPC_GROUP)
PhysicsService:RegisterCollisionGroup(BUILDING_GROUP)
PhysicsService:RegisterCollisionGroup(CLERK_GROUP)
PhysicsService:CollisionGroupSetCollidable(CLERK_GROUP, "Default", false)
PhysicsService:CollisionGroupSetCollidable(CLERK_GROUP, NPC_GROUP, false)
PhysicsService:CollisionGroupSetCollidable(NPC_GROUP, BUILDING_GROUP, false)
PhysicsService:CollisionGroupSetCollidable(NPC_GROUP, NPC_GROUP, false)

local Npc = {}

local function setGroup(instance, group)
    for _, descendant in ipairs(instance:GetDescendants()) do
        if descendant:IsA("BasePart") then
            descendant.CollisionGroup = group
        end
    end
end

-- Paths already go around furniture and walls. Not touching them means a character
-- never gets stuck on a corner. Players still bump into them.
function Npc.LetThrough(instance)
    setGroup(instance, BUILDING_GROUP)
end

-- Yields. The restaurant may be gone by the time it returns.
function Npc.Create(parent, name, position, walkSpeed, shirtColor, trouserColor)
    local skin = SKIN_COLORS[math.random(#SKIN_COLORS)]

    local description = Instance.new("HumanoidDescription")
    description.HeadColor = skin
    description.LeftArmColor = skin
    description.RightArmColor = skin
    description.TorsoColor = shirtColor
    description.LeftLegColor = trouserColor
    description.RightLegColor = trouserColor

    local npc = Players:CreateHumanoidModelFromDescriptionAsync(
        description, Enum.HumanoidRigType.R15
    )
    npc.Name = name

    local humanoid = npc:FindFirstChildOfClass("Humanoid")
    humanoid.WalkSpeed = walkSpeed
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
    label.AnchorPoint = Vector2.new(0.5, 1)
    label.Position = UDim2.fromScale(0.5, 1)
    label.BackgroundColor3 = BUBBLE_COLOR
    label.TextColor3 = Color3.fromRGB(45, 40, 35)
    label.TextWrapped = true
    label.Font = Enum.Font.GothamBold
    label.Parent = bubble

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0.5, 0)
    corner.Parent = label

    setGroup(npc, NPC_GROUP)
    npc:PivotTo(CFrame.new(position))
    npc.Parent = parent

    if npc:IsDescendantOf(Workspace) then
        npc.HumanoidRootPart:SetNetworkOwner(nil)
    end

    return npc, humanoid
end

-- Stands still, and players can walk through, so the kitchen is never blocked.
function Npc.MakeClerk(npc)
    setGroup(npc, CLERK_GROUP)
    npc.HumanoidRootPart.Anchored = true
end

local function show(npc, text, width, height, textSize, color)
    local head = npc:FindFirstChild("Head")

    if head then
        local label = head.Bubble.TextLabel
        label.Text = text
        label.TextSize = textSize
        label.Size = UDim2.fromOffset(width, height)
        label.BackgroundColor3 = color
        head.Bubble.Enabled = text ~= ""
    end
end

-- An empty text hides the bubble.
function Npc.Say(npc, text)
    local width = math.min(utf8.len(text) * 7 + 20, 180)

    show(npc, text, width, width == 180 and 36 or 22, 12, BUBBLE_COLOR)
end

-- A small round face
function Npc.ShowMood(npc, face, color)
    show(npc, face, 30, 30, 18, color)
end

function Npc.LoadAnimation(humanoid, id)
    local animation = Instance.new("Animation")
    animation.AnimationId = id

    local track = humanoid:FindFirstChildOfClass("Animator"):LoadAnimation(animation)
    track.Looped = true

    return track
end

-- Returns false if the character was removed on the way.
function Npc.Walk(npc, humanoid, points)
    if not npc:IsDescendantOf(Workspace) then
        return false
    end

    local track = Npc.LoadAnimation(humanoid, WALK_ANIMATION)
    track:Play()

    for _, point in ipairs(points) do
        local distance = (npc:GetPivot().Position - point).Magnitude
        local deadline = os.clock() + distance / humanoid.WalkSpeed + 3
        local moveAgainAt = 0

        while npc:IsDescendantOf(Workspace) do
            local offset = npc:GetPivot().Position - point

            if Vector3.new(offset.X, 0, offset.Z).Magnitude < 1 then
                break
            end

            -- Roblox gives up on MoveTo after 8 seconds.
            if os.clock() >= moveAgainAt then
                moveAgainAt = os.clock() + 4
                humanoid:MoveTo(point)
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

return Npc
