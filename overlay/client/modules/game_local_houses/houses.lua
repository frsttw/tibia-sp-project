local opcode = 174
local window, button, confirmation, selected
local pendingList, pendingBuy, purchaseId
local listId, page, pages = 0, 1, 1
local citiesLoaded
local canPurchase = false

local messages = {
    ok = 'House purchased', occupied = 'This house is occupied', balance = 'Insufficient bank balance',
    vocation = 'Choose a vocation before buying a house', premium = 'Premium account required',
    bid = 'This account already has an active offer', requirements = 'House purchase requirements not met',
    invalid = 'Invalid house or amount', busy = 'Wait a moment before buying another house',
    server = 'Could not complete the purchase', home = 'You returned home',
    combat = 'Wait until combat ends to return home',
    destination = 'The house entrance is unavailable',
    owner = 'This house no longer belongs to this character'
}
local statuses = {free = 'Available', mine = 'Mine', occupied = 'Occupied'}

local function send(data)
    local protocol = g_game.getProtocolGame()
    if not protocol then return false end
    protocol:sendExtendedOpcode(opcode, table.concat(data, '|'))
    return true
end

local function selection(house)
    selected = house
    window.selection:setText(house and modules.game_frstt_session.displayText(tr('%s | Rent %s gp | %s sqm',
        house.name, comma_value(house.rent), house.size)) or tr('Select a house'))
    local owned = house and house.state == 'mine'
    window.buy:setText(tr(owned and 'Go to house' or 'Buy'))
    window.buy:setEnabled(house ~= nil and (owned or (canPurchase and house.state == 'free')) and not purchaseId and not confirmation)
    window.offer:setEnabled(canPurchase and not owned)
end

local function requestPage(number)
    if pendingList then removeEvent(pendingList) end
    listId = listId + 1
    selection(nil)
    window.previous:setEnabled(false)
    window.nextPage:setEnabled(false)
    pendingList = scheduleEvent(function()
        pendingList = nil
        if not window:isVisible() then return end
        send({'list', listId, number, window.town:getCurrentOption().data,
            window.statusFilter:getCurrentOption().data, window.search:getText()})
    end, 200)
end

local function closeConfirmation()
    if not confirmation then return end
    local current = confirmation
    confirmation = nil
    current:unlock()
    current:destroy()
end

function hide()
    if not window then return end
    closeConfirmation()
    window:hide()
end

local function buy()
    local house = selected
    if house and house.state == 'mine' then
        send({'travel', house.id})
        return
    end
    if confirmation or purchaseId or not house or house.state ~= 'free' then return end
    local value = tonumber(window.offer:getText())
    if not value or value < 1 or value > 2000000000 or value ~= math.floor(value) then
        window.notice:setText(tr(messages.invalid))
        return
    end
    local function cancel()
        closeConfirmation()
        selection(selected)
    end
    local function confirm()
        if not confirmation then return end
        closeConfirmation()
        listId = listId + 1
        purchaseId = listId
        selection(nil)
        window.notice:setText(tr('Processing purchase...'))
        send({'buy', purchaseId, house.id, value})
        pendingBuy = scheduleEvent(function()
            pendingBuy, purchaseId = nil, nil
            if window:isVisible() then
                window.notice:setText(tr('Purchase response timed out. Check your houses.'))
                requestPage(page)
            end
        end, 8000)
    end
    window.buy:setEnabled(false)
    confirmation = displayGeneralBox(tr('Confirm purchase'), modules.game_frstt_session.displayText(tr(
        'Buy %s for %s gp plus %s gp rent?', house.name, comma_value(value), comma_value(house.rent))),
        {{text = tr('Cancel'), callback = cancel}, {text = tr('Buy'), callback = confirm}}, confirm, cancel)
    confirmation:lock()
    confirmation:focus()
end

