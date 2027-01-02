-- A stand-in for the game's API, with enough layout to find where everything is drawn.
local game = { now = 1000000, clock = 100, timers = {}, frames = {}, printed = {}, unit = {}, secret = {} }

local Region = {}
Region.__index = Region
local function New(kind, parent, name)
    local r = setmetatable({ kind = kind, parent = parent, points = {}, shown = true, scripts = {}, hooks = {}, events = {} }, Region)
    r.order = #game.frames + 1
    game.frames[r.order] = r
    if name then _G[name] = r end
    return r
end
local function Fire(self, script, ...)
    if self.scripts[script] then self.scripts[script](self, ...) end
    for _, hook in ipairs(self.hooks[script] or {}) do hook(self, ...) end
end
game.Fire = Fire
function Region:SetSize(w, h) self.w, self.h = w, h end
function Region:SetWidth(w) self.w = w end
function Region:SetHeight(h) self.h = h end
function Region:SetPoint(point, a, b, c, d)
    local rel, relPoint, x, y = self.parent, point, 0, 0
    if type(a) == "table" then
        rel, relPoint = a, point
        if type(b) == "string" then relPoint, x, y = b, c or 0, d or 0 elseif b then x, y = b, c end
    elseif type(a) == "number" then x, y = a, b end
    assert(rel, "anchor without a frame")
    self.points[#self.points + 1] = { point, rel, relPoint, x, y }
end
function Region:ClearAllPoints() self.points = {} end
function Region:SetAllPoints() self:SetPoint("TOPLEFT") self:SetPoint("BOTTOMRIGHT") end
function Region:GetPoint() return unpack(self.points[1]) end
function Region:IsShown() return self.shown end
function Region:Show() if not self.shown then self.shown = true; Fire(self, "OnShow") end end
function Region:Hide() if self.shown then self.shown = false; Fire(self, "OnHide") end end
function Region:SetShown(s) assert(type(s) == "boolean", "SetShown needs a boolean"); if s then self:Show() else self:Hide() end end
function Region:SetScript(n, f) self.scripts[n] = f end
function Region:HookScript(n, f) self.hooks[n] = self.hooks[n] or {}; table.insert(self.hooks[n], f) end
function Region:RegisterEvent(e) self.events[e] = true end
function Region:UnregisterEvent(e) self.events[e] = nil end
function Region:IsVisible() return self:IsDrawn() end
function Region:CreateTexture(_, layer) local r = New("Texture", self); r.layer = layer; return r end
function Region:CreateFontString(_, layer, font) local r = New("Text", self); r.layer, r.font = layer, font; return r end
function Region:SetVertexColor(...) self.color = { ... } end
function Region:SetTextColor(...) self.color = { ... } end
function Region:SetBackdropColor(...) self.back = { ... } end
function Region:SetBackdropBorderColor(...) self.edge = { ... } end
function Region:SetStatusBarColor(...) self.barColor = { ... } end
function Region:GetRight() return (select(2, self:Rect())) end
function Region:SetText(t) self.text = t end
function Region:GetText() return self.text end
function Region:GetFont() return STANDARD_TEXT_FONT, self.size or ({ GameFontHighlightLarge = 16, GameFontHighlight = 12 })[self.font] or 10, "" end
function Region:SetFont(path, size, flags) assert(path and size > 0 and flags); self.size = size end
function Region:SetJustifyH(j) self.justify = j end
function Region:SetMinMaxValues(a, b) self.min, self.max = a, b end
function Region:SetValue(v)
    v = math.max(self.min or 0, math.min(self.max or 0, v))
    if v ~= self.value then self.value = v; Fire(self, "OnValueChanged", v) end
end
function Region:GetValue() return self.value or 0 end
function Region:GetThumbTexture() self.thumb = self.thumb or New("Thumb", self); return self.thumb end
function Region:GetFrameStrata() return "MEDIUM" end
function Region:IsTruncated() return false end
function Region:GetHeight() local _, _, t, b = self:Rect(); return t - b end
for _, name in ipairs({ "SetTexture", "SetAtlas", "SetWordWrap", "SetBackdrop", "SetClampedToScreen", "EnableMouse", "SetStatusBarTexture",
    "SetClipsChildren", "EnableMouseWheel", "SetOrientation", "SetValueStep", "SetObeyStepOnDrag", "SetThumbTexture",
    "RegisterForClicks", "SetFrameStrata", "SetMovable", "RegisterForDrag", "StartMoving", "StopMovingOrSizing", "Raise" }) do
    Region[name] = function() end
end

-- Left, right, top and bottom, with y growing upwards.
function Region:Rect()
    if self.fixed then return unpack(self.fixed) end
    local l, r, t, b, cx, cy
    for _, p in ipairs(self.points) do
        local L, R, T, B = p[2]:Rect()
        local x = (p[3]:find("LEFT") and L or p[3]:find("RIGHT") and R or (L + R) / 2) + p[4]
        local y = (p[3]:find("TOP") and T or p[3]:find("BOTTOM") and B or (T + B) / 2) + p[5]
        if p[1]:find("LEFT") then l = x elseif p[1]:find("RIGHT") then r = x else cx = x end
        if p[1]:find("TOP") then t = y elseif p[1]:find("BOTTOM") then b = y else cy = y end
    end
    local w = self.w or (self.kind == "Text" and #(self.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") * 6) or 0
    local h = self.h or (self.kind == "Text" and (select(2, self:GetFont()))) or 0
    if l and not r then r = l + w elseif r and not l then l = r - w elseif not l then l, r = cx - w / 2, cx + w / 2 end
    if t and not b then b = t - h elseif b and not t then t = b + h elseif not t then t, b = cy + h / 2, cy - h / 2 end
    return l, r, t, b
end
function Region:IsDrawn()
    local r = self
    while r do if not r.shown then return false end r = r.parent end
    return true
end

UIParent = New("Frame"); UIParent.fixed = { 0, 1280, 800, 0 }
function CreateFrame(kind, name, parent, template)
    local f = New(kind, parent, name)
    f.template = template
    assert(not template, "unknown template")
    return f
end
local function Window(name, l, r, t, b)
    local f = New("Window", UIParent, name)
    f.fixed, f.shown = { l, r, t, b }, false
    f.ModeTabs = New("Frame", f); f.ModeTabs:SetSize(64, 384); f.ModeTabs:SetPoint("TOPLEFT", f, "TOPRIGHT", 0, -30)
    return f
end
Window("CharacterFrame", 16, 647, 780, 330)
game.OpenInspectUI = function() Window("InspectFrame", 16, 414, 780, 330) end

function game.Event(event, ...)
    for i = 1, #game.frames do
        local f = game.frames[i]
        if f.events[event] then Fire(f, "OnEvent", event, ...) end
    end
end
function game.Wait(seconds)
    game.now, game.clock = game.now + seconds, game.clock + seconds
    local due = {}
    for i = #game.timers, 1, -1 do
        if game.timers[i].at <= game.clock then table.insert(due, 1, table.remove(game.timers, i)) end
    end
    for _, t in ipairs(due) do t.f() end
end
C_Timer = {
    After = function(s, f) table.insert(game.timers, { at = game.clock + s, f = f }) end,
    NewTicker = function() return { Cancel = function() end } end,
}

local me = game.unit
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
function issecretvalue(v) return v == game.secret end
game.rules = { HardcoreRuleset = false, RPRuleset = false, PvPRuleset = false }
Enum = { GameRule = { HardcoreRuleset = "HardcoreRuleset", RPRuleset = "RPRuleset", PvPRuleset = "PvPRuleset" } }
C_GameRules = { IsGameRuleActive = function(rule) return game.rules[rule] end }
function GetGameMessageInfo(id) return id == 7 and "ERR_ZONE_EXPLORED_XP" or "ERR_OTHER" end
game.inbox = {}
function GetInboxNumItems() return #game.inbox, #game.inbox end
function GetInboxHeaderInfo(i) local m = game.inbox[i]; return nil, nil, "Someone", "Hello", m.money, m.cod, m.days, m.items end
function tContains(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
date = function(format, time) assert(format == "%d %b" and time); return "30 Dec" end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function print(t) table.insert(game.printed, t) end
C_AddOns = { GetAddOnMetadata = function() return "AltStar Forever" end }
function GetTime() return game.clock end
function GetServerTime() return game.now end
function UnitGUID(u) if u == "player" then return me.guid end return game.target and game.target.guid end
function UnitFullName(u) if u == "player" then return me.name, me.surname end return game.target.name, game.target.surname end
function UnitClass() return me.class, me.class end
function UnitLevel() return me.level end
function UnitXP() return me.xp end
function UnitXPMax() return me.xpMax end
function UnitIsUnit() return false end
function GetXPExhaustion() return me.rest end
function IsResting() return me.resting end
function IsXPUserDisabled() return false end
function GetMaxPlayerLevel() return 60 end
GetMaxLevelForPlayerExpansion = GetMaxPlayerLevel
function GetMoney() return me.money end
function GetRealZoneText() return me.zone end
function InCombatLockdown() return false end
function BreakUpLargeNumbers(n)
    local s = tostring(n); local k
    repeat s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2") until k == 0
    return s
end
RAID_CLASS_COLORS = {}
for class, hex in pairs({ WARRIOR = "c79c6e", MAGE = "69ccf0", ROGUE = "fff569", DRUID = "ff7d0a", PRIEST = "ffffff", WARLOCK = "9482c9", HUNTER = "abd473", PALADIN = "f58cba" }) do
    RAID_CLASS_COLORS[class] = { WrapTextInColorCode = function(_, t) return "|cff" .. hex .. t .. "|r" end }
end
UNKNOWN, REMOVE, CANCEL = "Unknown", "Remove", "Cancel"
UISpecialFrames, StaticPopupDialogs, SlashCmdList = {}, {}, {}
function StaticPopup_Show(which, _, _, data) game.popup = { which, data } end
GameTooltip = setmetatable({ lines = {} }, { __index = function(t, k)
    assert(({ SetOwner = 1, SetText = 1, AddLine = 1, AddDoubleLine = 1, Show = 1 })[k], k)
    return function(_, a, b) if k == "SetText" then t.lines = {} end; if type(a) == "string" then table.insert(t.lines, a .. (type(b) == "string" and ": " .. b or "")) end end
end })
function GameTooltip_Hide() end

MinimalSliderWithSteppersMixin = { Label = { Right = 2 } }
function CreateSettingsListSectionHeaderInitializer(n) return "# " .. n end
game.options, game.screen = {}, {}
Settings = {
    RegisterVerticalLayoutCategory = function() return { GetID = function() return 7 end }, { AddInitializer = function(_, h) table.insert(game.screen, h) end } end,
    RegisterAddOnSetting = function(_, variable, key, tbl, kind, label, default)
        assert(type(tbl[key]) == kind and type(default) == kind)
        table.insert(game.screen, label)
        local s = { SetValueChangedCallback = function(s, f) s.f = f end, SetValue = function(s, v) tbl[key] = v; if s.f then s.f(s, v) end end }
        game.options[key] = s
        return s
    end,
    CreateCheckbox = function() end, CreateSlider = function() end, RegisterAddOnCategory = function() end,
    CreateSliderOptions = function() return { SetLabelFormatter = function() end } end,
    OpenToCategory = function(id) game.opened = id end,
}

-- Statistics: category -> { id, name, criteria type, own value, other player's value }
local function Coins(g, s, c) return ("%s|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t %d|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t %d|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t"):format(g, s, c) end
game.Coins = Coins
game.stats = {
    { 1, "Combat", -1, { { 11, "Total damage done", 1, "1843200", "90412" } } },
    { 2, "Kills", -1, { { 21, "Creatures killed", 1, "5120", "812" }, { 22, "Critters killed", 1, "214", "--" } } },
    { 3, "Creatures", 2, { { 31, "Beasts killed", 1, "1903", "77" } } },
    { 4, "Wealth", -1, {
        { 328, "Total gold acquired", 67, Coins("412", 8, 20), Coins("1,250", 0, 0) }, { 753, "Average gold earned per day", 1, "91200", "42000" },
        { 334, "Most gold ever owned", 86, Coins("180", 2, 0), Coins("3,400", 0, 0) },
        { 333, "Gold looted", 67, "2210450", "801200" }, { 326, "Gold from quest rewards", 62, "1100300", "930000" },
        { 921, "Gold from vendors", 59, "640200", "410000" }, { 919, "Gold earned from auctions", 80, "169870", "10350000" },
        { 1147, "Gold spent on travel", 63, "81200", "20100" }, { 1148, "Gold spent on postage", 66, "4300", "--" },
        { 329, "Auctions posted", 82, "61", "1204" }, { 330, "Auction purchases", 84, "18", "96" } } },
    { 5, "Quests", -1, { { 51, "Quests completed", 1, "388", "240" }, { 95, "Quests per day", 1, "4", "4" } } },
    { 6, "Travel", -1, { { 61, "Flight paths taken", 1, "142", "61" } } },
    { 7, "Deaths", -1, { { 71, "Total deaths", 1, "37", "12" } } },
}
local byID = {}
for _, c in ipairs(game.stats) do for _, s in ipairs(c[4]) do byID[s[1]] = s end end
local function Cat(id) for _, c in ipairs(game.stats) do if c[1] == id then return c end end end
function GetStatisticsCategoryList() local t = {}; for i, c in ipairs(game.stats) do t[i] = c[1] end; return t end
function GetCategoryInfo(id) local c = Cat(id); return c[2], c[3] end
function GetCategoryNumAchievements(id) return #Cat(id)[4] end
function GetStatistic(id, i) if i then return Cat(id)[4][i][4], false, Cat(id)[4][i][1] end return byID[id][4] end
function GetAchievementInfo(id) return id, byID[id][2] end
function GetAchievementNumCriteria() return 1 end
function GetAchievementCriteriaInfo(id) return "", byID[id][3] end
game.requests = 0
function SetAchievementComparisonUnit() game.requests = game.requests + 1; game.comparing = true; return true end
function ClearAchievementComparisonUnit() game.comparing = false end
function GetComparisonStatistic(id) assert(game.comparing, "read after clearing"); return byID[id][5] end

function game.LoadAddon(folder)
    local ns = {}
    for line in io.lines(folder .. "/AltStar.toc") do
        local file = line:match("^(%w+%.lua)%s*$")
        if file then assert(loadfile(folder .. "/" .. file))("AltStar", ns) end
    end
    return ns
end

-- Everything visible, back to front, for tests/preview.py.
function game.Dump(path, root)
    local out = assert(io.open(path, "w"))
    local function under(r) while r do if r == root then return true end r = r.parent end end
    local function depth(r) local d = 0; while r.parent do r = r.parent; d = d + 1 end return d end
    local rank = { Frame = 0, Texture = 1, StatusBar = 2, Thumb = 3, Text = 4 }
    local list = {}
    for _, r in ipairs(game.frames) do if under(r) and r:IsDrawn() and r.layer ~= "HIGHLIGHT" then list[#list + 1] = r end end
    table.sort(list, function(a, b)
        local da, db = depth(a) + (a.kind == "Text" and 20 or a.kind == "StatusBar" and 9 or 0), depth(b) + (b.kind == "Text" and 20 or b.kind == "StatusBar" and 9 or 0)
        return da == db and a.order < b.order or da < db
    end)
    for _, r in ipairs(list) do
        local L, R, T, B
        if r.kind ~= "Thumb" then L, R, T, B = r:Rect() end
        local function put(kind, c, extra) out:write(table.concat({ kind, L, R, T, B, c and table.concat(c, ",") or "", extra or "", r.justify or "", r.kind == "Text" and select(2, r:GetFont()) or "" }, "\t"), "\n") end
        if r.kind == "Texture" and not r.color then put("close") elseif r.kind == "Texture" then put("fill", r.color) end
        if r.kind == "StatusBar" then R = L + (R - L) * (r.value or 0) / r.max; put("fill", r.barColor) end
        if r.kind == "Thumb" and r.parent.max > 0 then
            local pl, pr, pt, pb = r.parent:Rect()
            L, R, T = pr - 5, pr - 1, pt - (pt - pb - 36) * r.parent:GetValue() / r.parent.max; B = T - 36; put("fill", r.color)
        end
        if r.kind == "Text" and (r.text or "") ~= "" then put("text", r.color, r.text) end
    end
    out:close()
end
return game
