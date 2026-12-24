-- Plays the whole loop on fake Roblox objects. Run from the repo root with plain
-- Lua 5.3+ (no Studio needed): lua tests/game_flow.test.lua
-- It checks the game logic, not how anything looks, moves or animates.

---------------------------------------------------------------- fake Roblox
math.clamp = function(x, a, b) return math.max(a, math.min(b, x)) end
table.freeze = function(t) return t end
table.clone = function(t) local r = {} for k, v in pairs(t) do r[k] = v end return r end
table.find = function(t, x) for i, v in ipairs(t) do if v == x then return i end end end

local now, threads = 0, {}
os.clock = function() return now end

local function resume(thread, ...)
    local ok, wait = coroutine.resume(thread, ...)
    if not ok then error(debug.traceback(thread, wait), 0) end
    if coroutine.status(thread) ~= "dead" then
        table.insert(threads, { thread = thread, at = now + math.max(wait or 0, 0.02) })
    end
end

task = {
    delay = function(s, f) task.spawn(function() task.wait(s) f() end) end,
    wait = function(s) coroutine.yield(s or 0) return s end,
    spawn = function(f, ...) resume(coroutine.create(f), ...) end,
}
warn = function(...) error("warn: " .. table.concat({ ... }, " ")) end

local function run(seconds, stop)
    local finish = now + seconds
    while now < finish and not (stop and stop()) do
        now = now + 0.05
        local due = threads
        threads = {}
        for _, t in ipairs(due) do
            if t.at <= now then resume(t.thread) else table.insert(threads, t) end
        end
    end
end

-- Any value type the test does not look at: every operation gives another one.
local any
local anyMeta = {}
any = setmetatable({}, anyMeta)
for _, op in ipairs({ "add", "sub", "mul", "div", "unm" }) do
    anyMeta["__" .. op] = function() return any end
end
anyMeta.__index = function(_, k)
    if k == "ToOrientation" then return function() return 0, 0, 0 end end
    return any
end
anyMeta.__call = function() return any end

local vmeta = {}
local function vec(x, y, z) return setmetatable({ X = x, Y = y, Z = z }, vmeta) end
vmeta.__add = function(a, b) return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
vmeta.__mul = function(a, k) return vec(a.X * k, a.Y * k, a.Z * k) end
vmeta.__sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
vmeta.__index = function(v, k)
    if k == "Magnitude" then return math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2) end
end
Vector3 = { new = vec }
-- Knows the position, and how far it is turned around Y by CFrame.Angles. That is all.
local function frame(p, yaw)
    return setmetatable({ Position = p, Yaw = yaw, PointToObjectSpace = function(_, point)
        local x, z, sin, cos = point.X - p.X, point.Z - p.Z, math.sin(yaw), math.cos(yaw)
        return vec(x * cos - z * sin, point.Y - p.Y, x * sin + z * cos)
    end }, {
        __mul = function(a, b) return rawget(b, "Yaw") and not rawget(b, "Position") and frame(a.Position, a.Yaw + b.Yaw) or a end,
        __sub = function(a) return a end, __add = function(a) return a end,
    })
end
CFrame = {
    new = function(x, y, z) return frame(y and vec(x, y, z) or x or vec(0, 0, 0), 0) end,
    lookAt = function(p) return { Position = p } end,
    Angles = function(_, y) return setmetatable({ Yaw = type(y) == "number" and y or 0 }, anyMeta) end,
}
Color3, UDim2, UDim, Vector2, Enum = any, any, any, any, any
NumberRange, NumberSequence, ColorSequence, TweenInfo = any, any, any, any

local function signal()
    local handlers = {}
    return {
        Connect = function(_, f) table.insert(handlers, f) end,
        Fire = function(_, ...) for _, f in ipairs(handlers) do task.spawn(f, ...) end end,
    }
end

local methods = {}
local instanceMeta = {}
local function new(class, name)
    return setmetatable({ _p = { ClassName = class, Name = name or class, Position = vec(0, 0, 0), Color = any }, _c = {}, _a = {}, _s = {} }, instanceMeta)
end
local SIGNALS = { Triggered = 1, Destroying = 1, CharacterAdded = 1, ChildAdded = 1, PlayerAdded = 1, PlayerRemoving = 1, DescendantAdded = 1, OnServerEvent = 1 }
instanceMeta.__index = function(o, k)
    if methods[k] then return methods[k] end
    if SIGNALS[k] then
        o._s[k] = o._s[k] or signal()
        return o._s[k]
    end
    if o._p[k] ~= nil then return o._p[k] end
    return methods.FindFirstChild(o, k)
end
instanceMeta.__newindex = function(o, k, v)
    if k == "Parent" then
        local old = o._p.Parent
        if old then table.remove(old._c, table.find(old._c, o)) end
        o._p.Parent = v
        if v then
            table.insert(v._c, o)
            v.ChildAdded:Fire(o)
        end
    else
        o._p[k] = v
        if k == "CFrame" and v and v.Position and type(v.Position.X) == "number" then
            o._p.Position = v.Position
            if o._p.Name == "HumanoidRootPart" and o._p.Parent then o._p.Parent._p.Pivot = v end
        end
    end
end
function methods:FindFirstChild(name, recursive)
    for _, c in ipairs(recursive and self:GetDescendants() or self._c) do if c.Name == name then return c end end
end
methods.WaitForChild = methods.FindFirstChild
function methods:FindFirstChildOfClass(class) for _, c in ipairs(self._c) do if c.ClassName == class then return c end end end
function methods:GetChildren() return { table.unpack(self._c) } end
function methods:FindFirstChildWhichIsA() return self._c[1] end
function methods:GetDescendants()
    local r = {}
    for _, c in ipairs(self._c) do
        table.insert(r, c)
        for _, d in ipairs(c:GetDescendants()) do table.insert(r, d) end
    end
    return r
end
function methods:IsDescendantOf(o)
    local p = self.Parent
    while p do if p == o then return true end p = p.Parent end
    return false
end
function methods:IsA(class) return self.ClassName == class end
function methods:SetAttribute(k, v) self._a[k] = v end
function methods:GetAttribute(k) return self._a[k] end
function methods:Destroy()
    if self._s.Destroying then self._s.Destroying:Fire() end
    for _, c in ipairs(self:GetChildren()) do c:Destroy() end
    self.Parent = nil
end
function methods:Clone()
    local c = new(self.ClassName, self.Name)
    c.Offset, c.Size = self._p.Offset, self._p.Size
    for _, child in ipairs(self._c) do child:Clone().Parent = c end
    return c
end
function methods:ScaleTo() end
function methods:GetScale() return 1 end
function methods:SetNetworkOwner() end
function methods:GetBoundingBox() return { Position = vec(0, 0, 0) }, vec(2, 2, 2) end
function methods:GetPivot() return self._p.Pivot or any end
function methods:PivotTo(cf)
    self._p.Pivot = cf
    if cf.Position and cf.Position.X then
        local yaw = type(cf.Yaw) == "number" and cf.Yaw or 0
        local sin, cos = math.sin(yaw), math.cos(yaw)
        for _, d in ipairs(self:GetDescendants()) do
            local o = d._p.Offset or vec(0, 0, 0)
            d._p.Position = cf.Position + vec(o.X * cos + o.Z * sin, o.Y, o.Z * cos - o.X * sin)
        end
    end
end
function methods:MoveTo(p) self.Parent:PivotTo(CFrame.new(p)) end
function methods:Sit(h) h.Sit = true end
function methods:EquipTool(t) t.Parent = self.Parent end
function methods:GetPlayingAnimationTracks() return {} end
function methods:Play() end
function methods:Create() return self end
function methods:AddItem() end
function methods:LoadAnimation() return { Play = function() end, Stop = function() end } end
Instance = { new = new }
RaycastParams = { new = function() return {} end }
function methods:Raycast(from) return { Position = vec(from.X, from.Y - 4, from.Z) } end -- points are 3 studs above the floor

local function character(name)
    local model = new("Model", name)
    for _, name in ipairs({ "Head", "HumanoidRootPart", "UpperTorso", "LowerTorso" }) do
        local part = new("Part", name)
        part.Size, part.CFrame = vec(1.2, 1.2, 1.2), any
        part.Parent = model
    end
    local humanoid = new("Humanoid")
    humanoid.HipHeight = 2
    humanoid.Parent = model
    new("Animator").Parent = humanoid
    return model
end

game = new("DataModel")
local services = {}
function methods:GetService(name)
    if not services[name] then
        services[name] = new(name)
        services[name].Parent = game
    end
    return services[name]
end
local tagged, tagAdded = {}, {}
function methods:AddTag(part, tag)
    tagged[tag] = tagged[tag] or {}
    table.insert(tagged[tag], part)
    self:GetInstanceAddedSignal(tag):Fire(part)
end
function methods:GetInstanceAddedSignal(tag) tagAdded[tag] = tagAdded[tag] or signal() return tagAdded[tag] end
function methods:GetTagged(tag)
    local r = {}
    for _, p in ipairs(tagged[tag or "KitchenStation"] or {}) do if p:IsDescendantOf(workspace) then table.insert(r, p) end end
    return r
end
function methods:BindToClose() end
function methods:IsStudio() return false end
local funnel = {} -- [player name] = the names of the steps
function methods:LogOnboardingFunnelStepEvent(p, step, name)
    funnel[p.Name] = funnel[p.Name] or {}
    assert(type(step) == "number" and not table.find(funnel[p.Name], name))
    table.insert(funnel[p.Name], name)
end
function methods:RegisterCollisionGroup() end
function methods:IsServer() return true end
function methods:CollisionGroupSetCollidable() end
workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
function methods:GetPlayers() return self:GetChildren() end
function methods:GetPlayerByUserId(id) for _, p in ipairs(Players:GetChildren()) do if p.UserId == id then return p end end end
function methods:SetStateEnabled() end
function methods:GetBundleDetailsAsync(id)
    if id == 126 then error("this one is gone") end
    return { Name = "Someone", Items = { { Type = "UserOutfit", Name = "Someone Head", Id = 0 }, { Type = "UserOutfit", Name = "Someone", Id = id } } }
end
function methods:GetHumanoidDescriptionFromOutfitIdAsync(id) assert(id > 0, "a head is not a person") return new("HumanoidDescription") end
function methods:CreateHumanoidModelFromDescriptionAsync(description) assert(description.ClassName == "HumanoidDescription") return character("NPC") end
local guid = 0
function methods:GenerateGUID() guid = guid + 1 return "id" .. guid end
function methods:FilterStringAsync(text)
    return { GetNonChatStringForBroadcastAsync = function() return (text:gsub("badword", "#######")) end }
end
local database, databaseDown = {}, false
local function clone(v)
    if type(v) ~= "table" then return v end
    local r = {}
    for k, x in pairs(v) do r[k] = clone(x) end
    return r
end
function methods:GetServerTimeNow() return now end
function methods:GetDataStore() return self end
function methods:UpdateAsync(k, change)
    if databaseDown then error("down") end
    local v = change(clone(database[k]))
    if v ~= nil then database[k] = clone(v) end
    return clone(v)
end

