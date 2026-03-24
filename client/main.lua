-- ══════════════════════════════════════════════════════════
--  State
-- ══════════════════════════════════════════════════════════

local activeRun      = false   -- true for the entire run
local isDelivering   = false   -- re-entry lock for the delivery progress bar
local returningCar   = false   -- re-entry lock for the vehicle-return progress bar

local currentTier    = nil
local drops          = {}
local currentDrop    = 1

local runVehicle     = nil     -- handle of the spawned job vehicle
local currentDropPed = nil     -- handle of the ped at the current drop point

local blip           = nil     -- delivery-drop minimap blip
local returnBlip     = nil     -- vehicle-return minimap blip (visible from run start)

local timerThread    = nil
local markerThread   = nil
local returnThread   = nil

-- ══════════════════════════════════════════════════════════
--  Notification helper
-- ══════════════════════════════════════════════════════════

local function notify(msg, notifyType, duration)
    lib.notify({
        title       = Config.JobLabel,
        description = msg,
        type        = notifyType or 'inform',
        duration    = duration   or 5000,
    })
end

-- ══════════════════════════════════════════════════════════
--  Blip helpers
-- ══════════════════════════════════════════════════════════

local function removeBlip()
    if blip and DoesBlipExist(blip) then
        RemoveBlip(blip)
        blip = nil
    end
end

local function setBlip(coords)
    removeBlip()
    blip = AddBlipForCoord(coords.x, coords.y, coords.z)
    SetBlipSprite(blip,  Config.Blip.sprite)
    SetBlipColour(blip,  Config.Blip.color)
    SetBlipScale(blip,   Config.Blip.scale)
    SetBlipAsShortRange(blip, false)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(Config.Blip.label)
    EndTextCommandSetBlipName(blip)
end

local function removeReturnBlip()
    if returnBlip and DoesBlipExist(returnBlip) then
        RemoveBlip(returnBlip)
        returnBlip = nil
    end
end

local function setReturnBlip()
    removeReturnBlip()
    local cfg = Config.Vehicle
    returnBlip = AddBlipForCoord(cfg.returnCoords.x, cfg.returnCoords.y, cfg.returnCoords.z)
    SetBlipSprite(returnBlip,  cfg.blip.sprite)
    SetBlipColour(returnBlip,  cfg.blip.color)
    SetBlipScale(returnBlip,   cfg.blip.scale)
    SetBlipAsShortRange(returnBlip, false)
    SetBlipRoute(returnBlip, false)   -- no route yet; player is still delivering
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(cfg.blip.label)
    EndTextCommandSetBlipName(returnBlip)
end

-- ══════════════════════════════════════════════════════════
--  Job vehicle helpers
-- ══════════════════════════════════════════════════════════

local function spawnRunVehicle()
    local cfg   = Config.Vehicle
    local model = GetHashKey(cfg.model)

    RequestModel(model)
    while not HasModelLoaded(model) do Wait(100) end

    local c = cfg.spawnCoords
    runVehicle = CreateVehicle(model, c.x, c.y, c.z, c.w, true, false)

    SetVehicleOnGroundProperly(runVehicle)
    SetVehicleEngineOn(runVehicle, true, true, false)
    SetVehicleDoorsLocked(runVehicle, 1)
    SetEntityAsMissionEntity(runVehicle, true, true)
    TaskWarpPedIntoVehicle(PlayerPedId(), runVehicle, -1)
    SetModelAsNoLongerNeeded(model)

    notify('Vehicle ready! Deliver packages and return the van anytime to end the run.', 'inform')
end

local function deleteRunVehicle()
    if runVehicle and DoesEntityExist(runVehicle) then
        if GetVehiclePedIsIn(PlayerPedId(), false) == runVehicle then
            TaskLeaveVehicle(PlayerPedId(), runVehicle, 0)
            Wait(800)
        end
        DeleteVehicle(runVehicle)
    end
    runVehicle = nil
