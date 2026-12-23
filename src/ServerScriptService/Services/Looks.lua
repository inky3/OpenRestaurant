
-- What people wear. A look is { Shirt, Sleeves, Trousers, Height, Width, Pieces }.
-- Pieces are extra parts: { body part, size, offset, color, shape, material }.
--   Head pieces are measured in heads, the others in upper bodies. -Z is the front.
local Looks = {}

local BALL, CYLINDER = "Ball", "Cylinder" -- cylinders stand upright: { diameter, height }

local WHITE = Color3.fromRGB(248, 246, 240)
local BLACK = Color3.fromRGB(38, 36, 44)
local GRAY = Color3.fromRGB(206, 204, 208)
local STRAW = Color3.fromRGB(232, 200, 128)
local DENIM = Color3.fromRGB(70, 98, 150)

local HAIR = {
    Color3.fromRGB(38, 30, 30), Color3.fromRGB(84, 54, 38), Color3.fromRGB(150, 94, 52),
    Color3.fromRGB(226, 184, 104), Color3.fromRGB(176, 70, 44),
}

local BRIGHT = {
    Color3.fromRGB(240, 92, 84), Color3.fromRGB(66, 150, 224), Color3.fromRGB(84, 190, 122),
    Color3.fromRGB(250, 190, 70), Color3.fromRGB(160, 110, 210), Color3.fromRGB(244, 140, 176),
    Color3.fromRGB(64, 186, 190),
}

