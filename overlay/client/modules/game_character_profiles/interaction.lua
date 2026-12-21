local catalog
local directions = {
    {0, -1}, {1, 0}, {0, 1}, {-1, 0}, {1, -1}, {1, 1}, {-1, 1}, {-1, -1}
}

local function nearby(position, origin, range)
    return position and position.z == origin.z
        and math.max(math.abs(position.x - origin.x), math.abs(position.y - origin.y)) <= range
end

local function useDoor(tile)
    if not tile then return false end
    for _, item in ipairs(tile:getItems()) do
        if catalog.door[item:getId()] then
            g_game.use(item)
            return true
        end
    end
    return false
end

local function travelAt(player, tile, origin, useStairs)
    if not tile then return false end
    local rope = catalog.rope
    local ladder = catalog.ladder
    local floorChange = tile:hasFloorChange()
    for _, item in ipairs(tile:getItems()) do
        local id = item:getId()
        if rope[id] then
            g_game.useInventoryItemWith(3003, item)
            return true
        elseif ladder[id] then
            g_game.use(item)
            return true
        end
        floorChange = floorChange or catalog.stairs[id]
    end
    local position = tile:getPosition()
    if useStairs and floorChange and tile:isWalkable()
        and (position.x ~= origin.x or position.y ~= origin.y) then
        player:autoWalk(position)
        return true
    end
    return false
end

function interactNearby()
    local player = g_game.getLocalPlayer()
    if not player or player:isDead() then return end
    if not catalog then
        catalog = {rope = {}, ladder = {}, stairs = {}, door = {}}
        local path = '/data/frstt-sp-interactions.json'
        if g_resources.fileExists(path) then
            for kind, ids in pairs(json.decode(g_resources.readFileContents(path))) do
                for _, id in ipairs(ids) do catalog[kind][id] = true end
            end
        end
    end

    local map = modules.game_interface.getGameMapPanel()
    local origin = player:getPosition()
    local mouse = g_window.getMousePosition()
    local pointed = map:containsPoint(mouse) and map:getTile(mouse)
    local pointedNearby = pointed and nearby(pointed:getPosition(), origin, 1)
    if pointedNearby and useDoor(pointed) then return end
    if openNearbyCorpse(pointed, true) then return end
    if pointedNearby and travelAt(player, pointed, origin, true) then return end

    local here = g_map.getTile(origin)
    local offset = directions[player:getDirection() + 1]
    local ahead = offset and g_map.getTile({x = origin.x + offset[1], y = origin.y + offset[2], z = origin.z})
    if ahead ~= pointed and useDoor(ahead) then return end
    if openNearbyCorpse(here, false) or travelAt(player, here, origin) or travelAt(player, ahead, origin) then return end
    for _, delta in ipairs(directions) do
        local tile = g_map.getTile({x = origin.x + delta[1], y = origin.y + delta[2], z = origin.z})
        if travelAt(player, tile, origin) then return end
    end
    for _, creature in ipairs(g_map.getSpectators(origin, false)) do
        if creature:isNpc() and nearby(creature:getPosition(), origin, 3) then
            g_game.talk('hi')
            return
        end
    end
end
