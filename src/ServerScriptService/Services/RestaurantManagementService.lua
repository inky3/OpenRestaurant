
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService:WaitForChild("Services")

local Money = require(ReplicatedStorage.Shared.Money)
local RestaurantProfileService = require(
    Services:WaitForChild("RestaurantProfileService")
)

local PlayerProfileService = require(
    Services:WaitForChild("PlayerProfileService")
)

local RestaurantService = require(
    Services:WaitForChild("RestaurantService")
)

local IngredientCatalog = require(ReplicatedStorage.Shared.IngredientCatalog)

local CustomerService = require(
    Services:WaitForChild("CustomerService")
)

local EmployeeRules = require(
    Services:WaitForChild("EmployeeRules")
)

local DeliveryService = require(
    Services:WaitForChild("DeliveryService")
)

local EmployeeService = require(
    Services:WaitForChild("EmployeeService")
)

local GoalService = require(
    Services:WaitForChild("GoalService")
)

local Funnel = require(script.Parent.Funnel)
local Ledger = require(script.Parent.Ledger)
local HiringService = require(
    Services:WaitForChild("HiringService")
)

local KitchenService = require(
    Services:WaitForChild("KitchenService")
)

local CookingRules = require(
    Services:WaitForChild("CookingRules")
)

local BuildingService = require(
    Services:WaitForChild("BuildingService")
)

local FurnitureService = require(
    Services:WaitForChild("FurnitureService")
)

local LayoutRules = require(
    ReplicatedStorage.Shared.LayoutRules
)

local KitchenRules = require(
    Services:WaitForChild("KitchenRules")
)

local PlotService = require(
    Services:WaitForChild("PlotService")
)

local RecipeShop = require(
    Services:WaitForChild("RecipeShop")
)

local StandardMenu = require(
    Services:WaitForChild("StandardMenu")
)

local Stock = require(
    Services:WaitForChild("Stock")
)

local NameFilter = require(
    Services:WaitForChild("NameFilter")
)

local GameConfig = require(
    ReplicatedStorage.Shared.GameConfig
)

local RestaurantKinds = require(ReplicatedStorage.Shared.RestaurantKinds)

local RestaurantManagementService = {}

local remoteFunction

local MAX_RECIPE_INGREDIENTS = 10
local MAX_RECIPE_PRICE = 100000
local TEST_MONEY = 100000

-- Only while the restaurant is closed and empty
local BUILD_ACTIONS = {
    PlaceFurniture = true,
    MoveFurniture = true,
    SellFurniture = true,
    UpgradeFurniture = true,
    StoreFurniture = true,
    BuildFloor = true,
    BuildRoof = true,
    BuildWalls = true,
    Upgrade = true,
    BuyStorey = true,
    StartEdit = true,
    SaveEdit = true,
    CancelEdit = true,
    StartOver = true,
    SwitchRestaurant = true,
}

local STAFF_ACTIONS = { Hire = true, Decline = true, StartHiring = true, Fire = true, SetRole = true, SetWage = true }

local function describeStaff(employees)
    local result = {}

    for _, employee in ipairs(employees) do
        local description = EmployeeRules.Describe(employee)

        description.Key = EmployeeService:GetKey(employee)
        table.insert(result, description)
    end

    return result
end

local function getIngredientCost(recipe)
    local cost = 0

    for _, item in ipairs(recipe.Ingredients) do
        cost += item.Quantity * IngredientCatalog.GetPortionPrice(item.IngredientId)
    end

    return cost
end

-- Everything the recipe book shows about a dish
local function describeRecipe(profile, recipe)
    return {
        RecipeId = recipe.RecipeId,
        Name = recipe.Name,
        Method = recipe.Method,
        Ingredients = recipe.Ingredients,
        Price = recipe.Price,
        IngredientCost = getIngredientCost(recipe),
        IsSoldOut = not Stock.CanMake(Stock.Of(profile), recipe),
        FairPrice = math.floor(CookingRules.GetFairPrice(recipe)),
        Taste = CookingRules.GetTaste(recipe),
        Difficulty = KitchenRules.GetDifficulty(recipe),
        IsPopular = CookingRules.IsPopular(recipe, RestaurantKinds.Get(profile.Kind).Popular),
        IsNew = StandardMenu.IsLesson(profile, recipe),
        BestStars = profile.DishStars[recipe.RecipeId or ""],
        Steps = KitchenRules.Describe(recipe, KitchenRules.GetSpecials(profile.Building.Furniture)),
    }
