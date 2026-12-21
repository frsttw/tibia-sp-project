local elements
local nextAttack = 0
local spellReady, groupReady = {}, {}
local cardinalDirections = { North, East, South, West }
local definitions = {
    sorcerer = {
        single = {
            { id = 154, words = 'exori max flam', level = 90, mana = 100, element = 2, power = 5.9, bonus = 45, group = 8 },
            { id = 155, words = 'exori max vis', level = 100, mana = 100, element = 3, power = 5.9, bonus = 45, group = 8 },
            { id = 150, words = 'exori gran flam', level = 70, mana = 60, element = 2, power = 3.6, bonus = 22, group = 4 },
            { id = 151, words = 'exori gran vis', level = 80, mana = 60, element = 3, power = 3.6, bonus = 22, group = 4 },
        },
        group = {
            { id = 24, words = 'exevo gran mas flam', level = 60, mana = 1100, element = 2, power = 12, radius = 5, group = 7 },
            { id = 119, words = 'exevo gran mas vis', level = 55, mana = 600, element = 3, power = 10.5, radius = 6, group = 7 },
            { id = 13, words = 'exevo vis hur', level = 38, mana = 170, element = 3, power = 6.75, wave = {0, 1, 1, 1} },
            { id = 23, words = 'exevo gran vis lux', level = 29, mana = 110, element = 3, power = 5.5, wave = {0, 0, 0, 0, 0, 0, 0}, group = 10 },
            { id = 240, words = 'exevo gran flam hur', level = 38, mana = 120, element = 2, power = 3.6, bonus = 22, wave = {1, 1, 2, 2} },
        },
    },
    druid = {
        single = {
            { id = 156, words = 'exori max frigo', level = 100, mana = 100, element = 1, power = 5.9, bonus = 45, group = 8 },
            { id = 157, words = 'exori max tera', level = 90, mana = 100, element = 4, power = 5.9, bonus = 45, group = 8 },
            { id = 152, words = 'exori gran frigo', level = 80, mana = 60, element = 1, power = 3.6, bonus = 22, group = 4 },
            { id = 153, words = 'exori gran tera', level = 70, mana = 60, element = 4, power = 3.6, bonus = 22, group = 4 },
        },
        group = {
            { id = 118, words = 'exevo gran mas frigo', level = 60, mana = 1050, element = 1, power = 9, radius = 5, group = 7 },
            { id = 56, words = 'exevo gran mas tera', level = 55, mana = 700, element = 4, power = 7.5, radius = 6, group = 7 },
            { id = 43, words = 'exevo gran frigo hur', level = 40, mana = 170, element = 1, power = 6.05, bonus = 34, wave = {1, 1} },
            { id = 120, words = 'exevo tera hur', level = 38, mana = 170, element = 4, power = 5.25, wave = {0, 1, 1, 1} },
        },
    },
}
local areaRunes = {
    { rune = 3161, level = 30, magic = 4, element = 1, power = 2, bonus = 12 },
    { rune = 3191, level = 30, magic = 4, element = 2, power = 2, bonus = 12 },
    { rune = 3202, level = 28, magic = 4, element = 3, power = 1.8, bonus = 11 },
    { rune = 3175, level = 28, magic = 4, element = 4, power = 1.8, bonus = 11 },
}
local suddenDeath = { rune = 3155, level = 45, magic = 15, element = 5, power = 6, bonus = 37 }

function loadCombatElements()
    local path = '/data/frstt-sp-combat-elements.json'
    if g_resources.fileExists(path) then
        local ok, data = pcall(function() return json.decode(g_resources.readFileContents(path)) end)
        if ok then elements = data end
    end
end

function trackCombatSpell(id, duration)
    spellReady[id] = g_clock.millis() + duration
end

function trackCombatGroup(id, duration)
    groupReady[id] = g_clock.millis() + duration
end

function resetCombatRotation()
    spellReady, groupReady, nextAttack = {}, {}, 0
end

function isCombatSpellReady(id, group, now)
    return now >= (spellReady[id] or 0) and now >= (groupReady[group] or 0)
end