local function receive(protocol, code, buffer)
    if not window then return end
    local lines = buffer:split('\n')
    local header = lines[1]:split('|')
    local replyId = tonumber(header[2])
    if header[1] == 'travel' and window:isVisible() then
        if header[2] == 'home' then hide() else window.notice:setText(tr(messages[header[2]] or messages.destination)) end
        return
    end
    if header[1] == 'result' and purchaseId and replyId == purchaseId then
        removeEvent(pendingBuy)
        pendingBuy, purchaseId = nil, nil
        window.notice:setText(tr(messages[header[3]] or messages.server))
        if window:isVisible() then requestPage(page) end
        return
    end
    if header[1] ~= 'list' or replyId ~= listId or not window:isVisible() then return end
    page, pages = tonumber(header[3]), tonumber(header[4])
    canPurchase = header[6] == 'buy'
    selection(nil)
    if tonumber(header[5]) == 0 and window.statusFilter:getCurrentOption().data == 'mine' then
        window.notice:setText(tr('This character has no houses matching the filter'))
    end
    window.pageLabel:setText(tr('Page %s / %s | %s houses', page, pages, header[5]))
    window.previous:setEnabled(page > 1)
    window.nextPage:setEnabled(page < pages)
    window.rows:destroyChildren()
    window.rowsScroll:setValue(0)
    for index = 2, #lines do
        local fields = lines[index]:split('|')
        if fields[1] == 'town' and not citiesLoaded then
            window.town:addOption(modules.game_frstt_session.displayText(fields[3]), tonumber(fields[2]))
        elseif fields[1] == 'house' then
            local house = {id = tonumber(fields[2]), name = fields[3], town = fields[4],
                rent = tonumber(fields[5]), size = tonumber(fields[6]), state = fields[7]}
            local row = g_ui.createWidget('LocalHouseRow', window.rows)
            row:setText(modules.game_frstt_session.displayText(house.town .. '  -  ' .. house.name .. '  [' .. tr(statuses[house.state]) .. ']'))
            row:setTooltip(modules.game_frstt_session.displayText(tr('%s | Rent %s gp | %s sqm', house.name, comma_value(house.rent), house.size)))
            row.onClick = function()
                if window.selectedRow and not window.selectedRow:isDestroyed() then window.selectedRow:setOn(false) end
                window.selectedRow = row
                row:setOn(true)
                selection(house)
            end
        end
    end
    citiesLoaded = true
end

local function show()
    if not modules.game_frstt_session.isActive() then return end
    if not window then
        window = g_ui.displayUI('houses')
        window.close.onClick = hide
        window.buy.onClick = buy
        window.previous.onClick = function() requestPage(page - 1) end
        window.nextPage.onClick = function() requestPage(page + 1) end
        window.town:addOption(tr('All cities'), 0, true)
        window.statusFilter:addOption(tr('Available'), 'free', true)
        window.statusFilter:addOption(tr('All houses'), 'all', true)
        window.statusFilter:addOption(tr('Mine'), 'mine', true)
        window.statusFilter:addOption(tr('Occupied'), 'occupied', true)
        local function filterChanged() requestPage(1) end
        window.search.onTextChange = filterChanged
        window.town.onOptionChange = filterChanged
        window.statusFilter.onOptionChange = filterChanged
    end
    window:show()
    window:raise()
    window:focus()
    window.notice:setText('')
    requestPage(1)
end

function showOwned()
    if not modules.game_frstt_session.isActive() then return end
    show()
    window.town:setCurrentOptionByData(0)
    window.search:setText('')
    window.statusFilter:setCurrentOptionByData('mine')
    window.notice:setText(tr('Select a property to return to its entrance'))
end

local function offline()
    if pendingList then removeEvent(pendingList) pendingList = nil end
    if pendingBuy then removeEvent(pendingBuy) pendingBuy = nil end
    closeConfirmation()
    if window then window:destroy() window = nil end
    selected, purchaseId, citiesLoaded = nil, nil, nil
    if button then button:hide() end
end

local function online()
    if button then button:show() end
end

function init()
    button = modules.client_topmenu.addRightGameToggleButton(
        'localHouses', tr('Local houses'), '/game_cyclopedia/images/icon-map-house', show, true)
    button:setVisible(modules.game_frstt_session.isActive())
    ProtocolGame.registerExtendedOpcode(opcode, receive)
    modules.game_frstt_session.watch(online)
    connect(g_game, {onGameEnd = offline})
end

function terminate()
    modules.game_frstt_session.unwatch(online)
    disconnect(g_game, {onGameEnd = offline})
    ProtocolGame.unregisterExtendedOpcode(opcode, receive)
    offline()
    if button then button:destroy() button = nil end
end
