
-- Moves customers, chefs and people in the street, a bit every frame. The server only
-- says where to and how long it takes; see Npc.lua.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local TURN_SECONDS = 0.25

local moves = {} -- [root part] = { From, To, Seconds, Time }

local function start(root)
    local goal = root:GetAttribute("MoveTo")

    if goal then
        moves[root] = { From = root.CFrame, To = goal, Seconds = root:GetAttribute("MoveSeconds"), Time = 0 }
    end
end

local function onAdded(root)
    root:GetAttributeChangedSignal("MoveAt"):Connect(function()
        start(root)
    end)
    start(root)

    -- We may have joined while they were on their way.
    if moves[root] and root:GetAttribute("MoveAt") then
        moves[root].Time = math.max(Workspace:GetServerTimeNow() - root:GetAttribute("MoveAt"), 0)
    end
end

CollectionService:GetInstanceAddedSignal("Npc"):Connect(onAdded)

for _, root in ipairs(CollectionService:GetTagged("Npc")) do
    onAdded(root)
end

RunService.RenderStepped:Connect(function(seconds)
    for root, move in pairs(moves) do
        move.Time += seconds

        local progress = math.min(move.Time / move.Seconds, 1)
        local turn = math.min(move.Time / TURN_SECONDS, 1)

        root.CFrame = CFrame.new(move.From.Position:Lerp(move.To.Position, progress))
            * move.From.Rotation:Lerp(move.To.Rotation, turn)

        if progress == 1 and turn == 1 or not root:IsDescendantOf(Workspace) then
            moves[root] = nil
        end
    end
end)
