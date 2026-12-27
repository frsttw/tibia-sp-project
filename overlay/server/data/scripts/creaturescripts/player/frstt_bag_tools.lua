local bagsEvent = CreatureEvent("FrsttBagTools")
local bagLogin = CreatureEvent("FrsttBagToolsLogin")
local opcode = 178
local bagIdAttribute = "frstt-bag-id"
local categories = { "gold", "supplies", "runes", "tools", "valuables", "materials", "equipment", "other" }
local gold = { [3031] = true, [3035] = true, [3043] = true, [9058] = true }
local tools = { [3003] = true, [3457] = true, [646] = true, [9594] = true, [9596] = true, [9598] = true }
local valuables = { [8192] = true, [22516] = true, [22721] = true, [37110] = true, [43853] = true }
for id = 44602, 44613 do valuables[id] = true end
local materials = dofile("data/libs/frstt_sp_materials.lua")
local oldRoles = {
    [2869] = "supplies", [23525] = "supplies", [2867] = "runes", [16100] = "runes",
    [2871] = "loot", [5801] = "loot", [2868] = "tools", [9604] = "tools",
    [2865] = "reserve", [9605] = "reserve",
}
local equipment = bit.bor(SLOTP_HEAD, SLOTP_NECKLACE, SLOTP_ARMOR, SLOTP_LEGS, SLOTP_FEET, SLOTP_RING, SLOTP_AMMO)

local function category(item)
    local id, itemType = item:getId(), item:getType()
    if gold[id] then return "gold" end
    if itemType:isRune() then return "runes" end
    if itemType:getType() == ITEM_TYPE_POTION or itemType:getName():lower():match(" potion$") then return "supplies" end
    if tools[id] then return "tools" end
    if valuables[id] then return "valuables" end
    if materials[id] then return "materials" end
    if itemType:isWeapon() or bit.band(itemType:getSlotPosition(), equipment) ~= 0 then return "equipment" end
    return "other"
end

