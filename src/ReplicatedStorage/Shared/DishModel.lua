
-- What food looks like in the hands, on a station and in the recipe book.
local IngredientCatalog = require(script.Parent.IngredientCatalog)
local LayoutRules = require(script.Parent.LayoutRules)
local PartModels = require(script.Parent.PartModels)

local DishModel = {}

local RAW_TINT = Color3.fromRGB(244, 176, 170)
local DULL_TINT = Color3.fromRGB(96, 80, 62)
local LEAF = Color3.fromRGB(70, 160, 70)
local GOLD = Color3.fromRGB(255, 196, 0)
local CRUMBS = 6
local BURNT_TINT = Color3.fromRGB(25, 20, 18)

-- Food looks raw, cooked or burnt. Greens and the like look the same raw.
local RAW_MEAT = { beef = true, chicken = true, pork = true, shrimp = true }

local function getColor(item, color)
    if RAW_MEAT[item.Id] and item.Heat < 1 then
        return color:Lerp(RAW_TINT, 0.6 * (1 - item.Heat))
    end

    return color:Lerp(BURNT_TINT, math.clamp((item.Heat - 2) / 1, 0, 1) * 0.9)
end

-- Calls attach(part, offset) for every part of the item. Chopped food is several
-- small pieces, whole food is one big one. canBeRaw: untouched food looks like it does
-- in the fridge.
local function addItem(attach, item, spot, pieces, canBeRaw)
    pieces = pieces or (item.Chopped and 3 or 1)

    local isRaw = canBeRaw and pieces == 1 and not item.Chopped and item.Heat == 0

    for index = 1, pieces do
        local model = (isRaw and PartModels.Raw or PartModels.Food)[item.Id]()
        model.WorldPivot = CFrame.new()
        model:ScaleTo(isRaw and 0.8 or pieces > 1 and 0.65 or 1.15)

        local angle = index * 2 * math.pi / pieces
        local radius = pieces > 1 and 0.3 or 0
        local place = spot * CFrame.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
            * CFrame.Angles(0, angle, 0)

        for _, part in ipairs(model:GetChildren()) do
            part.Color = isRaw and part.Color or getColor(item, part.Color)
            attach(part, place * part.CFrame)
        end
    end
end

-- Spreads any number of items in a spiral.
local function getSpot(index, count, height, radius)
    local angle = index * 2.4
    local distance = radius * math.sqrt((index - 1) / count)

    return CFrame.new(math.cos(angle) * distance, height + (index % 3) * 0.06, math.sin(angle) * distance)
end

-- What makes a well cooked dish look better: a garnish, and gold when it is perfect.
local function decorate(attach, container, isPerfect)
    local top = container == "Glass" and 1.45 or container == "Bowl" and 0.75 or 0.5

    for index = 1, 3 do
        local leaf = Instance.new("Part")
        leaf.Size = Vector3.new(0.16, 0.05, 0.42)
        leaf.Color = LEAF
        leaf.Material = Enum.Material.SmoothPlastic
        attach(leaf, CFrame.new(0, top, 0) * CFrame.Angles(0, index * 2.1, 0) * CFrame.Angles(0.5, 0, 0) * CFrame.new(0, 0, -0.2))
    end

    if not isPerfect then
        return
    end

    local width = container == "Glass" and 1.3 or 2.6
    local rim = Instance.new("Part")
    rim.Shape = Enum.PartType.Cylinder
    rim.Size = Vector3.new(0.1, width, width)
    rim.Color = GOLD
    rim.Material = Enum.Material.Metal
    attach(rim, CFrame.new(0, container == "Glass" and -0.1 or 0, 0) * CFrame.Angles(0, 0, math.rad(90)))

    local sparkles = Instance.new("ParticleEmitter")
    sparkles.Name = "Sparkles"
    sparkles.Color = ColorSequence.new(GOLD)
    sparkles.LightEmission = 1
    sparkles.Rate = 10
    sparkles.Lifetime = NumberRange.new(0.5, 0.9)
    sparkles.Speed = NumberRange.new(1, 2)
    sparkles.SpreadAngle = Vector2.new(60, 60)
    sparkles.Size = NumberSequence.new(0.2)
    sparkles.Parent = rim
end

