-- Makes a window smaller on a small screen, like a phone, so that everything in it still
-- fits. Call it once, after the size and the position are set. A size in parts of the screen
-- stays the same part of the screen.
local FULL_WIDTH, FULL_HEIGHT = 760, 640 -- from this size on nothing gets smaller
local SMALLEST = 0.75 -- text below this cannot be read

return function(object)
    local camera = workspace.CurrentCamera
    local size, position = object.Size, object.Position
    local uiScale = Instance.new("UIScale")
    uiScale.Parent = object

    local function update()
        local screen = camera.ViewportSize
        local scale = math.clamp(math.min(screen.X / FULL_WIDTH, screen.Y / FULL_HEIGHT), SMALLEST, 1)

        uiScale.Scale = scale
        object.Size = UDim2.new(size.X.Scale / scale, size.X.Offset, size.Y.Scale / scale, size.Y.Offset)
        object.Position = UDim2.new(
            position.X.Scale, position.X.Offset * scale, position.Y.Scale, position.Y.Offset * scale
        )
    end

    camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
    update()
end
