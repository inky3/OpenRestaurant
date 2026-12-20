
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService:WaitForChild("Services")

local PlayerProfileService = require(
    Services:WaitForChild("PlayerProfileService")
)

PlayerProfileService:Init()

print("================================")
print("OPEN RESTAURANT")
print("Game server initialized!")
print("================================")
