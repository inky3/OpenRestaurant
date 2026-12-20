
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

    local model = Instance.new("Model")
    model.Name = "Restaurant_" .. player.UserId
    model:SetAttribute("OwnerUserId", player.UserId)
    model:SetAttribute("RestaurantId", restaurantId)
    model:SetAttribute("RestaurantName", restaurantName)

    local center = plot.Position

    -- Restaurant footprint fits comfortably inside the 64x64 plot.
    local width = 42
    local depth = 34
    local wallHeight = 11
    local wallThickness = 1

    local wallColor = Color3.fromRGB(226, 216, 194)
    local floorColor = Color3.fromRGB(132, 94, 65)
    local darkWood = Color3.fromRGB(74, 45, 31)
    local wood = Color3.fromRGB(143, 96, 58)
    local metal = Color3.fromRGB(105, 111, 113)
    local glass = Color3.fromRGB(163, 207, 211)

    local function part(name, size, offset, color, material)
        return createPart(
            model,
            name,
            size,
            center + offset,
            color,
            material
        )
    end

    -- Main floor and a contrasting kitchen floor.
    part(
        "RestaurantFloor",
        Vector3.new(width, 1, depth),
        Vector3.new(0, 1, 0),
        floorColor,
        Enum.Material.WoodPlanks
    )

    part(
        "KitchenFloor",
        Vector3.new(19, 0.12, 15),
        Vector3.new(-10.5, 1.56, 8.5),
        Color3.fromRGB(174, 174, 164),
        Enum.Material.CeramicTiles
    )

    -- Exterior walls. The front remains open around the customer entrance.
    part("BackWall", Vector3.new(width, wallHeight, wallThickness),
        Vector3.new(0, wallHeight / 2 + 1.5, depth / 2), wallColor)

    part("LeftWall", Vector3.new(wallThickness, wallHeight, depth),
        Vector3.new(-width / 2, wallHeight / 2 + 1.5, 0), wallColor)

    part("RightWall", Vector3.new(wallThickness, wallHeight, depth),
        Vector3.new(width / 2, wallHeight / 2 + 1.5, 0), wallColor)

    -- Front facade: broad entrance with two window bays.
    part("FrontLeftWall", Vector3.new(11, wallHeight, wallThickness),
        Vector3.new(-15.5, wallHeight / 2 + 1.5, -depth / 2), wallColor)
    part("FrontRightWall", Vector3.new(11, wallHeight, wallThickness),
        Vector3.new(15.5, wallHeight / 2 + 1.5, -depth / 2), wallColor)
    part("EntranceHeader", Vector3.new(20, 2, wallThickness),
        Vector3.new(0, 10.5, -depth / 2), darkWood, Enum.Material.Wood)

    -- Large fixed roof with a slight overhang and dark perimeter fascia.
    part("FixedRoof", Vector3.new(width + 2, 1.2, depth + 2),
        Vector3.new(0, 14, 0), Color3.fromRGB(65, 58, 52), Enum.Material.Slate)
    part("RoofFrontTrim", Vector3.new(width + 2, 1.5, 1),
        Vector3.new(0, 13.25, -depth / 2 - 1), darkWood, Enum.Material.Wood)
    part("RoofBackTrim", Vector3.new(width + 2, 1.5, 1),
        Vector3.new(0, 13.25, depth / 2 + 1), darkWood, Enum.Material.Wood)
    part("RoofLeftTrim", Vector3.new(1, 1.5, depth),
        Vector3.new(-width / 2 - 1, 13.25, 0), darkWood, Enum.Material.Wood)
    part("RoofRightTrim", Vector3.new(1, 1.5, depth),
        Vector3.new(width / 2 + 1, 13.25, 0), darkWood, Enum.Material.Wood)

    -- Interior partition with a wide service opening between kitchen and dining.
    part("KitchenPartitionLeft", Vector3.new(1, 8, 9),
        Vector3.new(-2, 5.5, 7), wallColor)
    part("KitchenPartitionRight", Vector3.new(1, 8, 9),
        Vector3.new(-2, 5.5, 16), wallColor)
    part("KitchenPassHeader", Vector3.new(1, 2, 7),
        Vector3.new(-2, 10.5, 11.5), darkWood, Enum.Material.Wood)

    -- Kitchen: work counters, stove, prep surface and sink.
    part("KitchenBackCounter", Vector3.new(17, 2, 3),
        Vector3.new(-10.5, 2.8, 14), darkWood, Enum.Material.Wood)
    part("PrepCounter", Vector3.new(9, 2, 3),
        Vector3.new(-12, 2.8, 6), wood, Enum.Material.Wood)
    part("CookingRange", Vector3.new(6, 1, 3),
        Vector3.new(-15, 4.3, 14), metal, Enum.Material.Metal)
    part("RangeTop", Vector3.new(6, 0.2, 3),
        Vector3.new(-15, 4.9, 14), Color3.fromRGB(45, 45, 45), Enum.Material.Metal)

    for x = -17, -13, 4 do
        for z = 13, 15, 2 do
            part("StoveBurner", Vector3.new(1.2, 0.18, 1.2),
                Vector3.new(x, 5.08, z), Color3.fromRGB(25, 25, 25), Enum.Material.Metal)
        end
    end

    part("PrepBoard", Vector3.new(4, 0.25, 2),
        Vector3.new(-12, 3.95, 6), Color3.fromRGB(205, 177, 130), Enum.Material.Wood)
    part("KitchenSink", Vector3.new(2.5, 0.35, 2),
        Vector3.new(-5, 3.95, 14), metal, Enum.Material.Metal)

    -- Storage and dishwashing stations at the rear-left.
    part("StorageShelving", Vector3.new(1, 7, 8),
        Vector3.new(-19, 5.5, 7), darkWood, Enum.Material.Wood)
    part("DishwashingCounter", Vector3.new(5, 2, 2.5),
        Vector3.new(-5, 2.8, 1), metal, Enum.Material.Metal)
    part("Dishwasher", Vector3.new(3, 3, 2.5),
        Vector3.new(-8, 3.3, 1), Color3.fromRGB(130, 140, 143), Enum.Material.Metal)

    -- Dining tables with simple four-seat arrangements.
    local function makeTable(index, x, z)
        part("DiningTable_" .. index, Vector3.new(5, 0.6, 4),
            Vector3.new(x, 3.1, z), wood, Enum.Material.Wood)
        part("DiningTableLeg_" .. index, Vector3.new(0.8, 2.5, 0.8),
            Vector3.new(x, 1.8, z), darkWood, Enum.Material.Wood)

        for seatIndex, offset in ipairs({
            Vector3.new(-3.3, 2.3, 0),
            Vector3.new(3.3, 2.3, 0),
            Vector3.new(0, 2.3, -2.8),
            Vector3.new(0, 2.3, 2.8),
        }) do
            part("DiningChair_" .. index .. "_" .. seatIndex,
                Vector3.new(1.5, 1.5, 1.5),
                Vector3.new(x, 0, z) + offset,
                Color3.fromRGB(105, 73, 48),
                Enum.Material.Wood
            )
        end
    end

    makeTable(1, 9, 9)
    makeTable(2, 16, 9)
    makeTable(3, 9, 0)
    makeTable(4, 16, 0)

    -- Bar counter along the right side of the dining room.
    part("BarCounter", Vector3.new(4, 4, 13),
        Vector3.new(18, 3.5, -7), darkWood, Enum.Material.Wood)
    part("BarTop", Vector3.new(4.6, 0.35, 13.6),
        Vector3.new(18, 5.65, -7), wood, Enum.Material.Wood)

    for index, z in ipairs({-12, -8, -4, 0}) do
        part("BarStool_" .. index, Vector3.new(1.8, 2, 1.8),
            Vector3.new(14.5, 2.3, z), Color3.fromRGB(115, 78, 49), Enum.Material.Wood)
    end

    -- Warm ceiling lights mounted below the fixed roof.
    for index, offset in ipairs({
        Vector3.new(-12, 12.8, 7),
        Vector3.new(8, 12.8, 8),
        Vector3.new(8, 12.8, -8),
    }) do
        local lamp = part("CeilingLight_" .. index,
            Vector3.new(2, 0.35, 2),
            offset,
            Color3.fromRGB(255, 225, 170),
            Enum.Material.Neon
        )
        local light = Instance.new("PointLight")
        light.Color = Color3.fromRGB(255, 220, 170)
        light.Brightness = 1.2
        light.Range = 18
        light.Parent = lamp
    end

    -- Owner sign on the front facade.
    local sign = part(
        "OwnerSign",
        Vector3.new(18, 3, 0.5),
        Vector3.new(0, 9, -depth / 2 - 0.6),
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