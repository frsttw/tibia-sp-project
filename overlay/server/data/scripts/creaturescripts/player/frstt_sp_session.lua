local event = CreatureEvent("FrsttSpSession")
local login = CreatureEvent("FrsttSpSessionLogin")

function event.onExtendedOpcode(player, opcode, message)
    if opcode ~= 179 or Game.convertIpToString(player:getIp()) ~= "127.0.0.1" then return true end
    if message ~= "hello:pt" and message ~= "hello:en" then return true end
    player:kv():scoped("frstt-sp"):set("locale", message:sub(-2))
    player:sendExtendedOpcode(179, "frstt-sp:1")
    return true
end

function login.onLogin(player)
    player:registerEvent("FrsttSpSession")
    return true
end

event:register()
login:register()
