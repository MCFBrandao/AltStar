-- Reads the game's own statistics for you or for an inspected player.
-- Names and categories come from the client, so they are complete and already translated.
local _, ns = ...

local Safe = ns.Safe
local Statistics = {}
ns.Statistics = Statistics

Statistics.TOTAL_GOLD = 328
Statistics.PEAK_GOLD = 334

local REQUEST_SPACING = 5
local REQUEST_TIMEOUT = 15
local CACHE_SECONDS = 300

-- Achievement criteria types whose counter is an amount of copper.
local MONEY_CRITERIA = {
    [59] = true, [60] = true, [62] = true, [63] = true, [65] = true, [66] = true, [67] = true,
    [80] = true, [83] = true, [85] = true, [86] = true,
}
-- For another player, the game fills these in from your own records: quests per day and the "most" lists.
local OWN_ONLY = { [95] = true, [1458] = true, [1489] = true, [1716] = true, [1719] = true, [2396] = true, [2397] = true }
local MONEY_STATS = { [Statistics.TOTAL_GOLD] = true, [Statistics.PEAK_GOLD] = true, [753] = true }

local categories

local function IsMoney(id)
    if MONEY_STATS[id] then
        return true
    end
    if GetAchievementNumCriteria(id) == 0 then
        return false
    end
    local _, criteriaType = GetAchievementCriteriaInfo(id, 1)
    return MONEY_CRITERIA[criteriaType] or false
end

-- Built once, the first time a panel opens.
function Statistics.Categories()
    if categories then
        return categories
    end

    local found, wealth = {}, nil
    for _, categoryID in ipairs(GetStatisticsCategoryList()) do
        local name, parentID = GetCategoryInfo(categoryID)
        local parentName = parentID and parentID > 0 and GetCategoryInfo(parentID)
        local category = {
            id = categoryID,
            name = parentName and (parentName .. ": " .. name) or name or UNKNOWN,
            stats = {},
        }
        for index = 1, GetCategoryNumAchievements(categoryID) do
            local _, skip, id = GetStatistic(categoryID, index)
            id = tonumber(id)
            if id and not skip then
                local _, statName = GetAchievementInfo(id)
                table.insert(category.stats, { id = id, name = statName or UNKNOWN, money = IsMoney(id) })
                if id == Statistics.PEAK_GOLD then
                    wealth = category
                end
            end
        end
        if #category.stats > 0 and category ~= wealth then
            table.insert(found, category)
        end
    end
    if wealth then
        wealth.isWealth = true
        table.insert(found, 1, wealth)
    end
    if #found > 0 then
        categories = found
    end
    return found
end

local COIN_VALUE = { Gold = 10000, Silver = 100, Copper = 1 }

-- Money arrives either as plain copper or as text with coin icons. Returns copper, or nil if unreadable.
function Statistics.ParseMoney(value)
    if type(value) == "number" then
        return value
    end
    if type(value) ~= "string" then
        return nil
    end
    local plain = tonumber(value)
    if plain then
        return plain
    end
    local total
    for digits, coin in value:gmatch("([%d.,%s\194\160]+)|T[^|]-UI%-(%a+)Icon[^|]*|t") do
        local amount = tonumber((digits:gsub("%D", "")))
        if amount and COIN_VALUE[coin] then
            total = (total or 0) + amount * COIN_VALUE[coin]
        end
    end
    return total
end

local function Clean(value)
    value = Safe(value)
    if value == nil or value == "" or value == "--" then
        return nil
    end
    return value
end

local function ReadAll(read, own)
    local values = {}
    for _, category in ipairs(Statistics.Categories()) do
        for _, stat in ipairs(category.stats) do
            if own or not OWN_ONLY[stat.id] then
                values[stat.id] = Clean((read(stat.id)))
            end
        end
    end
    return values
end

function Statistics.ReadOwn()
    return ReadAll(GetStatistic, true)
end

-- The amount behind a statistic's text, or nil if it isn't a number.
function Statistics.Amount(stat, value)
    if stat.money then
        return Statistics.ParseMoney(value)
    end
    return tonumber(value)
