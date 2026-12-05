local DebugTools = ApocalipseBR_DebugTools
if not DebugTools or not DebugTools.register then
    return
end

local function requestSpawn(player)
    sendClientCommand(player, "ApocNemesisBoss", "SpawnNemesisNow", {})
end

DebugTools.register("world", "ApocalipseBrProjetoNemesis:spawn-now", function(playerNum, _, addOption)
    if not isClient() or not getDebug() then
        return
    end
    local player = getSpecificPlayer(playerNum)
    if player and player:isAccessLevel("admin") then
        addOption(getText("ContextMenu_ApocalipseBrProjetoNemesis_SpawnNow"), player, requestSpawn)
    end
end)
