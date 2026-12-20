
local Workspace = game:GetService("Workspace")

local RestaurantProfileService = require(
    script.Parent:WaitForChild("RestaurantProfileService")
)

local RestaurantService = {}

local restaurantsFolder

local function createPart(model, name, size, position, color, material)
    local part = Instance.new("Part")
    part.Name = name
    part.Size = size
    part.Position = position
    part.Anchored = true
    part.Color = color
    part.Material = material or Enum.Material.SmoothPlastic
    part.Parent = model

    return part
end

function RestaurantService:CreateRestaurant(player, plot)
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
        RestaurantProfileService:CreateRestaurant(player, plot)

    local restaurantId = restaurantProfile.Identity.RestaurantId
    local restaurantName = restaurantProfile.Identity.Name

    -- Test: Retrieve restaurants owned by this player
local ownedRestaurants =
    RestaurantProfileService:GetOwnedRestaurants(player)

print("[RestaurantTest] Owned restaurants:", #ownedRestaurants)

for _, restaurant in ipairs(ownedRestaurants) do
    print("Name:", restaurant.Identity.Name)
    print("ID:", restaurant.Identity.RestaurantId)
    print("Balance:", restaurant.Business.Balance)
end

    local model = Instance.new("Model")
    model.Name = "Restaurant_" .. player.UserId
    model:SetAttribute("OwnerUserId", player.UserId)
    model:SetAttribute("RestaurantId", restaurantId)
    model:SetAttribute("RestaurantName", restaurantName)

    local center = plot.Position

    local width = 42
    local depth = 34
    local wallHeight = 12
    local wallThickness = 1

    local wallColor = Color3.fromRGB(235, 226, 205)
    local floorColor = Color3.fromRGB(125, 91, 65)
    local counterColor = Color3.fromRGB(92, 57, 38)

    -- Floor
    createPart(
        model, "RestaurantFloor",
        Vector3.new(width, 1, depth),
        center + Vector3.new(0, 1, 0),
        floorColor,
        Enum.Material.WoodPlanks
    )

    -- Back wall
    createPart(
        model, "BackWall",
        Vector3.new(width, wallHeight, wallThickness),
        center + Vector3.new(0, wallHeight / 2 + 1.5, depth / 2),
        wallColor
    )

    -- Left wall
    createPart(
        model, "LeftWall",
        Vector3.new(wallThickness, wallHeight, depth),
        center + Vector3.new(-width / 2, wallHeight / 2 + 1.5, 0),
        wallColor
    )

    -- Right wall
    createPart(
        model, "RightWall",
        Vector3.new(wallThickness, wallHeight, depth),
        center + Vector3.new(width / 2, wallHeight / 2 + 1.5, 0),
        wallColor
    )

    -- Front wall sections
    createPart(
        model, "FrontLeftWall",
        Vector3.new(14, wallHeight, wallThickness),
        center + Vector3.new(-14, wallHeight / 2 + 1.5, -depth / 2),
        wallColor
    )

    createPart(
        model, "FrontRightWall",
        Vector3.new(14, wallHeight, wallThickness),
        center + Vector3.new(14, wallHeight / 2 + 1.5, -depth / 2),
        wallColor
    )

    -- Service counter
    createPart(
        model, "ServiceCounter",
        Vector3.new(12, 4, 3),
        center + Vector3.new(0, 3.5, 7),
        counterColor,
        Enum.Material.Wood
    )

    -- Dining tables
    for index, xOffset in ipairs({-11, 11}) do
        local tableTop = createPart(
            model, "DiningTable_" .. index,
            Vector3.new(7, 0.7, 5),
            center + Vector3.new(xOffset, 3, -8),
            Color3.fromRGB(145, 104, 69),
            Enum.Material.Wood
        )

        createPart(
            model, "TableLeg_" .. index,
            Vector3.new(1, 2.5, 1),
            tableTop.Position - Vector3.new(0, 1.6, 0),
            counterColor,
            Enum.Material.Wood
        )
    end

    -- Owner sign
    local sign = createPart(
        model, "OwnerSign",
        Vector3.new(18, 3, 0.5),
        center + Vector3.new(0, 9, -depth / 2 - 0.5),
        Color3.fromRGB(48, 43, 38)
    )

    local gui = Instance.new("SurfaceGui")
    gui.Face = Enum.NormalId.Front
    gui.Parent = sign

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.Text = restaurantName
    label.TextColor3 = Color3.new(1, 1, 1)
    label.TextScaled = true
    label.Font = Enum.Font.GothamBold
    label.Parent = gui

    model.Parent = restaurantsFolder

    plot:SetAttribute("RestaurantName", restaurantName)
    plot:SetAttribute("RestaurantId", restaurantId)
    -- Temporary rename test
local success, result = self:RenameRestaurant(
    player,
    restaurantId,
    "Test Bistro"
)

print("[RenameTest] Success:", success)

if success then
    print("[RenameTest] New name:", result.Identity.Name)
else
    warn("[RenameTest] Failed:", result)
end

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

    -- Update the plot information
    local plotId = result.Identity.PlotId

    -- Find the player's plot without assuming a folder name
    for _, instance in ipairs(workspace:GetDescendants()) do
        if instance:IsA("BasePart")
            and instance:GetAttribute("OwnerUserId") == player.UserId then

            instance:SetAttribute("RestaurantName", result.Identity.Name)
            instance:SetAttribute("RestaurantId", restaurantId)
            break
        end
    end

    print("[RestaurantService] Renamed:", result.Identity.Name)

    return true, result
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