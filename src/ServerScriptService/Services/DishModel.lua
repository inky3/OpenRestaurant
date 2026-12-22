
local PartModels = require(script.Parent.PartModels)

local DishModel = {}

-- A plate of food as a Tool, so players and chefs can hold it.
function DishModel.Create(recipe, quality)
    local tool = Instance.new("Tool")
    tool.Name = recipe.Name
    tool.CanBeDropped = false

    local handle = Instance.new("Part")
    handle.Name = "Handle"
    handle.Size = Vector3.new(0.4, 0.2, 0.4)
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

    -- Boiled dishes come in a bowl, everything else on a flat plate.
    local height = recipe.Method == "Boil" and 0.7 or 0.2

    local dish = Instance.new("Part")
    dish.Shape = Enum.PartType.Cylinder
    dish.Size = Vector3.new(height, 2.4, 2.4)
    dish.Color = Color3.fromRGB(245, 245, 240)
    dish.Material = Enum.Material.SmoothPlastic
    attach(dish, CFrame.Angles(0, 0, math.rad(90)))

    -- Badly cooked food looks burnt.
    local burnt = (1 - quality) * 0.85
    local portions = {}

    for _, item in ipairs(recipe.Ingredients) do
        for _ = 1, math.min(item.Quantity, 3) do
            table.insert(portions, item.IngredientId)
        end
    end

    for index, id in ipairs(portions) do
        -- A spiral, so any number of portions spreads over the plate.
        local angle = index * 2.4
        local radius = 0.75 * math.sqrt((index - 1) / #portions)
        local spot = CFrame.new(
            math.cos(angle) * radius,
            height / 2 + (index % 3) * 0.06,
            math.sin(angle) * radius
        ) * CFrame.Angles(0, angle, 0)

        for _, piece in ipairs(PartModels.Food[id]():GetChildren()) do
            piece.Color = piece.Color:Lerp(Color3.fromRGB(25, 20, 18), burnt)
            attach(piece, spot * piece.CFrame)
        end
    end

    return tool
end

return DishModel
