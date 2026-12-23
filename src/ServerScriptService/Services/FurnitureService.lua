
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Money = require(ReplicatedStorage.Shared.Money)
local FurnitureCatalog = require(ReplicatedStorage.Shared.FurnitureCatalog)
local LayoutRules = require(ReplicatedStorage.Shared.LayoutRules)
local Npc = require(script.Parent.Npc)
local PartModels = require(ReplicatedStorage.Shared.PartModels)

local FurnitureService = {}

local SELL_SHARE = 0.5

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

local function buildItem(item)
    local built

    if item.Template then
        built = cloneTemplate(item.Template, item.Scale, item.Yaw)
    else
        built = PartModels.Furniture[item.Id]()
    end

    local extra = item.Extra

    if extra then
        local model = cloneTemplate(extra.Template, extra.Scale, extra.Yaw)
        model:PivotTo(CFrame.new(extra.Position[1], extra.Position[2], extra.Position[3])
            * model:GetPivot())
        model.Parent = built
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
        local built = buildItem(item)
        built.Name = item.Id
        built.Parent = folder
    end

    folder.Parent = ReplicatedStorage
end

local function addToRestaurant(model, entry)
    local item = FurnitureCatalog.Get(entry.Id)
    local built = buildItem(item)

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
        station:SetAttribute("SkillZone", item.SkillZone)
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
        CFrame.new(model:GetAttribute("Center") + Vector3.new(
            x, LayoutRules.FLOOR_HEIGHT + LayoutRules.GetHeight(entry.Z), z
        ))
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

function FurnitureService:Place(model, building, playerProfile, id, x, z, r)
    local layout = building.Furniture
    local allowed, problem = LayoutRules.CanPlace(building, id, x, z, r)

    if not allowed then
        return false, problem
    end

    if #layout >= LayoutRules.MAX_ITEMS then
        return false, "Your restaurant is full"
    end

    local price = FurnitureCatalog.Get(id).Price

    if playerProfile.Economy.Cash < price then
        return false, "You need " .. Money(price) .. " in your wallet"
    end

    local uid = 1

    for _, entry in ipairs(layout) do
        uid = math.max(uid, entry.Uid + 1)
    end

    local entry = { Uid = uid, Id = id, X = x, Z = z, R = r }

    playerProfile.Economy.Cash -= price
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

function FurnitureService:Sell(model, building, playerProfile, uid)
    local layout = building.Furniture
    local entry, index = findEntry(layout, uid)

    if not entry then
        return false, "Furniture not found"
    end

    table.remove(layout, index)
    model.Furniture["Item_" .. entry.Uid]:Destroy()
    playerProfile.Economy.Cash += math.floor(FurnitureCatalog.Get(entry.Id).Price * SELL_SHARE)

    return true
end

return FurnitureService
