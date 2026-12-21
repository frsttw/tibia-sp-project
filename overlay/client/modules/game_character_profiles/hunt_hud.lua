local layoutNode = 'FrsttHuntHud'
local layoutEvent
local layoutName
local savedLayout

local function hudPanels()
    local interface = modules.game_interface
    return {
        interface.getRootPanel(), interface.getMainRightPanel(), interface.getLeftPanel(),
        interface.getLeftExtraPanel(), interface.getRightPanel(), interface.getRightExtraPanel()
    }
end

local function hudWindows()
    local windows = {}
    for _, panel in ipairs(hudPanels()) do
        for index, widget in ipairs(panel:getChildren()) do
            local id = widget:getId()
            -- Protocol container IDs change when bags are opened in a different order.
            if widget.save and widget.saveParent and (widget.huntBagKey or not id:match('^container%d+$')) then
                windows[widget.huntBagKey or id] = {widget = widget, panel = panel, index = index}
            end
        end
    end
    for _, widget in pairs(modules.game_analyser.openedWindows) do
        local id = widget:getId()
        if not windows[id] then windows[id] = {widget = widget} end
    end
    return windows
end

function loadHuntHud(name)
    local layouts = g_settings.getNode(layoutNode) or {}
    return layouts[name]
end

function saveHuntHud()
    if not layoutName or not modules.game_interface.getRootPanel():isVisible() then return end
    local layout = {consoleHeight = modules.game_interface.getBottomSplitter():getMarginBottom()}
    for id, entry in pairs(hudWindows()) do
        local widget, panel = entry.widget, entry.panel
        local visible = panel ~= nil and widget:isExplicitlyVisible()
        if visible then styleHuntWindow(widget) end
        local minimized = widget:isOn()
        layout[id] = {
            open = visible,
            minimized = minimized,
            height = minimized and (widget:getSettings('height') or widget.maximizedHeight) or widget:getHeight(),
            parent = panel and panel:getId(),
            index = entry.index,
            position = panel and panel:getClassName() ~= 'UIMiniWindowContainer' and pointtostring(widget:getPosition()) or nil
        }
    end
    if table.equal(layout, savedLayout) then return end
    local layouts = g_settings.getNode(layoutNode) or {}
    layouts[layoutName] = layout
    savedLayout = layout
    g_settings.setNode(layoutNode, layouts)
    g_settings.save()
end

function watchHuntHud(name, layout)
    layoutName, savedLayout = name, layout
    saveHuntHud()
    layoutEvent = cycleEvent(saveHuntHud, 400)
end

function unwatchHuntHud()
    if layoutEvent then removeEvent(layoutEvent) layoutEvent = nil end
    layoutName, savedLayout = nil, nil
end

function restoreHuntHud(layout)
    local splitter = modules.game_interface.getBottomSplitter()
    local consoleHeight = tonumber(layout.consoleHeight)
    if consoleHeight then splitter:setMarginBottom(splitter:canUpdateMargin(consoleHeight)) end
    local panels, entries, oldFit = {}, {}, {}
    for _, panel in ipairs(hudPanels()) do
        panels[panel:getId()] = panel
        oldFit[panel] = panel.ignoreFillAll
        panel.ignoreFillAll = true
    end
    local windows = hudWindows()
    for id, state in pairs(layout) do
        local entry = windows[id]
        if entry then
            local widget = entry.widget
            if not state.open then widget:close(true) end
            local panel = panels[state.parent]
            if panel or state.open then
                if not panel or not panel:isVisible() then panel = modules.game_interface.getRightPanel() end
                if widget:getParent() ~= panel then widget:setParent(panel, true) end
                entries[#entries + 1] = {widget = widget, panel = panel, state = state}
            end
        end
    end
    table.sort(entries, function(a, b)
        return (tonumber(a.state.index) or 0) < (tonumber(b.state.index) or 0)
    end)
    for _, entry in ipairs(entries) do
        local widget, panel, state = entry.widget, entry.panel, entry.state
        if state.position and panel == panels[state.parent] then widget:setPosition(topoint(state.position)) end
        if widget:isOn() then widget:maximize(true) end
        if state.open and not widget:isExplicitlyVisible() then widget:open(true) end
        local height = tonumber(state.height)
        if height and widget:isResizeable() then widget:setHeight(height) end
        if state.minimized then widget:minimize(true) end
        panel:moveChildToIndex(widget, math.min(tonumber(state.index) or panel:getChildCount(), panel:getChildCount()))
    end
    local analyser = modules.game_analyser
    for id, widget in pairs(analyser.openedWindows) do
        if layout[widget:getId()] then
            widget.isOpen = widget:isVisible()
            local toggle = analyser.analyserMiniWindow:recursiveGetChildById(id)
            if toggle then toggle:setOn(widget.isOpen) end
        end
    end
    for _, panel in pairs(panels) do
        panel.ignoreFillAll = oldFit[panel]
    end
end
