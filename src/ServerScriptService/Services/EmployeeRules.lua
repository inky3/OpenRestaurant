
-- Pure rules for the staff, so tests can run it directly.
--
-- An employee is { Name, Skill, Traits, Roles, Wage, Mood, Jobs, IsUnpaid }. Skill and
-- Mood are 0 to 100, Roles is [id] = true for every job they do, Wage is for a minute, and Jobs is how much they have done.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SkillCheck = require(ReplicatedStorage.Shared.SkillCheck)

local EmployeeRules = {
    MAX_TRAITS = 3,

    WAGE_STEP = 5,
    MIN_WAGE = 5,
    MAX_WAGE = 100,

    ROLES = {
        { Id = "Chef", Icon = "👨‍🍳", Text = "Cooks what is on the bills." },
        { Id = "Waiter", Icon = "🍽️", Text = "Brings finished dishes to the guests, yours too." },
        { Id = "Cleaner", Icon = "🧽", Text = "Clears dirty tables, so new guests can sit down." },
        { Id = "Cashier", Icon = "🧾", Text = "Guests order faster and wait longer. Prints new bills." },
    },
}

local JOBS_PER_SKILL = 5
local BASE_WAGE, WAGE_PER_SKILL = 20, 0.5 -- for a minute
local ADVANCE_MINUTES = 10
local MOOD_PER_PAY = 100 -- 10% less pay is 10 points
local MOOD_STEP = 5 -- how much the mood moves at a time
local BURN_CHANCE = 0.05

-- Nobody has two traits about the same thing. Speed and Pay multiply, the others add up.
local TRAITS = {
    { Name = "Fast hands", About = "Speed", Good = true, Speed = 1.25, Text = "Works 25% faster" },
    { Name = "Bored", About = "Speed", Good = false, Speed = 0.9, Text = "Works 10% slower" },
    { Name = "Slow", About = "Speed", Good = false, Speed = 0.75, Text = "Works 25% slower" },
    { Name = "Perfectionist", About = "Skill", Good = true, Skill = 15, Text = "More skilled than others" },
    { Name = "Careless", About = "Skill", Good = false, Skill = -15, Text = "Less skilled than others" },
    { Name = "Cheerful", About = "Mood", Good = true, Mood = 15, Text = "Always in a better mood" },
    { Name = "Grumpy", About = "Mood", Good = false, Mood = -15, Text = "Always in a worse mood" },
    { Name = "Loyal", About = "Pay", Good = true, Pay = 0.7, Text = "Happy with 30% less pay" },
    { Name = "Greedy", About = "Pay", Good = false, Pay = 1.4, Text = "Wants 40% more pay" },
    { Name = "Careful", About = "Fire", Good = true, Burn = -0.05, Text = "Never burns food" },
    { Name = "Distracted", About = "Fire", Good = false, Burn = 0.15, Text = "Burns 1 dish in 5" },
}

-- Levels are { at least, name, ... }, the best one first.
local SKILLS = {
    { 80, "Excellent", "many Good dishes" },
    { 60, "Good", "some Good dishes" },
    { 40, "Okay", "mostly Common dishes" },
    { 0, "Bad", "many Poor dishes" },
}

local MOODS = {
    { 75, "Happy", "😄" },
    { 40, "Fine", "🙂" },
    { 20, "Unhappy", "😕" },
    { 0, "Angry", "😡" },
}

local SPEEDS = {
    { 1.3, "Very fast" },
    { 1.1, "Fast" },
    { 0.9, "Normal" },
    { 0.7, "Slow" },
    { 0, "Very slow" },
}

-- The trait that helps most with a job
local BEST_TRAITS = { Chef = "Careful", Waiter = "Fast hands", Cleaner = "Fast hands", Cashier = "Cheerful" }

local NAMES = {
    "Liam", "Sofia", "Yuki", "Amara", "Mateo", "Chloe", "Arjun", "Fatima", "Lucas", "Ingrid",
    "Kwame", "Mei", "Omar", "Elena", "Noah", "Zara", "Hana", "Diego", "Freya", "Tariq",
}

local byName = {}

for _, trait in ipairs(TRAITS) do
    byName[trait.Name] = trait
end