local function pick(list)
    return list[math.random(#list)]
end

local function head(size, offset, color, shape, material)
    return { "Head", size, offset, color, shape, material }
end

local function body(size, offset, color, shape, material)
    return { "UpperTorso", size, offset, color, shape, material }
end

local function join(...)
    local all = {}

    for _, pieces in ipairs({ ... }) do
        for _, piece in ipairs(pieces) do
            table.insert(all, piece)
        end
    end

    return all
end

---------------------------------------------------------------- hair, hats and things

local function shortHair(color)
    return {
        head({ 1.1, 0.95, 1.05 }, { 0, 0.16, 0.12 }, color, BALL),
        head({ 0.8, 0.16, 0.2 }, { 0, 0.42, -0.36 }, color),
    }
end

local function longHair(color)
    return join(shortHair(color), {
        head({ 1.05, 1.15, 0.3 }, { 0, -0.25, 0.45 }, color),
        head({ 0.16, 0.9, 0.5 }, { -0.52, -0.15, 0.15 }, color),
        head({ 0.16, 0.9, 0.5 }, { 0.52, -0.15, 0.15 }, color),
    })
end

local function ponytail(color)
    return join(shortHair(color), {
        head({ 0.34, 0.34, 0.34 }, { 0, 0.3, 0.66 }, color, BALL),
        head({ 0.24, 0.8, 0.24 }, { 0, -0.12, 0.76 }, color),
    })
end

local function bun(color)
    return join(shortHair(color), { head({ 0.5, 0.5, 0.5 }, { 0, 0.62, 0.22 }, color, BALL) })
end

local function curls(color)
    local pieces = {}

    for index = 0, 6 do
        local angle = index * 0.9
        table.insert(pieces, head({ 0.56, 0.56, 0.56 },
            { math.cos(angle) * 0.36, 0.42, 0.14 + math.sin(angle) * 0.3 }, color, BALL))
    end

    return pieces
end

local function beard(color)
    return { head({ 0.8, 0.36, 0.2 }, { 0, -0.36, -0.42 }, color) }
end

local function glasses(color)
    return {
        head({ 0.32, 0.22, 0.06 }, { -0.21, 0.08, -0.52 }, color),
        head({ 0.32, 0.22, 0.06 }, { 0.21, 0.08, -0.52 }, color),
        head({ 0.14, 0.05, 0.06 }, { 0, 0.1, -0.52 }, color),
    }
end

local function cap(color)
    return {
        head({ 1.12, 0.8, 1.12 }, { 0, 0.26, 0.04 }, color, BALL),
        head({ 0.8, 0.08, 0.5 }, { 0, 0.3, -0.7 }, color),
    }
end

local function wideHat(color, band)
    return {
        head({ 2, 0.08 }, { 0, 0.4, 0 }, color, CYLINDER),
        head({ 1.05, 0.42 }, { 0, 0.62, 0 }, color, CYLINDER),
        head({ 1.09, 0.12 }, { 0, 0.5, 0 }, band, CYLINDER),
    }
end

local function helmet(color)
    return {
        head({ 1.24, 1, 1.24 }, { 0, 0.26, 0.04 }, color, BALL),
        head({ 1.3, 0.08 }, { 0, 0.24, 0 }, color, CYLINDER),
    }
end

local function beanie(color)
    return {
        head({ 1.12, 0.9, 1.12 }, { 0, 0.28, 0.06 }, color, BALL),
        head({ 1.14, 0.2 }, { 0, 0.26, 0.03 }, color:Lerp(WHITE, 0.25), CYLINDER),
        head({ 0.3, 0.3, 0.3 }, { 0, 0.8, 0.06 }, WHITE, BALL),
    }
end

local function backpack(color)
    return {
        body({ 0.8, 0.9, 0.55 }, { 0, -0.02, 0.76 }, color, nil, "Fabric"),
        body({ 0.12, 0.9, 0.06 }, { -0.3, 0.05, -0.52 }, color),
        body({ 0.12, 0.9, 0.06 }, { 0.3, 0.05, -0.52 }, color),
    }
end

local function openJacket(color)
    return {
        body({ 0.32, 1.02, 0.08 }, { -0.35, 0, -0.52 }, color, nil, "Fabric"),
        body({ 0.32, 1.02, 0.08 }, { 0.35, 0, -0.52 }, color, nil, "Fabric"),
        body({ 1.03, 1.02, 0.1 }, { 0, 0, 0.5 }, color, nil, "Fabric"),
    }
end

local function stripes(color)
    return {
        body({ 1.02, 0.15, 1.04 }, { 0, 0.22, 0 }, color),
        body({ 1.02, 0.15, 1.04 }, { 0, -0.18, 0 }, color),
    }
end

local function skirt(color)
    return { { "LowerTorso", { 1.08, 0.5, 1.3 }, { 0, -0.16, 0 }, color, nil, "Fabric" } }
end

---------------------------------------------------------------- styles

local STYLES = {
    function() -- office worker
        return { Shirt = WHITE, Sleeves = WHITE, Trousers = BLACK,
            Pieces = join(shortHair(pick(HAIR)), openJacket(DENIM:Lerp(BLACK, 0.4)),
                { body({ 0.14, 0.8, 0.07 }, { 0, 0.04, -0.53 }, pick(BRIGHT)) }) }
    end,
    function() -- student
        return { Shirt = WHITE, Sleeves = WHITE, Trousers = DENIM, Height = 0.92,
            Pieces = join(ponytail(pick(HAIR)), backpack(pick(BRIGHT))) }
    end,
    function() -- grandmother
        local color = pick(BRIGHT)
        return { Shirt = color, Sleeves = color, Trousers = GRAY, Height = 0.86,
            Pieces = join(bun(GRAY), glasses(BLACK), skirt(color:Lerp(BLACK, 0.3)),
                { body({ 0.7, 0.2, 1.2 }, { 0, 0.5, 0 }, WHITE, nil, "Fabric") }) }
    end,
    function() -- grandfather
        return { Shirt = WHITE, Sleeves = WHITE, Trousers = Color3.fromRGB(130, 104, 80), Height = 0.95, Width = 1.1,
            Pieces = join(beard(GRAY), glasses(BLACK), openJacket(Color3.fromRGB(150, 112, 76))) }
    end,
    function() -- tourist
        local color = pick(BRIGHT)
        return { Shirt = color, Trousers = STRAW, Width = 1.08,
            Pieces = join(shortHair(pick(HAIR)), wideHat(STRAW, color), glasses(BLACK),
                { body({ 0.3, 0.24, 0.2 }, { 0, -0.12, -0.6 }, BLACK) }) }
    end,
    function() -- builder
        return { Shirt = Color3.fromRGB(255, 140, 50), Trousers = DENIM, Width = 1.12,
            Pieces = join(helmet(Color3.fromRGB(255, 208, 60)), stripes(Color3.fromRGB(250, 240, 120)),
                beard(pick(HAIR))) }
    end,
    function() -- athlete
        local color = pick(BRIGHT)
        return { Shirt = color, Trousers = BLACK, Height = 1.06,
            Pieces = join(curls(pick(HAIR)), { head({ 1.08, 0.16 }, { 0, 0.2, 0 }, WHITE, CYLINDER) },
                { body({ 0.3, 0.45, 0.06 }, { 0, 0.05, -0.52 }, WHITE) }) }
    end,
    function() -- punk
        local pieces = openJacket(BLACK)

        for index = 0, 4 do
            table.insert(pieces, head({ 0.16, 0.5, 0.26 }, { 0, 0.6 - math.abs(index - 2) * 0.05, -0.36 + index * 0.2 },
                Color3.fromRGB(240, 70, 150)))
        end

        return { Shirt = Color3.fromRGB(160, 40, 60), Sleeves = BLACK, Trousers = BLACK, Pieces = pieces }
    end,
    function() -- hipster
        local color = pick(BRIGHT)
        return { Shirt = WHITE, Sleeves = color, Trousers = DENIM, Height = 1.03,
            Pieces = join(beanie(color), beard(pick(HAIR)), glasses(BLACK), openJacket(color)) }
    end,
    function() -- child
        local color = pick(BRIGHT)
        return { Shirt = color, Trousers = DENIM, Height = 0.72, Width = 0.8,
            Pieces = join(cap(pick(BRIGHT)), stripes(WHITE)) }
    end,
    function() -- lady
        local color = pick(BRIGHT)
        return { Shirt = color, Trousers = BLACK, Width = 0.92,
            Pieces = join(longHair(pick(HAIR)), skirt(color),
                { body({ 0.3, 0.45, 0.6 }, { 0.66, -0.5, 0 }, pick(BRIGHT)) }) }
    end,
    function() -- sports fan
        local color = pick(BRIGHT)
        return { Shirt = color, Sleeves = color, Trousers = GRAY, Width = 1.05,
            Pieces = join(shortHair(pick(HAIR)), cap(color), stripes(WHITE)) }
    end,
    function() -- delivery rider
        local color = Color3.fromRGB(60, 180, 110)
        return { Shirt = color, Sleeves = color, Trousers = BLACK,
            Pieces = join(helmet(color), { body({ 1, 1, 1 }, { 0, 0.1, 1 }, color:Lerp(WHITE, 0.15)) }) }
    end,
}

function Looks.Random()
    return pick(STYLES)()
end

Looks.Chef = {
    Shirt = WHITE, Sleeves = WHITE, Trousers = Color3.fromRGB(50, 52, 60),
    Pieces = {
        head({ 1.1, 0.42 }, { 0, 0.62, 0 }, WHITE, CYLINDER, "Fabric"),
        head({ 1.34, 0.5 }, { 0, 1.02, 0 }, WHITE, CYLINDER, "Fabric"),
        body({ 0.7, 1, 0.06 }, { 0, -0.1, -0.52 }, Color3.fromRGB(240, 92, 84), nil, "Fabric"),
    },
}

return Looks
