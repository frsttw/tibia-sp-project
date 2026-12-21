local event = CreatureEvent("LocalHouseList")
local opcode, pageSize = 174, 12
local houses, towns

local function catalog()
    if houses then return end
    houses, towns = {}, {}
    local known = {}
    for _, house in ipairs(Game.getHouses()) do
        local town = house:getTown()
        if town and (not house.getClientId or house:getClientId() > 0) then
            houses[#houses + 1] = {house = house, town = town:getName(), townId = town:getId()}
            known[town:getId()] = town:getName()
        end
    end
    for id, name in pairs(known) do towns[#towns + 1] = {id = id, name = name} end
    table.sort(towns, function(a, b) return a.name < b.name end)
    table.sort(houses, function(a, b)
        if a.town ~= b.town then return a.town < b.town end
        return a.house:getName() < b.house:getName()
    end)
end

local function clean(text)
    return (text:gsub("[|\r\n]", " "))
end

local function stateFor(house, guid)
    local owner = house:getOwnerGuid()
    return owner == 0 and "free" or (owner == guid and "mine" or "occupied")
end

local function list(player, id, page, town, state, search)
    catalog()
    page, town = math.max(1, tonumber(page)), tonumber(town)
    local query = search:lower():sub(1, 80)
    local guid, found = player:getGuid(), {}
    for _, entry in ipairs(houses) do
        local house = entry.house
        if (town == 0 or town == entry.townId)
            and (entry.town .. " " .. house:getName()):lower():find(query, 1, true) then
            local current = stateFor(house, guid)
            if state == "all" or state == current then
                found[#found + 1] = table.concat({"house", house:getId(), clean(house:getName()), clean(entry.town),
                    house:getRent(), house:getTileCount(), current}, "|")
            end
        end
    end
    local pages = math.max(1, math.ceil(#found / pageSize))
    page = math.min(page, pages)
    local first = houses[1]
    local mode = first and type(first.house.tryLocalPurchase) == "function" and "buy" or "browse"
    local rows = {table.concat({"list", id, page, pages, #found, mode}, "|")}
    for _, city in ipairs(towns) do
        rows[#rows + 1] = table.concat({"town", city.id, clean(city.name)}, "|")
    end
    for i = (page - 1) * pageSize + 1, math.min(page * pageSize, #found) do
        rows[#rows + 1] = found[i]
    end
    player:sendExtendedOpcode(opcode, table.concat(rows, "\n"))
end

local function buy(player, requestId, id, offer)
    id, offer = tonumber(id), tonumber(offer)
    local function respond(reason)
        player:sendExtendedOpcode(opcode, "result|" .. requestId .. "|" .. reason)
    end
    if not id or id < 1 or id > 2147483647 or id % 1 ~= 0
        or not offer or offer < 1 or offer > 2000000000 or offer % 1 ~= 0 then
        respond("invalid")
        return
    end
    local now = os.time()
    if player:getStorageValue(918275) == now then
        respond("busy")
        return
    end
    player:setStorageValue(918275, now)
    local ok, success, reason = pcall(function()
        local house = House(id)
        if not house or type(house.tryLocalPurchase) ~= "function" then return false, "invalid" end
        return house:tryLocalPurchase(player, offer)
    end)
    if not ok then
        logger.error("Falha na compra de casa {}: {}", id, success)
        success, reason = false, "server"
    end
    respond(success and "ok" or (reason or "server"))
end

local function travel(player, id)
    local house = House(tonumber(id))
    local result = "destination"
    if not house or house:getOwnerGuid() ~= player:getGuid() then
        result = "owner"
    elseif player:isPzLocked() or (not player:getTile():hasFlag(TILESTATE_PROTECTIONZONE)
        and player:getCondition(CONDITION_INFIGHT)) then
        result = "combat"
    else
        local entrance = house:getExitPosition()
        local tile = Tile(entrance)
        if tile and tile:getGround() and player:teleportTo(entrance) then result = "home" end
    end
    player:sendExtendedOpcode(opcode, "travel|" .. result)
end

function event.onExtendedOpcode(player, received, buffer)
    if Game.convertIpToString(player:getIp()) ~= "127.0.0.1" or received ~= opcode or #buffer > 512 then return end
    local id, page, town, state, search = buffer:match("^list|(%d+)|(%d+)|(%d+)|(%a+)|(.*)$")
    if id then list(player, id, page, town, state, search) return end
    local request, house, offer = buffer:match("^buy|(%d+)|(%d+)|(%d+)$")
    if request then buy(player, request, house, offer) return end
    local destination = buffer:match("^travel|(%d+)$")
    if destination then travel(player, destination) end
end

event:register()

local login = CreatureEvent("FrsttSpHousesLogin")
function login.onLogin(player)
    player:registerEvent("LocalHouseList")
    return true
end
login:register()
