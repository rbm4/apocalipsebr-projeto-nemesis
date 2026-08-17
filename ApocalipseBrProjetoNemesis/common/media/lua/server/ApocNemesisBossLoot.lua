if not isServer() then
    return
end

if ApocNemesisBossLootLoaded then
    return
end
ApocNemesisBossLootLoaded = true

ApocNemesisBoss = ApocNemesisBoss or {}
ApocNemesisBoss.Loot = ApocNemesisBoss.Loot or {}

local MAX_LOOT_SLOTS = 3
local LOOT_APPLIED_KEY = "ApocNemesisBossLootApplied"
local OUTFIT_PREPARED_KEY = "ApocNemesisBossCorpseOutfitPrepared"

local bossSuitByOutfit = {
    Nemesis = "ApocNemesisBoss.NemesisSuit",
    MrX = "ApocNemesisBoss.MrXSuit"
}

local lootSlots = {{
    chance = 90,
    items = {
        {type = "Base.ShotgunShellsBox", weight = 14},
        {type = "Base.Bullets9mmBox", weight = 14},
        {type = "Base.Bullets45Box", weight = 12},
        {type = "Base.Bullets38Box", weight = 10},
        {type = "Base.Bullets44Box", weight = 9},
        {type = "Base.Bullets357Box", weight = 8},
        {type = "Base.556Box", weight = 8},
        {type = "Base.308Box", weight = 7},
        {type = "Base.3030Box", weight = 6}
    }
}, {
    chance = 70,
    items = {
        {type = "Base.9mmClip", weight = 14},
        {type = "Base.45Clip", weight = 12},
        {type = "Base.44Clip", weight = 9},
        {type = "Base.556Clip", weight = 8},
        {type = "Base.M14Clip", weight = 6},
        {type = "Base.JS14_Clip", weight = 5},
        {type = "Base.SamuraiEdgeClip", weight = 4},
        {type = "Base.AdapterClip", weight = 2}
    }
}, {
    chance = 50,
    items = {
        {type = "Base.Bullets9mmBox", weight = 12},
        {type = "Base.Bullets45Box", weight = 10},
        {type = "Base.ShotgunShellsBox", weight = 10},
        {type = "Base.556Box", weight = 8},
        {type = "Base.308Box", weight = 6},
        {type = "Base.SamuraiEdgeClip", weight = 5},
        {type = "Base.AdapterClip", weight = 3}
    }
}, {
    chance = 30,
    items = {
        {type = "Base.Machete", weight = 8},
        {type = "Base.Pistol", weight = 6},
        {type = "Base.SamuraiEdge", weight = 4},
        {type = "Base.benellim4super90", weight = 3},
        {type = "Base.SamuraiEdgeAdapter", weight = 2},
        {type = "Base.qibaowangshengdadi", weight = 1},
        {type = "Base.dabaojian", weight = 1}
    }
}, {
    chance = 18,
    items = {
        {type = "Base.ResidentEvilBackPack", weight = 4},
        {type = "Base.ResidentEvilSuspenders", weight = 3},
        {type = "Base.SamuraiEdgeClip", weight = 3},
        {type = "Base.AdapterClip", weight = 2}
    }
}, {
    chance = 8,
    items = {
        {type = "Base.ShotgunShellsCarton", weight = 5},
        {type = "Base.Bullets9mmCarton", weight = 5},
        {type = "Base.Bullets45Carton", weight = 4},
        {type = "Base.Bullets38Carton", weight = 4},
        {type = "Base.Bullets44Carton", weight = 3},
        {type = "Base.Bullets357Carton", weight = 3},
        {type = "Base.556Carton", weight = 3},
        {type = "Base.308Carton", weight = 2},
        {type = "Base.3030Carton", weight = 2}
    }
}}

local guaranteedOptionalDrops = {{
    type = "LabItems.HumanBrainHigh",
    count = 1
}, {
    type = "LabItems.MatInfectedBlood",
    min = 3,
    max = 10
}}

local function getScriptItem(itemType)
    local scriptManager = getScriptManager and getScriptManager() or nil
    if not scriptManager or not itemType then
        return nil
    end
    return scriptManager:FindItem(itemType)
end

local function buildAvailableItems(items)
    local available = {}
    local totalWeight = 0

    for _, entry in ipairs(items) do
        local weight = tonumber(entry.weight) or 0
        if weight > 0 and getScriptItem(entry.type) then
            totalWeight = totalWeight + weight
            available[#available + 1] = {
                type = entry.type,
                weight = weight
            }
        end
    end

    return available, totalWeight
end

local function pickWeighted(items)
    local available, totalWeight = buildAvailableItems(items)
    if totalWeight <= 0 then
        return nil
    end

    local roll = ZombRand(totalWeight)
    local cumulative = 0
    for _, entry in ipairs(available) do
        cumulative = cumulative + entry.weight
        if roll < cumulative then
            return entry.type
        end
    end

    return available[1] and available[1].type or nil
end

