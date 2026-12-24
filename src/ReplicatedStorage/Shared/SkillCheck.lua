
-- The marker that slides back and forth while food is cut or cooks. Client and server
-- work out its place from the same clock, so lag does not turn a hit into a miss.
-- A slider is there from CheckFrom until CheckUntil (attributes of the station).
local SWEEP_SECONDS = 1.2 -- from one end to the other

local SkillCheck = {
    -- One or two sliders while food cooks, see KitchenRules.GetChecks, and one for every cut.
    OPEN_SECONDS = 1.8,
    MIN_GAP = 0.8, -- between two sliders
    MAX_GAP = 3,

    -- From the middle outwards. Width is times the gold zone; next to them is black.
    -- Points count for the grade of the dish. Danger adds up for as long as the food is in
    -- the pan: at OVERCOOK_DANGER it is a poor dish however good the rest was, and at
    -- BURN_DANGER it burns.
    ZONES = {
        { Name = "PERFECT!", Width = 1, Points = 100, Danger = 0, Color = Color3.fromRGB(255, 196, 0) },
        { Name = "GOOD", Width = 2.5, Points = 70, Danger = 0, Color = Color3.fromRGB(70, 214, 120) },
        { Name = "NORMAL", Width = 9, Points = 45, Danger = 0, Color = Color3.fromRGB(250, 238, 150) },
        { Name = "BAD", Width = 14.5, Points = 20, Danger = 1, Color = Color3.fromRGB(226, 62, 62) },
    },
    MISS = { Name = "MISS", Points = 0, Danger = 2, Color = Color3.fromRGB(18, 16, 22) },
    OVERCOOK_DANGER = 2,
    BURN_DANGER = 5,

    -- Score is the average of the points, at least: PERFECT is gold every single time.
    -- Quality is for the taste, and Bonus is extra pay as part of the price.
    GRADES = {
        { Name = "PERFECT", Score = 100, Quality = 1, Bonus = 0.5 },
        { Name = "GOOD", Score = 70, Quality = 0.85, Bonus = 0.2 },
        { Name = "COMMON", Score = 35, Quality = 0.7, Bonus = 0 },
        { Name = "POOR", Score = 0, Quality = 0.45, Bonus = 0 },
    },
}

-- 0 (left) to 1 (right). from is when the marker started.
function SkillCheck.GetPosition(from, time)
    local sweeps = math.max(time - from, 0) / SWEEP_SECONDS % 2

    return sweeps > 1 and 2 - sweeps or sweeps
end

-- The zone that the marker is in. size is the width of the gold one.
function SkillCheck.GetZone(from, center, size, time)
    local distance = math.abs(SkillCheck.GetPosition(from, time) - center)

    for _, zone in ipairs(SkillCheck.ZONES) do
        if distance <= zone.Width * size / 2 then
            return zone
        end
    end

    return SkillCheck.MISS
end

function SkillCheck.GetGrade(score)
    for _, grade in ipairs(SkillCheck.GRADES) do
        if score >= grade.Score then
            return grade
        end
    end
end

return SkillCheck
