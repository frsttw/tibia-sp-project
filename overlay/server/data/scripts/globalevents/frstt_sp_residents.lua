local ranking = dofile("data/libs/frstt_sp_resident_ranking.lua")
local expeditions = dofile("data/libs/frstt_sp_expeditions.lua")

local settings = dofile("data/libs/frstt_sp_resident_settings.lua")
local firstNames = {"Aster", "Briar", "Cinder", "Dune", "Ember", "Fern", "Gale", "Lark",
    "Moss", "Reed", "River", "Rowan", "Sable", "Sorrel", "Vale", "Wren"}
local bynames = {"Amber", "Brook", "Cairn", "Dawn", "Fallow", "Flint", "Grove", "Hollow",
    "Juniper", "Marsh", "Mist", "Quill", "Ridge", "Stone", "Thorn", "Willow"}

local habits = {
    { speed = 420 },
    { speed = 335, mounted = true },
    { speed = 275 },
}
local mounts = { 368, 369, 370, 372, 377, 392, 401, 405, 421, 426, 437, 438 }
local outfits = { 128, 129, 130, 131, 132, 133, 134, 136, 137, 138, 139, 140, 141, 142, 144, 145, 148, 149 }
local progress = {
    { min = 8, max = 30, speed = 0.82, damage = 13 },
    { min = 31, max = 149, speed = 0.94, damage = 65 },
    { min = 150, max = 649, speed = 1.10, damage = 245 },
    { min = 650, max = 3200, speed = 1.27, damage = 920 }
}
local vocations = {
    { name = "Knight", id = 1, combat = COMBAT_PHYSICALDAMAGE, shoot = CONST_ANI_WHIRLWINDSWORD, impact = CONST_ME_HITAREA },
    { name = "Ranger", id = 2, combat = COMBAT_PHYSICALDAMAGE, shoot = CONST_ANI_ARROW, impact = CONST_ME_HITAREA },
    { name = "Druid", id = 4, combat = COMBAT_ICEDAMAGE, shoot = CONST_ANI_ICE, impact = CONST_ME_ICEATTACK },
    { name = "Sorcerer", id = 3, combat = COMBAT_FIREDAMAGE, shoot = CONST_ANI_FIRE, impact = CONST_ME_FIREATTACK }
}
local guilds = { "Blackbriar", "Cinder Watch", "Eastwind", "Oakward", "River Guard" }
local colors = { 12, 27, 39, 57, 68, 83, 95, 114 }
local directions = { DIRECTION_NORTH, DIRECTION_EAST, DIRECTION_SOUTH, DIRECTION_WEST }
local offsets = { {0, -1}, {1, 0}, {0, 1}, {-1, 0} }
local routeOffsets = {
    [DIRECTION_NORTH] = {0, -1}, [DIRECTION_EAST] = {1, 0},
    [DIRECTION_SOUTH] = {0, 1}, [DIRECTION_WEST] = {-1, 0},
    [DIRECTION_NORTHEAST] = {1, -1}, [DIRECTION_SOUTHEAST] = {1, 1},
    [DIRECTION_SOUTHWEST] = {-1, 1}, [DIRECTION_NORTHWEST] = {-1, -1},
}
local residents = {}
local duelists = {}
local cityDistricts = {}
local districtRadius = 8
local residentTarget = settings.maxResidents

local function distance(a, b)
    return math.max(math.abs(a.x - b.x), math.abs(a.y - b.y))
end

local function at(position, dx, dy)
    return Position(position.x + dx, position.y + dy, position.z)
end

