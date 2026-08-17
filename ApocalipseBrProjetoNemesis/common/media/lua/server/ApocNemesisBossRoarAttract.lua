if not isServer() then
    return
end

if ApocNemesisBossRoarAttractLoaded then
    return
end
ApocNemesisBossRoarAttractLoaded = true

local DEFAULT_ROAR_COOLDOWN_TICKS = 480
local DEFAULT_ROAR_CHANCE = 40
local DEFAULT_ATTRACT_RADIUS = 80

local tickCounter = 0
local delayedPulses = {}
local roarState = {}

local function getReliableNemesisKey(zombie)
    if not zombie then
        return nil
    end

    local modData = zombie:getModData()
    if modData and modData.Apocalipse_TSY_AssignedPID then
        return "pid:" .. tostring(modData.Apocalipse_TSY_AssignedPID)
    end

    local onlineID = zombie:getOnlineID()
    if onlineID and onlineID >= 0 then
        return "oid:" .. tostring(onlineID)
    end

    return nil
end

local function delay(fn, delayTicks)
    if type(fn) ~= "function" then
        return
    end
    delayedPulses[#delayedPulses + 1] = {
        t = tickCounter + (tonumber(delayTicks) or 1),
        fn = fn
    }
end

local function processDelayedPulses()
    if #delayedPulses == 0 then
        return
    end

    for i = #delayedPulses, 1, -1 do
        local job = delayedPulses[i]
        if job and job.t <= tickCounter then
            table.remove(delayedPulses, i)
            pcall(job.fn)
        end
    end
end

local function getRoarSettings()
    local sv = SandboxVars and SandboxVars.ApocalipseBrProjetoNemesis or nil
    local cooldownTicks = DEFAULT_ROAR_COOLDOWN_TICKS
    local chance = DEFAULT_ROAR_CHANCE
    local radius = DEFAULT_ATTRACT_RADIUS

    if sv then
        cooldownTicks = ((sv.RoarCooldownSeconds or 8) * 60)
        chance = sv.RoarChance or DEFAULT_ROAR_CHANCE
        radius = sv.RoarAttractRadius or sv.DetectionRange or DEFAULT_ATTRACT_RADIUS
    end

    return math.max(1, cooldownTicks), math.max(0, chance), math.max(0, radius)
end

local function pulseRoarAttraction(zombie, radius)
    if not zombie or zombie:isDead() or radius <= 0 then
        return
    end

    local x = math.floor(zombie:getX())
    local y = math.floor(zombie:getY())
    local z = math.floor(zombie:getZ())

    local function pulse()
        addSound(zombie, x, y, z, radius, radius)
    end

    pulse()
    delay(pulse, 20)
    delay(pulse, 40)
    delay(pulse, 60)
    delay(pulse, 80)
end

local function processNemesisRoars()
    local cell = getCell()
    local zombies = cell and cell:getZombieList()
    if not zombies then
        return
    end

    local cooldownTicks, chance, radius = getRoarSettings()
    local seen = {}

    for i = 0, zombies:size() - 1 do
        local zombie = zombies:get(i)
        local modData = zombie and not zombie:isDead() and zombie:getModData() or nil
        if modData and modData.ApocNemesisBoss then
            local key = getReliableNemesisKey(zombie)
            if key then
                seen[key] = true
                local state = roarState[key]
                if not state then
                    state = {
                        lastTick = tickCounter - ZombRand(cooldownTicks)
                    }
                    roarState[key] = state
                elseif (tickCounter - state.lastTick) >= cooldownTicks then
                    if chance > 0 and ZombRand(100) < chance then
                        pulseRoarAttraction(zombie, radius)
                    end
                    state.lastTick = tickCounter
                end
            end
        end
    end

    for key, _ in pairs(roarState) do
        if not seen[key] then
            roarState[key] = nil
        end
    end
end

local function onTick()
    tickCounter = tickCounter + 1
    processDelayedPulses()

    if tickCounter % 20 ~= 0 then
        return
    end
    processNemesisRoars()
end

Events.OnTick.Add(onTick)
