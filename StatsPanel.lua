-- The statistics panel that opens beside the character window and the inspect window.
local _, ns = ...

local UI = ns.UI
local Statistics = ns.Statistics
local ROW_HEIGHT = 20
local WIDTH = 380
local COLUMN = 84   -- your own number, or what grew

local panel, values, mine, showing
local waitingRefresh = false

local function Display(stat, value)
    if value == nil then
        return "|cff999999--|r"
    end
    if stat.money then
        local copper = Statistics.ParseMoney(value)
        if copper then
            return ns.Money(copper)
        end
    end
    local number = tonumber(value)
    if number and number == math.floor(number) then
        return BreakUpLargeNumbers(number)
    end
    return tostring(value)
end

-- How much one of your own numbers grew since last time. Empty when it didn't.
local function Growth(stat)
    local visit = Statistics.LastVisit()
    local now, before = Statistics.Amount(stat, values[stat.id]), visit and visit.amounts[stat.id]
    if not now or not visit or now <= (before or 0) then
        return ""
    end
    local grown = now - (before or 0)
    if stat.money then
        return "+" .. ns.Money(grown)
    end
    return "+" .. (grown == math.floor(grown) and BreakUpLargeNumbers(grown) or ("%.1f"):format(grown))
end

local function IsExpanded(category)
    local saved = ns.db.expanded[category.id]
    if saved == nil then
        return category.isWealth or false
    end
    return saved
end

local function Headline()
    local total = Statistics.ParseMoney(values[Statistics.TOTAL_GOLD])
    local peak = Statistics.ParseMoney(values[Statistics.PEAK_GOLD])
    panel.totalValue:SetText(total and ns.Money(total) or "--")
    panel.peakValue:SetText(peak and ns.Money(peak) or "--")
    if total and peak and peak > total then
        panel.note:SetText(ns.Money(peak - total) .. " of the peak isn't in recorded income.")
    elseif showing.own then
        panel.note:SetText("Carrying " .. ns.Money(GetMoney()) .. " now.")
    else
        panel.note:SetText("")
    end
end

local function Draw()
    if not values then return end
    Headline()
    local items = {}
    for _, category in ipairs(Statistics.Categories()) do
        local expanded = IsExpanded(category)
        table.insert(items, { category = category, expanded = expanded })
        if expanded then
            for _, stat in ipairs(category.stats) do
                table.insert(items, { stat = stat })
            end
        end
    end
    panel.list:SetItems(items)
end

local function CreateRow(list)
    local row = CreateFrame("Button", nil, list)
    row.header = UI.Fill(row, "BACKGROUND", 1, 1, 1, 0.08)
    row.header:SetPoint("TOPLEFT", 0, -1)
    row.header:SetPoint("BOTTOMRIGHT", 0, 1)
    UI.Fill(row, "HIGHLIGHT", 1, 1, 1, 0.05):SetAllPoints()
    row.extra = UI.Text(row, nil, nil, "RIGHT")
    row.extra:SetPoint("RIGHT", -6, 0)
    row.extra:SetWidth(COLUMN)
    row.value = UI.Text(row, nil, nil, "RIGHT")
    row.value:SetPoint("RIGHT", -COLUMN - 12, 0)
    row.name = UI.Text(row)
    row.name:SetPoint("LEFT", 8, 0)
    row.name:SetPoint("RIGHT", row.value, "LEFT", -8, 0)
    row:SetScript("OnClick", function(self)
        local category = self.item.category
        if category then
            ns.db.expanded[category.id] = not self.item.expanded
            Draw()
        end
    end)
    row:SetScript("OnEnter", function(self)
        if self.name:IsTruncated() then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.name:GetText())
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", GameTooltip_Hide)
    return row
end

local function UpdateRow(row, item)
    row.header:SetShown(item.category ~= nil)
    if item.category then
        local visit = showing.own and Statistics.LastVisit()
        row.name:SetText((item.expanded and "-  " or "+  ") .. item.category.name)
        row.name:SetTextColor(unpack(UI.colors.accent))
        row.value:SetText(item.expanded and "|cff999999" .. (showing.own and "Now" or "Them") .. "|r" or "")
        row.extra:SetText(item.expanded and "|cff999999" .. (showing.own and (visit and "Since " .. date("%d %b", visit.time) or "")
            or "You") .. "|r" or "")
        row.extra:SetTextColor(unpack(UI.colors.text))
    else
        row.name:SetText(item.stat.name)
        row.name:SetTextColor(unpack(UI.colors.text))
        row.value:SetText(Display(item.stat, values[item.stat.id]))
        row.extra:SetText(showing.own and Growth(item.stat) or Display(item.stat, mine[item.stat.id]))
        row.extra:SetTextColor(unpack(UI.colors[showing.own and "accent" or "muted"]))
    end
end

local function SetMessage(text)
    panel.message:SetText(text or "")
    panel.content:SetShown(text == nil)
end

