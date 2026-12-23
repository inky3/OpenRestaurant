
-- Pure rules for hands-on cooking, so tests can run it directly.
-- A food item is { Id, Quantity, Chopped, Heat, Method, Hits }.
-- Heat 1 is just cooked; Method is how it was heated last, and
-- Hits is how many skill checks went well in the pan; a check that was not perfect
-- counts for less than one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local IngredientCatalog = require(script.Parent.IngredientCatalog)
local SkillCheck = require(ReplicatedStorage.Shared.SkillCheck)

local KitchenRules = {
    CUTS = 3,
    READY = 1,
    BURNING = 2,
    BURNT = 3,
    COOK_SECONDS = { Fry = 10, Boil = 12, Grill = 11, Bake = 14, Brew = 10, Heat = 9 },
}

-- The special station (see FurnitureCatalog) that suits a method best
local COOKERS = { Bake = "Oven", Brew = "CoffeeMachine", Heat = "Microwave" }

local RAW = 0.6
local READY, BURNING, BURNT = KitchenRules.READY, KitchenRules.BURNING, KitchenRules.BURNT
local EXTRA_PENALTY = 0.2
local SPOILED_QUALITY = 0.3 -- at most, when something is raw or burnt
local SKILL_SHARE = 0.15 -- part of the quality that needs skill checks

-- Does this ingredient go into the pan? The machine only makes the coffee; milk and ice
-- are added on the plate.
function KitchenRules.NeedsHeat(recipe, id)
    if recipe.Method == "Brew" then
        return id == "coffee"
    end

    return recipe.Method ~= "Fresh"
end

-- The special station for a step of this recipe, or nil. The restaurant may not have it.
function KitchenRules.GetSpecial(recipe, step)
    if step == "Stove" then
        if recipe.Method == "Boil" then
            for _, item in ipairs(recipe.Ingredients) do
                if item.IngredientId == "noodle" then
                    return "NoodlePot"
                end
            end
        end

        return COOKERS[recipe.Method]
    end

    for _, item in ipairs(recipe.Ingredients) do
        local ingredient = IngredientCatalog.Get(item.IngredientId)

        if ingredient.Special and step == (ingredient.Chop and "Prep" or "Storage") then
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

local function getCutVerb(id, grind, chop)
    return IngredientCatalog.Get(id).Special == "Grinder" and grind or chop
end

-- Compares a plate with the recipe. Returns the quality from 0 to 1 and what the
-- customer would complain about first, or nil, and the part (0 to 1) of the skill
-- checks that were hit.
function KitchenRules.Judge(recipe, plate)
    local total, hits, heated = 0, 0, 0
    local isSpoiled = false
    local problem

    for _, wanted in ipairs(recipe.Ingredients) do
        local item = find(plate, wanted.IngredientId)
        local needsHeat = KitchenRules.NeedsHeat(recipe, wanted.IngredientId)
        heated = heated + (needsHeat and 1 or 0)
        local name = wanted.Name:lower()

        if not item then
            problem = problem or "Where is the " .. name .. "?"
        else
            local score = 1
            hits = hits + (item.Hits or 0)

            if needsHeat then
                score = getHeatScore(item.Heat)
                    * (1 - SKILL_SHARE + SKILL_SHARE * math.min((item.Hits or 0) / SkillCheck.GetRounds(recipe), 1))

                if score < 0.5 then
                    isSpoiled = true
                    problem = problem or "The " .. name .. (item.Heat < READY and " is raw!" or " is burnt!")
                elseif item.Method ~= recipe.Method then
                    score = score * 0.5
                    problem = problem or "I ordered this " .. recipe.Method:lower() .. "!"
                end
            end

            if IngredientCatalog.Get(item.Id).Chop and not item.Chopped then
                score = score * 0.6
                problem = problem or "Nobody " .. getCutVerb(item.Id, "ground", "cut") .. " the " .. name .. "."
            end

            total = total + score
        end
    end

    local quality = total / #recipe.Ingredients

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

    local skill = heated > 0 and math.min(hits / heated / SkillCheck.GetRounds(recipe), 1) or 0

    return math.clamp(quality, 0, 1), problem, skill
end

-- Is this item done, so that it can go on the plate?
function KitchenRules.IsPrepared(recipe, item)
    return (item.Chopped or not IngredientCatalog.Get(item.Id).Chop)
        and (not KitchenRules.NeedsHeat(recipe, item.Id) or item.Heat >= READY)
end

-- What to do next for a bill. places: { Hands, Plate, Board, Pan, Friends }, each a list
-- of items. has: { [special station] = true } for those in this restaurant.
-- Returns the step, a sentence, one { Id, Name, State, Done, IsMissing, Special } per
-- ingredient, and the special station for the step, or nil for the ordinary one.
function KitchenRules.GetGuide(recipe, places, has)
    local todo = { Take = {}, Chop = {}, Heat = {}, Plate = {} }
    local lines = {}
    local onBoard, inPan, withFriend
    local cooker = KitchenRules.GetSpecial(recipe, "Stove")
    cooker = has[cooker or ""] and cooker or nil

    for _, wanted in ipairs(recipe.Ingredients) do
        local id = wanted.IngredientId
        local ingredient = IngredientCatalog.Get(id)
        local item = find(places.Hands, id)
        local line = { Id = id, Name = wanted.Name .. " x" .. wanted.Quantity, Done = false }
        local job = { Name = wanted.Name, Id = id, Special = has[ingredient.Special or ""] and ingredient.Special or nil }

        if find(places.Plate, id) then
            line.State, line.Done = "on the plate", true
        elseif item then
            if ingredient.Chop and not item.Chopped then
                line.State = getCutVerb(id, "grind", "chop") .. " it"
                table.insert(todo.Chop, job)
            elseif KitchenRules.NeedsHeat(recipe, id) and item.Heat < READY then
                line.State = recipe.Method:lower() .. " it"
                table.insert(todo.Heat, job)
            else
                line.State = "put it on a plate"
                table.insert(todo.Plate, job)
            end
        elseif find(places.Board, id) then
            line.State, onBoard = "being cut", job
        elseif find(places.Pan, id) then
            line.State, inPan = "cooking", true
        elseif find(places.Friends, id) then
            line.State, withFriend = "a friend has it", true
        else
            -- Beans come from the fridge; their special station is for grinding.
            job.Special = not ingredient.Chop and job.Special or nil
            line.IsMissing, line.Special = true, job.Special
            line.State = job.Special and "take it from the cake display" or "take it from the fridge"
            table.insert(todo.Take, job)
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

    if #todo.Take > 0 then
        local names, special = getJobs(todo.Take)
        return "Storage", "Take: " .. names, lines, special
    elseif onBoard then
        return "Prep", "Keep going: " .. onBoard.Name, lines, onBoard.Special
    elseif #todo.Chop > 0 then
        local names, special = getJobs(todo.Chop)
        return "Prep", getCutVerb(todo.Chop[1].Id, "Grind: ", "Chop: ") .. names, lines, special
    elseif #todo.Heat > 0 then
        return "Stove", recipe.Method .. ": " .. (getJobs(todo.Heat)), lines, cooker
    elseif inPan then
        return "Stove", "Hit the green zone each time. Take it off when it is READY", lines, cooker
    elseif #todo.Plate > 0 then
        return "Plate", "Put on a plate: " .. (getJobs(todo.Plate)), lines
    elseif withFriend then
        return nil, "Your friend has the rest", lines
    end

    return "Serve", "Serve the highlighted customer", lines
end

return KitchenRules
