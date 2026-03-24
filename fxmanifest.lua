fx_version 'cerulean'
game 'gta5'

name        'oxyrun'
description 'Standalone Oxy Run – ox_inventory, ox_lib, ox_target, multi-phone'
version     '1.1.0'
author      'Custom'

-- ── Required dependencies ────────────────────────────────
-- Ensure these are started BEFORE oxyrun in server.cfg
dependencies {
    'ox_lib',
    'ox_inventory',
    'ox_target',
}

-- Shared (client + server)
shared_scripts {
    '@ox_lib/init.lua',
    'shared/config.lua',
}

-- Client only
client_scripts {
    'client/main.lua',
}

-- Server only
server_scripts {
    'server/main.lua',
}

lua54 'yes'
