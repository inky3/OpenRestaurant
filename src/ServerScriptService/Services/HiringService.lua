-- People who look for a job. Some just come by, and the owner can look for better ones: a
-- poster, online, or an agency. See HiringRules for the prices.
--
-- Who comes by stands in front of the restaurant and waves. Who the agency found waits in the
-- management window, as long as it takes.
--
-- profile.Hiring is { Poster, Online, Agency, Found }: the seconds that are left of a poster
-- and an online ad, { Seconds, Wish } for the agency, and who it found. The time only runs
-- while the owner plays.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local HiringRules = require(ReplicatedStorage.Shared.HiringRules)
local LayoutRules = require(ReplicatedStorage.Shared.LayoutRules)
local Money = require(ReplicatedStorage.Shared.Money)
local EmployeeRules = require(script.Parent.EmployeeRules)
local EmployeeService = require(script.Parent.EmployeeService)
local Ledger = require(script.Parent.Ledger)
local Looks = require(script.Parent.Looks)
local Npc = require(script.Parent.Npc)
local RestaurantProfileService = require(script.Parent.RestaurantProfileService)

local HiringService = {
    -- Set by KitchenService
    OnTalk = nil, -- (player, id of the person)
    OnMessage = nil, -- (model, text), for the owner
}

local TICK_SECONDS = 5
local MAX_WAITING = 3 -- in front of the restaurant
local MAX_FOUND = 5 -- the agency stops the clock until the owner has answered
local PATIENCE_SECONDS = 180
local WALK_SPEED = 11
local START_X = 27 -- the other side has the sign of the restaurant
local FIRST_X, GAP = -3.5, 3.2
local WAVE_ANIMATION = "rbxassetid://507770239"
local ICON_COLOR = Color3.fromRGB(255, 206, 74)

-- [restaurant model] = { person, ... }. A person is an employee (see EmployeeRules) with an
-- Id, a Source and maybe a Job that they were looked for.
local waiting = setmetatable({}, { __mode = "k" })
local npcs = setmetatable({}, { __mode = "k" }) -- [person] = { Npc, Look, Place }

local function getProfile(model)
    return RestaurantProfileService:GetRestaurant(model:GetAttribute("RestaurantId"))
end

local function getHiring(profile)
    profile.Hiring = profile.Hiring or { Found = {} }

    return profile.Hiring
end

local function getWaiting(model)
    waiting[model] = waiting[model] or {}

    return waiting[model]
end

