local opcode = 179
local active, retry, attempts
local listeners = {}
local punctuation = {
    ['‘'] = '\145', ['’'] = '\146', ['“'] = '\147', ['”'] = '\148',
    ['•'] = '\149', ['–'] = '\150', ['—'] = '\151', ['…'] = '\133'
}

function displayText(value)
    value = value:gsub('\226\128[\128-\191]', punctuation)
    return (value:gsub('[\194\195][\128-\191]', function(pair)
        local first, second = pair:byte(1, 2)
        return string.char((first - 194) * 64 + second)
    end))
end

function isActive()
    return active == true and g_game.isOnline()
end

function watch(callback)
    listeners[callback] = true
    if isActive() then callback() end
end

function unwatch(callback)
    listeners[callback] = nil
end

local function stopRetry()
    if retry then removeEvent(retry) retry = nil end
end

local function request()
    retry = nil
    if not g_game.isOnline() or g_game.isOfficialTibia() or active then return end
    local protocol = g_game.getProtocolGame()
    local locale = modules.client_locales.getCurrentLocale()
    if protocol then
        protocol:sendExtendedOpcode(opcode, locale and locale.name == 'pt' and 'hello:pt' or 'hello:en')
    end
    attempts = attempts + 1
    if attempts < 8 then retry = scheduleEvent(request, 500) end
end

local function online()
    attempts = 0
    retry = scheduleEvent(request, 200)
end

local function offline()
    stopRetry()
    active = false
end

local function receive(_, _, message)
    if active or message ~= 'frstt-sp:1' or not g_game.isOnline() or g_game.isOfficialTibia() then return end
    active = true
    stopRetry()
    for callback in pairs(listeners) do callback() end
end

function init()
    ProtocolGame.registerExtendedOpcode(opcode, receive)
    connect(g_game, {onGameStart = online, onGameEnd = offline})
    if g_game.isOnline() then online() end
end

function terminate()
    offline()
    disconnect(g_game, {onGameStart = online, onGameEnd = offline})
    ProtocolGame.unregisterExtendedOpcode(opcode)
    listeners = {}
end
