local stock = {}
local settings, automaticMerchant
local automatic = "@automatic"
local accountName = "frstt.resident.market"
local accountMarker = "resident-market@frstt.invalid"
local disabledPassword = "!frstt-service-login-disabled!"
local merchantNames = {"FRSTT Market", "FRSTT Trade Depot", "FRSTT Market Goods"}

local function getId(query)
    local row = db.storeQuery(query)
    if not row then return end
    local id = Result.getNumber(row, "id")
    Result.free(row)
    return id
end

local function createMerchant()
    local town = Game.getTowns()[1]
    if not town then return end
    local name = db.escapeString(accountName)
    local marker = db.escapeString(accountMarker)
    local disabled = db.escapeString(disabledPassword)
    db.query(("INSERT IGNORE INTO accounts (name,email,password,type) VALUES (%s,%s,%s,1)")
        :format(name, marker, disabled))
    local account = getId(("SELECT id FROM accounts WHERE name=%s AND email=%s AND password=%s AND type=1")
        :format(name, marker, disabled))
    if not account then return end

    local names = {}
    for _, candidate in ipairs(merchantNames) do names[#names + 1] = db.escapeString(candidate) end
    local merchant = getId(("SELECT id FROM players WHERE name IN (%s) AND account_id=%d AND group_id=1 ORDER BY id LIMIT 1")
        :format(table.concat(names, ","), account))
    if not merchant then
        for _, character in ipairs(names) do
            db.query(("INSERT IGNORE INTO players (name,group_id,account_id,town_id,conditions) VALUES (%s,1,%d,%d,'')")
                :format(character, account, town:getId()))
            merchant = getId(("SELECT id FROM players WHERE name=%s AND account_id=%d AND group_id=1")
                :format(character, account))
            if merchant then break end
        end
    end
    if not merchant then return end
    -- Canary requires a character ID for the ban author. The service character owns its own lock.
    db.query(("INSERT IGNORE INTO account_bans (account_id,reason,banned_at,expires_at,banned_by)"
        .. " VALUES (%d,'FRSTT resident market service',%d,0,%d)"):format(account, os.time(), merchant))
    if getId(("SELECT account_id AS id FROM account_bans WHERE account_id=%d AND expires_at=0")
        :format(account)) then return merchant end
end

function stock.configure(options)
    settings = options
    automaticMerchant = nil
    if settings.marketMerchant == automatic then
        automaticMerchant = createMerchant()
        if not automaticMerchant then logger.warn("The FRSTT resident merchant could not be initialized.") end
    end
end

function stock.enabled()
    return settings and settings.marketMerchant ~= ""
        and (settings.marketMerchant ~= automatic or automaticMerchant ~= nil)
end

function stock.price(id)
    if not stock.enabled() then return end
    local item = ItemType(id)
    if not item or item:getId() ~= id or item:getName() == "" then return end
    local configured = settings.marketPrices[id]
    if type(configured) == "number" and configured >= 1 and configured <= 100000000 then
        return math.floor(configured)
    end
    if item:isStowable() then
        return math.max(settings.minimumMarketPrice, math.min(250, math.floor(item:getWeight())))
    end
end

function stock.list(id, count, price)
    if not stock.enabled() or not stock.price(id) or count < 1 or count > 1000 then return false end
    local merchant = automaticMerchant
        or getId("SELECT id FROM players WHERE group_id = 1 AND name = " .. db.escapeString(settings.marketMerchant))
    if not merchant then return false end
    return db.query(string.format([[INSERT INTO market_offers
        (player_id,sale,itemtype,amount,created,anonymous,price,tier)
        VALUES (%d,1,%d,%d,%d,0,%d,0)]], merchant, id, count, os.time(), price))
end

return stock
