-- Plays the whole loop on fake Roblox objects. Run from the repo root with plain
-- Lua 5.3+ (no Studio needed): lua tests/game_flow.test.lua
-- It checks the game logic, not how anything looks, moves or animates.

---------------------------------------------------------------- fake Roblox
math.clamp = function(x, a, b) return math.max(a, math.min(b, x)) end
table.freeze = function(t) return t end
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
vmeta.__sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
vmeta.__index = function(v, k)
    if k == "Magnitude" then return math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2) end
end
Vector3 = { new = vec }
CFrame = {
    new = function(x, y, z)
        local p = y and vec(x, y, z) or x or vec(0, 0, 0)
        return setmetatable({ Position = p }, { __mul = function(a) return a end })
    end,
    lookAt = function(p) return { Position = p } end,
    Angles = function() return any end,
}
Color3, UDim2, UDim, Vector2, Enum = any, any, any, any, any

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
    return setmetatable({ _p = { ClassName = class, Name = name or class, Position = vec(0, 0, 0) }, _c = {}, _a = {}, _s = {} }, instanceMeta)
end
local SIGNALS = { Triggered = 1, ChildAdded = 1, PlayerAdded = 1, PlayerRemoving = 1, OnServerEvent = 1 }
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
    end
end
function methods:FindFirstChild(name, recursive)
    for _, c in ipairs(recursive and self:GetDescendants() or self._c) do if c.Name == name then return c end end
end
methods.WaitForChild = methods.FindFirstChild
function methods:FindFirstChildOfClass(class) for _, c in ipairs(self._c) do if c.ClassName == class then return c end end end
function methods:GetChildren() return { table.unpack(self._c) } end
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
    for _, c in ipairs(self:GetChildren()) do c:Destroy() end
    self.Parent = nil
end
function methods:Clone()
    local c = new(self.ClassName, self.Name)
    c.Offset = self._p.Offset
    for _, child in ipairs(self._c) do child:Clone().Parent = c end
    return c
end
function methods:ScaleTo() end
function methods:SetNetworkOwner() end
function methods:GetBoundingBox() return { Position = vec(0, 0, 0) }, vec(2, 2, 2) end
function methods:GetPivot() return self._p.Pivot or any end
function methods:PivotTo(cf)
    self._p.Pivot = cf
    -- Rotation is ignored: parts only follow the position.
    if cf.Position and cf.Position.X then
        for _, d in ipairs(self:GetDescendants()) do d._p.Position = cf.Position + (d._p.Offset or vec(0, 0, 0)) end
    end
end
function methods:MoveTo(p) self.Parent:PivotTo(CFrame.new(p)) end
function methods:Sit(h) h.Sit = true end
function methods:EquipTool(t) t.Parent = self.Parent end
function methods:GetPlayingAnimationTracks() return {} end
function methods:LoadAnimation() return { Play = function() end, Stop = function() end } end
Instance = { new = new }

local function character(name)
    local model = new("Model", name)
    for _, part in ipairs({ "Head", "HumanoidRootPart" }) do new("Part", part).Parent = model end
    local humanoid = new("Humanoid")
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
local tagged, tagAdded = {}, nil
function methods:AddTag(part) table.insert(tagged, part) tagAdded:Fire(part) end
function methods:GetInstanceAddedSignal() tagAdded = tagAdded or signal() return tagAdded end
function methods:GetTagged()
    local r = {}
    for _, p in ipairs(tagged) do if p:IsDescendantOf(workspace) then table.insert(r, p) end end
    return r
end
function methods:BindToClose() end
workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
function methods:GetPlayers() return self:GetChildren() end
function methods:GetPlayerByUserId(id) for _, p in ipairs(Players:GetChildren()) do if p.UserId == id then return p end end end
function methods:CreateHumanoidModelFromDescriptionAsync() return character("NPC") end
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
function methods:GetDataStore() return self end
function methods:GetAsync(k) if databaseDown then error("down") end return clone(database[k]) end
function methods:SetAsync(k, v) database[k] = clone(v) end

