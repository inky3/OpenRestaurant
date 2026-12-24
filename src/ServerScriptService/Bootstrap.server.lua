
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService:WaitForChild("Services")

-- Load services
local PlayerProfileService = require(
    Services:WaitForChild("PlayerProfileService")
)

local RestaurantService = require(
    Services:WaitForChild("RestaurantService")
)

local RestaurantManagementService = require(
    Services:WaitForChild("RestaurantManagementService")
)

local PlotService = require(
    Services:WaitForChild("PlotService")
)

local CustomerService = require(
    Services:WaitForChild("CustomerService")
)

local KitchenService = require(
    Services:WaitForChild("KitchenService")
)

local CaseService = require(
    Services:WaitForChild("CaseService")
)

local FurnitureService = require(
    Services:WaitForChild("FurnitureService")
)

local EmployeeService = require(
    Services:WaitForChild("EmployeeService")
)

local DeliveryService = require(
    Services:WaitForChild("DeliveryService")
)

local GoalService = require(
    Services:WaitForChild("GoalService")
)

local HiringService = require(
    Services:WaitForChild("HiringService")
)

local RankingService = require(
    Services:WaitForChild("RankingService")
)

local TruckService = require(
    Services:WaitForChild("TruckService")
)

local WorldService = require(
    Services:WaitForChild("WorldService")
)

-- Initialize services
WorldService:Init()
TruckService:Init()
PlayerProfileService:Init()
RestaurantService:Init()
PlotService:Init()
FurnitureService:Init()
CustomerService:Init()
CaseService:Init()
KitchenService:Init()
EmployeeService:Init()
DeliveryService:Init()
HiringService:Init()
GoalService:Init()
RankingService:Init()
RestaurantManagementService:Init()

-- Server startup message
print("================================")
print("OPEN RESTAURANT")
print("Game server initialized!")
print("Restaurant Management ready!")
print("================================")