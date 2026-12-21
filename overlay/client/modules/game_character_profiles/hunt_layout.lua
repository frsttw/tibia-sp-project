local bagSetup
local bagPanel
local bagSlots
local supplyBags = { {23525, 2869}, {16100, 2867}, {5801, 2871}, {9604, 2868}, {9605, 2865} }

function getHuntBagKey(container)
    if not usesHuntControls() then return end
    local player = g_game.getLocalPlayer()
    local backpack = player and player:getInventoryItem(InventorySlotBack)
    local item = container:getContainerItem()
    if not backpack or not item then return end
    local id = item:getId()
    if id == backpack:getId() then return 'huntBag1' end
    for index, models in ipairs(supplyBags) do
        if id == models[1] or id == models[2] then return 'huntBag' .. (index + 1) end
    end
end

local function routeHuntLoot(parent, bagModels)
    local quickLoot = modules.game_quickloot.QuickLoot
    local assigned = {}
    for _, entry in ipairs(quickLoot.lootContainers or {}) do
        if entry[2] and entry[2] > 0 then assigned[entry[1]] = entry[2] end
    end
    local mainId = parent:getContainerItem():getId()
    for _, item in ipairs(parent:getItems()) do
        local id = item:getId()
        if id == bagModels[1] or id == bagModels[2] then
            for _, category in ipairs({ 30, 31 }) do
                if not assigned[category] or assigned[category] == mainId then
                    g_game.openContainerQuickLoot(0, category, item:getPosition(), id, item:getStackPos())
                end
            end
            return
        end
    end
end

local function placeWindow(widget, panel, height, index, reset)
    if not widget or not widget.saveParent then return end
    styleHuntWindow(widget)
    if not reset and widget:isResizeable() then
        local saved = tonumber(widget:getSettings('height'))
        if saved then
            height = math.max(widget:getMinimumHeight(), math.min(saved, widget:getMaximumHeight(), panel:getHeight()))
        end
    end
    local oldFit = panel.ignoreFillAll
    panel.ignoreFillAll = true
    if widget:getParent() ~= panel then widget:setParent(panel, true) end
    if widget:isOn() then widget:maximize(true) end
    widget:setHeight(height)
    if not widget:isExplicitlyVisible() then widget:open() end
    panel:moveChildToIndex(widget, math.min(index, panel:getChildCount()))
    widget:saveParent()
    panel.ignoreFillAll = oldFit
end

local function findTracker(interface)
    for _, panel in ipairs({
        interface.getRootPanel(), interface.getMainRightPanel(),
        interface.getRightPanel(), interface.getRightExtraPanel(),
        interface.getLeftPanel(), interface.getLeftExtraPanel()
    }) do
        local tracker = panel:getChildById('QuestLogTracker')
        if tracker and tracker.saveParent then return tracker end
    end
end

local function openHuntBags(mainItem, wanted, reset, layout, onComplete)
    if bagSetup then removeEvent(bagSetup) end
    local deadline = g_clock.millis() + 7500
    local index = 1
    local function wantsOpen(index)
        local state = layout and layout['huntBag' .. index]
        return not layout or (state and state.open)
    end
    local needed = false
    for slot = 1, #wanted do
        if wantsOpen(slot) then needed = true break end
    end
    local function finish(main)
        if layout and not wantsOpen(1) and main and main.window then main.window:close(true) end
        bagPanel, bagSlots = nil, nil
        onComplete()
    end
    if not needed then finish() return end
    local function openNext()
        bagSetup = nil
        if not g_game.isOnline() then return end
        local containers = {}
        for _, container in pairs(g_game.getContainers()) do
            local item = container:getContainerItem()
            if item then containers[item:getId()] = container end
        end
        local main = containers[wanted[1][1]]
        while index > 1 and index <= #wanted and not wantsOpen(index) do index = index + 1 end
        local models = wanted[index]
        if not models or g_clock.millis() >= deadline then finish(main) return end
        local existing = containers[models[1]] or containers[models[2]]
        if existing then
            if not layout then
                local slot = bagSlots[models[1]]
                placeWindow(existing.window, bagPanel, slot.height, slot.index, reset)
            end
            if index == 1 and g_game.getFeature(GameThingQuickLoot) then
                routeHuntLoot(main, supplyBags[3])
            end
            index = index + 1
        elseif index == 1 then
            g_game.open(mainItem)
        elseif main then
            local found = false
            for _, item in ipairs(main:getItems()) do
                if item:getId() == models[1] or item:getId() == models[2] then
                    g_game.open(item)
                    found = true
                    break
                end
            end
            if not found then index = index + 1 end
        end
        bagSetup = scheduleEvent(openNext, 420)
    end
    openNext()
