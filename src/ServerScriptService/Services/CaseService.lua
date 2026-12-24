
-- The display case: dishes that are cooked ahead, and the people from the street who buy
-- one to take away. profile.Case is a list of { RecipeId, Name, Price, Plate, Quality, Left },
-- shared by all cases of the restaurant. Plate is the food items, see KitchenRules.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CookingRules = require(script.Parent.CookingRules)
local DishModel = require(ReplicatedStorage.Shared.DishModel)
local GoalService = require(script.Parent.GoalService)
local LayoutRules = require(ReplicatedStorage.Shared.LayoutRules)
local Ledger = require(script.Parent.Ledger)
local Looks = require(script.Parent.Looks)
local Npc = require(script.Parent.Npc)
local RestaurantProfileService = require(script.Parent.RestaurantProfileService)
local Sounds = require(script.Parent.Sounds)
local Stock = require(script.Parent.Stock)

local CaseService = {
    BATCH = 4, -- portions that are cooked at once
    MAX_KINDS = 3,
}

local PRICE = 0.8 -- part of the menu price
local BAD_QUALITY = 0.5 -- below this it is half the price again
local WALK_SPEED = 12
local CHOOSE_SECONDS = 1.5
local DISH_SCALE = 0.33

local nextShopperAt = {} -- [restaurant model] = os.clock()

-- With more stars more people drop in: every 40 to 20 seconds.
local function getInterval(stars)
    return 45 - 5 * math.clamp(stars, 1, 5)
end

local function findStation(model)
    for _, station in ipairs(CollectionService:GetTagged("KitchenStation")) do
        if station:GetAttribute("Step") == "Case" and station:IsDescendantOf(model) then
            return station
        end
    end
end

local function show(model, profile)
    local station = findStation(model)

    if not station then
        return
    end

    local old = station:FindFirstChild("Dishes")

    if old then
        old:Destroy()
    end

    local folder = Instance.new("Folder")
    folder.Name = "Dishes"

    for column, entry in ipairs(profile.Case) do
        for index = 0, entry.Left - 1 do
            -- Two on the lower shelf, two on the upper one
            local place = CFrame.new((column - 2) * 1.2, index < 2 and -1.13 or -0.33, index % 2 * 0.8 - 0.4)

            DishModel.PutDown(folder, entry.Plate, nil,
                station.CFrame * (place - place.Position + place.Position * LayoutRules.SCALE), DISH_SCALE * LayoutRules.SCALE)
        end
    end

    folder.Parent = station
end

-- For the window at the case
function CaseService:Describe(profile)
    local inside, dishes = {}, {}

    for _, entry in ipairs(profile.Case) do
        table.insert(inside, { Name = entry.Name, Price = math.floor(entry.Price * PRICE), Left = entry.Left })
    end

    for _, recipe in ipairs(profile.Menu.Items) do
        if not CookingRules.IsDrink(recipe) then
            local batch, problem = CaseService:GetBatch(profile, recipe.RecipeId)
            table.insert(dishes, { RecipeId = recipe.RecipeId, Recipe = recipe, CanCook = batch ~= nil, Problem = problem })
        end
    end

    return { Inside = inside, Dishes = dishes, Batch = CaseService.BATCH, MaxKinds = CaseService.MAX_KINDS }
end

-- The recipe for a whole batch, or nil and why not
function CaseService:GetBatch(profile, recipeId)
    local recipe

    for _, item in ipairs(profile.Menu.Items) do
        recipe = recipe or item.RecipeId == recipeId and not CookingRules.IsDrink(item) and item
    end

    if not recipe then
        return nil, "That is not on your menu"
    end

    for _, entry in ipairs(profile.Case) do
        if entry.RecipeId == recipeId then
            return nil, "Already in the display case"
        end
    end

    if #profile.Case >= CaseService.MAX_KINDS then
        return nil, "The display case is full"
    end

    local batch = table.clone(recipe)
    batch.IsForCase = true
    batch.Ingredients = {}

    for index, item in ipairs(recipe.Ingredients) do
        batch.Ingredients[index] = table.clone(item)
        batch.Ingredients[index].Quantity = item.Quantity * CaseService.BATCH
    end

    if not Stock.CanMake(Stock.Of(profile), batch) then
        return nil, "Not enough ingredients for " .. CaseService.BATCH
    end

    return batch
end

