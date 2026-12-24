-- The ways to find staff, for the server and the management window. Every is how many minutes
-- it takes on average until somebody comes, and Skill is { worst, best }.
local HiringRules = {
    -- What every place for an employee needs. Nobody has to go when the stars go down.
    PLACES = {
        { Stars = 0, Storey = 1 }, { Stars = 0, Storey = 1 },
        { Stars = 2, Storey = 1 }, { Stars = 3, Storey = 1 },
        { Stars = 0, Storey = 2 }, { Stars = 3.5, Storey = 2 }, { Stars = 4, Storey = 2 },
        { Stars = 0, Storey = 3 }, { Stars = 4.5, Storey = 3 },
    },

    -- People who just ask. The second number is for a restaurant without any staff.
    WalkIn = { Every = 6, EveryAlone = 2.5, Skill = { 10, 45 } },

    Poster = { Every = 12, Skill = { 25, 60 }, Plans = { { Minutes = 30, Price = 100 } } },

    Online = { Every = 4, Skill = { 40, 80 }, Plans = {
        { Minutes = 10, Price = 300 }, { Minutes = 30, Price = 750 }, { Minutes = 60, Price = 1300 },
    } },

    -- Every and the prices are without wishes, see GetWishFactor.
    Agency = { Every = 12, Skill = { 50, 95 }, Plans = {
        { Minutes = 15, Price = 500 }, { Minutes = 30, Price = 900 }, { Minutes = 60, Price = 1600 },
    } },

    SKILL_WISHES = {
        { Least = 0, Name = "Any skill", Factor = 1 },
        { Least = 60, Name = "Good", Factor = 1.5 },
        { Least = 80, Name = "Excellent", Factor = 2.5 },
    },
}

local ROLE_FACTOR = 1.2
local ONLY_GOOD_FACTOR = 1.5
local PRICE_STEP = 50

-- How many people can work in a restaurant
function HiringRules.CountPlaces(stars, storeys)
    local count = 0

    for _, place in ipairs(HiringRules.PLACES) do
        if stars >= place.Stars and storeys >= place.Storey then
            count += 1
        end
    end

    return count
end

function HiringRules.GetSkillWish(least)
    for _, wish in ipairs(HiringRules.SKILL_WISHES) do
        if wish.Least == least then
            return wish
        end
    end
end

-- wish is { Role, Skill, OnlyGood }: a job or nil, one of SKILL_WISHES, and if they may
-- not have any bad trait. More wishes cost more, and take longer.
function HiringRules.GetWishFactor(wish)
    return HiringRules.GetSkillWish(wish.Skill).Factor * (wish.Role and ROLE_FACTOR or 1)
        * (wish.OnlyGood and ONLY_GOOD_FACTOR or 1)
end

-- way is Poster, Online or Agency, and wish only for the agency. nil if there is no such plan.
function HiringRules.GetPrice(way, minutes, wish)
    for _, plan in ipairs(HiringRules[way].Plans) do
        if plan.Minutes == minutes then
            local price = plan.Price * (wish and HiringRules.GetWishFactor(wish) or 1)

            return math.floor(price / PRICE_STEP + 0.5) * PRICE_STEP
        end
    end
end

return HiringRules
