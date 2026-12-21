local expeditions = {}
local configured, ledgers, pendingLoot = {}, {}, {}
local stock = dofile("data/libs/frstt_sp_market_stock.lua")
local money = {[3031] = 1, [3035] = 100, [3043] = 10000}
local steps = {
    [DIRECTION_NORTH] = {0, -1}, [DIRECTION_EAST] = {1, 0},
    [DIRECTION_SOUTH] = {0, 1}, [DIRECTION_WEST] = {-1, 0},
    [DIRECTION_NORTHEAST] = {1, -1}, [DIRECTION_SOUTHEAST] = {1, 1},
    [DIRECTION_SOUTHWEST] = {-1, 1}, [DIRECTION_NORTHWEST] = {-1, -1},
}

local function distance(a, b)
    return math.max(math.abs(a.x - b.x), math.abs(a.y - b.y))
end

local function encode(items)
    local entries = {}
    for id, count in pairs(items) do entries[#entries + 1] = id .. ":" .. count end
    return table.concat(entries, ",")
end

local function decode(text)
    local items = {}
    for id, count in text:gmatch("(%d+):(%d+)") do items[tonumber(id)] = tonumber(count) end
    return items
end

function expeditions.load(routes, settings)
    stock.configure(settings)
    db.query([[CREATE TABLE IF NOT EXISTS frstt_sp_resident_expeditions (
        name VARCHAR(80) PRIMARY KEY, wallet BIGINT UNSIGNED NOT NULL,
        potions SMALLINT UNSIGNED NOT NULL, runes SMALLINT UNSIGNED NOT NULL,
        kills INT UNSIGNED NOT NULL, trips INT UNSIGNED NOT NULL, sold BIGINT UNSIGNED NOT NULL,
        loot TEXT NOT NULL, depot TEXT NOT NULL)]])
    local rows = db.storeQuery("SELECT * FROM frstt_sp_resident_expeditions")
    if rows then
        repeat
            local name = Result.getString(rows, "name")
            ledgers[name] = {
                wallet = Result.getNumber(rows, "wallet"), potions = Result.getNumber(rows, "potions"),
                runes = Result.getNumber(rows, "runes"), kills = Result.getNumber(rows, "kills"),
                trips = Result.getNumber(rows, "trips"), sold = Result.getNumber(rows, "sold"),
                loot = decode(Result.getString(rows, "loot")), depot = decode(Result.getString(rows, "depot")),
            }
        until not Result.next(rows)
        Result.free(rows)
    end
    for _, route in ipairs(routes) do
        for _, path in ipairs({route.outbound, route.inbound, route.depot}) do
            for i, point in ipairs(path) do path[i] = Position(point[1], point[2], point[3]) end
        end
        route.shop = route.charter and Position(unpack(route.charter)) or route.outbound[1]
        configured[route.town] = configured[route.town] or {}
        local town = configured[route.town]
        town[#town + 1] = route
    end
end

function expeditions.save()
    local values, saved = {}, {}
    for key, data in pairs(ledgers) do
        if data.dirty then
            values[#values + 1] = string.format("(%s,%.0f,%d,%d,%d,%d,%.0f,%s,%s)",
                db.escapeString(key), data.wallet, data.potions, data.runes, data.kills, data.trips, data.sold,
                db.escapeString(encode(data.loot)), db.escapeString(encode(data.depot)))
            saved[#saved + 1] = data
        end
    end
    if #values == 0 then return true end
    if db.query("INSERT INTO frstt_sp_resident_expeditions (name,wallet,potions,runes,kills,trips,sold,loot,depot)"
        .. " VALUES " .. table.concat(values, ",") .. [[ ON DUPLICATE KEY UPDATE wallet=VALUES(wallet),
            potions=VALUES(potions), runes=VALUES(runes), kills=VALUES(kills), trips=VALUES(trips),
            sold=VALUES(sold), loot=VALUES(loot), depot=VALUES(depot)]]) then
        for _, data in ipairs(saved) do data.dirty = nil end
        return true
    end
    return false
end

local function assign(resident, route, order)
    local key = resident.rankingKey
    local data = ledgers[key] or {
        wallet = 3000 + resident.score.level * 20, potions = 0, runes = 0,
        kills = 0, trips = 0, sold = 0, loot = {}, depot = {},
    }
    ledgers[key] = data
    resident.expedition = {
        route = route, data = data, sellOffset = order % 2, due = systemTime() + 3000 + order * 4200,
    }
end

function expeditions.attach(town, residents, start)
    local count = 0
    local routes = configured[town] or {}
    table.sort(routes, function(a, b)
        if a.tier ~= b.tier then return a.tier > b.tier end
        return a.outbound[#a.outbound].z > b.outbound[#b.outbound].z
    end)
    for _, route in ipairs(routes) do
        local selected, stepsToShop
        local underground = route.outbound[#route.outbound].z > 7
        for i = start, #residents do
            local resident = residents[i]
            local shop = route.shop
            local level = resident.score.level
            local tier = level >= 650 and 4 or (level >= 150 and 3 or (level >= 31 and 2 or 1))
            local eligible = tier == route.tier or (not underground and tier <= route.tier + 1 and tier >= route.tier)
            if eligible and not resident.expedition and resident.home.z == shop.z and distance(resident.home, shop) <= 25 then
                local npc = Npc(resident.id)
                local path = npc and npc:getPathTo(shop, 0, 1, true, true, 35)
                if path and (not stepsToShop or #path < stepsToShop) then
                    selected, stepsToShop = resident, #path
                end
            end
        end
        if selected then
            assign(selected, route, count)
            count = count + 1
        end
    end
    return count
end

function expeditions.discover(resident, npc, combatTile, open, radius)
    if not npc then return false end
    local home = npc:getPosition()
    local candidates = {}
    for _, creature in ipairs(Game.getSpectators(home, false, false, radius, radius, radius, radius)) do
        if creature:isMonster() and not creature:getMaster() and not creature:getName():find("FRSTT ", 1, true) then
            local spot = creature:getPosition()
            if spot.z == home.z and combatTile(spot) then candidates[#candidates + 1] = spot end
        end
    end
    table.sort(candidates, function(a, b) return distance(a, home) < distance(b, home) end)
    for index = 1, math.min(16, #candidates) do
        local path = npc:getPathTo(candidates[index], 2, 4, true, true, radius)
        if path and #path >= 6 then
            local points, position = {}, home
            for step = #path, 1, -1 do
                local offset = steps[path[step]]
                position = Position(position.x + offset[1], position.y + offset[2], position.z)
                points[#points + 1] = position
            end
            if open(position, false, false) and combatTile(position) then
                local outbound, inbound = {}, {}
                for i = 1, #points do
                    outbound[i] = points[i]
                    inbound[i] = points[#points - i + 1]
                end
                inbound[#inbound + 1] = home
                assign(resident, {tier = 1, shop = home, outbound = outbound, inbound = inbound, depot = {home}}, 0)
                return true
            end
        end
    end
    return false
end

function expeditions.assignHuntingGround(resident, tier)
    local home = resident.home
    assign(resident, {tier = tier, shop = home, outbound = {home}, inbound = {home}, depot = {home}}, 0)
end

local function travel(trip, phase, path)
    trip.phase, trip.path = phase, path
    trip.index = 1
    trip.navigation, trip.blocked = nil, 0
end

local function walk(npc, position, direction, open, stairs)
    local offset = steps[direction]
    if not offset then return end
    local target = Position(position.x + offset[1], position.y + offset[2], position.z)
    local tile = stairs and Tile(target)
    if (tile and tile:hasFlag(TILESTATE_FLOORCHANGE) and not tile:getHouse())
        or open(target, true, false) then
        npc:move(direction)
    end
end

function expeditions.walkDelay(npc, diagonal)
    local tile = npc:getTile()
    local ground = tile and tile:getGround()
    local terrain = ground and ground:getType():getSpeed() or 150
    local speed = math.max(1, math.floor(857.36 * math.log(npc:getSpeed() + 261.29) - 4795.01 + 0.5))
    local duration = math.max(100, math.ceil(20 * terrain / speed) * 50)
    return diagonal and duration * 3 or duration
end

local function move(npc, trip, open)
    local position = npc:getPosition()
    local target = trip.path[trip.index]
    local landing = trip.path[trip.index + 1]
    if target and landing and target.z ~= landing.z and position == landing then trip.index = trip.index + 1 end
    target = trip.path[trip.index]
    while target and position == target do
        trip.index = trip.index + 1
        trip.navigation = nil
        target = trip.path[trip.index]
    end
    if not target then return true end

    local direction
    local nextPoint = trip.path[trip.index + 1]
    local stairs = nextPoint and nextPoint.z ~= target.z
    if position.z == target.z and distance(position, target) == 1 and (stairs or open(target, true, false)) then
        for key, offset in pairs(steps) do
            if position.x + offset[1] == target.x and position.y + offset[2] == target.y then
                direction = key
                break
            end
        end
    else
        if not trip.navigation then trip.navigation = npc:getPathTo(target, 0, 0, true, true, 32) or {} end
        direction = table.remove(trip.navigation)
    end
    if direction then walk(npc, position, direction, open, stairs) end
    if npc:getPosition() ~= position then
        trip.blocked = 0
        local offset = steps[direction]
        trip.delay = expeditions.walkDelay(npc, offset[1] ~= 0 and offset[2] ~= 0)
    else
        trip.navigation = nil
        trip.blocked = trip.blocked + 1
        if trip.blocked == 6 and not stairs and trip.path[trip.index + 3]
            and trip.path[trip.index + 3].z == position.z then
            trip.index = trip.index + 3
        end
    end
    return false
end

local function purchase(trip, level)
    local data = trip.data
    local potionPrice = level >= 80 and 158 or 56
    local runePrice = level >= 50 and 64 or 4
    local potions = math.min(math.max(0, 4 - data.potions), math.floor(data.wallet / potionPrice))
    data.wallet = data.wallet - potions * potionPrice
    data.potions = data.potions + potions
    local runes = math.min(math.max(0, 10 - data.runes), math.floor(data.wallet / runePrice))
    data.wallet = data.wallet - runes * runePrice
    data.runes = data.runes + runes
    data.dirty = true
    return data.potions > 0 and data.runes > 0
end

local function deposit(trip)
    local data = trip.data
    local sell = stock.enabled() and ((data.trips + trip.sellOffset) % 2 == 0 or data.wallet < 400)
    for id, count in pairs(data.loot) do
        if money[id] then
            data.wallet = data.wallet + count * money[id]
        else
            data.depot[id] = (data.depot[id] or 0) + count
        end
    end
    data.trips, data.loot, data.dirty = data.trips + 1, {}, true
    if not sell then return end

    local offers = 0
    for id, stored in pairs(data.depot) do
        local reference = stock.price(id)
        if reference then
            local count = math.min(stored, 1000)
            data.depot[id] = stored > count and stored - count or nil
            data.dirty = true
            -- Persist the debit before creating a native offer so a restart cannot list the same loot twice.
            if not expeditions.save() or not stock.list(id, count, math.floor(reference * 1.04)) then
                data.depot[id], data.dirty = stored, true
                break
            end
            local earnings = count * reference
            data.wallet, data.sold, data.dirty = data.wallet + earnings, data.sold + earnings, true
            offers = offers + 1
            if offers == 8 then break end
        end
    end
    expeditions.save()
end

local function shouldDeposit(data)
    if next(data.loot) then return true end
    if stock.enabled() and data.wallet < 400 then
        for id in pairs(data.depot) do
            if stock.price(id) then return true end
        end
    end
    return false
end

local function charter(npc, destination, open)
    if not open(destination, true, false) then return false end
    local source = npc:getPosition()
    if not npc:teleportTo(destination) then return false end
    source:sendMagicEffect(CONST_ME_TELEPORT)
    destination:sendMagicEffect(CONST_ME_TELEPORT)
    return true
end

local loot = EventCallback("FrsttSpExpeditionLoot")
function loot.monsterOnDropLoot(monster, corpse)
    local id = monster:getId()
    local trip = pendingLoot[id]
    if not trip then return end
    pendingLoot[id] = nil
    if corpse:getCorpseOwner() ~= 0 then return end
    local pos = corpse:getPosition()
    corpse:setCustomAttribute("frstt_sp_expedition_corpse", id)
    addEvent(function(position, marker)
        local tile = Tile(position)
        for _, item in ipairs(tile and tile:getItems() or {}) do
            if item:isContainer() and item:getCustomAttribute("frstt_sp_expedition_corpse") == marker
                and item:getCorpseOwner() == 0 then
                for _, drop in ipairs(item:getItems()) do
                    local itemId, count = drop:getId(), drop:getCount()
                    if drop:remove() then
                        trip.data.loot[itemId] = (trip.data.loot[itemId] or 0) + count
                    end
                end
                item:removeCustomAttribute("frstt_sp_expedition_corpse")
                trip.data.dirty = true
                break
            end
        end
    end, 80, pos, id)
end
loot:register()

local function hunt(resident, npc, now, open, combatTile, award)
    local trip, position = resident.expedition, npc:getPosition()
    local data = trip.data
    local camp = trip.route.outbound[#trip.route.outbound]
    local target = trip.target and Monster(trip.target)
    if not target or target:getHealth() ~= trip.targetHealth then
        local nearest = 12
        target, trip.target = nil, nil
        for _, creature in ipairs(Game.getSpectators(position, false, false, 10, 10, 10, 10)) do
            local spot = creature:getPosition()
            if creature:isMonster() and not creature:getName():find('FRSTT ', 1, true)
                and (not trip.route.monsters or trip.route.monsters[creature:getName():lower()])
                and creature:getHealth() == creature:getMaxHealth() and not creature:getTarget()
                and not creature:getMaster() and not next(creature:getDamageMap())
                and distance(spot, camp) <= 11 and distance(spot, position) < nearest and combatTile(spot) then
                target, nearest = creature, distance(spot, position)
            end
        end
    end
    if not target or target:getTarget() or next(target:getDamageMap()) then
        trip.target = nil
        trip.next = now + 850
        return
    end
    local destination = target:getPosition()
    if not combatTile(position) or not combatTile(destination) then return end
    if distance(position, destination) > 4 or not position:isSightClear(destination) then
        local approach = npc:getPathTo(destination, 2, 3, true, true, 15)
        if approach and #approach > 0 then walk(npc, position, approach[#approach], open) end
        return
    end

    local damage = math.max(16, math.min(resident.damage, target:getMaxHealth() * 0.65),
        target:getMaxHealth() * (trip.route.tier >= 3 and 0.20 or 0.10))
    local hit = math.floor(damage * math.random(90, 115) / 100)
    local lethal = target:getHealth() <= hit
    local id, experience = target:getId(), target:getType():experience()
    if lethal then pendingLoot[id] = trip end
    position:sendDistanceEffect(destination, resident.vocation.shoot)
    if target:addHealth(-hit, resident.vocation.combat) then
        data.runes = data.runes - 1
        if data.runes % 3 == 0 then
            data.potions = math.max(0, data.potions - 1)
            position:sendMagicEffect(CONST_ME_MAGIC_BLUE)
        end
        data.dirty = true
        destination:sendMagicEffect(resident.vocation.impact)
        if lethal and target:getHealth() <= 0 then
            data.kills = data.kills + 1
            trip.sessionKills = trip.sessionKills + 1
            award(resident, experience, false)
            trip.target = nil
            -- A corpse may be withheld by another world rule.
            addEvent(function(monsterId) pendingLoot[monsterId] = nil end, 1200, id)
        else
            pendingLoot[id] = nil
            trip.target, trip.targetHealth = id, target:getHealth()
        end
    else
        pendingLoot[id] = nil
    end
    trip.next = now + math.random(1000, 1600)
end

function expeditions.step(resident, npc, now, open, combatTile, award)
    local trip = resident.expedition
    if not trip then return false end
    if not trip.phase then
        if now < trip.due then return false end
        if shouldDeposit(trip.data) then
            travel(trip, "depot", trip.route.depot)
        else
            travel(trip, "shop", {trip.route.shop})
        end
    end
    if now < (trip.next or 0) then return true end
    trip.next, trip.delay = now + 160, nil
    if trip.phase == "hunt" then
        if trip.sessionKills >= 3 or trip.data.runes == 0 or trip.data.potions == 0 or now >= trip.huntUntil then
            travel(trip, "return", trip.route.inbound)
        else
            hunt(resident, npc, now, open, combatTile, award)
        end
    elseif move(npc, trip, open) then
        if trip.phase == "shop" then
            if purchase(trip, resident.score.level) then
                if trip.route.charter then
                    travel(trip, "charter", trip.route.depot)
                else
                    travel(trip, "outbound", trip.route.outbound)
                end
                trip.next = now + 1700
            else
                trip.phase, trip.due = nil, now + 45000
            end
        elseif trip.phase == "charter" then
            if charter(npc, trip.route.outbound[1], open) then travel(trip, "outbound", trip.route.outbound) end
        elseif trip.phase == "outbound" then
            trip.phase, trip.sessionKills, trip.huntUntil = "hunt", 0, now + 38000
        elseif trip.phase == "return" then
            if not trip.route.charter then
                travel(trip, "depot", trip.route.depot)
            elseif charter(npc, trip.route.depot[#trip.route.depot], open) then
                travel(trip, "depot", {trip.route.depot[#trip.route.depot]})
            end
        elseif trip.phase == "depot" then
            deposit(trip)
            trip.phase, trip.due = nil, now + math.random(14000, 38000)
        end
    elseif trip.blocked >= 32 then
        -- Keep the current leg when the crossing is crowded so the resident can resume it.
        trip.blocked, trip.next = 0, now + 2500
    elseif trip.delay then
        trip.next = now + trip.delay
    end
    return true
end

return expeditions