end

function getHuntBagDock(container)
    local item = container:getContainerItem()
    local slot = bagSlots and item and bagSlots[item:getId()]
    if slot and bagPanel:isVisible() then return bagPanel, slot.height, slot.index end
end

local function applyHuntLayout(reset, onComplete)
    if not g_game.isOnline() then return end
    local interface = modules.game_interface
    local root = interface.getRootPanel()
    local options = modules.client_options
    local wide = root:getWidth() >= 1380
    local roomForCombat = root:getWidth() >= 1580 and root:getHeight() >= 830
    local short = root:getHeight() < 760
    local heightScale = math.max(0.72, math.min(1.18, root:getHeight() / 970))
    options.setOption('showLeftPanel', true, true)
    options.setOption('showLeftExtraPanel', roomForCombat, true)
    options.setOption('showRightExtraPanel', wide, true)
    applyHuntTheme(interface)
    local left = interface.getLeftPanel()
    local right = wide and interface.getRightExtraPanel() or interface.getRightPanel()
    local combat = roomForCombat and interface.getLeftExtraPanel() or (wide and right or left)
    local side = interface.getRightPanel()

    for _, id in ipairs({ 'unjustifiedPointsWindow', 'vipWindow' }) do
        local widget = root:recursiveGetChildById(id)
        if widget and widget:isVisible() then
            if widget.close then widget:close() else widget:hide() end
        end
    end

    local analyser = modules.game_analyser
    if analyser then
        local function placeAnalyser(buttonId, panel, height, index)
            local widget = analyser.openedWindows[buttonId]
            if widget then
                widget.isOpen = true
                placeWindow(widget, panel, math.floor(height * heightScale), index, reset)
                local toggle = analyser.analyserMiniWindow:recursiveGetChildById(buttonId)
                if toggle then toggle:setOn(true) end
            end
        end
        placeAnalyser('huntingButton', left, wide and 250 or 212, 1)
        placeAnalyser('lootButton', left, wide and 151 or 120, 2)
        placeAnalyser('supplyButton', left, wide and 135 or 108, 3)
        if wide then placeAnalyser('dropButton', left, 175, 4) end
        if wide and not short then placeAnalyser('xpButton', left, 183, 5) end
        if wide then
            placeAnalyser('impactButton', combat, roomForCombat and 195 or 126, 2)
            placeAnalyser('bossButton', side, 138, 1)
        end
        if roomForCombat then placeAnalyser('damageButton', combat, 205, 3) end
    end

    local imbuement = modules.game_imbuementtracker.imbuementTracker
    local imbuementPanel = roomForCombat and combat or (wide and side or left)
    local imbuementIndex = roomForCombat and 4 or (wide and 2 or 5)
    placeWindow(imbuement, imbuementPanel, math.floor((roomForCombat and 205 or 136) * heightScale), imbuementIndex, reset)
    local battle = root:recursiveGetChildById('battleWindow')
    if not battle or not battle:isExplicitlyVisible() then
        modules.game_battle.toggle()
        battle = root:recursiveGetChildById('battleWindow')
    end
    local battleHeight = roomForCombat and 237 or (wide and 158 or 128)
    placeWindow(battle, combat, math.floor(battleHeight * heightScale), wide and 1 or 4, reset)
    if wide and not short then
        local tracker = findTracker(interface)
        if not tracker then
            modules.game_questlog.questLogController:toggleMiniWindowsTracker()
            tracker = findTracker(interface)
        end
        placeWindow(tracker, side, math.floor(144 * heightScale), roomForCombat and 2 or 3, reset)
        if roomForCombat then
            placeWindow(root:recursiveGetChildById('skillWindow'), side, math.floor(188 * heightScale), 3, reset)
        end
    end

    local player = g_game.getLocalPlayer()
    local backpack = player and player:getInventoryItem(InventorySlotBack)
    if not backpack then onComplete() return end
    -- Use the role assigned by the server, with support for existing backpacks.
    local wanted = { { backpack:getId() }, supplyBags[1], supplyBags[2], supplyBags[3] }
    local heights = { 82, 129, 146, 106 }
    if roomForCombat then
        heights = { 98, 160, 164, 158, 138, 135 }
        wanted[#wanted + 1] = supplyBags[4]
        wanted[#wanted + 1] = supplyBags[5]
    elseif not wide then
        heights = { 76, 82, 82, 82 }
    end
    local preceding = right == combat and (wide and 2 or 1) or 0
    bagPanel, bagSlots = right, {}
    for index, models in ipairs(wanted) do
        local slot = { height = math.floor(heights[index] * heightScale), index = index + preceding }
        for _, id in ipairs(models) do bagSlots[id] = slot end
    end
    openHuntBags(backpack, wanted, reset, nil, onComplete)
end

function resetHuntLayout()
    unwatchHuntHud()
    applyHuntLayout(true, function() watchHuntHud(g_game.getCharacterName()) end)
end

function startHuntLayout()
    local name = g_game.getCharacterName()
    local profiles = g_settings.getNode('FrsttHuntLayout') or {}
    local layout = loadHuntHud(name)
    if not layout then
        applyHuntLayout(not profiles[name], function()
            profiles[name] = true
            g_settings.setNode('FrsttHuntLayout', profiles)
            watchHuntHud(name)
        end)
        return
    end

    local interface = modules.game_interface
    applyHuntTheme(interface)
    if layout.QuestLogTracker and layout.QuestLogTracker.open and not findTracker(interface) then
        modules.game_questlog.questLogController:toggleMiniWindowsTracker()
    end
    local function finish()
        restoreHuntHud(layout)
        watchHuntHud(name, layout)
    end
    local player = g_game.getLocalPlayer()
    local backpack = player and player:getInventoryItem(InventorySlotBack)
    if not backpack then finish() return end
    local wanted = { { backpack:getId() } }
    for _, models in ipairs(supplyBags) do wanted[#wanted + 1] = models end
    openHuntBags(backpack, wanted, false, layout, finish)
end

function stopHuntLayout()
    unwatchHuntHud()
    if bagSetup then removeEvent(bagSetup) bagSetup = nil end
    bagSlots, bagPanel = nil, nil
end

local function actionsFor(player)
    local druid = player:isDruid()
    return {
        {
            { 3155, 'UseOnTarget' },
            { druid and 3161 or 3191, 'UseOnTarget' },
            { druid and 3175 or 3202, 'UseOnTarget' },
            { druid and 3191 or 3161, 'UseOnTarget' },
            { druid and 3202 or 3175, 'UseOnTarget' },
            { druid and 'exevo gran mas frigo' or 'exevo gran mas vis' },
            { druid and 'exevo gran mas tera' or 'exevo gran mas flam' },
            { 'exura vita' },
            { 'utamo vita' },
            { 'utani gran hur' },
            { 3180, 'SelectUseTarget' }
        },
        {
            { 23373, 'UseOnYourself' },
            { 35563, 'UseOnYourself' },
            { 7440, 'UseOnYourself' },
            { 3081, 'Equip' },
            { 3048, 'Equip' },
            { 30403, 'Equip' },
            { 39183, 'Equip' },
            { 3003, 'SelectUseTarget' },
            { 3457, 'SelectUseTarget' }
        }
    }
end

function setupHuntActionBars(name)
    local actionbar = modules.game_actionbar
    local api = actionbar.ApiJson
    local versions = g_settings.getNode('LocalHuntActionBars') or {}
    local options = modules.client_options
    local player = g_game.getLocalPlayer()
    if not actionbar.selectHotkeySet(name) then return end
    if player and (player:isSorcerer() or player:isDruid()) and tonumber(versions[name]) ~= 2 then
        for bar, actions in ipairs(actionsFor(player)) do
            for slot, action in ipairs(actions) do
                if action[2] then
                    api.createOrUpdateAction(bar, slot, action[2], action[1], 0)
                else
                    api.createOrUpdateText(bar, slot, action[1], true)
                end
            end
        end
        actionbar.selectHotkeySet(name)
        versions[name] = 2
        g_settings.setNode('LocalHuntActionBars', versions)
        options.setOption('allActionBar13', true, true)
        options.setOption('actionBarShowBottom1', true, true)
        options.setOption('actionBarShowBottom2', true, true)
        options.setOption('showHKObjectsBars', true, true)
    end
    for _, mapping in ipairs(api.getMappings()) do
        local bar, slot = mapping.actionBar, mapping.actionButton
        local action = actionbar.actionBars[bar]
        local widget = action and action.tabBar:getChildById(bar .. '.' .. slot)
        if widget and not widget.item then actionbar.updateButton(widget) end
    end
end