end

-- ══════════════════════════════════════════════════════════
--  Delivery ped helpers
-- ══════════════════════════════════════════════════════════

local function removeDropPed()
    if currentDropPed then
        exports.ox_target:removeLocalEntity(currentDropPed)
        if DoesEntityExist(currentDropPed) then
            DeleteEntity(currentDropPed)
        end
        currentDropPed = nil
    end
end

local function spawnDropPed(drop)
    local cfg   = Config.DeliveryPed
    local model = GetHashKey(cfg.model)

    RequestModel(model)
    while not HasModelLoaded(model) do Wait(100) end

    local c       = drop.coords
    local heading = drop.heading or cfg.heading or 0.0

    currentDropPed = CreatePed(4, model, c.x, c.y, c.z, heading, false, true)

    SetEntityAsMissionEntity(currentDropPed, true, true)
    SetBlockingOfNonTemporaryEvents(currentDropPed, true)
    SetPedDiesWhenInjured(currentDropPed, false)
    SetPedCanRagdollFromPlayerImpact(currentDropPed, false)
    FreezeEntityPosition(currentDropPed, true)
    SetEntityInvincible(currentDropPed, true)
    SetPedFleeAttributes(currentDropPed, 0, true)
    SetPedCombatAttributes(currentDropPed, 17, true)
    TaskStartScenarioInPlace(currentDropPed, cfg.scenario, 0, true)
    SetModelAsNoLongerNeeded(model)

    local tgt = cfg.target
    exports.ox_target:addLocalEntity(currentDropPed, {
        {
            name      = 'oxyrun_deliver',
            label     = tgt.label,
            icon      = tgt.icon,
            iconColor = tgt.iconColor,
            distance  = tgt.distance,
            onSelect  = function()
                TriggerEvent('oxyrun:client:deliverPackage')
            end,
        }
    })
end

-- ══════════════════════════════════════════════════════════
--  Full run cleanup
-- ══════════════════════════════════════════════════════════

local function cleanupRun()
    activeRun    = false
    isDelivering = false
    returningCar = false
    currentTier  = nil
    drops        = {}
    currentDrop  = 1

    removeBlip()
    removeReturnBlip()
    removeDropPed()
    deleteRunVehicle()

    timerThread  = nil
    markerThread = nil
    returnThread = nil
end

-- ══════════════════════════════════════════════════════════
--  Delivery marker thread  (visual only — ox_target fires delivery)
-- ══════════════════════════════════════════════════════════

local function startMarkerThread()
    markerThread = CreateThread(function()
        while activeRun do
            local drop = drops[currentDrop]

            if drop then
                local coords    = drop.coords
                local plyCoords = GetEntityCoords(PlayerPedId())
                local dist      = #(plyCoords - coords)

                if dist < Config.Marker.drawDist then
                    DrawMarker(
                        Config.Marker.type,
                        coords.x, coords.y, coords.z,
                        0.0, 0.0, 0.0,
                        0.0, 0.0, 0.0,
                        Config.Marker.size.x, Config.Marker.size.y, Config.Marker.size.z,
                        Config.Marker.color.r, Config.Marker.color.g,
                        Config.Marker.color.b, Config.Marker.color.a,
                        Config.Marker.bobUpDown, Config.Marker.rotate,
                        false, false, nil, nil, false
                    )
                end

                Wait(dist < Config.Marker.drawDist and 0 or 500)
            else
                Wait(500)
            end
        end
    end)
end

-- ══════════════════════════════════════════════════════════
--  Vehicle-return marker / proximity thread
--  Active from the START of the run — player can return at any time
-- ══════════════════════════════════════════════════════════

