
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local FurnitureCatalog = require(ReplicatedStorage.Shared.FurnitureCatalog)
local LayoutRules = require(ReplicatedStorage.Shared.LayoutRules)
local Npc = require(script.Parent.Npc)
local CozyModels = require(ReplicatedStorage.Shared.CozyModels)
local PartModels = require(ReplicatedStorage.Shared.PartModels)

local FurnitureService = {}

-- Copies an imported model, standing on the origin.
local function cloneTemplate(name, scale, yaw)
    local clone = ServerStorage.Templates:FindFirstChild(name, true):Clone()

    -- Free models can bring scripts along. Only their looks are wanted.
    for _, descendant in ipairs(clone:GetDescendants()) do
        if descendant:IsA("LuaSourceContainer") then
            descendant:Destroy()
        elseif descendant:IsA("BasePart") then
            descendant.Anchored = true
        end
    end

    clone:ScaleTo(scale or 1)

    local box, size = clone:GetBoundingBox()
    clone.WorldPivot = CFrame.new(box.Position - Vector3.new(0, size.Y / 2, 0))
    clone:PivotTo(CFrame.Angles(0, math.rad(yaw or 0), 0))

    return clone
end

-- A strip along the front, so upgraded stations can be told apart
local TIER_COLORS = { [2] = Color3.fromRGB(150, 210, 255), [3] = Color3.fromRGB(255, 196, 0) }

local function addTierStrip(built, item, tier)
    local strip = Instance.new("Part")
    strip.Name = "TierStrip"
    strip.Size = Vector3.new(item.Size[1] * 2 - 0.2, 0.18, 0.1)
    strip.CFrame = CFrame.new(0, 0.12, -item.Size[2] - 0.02)
    strip.Color = TIER_COLORS[tier]
    strip.Material = Enum.Material.Neon
    strip.Anchored = true
    strip.CanCollide = false
    strip.Parent = built
end

local function buildItem(item, tier)
    local built

    local isCozy = CozyModels.Has("Furniture_" .. item.Id)

    if PartModels.Furniture[item.Id] and (isCozy or not item.Template) then
        built = PartModels.Furniture[item.Id]()
    elseif isCozy then
        built = CozyModels.Dress(Instance.new("Model"), "Furniture_" .. item.Id)
    elseif not item.Template then
        built = PartModels.Furniture.Barrel() -- the import is gone, but somebody has bought it
    else
        built = cloneTemplate(item.Template, item.Scale, item.Yaw)
    end

    local extra = item.Extra

    if extra and not isCozy then
        local model = cloneTemplate(extra.Template, extra.Scale, extra.Yaw)
        model:PivotTo(CFrame.new(extra.Position[1], extra.Position[2], extra.Position[3])
            * model:GetPivot())
        model.Parent = built
    end

    if tier and tier > 1 then
        addTierStrip(built, item, tier)
    end

    built.WorldPivot = CFrame.new()
    built:ScaleTo(built:GetScale() * LayoutRules.SCALE)

    return built
end

-- Copies of everything in the shop, for the pictures in the build menu.
function FurnitureService:Init()
    local folder = Instance.new("Folder")
    folder.Name = "FurnitureModels"

    for _, item in ipairs(FurnitureCatalog.All) do
        if item.Group ~= "Cozy" or CozyModels.Has("Furniture_" .. item.Id) then
            local built = buildItem(item)
            built.Name = item.Id
            built.Parent = folder
        end
    end

    folder.Parent = ReplicatedStorage
end

local function addToRestaurant(model, entry)
    local item = FurnitureCatalog.Get(entry.Id)
    local tier = FurnitureCatalog.TIERS[entry.Tier or 1]
    local built = buildItem(item, entry.Tier)

    built.Name = "Item_" .. entry.Uid

    for _, descendant in ipairs(built:GetDescendants()) do
        if descendant:IsA("Seat") then
            descendant:SetAttribute("CustomerSeat", true)
            descendant:SetAttribute("Uid", entry.Uid)
        end
    end

    if item.Station then
        -- KitchenService puts the prompt on this part.
        local station = Instance.new("Part")
        station.Name = "Station"
        station.Size = Vector3.new(1, 1, 1)
        station.CFrame = CFrame.new(0, 3 * LayoutRules.SCALE, 0)
        station.Transparency = 1
        station.CanCollide = false
        station.Anchored = true
        station:SetAttribute("Step", item.Station)
        station:SetAttribute("Uid", entry.Uid)
        station:SetAttribute("Special", item.Special and item.Id or nil)
        station:SetAttribute("SkillZone", item.SkillZone and item.SkillZone * tier.Zone)
        station:SetAttribute("Speed", tier.Speed)
        station:SetAttribute("Pan", item.Pan and Vector3.new(item.Pan[1], item.Pan[2], item.Pan[3]) or nil)
        -- Without table orders, the bills are at the cashier instead of a printer.
        station:SetAttribute("HasBills", item.Station == "Bills"
            or item.Station == "Cashier" and not LayoutRules.TakesTableOrders(model:GetAttribute("Level")))
        station:SetAttribute("OwnerUserId", model:GetAttribute("OwnerUserId"))
        station.Parent = built
        CollectionService:AddTag(station, "KitchenStation")
    end

    local x, z = LayoutRules.GetCenter(entry.Id, entry.X, entry.Z, entry.R)
    built:PivotTo(
        LayoutRules.GetFrame(model, x, LayoutRules.FLOOR_HEIGHT + LayoutRules.GetHeight(entry.Z), z)
            * CFrame.Angles(0, math.rad(entry.R * 90), 0)
    )
    built:SetAttribute("Storey", (LayoutRules.SplitZ(entry.Z)))

    -- Customers have to stand on the stairs.
    if entry.Id ~= "Stairs" then
        Npc.LetThrough(built)
    end

    built.Parent = model.Furniture