local function getLevel(levels, value)
    for _, level in ipairs(levels) do
        if value >= level[1] then
            return level
        end
    end

    return levels[#levels]
end

-- wish is what an agency was asked for, see HiringRules, or nil
function EmployeeRules.CreateCandidate(worst, best, wish)
    local traits, topics = {}, {}
    local count = math.random(1, EmployeeRules.MAX_TRAITS)

    local function addTrait(trait)
        topics[trait.About] = true
        table.insert(traits, trait.Name)
    end

    if wish and wish.Role then
        addTrait(byName[BEST_TRAITS[wish.Role]])
    end

    while #traits < count do
        local trait = TRAITS[math.random(#TRAITS)]
        -- Nobody from an agency is worse than they say.
        local isFine = not wish or trait.Good or not wish.OnlyGood and trait.About ~= "Skill"

        if isFine and not topics[trait.About] then
            addTrait(trait)
        end
    end

    return EmployeeRules.Upgrade({
        Name = NAMES[math.random(#NAMES)],
        Skill = math.random(math.max(worst, wish and wish.Skill or 0), best),
        Traits = traits,
    })
end

function EmployeeRules.Upgrade(employee)
    employee.Roles = employee.Roles or { [employee.Role or "Chef"] = true }
    employee.Role = nil -- from when everybody had one job
    employee.Wage = employee.Wage or EmployeeRules.GetAskedWage(employee)
    employee.Mood = employee.Mood or 50
    employee.Jobs = employee.Jobs or 0

    return employee
end

function EmployeeRules.IsRole(id)
    for _, role in ipairs(EmployeeRules.ROLES) do
        if role.Id == id then
            return true
        end
    end

    return false
end

-- except: somebody who does not count, or nil
function EmployeeRules.HasRole(employees, id, except)
    for _, employee in ipairs(employees) do
        if employee ~= except and employee.Roles[id] then
            return true
        end
    end

    return false
end

-- The first job that nobody does yet
function EmployeeRules.GetFreeRole(employees)
    for _, role in ipairs(EmployeeRules.ROLES) do
        if not EmployeeRules.HasRole(employees, role.Id) then
            return role.Id
        end
    end

    return EmployeeRules.ROLES[1].Id
end

-- The wage that somebody finds fair. More skill costs more.
function EmployeeRules.GetAskedWage(employee)
    local pay = 1

    for _, name in ipairs(employee.Traits) do
        pay = pay * (byName[name].Pay or 1)
    end

    local step = EmployeeRules.WAGE_STEP

    return math.max(EmployeeRules.MIN_WAGE, math.floor((BASE_WAGE + employee.Skill * WAGE_PER_SKILL) * pay / step + 0.5) * step)
end

-- What has to be paid when they start. They work it off first.
function EmployeeRules.GetAdvance(employee)
    return EmployeeRules.GetAskedWage(employee) * ADVANCE_MINUTES
end

-- Speed 1 is somebody average who is paid what they ask for.
function EmployeeRules.GetStats(employee)
    local stats = { Speed = 1, Skill = employee.Skill, BurnChance = BURN_CHANCE }

    for _, name in ipairs(employee.Traits) do
        local trait = byName[name]
        stats.Speed = stats.Speed * (trait.Speed or 1)
        stats.Skill = stats.Skill + (trait.Skill or 0)
        stats.BurnChance = stats.BurnChance + (trait.Burn or 0)
    end

    stats.Skill = math.clamp(stats.Skill, 0, 100)
    stats.Speed = stats.Speed * (0.75 + 0.5 * stats.Skill / 100) * (0.6 + 0.8 * employee.Mood / 100)

    return stats
end

-- The mood slowly follows the wage: 50 when it is what they ask for.
function EmployeeRules.UpdateMood(employee)
    local target = 50 + (employee.Wage / EmployeeRules.GetAskedWage(employee) - 1) * MOOD_PER_PAY

    for _, name in ipairs(employee.Traits) do
        target = target + (byName[name].Mood or 0)
    end

    if employee.IsUnpaid then
        target = 0
    end

    target = math.clamp(target, 0, 100)
    employee.Mood = employee.Mood + math.clamp(target - employee.Mood, -MOOD_STEP, MOOD_STEP)
end

-- What a chef makes: one of SkillCheck.GRADES. Only players cook PERFECT dishes.
function EmployeeRules.RollGrade(skill)
    local luck = math.random()
    local good = math.clamp((skill - 20) / 100, 0, 1)
    local poor = math.clamp((65 - skill) / 100, 0, 1)
    local name = luck < good and "GOOD" or luck > 1 - poor and "POOR" or "COMMON"

    for _, grade in ipairs(SkillCheck.GRADES) do
        if grade.Name == name then
            return grade
        end
    end
end

-- Everybody gets better at their work.
function EmployeeRules.OnJobDone(employee)
    employee.Jobs = employee.Jobs + 1

    if employee.Jobs % JOBS_PER_SKILL == 0 then
        employee.Skill = math.min(100, employee.Skill + 1)
    end
end

function EmployeeRules.GetMood(employee)
    local level = getLevel(MOODS, employee.Mood)

    return level[2], level[3]
end

-- Everything the player sees, in words
function EmployeeRules.Describe(employee)
    EmployeeRules.Upgrade(employee)

    local stats = EmployeeRules.GetStats(employee)
    local skill = getLevel(SKILLS, stats.Skill)
    local mood, face = EmployeeRules.GetMood(employee)
    local asked = EmployeeRules.GetAskedWage(employee)
    local traits = {}

    for _, name in ipairs(employee.Traits) do
        table.insert(traits, { Name = name, Text = byName[name].Text, Good = byName[name].Good })
    end

    return {
        Name = employee.Name,
        Roles = employee.Roles,
        Wage = employee.Wage,
        AskedWage = asked,
        Advance = EmployeeRules.GetAdvance(employee),
        IsUnpaid = employee.IsUnpaid,
        Skill = skill[2],
        Cooking = skill[3],
        Speed = getLevel(SPEEDS, stats.Speed)[2],
        Mood = mood,
        Face = face,
        Reason = employee.IsUnpaid and "does not work without pay" or employee.Wage < asked and "wants more pay"
            or employee.Wage > asked and "likes the pay" or "the pay is fair",
        Traits = traits,
    }
end

return EmployeeRules
