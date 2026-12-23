
-- The marker that slides back and forth while food cooks. Client and server work out
-- its place from the same clock, so lag does not turn a hit into a miss.
local SWEEP_SECONDS = 1.5 -- from one end to the other

local HARD_DISH = 4 -- ingredients

local SkillCheck = {}

-- How often the cook has to press for this recipe
function SkillCheck.GetRounds(recipe)
    return #recipe.Ingredients >= HARD_DISH and 4 or 3
end

-- 0 (left) to 1 (right). from is when the marker started.
function SkillCheck.GetPosition(from, time)
    local sweeps = math.max(time - from, 0) / SWEEP_SECONDS % 2

    return sweeps > 1 and 2 - sweeps or sweeps
end

function SkillCheck.IsHit(from, center, size, time)
    return math.abs(SkillCheck.GetPosition(from, time) - center) <= size / 2
end

return SkillCheck
