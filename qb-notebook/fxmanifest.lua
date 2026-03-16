fx_version 'cerulean'
game 'gta5'

lua54 'yes'

author 'Codex'
description 'QBCore notebook item with persistent notes and transferable ownership'
version '1.0.1'

dependencies {
    'qb-core',
    'qb-inventory',
    'oxmysql'
}

shared_scripts {
    'config.lua'
}

client_scripts {
    'client/main.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua'
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js'
}
