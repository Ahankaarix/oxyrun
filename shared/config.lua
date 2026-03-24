Config = {}

-- ══════════════════════════════════════════════════════════
--  GENERAL
-- ══════════════════════════════════════════════════════════

Config.Debug    = false          -- print server logs to console
Config.JobLabel = 'Oxy Run'      -- title shown in notifications

-- Cooldown after completing a run (seconds)
Config.Cooldown = 300

-- Cooldown multiplier applied on run failure (0.5 = 50% of normal cooldown)
Config.FailCooldownMultiplier = 0.5

-- ══════════════════════════════════════════════════════════
--  PHONE  (standalone – pick your phone resource below)
-- ══════════════════════════════════════════════════════════
--
--  Supported presets:
--
--    'yseries'       → Y-Series by TeamSGG  ★ RECOMMENDED
--                      Uses exports.yseries:SendNotification(...)  with the player's source ID.
--                      No phone number lookup needed — works out of the box.
--                      Ref: https://docs.teamsgg.dev/paid-scripts/phone/exports/server-side/notifications
--
--    'yseries-sms'   → Y-Series real SMS (needs phone numbers)
--                      Uses exports.yseries:SendMessageTo(fromNumber, toNumber, message)
--                      Set yseriesOptions.senderNumber = your job phone number
--                      Set yseriesOptions.getPlayerNumber = function(src) ... end
--                      Ref: https://docs.teamsgg.dev/paid-scripts/phone/exports/server-side/messages
--
--    'yseries-event' → Y-Series legacy event bridge (most servers won't need this)
--    'teamsgg'       → Old TeamSGG Phone  — teamsphone:sendMessage
--    'lb-phone'      → lb-phone           — lb-phone:server:sendMessage
--    'gksphone'      → GKS Phone          — gksphone:newMessage
--    'qs-smartphone' → QS Smartphone      — qs-smartphone:server:sendMessage
--    'custom'        → use Config.Phone.customEvent + Config.Phone.customPayload
--    false           → phone disabled entirely
--
Config.Phone = {
    enabled  = true,
    resource = 'yseries',        -- ← 'yseries' works for Y-Series with no extra config
    contact  = 'Unknown Number', -- sender name / notification title

    -- ── Y-Series options ───────────────────────────────────────────────────────
    yseriesOptions = {
        -- Used by 'yseries' and 'yseries-sms'
        notifApp     = 'messages',  -- Y-Series app name shown on the notification
        notifTimeout = 6000,        -- how long the notification stays (ms)

        -- Only needed for 'yseries-sms' preset:
        senderNumber    = '0000000',   -- the "job" phone number messages appear to come from
        -- getPlayerNumber = function(src)
        --     return exports.yseries:GetPlayerPhoneNumber(src)  -- replace with your framework's call
        -- end,

        -- Only needed for 'yseries-event' preset:
        eventName = 'yseries:client:sendMessage',
    },

    -- ── Custom phone fallback ──────────────────────────────────────────────────
    -- Only used when resource = 'custom'
    customEvent = 'your:phone:sendMessage',
    -- customPayload = function(contact, message) return { ... } end,
}

-- ══════════════════════════════════════════════════════════
--  OX_INVENTORY  –  Items
-- ══════════════════════════════════════════════════════════

Config.Items = {
    oxy_package = {
        label       = 'Oxy Package',
        weight      = 100,
        stack       = true,
        close       = false,
        description = 'A sealed package for delivery. Don\'t open it.',
        client      = { event = 'oxyrun:item:usePackage' },
    },
    oxycontin = {
        label       = 'Oxycontin',
        weight      = 50,
        stack       = true,
        close       = true,
        description = 'Prescription-grade painkiller. Highly valuable on the street.',
        client      = { status = { hunger = 200000 } },
    },
}

-- Item given to the player at run start and removed on delivery/fail.
-- Set to false to disable carry-item tracking entirely (no inventory item required).
Config.CarryItem = false

-- ══════════════════════════════════════════════════════════
--  RUN VEHICLE
-- ══════════════════════════════════════════════════════════

Config.Vehicle = {
    -- Vehicle model spawned for the player at job start
    model = 'burrito3',

    -- Where the vehicle spawns (vector4: x, y, z, heading)
    -- Default: just beside the NPC at La Mesa
    spawnCoords = vector4(380.08, -1607.58, 29.29, 88.0),

    -- Where the player must drive the vehicle back after all packages are delivered
    -- Can be the same as spawnCoords, or a separate garage/depot location
    returnCoords = vector3(380.08, -1607.58, 29.29),

    -- Distance in metres to trigger the vehicle-return zone
    returnDist = 8.0,

    -- How long the "parking" progress bar takes (milliseconds)
    returnProgressMs = 4000,

    -- Blip shown on the minimap for the return location
    blip = {
        sprite = 225,  -- van icon
        color  = 3,    -- blue
        scale  = 0.85,
        label  = 'Return Vehicle',
    },

    -- Ground marker drawn at the return location
    marker = {
        type      = 1,
        size      = vec3(5.0, 5.0, 1.0),
        color     = { r = 30, g = 144, b = 255, a = 160 },
        bobUpDown = false,
        rotate    = false,
        drawDist  = 40.0,
    },
}

-- ══════════════════════════════════════════════════════════
--  START NPC  –  ox_target interaction settings
-- ══════════════════════════════════════════════════════════

Config.OxTarget = {
    distance  = 2.5,
    icon      = 'fas fa-pills',
    label     = 'Start Oxy Run',
    iconColor = '#e8802a',
}

-- ══════════════════════════════════════════════════════════
--  DELIVERY PEDS  –  one spawns at each active drop point
-- ══════════════════════════════════════════════════════════
--
--  One ped is alive at a time (the current drop).
--  It is removed and the next one spawned after each delivery.
--
Config.DeliveryPed = {
    -- Ped model to use at drop points
    -- Any valid GTA ped model name works:
    --   'a_m_y_business_01'  'csb_drug_posessor'  'g_m_y_lost_01' etc.
    model    = 'csb_drug_posessor',

    -- Idle animation while waiting for the player
    scenario = 'WORLD_HUMAN_STAND_IMPATIENT',

    -- Heading the ped faces (degrees). 0 = north, 90 = west, 180 = south, 270 = east
    -- Set per-drop by overriding in Config.DropLocations if you want (optional)
    heading  = 0.0,

    -- ox_target interaction shown on the delivery ped
    target = {
        icon      = 'fas fa-box-open',
        label     = 'Hand Over Package',
        iconColor = '#e8802a',
        distance  = 2.5,
    },
}

-- ══════════════════════════════════════════════════════════
--  TIERS
-- ══════════════════════════════════════════════════════════

-- NOTE: deliveryReward is paid immediately on EACH delivery to the ped.
--       bonusItems are also given immediately per delivery.
--       Returning the vehicle simply ends the run — no extra reward at return.
Config.Tiers = {
    [1] = {
        label     = 'Small Run',
        packages  = 3,
        timeLimit = 600,
        deliveryReward = {
            cashMin  = 200,   -- paid per delivery  (3 drops = $600–$750 total)
            cashMax  = 250,
            cashItem = 'money',
        },
        bonusItems = {
            { item = 'oxycontin', count = 1 },  -- per delivery
        },
    },
    [2] = {
        label     = 'Medium Run',
        packages  = 5,
        timeLimit = 900,
        deliveryReward = {
            cashMin  = 220,   -- paid per delivery  (5 drops = $1100–$1500 total)
            cashMax  = 300,
            cashItem = 'money',
        },
        bonusItems = {
            { item = 'oxycontin', count = 2 },  -- per delivery
        },
    },
    [3] = {
        label     = 'Large Run',
        packages  = 8,
        timeLimit = 1200,
        deliveryReward = {
            cashMin  = 280,   -- paid per delivery  (8 drops = $2240–$3200 total)
            cashMax  = 400,
            cashItem = 'money',
        },
        bonusItems = {
            { item = 'oxycontin', count = 3 },  -- per delivery
        },
    },
}

-- ══════════════════════════════════════════════════════════
--  START NPC
-- ══════════════════════════════════════════════════════════

Config.StartNPC = {
    model    = 'a_m_y_downtown_01',
    coords   = vector4(377.66, -1608.72, 29.29, 268.0),
    scenario = 'WORLD_HUMAN_STAND_IMPATIENT',
}

-- ══════════════════════════════════════════════════════════
--  DROP LOCATIONS  (random subset picked each run)
-- ══════════════════════════════════════════════════════════

Config.DropLocations = {
    { label = 'Vespucci Beach',  coords = vector3(-1207.52, -1565.17, 4.38)   },
    { label = 'Sandy Shores',    coords = vector3(1853.97,  3687.01,  34.27)  },
    { label = 'Paleto Bay',      coords = vector3(-237.58,  6330.23,  31.45)  },
    { label = 'Rockford Hills',  coords = vector3(-752.06,  182.01,   72.21)  },
    { label = 'Del Perro',       coords = vector3(-1508.51, -397.55,  40.16)  },
    { label = 'Davis',           coords = vector3(108.07,   -1951.47, 20.79)  },
    { label = 'La Puerta',       coords = vector3(-601.72,  -2374.06, 6.00)   },
    { label = 'East LS',         coords = vector3(1393.23,  -583.32,  73.85)  },
    { label = 'Vinewood Hills',  coords = vector3(318.18,   179.14,   104.38) },
    { label = 'Mirror Park',     coords = vector3(1069.14,  -780.28,  57.99)  },
    { label = 'Strawberry',      coords = vector3(-295.42,  -1257.68, 31.35)  },
    { label = 'Little Seoul',    coords = vector3(-707.01,  -919.89,  19.22)  },
}

-- ══════════════════════════════════════════════════════════
--  MAP BLIP  (delivery drop blip)
-- ══════════════════════════════════════════════════════════

Config.Blip = {
    sprite = 1,
    color  = 1,
    scale  = 0.85,
    label  = 'Oxy Drop Point',
}

-- ══════════════════════════════════════════════════════════
--  DELIVERY MARKER
-- ══════════════════════════════════════════════════════════

Config.Marker = {
    type      = 1,
    size      = vec3(1.5, 1.5, 1.0),
    color     = { r = 255, g = 165, b = 0, a = 160 },
    bobUpDown = false,
    rotate    = false,
    drawDist  = 30.0,
}

-- Distance from drop coords to trigger delivery
Config.DeliveryDistance = 3.0

-- Progress bar duration for dropping a package (ms)
Config.DeliveryProgressMs = 3000