end

local function describeMenu(profile)
    local menu = {}

    for _, recipe in ipairs(profile.Menu.Items) do
        table.insert(menu, describeRecipe(profile, recipe))
    end

    return menu
end

-- A recipe from the shop, the way it is on a menu
local function fromIdea(idea)
    local recipe = { Name = idea.Name, Method = idea.Method, Ingredients = {}, ShopId = idea.Id }

    for _, id in ipairs(idea.Ingredients) do
        table.insert(recipe.Ingredients, { IngredientId = id, Name = IngredientCatalog.Get(id).Name, Quantity = 1 })
    end

    return recipe
end

local function isOnMenu(profile, shopId)
    for _, recipe in ipairs(profile.Menu.Items) do
        if recipe.ShopId == shopId then
            return true
        end
    end

    return false
end

local function describeShop(profile)
    local result = {}

    for _, idea in ipairs(RecipeShop.All) do
        local entry = describeRecipe(profile, fromIdea(idea))
        entry.ShopId = idea.Id
        entry.Idea = idea.Idea
        entry.Cost = idea.Price
        entry.IsBought = profile.BoughtRecipes ~= nil and profile.BoughtRecipes[idea.Id] == true
        entry.IsOnMenu = isOnMenu(profile, idea.Id)
        entry.Asked = profile.Asked and profile.Asked[idea.Id]
        table.insert(result, entry)
    end

    for index, dish in pairs(StandardMenu.GetMissing(profile)) do
        local entry = describeRecipe(profile, fromIdea(dish))
        entry.ShopId = "Standard_" .. index
        entry.Idea = "One of your own dishes. It can come back at any time."
        entry.Cost = 0
        entry.IsBought = true
        table.insert(result, entry)
    end

    return result
end

local function getRestaurantData(player)
    local profiles = RestaurantProfileService:GetOwnedRestaurants(player)
    local result = {}
    local playerProfile = PlayerProfileService:GetProfile(player)
    local playerCash = playerProfile and playerProfile.Economy.Cash or 0

    for _, profile in ipairs(profiles) do
        table.insert(result, {
            RestaurantId = profile.Identity.RestaurantId,
            Name = profile.Identity.Name,
            Kind = profile.Kind,
            Slot = profile.Slot,
            Goals = GoalService:Describe(player),

            Balance = profile.Business.Balance,
            TotalRevenue = profile.Business.TotalRevenue,
            TotalExpenses = profile.Business.TotalExpenses,
            Today = Ledger.GetToday(profile),
            TotalOrders = profile.Business.TotalOrders,
            TotalCustomers = profile.Business.TotalCustomers,
            IsOpen = profile.Business.IsOpen,
            PlayerCash = playerCash,

            Menu = describeMenu(profile),
            RecipeShop = describeShop(profile),
            HasLessons = not StandardMenu.IsFinished(profile),
            Building = profile.Building,
            BuildingBefore = profile.BuildingBefore, -- only while they build
            SalesHistory = profile.SalesHistory,
            Transactions = profile.Transactions or {},

            Settings = profile.Settings,
            Ratings = profile.Ratings,
            Stars = profile.Ratings.Stars,
            Ingredients = DeliveryService:Describe(profile),
            MaxStock = Stock.MAX,
            Employees = describeStaff(profile.Employees),
            Roles = EmployeeRules.ROLES,
            WageStep = EmployeeRules.WAGE_STEP,
            Hiring = HiringService:Describe(workspace.Restaurants:FindFirstChild("Restaurant_" .. player.UserId), profile),
        })
    end

    return result
end

