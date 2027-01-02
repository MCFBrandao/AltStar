-- Records the logged-in character and builds the list shown in the alts window.
local _, ns = ...

local Safe = ns.Safe
local currentKey
local ready = false
local leaving = false

function ns.CurrentKey()
    return currentKey
end

function ns.MaxLevel()
    return math.min(GetMaxPlayerLevel(), GetMaxLevelForPlayerExpansion())
end

-- The game hides realm names from addons, but still tells which rules apply. Nil when it doesn't answer.
local function Ruleset()
    local rules, active = Enum.GameRule, {}
    for _, name in ipairs({ "HardcoreRuleset", "RPRuleset", "PvPRuleset" }) do
        local rule = rules and rules[name]
        local answer = rule and Safe(C_GameRules.IsGameRuleActive(rule))
        if type(answer) ~= "boolean" then
            return nil
        end
        active[name] = answer
    end
    if active.HardcoreRuleset then
        return "Hardcore"
    elseif active.RPRuleset then
        return active.PvPRuleset and "RP-PvP" or "RP"
    end
    return active.PvPRuleset and "PvP" or "Normal"
end

-- While a character leaves the world the game already answers "not resting" and no money, so nothing is read then.
local function Capture()
    if not ready or leaving then return end
    currentKey = currentKey or Safe(UnitGUID("player"))
    if not currentKey then return end

    local char = ns.db.characters[currentKey] or {}
    ns.db.characters[currentKey] = char

    local _, class = UnitClass("player")
    char.name = ns.FullName("player") or char.name
    char.class = Safe(class) or char.class
    char.level = UnitLevel("player")
    char.maxed = char.level >= ns.MaxLevel() or IsXPUserDisabled()
    char.ruleset = Ruleset() or char.ruleset
    char.money = GetMoney()
    char.resting = IsResting()
    char.lastSeen = GetServerTime()

    local zone = GetRealZoneText()
    if zone and zone ~= "" then
        char.zone = zone
    end

    -- Can read as zero before the character has loaded.
    local xpMax = UnitXPMax("player")
    if xpMax and xpMax > 0 then
        char.xp = UnitXP("player")
        char.xpMax = xpMax
        char.rest = GetXPExhaustion() or 0
        if not char.maxed then
            local rank = ns.Rested.RankFor(char.rest / xpMax)
            if rank > ns.settings.wellRestedRank then
                ns.SetWellRestedRank(rank)
            end
        end
    end
end

-- Keeps what was recorded while playing; only the time is new.
local function Leave()
    leaving = true
    local char = currentKey and ns.db.characters[currentKey]
    if char then
        char.lastSeen = GetServerTime()
    end
end

-- Compares what we would have predicted for this character with what the game says now.
local function CheckEstimate()
    local char = currentKey and ns.db.characters[currentKey]
    local xpMax = UnitXPMax("player")
    if not char or char.maxed or char.resting == nil or not xpMax or xpMax <= 0 or char.level ~= UnitLevel("player") then
        return
    end
    local now = GetServerTime()
    local estimate = ns.Rested.Estimate(char, now, ns.settings.wellRestedRank)
    if estimate and now - char.lastSeen >= 3600 then
        ns.db.lastCheck = {
            name = char.name,
            hours = (now - char.lastSeen) / 3600,
            resting = char.resting,
            before = char.rest / char.xpMax,
            predicted = estimate.levels,
            actual = (GetXPExhaustion() or 0) / xpMax,
        }
    end
end

function ns.PrintRestCheck()
    local check = ns.db.lastCheck
    if not check then
        ns.Print("nothing to compare yet. Log out a leveling character for an hour or more, then log back in.")
        return
    end
    ns.Print(("%s was away %.1f hours %s. Rested XP went from %.1f%% to %.1f%% of a level; the estimate was %.1f%%."):format(
        check.name or "?", check.hours, check.resting and "in a rest area" or "outside a rest area",
        check.before * 100, check.actual * 100, check.predicted * 100))
end

function ns.GetAlts()
    Capture()
    local now = GetServerTime()
    local entries, money = {}, 0
    for key, char in pairs(ns.db.characters) do
        money = money + (char.money or 0)
        table.insert(entries, {
            key = key,
            char = char,
            current = key == currentKey,
            rested = ns.Rested.Estimate(char, now, ns.settings.wellRestedRank),
        })
    end
    return ns.Rested.Sort(entries), money
end

function ns.RemoveCharacter(key)
    if key ~= currentKey then
        ns.db.characters[key] = nil
    end
end

local function Names(list)
    return table.concat(list, ", ", 1, math.min(#list, 5)) .. (#list > 5 and (" and %d more"):format(#list - 5) or "")
end

local function Remind()
    local full, mail = {}, {}
    for _, entry in ipairs((ns.GetAlts())) do
        local name = ns.ClassText(entry.char, entry.char.name)
        if entry.rested and entry.rested.full and not entry.current then
            table.insert(full, name)
        end
        local left, soon = ns.NextMail(entry.char)
        if soon then
            table.insert(mail, ("%s (%s)"):format(name, ns.Duration(left)))
        end
    end
    if ns.settings.loginReminder and #full > 0 then
        ns.Print("rested XP is full on " .. Names(full) .. ".")
    end
    if ns.settings.mailReminder and #mail > 0 then
        ns.Print("mail is about to expire on " .. Names(mail) .. ".")
    end
end

ns.On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
    leaving = false
    if not ready then
        ready = true
        currentKey = Safe(UnitGUID("player"))
        if isLogin then
            CheckEstimate()
        end
    end
    Capture()
    if isLogin and not isReload then
        C_Timer.After(5, Remind)
    end
end)

local function CaptureAndRefresh()
    Capture()
    ns.RefreshAlts()
    ns.RefreshLevels()
end

for _, event in ipairs({ "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_LEVEL_UP", "PLAYER_UPDATE_RESTING",
    "PLAYER_MONEY", "ZONE_CHANGED_NEW_AREA" }) do
    ns.On(event, CaptureAndRefresh)
end
ns.On("PLAYER_LEAVING_WORLD", Leave)
ns.On("PLAYER_LOGOUT", Leave)
