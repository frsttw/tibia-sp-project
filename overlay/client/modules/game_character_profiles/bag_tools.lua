local bagOpcode = 178
local pageSize = 7
local toolbar, editor, request
local quickLoot, rules, overrides
local page, tab, updatingFields, dirty
local bagConfig, routeDraft, pendingSave, saveDraft
local pendingLoot, lootEvent, lastNotice = {}, nil, 0
local tabs = { 'accepted', 'all', 'overrides', 'destinations' }
local routeCategories = {
    {'gold', 'Moedas e barras', 'Coins and ingots'},
    {'supplies', 'Poções', 'Potions'},
    {'runes', 'Runas', 'Runes'},
    {'tools', 'Ferramentas', 'Tools'},
    {'valuables', 'Tokens e gemas', 'Tokens and gems'},
    {'materials', 'Materiais de hunt', 'Hunt materials'},
    {'equipment', 'Equipamentos', 'Equipment'},
    {'other', 'Outros itens', 'Other items'}
}

local groups = {
    { 'coins', 'Moedas e barras de ouro', 'Coins and gold ingots' },
    { 'supplies', 'Poções e runas de hunt', 'Hunt potions and runes' },
    { 'valuables', 'Tokens, gemas e recompensas', 'Tokens, gems and rewards' },
    { 'materials', 'Materiais de imbuement e endgame', 'Imbuement and endgame materials' },
    { 'price', 'Valor de venda a NPC', 'NPC sale value' }
}

local function label(pt, en)
    local locale = modules.client_locales.getCurrentLocale()
    return locale and locale.name == 'pt' and modules.game_frstt_session.displayText(pt) or en
end

local function send(message)
    local protocol = g_game.getProtocolGame()
    if protocol then protocol:sendExtendedOpcode(bagOpcode, message) end
end

local function renderRoutes()
    editor.routeList:destroyChildren()
    if not bagConfig then return end
    updatingFields = true
    for _, category in ipairs(routeCategories) do
        local key = category[1]
        local row = g_ui.createWidget('BagRouteRow', editor.routeList)
        row.name:setText(label(category[2], category[3]))
        row.bag:addOption(label('Sem destino', 'No destination'), '0')
        local selected = routeDraft[key] or '0'
        local found = selected == '0'
        for _, bag in ipairs(bagConfig.bags) do
            row.bag:addOption(string.format('%s  %s  (%s/%s)', bag.path, modules.game_frstt_session.displayText(bag.name), bag.used, bag.capacity), bag.id)
            if bag.id == selected then found = true end
        end
        if not found then row.bag:addOption(label('Bolsa indisponível', 'Backpack unavailable'), selected) end
        row.bag:setCurrentOptionByData(selected, true)
        row.bag.onOptionChange = function(widget)
            if updatingFields then return end
            routeDraft[key] = widget:getCurrentOption().data
            dirty = true
            editor.summary:setText(label('Destino alterado. Aplicar para salvar.', 'Destination changed. Apply to save.'))
        end
    end
    updatingFields = false
end

local function accepted(entry)
    if overrides[entry.id] ~= nil then return overrides[entry.id] end
    return quickLoot.huntRule(entry, rules) ~= nil
end

local function minimumPrice()
    local value = editor.minimum:getText()
    if not value:match('^%d+$') then return end
    local amount = tonumber(value)
    if amount and amount <= 2147483647 then return amount end
end