-- The hints on the player's screen use this.
local function updateMenuSize(player, profile)
    CookingRules.UpdateCap(profile)
    local model = workspace.Restaurants:FindFirstChild("Restaurant_" .. player.UserId)

    if model then
        model:SetAttribute("MenuSize", #profile.Menu.Items)
    end
end

-- What stops the restaurant from opening, or nil
local function getOpenProblem(profile)
    if #profile.Menu.Items == 0 then
        return "Add a dish to your recipe book first"
    elseif profile.BuildingBefore then
        return "Save your building first"
    end

    return LayoutRules.GetProblem(profile.Building)
end

-- Opening brings the first customer at once. dish is what they will order, or nil.
local function setOpen(player, profile, isOpen, dish)
    local model = workspace.Restaurants:FindFirstChild("Restaurant_" .. player.UserId)

    profile.Business.IsOpen = isOpen

    if model then
        model:SetAttribute("IsOpen", isOpen)

        if isOpen then
            Funnel.Reach(player, "Opened")
            CustomerService:InviteNow(model, dish)
        end
    end
end

local function isKind(id)
    return type(id) == "string" and RestaurantKinds.Get(id) ~= nil
end

-- What is wrong with the profile that a player chose, or nil. New ones need a kind.
local function getChoiceProblem(playerProfile, data)
    if not RestaurantProfileService:IsSlot(playerProfile, data.Slot) then
        return "Choose a profile"
    elseif not RestaurantProfileService:HasSave(playerProfile, data.Slot) and not isKind(data.Kind) then
        return "Choose what to open"
    end
end

local function isValidPrice(price)
    return type(price) == "number"
        and price == math.floor(price)
        and price >= 1
        and price <= MAX_RECIPE_PRICE
end

local function findRecipe(profile, recipeId)
    for index, recipe in ipairs(profile.Menu.Items) do
        if recipe.RecipeId == recipeId then
            return recipe, index
        end
    end
end

-- Checks what a player typed. Yields. Returns name, method, price and ingredients, or
-- false and the problem.
local function readRecipe(player, data)
    local submittedIngredients = data.Ingredients

    if not table.find(GameConfig.COOKING_METHODS, data.Method) then
        return false, "Choose a cooking method"
    end

    if not isValidPrice(data.Price) then
        return false, "Price must be a whole number between 1 and 100000"
    end

    if type(submittedIngredients) ~= "table"
        or #submittedIngredients < 1
        or #submittedIngredients > MAX_RECIPE_INGREDIENTS then
        return false, "Choose between 1 and 10 ingredients"
    end

    local recipeIngredients = {}
    local usedIds = {}

    for _, submitted in ipairs(submittedIngredients) do
        if type(submitted) ~= "table"
            or type(submitted.IngredientId) ~= "string" then
            return false, "Invalid recipe ingredient"
        end

        local ingredient = IngredientCatalog.Get(submitted.IngredientId)
        local quantity = submitted.Quantity

        if not ingredient or usedIds[submitted.IngredientId] then
            return false, "Invalid or duplicated ingredient"
        end

        if type(quantity) ~= "number"
            or quantity ~= math.floor(quantity)
            or quantity < 1
            or quantity > GameConfig.MAX_PORTIONS then
            return false, "Use 1 to " .. GameConfig.MAX_PORTIONS .. " portions of each ingredient"
        end

        -- Prototype rule: ingredients are unlimited and are not consumed.

        usedIds[ingredient.Id] = true

        table.insert(recipeIngredients, {
            IngredientId = ingredient.Id,
            Name = ingredient.Name,
            Quantity = quantity,
        })
    end

    local name, problem = NameFilter(player, data.Name, 2, 40)

    if not name then
        return false, problem
    end

    return name, CookingRules.GetMethod(data.Method, recipeIngredients), data.Price, recipeIngredients
end

local function isSameDish(recipe, name, method, ingredients)
    if recipe.Name ~= name or recipe.Method ~= method or #recipe.Ingredients ~= #ingredients then
        return false
    end

    local quantities = {}

    for _, item in ipairs(recipe.Ingredients) do
        quantities[item.IngredientId] = item.Quantity
    end

    for _, item in ipairs(ingredients) do
        if quantities[item.IngredientId] ~= item.Quantity then
            return false
        end
    end

    return true
end

function RestaurantManagementService:Init()
    remoteFunction = ReplicatedStorage:FindFirstChild(
        "RestaurantManagementFunction"
    )

    if not remoteFunction then
        remoteFunction = Instance.new("RemoteFunction")
        remoteFunction.Name = "RestaurantManagementFunction"
        remoteFunction.Parent = ReplicatedStorage
    end

    remoteFunction.OnServerInvoke = function(player, action, data)
        if type(action) ~= "string" then
            return false, "Invalid action"
        end

        if action == "GetData" then
            return true, getRestaurantData(player)
        end

        if type(data) ~= "table" then
            return false, "Invalid request"
        end

        if action == "GetSaves" or action == "ClaimPlot" then
            local playerProfile = PlayerProfileService:GetProfile(player)

            if not playerProfile then
                return false, "Try again in a moment"
            elseif action == "GetSaves" then
                return true, RestaurantProfileService:DescribeSaves(playerProfile)
            end

            local problem = getChoiceProblem(playerProfile, data)

            if problem then
                return false, problem
            end

            return PlotService:Claim(player, playerProfile, data.Slot, data.Kind)
        end

        if action == "CancelClaim" then
            player:SetAttribute("ClaimingPlot", nil)
            return true
        end

        local restaurantId = data.RestaurantId

        if type(restaurantId) ~= "string" then
            return false, "Invalid restaurant ID"
        end

        local profile = RestaurantProfileService:GetRestaurant(restaurantId)

        if not profile or profile.Identity.OwnerUserId ~= player.UserId then
            return false, "Restaurant not found or access denied"
        end

        if action == "Rename" then
            local success, result = RestaurantService:RenameRestaurant(
                player,
                restaurantId,
                data.Name
            )

            if not success then
                return false, result
            end

            return true, getRestaurantData(player)
        end

        if action == "ToggleOpen" then
            if type(data.IsOpen) ~= "boolean" then
                return false, "Invalid restaurant status"
            end

            local problem = data.IsOpen and getOpenProblem(profile)

            if problem then
                return false, problem
            end

            setOpen(player, profile, data.IsOpen)

            return true, getRestaurantData(player)
        end

        if BUILD_ACTIONS[action] then
            local model = workspace.Restaurants:FindFirstChild("Restaurant_" .. player.UserId)
            local playerProfile = PlayerProfileService:GetProfile(player)

            if not model or not playerProfile then
                return false, "Restaurant building not found"
            end

            if profile.Business.IsOpen or CustomerService:HasCustomers(model) then
                return false, "Close the restaurant and let the customers leave first"
            end

            if action == "SwitchRestaurant" then
                local choiceProblem = data.Slot == profile.Slot and "This one is open now"
                    or getChoiceProblem(playerProfile, data)

                if choiceProblem then
                    return false, choiceProblem
                end

                KitchenService:DropJob(player)
                PlotService:Switch(player, playerProfile, data.Slot, data.Kind)

                return true, getRestaurantData(player)
            end

            -- The same profile, empty again
            if action == "StartOver" then
                if not isKind(data.Kind) then
                    return false, "Choose what to open"
                end

                KitchenService:DropJob(player)
                RestaurantProfileService:DeleteSave(playerProfile, profile.Slot)
                PlotService:Switch(player, playerProfile, profile.Slot, data.Kind)

                return true, getRestaurantData(player)
            end

            if action == "StartEdit" then
                RestaurantProfileService:StartEdit(profile)
                return true, getRestaurantData(player)
            elseif not profile.BuildingBefore then
                return false, "Press BUILD first"
            elseif action == "CancelEdit" then
                RestaurantProfileService:CancelEdit(profile)
                model:SetAttribute("Level", profile.Building.Level)
                model:SetAttribute("Problem", LayoutRules.GetProblem(profile.Building))
                BuildingService:Build(model, profile.Building)

                return true, getRestaurantData(player)
            elseif action == "SaveEdit" then
                local bill, saveProblem = RestaurantProfileService:SaveEdit(profile)

                if not bill then
                    return false, saveProblem
                end

                for _, line in ipairs(bill.Lines) do
                    for _ = 1, line.Category == "Decoration" and line.What == "New" and line.Count or 0 do
                        GoalService:Count(player, "Decorate")
                    end
                end

                return true, getRestaurantData(player)
            end

            local success, problem

            local building = profile.Building

            if action == "PlaceFurniture" then
                success, problem = FurnitureService:Place(
                    model, building, profile.BuildingBefore, data.Id, data.X, data.Z, data.R, data.Uid
                )
            elseif action == "MoveFurniture" then
                success, problem = FurnitureService:Move(
                    model, building, data.Uid, data.X, data.Z, data.R
                )
            elseif action == "SellFurniture" then
                success, problem = FurnitureService:Sell(model, building, data.Uid)
            elseif action == "StoreFurniture" then
                success, problem = FurnitureService:Store(model, building, data.Uid)
            elseif action == "UpgradeFurniture" then
                success, problem = FurnitureService:Upgrade(model, building, data.Uid)
            elseif action == "BuildFloor" then
                success, problem = BuildingService:BuildCells(
                    model, building, "Floors", data.Cells, data.Id
                )
            elseif action == "BuildRoof" then
                success, problem = BuildingService:BuildCells(
                    model, building, "Roofs", data.Cells, data.Id
                )
            elseif action == "BuildWalls" then
                success, problem = BuildingService:BuildWalls(
                    model, building, data.Edges, data.Kind, data.Paper
                )
            elseif action == "BuyStorey" then
                success, problem = BuildingService:BuyStorey(building)
            else
                success, problem = BuildingService:Upgrade(model, building)
            end

            if not success then
                return false, problem
            end

            if action:match("Furniture$") then
                BuildingService:RedrawFloors(model, building)
            end

            model:SetAttribute("Problem", LayoutRules.GetProblem(building))

            return true, getRestaurantData(player)
        end

        if STAFF_ACTIONS[action] then
            local model = workspace.Restaurants:FindFirstChild("Restaurant_" .. player.UserId)

            if not model then
                return false, "Restaurant building not found"
            end

            local success, problem

            if action == "Hire" then
                success, problem = HiringService:Hire(model, profile, data.Id)

                if success then
                    Funnel.Reach(player, "Hired somebody")
                end
            elseif action == "Decline" then
                success, problem = HiringService:Decline(model, profile, data.Id)
            elseif action == "StartHiring" then
                success, problem = HiringService:Start(profile, data.Way, data.Minutes, data.Wish)
            elseif action == "Fire" then
                success, problem = EmployeeService:Fire(profile, data.Index)
            elseif action == "SetRole" then
                success, problem = EmployeeService:SetRole(profile, data.Index, data.Role, data.IsOn == true)
            else
                success, problem = EmployeeService:SetWage(profile, data.Index, data.Wage)
            end

            if not success then
                return false, problem
            end

            return true, getRestaurantData(player)
        end

        if action == "OrderIngredients" then
            local model = workspace.Restaurants:FindFirstChild("Restaurant_" .. player.UserId)
            local playerProfile = PlayerProfileService:GetProfile(player)

            if not model or not playerProfile then
                return false, "Restaurant building not found"
            end

            local success, problem = DeliveryService:Order(model, profile, playerProfile, data.Items, data.Speed)

            if not success then
                return false, problem
            end

            return true, getRestaurantData(player)
        end

        if action == "SetHelper" then
            local model = workspace.Restaurants:FindFirstChild("Restaurant_" .. player.UserId)
            local helper = type(data.UserId) == "number" and Players:GetPlayerByUserId(data.UserId)

            if not model or not helper or helper == player or type(data.IsHelper) ~= "boolean" then
                return false, "Player not found"
            end

            KitchenService:SetHelper(model, helper, data.IsHelper)
            return true, getRestaurantData(player)
        end

        if action == "Collect" then
            local amount = data.Amount

            if type(amount) ~= "number"
                or amount ~= amount
                or amount == math.huge
                or amount == -math.huge
                or amount ~= math.floor(amount)
                or amount < 1 then
                return false, "Enter a valid whole-number amount"
            end

            local playerProfile = PlayerProfileService:GetProfile(player)

            if not playerProfile then
                return false, "Player profile is unavailable"
            end

            if amount > profile.Business.Balance then
                return false, "Not enough restaurant funds"
            end

            RestaurantProfileService:Collect(profile, playerProfile, amount)

            print(
                "[RestaurantFinance] Collected:",
                amount,
                "Restaurant:",
                profile.Identity.Name,
                "Player:",
                player.Name
            )

            return true, getRestaurantData(player)
        end

        if action == "CreateRecipe" and not GameConfig.CUSTOM_DISHES then
            return false, "Your own dishes come with the next update"
        end

        if action == "CreateRecipe" then
            local name, method, price, ingredients = readRecipe(player, data)

            if not name then
                return false, method
            end

            -- Checked after readRecipe, because that yields.
            if #profile.Menu.Items >= GameConfig.MAX_MENU_ITEMS then
                return false, "Your menu is full. Delete a dish first"
            end

            local recipe = {
                RecipeId = HttpService:GenerateGUID(false),
                Name = name,
                Method = method,
                Price = price,
                Ingredients = ingredients,
                CreatedAt = os.time(),
            }

            table.insert(profile.Menu.Items, recipe)
            updateMenuSize(player, profile)

            if not getOpenProblem(profile) then
                setOpen(player, profile, true, recipe)
            end

            print(
                "[Recipe] Created:",
                recipe.Name,
                "Restaurant:",
                profile.Identity.Name
            )

            return true, getRestaurantData(player)
        end

        if action == "UpdateRecipe" then
            if not findRecipe(profile, data.RecipeId) then
                return false, "Recipe not found"
            end

            local name, method, price, ingredients = readRecipe(player, data)

            if not name then
                return false, method
            end

            local recipe, index = findRecipe(profile, data.RecipeId) -- readRecipe yields

            if not recipe then
                return false, "Recipe not found"
            end

            if isSameDish(recipe, name, method, ingredients) then
                recipe.Price = price
                return true, getRestaurantData(player)
            elseif not GameConfig.CUSTOM_DISHES then
                return false, "Changing dishes comes with the next update"
            end

            -- A new table: customers who already ordered still get the old dish.
            local changed = {
                RecipeId = recipe.RecipeId,
                ShopId = recipe.ShopId,
                Name = name,
                Method = method,
                Price = price,
                Ingredients = ingredients,
                CreatedAt = recipe.CreatedAt,
            }

            profile.Menu.Items[index] = changed
            StandardMenu.OnEdited(profile, recipe)
            updateMenuSize(player, profile)

            return true, getRestaurantData(player)
        end

        if action == "BuyRecipe" and type(data.ShopId) == "string" and data.ShopId:find("^Standard_%d+$") then
            if not StandardMenu.Restore(profile, tonumber(data.ShopId:match("%d+"))) then
                return false, "Recipe not found"
            end

            updateMenuSize(player, profile)
            return true, getRestaurantData(player)
        end

        if action == "BuyRecipe" then
            local idea = type(data.ShopId) == "string" and RecipeShop.Get(data.ShopId)
            local playerProfile = PlayerProfileService:GetProfile(player)

            if not idea or not playerProfile then
                return false, "Recipe not found"
            end

            if isOnMenu(profile, idea.Id) then
                return false, "You already have this dish"
            end

            if #profile.Menu.Items >= GameConfig.MAX_MENU_ITEMS then
                return false, "Your menu is full. Delete a dish first"
            end

            profile.BoughtRecipes = profile.BoughtRecipes or {}

            -- Once bought, a deleted dish can come back for free.
            if not profile.BoughtRecipes[idea.Id] then
                if playerProfile.Economy.Cash < idea.Price then
                    return false, "You need " .. Money(idea.Price) .. " in your wallet"
                end

                playerProfile.Economy.Cash -= idea.Price
                profile.BoughtRecipes[idea.Id] = true
                Stock.AddFirst(profile, fromIdea(idea))
            end

            local recipe = fromIdea(idea)
            recipe.RecipeId = HttpService:GenerateGUID(false)
            recipe.Price = math.floor(CookingRules.GetFairPrice(recipe))
            recipe.CreatedAt = os.time()
            table.insert(profile.Menu.Items, recipe)
            updateMenuSize(player, profile)

            return true, getRestaurantData(player)
        end

        if action == "DeleteRecipe" then
            local recipe, index = findRecipe(profile, data.RecipeId)

            if not index then
                return false, "Recipe not found"
            end

            table.remove(profile.Menu.Items, index)
            StandardMenu.OnDeleted(profile, recipe)
            updateMenuSize(player, profile)
            return true, getRestaurantData(player)
        end

        -- To try expensive things without playing for hours
        if action == "TestMoney" and RunService:IsStudio() then
            profile.Economy.Cash += TEST_MONEY
            return true, getRestaurantData(player)
        end

        if action == "SkipLessons" and RunService:IsStudio() then
            StandardMenu.Skip(profile)
            updateMenuSize(player, profile)
            return true, getRestaurantData(player)
        end

        return false, "Unknown action"
    end

    print("[RestaurantManagement] Initialized")
end

return RestaurantManagementService
