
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

function RestaurantService:CreateRestaurant(player, plot, playerProfile)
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
        RestaurantProfileService:CreateRestaurant(player, plot, playerProfile)

    local restaurantId = restaurantProfile.Identity.RestaurantId
    local restaurantName = restaurantProfile.Identity.Name

    local model = Instance.new("Model")
    model.Name = "Restaurant_" .. player.UserId
    model:SetAttribute("OwnerUserId", player.UserId)
    model:SetAttribute("RestaurantId", restaurantId)
    model:SetAttribute("RestaurantName", restaurantName)
    model:SetAttribute("Center", plot.Position)
    model:SetAttribute("IsOpen", false)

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

    -- Front facade: broad entrance with two window bays cut into the wall.
    for _, x in ipairs({-15.5, 15.5}) do
        part("FrontWallSill", Vector3.new(11, 1.4, wallThickness),
            Vector3.new(x, 2.2, -depth / 2), wallColor)
        part("FrontWallTop", Vector3.new(11, 4.4, wallThickness),
            Vector3.new(x, 10.3, -depth / 2), wallColor)
        for _, side in ipairs({-1, 1}) do
            part("FrontWallPier", Vector3.new(1.25, 5.2, wallThickness),
                Vector3.new(x + side * 4.875, 5.5, -depth / 2), wallColor)
        end
    end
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

    -- Architectural finish: warm timber skirting, wall rails and ceiling beams.
    part("BackWallSkirting", Vector3.new(width - 2, 0.55, 0.35),
        Vector3.new(0, 2.0, depth / 2 - 0.65), darkWood, Enum.Material.Wood)
    part("LeftWallSkirting", Vector3.new(0.35, 0.55, depth - 2),
        Vector3.new(-width / 2 + 0.65, 2.0, 0), darkWood, Enum.Material.Wood)
    part("RightWallSkirting", Vector3.new(0.35, 0.55, depth - 2),
        Vector3.new(width / 2 - 0.65, 2.0, 0), darkWood, Enum.Material.Wood)

    for index, x in ipairs({-15, -5, 5, 15}) do
        part("CeilingBeam_" .. index, Vector3.new(0.45, 0.55, depth),
            Vector3.new(x, 13.1, 0), darkWood, Enum.Material.Wood)
    end

    -- Front glazing and timber mullions create a storefront rather than blank wall slabs.
    for sideIndex, x in ipairs({-15.5, 15.5}) do
        local pane = part("StorefrontGlass_" .. sideIndex, Vector3.new(8.5, 5.2, 0.18),
            Vector3.new(x, 5.5, -depth / 2), glass, Enum.Material.Glass)
        pane.Transparency = 0.6
        for _, frameX in ipairs({x - 4.4, x, x + 4.4}) do
            part("WindowFrameVertical", Vector3.new(0.22, 5.6, 0.3),
                Vector3.new(frameX, 5.5, -depth / 2 - 0.45), darkWood, Enum.Material.Wood)
        end
        part("WindowFrameTop", Vector3.new(8.9, 0.25, 0.3),
            Vector3.new(x, 8.3, -depth / 2 - 0.45), darkWood, Enum.Material.Wood)
        part("WindowFrameBottom", Vector3.new(8.9, 0.25, 0.3),
            Vector3.new(x, 2.7, -depth / 2 - 0.45), darkWood, Enum.Material.Wood)
    end

    -- Interior partition with a wide service opening between kitchen and dining.
    part("KitchenPartitionLeft", Vector3.new(1, 8, 5.5),
        Vector3.new(-2, 5.5, 5.25), wallColor)
    part("KitchenPartitionRight", Vector3.new(1, 8, 1.5),
        Vector3.new(-2, 5.5, 15.75), wallColor)
    part("KitchenPassHeader", Vector3.new(1, 2, 7),
        Vector3.new(-2, 10.5, 11.5), darkWood, Enum.Material.Wood)

    -- Kitchen: work counters on both sides of the stove, prep surface and sink.
    part("KitchenBackCounter", Vector3.new(11.3, 2, 3),
        Vector3.new(-7.65, 2.8, 14), darkWood, Enum.Material.Wood)
    part("KitchenCornerCounter", Vector3.new(3.8, 2, 3),
        Vector3.new(-18.6, 2.8, 14), darkWood, Enum.Material.Wood)
    part("PrepCounter", Vector3.new(9, 2, 3),
        Vector3.new(-12, 2.8, 6), wood, Enum.Material.Wood)

    part("PrepBoard", Vector3.new(4, 0.25, 2),
        Vector3.new(-12, 3.95, 6), Color3.fromRGB(205, 177, 130), Enum.Material.Wood)
    part("KitchenSink", Vector3.new(2.5, 0.35, 2),
        Vector3.new(-5, 3.95, 14), metal, Enum.Material.Metal)

    part("PlateStack", Vector3.new(1.6, 0.6, 1.6),
        Vector3.new(-9, 4.1, 14), Color3.fromRGB(245, 245, 240))

    -- Storage and dishwashing stations at the rear-left.
    part("StorageShelving", Vector3.new(1, 7, 4.5),
        Vector3.new(-19.9, 5.5, 5.25), darkWood, Enum.Material.Wood)
    part("DishwashingCounter", Vector3.new(5, 2, 2.5),
        Vector3.new(-5, 2.8, 1), metal, Enum.Material.Metal)
    part("Dishwasher", Vector3.new(3, 3, 2.5),
        Vector3.new(-8, 3.3, 1), Color3.fromRGB(130, 140, 143), Enum.Material.Metal)

    -- Imported furniture templates. These replace the old procedural placeholders.
    local ServerStorage = game:GetService("ServerStorage")
    local templates = ServerStorage:WaitForChild("Templates")

    local function placeTemplate(
        templateName,
        instanceName,
        targetPosition,
        yawDegrees,
        scale,
        tint,
        material
    )
        local template = templates:FindFirstChild(templateName, true)
        if not template then
            warn("[RestaurantService] Missing furniture template:", templateName)
            return nil
        end

        local clone = template:Clone()

        -- Free models can bring scripts along. Only their looks are wanted.
        for _, descendant in ipairs(clone:GetDescendants()) do
            if descendant:IsA("LuaSourceContainer") then
                descendant:Destroy()
            end
        end

        clone.Name = instanceName
        clone.Parent = model

        if scale and clone:IsA("Model") then
            clone:ScaleTo(scale)
        end

        -- Imported GLB assets may arrive without embedded texture maps.
        -- Apply the project's furniture palette consistently to their mesh parts.
        for _, descendant in ipairs(clone:GetDescendants()) do
            if descendant:IsA("BasePart") then
                descendant.Anchored = true
                descendant.CanTouch = true
                descendant.CanQuery = true

                -- Keep authored texture maps when present. Some imported meshes have
                -- no texture at all, so give those meshes the furniture palette instead.
                if tint then
                    local hasSurfaceAppearance = descendant:FindFirstChildOfClass("SurfaceAppearance") ~= nil
                    local hasTexture = descendant:IsA("MeshPart") and descendant.TextureID ~= ""
                    if not hasSurfaceAppearance and not hasTexture then
                        descendant.Color = tint
                        descendant.Material = material or Enum.Material.SmoothPlastic
                    end
                end
            end
        end

        local boxCFrame, boxSize = clone:GetBoundingBox()
        local rotation = CFrame.Angles(0, math.rad(yawDegrees or 0), 0)
        local targetBoxCFrame = CFrame.new(
            targetPosition.X,
            targetPosition.Y + boxSize.Y / 2,
            targetPosition.Z
        ) * rotation

        local pivot = clone:GetPivot()
        local boxOffset = pivot:PointToObjectSpace(boxCFrame.Position)
        clone:PivotTo(targetBoxCFrame * CFrame.new(-boxOffset))

        return clone, boxSize
    end

    local function addChairSeat(chairModel, seatName)
        local boxCFrame, boxSize = chairModel:GetBoundingBox()
        local seat = Instance.new("Seat")
        seat.Name = seatName
        seat.Size = Vector3.new(
            math.max(1.4, boxSize.X * 0.78),
            0.35,
            math.max(1.4, boxSize.Z * 0.78)
        )

        -- Place the seat at a realistic sitting height above the floor.
        local _, chairYaw, _ = chairModel:GetPivot():ToOrientation()
        local seatHeight = math.clamp(boxSize.Y * 0.34, 1.05, 1.4)
        seat.CFrame = CFrame.new(
            boxCFrame.Position.X,
            center.Y + 1.5 + seatHeight,
            boxCFrame.Position.Z
        ) * CFrame.Angles(0, chairYaw, 0)
        seat.Transparency = 1
        seat.Anchored = true
        seat.CanCollide = false
        seat.CanTouch = true
        seat:SetAttribute("CustomerSeat", true)
        seat.Parent = chairModel
    end

    local floorY = center.Y + 1.5

    -- Kitchen appliances from KitchenModels.rbxm.
    local fridge = placeTemplate(
        "Fridge", "Fridge", center + Vector3.new(-19.05, 1.5, 9.8), 0
    )
    local stove = placeTemplate(
        "stove", "Stove", center + Vector3.new(-15, 1.5, 14.6), 0, 0.8
    )
    placeTemplate(
        "Frying Pan", "FryingPan", center + Vector3.new(-15.7, 4.5, 13.9), 0, 0.45
    )
    placeTemplate(
        "ZOFLR Rice Cooker XL", "RiceCooker", center + Vector3.new(-11.8, 3.8, 14.2), 180, 0.8
    )

    -- KitchenService puts its prompts on these. They sit inside the appliance, so
    -- the client can highlight the whole model.
    local function addStation(appliance, name, offset)
        local station = part(name, Vector3.new(1, 1, 1), offset, wood)
        station.Transparency = 1
        station.CanCollide = false
        station.Parent = appliance or model
    end

    addStation(fridge, "FridgeStation", Vector3.new(-18, 5, 9.8))
    addStation(stove, "StoveStation", Vector3.new(-15, 4.5, 14))

    -- Imported furniture, scaled to Roblox avatar proportions and grounded on the floor.
    local walnut = Color3.fromRGB(104, 67, 47)
    local upholstery = Color3.fromRGB(216, 203, 179)
    local boothGreen = Color3.fromRGB(40, 83, 66)
    local metalColor = Color3.fromRGB(37, 40, 43)

    -- One table with its chairs is 11 studs wide. Customers walk along x = 3 and z = -3
    -- (see CustomerService), so keep those two lanes clear.
    local diningTablePositions = {
        center + Vector3.new(12, floorY - center.Y, 2),
        center + Vector3.new(12, floorY - center.Y, -8),
        center + Vector3.new(-11, floorY - center.Y, -8),
    }

    for index, position in ipairs(diningTablePositions) do
        local tableModel, tableSize = placeTemplate(
            "DiningTable",
            "DiningTable_" .. index,
            position,
            0,
            1.55,
            walnut,
            Enum.Material.Wood
        )

        if tableModel and tableSize then
            local halfWidth = math.max(tableSize.X / 2, 2.2)
            local chairGap = 1.0

            local leftChair = placeTemplate(
                "DiningChair",
                "DiningChair_" .. index .. "_Left",
                position + Vector3.new(-halfWidth - chairGap, 0, 0),
                -90,
                1.9,
                upholstery,
                Enum.Material.Fabric
            )

            local rightChair = placeTemplate(
                "DiningChair",
                "DiningChair_" .. index .. "_Right",
                position + Vector3.new(halfWidth + chairGap, 0, 0),
                90,
                1.9,
                upholstery,
                Enum.Material.Fabric
            )

            if leftChair then
                addChairSeat(leftChair, "SitSeat")
            end
            if rightChair then
                addChairSeat(rightChair, "SitSeat")
            end
        end
    end

    -- Booths along the rear wall, kept clear of the table seating lane.
    placeTemplate(
        "BootBench",
        "BoothBench_Left",
        center + Vector3.new(7, floorY - center.Y, 13),
        180,
        1.55,
        boothGreen,
        Enum.Material.Fabric
    )
    placeTemplate(
        "BootBench",
        "BoothBench_Right",
        center + Vector3.new(17, floorY - center.Y, 13),
        180,
        1.55,
        boothGreen,
        Enum.Material.Fabric
    )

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
        Vector3.new(12, 1.8, 0.35),
        Vector3.new(0, 9.4, -depth / 2 - 0.35),
        darkWood,
        Enum.Material.Wood
    )

    local gui = Instance.new("SurfaceGui")
    gui.Name = "OwnerSignGui"
    gui.Face = Enum.NormalId.Front
    gui.CanvasSize = Vector2.new(1200, 180)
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
    textConstraint.MinTextSize = 18
    textConstraint.MaxTextSize = 48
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