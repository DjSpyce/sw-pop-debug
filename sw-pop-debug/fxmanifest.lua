fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'sw-pop-debug'
author 'SpyceWorldRP'
description 'Hard-enforced population controller + debugger (client/server)'
version '1.2.2'

client_scripts {
    'client/pop_debug_client.lua',
}

server_scripts {
    'server/pop_debug_server.lua',
}

-- Start this resource as late as possible so its per-frame writes win:
--   ensure sw-pop-debug   (place at bottom of your start order)
