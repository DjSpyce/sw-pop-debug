--[[
    sw-pop-debug (server) v1.2.2
    ---------------------------------------------------------
    * Keeps population enabled for ALL active buckets
    * Echoes bucket population state on request
    * Periodically re-enables buckets in case other resources flip them
    * Standalone (no framework required)
--]]

local Tag = "[sw-pop-debug] "
local enableIntervalMs = 2000
local echoCooldownMs   = 1500
local lastEchoAt = {}

local function hasBucketApi()
    return type(SetRoutingBucketPopulationEnabled) == 'function'
       and type(GetPlayerRoutingBucket) == 'function'
end

local enabledBuckets = {}
local function ensureBucketEnabled(bucket)
    if not hasBucketApi() then return end
    bucket = bucket or 0
    SetRoutingBucketPopulationEnabled(bucket, true)
    if not enabledBuckets[bucket] then
        enabledBuckets[bucket] = true
        print(("%sEnabled population for bucket %d"):format(Tag, bucket))
    end
end

CreateThread(function()
    if not hasBucketApi() then
        print(Tag .. "WARNING: RoutingBucket API not available. Enable OneSync (Infinity) in your server config.")
        return
    end
    while true do
        ensureBucketEnabled(0)
        local players = GetPlayers()
        for i = 1, #players do
            local src = tonumber(players[i])
            local bucket = GetPlayerRoutingBucket(src) or 0
            ensureBucketEnabled(bucket)
        end
        Wait(enableIntervalMs)
    end
end)

local function echoPlayerBucket(src)
    if not src then return end
    if not hasBucketApi() then
        TriggerClientEvent('chat:addMessage', src, { args = { Tag, "Bucket API missing (enable OneSync)." } })
        return
    end
    local now = GetGameTimer()
    if (lastEchoAt[src] or 0) + echoCooldownMs > now then return end
    lastEchoAt[src] = now

    local bucket = GetPlayerRoutingBucket(src) or 0
    ensureBucketEnabled(bucket)
    TriggerClientEvent('chat:addMessage', src, { args = { Tag, ("Bucket: %d | population enabled: true"):format(bucket) } })
end

RegisterNetEvent('swpop:pingBucket', function()
    local src = source
    local bucket = hasBucketApi() and (GetPlayerRoutingBucket(src) or 0) or 0
    ensureBucketEnabled(bucket)
end)

RegisterNetEvent('swpop:echoBucket', function()
    echoPlayerBucket(source)
end)

RegisterCommand('swfixbuckets', function(src)
    if src ~= 0 then
        echoPlayerBucket(src)
        TriggerClientEvent('chat:addMessage', src, { args = { Tag, "Re-enabled your current bucket (and bucket 0)." } })
    else
        print(Tag .. "Forcing enable on bucket 0 and all player buckets now…")
        ensureBucketEnabled(0)
        local players = GetPlayers()
        for i = 1, #players do
            local pid = tonumber(players[i])
            local bucket = hasBucketApi() and (GetPlayerRoutingBucket(pid) or 0) or 0
            ensureBucketEnabled(bucket)
        end
        print(Tag .. "Done.")
    end
end, true)
