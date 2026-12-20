
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))

print("================================")
print(GameConfig.GAME_NAME)
print("Maximum players:", GameConfig.MAX_PLAYERS)
print("Maximum floors:", GameConfig.MAX_RESTAURANT_FLOORS)
print("Starting land deeds:", GameConfig.STARTING_LAND_DEEDS)
print("Game configuration loaded successfully!")
print("================================")
