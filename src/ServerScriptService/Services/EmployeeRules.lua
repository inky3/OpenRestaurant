
-- Pure rules for hired chefs, so tests can run it directly.
local EmployeeRules = {
    MAX_EMPLOYEES = 3,
    EMPLOYEES_PER_STOREY = 2, -- for every storey above the first
    MAX_TRAITS = 3,
}

-- Speed and Share multiply, the others add up.
local TRAITS = {
    { Name = "Fast hands", Good = true, Speed = 1.35 },
    { Name = "Perfectionist", Good = true, Quality = 0.15 },
    { Name = "Loyal", Good = true, Share = 0.7 },
    { Name = "Careful", Good = true, BurnChance = -0.05 },
    { Name = "Slow", Good = false, Speed = 0.7 },
    { Name = "Careless", Good = false, Quality = -0.15 },
    { Name = "Greedy", Good = false, Share = 1.4 },
    { Name = "Distracted", Good = false, BurnChance = 0.15 },
}

-- Traits that cannot go together
local OPPOSITES = {
    ["Fast hands"] = "Slow", Slow = "Fast hands",
    Perfectionist = "Careless", Careless = "Perfectionist",
    Loyal = "Greedy", Greedy = "Loyal",
    Careful = "Distracted", Distracted = "Careful",
}

local NAMES = {
    "Somchai", "Malee", "Nid", "Ploy", "Arthit", "Kai", "Fah", "Bank",
    "Mint", "Tan", "Lek", "June", "Win", "Praew", "Oat", "Bua",
}

local byName = {}

for _, trait in ipairs(TRAITS) do
    byName[trait.Name] = trait
end

function EmployeeRules.CreateCandidate()
    local traits = {}
    local count = math.random(1, EmployeeRules.MAX_TRAITS)

    while #traits < count do
        local name = TRAITS[math.random(#TRAITS)].Name

        if not table.find(traits, name) and not table.find(traits, OPPOSITES[name]) then
            table.insert(traits, name)
        end
    end

    local skill = math.random(45, 80)

    return {
        Name = NAMES[math.random(#NAMES)],
        Skill = skill, -- percent
        Traits = traits,
        Fee = 200 + skill * 5,
    }
end

function EmployeeRules.IsGoodTrait(name)
    return byName[name].Good
end

-- Share is the part of every sale the chef earns.
function EmployeeRules.GetStats(employee)
    local stats = { Speed = 1, Quality = employee.Skill / 100, Share = 0.25, BurnChance = 0.05 }

    for _, name in ipairs(employee.Traits) do
        local trait = byName[name]
        stats.Speed = stats.Speed * (trait.Speed or 1)
        stats.Share = stats.Share * (trait.Share or 1)
        stats.Quality = stats.Quality + (trait.Quality or 0)
        stats.BurnChance = stats.BurnChance + (trait.BurnChance or 0)
    end

    stats.Quality = math.clamp(stats.Quality, 0.2, 0.95)

    return stats
end

return EmployeeRules
