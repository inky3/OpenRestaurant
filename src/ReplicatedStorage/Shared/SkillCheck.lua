
-- The marker that slides back and forth while food is cut or cooks. Client and server
-- work out its place from the same clock, so lag does not turn a hit into a miss.
-- A slider is there from CheckFrom until CheckUntil (attributes of the station).
local SWEEP_SECONDS = 1.5 -- from one end to the other

local SkillCheck = {
    -- While food cooks, a slider comes every few seconds until the food is ready.
    OPEN_SECONDS = 1.8,
    MIN_GAP = 0.8, -- between two sliders
    MAX_GAP = 3,

    -- From the middle outwards. Width is times the green zone; next to them is black.
    ZONES = {
        { Name = "PERFECT!", Width = 1, Points = 1, Color = Color3.fromRGB(70, 214, 120) },
        { Name = "GOOD", Width = 2.6, Points = 0.6, Color = Color3.fromRGB(255, 206, 64) },
        { Name = "BAD", Width = 4.6, Points = 0.3, Color = Color3.fromRGB(226, 62, 62) },
    },
    FAILED = { Name = "FAILED", Points = 0, Color = Color3.fromRGB(18, 16, 22) },
}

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
