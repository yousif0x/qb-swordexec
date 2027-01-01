-- Developed by YOUSIF ABBAS | All Rights Reserved 2027
local isExecuting = false
local execCam = nil
local decapitatedPeds = {}
local spawnedProps = {}

-- Loaders
local function LoadAnimDict(dict)
    if HasAnimDictLoaded(dict) then return true end
    RequestAnimDict(dict)
    local timeout = GetGameTimer() + 2500
    while not HasAnimDictLoaded(dict) and GetGameTimer() < timeout do
        Wait(10)
    end
    return HasAnimDictLoaded(dict)
end

local function LoadModel(model)
    local hash = type(model) == 'string' and joaat(model) or model
    if not IsModelInCdimage(hash) or not IsModelValid(hash) then return nil end
    RequestModel(hash)
    local timeout = GetGameTimer() + 2500
    while not HasModelLoaded(hash) and GetGameTimer() < timeout do
        Wait(10)
    end
    return HasModelLoaded(hash) and hash or nil
end

local function LoadPtfx(asset)
    if HasNamedPtfxAssetLoaded(asset) then return true end
    RequestNamedPtfxAsset(asset)
    local timeout = GetGameTimer() + 2500
    while not HasNamedPtfxAssetLoaded(asset) and GetGameTimer() < timeout do
        Wait(10)
    end
    return HasNamedPtfxAssetLoaded(asset)
end

-- Keep head hidden (Flag 166)
local function RegisterDecapitatedPed(ped)
    if not ped or not DoesEntityExist(ped) then return end
    ClearAllPedProps(ped)
    decapitatedPeds[ped] = GetGameTimer() + 60000
end

CreateThread(function()
    while true do
        local now = GetGameTimer()
        local activeCount = 0

        for ped, expireAt in pairs(decapitatedPeds) do
            if DoesEntityExist(ped) and now < expireAt then
                SetPedResetFlag(ped, 166, true)
                activeCount = activeCount + 1
            else
                decapitatedPeds[ped] = nil
            end
        end

        if activeCount > 0 then
            Wait(0)
        else
            Wait(400)
        end
    end
end)

-- Neck blood & rolling severed head
local function SprayNeckBlood(victim)
    CreateThread(function()
        if not LoadPtfx('core') then return end
        ApplyPedDamagePack(victim, 'BigHitByVehicle', 1.0, 1.0)

        for _ = 1, 6 do
            if not DoesEntityExist(victim) then break end
            local neckPos = GetPedBoneCoords(victim, 39317, 0.0, 0.0, 0.02)
            UseParticleFxAssetNextCall('core')
            StartParticleFxNonLoopedAtCoord(
                'blood_stab',
                neckPos.x, neckPos.y, neckPos.z,
                0.0, 0.0, 0.0,
                1.45, false, false, false
            )
            Wait(220)
        end
    end)
end

