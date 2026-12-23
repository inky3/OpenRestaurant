
-- What food looks like in the hands, on a station and in the recipe book.
local IngredientCatalog = require(script.Parent.IngredientCatalog)
local LayoutRules = require(script.Parent.LayoutRules)
local PartModels = require(script.Parent.PartModels)

local DishModel = {}

local RAW_TINT = Color3.fromRGB(244, 176, 170)
local DULL_TINT = Color3.fromRGB(96, 80, 62)
local LEAF = Color3.fromRGB(70, 160, 70)
local GOLD = Color3.fromRGB(255, 196, 0)
local BURNT_TINT = Color3.fromRGB(25, 20, 18)
local SOUP = Color3.fromRGB(214, 158, 82)
local SPICY_SOUP = Color3.fromRGB(206, 82, 36)
local FRIED_RICE = Color3.fromRGB(236, 196, 116)
local WATER = Color3.fromRGB(176, 216, 238)
local BOTTOM = -0.1 -- of a plate, below the hand

-- { color, how strong it is }
local LIQUIDS = {
    milk = { Color3.fromRGB(250, 248, 242), 0.4 },
    tea = { Color3.fromRGB(206, 104, 40), 1 },
    coffee = { Color3.fromRGB(104, 62, 40), 1 },
    chocolate = { Color3.fromRGB(88, 50, 36), 1 },
    strawberry = { Color3.fromRGB(240, 96, 120), 1 },
}

-- Food looks raw, cooked or burnt. Greens and the like look the same raw.
local RAW_MEAT = { beef = true, chicken = true, pork = true, shrimp = true }

local function getColor(item, color)
    if RAW_MEAT[item.Id] and item.Heat < 1 then
        return color:Lerp(RAW_TINT, 0.6 * (1 - item.Heat))
    end

    return color:Lerp(BURNT_TINT, math.clamp((item.Heat - 2) / 1, 0, 1) * 0.9)
end

-- item: whose heat colors the model, or nil
local function addModel(attach, model, place, scale, item)
    model.WorldPivot = CFrame.new()
    model:ScaleTo(scale)

    for _, part in ipairs(model:GetChildren()) do
        part.Color = item and getColor(item, part.Color) or part.Color
        attach(part, place * part.CFrame)
    end
end

-- Calls attach(part, offset) for every part of the item. Chopped food is several
-- small pieces, whole food is one big one. canBeRaw: untouched food looks like it does
-- in the fridge.
local function addItem(attach, item, spot, pieces, canBeRaw)
    pieces = pieces or (item.Chopped and 3 or 1)

    local isRaw = canBeRaw and pieces == 1 and not item.Chopped and item.Heat == 0

    for index = 1, pieces do
        local model = (isRaw and PartModels.Raw or PartModels.Food)[item.Id]()
        local angle = index * 2 * math.pi / pieces
        local radius = pieces > 1 and 0.3 or 0
        local place = spot * CFrame.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
            * CFrame.Angles(0, angle, 0)

        addModel(attach, model, place, isRaw and 0.8 or pieces > 1 and 0.65 or 1.15, not isRaw and item)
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
    local spot = container == "Glass" and CFrame.new(-0.3, 1.55, 0) or container == "Cup" and CFrame.new(0, 0.98, 0)
        or container == "Bowl" and CFrame.new(0, 0.78, 0) or CFrame.new(0.72, 0.16, -0.62)

    for index = 1, 4 do
        local leaf = Instance.new("Part")
        leaf.Size = Vector3.new(0.12, 0.04, 0.26)
        leaf.Color = LEAF
        leaf.Material = Enum.Material.SmoothPlastic
        attach(leaf, spot * CFrame.Angles(0, index * 1.6, 0) * CFrame.Angles(0.5, 0, 0) * CFrame.new(0, 0, -0.13))
    end

    if not isPerfect then
        return
    end

    local width = container == "Glass" and 1.4 or container == "Cup" and 2.1 or container == "Bowl" and 1.7 or 2.6
    local rim = Instance.new("Part")
    rim.Shape = Enum.PartType.Cylinder
    rim.Size = Vector3.new(0.05, width, width)
    rim.Color = GOLD
    rim.Material = Enum.Material.Metal
    attach(rim, CFrame.new(0, BOTTOM, 0) * CFrame.Angles(0, 0, math.rad(90)))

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

-- Something flat and round, like the surface of a soup
local function addLiquid(attach, color, width, height, top)
    local liquid = Instance.new("Part")
    liquid.Shape = Enum.PartType.Cylinder
    liquid.Size = Vector3.new(height, width, width)
    liquid.Color = color
    liquid.Material = Enum.Material.SmoothPlastic
    attach(liquid, CFrame.new(0, top - height / 2, 0) * CFrame.Angles(0, 0, math.rad(90)))
end

