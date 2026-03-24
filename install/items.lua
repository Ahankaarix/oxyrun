--[[
    ═══════════════════════════════════════════════════════════════
    oxyrun – ox_inventory item definitions
    ═══════════════════════════════════════════════════════════════

    INSTALLATION
    ─────────────────────────────────────────────────────────────
    Copy the item table entries below into:
        ox_inventory / data / items.lua

    They must go inside the MAIN ITEMS TABLE, e.g.:

        return {
            -- ... existing items ...

            ['oxy_package'] = { ... },   ← paste here
            ['oxycontin']   = { ... },   ← paste here
        }

    After adding items, restart ox_inventory (or restart the server).
    ═══════════════════════════════════════════════════════════════
--]]

-- ── oxy_package ──────────────────────────────────────────
-- The delivery package players carry during a run.
-- "close" is false so the bag animation doesn't play when given.
['oxy_package'] = {
    label       = 'Oxy Package',
    weight      = 100,
    stack       = true,
    close       = false,
    description = 'A sealed package for delivery. Don\'t open it.',
    client      = {
        event = 'oxyrun:item:usePackage',  -- fires when player "uses" the item
    },
},

-- ── oxycontin ────────────────────────────────────────────
-- Bonus reward item given on run completion.
['oxycontin'] = {
    label       = 'Oxycontin',
    weight      = 50,
    stack       = true,
    close       = true,
    description = 'Prescription-grade painkiller. Highly valuable on the street.',
    client      = {
        -- optional usable status effects (ox_inventory feature)
        -- status = { hunger = 200000 },
        -- anim   = { dict = 'mp_player_inteat@burger', clip = 'eat_burger' },
    },
},