end

-- What grew since last time. Each login saves a copy of your numbers, and the copy before it is the comparison.
-- Logins within a few hours count as the same visit.
local SAME_VISIT = 4 * 3600

local function SaveVisit()
    local char = ns.db.characters[ns.CurrentKey()]
    local now = GetServerTime()
    if not char or char.visit and now - char.visit.time < SAME_VISIT then return end
    local values, amounts = Statistics.ReadOwn(), {}
    for _, category in ipairs(Statistics.Categories()) do
        for _, stat in ipairs(category.stats) do
            amounts[stat.id] = Statistics.Amount(stat, values[stat.id])
        end
    end
    if next(amounts) then
        char.lastVisit, char.visit = char.visit, { time = now, amounts = amounts }
    end
end

ns.On("PLAYER_ENTERING_WORLD", function(isLogin)
    if isLogin then
        C_Timer.After(5, SaveVisit)
    end
end)

-- The copy to compare with: { time, amounts }, or nil before the first one is saved.
function Statistics.LastVisit()
    local char = ns.db.characters[ns.CurrentKey()]
    return char and (char.lastVisit or char.visit)
end

-- Inspected players. The game answers one request at a time.
local cache = {}
local pending
local lastRequest = -REQUEST_SPACING

function Statistics.Cancel()
    if pending and pending.sent then
        ClearAchievementComparisonUnit()
    end
    pending = nil
end

local function Finish(values, problem)
    local request = pending
    Statistics.Cancel()
    request.callback(values, problem)
end

-- Blizzard's own comparison window listens for answers even while hidden, and then raises an error.
-- Let it listen only while it is open.
local guarded = false
local function GuardComparisonWindow()
    local window = AchievementFrameComparison
    if guarded or not window then return end
    guarded = true
    local function Sync()
        if window:IsVisible() then
            window:RegisterEvent("INSPECT_ACHIEVEMENT_READY")
        else
            window:UnregisterEvent("INSPECT_ACHIEVEMENT_READY")
        end
    end
    window:HookScript("OnShow", Sync)
    window:HookScript("OnHide", Sync)
    Sync()
end

local function Send(request)
    if pending ~= request then return end
    if Safe(UnitGUID(request.unit)) ~= request.guid then
        Finish(nil, "This player is no longer in range.")
        return
    end
    GuardComparisonWindow()
    if AchievementFrameComparison and AchievementFrameComparison:IsVisible() then
        Finish(nil, "Close the achievement comparison first.")
        return
    end
    lastRequest = GetTime()
    request.sent = true
    ClearAchievementComparisonUnit()
    if SetAchievementComparisonUnit(request.unit) == false then
        Finish(nil, "The game can't compare statistics with this player right now.")
        return
    end
    C_Timer.After(REQUEST_TIMEOUT, function()
        if pending == request then
            Finish(nil, "The game didn't answer. Try again in a moment.")
        end
    end)
end

-- Calls callback(values) or callback(nil, reason). A new request replaces the previous one.
function Statistics.RequestUnit(unit, skipCache, callback)
    Statistics.Cancel()
    local guid = Safe(UnitGUID(unit))
    if not guid then
        callback(nil, "The game hides this player's statistics here.")
        return
    end
    local saved = cache[guid]
    if saved and not skipCache and GetTime() - saved.time < CACHE_SECONDS then
        callback(saved.values)
        return
    end
    local request = { unit = unit, guid = guid, callback = callback }
    pending = request
    local wait = lastRequest + REQUEST_SPACING - GetTime()
    if wait > 0 then
        C_Timer.After(wait, function() Send(request) end)
    else
        Send(request)
    end
end

ns.On("INSPECT_ACHIEVEMENT_READY", function(guid)
    if not pending or not pending.sent or Safe(guid) ~= pending.guid then return end
    local values = ReadAll(GetComparisonStatistic, false)
    if next(values) == nil then
        Finish(nil, "The game returned no statistics for this player.")
        return
    end
    cache[pending.guid] = { time = GetTime(), values = values }
    Finish(values)
end)
