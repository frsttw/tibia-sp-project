local window, batch, refreshEvent
local openCorpse
local maxContainers = 16
local corpses

local function label(pt, en)
    local locale = modules.client_locales.getCurrentLocale()
    return locale and locale.name == 'pt' and modules.game_frstt_session.displayText(pt) or en
end

local function corpseItems(tile)
    local found = {}
    if not tile then return found end
    if not corpses then
        corpses = {}
        local path = '/data/frstt-sp-corpses.json'
        if g_resources.fileExists(path) then
            for _, id in ipairs(json.decode(g_resources.readFileContents(path))) do corpses[id] = true end
        end
    end
    local items = tile:getItems()
    for index = #items, 1, -1 do
        local item = items[index]
        if item:isContainer() and (corpses[item:getId()] or item:isLyingCorpse()) then
            found[#found + 1] = item
        end
    end
    return found
end

local function adjacent(a, b)
    return a and b and a.z == b.z and math.max(math.abs(a.x - b.x), math.abs(a.y - b.y)) <= 1
end

local function drawLoot()
    refreshEvent = nil
    if not batch or not window:isVisible() then return end
    local offset = window.items:getVirtualOffset()
    local layout = window.items:getLayout()
    layout:disableUpdates()
    window.items:destroyChildren()
    local bodyCount, stacks = 0, 0
    for _, container in ipairs(batch.opened) do
        if container.nearbyLoot then
            bodyCount = bodyCount + 1
            for _, item in ipairs(container:getItems()) do
                stacks = stacks + 1
                local slot = g_ui.createWidget('Item', window.items)
                slot:setItem(item)
                slot:setTooltip(modules.game_frstt_session.displayText(g_things.getThingType(item:getId(), ThingCategoryItem):getName()))
                slot.onMouseRelease = function(widget, position, button)
                    if button ~= MouseRightButton or not widget:containsPoint(position) then return end
                    g_game.move(item, {x = 65535, y = 0, z = 0}, math.max(1, item:getCount()))
                    return true
                end
            end
        end
    end
    layout:enableUpdates()
    layout:update()
    window.items:setVirtualOffset(offset)
    if batch.next or batch.pending then
        window.summary:setText(label('Abrindo corpos próximos…', 'Opening nearby corpses…'))
    else
        window.summary:setText(string.format(label('%d corpos abertos  |  %d espaços com itens', '%d open corpses  |  %d occupied slots'), bodyCount, stacks))
    end
end

function updateNearbyLoot(container)
    if not batch or not container.nearbyLoot or refreshEvent then return end
    refreshEvent = scheduleEvent(drawLoot, 50)
end

function closeNearbyLoot()
    if refreshEvent then removeEvent(refreshEvent) refreshEvent = nil end
    if batch then
        if batch.next then removeEvent(batch.next) batch.next = nil end
        batch.closing = g_game.isOnline() and batch.pending ~= nil
        for _, container in ipairs(batch.opened) do
            if container.nearbyLoot and g_game.isOnline() then g_game.close(container) end
        end
        batch.opened = {}
        if not batch.closing then
            if batch.pending then removeEvent(batch.pending.timeout) end
            batch = nil
        end
    end
    if window then window:hide() end
end

local function nextCorpse(delay)
    batch.next = scheduleEvent(function()
        batch.next = nil
        openCorpse()
    end, delay)
end

openCorpse = function()
    local player = g_game.getLocalPlayer()
    if not player or player:isDead() then closeNearbyLoot() return end
    local occupied = 0
    for _ in pairs(g_game.getContainers()) do occupied = occupied + 1 end
    while batch.index <= #batch.items and occupied < maxContainers do
        local corpse = batch.items[batch.index]
        batch.index = batch.index + 1
        if adjacent(corpse:getPosition(), player:getPosition()) then
            local id = g_game.open(corpse)
            if id >= 0 then
                batch.pending = {slot = id, item = corpse:getId(), timeout = scheduleEvent(function()
                    batch.pending = nil
                    if batch.closing then batch = nil else openCorpse() end
                end, 850)}
                return
            end
        end
    end
    drawLoot()
    if occupied >= maxContainers and batch.index <= #batch.items then
        window.summary:setText(label('Feche outras bolsas para abrir mais corpos.', 'Close other backpacks to open more corpses.'))
    end
end

function attachNearbyLoot(container, previous)
    if not batch then return false end
    local pending = batch.pending
    if previous and previous.nearbyLoot then
        previous.nearbyLoot = nil
    elseif pending and pending.slot == container:getId() and pending.item == container:getContainerItem():getId() then
        removeEvent(pending.timeout)
        if batch.closing then
            g_game.close(container)
            batch = nil
            return true
        end
        batch.pending = nil
        nextCorpse(240)
    else
        return false
    end
    container.nearbyLoot = true
    batch.opened[#batch.opened + 1] = container
    updateNearbyLoot(container)
    return true
end

function detachNearbyLoot(container)
    if not container.nearbyLoot then return end
    updateNearbyLoot(container)
    container.nearbyLoot = nil
end

function openNearbyCorpse(tile, requireCorpse)
    local player = g_game.getLocalPlayer()
    local origin = player and player:getPosition()
    if not origin then return false end
    local pointed = tile and adjacent(tile:getPosition(), origin) and tile
    local items = corpseItems(pointed)
    if requireCorpse and #items == 0 then return false end
    for dy = -1, 1 do
        for dx = -1, 1 do
            local neighbor = g_map.getTile({x = origin.x + dx, y = origin.y + dy, z = origin.z})
            if neighbor ~= pointed then table.insertall(items, corpseItems(neighbor)) end
        end
    end
    if #items == 0 then return false end
    if batch then
        window:raise()
        return true
    end
    if not window then
        window = g_ui.createWidget('NearbyLootWindow', modules.game_interface.getRootPanel())
        window.onMousePress = function() return true end
        window.onMouseRelease = window.onMousePress
        window.onEscape = closeNearbyLoot
        window.close.onClick = closeNearbyLoot
    end
    window:setText(label('Loot próximo', 'Nearby loot'))
    window.hint:setText(label('Arraste ou clique com o botão direito para pegar.', 'Drag or right-click an item to pick it up.'))
    window.close:setText(label('Fechar', 'Close'))
    batch = {items = items, index = 1, opened = {}}
    window:show()
    window:raise()
    window:focus()
    nextCorpse(0)
    drawLoot()
    return true
end

function initNearbyLoot()
    g_ui.importStyle('nearby_loot')
end

function terminateNearbyLoot()
    closeNearbyLoot()
    if window then window:destroy() window = nil end
end
