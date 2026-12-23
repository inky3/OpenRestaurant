
-- A live picture of an ingredient, made from the same model the player will hold.
local PartModels = require(script.Parent.PartModels)

return function(parent, ingredientId, size, position)
    local frame = Instance.new("ViewportFrame")
    frame.Name = "Picture"
    frame.Size = size
    frame.Position = position
    frame.BackgroundTransparency = 1
    frame.Ambient = Color3.fromRGB(190, 190, 190)
    frame.LightColor = Color3.fromRGB(255, 250, 240)
    frame.LightDirection = Vector3.new(0.6, -1, 0.8)

    local model = PartModels.Raw[ingredientId]()
    model.Parent = frame

    local camera = Instance.new("Camera")
    camera.FieldOfView = 25
    camera.CFrame = CFrame.lookAt(Vector3.new(1.3, 1.7, -2.6), Vector3.new(0, 0.38, 0))
    camera.Parent = frame

    frame.CurrentCamera = camera
    frame.Parent = parent

    return frame
end
