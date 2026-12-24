-- How all windows look: colors, texts, buttons, and the frame with the icon tabs, the wallet
-- and the X. Every window uses this, so that they look like one game.
local FitScreen = require(script.Parent.FitScreen)

local Look = {
    FONT = Enum.Font.FredokaOne, -- titles, numbers and buttons
    BODY = Enum.Font.GothamMedium,

    -- The same warm colors as the smooth models: cream, wood, and soft shop-front colors
    WHITE = Color3.fromRGB(255, 253, 246),
    CREAM = Color3.fromRGB(255, 244, 224),
    SAND = Color3.fromRGB(245, 222, 186), -- a button that is off
    LINE = Color3.fromRGB(230, 204, 166),
    INK = Color3.fromRGB(84, 52, 40),
    MUTED = Color3.fromRGB(136, 102, 82),
    WOOD = Color3.fromRGB(168, 112, 74), -- around windows
    GREEN = Color3.fromRGB(98, 152, 78),
    RED = Color3.fromRGB(204, 82, 70),
    ORANGE = Color3.fromRGB(218, 120, 58),
    YELLOW = Color3.fromRGB(255, 210, 112),
    BLUE = Color3.fromRGB(84, 138, 176),
    TEAL = Color3.fromRGB(64, 144, 132),
    PINK = Color3.fromRGB(210, 98, 118),
    PURPLE = Color3.fromRGB(148, 108, 160),
    INDIGO = Color3.fromRGB(196, 92, 72), -- the first page
    GRAY = Color3.fromRGB(138, 118, 106),
}

local EDGE = 5 -- pixels of the darker line under a button
local HEADER = 64
local RAIL = 88
local STRIPES = 20 -- of an awning

function Look.Create(class, properties, parent)
    local object = Instance.new(class)

    for key, value in pairs(properties) do
        object[key] = value
    end

    object.Parent = parent
    return object
end

local create = Look.Create

function Look.Round(object, radius)
    create("UICorner", { CornerRadius = UDim.new(0, radius) }, object)
end

-- A line around it. Without this mode a line in a button goes around the letters.
function Look.Stroke(object, color, thickness)
    return create("UIStroke", { Color = color, Thickness = thickness, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, object)
end

-- A text on the left, in one line. properties can change everything.
function Look.Text(parent, text, size, color, properties)
    local label = create("TextLabel", {
        BackgroundTransparency = 1,
        Text = text,
        TextSize = size,
        TextColor3 = color or Look.INK,
        Font = size >= 16 and Look.FONT or Look.BODY,
        TextXAlignment = Enum.TextXAlignment.Left,
    })

    for key, value in pairs(properties or {}) do
        label[key] = value
    end

    label.Parent = parent
    return label
end

-- A white box with a thin line around it
function Look.Card(parent, properties)
    local card = create("Frame", { BackgroundColor3 = Look.WHITE }, nil)

    for key, value in pairs(properties or {}) do
        card[key] = value
    end

    Look.Round(card, 14)
    Look.Stroke(card, Look.LINE, 2)
    card.Parent = parent
    return card
end

-- The darker line at the bottom that makes a button look thick
function Look.Edge(object, height)
    local from = 1 - EDGE / height
    local shade = Color3.fromRGB(214, 196, 184)

    create("UIGradient", {
        Rotation = 90,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Look.WHITE), ColorSequenceKeypoint.new(from, Look.WHITE),
            ColorSequenceKeypoint.new(from + 0.001, shade), ColorSequenceKeypoint.new(1, shade),
        }),
    }, object)
end

-- White or dark, whatever can be read on the color
function Look.GetTextColor(color)
    return (color == Look.SAND or color == Look.WHITE or color == Look.YELLOW or color == Look.CREAM) and Look.INK or Look.WHITE
end

-- A striped awning over the top edge, like on a shop, 26 high. Returns the stripes that have the color.
function Look.Awning(parent, color, y)
    local awning = create("Frame", {
        Name = "Awning", Position = UDim2.fromOffset(-8, y), Size = UDim2.new(1, 16, 0, 26), BackgroundTransparency = 1,
        ClipsDescendants = true,
    }, parent)
    local colored = {}

    for index = 1, STRIPES do
        -- Only the lower corners are round: the upper ones are cut off.
        local stripe = create("Frame", {
            Position = UDim2.new((index - 1) / STRIPES, 0, 0, -14), Size = UDim2.new(1 / STRIPES, 0, 1, 14),
            BackgroundColor3 = index % 2 == 0 and Look.WHITE or color, BorderSizePixel = 0,
        }, awning)
        Look.Round(stripe, 11)

        if index % 2 == 1 then
            table.insert(colored, stripe)
        end
    end

    return colored
end