local function addCityDistrict(center)
    local districts = cityDistricts[center.z] or {}
    districts[#districts + 1] = center
    cityDistricts[center.z] = districts
end

local function isCombatTile(position)
    local tile = Tile(position)
    if not tile or tile:hasFlag(TILESTATE_PROTECTIONZONE) or tile:hasFlag(TILESTATE_NOPVPZONE) then
        return false
    end
    for _, center in ipairs(cityDistricts[position.z] or {}) do
        if distance(position, center) <= districtRadius then return false end
    end
    return true
end

local function openTile(position, checkCreature, protectedOnly)
    local tile = Tile(position)
    return tile and (not protectedOnly or tile:hasFlag(TILESTATE_PROTECTIONZONE))
        and not tile:getHouse() and not tile:hasFlag(TILESTATE_TELEPORT)
        and tile:isWalkable(false, checkCreature, true, true)
end

local function lobbyFloor(position, center, checkCreature, protectedOnly)
    local range = distance(position, center)
    if range < 2 or range > districtRadius or not openTile(position, checkCreature, protectedOnly) then return false end
    local exits = 0
    for _, offset in ipairs(offsets) do
        if openTile(at(position, offset[1], offset[2]), false, protectedOnly) then exits = exits + 1 end
    end
    return exits >= 3
end

local function residentTitle(name, level, vocation, guild)
    local title = string.format("FRSTT %s\nLv. %d %s", name, level, vocation.name)
    return guild and title .. " · " .. guild or title
end

local function useScriptedMovement()
    return true
end

local function registerResident(index, habit, rank, canDuel)
    local first = (index - 1) % #firstNames + 1
    local last = math.floor((index - 1) / #firstNames) % #bynames + 1
    local name = firstNames[first] .. " " .. bynames[(last + first * 7 - 1) % #bynames + 1]
    local key = "resident-" .. index
    local level = math.random(rank.min, rank.max)
    local vocation = vocations[(index - 1 + math.floor((index - 1) / #vocations)) % #vocations + 1]
    local score = ranking.resident(name, level, vocation.id, key)
    level = score.level
    local guild = level >= 31 and index % 3 ~= 0 and guilds[(math.floor(index / 3) % #guilds) + 1]
    local title = residentTitle(name, level, vocation, guild)
    local health = canDuel and (150 + level * (vocation.name == "Knight" and 12 or 8)) or 100
    local definition = {
        name = title, description = title:gsub("\n", " — "),
        health = health, maxHealth = health, speed = math.floor(habit.speed * rank.speed),
        outfit = {
            lookType = outfits[(index - 1) % #outfits + 1],
            lookHead = colors[index % #colors + 1],
            lookBody = colors[(index + 2) % #colors + 1],
            lookLegs = colors[(index + 4) % #colors + 1],
            lookFeet = colors[(index + 6) % #colors + 1],
            lookAddons = level >= 150 and index % 4 or 0,
            lookMount = habit.mounted and level >= 31 and mounts[(math.floor(index / #habits) % #mounts) + 1] or 0
        }
    }
    if canDuel then
        definition.flags = { attackable = true, hostile = false, pushable = false }
        definition.events = { "FrsttSpResidentDamage", "FrsttSpResidentDeath" }
        local residentType = Game.createMonsterType(title)
        residentType:register(definition)
        -- Canary can follow targets even with hostile disabled. The resident timer owns movement and combat.
        residentType.onAppear = useScriptedMovement
        residentType.onMove = useScriptedMovement
        residentType.onThink = useScriptedMovement
    else
        definition.speechBubble = SPEECHBUBBLE_NONE
        definition.walkInterval, definition.walkRadius = 0, 0
        definition.flags = { floorchange = true }
        Game.createNpcType(title):register(definition)
    end
    return title, name, vocation, guild, score, key
end

local function refreshResidentTitle(resident, creature)
    local title = residentTitle(resident.baseName, resident.score.level, resident.vocation, resident.guild)
    creature:setName(title, title:gsub("\n", " — "))
end

local function awardResident(resident, amount, victory)
    if ranking.gain(resident, amount, victory) and resident.canDuel then
        local creature = resident.id and Monster(resident.id)
        if creature then refreshResidentTitle(resident, creature) end
    end
end

local function residentVictory(winner)
    awardResident(winner, ranking.huntYield(winner) * 3, true)
end

local function summonResident(resident)
    if resident.canDuel then
        local creature = Game.createMonster(resident.name, resident.home)
        if not creature then return end
        creature:setIdle(true)
        resident.id = creature:getId()
        duelists[resident.id] = resident
        refreshResidentTitle(resident, creature)
        return creature
    end
    local npc = Game.createNpc(resident.name, resident.home)
    if not npc then return end
    npc:setMasterPos(resident.home)
    resident.id = npc:getId()
    return npc
end

local function addResident(index, habit, rank, position, center, hunting, exploring)
    local inProtection = Tile(position):hasFlag(TILESTATE_PROTECTIONZONE)
    local canDuel = settings.duels and (hunting or exploring) and Game.getWorldType() ~= WORLD_TYPE_NO_PVP
    local name, baseName, vocation, guild, score, rankingKey = registerResident(index, habit, rank, canDuel)
    local resident = {
        name = name, baseName = baseName, vocation = vocation, guild = guild, score = score, rankingKey = rankingKey,
        home = position, center = center, habit = habit,
        protectedOnly = inProtection, canDuel = canDuel, exploring = exploring,
        startsFights = canDuel and index % 4 == 0,
        damage = rank.damage, nextStep = systemTime() + math.random(2000, 8000)
    }
    if not summonResident(resident) then return false end
    residents[#residents + 1] = resident
    return true
end

local function startDuel(resident, target, now, retaliating)
    resident.duelTarget, resident.duelUntil = target:getId(), now + 16000
    resident.retaliating = retaliating
    resident.nextStep = math.min(resident.nextStep, now + 250)
end

local function onResidentDamage(creature, attacker, primary, primaryType, secondary, secondaryType)
    local resident = duelists[creature:getId()]
    local player = attacker and (attacker:isPlayer() and attacker or attacker:getMaster())
    if resident and player and player:isPlayer() and settings.isLocalPlayer(player) and primaryType ~= COMBAT_HEALING
        and (primary ~= 0 or secondary ~= 0) and isCombatTile(creature:getPosition())
        and isCombatTile(player:getPosition()) then
        startDuel(resident, player, systemTime(), true)
    end
    return primary, primaryType, secondary, secondaryType
end
local residentDamage = CreatureEvent("FrsttSpResidentDamage")
residentDamage.onHealthChange = onResidentDamage
residentDamage:register()

local residentDeath = CreatureEvent("FrsttSpResidentDeath")
function residentDeath.onDeath(creature)
    local id = creature:getId()
    local resident = duelists[id]
    if resident then
        if resident.duelWinner then residentVictory(resident.duelWinner) end
        duelists[id] = nil
        resident.id, resident.duelTarget, resident.nextAttack = nil, nil, nil
        resident.duelWinner = nil
        resident.nextStep = systemTime() + 45000
    end
    return true
end
residentDeath:register()

local function point(value)
    return Position(value[1], value[2], value[3])
end

local function populate()
    expeditions.load(settings.expeditions, settings)
    local towns = Game.getTowns()
    table.sort(towns, function(a, b) return a:getId() < b:getId() end)
    for _, town in ipairs(towns) do
        addCityDistrict(town:getTemplePosition())
        for _, landmark in ipairs(settings.landmarks[town:getId()] or {}) do
            addCityDistrict(point(landmark))
        end
    end
    local index = 0
    for _, town in ipairs(towns) do
        if #residents >= residentTarget then break end
        local temple = town:getTemplePosition()
        local districts = {temple}
        for _, landmark in ipairs(settings.landmarks[town:getId()] or {}) do
            districts[#districts + 1] = point(landmark)
        end
        local firstResident = #residents + 1
        local stops, used = {}, {}
        for _, center in ipairs(districts) do
            for _, offset in ipairs(offsets) do
                for radius = 4, 12, 4 do
                    local position = at(center, radius * offset[1], radius * offset[2])
                    if openTile(position, false, false) then stops[#stops + 1] = position end
                end
            end

            local placed = 0
            for radius = 3, districtRadius do
                for _, offset in ipairs(offsets) do
                    local position = at(center, radius * offset[1], radius * offset[2])
                    local key = ("%d:%d:%d"):format(position.x, position.y, position.z)
                    if placed < settings.residentsPerDistrict and #residents < residentTarget and not used[key]
                        and lobbyFloor(position, center, true, false) then
                        index = index + 1
                        local rank = progress[(index - 1) % #progress + 1]
                        local habit = habits[(index - 1) % #habits + 1]
                        if addResident(index, habit, rank, position, center) then
                            residents[#residents].cityStops = stops
                            used[key] = true
                            placed = placed + 1
                        end
                    end
                end
            end
        end
        local trips = expeditions.attach(town:getId(), residents, firstResident)
        if trips == 0 and settings.discoverHunts and residents[firstResident] then
            expeditions.discover(residents[firstResident], Npc(residents[firstResident].id), isCombatTile, openTile, settings.huntRadius)
        end
    end
    for _, group in ipairs({{settings.hunts, true}, {settings.explorers, false}}) do
        for _, route in ipairs(group[1]) do
            if #residents >= residentTarget then break end
            local center = point(route)
            local rank = progress[route[4] or 1]
            for _, offset in ipairs(offsets) do
                local position = at(center, offset[1] * 4, offset[2] * 4)
                if rank and isCombatTile(position) and lobbyFloor(position, center, true, false) then
                    index = index + 1
                    if addResident(index, habits[(index - 1) % #habits + 1], rank, position, center, group[2], not group[2]) then
                        if group[2] then expeditions.assignHuntingGround(residents[#residents], route[4] or 1) end
                        break
                    end
                end
            end
        end
    end
end

local function face(creature, position, destination)
    local dx, dy = destination.x - position.x, destination.y - position.y
    creature:setDirection(math.abs(dx) > math.abs(dy) and (dx > 0 and DIRECTION_EAST or DIRECTION_WEST)
        or (dy > 0 and DIRECTION_SOUTH or DIRECTION_NORTH))
end

local function cityStep(resident, npc, now)
    local position = npc:getPosition()
    local route = resident.cityRoute
    if not route or #route == 0 then
        local stops = resident.cityStops
        local start = math.random(math.max(1, #stops))
        for i = 0, #stops - 1 do
            local target = stops[(start + i - 1) % #stops + 1]
            local range = distance(position, target)
            if target.z == position.z and range >= 6 and range <= 34 then
                local path = npc:getPathTo(target, 0, 1, true, true, 42)
                if path and #path >= 5 then
                    route = path
                    resident.cityRoute = path
                    break
                end
            end
        end
        if not route or #route == 0 then
            local first = math.random(#offsets)
            for i = 0, #offsets - 1 do
                local offset = offsets[(first + i - 1) % #offsets + 1]
                local target = at(position, offset[1] * 8, offset[2] * 8)
                if distance(target, resident.center) <= 24 and openTile(target, false, false) then
                    local path = npc:getPathTo(target, 0, 1, true, true, 15)
                    if path and #path >= 5 then
                        route = path
                        resident.cityRoute = path
                        break
                    end
                end
            end
        end
        if not route or #route == 0 then
            resident.nextStep = now + math.random(850, 2400)
            return
        end
    end

    -- Canary returns the first walking direction at the end of the path.
    local direction = table.remove(route)
    local offset = routeOffsets[direction]
    local target = at(position, offset[1], offset[2])
    if openTile(target, true, false) then npc:move(direction) end
    if npc:getPosition() == position then
        resident.cityRoute = nil
        resident.nextStep = now + math.random(350, 900)
    elseif #route == 0 then
        resident.nextStep = now + math.random(1400, 5300)
    else
        resident.nextStep = now + expeditions.walkDelay(npc, offset[1] ~= 0 and offset[2] ~= 0)
    end
end

local function duel(resident, creature, now)
    local target = resident.duelTarget and Creature(resident.duelTarget)
    if not target or target:getHealth() <= 0 or (target:isPlayer() and not settings.isLocalPlayer(target)) then
        resident.duelTarget = nil
        return false
    end
    local origin, destination = creature:getPosition(), target:getPosition()
    local rival = duelists[target:getId()]
    local targetLevel = rival and rival.score.level or (target:isPlayer() and target:getLevel())
    if now >= resident.duelUntil or origin.z ~= destination.z or distance(origin, destination) > 7
        or not isCombatTile(origin) or not isCombatTile(destination)
        or not targetLevel or (not resident.retaliating and targetLevel >= resident.score.level) then
        resident.duelTarget = nil
        return false
    end
    if now >= (resident.nextAttack or 0) and origin:isSightClear(destination) then
        local vocation, damage = resident.vocation, resident.damage
        face(creature, origin, destination)
        origin:sendDistanceEffect(destination, vocation.shoot)
        if rival then
            local hit = math.max(damage, math.floor(target:getMaxHealth() * 0.15))
            local lethal = target:getHealth() <= hit
            if lethal then rival.duelWinner = resident end
            if target:addHealth(-hit, vocation.combat) and not lethal and not rival.duelTarget then
                startDuel(rival, creature, now, true)
            end
            destination:sendMagicEffect(vocation.impact)
        else
            doTargetCombatHealth(creature, target, vocation.combat, -damage, -math.floor(damage * 1.4), vocation.impact)
        end
        resident.nextAttack = now + math.random(1350, 2200)
    end
    resident.nextStep = now + 250
    return true
end

local function challengeNearbyPlayer(resident, creature, now)
    if not resident.startsFights or now < (resident.nextChallenge or 0) then return false end
    resident.nextChallenge = now + math.random(12000, 22000)
    local origin = creature:getPosition()
    if not isCombatTile(origin) then return false end
    for _, player in ipairs(Game.getSpectators(origin, false, true, 4, 4, 4, 4)) do
        local destination = player:getPosition()
        if settings.isLocalPlayer(player) and player:getHealth() > 0 and player:getLevel() < resident.score.level
            and isCombatTile(destination) and origin:isSightClear(destination) then
            startDuel(resident, player, now)
            return true
        end
    end
    return false
end

local startup = GlobalEvent("FrsttSpResidents")
function startup.onStartup()
    if not settings.enabled or residentTarget == 0 or not settings.isLocal() then return true end
    ranking.load()
    addEvent(function()
        populate()
    end, 1500)
    return true
end
startup:register()

local movement = GlobalEvent("FrsttSpResidentMovement")
function movement.onThink()
    local now = systemTime()
    local players = Game.getPlayers()
    local nearby = {}
    for _, player in ipairs(players) do
        if settings.isLocalPlayer(player) then nearby[#nearby + 1] = player:getPosition() end
    end
    if #nearby == 0 then return true end
    for _, resident in ipairs(residents) do
        local current = resident.id and Creature(resident.id)
        if resident.id and not current then
            duelists[resident.id] = nil
            resident.id = nil
        end
        if current and resident.expedition and not resident.duelTarget
            and not challengeNearbyPlayer(resident, current, now)
            and expeditions.step(resident, current, now, openTile, isCombatTile, awardResident) then
            goto nextResident
        end
        local npc
        if now >= resident.nextStep then
            if resident.duelTarget then npc = current end
            local anchor = current and current:getPosition() or resident.home
            for _, position in ipairs(nearby) do
                if npc then break end
                if position.z == anchor.z and distance(position, anchor) <= (resident.cityStops and 23 or 18) then
                    if current then
                        npc = current
                    elseif openTile(resident.home, true, resident.protectedOnly) then
                        npc = summonResident(resident)
                    end
                    break
                end
            end
        end
        if npc and not duel(resident, npc, now) and not challengeNearbyPlayer(resident, npc, now) then
            if resident.cityStops then
                cityStep(resident, npc, now)
            else
                local position = npc:getPosition()
                local start = resident.direction or math.random(#directions)
                for step = 0, #directions - 1 do
                    local i = (start + step - 1) % #directions + 1
                    local target = at(position, offsets[i][1], offsets[i][2])
                    local canEnter = not resident.canDuel or isCombatTile(target)
                    local onRoute = resident.exploring and distance(target, resident.center) <= 16
                        and openTile(target, true, false) or lobbyFloor(target, resident.center, true, resident.protectedOnly)
                    if canEnter and onRoute and distance(target, resident.home) <= (resident.exploring and 12 or 5) then
                        npc:move(directions[i])
                        resident.direction = i
                        break
                    end
                end
                if npc:getPosition() ~= position then
                    resident.nextStep = now + expeditions.walkDelay(npc, false)
                else
                    resident.direction = nil
                    resident.nextStep = now + math.random(400, 1100)
                end
            end
        elseif not npc and now >= resident.nextStep then
            resident.nextStep = now + 750
        end
        ::nextResident::
    end
    return true
end
movement:interval(150)
movement:register()

local activity = GlobalEvent("FrsttSpResidentActivity")
function activity.onThink()
    if #residents == 0 then return true end
    local now = systemTime()
    for _ = 1, 16 do
        local resident = residents[math.random(#residents)]
        local creature = resident.id and duelists[resident.id] and Monster(resident.id)
        if creature and not resident.duelTarget then
            local origin = creature:getPosition()
            if math.random(3) == 1 and isCombatTile(origin) then
                for _, opponent in ipairs(Game.getSpectators(origin, false, false, 5, 5, 5, 5)) do
                    local rival = duelists[opponent:getId()]
                    if rival and rival ~= resident and not rival.duelTarget
                        and rival.score.level < resident.score.level
                        and isCombatTile(opponent:getPosition()) and origin:isSightClear(opponent:getPosition()) then
                        startDuel(resident, opponent, now)
                        break
                    end
                end
            end
        end
    end
    ranking.save()
    expeditions.save()
    return true
end
activity:interval(12000)
activity:register()

local saveRank = GlobalEvent("FrsttSpResidentShutdown")
function saveRank.onShutdown()
    ranking.save()
    expeditions.save()
    return true
end
saveRank:register()

local leaders = TalkAction("!residents", "!residentes")
function leaders.onSay(player)
    if not settings.enabled or not settings.isLocalPlayer(player) then return false end
    local pt = player:kv():scoped("frstt-sp"):get("locale") == "pt"
    local rows = ranking.leaders()
    local window = ModalWindow({
        title = pt and "Residentes FRSTT" or "FRSTT Residents",
        message = pt and "Experiência e vitórias dos personagens simulados."
            or "Experience and wins for the simulated characters.",
    })
    for index = 1, math.min(20, #rows) do
        local row = rows[index]
        window:addChoice(("%d. %s | Lv. %d | %d XP | %d %s"):format(index, row.name, row.level,
            row.experience, row.wins, pt and "vitórias" or "wins"))
    end
    window:addButton(pt and "Fechar" or "Close")
    window:sendToPlayer(player)
    return false
end
leaders:groupType("normal")
leaders:register()