local function addDrink(attach, items, container)
    local color, total = nil, 0

    -- All the drinks mixed. Water only counts when there is nothing else.
    for _, item in ipairs(items) do
        local liquid = LIQUIDS[item.Id]

        if liquid then
            total += liquid[2]
            color = color and color:Lerp(getColor(item, liquid[1]), liquid[2] / total) or getColor(item, liquid[1])
        end
    end

    if container == "Cup" then
        addLiquid(attach, color or WATER, 1, 0.1, BOTTOM + 1.04)
        return
    end

    addLiquid(attach, color or WATER, 0.98, 1.15, BOTTOM + 1.2)

    for _, item in ipairs(items) do
        if item.Id == "ice" then
            addModel(attach, PartModels.Food.ice(), CFrame.new(-0.08, BOTTOM + 1.08, 0), 1.05)
        elseif item.Id == "lime" or item.Id == "strawberry" then -- on the rim
            addModel(attach, PartModels.Food[item.Id](), CFrame.new(-0.5, BOTTOM + 1.55, -0.1)
                * CFrame.Angles(math.rad(item.Id == "lime" and 90 or 0), 0, 0), 0.9, item)
        end
    end
end

local function addFood(attach, items, container)
    local floor = BOTTOM + (container == "Bowl" and 0.52 or 0.1)
    local has = {}

    for _, item in ipairs(items) do
        has[item.Id] = item
    end

    if container == "Bowl" then
        addLiquid(attach, getColor(items[1], has.chili and SPICY_SOUP or SOUP), 2, 0.1, floor + 0.04)
    end

    -- The biggest part goes in the middle. Milk and eggs disappear in pancakes.
    local isPancakes = has.flour and has.milk and container == "Plate"
    local base = has.rice or has.noodle or container == "Plate" and has.flour or has.cake
    local top, radius, height = 0, 0.68, 0 -- of the middle, and where the rest lies

    if base == nil then
        radius = 0.45
    elseif base == has.cake then
        addModel(attach, PartModels.Food.cake(), CFrame.new(0, floor, 0) * CFrame.Angles(0, 0.5, 0), 1.7, base)
        radius = 0.8
    elseif base == has.rice then
        local rice = PartModels.Served.rice()

        for _, part in ipairs(has.egg and #items > 2 and rice:GetChildren() or {}) do
            part.Color = part.Color:Lerp(FRIED_RICE, 0.7)
        end

        addModel(attach, rice, CFrame.new(0, floor, 0), 1, base)
        top = 0.48
    elseif base == has.noodle then
        addModel(attach, PartModels.Served.noodle(), CFrame.new(0, floor, 0), 1.15, base)
        top, radius, height = 0.3, 0.55, 0.26
    else
        addModel(attach, PartModels.Served[isPancakes and "pancakes" or "toast"](), CFrame.new(0, floor, 0), 1, base)
        top = isPancakes and 0.5 or 0.18
        radius, height = 0.38, top
    end

    local rest = {}

    for _, item in ipairs(items) do
        if item.Id == "egg" and base and container == "Plate" then
            if not isPancakes then
                addModel(attach, PartModels.Food.egg(), CFrame.new(0, floor + top, 0), 1.1, item)
            end
        elseif item ~= base and not (item.Id == "milk" and isPancakes) then
            table.insert(rest, item)
        end
    end

    for index, item in ipairs(rest) do
        local angle = index * 2 * math.pi / #rest + 0.6
        local distance = #rest == 1 and not base and 0 or radius
        local spot = CFrame.new(math.cos(angle) * distance, floor + height, math.sin(angle) * distance)
        local model = item.Id == "egg" and container == "Bowl" and "boiledEgg" or item.Id == "chicken" and "chicken"

        if model then
            addModel(attach, PartModels.Served[model](), spot * CFrame.Angles(0, -angle, 0), 0.95, item)
        else
            addItem(attach, item, spot)
        end
    end
end

-- Something to hold: container is "Tray", "Plate", "Bowl", "Glass" or "Cup".
-- grade is the name of one of SkillCheck.GRADES, or nil.
function DishModel.CreateTool(name, items, container, grade, isDirty)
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

    if container == "Tray" then
        local base = Instance.new("Part")
        base.Size = Vector3.new(2.6, 0.2, 2)
        base.Color = Color3.fromRGB(143, 96, 58)
        base.Material = Enum.Material.Wood
        attach(base, CFrame.new())

        for index, item in ipairs(items) do
            addItem(attach, item, getSpot(index, #items, 0.1, 0.8), nil, true)
        end

        return tool
    end

    addModel(attach, PartModels.Dishware[container](), CFrame.new(0, BOTTOM, 0), 1)

    if isDirty then
        addModel(attach, PartModels.Dishware["Dirty" .. container](), CFrame.new(0, BOTTOM, 0), 1)
        return tool
    end

    local add = (container == "Glass" or container == "Cup") and addDrink or addFood

    add(function(part, offset)
        part.Color = grade == "POOR" and part.Color:Lerp(DULL_TINT, 0.5) or part.Color
        attach(part, offset)
    end, items, container)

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
    local tool = DishModel.CreateTool("Dish", items, DishModel.GetContainer(items), grade, isDirty)
    local model = Instance.new("Model")
    model.Name = "Dish"

    for _, part in ipairs(tool:GetChildren()) do
        local place = part.CFrame -- new tools are at the origin

        part.Anchored = true
        part.CanQuery = false
        part.Size = part.Size * scale
        part.CFrame = cframe * (place - place.Position + place.Position * scale)
        part.Parent = model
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
    local isDrink, isCold = true, false

    for _, item in ipairs(items) do
        isCold = isCold or item.Id == "ice"
        isDrink = isDrink and IngredientCatalog.Get(item.Id).Drink == true
    end

    return isDrink and (isCold and "Glass" or "Cup") or items[1].Method == "Boil" and "Bowl" or "Plate"
end

return DishModel