local function SpawnRollingSeveredHead(headPos, swingDir)
    CreateThread(function()
        local ballHash = LoadModel('prop_bowling_ball') or LoadModel('prop_tennis_ball')
        if not ballHash then return end

        local coreBall = CreateObjectNoOffset(ballHash, headPos.x, headPos.y, headPos.z, false, false, true)
        SetModelAsNoLongerNeeded(ballHash)
        if not DoesEntityExist(coreBall) then return end

        SetEntityAlpha(coreBall, 0, false)
        SetEntityCollision(coreBall, true, true)
        SetEntityDynamic(coreBall, true)
        SetEntityHasGravity(coreBall, true)
        ActivatePhysics(coreBall)
        spawnedProps[#spawnedProps + 1] = coreBall

        local visualHead = nil
        for _, propName in ipairs(Config.HeadProps) do
            local hHash = LoadModel(propName)
            if hHash then
                visualHead = CreateObjectNoOffset(hHash, headPos.x, headPos.y, headPos.z, false, false, false)
                SetModelAsNoLongerNeeded(hHash)
                if DoesEntityExist(visualHead) then
                    SetEntityCollision(visualHead, false, false)
                    AttachEntityToEntity(
                        visualHead, coreBall, 0,
                        0.0, 0.0, -0.12,
                        0.0, 0.0, 0.0,
                        false, false, false, false, 2, true
                    )
                    spawnedProps[#spawnedProps + 1] = visualHead
                    break
                end
            end
        end

        SetEntityVelocity(coreBall, swingDir.x * 2.1, swingDir.y * 3.8, 1.1)
        ApplyForceToEntity(
            coreBall, 1,
            swingDir.x * 2.2, swingDir.y * 2.2, 0.6,
            0.0, 0.06, 0.09,
            0, false, true, true, false, true
        )

        if LoadPtfx('core') then
            for _ = 1, 7 do
                if not DoesEntityExist(coreBall) then break end
                local p = GetEntityCoords(coreBall)
                UseParticleFxAssetNextCall('core')
                StartParticleFxNonLoopedAtCoord('blood_stab', p.x, p.y, p.z, 0.0, 0.0, 0.0, 1.15, false, false, false)
                Wait(280)
            end
        end

        local cleanupMs = (Config.HeadCleanupSec or 45) * 1000
        Wait(cleanupMs)
        if visualHead and DoesEntityExist(visualHead) then DeleteEntity(visualHead) end
        if DoesEntityExist(coreBall) then DeleteEntity(coreBall) end
    end)
end

-- Target check & execution sequence
local function HasExecutionBlade(ped)
    local weapon = GetSelectedPedWeapon(ped)
    return Config.Blades[weapon] == true
end

local function FindTargetInFront(attacker)
    local myCoords = GetEntityCoords(attacker)
    local myFwd = GetEntityForwardVector(attacker)
    local bestPed = nil
    local bestDist = Config.ExecuteDistance or 2.4

    for _, ped in ipairs(GetGamePool('CPed')) do
        if ped ~= attacker and DoesEntityExist(ped) and IsPedHuman(ped) then
            if not IsPedDeadOrDying(ped, true) and not IsPedInAnyVehicle(ped, false) then
                local isPlayer = IsPedAPlayer(ped)
                if (isPlayer and Config.AllowPlayers) or (not isPlayer and Config.AllowBots) then
                    local tCoords = GetEntityCoords(ped)
                    local diff = tCoords - myCoords
                    local dist = #(diff)
                    if dist <= bestDist then
                        local dir = diff / math.max(0.001, dist)
                        local dot = (dir.x * myFwd.x) + (dir.y * myFwd.y)
                        if dot > 0.20 then
                            bestDist = dist
                            bestPed = ped
                        end
                    end
                end
            end
        end
    end

    return bestPed
end

local function DestroyExecCam()
    if execCam and DoesCamExist(execCam) then
        RenderScriptCams(false, true, 450, true, true)
        DestroyCam(execCam, false)
    end
    execCam = nil
end

local function ExecuteVictimWithSword(victim)
    if isExecuting then return end
    isExecuting = true

    local attacker = PlayerPedId()
    local isPlayer = IsPedAPlayer(victim)

    if not isPlayer and not NetworkHasControlOfEntity(victim) then
        NetworkRequestControlOfEntity(victim)
        local t = GetGameTimer() + 800
        while not NetworkHasControlOfEntity(victim) and GetGameTimer() < t do
            Wait(10)
        end
    end

    local aCoords = GetEntityCoords(attacker)
    local aHeading = GetEntityHeading(attacker)
    local fwd = GetEntityForwardVector(attacker)
    local right = vector3(fwd.y, -fwd.x, 0.0)

    -- Position victim kneeling directly in front of the sword arc
    local vPos = aCoords + (fwd * 0.92)
    local foundZ, groundZ = GetGroundZFor_3dCoord(vPos.x, vPos.y, vPos.z + 2.0, false)
    local finalZ = foundZ and groundZ or (aCoords.z - 1.0)

    ClearPedTasksImmediately(victim)
    SetBlockingOfNonTemporaryEvents(victim, true)
    SetEntityCollision(victim, true, true)
    SetEntityCoords(victim, vPos.x, vPos.y, finalZ, false, false, false, false)
    SetEntityHeading(victim, aHeading)

    if LoadAnimDict('random@arrests') then
        TaskPlayAnim(victim, 'random@arrests', 'kneeling_arrest_idle', 8.0, -8.0, 3500, 1, 0.0, false, false, false)
    end

    if Config.CinematicCam then
        local camPos = aCoords + (fwd * 1.65) + (right * 1.55) + vector3(0.0, 0.0, 0.65)
        execCam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
        SetCamCoord(execCam, camPos.x, camPos.y, camPos.z)
        PointCamAtCoord(execCam, vPos.x, vPos.y, finalZ + 0.95)
        SetCamFov(execCam, 44.0)
        RenderScriptCams(true, true, 350, true, true)
    end

    Wait(1600)

    -- Play heavy sword slash across the victim's neck
    if LoadAnimDict('melee@large_wpn@streamed_core') then
        TaskPlayAnim(attacker, 'melee@large_wpn@streamed_core', 'ground_attack_on_spot', 8.0, -8.0, 1300, 0, 0.0, false, false, false)
    elseif LoadAnimDict('melee@machete@streamed_core') then
        TaskPlayAnim(attacker, 'melee@machete@streamed_core', 'ground_attack_0', 2.5, -2.5, 2200, 0, 0.0, false, false, false)
    end

    Wait(980)

    -- Exact blade contact moment: capture head position & sever it!
    local headPos = GetPedBoneCoords(victim, 31086, 0.0, 0.0, 0.04)
    local swingDir = (right * 0.85) + (fwd * 0.35)

    local targetServerId = 0
    local targetNetId = 0
    if isPlayer then
        targetServerId = GetPlayerServerId(NetworkGetPlayerIndexFromPed(victim))
    elseif NetworkGetEntityIsNetworked(victim) then
        targetNetId = NetworkGetNetworkIdFromEntity(victim)
    end

    RegisterDecapitatedPed(victim)
    SprayNeckBlood(victim)
    SpawnRollingSeveredHead(headPos, swingDir)
    PlaySoundFrontend(-1, 'Hit_1', 'LONG_PLAYER_SWITCH_SOUNDS', false)
    ShakeGameplayCam('MEDIUM_EXPLOSION_SHAKE', 0.45)

    TriggerServerEvent('qb-swordexec:server:SyncDecapitation', {
        isPlayer = isPlayer,
        targetServerId = targetServerId,
        targetNetId = targetNetId,
        headPos = headPos,
        swingDir = swingDir
    })

    ClearPedTasksImmediately(victim)
    SetPedToRagdoll(victim, 5000, 5000, 0, false, false, false)
    SetEntityHealth(victim, 0)

    if Config.SlowMotion then
        SetTimeScale(0.28)
        Wait(230)
        SetTimeScale(0.65)
        Wait(140)
        SetTimeScale(1.0)
    end

    Wait(950)
    DestroyExecCam()
    ClearPedTasks(attacker)
    isExecuting = false
end

-- Events & commands
RegisterNetEvent('qb-swordexec:client:ApplyDecapitation', function(data)
    if type(data) ~= 'table' then return end
    if data.attackerId == GetPlayerServerId(PlayerId()) then return end

    local victim = 0
    if data.isPlayer and data.targetServerId > 0 then
        local ply = GetPlayerFromServerId(data.targetServerId)
        if ply ~= -1 then victim = GetPlayerPed(ply) end
    elseif data.targetNetId > 0 and NetworkDoesNetworkIdExist(data.targetNetId) then
        victim = NetToPed(data.targetNetId)
    end

    if victim ~= 0 and DoesEntityExist(victim) then
        RegisterDecapitatedPed(victim)
        SprayNeckBlood(victim)
        if not IsEntityDead(victim) then
            SetPedToRagdoll(victim, 5000, 5000, 0, false, false, false)
            SetEntityHealth(victim, 0)
        end
    end

    if data.headPos and data.swingDir then
        SpawnRollingSeveredHead(data.headPos, data.swingDir)
    end
end)

RegisterNetEvent('qb-swordexec:client:EquipSword', function()
    if GetResourceState('ox_inventory') ~= 'started' then
        local ped = PlayerPedId()
        GiveWeaponToPed(ped, `WEAPON_MACHETE`, 1, false, true)
        SetCurrentPedWeapon(ped, `WEAPON_MACHETE`, true)
    end
end)

RegisterCommand(Config.Commands.SpawnBot, function()
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local fwd = GetEntityForwardVector(ped)
    local spawnPos = coords + (fwd * 1.8)
    local mHash = LoadModel('a_m_y_business_02')
    if not mHash then return end

    local bot = CreatePed(4, mHash, spawnPos.x, spawnPos.y, spawnPos.z - 1.0, GetEntityHeading(ped) + 180.0, true, true)
    SetModelAsNoLongerNeeded(mHash)
    if DoesEntityExist(bot) then
        SetBlockingOfNonTemporaryEvents(bot, true)
    end
end, false)

CreateThread(function()
    while true do
        local ped = PlayerPedId()
        if not isExecuting and HasExecutionBlade(ped) then
            if IsControlJustPressed(0, Config.ExecuteKey or 47) then
                local target = FindTargetInFront(ped)
                if target then
                    ExecuteVictimWithSword(target)
                end
            end
            Wait(0)
        else
            Wait(250)
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    SetTimeScale(1.0)
    DestroyExecCam()
    for _, obj in ipairs(spawnedProps) do
        if DoesEntityExist(obj) then DeleteEntity(obj) end
    end
end)