local function shuffledSlots()
    local order = {}
    for i = 1, #lootSlots do
        order[i] = lootSlots[i]
    end
    for i = #order, 2, -1 do
        local j = ZombRand(i) + 1
        order[i], order[j] = order[j], order[i]
    end
    return order
end

local function queueDeathDrop(zombie, itemType)
    local item = instanceItem(itemType)
    if not item then
        return false
    end

    local queued = pcall(function()
        zombie:addItemToSpawnAtDeath(item)
    end)
    if queued then
        return true
    end

    local inv = zombie:getInventory()
    if not inv then
        return false
    end
    inv:AddItem(item)
    return true
end

local function getDropCount(drop)
    if drop.count then
        return math.max(0, tonumber(drop.count) or 0)
    end

    local min = math.max(0, tonumber(drop.min) or 0)
    local max = math.max(min, tonumber(drop.max) or min)
    return min + ZombRand((max - min) + 1)
end

local function queueGuaranteedOptionalDrops(zombie)
    local added = 0

    for _, drop in ipairs(guaranteedOptionalDrops) do
        if getScriptItem(drop.type) then
            local count = getDropCount(drop)
            for _ = 1, count do
                if queueDeathDrop(zombie, drop.type) then
                    added = added + 1
                end
            end
        end
    end

    return added
end

local function getBossSuitType(zombie)
    local modData = zombie and zombie:getModData() or nil
    local outfitName = modData and modData.ApocNemesisBossOutfitName or nil
    if not outfitName and zombie then
        local ok, currentOutfit = pcall(function()
            return zombie:getOutfitName()
        end)
        if ok then
            outfitName = currentOutfit
        end
    end

    if outfitName and bossSuitByOutfit[outfitName] then
        return bossSuitByOutfit[outfitName]
    end

    local normalized = outfitName and string.lower(tostring(outfitName)) or ""
    if string.find(normalized, "mrx", 1, true) or string.find(normalized, "mr_x", 1, true) or
        string.find(normalized, "mr x", 1, true) then
        return bossSuitByOutfit.MrX
    end

    return bossSuitByOutfit.Nemesis
end

local function prepareCorpseOutfit(zombie)
    if not zombie or zombie:isDead() then
        return false
    end

    local modData = zombie:getModData()
    if modData[OUTFIT_PREPARED_KEY] then
        return true
    end

    local suitType = getBossSuitType(zombie)
    if not getScriptItem(suitType) then
        return false
    end

    local suit = instanceItem(suitType)
    if not suit then
        return false
    end

    local ok = pcall(function()
        zombie:clearWornItems()
        zombie:setWornItem(suit:getBodyLocation(), suit)
    end)

    pcall(function()
        zombie:resetModelNextFrame()
    end)

    if ok then
        modData[OUTFIT_PREPARED_KEY] = true
        modData.ApocNemesisBossCorpseSuit = suitType
    end

    return ok
end

local function syncRemove(container, item)
    container:DoRemoveItem(item)
    pcall(function()
        sendRemoveItemFromContainer(container, item)
    end)
end

local function syncAdd(container, item)
    container:AddItem(item)
    pcall(function()
        sendAddItemToContainer(container, item)
    end)
end

local function sanitizeCorpseInventory(zombie)
    if not zombie then
        return
    end

    local modData = zombie:getModData()
    if not modData or not modData.ApocNemesisBoss then
        return
    end

    local inv = zombie:getInventory()
    local items = inv and inv:getItems()
    if not items then
        return
    end

    local suitType = modData.ApocNemesisBossCorpseSuit or getBossSuitType(zombie)
    local hasSuit = false

    for i = items:size() - 1, 0, -1 do
        local item = items:get(i)
        if item and item:IsClothing() then
            local fullType = item:getFullType()
            if fullType == suitType and not hasSuit then
                hasSuit = true
            else
                syncRemove(inv, item)
            end
        end
    end

    if not hasSuit and getScriptItem(suitType) then
        local suit = instanceItem(suitType)
        if suit then
            syncAdd(inv, suit)
        end
    end
end

function ApocNemesisBoss.Loot.PrepareCorpseOutfit(zombie)
    return prepareCorpseOutfit(zombie)
end

function ApocNemesisBoss.Loot.ApplyToZombie(zombie)
    if not zombie or zombie:isDead() then
        return 0
    end

    local modData = zombie:getModData()
    prepareCorpseOutfit(zombie)

    if modData[LOOT_APPLIED_KEY] then
        return 0
    end

    modData[LOOT_APPLIED_KEY] = true
    modData.ApocNemesisBossGuaranteedLootCount = queueGuaranteedOptionalDrops(zombie)

    local added = 0
    for _, slot in ipairs(shuffledSlots()) do
        if added >= MAX_LOOT_SLOTS then
            break
        end

        local chance = tonumber(slot.chance) or 0
        if chance > 0 and ZombRand(100) < chance then
            local itemType = pickWeighted(slot.items)
            if itemType and queueDeathDrop(zombie, itemType) then
                added = added + 1
            end
        end
    end

    modData.ApocNemesisBossLootCount = added
    return added
end

Events.OnZombieDead.Add(sanitizeCorpseInventory)
