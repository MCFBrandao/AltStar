-- Runs the addon against a stand-in for the game's API: lua5.1 tests/run.lua
package.path = "tests/?.lua;" .. package.path
local game = require("game")
local me = game.unit
local function near(a, b) return math.abs(a - b) < 1e-6 end
local DAY = 86400

local ns = game.LoadAddon(".")
local R = ns.Rested

-- Rested XP arithmetic
local char = { level = 20, xpMax = 1000, rest = 0, resting = true, lastSeen = 0 }
assert(near(R.Estimate(char, 8 * 3600, 0).levels, 0.05), "5% per 8 hours in an inn")
assert(near(R.Estimate(char, 10 * DAY, 0).untilFull, 0) and near(R.Estimate(char, 20 * DAY, 0).levels, 1.5), "full after 10 days")
assert(near(R.Estimate(char, 12 * DAY, 0).wasted, 0.3), "two days missed")
char.resting = false
assert(near(R.Estimate(char, 8 * 3600, 0).levels, 0.0125), "a quarter outside")
assert(near(R.Estimate(char, 0, 5).cap, 1.8) and near(R.Estimate(char, 8 * 3600, 5).levels, 0.015), "Well Rested")
assert(R.RankFor(1.5) == 0 and R.RankFor(1.56) == 1 and R.RankFor(1.8) == 5 and R.RankFor(9) == 5)
assert(R.Estimate({ level = 60, maxed = true, xpMax = 1 }, 0, 0) == nil and R.Estimate({ level = 5 }, 0, 0) == nil)
assert(near(R.Estimate({ xpMax = 100, rest = 10, lastSeen = 50 }, 0, 0).levels, 0.1), "a clock that goes backwards")

-- Money text
local M = ns.Statistics.ParseMoney
assert(M(game.Coins("1,250", 3, 4)) == 12500304 and M(game.Coins("1.250", 0, 0)) == 12500000 and M("37") == 37)
assert(M("--") == nil and M(nil) == nil and M("5|TInterface\\MoneyFrame\\UI-SilverIcon:0|t") == 500)

-- First login, with some characters seen before
local function Alt(name, class, level, days, rest, resting, money, zone)
    return { name = name, class = class, level = level, xp = 300, xpMax = 1000, rest = rest * 1000, resting = resting,
        lastSeen = game.now - days * DAY, money = money, zone = zone, maxed = level == 60 or nil, ruleset = "Normal" }
