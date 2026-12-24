-- d8-weather: standalone weather, atmosphere, natural disasters, survival exposure & wind turbines
-- for 7 Days to Die 3.5 on Day8Core (0.7.154+).
name 'd8-weather'
version '0.1.15'
author 'Steel Hull Studio'
description 'Server-authoritative weather, atmosphere, natural disasters, survival exposure and dynamic wind turbines for 7 Days to Die 3.5'
min_core_version '0.7.154'
game_version '3.5'

config 'config.lua'
ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/pace.js',
    'html/app.js',
    'audio/snow_step_1.ogg',
    'audio/snow_step_2.ogg',
    'audio/snow_step_3.ogg',
    'audio/snow_step_4.ogg',
}

content_scripts {
    'content/*.lua',
}

shared_scripts {
    'shared/*.lua',
}

server_scripts {
    'server/main.lua',
    'server/economy.lua',
    'server/atmosphere.lua',
    'server/events.lua',
    'server/autodisasters.lua',
    'server/survival.lua',
    'server/turbines.lua',
    'server/commands.lua',
    'server/christmas.lua',
}

client_scripts {
    'client/effects.lua',
    'client/snowcover.lua',
    'client/winter.lua',
    'client/warmth.lua',
    'client/main.lua',
}