local lastFocus = {}
local lastToast, lastStatus, lastBills, lastTill, lastApplicant = {}, {}, {}, {}, {}
local flights, lastCase, firstTimes = {}, {}, {}
function methods:FireAllClients(kind, data)
    assert(kind == "Fly" and data.From.IsA and data.To.IsA and #data.Items > 0)
    table.insert(flights, data)
end
function methods:FireClient(p, kind, data)
    ({ Toast = lastToast, Status = lastStatus, OpenBills = lastBills, OpenFridge = {}, Focus = lastFocus, Applicant = lastApplicant, OpenCase = lastCase, FirstTime = firstTimes })[kind][p] = kind == "OpenBills" and data.Bills or data
    if kind == "OpenBills" then lastTill[p] = data.Till end
end

---------------------------------------------------------------- load the real code
local loaded = {}
local function module(parent, name, path)
    local m = new("ModuleScript", name)
    m._p.Path = path
    m.Parent = parent
end
local function load_file(path, script)
    local file = assert(io.open(path))
    local source = file:read("a")
    file:close()
    source = source:gsub("([%w_%.%[%]]+) ([%+%-])= ", "%1 = %1 %2 ") -- Luau's += and -=
    return assert(load(source, "@" .. path, "t", setmetatable({ script = script }, { __index = _G })))
end
function require(m)
    if not loaded[m] then loaded[m] = load_file(m.Path, m)() end
    return loaded[m]
end

local SERVER = "src/ServerScriptService/"
local shared = new("Folder", "Shared")
shared.Parent = game:GetService("ReplicatedStorage")
for _, name in ipairs({ "BuildBill", "BuildCatalog", "CozyData", "CozyData2", "CozyModels", "DeliveryRules", "DishModel", "DishPhoto", "FitScreen", "FoodPicture", "IngredientCatalog", "Photo", "FurnitureCatalog", "GameConfig", "HiringRules", "InviteFriends", "Money", "RestaurantKinds", "LayoutRules", "Look", "PartModels", "Rankings", "SkillCheck" }) do
    module(shared, name, "src/ReplicatedStorage/Shared/" .. name .. ".lua")
end
local folder = new("Folder", "Services")
folder.Parent = game:GetService("ServerScriptService")
for _, name in ipairs({ "BuildingService", "CaseService", "CookingRules", "CustomerService", "DeliveryService", "EmployeeRules", "EmployeeService", "Funnel", "FurnitureService", "GoalService", "HiringService", "Ledger", "KitchenRules", "KitchenService", "Looks", "NameFilter", "Npc",
    "PlayerProfileService", "PlayerProfileTemplate", "PlotService", "RankingService", "RecipeShop", "RestaurantManagementService",
    "RestaurantProfileService", "RestaurantProfileTemplate", "RestaurantService", "Sounds", "StandardMenu", "Stock", "TruckService", "WorldService" }) do
    module(folder, name, SERVER .. "Services/" .. name .. ".lua")
end
local templates = new("Folder", "Templates")
templates.Parent = game:GetService("ServerStorage")
for _, name in ipairs({ "Fridge", "stove", "Frying Pan", "ZOFLR Rice Cooker XL" }) do new("Model", name).Parent = templates end
local cafeTable = new("Model", "restaurant table & chairs for cafe")
cafeTable.Parent = templates
for _, offset in ipairs({ { 0, 3 }, { 0, -3 }, { 3, 0 }, { -3, 0 } }) do
    local seat = new("Seat")
    seat.Offset, seat.Size = vec(offset[1], 1.6, offset[2]), vec(1, 0.1, 1)
    seat.Parent = cafeTable
end
game.ServerScriptService = nil

local realPrint = print
print = function() end
load_file(SERVER .. "Bootstrap.server.lua")()

---------------------------------------------------------------- helpers
local function join(name, id)
    local p = new("Player", name)
    p.UserId, p.DisplayName = id, name
    p.Character = character(name)
    p.Character:PivotTo(CFrame.new(0, 3, -1e6)) -- so that shops face -Z, except where the test moves them
    p.Character.Parent = workspace
    new("Backpack").Parent = p
    p.Parent = Players
    Players.PlayerAdded:Fire(p)
    run(4)
    return p
end
local function leave(p)
    Players.PlayerRemoving:Fire(p)
    p.Parent = nil
    run(1.1)
end
local call, fillStock
-- Opens it too, unless it is only to look at
local function claim(p, id, kind, slot, isClosed)
    workspace.RestaurantPlots["Plot_" .. id].ClaimPrompt.Triggered:Fire(p)
    local success, problem = call(p, "ClaimPlot", { Slot = slot or 1, Kind = kind or "Thai" })
    if success then
        fillStock(p)
        local _, d = call(p, "GetData")
        assert(not d[1].IsOpen and not workspace.Restaurants["Restaurant_" .. p.UserId]:GetAttribute("IsOpen"), "always closed at first")
        if not isClosed then call(p, "ToggleOpen", { RestaurantId = d[1].RestaurantId, IsOpen = true }) end
    end
    return success, problem
end
-- Somebody new, without waiting for them. Their own part of the test is further down.
local function hire(p)
    local profile = require(folder.RestaurantProfileService):GetRestaurant(call(p, "GetData") and select(2, call(p, "GetData"))[1].RestaurantId)
    return require(folder.EmployeeService):Hire(workspace.Restaurants["Restaurant_" .. p.UserId], profile, require(folder.EmployeeRules).CreateCandidate(20, 85))
end
local rawCall = function(p, action, data)
    return services.ReplicatedStorage.RestaurantManagementFunction.OnServerInvoke(p, action, data)
end
-- Every change of the building is saved and paid at once, except in the part about the bill.
local EDITS = {}
for _, action in ipairs({ "PlaceFurniture", "MoveFurniture", "SellFurniture", "UpgradeFurniture", "BuildFloor", "BuildRoof", "BuildWalls", "Upgrade", "BuyStorey" }) do EDITS[action] = true end
call = function(p, action, data)
    if not EDITS[action] then return rawCall(p, action, data) end
    local only = { RestaurantId = data.RestaurantId }
    local ok, result = rawCall(p, "StartEdit", only)
    if not ok then return ok, result end
    ok, result = rawCall(p, action, data)
    if ok then ok, result = rawCall(p, "SaveEdit", only) end
    if not ok then assert(rawCall(p, "CancelEdit", only)) end
    return ok, result
end
-- Ingredients have a part of the test for themselves; everywhere else there is enough.
fillStock = function(p)
    local _, d = call(p, "GetData")
    local stock = require(folder.RestaurantProfileService):GetRestaurant(d[1].RestaurantId).Inventory.Ingredients
    for _, i in ipairs(require(shared.IngredientCatalog).All) do stock[i.Id] = 1e6 end
end
local function data(p) local _, d = call(p, "GetData") return d[1] end
local function model(p) return workspace.Restaurants["Restaurant_" .. p.UserId] end
local function station(p, step, special)
    for _, s in ipairs(services.CollectionService:GetTagged()) do
        if s:GetAttribute("OwnerUserId") == p.UserId and s:GetAttribute("Step") == step and s:GetAttribute("Special") == special then return s end
    end
end
local function use(p, step, owner)
    local station = station(owner or p, step)
    p.Character:PivotTo(CFrame.new(station.Position))
    station.StationPrompt.Triggered:Fire(p)
    -- The cards: one tap, or all of them for a plate
    for _, line in ipairs(step ~= "Storage" and lastStatus[p] and lastStatus[p].Bill and lastStatus[p].Bill.Lines or {}) do
        if line.Place == step then
            services.ReplicatedStorage.KitchenEvent.OnServerEvent:Fire(p, "AddItem", line.Id)
            if step ~= "Plate" then break end
        end
    end
end
local function send(p, action, value) services.ReplicatedStorage.KitchenEvent.OnServerEvent:Fire(p, action, value) end
local function useAt(p, owner, step, special)
    local s = station(owner, step, special)
    p.Character:PivotTo(CFrame.new(s.Position))
    s.StationPrompt.Triggered:Fire(p)
end
local function cleanAll(p)
    for _, part in ipairs(services.CollectionService:GetTagged("DirtyDish")) do
        if part.Parent and part:GetAttribute("OwnerUserId") == p.UserId and part:FindFirstChild("CleanPrompt") then part.CleanPrompt.Triggered:Fire(p) end
    end
end
local function step(p) return lastStatus[p].Bill and lastStatus[p].Bill.Step end
local function takeBill(p, owner)
    if model(owner):GetAttribute("WaitingOrders") > 0 then useAt(p, owner, "Cashier") end
    useAt(p, owner, station(owner, "Bills") and "Bills" or "Cashier")
    send(p, "TakeBill", lastBills[p][#lastBills[p]].Number)
end
-- Waits for the next skill check of a station and hits the zone that gives these points.
-- Returns when the check started, or nil if there is none any more.
local function press(p, s, points)
    local check = require(shared.SkillCheck)
    run(5, function() return s:GetAttribute("CheckFrom") or s:GetAttribute("IsReady") end)
    local from, center = s:GetAttribute("CheckFrom"), s:GetAttribute("CheckCenter")
    if not from then return nil end
    for i = 0, 200 do
        local t = from + i * 0.01
        if check.GetZone(from, center, s:GetAttribute("SkillZone"), t).Points == points then
            assert(t < s:GetAttribute("CheckUntil"), "every zone can be reached in time")
            run(math.max(t - now, 0))
            send(p, "Use", t)
            return from
        end
    end
end
-- Follows the guide on the bill until the food is ready to serve, or a waiter has it.
local function cookBill(p, owner)
    local actions = 0
    while step(p) and step(p) ~= "Serve" do
        actions = actions + 1
        assert(actions < 100, "the guide goes in circles at " .. tostring(step(p)))
        local current, special = step(p), lastStatus[p].Bill.Special
        if current == "Storage" then
            useAt(p, owner, "Storage", special)
            if not special then send(p, "TakeAll") end
        elseif lastStatus[p].Bill.Text:find("green zone") then
            local s = station(owner, current, special)
            p.Character:PivotTo(CFrame.new(s.Position))
            useAt(p, owner, current, special) -- takes the food off when it is ready
            if step(p) == current then press(p, s, 100) end
        else
            useAt(p, owner, current, lastStatus[p].Bill.Special)
            for _, line in ipairs(lastStatus[p].Bill and lastStatus[p].Bill.Lines or {}) do
                if line.Place == current then send(p, "AddItem", line.Id) end
            end
            run(0.3)
        end
    end
end
local function waitingCustomer(p)
    for _, c in ipairs(model(p):GetChildren()) do
        if c.Name == "Customer" and c.HumanoidRootPart:FindFirstChild("ServePrompt") then return c end
    end
end
local function dish(p, changes)
    local recipe = {
        RestaurantId = data(p).RestaurantId, Name = "ข้าวผัดกะเพราไก่", Method = "Fry", Price = 60,
        Ingredients = {
            { IngredientId = "rice", Quantity = 1 }, { IngredientId = "chicken", Quantity = 1 },
            { IngredientId = "basil", Quantity = 1 }, { IngredientId = "chili", Quantity = 1 },
        },
    }
    for k, v in pairs(changes or {}) do recipe[k] = v end
    return call(p, "CreateRecipe", recipe)
end

-- The building on the bigger plot of versions before 7
local function onBigPlot(building)
    for _, e in ipairs(building.Furniture) do e.X = e.X + 4 end
    for _, group in ipairs({ "Floors", "Roofs", "Walls" }) do
        local moved = {}
        for place, piece in pairs(building[group]) do
            local x, rest = place:match("^(%d+)(.*)$")
            moved[math.floor(x + 4) .. rest] = piece
        end
        building[group] = moved
    end
end

---------------------------------------------------------------- the test
-- Goals pay at any time, so they have a part of the test for themselves.
local countGoal = require(folder.GoalService).Count
require(folder.GoalService).Count = function() end

local ink = join("Ink", 1)
claim(ink, 3)
assert(model(ink), "claiming builds a restaurant")
do -- 8 + 16 + 24 plots in rings around the square
    local plots = workspace.RestaurantPlots:GetChildren()
    assert(#plots == 48)
    for i, plot in ipairs(plots) do
        local ring = math.max(math.abs(plot.Position.X), math.abs(plot.Position.Z)) / 90
        assert(ring == (i <= 8 and 1 or i <= 24 and 2 or 3))
    end
end
local id = data(ink).RestaurantId

-- Every restaurant starts with four dishes
local menu = data(ink).Menu
assert(#menu == 4 and menu[1].Name == "Iced Water" and data(ink).HasLessons)
for _, recipe in ipairs(menu) do assert(call(ink, "DeleteRecipe", { RestaurantId = id, RecipeId = recipe.RecipeId })) end
assert(#data(ink).Menu == 0 and not data(ink).HasLessons, "deleting the lesson dish ends the lessons")
assert(call(ink, "ToggleOpen", { RestaurantId = id, IsOpen = false }))

-- Menu
math.randomseed(tonumber(arg and arg[1]) or 1)
assert(not call(ink, "ToggleOpen", { RestaurantId = id, IsOpen = true }), "cannot open without a menu")
-- Unlocked standard dishes can come back, and until the next update nobody makes their own
do
    local missing = 0
    for _, entry in ipairs(data(ink).RecipeShop) do missing = missing + (entry.ShopId:find("^Standard_") and 1 or 0) end
    assert(missing == 7 and not dish(ink), "no own dishes yet")
    assert(not call(ink, "BuyRecipe", { RestaurantId = id, ShopId = "Standard_99" }))
    assert(call(ink, "BuyRecipe", { RestaurantId = id, ShopId = "Standard_2" }) and not call(ink, "BuyRecipe", { RestaurantId = id, ShopId = "Standard_2" }))
    local egg = data(ink).Menu[1]
    local change = { RestaurantId = id, RecipeId = egg.RecipeId, Name = egg.Name, Method = egg.Method, Price = 33, Ingredients = egg.Ingredients }
    assert(egg.Name == "Fried Egg on Rice" and call(ink, "UpdateRecipe", change) and data(ink).Menu[1].Price == 33, "the price can change")
    change.Name = "Egg"
    assert(not call(ink, "UpdateRecipe", change), "the dish cannot")
    assert(call(ink, "DeleteRecipe", { RestaurantId = id, RecipeId = egg.RecipeId }))
    require(shared.GameConfig).CUSTOM_DISHES = true
end
assert(dish(ink), "a 16-letter Thai name is allowed")
for _, bad in ipairs({ { Name = "badword soup" }, { Name = "\255\255\255" }, { Name = 5 }, { Method = "Nuke" },
    { Price = 0 }, { Price = 1.5 }, { Price = 0 / 0 }, { Price = math.huge }, { Ingredients = {} },
    { Ingredients = { { IngredientId = "rice", Quantity = 6 } } },
    { Ingredients = { { IngredientId = "gold", Quantity = 1 } } } }) do
    assert(not dish(ink, bad), "bad recipe accepted")
end
assert(#data(ink).Menu == 1)
local recipeId = data(ink).Menu[1].RecipeId
-- The recipe book: changing, buying
do
    local function change(changes)
        local old = data(ink).Menu[1]
        local new = { RestaurantId = id, RecipeId = recipeId, Name = old.Name, Method = old.Method, Price = old.Price, Ingredients = old.Ingredients }
        for k, v in pairs(changes) do new[k] = v end
        return call(ink, "UpdateRecipe", new)
    end
    for _, bad in ipairs({ { Price = -5 }, { Method = "Nuke" }, { Ingredients = {} }, { RecipeId = "nope" }, { Name = "" } }) do
        assert(not change(bad), "bad change accepted")
    end
    assert(change({ Price = 57, Name = "Soup", Method = "Boil", Ingredients = { { IngredientId = "rice", Quantity = 2 } } }))
    local soup = data(ink).Menu[1]
    assert(#data(ink).Menu == 1 and soup.Name == "Soup" and soup.Price == 57 and #soup.Ingredients == 1 and soup.RecipeId == recipeId)
    assert(#soup.Steps == 3 and soup.Steps[2]:find("Boil on the stove for"))
    assert(change({ Name = "Coffee", Method = "Fresh", Ingredients = { { IngredientId = "coffee", Quantity = 1 } } }))
    assert(data(ink).Menu[1].Method == "Brew", "coffee is always brewed")
    local wallet = require(folder.PlayerProfileService):GetProfile(ink).Economy
    local before, idea = wallet.Cash, data(ink).RecipeShop[1]
    assert(not call(ink, "BuyRecipe", { RestaurantId = id, ShopId = "Nope" }) and not call(ink, "BuyRecipe", { RestaurantId = id, ShopId = {} }))
    wallet.Cash = idea.Cost - 1
    assert(not call(ink, "BuyRecipe", { RestaurantId = id, ShopId = idea.ShopId }), "too expensive")
    wallet.Cash = before
    assert(call(ink, "BuyRecipe", { RestaurantId = id, ShopId = idea.ShopId }) and wallet.Cash == before - idea.Cost)
    assert(not call(ink, "BuyRecipe", { RestaurantId = id, ShopId = idea.ShopId }) and wallet.Cash == before - idea.Cost, "not twice")
    assert(data(ink).Menu[2].Name == idea.Name and data(ink).RecipeShop[1].IsOnMenu)
    assert(call(ink, "DeleteRecipe", { RestaurantId = id, RecipeId = data(ink).Menu[2].RecipeId }))
    assert(call(ink, "BuyRecipe", { RestaurantId = id, ShopId = idea.ShopId }) and wallet.Cash == before - idea.Cost, "it comes back for free")
    assert(call(ink, "DeleteRecipe", { RestaurantId = id, RecipeId = data(ink).Menu[2].RecipeId }))
    wallet.Cash = before
    assert(change({ Name = "ข้าวผัดกะเพราไก่", Method = "Fry", Ingredients = {
        { IngredientId = "rice", Quantity = 1 }, { IngredientId = "chicken", Quantity = 1 },
        { IngredientId = "basil", Quantity = 1 }, { IngredientId = "chili", Quantity = 1 } } }))
end

-- Cook and serve
assert(call(ink, "ToggleOpen", { RestaurantId = id, IsOpen = true }))
run(120, function() return waitingCustomer(ink) end)
local customer = assert(waitingCustomer(ink), "a customer orders")
assert(model(ink):GetAttribute("KitchenBills") >= 1 and model(ink):GetAttribute("WaitingOrders") == 0)
assert(station(ink, "Cashier").Papers._c[1], "in a small shop the bill appears at the cashier")
use(ink, "Stove")
assert(lastToast[ink]:find("bill"), "no cooking without a bill")
send(ink, "TakeBill", 1)
assert(not lastStatus[ink].Bill, "bills are only at the cashier")
takeBill(ink, ink)
assert(step(ink) == "Storage" and #lastStatus[ink].Bill.Lines == 4)
use(ink, "Prep")
send(ink, "AddItem", "chicken")
assert(not lastStatus[ink].Holding and lastToast[ink]:find("fridge"), "first take it from the fridge")
send(ink, "TakeIngredient", "rice")
assert(not lastStatus[ink].Holding, "food is only at the fridge")
lastFocus[ink] = nil
use(ink, "Storage")
assert(not lastFocus[ink], "the close-up view would close the fridge")
for _, bad in ipairs({ "gold", 5, {} }) do send(ink, "TakeIngredient", bad) end
assert(not lastStatus[ink].Holding)
customer = nil
for _, c in ipairs(model(ink):GetChildren()) do
    if c.Name == "Customer" and c.HumanoidRootPart:FindFirstChild("ServePrompt") and c == lastStatus[ink].Bill.Customer then customer = c end
end
customer.HumanoidRootPart.ServePrompt.Triggered:Fire(ink)
assert(lastToast[ink]:find("Bring a plate"), "nothing to serve yet")
cookBill(ink, ink)
assert(ink.Character:FindFirstChild("Dish"), "the player holds the plate")

local stranger = join("Stranger", 2)
station(ink, "Storage").StationPrompt.Triggered:Fire(stranger)
assert(lastToast[stranger]:find("Ask the owner"))
assert(not call(stranger, "Collect", { RestaurantId = id, Amount = 1 }), "only the owner collects")

local prompt = customer.HumanoidRootPart.ServePrompt
prompt.Triggered:Fire(ink)
prompt.Triggered:Fire(ink)
local d = data(ink)
assert(d.Balance == 93 or d.Balance == 85, "the price, 50% for perfect cooking and maybe a 15% tip, paid once: " .. d.Balance)
local earned = d.Balance
assert(d.TotalOrders == 1 and #d.SalesHistory == 1 and d.Ratings.ReviewCount >= 1)
assert(not ink.Character:FindFirstChild("Dish"), "the plate is gone")
assert(not lastStatus[ink].Bill and not lastStatus[ink].Holding)
use(stranger, "Cashier", ink)
assert(not lastTill[stranger])
send(stranger, "CollectTill")
assert(data(ink).Balance == earned, "only the owner opens the till")
use(ink, "Cashier")
assert(lastTill[ink] == earned)
ink.Character:PivotTo(CFrame.new(vec(900, 0, 900)))
send(ink, "CollectTill")
assert(data(ink).Balance == earned, "only at the cashier")
use(ink, "Cashier")
send(ink, "CollectTill")
send(ink, "CollectTill")
assert(data(ink).Balance == 0 and data(ink).PlayerCash == 1000 + earned)

-- A friend helps
assert(not call(stranger, "SetHelper", { RestaurantId = id, UserId = 2, IsHelper = true }), "only the owner adds helpers")
assert(not call(ink, "SetHelper", { RestaurantId = id, UserId = 99, IsHelper = true }))
assert(call(ink, "SetHelper", { RestaurantId = id, UserId = 2, IsHelper = true }))
local function anyOrder() return model(ink):GetAttribute("WaitingOrders") + model(ink):GetAttribute("KitchenBills") > 0 end
run(300, function() return model(ink):GetAttribute("WaitingOrders") + model(ink):GetAttribute("KitchenBills") == 0 end)
run(300, anyOrder)
takeBill(stranger, ink)
assert(lastStatus[stranger].Bill, "the helper has a bill")
local bills = model(ink):GetAttribute("KitchenBills")
assert(call(ink, "SetHelper", { RestaurantId = id, UserId = 2, IsHelper = false }))
assert(not lastStatus[stranger].Bill and model(ink):GetAttribute("KitchenBills") == bills + 1, "the bill is back on the rail")
assert(call(ink, "SetHelper", { RestaurantId = id, UserId = 2, IsHelper = true }))
takeBill(stranger, ink)

-- Two cooks share one bill: Ink brings the rice, the friend does the rest
use(ink, "Cashier")
send(ink, "TakeBill", lastStatus[stranger].Bill.Number)
use(ink, "Storage")
send(ink, "TakeIngredient", "rice")
use(ink, "Stove")
local seen = false
for _, line in ipairs(lastStatus[stranger].Bill.Lines) do seen = seen or line.State == "cooking" end
assert(seen, "the friend sees the rice in the pan")
do -- skill checks come every few seconds until the food is ready, each worth its zone
    local stove, check = station(ink, "Stove"), require(shared.SkillCheck)
    run(16, function() return stove:GetAttribute("CheckFrom") end)
    local before = stove:GetAttribute("CheckFrom")
    for _, bad in ipairs({ "x", 0 / 0, now - 50, now + 50, false }) do send(ink, "Use", bad) end
    assert(before and stove:GetAttribute("CheckFrom") == before, "bad times are ignored")
    assert(stove.Fry.Playing and stove.Fry.Volume > 0 and not stove:FindFirstChild("Boil"), "it sizzles")
    assert(model(ink).Ambience.Talk.Volume > 0 and model(ink).Ambience.Clinks.Playing, "guests talk")
    local starts, points = {}, { 100, 70, 45, 20 }
    local putIn = now
    while not stove:GetAttribute("IsReady") do
        local from = press(ink, stove, points[#starts % 4 + 1])
        if from then
            assert(not stove:GetAttribute("CheckFrom"), "one press per check")
            table.insert(starts, from)
        else
            run(0.3)
        end
    end
    assert(#starts == require(folder.KitchenRules).GetChecks(lastStatus[ink].Bill and data(ink).Menu[1]), "only a few mini games: " .. #starts)
    run(3)
    assert(not stove:GetAttribute("CheckFrom"), "no checks after it is done")
end
use(ink, "Stove")
send(ink, "ThrowAway")
-- Not pressing at all overcooks it, and leaving it there burns it
for _, order in ipairs(require(folder.CustomerService):GetOrders(model(ink))) do order.CreatedAt = now end -- nobody leaves
send(ink, "ThrowAway")
use(ink, "Storage")
send(ink, "TakeIngredient", "rice")
use(ink, "Stove")
run(40, function() return station(ink, "Stove"):GetAttribute("IsReady") end)
assert(station(ink, "Stove"):GetAttribute("Danger") >= 2, "missed")
run(60)
use(ink, "Stove")
assert(lastStatus[ink].Holding and lastStatus[ink].Bill.Text:find("burnt"), lastStatus[ink].Bill.Text)
send(ink, "ThrowAway")
assert(step(ink) == "Storage", "start again")
run(9)
assert(not station(ink, "Stove").Fry.Playing, "an empty pan is quiet")
useAt(stranger, ink, "Stove")
cookBill(stranger, ink)
local before = data(ink).Balance
for _, c in ipairs(model(ink):GetChildren()) do
    local serve = c.Name == "Customer" and c.HumanoidRootPart:FindFirstChild("ServePrompt")
    if serve and c == lastStatus[stranger].Bill.Customer then serve.Triggered:Fire(stranger) break end
end
local cash = require(folder.PlayerProfileService):GetProfile(stranger).Economy.Cash
assert(cash > 0 and data(ink).Balance > before, "helper and owner both earn")
local sale = data(ink).SalesHistory[#data(ink).SalesHistory]
assert(cash + data(ink).Balance - before == sale.Amount, "no money appears or disappears")
assert(call(ink, "SetHelper", { RestaurantId = id, UserId = 2, IsHelper = false }))
local start = data(ink).PlayerCash
assert(call(ink, "Collect", { RestaurantId = id, Amount = data(ink).Balance }))
local extra = data(ink).PlayerCash - start

-- Editing the layout
local function edit(action, d)
    d.RestaurantId = id
    return call(ink, action, d)
end
assert(not edit("PlaceFurniture", { Id = "Plant", X = 14, Z = 9, R = 0 }), "no editing while open")
call(ink, "ToggleOpen", { RestaurantId = id, IsOpen = false })
assert(not edit("PlaceFurniture", { Id = "Plant", X = 14, Z = 9, R = 0 }), "no editing with customers inside")
run(400)
assert(model(ink).Ambience.Talk.Volume == 0, "nobody there, nobody talks")
assert(edit("PlaceFurniture", { Id = "Plant", X = 14, Z = 9, R = 0 }))
assert(data(ink).PlayerCash == 1000 + earned - 60 + extra)
for _, bad in ipairs({ { X = 14, Z = 9 }, { X = 10, Z = 1 }, { X = 4, Z = 5 }, { X = 17, Z = 5 }, { X = 14, Z = 11 }, { X = 14.5, Z = 9 },
    { X = 0 / 0, Z = 9 }, { X = math.huge, Z = 9 }, { X = "1", Z = 7 }, { X = 15, Z = 9, R = 4 }, { X = 15, Z = 9, Id = "Castle" }, { X = 15, Z = 9, Id = "BillCounter" } }) do
    assert(not edit("PlaceFurniture", { Id = bad.Id or "Plant", X = bad.X, Z = bad.Z, R = bad.R or 0 }), "bad spot accepted")
end
assert(not edit("PlaceFurniture", { Id = "Stove", X = 13, Z = 8, R = 0 }), "overlap")
local plantUid = data(ink).Building.Furniture[#data(ink).Building.Furniture].Uid
assert(edit("MoveFurniture", { Uid = plantUid, X = 14, Z = 8, R = 1 }))
assert(edit("SellFurniture", { Uid = plantUid }))
assert(not edit("SellFurniture", { Uid = plantUid }), "sold twice")
assert(data(ink).PlayerCash == 970 + earned + extra, "half the price back")
local stove
for _, entry in ipairs(data(ink).Building.Furniture) do if entry.Id == "Stove" then stove = entry end end
assert(edit("SellFurniture", { Uid = stove.Uid }))
local opened, why = call(ink, "ToggleOpen", { RestaurantId = id, IsOpen = true })
assert(not opened and why:find("stove"), "cannot open without a stove")
assert(edit("PlaceFurniture", { Id = "Stove", X = 7, Z = 9, R = 0 }))
assert(data(ink).PlayerCash == 570 + earned + extra)
assert(call(ink, "ToggleOpen", { RestaurantId = id, IsOpen = true }))

-- Ignored customers leave, free their seats and lower the rating
run(400)
assert(data(ink).Ratings.ReviewCount > 3, "seats are reused")
assert(data(ink).Ratings.Service < 3)

-- The staff
local function countStaff()
    local n = 0
    for _, c in ipairs(model(ink):GetChildren()) do if c.Name == "Staff" then n = n + 1 end end
    return n
end
local function staff(action, extra)
    extra = extra or {}
    extra.RestaurantId = id
    return call(ink, action, extra)
end
local function setJob(index, role) -- only this one
    assert(staff("SetRole", { Index = index, Role = role, IsOn = true }))
    for other in pairs(data(ink).Employees[index].Roles) do
        if other ~= role then assert(staff("SetRole", { Index = index, Role = other, IsOn = false })) end
    end
end
for _, bad in ipairs({ 0, 9, 1.5, "1", 0 / 0 }) do assert(not staff("Hire", { Id = bad }) and not staff("Decline", { Id = bad })) end
do -- enough for the wages, whatever the guests pay
    local wallet = require(folder.PlayerProfileService):GetProfile(ink).Economy
    wallet.Cash = wallet.Cash + 10000
end
assert(hire(ink) and #data(ink).Employees == 1)
assert(data(ink).Employees[1].Roles.Chef, "the first one cooks")
local people = require(folder.RestaurantProfileService):GetRestaurant(id).Employees
local orders = data(ink).TotalOrders
cleanAll(ink)
for _ = 1, 40 do run(10) cleanAll(ink) end
assert(countStaff() == 1 and data(ink).TotalOrders >= orders + 4, "a chef alone cooks and serves: " .. data(ink).TotalOrders - orders)
assert(data(ink).TotalExpenses > 0 and people[1].Jobs > 3, "paid by the minute")
do
    local today, count = data(ink).Today, 0
    for _, sold in pairs(today.Dishes) do count = count + sold.Amount end
    assert(today.Costs.Staff > 0 and today.Sales == data(ink).TotalRevenue and count == today.Sales)
    today.Day = 1
    assert(data(ink).Today.Sales == 0 and data(ink).TotalRevenue > 0, "a new day")
end
-- Nobody sits at a dirty table
do
    local customers = require(folder.CustomerService)
    local expected = data(ink).TotalCustomers
    run(400)
    local dirty = 0
    for seat in pairs(customers:GetDirtySeats(model(ink))) do
        dirty = dirty + 1
        assert(not customers:GetTakenSeats(model(ink))[seat], "somebody sits in the dirt")
    end
    assert(dirty >= 4 and model(ink):GetAttribute("DirtySeats") == dirty, dirty)
    local full = data(ink).TotalOrders
    -- A cleaner fixes that
    assert(hire(ink) and data(ink).Employees[2].Roles.Waiter, "the next free job")
    assert(not staff("SetRole", { Index = 2, Role = "King", IsOn = true }) and not staff("SetRole", { Index = 7, Role = "Chef", IsOn = true }))
    setJob(2, "Cleaner")
    run(800)
    assert(data(ink).TotalOrders > full + 4 and people[2].Jobs >= 4, "clean tables bring guests " .. data(ink).TotalOrders - full .. " " .. people[2].Jobs)
    -- A waiter brings what the chef and the player cooked
    setJob(2, "Waiter")
    local jobs = people[2].Jobs
    for _ = 1, 40 do run(10) cleanAll(ink) end
    assert(people[2].Jobs > jobs + 2, "the waiter serves")
    setJob(1, "Cleaner")
    run(60)
    run(200, function() return model(ink):GetAttribute("WaitingOrders") > 0 end)
    takeBill(ink, ink)
    local served, mine = data(ink).TotalOrders, people[2].Jobs
    cookBill(ink, ink)
    assert(not lastStatus[ink].Bill and lastToast[ink]:find("waiter"), "handed over")
    local told = false
    run(120, function() told = told or lastToast[ink]:find(" DISH ") end)
    assert(data(ink).TotalOrders == served + 1 and people[2].Jobs == mine + 1 and told, lastToast[ink])
    -- A cashier makes guests wait longer
    setJob(2, "Cashier")
    run(200, function() return model(ink):GetAttribute("HasCashier") end)
    assert(model(ink):GetAttribute("HasCashier"), "stands at the till")
    local left = 0
    run(900, function()
        for _, order in ipairs(customers:GetOrders(model(ink))) do left = math.max(left, customers:GetSecondsLeft(order)) end
        return left > require(folder.CookingRules).PATIENCE_SECONDS and people[2].Jobs > mine + 1
    end)
    assert(left > require(folder.CookingRules).PATIENCE_SECONDS and people[2].Jobs > mine + 1, left)
    setJob(2, "Waiter")
    run(20)
    assert(not model(ink):GetAttribute("HasCashier"))
    -- One person can do everything
    assert(not staff("SetRole", { Index = 2, Role = "Waiter", IsOn = false }), "at least one job")
    assert(staff("Fire", { Index = 1 }))
    for _, role in ipairs({ "Chef", "Cleaner", "Cashier" }) do assert(staff("SetRole", { Index = 1, Role = role, IsOn = true })) end
    run(120)
    local sold, cleaned = data(ink).TotalOrders, false
    run(900, function()
        if (model(ink):GetAttribute("DirtySeats") or 0) > 0 then dirty = -1 elseif dirty == -1 then cleaned = true end
    end)
    assert(countStaff() == 1 and data(ink).TotalOrders > sold + 8 and cleaned, data(ink).TotalOrders - sold)
    assert(call(ink, "ToggleOpen", { RestaurantId = id, IsOpen = false }))
    run(400)
    assert(model(ink):GetAttribute("HasCashier"), "at the till when there is nothing else to do")
    assert(call(ink, "ToggleOpen", { RestaurantId = id, IsOpen = true }))
    assert(hire(ink))
    setJob(1, "Waiter")
    setJob(2, "Chef")
end
-- Wages
for _, bad in ipairs({ 0, 7, 105, -5, "20", 0 / 0 }) do assert(not staff("SetWage", { Index = 1, Wage = bad })) end
assert(staff("SetWage", { Index = 1, Wage = 5 }) and staff("SetWage", { Index = 2, Wage = 100 }))
people[2].Skill = 20
run(300)
do
    local rules = require(folder.EmployeeRules)
    local poor, rich = data(ink).Employees[1], data(ink).Employees[2]
    assert((poor.Mood == "Angry" or poor.Mood == "Unhappy") and rich.Mood == "Happy", poor.Mood .. " " .. rich.Mood)
    local profile = require(folder.RestaurantProfileService):GetRestaurant(id)
    local owner = require(folder.PlayerProfileService):GetProfile(ink)
    local cash, balance = owner.Economy.Cash, profile.Business.Balance
    owner.Economy.Cash, profile.Business.Balance = 0, 0
    people[2].Wage = 100000
    run(16)
    assert(people[2].IsUnpaid and data(ink).Employees[2].Reason == "does not work without pay")
    local jobs = people[2].Jobs
    run(60)
    assert(people[2].Jobs <= jobs + 1, "no pay, no work")
    people[2].Wage, people[2].Owed = 20, 5
    owner.Economy.Cash = 50
    profile.Business.Balance = 0
    run(16)
    assert(not people[2].IsUnpaid, "the wallet helps out")
    -- What was paid in advance comes first
    people[2].Owed = -100
    run(60)
    assert(people[2].Owed > -100 and people[2].Owed < 0 and not people[2].IsUnpaid)
    owner.Economy.Cash, profile.Business.Balance = cash, balance
end
assert(staff("Fire", { Index = 1 }))
run(60)
assert(countStaff() == 1 and #data(ink).Employees == 1, "they leave")
assert(not staff("Fire", { Index = 2 }))
setJob(1, "Chef")
cleanAll(ink)
local savedCash = data(ink).PlayerCash

-- Leaving removes the building; coming back restores the restaurant on any plot
leave(ink)
assert(not workspace.Restaurants:FindFirstChild("Restaurant_1"), "the building is removed")
claim(stranger, 3)
assert(model(stranger), "the plot can be claimed again")
ink = join("Ink", 1)
claim(ink, 20)
assert(model(ink) and data(ink).Menu[1].Name == "ข้าวผัดกะเพราไก่", "the menu was saved")
assert(data(ink).PlayerCash == savedCash, "the wallet was saved")
run(5)
assert(countStaff() == 1, "the staff comes back")
assert(#data(ink).Building.Furniture == 15, "the layout was saved")

-- More stars, more customers; too few tables make them angry
local ratings = require(folder.RestaurantProfileService):GetRestaurant(id).Ratings
local sawNoSeat = false
local function countVisitors(stars)
    local seen, total = {}, 0
    for _ = 1, 300 do
        ratings.Stars = stars
        run(1)
        sawNoSeat = sawNoSeat or (lastToast[ink] or ""):find("left angry: ") ~= nil
        for _, c in ipairs(model(ink):GetChildren()) do
            if c.Name == "Customer" and not seen[c] then seen[c] = true total = total + 1 end
        end
    end
    return total
end
assert(call(ink, "ToggleOpen", { RestaurantId = id, IsOpen = true }))
local few, many = countVisitors(0), countVisitors(5)
assert(many > few * 2 and many > 36, few .. " and " .. many)
assert(sawNoSeat, "three tables are not enough at 5 stars")

-- Strangers never share a table, friends do
do
    local customers = require(folder.CustomerService)
    local pairsSeen = false
    for second = 1, 1200 do
        if second > 300 and pairsSeen then break end
        run(1)
        cleanAll(ink)
        local parties = {}
        for seat, party in pairs(customers:GetTakenSeats(model(ink))) do
            local uid = seat:GetAttribute("Uid")
            assert(not parties[uid] or parties[uid] == party, "strangers at one table")
            pairsSeen = pairsSeen or parties[uid] ~= nil
            parties[uid] = party
        end
    end
    assert(pairsSeen, "friends sit together")
end

-- Characters walk at their speed, on the ground, and clients see them on the way
do
    local npcs, tags = require(folder.Npc), game:GetService("CollectionService")
    local npc, humanoid = npcs.Create(workspace, "Test", vec(0, 3, 0), 10, { Pieces = {}, Description = new("HumanoidDescription") })
    local root = npc.HumanoidRootPart
    humanoid.HipHeight = 2
    assert(root.Anchored and tags:GetTagged("Npc")[#tags:GetTagged("Npc")] == root)
    local arrived
    task.spawn(function() arrived = npcs.Walk(npc, humanoid, { vec(20, 9, 0), vec(20, 9, 10) }) end)
    assert(root:GetAttribute("MoveTo").Position.X == 20 and math.abs(root:GetAttribute("MoveTo").Position.Y - 8.6) < 1e-9)
    assert(math.abs(root:GetAttribute("MoveSeconds") - 2) < 0.1)
    run(2.5)
    assert(root.Position.X == 20 and not arrived and root:GetAttribute("MoveTo").Position.Z == 10)
    run(1)
    assert(arrived and npc:GetPivot().Position.Z == 10)

    -- What a client does, also one that joins halfway
    vmeta.__index = (function(old) return function(v, k)
        if k == "Lerp" then return function(a, b, t) return a + (b - a) * t end end
        return old(v, k)
    end end)(vmeta.__index)
    task.spawn(function() npcs.Walk(npc, humanoid, { vec(20, 9, 30) }) end)
    run(1)
    local frame
    local connect = { Connect = function(_, f) frame = f end }
    local seen = { Position = root.Position, Rotation = any }
    local fake = setmetatable({ GetAttribute = function(_, k) return root:GetAttribute(k) end,
        GetAttributeChangedSignal = function() return signal() end, IsDescendantOf = function() return true end, CFrame = seen }, {})
    local oldGet, oldGoal, oldNew = methods.GetService, root:GetAttribute("MoveTo"), CFrame.new
    root:SetAttribute("MoveTo", { Position = oldGoal.Position, Rotation = any })
    CFrame.new = function(p) return setmetatable({ Position = p }, { __mul = function(a) return a end }) end
    function methods:GetService(name)
        if name == "RunService" then return { RenderStepped = connect, IsServer = function() return true end } end
        if name == "CollectionService" then return { GetInstanceAddedSignal = function() return signal() end, GetTagged = function() return { fake } end } end
        return oldGet(self, name)
    end
    load_file("src/StarterPlayer/StarterPlayerScripts/Controllers/Npcs.client.lua")()
    methods.GetService = oldGet
    frame(0.5)
    assert(math.abs(fake.CFrame.Position.Z - 25) < 1, "halfway, smoothly")
    frame(5)
    assert(fake.CFrame.Position.Z == 30, "never further than the goal")
    CFrame.new = oldNew
    run(2)
    npc:Destroy()
end

-- People in line do not stand inside each other
do
    local sawLine, tightSeconds = false, 0
    local npcs = require(folder.Npc)
    local say = npcs.Say
    npcs.Say = function(npc, text) if text:find("please") then task.wait(8) end say(npc, text) end -- slow orders
    assert(call(ink, "ToggleOpen", { RestaurantId = id, IsOpen = false }))
    run(400)
    assert(call(ink, "ToggleOpen", { RestaurantId = id, IsOpen = true }))
    for _ = 1, 20 do
        cleanAll(ink)
        require(folder.CustomerService):InviteNow(model(ink))
        run(1)
        local places = {}
        for _, npc in ipairs(require(folder.CustomerService):GetQueue(model(ink))) do table.insert(places, npc:GetPivot().Position.X) end
        table.sort(places)
        local isTight = false
        for i = 2, #places do
            sawLine = true
            isTight = isTight or places[i] - places[i - 1] < 3
        end
        -- The server only knows where they arrive, so they may overlap while one steps forward.
        tightSeconds = isTight and tightSeconds + 1 or 0
        assert(tightSeconds < 5, "two people in one spot")
    end
    assert(sawLine, "customers stand in line")
    npcs.Say = say
end

-- Building
assert(call(ink, "ToggleOpen", { RestaurantId = id, IsOpen = false }))
run(400)
local function cash() return data(ink).PlayerCash end
local before2 = cash()
assert(edit("BuildFloor", { Cells = { { X = 14, Z = 9 }, { X = 15, Z = 9 }, { X = 14, Z = 9 } }, Id = "Marble" }))
assert(cash() == before2 - 24, "two marble tiles")
assert(edit("BuildFloor", { Cells = { { X = 14, Z = 9 } } }) and cash() == before2 - 18, "half back")
for _, bad in ipairs({ { Cells = 5, Id = "Oak" }, { Cells = { { X = 1, Z = 1 } }, Id = "Oak" }, { Cells = { 7 }, Id = "Oak" },
    { Cells = { { X = 14, Z = 9 } }, Id = "Lava" }, { Cells = { { X = 0 / 0, Z = 9 } }, Id = "Oak" } }) do
    assert(not edit("BuildFloor", bad), "bad floor accepted")
end
before2 = cash()
assert(edit("BuildWalls", { Edges = { { X = 14, Z = 8, Side = "N" }, { X = 15, Z = 8, Side = "N" } }, Kind = "Wall", Paper = "Brick" }))
assert(cash() == before2 - 30)
assert(edit("BuildWalls", { Edges = { { X = 14, Z = 8, Side = "N" } }, Kind = "Wall", Paper = "Brick" }) and cash() == before2 - 30, "same wall is free")
assert(edit("BuildWalls", { Edges = { { X = 14, Z = 8, Side = "N" } } }) and cash() == before2 - 23)
for _, bad in ipairs({ { Edges = { { X = 10, Z = 1, Side = "N" } }, Kind = "Wall", Paper = "Brick" },
    { Edges = { { X = 14, Z = 9, Side = "Q" } }, Kind = "Wall", Paper = "Brick" }, { Edges = {}, Kind = "Wall", Paper = "Gold" },
    { Edges = { {} }, Kind = "Wall", Paper = "Brick" }, { Edges = { { X = 6, Z = 2, Side = "W" } }, Kind = "Wall", Paper = "Brick" } }) do
    assert(not edit("BuildWalls", bad), "bad wall accepted")
end

assert(edit("BuildRoof", { Cells = { { X = 14, Z = 9 } }, Id = "Straw" }) and data(ink).Building.Roofs["14,9"] == "Straw")
assert(not edit("BuildRoof", { Cells = { { X = 14, Z = 9 } }, Id = "Oak" }), "a floor is not a roof")
assert(edit("BuildRoof", { Cells = { { X = 14, Z = 9 } } }) and not data(ink).Building.Roofs["14,9"])

-- The bill: nothing is paid until SAVE, and nothing unpaid is ever kept
do
    local function raw(action, d) d = d or {} d.RestaurantId = id return rawCall(ink, action, d) end
    local compare = require(shared.BuildBill).Compare
    local function bill() return compare(data(ink).BuildingBefore, data(ink).Building) end
    local wallet, size = cash(), #data(ink).Building.Furniture
    assert(not raw("PlaceFurniture", { Id = "Plant", X = 14, Z = 9, R = 0 }) and not raw("SaveEdit") and not raw("CancelEdit"), "not without BUILD")
    assert(raw("StartEdit") and bill().Total == 0 and #bill().Lines == 0)
    assert(raw("PlaceFurniture", { Id = "Plant", X = 14, Z = 9, R = 0 }) and raw("PlaceFurniture", { Id = "Plant", X = 15, Z = 9, R = 0 }))
    assert(raw("BuildFloor", { Cells = { { X = 14, Z = 8 } }, Id = "Marble" }))
    local b = bill()
    assert(cash() == wallet and b.Categories.Decoration == 120 and b.Categories.Floors == 12 and b.Total == 132 and #b.Lines == 2 and b.Lines[1].Count == 2)
    assert(not call(ink, "ToggleOpen", { RestaurantId = id, IsOpen = true }), "not open with unpaid things")
    -- Selling something new takes it off the bill, storing it does not
    local furniture = data(ink).Building.Furniture
    local first, second = furniture[#furniture - 1], furniture[#furniture]
    assert(raw("SellFurniture", { Uid = second.Uid }) and bill().Total == 72)
    assert(raw("StoreFurniture", { Uid = first.Uid }) and bill().Total == 72 and #data(ink).Building.Storage == 1 and not raw("StoreFurniture", { Uid = first.Uid }))
    assert(raw("BuildFloor", { Cells = { { X = 14, Z = 8 } } }) and bill().Total == 60, "laid and taken away")
    -- Leaving now keeps the old building, in the save as well
    local saved = require(folder.RestaurantProfileService):GetRestaurant(id)
    assert(#saved.BuildingBefore.Furniture == size and #saved.BuildingBefore.Storage == 0)
    assert(raw("CancelEdit") and #data(ink).Building.Furniture == size and #data(ink).Building.Storage == 0 and cash() == wallet)
    -- Too expensive
    assert(raw("StartEdit") and raw("PlaceFurniture", { Id = "Plant", X = 14, Z = 9, R = 0 }))
    saved.Economy.Cash = 59
    local ok, why = raw("SaveEdit")
    assert(not ok and why:find("1G more") and cash() == 59)
    saved.Economy.Cash = 60
    assert(raw("SaveEdit") and cash() == 0 and not data(ink).BuildingBefore)
    -- What is paid can be put away and comes back for free
    local plant = data(ink).Building.Furniture[#data(ink).Building.Furniture]
    assert(raw("StartEdit") and raw("StoreFurniture", { Uid = plant.Uid }) and raw("SaveEdit") and cash() == 0)
    assert(not model(ink).Furniture:FindFirstChild("Item_" .. plant.Uid))
    assert(raw("StartEdit") and not raw("PlaceFurniture", { Uid = 999, X = 14, Z = 8, R = 0 }))
    -- The new one gets another number than the one that was sold
    assert(raw("SellFurniture", { Uid = plant.Uid }) and raw("PlaceFurniture", { Id = "Plant", X = 14, Z = 8, R = 0 }) and bill().Total == 30 and #bill().Lines == 2)
    assert(raw("CancelEdit") and raw("StartEdit") and raw("PlaceFurniture", { Uid = plant.Uid, X = 14, Z = 8, R = 0 }) and bill().Total == 0)
    assert(raw("SaveEdit") and #data(ink).Building.Storage == 0 and #data(ink).Building.Furniture == size + 1)
    assert(call(ink, "SellFurniture", { RestaurantId = id, Uid = plant.Uid }) and cash() == 30)
    -- Somebody who crashed while building
    raw("StartEdit") raw("PlaceFurniture", { Id = "Plant", X = 14, Z = 9, R = 0 })
    local copy = saved.BuildingBefore
    assert(#copy.Furniture == size and #saved.Building.Furniture == size + 1)
    raw("CancelEdit")
    saved.Economy.Cash = wallet
end

-- Growing: from level 3 customers order at the table and bills are printed
local PlayerProfiles = require(folder.PlayerProfileService)
PlayerProfiles:GetProfile(ink).Economy.Cash = 100
assert(not edit("Upgrade", {}), "upgrades cost money")
PlayerProfiles:GetProfile(ink).Economy.Cash = 20000
assert(edit("Upgrade", {}) and edit("Upgrade", {}) and data(ink).Building.Level == 3 and cash() == 10500)
local opened2, why3 = call(ink, "ToggleOpen", { RestaurantId = id, IsOpen = true })
assert(not opened2 and why3:find("bill printer"))
assert(edit("PlaceFurniture", { Id = "BillCounter", X = 5, Z = 12, R = 0 }))
assert(staff("Fire", { Index = 1 }))
run(5)
assert(call(ink, "ToggleOpen", { RestaurantId = id, IsOpen = true }))
run(200, function() return model(ink):GetAttribute("WaitingOrders") > 0 end)
use(ink, "Bills")
assert(lastToast[ink]:find("cashier"), "bills are printed first")
use(ink, "Cashier")
assert(model(ink):GetAttribute("KitchenBills") > 0 and station(ink, "Bills").Papers._c[1])
takeBill(ink, ink)
cookBill(ink, ink)
local sold = data(ink).TotalOrders
lastStatus[ink].Bill.Customer.HumanoidRootPart.ServePrompt.Triggered:Fire(ink)
assert(data(ink).TotalOrders == sold + 1, "served in the big restaurant")
savedCash = cash()

-- Second and third floor
local function call2(action, d) assert(edit(action, d)) end
assert(call(ink, "ToggleOpen", { RestaurantId = id, IsOpen = false }))
run(400)
PlayerProfiles:GetProfile(ink).Economy.Cash = 24999
assert(not edit("BuyStorey", {}), "the second floor costs 25,000")
assert(not edit("PlaceFurniture", { Id = "Stairs", X = 16, Z = 10, R = 0 }), "no stairs to nowhere")
PlayerProfiles:GetProfile(ink).Economy.Cash = 400000
call2("BuyStorey", {}) assert(cash() == 375000)
call2("PlaceFurniture", { Id = "Stairs", X = 16, Z = 10, R = 0 })
assert(not edit("PlaceFurniture", { Id = "CafeTable", X = 8, Z = 112, R = 0 }), "no floor to stand on")
local cells = {}
for x = 6, 19 do for z = 110, 116 do table.insert(cells, { X = x, Z = z }) end end
call2("BuildFloor", { Cells = cells, Id = "Oak" })
call2("PlaceFurniture", { Id = "CafeTable", X = 8, Z = 112, R = 0 })
assert(not edit("BuildFloor", { Cells = { { X = 8, Z = 112 } } }), "no floor removed under a table")
assert(not edit("PlaceFurniture", { Id = "Plant", X = 16, Z = 111, R = 0 }), "the stairwell stays open")
-- Only the table upstairs is left, so customers must take the stairs
for _, entry in ipairs({ table.unpack(data(ink).Building.Furniture) }) do
    if entry.Id == "SmallTable" then call2("SellFurniture", { Uid = entry.Uid }) end
end
local upstairs = 0
assert(call(ink, "ToggleOpen", { RestaurantId = id, IsOpen = true }))
for _ = 1, 200 do
    run(1)
    for _, c in ipairs(model(ink):GetChildren()) do
        if c.Name == "Customer" and c:GetPivot().Position.Y - model(ink):GetAttribute("Center").Y > 10 then upstairs = upstairs + 1 end
    end
end
assert(upstairs > 0 and model(ink):GetAttribute("WaitingOrders") > 0, "customers order upstairs")
assert(call(ink, "ToggleOpen", { RestaurantId = id, IsOpen = false }))
run(400)
call2("BuyStorey", {}) assert(data(ink).Building.Storeys == 3)
assert(not edit("BuyStorey", {}), "three floors at most")
savedCash = cash()

-- An old save starts again as a stand but keeps the money and the menu
leave(ink)
local old = database.Player_1.Restaurants[1]
old.DataVersion = 2
old.Building = { Furniture = {} }
ink = join("Ink", 1)
claim(ink, 20)
assert(#data(ink).Building.Furniture == 15 and #data(ink).Menu == 1 and data(ink).PlayerCash == savedCash)

-- A save from the bigger plots: everything moves along, and what is outside now is paid back
do
    local big = join("Big", 40)
    claim(big, 12, "Cafe")
    local profile = require(folder.RestaurantProfileService):GetRestaurant(data(big).RestaurantId)
    local before, wallet = data(big).Building, data(big).PlayerCash
    local moved = clone(before)
    moved.Level = 3
    onBigPlot(moved)
    table.insert(moved.Furniture, { Uid = 99, Id = "Plant", X = 5, Z = 9, R = 0 })
    moved.Floors["6,19"] = "Oak"
    moved.Walls["6,19,W"] = { Kind = "Window", Paper = "Cream" }
    profile.Building, profile.DataVersion = moved, 6
    leave(big)
    big = join("Big", 40)
    claim(big, 12, "Cafe")
    local after = data(big).Building
    assert(data(big).PlayerCash == wallet + 60 + 5 + 25, data(big).PlayerCash - wallet)
    assert(#after.Furniture == #before.Furniture)
    for i, e in ipairs(before.Furniture) do assert(after.Furniture[i].X == e.X and after.Furniture[i].Z == e.Z, e.Id) end
    for _, group in ipairs({ "Floors", "Roofs", "Walls" }) do
        for place in pairs(before[group]) do assert(after[group][place], place) end
        for place in pairs(after[group]) do assert(before[group][place], place) end
    end
    leave(big)
    big = join("Big", 40)
    claim(big, 12, "Cafe")
    assert(data(big).PlayerCash == wallet + 90 and data(big).Building.Furniture[1].X == before.Furniture[1].X, "only once")

    -- Better stations
    local bigId = data(big).RestaurantId
    call(big, "ToggleOpen", { RestaurantId = bigId, IsOpen = false })
    run(400)
    local economy, stove = require(folder.PlayerProfileService):GetProfile(big).Economy, nil
    for _, e in ipairs(after.Furniture) do if e.Id == "Stove" then stove = e end end
    local function upgrade(uid) return call(big, "UpgradeFurniture", { RestaurantId = bigId, Uid = uid }) end
    economy.Cash = 1199
    assert(not upgrade(stove.Uid) and not upgrade(999) and not upgrade("x") and not upgrade(nil))
    local zone = station(big, "Stove"):GetAttribute("SkillZone")
    economy.Cash = 4000
    assert(upgrade(stove.Uid) and economy.Cash == 2800 and math.abs(station(big, "Stove"):GetAttribute("SkillZone") - zone * 1.25) < 1e-9)
    assert(upgrade(stove.Uid) and economy.Cash == 400 and station(big, "Stove"):GetAttribute("Speed") == 1.3)
    economy.Cash = 1e6
    assert(not upgrade(stove.Uid) and not upgrade(before.Furniture[1].Uid), "the best stove, and a fridge")
    assert(call(big, "MoveFurniture", { RestaurantId = bigId, Uid = stove.Uid, X = stove.X, Z = stove.Z, R = stove.R }) and station(big, "Stove"):GetAttribute("Speed") == 1.3)
    economy.Cash = 0
    assert(call(big, "SellFurniture", { RestaurantId = bigId, Uid = stove.Uid }) and economy.Cash == 2200, "half of everything")
    -- Leaving while building: what was not paid is gone, what was there is back
    do
        local only, size = { RestaurantId = bigId }, #data(big).Building.Furniture
        assert(rawCall(big, "StartEdit", only) and rawCall(big, "PlaceFurniture", { RestaurantId = bigId, Id = "Stove", X = stove.X, Z = stove.Z, R = stove.R }))
        assert(rawCall(big, "SellFurniture", { RestaurantId = bigId, Uid = data(big).Building.Furniture[1].Uid }) and economy.Cash == 2200)
        leave(big)
        big = join("Big", 40)
        claim(big, 12, "Cafe")
        assert(#data(big).Building.Furniture == size and not data(big).BuildingBefore and data(big).PlayerCash >= 2200 and data(big).PlayerCash < 2400)
    end
    leave(big)
end
do -- decoration: more kinds of things look better than many of the same
    local catalog = require(shared.FurnitureCatalog)
    local function looks(...)
        local b = { Floors = {}, Walls = {}, Furniture = {} }
        for _, i in ipairs({ ... }) do table.insert(b.Furniture, { Id = i }) end
        return catalog.GetDecor(b)
    end
    assert(looks("Plant", "Plant", "Plant") == 3 and looks("Plant", "Plant", "Plant", "Plant", "Stove") == 3 and looks("Aquarium", "Plant") == 5)
    assert(select(2, looks()) == "Plain" and select(2, looks("Aquarium", "Fountain", "Jukebox", "LuckyCat")) == "Beautiful")
end

-- Ingredients: they run out, a van brings more, and somebody puts them away
do
    local cook = join("Cook", 50)
    workspace.RestaurantPlots.Plot_15.ClaimPrompt.Triggered:Fire(cook)
    assert(call(cook, "ClaimPlot", { Slot = 1, Kind = "Thai" }) and call(cook, "ToggleOpen", { RestaurantId = data(cook).RestaurantId, IsOpen = true }))
    local cookId = data(cook).RestaurantId
    local profile = require(folder.RestaurantProfileService):GetRestaurant(cookId)
    local economy = require(folder.PlayerProfileService):GetProfile(cook).Economy
    local stock = profile.Inventory.Ingredients
    local customers = require(folder.CustomerService)
    assert(stock.water == 10 and stock.ice == 10 and stock.rice == 10 and not stock.shrimp, "a start for the first dishes")
    -- Taking food costs it
    run(200, function() return model(cook):GetAttribute("KitchenBills") > 0 end)
    takeBill(cook, cook)
    local first = customers:GetOrders(model(cook))
    local recipe
    for _, order in ipairs(first) do if order.Number == lastStatus[cook].Bill.Number then recipe = order.Recipe end end
    local before = clone(stock)
    useAt(cook, cook, "Storage")
    assert(lastStatus[cook].Stock == stock)
    send(cook, "TakeAll")
    send(cook, "TakeAll")
    for _, item in ipairs(recipe.Ingredients) do assert(stock[item.IngredientId] == before[item.IngredientId] - 1, item.IngredientId) end
    send(cook, "ThrowAway")
    local wanted = recipe.Ingredients[1].IngredientId
    stock[wanted] = 0
    useAt(cook, cook, "Storage")
    send(cook, "TakeIngredient", wanted)
    assert(not lastStatus[cook].Holding and lastToast[cook]:find("left. Order more") and stock[wanted] == 0)
    -- Nobody orders what is not there, and nobody comes for nothing
    call(cook, "ToggleOpen", { RestaurantId = cookId, IsOpen = false })
    run(500)
    for i in pairs(stock) do stock[i] = 0 end
    stock.water, stock.ice = 2, 1
    assert(call(cook, "ToggleOpen", { RestaurantId = cookId, IsOpen = true }))
    local seen = {}
    run(300, function()
        for _, order in ipairs(customers:GetOrders(model(cook))) do seen[order] = order.Recipe.Name end
        assert(customers:HasCustomers(model(cook)) or true)
    end)
    local count = 0
    for _, name in pairs(seen) do count = count + 1 assert(name == "Iced Water", name) end
    assert(count >= 1 and #customers:GetOrders(model(cook)) <= 1, "one portion of ice, one glass at a time")
    assert(model(cook):GetAttribute("SoldOut") == 3 and lastToast[cook], model(cook):GetAttribute("SoldOut"))
    -- Ordering
    local function order(items) return call(cook, "OrderIngredients", { RestaurantId = cookId, Items = items, Speed = "Priority" }) end
    for _, bad in ipairs({ "x", {}, { rice = 0 }, { rice = -5 }, { rice = 1.5 }, { rice = 0 / 0 }, { rice = 1e9 }, { gold = 5 }, { 5 }, { rice = "5" } }) do
        assert(not order(bad), "bad order accepted")
    end
    assert(not order(nil))
    local catalog = require(shared.IngredientCatalog)
    local rules = require(shared.DeliveryRules)
    local weight = 10 * 0.15 + 5 * 0.06
    assert(rules.GetFee(weight, rules.GetSpeed("Slow")) == 14 and rules.GetFee(weight, rules.GetSpeed("Regular")) == 28 and rules.GetFee(50, rules.GetSpeed("Priority")) == 440)
    for _, bad in ipairs({ "Rocket", 5, {} }) do assert(not call(cook, "OrderIngredients", { RestaurantId = cookId, Items = { rice = 5 }, Speed = bad })) end
    assert(not call(cook, "OrderIngredients", { RestaurantId = cookId, Items = { rice = 5 } }))
    local cost = 10 * catalog.GetPortionPrice("rice") + 5 * catalog.GetPortionPrice("egg") + 55
    economy.Cash, profile.Business.Balance = 10, cost - 11
    assert(not order({ rice = 10, egg = 5 }) and economy.Cash == 10, "too expensive")
    profile.Business.Balance = cost + 90
    local spent = profile.Business.TotalExpenses
    local ok, why = order({ rice = 10, egg = 5 })
    assert(ok and economy.Cash == 0 and profile.Business.Balance == 100, tostring(why) .. economy.Cash .. " " .. profile.Business.Balance)
    assert(profile.Business.TotalExpenses == spent + cost and stock.rice == 0)
    local costs = data(cook).Today.Costs
    assert(costs.Delivery == 55 and costs.Food == cost - 55, "the Money page")
    assert(not order({ rice = 5 }), "one order at a time")
    assert(model(cook):GetAttribute("Delivery") == "Truck")
    run(1.1)
    assert(model(cook):GetAttribute("DeliverySeconds") > 5 and model(cook):GetAttribute("DeliveryStops") == 0)
    local trucks, courier = workspace.Trucks:GetChildren(), nil
    assert(#trucks == 2)
    run(60, function() courier = courier or model(cook):FindFirstChild("Courier") return courier end)
    assert(courier and courier:FindFirstChild("CarriedBox"), "somebody gets out with a box")
    local near = 0
    for _, truck in ipairs(trucks) do
        local offset = truck:GetChildren()[1].Position - model(cook):GetAttribute("Center")
        if math.abs(offset.X - 9) < 0.1 and math.abs(offset.Z + 40.5) < 0.1 then near = near + 1 end
    end
    assert(near == 1, "the truck waits in front of the shop")
    run(60, function() return model(cook):GetAttribute("Delivery") == "Box" end)
    local box = station(cook, "Cashier"):FindFirstChild("DeliveryBox")
    assert(box and stock.rice == 0, "it stands at the cashier")
    run(100)
    assert(#workspace.Trucks:GetChildren() == 2 and not model(cook):FindFirstChild("Courier") and not model(cook):GetAttribute("DeliverySeconds"))
    for _, truck in ipairs(trucks) do assert(truck:GetChildren()[1].Position.X == -340, "back at the warehouse") end
    -- A stranger cannot take it; the owner can, once
    local boxPrompt = box:GetChildren()[1].CollectPrompt
    boxPrompt.Triggered:Fire(stranger)
    assert(stock.rice == 0)
    boxPrompt.Triggered:Fire(cook)
    boxPrompt.Triggered:Fire(cook)
    assert(stock.rice == 10 and stock.egg == 5 and not model(cook):GetAttribute("Delivery") and lastToast[cook]:find("In the fridge"))
    assert(not station(cook, "Cashier"):FindFirstChild("DeliveryBox"))
    -- The staff does it too, and cooks with it
    economy.Cash = 5000
    assert(hire(cook))
    for i in pairs(stock) do stock[i] = 0 end
    assert(order({ rice = 20, egg = 20 }))
    local sold = profile.Business.TotalOrders
    run(400, function() return profile.Business.TotalOrders >= sold + 2 end)
    assert(profile.Business.TotalOrders >= sold + 2 and stock.rice <= 18 and stock.rice >= 10, "a chef unpacks and cooks: " .. stock.rice)
    -- Leaving while the van is on its way loses nothing
    assert(order({ rice = 50 }))
    local rice = stock.rice
    leave(cook)
    cook = join("Cook", 50)
    workspace.RestaurantPlots.Plot_15.ClaimPrompt.Triggered:Fire(cook)
    assert(call(cook, "ClaimPlot", { Slot = 1, Kind = "Thai" }) and call(cook, "ToggleOpen", { RestaurantId = data(cook).RestaurantId, IsOpen = true }))
    profile = require(folder.RestaurantProfileService):GetRestaurant(cookId)
    assert(profile.Inventory.Box.rice == 50 and not profile.Inventory.OnTheWay)
    run(60, function() return not profile.Inventory.Box end)
    assert(not profile.Inventory.Box and profile.Inventory.Ingredients.rice >= rice + 40, "the chef puts it away")
    -- A save from when food was free
    profile.DataVersion, profile.Inventory = 7, { Ingredients = {} }
    local dish, rules = profile.Menu.Items[1], require(folder.CookingRules)
    local newPrice = math.floor(rules.GetFairPrice(dish))
    dish.Price = math.floor(math.min(20 + (rules.GetFairPrice(dish) - 12) / 2.3 * 3, 400))
    assert(dish.Price > newPrice + 5)
    leave(cook)
    cook = join("Cook", 50)
    workspace.RestaurantPlots.Plot_15.ClaimPrompt.Triggered:Fire(cook)
    assert(call(cook, "ClaimPlot", { Slot = 1, Kind = "Thai" }) and call(cook, "ToggleOpen", { RestaurantId = data(cook).RestaurantId, IsOpen = true }))
    assert(#data(cook).Ingredients >= 7)
    assert(math.abs(data(cook).Menu[1].Price - newPrice) <= 1, "old prices follow the new ones")
    for _, i in ipairs(data(cook).Ingredients) do assert(i.Have == 10 and i.Price >= 1, i.Id .. i.Have) end
    assert(data(cook).Building.Furniture[1].X == 5, "the layout does not move again")
    leave(cook)
end

-- One truck for everybody: Priority first, then the closest one, and nobody waits forever
do
    local people, order = {}, {}
    local service, rules = require(folder.DeliveryService), require(shared.DeliveryRules)
    local collected = {}
    -- plot, speed. All of them are ready at the same time.
    local PLOTS = { { 30, "Regular" }, { 33, "Slow" }, { 40, "Priority" }, { 31, "Regular" } }
    for i, plan in ipairs(PLOTS) do
        local p = join("Buyer" .. i, 70 + i)
        claim(p, plan[1], "Thai", 1, true)
        require(folder.PlayerProfileService):GetProfile(p).Economy.Cash = 5000
        people[i] = p
    end
    local function buy(i, speed) return call(people[i], "OrderIngredients", { RestaurantId = data(people[i]).RestaurantId, Items = { ice = 5 }, Speed = speed }) end
    for i in ipairs(PLOTS) do require(folder.RestaurantProfileService):GetRestaurant(data(people[i]).RestaurantId).Inventory.Ingredients.ice = 0 end
    assert(buy(2, "Slow"))
    run(100)
    assert(buy(1, "Regular"))
    run(65)
    assert(buy(3, "Priority"))
    run(15)
    assert(model(people[2]):GetAttribute("DeliveryStops") >= 1, "the slow one waits for the others")
    run(400, function()
        for i, p in ipairs(people) do
            if not collected[i] and model(p):GetAttribute("Delivery") == "Box" then collected[i] = true table.insert(order, i) end
        end
        return #order == 3
    end)
    assert(#order == 3, "everybody gets their order: " .. #order)
    assert(table.concat(order, " ") == "3 1 2", "priority comes first, slow last: " .. table.concat(order, " "))
    -- Many orders at once: the second truck helps
    run(100)
    for _, i in ipairs({ 4, 2, 1, 3 }) do
        require(folder.RestaurantProfileService):GetRestaurant(data(people[i]).RestaurantId).Inventory = { Ingredients = {} }
        assert(buy(i, "Priority"))
    end
    local moving = 0
    run(60, function()
        local now = 0
        for _, truck in ipairs(workspace.Trucks:GetChildren()) do now = now + (truck:GetChildren()[1].Position.X ~= -340 and 1 or 0) end
        moving = math.max(moving, now)
    end)
    run(120)
    assert(moving == 2, "only " .. moving .. " truck")
    for _, p in ipairs(people) do assert(model(p):GetAttribute("Delivery") == "Box") end
    for _, p in ipairs(people) do leave(p) end
    run(100)
    -- The way: always on a road, straight ahead or a turn, never back, and to the front of the shop
    local trucks = require(folder.TruckService)
    local stops = {}
    for x = -3, 3 do for z = -3, 3 do if x ~= 0 or z ~= 0 then
        for turns = 0, 3 do
            local stopX, stopZ = require(shared.LayoutRules).Turn(turns, 9, -45)
            local dx, dz = require(shared.LayoutRules).Turn(turns, 1, 0)
            table.insert(stops, { x * 90 + stopX, z * 90 + stopZ, dx, dz })
        end
    end end end
    local function isRoad(v) return (v + 45) % 90 == 0 and math.abs(v) <= 315 end
    local function check(way)
        for i = 2, #way do
            local a, b, c = way[i - 1], way[i], way[i + 1]
            assert((a[1] == b[1]) ~= (a[2] == b[2]), "straight roads")
            assert(a[1] == b[1] and isRoad(a[1]) or a[2] == b[2] and (isRoad(a[2]) or a[1] <= -315 and b[1] <= -315), "off the road")
            if c then assert((a[1] == b[1]) ~= (b[1] == c[1]), "a turn at every corner") end
        end
        trucks.ToLanes(way)
    end
    for _, stop in ipairs(stops) do
        local out = trucks.GetWayTo(nil, stop)
        check(out)
        local last = trucks.ToLanes(out)
        assert(last[#last][1] == stop[1] - 4.5 * stop[4] and last[#last][2] == stop[2] + 4.5 * stop[3], "on the side of the shop")
        assert(last[#last][3] == stop[3] and last[#last][4] == stop[4])
        check(trucks.GetWayHome(stop))
        for _, other in ipairs(stops) do
            local way = trucks.GetWayTo(stop, other)
            check(way)
            local function ahead(a, b, d) return (b[1] - a[1]) * d[3] + (b[2] - a[2]) * d[4] > 0 end
            assert(ahead(way[#way - 1], other, other) and ahead(stop, way[2], stop), "never back out of a stop")
        end
    end
end

-- The front is where the player stood. Everything works the same on all four sides
do
    local plan = require(shared.LayoutRules)
    local SIDES = { { 5, -20, 0 }, { -20, 5, 1 }, { -5, 20, 2 }, { 20, 19, 3 } }
    for i, side in ipairs(SIDES) do
        local p = join("Side" .. i, 90 + i)
        local plot = workspace.RestaurantPlots["Plot_" .. 20 + i].Position
        p.Character:PivotTo(CFrame.new(plot.X + side[1], 3, plot.Z + side[2]))
        assert(claim(p, 20 + i, "Italian", 1))
        local m, id = model(p), data(p).RestaurantId
        assert(m:GetAttribute("Facing") == side[3])
        local x, z = plan.Turn(side[3], 0, plan.STREET_Z)
        local stands = p.Character:GetPivot().Position
        assert(math.abs(stands.X - plot.X - x) < 1e-9 and math.abs(stands.Z - plot.Z - z) < 1e-9, "at the door")
        for _, point in ipairs({ vec(3, 1, -7), vec(-20, 0, 4) }) do
            local back = plan.ToPlan(m, plan.ToWorld(m, point.X, point.Y, point.Z))
            assert(back.X == point.X and back.Y == point.Y and back.Z == point.Z)
        end
        for _ = 1, 2 do assert(hire(p)) end
        local profile = require(folder.RestaurantProfileService):GetRestaurant(id)
        profile.Economy.Cash = 5000
        local seen, inside = 0, 0
        profile.Inventory.Ingredients.egg = 0
        assert(call(p, "OrderIngredients", { RestaurantId = id, Items = { egg = 20 }, Speed = "Priority" }))
        local truckOk = false
        run(500, function()
            for _, truck in ipairs(workspace.Trucks:GetChildren()) do
                local at = plan.ToPlan(m, truck:GetChildren()[1].Position)
                truckOk = truckOk or m:FindFirstChild("Courier") ~= nil and math.abs(at.X - 9) < 0.1 and math.abs(at.Z + 40.5) < 0.1
            end
            for _, c in ipairs(m:GetChildren()) do
                if c.Name == "Customer" and type(c:GetPivot().Position.X) == "number" then
                    local at = plan.ToPlan(m, c:GetPivot().Position)
                    seen = seen + 1
                    -- The fake CFrame of a seat stays at the origin, so who sits is not looked at.
                    local isSitting = math.abs(at.X) > 60 or math.abs(at.Z) > 60
                    assert(isSitting or at.Z >= plan.STREET_Z - 0.1 and at.Z < 25, "never behind the shop")
                    if not isSitting and at.Z > -25 then inside = inside + 1 end
                end
            end
        end)
        assert(truckOk, "the truck stops at the front, side " .. i)
        assert(seen > 0 and inside > 0 and profile.Business.TotalOrders > 3, "guests eat, side " .. i .. ": " .. profile.Business.TotalOrders)
        assert(not profile.Inventory.OnTheWay)
        leave(p)
    end
end

-- The best on this server, and how far new players got
do
    local a, b, c = join("Ann", 95), join("Bob", 96), join("Cat", 97)
    for i, p in ipairs({ a, b, c }) do claim(p, 24 + i, "Thai", 1, true) end
    local profiles, rankings = require(folder.PlayerProfileService), require(shared.Rankings)
    for i, p in ipairs({ a, b, c }) do
        profiles:GetProfile(p).Economy.Cash = 1e8 + i * 1000
        model(p):SetAttribute("Balance", i == 1 and 5000 or 0)
        local ratings = require(folder.RestaurantProfileService):GetRestaurant(data(p).RestaurantId).Ratings
        ratings.Stars, ratings.ReviewCount = 4.96 + i / 100, i == 3 and 19 or 20
    end
    run(6)
    for i, p in ipairs({ a, b, c }) do model(p):SetAttribute("Balance", i == 1 and 5000 or 0) end
    local top = rankings.Get()
    assert(top.Rated[1].UserId == 96 and top.Rated[2].UserId == 95 and (not top.Rated[3] or top.Rated[3].UserId ~= 97), "19 reviews are not enough")
    assert(top.Rich[1].Name == "Ann" and top.Rich[1].Value == 1e8 + 6000 and top.Rich[2].Name == "Cat")
    run(6)
    local texts = {}
    for _, d in ipairs(workspace.RankingBoards:GetDescendants()) do if d.ClassName == "TextLabel" then texts[d.Text] = (texts[d.Text] or 0) + 1 end end
    assert(texts["🥇 " .. top.Rated[1].Name .. "   5.0"] == 2, "on both boards")
    assert(table.concat(funnel.Ann, ",") == "Joined,Claimed a plot")
    assert(table.concat(funnel.Ink, ","):find("Joined,Claimed a plot,.*Opened") and table.find(funnel.Ink, "Sold 10 dishes"))
    for _, p in ipairs({ a, b, c }) do leave(p) end
end

-- Goals: three a day, one of them for the kitchen, each paid once
do
    local service, profiles = require(folder.GoalService), require(folder.PlayerProfileService)
    local fan = join("Fan", 80)
    claim(fan, 18, "Thai", 1, true)
    local kitchen = { ["Cook 3 gold dishes yourself"] = true, ["Cook 10 dishes yourself"] = true }
    local ids = { "Gold", "Cook", "Sell", "Happy", "Tip", "Clean", "Box", "Decorate" }
    for _ = 1, 60 do
        profiles:GetProfile(fan).Goals = nil
        local goals = data(fan).Goals
        local cooking, texts = 0, {}
        for _, goal in ipairs(goals.List) do
            cooking = cooking + (kitchen[goal.Text] and 1 or 0)
            assert(not texts[goal.Text] and goal.Count == 0 and not goal.IsDone)
            texts[goal.Text] = true
        end
        assert(#goals.List == 3 and cooking == 1 and goals.SecondsLeft > 0)
    end
    local economy, reward = profiles:GetProfile(fan).Economy, 500
    for _, goal in ipairs(data(fan).Goals.List) do reward = reward + goal.Reward end
    local before = economy.Cash
    for _ = 1, 40 do for _, id in ipairs(ids) do countGoal(service, fan, id) end end
    countGoal(service, fan, "Nothing")
    countGoal(service, nil, "Sell")
    assert(economy.Cash == before + reward and lastToast[fan]:find("Goal done"), "each once, and the bonus")
    for _, goal in ipairs(data(fan).Goals.List) do assert(goal.IsDone and goal.Count == goal.Target) end
    run(1.1)
    assert(fan:GetAttribute("GoalsDone") == "3/3")
    leave(fan)
    fan = join("Fan", 80)
    claim(fan, 18, "Thai", 1, true)
    assert(data(fan).Goals.List[1].IsDone, "saved")
    profiles:GetProfile(fan).Goals.Day = profiles:GetProfile(fan).Goals.Day - 1
    assert(not data(fan).Goals.List[1].IsDone, "new ones the next day")
    -- They are counted where things happen
    local seen = {}
    service.Count = function(_, player, id) if player == fan then seen[id] = true end end
    local fanId = data(fan).RestaurantId
    profiles:GetProfile(fan).Economy.Cash = 5000
    assert(call(fan, "PlaceFurniture", { RestaurantId = fanId, Id = "Plant", X = 14, Z = 9, R = 0 }) and seen.Decorate)
    assert(call(fan, "ToggleOpen", { RestaurantId = fanId, IsOpen = true }))
    for _ = 1, 12 do
        run(300, function() return model(fan):GetAttribute("KitchenBills") > 0 end)
        takeBill(fan, fan)
        local bill = lastStatus[fan].Bill
        for _ = 1, #bill.Dishes do
            cookBill(fan, fan)
            run(20, function() return bill.Customer.HumanoidRootPart:FindFirstChild("ServePrompt") end)
            bill.Customer.HumanoidRootPart.ServePrompt.Triggered:Fire(fan)
        end
        run(8)
        cleanAll(fan)
        if seen.Gold and seen.Tip and seen.Happy and seen.Clean then break end
    end
    for _, id in ipairs({ "Cook", "Gold", "Sell", "Happy", "Tip", "Clean" }) do assert(seen[id], id .. " is never counted") end
    service.Count = function() end
    leave(fan)
end

-- Hiring
do
    local boss = join("Boss", 51)
    claim(boss, 16, "Thai", 1, true)
    local bossId = data(boss).RestaurantId
    local profile = require(folder.RestaurantProfileService):GetRestaurant(bossId)
    local economy = require(folder.PlayerProfileService):GetProfile(boss).Economy
    local rules, employees = require(shared.HiringRules), require(folder.EmployeeRules)
    local function act(action, d) d = d or {} d.RestaurantId = bossId return call(boss, action, d) end
    local function people() return data(boss).Hiring.People end
    local function applicant() return model(boss):FindFirstChild("Applicant") end
    -- Somebody comes by, also while it is closed, and waves until the owner talks to them
    run(3000, applicant)
    run(15)
    local npc, first = assert(applicant(), "somebody comes by"), people()[1]
    assert(first.Source == "WalkIn" and model(boss):GetAttribute("Applicants") == #people() and first.Mood and #first.Traits >= 1)
    local talk = npc.HumanoidRootPart.TalkPrompt
    talk.Triggered:Fire(stranger)
    assert(not lastApplicant[stranger])
    talk.Triggered:Fire(boss)
    assert(lastApplicant[boss] == first.Id)
    assert(act("Decline", { Id = first.Id }) and not act("Decline", { Id = first.Id }) and not act("Hire", { Id = first.Id }))
    run(20)
    assert(not npc:IsDescendantOf(workspace), "they walk away")
    run(3000, applicant)
    run(15)
    first, npc = people()[1], applicant()
    local wallet = economy.Cash
    local advance = first.Advance
    assert(advance == first.AskedWage * 10 and advance >= 100)
    economy.Cash = advance - 1
    local hired, why = act("Hire", { Id = first.Id })
    assert(not hired and why:find("to start") and economy.Cash == advance - 1 and #data(boss).Employees == 0, "no money, no staff")
    economy.Cash = wallet
    assert(act("Hire", { Id = first.Id }) and economy.Cash == wallet - advance and #data(boss).Employees == 1 and data(boss).Employees[1].Name == first.Name)
    assert(not npc:IsDescendantOf(workspace) and data(boss).Employees[1].Roles.Chef)
    -- Nobody waits forever
    run(3000, applicant)
    local id2 = people()[1].Id
    run(400)
    for _, person in ipairs(people()) do assert(person.Id ~= id2, "gone after a while") end
    -- Poster and online ad: paid once, and they end
    local function look(way, minutes, wish) return act("StartHiring", { Way = way, Minutes = minutes, Wish = wish }) end
    economy.Cash = 99
    assert(not look("Poster", 30))
    economy.Cash = 1000
    for _, bad in ipairs({ { "Poster", 60 }, { "Nope", 30 }, { "WalkIn", 30 }, { "Online", 5 }, { "Online", "10" }, { "Online" }, { nil, 10 }, { "Agency", 15 },
        { "Agency", 15, { Skill = 50 } }, { "Agency", 15, { Skill = 0, Role = "King" } }, { "Agency", 15, { Skill = 0 / 0 } }, { "Agency", 15, 5 } }) do
        assert(not look(bad[1], bad[2], bad[3]), "bad ad accepted")
    end
    assert(economy.Cash == 1000)
    assert(look("Poster", 30) and economy.Cash == 900 and not look("Poster", 30) and data(boss).Hiring.Poster == 1800)
    assert(look("Online", 10) and economy.Cash == 600)
    local sources = {}
    for _ = 1, 400 do
        run(5)
        for _, person in ipairs(people()) do sources[person.Source] = true end
    end
    assert(not data(boss).Hiring.Poster and not data(boss).Hiring.Online, "they are over")
    -- The agency only finds who was asked for, and reports in the window
    local wish = { Role = "Waiter", Skill = 80, OnlyGood = true }
    assert(rules.GetPrice("Agency", 60, wish) == 7200 and rules.GetPrice("Agency", 15, { Skill = 0 }) == 500 and not rules.GetPrice("Agency", 7, wish))
    economy.Cash = 7199
    assert(not look("Agency", 60, wish))
    economy.Cash = 1e6
    assert(look("Agency", 60, wish) and economy.Cash == 1e6 - 7200 and data(boss).Hiring.Agency == 3600)
    local found
    for _ = 1, 40 do
        if found then break end
        run(3700, function()
            for _, person in ipairs(profile.Hiring.Found) do found = person end
            return found
        end)
        if not found then assert(look("Agency", 60, wish)) end
    end
    assert(found and found.Source == "Agency")
    -- What they found is saved
    local size = #profile.Employees
    leave(boss)
    boss = join("Boss", 51)
    claim(boss, 16, "Thai", 1, true)
    profile = require(folder.RestaurantProfileService):GetRestaurant(bossId)
    assert(model(boss) and act("Hire", { Id = found.Id }) and #profile.Employees == size + 1 and #profile.Hiring.Found == 0)
    local new = profile.Employees[size + 1]
    assert(new.Roles.Waiter and not new.Roles.Chef and not new.Id and not new.Source and not new.Job)
    for _ = 1, 300 do
        local person = employees.CreateCandidate(50, 95, wish)
        assert(employees.GetStats(person).Skill >= 80 and table.find(person.Traits, "Fast hands"))
        for _, trait in ipairs(employees.Describe(person).Traits) do assert(trait.Good, trait.Name) end
        person = employees.CreateCandidate(50, 95, { Skill = 60, OnlyGood = false })
        assert(employees.GetStats(person).Skill >= 60)
        assert(employees.CreateCandidate(10, 45).Skill <= 45)
    end
    -- A full team
    assert(rules.CountPlaces(1.9, 1) == 2 and rules.CountPlaces(3, 1) == 4 and rules.CountPlaces(1, 2) == 3 and rules.CountPlaces(5, 3) == #rules.PLACES)
    profile.Ratings.Stars = 0
    while #profile.Employees < 2 do assert(hire(boss)) end
    local ok, why = hire(boss)
    assert(not ok and why:find("room for 2"))
    profile.Ratings.Stars = 2
    assert(hire(boss) and not hire(boss))
    profile.Ratings.Stars = 0
    assert(#data(boss).Employees == 3 and data(boss).Hiring.Room == 0, "nobody has to go")
    economy = require(folder.PlayerProfileService):GetProfile(boss).Economy
    economy.Cash = 1e6
    assert(act("StartHiring", { Way = "Online", Minutes = 60 }))
    run(3600, function() return #people() > 0 end)
    assert(#people() > 0 and not act("Hire", { Id = people()[1].Id }) and #people() > 0, "they still wait")
    leave(boss)
end

-- Saves from before there were profiles: one wallet for all of them
do
    local name = "Player_52"
    local early = join("Early", 52)
    claim(early, 17)
    local restaurant = require(folder.RestaurantProfileService):GetRestaurant(data(early).RestaurantId)
    leave(early)
    local function strip(kind)
        local save = clone(restaurant)
        save.Slot, save.Economy, save.Hiring, save.Kind = nil, nil, nil, kind
        save.Identity.RestaurantId = "early " .. kind
        return save
    end
    database[name].Restaurants = { strip("Thai"), strip("Cafe"), strip("Korean") }
    database[name].Economy = { Cash = 9000 }
    early = join("Early", 52)
    local _, saves = call(early, "GetSaves", {})
    assert(#saves == 3 and saves[2].Kind == "Cafe" and saves[3].Kind == "Korean", "nothing is lost")
    assert(claim(early, 17, nil, 3) and data(early).Kind == "Korean" and data(early).PlayerCash == 9000)
    leave(early)
    early = join("Early", 52)
    assert(claim(early, 17, nil, 1) and data(early).PlayerCash == 0, "the money went to the first one that was opened")
    leave(early)
end

-- Only one server at a time may write a save
leave(ink)
assert(not database.Player_1.Session, "leaving unlocks the save")
database.Player_1.Session = { Id = "other server", At = os.time() }
ink = join("Ink", 1)
local profiles = require(folder.PlayerProfileService)
assert(not profiles:GetProfile(ink), "the last server is still saving")
database.Player_1.Session = nil
database.Player_1.Restaurants[1].Economy.Cash = 777
run(4)
assert(profiles:GetProfile(ink).Restaurants[1].Economy.Cash == 777, "it waits for the newest save")
database.Player_1.Session.Id = "other server"
profiles:GetProfile(ink).Restaurants[1].Economy.Cash = 1
leave(ink)
assert(database.Player_1.Restaurants[1].Economy.Cash == 777, "a server without the lock cannot save")
ink = join("Ink", 1)
run(31)
assert(profiles:GetProfile(ink), "a crashed server does not lock the player out")
profiles:GetProfile(ink).Restaurants[1].Economy.Cash = savedCash
claim(ink, 20)

-- If loading fails, the real save must survive
leave(ink)
databaseDown = true
warn = function() end
ink = join("Ink", 1)
assert(ink:GetAttribute("SaveDisabled"))
claim(ink, 5)
leave(ink)
assert(database.Player_1.Restaurants[1].Economy.Cash == savedCash, "a failed load never overwrites the save")

databaseDown = false

-- Every dish of the standard menu, from the first to the last, cooked by a new player
for index, kind in ipairs({ "Thai", "Ramen", "Cafe", "Italian", "European", "Mexican", "American", "Korean", "Custom" }) do
    local new1 = join("Newbie", 60 + index)
    assert(not call(new1, "ClaimPlot", { Slot = 1, Kind = kind }), "only at a plot")
    assert(not claim(new1, 8, "Casino") and not claim(new1, 8, 5) and not model(new1))
    call(new1, "CancelClaim", {})
    assert(not call(new1, "ClaimPlot", { Slot = 1, Kind = kind }), "cancelled")
    for _, bad in ipairs({ 0, 3, 1.5, "1", 0 / 0, -1 }) do assert(not claim(new1, 8, kind, bad)) end
    assert(claim(new1, 8, kind) and model(new1) and not claim(new1, 9, "Thai"), "one plot each")
    assert(data(new1).PlayerCash == (kind == "Custom" and 7500 or 1000))
    if kind == "Custom" then
        -- An empty plot. The money is enough for a kitchen, tables, a roof and food.
        local newId = data(new1).RestaurantId
        assert(#data(new1).Building.Furniture == 0 and not data(new1).IsOpen and model(new1):GetAttribute("Problem"):find("cashier"))
        assert(not call(new1, "ToggleOpen", { RestaurantId = newId, IsOpen = true }))
        for _, item in ipairs(require(shared.RestaurantKinds).Get("Thai").Build().Furniture) do
            local ok, why = call(new1, "PlaceFurniture", { RestaurantId = newId, Id = item.Id, X = item.X, Z = item.Z, R = item.R })
            assert(ok, why)
        end
        assert(data(new1).PlayerCash == 7500 - 4150 and not model(new1):GetAttribute("Problem"))
        assert(call(new1, "ToggleOpen", { RestaurantId = newId, IsOpen = true }))
    end
    local profile = require(folder.RestaurantProfileService):GetRestaurant(data(new1).RestaurantId)
    local served = 0
    while data(new1).HasLessons do
        served = served + 1
        local lesson = profile.Menu.Items[#profile.Menu.Items]
        assert(served < 60, "stuck at " .. lesson.Name)
        cleanAll(new1)
        run(300, function() return model(new1):GetAttribute("KitchenBills") > 0 end)
        call(new1, "GetData") send(new1, "ThrowAway")
        require(folder.KitchenService):DropJob(new1)
        useAt(new1, new1, "Cashier")
        local pick = lastBills[new1][#lastBills[new1]].Number
        for _, choice in ipairs(lastBills[new1]) do
            if table.concat(choice.Dishes, "|"):find(lesson.Name, 1, true) then pick = choice.Number end
        end
        send(new1, "TakeBill", pick)
        local bill = lastStatus[new1].Bill
        assert(#bill.Dishes == 1 or not bill.Dishes[1]:find("Rice") or not bill.Dishes[2]:find("Iced"), "drinks come first")
        assert(#bill.Dishes == 1 or profile.Business.TotalOrders >= 9, "one dish at first")
        local sale
        for number = 1, #bill.Dishes do
            local now1 = lastStatus[new1].Bill
            assert(now1.Customer == bill.Customer and now1.Position == number and now1.Dish == bill.Dishes[number])
            cookBill(new1, new1)
            -- The food may be ready before the customer sits down
            run(20, function() return bill.Customer.HumanoidRootPart:FindFirstChild("ServePrompt") end)
            bill.Customer.HumanoidRootPart.ServePrompt.Triggered:Fire(new1)
            sale = profile.SalesHistory[#profile.SalesHistory]
            assert(sale.Dish == bill.Dishes[number] and sale.Stars >= 3, sale.Dish .. " " .. sale.Stars .. " " .. sale.Comment)
        end
        assert(not lastStatus[new1].Bill, "the bill is done")
        for _, order in ipairs(require(folder.CustomerService):GetOrders(model(new1))) do
            assert(order.Customer ~= bill.Customer, "a served bill is gone at once")
        end
        for _, order in ipairs(require(folder.CustomerService):GetOrders(model(new1))) do
            local hasFood = false
            for _, recipe in ipairs(order.Recipes) do hasFood = hasFood or not require(folder.CookingRules).IsDrink(recipe) end
            assert(hasFood or kind == "Cafe" or kind == "American" or order.Recipes[1].Standard ~= 1, "nobody comes only for the first drink")
        end
        if os.getenv("SHOW") then realPrint(served, sale.Dish, sale.Stars, sale.Comment) end
    end
    assert(#profile.Menu.Items == #require(shared.RestaurantKinds).Get(kind).Dishes and profile.Kind == kind)
    if index > 3 then leave(new1) else
    -- Bills grow with experience
    local most = 0
    profile.Business.TotalOrders = 100
    for _ = 1, 3000 do
        if most > 1 then break end
        run(1)
        cleanAll(new1)
        for _, order in ipairs(require(folder.CustomerService):GetOrders(model(new1))) do most = math.max(most, #order.Recipes) end
    end
    assert(most == 2 or most == 3, "an experienced cook gets bigger bills: " .. most)
    -- Guests come for what the place is known for, even if there are as many other dishes
    for i = 1, 6 do
        assert(call(new1, "CreateRecipe", { RestaurantId = data(new1).RestaurantId, Name = "Grill " .. i, Method = "Grill", Price = 40,
            Ingredients = { { IngredientId = "pork", Quantity = 1 }, { IngredientId = "garlic", Quantity = 1 } } }))
    end
    run(200)
    local popular, all, seenOrders = 0, 0, {}
    local rules = require(folder.CookingRules)
    for _ = 1, 1500 do
        run(1)
        cleanAll(new1)
        for _, order in ipairs(require(folder.CustomerService):GetOrders(model(new1))) do
            if not seenOrders[order] then
                seenOrders[order] = true
                for _, recipe in ipairs(order.Recipes) do
                    if kind == "Cafe" or not rules.IsDrink(recipe) then
                        all = all + 1
                        popular = popular + (rules.IsPopular(recipe, require(shared.RestaurantKinds).Get(kind).Popular) and 1 or 0)
                    end
                end
            end
        end
    end
    if os.getenv("SHOW") then realPrint(kind, popular, all) end
    assert(all > 20 and popular / all > 0.6, kind .. " guests order " .. popular .. " popular dishes of " .. all)
    local getMax = require(folder.CookingRules).GetMaxDishes
    assert(getMax(0) == 1 and getMax(10) == 2 and getMax(40) == 3)
    if kind == "Cafe" then
        -- Two profiles on the same plot, one open at a time
        local switch = { RestaurantId = data(new1).RestaurantId, Slot = 2, Kind = "Ramen" }
        assert(not call(new1, "SwitchRestaurant", switch), "not while customers are there")
        local function close()
            call(new1, "ToggleOpen", { RestaurantId = data(new1).RestaurantId, IsOpen = false })
            run(400)
        end
        close()
        assert(not call(new1, "SwitchRestaurant", { RestaurantId = switch.RestaurantId, Slot = 2, Kind = "Casino" }))
        assert(not call(new1, "SwitchRestaurant", { RestaurantId = switch.RestaurantId, Slot = 2 }), "new, so it needs a kind")
        assert(not call(new1, "SwitchRestaurant", { RestaurantId = switch.RestaurantId, Slot = 3, Kind = "Thai" }))
        assert(not call(new1, "SwitchRestaurant", { RestaurantId = switch.RestaurantId, Slot = 1, Kind = "Ramen" }), "already open")
        local profiles = require(folder.PlayerProfileService)
        profiles:GetProfile(new1).Economy.Cash = 4321
        local cafe = data(new1)
        assert(cafe.TotalOrders > 0 and cafe.Balance > 0)
        assert(call(new1, "SwitchRestaurant", switch))
        local ramen = data(new1)
        assert(ramen.Kind == "Ramen" and ramen.TotalOrders == 0 and #ramen.Menu == 4 and ramen.Menu[1].Name == "Iced Green Tea" and not ramen.IsOpen)
        assert(ramen.PlayerCash == 1000, "its own wallet")
        assert(not call(new1, "Collect", { RestaurantId = cafe.RestaurantId, Amount = 1 }), "the cafe is put away")
        local count = 0
        for _, m in ipairs(workspace.Restaurants:GetChildren()) do if m:GetAttribute("OwnerUserId") == new1.UserId then count = count + 1 end end
        assert(count == 1 and model(new1):GetAttribute("Kind") == "Ramen")
        assert(call(new1, "ToggleOpen", { RestaurantId = ramen.RestaurantId, IsOpen = true }))
        run(200, function() return model(new1):GetAttribute("KitchenBills") > 0 end)
        assert(model(new1):GetAttribute("KitchenBills") > 0, "guests come to the other one")
        close()
        profiles:GetProfile(new1).Economy.Cash = 555
        assert(call(new1, "SwitchRestaurant", { RestaurantId = ramen.RestaurantId, Slot = 1, Kind = "Korean" }), "the kind of a save does not change")
        local again = data(new1)
        assert(again.RestaurantId == cafe.RestaurantId and again.TotalOrders == cafe.TotalOrders and again.Balance == cafe.Balance and again.PlayerCash == 4321
            and #again.Menu == #cafe.Menu and #again.Building.Furniture == #cafe.Building.Furniture and again.Stars == cafe.Stars, "just as it was left")
        -- Both are saved, and the choice comes with every plot
        leave(new1)
        assert(#database["Player_" .. new1.UserId].Restaurants == 2)
        new1 = join("Newbie", 60 + index)
        profiles:GetProfile(new1).Economy.Cash = 20 -- earned by helping, before there is a wallet
        local _, saves = call(new1, "GetSaves", {})
        assert(#saves == 2 and saves[1].Served == cafe.TotalOrders and saves[1].Cash == 4321 and saves[2].Kind == "Ramen" and saves[2].Cash == 555)
        assert(claim(new1, 8, nil, 2) and data(new1).RestaurantId == ramen.RestaurantId and data(new1).PlayerCash == 575)
        -- Starting over empties the open one, and only that
        local over = { RestaurantId = ramen.RestaurantId, Kind = "Custom" }
        assert(not call(new1, "StartOver", over), "not while it is open")
        close()
        assert(not call(new1, "StartOver", { RestaurantId = ramen.RestaurantId, Kind = "Casino" }) and data(new1).Kind == "Ramen")
        assert(call(new1, "StartOver", over))
        assert(data(new1).Kind == "Custom" and data(new1).PlayerCash == 7500 and #data(new1).Building.Furniture == 0 and data(new1).RestaurantId ~= ramen.RestaurantId)
        assert(not call(new1, "TestMoney", { RestaurantId = data(new1).RestaurantId }) and data(new1).PlayerCash == 7500, "only in Studio")
        assert(call(new1, "SwitchRestaurant", { RestaurantId = data(new1).RestaurantId, Slot = 1 }) and data(new1).TotalOrders == cafe.TotalOrders)
        leave(new1)
        assert(#database["Player_" .. new1.UserId].Restaurants == 2)
        new1 = join("Newbie", 60 + index)
        assert(profiles:GetProfile(new1).Economy.Cash == 0 and claim(new1, 8) and data(new1).PlayerCash == 4321, "the wallet is not doubled")
    end
    leave(new1)
    end
    new1 = nil
end

-- Coffee needs the grinder and the machine, if there are any
do
    local rules = require(folder.KitchenRules)
    local coffee = { Method = "Brew", Ingredients = { { IngredientId = "coffee", Name = "Coffee", Quantity = 1 }, { IngredientId = "milk", Name = "Milk", Quantity = 1 } } }
    local beans, milk = { Id = "coffee", Heat = 0 }, { Id = "milk", Heat = 0 }
    local places = { Hands = { beans, milk }, Plate = {}, Board = {}, Pan = {}, Friends = {} }
    local all = { Grinder = true, CoffeeMachine = true }
    local step1, _, _, at = rules.GetGuide(coffee, places, all) assert(step1 == "Prep" and at == "Grinder")
    step1, _, _, at = rules.GetGuide(coffee, places, {}) assert(step1 == "Prep" and at == nil)
    beans.Chopped = true
    step1, _, _, at = rules.GetGuide(coffee, places, all) assert(step1 == "Stove" and at == "CoffeeMachine")
    beans.Heat, beans.Method = 1.1, "Brew"
    assert(rules.GetGuide(coffee, places, all) == "Plate", "the milk is not brewed")
    beans.Hits, beans.Checks = 500, 5
    local best, why, skill = rules.Judge(coffee, { beans, milk }) assert(best == 1 and not why and skill.Name == "PERFECT")
end

-- Flour goes into the mixer, but only where there is one
do
    local rules = require(folder.KitchenRules)
    local bread = { Method = "Bake", Ingredients = { { IngredientId = "flour", Name = "Flour", Quantity = 1 } } }
    local flour = { Id = "flour", Heat = 0 }
    local places = { Hands = { flour }, Plate = {}, Board = {}, Pan = {}, Friends = {} }
    local at, text, lines, special = rules.GetGuide(bread, places, { Mixer = true })
    assert(at == "Prep" and special == "Mixer" and text == "Mix: Flour" and lines[1].State == "mix it", text)
    assert(rules.GetGuide(bread, places, {}) == "Stove")
    flour.Chopped = true
    assert(rules.GetGuide(bread, places, { Mixer = true }) == "Stove")
    places.Hands = {}
    at, text, lines, special = rules.GetGuide(bread, places, { Mixer = true })
    assert(at == "Storage" and special == nil and lines[1].IsMissing, "flour comes from the fridge")
end

-- Several bills at once, in the order they were picked
do
    local busy = join("Busy", 15)
    claim(busy, 9, "Thai")
    local profile = require(folder.RestaurantProfileService):GetRestaurant(data(busy).RestaurantId)
    local customers = require(folder.CustomerService)
    run(600, function()
        for _, order in ipairs(customers:GetOrders(model(busy))) do order.CreatedAt = now end
        profile.Ratings.Stars = 1.5
        for id in pairs(profile.Inventory.Ingredients) do profile.Inventory.Ingredients[id] = 99 end -- else nobody orders
        return #customers:GetOrders(model(busy)) >= 3 -- three tables, and strangers do not share one
    end)
    useAt(busy, busy, "Cashier")
    local numbers = {}
    for _, bill in ipairs(lastBills[busy]) do table.insert(numbers, bill.Number) end
    assert(#numbers >= 3, #numbers .. " of " .. #customers:GetOrders(model(busy)))
    for i = 1, 3 do send(busy, "TakeBill", numbers[i]) end
    send(busy, "TakeBill", numbers[2]) -- again changes nothing
    local status = lastStatus[busy]
    assert(status.Bill.Number == numbers[1] and #status.Queue == 2 and status.Queue[1].Number == numbers[2] and status.Queue[2].Number == numbers[3])
    for _, bill in ipairs(lastBills[busy]) do
        assert(bill.Place == (table.find(numbers, bill.Number) <= 3 and table.find(numbers, bill.Number) or nil))
    end
    -- Not more than five
    local cook = 0
    for i = 4, #numbers do send(busy, "TakeBill", numbers[i]) end
    assert(#lastStatus[busy].Queue <= 4)
    -- Serving the first one brings up the second one
    local first
    for _, order in ipairs(customers:GetOrders(model(busy))) do first = order.Number == numbers[1] and order or first end
    while not first.Review do
        for _, order in ipairs(customers:GetOrders(model(busy))) do order.CreatedAt = now end
        cookBill(busy, busy)
        lastStatus[busy].Bill.Customer.HumanoidRootPart.ServePrompt.Triggered:Fire(busy)
    end
    assert(lastStatus[busy].Bill.Number == numbers[2] and lastStatus[busy].Queue[1].Number == numbers[3], "the next bill")
    -- A guest who leaves takes the bill along
    for _, order in ipairs(customers:GetOrders(model(busy))) do order.CreatedAt = order.Number == numbers[3] and now - 1000 or now end
    run(6)
    assert(lastStatus[busy].Bill.Number == numbers[2] and (not lastStatus[busy].Queue[1] or lastStatus[busy].Queue[1].Number ~= numbers[3]))
    -- The first time a dish is made
    assert(firstTimes[busy] and firstTimes[busy].Stars == 3 and next(profile.DishStars))
    local rules = require(folder.KitchenRules)
    assert(rules.GetStars(1, nil, { Name = "GOOD" }) == 2 and rules.GetStars(1, "It is raw", nil) == 0 and rules.GetStars(0.85) == 3)
    -- The fridge knows what the menu needs
    useAt(busy, busy, "Storage")
    assert(lastStatus[busy].OnMenu.rice and not lastStatus[busy].OnMenu.cola)
    -- Below 2 stars until there is a recipe of their own, and guests ask for some
    local cooking = require(folder.CookingRules)
    for _ = 1, 500 do cooking.AddReview(profile.Ratings, { Overall = 5 }) end
    assert(profile.Ratings.Stars == 1.9, profile.Ratings.Stars)
    profile.Business.TotalOrders = 50
    run(3000, function()
        for id in pairs(profile.Inventory.Ingredients) do profile.Inventory.Ingredients[id] = 99 end
        return profile.Asked
    end)
    local asked = next(profile.Asked)
    assert(asked and profile.Asked[asked] == 1 and profile.Ratings.Stars < 1.9)
    require(folder.PlayerProfileService):GetProfile(busy).Economy.Cash = 5000
    assert(call(busy, "BuyRecipe", { RestaurantId = profile.Identity.RestaurantId, ShopId = asked }))
    for _ = 1, 100 do cooking.AddReview(profile.Ratings, { Overall = 5 }) end
    assert(profile.Ratings.Stars > 2, "no cap any more")
    leave(busy)
end

-- The display case: cook ahead, and people from the street buy it
do
    local baker = join("Baker", 14)
    claim(baker, 9, "Italian")
    local profile = require(folder.RestaurantProfileService):GetRestaurant(data(baker).RestaurantId)
    local cases = require(folder.CaseService)
    local food
    for _, recipe in ipairs(profile.Menu.Items) do food = food or not require(folder.CookingRules).IsDrink(recipe) and recipe end
    if not food then
        assert(call(baker, "CreateRecipe", { RestaurantId = profile.Identity.RestaurantId, Name = "Bread", Method = "Bake", Price = 20,
            Ingredients = { { IngredientId = "flour", Quantity = 1 }, { IngredientId = "garlic", Quantity = 1 } } }))
        food = profile.Menu.Items[#profile.Menu.Items]
    end
    fillStock(baker)
    send(baker, "CookForCase", food.RecipeId)
    assert(not (lastStatus[baker] or {}).Bill, "only at the case")
    useAt(baker, baker, "Case")
    assert(#lastCase[baker].Inside == 0 and lastCase[baker].Dishes[1].CanCook)
    send(baker, "CookForCase", "nonsense")
    assert(not (lastStatus[baker] or {}).Bill)
    local stock = profile.Inventory.Ingredients[food.Ingredients[1].IngredientId]
    send(baker, "CookForCase", food.RecipeId)
    assert(lastStatus[baker].Bill.Step == "Storage" and not lastStatus[baker].Bill.SecondsLeft)
    local flown = #flights
    local actions = 0
    while step(baker) ~= "Case" do
        actions = actions + 1
        assert(actions < 100, step(baker))
        local current, special = step(baker), lastStatus[baker].Bill.Special
        useAt(baker, baker, current, special)
        if current == "Storage" and not special then send(baker, "TakeAll") end
        send(baker, "AddItem", "gold") send(baker, "AddItem", 5)
        for _, line in ipairs(lastStatus[baker].Bill.Lines) do if line.Place == current then send(baker, "AddItem", line.Id) end end
        if step(baker) == current and lastStatus[baker].Bill.Text:find("green zone") then press(baker, station(baker, current, special), 100) end
        run(0.3)
    end
    assert(#flights > flown + 2, "the food flies")
    assert(profile.Inventory.Ingredients[food.Ingredients[1].IngredientId] == stock - 4 * food.Ingredients[1].Quantity, "ingredients for all of them")
    useAt(baker, baker, "Case")
    assert(#profile.Case == 1 and profile.Case[1].Left == 4 and profile.Case[1].Quality > 0.8 and not lastStatus[baker].Bill, lastToast[baker])
    assert(#station(baker, "Case").Dishes:GetChildren() == 4)
    assert(not cases:GetBatch(profile, food.RecipeId), "one batch of a dish at a time")
    local earned = data(baker).Balance
    local orders = data(baker).TotalOrders
    run(260, function() return #profile.Case == 0 end)
    assert(#profile.Case == 0 and data(baker).Balance >= earned + 4 * math.floor(food.Price * 0.8), data(baker).Balance)
    run(30)
    for _, c in ipairs(model(baker):GetChildren()) do assert(c.Name ~= "Shopper" or not c.Parent) end
    -- It is saved, and there is room for three kinds
    profile.Case = { { RecipeId = "a", Left = 1 }, { RecipeId = "b", Left = 1 }, { RecipeId = "c", Left = 1 } }
    assert(select(2, cases:GetBatch(profile, food.RecipeId)):find("full"))
    profile.Case = {}
    leave(baker)
end

-- An old cafe gets its machines in place of spare counters
do
    local old = join("Oldie", 12)
    claim(old, 9, "Cafe")
    local profile = require(folder.RestaurantProfileService):GetRestaurant(data(old).RestaurantId)
    profile.DataVersion = 4
    onBigPlot(profile.Building)
    for _, entry in ipairs(profile.Building.Furniture) do
        if entry.Id == "Grinder" or entry.Id == "Microwave" then entry.Id, entry.R = "Counter", 0 end
    end
    leave(old)
    old = join("Oldie", 12)
    claim(old, 9, "Cafe")
    local found = {}
    for _, entry in ipairs(data(old).Building.Furniture) do found[entry.Id] = entry.R end
    assert(found.Grinder == 2 and found.Microwave == 2 and not found.Counter)
    -- Without a spare counter they go to a free place
    profile = require(folder.RestaurantProfileService):GetRestaurant(data(old).RestaurantId)
    profile.DataVersion = 5
    onBigPlot(profile.Building)
    for i = #profile.Building.Furniture, 1, -1 do
        if profile.Building.Furniture[i].Id == "CoffeeMachine" then table.remove(profile.Building.Furniture, i) end
    end
    leave(old)
    old = join("Oldie", 12)
    claim(old, 9, "Cafe")
    found = {}
    for _, entry in ipairs(data(old).Building.Furniture) do found[entry.Id] = entry end
    assert(found.CoffeeMachine and found.CoffeeMachine.Z == 10, "the machine is back in the kitchen")
    assert(not require(shared.LayoutRules).GetProblem(data(old).Building) and data(old).IsOpen)
    leave(old)
end

-- The grid
local Layout = require(shared.LayoutRules)
-- Where the seats of an item are, in studs from the middle of the plot (see PartModels)
local SEATS = { SmallTable = { { -2.75, 0 }, { 2.75, 0 } }, BarCounter = { { -1, -1 }, { 1, -1 } }, SushiBar = { { -1, -1 }, { 1, -1 } },
    BistroTable = { { -2.75, 0 }, { 2.75, 0 } }, FancyTable = { { -2.75, 0 }, { 2.75, 0 } } }
for _, id in ipairs({ "Booth", "PicnicTable", "TatamiTable" }) do SEATS[id] = { { -2.75, -0.95 }, { -2.75, 0.95 }, { 2.75, -0.95 }, { 2.75, 0.95 } } end
local function seatSpots(entry)
    local spots = {}
    local x, z = Layout.GetCenter(entry.Id, entry.X, entry.Z, entry.R)
    for _, at in ipairs(SEATS[entry.Id] or {}) do
        local sin, cos = math.sin(math.rad(entry.R * 90)), math.cos(math.rad(entry.R * 90))
        table.insert(spots, { X = x + (at[1] * cos + at[2] * sin) * 1.25, Z = z + (at[2] * cos - at[1] * sin) * 1.25 })
    end
    return spots
end
for _, item in ipairs(require(shared.FurnitureCatalog).All) do
    assert(item.Template or item.Group == "Cozy" or require(shared.PartModels).Furniture[item.Id], item.Id .. " looks like nothing")
    assert(not item.Seats or item.Template or #SEATS[item.Id] == item.Seats, item.Id)
    for turn = 0, 3 do
        local entry = { Uid = 1, Id = item.Id, X = 8, Z = 8, R = turn }
        local alone = { Level = 4, Storeys = 1, Floors = {}, Roofs = {}, Walls = {}, Furniture = { entry } }
        for _, spot in ipairs(seatSpots(entry)) do
            local path = Layout.FindPath(alone, entry, spot.X, spot.Z)
            local last = path[#path]
            assert(math.max(math.abs(last.X - spot.X), math.abs(last.Z - spot.Z)) <= 1.8 * Layout.CELL, item.Id .. " has a seat that nobody can reach")
        end
    end
end
for _, kind in ipairs(require(shared.RestaurantKinds).All) do
    local default = kind.Build()
    for _, entry in ipairs(default.Furniture) do
        assert(Layout.CanPlace(default, entry.Id, entry.X, entry.Z, entry.R, entry.Uid), kind.Id .. " starter: " .. entry.Id)
        assert(Layout.FindPath(default, entry), kind.Id .. " cannot walk to: " .. entry.Id)
    end
    -- Guests can walk right up to every seat, not only to one end of the table
    for _, entry in ipairs(default.Furniture) do
        for _, spot in ipairs(seatSpots(entry)) do
            local path = Layout.FindPath(default, entry, spot.X, spot.Z)
            local last = path[#path]
            assert(math.max(math.abs(last.X - spot.X), math.abs(last.Z - spot.Z)) <= 1.8 * Layout.CELL,
                kind.Id .. " has a seat that nobody can reach: " .. entry.Id .. " " .. entry.X .. "," .. entry.Z)
        end
    end
    for id, wall in pairs(default.Walls) do
        local x, z, side = id:match("^(%d+),(%d+),(%a)$")
        assert(Layout.CanBuildWall(default, tonumber(x), tonumber(z), side, wall.Kind, Layout.GetOccupied(default)), kind.Id .. " wall " .. id)
    end
    assert(not Layout.GetProblem(default), kind.Id)
    assert((next(Layout.GetIndoor(default, 1)) ~= nil) == (kind.Id == "Cafe" or kind.Id == "European" or kind.Id == "American"), "the ones with a room")
end
local walled = { Level = 4, Storeys = 1, Floors = {}, Roofs = {}, Walls = {}, Furniture = { { Uid = 1, Id = "CafeTable", X = 10, Z = 10, R = 0 } } }
local function wall(id, kind) walled.Walls[id] = kind and { Kind = kind, Paper = "Cream" } end
for x = 9, 14 do wall(x .. ",9,N", "Wall") wall(x .. ",15,N", "Window") end
for z = 9, 14 do wall("9," .. z .. ",W", "Wall") wall("15," .. z .. ",W", "Wall") end
assert(not Layout.FindPath(walled, walled.Furniture[1]), "walls stop customers")
local inside = 0
for _ in pairs(Layout.GetIndoor(walled, 1)) do inside = inside + 1 end
assert(inside == 36, "a closed room gets a roof")
wall("12,9,N", "Door")
assert(Layout.GetIndoor(walled, 1)["12,12"], "a doorway keeps the roof")
local path = assert(Layout.FindPath(walled, walled.Furniture[1]), "customers use the door")
for i = 2, #path do assert(path[i].X == path[i - 1].X or path[i].Z == path[i - 1].Z, "straight lines only") end
for _, entry in ipairs(require(shared.BuildCatalog).Walls) do
    wall("12,9,N", entry.Id)
    assert((Layout.FindPath(walled, walled.Furniture[1]) ~= nil) == not entry.Blocks, entry.Id)
    assert((next(Layout.GetIndoor(walled, 1)) ~= nil) == entry.Closes, entry.Id)
end
wall("12,9,N")
assert(not next(Layout.GetIndoor(walled, 1)), "a gap opens the roof")
assert(not Layout.CanBuildWall(walled, 12, 12, "N", "Wall"), "no wall through a table")
assert(not Layout.CanPlace(walled, "CafeTable", 13, 11, 0), "no table through a wall")

local EmployeeRules = require(folder.EmployeeRules)
for _ = 1, 500 do
    local c = EmployeeRules.CreateCandidate(20, 85)
    local stats = EmployeeRules.GetStats(c)
    assert(#c.Traits >= 1 and #c.Traits <= 3)
    assert(stats.Speed > 0.4 and stats.Speed < 2 and stats.Skill >= 0 and stats.Skill <= 100 and stats.BurnChance >= 0)
    assert(c.Wage >= 15 and c.Wage <= 100 and c.Wage % 5 == 0)
end
do
    local function person(skill, wage, ...)
        local p = EmployeeRules.Upgrade({ Name = "A", Skill = skill, Traits = { ... }, Fee = 1 })
        p.Wage = wage or p.Wage
        for _ = 1, 100 do EmployeeRules.UpdateMood(p) end
        return p
    end
    local function speed(...) return EmployeeRules.GetStats(person(...)).Speed end
    assert(math.abs(speed(50) - 1) < 1e-9, "average")
    assert(speed(50, 60) > speed(50) and speed(50, 5) < speed(50), "pay makes them fast or slow")
    assert(speed(90) > speed(30) and speed(50, nil, "Bored") < 1 and speed(50, nil, "Fast hands") > 1.2)
    assert(EmployeeRules.GetAskedWage(person(50)) == 45 and EmployeeRules.GetAskedWage(person(50, nil, "Greedy")) == 65)
    local function count(skill)
        local n = { GOOD = 0, COMMON = 0, POOR = 0 }
        for _ = 1, 4000 do local name = EmployeeRules.RollGrade(skill).Name n[name] = n[name] + 1 end -- never PERFECT
        return n
    end
    local bad, great = count(25), count(90)
    assert(great.GOOD > 2500 and great.POOR == 0 and bad.GOOD < 400 and bad.POOR > 1300)
    local veteran = person(50)
    for _ = 1, 50 do EmployeeRules.OnJobDone(veteran) end
    assert(veteran.Skill == 60)
    local described = EmployeeRules.Describe(EmployeeRules.Upgrade({ Name = "Lek", Skill = 47, Fee = 1, Traits = { "Slow", "Careful", "Loyal" } }))
    assert(described.Skill == "Okay" and described.Roles.Chef and not described.Traits[1].Good and described.Traits[1].Text == "Works 25% slower", "from an old save")
end

-- Stars: from 0, slowly up, faster down, and 5 is possible
local Cooking = require(folder.CookingRules)
local stars = { Stars = 0, ReviewCount = 0, Taste = 0, Service = 0, Price = 0, Decoration = 0, Variety = 0, Creativity = 0 }
local function visits(n, overall) for _ = 1, n do Cooking.AddReview(stars, { Overall = overall }) end return stars.Stars end
assert(visits(1, 5) < 0.2)
local after = visits(49, 4)
assert(after > 2 and after < 3, after)
assert(visits(500, 4) == 4, "average food never gets 5 stars")
assert(visits(1, nil) < 3.9, "an angry customer hurts")
assert(visits(1500, 5) == 5)
assert(visits(1000, nil) >= 0)

-- Judging a plate
local Kitchen = require(folder.KitchenRules)
local recipe = { Method = "Fry", Ingredients = { { IngredientId = "chicken", Name = "Chicken", Quantity = 1 }, { IngredientId = "rice", Name = "Rice", Quantity = 1 } } }
local function plate(heat, chopped, method, extra)
    return { { Id = "chicken", Chopped = chopped, Heat = heat, Method = method }, { Id = "rice", Heat = 1.2, Method = "Fry" }, extra }
end
local function judge(...) return Kitchen.Judge(recipe, plate(...)) end
assert(math.abs(judge(1.2, true, "Fry") - 0.85) < 1e-9)
local perfect = plate(1.2, true, "Fry")
local recipe2 = { Method = "Fry", Ingredients = { { IngredientId = "rice", Quantity = 1 }, { IngredientId = "chicken", Quantity = 1 } } }
for _, item in ipairs(perfect) do item.Hits, item.Checks = 300, 3 end
local best, _, skill = Kitchen.Judge(recipe, perfect)
assert(best == 1 and skill.Name == "PERFECT")
for _, item in ipairs(perfect) do item.Hits, item.Checks = 0, 3 end
best, _, skill = Kitchen.Judge(recipe, perfect)
assert(best == 0.45 and skill.Name == "POOR", "missing every check makes a poor dish")
do -- the grade is a score
    local Check = require(shared.SkillCheck)
    local gold, green, yellow, red = table.unpack(Check.ZONES)
    local miss = Check.MISS
    local function grade(...)
        local points, danger, isBurnt = 0, 0, false
        for _, zone in ipairs({ ... }) do
            points = points + zone.Points
            danger = danger + zone.Danger
            isBurnt = isBurnt or danger >= Check.BURN_DANGER
        end
        return isBurnt and "BURNT" or danger >= Check.OVERCOOK_DANGER and "OVERCOOKED" or Check.GetGrade(points / select("#", ...)).Name
    end
    assert(grade(gold, gold, miss) == "COMMON" and grade(red, red, red) == "OVERCOOKED" and grade(red) == "POOR" and grade(gold, red) == "COMMON")
    assert(grade(yellow, yellow, yellow, yellow) == "COMMON" and grade(green, green, green) == "GOOD" and grade(green, green, yellow) == "COMMON")
    assert(grade(gold, gold, gold) == "PERFECT" and grade(gold, gold, gold, gold, gold, green) == "GOOD", "perfect is gold every time")
    assert(grade(gold, red, miss) == "OVERCOOKED" and grade(miss, miss, red) == "BURNT")
end
do -- 3 to 5 mini games for a cooked dish
    local function count(...)
        local r = { Method = "Fry", Ingredients = {} }
        local cuts = 0
        for _, id in ipairs({ ... }) do
            table.insert(r.Ingredients, { IngredientId = id, Quantity = 1 })
            cuts = cuts + (require(shared.IngredientCatalog).Get(id).Chop and 1 or 0)
        end
        return Kitchen.GetChecks(r) + cuts
    end
    assert(count("rice") == 3 and count("egg", "rice") == 3 and count("egg", "rice", "chicken") == 4 and count("egg", "rice", "chicken", "basil", "chili") == 5)
end
local easy, hard = { Method = "Boil", Ingredients = { { Quantity = 1 } } }, { Method = "Boil", Ingredients = { { Quantity = 1 }, { Quantity = 1 }, { Quantity = 2 }, { Quantity = 1 } } }
assert(Kitchen.GetCookSeconds(hard) > 1.8 * Kitchen.GetCookSeconds(easy) and Kitchen.GetDifficulty(hard) > Kitchen.GetDifficulty(easy))
local paid = require(folder.CookingRules).Review(recipe2, 100, 1, 10, 5, 5, 0.5)
assert(paid.SkillBonus == 50 and paid.Paid == 100, "customers pay for skill")
do -- enough red overcooks it, however good the rest was
    local item = plate(1.2, true, "Fry")
    for _, food in ipairs(item) do food.Hits, food.Checks, food.IsOvercooked = 900, 10, food.Id == "chicken" end
    local q1, why1, grade1 = Kitchen.Judge(recipe, item)
    assert(q1 == 0.45 and why1:find("overcooked") and grade1.Name == "POOR")
end
do -- one burnt ingredient spoils the dish
    local burnt = plate(3, true, "Fry")
    for _, item in ipairs(burnt) do item.Hits, item.Checks = 300, 3 end
    local q3, why3, skill3 = Kitchen.Judge(recipe, burnt)
    local CookRules = require(folder.CookingRules)
    local bad = CookRules.Review(recipe2, 100, q3, 10, 50, 5, skill3.Bonus)
    assert(why3:find("burnt") and bad.Paid == 50 and bad.Tip == 0 and bad.SkillBonus == 0, "half price and no tip")
    for _, stars in ipairs({ 0.2, 1, 4 }) do
        local r = { Stars = stars, ReviewCount = 1, Taste = 3, Service = 3, Price = 3, Decoration = 3, Variety = 3, Creativity = 3 }
        CookRules.AddReview(r, bad)
        assert(r.Stars < stars, "burnt food costs stars")
    end
end
local q, why2 = judge(0.2, true, "Fry") assert(q < 0.6 and why2:find("raw"))
q, why2 = judge(3, true, "Fry") assert(q <= 0.5 and why2:find("burnt"))
q, why2 = judge(1.2, false, "Fry") assert(q < 1 and why2:find("cut"))
q, why2 = judge(1.2, true, "Boil") assert(q < 1 and why2:find("fry"))
q, why2 = judge(1.2, true, "Fry", { Id = "milk", Heat = 0 }) assert(math.abs(q - 0.65) < 1e-9 and why2:find("milk"))
q, why2 = Kitchen.Judge(recipe, {}) assert(q == 0 and why2:find("Where"))

-- Stairs in every direction lead up and down
for rotation = 0, 3 do
    local b = { Level = 4, Storeys = 2, Floors = {}, Roofs = {}, Walls = {}, Furniture = {
        { Uid = 1, Id = "Stairs", X = 8, Z = 8, R = rotation }, { Uid = 2, Id = "Plant", X = 3, Z = 118, R = 0 },
        { Uid = 3, Id = "Plant", X = 18, Z = 18, R = 0 } } }
    for x = 1, 20 do for z = 101, 120 do b.Floors[x .. "," .. z] = "Oak" end end
    local up = assert(Layout.FindPath(b, b.Furniture[2]), "stairs lead up, rotation " .. rotation)
    assert(up[1].Y == 0 and up[#up].Y == Layout.STOREY_HEIGHT)
    local top = up[#up]
    local down = assert(Layout.FindPath(b, b.Furniture[3], nil, nil, top.X, top.Z, top.Y + 3.6))
    assert(down[1].Y == Layout.STOREY_HEIGHT and down[#down].Y == 0, "and down again")
end

-- The standard menu unlocks one dish at a time, and every dish is worth serving
local Standard = require(folder.StandardMenu)
for _, kind in ipairs(require(shared.RestaurantKinds).All) do
local lessons = { Kind = kind.Id, Menu = { Items = {} }, Inventory = { Ingredients = {} } }
Standard.Start(lessons)
Standard.Start(lessons)
assert(#lessons.Menu.Items == 4)
assert(not Standard.OnServed(lessons, lessons.Menu.Items[4], 0.2), "badly cooked food teaches nothing")
while not Standard.IsFinished(lessons) do
    local newest = lessons.Menu.Items[#lessons.Menu.Items]
    assert(Standard.GetTip(lessons, newest))
    assert(require(folder.CookingRules).GetTaste(newest) >= 2.8, newest.Name)
    Standard.OnServed(lessons, newest, 1)
    assert(not Standard.OnServed(lessons, newest, 1), "a dish unlocks only one other")
end
assert(#lessons.Menu.Items == #kind.Dishes and #kind.Dishes >= 5 and #kind.Dishes <= 8)
end
local skipped = { Kind = "Thai", Menu = { Items = {} }, Inventory = { Ingredients = {} } }
Standard.Start(skipped) Standard.Skip(skipped) Standard.Skip(skipped)
assert(#skipped.Menu.Items == 7 and Standard.IsFinished(skipped))
-- A save from when the drinks came first
local old = { Kind = "Thai", Lesson = 3, Inventory = { Ingredients = {} }, Menu = { Items = { { Standard = 1, Name = "Iced Water", Method = "Fresh", Ingredients = {} }, { Standard = 2, Name = "Thai Iced Tea", Method = "Fresh", Ingredients = {} }, { Standard = 3, Name = "Iced Lime Water", Method = "Fresh", Ingredients = {} } } } }
Standard.Start(old) Standard.Start(old)
assert(Standard.GetTip(old, old.Menu.Items[#old.Menu.Items]))
while not Standard.IsFinished(old) do Standard.OnServed(old, old.Menu.Items[#old.Menu.Items], 1) end
assert(#old.Menu.Items == 8, "no dish twice, and the one that is not standard any more stays")

-- Every recipe in the shop is a good one, and new
do
    local rules, names, needsHeat = require(folder.CookingRules), {}, require(folder.KitchenRules)
    for _, kind in ipairs(require(shared.RestaurantKinds).All) do
        for _, dish in ipairs(kind.Dishes) do names[table.concat(dish.Ingredients, "+") .. dish.Method] = true names[dish.Name] = true end
    end
    for _, idea in ipairs(require(folder.RecipeShop).All) do
        local recipe = { Method = idea.Method, Ingredients = {} }
        for _, i in ipairs(idea.Ingredients) do table.insert(recipe.Ingredients, { IngredientId = i, Name = i, Quantity = 1 }) end
        assert(rules.GetTaste(recipe) >= 3.8, idea.Name .. " " .. rules.GetTaste(recipe))
        assert(rules.GetMethod(idea.Method, recipe.Ingredients) == idea.Method and #needsHeat.Describe(recipe, {}) >= 2)
        local key = table.concat(idea.Ingredients, "+") .. idea.Method
        assert(not names[key] and not names[idea.Name], idea.Name .. " is not new")
        names[key], names[idea.Name] = true, true
    end
end

-- Taste
local Rules = require(folder.CookingRules)
local function taste(method, ...)
    local items = {}
    for _, i in ipairs({ ... }) do table.insert(items, { IngredientId = i, Quantity = 1 }) end
    return Rules.GetTaste({ Method = method, Ingredients = items })
end
assert(taste("Fry", "rice", "chicken", "basil", "chili") > 4)
assert(taste("Boil", "milk", "shrimp", "garlic") < 2)
assert(taste("Fresh", "chicken", "basil") == 1, "raw chicken is terrible")

for id in pairs(require(shared.PartModels).Food) do assert(require(shared.IngredientCatalog).Get(id)) end
for _, item in ipairs(require(shared.IngredientCatalog).All) do assert(#require(shared.PartModels).Food[item.Id]():GetChildren() > 0 and #require(shared.PartModels).Raw[item.Id]():GetChildren() > 0) end

-- The cozy decoration is only for sale once its models are imported.
assert(services.ReplicatedStorage.FurnitureModels:FindFirstChild("Lantern") and not services.ReplicatedStorage.FurnitureModels:FindFirstChild("Teddy"))
for _, item in ipairs(require(shared.FurnitureCatalog).All) do assert(item.Group ~= "Cozy" or require(shared.CozyData2)["Furniture_" .. item.Id], item.Id) end

realPrint("game_flow: all checks passed")
