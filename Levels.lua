-- Level history: how long each level took and where its XP came from. Counts only while the addon is running.
local _, ns = ...

local Safe = ns.Safe
local Levels = {}
ns.Levels = Levels

local JUST_NOW = 2   -- seconds in which an XP reward can still belong to the level that just ended

local level, record, mark
local finishedAt = -JUST_NOW

local function Character()
    local key = ns.CurrentKey()
    return key and ns.db.characters[key]
end

local function Begin(char, newLevel, start)
    level = newLevel
    record = { start = start, seconds = 0, quest = 0, explore = 0, partial = start > 0 or nil }
    char.levels[newLevel] = record
end

-- The XP a level takes never changes, so one good reading is enough.
local function ReadMax()
    if record and not record.max and UnitLevel("player") == level then
        local max = UnitXPMax("player")
        record.max = max and max > 0 and max or nil
    end
end

local function CountTime()
    local now = GetTime()
    if record then
        record.seconds = record.seconds + now - mark
    end
    mark = now
end

-- One reward can finish a level and spill into the next one. Moves whatever one level can't hold to the other.
local function Move(from, to, kind, held)
    local excess = math.min(from[kind], from.quest + from.explore - held)
    if excess > 0 then
        from[kind] = from[kind] - excess
        to[kind] = to[kind] + excess
    end
end

local function Add(kind, amount)
    amount = Safe(amount)
    if not record or not amount or amount <= 0 then return end
    record[kind] = record[kind] + amount
    local previous = Character().levels[level - 1]
    if previous and GetTime() - finishedAt < JUST_NOW and UnitLevel("player") == level then
        Move(record, previous, kind, UnitXP("player") - record.start)
    end
end

ns.On("PLAYER_ENTERING_WORLD", function()
    local char = Character()
    if level or not char or char.maxed then return end
    char.levels = char.levels or {}
    mark = GetTime()
    level = UnitLevel("player")
    for number, saved in pairs(char.levels) do
        if number < level and not saved.done then   -- leveled while the addon was off
            saved.done, saved.partial = true, true
        end
    end
    record = char.levels[level]
    if not record then
        Begin(char, level, UnitXP("player"))
    end
    ReadMax()
end)

ns.On("PLAYER_LEVEL_UP", function(newLevel)
    if not record then return end
    CountTime()
    local char, finished = Character(), record
    finished.done = true
    finishedAt = GetTime()
    Begin(char, newLevel, 0)
    if finished.max then
        Move(finished, record, "quest", finished.max - finished.start)
    end
    if newLevel >= ns.MaxLevel() then
        char.levels[newLevel] = nil
        record = nil
        return
    end
    C_Timer.After(JUST_NOW, ReadMax)
end)

ns.On("QUEST_TURNED_IN", function(_, xp)
    Add("quest", xp)
end)

-- "Discovered Goldshire: 85 experience gained". Anything not recognized here ends up under "kills and other".
ns.On("UI_INFO_MESSAGE", function(messageType, message)
    message = Safe(message)
    if record and message and GetGameMessageInfo(messageType) == "ERR_ZONE_EXPLORED_XP" then
        local amount = message:match("(%d[%d.,]*)%D*$")
        Add("explore", amount and tonumber((amount:gsub("%D", ""))))
    end
end)

ns.On("PLAYER_LOGOUT", CountTime)

-- Newest level first. "gained" is missing when the size of the level isn't known.
function Levels.List(char)
    if char == Character() then
        CountTime()
    end
    local list = {}
    for number, saved in pairs(char.levels or {}) do
        local reached = saved.done and saved.max or not saved.done and number == char.level and char.xp or nil
        local gained = reached and math.max(0, reached - saved.start)
        table.insert(list, {
            level = number,
            seconds = saved.seconds,
            partial = saved.partial,
            current = not saved.done,
            gained = gained,
            quest = gained and math.min(saved.quest, gained),
            explore = gained and math.min(saved.explore, gained - math.min(saved.quest, gained)),
        })
    end
    table.sort(list, function(a, b) return a.level > b.level end)
    return list
end

-- Average time of the levels that were recorded from start to finish.
function Levels.Average(list)
    local seconds, count = 0, 0
    for _, entry in ipairs(list) do
        if not entry.partial and not entry.current then
            seconds, count = seconds + entry.seconds, count + 1
        end
    end
    return count > 0 and seconds / count or nil, count
end
