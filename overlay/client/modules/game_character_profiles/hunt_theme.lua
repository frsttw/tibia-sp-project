local themed = setmetatable({}, {__mode = 'k'})
local viewport

local function surface(widget, color)
    if not widget or themed[widget] then return end
    themed[widget] = {widget:getImageColor(), widget:getBackgroundColor()}
    widget:setImageColor('#00000000')
    widget:setBackgroundColor(color)
end

function styleHuntWindow(widget)
    surface(widget, '#141215')
    surface(widget:getChildById('miniwindowHeader'), '#21171b')
    local stripe = widget:getChildById('miniwindowHeaderBorder')
    surface(stripe, '#573039')
end

function applyHuntTheme(interface)
    local root, map = interface.getRootPanel(), interface.getGameMapPanel()
    for _, id in ipairs({
        'gameLeftPanel', 'gameLeftExtraPanel', 'gameMainRightPanel', 'gameRightPanel',
        'gameRightExtraPanel', 'gameBottomPanel', 'gameBottomActionPanel',
        'gameBottomCooldownPanel', 'gameLeftActionPanel', 'gameRightActionPanel', 'lockPanel'
    }) do
        surface(root:getChildById(id), '#0a0c0f')
    end
    surface(root:getChildById('bottomSplitter'), '#482730')
    surface(map, '#050607')
    local console = interface.getBottomPanel():getChildById('consolePanel')
    if console then
        surface(console:getFirstChild(), '#0c0f12')
        surface(console:getChildById('consoleTextEdit'), '#11171b')
        local tabs = console:getChildById('consoleTabBar')
        if tabs then
            for _, tab in ipairs(tabs.tabs or {}) do
                local content = tabs:getTabPanel(tab)
                if content then surface(content:getChildById('consoleBuffer'), '#0b0e11') end
            end
        end
    end
    for _, bar in pairs(modules.game_actionbar.actionBars or {}) do
        surface(bar.tabBar and bar.tabBar:getParent(), '#12171b')
        if bar.tabBar then
            for _, slot in ipairs(bar.tabBar:getChildren()) do
                surface(slot, '#171d22')
            end
        end
    end
    local mainRight = interface.getMainRightPanel()
    for _, widget in ipairs(mainRight:getChildren()) do
        if widget:getChildById('miniwindowHeader') then styleHuntWindow(widget) end
    end
    if not viewport then
        viewport = {map = map, keepAspect = map:isKeepAspectRatioEnabled()}
    end
    if not modules.client_options.getOption('dontStretchShrink') then
        map:setKeepAspectRatio(false)
    end
end

function restoreHuntTheme()
    for widget, original in pairs(themed) do
        if not widget:isDestroyed() then
            widget:setImageColor(original[1])
            widget:setBackgroundColor(original[2])
        end
    end
    themed = setmetatable({}, {__mode = 'k'})
    if viewport then
        viewport.map:setKeepAspectRatio(viewport.keepAspect)
        viewport = nil
    end
end
