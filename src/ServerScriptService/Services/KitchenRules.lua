
-- Pure rules for hands-on cooking, so tests can run it directly.
-- A food item is { Id, Quantity, Chopped, Heat, Method, Hits, Checks, IsOvercooked }.
-- Heat 1 is just cooked; Method is how it was heated last. Checks is how many skill checks
-- it went through, and Hits the points it got for them; see SkillCheck.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local IngredientCatalog = require(ReplicatedStorage.Shared.IngredientCatalog)
local FurnitureCatalog = require(ReplicatedStorage.Shared.FurnitureCatalog)
local SkillCheck = require(ReplicatedStorage.Shared.SkillCheck)

local KitchenRules = {
    CUTS = 1,
    MIN_CHECKS = 3,
    MAX_CHECKS = 5,
    READY = 1,
    BURNING = 2,
    BURNT = 3,
}

local COOK_SECONDS = { Fry = 10, Boil = 12, Grill = 11, Bake = 14, Brew = 10, Heat = 9 } -- with 2 ingredients
local MAX_DIFFICULTY = 5

-- The special station (see FurnitureCatalog) that suits a method best
local COOKERS = { Bake = "Oven", Brew = "CoffeeMachine", Heat = "Microwave" }

local RAW = 0.6
local READY, BURNING, BURNT = KitchenRules.READY, KitchenRules.BURNING, KitchenRules.BURNT
local EXTRA_PENALTY = 0.2
local PLAIN_QUALITY = 0.85 -- of a dish without skill checks, like a drink from the fridge
local SPOILED_QUALITY = 0.3 -- at most, when something is raw or burnt

-- How long this dish is on the heat: every ingredient and every extra portion adds some.
function KitchenRules.GetCookSeconds(recipe)
    local portions = 0

    for _, item in ipairs(recipe.Ingredients) do
        portions = portions + item.Quantity
    end

    local count = #recipe.Ingredients

    return COOK_SECONDS[recipe.Method] * (0.5 + 0.25 * count + 0.05 * (portions - count))
end

