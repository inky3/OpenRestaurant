-- Three small goals for every player, new ones every day. They are paid at once.
--
-- playerProfile.Goals is { Day, List = { { Id, Count }, ... } }.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Money = require(ReplicatedStorage.Shared.Money)
local PlayerProfileService = require(script.Parent.PlayerProfileService)

local GoalService = {
    OnMessage = nil, -- (player, text), set by KitchenService
}

local COUNT = 3
local BONUS = 500 -- for all of them
local DAY_SECONDS = 24 * 60 * 60

-- One of the goals is always a Cooking one: staff cannot reach those.
local GOALS = {
    { Id = "Gold", Icon = "🌟", Cooking = true, Text = "Cook 3 gold dishes yourself", Target = 3, Reward = 500 },
    { Id = "Cook", Icon = "🍳", Cooking = true, Text = "Cook 10 dishes yourself", Target = 10, Reward = 400 },
    { Id = "Sell", Icon = "🍽️", Text = "Sell 25 dishes", Target = 25, Reward = 400 },
    { Id = "Happy", Icon = "😊", Text = "Get 10 reviews with 4 stars or more", Target = 10, Reward = 350 },
    { Id = "Tip", Icon = "🪙", Text = "Get 8 tips", Target = 8, Reward = 300 },
    { Id = "Clean", Icon = "🧽", Text = "Clear 6 dirty tables yourself", Target = 6, Reward = 250 },
    { Id = "Box", Icon = "📦", Text = "Put a delivery away yourself", Target = 1, Reward = 250 },
    { Id = "Decorate", Icon = "🌿", Text = "Place 2 new decorations", Target = 2, Reward = 200 },
}

local byId = {}

for _, goal in ipairs(GOALS) do
    byId[goal.Id] = goal
end

local function isDone(entry)
    return entry.Count >= byId[entry.Id].Target
end

local function choose()
    local list, taken = {}, {}

    while #list < COUNT do
        local goal = GOALS[math.random(#GOALS)]

        if not taken[goal.Id] and (#list == 0) == (goal.Cooking == true) then
            taken[goal.Id] = true
            table.insert(list, { Id = goal.Id, Count = 0 })
        end
    end

    return list
end

-- Today's goals of a player, or nil while the save is loading
local function getList(player)
    local profile = PlayerProfileService:GetProfile(player)

    if not profile then
        return nil
    end

    local day = math.floor(os.time() / DAY_SECONDS)

    if not profile.Goals or profile.Goals.Day ~= day then
        profile.Goals = { Day = day, List = choose() }
    end

    return profile.Goals.List, profile
end

local function countDone(list)
    local done = 0

    for _, entry in ipairs(list) do
        done += (isDone(entry) and 1 or 0)
    end

    return done
end

-- The player did something that may be a goal. player can be nil: the owner may have left.
function GoalService:Count(player, id)
    if not player then
        return
    end

    local list, profile = getList(player)

    for _, entry in ipairs(list or {}) do
        if entry.Id == id and not isDone(entry) then
            entry.Count += 1

            if isDone(entry) then
                local isAll = countDone(list) == COUNT
                local reward = byId[id].Reward + (isAll and BONUS or 0)

                profile.Economy.Cash += reward
                GoalService.OnMessage(player, "🎯 Goal done: " .. byId[id].Text .. "\n+" .. Money(reward)
                    .. (isAll and " with the bonus for all goals!" or ""))
            end
        end
    end
end

-- For the management window: { Icon, Text, Count, Target, Reward, IsDone }, and the bonus
function GoalService:Describe(player)
    local list = getList(player) or {}
    local result = {}

    for index, entry in ipairs(list) do
        local goal = byId[entry.Id]

        result[index] = {
            Icon = goal.Icon, Text = goal.Text, Count = entry.Count, Target = goal.Target,
            Reward = goal.Reward, IsDone = isDone(entry),
        }
    end

    return { List = result, Bonus = BONUS, SecondsLeft = DAY_SECONDS - os.time() % DAY_SECONDS }
end

function GoalService:Init()
    -- For the button on the player's screen
    task.spawn(function()
        while true do
            task.wait(1)

            for _, player in ipairs(game:GetService("Players"):GetPlayers()) do
                local list = getList(player)

                if list then
                    player:SetAttribute("GoalsDone", countDone(list) .. "/" .. COUNT)
                end
            end
        end
    end)

    print("[Goal] Service initialized")
end

return GoalService
