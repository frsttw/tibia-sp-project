local ranking = {}
local scores, active, pending = {}, {}, {}

local function experienceFor(level)
    return math.floor((((level - 6) * level + 17) * level - 12) / 6) * 100
end

function ranking.load()
    db.query([[CREATE TABLE IF NOT EXISTS frstt_sp_resident_ranking (
        name VARCHAR(80) PRIMARY KEY, level SMALLINT UNSIGNED NOT NULL,
        experience BIGINT UNSIGNED NOT NULL, wins INT UNSIGNED NOT NULL)]])
    local rows = db.storeQuery("SELECT name, level, experience, wins FROM frstt_sp_resident_ranking")
    if not rows then return end
    repeat
        scores[Result.getString(rows, "name")] = {
            level = Result.getNumber(rows, "level"),
            experience = Result.getNumber(rows, "experience"),
            wins = Result.getNumber(rows, "wins")
        }
    until not Result.next(rows)
    Result.free(rows)
end

function ranking.resident(name, level, vocation, key)
    local score = scores[key]
    if not score then
        score = { level = level, experience = experienceFor(level), wins = 0 }
        scores[key], pending[key] = score, score
    end
    score.vocation = vocation
    active[name] = score
    return score
end

function ranking.gain(resident, amount, victory)
    local score = resident.score
    score.experience = score.experience + amount
    if victory then score.wins = score.wins + 1 end
    local previous = score.level
    while score.experience >= experienceFor(score.level + 1) do
        score.level = score.level + 1
    end
    pending[resident.rankingKey] = score
    return score.level ~= previous
end

function ranking.huntYield(resident)
    local level = resident.score.level
    return math.max(50, math.floor((experienceFor(level + 1) - experienceFor(level)) * math.random(3, 12) / 100))
end

function ranking.save()
    local values = {}
    for name, score in pairs(pending) do
        values[#values + 1] = string.format("(%s,%d,%.0f,%d)", db.escapeString(name), score.level, score.experience, score.wins)
    end
    if #values > 0 and db.query("INSERT INTO frstt_sp_resident_ranking (name,level,experience,wins) VALUES "
        .. table.concat(values, ",") .. " ON DUPLICATE KEY UPDATE level=VALUES(level), experience=VALUES(experience), wins=VALUES(wins)") then
        pending = {}
    end
end

function ranking.leaders()
    local rows = {}
    for name, score in pairs(active) do
        rows[#rows + 1] = {name = name, level = score.level, experience = score.experience, wins = score.wins}
    end
    table.sort(rows, function(a, b)
        if a.experience ~= b.experience then return a.experience > b.experience end
        return a.name < b.name
    end)
    return rows
end

return ranking