local function inventory(player, assignIds)
    local main = player:getSlotItem(CONST_SLOT_BACKPACK)
    if not main or not main:isContainer() then return {}, {}, {} end
    local kv = player:kv():scoped("bag-tools")
    local sequence = kv:get("sequence") or 0
    local previousSequence = sequence
    local prefix = tostring(player:getGuid()) .. "."
    local rows, byId, legacy = {}, {}, {}
    local function visit(bag, path, legacyRole)
        local id = bag:getCustomAttribute(bagIdAttribute)
        if type(id) ~= "string" or id:sub(1, #prefix) ~= prefix or byId[id] then
            id = nil
            if assignIds then
                sequence = sequence + 1
                id = prefix .. sequence
                bag:setCustomAttribute(bagIdAttribute, id)
            end
        end
        local row = { bag = bag, id = id, path = path, reserve = legacyRole == "reserve" }
        rows[#rows + 1] = row
        if id then byId[id] = row end
        if legacyRole and not legacy[legacyRole] then legacy[legacyRole] = row end
        local child = 0
        for _, item in ipairs(bag:getItems()) do
            if item:isContainer() and not item:getType():isCorpse() then
                child = child + 1
                local role = path == "1" and oldRoles[item:getId()]
                if legacyRole == "reserve" then role = "reserve" end
                visit(item, path .. "." .. child, role)
            end
        end
    end
    visit(main, "1")
    if sequence ~= previousSequence then kv:set("sequence", sequence) end
    return rows, byId, legacy
end

local function destination(kv, key, byId, legacy)
    local id = kv:get("route-" .. key)
    if id then return byId[id], id end
    local row = legacy[key] or legacy.loot
    return row, row and row.id
end

local function sendCatalog(player)
    local kv = player:kv():scoped("bag-tools")
    local bags, byId, legacy = inventory(player, true)
    local lines = { string.format("catalog\t%d\t%d", kv:get("automatic") == 1 and 1 or 0,
        (player:getFeature(Features.AutoLoot) or 0) > 0 and 1 or 0) }
    for _, key in ipairs(categories) do
        local _, id = destination(kv, key, byId, legacy)
        lines[#lines + 1] = table.concat({ "route", key, id or "0" }, "\t")
    end
    for index, row in ipairs(bags) do
        if index > 160 then break end
        local bag = row.bag
        local name = bag:getName():gsub("[%c]", " "):sub(1, 64)
        lines[#lines + 1] = table.concat({ "bag", row.id, row.path, bag:getId(), bag:getSize(), bag:getCapacity(), name }, "\t")
    end
    player:sendExtendedOpcode(opcode, table.concat(lines, "\n"))
end

local function saveOptions(player, body)
    local auto, looting, routes = body:match("^([01])|([01])|([%w=.,]+)$")
    if not auto then return end
    local kv = player:kv():scoped("bag-tools")
    local _, byId = inventory(player, false)
    local proposed = {}
    for key, id in routes:gmatch("(%a+)=([%d.]+)") do proposed[key] = id end
    for _, key in ipairs(categories) do
        local id = proposed[key]
        if not id or (id ~= "0" and not byId[id] and id ~= kv:get("route-" .. key)) then
            player:sendExtendedOpcode(opcode, "stale")
            sendCatalog(player)
            return
        end
    end
    kv:set("automatic", tonumber(auto))
    player:setFeature(Features.AutoLoot, looting == "1" and 2 or 0)
    for _, key in ipairs(categories) do kv:set("route-" .. key, proposed[key]) end
    player:sendExtendedOpcode(opcode, "saved")
    sendCatalog(player)
end

local function organize(player, ids, manual)
    local kv = player:kv():scoped("bag-tools")
    if not manual and kv:get("automatic") ~= 1 then return end
    local bags, byId, legacy = inventory(player, false)
    local targets, configured = {}, false
    for _, key in ipairs(categories) do
        targets[key] = destination(kv, key, byId, legacy)
        if targets[key] then configured = true end
    end
    if not configured then
        if manual then player:sendExtendedOpcode(opcode, "missing") end
        return
    end

    local jobs, missed = {}, 0
    for _, row in ipairs(bags) do
        if not row.reserve then
            for _, item in ipairs(row.bag:getItems()) do
                if (not ids or ids[item:getId()]) and not item:isContainer() and item:getType():isMovable() then
                    local key = category(item)
                    local target = targets[key]
                    if target and target ~= row then
                        jobs[#jobs + 1] = { item = item, target = target.bag }
                    elseif not target and kv:get("route-" .. key) and kv:get("route-" .. key) ~= "0" then
                        missed = missed + 1
                    end
                end
            end
        end
    end
    local moved = 0
    for _, job in ipairs(jobs) do
        if job.target:getSize() < job.target:getCapacity() and job.item:moveTo(job.target, 0) then
            moved = moved + 1
        else
            missed = missed + 1
        end
    end
    if manual or missed > 0 then
        player:sendExtendedOpcode(opcode, string.format("%s|%d|%d", manual and "done" or "auto", moved, missed))
    end
end

local function transferPurchase(player, message)
    local cid, slot, id, dest = message:match("^purchase|(%d+)|(%d+)|(%d+)|(%d+)$")
    if not cid then return false end
    cid, slot, id, dest = tonumber(cid), tonumber(slot), tonumber(id), tonumber(dest)
    if cid > 15 or slot > 255 or (dest ~= CONST_SLOT_BACKPACK and (dest < 64 or dest > 79)) then return false end
    local source, inbox = player:getContainerById(cid), player:getStoreInbox()
    if not source or not inbox or source ~= inbox then return false end
    local item = source:getItem(player:getContainerIndex(cid) + slot)
    if not item or item:getId() ~= id then return false end
    local target
    if dest == CONST_SLOT_BACKPACK then target = player:getSlotItem(CONST_SLOT_BACKPACK)
    else target = player:getContainerById(dest - 64) end
    if not target or not target:isContainer() or target == source then return false end
    local bags = inventory(player, false)
    for _, row in ipairs(bags) do
        if row.bag == target then return item:moveTo(target, 0) end
    end
    return false
end

function bagsEvent.onExtendedOpcode(player, received, message)
    if Game.convertIpToString(player:getIp()) ~= "127.0.0.1" or received ~= opcode or #message > 1024 then return true end
    if message:match("^purchase|") then
        if not transferPurchase(player, message) then player:sendCancelMessage("Nao foi possivel mover a compra.") end
    elseif message == "catalog" then
        sendCatalog(player)
    elseif message == "organize" then
        organize(player, nil, true)
    elseif message:sub(1, 5) == "save|" then
        saveOptions(player, message:sub(6))
    elseif message:match("^loot|[%d,]+$") then
        local ids = {}
        for id in message:sub(6):gmatch("%d+") do ids[tonumber(id)] = true end
        organize(player, ids, false)
    end
    return true
end

function bagLogin.onLogin(player)
    player:registerEvent("FrsttBagTools")
    return true
end

bagsEvent:register()
bagLogin:register()