end
AltStarDB = { characters = {
    A = Alt("Brannoc", "WARRIOR", 34, 9, 0.6, true, 412300, "Ironforge"),
    B = Alt("Selwyna", "PRIEST", 22, 3, 0.9, true, 98100, "Stormwind City"),
    C = Alt("Tib", "ROGUE", 41, 5, 0.4, false, 1204500, "Stranglethorn Vale"),
    D = Alt("Morvane", "WARLOCK", 60, 1, 0, true, 23418800, "Stormwind City"),
    E = Alt("Oakhide", "DRUID", 17, 12, 1.4, true, 20350, "Darnassus"),
    F = Alt("Fennel", "HUNTER", 28, 1, 0.1, true, 310000, "Darnassus"),
    G = Alt("Aldreth", "PALADIN", 12, 0.4, 0.2, true, 8100, "Goldshire"),
} }
me.surname = "Dawnwhisper"
me.guid, me.name, me.class, me.level, me.xp, me.xpMax = "ME", "Lirael", "MAGE", 38, 400, 1000
me.rest, me.resting, me.money, me.zone = 250, false, 1802000, "Dustwallow Marsh"
game.Event("ADDON_LOADED", "SomeOtherAddon"); assert(not ns.db)
game.Event("ADDON_LOADED", "AltStar")
assert(table.concat(game.screen, ", ") == "# Characters window, Text size, # Rested XP, Login reminder, Well Rested rank, # Mail, Mail reminder, # Statistics, Show with the character window, Show when inspecting")
game.Event("PLAYER_ENTERING_WORLD", true, false)
assert(AltStarDB.characters.ME.rest == 250)
game.Wait(5)
assert(#game.printed == 1 and game.printed[1]:find("Oakhide") and game.printed[1]:find("Brannoc"), "login reminder")

local names = {}
for _, e in ipairs((ns.GetAlts())) do names[#names + 1] = e.char.name end
assert(table.concat(names, " ") == "Oakhide Brannoc Selwyna Aldreth Fennel Tib Lirael Dawnwhisper Morvane" , table.concat(names, " "))

-- The alts window
SlashCmdList.ALTSTAR("")
local window = AltStarAltsWindow
assert(window:IsShown() and window.headline.text:find("Oakhide") and window.total.text:find("8 characters"))
game.Dump("/tmp/alts.txt", window)
local row = window.list.rows[1]
game.Fire(row, "OnEnter"); assert(table.concat(GameTooltip.lines, "\n"):find("Missed so far"))
game.Fire(row, "OnClick", "RightButton"); assert(game.popup[1] == "ALTSTAR_REMOVE" and game.popup[2] == "E")
StaticPopupDialogs.ALTSTAR_REMOVE.OnAccept(nil, "E")
assert(not AltStarDB.characters.E and window.headline.text:find("Brannoc"))
ns.RemoveCharacter("ME"); assert(AltStarDB.characters.ME, "never removes the character being played")
game.Fire(window.list, "OnMouseWheel", -1); game.Fire(window.list, "OnMouseWheel", 1)

-- Rulesets: one heading each, the played one first, and no combined gold
local function Shape()
    local t = {}
    for _, i in ipairs(window.list.items) do t[#t + 1] = i.char and "." or i.ruleset .. i.count end
    return table.concat(t, " ")
end
local function Redraw() window:Hide(); window:Show() end
Redraw(); assert(Shape() == ". . . . . . ." and window.total.text:find("g|r"), Shape())
AltStarDB.characters.A.ruleset, AltStarDB.characters.B.ruleset = "Hardcore", nil
Redraw()
assert(Shape() == "Normal5 . . . . . Hardcore1 . Ruleset known after next login1 .", Shape())
assert(window.total.text == "7 characters")
local head = window.list.rows[1]
assert(head.ruleset:IsShown() and not head.name:IsShown() and head.rulesetMoney.text:find("5 characters"))
game.Fire(head, "OnEnter"); game.Fire(head, "OnClick", "LeftButton")
assert(not AltStarLevelsWindow, "a heading is not a character")
game.Dump("/tmp/rulesets.txt", window)
game.rules.PvPRuleset = true; game.Event("PLAYER_MONEY"); assert(AltStarDB.characters.ME.ruleset == "PvP")
game.rules.RPRuleset = true; game.Event("PLAYER_MONEY"); assert(AltStarDB.characters.ME.ruleset == "RP-PvP")
game.rules.RPRuleset = nil; game.Event("PLAYER_MONEY"); assert(AltStarDB.characters.ME.ruleset == "RP-PvP", "no answer keeps the saved one")
game.rules.RPRuleset, game.rules.PvPRuleset = false, false; game.Event("PLAYER_MONEY")
assert(AltStarDB.characters.ME.ruleset == "Normal")
AltStarDB.characters.A.ruleset, AltStarDB.characters.B.ruleset = "Normal", "Normal"

-- Mail: only what is yours to lose, and only while standing at a mailbox
game.inbox = { { money = 0, cod = 0, days = 1 }, { money = 0, cod = 500, days = 1, items = 1 }, { money = 0, cod = 0, days = 20, items = 2 }, { money = 90, cod = 0, days = 2 } }
game.Event("MAIL_INBOX_UPDATE"); assert(not AltStarDB.characters.ME.mail)
game.Event("MAIL_SHOW"); game.Event("MAIL_INBOX_UPDATE"); assert(#AltStarDB.characters.ME.mail == 2)
local left, soon = ns.NextMail(AltStarDB.characters.ME); assert(left == 2 * DAY and soon)
AltStarDB.characters.ME.mail = { game.now - 5, game.now + 9 * DAY }
left, soon = ns.NextMail(AltStarDB.characters.ME); assert(left == 9 * DAY and not soon, "expired mail is skipped")
game.inbox = {}; game.Event("MAIL_INBOX_UPDATE"); assert(not AltStarDB.characters.ME.mail); game.Event("MAIL_CLOSED")
AltStarDB.characters.A.mail = { game.now + 2 * DAY + 3600 }
Redraw(); assert(window.list.rows[1].detail.text:find("Mail expires in 2d 1h"))
game.Dump("/tmp/alts.txt", window)

-- Level history. ME logged in at level 38 with 400 of 1000 XP
local saved = AltStarDB.characters.ME.levels
assert(saved[38].partial and saved[38].start == 400 and saved[38].max == 1000)
game.Wait(600); me.xp = 700
game.Event("QUEST_TURNED_IN", 1, 200, 0); game.Event("UI_INFO_MESSAGE", 7, "Discovered Camp 9: 50 experience gained"); game.Event("UI_INFO_MESSAGE", 3, "Took 99 things")
game.Event("PLAYER_XP_UPDATE", "player")
local list = ns.Levels.List(AltStarDB.characters.ME)
assert(list[1].current and list[1].gained == 300 and list[1].quest == 200 and list[1].explore == 50 and list[1].seconds >= 600)
-- A quest finishes the level, and is reported before the level-up: 300 belong to level 38, 100 to level 39
game.Event("QUEST_TURNED_IN", 2, 400, 0)
me.level, me.xp, me.xpMax = 39, 100, 1200; game.Event("PLAYER_LEVEL_UP", 39)
assert(saved[38].done and saved[38].quest + saved[38].explore == 600 and saved[39].quest == 50, saved[39].quest)
game.Wait(2); assert(saved[39].max == 1200)
-- The other way round: the level-up comes first
game.Wait(7200); me.level, me.xp, me.xpMax = 40, 30, 1400; game.Event("PLAYER_LEVEL_UP", 40); game.Event("QUEST_TURNED_IN", 3, 500, 0)
assert(saved[40].quest == 30 and saved[39].quest == 520 and not saved[39].partial)
game.Wait(2); game.Event("PLAYER_XP_UPDATE", "player")
list = ns.Levels.List(AltStarDB.characters.ME)
local average, full = ns.Levels.Average(list); assert(full == 1 and average == 7202)
game.Fire(window.list.rows[1], "OnClick", "LeftButton"); assert(AltStarLevelsWindow:IsShown() and AltStarLevelsWindow.note.text:find("Log in"))
SlashCmdList.ALTSTAR("levels"); assert(AltStarLevelsWindow.summary.text == "2h 0m per level" and #AltStarLevelsWindow.list.items == 3)
saved[38].quest, saved[38].explore, me.xp = 260, 60, 480; game.Event("PLAYER_XP_UPDATE", "player")
game.Dump("/tmp/levels.txt", AltStarLevelsWindow)
SlashCmdList.ALTSTAR("levels"); assert(not AltStarLevelsWindow:IsShown())
me.level, me.xpMax = 60, 0; game.Event("PLAYER_LEVEL_UP", 60); assert(saved[40].done and not saved[60]); game.Event("QUEST_TURNED_IN", 4, 10, 0)
me.level, me.xp, me.xpMax = 38, 400, 1000; AltStarDB.characters.ME.maxed = nil; game.Event("PLAYER_MONEY")
window:Hide()

-- Since last time
local char = AltStarDB.characters.ME
assert(char.visit and not char.lastVisit, "a first copy is saved at login")
char.lastVisit = { time = game.now - DAY, amounts = {} }
for id, amount in pairs(char.visit.amounts) do char.lastVisit.amounts[id] = amount end
char.lastVisit.amounts[51] = 376
char.lastVisit.amounts[328] = char.visit.amounts[328] - 125000

-- Statistics beside the character window
CharacterFrame:Show()
local panel = AltStarStatsPanel
assert(panel:IsShown() and panel.title.text == "Lirael Dawnwhisper" and panel.totalValue.text:find("^412"))
assert(panel.list.items[1].category.name == "Wealth" and panel.list.items[2].stat, "wealth first, opened")
local L = panel:Rect(); assert(L >= 647 + 64, "clear of the tabs")
CharacterFrame.ModeTabs.points = {}; CharacterFrame.ModeTabs:SetPoint("TOPLEFT", CharacterFrame, "BOTTOMLEFT", 12, 0); game.Wait(0)
local l, _, t = panel:Rect(); assert(l == 647 + 4 and t == 780, "beside the window when the tabs are below it")
game.Dump("/tmp/own.txt", panel)
local function RowOf(id) for _, i in ipairs(panel.list.items) do if i.stat and i.stat.id == id then return i end end end
AltStarDB.expanded[5] = true; game.Event("CRITERIA_UPDATE"); game.Wait(1)
AltStarDB.expanded[4] = false; game.Event("CRITERIA_UPDATE"); game.Wait(1)
local found; for _, r in ipairs(panel.list.rows) do if r.shown and r.item and r.item.stat and r.item.stat.id == 51 then found = r end end
assert(found.value.text == "388" and found.extra.text == "+12", found.extra.text)
AltStarDB.expanded[4], AltStarDB.expanded[5] = nil, nil; game.Event("CRITERIA_UPDATE"); game.Wait(1)
game.Event("CRITERIA_UPDATE"); game.Wait(1)
local before = #panel.list.items
game.Fire(panel.list.rows[1], "OnClick"); assert(#panel.list.items == before - 11 and AltStarDB.expanded[4] == false)
game.Fire(panel.list.rows[1], "OnClick")
CharacterFrame:Hide(); assert(not panel:IsShown())

-- Inspecting
game.OpenInspectUI(); game.Event("ADDON_LOADED", "Blizzard_InspectUI")
local function Inspect(guid, name)
    InspectFrame:Hide(); game.target = { guid = guid, name = name }; InspectFrame.unit = "target"; InspectFrame:Show()
end
local comparison = CreateFrame("Frame", "AchievementFrameComparison", UIParent)
comparison.shown = false; comparison:RegisterEvent("INSPECT_ACHIEVEMENT_READY")
Inspect("P1", "Goldwyn")
assert(not comparison.events.INSPECT_ACHIEVEMENT_READY, "a hidden comparison window stays quiet")
comparison:Show(); assert(comparison.events.INSPECT_ACHIEVEMENT_READY); comparison:Hide()
assert(game.requests == 1 and panel.message.text:find("Reading") and not panel.content:IsShown())
game.Event("INSPECT_ACHIEVEMENT_READY", "SOMEONE"); assert(panel.message.text:find("Reading"), "ignores other answers")
game.Event("INSPECT_ACHIEVEMENT_READY", "P1")
assert(panel.content:IsShown() and panel.totalValue.text:find("1,250") and panel.note.text:find("2,150") and not game.comparing)
game.Dump("/tmp/inspect.txt", panel)
assert(panel.list.rows[1].extra.text:find("You") and panel.list.rows[2].value.text:find("1,250") and panel.list.rows[2].extra.text:find("^412"), "your number beside theirs")
Inspect("P2", "Second"); assert(game.requests == 1, "waits between requests")
game.Wait(5); assert(game.requests == 2)
Inspect("P1", "Goldwyn"); assert(game.requests == 2 and panel.totalValue.text:find("1,250"), "remembered")
Inspect("P3", "Third"); game.Wait(5); game.Wait(15)
assert(panel.message.text:find("didn't answer"))
Inspect("P4", "Fourth"); InspectFrame:Hide(); game.Event("INSPECT_ACHIEVEMENT_READY", "P4"); assert(not panel:IsShown())
Inspect(game.secret, game.secret); assert(panel.message.text:find("hides"))
InspectFrame:Hide()

-- Options
ns.settings.showWithInspect, ns.settings.showWithCharacter = false, false
Inspect("P5", "Fifth"); assert(not panel:IsShown()); InspectFrame:Hide()
CharacterFrame:Show(); assert(not panel:IsShown()); CharacterFrame:Hide()
SlashCmdList.ALTSTAR("stats"); assert(panel:IsShown()); SlashCmdList.ALTSTAR("stats"); assert(not panel:IsShown())
SlashCmdList.ALTSTAR("options"); assert(game.opened == 7)

-- Your own "per day" figure never shows as another player's
local seen
ns.Statistics.RequestUnit("target", false, function() end); game.Wait(5)
ns.Statistics.RequestUnit("target", true, function(v) seen = v end); game.Wait(5)
game.Event("INSPECT_ACHIEVEMENT_READY", "P5")
assert(seen and seen[95] == nil and seen[51] == "240" and ns.Statistics.ReadOwn()[95] == "4")
-- A name that has not loaded keeps the saved one
local first = me.name; me.name = UNKNOWN; ns.GetAlts(); me.name = first
assert(AltStarDB.characters.ME.name == "Lirael Dawnwhisper")

-- On an info bar. Without a bar's library (everything above) the plugin stays away
local created = 0
LibStub = { GetLibrary = function(_, name, silent)
    assert(name == "LibDataBroker-1.1" and silent)
    return { NewDataObject = function(_, id, object) assert(id == "AltStar"); created = created + 1; game.source = object; return object end }
end }
game.Event("PLAYER_ENTERING_WORLD", false, false); game.Event("PLAYER_ENTERING_WORLD", false, false)
local source = game.source
local function Plain(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Hover() GameTooltip.lines = {}; source.OnTooltipShow(GameTooltip); return Plain(table.concat(GameTooltip.lines, "\n")) end
assert(created == 1 and source.type == "data source")
local others = AltStarDB.characters
local function Only(...) AltStarDB.characters = {}; for _, k in ipairs({ ... }) do AltStarDB.characters[k] = others[k] end; game.Event("PLAYER_MONEY") end
local function Put(days, rest) return Alt("Ana Brightwood", "MAGE", 20, days, rest, true, 0, "Ironforge") end
others.X, others.Y = Put(20, 1), Put(0, 1.29); others.Y.name = "Bo"
others.X.mail = { game.now + DAY }
Only("ME", "X", "Y"); assert(Plain(source.text) == "Ana: full", source.text)
local tip = Hover()
assert(tip:find("Play Ana Brightwood next", 1, true) and tip:find("Bo  20: 129%  full in 1d 9h", 1, true) and tip:find("playing now") and tip:find("mail expires in 1d 0h"), tip)
Only("ME", "Y"); assert(Plain(source.text) == "Bo: full in 1d 9h", source.text)
Only("ME"); assert(Plain(source.text) == "Keep playing Lirael", source.text)
me.level = 60; Only("ME"); assert(source.text == "AltStar"); assert(Hover():find("No leveling characters yet")); me.level = 38
for i = 1, 14 do others["Z" .. i] = Put(i, 0.1) end
Only("Z1", "Z2", "Z3", "Z4", "Z5", "Z6", "Z7", "Z8", "Z9", "Z10", "Z11", "Z12", "Z13", "Z14"); assert(Hover():find("and 3 more"), "the list stays short")
for i = 1, 14 do others["Z" .. i] = nil end
others.X, others.Y, AltStarDB.characters = nil, nil, others; game.Event("PLAYER_MONEY")
local shown = window:IsShown()
source.OnClick(nil, "LeftButton"); assert(window:IsShown() ~= shown); source.OnClick(nil, "LeftButton")
game.opened = nil; source.OnClick(nil, "RightButton"); assert(game.opened == 7)

-- More rested XP than the plain limit reveals the Well Rested perk
me.rest = 1620; game.Event("UPDATE_EXHAUSTION"); assert(ns.settings.wellRestedRank == 2)
-- Leaving the world can read as zero XP; the saved amount has to survive
me.xpMax, me.rest = 0, nil; game.Event("PLAYER_LOGOUT"); assert(AltStarDB.characters.ME.rest == 1620)

-- So can resting and money, whichever of the two events comes first and whatever asks for a refresh in between
for _, order in ipairs({ { "PLAYER_LOGOUT" }, { "PLAYER_LEAVING_WORLD", "PLAYER_LOGOUT" }, { "PLAYER_LOGOUT", "PLAYER_LEAVING_WORLD" } }) do
    me.xpMax, me.rest, me.resting, me.money = 1000, 200, true, 919
    game.Event("PLAYER_ENTERING_WORLD", false, false)
    me.resting, me.money = false, 0
    game.now = game.now + 60
    for _, event in ipairs(order) do game.Event(event); game.Event("PLAYER_UPDATE_RESTING"); ns.GetAlts() end
    local left = AltStarDB.characters.ME
    assert(left.resting == true and left.money == 919 and left.lastSeen == game.now, order[1])
end
-- A loading screen is not a logout: the new values count again after it
game.Event("PLAYER_ENTERING_WORLD", false, false)
assert(AltStarDB.characters.ME.resting == false and AltStarDB.characters.ME.money == 0)

-- Before version 2, logging out could save wrong values. They become unknown, and the good ones stay
AltStarDB.version = 1
AltStarDB.characters.H = Alt("Hale", "MAGE", 9, 1, 0.48, false, 0, "Stormwind City")
AltStarDB.characters.I = Alt("Ina", "MAGE", 9, 1, 0.48, true, 50, "Stormwind City")
game.Event("ADDON_LOADED", "AltStar")
local old, good = AltStarDB.characters.H, AltStarDB.characters.I
assert(AltStarDB.version == 2 and old.resting == nil and old.money == nil and good.resting and good.money == 50)
window:Hide(); window:Show()
for _, r in ipairs(window.list.rows) do
    if r.item and r.item.char == old then assert(r.detail.text == "Stormwind City" and r.money.text == ""); game.Fire(r, "OnEnter"); old = nil end
end
assert(not old and table.concat(GameTooltip.lines, " "):find("Log in on it once"))
old = AltStarDB.characters.H; old.resting, old.money = false, 0
game.Event("ADDON_LOADED", "AltStar"); assert(old.resting == false and old.money == 0, "only once")
AltStarDB.characters.H, AltStarDB.characters.I = nil, nil

-- Nine characters fit at every text size, with or without headings, and a tenth scrolls
local function Fits()
    local _, _, top, bottom = window:Rect()
    assert(top - bottom <= UIParent:GetHeight())
    local _, _, _, listBottom = window.list:Rect(); local _, _, buttons = window.options:Rect(); assert(listBottom > buttons)
    local _, _, _, adviceBottom = window.advice:Rect(); local _, _, reasonTop, reasonBottom = window.reason:Rect()
    assert(reasonBottom > adviceBottom and reasonTop < select(4, window.headline:Rect()))
    local shown = 0
    for i, r in ipairs(window.list.rows) do
        if r:IsShown() then
            local _, _, rt, rb = r:Rect(); assert(rb >= listBottom - 0.01 and select(4, r.detail:Rect()) >= rb)
            local other = window.list.rows[i + 1]; if other then assert(near(rb, (select(3, other:Rect())))) end
            if r.item.char then shown = shown + 1 end
        end
    end
    return shown
end
local everyone = AltStarDB.characters
AltStarDB.characters = { ME = everyone.ME }
for i, c in ipairs({ { "Brannoc Stonebrook", "WARRIOR", 34, 9, 1, true, 412300, "Ironforge" }, { "Selwyna Ashford", "PRIEST", 22, 3, 0.9, true, 98100, "Stormwind City" },
    { "Tib Quickfingers", "ROGUE", 41, 5, 0.4, false, 1204500, "Stranglethorn Vale" }, { "Morvane Duskwither", "WARLOCK", 60, 1, 0, true, 23418800, "Stormwind City" },
    { "Oakhide Mossmantle", "DRUID", 17, 12, 1.4, true, 20350, "Darnassus" }, { "Fennel Longstride", "HUNTER", 28, 1, 0.1, true, 310000, "Darnassus" },
    { "Aldreth Dawnhammer", "PALADIN", 12, 0.4, 0.2, true, 8100, "Goldshire" }, { "Ana Brightwood", "MAGE", 1, 0.1, 0.48, true, 50, "Lion's Pride Inn" } }) do
    AltStarDB.characters["N" .. i] = Alt(unpack(c))
end
assert(ns.settings.textSize == 14)
for _, size in ipairs({ 14, 10, 18 }) do
    game.options.textSize:SetValue(size); assert(Fits() == 9, size)
    assert(window.list.rows[1].name.size == size and window.list.rows[9].seen.size == size)
end
game.options.textSize:SetValue(14)
game.Dump("/tmp/alts.txt", window)
AltStarDB.characters.N1.ruleset, AltStarDB.characters.N2.ruleset = "Hardcore", "PvP"; ns.RefreshAlts(); assert(Fits() == 9, "headings do not take their place")
AltStarDB.characters.N1.ruleset, AltStarDB.characters.N2.ruleset = "Normal", "Normal"
AltStarDB.characters.N9 = Alt("Number", "MAGE", 9, 9, 0.1, true, 50, "Ironforge"); ns.RefreshAlts(); assert(Fits() == 9)
AltStarDB.characters = everyone; ns.RefreshAlts()
window:Hide()

-- Next login, on the same character eight hours later: the estimate is compared with the real value
AltStarDB.settings.wellRestedRank = 0
AltStarDB.characters.ME.rest = 200
me.xpMax, me.rest, me.resting = 1000, 212, true
game.now = game.now + 8 * 3600
for _, f in ipairs(game.frames) do f.events = {} end
ns = game.LoadAddon("."); game.Event("ADDON_LOADED", "AltStar"); game.Event("PLAYER_ENTERING_WORLD", true, false)
local check = AltStarDB.lastCheck
assert(check and near(check.predicted, 0.2125) and near(check.actual, 0.212))

-- With EllesmereUI: its painter gets every piece, once, and its font only when the game has no custom one
for _, custom in ipairs({ false, true }) do
    STANDARD_TEXT_FONT = custom and "Interface\\AddOns\\NaowhForever\\Core\\Media\\Fonts\\Naowh.ttf" or "Fonts\\FRIZQT__.TTF"
    for _, f in ipairs(game.frames) do f.events = {} end
    local painted, apply, changed, accent = {}, nil, nil, { 0.1, 0.2, 0.3 }
    local painter = { GetAccentColor = function() return unpack(accent) end, OnLooksChanged = function(f) changed = f end }
    for _, method in ipairs({ "Shell", "CloseButton", "Button", "Font" }) do
        painter[method] = function(object) assert(object.kind and not painted[object]); painted[object] = true; painted[method] = (painted[method] or 0) + 1 end
    end
    EllesmereUI = { RegisterSkin = function(name, f) assert(name == "AltStar"); apply = f end }
    ns = game.LoadAddon("."); game.Event("ADDON_LOADED", "AltStar"); game.Event("PLAYER_ENTERING_WORLD", true, false)
    if custom then ns.ToggleAlts(); assert(not painted.Shell); apply(painter) else apply(painter); ns.ToggleAlts() end
    assert(painted.Shell == 1 and painted.CloseButton == 1 and painted.Button == 2)
    assert(custom == (painted.Font == nil), "font choice")
    accent = { 0.4, 0.5, 0.6 }; changed()
    assert(AltStarAltsWindow.list.rows[1].marker.color[3] == 0.6, "accent follows the theme")
    if custom then AltStarAltsWindow.list:ScrollToTop() end
end
io.write("All tests passed\n")
