
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService:WaitForChild("Services")

local RestaurantProfileService = require(
    Services:WaitForChild("RestaurantProfileService")
)

local PlayerProfileService = require(
    Services:WaitForChild("PlayerProfileService")
)

local RestaurantService = require(
    Services:WaitForChild("RestaurantService")
)

local IngredientCatalog = require(
    Services:WaitForChild("IngredientCatalog")
)

local CustomerService = require(
    Services:WaitForChild("CustomerService")
)

local EmployeeRules = require(
    Services:WaitForChild("EmployeeRules")
)

local EmployeeService = require(
    Services:WaitForChild("EmployeeService")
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

local StandardMenu = require(
    Services:WaitForChild("StandardMenu")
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
local MAX_HISTORY = 50

-- Only while the restaurant is closed and empty
local BUILD_ACTIONS = {
    PlaceFurniture = true,
    MoveFurniture = true,
    SellFurniture = true,
    BuildFloor = true,
    BuildRoof = true,
    BuildWalls = true,
    Upgrade = true,
    BuyStorey = true,
    StartOver = true,
}
local UNLIMITED_INGREDIENT_STOCK = 999999

local function describeChefs(chefs)
    local result = {}

    for _, chef in ipairs(chefs) do
        local traits = {}

        for _, name in ipairs(chef.Traits) do
            table.insert(traits, (EmployeeRules.IsGoodTrait(name) and "+ " or "- ") .. name)
        end

        table.insert(result, {
            Name = chef.Name,
            Skill = chef.Skill,
            Fee = chef.Fee,
            Share = math.floor(EmployeeRules.GetStats(chef).Share * 100 + 0.5),
            Traits = table.concat(traits, "   "),
        })
    end

    return result
end

local function getRestaurantData(player)
    local profiles = RestaurantProfileService:GetOwnedRestaurants(player)
    local result = {}
    local playerProfile = PlayerProfileService:GetProfile(player)
    local playerCash = playerProfile and playerProfile.Economy.Cash or 0

    for _, profile in ipairs(profiles) do
        local displayedInventory = {}

        for _, ingredient in ipairs(IngredientCatalog.All) do
            displayedInventory[ingredient.Id] = UNLIMITED_INGREDIENT_STOCK
        end

        table.insert(result, {
            RestaurantId = profile.Identity.RestaurantId,
            Name = profile.Identity.Name,

            Balance = profile.Business.Balance,
            TotalRevenue = profile.Business.TotalRevenue,
            TotalExpenses = profile.Business.TotalExpenses,
            TotalOrders = profile.Business.TotalOrders,
            TotalCustomers = profile.Business.TotalCustomers,
            IsOpen = profile.Business.IsOpen,
            PlayerCash = playerCash,

            Menu = profile.Menu.Items,
            HasLessons = not StandardMenu.IsFinished(profile),
            Building = profile.Building,
            Inventory = displayedInventory,
            SalesHistory = profile.SalesHistory,
            Transactions = profile.Transactions or {},

            Settings = profile.Settings,
            Ratings = profile.Ratings,
            Stars = profile.Ratings.Stars,
            Employees = describeChefs(profile.Employees),
            Candidates = describeChefs(EmployeeService:GetCandidates(profile)),
        })
    end

    return result
end

local function getPublicCatalog()
    local result = {}

    for _, ingredient in ipairs(IngredientCatalog.All) do
        table.insert(result, {
            Id = ingredient.Id,
            Name = ingredient.Name,
            Category = ingredient.Category,
            Description = ingredient.Description,
            Price = ingredient.Price,
            Unit = ingredient.Unit,
            PortionSize = ingredient.PortionSize,
            Icon = ingredient.Icon,
        })
    end

    return result
end

-- The hints on the player's screen use this.
local function updateMenuSize(player, profile)
    local model = workspace.Restaurants:FindFirstChild("Restaurant_" .. player.UserId)

    if model then
        model:SetAttribute("MenuSize", #profile.Menu.Items)
    end
end

-- What stops the restaurant from opening, or nil
local function getOpenProblem(profile)
    if #profile.Menu.Items == 0 then
        return "Create a dish in the Menu tab first"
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
            CustomerService:InviteNow(model, dish)
        end
    end
end

local function isKind(id)
    return type(id) == "string" and RestaurantKinds.Get(id) ~= nil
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

        if action == "GetCatalog" then
            return true, getPublicCatalog()
        end

        if type(data) ~= "table" then
            return false, "Invalid request"
        end

        -- Before the first plot is claimed
        if action == "ChooseKind" then
            local playerProfile = PlayerProfileService:GetProfile(player)

            if not playerProfile or not isKind(data.Kind) then
                return false, "Try again in a moment"
            end

            playerProfile.NextKind = data.Kind
            player:SetAttribute("NeedsKind", nil)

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

            if action == "StartOver" then
                if not isKind(data.Kind) then
                    return false, "Unknown kind of restaurant"
                end

                RestaurantProfileService:StartOver(profile, data.Kind)
                model:SetAttribute("Level", profile.Building.Level)
                updateMenuSize(player, profile)
                BuildingService:Build(model, profile.Building)
                setOpen(player, profile, true)

                return true, getRestaurantData(player)
            end

            local success, problem

            local building = profile.Building

            if action == "PlaceFurniture" then
                success, problem = FurnitureService:Place(
                    model, building, playerProfile, data.Id, data.X, data.Z, data.R
                )
            elseif action == "MoveFurniture" then
                success, problem = FurnitureService:Move(
                    model, building, data.Uid, data.X, data.Z, data.R
                )
            elseif action == "SellFurniture" then
                success, problem = FurnitureService:Sell(model, building, playerProfile, data.Uid)
            elseif action == "BuildFloor" then
                success, problem = BuildingService:BuildCells(
                    model, building, playerProfile, "Floors", data.Cells, data.Id
                )
            elseif action == "BuildRoof" then
                success, problem = BuildingService:BuildCells(
                    model, building, playerProfile, "Roofs", data.Cells, data.Id
                )
            elseif action == "BuildWalls" then
                success, problem = BuildingService:BuildWalls(
                    model, building, playerProfile, data.Edges, data.Kind, data.Paper
                )
            elseif action == "BuyStorey" then
                success, problem = BuildingService:BuyStorey(building, playerProfile)
            else
                success, problem = BuildingService:Upgrade(model, building, playerProfile)
            end

            if not success then
                return false, problem
            end

            if action:match("Furniture$") then
                BuildingService:RedrawFloors(model, building)
            end

            return true, getRestaurantData(player)
        end

        if action == "HireChef" or action == "FireChef" or action == "RefreshChefs" then
            local model = workspace.Restaurants:FindFirstChild("Restaurant_" .. player.UserId)
            local playerProfile = PlayerProfileService:GetProfile(player)

            if not model or not playerProfile then
                return false, "Restaurant building not found"
            end

            local success, problem

            if action == "HireChef" then
                success, problem = EmployeeService:Hire(model, profile, playerProfile, data.Index)
            elseif action == "FireChef" then
                success, problem = EmployeeService:Fire(profile, data.Index)
            else
                success, problem = EmployeeService:RefreshCandidates(profile, playerProfile)
            end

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

            -- Server-authoritative, one-way transfer: restaurant to player.
            profile.Business.Balance -= amount
            playerProfile.Economy.Cash += amount

            profile.Transactions = profile.Transactions or {}
            table.insert(profile.Transactions, {
                Type = "Collection",
                Amount = amount,
                Timestamp = os.time(),
                PlayerUserId = player.UserId,
            })

            if #profile.Transactions > MAX_HISTORY then
                table.remove(profile.Transactions, 1)
            end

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

        if action == "CreateRecipe" then
            local method = data.Method
            local price = data.Price
            local submittedIngredients = data.Ingredients

            if not table.find(GameConfig.COOKING_METHODS, method) then
                return false, "Choose a cooking method"
            end

            if not isValidPrice(price) then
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

            -- NameFilter yields, so the menu limit is checked after it.
            local name, problem = NameFilter(player, data.Name, 2, 40)

            if not name then
                return false, problem
            end

            if #profile.Menu.Items >= GameConfig.MAX_MENU_ITEMS then
                return false, "Your menu is full. Delete a dish first"
            end

            local recipe = {
                RecipeId = HttpService:GenerateGUID(false),
                Name = name,
                Method = method,
                Price = price,
                Ingredients = recipeIngredients,
                CreatedAt = os.time(),
            }

            recipe.FairPrice = math.floor(CookingRules.GetFairPrice(recipe))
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

        if action == "SkipLessons" then
            StandardMenu.Skip(profile)
            updateMenuSize(player, profile)
            return true, getRestaurantData(player)
        end

        if action == "SetRecipePrice" then
            local recipe = findRecipe(profile, data.RecipeId)

            if not recipe then
                return false, "Recipe not found"
            end

            if not isValidPrice(data.Price) then
                return false, "Price must be a whole number between 1 and 100000"
            end

            recipe.Price = data.Price
            return true, getRestaurantData(player)
        end

        return false, "Unknown action"
    end

    print("[RestaurantManagement] Initialized")
end

return RestaurantManagementService
