
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LayoutRules = require(ReplicatedStorage.Shared.LayoutRules)

local Funnel = require(script.Parent.Funnel)
local WorldService = require(script.Parent.WorldService)

local PlotService = {}

local RestaurantService = require(
    script.Parent:WaitForChild("RestaurantService")
)

local PLOT_SIZE = 60

local claimedPlots = {}
local facings = setmetatable({}, { __mode = "k" }) -- [player], see LayoutRules.GetFacing

local plotsFolder

-- Blocks in rings around the square, the nearest ones first: { X, Z }
local function getBlocks()
    local blocks = {}

    for ring = 1, WorldService.RINGS do
        for x = -ring, ring do
            for z = -ring, ring do
                if math.max(math.abs(x), math.abs(z)) == ring then
                    table.insert(blocks, { X = x, Z = z })
                end
            end
        end
    end

    return blocks
end

local function createPlot(plotId, block)
    local plot = Instance.new("Part")
    plot.Name = "Plot_" .. plotId
    plot.Size = Vector3.new(PLOT_SIZE, 1, PLOT_SIZE)
    plot.Position = WorldService:GetBlockPosition(block.X, block.Z) + Vector3.new(0, 0.5, 0)
    plot.Anchored = true
    plot.Material = Enum.Material.Grass
    plot.Color = Color3.fromRGB(126, 196, 100)
    plot.Parent = plotsFolder

    plot:SetAttribute("PlotId", plotId)
    plot:SetAttribute("OwnerUserId", 0)

    local sign = Instance.new("BillboardGui")
    sign.Name = "PlotSign"
    sign.Size = UDim2.fromOffset(150, 40)
    sign.StudsOffset = Vector3.new(0, 7, 0)
    sign.MaxDistance = 170
    sign.AlwaysOnTop = false
    sign.Adornee = plot
    sign.Parent = plot

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundColor3 = Color3.fromRGB(255, 196, 61)
    label.BackgroundTransparency = 0
    label.TextSize = 16
    label.TextWrapped = true
    label.TextColor3 = Color3.fromRGB(45, 35, 75)
    label.TextScaled = false
    label.Font = Enum.Font.GothamBold
    label.Text = "FREE PLOT " .. plotId
    label.Parent = sign

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 10)
    corner.Parent = label

    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = "ClaimPrompt"
    prompt.ActionText = "Open here, facing you"
    prompt.ObjectText = "Restaurant Plot " .. plotId
    prompt.KeyboardKeyCode = Enum.KeyCode.E
    prompt.HoldDuration = 1
    prompt.MaxActivationDistance = 25
    prompt.Parent = plot

    prompt.Triggered:Connect(function(player)
        if claimedPlots[plotId] then
            return
        end

        local profile = require(
            game.ServerScriptService.Services.PlayerProfileService
        ):GetProfile(player)

        if not profile then
            return
        end

        if profile.Land.Deeds < 1 then
            return
        end

        -- The front will be on the side where the player stands now.
        facings[player] = player.Character
            and LayoutRules.GetFacing(plot.Position, player.Character:GetPivot().Position) or 0

        -- Now the player chooses what to open, see Claim.
        player:SetAttribute("ClaimingPlot", plotId)
    end)

    return plot
end

-- Places the player's save in this slot on their plot, or a new one of this kind.
local function open(player, plot, profile, slot, kind)
    local model = RestaurantService:CreateRestaurant(player, plot, profile, slot, kind)

    -- The building appears around the player, so move them to the entrance.
    if player.Character then
        local door = LayoutRules.ToWorld(model, 0, 4, LayoutRules.STREET_Z)
        player.Character:PivotTo(CFrame.lookAt(door, door + LayoutRules.ToDirection(model, 0, 1)))
    end
end

-- Takes the plot that the player asked for at its prompt. The caller checks the slot
-- and the kind. Returns false and the problem if that did not work.
function PlotService:Claim(player, profile, slot, kind)
    local plotId = player:GetAttribute("ClaimingPlot")

    if not plotId or profile.Land.Deeds < 1 then
        return false, "Go to a free plot first"
    end

    if claimedPlots[plotId] then
        return false, "Somebody was faster. Choose another plot"
    end

    local plot = plotsFolder["Plot_" .. plotId]

    player:SetAttribute("ClaimingPlot", nil)
    claimedPlots[plotId] = player.UserId
    profile.Land.Deeds -= 1
    table.insert(profile.Land.OwnedPlotIds, plotId)
    plot:SetAttribute("OwnerUserId", player.UserId)
    plot:SetAttribute("Facing", facings[player])

    -- The physical restaurant sign is the only owner branding.
    -- Hide the plot locator completely after a successful claim.
    plot.PlotSign.Enabled = false
    plot.ClaimPrompt.Enabled = false
    open(player, plot, profile, slot, kind)
    Funnel.Reach(player, "Claimed a plot")

    print("[PlotService] " .. player.Name .. " claimed Plot " .. plotId)
    print("Remaining deeds:", profile.Land.Deeds)

    return true
end

-- Puts the open restaurant away, just as it is, and opens another one on the same plot. The
-- caller checks that it is closed and empty.
function PlotService:Switch(player, profile, slot, kind)
    for plotId, ownerUserId in pairs(claimedPlots) do
        if ownerUserId == player.UserId then
            RestaurantService:RemoveRestaurant(player)
            open(player, plotsFolder["Plot_" .. plotId], profile, slot, kind)
            return
        end
    end
end

function PlotService:Init()
    plotsFolder = Workspace:FindFirstChild("RestaurantPlots")

    if plotsFolder then
        plotsFolder:Destroy()
    end

    plotsFolder = Instance.new("Folder")
    plotsFolder.Name = "RestaurantPlots"
    plotsFolder.Parent = Workspace

    local blocks = getBlocks()

    for plotId, block in ipairs(blocks) do
        createPlot(plotId, block)
    end

    Players.PlayerRemoving:Connect(function(player)
        RestaurantService:RemoveRestaurant(player)

        for plotId, ownerUserId in pairs(claimedPlots) do
            if ownerUserId == player.UserId then
                claimedPlots[plotId] = nil

                local plot = plotsFolder:FindFirstChild("Plot_" .. plotId)

                if plot then
                    plot:SetAttribute("OwnerUserId", 0)
                    plot:SetAttribute("RestaurantName", nil)
                    plot:SetAttribute("RestaurantId", nil)
                    plot.PlotSign.TextLabel.Text = "FREE PLOT " .. plotId
                    plot.PlotSign.Enabled = true

                    plot.ClaimPrompt.Enabled = true
                end
            end
        end
    end)

    print("[PlotService] Created " .. #blocks .. " restaurant plots")
end

return PlotService
