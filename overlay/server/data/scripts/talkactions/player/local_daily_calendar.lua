local daily = TalkAction("!daily")
local claimedDate = 918304
local rewards = {
    {3035, 20}, {238, 25}, {3161, 30}, {3155, 20}, {35563, 12},
    {3191, 35}, {3043, 2}, {3202, 30}, {3175, 35}, {23373, 30},
    {7643, 25}, {7440, 12}, {3035, 45}, {3043, 4}, {3161, 65},
    {35563, 24}, {3155, 50}, {23373, 50}, {3191, 55}, {3202, 65},
    {3043, 6}, {3175, 70}, {7643, 50}, {7440, 24}, {3035, 80},
    {35563, 40}, {23373, 75}, {3155, 75}, {3161, 90}, {3043, 10},
    {3043, 15}
}

local function portuguese(player)
    return player:kv():scoped("frstt-sp"):get("locale") == "pt"
end

local function redeem(player, day, stamp)
    local pt = portuguese(player)
    if tonumber(os.date("%Y%m%d")) ~= stamp then
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, pt and "Abra o calendário novamente para ver a recompensa de hoje."
            or "Open the calendar again to see today's reward.")
        return
    end
    if player:getStorageValue(claimedDate) == stamp then
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, pt and "A recompensa de hoje já foi resgatada."
            or "Today's reward has already been claimed.")
        return
    end
    local reward = rewards[day]
    if not player:addItem(reward[1], 1, false, reward[2]) then
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, pt and "Libere espaço e capacidade para receber a recompensa."
            or "Make room in your inventory to collect your reward.")
        return
    end
    player:setStorageValue(claimedDate, stamp)
    player:save()
    player:sendTextMessage(MESSAGE_EVENT_ADVANCE, pt and "Recompensa diária recebida!" or "Daily reward collected!")
end

function daily.onSay(player)
    if Game.convertIpToString(player:getIp()) ~= '127.0.0.1' then return false end
    local pt = portuguese(player)
    local today = os.date("*t")
    local stamp = today.year * 10000 + today.month * 100 + today.day
    local nextMonth = os.time({year=today.year, month=today.month + 1, day=1, hour=12})
    local days = tonumber(os.date("%d", nextMonth - 86400))
    local claimed = player:getStorageValue(claimedDate) == stamp
    local window = ModalWindow({
        title = (pt and "Recompensas diárias" or "Daily rewards") .. " | " .. os.date("%m/%Y"),
        message = claimed and (pt and "Recompensa de hoje resgatada." or "Today's reward has been claimed.")
            or (pt and ("Resgate o prêmio do dia " .. today.day .. ".") or ("Collect the reward for day " .. today.day .. "."))
    })
    for day = 1, days do
        local reward = rewards[day]
        local badge = day == today.day and (claimed and (pt and " [Resgatado]" or " [Claimed]")
            or (pt and " [Hoje]" or " [Today]")) or ""
        local label = string.format("%02d | %dx %s%s", day, reward[2], ItemType(reward[1]):getName(), badge)
        window:addChoice(label)
    end
    if not claimed then
        window:addButton(pt and "Resgatar hoje" or "Claim today", function(current) redeem(current, today.day, stamp) end)
    end
    window:addButton(pt and "Fechar" or "Close")
    window:sendToPlayer(player)
    return false
end

daily:separator(" ")
daily:groupType("normal")
daily:register()
