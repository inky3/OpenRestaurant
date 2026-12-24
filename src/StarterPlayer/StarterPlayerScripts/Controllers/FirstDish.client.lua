
-- The first time a player makes a dish: its picture, and 0 to 3 stars for the cooking.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DishPhoto = require(Shared:WaitForChild("DishPhoto"))
local FitScreen = require(Shared:WaitForChild("FitScreen"))
local Look = require(Shared:WaitForChild("Look"))

local SECONDS = 5
local STAR_GAP = 0.35
local TEXTS = {
    [0] = "Something went wrong. Try again!", "Not bad. Aim for the green zone!",
    "Well done! Only gold is better", "PERFECT! Nobody makes it better",
}

local gui = Look.Create("ScreenGui", {
    Name = "FirstDishUI", ResetOnSpawn = false, DisplayOrder = 6,
}, Players.LocalPlayer:WaitForChild("PlayerGui"))

local shown -- the last card

local function show(data)
    if shown then
        shown:Destroy()
    end

    local card = Look.Card(gui, {
        Name = "FirstDish", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(340, 356),
    })
    FitScreen(card)
    shown = card

    local function addText(text, size, color, y, height)
        return Look.Text(card, text, size, color, {
            Position = UDim2.fromOffset(12, y), Size = UDim2.new(1, -24, 0, height), TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true,
        })
    end

    addText("✨ FIRST TIME! ✨", 18, Look.ORANGE, 12, 24)
    DishPhoto(card, data.Recipe, UDim2.new(1, -60, 0, 150), UDim2.fromOffset(30, 36))
    addText(data.Name, 24, nil, 188, 34)

    local stars = {}

    for index = 1, 3 do
        stars[index] = Look.Text(card, "★", 54, Look.LINE, {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, (index - 2) * 66, 0, 254), Size = UDim2.fromOffset(60, 60),
            TextXAlignment = Enum.TextXAlignment.Center,
        })
    end

    addText(TEXTS[data.Stars], 16, Look.MUTED, 286, 24)

    local function close()
        card:Destroy()
    end

    Look.Button(card, "OK", Look.GREEN, {
        Name = "OK", Size = UDim2.fromOffset(120, 34), Position = UDim2.new(0.5, -60, 1, -42),
    }, close)

    -- The stars come one after the other.
    for index = 1, data.Stars do
        task.delay(index * STAR_GAP, function()
            stars[index].TextColor3 = Look.YELLOW
            stars[index].TextSize = 20
            TweenService:Create(stars[index], TweenInfo.new(0.3, Enum.EasingStyle.Back), { TextSize = 58 }):Play()
        end)
    end

    task.delay(SECONDS, close)
end

ReplicatedStorage:WaitForChild("KitchenEvent").OnClientEvent:Connect(function(kind, data)
    if kind == "FirstTime" then
        show(data)
    end
end)
