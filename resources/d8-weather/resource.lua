-- d8-weather: standalone weather, atmosphere, natural disasters, survival exposure & wind turbines
-- for 7 Days to Die 3.5 on Day8Core (0.7.263+).
name 'd8-weather'
version '0.1.19'
author 'Steel Hull Studio'
description 'Server-authoritative weather, atmosphere, natural disasters, survival exposure and dynamic wind turbines for 7 Days to Die 3.5'
min_core_version '0.7.263'
game_version '3.5'

config 'config.lua'
ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/pace.js',
    'html/app.js',
    'audio/snow_thin_1.ogg',
    'audio/snow_thin_2.ogg',
    'audio/snow_thin_3.ogg',
    'audio/snow_thin_4.ogg',
    'audio/snow_thin_5.ogg',
    'audio/snow_thin_6.ogg',
    'audio/snow_thin_7.ogg',
    'audio/snow_thin_8.ogg',
    'audio/snow_deep_1.ogg',
    'audio/snow_deep_2.ogg',
    'audio/snow_deep_3.ogg',
    'audio/snow_deep_4.ogg',
    'audio/snow_deep_5.ogg',
    'audio/snow_deep_6.ogg',
    'audio/snow_deep_7.ogg',
    'audio/snow_deep_8.ogg',
    'audio/snow_deep_9.ogg',
    'audio/snow_deep_10.ogg',
    'audio/snow_deep_11.ogg',
    'audio/snow_deep_12.ogg',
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
