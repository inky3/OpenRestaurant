
-- A picture of any model, filling the frame. The frame owns the model from now on.
local FIELD_OF_VIEW = 25
local DIRECTION = Vector3.new(0.5, 0.65, -1).Unit -- from the model to the camera; fronts face -Z

return function(parent, model, size, position)
    local frame = Instance.new("ViewportFrame")
    frame.Name = "Photo"
    frame.Size = size
    frame.Position = position
    frame.BackgroundTransparency = 1
    frame.Ambient = Color3.fromRGB(190, 190, 190)
    frame.LightColor = Color3.fromRGB(255, 250, 240)
    frame.LightDirection = Vector3.new(0.6, -1, 0.8)

    local box, extents = model:GetBoundingBox()
    local distance = extents.Magnitude / 2 / math.sin(math.rad(FIELD_OF_VIEW / 2)) * 0.9

    local camera = Instance.new("Camera")
    camera.FieldOfView = FIELD_OF_VIEW
    camera.CFrame = CFrame.lookAt(box.Position + DIRECTION * distance, box.Position)
    camera.Parent = frame

    model.Parent = frame
    frame.CurrentCamera = camera
    frame.Parent = parent

    return frame
end