function CaseService:Fill(model, profile, recipe, plate, quality)
    table.insert(profile.Case, {
        RecipeId = recipe.RecipeId, Name = recipe.Name, Price = recipe.Price, Plate = plate, Quality = quality,
        Left = CaseService.BATCH,
    })
    show(model, profile)
end

---------------------------------------------------------------- the people who buy

-- The path to the front of a case, the case, and the direction to it on the plan
local function findPath(building)
    for _, entry in ipairs(building.Furniture) do
        if entry.Id == "ServingCase" then
            local x, z = LayoutRules.GetCenter(entry.Id, entry.X, entry.Z, entry.R)
            local angle = math.rad(entry.R * 90)
            local path = LayoutRules.FindPath(
                building, entry, x - math.sin(angle) * LayoutRules.CELL, z - math.cos(angle) * LayoutRules.CELL
            )

            if path then
                return path, Vector3.new(math.sin(angle), 0, math.cos(angle))
            end
        end
    end
end

-- One portion of any dish. Returns its entry.
local function sell(model, profile)
    local index = math.random(#profile.Case)
    local entry = profile.Case[index]
    local amount = math.floor(entry.Price * PRICE * (entry.Quality < BAD_QUALITY and 0.5 or 1))

    entry.Left -= 1

    if entry.Left <= 0 then
        table.remove(profile.Case, index)
    end

    profile.Business.Balance += amount
    Ledger.Sell(profile, entry.Name, amount)
    GoalService:Count(Players:GetPlayerByUserId(profile.Identity.OwnerUserId), "Sell")
    show(model, profile)

    return entry
end

local function visit(model, profile, path, direction)
    local outside = LayoutRules.ToWorld(model, LayoutRules.CELL / 2, 3.5, LayoutRules.STREET_Z)
    local npc, humanoid = Npc.Create(model, "Shopper", outside, WALK_SPEED, Looks.Random())

    if Npc.Walk(npc, humanoid, Npc.ToPoints(model, path)) then
        Npc.Face(npc, LayoutRules.ToDirection(model, direction.X, direction.Z))
        Npc.Say(npc, "🤔")
        task.wait(CHOOSE_SECONDS)

        if npc:IsDescendantOf(Workspace) then
            if #profile.Case > 0 then
                local entry = sell(model, profile)

                Npc.Say(npc, entry.Quality < BAD_QUALITY and "😕 Hmm..." or "😋 " .. entry.Name .. "!")
                Sounds.Play(npc.HumanoidRootPart, "Pay")
                humanoid:EquipTool(DishModel.CreateTool("Dish", entry.Plate, DishModel.GetContainer(entry.Plate)))
            else
                Npc.Say(npc, "😕 Sold out!")
            end

            local points = Npc.ToPoints(model, path)
            local back = { outside }

            for _, point in ipairs(points) do
                table.insert(back, 1, point)
            end

            Npc.Walk(npc, humanoid, back)
        end
    end

    npc:Destroy()
end

local function trySpawn(model, profile)
    if #profile.Case == 0 or os.clock() < (nextShopperAt[model] or 0) then
        return
    end

    nextShopperAt[model] = os.clock() + getInterval(profile.Ratings.Stars) * (0.8 + math.random() * 0.4)

    local path, direction = findPath(profile.Building)

    if path then
        task.spawn(visit, model, profile, path, direction)
    end
end

function CaseService:Init()
    CollectionService:GetInstanceAddedSignal("KitchenStation"):Connect(function(station)
        if station:GetAttribute("Step") ~= "Case" then
            return
        end

        -- After the whole shop is there
        task.delay(0.1, function()
            local model = Workspace.Restaurants:FindFirstChild("Restaurant_" .. station:GetAttribute("OwnerUserId"))
            local profile = model and RestaurantProfileService:GetRestaurant(model:GetAttribute("RestaurantId"))

            if profile then
                show(model, profile)
            end
        end)
    end)

    task.spawn(function()
        while true do
            task.wait(1)

            for model in pairs(nextShopperAt) do
                if not model:IsDescendantOf(Workspace) then
                    nextShopperAt[model] = nil
                end
            end

            for _, model in ipairs(Workspace.Restaurants:GetChildren()) do
                local profile = RestaurantProfileService:GetRestaurant(model:GetAttribute("RestaurantId"))

                if profile and model:GetAttribute("IsOpen") then
                    trySpawn(model, profile)
                end
            end
        end
    end)

    print("[Case] Service initialized")
end

return CaseService
