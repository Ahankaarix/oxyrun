-- Seed RNG on resource start
math.randomseed(os.time())

local cooldowns  = {}   -- [src] = unix timestamp when cooldown expires
local activeRuns = {}   -- [src] = { tier, drops, delivered }

-- ══════════════════════════════════════════════════════════
--  PHONE  –  standalone multi-resource dispatcher
-- ══════════════════════════════════════════════════════════

local phoneDispatchers = {
    -- ── TeamSGG Phone (client event / SMS messages) ──────────────────────────
    -- Ref: https://docs.teamsgg.dev/paid-scripts/phone/events/server-side/messages
    ['teamsgg'] = function(src, contact, message)
        TriggerClientEvent('teamsphone:sendMessage', src, {
            contact = contact,
            message = message,
        })
    end,

    -- ── Y-Series (TeamSGG) — SendNotification (recommended, no phone# needed) ─
    -- Ref: https://docs.teamsgg.dev/paid-scripts/phone/exports/server-side/notifications
    -- Works with the player's server source ID — no phone number lookup required.
    ['yseries'] = function(src, contact, message)
        local opts = (Config.Phone and Config.Phone.yseriesOptions) or {}
        local ok, err = pcall(function()
            exports.yseries:SendNotification({
                app     = opts.notifApp or 'messages',
                title   = contact,
                text    = message,
                timeout = opts.notifTimeout or 6000,
            }, 'source', src)
        end)
        if not ok then
            print(('[oxyrun] Y-Series SendNotification failed: %s'):format(tostring(err)))
            print('[oxyrun] Make sure the yseries resource is started before oxyrun.')
        end
    end,

    -- ── Y-Series (TeamSGG) — SendMessageTo (actual SMS, needs phone numbers) ──
    -- Ref: https://docs.teamsgg.dev/paid-scripts/phone/exports/server-side/messages
    -- Sends a real in-game SMS from a sender number to the player's phone number.
    -- Requires: Config.Phone.yseriesOptions.senderNumber (your "job" phone number)
    --           a function to resolve the player's phone number (yseriesOptions.getPlayerNumber)
    ['yseries-sms'] = function(src, contact, message)
        local opts       = (Config.Phone and Config.Phone.yseriesOptions) or {}
        local fromNumber = opts.senderNumber or '0000000'

        -- Resolve the player's phone number via optional user-supplied function
        local toNumber
        if type(opts.getPlayerNumber) == 'function' then
            toNumber = opts.getPlayerNumber(src)
        end

        if not toNumber then
            -- Fall back to notification if phone number is unknown
            local ok2, err2 = pcall(function()
                exports.yseries:SendNotification({
                    app   = opts.notifApp or 'messages',
                    title = contact,
                    text  = message,
                }, 'source', src)
            end)
            if not ok2 then
                print(('[oxyrun] Y-Series fallback notification failed: %s'):format(tostring(err2)))
            end
            return
        end

        local ok, err = pcall(function()
            exports.yseries:SendMessageTo(fromNumber, toNumber, message)
        end)
        if not ok then
            print(('[oxyrun] Y-Series SendMessageTo failed: %s'):format(tostring(err)))
        end
    end,

    -- ── Y-Series (TeamSGG) — legacy event variant ────────────────────────────
    -- Only use if you have a custom event-based bridge; most servers should use
    -- resource = 'yseries' above instead.
    ['yseries-event'] = function(src, contact, message)
        local opts      = (Config.Phone and Config.Phone.yseriesOptions) or {}
        local eventName = opts.eventName or 'yseries:client:sendMessage'
        TriggerClientEvent(eventName, src, {
            sender  = contact,
            message = message,
        })
    end,

    -- ── lb-phone ─────────────────────────────────────────────────────────────
    ['lb-phone'] = function(src, contact, message)
        TriggerClientEvent('lb-phone:server:sendMessage', src, {
            senderName = contact,
            message    = message,
        })
    end,

    -- ── GKS Phone ────────────────────────────────────────────────────────────
    ['gksphone'] = function(src, contact, message)
        TriggerClientEvent('gksphone:newMessage', src, {
            senderName = contact,
            message    = message,
            type       = 1,
        })
    end,

    -- ── QS Smartphone ────────────────────────────────────────────────────────
    ['qs-smartphone'] = function(src, contact, message)
        TriggerClientEvent('qs-smartphone:server:sendMessage', src, {
            sender  = contact,
            message = message,
        })
    end,
}

local function sendPhoneMessage(src, message)
    if not Config.Phone or not Config.Phone.enabled then return end

    local resource = Config.Phone.resource
    local contact  = Config.Phone.contact or 'Unknown'

    if resource == 'custom' then
        local payload
        if type(Config.Phone.customPayload) == 'function' then
            payload = Config.Phone.customPayload(contact, message)
        else
            payload = { contact = contact, message = message }
        end
        TriggerClientEvent(Config.Phone.customEvent, src, payload)
        return
    end

    local dispatcher = phoneDispatchers[resource]
    if dispatcher then
        dispatcher(src, contact, message)
    else
        print(('[oxyrun] WARNING: Unknown phone resource "%s".'):format(tostring(resource)))
    end
end

-- ══════════════════════════════════════════════════════════
--  Helpers
-- ══════════════════════════════════════════════════════════
--
--  NOTE: registerUsableItem is intentionally NOT called here.
--  ox_inventory fires the item's client.event automatically from
--  the item definition in data/items.lua (see install/items.lua).
--  Calling registerUsableItem on top of that crashes ox_inventory
--  internals when item metadata is nil.
-- ══════════════════════════════════════════════════════════

local function log(msg)
    if Config.Debug then
        print('[oxyrun] ' .. tostring(msg))
    end
end

local function getIdentifier(src)
    for i = 0, GetNumPlayerIdentifiers(src) - 1 do
        local id = GetPlayerIdentifier(src, i)
        if id and id:find('license:') then return id end
    end
    return tostring(src)
end

local function clientNotify(src, msg, notifyType)
    TriggerClientEvent('ox_lib:notify', src, {
        title       = Config.JobLabel,
        description = msg,
        type        = notifyType or 'inform',
    })
end

local function giveCash(src, amount, itemName)
    local item = itemName or 'money'
    local ok   = exports.ox_inventory:AddItem(src, item, amount)
    if not ok then
        if item ~= 'cash' then
            exports.ox_inventory:AddItem(src, 'cash', amount)
        end
        log(('giveCash fallback for player %s'):format(getIdentifier(src)))
    end
end

local function giveItem(src, itemName, count)
    local ok = exports.ox_inventory:AddItem(src, itemName, count)
    if not ok then
        log(('giveItem "%s" x%d failed for %s'):format(itemName, count, getIdentifier(src)))
    end
end

local function removeItem(src, itemName, count)
    return exports.ox_inventory:RemoveItem(src, itemName, count)
end

local function hasItem(src, itemName, count)
    local item = exports.ox_inventory:Search(src, 'count', itemName)
    return (item or 0) >= count
end

local function pickDrops(count)
    local pool = {}
    for _, loc in ipairs(Config.DropLocations) do
        pool[#pool + 1] = loc
    end
    for i = #pool, 2, -1 do
        local j  = math.random(i)
        pool[i], pool[j] = pool[j], pool[i]
    end
    local chosen = {}
    for i = 1, math.min(count, #pool) do
        chosen[#chosen + 1] = pool[i]
    end
    return chosen
end

-- ══════════════════════════════════════════════════════════
--  START RUN
-- ══════════════════════════════════════════════════════════

RegisterNetEvent('oxyrun:server:requestRun', function(tierIndex)
    local src = source
    local now = os.time()

    if cooldowns[src] and now < cooldowns[src] then
        local remaining = cooldowns[src] - now
        clientNotify(src, ('On cooldown. Try again in %ds.'):format(remaining), 'error')
        return
    end

    local tier = Config.Tiers[tierIndex]
    if not tier then
        clientNotify(src, 'Invalid tier.', 'error')
        return
    end

    if activeRuns[src] then
        clientNotify(src, 'You already have an active run!', 'error')
        return
    end

    -- Carry item checks (skipped when Config.CarryItem = false)
    if Config.CarryItem then
        if hasItem(src, Config.CarryItem, 1) then
            clientNotify(src, 'You already have packages on you!', 'error')
            return
        end

        local given = exports.ox_inventory:AddItem(src, Config.CarryItem, tier.packages)
        if not given then
            clientNotify(src, 'Not enough inventory space for packages.', 'error')
            return
        end
    end

    local drops = pickDrops(tier.packages)

    activeRuns[src] = {
        tierIndex = tierIndex,
        tier      = tier,
        drops     = drops,
        delivered = 0,
        -- No pendingCash: rewards are given immediately on each delivery
    }

    log(('Player %s started tier %d [%s] with %d drops.'):format(
        getIdentifier(src), tierIndex, tier.label, #drops))

    sendPhoneMessage(src, ('Oxy Run: deliver %d package(s) within %ds. Vehicle is waiting.'):format(
        tier.packages, tier.timeLimit))

    -- Client: spawn vehicle + begin delivery phase
    TriggerClientEvent('oxyrun:client:startRun', src, tierIndex, drops)
end)

-- ══════════════════════════════════════════════════════════
--  PACKAGE DELIVERED
-- ══════════════════════════════════════════════════════════

RegisterNetEvent('oxyrun:server:packageDelivered', function(dropIndex)
    local src = source
    local run = activeRuns[src]
    if not run then return end

    if Config.CarryItem then
        if not hasItem(src, Config.CarryItem, 1) then
            clientNotify(src, 'You don\'t have the package!', 'error')
            return
        end
        removeItem(src, Config.CarryItem, 1)
    end

    run.delivered = run.delivered + 1

    -- Pay reward immediately for this delivery
    local tier    = run.tier
    local reward  = tier.deliveryReward
    local cashAmt = math.random(reward.cashMin, reward.cashMax)
    giveCash(src, cashAmt, reward.cashItem)

    if tier.bonusItems then
        for _, bonus in ipairs(tier.bonusItems) do
            giveItem(src, bonus.item, bonus.count)
        end
    end

    log(('Player %s delivered drop %d/%d — paid $%d.'):format(
        getIdentifier(src), run.delivered, #run.drops, cashAmt))

    if run.delivered >= #run.drops then
        -- All packages done — notify only. Vehicle return ends the run.
        sendPhoneMessage(src, 'All packages delivered. Return the vehicle whenever you\'re ready.')
        clientNotify(src, 'All packages delivered! Return the vehicle to end the run.', 'success')
    end
end)

-- ══════════════════════════════════════════════════════════
--  VEHICLE RETURNED
-- ══════════════════════════════════════════════════════════

RegisterNetEvent('oxyrun:server:vehicleReturned', function()
    local src = source
    local run = activeRuns[src]
    if not run then return end

    local delivered = run.delivered

    cooldowns[src]  = os.time() + Config.Cooldown
    activeRuns[src] = nil

    log(('Player %s returned vehicle — run ended with %d/%d deliveries.'):format(
        getIdentifier(src), delivered, #run.drops))

    sendPhoneMessage(src, ('Vehicle returned. %d package(s) delivered. Stay low.'):format(delivered))

    -- Pass delivered count so client can show accurate summary
    TriggerClientEvent('oxyrun:client:runComplete', src, delivered)
end)

-- ══════════════════════════════════════════════════════════
--  FAIL RUN
-- ══════════════════════════════════════════════════════════

RegisterNetEvent('oxyrun:server:failRun', function()
    local src = source
    local run = activeRuns[src]
    if not run then return end

    -- Remove any packages still on the player (skipped when Config.CarryItem = false)
    if Config.CarryItem then
        local remaining = run.tier.packages - run.delivered
        if remaining > 0 then
            removeItem(src, Config.CarryItem, remaining)
        end
    end

    cooldowns[src]  = os.time() + math.floor(Config.Cooldown * (Config.FailCooldownMultiplier or 0.5))
    activeRuns[src] = nil

    log(('Player %s failed their run.'):format(getIdentifier(src)))

    sendPhoneMessage(src, 'Run failed. Packages and vehicle confiscated.')

    -- Tell client to clean up the vehicle
    TriggerClientEvent('oxyrun:client:runFailed', src)
end)

-- ══════════════════════════════════════════════════════════
--  PLAYER DISCONNECT CLEANUP
-- ══════════════════════════════════════════════════════════

AddEventHandler('playerDropped', function()
    local src = source
    local run = activeRuns[src]
    if run then
        -- Remove any undelivered packages (skipped when Config.CarryItem = false)
        if Config.CarryItem then
            local remaining = run.tier.packages - run.delivered
            if remaining > 0 then
                removeItem(src, Config.CarryItem, remaining)
            end
        end
        activeRuns[src] = nil
        -- Vehicle is a local entity on the player's client — it auto-despawns on disconnect
    end
    -- Do NOT clear cooldown on disconnect — prevents reconnect abuse
end)
