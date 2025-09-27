--[[
    sw-pop-debug (client) v1.2.3
    ---------------------------------------------------------
    * No-Flicker mode ON by default:
        - Single pass per frame (not triple)
        - Budgets + dispatch set once on start / on mode change (not per-frame)
    * Overlay + commands unchanged
    * Safe client bucket via GetEntityRoutingBucket(PlayerPedId())
--]]

local Config = {
    Densities = {
        ped = 0.65,
        scenarioPed = 0.75,
        vehicle = 0.60,
        randomVehicle = 0.60,
        parkedVehicle = 0.55,
        cops_random = true,
        cops_on_scenarios = true,
        cops_not_on_scenarios = true,
        dispatch_enabled = true,
    },

    -- No-Flicker mode = true → single pass / budgets+dispatch set outside the frame loop
    NoFlickerMode   = true,

    -- If you want the old “win-last-write” behavior, set NoFlickerMode=false (triple pass)
    StrictTriplePass = false,   -- ignored when NoFlickerMode=true

    OverlayEnabled  = false,    -- start hidden
    ScanIntervalMs  = 2000,
    ScanRadius      = 80.0,
    Tag             = "[sw-pop-debug] ",
}

local Mode = "normal"
local lastPedCount, lastVehCount, lastBucket = 0, 0, 0
local lastScanAt = 0

---------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------
local function clamp01(x)
    if x < 0.0 then return 0.0 elseif x > 1.0 then return 1.0 else return x end
end

local function getClientBucket()
    if type(GetEntityRoutingBucket) == 'function' then
        local ped = PlayerPedId()
        if ped and ped ~= 0 then
            local b = GetEntityRoutingBucket(ped)
            if b ~= nil then return b end
        end
    end
    return 0
end

local function densitiesForMode()
    if Mode == "max" then
        return 1.0,1.0,1.0,1.0,1.0, true,true,true,true
    elseif Mode == "zero" then
        return 0.0,0.0,0.0,0.0,0.0, false,false,false,false
    else
        local d = Config.Densities
        return clamp01(d.ped),
               clamp01(d.scenarioPed),
               clamp01(d.vehicle),
               clamp01(d.randomVehicle),
               clamp01(d.parkedVehicle),
               d.cops_random and true or false,
               d.cops_on_scenarios and true or false,
               d.cops_not_on_scenarios and true or false,
               d.dispatch_enabled and true or false
    end
end

-- Budgets + dispatch are expensive/annoying if spammed; set them rarely.
local function applyOneTimeBudgetsAndDispatch()
    local _,_,_,_,_, copsRnd, copsOnSc, copsNotSc, dispatch = densitiesForMode()
    -- Cops + dispatch
    SetCreateRandomCops(copsRnd)
    SetCreateRandomCopsOnScenarios(copsOnSc)
    SetCreateRandomCopsNotOnScenarios(copsNotSc)
    for svc = 1, 15 do EnableDispatchService(svc, dispatch) end
    -- Population budgets (0..3 typical; 3 ≈ default)
    SetVehiclePopulationBudget(3)
    SetPedPopulationBudget(3)
end

-- Call when Mode changes (so cops/dispatch reflect mode)
local function onModeChanged()
    applyOneTimeBudgetsAndDispatch()
    print(("%sMode now: %s | Budgets+dispatch applied."):format(Config.Tag, Mode))
end

local function applyDensityPassOncePerFrame()
    local ped, scen, veh, vehRnd, vehPark = densitiesForMode()
    -- Only per-frame functions here (they must be called each frame):
    SetPedDensityMultiplierThisFrame(ped)
    SetScenarioPedDensityMultiplierThisFrame(scen, scen)
    SetVehicleDensityMultiplierThisFrame(veh)
    SetRandomVehicleDensityMultiplierThisFrame(vehRnd)
    SetParkedVehicleDensityMultiplierThisFrame(vehPark)
end

local function applyDensityTriplePass()
    -- Old behavior to win last-write; may cause flicker if other scripts fight back
    applyDensityPassOncePerFrame(); Wait(0)
    applyDensityPassOncePerFrame(); Wait(0)
    applyDensityPassOncePerFrame()
end

local function countNearbyEntities()
    local ped = PlayerPedId()
    local px, py, pz = table.unpack(GetEntityCoords(ped))
    local r2 = Config.ScanRadius * Config.ScanRadius

    local pedCount, vehCount = 0, 0
    local peds = GetGamePool('CPed')
    for i = 1, #peds do
        local e = peds[i]
        if DoesEntityExist(e) and not IsPedAPlayer(e) then
            local ex, ey, ez = table.unpack(GetEntityCoords(e))
            local dx, dy, dz = ex - px, ey - py, ez - pz
            if (dx*dx + dy*dy + dz*dz) <= r2 then pedCount = pedCount + 1 end
        end
    end

    local vehs = GetGamePool('CVehicle')
    for i = 1, #vehs do
        local v = vehs[i]
        if DoesEntityExist(v) then
            local ex, ey, ez = table.unpack(GetEntityCoords(v))
            local dx, dy, dz = ex - px, ey - py, ez - pz
            if (dx*dx + dy*dy + dz*dz) <= r2 then vehCount = vehCount + 1 end
        end
    end
    return pedCount, vehCount
