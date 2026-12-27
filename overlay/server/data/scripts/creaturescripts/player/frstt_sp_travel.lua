local event = CreatureEvent("FrsttSpTravel")
local login = CreatureEvent("FrsttSpTravelLogin")
local opcode = 177
local settings = {towns = {}, hunts = {}}
local config = io.open("data/frstt_sp_travel.lua", "r")
if config then
    config:close()
    local overrides = dofile("data/frstt_sp_travel.lua")
    if type(overrides) ~= "table" then error("Invalid FRSTT travel settings") end
    for _, key in ipairs({"towns", "hunts"}) do
        if type(overrides[key]) == "table" then settings[key] = overrides[key] end
    end
end

local function safeName(value)
    return type(value) == "string" and value:gsub("[%c|]", " "):sub(1, 60) or ""
end

local function validPosition(p)
    return type(p) == "table" and type(p.x) == "number" and type(p.y) == "number"
        and type(p.z) == "number" and p.x >= 1 and p.x < 65535
        and p.y >= 1 and p.y < 65535 and p.z >= 0 and p.z <= 15
        and p.x % 1 == 0 and p.y % 1 == 0 and p.z % 1 == 0
end

local function routes(player)
    local result = {}
    for _, id in ipairs(settings.towns) do
        local town = type(id) == "number" and Town(id)
        if town then
            result[#result + 1] = {key = "t" .. id, name = safeName(town:getName()), level = 1,
                position = town:getTemplePosition(), town = town}
        end
    end
    for index, hunt in ipairs(settings.hunts) do
        if type(hunt) == "table" and type(hunt.level) == "number" and hunt.level >= 1
            and hunt.level <= player:getLevel() and validPosition(hunt.position)
            and safeName(hunt.name) ~= "" then
            result[#result + 1] = {key = "h" .. index, name = safeName(hunt.name), level = hunt.level,
                position = hunt.position, hunt = hunt}
        end
    end
    return result
end

local function canTravel(player)
    local tile = player:getTile()
    return tile and tile:hasFlag(TILESTATE_PROTECTIONZONE) and not player:isPzLocked()
        and not player:getCondition(CONDITION_INFIGHT)
end

local function destination(entry)
    if entry.town then return entry.position end
    local p = entry.position
    return Position(p.x, p.y, p.z)
end

function event.onExtendedOpcode(player, received, message)
    if received ~= opcode or Game.convertIpToString(player:getIp()) ~= "127.0.0.1"
        or #message > 100 then return end
    local page, query = message:match("^list|(%d+)|(.*)$")
    if page then
        local found = {}
        for _, entry in ipairs(routes(player)) do
            if entry.name:lower():find(query:lower(), 1, true) then
                found[#found + 1] = entry
            end
        end
        local pages = math.max(1, math.ceil(#found / 8))
        page = math.max(1, math.min(pages, tonumber(page)))
        local rows = {"list|" .. page .. "|" .. pages}
        for i = (page - 1) * 8 + 1, math.min(page * 8, #found) do
            local row = found[i]
            rows[#rows + 1] = table.concat({row.key, row.level, row.name}, "|")
        end
        player:sendExtendedOpcode(opcode, table.concat(rows, "\n"))
        return
    end
    local key = message:match("^go|([th]%d+)$")
    if not key then return end
    local function result(ok)
        player:sendExtendedOpcode(opcode, ok and "result|1" or "result|0")
    end
    if not canTravel(player) then result(false) return end
    local now = os.time()
    local kv = player:kv():scoped("frstt-sp-travel")
    if now - (kv:get("last-travel") or 0) < 3 then result(false) return end
    local entry
    for _, route in ipairs(routes(player)) do if route.key == key then entry = route break end end
    if not entry then result(false) return end
    local pos = destination(entry)
    local tile = Tile(pos)
    if not tile or not tile:getGround() or tile:getTopCreature()
        or tile:hasProperty(CONST_PROP_BLOCKSOLID) then result(false) return end
    if entry.town and not tile:hasFlag(TILESTATE_PROTECTIONZONE) then result(false) return end
    if not player:teleportTo(pos) then result(false) return end
    kv:set("last-travel", now)
    if entry.town then player:setTown(entry.town) end
    result(true)
end

function login.onLogin(player)
    player:registerEvent("FrsttSpTravel")
    return true
end

event:register()
login:register()

local tracker = GlobalEvent("FrsttSpLastTown")
function tracker.onThink()
    local towns = Game.getTowns()
    for _, player in ipairs(Game.getPlayers()) do
        if Game.convertIpToString(player:getIp()) == "127.0.0.1" then
            local tile = player:getTile()
            if tile and tile:hasFlag(TILESTATE_PROTECTIONZONE) then
                local pos, nearest, distance = player:getPosition()
                for _, town in ipairs(towns) do
                    local temple = town:getTemplePosition()
                    local dx, dy = math.abs(pos.x - temple.x), math.abs(pos.y - temple.y)
                    if pos.z == temple.z and dx <= 8 and dy <= 8 and (not distance or dx + dy < distance) then
                        nearest, distance = town, dx + dy
                    end
                end
                local current = player:getTown()
                if nearest and (not current or current:getId() ~= nearest:getId()) then player:setTown(nearest) end
            end
        end
    end
    return true
end
tracker:interval(3000)
tracker:register()