end

local function findEntry(layout, uid)
    for index, entry in ipairs(layout) do
        if entry.Uid == uid then
            return entry, index
        end
    end
end

-- The closest station for a cooking step. A kitchen can have several. special is the
-- special station that would be best, or nil; without it the ordinary one has to do.
function FurnitureService:FindStation(ownerUserId, step, position, special)
    local best, bestDistance

    for _, station in ipairs(CollectionService:GetTagged("KitchenStation")) do
        if station:GetAttribute("OwnerUserId") == ownerUserId
            and station:GetAttribute("Step") == step
            and station:GetAttribute("Special") == special then
            local distance = (station.Position - position).Magnitude

            if not best or distance < bestDistance then
                best, bestDistance = station, distance
            end
        end
    end

    if not best and special then
        return FurnitureService:FindStation(ownerUserId, step, position)
    end

    return best
end

function FurnitureService:Build(model, building)
    if model:FindFirstChild("Furniture") then
        model.Furniture:Destroy()
    end

    local folder = Instance.new("Folder")
    folder.Name = "Furniture"
    folder.Parent = model

    for _, entry in ipairs(building.Furniture) do
        addToRestaurant(model, entry)
    end
end

-- before is the building as it was paid for. A new thing must not get the uid of an old
-- one, or the bill takes them for the same.
local function getFreeUid(building, before)
    local uid = 1

    for _, list in ipairs({ building.Furniture, building.Storage, before.Furniture, before.Storage }) do
        for _, entry in ipairs(list) do
            uid = math.max(uid, entry.Uid + 1)
        end
    end

    return uid
end

-- Places something new, or something from the storage if there is a uid.
function FurnitureService:Place(model, building, before, id, x, z, r, uid)
    local layout = building.Furniture
    local stored, index = findEntry(building.Storage, uid)

    if uid ~= nil and not stored then
        return false, "Furniture not found"
    end

    id = stored and stored.Id or id

    local allowed, problem = LayoutRules.CanPlace(building, id, x, z, r)

    if not allowed then
        return false, problem
    end

    if #layout >= LayoutRules.MAX_ITEMS then
        return false, "Your restaurant is full"
    end

    local entry = stored or { Uid = getFreeUid(building, before), Id = id }

    if stored then
        table.remove(building.Storage, index)
    end

    entry.X, entry.Z, entry.R = x, z, r
    table.insert(layout, entry)
    addToRestaurant(model, entry)

    return true
end

function FurnitureService:Move(model, building, uid, x, z, r)
    local entry = findEntry(building.Furniture, uid)

    if not entry then
        return false, "Furniture not found"
    end

    local allowed, problem = LayoutRules.CanPlace(building, entry.Id, x, z, r, uid)

    if not allowed then
        return false, problem
    end

    entry.X, entry.Z, entry.R = x, z, r
    model.Furniture["Item_" .. uid]:Destroy()
    addToRestaurant(model, entry)

    return true
end

function FurnitureService:Upgrade(model, building, uid)
    local entry = findEntry(building.Furniture, uid)

    if not entry or not FurnitureCatalog.GetUpgradePrice(entry) then
        return false, "This cannot get any better"
    end

    entry.Tier = (entry.Tier or 1) + 1
    model.Furniture["Item_" .. uid]:Destroy()
    addToRestaurant(model, entry)

    return true
end

-- Takes something out of the restaurant. Returns its entry.
local function takeAway(model, building, uid)
    local entry, index = findEntry(building.Furniture, uid)

    if entry then
        table.remove(building.Furniture, index)
        model.Furniture["Item_" .. uid]:Destroy()
    end

    return entry
end

-- From the restaurant or from the storage
function FurnitureService:Sell(model, building, uid)
    local _, index = findEntry(building.Storage, uid)

    if index then
        table.remove(building.Storage, index)
    elseif not takeAway(model, building, uid) then
        return false, "Furniture not found"
    end

    return true
end

function FurnitureService:Store(model, building, uid)
    local entry = takeAway(model, building, uid)

    if not entry then
        return false, "Furniture not found"
    end

    table.insert(building.Storage, entry)

    return true
end

return FurnitureService
