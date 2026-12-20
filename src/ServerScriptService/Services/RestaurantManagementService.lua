
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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

local RestaurantManagementService = {}

local remoteFunction

local MAX_PURCHASE_QUANTITY = 100
local MAX_INVENTORY_PER_INGREDIENT = 500

local function getRestaurantData(player)
    local profiles = RestaurantProfileService:GetOwnedRestaurants(player)
    local result = {}
    local playerProfile = PlayerProfileService:GetProfile(player)
    local playerCash = playerProfile and playerProfile.Economy.Cash or 0

    for _, profile in ipairs(profiles) do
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
            Inventory = profile.Inventory.Ingredients,
            SalesHistory = profile.SalesHistory,
            Transactions = profile.Transactions or {},

            Settings = profile.Settings,
            Ratings = profile.Ratings,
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
            Icon = ingredient.Icon,
        })
    end

    return result
end

local function purchaseIngredient(profile, ingredientId, quantity)
    if type(ingredientId) ~= "string" then
        return false, "Invalid ingredient"
    end

    if type(quantity) ~= "number"
        or quantity ~= math.floor(quantity)
        or quantity < 1
        or quantity > MAX_PURCHASE_QUANTITY then
        return false, "Purchase quantity must be between 1 and 100"
    end

    local ingredient = IngredientCatalog.Get(ingredientId)

    if not ingredient then
        return false, "Ingredient not found"
    end

    local inventory = profile.Inventory.Ingredients
    local currentStock = inventory[ingredientId] or 0

    if currentStock + quantity > MAX_INVENTORY_PER_INGREDIENT then
        return false, "Inventory limit reached"
    end

    local totalCost = ingredient.Price * quantity

    if profile.Business.Balance < totalCost then
        return false, "Not enough business funds"
    end

    -- Server-authoritative transaction
    profile.Business.Balance -= totalCost
    profile.Business.TotalExpenses += totalCost

    inventory[ingredientId] = currentStock + quantity

    print(
        "[Inventory] Purchase:",
        ingredient.Name,
        "x" .. quantity,
        "Cost:",
        totalCost
    )

    return true, {
        Ingredient = ingredient.Name,
        Quantity = quantity,
        TotalCost = totalCost,
        NewStock = inventory[ingredientId],
        NewBalance = profile.Business.Balance,
    }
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

            profile.Business.IsOpen = data.IsOpen

            local model = workspace.Restaurants:FindFirstChild(
                "Restaurant_" .. player.UserId
            )

            if model then
                model:SetAttribute("IsOpen", data.IsOpen)
            end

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

        if action == "PurchaseIngredient" then
            local success, result = purchaseIngredient(
                profile,
                data.IngredientId,
                data.Quantity
            )

            if not success then
                return false, result
            end

            return true, {
                Purchase = result,
                Restaurants = getRestaurantData(player),
            }
        end

        return false, "Unknown action"
    end

    print("[RestaurantManagement] Initialized")
end

return RestaurantManagementService
