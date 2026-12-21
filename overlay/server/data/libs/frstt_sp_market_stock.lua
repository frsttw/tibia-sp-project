local stock = {}
local settings

function stock.configure(options)
    settings = options
end

function stock.enabled()
    return settings and settings.marketMerchant ~= ""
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
    -- The player row comes from the current world. A missing merchant leaves loot in the depot.
    local name = db.escapeString(settings.marketMerchant)
    local row = db.storeQuery("SELECT id FROM players WHERE group_id = 1 AND name = " .. name)
    if not row then return false end
    local merchant = Result.getNumber(row, "id")
    Result.free(row)
    return db.query(string.format([[INSERT INTO market_offers
        (player_id,sale,itemtype,amount,created,anonymous,price,tier)
        VALUES (%d,1,%d,%d,%d,0,%d,0)]], merchant, id, count, os.time(), price))
end

return stock
