
-- Pure rules for hands-on cooking, so tests can run it directly.
-- A food item is { Id, Quantity, Chopped, Heat, Method, Hits }.
-- Heat 1 is just cooked; Method is how it was heated last, and
-- Hits is how many skill checks went well in the pan.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local IngredientCatalog = require(script.Parent.IngredientCatalog)
local SkillCheck = require(ReplicatedStorage.Shared.SkillCheck)

local KitchenRules = {
    CUTS = 3,
    READY = 1,
    BURNING = 2,
    BURNT = 3,
    COOK_SECONDS = { Fry = 8, Boil = 12, Grill = 9, Bake = 14 },
}

local RAW = 0.6
local READY, BURNING, BURNT = KitchenRules.READY, KitchenRules.BURNING, KitchenRules.BURNT
local EXTRA_PENALTY = 0.2
local SPOILED_QUALITY = 0.3 -- at most, when something is raw or burnt
local SKILL_SHARE = 0.15 -- part of the quality that needs skill checks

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

-- Compares a plate with the recipe. Returns the quality from 0 to 1 and what the
-- customer would complain about first, or nil, and the part (0 to 1) of the skill
-- checks that were hit.
function KitchenRules.Judge(recipe, plate)
    local total, hits = 0, 0
    local isSpoiled = false
    local problem

    for _, wanted in ipairs(recipe.Ingredients) do
        local item = find(plate, wanted.IngredientId)
        local name = wanted.Name:lower()

        if not item then
            problem = problem or "Where is the " .. name .. "?"
        else
            local score = 1
            hits = hits + (item.Hits or 0)

            if recipe.Method ~= "Fresh" then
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
                problem = problem or "Nobody cut the " .. name .. "."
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

    local skill = math.min(hits / #recipe.Ingredients / SkillCheck.GetRounds(recipe), 1)

    return math.clamp(quality, 0, 1), problem, skill
end

-- Is this item done, so that it can go on the plate?
function KitchenRules.IsPrepared(recipe, item)
    return (item.Chopped or not IngredientCatalog.Get(item.Id).Chop)
        and (recipe.Method == "Fresh" or item.Heat >= READY)
end

-- What to do next for a bill. places: { Hands, Plate, Board, Pan, Friends }, each a list
-- of items. Returns the station, a sentence, and one { Name, State, Done } per ingredient.
function KitchenRules.GetGuide(recipe, places)
    local todo = { Take = {}, Chop = {}, Heat = {}, Plate = {} }
    local lines = {}
    local onBoard, inPan, withFriend

    for _, wanted in ipairs(recipe.Ingredients) do
        local id = wanted.IngredientId
        local item = find(places.Hands, id)
        local state
        local done = false

        if find(places.Plate, id) then
            state, done = "on the plate", true
        elseif item then
            if IngredientCatalog.Get(id).Chop and not item.Chopped then
                state = "chop it"
                table.insert(todo.Chop, wanted.Name)
            elseif recipe.Method ~= "Fresh" and item.Heat < READY then
                state = recipe.Method:lower() .. " it"
                table.insert(todo.Heat, wanted.Name)
            else
                state = "put it on a plate"
                table.insert(todo.Plate, wanted.Name)
            end
        elseif find(places.Board, id) then
            state, onBoard = "on the board", true
        elseif find(places.Pan, id) then
            state, inPan = "cooking", true
        elseif find(places.Friends, id) then
            state, withFriend = "a friend has it", true
        else
            state = "take it from the fridge"
            table.insert(todo.Take, wanted.Name)
        end

        table.insert(lines, { Id = id, IsMissing = state == "take it from the fridge", Name = wanted.Name .. " x" .. wanted.Quantity, State = state, Done = done })
    end

    if #todo.Take > 0 then
        return "Storage", "Take from the fridge: " .. table.concat(todo.Take, ", "), lines
    elseif onBoard then
        return "Prep", "Keep chopping", lines
    elseif #todo.Chop > 0 then
        return "Prep", "Chop: " .. table.concat(todo.Chop, ", "), lines
    elseif #todo.Heat > 0 then
        return "Stove", recipe.Method .. ": " .. table.concat(todo.Heat, ", "), lines
    elseif inPan then
        return "Stove", "Press E in the green zone. Take it off when it is READY", lines
    elseif #todo.Plate > 0 then
        return "Plate", "Put on a plate: " .. table.concat(todo.Plate, ", "), lines
    elseif withFriend then
        return nil, "Your friend has the rest", lines
    end

    return "Serve", "Serve the highlighted customer", lines
end

return KitchenRules