local function render()
    if updatingFields then return end
    local showRoutes = tab == 'destinations'
    editor.results:setVisible(not showRoutes)
    editor.search:setEnabled(not showRoutes)
    editor.routeList:setVisible(showRoutes)
    editor.previous:setVisible(not showRoutes)
    editor.next:setVisible(not showRoutes)
    editor.page:setVisible(not showRoutes)
    for _, id in ipairs(tabs) do editor[id]:setBorderColor(id == tab and '#91c5b8' or '#3a4653') end
    local price = minimumPrice()
    if price then rules.minimum = price end
    editor.apply:setEnabled(bagConfig ~= nil and not pendingSave and (not rules.price or price ~= nil))
    if showRoutes then
        editor.summary:setText(label('Escolha a bolsa de cada categoria.', 'Choose a backpack for each category.'))
        return
    end
    local term = editor.search:getText():lower():match('^%s*(.-)%s*$')
    local itemId = term:match('^%d+$') and tonumber(term)
    local items, total = {}, 0
    for _, entry in ipairs(quickLoot.getHuntCatalog()) do
        local isAccepted = accepted(entry)
        if isAccepted then total = total + 1 end
        local matches = itemId and entry.id == itemId or (not itemId and entry.search:find(term, 1, true))
        if matches and (tab == 'all' or (tab == 'accepted' and isAccepted)
            or (tab == 'overrides' and overrides[entry.id] ~= nil)) then
            items[#items + 1] = entry
        end
    end

    local pages = math.max(1, math.ceil(#items / pageSize))
    page = math.max(1, math.min(page, pages))
    editor.results:destroyChildren()
    for index = (page - 1) * pageSize + 1, math.min(#items, page * pageSize) do
        local entry = items[index]
        local row = g_ui.createWidget('BagFilterItem', editor.results)
        local override = overrides[entry.id]
        local included = accepted(entry)
        row.icon:setItemId(entry.id)
        row.name:setText(modules.game_frstt_session.displayText(entry.name))
        local matchedRule = quickLoot.huntRule(entry, rules)
        local reason = label('Fora das regras', 'Outside the rules')
        for _, group in ipairs(groups) do
            if group[1] == matchedRule then reason = label(group[2], group[3]) break end
        end
        if override ~= nil then reason = label('Exceção manual', 'Manual exception') end
        row:setTooltip(string.format('%s\nID %d  |  %d gp\n%s',
            modules.game_frstt_session.displayText(entry.name), entry.id, entry.price, reason))
        row.details:setText(included and label('Aceito', 'Accepted') or label('Ignorado', 'Skipped'))
        row.details:setColor(included and '#9adac9' or '#be9292')
        row.change:setText(override ~= nil and label('Usar regra', 'Use rule')
            or (included and label('Ignorar', 'Skip') or label('Aceitar', 'Accept')))
        row.change.onClick = function()
            if override ~= nil then overrides[entry.id] = nil else overrides[entry.id] = not included end
            dirty = true
            render()
        end
    end
    editor.page:setText(#items == 0 and label('Nenhum item encontrado', 'No items found')
        or string.format(label('%d / %d   |   %d itens', '%d / %d   |   %d items'), page, pages, #items))
    editor.previous:setEnabled(page > 1)
    editor.next:setEnabled(page < pages)
    if rules.price and not price then
        editor.summary:setText(label('Informe um valor mínimo válido.', 'Enter a valid minimum price.'))
    elseif dirty then
        editor.summary:setText(string.format(label('%d aceitos na prévia  |  Alterações pendentes',
            '%d accepted in preview  |  Unsaved changes'), total))
    else
        editor.summary:setText(string.format(label('%d itens aceitos pelas regras', '%d items accepted by the rules'), total))
    end
end

local function loadFields()
    updatingFields = true
    for _, group in ipairs(groups) do
        editor.ruleList[group[1]]:setChecked(rules[group[1]] == true)
    end
    editor.minimum:setText(tostring(rules.minimum))
    editor.minimum:setEnabled(rules.price)
    updatingFields = false
    render()
end

local function applyFilter()
    local price = minimumPrice()
    if not bagConfig or pendingSave or (rules.price and not price) then return end
    if price then rules.minimum = price end
    local rows = {}
    for _, category in ipairs(routeCategories) do
        rows[#rows + 1] = category[1] .. '=' .. (routeDraft[category[1]] or '0')
    end
    pendingSave = scheduleEvent(function()
        pendingSave, saveDraft = nil, nil
        if editor and editor:isVisible() then
            render()
            editor.summary:setText(label('O servidor não confirmou. Tente aplicar de novo.', 'The server did not confirm. Apply again.'))
        end
    end, 3500)
    saveDraft = {rules = table.copy(rules), overrides = table.copy(overrides), autoLoot = editor.autoLoot:isChecked()}
    editor.apply:setEnabled(false)
    send(string.format('save|%d|%d|%s', editor.automatic:isChecked() and 1 or 0, editor.autoLoot:isChecked() and 1 or 0,
        table.concat(rows, ',')))
end

local function openFilter()
    quickLoot = modules.game_quickloot.QuickLoot
    if not quickLoot.data or not quickLoot.data.loots then return end
    if editor and editor:isVisible() then editor:raise() return end
    if not editor then
        editor = g_ui.createWidget('BagFilterWindow', modules.game_interface.getRootPanel())
        for _, group in ipairs(groups) do
            local key = group[1]
            local checkbox = g_ui.createWidget('BagFilterRule', editor.ruleList)
            checkbox:setId(key)
            checkbox.onCheckChange = function(widget, checked)
                if updatingFields then return end
                rules[key], dirty = checked, true
                editor.minimum:setEnabled(rules.price)
                page = 1
                render()
            end
        end
        editor.search.onTextChange = function()
            page = 1
            render()
        end
        editor.minimum.onTextChange = function()
            if updatingFields then return end
            dirty, page = true, 1
            render()
        end
        for _, id in ipairs(tabs) do
            editor[id].onClick = function()
                tab, page = id, 1
                render()
            end
        end
        editor.previous.onClick = function()
            page = page - 1
            render()
        end
        editor.next.onClick = function()
            page = page + 1
            render()
        end
        editor.reset.onClick = function()
            rules, overrides = quickLoot.huntFilterDefaults(), {}
            dirty, page = true, 1
            loadFields()
        end
        editor.apply.onClick = applyFilter
        editor.close.onClick = function() editor:hide() end
        local function markDirty()
            if updatingFields then return end
            dirty = true
            render()
        end
        editor.automatic.onCheckChange = markDirty
        editor.autoLoot.onCheckChange = markDirty
    end
    editor:setText(label('Filtro de itens da hunt', 'Hunt item filter'))
    editor.rulesTitle:setText(label('Regras do AutoLoot', 'AutoLoot rules'))
    editor.minimumLabel:setText(label('Valor mínimo em gp', 'Minimum price in gp'))
    editor.routingTitle:setText(label('Organização das mochilas', 'Backpack organization'))
    editor.automatic:setText(label('Organizar ao pegar loot', 'Organize when looting'))
    editor.autoLoot:setText(label('Coletar dos corpos (AutoLoot)', 'Collect from corpses (AutoLoot)'))
    editor.search:mergeStyle({placeholder = label('Buscar por nome ou ID', 'Search by name or ID')})
    editor.accepted:setText(label('Aceitos', 'Accepted'))
    editor.all:setText(label('Catálogo', 'Catalog'))
    editor.overrides:setText(label('Exceções', 'Exceptions'))
    editor.destinations:setText(label('Destinos', 'Destinations'))
    editor.reset:setText(label('Carregar regras de hunt', 'Load hunt defaults'))
    editor.apply:setText(label('Aplicar ao AutoLoot', 'Apply to AutoLoot'))
    editor.close:setText(label('Fechar', 'Close'))
    for _, group in ipairs(groups) do editor.ruleList[group[1]]:setText(label(group[2], group[3])) end
    rules, overrides = quickLoot.getHuntFilter()
    page, tab, dirty = 1, 'accepted', false
    updatingFields = true
    editor.search:clearText()
    routeDraft = bagConfig and table.copy(bagConfig.routes) or {}
    editor.automatic:setChecked(bagConfig and bagConfig.automatic or false)
    editor.autoLoot:setChecked(bagConfig and bagConfig.autoLoot or false)
    loadFields()
    renderRoutes()
    editor:show()
    editor:raise()
    editor:focus()
    if not pendingSave then send('catalog') end
end

local function clearRequest()
    if request then removeEvent(request) request = nil end
    if toolbar then toolbar.organize:setEnabled(true) end
end

local function organize()
    local protocol = g_game.getProtocolGame()
    if not protocol or request then return end
    toolbar.organize:setEnabled(false)
    request = scheduleEvent(function()
        request = nil
        toolbar.organize:setEnabled(true)
        modules.game_textmessage.displayStatusMessage(label('O organizador não respondeu.', 'The organizer did not respond.'))
    end, 3000)
    protocol:sendExtendedOpcode(bagOpcode, 'organize')
end

local function receiveOrganization(protocol, opcode, buffer)
    if buffer:sub(1, 8) == 'catalog\t' then
        local automatic, autoLoot = buffer:match('^catalog\t([01])\t([01])')
        bagConfig = {automatic = automatic == '1', autoLoot = autoLoot == '1', routes = {}, bags = {}}
        for _, line in ipairs(buffer:split('\n')) do
            local role, route = line:match('^route\t(%a+)\t([%d.]+)$')
            if role then bagConfig.routes[role] = route end
            local id, path, used, capacity, name = line:match('^bag\t([%d.]+)\t([%d.]+)\t%d+\t(%d+)\t(%d+)\t(.+)$')
            if id then bagConfig.bags[#bagConfig.bags + 1] = {id=id, path=path, used=used, capacity=capacity, name=name} end
        end
        if editor and editor:isVisible() and (not dirty or #editor.routeList:getChildren() == 0) then
            routeDraft = table.copy(bagConfig.routes)
            updatingFields = true
            editor.automatic:setChecked(bagConfig.automatic)
            editor.autoLoot:setChecked(bagConfig.autoLoot)
            updatingFields = false
            renderRoutes()
            render()
        end
        return
    end
    if buffer == 'saved' or buffer == 'stale' then
        if not pendingSave then return end
        removeEvent(pendingSave)
        pendingSave = nil
        if buffer == 'saved' then
            if saveDraft.autoLoot then g_game.openContainerQuickLoot(3, nil, {}, nil, nil, true) end
            local count = quickLoot.applyHuntFilter(saveDraft.rules, saveDraft.overrides)
            dirty = false
            render()
            modules.game_textmessage.displayStatusMessage(string.format(
                label('Filtro e destinos salvos. %d itens aceitos.', 'Filter and destinations saved. %d items accepted.'), count))
        else
            dirty = false
            render()
            modules.game_textmessage.displayStatusMessage(label('As mochilas mudaram. Escolha o destino novamente.', 'Backpacks changed. Select the destination again.'))
        end
        saveDraft = nil
        return
    end
    if buffer == 'missing' then
        clearRequest()
        modules.game_textmessage.displayStatusMessage(label('Equipe uma mochila e escolha os destinos no Filtro.', 'Equip a backpack and choose destinations in Filter.'))
        return
    end
    local kind, moved, skipped = buffer:match('^(%a+)|(%d+)|(%d+)$')
    if not moved then return end
    if kind == 'done' then
        clearRequest()
    elseif kind ~= 'auto' or g_clock.millis() - lastNotice < 4000 then
        return
    end
    lastNotice = g_clock.millis()
    local message = string.format(label('%s pilhas ou itens organizados', '%s stacks or items organized'), moved)
    if tonumber(skipped) > 0 then
        message = message .. string.format(label('  |  %s sem espaço ou bolsa de destino', '  |  %s without space or a destination bag'), skipped)
    end
    modules.game_textmessage.displayStatusMessage(message .. '.')
end

local function onLootStats(item)
    if not bagConfig or not bagConfig.automatic or not item then return end
    pendingLoot[item:getId()] = true
    if lootEvent then return end
    lootEvent = scheduleEvent(function()
        lootEvent = nil
        local ids = {}
        for id in pairs(pendingLoot) do ids[#ids + 1] = tostring(id) end
        pendingLoot = {}
        for first = 1, #ids, 120 do send('loot|' .. table.concat(ids, ',', first, math.min(first + 119, #ids))) end
    end, 320)
end

local function openStorePurchases()
    local player = g_game.getLocalPlayer()
    local inbox = player and player:getInventoryItem(InventorySlotPurse)
    if inbox then g_game.use(inbox) end
end

function startBagTools()
    if not g_game.getFeature(GameThingQuickLoot) then return end
    quickLoot = modules.game_quickloot.QuickLoot
    local data = quickLoot.data
    if data and not data.frsttHuntLoot and data.loots and data.loots[2] and #data.loots[2] == 0
        and data.loots[1] and #data.loots[1] == 0 then
        quickLoot.applyHuntFilter(quickLoot.huntFilterDefaults(), {})
        g_game.openContainerQuickLoot(3, nil, {}, nil, nil, true)
    end
    if not toolbar then
        toolbar = g_ui.createWidget('BagToolsBar', modules.game_interface.getMainRightPanel())
        toolbar.organize.onClick = organize
        toolbar.filter.onClick = openFilter
        toolbar.purchases.onClick = openStorePurchases
    end
    toolbar.organize:setText(label('Organizar', 'Organize'))
    toolbar.organize:setTooltip(label('Distribuir itens entre as mochilas de hunt', 'Move items into the hunt backpacks by category'))
    toolbar.filter:setText(label('Filtro', 'Filter'))
    toolbar.filter:setTooltip(label('Editar regras e exceções do AutoLoot', 'Edit AutoLoot rules and exceptions'))
    toolbar.purchases:setText(label('Compras', 'Inbox'))
    toolbar.purchases:setTooltip(label('Abrir a mochila exclusiva da Loja. Móveis chegam como kits de decoração.',
        'Open the Store Inbox. Furniture arrives as decoration kits.'))
    toolbar:show()
    modules.game_mainpanel.reloadMainPanelSizes()
    send('catalog')
end

function stopBagTools()
    clearRequest()
    if pendingSave then removeEvent(pendingSave) pendingSave, saveDraft = nil, nil end
    if lootEvent then removeEvent(lootEvent) lootEvent = nil end
    bagConfig, routeDraft, pendingLoot, lastNotice = nil, nil, {}, 0
    if toolbar then toolbar:hide() end
    if editor then editor:hide() end
end

local nativeDrop
local function purchaseDrop(slot, widget, mousePos, forced)
    local item = widget and widget.currentDragThing
    local pos = item and item:isItem() and item:getPosition()
    local dest = slot.position or (slot:getParent() and slot:getParent().slotPosition)
    local player = g_game.getLocalPlayer()
    if pos and pos.x == 65535 and pos.y >= 64 and pos.y < 80 and dest and dest.x == 65535
        and (dest.y == InventorySlotBack or (dest.y >= 64 and dest.y < 80))
        and not slot:isVirtual() and (forced or slot:canAcceptDrop(widget, mousePos)) and player then
        local source = g_game.getContainer(pos.y - 64)
        local bag = source and source:getContainerItem()
        local inbox = player:getInventoryItem(InventorySlotPurse)
        if bag and inbox and bag:getId() == inbox:getId() then
            slot:setBorderWidth(0)
            send(string.format('purchase|%d|%d|%d|%d', pos.y - 64, pos.z, item:getId(), dest.y))
            return true
        end
    end
    return nativeDrop(slot, widget, mousePos, forced)
end

function initBagTools()
    nativeDrop = UIItem.onDrop
    UIItem.onDrop = purchaseDrop
    g_ui.importStyle('bag_tools')
    ProtocolGame.registerExtendedOpcode(bagOpcode, receiveOrganization)
    connect(g_game, {onLootStats = onLootStats})
end

function terminateBagTools()
    if UIItem.onDrop == purchaseDrop then UIItem.onDrop = nativeDrop end
    ProtocolGame.unregisterExtendedOpcode(bagOpcode)
    disconnect(g_game, {onLootStats = onLootStats})
    stopBagTools()
    if toolbar then toolbar:destroy() toolbar = nil end
    if editor then editor:destroy() editor = nil end
end
