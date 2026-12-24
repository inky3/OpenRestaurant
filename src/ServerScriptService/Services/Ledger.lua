-- What a restaurant earned and paid today, for the Money page. A new day starts at
-- midnight UTC, like the daily goals.
local Ledger = {}

local DAY = 24 * 60 * 60

-- { Day, Sales, Costs = { [what] = G }, Dishes = { [name] = { Count, Amount } } }
function Ledger.GetToday(profile)
    local day = math.floor(os.time() / DAY)
    local today = profile.Business.Today

    if not today or today.Day ~= day then
        today = { Day = day, Sales = 0, Costs = {}, Dishes = {} }
        profile.Business.Today = today
    end

    return today
end

-- what is Food, Delivery, Staff, Ads or Friends. The caller takes the money.
function Ledger.Pay(profile, what, amount)
    local costs = Ledger.GetToday(profile).Costs

    costs[what] = (costs[what] or 0) + amount
    profile.Business.TotalExpenses += amount
end

function Ledger.Sell(profile, dish, amount)
    local today = Ledger.GetToday(profile)
    local sold = today.Dishes[dish] or { Count = 0, Amount = 0 }

    sold.Count += 1
    sold.Amount += amount
    today.Dishes[dish] = sold
    today.Sales += amount
    profile.Business.TotalRevenue += amount
end

return Ledger
