
-- The marker that slides back and forth while food cooks. Client and server work out
-- its place from the same clock, so lag does not turn a hit into a miss.
--
-- The checks are spread evenly over the cooking time: every round has the same share of
-- it, and its slider is there from CheckFrom until CheckUntil.
local SWEEP_SECONDS = 1.5 -- from one end to the other

local HARD_DISH = 4 -- ingredients

local SkillCheck = {
    LEAD_SECONDS = 0.6, -- between two sliders
    CLOSE_SECONDS = 0.35, -- a press at the last moment still has to reach the server

    -- From the middle outwards. Width is times the green zone; next to them is black.
    ZONES = {
        { Name = "PERFECT!", Width = 1, Points = 1, Color = Color3.fromRGB(70, 214, 120) },
        { Name = "GOOD", Width = 2.6, Points = 0.6, Color = Color3.fromRGB(255, 206, 64) },
        { Name = "BAD", Width = 4.6, Points = 0.3, Color = Color3.fromRGB(226, 62, 62) },
    },
    FAILED = { Name = "FAILED", Points = 0, Color = Color3.fromRGB(18, 16, 22) },
}

-- How often the cook has to press for this recipe
function SkillCheck.GetRounds(recipe)
    return #recipe.Ingredients >= HARD_DISH and 4 or 3
end

-- 0 (left) to 1 (right). from is when the marker started.
function SkillCheck.GetPosition(from, time)
    local sweeps = math.max(time - from, 0) / SWEEP_SECONDS % 2

    return sweeps > 1 and 2 - sweeps or sweeps
end

-- The zone that the marker is in. size is the width of the green one.
function SkillCheck.GetZone(from, center, size, time)
    local distance = math.abs(SkillCheck.GetPosition(from, time) - center)

    for _, zone in ipairs(SkillCheck.ZONES) do
        if distance <= zone.Width * size / 2 then
            return zone
        end
    end

    return SkillCheck.FAILED
end

return SkillCheck
