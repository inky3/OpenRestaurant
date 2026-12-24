-- Tells Roblox how far new players get, so that the Creator Dashboard shows where they stop.
-- It only works in a published game, and Roblox counts every step once for each player.
local AnalyticsService = game:GetService("AnalyticsService")

local STEPS = { "Joined", "Claimed a plot", "Opened", "Sold a dish", "Sold 10 dishes", "Hired somebody" }

local done = setmetatable({}, { __mode = "k" }) -- [player] = { [step name] = true }

local Funnel = {}

-- player can be nil, if the owner has left.
function Funnel.Reach(player, name)
    if not player or done[player] and done[player][name] then
        return
    end

    done[player] = done[player] or {}
    done[player][name] = true

    -- Nothing in the game may wait for this or stop because of it.
    task.spawn(function()
        local success, problem = pcall(function()
            AnalyticsService:LogOnboardingFunnelStepEvent(player, table.find(STEPS, name), name)
        end)

        if not success then
            print("[Funnel]", problem)
        end
    end)
end

return Funnel