-- Something to hold: container is "Tray", "Plate", "Bowl" or "Glass".
-- grade is the name of one of SkillCheck.GRADES, or nil.
function DishModel.CreateTool(name, items, container, grade)
    local tool = Instance.new("Tool")
    tool.Name = name
    tool.CanBeDropped = false

    local handle = Instance.new("Part")
    handle.Name = "Handle"
    handle.Size = Vector3.new(0.4, 0.2, 0.4)
    handle.CFrame = CFrame.new()
    handle.Transparency = 1
    handle.CanCollide = false
    handle.Massless = true
    handle.Parent = tool

    local function attach(part, offset)
        part.Anchored = false
        part.CanCollide = false
        part.Massless = true
        part.CFrame = handle.CFrame * offset

        local weld = Instance.new("WeldConstraint")
        weld.Part0 = handle
        weld.Part1 = part
        weld.Parent = part

        part.Parent = tool
    end

    local height = container == "Bowl" and 0.7 or 0.2
    local base = Instance.new("Part")
    base.Material = Enum.Material.SmoothPlastic
    base.Color = Color3.fromRGB(245, 245, 240)

    if container == "Tray" then
        base.Size = Vector3.new(2.6, height, 2)
        base.Color = Color3.fromRGB(143, 96, 58)
        base.Material = Enum.Material.Wood
        attach(base, CFrame.new())
    elseif container == "Glass" then
        base.Shape = Enum.PartType.Cylinder
        base.Size = Vector3.new(1.6, 1.1, 1.1)
        base.Color = Color3.fromRGB(210, 232, 240)
        base.Material = Enum.Material.Glass
        base.Transparency = 0.65
        attach(base, CFrame.new(0, 0.7, 0) * CFrame.Angles(0, 0, math.rad(90)))
    else
        base.Shape = Enum.PartType.Cylinder
        base.Size = Vector3.new(height, 2.4, 2.4)
        attach(base, CFrame.Angles(0, 0, math.rad(90)))
    end

    for index, item in ipairs(items) do
        local spot = container == "Glass" and CFrame.new(0, 0.05 + index * 0.33, 0)
            or getSpot(index, #items, height / 2, 0.8)

        addItem(function(part, offset)
            part.Color = grade == "POOR" and part.Color:Lerp(DULL_TINT, 0.5) or part.Color
            attach(part, offset)
        end, item, spot, container == "Glass" and 1 or nil, container == "Tray")
    end

    if grade == "GOOD" or grade == "PERFECT" then
        decorate(attach, container, grade == "PERFECT")
    end

    return tool
end

-- Shows food lying on a station. offset is from the station part.
function DishModel.ShowOn(station, items, offset, pieces)
    local old = station:FindFirstChild("Food")

    if old then
        old:Destroy()
    end

    local folder = Instance.new("Folder")
    folder.Name = "Food"

    local function attach(part, place)
        part.Anchored = true
        part.CanCollide = false
        part.CanQuery = false

        -- The counters are enlarged, so the food on them is too.
        part.Size = part.Size * LayoutRules.SCALE
        part.CFrame = station.CFrame * offset
            * (place - place.Position + place.Position * LayoutRules.SCALE)
        part.Parent = folder
    end

    for index, item in ipairs(items) do
        addItem(attach, item, getSpot(index, #items, 0, 0.4), pieces, true)
    end

    folder.Parent = station
end

-- A plate, bowl or glass that stands somewhere. Empty and dirty after the meal.
function DishModel.PutDown(parent, items, grade, cframe, scale, isDirty)
    local container = DishModel.GetContainer(items)
    local tool = DishModel.CreateTool("Dish", isDirty and {} or items, container, not isDirty and grade or nil)
    local model = Instance.new("Model")
    model.Name = "Dish"

    for _, part in ipairs(tool:GetChildren()) do
        local place = part.CFrame -- new tools are at the origin

        part.Anchored = true
        part.CanQuery = false
        part.Size = part.Size * scale
        part.CFrame = cframe * (place - place.Position + place.Position * scale)
        part.Color = isDirty and part.Color:Lerp(DULL_TINT, 0.25) or part.Color
        part.Parent = model
    end

    for index = 1, isDirty and CRUMBS or 0 do
        local crumb = Instance.new("Part")
        crumb.Size = Vector3.new(0.22, 0.08, 0.18) * scale
        crumb.Color = DULL_TINT
        crumb.Material = Enum.Material.SmoothPlastic
        crumb.Anchored = true
        crumb.CanCollide = false
        crumb.CanQuery = false
        crumb.CFrame = cframe * CFrame.Angles(0, index * 2.4, 0) * CFrame.new(0, 0.14 * scale, index * 0.13 * scale)
        crumb.Parent = model
    end

    tool:Destroy()
    model.Parent = parent

    return model
end

-- The food of a dish the way a chef makes it
function DishModel.GetChefItems(recipe, isBurnt)
    local items = {}

    for _, wanted in ipairs(recipe.Ingredients) do
        table.insert(items, {
            Id = wanted.IngredientId,
            Quantity = wanted.Quantity,
            Chopped = true,
            Heat = recipe.Method == "Fresh" and 0 or isBurnt and 3 or 1,
            Method = recipe.Method,
        })
    end

    return items
end

function DishModel.GetContainer(items)
    local isDrink = true

    for _, item in ipairs(items) do
        isDrink = isDrink and IngredientCatalog.Get(item.Id).Drink == true
    end

    return isDrink and "Glass" or items[1].Method == "Boil" and "Bowl" or "Plate"
end

return DishModel
