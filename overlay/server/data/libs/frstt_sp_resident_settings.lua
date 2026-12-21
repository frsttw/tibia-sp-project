local settings = {
    enabled = true,
    maxResidents = 120,
    residentsPerDistrict = 6,
    discoverHunts = true,
    huntRadius = 46,
    duels = false,
    landmarks = {},
    expeditions = {},
    hunts = {},
    explorers = {},
    marketMerchant = "@automatic",
    marketPrices = {},
    minimumMarketPrice = 15,
}
local path = "data/frstt_sp_residents.lua"
local input = io.open(path, "r")
if input then
    input:close()
    local script, problem = loadfile(path)
    if not script then error(path .. ": " .. problem) end
    local overrides = script()
    if type(overrides) ~= "table" then error(path .. " must return a table.") end
    for key, value in pairs(overrides) do
        if type(value) ~= type(settings[key]) then error("Invalid resident setting: " .. tostring(key)) end
        settings[key] = value
    end
end

settings.maxResidents = math.min(256, math.max(0, math.floor(settings.maxResidents)))
settings.residentsPerDistrict = math.min(16, math.max(1, math.floor(settings.residentsPerDistrict)))
settings.huntRadius = math.min(64, math.max(12, math.floor(settings.huntRadius)))
settings.minimumMarketPrice = math.min(250, math.max(1, math.floor(settings.minimumMarketPrice)))

function settings.isLocal()
    return configManager.getString(configKeys.IP) == "127.0.0.1"
        and configManager.getBoolean(configKeys.BIND_ONLY_GLOBAL_ADDRESS)
end

function settings.isLocalPlayer(player)
    return Game.convertIpToString(player:getIp()) == "127.0.0.1"
end

return settings