local function startReturnThread()
    returnThread = CreateThread(function()
        local cfg = Config.Vehicle
        while activeRun do
            local returnCoords = cfg.returnCoords
            local plyCoords    = GetEntityCoords(PlayerPedId())
            local dist         = #(plyCoords - returnCoords)

            if dist < cfg.marker.drawDist then
                DrawMarker(
                    cfg.marker.type,
                    returnCoords.x, returnCoords.y, returnCoords.z,
                    0.0, 0.0, 0.0,
                    0.0, 0.0, 0.0,
                    cfg.marker.size.x, cfg.marker.size.y, cfg.marker.size.z,
                    cfg.marker.color.r, cfg.marker.color.g,
                    cfg.marker.color.b, cfg.marker.color.a,
                    cfg.marker.bobUpDown, cfg.marker.rotate,
                    false, false, nil, nil, false
                )
            end

            if dist < cfg.returnDist and not returningCar then
                TriggerEvent('oxyrun:client:returnVehicle')
            end

            Wait(dist < cfg.marker.drawDist and 0 or 500)
        end
    end)
end

-- ══════════════════════════════════════════════════════════
--  Countdown timer thread
-- ══════════════════════════════════════════════════════════

local function startTimer(seconds)
    local remaining = seconds
    timerThread = CreateThread(function()
        while activeRun and remaining > 0 do
            Wait(1000)
            remaining = remaining - 1

            if remaining == 60 then
                notify('Only 1 minute left!', 'warning')
            elseif remaining == 0 then
                notify('Time is up! Run failed.', 'error')
                TriggerServerEvent('oxyrun:server:failRun')
                cleanupRun()
            end
        end
    end)
end

-- ══════════════════════════════════════════════════════════
--  Net events – received from server
-- ══════════════════════════════════════════════════════════

-- ── Run started ─────────────────────────────────────────