local lastToast, lastStatus, lastMinigame = {}, {}, {}
function methods:FireClient(p, kind, data)
    ({ Toast = lastToast, Status = lastStatus, Minigame = lastMinigame })[kind][p] = data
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
for _, name in ipairs({ "FurnitureCatalog", "GameConfig", "LayoutRules" }) do
    module(shared, name, "src/ReplicatedStorage/Shared/" .. name .. ".lua")
end
local folder = new("Folder", "Services")
folder.Parent = game:GetService("ServerScriptService")
for _, name in ipairs({ "CookingRules", "CustomerService", "DishModel", "EmployeeRules", "EmployeeService", "FurnitureService", "IngredientCatalog", "KitchenService", "NameFilter", "Npc", "PartModels",
    "PlayerProfileService", "PlayerProfileTemplate", "PlotService", "RestaurantManagementService",
    "RestaurantProfileService", "RestaurantProfileTemplate", "RestaurantService" }) do
    module(folder, name, SERVER .. "Services/" .. name .. ".lua")
end
local templates = new("Folder", "Templates")
templates.Parent = game:GetService("ServerStorage")
for _, name in ipairs({ "Fridge", "stove", "Frying Pan", "ZOFLR Rice Cooker XL" }) do new("Model", name).Parent = templates end
local cafeTable = new("Model", "restaurant table & chairs for cafe")
cafeTable.Parent = templates
for _, offset in ipairs({ { 0, 3 }, { 0, -3 }, { 3, 0 }, { -3, 0 } }) do
    local seat = new("Seat")
    seat.Offset = vec(offset[1], 1.6, offset[2])
    seat.Parent = cafeTable
end
game.ServerScriptService = nil

local realPrint = print
print = function() end
load_file(SERVER .. "Bootstrap.server.lua")()

---------------------------------------------------------------- helpers
local function join(name, id)
    local p = new("Player", name)
    p.UserId = id
    p.Character = character(name)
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
local function claim(p, id) workspace.RestaurantPlots["Plot_" .. id].ClaimPrompt.Triggered:Fire(p) end
local function call(p, action, data)
    return services.ReplicatedStorage.RestaurantManagementFunction.OnServerInvoke(p, action, data)
end
local function data(p) local _, d = call(p, "GetData") return d[1] end
local function model(p) return workspace.Restaurants["Restaurant_" .. p.UserId] end
local function station(p, step)
    for _, s in ipairs(services.CollectionService:GetTagged()) do
        if s:GetAttribute("OwnerUserId") == p.UserId and s:GetAttribute("Step") == step then return s end
    end
end
local function use(p, step)
    local station = station(p, step)
    p.Character:PivotTo(CFrame.new(station.Position))
    station.StationPrompt.Triggered:Fire(p)
end
local function finish(p, score) services.ReplicatedStorage.KitchenEvent.OnServerEvent:Fire(p, lastMinigame[p].Token, score) end
local function waitingCustomer(p)
    for _, c in ipairs(model(p):GetChildren()) do
        if c.Name == "Customer" and c.HumanoidRootPart:FindFirstChild("ServePrompt") then return c end
    end
end
local function dish(p, changes)
    local recipe = {
        RestaurantId = data(p).RestaurantId, Name = "ข้าวผัดกะเพราไก่", Method = "Fry", Price = 90,
        Ingredients = {
            { IngredientId = "rice", Quantity = 1 }, { IngredientId = "chicken", Quantity = 1 },
            { IngredientId = "basil", Quantity = 1 }, { IngredientId = "chili", Quantity = 1 },
        },
    }
    for k, v in pairs(changes or {}) do recipe[k] = v end
    return call(p, "CreateRecipe", recipe)
end

---------------------------------------------------------------- the test
local ink = join("Ink", 1)
claim(ink, 3)
assert(model(ink), "claiming builds a restaurant")
local id = data(ink).RestaurantId

