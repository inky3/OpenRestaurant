
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService:WaitForChild("Services")

local PlayerProfileService = require(
    Services:WaitForChild("PlayerProfileService")
)

local PlotService = require(
    Services:WaitForChild("PlotService")
)

PlayerProfileService:Init()
PlotService:Init()

print("================================")
print("OPEN RESTAURANT")
print("Game server initialized!")
print("================================")