-- 1 (easy) to 5
function KitchenRules.GetDifficulty(recipe)
    return math.clamp(#recipe.Ingredients - (recipe.Method == "Fresh" and 2 or 1), 1, MAX_DIFFICULTY)
end

-- How many skill checks there are while it cooks. Together with the cuts (one each) a cooked
-- dish has 3 to 5.
function KitchenRules.GetChecks(recipe)
    local cuts = 0

    for _, item in ipairs(recipe.Ingredients) do
        cuts = cuts + (IngredientCatalog.Get(item.IngredientId).Chop and 1 or 0)
    end

    return math.max(1, math.clamp(#recipe.Ingredients + 1, KitchenRules.MIN_CHECKS, KitchenRules.MAX_CHECKS) - cuts)
end

-- 0 to 3, for the first time that a player makes a dish. The arguments are from Judge.
function KitchenRules.GetStars(quality, problem, grade)
    if problem or quality < 0.5 then
        return 0
    end

    -- Dishes without a skill check, like a cold drink, only have to be right.
    return ({ PERFECT = 3, GOOD = 2, COMMON = 1, POOR = 0 })[grade and grade.Name or "PERFECT"]
end

-- One of SkillCheck.GRADES for all skill checks of a dish, or nil if there were none.
-- Overcooked food is always the last one.
function KitchenRules.GetGrade(plate)
    local hits, checks = 0, 0

    for _, item in ipairs(plate) do
        if item.IsOvercooked then
            return SkillCheck.GRADES[#SkillCheck.GRADES]
        end

        hits = hits + (item.Hits or 0)
        checks = checks + (item.Checks or 0)
    end

    return checks > 0 and SkillCheck.GetGrade(hits / checks) or nil
end

-- { [id] = true } for the special stations among the furniture of a restaurant
function KitchenRules.GetSpecials(furniture)
    local specials = {}

    for _, entry in ipairs(furniture) do
        if FurnitureCatalog.Get(entry.Id).Special then
            specials[entry.Id] = true
        end
    end

    return specials
end

-- Does this ingredient go into the pan? The machine only makes the coffee; milk and ice
-- are added on the plate.
function KitchenRules.NeedsHeat(recipe, id)
    if recipe.Method == "Brew" then
        return id == "coffee"
    end

    if recipe.Method == "Boil" and IngredientCatalog.Get(id).NoBoil then
        return false
    end

    return recipe.Method ~= "Fresh"
end

-- The special station for a step of this recipe, or nil. The restaurant may not have it.
function KitchenRules.GetSpecial(recipe, step)
    if step == "Stove" then
        if recipe.Method == "Boil" then
            for _, item in ipairs(recipe.Ingredients) do
                if item.IngredientId == "noodle" or item.IngredientId == "pasta" then
                    return "NoodlePot"
                end
            end
        end

        return COOKERS[recipe.Method]
    end

    for _, item in ipairs(recipe.Ingredients) do
        local ingredient = IngredientCatalog.Get(item.IngredientId)

        if ingredient.Special and step == ((ingredient.Chop or ingredient.Mix) and "Prep" or "Storage") then
            return ingredient.Special
        end
    end
end

function KitchenRules.GetDoneness(heat)
    if heat < READY then
        return heat < RAW and "Raw" or "Almost ready"
    elseif heat < BURNING then
        return "READY"
    end

    return heat < BURNT and "Burning!" or "Burnt"
end

local function getHeatScore(heat)
    if heat < RAW then
        return 0.1
    elseif heat < READY then
        return 0.1 + 0.9 * (heat - RAW) / (READY - RAW)
    elseif heat < BURNING then
        return 1
    end

    return math.max(0, 1 - (heat - BURNING) / (BURNT - BURNING))
end

local function find(items, id)
    for _, item in ipairs(items) do
        if item.Id == id then
            return item
        end
    end
end

local VERBS = { Grinder = { "grind", "ground" }, Mixer = { "mix", "mixed" } }

-- form 1: "chop", form 2: "cut", as in "nobody cut it"
local function getCutVerb(id, form)
    return (VERBS[IngredientCatalog.Get(id).Special or ""] or { "chop", "cut" })[form]
end

-- Does it have to be cut, ground or mixed first? See GetGuide for has.
function KitchenRules.NeedsPrep(id, has)
    local ingredient = IngredientCatalog.Get(id)

    return ingredient.Chop or ingredient.Mix and has[ingredient.Special] or false
end

-- Compares a plate with the recipe. Returns the quality from 0 to 1 and what the
-- customer would complain about first, or nil, and the grade of the
-- cooking, or nil if this dish had no skill checks.
function KitchenRules.Judge(recipe, plate)
    local total = 0
    local isSpoiled = false
    local problem

    for _, wanted in ipairs(recipe.Ingredients) do
        local item = find(plate, wanted.IngredientId)
        local needsHeat = KitchenRules.NeedsHeat(recipe, wanted.IngredientId)
        local name = wanted.Name:lower()

        if not item then
            problem = problem or "Where is the " .. name .. "?"
        else
            local score = 1

            if needsHeat then
                score = getHeatScore(item.Heat)

                if score < 0.5 then
                    isSpoiled = true
                    problem = problem or "The " .. name .. (item.Heat < READY and " is raw!" or " is burnt!")
                elseif item.Method ~= recipe.Method then
                    score = score * 0.5
                    problem = problem or "I ordered this " .. recipe.Method:lower() .. "!"
                elseif item.IsOvercooked then
                    problem = problem or "The " .. name .. " is overcooked!"
                end
            end

            if IngredientCatalog.Get(item.Id).Chop and not item.Chopped then
                score = score * 0.6
                problem = problem or "Nobody " .. getCutVerb(item.Id, 2) .. " the " .. name .. "."
            end

            total = total + score
        end
    end

    local grade = KitchenRules.GetGrade(plate)
    local quality = total / #recipe.Ingredients * (grade and grade.Quality or PLAIN_QUALITY)

    if isSpoiled then
        quality = math.min(quality, SPOILED_QUALITY)
    end

    for _, item in ipairs(plate) do
        local wanted = false

        for _, ingredient in ipairs(recipe.Ingredients) do
            wanted = wanted or ingredient.IngredientId == item.Id
        end

        if not wanted then
            quality = quality - EXTRA_PENALTY
            problem = problem or "Why is there " .. IngredientCatalog.Get(item.Id).Name:lower() .. " in it?"
        end
    end

    return math.clamp(quality, 0, 1), problem, grade
end

-- Is this item done, so that it can go on the plate?
function KitchenRules.IsPrepared(recipe, item)
    return (item.Chopped or not IngredientCatalog.Get(item.Id).Chop)
        and (not KitchenRules.NeedsHeat(recipe, item.Id) or item.Heat >= READY)
end

-- What to do next for a bill. places: { Hands, Plate, Board, Pan, Friends }, each a list
-- of items. has: { [special station] = true } for those in this restaurant.
-- Returns the step, a sentence, one line per ingredient, and the special station for the
-- step, or nil for the ordinary one. A line is { Id, Name, State, Done, IsMissing, Prep, Heat,
-- Place, Special, OnBoard }: Prep and Heat are if it has to be cut and cooked at all, and Place
-- and Special are the station where it goes next, or nil while it is there.
function KitchenRules.GetGuide(recipe, places, has)
    local todo = { Take = {}, Chop = {}, Heat = {}, Plate = {} }
    local lines = {}
    local onBoard, inPan, withFriend, isBurnt
    local cooker = KitchenRules.GetSpecial(recipe, "Stove")
    cooker = has[cooker or ""] and cooker or nil

    for _, wanted in ipairs(recipe.Ingredients) do
        local id = wanted.IngredientId
        local ingredient = IngredientCatalog.Get(id)
        local item = find(places.Hands, id)
        local line = {
            Id = id, Name = wanted.Name .. " x" .. wanted.Quantity, Done = false,
            Prep = KitchenRules.NeedsPrep(id, has), Heat = KitchenRules.NeedsHeat(recipe, id),
        }
        local job = { Name = wanted.Name, Id = id, Special = has[ingredient.Special or ""] and ingredient.Special or nil }

        if find(places.Plate, id) then
            line.State, line.Done = "on the plate", true
        elseif not item and find(places.Board, id) then
            line.State, line.OnBoard, onBoard = "being " .. getCutVerb(id, 2), true, job
        elseif not item and find(places.Pan, id) then
            line.State, inPan = "cooking", true
        elseif not item and find(places.Friends, id) then
            line.State, withFriend = "a friend has it", true
        elseif not item then
            -- Beans and flour come from the fridge; their special station is for later.
            job.Special = not ingredient.Chop and not ingredient.Mix and job.Special or nil
            line.IsMissing, line.Place, line.Special = true, "Storage", job.Special
            line.State = job.Special and "take it from the cake cabinet" or "take it from the fridge"
            table.insert(todo.Take, job)
        else
            isBurnt = isBurnt or item.Heat >= BURNT

            if line.Prep and not item.Chopped then
                line.State, line.Place, line.Special = getCutVerb(id, 1) .. " it", "Prep", job.Special
                table.insert(todo.Chop, job)
            elseif line.Heat and item.Heat < READY then
                line.State, line.Place, line.Special = recipe.Method:lower() .. " it", "Stove", cooker
                table.insert(todo.Heat, job)
            else
                line.State, line.Place = "put it on a plate", "Plate"
                table.insert(todo.Plate, job)
            end
        end

        table.insert(lines, line)
    end

    -- The names of all jobs at the same station as the first one, and that station
    local function getJobs(jobs)
        local names = {}

        for _, job in ipairs(jobs) do
            if job.Special == jobs[1].Special then
                table.insert(names, job.Name)
            end
        end

        return table.concat(names, ", "), jobs[1].Special
    end

    if isBurnt then
        return nil, "It is burnt! THROW IT AWAY and start again, or plate it for half the price", lines
    elseif #todo.Take > 0 then
        local names, special = getJobs(todo.Take)
        return "Storage", "Take: " .. names, lines, special
    elseif onBoard then
        return "Prep", "Hit the gold or the green zone: " .. onBoard.Name, lines, onBoard.Special
    elseif #todo.Chop > 0 then
        local names, special = getJobs(todo.Chop)
        return "Prep", getCutVerb(todo.Chop[1].Id, 1):gsub("^%l", string.upper) .. ": " .. names, lines, special
    elseif #todo.Heat > 0 then
        return "Stove", recipe.Method .. ": " .. (getJobs(todo.Heat)), lines, cooker
    elseif inPan then
        return "Stove", "Hit the gold or the green zone. Take it off when it is READY", lines, cooker
    elseif #todo.Plate > 0 then
        return "Plate", "Put on a plate: " .. (getJobs(todo.Plate)), lines
    elseif withFriend then
        return nil, "Your friend has the rest", lines
    end

    if recipe.IsForCase then
        return "Case", "Put it in the display case", lines
    end

    return "Serve", "Serve the highlighted customer", lines
end

-- How to make a dish, for the recipe book: a list of sentences. See GetGuide for has.
function KitchenRules.Describe(recipe, has)
    local take, cut, heat = {}, {}, {}
    local steps = {}

    local function add(list, key, item)
        list[key] = list[key] or {}
        table.insert(list[key], item.Name)
    end

    for _, item in ipairs(recipe.Ingredients) do
        local ingredient = IngredientCatalog.Get(item.IngredientId)
        local special = has[ingredient.Special or ""] and ingredient.Special or nil

        add(take, not ingredient.Chop and not ingredient.Mix and special or "Fridge", item)

        if KitchenRules.NeedsPrep(item.IngredientId, has) then
            add(cut, special or "PrepCounter", item)
        end

        if KitchenRules.NeedsHeat(recipe, item.IngredientId) then
            table.insert(heat, item.Name)
        end
    end

    for _, step in ipairs({
        { "Take from the ", take.Fridge, "Fridge" }, { "Take from the ", take.DisplayCase, "DisplayCase" },
        { "Cut at the ", cut.PrepCounter, "PrepCounter" }, { "Grind in the ", cut.Grinder, "Grinder" },
        { "Mix in the ", cut.Mixer, "Mixer" },
    }) do
        if step[2] then
            table.insert(steps, step[1] .. FurnitureCatalog.Get(step[3]).Name:lower() .. ": " .. table.concat(step[2], ", "))
        end
    end

    if #heat > 0 then
        local cooker = KitchenRules.GetSpecial(recipe, "Stove")
        cooker = FurnitureCatalog.Get(has[cooker or ""] and cooker or "Stove").Name:lower()

        table.insert(steps, string.format("%s on the %s for %d seconds: %s", recipe.Method, cooker,
            math.floor(KitchenRules.GetCookSeconds(recipe) + 0.5), table.concat(heat, ", ")))
    end

    table.insert(steps, "Put everything on a plate and serve it")

    return steps
end

return KitchenRules
