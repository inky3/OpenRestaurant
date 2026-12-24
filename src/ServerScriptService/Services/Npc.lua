
-- Characters that customers and chefs share: creating, walking, talking.
--
-- They are anchored, so no physics can hold them up. The server says where they go with
-- attributes, every client moves them there smoothly (Npcs.client.lua), and the server
-- puts them on the goal when the time is over.
local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LayoutRules = require(ReplicatedStorage.Shared.LayoutRules)

local WALK_ANIMATION = "rbxassetid://507777826"
local SIT_ANIMATION = "rbxassetid://2506281703"
local IDLE_ANIMATION = "rbxassetid://507766388"

local BUBBLE_COLOR = Color3.fromRGB(255, 252, 244)

local NPC_GROUP = "Npc"
local BUILDING_GROUP = "Building"
local PLAYER_GROUP = "Player"

local SIT_SECONDS = 0.35
local TURN_SECONDS = 0.25
local MIN_STEP = 0.1 -- studs

PhysicsService:RegisterCollisionGroup(NPC_GROUP)
PhysicsService:RegisterCollisionGroup(BUILDING_GROUP)
PhysicsService:RegisterCollisionGroup(PLAYER_GROUP)
PhysicsService:CollisionGroupSetCollidable(NPC_GROUP, PLAYER_GROUP, false)
PhysicsService:CollisionGroupSetCollidable(NPC_GROUP, BUILDING_GROUP, false)
PhysicsService:CollisionGroupSetCollidable(NPC_GROUP, NPC_GROUP, false)

local Npc = {}

local tracks = setmetatable({}, { __mode = "k" }) -- [humanoid][animation id]

local function setGroup(instance, group)
    for _, descendant in ipairs(instance:GetDescendants()) do
        if descendant:IsA("BasePart") then
            descendant.CollisionGroup = group
        end
    end
end

-- Players do not block the way of customers.
local function onPlayer(player)
    player.CharacterAdded:Connect(function(character)
        setGroup(character, PLAYER_GROUP)
        character.DescendantAdded:Connect(function(descendant)
            if descendant:IsA("BasePart") then
                descendant.CollisionGroup = PLAYER_GROUP
            end
        end)
    end)

    if player.Character then
        setGroup(player.Character, PLAYER_GROUP)
    end
end

Players.PlayerAdded:Connect(onPlayer)

for _, player in ipairs(Players:GetPlayers()) do
    onPlayer(player)
end

-- What characters do not stand on. Paths already go around furniture and walls.
function Npc.LetThrough(instance)
    setGroup(instance, BUILDING_GROUP)
end

-- See Looks for the format. Sizes grow with the body part they are on.
local function addPiece(npc, piece)
    local bodyPart = npc:FindFirstChild(piece[1])

    if not bodyPart then
        return
    end

    local size, offset, shape = piece[2], piece[3], piece[5]
    local unit = piece[1] == "LowerTorso" and npc.UpperTorso.Size or bodyPart.Size

    if piece[1] == "Head" then
        unit = Vector3.new(unit.Y, unit.Y, unit.Y)
    end

    local part = Instance.new("Part")
    part.Name = "Piece"
    part.Shape = shape and Enum.PartType[shape] or Enum.PartType.Block
    part.Color = piece[4]
    part.Material = piece[6] and Enum.Material[piece[6]] or Enum.Material.SmoothPlastic
    part.CanCollide = false
    part.CanQuery = false
    part.Massless = true

    local place = CFrame.new(offset[1] * unit.X, offset[2] * unit.Y, offset[3] * unit.Z)

    if shape == "Cylinder" then
        part.Size = Vector3.new(size[2] * unit.Y, size[1] * unit.X, size[1] * unit.X)
        place = place * CFrame.Angles(0, 0, math.rad(90))
    else
        -- A ball that is not round has to be a block with a round mesh.
        part.Size = Vector3.new(size[1] * unit.X, size[2] * unit.Y, size[3] * unit.Z)

        if shape == "Ball" then
            part.Shape = Enum.PartType.Block

            local mesh = Instance.new("SpecialMesh")
            mesh.MeshType = Enum.MeshType.Sphere
            mesh.Parent = part
        end
    end

    -- Not a WeldConstraint: that keeps the distance from before the body is put together.
    local weld = Instance.new("Weld")
    weld.Part0 = bodyPart
    weld.Part1 = part
    weld.C0 = place
    weld.Parent = part
    part.Parent = npc
end

-- Where the root has to be for the feet to touch the ground below the point
local function getStandingPosition(root, humanoid, point)
    local params = RaycastParams.new()
    params.CollisionGroup = NPC_GROUP
    params.RespectCanCollide = true

    local ground = Workspace:Raycast(point + Vector3.new(0, 1, 0), Vector3.new(0, -9, 0), params)

    return ground and Vector3.new(point.X, ground.Position.Y + humanoid.HipHeight + root.Size.Y / 2, point.Z)
        or point
end

