local opcode = 177
local button, window, delay, page, pages

local function label(pt, en)
    local locale = modules.client_locales.getCurrentLocale()
    return locale and locale.name == 'pt' and modules.game_frstt_session.displayText(pt) or en
end

local function send(message)
    local protocol = g_game.getProtocolGame()
    if protocol and modules.game_frstt_session.isActive() then protocol:sendExtendedOpcode(opcode, message) end
end

local function request(number)
    if window then send('list|' .. number .. '|' .. window.search:getText():sub(1, 60):gsub('[|%c]', ' ')) end
end

local function receive(_, _, message)
    if not window then return end
    if message == 'result|1' or message == 'result|0' then
        if message == 'result|1' then window:hide() end
        modules.game_textmessage.displayStatusMessage(message == 'result|1'
            and label('Viagem concluída.', 'Travel completed.')
            or label('Viagem indisponível. Confira a área protegida e o combate.', 'Travel unavailable. Check protection zone and combat status.'))
        return
    end
    local lines = message:split('\n')
    local current, count = lines[1]:match('^list|(%d+)|(%d+)$')
    if not current then return end
    page, pages = tonumber(current), tonumber(count)
    window.rows:destroyChildren()
    window.counter:setText(page .. ' / ' .. pages)
    window.previous:setEnabled(page > 1)
    window.next:setEnabled(page < pages)
    for i = 2, #lines do
        local key, level, name = lines[i]:match('^([th]%d+)|(%d+)|(.+)$')
        if key then
            local row = g_ui.createWidget('Button', window.rows)
            row:setHeight(25)
            row:setText('Lv. ' .. level .. '  |  ' .. modules.game_frstt_session.displayText(name))
            row.onClick = function() send('go|' .. key) end
        end
    end
end

local function toggle()
    if window and window:isVisible() then window:hide() return end
    if not window then
        window = g_ui.loadUI('travel')
        window:setText(label('Viagens e Hunts', 'Travel and Hunts'))
        window.search.onTextChange = function()
            if delay then removeEvent(delay) end
            delay = scheduleEvent(function() delay = nil request(1) end, 250)
        end
        window.previous.onClick = function() if page and page > 1 then request(page - 1) end end
        window.next.onClick = function() if page and page < pages then request(page + 1) end end
    end
    window:show()
    window:raise()
    window:focus()
    request(1)
end

function startTravel()
    if button then return end
    button = g_ui.createWidget('Button', modules.game_interface.getMapPanel())
    button:setText(label('Viagens', 'Travel'))
    button:setSize({width = 65, height = 23})
    button:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    button:addAnchor(AnchorTop, 'parent', AnchorTop)
    button:setMarginLeft(8)
    button:setMarginTop(32)
    button.onClick = toggle
end

function stopTravel()
    if delay then removeEvent(delay) delay = nil end
    if window then window:destroy() window = nil end
    if button then button:destroy() button = nil end
    page, pages = nil, nil
end

function initTravel()
    ProtocolGame.registerExtendedOpcode(opcode, receive)
end

function terminateTravel()
    stopTravel()
    ProtocolGame.unregisterExtendedOpcode(opcode)
end
