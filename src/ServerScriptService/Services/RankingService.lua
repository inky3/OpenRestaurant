-- Two boards in the square with the best restaurants on this server, see Rankings.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Money = require(ReplicatedStorage.Shared.Money)
local Rankings = require(ReplicatedStorage.Shared.Rankings)

local RankingService = {}

local UPDATE_SECONDS = 5
local DISTANCE = 26 -- from the fountain
local MEDALS = { "🥇", "🥈", "🥉", "4.", "5." }
local WOOD = Color3.fromRGB(74, 45, 31)

local labels = {} -- { Rated = { label, ... }, Rich = { label, ... } }

local function addPart(folder, size, cframe, color)
    local part = Instance.new("Part")
    part.Size = size
    part.CFrame = cframe
    part.Color = color
    part.Material = Enum.Material.Wood
    part.Anchored = true
    part.Parent = folder

    return part
end

local function addText(gui, text, x, y, height, color)
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(0.5, -40, 0, height)
    label.Position = UDim2.new(x, 20, 0, y)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = color
    label.TextScaled = true
    label.Font = Enum.Font.FredokaOne
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = gui

    return label
end

-- side is -1 or 1. The board looks at the fountain.
local function buildBoard(folder, side)
    local base = CFrame.new(0, 0.5, side * DISTANCE) * CFrame.Angles(0, side < 0 and math.pi or 0, 0)
    local board = addPart(folder, Vector3.new(18, 9, 0.5), base * CFrame.new(0, 7.5, 0), Color3.fromRGB(58, 42, 82))

    for _, x in ipairs({ -8.5, 8.5 }) do
        addPart(folder, Vector3.new(0.8, 12.6, 0.8), base * CFrame.new(x, 6.3, 0.3), WOOD)
    end

    addPart(folder, Vector3.new(19.4, 0.6, 2), base * CFrame.new(0, 12.4, 0), WOOD)

    local gui = Instance.new("SurfaceGui")
    gui.Face = Enum.NormalId.Front
    gui.CanvasSize = Vector2.new(1440, 720)
    gui.LightInfluence = 0
    gui.Parent = board

    addText(gui, "⭐ Best rated", 0, 24, 90, Color3.fromRGB(255, 200, 64))
    addText(gui, "💰 Richest", 0.5, 24, 90, Color3.fromRGB(255, 200, 64))

    for place = 1, #MEDALS do
        for column, name in ipairs({ "Rated", "Rich" }) do
            labels[name] = labels[name] or {}
            table.insert(labels[name], { Place = place, Label = addText(gui, "", (column - 1) / 2, 60 + place * 108, 74, Color3.fromRGB(255, 255, 255)) })
        end
    end
end

local function update()
    local rankings = Rankings.Get()

    for name, list in pairs(labels) do
        for _, line in ipairs(list) do
            local entry = rankings[name][line.Place]

            line.Label.Text = entry and MEDALS[line.Place] .. " " .. entry.Name .. "   "
                .. (name == "Rich" and Money(entry.Value) or string.format("%.1f", entry.Value))
                or line.Place == 1 and name == "Rated" and "Serve " .. Rankings.MIN_REVIEWS .. " guests to be here" or ""
        end
    end
end

function RankingService:Init()
    local folder = Instance.new("Folder")
    folder.Name = "RankingBoards"

    buildBoard(folder, -1)
    buildBoard(folder, 1)
    folder.Parent = Workspace

    task.spawn(function()
        while true do
            update()
            task.wait(UPDATE_SECONDS)
        end
    end)
end

return RankingService
