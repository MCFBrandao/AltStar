-- The level history of one character: time per level, and a bar that shows where its XP came from.
local _, ns = ...

local UI = ns.UI
local WIDTH, ROW_HEIGHT, VISIBLE = 380, 46, 7
local BAR_WIDTH = WIDTH - 51
local EXPLORE, OTHER = { 0.36, 0.72, 0.75 }, { 0.55, 0.55, 0.55 }
local window, shownKey

local function Segment(row, paint)
    local segment = paint and UI.Fill(row, "ARTWORK", unpack(paint)) or UI.AccentFill(row, "ARTWORK")
    segment:SetHeight(6)
    return segment
end

local function CreateRow(list)
    local row = CreateFrame("Frame", nil, list)
    row.name = UI.Text(row, "GameFontHighlight")
    row.name:SetPoint("TOPLEFT", 10, -6)
    row.time = UI.Text(row, nil, nil, "RIGHT")
    row.time:SetPoint("TOPRIGHT", -6, -7)
    local back = UI.Fill(row, "BACKGROUND", 0, 0, 0, 0.6)
    back:SetPoint("TOPLEFT", 10, -22)
    back:SetSize(BAR_WIDTH, 6)
    row.segments = { Segment(row), Segment(row, EXPLORE), Segment(row, OTHER) }
    row.detail = UI.Text(row, nil, "muted")
    row.detail:SetPoint("TOPLEFT", 10, -32)
    return row
end

local function UpdateRow(row, entry)
    row.name:SetText("Level " .. entry.level)
    row.time:SetText((entry.partial and "at least " or "") .. ns.Duration(entry.seconds) .. (entry.current and " so far" or ""))
    local gained = entry.gained or 0
    local shares = { 0, 0, 0 }
    if gained > 0 then
        shares = { entry.quest / gained, entry.explore / gained, (gained - entry.quest - entry.explore) / gained }
    end
    local x = 10
    for index, segment in ipairs(row.segments) do
        local width = shares[index] * BAR_WIDTH
        segment:SetShown(width > 0)
        if width > 0 then
            segment:ClearAllPoints()
            segment:SetPoint("TOPLEFT", x, -22)
            segment:SetWidth(width)
            x = x + width
        end
    end
    if gained > 0 then
        row.detail:SetText(("Quests %.0f%%   Exploration %.0f%%   Kills and other %.0f%%"):format(
            shares[1] * 100, shares[2] * 100, shares[3] * 100))
    else
        row.detail:SetText(entry.current and "No XP gained yet" or "No XP details for this level")
    end
end

local function Refresh()
    local char = ns.db.characters[shownKey]
    if not char then
        window:Hide()
        return
    end
    local list = ns.Levels.List(char)
    local average, count = ns.Levels.Average(list)
    window.title:SetText(char.name or UNKNOWN)
    window.summary:SetText(average and ("%s per level"):format(ns.Duration(average)) or "Level history")
    if average then
        window.note:SetText(("Average of %d full level%s, online time only."):format(count, count == 1 and "" or "s"))
    elseif #list > 0 then
        window.note:SetText("The average appears after the first full level.")
    else
        window.note:SetText(char.maxed and "This character was already at the top level." or "Log in on this character to start recording.")
    end
    window.list:SetItems(list)
end

local function Legend(previous, label, paint)
    local swatch = paint and UI.Fill(window, "ARTWORK", unpack(paint)) or UI.AccentFill(window, "ARTWORK")
    swatch:SetSize(8, 8)
    if previous then
        swatch:SetPoint("LEFT", previous, "RIGHT", 14, 0)
    else
        swatch:SetPoint("BOTTOMLEFT", 14, 14)
    end
    local text = UI.Text(window, nil, "muted")
    text:SetPoint("LEFT", swatch, "RIGHT", 5, 0)
    text:SetText(label)
    return text
end

local function CreateWindow()
    window = UI.Panel("AltStarLevelsWindow", WIDTH, 90 + ROW_HEIGHT * VISIBLE + 6 + 34)
    window:SetFrameStrata("HIGH")
    table.insert(UISpecialFrames, "AltStarLevelsWindow")

    local top = UI.Inset(window)
    top:SetPoint("TOPLEFT", 12, -30)
    top:SetPoint("TOPRIGHT", -9, -30)
    top:SetHeight(54)
    window.summary = UI.Text(top, "GameFontHighlightLarge")
    window.summary:SetPoint("TOPLEFT", 12, -10)
    window.note = UI.Text(top, nil, "muted")
    window.note:SetPoint("TOPLEFT", window.summary, "BOTTOMLEFT", 0, -5)

    local inset = UI.Inset(window)
    inset:SetPoint("TOPLEFT", 12, -90)
    inset:SetSize(WIDTH - 21, ROW_HEIGHT * VISIBLE + 6)
    window.list = UI.List(inset, ROW_HEIGHT, CreateRow, UpdateRow)
    window.list:SetPoint("TOPLEFT", 3, -3)
    window.list:SetSize(WIDTH - 27, ROW_HEIGHT * VISIBLE)

    Legend(Legend(Legend(nil, "Quests"), "Exploration", EXPLORE), "Kills and other", OTHER)
end

-- Opens beside the alts window when that is open. The same character again closes it.
function ns.ToggleLevels(key, beside)
    if not window then
        CreateWindow()
    end
    if window:IsShown() and shownKey == key then
        window:Hide()
        return
    end
    shownKey = key
    window:ClearAllPoints()
    if beside then
        window:SetPoint("TOPLEFT", beside, "TOPRIGHT", 4, 0)
    else
        window:SetPoint("CENTER")
    end
    window.list:ScrollToTop()
    window:Show()
    window:Raise()
    Refresh()
end

function ns.RefreshLevels()
    if window and window:IsShown() then
        Refresh()
    end
end
