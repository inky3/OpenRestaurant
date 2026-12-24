-- Shows where the front of the restaurant will be while the player looks for a plot: on the
-- side where they stand. PlotService does the same when they claim it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LayoutRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LayoutRules"))

local NEAR = 42 -- studs from the middle of a plot
local COLOR = Color3.fromRGB(255, 200, 64)

local player = Players.LocalPlayer
local marker = Instance.new("Model")
marker.Name = "PlotFront"

-- On the ground at the front, with an arrow that points out to the street
local function addPart(size, cframe)
    local part = Instance.new("Part")
    part.Size = size
    part.CFrame = cframe
    part.Color = COLOR
    part.Material = Enum.Material.Neon
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = false
    part.Parent = marker

    return part
end

local line = addPart(Vector3.new(30, 0.2, 0.8), CFrame.new(0, 0, -25))
addPart(Vector3.new(1.2, 0.2, 7), CFrame.new(0, 0, -20))

for _, side in ipairs({ -1, 1 }) do
    addPart(Vector3.new(1.2, 0.2, 4), CFrame.new(side * 1.2, 0, -22.4) * CFrame.Angles(0, math.rad(side * 45), 0))
end

marker.WorldPivot = CFrame.new()

local sign = Instance.new("BillboardGui")
sign.Size = UDim2.fromOffset(210, 40)
sign.StudsOffset = Vector3.new(0, 4, 0)
sign.AlwaysOnTop = true
sign.Parent = line

local label = Instance.new("TextLabel")
label.Size = UDim2.fromScale(1, 1)
label.BackgroundColor3 = COLOR
label.Text = "FRONT OF YOUR SHOP"
label.TextColor3 = Color3.fromRGB(84, 52, 40)
label.TextSize = 18
label.Font = Enum.Font.FredokaOne
label.Parent = sign

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 12)
corner.Parent = label

-- The closest free plot, or nil
local function findPlot(position)
    local best, bestDistance = nil, NEAR

    for _, plot in ipairs(Workspace.RestaurantPlots:GetChildren()) do
        local distance = (plot.Position - position).Magnitude

        if distance < bestDistance and plot:GetAttribute("OwnerUserId") == 0 then
            best, bestDistance = plot, distance
        end
    end

    return best
end

while true do
    local restaurants = Workspace:FindFirstChild("Restaurants")
    local isLooking = player.Character and restaurants and not restaurants:FindFirstChild("Restaurant_" .. player.UserId)

    -- It stays where it is while they choose what to open.
    if not player:GetAttribute("ClaimingPlot") then
        local position = isLooking and player.Character:GetPivot().Position
        local plot = position and findPlot(position)

        if plot then
            marker:PivotTo(CFrame.new(plot.Position + Vector3.new(0, 0.7, 0))
                * CFrame.Angles(0, math.rad(LayoutRules.GetFacing(plot.Position, position) * 90), 0))
        end

        marker.Parent = plot and Workspace or nil
    end

    task.wait(isLooking and 0.1 or 1)
end