local function updateCount(model, profile)
    model:SetAttribute("Applicants", #getWaiting(model) + #getHiring(profile).Found)
end

local function createPerson(way, wish)
    local skill = HiringRules[way].Skill
    local person = EmployeeRules.CreateCandidate(skill[1], skill[2], wish)

    person.Id = HttpService:GenerateGUID(false)
    person.Source = way
    person.Job = wish and wish.Role

    return person
end

---------------------------------------------------------------- in front of the restaurant

local function addPrompt(model, npc, person)
    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = "TalkPrompt"
    prompt.ActionText = "Talk"
    prompt.ObjectText = person.Name .. " wants to work here"
    prompt.KeyboardKeyCode = Enum.KeyCode.E
    prompt.RequiresLineOfSight = false
    prompt.MaxActivationDistance = 10
    prompt.Parent = npc:FindFirstChild("HumanoidRootPart")
    prompt.Triggered:Connect(function(player)
        if player.UserId == model:GetAttribute("OwnerUserId") then
            HiringService.OnTalk(player, person.Id)
        end
    end)

    return prompt
end

local function getFreePlace(model)
    for place = 1, MAX_WAITING do
        local isTaken = false

        for _, person in ipairs(getWaiting(model)) do
            isTaken = isTaken or npcs[person].Place == place
        end

        if not isTaken then
            return place
        end
    end
end

local function visit(model, profile, person)
    local list = getWaiting(model)
    local visitor = npcs[person]
    local start = LayoutRules.ToWorld(model, START_X, 3.5, LayoutRules.STREET_Z)
    local npc, humanoid = Npc.Create(model, "Applicant", start, WALK_SPEED, visitor.Look)

    visitor.Npc = npc
    npc:SetAttribute("Key", person.Id) -- for the picture in the window

    if not Npc.Walk(npc, humanoid, { LayoutRules.ToWorld(model, FIRST_X - (visitor.Place - 1) * GAP, 3.5, LayoutRules.STREET_Z) }) then
        return
    end

    Npc.Face(npc, LayoutRules.ToDirection(model, 0, 1))

    -- The restaurant may have closed for good while they turned around.
    if not npc:IsDescendantOf(Workspace) then
        return
    end

    Npc.ShowMood(npc, "👋", ICON_COLOR)

    local wave = Npc.LoadAnimation(humanoid, WAVE_ANIMATION)
    wave.Priority = Enum.AnimationPriority.Action
    wave:Play()

    local prompt = addPrompt(model, npc, person)
    local deadline = os.clock() + PATIENCE_SECONDS

    HiringService.OnMessage(model, "👋 " .. person.Name .. " wants to work for you. Talk to them in front of your restaurant")

    while os.clock() < deadline and table.find(list, person) and npc:IsDescendantOf(Workspace) do
        task.wait(0.5)
    end

    local index = table.find(list, person)

    if index then
        table.remove(list, index)
        updateCount(model, profile)
    end

    if npc:IsDescendantOf(Workspace) then
        prompt:Destroy()
        wave:Stop()
        Npc.Say(npc, index and "Maybe another time..." or "Okay, bye!")
        Npc.Walk(npc, humanoid, { start })
    end
end

-- Somebody comes by, if there is room to stand.
local function invite(model, profile, way)
    local place = getFreePlace(model)

    if not place then
        return
    end

    local person = createPerson(way)
    npcs[person] = { Place = place }
    table.insert(getWaiting(model), person)
    updateCount(model, profile)

    task.spawn(function()
        local success, problem = pcall(function()
            npcs[person].Look = Looks.Random()
            visit(model, profile, person)
        end)

        if not success then
            warn("[Hiring]", problem)
        end

        -- Whatever happened, they are not there any more.
        local index = table.find(getWaiting(model), person)

        if index then
            table.remove(getWaiting(model), index)
            updateCount(model, profile)
        end

        if npcs[person].Npc then
            npcs[person].Npc:Destroy()
        end
    end)
end

---------------------------------------------------------------- looking for people

local function isLucky(everyMinutes)
    return math.random() < TICK_SECONDS / (everyMinutes * 60)
end

local function update(model, profile)
    local hiring = getHiring(profile)
    local walkIn = HiringRules.WalkIn

    if #profile.Employees < EmployeeService:GetMaximum(profile)
        and isLucky(#profile.Employees == 0 and walkIn.EveryAlone or walkIn.Every) then
        invite(model, profile, "WalkIn")
    end

    for _, way in ipairs({ "Poster", "Online" }) do
        if hiring[way] then
            hiring[way] -= TICK_SECONDS

            if isLucky(HiringRules[way].Every) then
                invite(model, profile, way)
            end

            if hiring[way] <= 0 then
                hiring[way] = nil
                HiringService.OnMessage(model, way == "Poster" and "Your poster is gone" or "Your online ad has ended")
            end
        end
    end

    local agency = hiring.Agency

    if agency and #hiring.Found < MAX_FOUND then
        agency.Seconds -= TICK_SECONDS

        if isLucky(HiringRules.Agency.Every * HiringRules.GetWishFactor(agency.Wish)) then
            table.insert(hiring.Found, createPerson("Agency", agency.Wish))
            HiringService.OnMessage(model, "🔔 The agency found somebody for you: MANAGE > Hire")
        end

        if agency.Seconds <= 0 then
            hiring.Agency = nil
            HiringService.OnMessage(model, "The agency has finished its search")
        end
    end

    updateCount(model, profile)
end

-- Everything comes from the player. Returns success and the problem.
function HiringService:Start(profile, way, minutes, wish)
    local hiring = getHiring(profile)

    if way ~= "Poster" and way ~= "Online" and way ~= "Agency" then
        return false, "Choose how to look for people"
    elseif hiring[way] then
        return false, "You are already looking this way"
    end

    if way == "Agency" then
        if type(wish) ~= "table" or not HiringRules.GetSkillWish(wish.Skill)
            or wish.Role ~= nil and not EmployeeRules.IsRole(wish.Role) then
            return false, "Tell the agency what you want"
        end

        wish = { Role = wish.Role, Skill = wish.Skill, OnlyGood = wish.OnlyGood == true }
    else
        wish = nil
    end

    local price = HiringRules.GetPrice(way, minutes, wish)

    if not price then
        return false, "Choose for how long"
    elseif profile.Economy.Cash < price then
        return false, "You need " .. Money(price) .. " in your wallet"
    end

    profile.Economy.Cash -= price
    Ledger.Pay(profile, "Ads", price)
    hiring[way] = wish and { Seconds = minutes * 60, Wish = wish } or minutes * 60

    return true
end

-- Returns the list that this person is in, and the place in it, or nil
local function find(model, profile, id)
    for _, list in ipairs({ getWaiting(model), getHiring(profile).Found }) do
        for index, person in ipairs(list) do
            if person.Id == id then
                return list, index
            end
        end
    end
end

function HiringService:Hire(model, profile, id)
    local list, index = find(model, profile, id)

    if not list then
        return false, "They have already left"
    end

    local person = list[index]
    local visitor = npcs[person]
    local advance = EmployeeRules.GetAdvance(person)

    if profile.Economy.Cash < advance then
        return false, person.Name .. " wants " .. Money(advance) .. " to start: the pay for the first 10 minutes"
    end

    local success, problem = EmployeeService:Hire(model, profile, person, visitor and visitor.Look)

    if not success then
        return false, problem
    end

    person.Owed = -advance
    profile.Economy.Cash -= advance
    Ledger.Pay(profile, "Staff", advance)
    table.remove(list, index)
    updateCount(model, profile)

    -- They come in with their new clothes, see EmployeeService.
    if visitor and visitor.Npc then
        visitor.Npc:Destroy()
    end

    return true
end

function HiringService:Decline(model, profile, id)
    local list, index = find(model, profile, id)

    if not list then
        return false, "They have already left"
    end

    table.remove(list, index) -- their own loop notices
    updateCount(model, profile)

    return true
end

-- For the management window
function HiringService:Describe(model, profile)
    local hiring = getHiring(profile)
    local people = {}

    for _, list in ipairs({ model and getWaiting(model) or {}, hiring.Found }) do
        for _, person in ipairs(list) do
            local description = EmployeeRules.Describe(person)
            description.Id = person.Id
            description.Source = person.Source
            table.insert(people, description)
        end
    end

    return {
        People = people,
        Poster = hiring.Poster,
        Online = hiring.Online,
        Agency = hiring.Agency and hiring.Agency.Seconds,
        Room = math.max(0, EmployeeService:GetMaximum(profile) - #profile.Employees), -- stars can go down
    }
end

function HiringService:Init()
    task.spawn(function()
        while true do
            task.wait(TICK_SECONDS)

            for _, model in ipairs(Workspace.Restaurants:GetChildren()) do
                local profile = getProfile(model)

                if profile then
                    update(model, profile)
                end
            end
        end
    end)

    print("[Hiring] Service initialized")
end

return HiringService
