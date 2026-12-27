local walkSetup
local huntMap
function usesHuntControls()
    return modules.game_frstt_session.isActive()
end

local nativeMouseRelease
local selectedMonster
local shieldMouseButton = 4 -- Windows XBUTTON1
local defenceEvent
local defenceUntil = 0
local nextHeal, nextShield, nextPotion = 0, 0, 0
local element = 0
local elements = { "Gelo", "Fogo", "Energia", "Terra" }

local function useRune(id, target)
    target = target or g_game.getAttackingCreature()
    if target and not modules.game_console.isChatEnabled() then
        g_game.useInventoryItemWith(id, target)
    end
end

local function shield()
    if not modules.game_console.isChatEnabled() then g_game.talk("utamo vita") end
end

local function heal()
    if modules.game_console.isChatEnabled() then return end
    local player = g_game.getLocalPlayer()
    if not player then return end
    g_game.useInventoryItemWith(23373, player)
    g_game.talk("exura vita")
end

local function attackTarget(player)
    local origin = player:getPosition()
    local nearest, nearestDistance
    local spectators = huntMap and huntMap:getSpectators(false) or g_map.getSpectators(origin, false)
    for _, creature in ipairs(spectators) do
        if creature:isMonster() and not creature:isDead() then
            local position = creature:getPosition()
            if position and position.z == origin.z then
                if creature == selectedMonster then return creature end
                local distance = (position.x - origin.x)^2 + (position.y - origin.y)^2
                if not nearestDistance or distance < nearestDistance then
                    nearest, nearestDistance = creature, distance
                end
            end
        end
    end
    selectedMonster = nil
    return nearest
end

local function defend()
    local now = g_clock.millis()
    local player = g_game.getLocalPlayer()
    if not player or player:isDead() or not g_game.isOnline()
        or modules.game_console.isChatEnabled() or player:hasState(PlayerStates.Pz) then return end
    if not (player:isDruid() or player:isSorcerer()) then return end
    if now > defenceUntil and not player:hasState(PlayerStates.Swords) then return end
    local maxHealth, maxMana = player:getMaxHealth(), player:getMaxMana()
    if maxHealth <= 0 or maxMana <= 0 then return end
    local health = player:getHealth() / maxHealth
    local mana = player:getMana()
    local cooldown = modules.game_cooldown
    local acted = false

    if mana / maxMana <= 0.42 and now >= nextPotion then
        nextPotion = now + 1050
        g_game.useInventoryItemWith(23373, player)
    end
    if health <= 0.78 and mana >= 160 and now >= nextHeal then
        local healingSpell
        if health <= 0.65 and player:getLevel() >= 300 and mana >= 260 and isCombatSpellReady(241, 2, now) then
            healingSpell = "exura max vita"
        elseif isCombatSpellReady(3, 2, now) then
            healingSpell = "exura vita"
        end
        if healingSpell then
            nextHeal = now + 1050
            g_game.talk(healingSpell)
            acted = true
        end
    end
    if health <= 0.62 and mana / maxMana >= 0.23 and now >= nextShield
        and player:getManaShield() <= 0 and not player:hasState(PlayerStates.ManaShield)
        and (not cooldown or not cooldown.isCooldownIconActive(44)) then
        nextShield = now + 14250
        g_game.talk("utamo vita")
        acted = true
    end
    return acted
end

local function rotateAttack(grouped)
    if modules.game_console.isChatEnabled() then return end
    local player = g_game.getLocalPlayer()
    if not player or player:isDead() or player:hasState(PlayerStates.Pz) then return end
    defenceUntil = g_clock.millis() + 20000
    local target = attackTarget(player)
    if target and target ~= g_game.getAttackingCreature() then g_game.attack(target) end
    if defend() or not target then return end
    local spectators = huntMap and huntMap:getSpectators(false) or g_map.getSpectators(player:getPosition(), false)
    castCombatRotation(player, target, spectators, grouped, element ~= 0 and element or nil)
end

