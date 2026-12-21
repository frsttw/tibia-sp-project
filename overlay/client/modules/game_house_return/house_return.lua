local button

local function goHome()
    if not modules.game_frstt_session.isActive() then return end
    modules.game_local_houses.showOwned()
end

local function online()
    if button then button:setVisible(true) end
end

local function offline()
    if button then button:setVisible(false) end
end

function init()
    button = modules.client_topmenu.addRightGameToggleButton(
        "houseReturn", tr('Return home'), "/game_cyclopedia/images/icon-map-house", goHome, true)
    button:setVisible(modules.game_frstt_session.isActive())
    modules.game_frstt_session.watch(online)
    connect(g_game, {onGameEnd = offline})
end

function terminate()
    modules.game_frstt_session.unwatch(online)
    disconnect(g_game, {onGameEnd = offline})
    if button then button:destroy() button = nil end
end
