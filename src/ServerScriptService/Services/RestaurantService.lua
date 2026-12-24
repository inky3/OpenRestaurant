
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LayoutRules = require(ReplicatedStorage.Shared.LayoutRules)

local RestaurantProfileService = require(
    script.Parent:WaitForChild("RestaurantProfileService")
)

local BuildingService = require(script.Parent:WaitForChild("BuildingService"))

local RestaurantService = {}

local restaurantsFolder

local function createPart(model, name, size, cframe, color, material)
    local part = Instance.new("Part")
    part.Name = name
    part.Size = size
    part.CFrame = cframe
    part.Anchored = true
    part.Color = color
    part.Material = material or Enum.Material.SmoothPlastic
    part.Parent = model

    return part
end

function RestaurantService:CreateRestaurant(player, plot, playerProfile, slot, kind)
    if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
        return
    end

    local existing = restaurantsFolder:FindFirstChild(
        "Restaurant_" .. player.UserId
    )

    if existing then
        return existing
    end

    -- Create the restaurant's data profile
    local restaurantProfile =
        RestaurantProfileService:CreateRestaurant(player, plot, playerProfile, slot, kind)

    local restaurantId = restaurantProfile.Identity.RestaurantId
    local restaurantName = restaurantProfile.Identity.Name

    local model = Instance.new("Model")
    model.Name = "Restaurant_" .. player.UserId
    model:SetAttribute("OwnerUserId", player.UserId)
    model:SetAttribute("RestaurantId", restaurantId)
    model:SetAttribute("Kind", restaurantProfile.Kind)
    model:SetAttribute("Slot", slot)
    model:SetAttribute("RestaurantName", restaurantName)
    model:SetAttribute("Center", plot.Position)
    model:SetAttribute("Facing", plot:GetAttribute("Facing")) -- see LayoutRules.ToWorld

    -- Closed, so that the player can build first.
    model:SetAttribute("IsOpen", false)
    model:SetAttribute("Problem", LayoutRules.GetProblem(restaurantProfile.Building)) -- see the hints
    model:SetAttribute("Level", restaurantProfile.Building.Level)
    model:SetAttribute("MenuSize", #restaurantProfile.Menu.Items)
    model:SetAttribute("WaitingOrders", 0)
    model:SetAttribute("KitchenBills", 0)

    BuildingService:Build(model, restaurantProfile.Building)

    -- Where the voices of the guests come from, see Sounds
    local ambience = createPart(model, "Ambience", Vector3.new(1, 1, 1), LayoutRules.GetFrame(model, 0, 6, 0), Color3.new())
    ambience.Transparency = 1
    ambience.CanCollide = false
    ambience.CanQuery = false

    -- Owner sign between the street and the lot.
    local darkWood = Color3.fromRGB(74, 45, 31)
    local sign = createPart(model, "OwnerSign", Vector3.new(16, 3, 0.4),
        LayoutRules.GetFrame(model, -20, 5.5, -27.5), darkWood, Enum.Material.Wood)

    for _, x in ipairs({ -27, -13 }) do
        createPart(model, "SignPost", Vector3.new(0.5, 6.5, 0.5),
            LayoutRules.GetFrame(model, x, 3.7, -27.2), darkWood, Enum.Material.Wood)
    end

    local gui = Instance.new("SurfaceGui")
    gui.Name = "OwnerSignGui"
    gui.Face = Enum.NormalId.Front
    gui.CanvasSize = Vector2.new(1280, 240)
    gui.LightInfluence = 0
    gui.Parent = sign

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.Text = restaurantName
    label.TextColor3 = Color3.fromRGB(255, 244, 224)
    label.TextScaled = true
    label.Font = Enum.Font.GothamSemibold
    label.Parent = gui

    local textConstraint = Instance.new("UITextSizeConstraint")
    textConstraint.MinTextSize = 40
    textConstraint.MaxTextSize = 150
    textConstraint.Parent = label

    model.Parent = restaurantsFolder

    plot:SetAttribute("RestaurantName", restaurantName)
    plot:SetAttribute("RestaurantId", restaurantId)
    print("[RestaurantService] Created:", restaurantName)
    print("[RestaurantService] Restaurant ID:", restaurantId)

    return model
end


function RestaurantService:RenameRestaurant(player, restaurantId, newName)
    -- Update the restaurant profile first
    local success, result =
        RestaurantProfileService:UpdateRestaurantName(
            player,
            restaurantId,
            newName
        )

    if not success then
        return false, result
    end

    -- Find the physical restaurant
    local model = restaurantsFolder:FindFirstChild(
        "Restaurant_" .. player.UserId
    )

    if not model then
        return false, "Restaurant building not found"
    end

    -- Update building information
    model:SetAttribute("RestaurantName", result.Identity.Name)

    -- Update the physical sign
    local sign = model:FindFirstChild("OwnerSign")
    local gui = sign and sign:FindFirstChildOfClass("SurfaceGui")
    local label = gui and gui:FindFirstChildOfClass("TextLabel")

    if label then
        label.Text = result.Identity.Name
    end

    local plot = Workspace.RestaurantPlots:FindFirstChild(
        "Plot_" .. result.Identity.PlotId
    )

    if plot then
        plot:SetAttribute("RestaurantName", result.Identity.Name)
    end

    print("[RestaurantService] Renamed:", result.Identity.Name)

    return true, result
end

function RestaurantService:RemoveRestaurant(player)
    local model = restaurantsFolder:FindFirstChild("Restaurant_" .. player.UserId)

    if model then
        RestaurantProfileService:RemoveRestaurant(model:GetAttribute("RestaurantId"))
        model:Destroy()
    end
end

function RestaurantService:Init()
    restaurantsFolder = Workspace:FindFirstChild("Restaurants")

    if restaurantsFolder then
        restaurantsFolder:Destroy()
    end

    restaurantsFolder = Instance.new("Folder")
    restaurantsFolder.Name = "Restaurants"
    restaurantsFolder.Parent = Workspace

    print("[RestaurantService] Initialized")
end

return RestaurantService