local function LoadStats(skipCache)
    values = nil
    if showing.own then
        values = Statistics.ReadOwn()
        SetMessage(nil)
        Draw()
        return
    end
    SetMessage("Reading statistics...")
    Statistics.RequestUnit(showing.unit, skipCache, function(result, problem)
        values, mine = result, result and Statistics.ReadOwn()
        SetMessage(problem)
        Draw()
    end)
end

local function CreatePanel()
    panel = UI.Panel("AltStarStatsPanel", WIDTH, 434)
    table.insert(UISpecialFrames, "AltStarStatsPanel")

    panel.message = UI.Text(panel, "GameFontHighlight", "muted", "CENTER")
    panel.message:SetPoint("CENTER")
    panel.message:SetWidth(WIDTH - 50)
    panel.message:SetWordWrap(true)

    local content = CreateFrame("Frame", nil, panel)
    content:SetPoint("TOPLEFT", 12, -30)
    content:SetPoint("BOTTOMRIGHT", -9, 40)
    panel.content = content

    local function Card(label, point)
        local card = UI.Inset(content)
        card:SetSize((WIDTH - 29) / 2, 46)
        card:SetPoint(point)
        local caption = UI.Text(card, nil, "accent")
        caption:SetPoint("TOPLEFT", 10, -8)
        caption:SetText(label)
        local value = UI.Text(card, "GameFontHighlight")
        value:SetPoint("TOPLEFT", caption, "BOTTOMLEFT", 0, -5)
        return value
    end
    panel.totalValue = Card("Total gold acquired", "TOPLEFT")
    panel.peakValue = Card("Most gold owned", "TOPRIGHT")
    panel.note = UI.Text(content, nil, "muted")
    panel.note:SetPoint("TOPLEFT", 2, -54)
    panel.note:SetPoint("RIGHT")

    local inset = UI.Inset(content)
    inset:SetPoint("TOPLEFT", 0, -74)
    inset:SetSize(WIDTH - 21, ROW_HEIGHT * 14 + 6)
    panel.list = UI.List(inset, ROW_HEIGHT, CreateRow, UpdateRow)
    panel.list:SetPoint("TOPLEFT", 3, -3)
    panel.list:SetSize(WIDTH - 27, ROW_HEIGHT * 14)

    local refresh = UI.Button(panel, "Refresh", 90, function() LoadStats(true) end)
    refresh:SetPoint("BOTTOMRIGHT", -12, 9)
    local alts = UI.Button(panel, "Alts", 90, function() ns.ToggleAlts() end)
    alts:SetPoint("RIGHT", refresh, "LEFT", -6, 0)

    panel:SetScript("OnHide", function()
        Statistics.Cancel()
        showing, values = nil, nil
    end)
end

local function Open(target, title, anchor)
    if not panel then
        CreatePanel()
    end
    panel:Hide()
    showing = target
    panel.title:SetText(title or "Statistics")
    if anchor then
        panel:SetFrameStrata(anchor:GetFrameStrata())
        UI.PlaceBeside(panel, anchor)
        -- Another addon may move the tabs while the window opens, so look again once it has settled.
        C_Timer.After(0, function()
            if showing == target then
                UI.PlaceBeside(panel, anchor)
            end
        end)
    else
        panel:SetFrameStrata("HIGH")
        panel:ClearAllPoints()
        panel:SetPoint("CENTER")
    end
    panel.list:ScrollToTop()
    panel:Show()
    panel:Raise()
    LoadStats(false)
end

local function CloseFor(owner)
    if panel and showing and showing.owner == owner then
        panel:Hide()
    end
end

function ns.ToggleOwnStats()
    if showing and showing.own then
        panel:Hide()
    else
        Open({ own = true, owner = "manual" }, ns.FullName("player"))
    end
end

CharacterFrame:HookScript("OnShow", function(self)
    if ns.settings.showWithCharacter and not (showing and showing.owner == "inspect") then
        Open({ own = true, owner = "character" }, ns.FullName("player"), self)
    end
end)
CharacterFrame:HookScript("OnHide", function()
    CloseFor("character")
end)

local function HookInspect()
    InspectFrame:HookScript("OnShow", function(self)
        local unit = self.unit
        if ns.settings.showWithInspect and unit then
            Open({ unit = unit, own = ns.Safe(UnitIsUnit(unit, "player")), owner = "inspect" }, ns.FullName(unit), self)
        end
    end)
    InspectFrame:HookScript("OnHide", function()
        CloseFor("inspect")
    end)
end

if InspectFrame then
    HookInspect()
else
    ns.On("ADDON_LOADED", function(name)
        if name == "Blizzard_InspectUI" then
            HookInspect()
        end
    end)
end

-- Statistics change in bursts during play, so redraw at most once a second.
ns.On("CRITERIA_UPDATE", function()
    if not (showing and showing.own) or waitingRefresh then return end
    waitingRefresh = true
    C_Timer.After(1, function()
        waitingRefresh = false
        if showing and showing.own then
            values = Statistics.ReadOwn()
            Draw()
        end
    end)
end)
