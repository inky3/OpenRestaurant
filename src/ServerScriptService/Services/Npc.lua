
-- Characters that customers and chefs share: creating, walking, talking.
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local WALK_ANIMATION = "rbxassetid://507777826"

local BUBBLE_COLOR = Color3.fromRGB(255, 252, 244)

local NPC_GROUP = "Npc"
local BUILDING_GROUP = "Building"

PhysicsService:RegisterCollisionGroup(NPC_GROUP)
PhysicsService:RegisterCollisionGroup(BUILDING_GROUP)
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

-- Paths already go around furniture and walls. Not touching them means a character
-- never gets stuck on a corner. Players still bump into them.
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

    local place = bodyPart.CFrame * CFrame.new(offset[1] * unit.X, offset[2] * unit.Y, offset[3] * unit.Z)

    if shape == "Cylinder" then
        part.Size = Vector3.new(size[2] * unit.Y, size[1] * unit.X, size[1] * unit.X)
        part.CFrame = place * CFrame.Angles(0, 0, math.rad(90))
    else
        -- A ball that is not round has to be a block with a round mesh.
        part.Size = Vector3.new(size[1] * unit.X, size[2] * unit.Y, size[3] * unit.Z)
        part.CFrame = place

        if shape == "Ball" then
            part.Shape = Enum.PartType.Block

            local mesh = Instance.new("SpecialMesh")
            mesh.MeshType = Enum.MeshType.Sphere
            mesh.Parent = part
        end
    end

    local weld = Instance.new("WeldConstraint")
    weld.Part0 = bodyPart
    weld.Part1 = part
    weld.Parent = part
    part.Parent = npc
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
    npc:PivotTo(CFrame.new(position))
    npc.Parent = parent

    if npc:IsDescendantOf(Workspace) then
        npc.HumanoidRootPart:SetNetworkOwner(nil)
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
        root.CFrame = CFrame.lookAt(root.Position, root.Position + direction)
    end
end

-- Puts the character on the seat, facing the way the seat faces. Seat:Sit() left them
-- beside it. Anchored, so nothing can push them off.
function Npc.SitOn(npc, seat)
    local root = npc.HumanoidRootPart

    seat.Disabled = true -- no player may sit on their lap
    root.Anchored = true
    root.CFrame = seat.CFrame * CFrame.new(0, (seat.Size.Y + root.Size.Y) / 2, 0)
end

function Npc.StandUp(npc, seat)
    seat.Disabled = false

    if npc and npc:FindFirstChild("HumanoidRootPart") then
        npc.HumanoidRootPart.Anchored = false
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