local function onHuntMouse(map, position, button)
    if button == MouseRightButton then
        -- Classic controls use right-click for looting. Keep the native character menu on the player's tile.
        if map.allowNextRelease and g_keyboard.getModifiers() == KeyboardNoModifier
            and modules.client_options.getOption('classicControl') then
            local tile = map:getTile(position)
            local target = tile and tile:getTopCreature()
            if target and target:isLocalPlayer() then
                map.allowNextRelease = false
                modules.game_interface.createThingMenu(position, tile:getTopLookThing(), tile:getTopUseThing(), target)
                return true
            end
        end
    end
    if (button == MouseLeftButton or button == MouseRightButton) and map.allowNextRelease
        and g_keyboard.getModifiers() == KeyboardNoModifier
        and openNearbyCorpse(map:getTile(position), true) then
        map.allowNextRelease = false
        return true
    end
    if button ~= MouseLeftButton and button ~= shieldMouseButton then
        return nativeMouseRelease(map, position, button)
    end
    -- Leave modified clicks available for the native map interactions.
    if g_keyboard.isCtrlPressed() or g_keyboard.isShiftPressed() or g_keyboard.isAltPressed() then
        return nativeMouseRelease(map, position, button)
    end
    if not map.allowNextRelease or not map:getPosition(position) then return true end
    if button == shieldMouseButton then
        map.allowNextRelease = false
        shield()
        return true
    end

    local tile = map:getTile(position)
    local target = tile and tile:getTopCreature()
    if not target or not target:isMonster() or target:isDead() then
        return nativeMouseRelease(map, position, button)
    end
    map.allowNextRelease = false
    if not modules.game_console.isChatEnabled() then
        selectedMonster = target
        modules.game_textmessage.displayStatusMessage("Alvo: " .. target:getName())
    end
    return true
end

local function startHuntControls()
    huntMap = modules.game_interface.getGameMapPanel()
    nativeMouseRelease = huntMap.onMouseRelease
    huntMap.onMouseRelease = onHuntMouse
    if not defenceEvent then defenceEvent = cycleEvent(defend, 250) end
end


local activeName
local pending
local nativeResizeLimit

local function resizeChat(amount)
    local splitter = modules.game_interface.getBottomSplitter()
    splitter:setMarginBottom(splitter:canUpdateMargin(splitter:getMarginBottom() + amount))
end

