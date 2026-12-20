
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local PlotService = {}

local RestaurantService = require(
    script.Parent:WaitForChild("RestaurantService")
)

local PLOT_COUNT = 10
local PLOT_SIZE = 64
local PLOT_SPACING = 90
local COLUMNS = 5

local claimedPlots = {}

local plotsFolder

local function createPlot(plotId)
    local row = math.floor((plotId - 1) / COLUMNS)
    local column = (plotId - 1) % COLUMNS

    local x = (column - 2) * PLOT_SPACING
    local z = row * PLOT_SPACING

    local plot = Instance.new("Part")
    plot.Name = "Plot_" .. plotId
    plot.Size = Vector3.new(PLOT_SIZE, 1, PLOT_SIZE)
    plot.Position = Vector3.new(x, 0.5, z)
    plot.Anchored = true
    plot.Material = Enum.Material.Grass
    plot.Color = Color3.fromRGB(91, 145, 83)
    plot.Parent = plotsFolder

    plot:SetAttribute("PlotId", plotId)
    plot:SetAttribute("OwnerUserId", 0)

    local sign = Instance.new("BillboardGui")
    sign.Name = "PlotSign"
    sign.Size = UDim2.fromOffset(120, 34)
    sign.StudsOffset = Vector3.new(0, 4, 0)
    sign.MaxDistance = 55
    sign.AlwaysOnTop = false
    sign.Adornee = plot
    sign.Parent = plot

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
    label.BackgroundTransparency = 0.2
    label.TextSize = 14
    label.TextWrapped = true
    label.TextColor3 = Color3.new(1, 1, 1)
    label.TextScaled = false
    label.Font = Enum.Font.GothamBold
    label.Text = "Plot " .. plotId
    label.Parent = sign

    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = "ClaimPrompt"
    prompt.ActionText = "Claim Plot"
    prompt.ObjectText = "Restaurant Plot " .. plotId
    prompt.KeyboardKeyCode = Enum.KeyCode.E
    prompt.HoldDuration = 1
    prompt.MaxActivationDistance = 12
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

        claimedPlots[plotId] = player.UserId

        profile.Land.Deeds -= 1
        table.insert(profile.Land.OwnedPlotIds, plotId)

        plot:SetAttribute("OwnerUserId", player.UserId)

        -- The physical restaurant sign is the only owner branding.
        -- Hide the plot locator completely after a successful claim.
        sign.Enabled = false
        prompt.Enabled = false
        RestaurantService:CreateRestaurant(player, plot)

        print("[PlotService] " .. player.Name .. " claimed Plot " .. plotId)
        print("Remaining deeds:", profile.Land.Deeds)
    end)

    return plot
end

function PlotService:Init()
    plotsFolder = Workspace:FindFirstChild("RestaurantPlots")

    if plotsFolder then
        plotsFolder:Destroy()
    end

    plotsFolder = Instance.new("Folder")
    plotsFolder.Name = "RestaurantPlots"
    plotsFolder.Parent = Workspace

    for plotId = 1, PLOT_COUNT do
        createPlot(plotId)
    end

    Players.PlayerRemoving:Connect(function(player)
        for plotId, ownerUserId in pairs(claimedPlots) do
            if ownerUserId == player.UserId then
                claimedPlots[plotId] = nil

                local plot = plotsFolder:FindFirstChild("Plot_" .. plotId)

                if plot then
                    plot:SetAttribute("OwnerUserId", 0)
                    plot.PlotSign.TextLabel.Text = "Plot " .. plotId
                    plot.PlotSign.Enabled = true

                    plot.ClaimPrompt.Enabled = true
                end
            end
        end
    end)

    print("[PlotService] Created " .. PLOT_COUNT .. " restaurant plots")
end

return PlotService