-- Also for other things whose root is anchored and tagged, like the van.
-- Returns false if the character was removed on the way.
local function move(npc, root, goal, seconds)
    local finish = os.clock() + seconds

    root:SetAttribute("MoveTo", goal)
    root:SetAttribute("MoveSeconds", seconds)
    root:SetAttribute("MoveAt", Workspace:GetServerTimeNow()) -- last: clients wait for this one

    while os.clock() < finish and npc:IsDescendantOf(Workspace) do
        task.wait(math.min(finish - os.clock(), 0.1))
    end

    root.CFrame = goal

    return npc:IsDescendantOf(Workspace)
end

Npc.Move = move

-- A path of LayoutRules.FindPath, for Walk. center is the middle of the plot.
function Npc.ToPoints(center, path)
    local points = {}

    for _, corner in ipairs(path) do
        table.insert(points, center + Vector3.new(corner.X, LayoutRules.FLOOR_HEIGHT + 3 + corner.Y, corner.Z))
    end

    return points
end

-- Yields. The restaurant may be gone by the time it returns. See Looks for the look.
function Npc.Create(parent, name, position, walkSpeed, look)
    local npc = Players:CreateHumanoidModelFromDescriptionAsync(
        look.Description, Enum.HumanoidRigType.R15
    )
    npc.Name = name

    local humanoid = npc:FindFirstChildOfClass("Humanoid")
    humanoid.WalkSpeed = walkSpeed
    humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
    humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
    humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)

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

    for _, piece in ipairs(look.Pieces) do
        addPiece(npc, piece)
    end

    setGroup(npc, NPC_GROUP)

    local root = npc:FindFirstChild("HumanoidRootPart")
    root.Anchored = true
    npc:PivotTo(CFrame.new(position))
    npc.Parent = parent

    if npc:IsDescendantOf(Workspace) then
        root.CFrame = CFrame.new(getStandingPosition(root, humanoid, position))
        CollectionService:AddTag(root, "Npc")

        local idle = Npc.LoadAnimation(humanoid, IDLE_ANIMATION)
        idle.Priority = Enum.AnimationPriority.Idle
        idle:Play()
    end

    return npc, humanoid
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

-- direction is a Vector3 without height.
function Npc.Face(npc, direction)
    local root = npc:FindFirstChild("HumanoidRootPart")

    if root then
        move(npc, root, CFrame.lookAt(root.Position, root.Position + direction), TURN_SECONDS)
    end
end

-- Puts the character on the seat, facing the way the seat faces. Seat:Sit() left them
-- beside it.
function Npc.SitOn(npc, seat)
    local root = npc.HumanoidRootPart
    local leg = npc:FindFirstChild("LeftUpperLeg")
    local track = Npc.LoadAnimation(npc:FindFirstChildOfClass("Humanoid"), SIT_ANIMATION)

    track.Priority = Enum.AnimationPriority.Action -- over standing and walking
    track:Play(SIT_SECONDS)
    seat.Disabled = true -- no player may sit on their lap
    move(npc, root, seat.CFrame * CFrame.new(
        -- The hips are at the bottom of the root, and the legs lie on the seat.
        0, (seat.Size.Y + root.Size.Y + (leg and leg.Size.Z or 0)) / 2, 0
    ), SIT_SECONDS)
end

-- position is where to stand, or nil if the character is going to be removed.
function Npc.StandUp(npc, seat, position)
    seat.Disabled = false

    local root = position and npc:FindFirstChild("HumanoidRootPart")

    if root then
        Npc.LoadAnimation(npc:FindFirstChildOfClass("Humanoid"), SIT_ANIMATION):Stop(SIT_SECONDS)

        local goal = getStandingPosition(root, npc:FindFirstChildOfClass("Humanoid"), position)

        move(npc, root, CFrame.new(goal), SIT_SECONDS)
    end
end

-- One track per character and animation: Roblox allows only 256 on one character, and
-- people in the street walk forever.
function Npc.LoadAnimation(humanoid, id)
    tracks[humanoid] = tracks[humanoid] or {}

    if not tracks[humanoid][id] then
        local animation = Instance.new("Animation")
        animation.AnimationId = id

        local track = humanoid:FindFirstChildOfClass("Animator"):LoadAnimation(animation)
        track.Looped = true
        tracks[humanoid][id] = track
    end

    return tracks[humanoid][id]
end

-- Returns false if the character was removed on the way.
function Npc.Walk(npc, humanoid, points)
    local root = npc:FindFirstChild("HumanoidRootPart")

    if not root or not npc:IsDescendantOf(Workspace) then
        return false
    end

    local track = Npc.LoadAnimation(humanoid, WALK_ANIMATION)
    track.Priority = Enum.AnimationPriority.Movement

    for _, point in ipairs(points) do
        local position = getStandingPosition(root, humanoid, point)
        local offset = position - root.Position
        local direction = Vector3.new(offset.X, 0, offset.Z)

        if direction.Magnitude > MIN_STEP then
            if not track.IsPlaying then
                track:Play()
            end

            local goal = CFrame.lookAt(position, position + direction)

            if not move(npc, root, goal, offset.Magnitude / humanoid.WalkSpeed) then
                return false
            end
        end
    end

    track:Stop()

    return true
end

return Npc
