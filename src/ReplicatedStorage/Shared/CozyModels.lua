
-- The smooth models. They are meshes, so they have to be imported once in Studio:
-- CozyModels.fbx becomes a model with that name. Without it the game shows the models
-- that PartModels builds from blocks. CozyData has the size and place of every mesh.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CozyData = require(script.Parent.CozyData)

local CozyModels = {}

local NAME = "CozyModels"

-- People walk through these.
local OPEN = { Furniture_FlowerArch = true, Furniture_Torii = true, Furniture_Parasol = true, Furniture_PaperUmbrella = true }

local meshes -- [name] = MeshPart
local turn -- how the whole import was turned

-- The importer may turn everything. Three small markers in the file show how.
local function getTurn()
    local origin, right, up = meshes.Marker_O, meshes.Marker_X, meshes.Marker_Y

    if not origin or not right or not up then
        return CFrame.new()
    end

    return CFrame.fromMatrix(Vector3.new(0, 0, 0), (right.Position - origin.Position).Unit, (up.Position - origin.Position).Unit)
end

local function load()
    local folder = ReplicatedStorage:FindFirstChild(NAME) or Workspace:FindFirstChild(NAME)

    if not folder then
        return
    end

    -- The importer leaves it in the world.
    if folder.Parent == Workspace then
        folder.Parent = ReplicatedStorage
    end

    meshes = {}

    for _, part in ipairs(folder:GetDescendants()) do
        if part:IsA("MeshPart") then
            meshes[part.Name] = part
        end
    end

    turn = getTurn()
end

function CozyModels.Has(name)
    if not meshes then
        load()
    end

    return meshes ~= nil and meshes[name] ~= nil and CozyData[name] ~= nil
end

local function isSolid(part)
    return part.ClassName == "Part" and part.Transparency == 0
        and part.Material ~= Enum.Material.Glass and part.Material ~= Enum.Material.Neon
end

-- Swaps the plain blocks of a model for its mesh. Glass, lights that glow, seats and parts
-- that move stay. Returns the model.
function CozyModels.Dress(model, name)
    if not CozyModels.Has(name) then
        return model
    end

    local data = CozyData[name]
    local mesh = meshes[name]:Clone()

    -- The importer decides about the scale, so the size comes from the data.
    mesh.Size = mesh.Size * (Vector3.new(data[1], data[2], data[3]).Magnitude / mesh.Size.Magnitude)
    mesh.CFrame = CFrame.new(data[4], data[5], data[6]) * turn:Inverse() * mesh.CFrame.Rotation
    mesh.Color = Color3.new(1, 1, 1) -- the colors are in the mesh
    mesh.Material = Enum.Material.SmoothPlastic
    mesh.Anchored = true
    mesh.CanCollide = not OPEN[name]

    for _, part in ipairs(model:GetChildren()) do
        if isSolid(part) then
            for _, child in ipairs(part:GetChildren()) do
                if not child:IsA("SpecialMesh") then
                    child.Parent = mesh
                end
            end

            part:Destroy()
        end
    end

    mesh.Parent = model

    return model
end

return CozyModels
