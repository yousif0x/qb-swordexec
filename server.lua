-- Developed by YOUSIF ABBAS | All Rights Reserved 2027
local QBCore = exports['qb-core']:GetCoreObject()

local LastExec = {}

RegisterCommand(Config.Commands.GiveSword, function(source)
    if source == 0 then return end
    local qbPlayer = QBCore.Functions.GetPlayer(source)
    if not qbPlayer then return end

    if GetResourceState('ox_inventory') == 'started' then
        exports.ox_inventory:AddItem(source, 'WEAPON_MACHETE', 1)
    else
        qbPlayer.Functions.AddItem('weapon_machete', 1)
    end

    TriggerClientEvent('qb-swordexec:client:EquipSword', source)
end, false)

RegisterNetEvent('qb-swordexec:server:SyncDecapitation', function(payload)
    local src = source
    if type(payload) ~= 'table' then return end

    local now = GetGameTimer()
    if LastExec[src] and (now - LastExec[src]) < (Config.CooldownMs or 4000) then
        return
    end
    LastExec[src] = now

    local attackerPed = GetPlayerPed(src)
    if attackerPed == 0 or not DoesEntityExist(attackerPed) then return end

    if type(payload.headPos) ~= 'vector3' or type(payload.swingDir) ~= 'vector3' then
        return
    end

    local dist = #(GetEntityCoords(attackerPed) - payload.headPos)
    if dist > 6.0 then return end

    TriggerClientEvent('qb-swordexec:client:ApplyDecapitation', -1, {
        attackerId = src,
        isPlayer = payload.isPlayer == true,
        targetServerId = tonumber(payload.targetServerId) or 0,
        targetNetId = tonumber(payload.targetNetId) or 0,
        headPos = payload.headPos,
        swingDir = payload.swingDir
    })
end)

AddEventHandler('playerDropped', function()
    LastExec[source] = nil
end)

AddEventHandler('onResourceStart', function(res)
    if res ~= GetCurrentResourceName() then return end
    print('^3[YOUSIF ABBAS]^7 qb-swordexec loaded | ^2All Rights Reserved 2027^7')
end)