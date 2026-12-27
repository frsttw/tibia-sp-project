local bar, animation, owner
local previousLevel, previousXp, width = 0, 0, 0

local function threshold(level)
    return (level - 1) * (level * level - 5 * level + 12) * 50 / 3
end

local function cancel()
    if animation then removeEvent(animation) animation = nil end
end

local function update(player)
    if player ~= owner or not bar or bar:isDestroyed() then return end
    cancel()
    animation = scheduleEvent(function()
        animation = nil
        if not bar or bar:isDestroyed() then return end
        local level, xp = player:getLevel(), player:getExperience()
        if level < 1 then return end
        local target = 48 * math.max(0, math.min(1, (xp - threshold(level)) / (threshold(level + 1) - threshold(level))))
        local promoted = level > previousLevel and previousLevel > 0
        local start = promoted and 0 or width
        local animate = previousLevel > 0 and xp > previousXp
        previousLevel, previousXp = level, xp
        local function frame(step)
            animation = nil
            if not bar or bar:isDestroyed() then return end
            local t = step / 16
            width = target + (start - target) * (1 - t)^3
            bar.fill:setVisible(width >= 1)
            bar.fill:setWidth(math.max(1, math.floor(width + 0.5)))
            bar.spark:setVisible(step < 16)
            bar.spark:setMarginLeft(math.max(0, math.floor(width - 1)))
            bar.spark:setOpacity(1 - t)
            bar:setBorderColor(promoted and step < 16 and '#e4b96f' or '#64373d')
            if step < 16 then animation = scheduleEvent(function() frame(step + 1) end, 25) end
        end
        frame(animate and 0 or 16)
    end, 0)
end

function startPersonalXp()
    stopPersonalXp()
    owner = g_game.getLocalPlayer()
    if not owner then return end
    previousLevel, previousXp, width = 0, 0, 0
    bar = g_ui.loadUI('personal_xp')
    owner:attachWidget(bar)
    update(owner)
end

function stopPersonalXp()
    cancel()
    if bar and not bar:isDestroyed() then bar:destroy() end
    bar, owner = nil, nil
end

function initPersonalXp()
    connect(LocalPlayer, {onExperienceChange = update, onLevelChange = update})
end

function terminatePersonalXp()
    stopPersonalXp()
    disconnect(LocalPlayer, {onExperienceChange = update, onLevelChange = update})
end