RegisterNetEvent('oxyrun:client:startRun', function(tierIndex, dropList)
    if activeRun then
        notify('You already have an active run!', 'error')
        return
    end

    currentTier  = Config.Tiers[tierIndex]
    drops        = dropList
    currentDrop  = 1
    activeRun    = true
    isDelivering = false

    notify(('Run started! %d package(s) to deliver. Return the van anytime to end.'):format(#drops), 'success')

    -- Spawn vehicle
    spawnRunVehicle()

    -- Return zone is visible + active from the very beginning
    setReturnBlip()
    startReturnThread()

    -- First delivery ped + blip
    setBlip(drops[currentDrop].coords)
    CreateThread(function() spawnDropPed(drops[currentDrop]) end)

    -- Delivery marker thread + countdown
    startMarkerThread()
    startTimer(currentTier.timeLimit)
end)

-- ── Run fully complete (vehicle returned) ───────────────

RegisterNetEvent('oxyrun:client:runComplete', function(deliveredCount)
    notify(('Vehicle returned. Run ended — %d package(s) delivered.'):format(deliveredCount), 'success')
    cleanupRun()
end)

-- ── Run failed (timer) ──────────────────────────────────

RegisterNetEvent('oxyrun:client:runFailed', function()
    notify('Run failed. Vehicle and packages confiscated.', 'error')
    cleanupRun()
end)

-- ── Admin / edge-case vehicle delete ────────────────────

RegisterNetEvent('oxyrun:client:deleteVehicle', function()
    deleteRunVehicle()
    removeReturnBlip()
end)

-- ══════════════════════════════════════════════════════════
--  Deliver a package  (called by ox_target onSelect on the drop ped)
-- ══════════════════════════════════════════════════════════

AddEventHandler('oxyrun:client:deliverPackage', function()
    if not activeRun          then return end
    if isDelivering           then return end
    if not drops[currentDrop] then return end

    isDelivering = true

    local success = lib.progressBar({
        duration     = Config.DeliveryProgressMs or 3000,
        label        = 'Handing over package...',
        useWhileDead = false,
        canCancel    = false,
        disable      = { move = true, car = true, combat = true },
    })

    if not success then
        isDelivering = false
        return
    end

    -- Remove the ped that was just paid
    removeDropPed()

    TriggerServerEvent('oxyrun:server:packageDelivered', currentDrop)
    currentDrop = currentDrop + 1

    if drops[currentDrop] then
        local remaining = #drops - currentDrop + 1
        notify(('Package delivered! %d remaining. Return the van anytime.'):format(remaining), 'inform')
        setBlip(drops[currentDrop].coords)
        CreateThread(function() spawnDropPed(drops[currentDrop]) end)
    else
        -- All packages done — delivery blip no longer needed
        removeBlip()
        removeDropPed()
        -- Route the minimap to the return depot now that all packages are done
        if returnBlip and DoesBlipExist(returnBlip) then
            SetBlipRoute(returnBlip, true)
            SetBlipRouteColour(returnBlip, Config.Vehicle.blip.color)
        end
        notify('All packages delivered! Return the vehicle whenever you\'re ready.', 'success')
    end

    isDelivering = false
end)

-- ══════════════════════════════════════════════════════════
--  Return vehicle  (proximity thread → here, active at any time)
-- ══════════════════════════════════════════════════════════

AddEventHandler('oxyrun:client:returnVehicle', function()
    if not activeRun then return end
    if returningCar  then return end

    returningCar = true

    local success = lib.progressBar({
        duration     = Config.Vehicle.returnProgressMs or 4000,
        label        = 'Parking vehicle...',
        useWhileDead = false,
        canCancel    = false,
        disable      = { move = true, car = true, combat = true },
    })

    if not success then
        returningCar = false
        return
    end

    deleteRunVehicle()
    removeReturnBlip()
    TriggerServerEvent('oxyrun:server:vehicleReturned')

    returningCar = false
end)

-- ══════════════════════════════════════════════════════════
--  Block "use" of oxy_package item during a run
-- ══════════════════════════════════════════════════════════

AddEventHandler('oxyrun:item:usePackage', function()
    notify('You can\'t open this right now.', 'error')
end)

-- ══════════════════════════════════════════════════════════
--  START NPC  –  spawn ped + ox_target tier-select menu
-- ══════════════════════════════════════════════════════════

CreateThread(function()
    local model = GetHashKey(Config.StartNPC.model)
    RequestModel(model)
    while not HasModelLoaded(model) do Wait(100) end

    local c   = Config.StartNPC.coords
    local ped = CreatePed(4, model, c.x, c.y, c.z, c.w, false, true)

    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedDiesWhenInjured(ped, false)
    SetPedCanRagdollFromPlayerImpact(ped, false)
    FreezeEntityPosition(ped, true)
    SetEntityInvincible(ped, true)
    SetPedFleeAttributes(ped, 0, true)
    SetPedCombatAttributes(ped, 17, true)
    TaskStartScenarioInPlace(ped, Config.StartNPC.scenario, 0, true)
    SetModelAsNoLongerNeeded(model)

    local target = Config.OxTarget
    exports.ox_target:addLocalEntity(ped, {
        {
            name      = 'oxyrun_start',
            label     = target.label,
            icon      = target.icon,
            iconColor = target.iconColor,
            distance  = target.distance,
            onSelect  = function()
                if activeRun then
                    notify('You already have an active run!', 'warning')
                    return
                end

                local options = {}
                for i, tier in ipairs(Config.Tiers) do
                    local r = tier.deliveryReward
                    options[#options + 1] = {
                        title       = tier.label,
                        description = ('Deliver %d pkg(s)  |  %ds  |  $%d–$%d per drop + oxy'):format(
                            tier.packages, tier.timeLimit, r.cashMin, r.cashMax),
                        icon        = 'fas fa-box',
                        onSelect    = function()
                            TriggerServerEvent('oxyrun:server:requestRun', i)
                        end,
                    }
                end

                lib.registerContext({
                    id      = 'oxyrun_tier_menu',
                    title   = Config.JobLabel,
                    options = options,
                })
                lib.showContext('oxyrun_tier_menu')
            end,
        }
    })
end)