-- height: only needed when Size in properties has none in pixels.
function Look.Button(parent, text, color, properties, callback, height)
    local button = create("TextButton", {
        BackgroundColor3 = color,
        Text = text,
        TextColor3 = Look.GetTextColor(color),
        TextSize = 17,
        TextWrapped = true,
        Font = Look.FONT,
    }, nil)

    for key, value in pairs(properties) do
        button[key] = value
    end

    Look.Round(button, 12)
    Look.Edge(button, height or properties.Size.Y.Offset)
    button.Activated:Connect(callback)
    button.Parent = parent
    return button
end

-- tabs: { { Name, Icon, Label }, ... } or nil, and onTab(name) when one is pressed.
-- Returns { Frame, Title, Wallet, Close, Content, Tabs = { [name] = button }, Show }.
function Look.Window(gui, name, size, maxSize, tabs, onTab)
    local frame = create("Frame", {
        Name = name,
        Size = size,
        Position = UDim2.new(0.5, 0, 0.5, 5), -- room for the awning
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = Look.WOOD,
        Active = true, -- clicks do not go through it
        Visible = false,
    }, gui)
    create("UISizeConstraint", { MaxSize = maxSize }, frame)
    FitScreen(frame)
    Look.Round(frame, 24)
    Look.Stroke(frame, Look.INK, 3)

    local window = { Frame = frame, Tabs = {} }
    local stripes = Look.Awning(frame, Look.INDIGO, -13)

    window.Title = Look.Text(frame, "", 28, Look.WHITE, {
        Name = "Title", Position = UDim2.fromOffset(22, 13), Size = UDim2.new(1, -300, 0, HEADER - 13),
    })

    window.Wallet = Look.Text(frame, "", 19, Look.INK, {
        Name = "Wallet",
        Position = UDim2.new(1, -70, 0, 20),
        AnchorPoint = Vector2.new(1, 0),
        Size = UDim2.fromOffset(170, 38),
        BackgroundTransparency = 0,
        BackgroundColor3 = Look.YELLOW,
        TextXAlignment = Enum.TextXAlignment.Center,
    })
    Look.Round(window.Wallet, 19)

    window.Close = Look.Button(frame, "X", Look.RED, {
        Name = "Close", Size = UDim2.fromOffset(44, 42), Position = UDim2.new(1, -56, 0, 17), TextSize = 22,
        Modal = true, -- frees the mouse in first person while it is on screen
    }, function() end)

    local left = tabs and RAIL + 16 or 10

    window.Content = create("Frame", {
        Name = "Content",
        Position = UDim2.fromOffset(left, HEADER),
        Size = UDim2.new(1, -left - 10, 1, -HEADER - 10),
        BackgroundColor3 = Look.CREAM,
    }, frame)
    Look.Round(window.Content, 16)

    local rail = tabs and create("Frame", {
        Name = "Rail",
        Position = UDim2.fromOffset(10, HEADER),
        Size = UDim2.new(0, RAIL, 1, -HEADER - 4),
        BackgroundTransparency = 1,
    }, frame)

    if rail then
        create("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, rail)
    end

    for index, tab in ipairs(tabs or {}) do
        local button = create("TextButton", {
            Name = tab.Name, Text = "", LayoutOrder = index, Size = UDim2.new(1, 0, 1 / #tabs, -6),
        }, rail)
        create("UISizeConstraint", { MaxSize = Vector2.new(RAIL, 74) }, button)
        Look.Round(button, 14)

        Look.Text(button, tab.Icon, 26, nil, {
            Name = "Icon", Size = UDim2.new(1, 0, 1, -20), Position = UDim2.fromOffset(0, 2), TextXAlignment = Enum.TextXAlignment.Center,
        })
        Look.Text(button, tab.Label, 15, nil, {
            Name = "Label", Size = UDim2.new(1, 0, 0, 20), Position = UDim2.new(0, 0, 1, -23),
            TextXAlignment = Enum.TextXAlignment.Center, Font = Look.FONT,
        })

        local badge = Look.Text(button, "", 14, Look.WHITE, {
            Name = "Badge", Size = UDim2.fromOffset(24, 24), Position = UDim2.new(1, -24, 0, 0), Visible = false,
            BackgroundTransparency = 0, BackgroundColor3 = Look.RED, TextXAlignment = Enum.TextXAlignment.Center, Font = Look.FONT,
        })
        Look.Round(badge, 12)

        button.Activated:Connect(function()
            onTab(tab.Name)
        end)
        window.Tabs[tab.Name] = button
    end

    -- Colors the window, and marks the open tab.
    function window.Show(openTab, color)
        for _, stripe in ipairs(stripes) do
            stripe.BackgroundColor3 = color
        end

        for tabName, button in pairs(window.Tabs) do
            button.BackgroundColor3 = tabName == openTab and Look.CREAM or Look.WOOD:Lerp(Look.INK, 0.35)
            button.Label.TextColor3 = tabName == openTab and Look.INK or Look.WHITE
        end
    end

    return window
end

return Look