end

local function drawText2D(x, y, scale, txt)
    SetTextFont(0); SetTextProportional(0); SetTextScale(scale, scale)
    SetTextOutline(); SetTextColour(255,255,255,230)
    SetTextEntry("STRING"); AddTextComponentString(txt); DrawText(x, y)
end

---------------------------------------------------------------------
-- Startup: apply one-time stuff once player exists
---------------------------------------------------------------------
CreateThread(function()
    -- Wait for player ped to be valid
    while not PlayerPedId() or PlayerPedId() == 0 do Wait(100) end
    -- Small delay to avoid race with other resources at join
    Wait(500)
    applyOneTimeBudgetsAndDispatch()
end)

---------------------------------------------------------------------
-- Scanner + optional warning (now silent by default)
---------------------------------------------------------------------
CreateThread(function()
    while true do
        local now = GetGameTimer()
        if now - lastScanAt >= Config.ScanIntervalMs then
            lastScanAt = now
            lastPedCount, lastVehCount = countNearbyEntities()
            lastBucket = getClientBucket()
            TriggerServerEvent('swpop:pingBucket')

            -- If you want the old console warning, uncomment:
            -- if lastPedCount < 2 then
            --     print(("%sNear-zero ped count detected (bucket %d). If this persists, another resource is suppressing population."):format(Config.Tag, lastBucket))
            -- end
        end
        Wait(250)
    end
end)

---------------------------------------------------------------------
-- Per-frame enforcer
---------------------------------------------------------------------
CreateThread(function()
    while true do
        if Config.NoFlickerMode then
            applyDensityPassOncePerFrame()
        else
            if Config.StrictTriplePass then
                applyDensityTriplePass()
            else
                applyDensityPassOncePerFrame()
            end
        end
        Wait(0)
    end
end)

---------------------------------------------------------------------
-- Overlay (unchanged)
---------------------------------------------------------------------
CreateThread(function()
    while true do
        if Config.OverlayEnabled then
            local ped, scen, veh, vehRnd, vehPark, copsRnd, copsOnSc, copsNotSc, dispatch = densitiesForMode()
            DrawRect(0.18, 0.12, 0.28, 0.10, 0, 0, 0, 120)
            local y = 0.07
            local lines = {
                ("~w~~h~sw-pop-debug~h~~w~  (mode: ~y~%s~w~)"):format(Mode),
                ("Bucket: ~b~%d~w~  Peds@%dm: ~g~%d~w~  Veh@%dm: ~g~%d"):format(lastBucket, math.floor(Config.ScanRadius), lastPedCount, math.floor(Config.ScanRadius), lastVehCount),
                ("Densities: ped %.2f | scen %.2f | veh %.2f | rndVeh %.2f | park %.2f"):format(ped, scen, veh, vehRnd, vehPark),
                ("Cops: rnd %s | onSc %s | notSc %s | dispatch %s"):format(tostring(copsRnd), tostring(copsOnSc), tostring(copsNotSc), tostring(dispatch)),
            }
            for _, s in ipairs(lines) do drawText2D(0.04, y, 0.35, s); y = y + 0.025 end
        end
        Wait(0)
    end
end)

---------------------------------------------------------------------
-- Commands
---------------------------------------------------------------------
RegisterCommand('swpopoverlay', function()
    Config.OverlayEnabled = not Config.OverlayEnabled
    print(("%sOverlay: %s"):format(Config.Tag, tostring(Config.OverlayEnabled)))
end, false)

RegisterCommand('swpopnormal', function()
    Mode = "normal"; onModeChanged()
end, false)

RegisterCommand('swpopmax', function()
    Mode = "max"; onModeChanged()
end, false)

RegisterCommand('swpopzero', function()
    Mode = "zero"; onModeChanged()
end, false)

RegisterCommand('swbucket', function()
    local bucket = getClientBucket()
    print(("%sClient bucket: %d (server will echo population flag shortly)"):format(Config.Tag, bucket))
    TriggerServerEvent('swpop:echoBucket')
end, false)

RegisterCommand('swpedscan', function()
    local p, v = countNearbyEntities()
    local b = getClientBucket()
    print(("%sScan → bucket %d | peds@%dm: %d | veh@%dm: %d"):format(
        Config.Tag, b, math.floor(Config.ScanRadius), p, math.floor(Config.ScanRadius), v))
    TriggerServerEvent('swpop:echoBucket')
end, false)

RegisterCommand('swpop', function(_, args)
    local sub = (args[1] or ""):lower()
    if sub == "normal" then ExecuteCommand('swpopnormal')
    elseif sub == "max" then ExecuteCommand('swpopmax')
    elseif sub == "zero" then ExecuteCommand('swpopzero')
    elseif sub == "overlay" then ExecuteCommand('swpopoverlay')
    else print(Config.Tag .. "Usage: /swpop [normal|max|zero|overlay]") end
end, false)