local function ready(action, player, now)
    if player:getLevel() < action.level then return false end
    if action.rune then return player:getMagicLevel() >= action.magic end
    return player:isPremium() and player:getMana() >= action.mana
        and isCombatSpellReady(action.id, action.group, now)
end

local function effectiveDamage(action, player, monster)
    local resistances = elements and elements[monster:getName():lower()]
    local modifier = resistances and resistances[action.element] or 0
    local average = player:getLevel() / 5 + player:getMagicLevel() * action.power + (action.bonus or 0)
    return average * math.max(0, 1 - modifier / 100)
end

local function withinRuneRange(origin, target)
    return math.abs(target.x - origin.x) <= 7 and math.abs(target.y - origin.y) <= 5
        and g_map.isSightClear(origin, target)
end

local function inWave(offsetX, offsetY, direction, widths)
    local depth, side
    if direction == North then depth, side = -offsetY, offsetX
    elseif direction == East then depth, side = offsetX, offsetY
    elseif direction == South then depth, side = offsetY, offsetX
    else depth, side = -offsetX, offsetY end
    return widths[depth] and math.abs(side) <= widths[depth]
end

local function scoreGroup(action, player, center, monsters, direction)
    local score, count = 0, 0
    local radius = action.radius or 3
    for _, monster in ipairs(monsters) do
        local p = monster:getPosition()
        local x, y = p.x - center.x, p.y - center.y
        local hit = direction and inWave(x, y, direction, action.wave)
            or (not direction and math.abs(x) + math.abs(y) <= radius + (action.rune and 1 or 0)
                and math.max(math.abs(x), math.abs(y)) <= radius)
        if hit and g_map.isSightClear(center, p) then
            local damage = effectiveDamage(action, player, monster)
            if damage > 0 then
                score, count = score + damage, count + 1
            end
        end
    end
    -- Ultimate area spells consume twice the attack cooldown of a wave or rune.
    return count >= (action.radius and 3 or 2) and score / (action.radius and 2 or 1) or 0
end

function castCombatRotation(player, target, spectators, grouped, runeElement)
    local now = g_clock.millis()
    if now < nextAttack or now < (groupReady[1] or 0) then return end
    local rotation = player:isDruid() and definitions.druid or (player:isSorcerer() and definitions.sorcerer)
    if not rotation then return end

    local origin, center = player:getPosition(), target:getPosition()
    local inRange = withinRuneRange(origin, center)
    local best, facing, bestScore = nil, nil, 0
    local function consider(action, score, direction)
        if score > bestScore then best, facing, bestScore = action, direction, score end
    end
    if grouped then
        local monsters = {}
        for _, creature in ipairs(spectators) do
            local position = creature:getPosition()
            if position and position.z == origin.z and creature:isMonster() and not creature:isDead() then
                monsters[#monsters + 1] = creature
            end
        end
        for _, action in ipairs(rotation.group) do
            if ready(action, player, now) then
                if action.wave then
                    for _, direction in ipairs(cardinalDirections) do
                        consider(action, scoreGroup(action, player, origin, monsters, direction), direction)
                    end
                else
                    consider(action, scoreGroup(action, player, origin, monsters))
                end
            end
        end
        if inRange then
            for _, action in ipairs(areaRunes) do
                if (not runeElement or runeElement == action.element) and ready(action, player, now) then
                    consider(action, scoreGroup(action, player, center, monsters))
                end
            end
        end
    elseif inRange then
        if ready(suddenDeath, player, now) then
            consider(suddenDeath, effectiveDamage(suddenDeath, player, target))
        end
        if math.max(math.abs(center.x - origin.x), math.abs(center.y - origin.y)) <= 3 then
            for _, action in ipairs(rotation.single) do
                if ready(action, player, now) then
                    consider(action, effectiveDamage(action, player, target))
                end
            end
        end
    end
    if not best then return end
    nextAttack = now + 220
    if best.rune then
        g_game.useInventoryItemWith(best.rune, target)
    else
        if facing and player:getDirection() ~= facing then g_game.turn(facing) end
        g_game.talk(best.words)
    end
end
