-- What a delivery costs and how fast it is, for the server and the order window.
local DeliveryRules = {
    -- Factor times the fee. Seconds is how long it is packed before a truck takes it, and
    -- the ones with the highest Rank go first.
    SPEEDS = {
        { Id = "Slow", Icon = "🐢", Factor = 1, Rank = 1, Seconds = 180, Text = "about 4 min" },
        { Id = "Regular", Icon = "🚚", Factor = 2, Rank = 2, Seconds = 75, Text = "about 2 min" },
        { Id = "Priority", Icon = "⚡", Factor = 4, Rank = 3, Seconds = 8, Text = "under 1 min" },
    },
}

local BASE_FEE = 10
local FEE_PER_KG = 2

function DeliveryRules.GetSpeed(id)
    for _, speed in ipairs(DeliveryRules.SPEEDS) do
        if speed.Id == id then
            return speed
        end
    end
end

-- In whole G. The more it weighs, the more it costs.
function DeliveryRules.GetFee(kilograms, speed)
    return math.ceil((BASE_FEE + FEE_PER_KG * kilograms) * speed.Factor)
end

return DeliveryRules
