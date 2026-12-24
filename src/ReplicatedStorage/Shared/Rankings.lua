-- The best restaurants on this server, for the board in the square and for the Home page.
-- Everything comes from attributes that the server sets.
local Players = game:GetService("Players")

local Rankings = { MIN_REVIEWS = 20 } -- fewer say nothing about a restaurant

local PLACES = 5

local function getTop(list)
    table.sort(list, function(a, b)
        if a.Value ~= b.Value then
            return a.Value > b.Value
        end

        return a.Name < b.Name
    end)

    return { table.unpack(list, 1, PLACES) }
end

-- Returns { Rated = { { Name, Value, UserId }, ... }, Rich = the same }, the best one first.
function Rankings.Get()
    local restaurants = workspace:FindFirstChild("Restaurants")
    local rated, rich = {}, {}

    for _, player in ipairs(Players:GetPlayers()) do
        local model = restaurants and restaurants:FindFirstChild("Restaurant_" .. player.UserId)

        if model then
            table.insert(rich, {
                Name = player.DisplayName, UserId = player.UserId,
                Value = (player:GetAttribute("Cash") or 0) + (model:GetAttribute("Balance") or 0),
            })

            if (model:GetAttribute("Reviews") or 0) >= Rankings.MIN_REVIEWS then
                table.insert(rated, {
                    Name = model:GetAttribute("RestaurantName"), UserId = player.UserId, Value = model:GetAttribute("Stars") or 0,
                })
            end
        end
    end

    return { Rated = getTop(rated), Rich = getTop(rich) }
end

return Rankings