-- Menu
math.randomseed(tonumber(arg and arg[1]) or 1)
assert(not call(ink, "ToggleOpen", { RestaurantId = id, IsOpen = true }), "cannot open without a menu")
assert(dish(ink), "a 16-letter Thai name is allowed")
for _, bad in ipairs({ { Name = "badword soup" }, { Name = "\255\255\255" }, { Name = 5 }, { Method = "Nuke" },
    { Price = 0 }, { Price = 1.5 }, { Price = 0 / 0 }, { Price = math.huge }, { Ingredients = {} },
    { Ingredients = { { IngredientId = "rice", Quantity = 6 } } },
    { Ingredients = { { IngredientId = "gold", Quantity = 1 } } } }) do
    assert(not dish(ink, bad), "bad recipe accepted")
end
assert(#data(ink).Menu == 1)
local recipeId = data(ink).Menu[1].RecipeId
assert(call(ink, "SetRecipePrice", { RestaurantId = id, RecipeId = recipeId, Price = 80 }))
assert(not call(ink, "SetRecipePrice", { RestaurantId = id, RecipeId = recipeId, Price = -5 }))
assert(data(ink).Menu[1].Price == 80)

-- Cook and serve
assert(call(ink, "ToggleOpen", { RestaurantId = id, IsOpen = true }))
run(120, function() return waitingCustomer(ink) end)
local customer = assert(waitingCustomer(ink), "a customer orders")
use(ink, "Stove")
assert(lastToast[ink]:find("fridge"), "must take the order first")
use(ink, "Storage")
use(ink, "Stove")
assert(lastToast[ink]:find("Chop"), "steps go in order")
use(ink, "Prep")
assert(#lastMinigame[ink].Items == 6, "chicken, basil and chili, two cuts each")
finish(ink, 1)
assert(lastStatus[ink].Text:find("Chop"), "an instant result is ignored")
run(2)
finish(ink, 0 / 0)
assert(lastStatus[ink].Text:find("Chop"), "NaN is ignored")
finish(ink, 1)
use(ink, "Stove")
run(7)
finish(ink, 999)
use(ink, "Plate")
assert(ink.Character:FindFirstChild("ข้าวผัดกะเพราไก่"), "the player holds the plate")

local stranger = join("Stranger", 2)
station(ink, "Storage").StationPrompt.Triggered:Fire(stranger)
assert(lastToast[stranger]:find("Ask the owner"))
assert(not call(stranger, "Collect", { RestaurantId = id, Amount = 1 }), "only the owner collects")

local prompt = customer.HumanoidRootPart.ServePrompt
prompt.Triggered:Fire(ink)
prompt.Triggered:Fire(ink)
local d = data(ink)
assert(d.Balance == 92, "price plus 15% tip, paid once: " .. d.Balance)
assert(d.TotalOrders == 1 and #d.SalesHistory == 1 and d.Ratings.ReviewCount >= 1)
assert(not ink.Character:FindFirstChild("ข้าวผัดกะเพราไก่"), "the plate is gone")
assert(call(ink, "Collect", { RestaurantId = id, Amount = 92 }))
assert(data(ink).Balance == 0 and data(ink).PlayerCash == 2092)

-- A friend helps
assert(not call(stranger, "SetHelper", { RestaurantId = id, UserId = 2, IsHelper = true }), "only the owner adds helpers")
assert(not call(ink, "SetHelper", { RestaurantId = id, UserId = 99, IsHelper = true }))
assert(call(ink, "SetHelper", { RestaurantId = id, UserId = 2, IsHelper = true }))
run(120, function() return model(ink):GetAttribute("WaitingOrders") > 0 end)
local function useAt(p, owner, step)
    local s = station(owner, step)
    p.Character:PivotTo(CFrame.new(s.Position))
    s.StationPrompt.Triggered:Fire(p)
end
useAt(stranger, ink, "Storage")
assert(lastStatus[stranger].Dish, "the helper has an order")
local order = model(ink):GetAttribute("WaitingOrders")
assert(call(ink, "SetHelper", { RestaurantId = id, UserId = 2, IsHelper = false }))
assert(lastStatus[stranger] == nil and model(ink):GetAttribute("WaitingOrders") == order + 1, "the order is free again")
assert(call(ink, "SetHelper", { RestaurantId = id, UserId = 2, IsHelper = true }))
useAt(stranger, ink, "Storage")
useAt(stranger, ink, "Prep") run(2) finish(stranger, 1)
useAt(stranger, ink, "Stove") run(7) finish(stranger, 1)
useAt(stranger, ink, "Plate")
local before = data(ink).Balance
for _, c in ipairs(model(ink):GetChildren()) do
    local serve = c.Name == "Customer" and c.HumanoidRootPart:FindFirstChild("ServePrompt")
    if serve then serve.Triggered:Fire(stranger) end
end
local cash = require(folder.PlayerProfileService):GetProfile(stranger).Economy.Cash
assert(cash > 2000 and data(ink).Balance > before, "helper and owner both earn")
local sale = data(ink).SalesHistory[#data(ink).SalesHistory]
assert(cash - 2000 + data(ink).Balance - before == sale.Amount, "no money appears or disappears")
assert(call(ink, "SetHelper", { RestaurantId = id, UserId = 2, IsHelper = false }))
local start = data(ink).PlayerCash
assert(call(ink, "Collect", { RestaurantId = id, Amount = data(ink).Balance }))
local extra = data(ink).PlayerCash - start

-- Editing the layout
local function edit(action, d)
    d.RestaurantId = id
    return call(ink, action, d)
end
assert(not edit("PlaceFurniture", { Id = "Plant", X = 19, Z = 12, R = 0 }), "no editing while open")
call(ink, "ToggleOpen", { RestaurantId = id, IsOpen = false })
assert(not edit("PlaceFurniture", { Id = "Plant", X = 19, Z = 12, R = 0 }), "no editing with customers inside")
run(200)
assert(edit("PlaceFurniture", { Id = "Plant", X = 19, Z = 12, R = 0 }))
assert(data(ink).PlayerCash == 2032 + extra)
for _, bad in ipairs({ { X = 19, Z = 12 }, { X = 10, Z = 1 }, { X = 0, Z = 5 }, { X = 21, Z = 5 }, { X = 1.5, Z = 7 },
    { X = 0 / 0, Z = 7 }, { X = math.huge, Z = 7 }, { X = "1", Z = 7 }, { X = 2, Z = 8, R = 4 }, { X = 2, Z = 8, Id = "Castle" } }) do
    assert(not edit("PlaceFurniture", { Id = bad.Id or "Plant", X = bad.X, Z = bad.Z, R = bad.R or 0 }), "bad spot accepted")
end
assert(not edit("PlaceFurniture", { Id = "Stove", X = 19, Z = 11, R = 0 }), "overlap")
local plantUid = data(ink).Layout[#data(ink).Layout].Uid
assert(edit("MoveFurniture", { Uid = plantUid, X = 19, Z = 13, R = 1 }))
assert(edit("SellFurniture", { Uid = plantUid }))
assert(not edit("SellFurniture", { Uid = plantUid }), "sold twice")
assert(data(ink).PlayerCash == 2062 + extra, "half the price back")
local stove
for _, entry in ipairs(data(ink).Layout) do if entry.Id == "Stove" then stove = entry end end
assert(edit("SellFurniture", { Uid = stove.Uid }))
local opened, why = call(ink, "ToggleOpen", { RestaurantId = id, IsOpen = true })
assert(not opened and why:find("stove"), "cannot open without a stove")
assert(edit("PlaceFurniture", { Id = "Stove", X = 4, Z = 15, R = 0 }))
assert(data(ink).PlayerCash == 1662 + extra)
assert(call(ink, "ToggleOpen", { RestaurantId = id, IsOpen = true }))

-- Ignored customers leave, free their seats and lower the rating
for _ = 1, 400 do
    run(1)
    local count = 0
    for _, c in ipairs(model(ink):GetChildren()) do if c.Name == "Customer" then count = count + 1 end end
    assert(count <= 6, "too many customers at once")
end
assert(data(ink).Ratings.ReviewCount > 6, "seats are reused")
assert(data(ink).Ratings.Service < 3)

-- Chefs run the restaurant alone
local function chefs()
    local n = 0
    for _, c in ipairs(model(ink):GetChildren()) do if c.Name == "Chef" then n = n + 1 end end
    return n
end
for _, bad in ipairs({ 0, 9, 1.5, "1", 0 / 0 }) do assert(not call(ink, "HireChef", { RestaurantId = id, Index = bad })) end
local fee, wallet = data(ink).Candidates[1].Fee, data(ink).PlayerCash
assert(call(ink, "HireChef", { RestaurantId = id, Index = 1 }))
assert(data(ink).PlayerCash == wallet - fee and #data(ink).Candidates == 2 and #data(ink).Employees == 1)
local orders = data(ink).TotalOrders
run(400)
assert(chefs() == 1 and data(ink).TotalOrders >= orders + 5, "the chef serves: " .. data(ink).TotalOrders - orders)
assert(data(ink).TotalExpenses > 0, "the chef is paid")
assert(call(ink, "HireChef", { RestaurantId = id, Index = 1 }))
run(20)
assert(call(ink, "FireChef", { RestaurantId = id, Index = 1 }))
run(60)
assert(chefs() == 1 and #data(ink).Employees == 1, "a fired chef leaves")
assert(not call(ink, "FireChef", { RestaurantId = id, Index = 2 }))
assert(call(ink, "RefreshChefs", { RestaurantId = id }) and #data(ink).Candidates == 3)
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
assert(chefs() == 1, "chefs come back")
assert(#data(ink).Layout == 19, "the layout was saved")
assert(not data(ink).IsOpen, "it reopens closed")

-- If loading fails, the real save must survive
leave(ink)
databaseDown = true
warn = function() end
ink = join("Ink", 1)
assert(ink:GetAttribute("SaveDisabled"))
claim(ink, 5)
leave(ink)
assert(database.Player_1.Economy.Cash == savedCash, "a failed load never overwrites the save")

-- The grid
local Layout = require(shared.LayoutRules)
local default = require(folder.RestaurantProfileTemplate).Building.Furniture
for _, entry in ipairs(default) do
    assert(Layout.CanPlace(default, entry.Id, entry.X, entry.Z, entry.R, entry.Uid), "default layout: " .. entry.Id)
    assert(Layout.FindPath(default, entry), "cannot walk to: " .. entry.Id)
end
assert(not Layout.GetProblem(default))
local walled = { { Uid = 1, Id = "CafeTable", X = 1, Z = 13, R = 0 } }
for x = 1, 20 do table.insert(walled, { Uid = x + 1, Id = "HalfWall", X = x, Z = 8, R = 0 }) end
assert(not Layout.FindPath(walled, walled[1]), "walls block customers")
table.remove(walled, 10)
local path = assert(Layout.FindPath(walled, walled[1]), "one gap is enough")
for i = 2, #path do assert(path[i].X == path[i - 1].X or path[i].Z == path[i - 1].Z, "straight lines only") end

local EmployeeRules = require(folder.EmployeeRules)
for _ = 1, 500 do
    local c = EmployeeRules.CreateCandidate()
    local stats = EmployeeRules.GetStats(c)
    assert(#c.Traits >= 1 and #c.Traits <= 3)
    assert(stats.Speed > 0 and stats.Quality > 0 and stats.Quality < 1 and stats.Share < 0.5 and stats.BurnChance >= 0)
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

for id in pairs(require(folder.PartModels).Food) do assert(require(folder.IngredientCatalog).Get(id)) end
for _, item in ipairs(require(folder.IngredientCatalog).All) do assert(#require(folder.PartModels).Food[item.Id]():GetChildren() > 0) end

realPrint("game_flow: all checks passed")
