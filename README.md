# oxyrun — Standalone FiveM Oxy Run Script

A clean, fully standalone drug-delivery script for FiveM.  
No QB-Core, no ESX — just ox stack + your phone resource.

---

## Dependencies

| Resource | Required | Purpose |
|---|---|---|
| [ox_lib](https://github.com/overextended/ox_lib) | YES | Notifications, progress bar, context menus |
| [ox_inventory](https://github.com/overextended/ox_inventory) | YES | Items, rewards, inventory checks |
| [ox_target](https://github.com/overextended/ox_target) | YES | NPC interaction zone |
| Phone resource | Optional | In-game text message notifications |

---

## Installation

### 1 — Add the resource

```
resources/
└── oxyrun/   ← copy this folder here
```

### 2 — server.cfg

Add **after** ox_lib, ox_inventory, and ox_target:

```cfg
ensure ox_lib
ensure ox_inventory
ensure ox_target
ensure oxyrun
```

### 3 — ox_inventory items

Open `install/items.lua` and paste the two entries into:

```
ox_inventory / data / items.lua
```

inside the main item table. Then restart ox_inventory (or the server).

### 4 — Configure your phone (optional)

Open `shared/config.lua` and set `Config.Phone.resource` to match your phone:

| Value | Phone resource |
|---|---|
| `'teamsgg'` | TeamSGG Phone |
| `'lb-phone'` | lb-phone |
| `'gksphone'` | GKS Phone |
| `'qs-smartphone'` | QS Smartphone |
| `'custom'` | Any other phone (set `customEvent` too) |
| `false` | Disable phone messages entirely |

---

## How It Works

```
Player approaches NPC
        ↓
ox_target prompt: "Start Oxy Run"
        ↓
ox_lib context menu → pick tier (Small / Medium / Large)
        ↓
Server validates cooldown + inventory space
        ↓
ox_inventory gives player N × oxy_package
        ↓
Phone message sent (if enabled)
        ↓
Blip + ground marker guide player to each drop
        ↓
Enter zone → ox_lib progress bar (3 s)
        ↓
ox_inventory removes 1 package
        ↓
Repeat until all drops delivered
        ↓
ox_inventory gives cash + bonus oxycontin
Phone message: "Run complete. $X paid."
```

---

## Configuration (`shared/config.lua`)

### General

| Key | Default | Description |
|---|---|---|
| `Config.Debug` | `false` | Print debug logs to server console |
| `Config.JobLabel` | `'Oxy Run'` | Title shown in all notifications |
| `Config.Cooldown` | `300` | Seconds between runs (on success) |
| `Config.FailCooldownMultiplier` | `0.5` | Fraction of cooldown applied on failure |

### Phone

```lua
Config.Phone = {
    enabled  = true,
    resource = 'teamsgg',      -- 'teamsgg' | 'lb-phone' | 'gksphone' | 'qs-smartphone' | 'custom' | false
    contact  = 'Unknown Number',
    -- Only for resource = 'custom':
    customEvent = 'your:phone:sendMessage',
}
```

### Items

```lua
Config.Items = {
    oxy_package = { label = 'Oxy Package', weight = 100, ... },
    oxycontin   = { label = 'Oxycontin',   weight = 50,  ... },
}
Config.CarryItem = 'oxy_package'  -- item given at run start
```

### Tiers

```lua
Config.Tiers = {
    [1] = {
        label     = 'Small Run',
        packages  = 3,
        timeLimit = 600,
        reward    = { cashMin = 500, cashMax = 800, cashItem = 'money' },
        bonusItems = { { item = 'oxycontin', count = 1 } },
    },
    -- add as many tiers as you like
}
```

### ox_target (NPC zone)

```lua
Config.OxTarget = {
    distance  = 2.5,
    icon      = 'fas fa-pills',
    label     = 'Start Oxy Run',
    iconColor = '#e8802a',
}
```

### NPC

```lua
Config.StartNPC = {
    model    = 'a_m_y_downtown_01',
    coords   = vector4(377.66, -1608.72, 29.29, 268.0),
    scenario = 'WORLD_HUMAN_STAND_IMPATIENT',
}
```

### Drop locations

Add / remove entries in `Config.DropLocations`. The script picks a random unique subset per run.

---

## File Structure

```
oxyrun/
├── fxmanifest.lua           — Resource manifest (dependencies declared here)
├── shared/
│   └── config.lua           — ALL configuration (general, phone, items, tiers, target, NPC, drops)
├── client/
│   └── main.lua             — NPC spawn, ox_target zone, markers, blips, delivery progress bar
├── server/
│   └── main.lua             — Run lifecycle, ox_inventory rewards, multi-phone dispatcher, cooldowns
├── install/
│   └── items.lua            — Ready-to-paste ox_inventory item definitions
└── locales/
    └── en.lua               — String reference (informational)
```

---

## Disabling the Phone

Set `Config.Phone.enabled = false` (or `Config.Phone = false`) — no other changes needed.

---

## Adding a Custom Phone

```lua
Config.Phone = {
    enabled     = true,
    resource    = 'custom',
    contact     = 'Unknown Number',
    customEvent = 'myphone:server:sendTextMessage',
    -- Optional: build your own payload table
    customPayload = function(contact, message)
        return { sender = contact, body = message, timestamp = os.time() }
    end,
}
```
