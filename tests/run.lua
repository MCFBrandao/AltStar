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
        lastSeen = game.now - days * DAY, money = money, zone = zone, maxed = level == 60 or nil }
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
assert(table.concat(game.screen, ", ") == "# Rested XP, Login reminder, Well Rested rank, # Statistics, Show with the character window, Show when inspecting")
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
game.Fire(row, "OnClick"); assert(game.popup[1] == "ALTSTAR_REMOVE" and game.popup[2] == "E")
StaticPopupDialogs.ALTSTAR_REMOVE.OnAccept(nil, "E")
assert(not AltStarDB.characters.E and window.headline.text:find("Brannoc"))
ns.RemoveCharacter("ME"); assert(AltStarDB.characters.ME, "never removes the character being played")
game.Fire(window.list, "OnMouseWheel", -1); game.Fire(window.list, "OnMouseWheel", 1)
window:Hide()

-- Statistics beside the character window
CharacterFrame:Show()
local panel = AltStarStatsPanel
assert(panel:IsShown() and panel.title.text == "Lirael Dawnwhisper" and panel.totalValue.text:find("^412"))
assert(panel.list.items[1].category.name == "Wealth" and panel.list.items[2].stat, "wealth first, opened")
local L = panel:Rect(); assert(L >= 647 + 64, "clear of the tabs")
CharacterFrame.ModeTabs.points = {}; CharacterFrame.ModeTabs:SetPoint("TOPLEFT", CharacterFrame, "BOTTOMLEFT", 12, 0); game.Wait(0)
local l, _, t = panel:Rect(); assert(l == 647 + 4 and t == 780, "beside the window when the tabs are below it")
game.Dump("/tmp/own.txt", panel)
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

-- More rested XP than the plain limit reveals the Well Rested perk
me.rest = 1620; game.Event("UPDATE_EXHAUSTION"); assert(ns.settings.wellRestedRank == 2)
-- Leaving the world can read as zero XP; the saved amount has to survive
me.xpMax, me.rest = 0, nil; game.Event("PLAYER_LOGOUT"); assert(AltStarDB.characters.ME.rest == 1620)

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