local huntKeybinds = {
    {'Combat rotation', '1', function() rotateAttack(false) end},
    {'Group combat rotation', '2', function() rotateAttack(true) end},
    {'Use Sudden Death', 'Ctrl+1', function() useRune(3155) end},
    {'Change rune element', 'Shift+1', function()
        element = (element + 1) % (#elements + 1)
        modules.game_textmessage.displayStatusMessage(elements[element] or 'Auto')
    end},
    {'Manual healing', 'Ctrl+2', heal},
    {'Manual magic shield', 'Shift+2', shield},
    {'Interact nearby', 'E', interactNearby},
    {'Toggle hunt mount', 'C', function()
        if g_game.getFeature(GamePlayerMounts) then modules.game_playermount.toggleMount() end
    end},
    {'Toggle hunt minimap', 'M', function() modules.game_minimap.toggle() end},
    {'Reset hunt layout', 'Ctrl+Shift+O', resetHuntLayout},
    {'Expand chat', 'Ctrl+Alt+Up', function() resizeChat(40) end},
    {'Shrink chat', 'Ctrl+Alt+Down', function() resizeChat(-40) end}
}

local huntKeybindsPt = {
    ['Combat rotation'] = 'Rotação de alvo único',
    ['Group combat rotation'] = 'Rotação de grupo',
    ['Use Sudden Death'] = 'Usar Sudden Death',
    ['Change rune element'] = 'Mudar elemento da runa',
    ['Manual healing'] = 'Cura manual',
    ['Manual magic shield'] = 'Escudo de mana manual',
    ['Interact nearby'] = 'Interagir por perto',
    ['Toggle hunt mount'] = 'Montar ou desmontar',
    ['Toggle hunt minimap'] = 'Exibir minimapa',
    ['Reset hunt layout'] = 'Restaurar HUD de caça',
    ['Expand chat'] = 'Aumentar chat',
    ['Shrink chat'] = 'Diminuir chat'
}

function huntKeybindLabel(action)
    local locale = modules.client_locales.getCurrentLocale()
    if locale and locale.name == 'pt' then return modules.game_frstt_session.displayText(huntKeybindsPt[action] or action) end
    return action
end

local function registerHuntKeybinds()
    local panel = modules.game_interface.getRootPanel()
    for _, entry in ipairs(huntKeybinds) do
        local label, key, action = unpack(entry)
        Keybind.new('FRSTT Edition', label, {[CHAT_MODE.ON] = '', [CHAT_MODE.OFF] = key}, '')
        Keybind.bind('FRSTT Edition', label, {{
            type = KEY_DOWN,
            callback = function()
                if g_game.isOnline() and usesHuntControls() and not modules.game_console.isChatEnabled() then
                    action()
                    return true
                end
            end
        }}, panel)
    end
end

local function enableChatResize()
    local interface = modules.game_interface
    local splitter, root = interface.getBottomSplitter(), interface.getRootPanel()
    nativeResizeLimit = splitter.canUpdateMargin
    splitter:setHeight(11)
    splitter:setTooltip(tr('Drag to resize the chat and game area'))
    splitter.canUpdateMargin = function(widget, margin)
        if modules.client_options.getOption('dontStretchShrink') then
            return nativeResizeLimit(widget, margin)
        end
        local maximum = math.max(0, root:getHeight() - 150)
        local minimum = math.min(maximum, 91 + 35 * modules.game_actionbar.getActiveBottomBars())
        return math.floor(math.max(minimum, math.min(margin, maximum)) + 0.5)
    end
end

local function saveProfile()
    if not activeName then return end
    local profiles = g_settings.getNode("LocalCharacterProfiles") or {}
    profiles[activeName] = {
        options = modules.client_options.exportCharacterOptions(),
        containers = modules.game_containers.exportCharacterContainers(),
        consoleHeight = modules.game_interface.getBottomSplitter():getMarginBottom(),
        preset = Keybind.currentPreset
    }
    g_settings.setNode("LocalCharacterProfiles", profiles)
    local preset = Keybind.currentPreset
    if preset and Keybind.configs.keybinds[preset] and Keybind.configs.hotkeys[preset] then
        Keybind.configs.keybinds[preset]:save()
        Keybind.configs.hotkeys[preset]:save()
        g_settings.setValue("controls-preset-current", preset)
    end
    g_settings.save()
end

local function startProfile()
    activeName = g_game.getCharacterName()
    if not activeName or activeName == "" then return end
    local profiles = g_settings.getNode("LocalCharacterProfiles") or {}
    local profile = profiles[activeName]
    if profile then
        modules.client_options.applyCharacterOptions(profile.options)
        modules.game_containers.applyCharacterContainers(profile.containers)
        local height = tonumber(profile.consoleHeight)
        if height then
            local splitter = modules.game_interface.getBottomSplitter()
            splitter:setMarginBottom(splitter:canUpdateMargin(height))
        end
    end
    local preset = activeName
    if not Keybind.presetToIndex[preset] then Keybind.newPreset(preset) end
    if Keybind.presetToIndex[preset] then
        Keybind.selectPreset(preset)
        local bars = modules.game_actionbar
        if not bars.selectHotkeySet(preset) then
            bars.createHotkeySet(preset)
            bars.selectHotkeySet(preset)
        end
    end
    if usesHuntControls() then
        walkSetup = scheduleEvent(function()
            walkSetup = nil
            if not g_game.isOnline() then return end
            modules.client_options.setOption("returnDisablesChat", true)
            local console = modules.game_console
            if not console.isEnabledWASD() then console.toggleChat() end
            startHuntControls()
            setupHuntActionBars(activeName)
            startBagTools()
            startHuntLayout()
        end, 1300)
    end
end

local function online()
    startPersonalXp()
    startTravel()
    pending = scheduleEvent(function()
        pending = nil
        if g_game.isOnline() then startProfile() end
    end, 0)
end

local function offline()
    stopPersonalXp()
    stopTravel()
    if defenceEvent then
        removeEvent(defenceEvent)
        defenceEvent = nil
    end
    defenceUntil, nextHeal, nextShield, nextPotion = 0, 0, 0, 0
    element = 0
    if walkSetup then removeEvent(walkSetup) walkSetup = nil end
    if huntMap then
        huntMap.onMouseRelease = nativeMouseRelease
        huntMap, nativeMouseRelease = nil, nil
    end
    resetCombatRotation()
    selectedMonster = nil
    if activeName then
        stopHuntLayout()
        restoreHuntTheme()
        stopBagTools()
        closeNearbyLoot()
    end
    if pending then removeEvent(pending) pending = nil end
    saveProfile()
    activeName = nil
end

function init()
    initPersonalXp()
    initTravel()
    loadCombatElements()
    enableChatResize()
    initNearbyLoot()
    initBagTools()
    registerHuntKeybinds()
    modules.game_frstt_session.watch(online)
    connect(g_game, { onGameEnd = offline,
        onSpellCooldown = trackCombatSpell, onSpellGroupCooldown = trackCombatGroup })
    connect(g_game, { onGameEnd = saveHuntHud }, true)
end

function terminate()
    offline()
    terminatePersonalXp()
    terminateTravel()
    restoreHuntTheme()
    terminateNearbyLoot()
    terminateBagTools()
    modules.game_frstt_session.unwatch(online)
    disconnect(g_game, { onGameEnd = offline,
        onSpellCooldown = trackCombatSpell, onSpellGroupCooldown = trackCombatGroup })
    disconnect(g_game, { onGameEnd = saveHuntHud })
    for _, entry in ipairs(huntKeybinds) do Keybind.delete('FRSTT Edition', entry[1]) end
    local splitter = modules.game_interface.getBottomSplitter()
    if splitter then
        splitter.canUpdateMargin = nativeResizeLimit
        splitter:setHeight(6)
    end
end
