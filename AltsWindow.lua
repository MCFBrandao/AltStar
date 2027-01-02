-- The alts window: who to play next, then every character with its rested XP.
local _, ns = ...

local UI = ns.UI
local MIN_ROWS = 9                                  -- characters that fit without scrolling
local NAME_WIDTH, STATUS_WIDTH, MONEY_WIDTH = 225, 215, 105   -- at the default text size
local window

local function SetBar(bar, rested)
    bar:SetMinMaxValues(0, rested.cap)
    bar:SetValue(rested.levels)
    bar:SetStatusBarColor(unpack(rested.full and UI.colors.warning or UI.colors.accent))
end

local function ShowTooltip(row)
    if not row.item.char then return end
    local char, rested = row.item.char, row.item.rested
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetText(ns.ClassText(char, char.name))
    if char.xpMax and char.xpMax > 0 and not char.maxed then
        GameTooltip:AddDoubleLine("Level progress", ("%d%%"):format(char.xp / char.xpMax * 100), nil, nil, nil, 1, 1, 1)
    end
    if rested then
        GameTooltip:AddDoubleLine("Rested XP", ("%s of %s"):format(
            BreakUpLargeNumbers(math.floor(rested.levels * char.xpMax)),
            BreakUpLargeNumbers(math.floor(rested.cap * char.xpMax))), nil, nil, nil, 1, 1, 1)
        GameTooltip:AddDoubleLine("Gains per day", ("%.1f%% of a level"):format(rested.perDay * 100), nil, nil, nil, 1, 1, 1)
        if rested.full and rested.fullFor > 60 then
            GameTooltip:AddDoubleLine("Full for", ns.Duration(rested.fullFor), nil, nil, nil, unpack(UI.colors.warning))
            GameTooltip:AddDoubleLine("Missed so far", ("%.1f%% of a level"):format(rested.wasted * 100), nil, nil, nil, unpack(UI.colors.warning))
        end
        if char.resting == false then
            local r, g, b = unpack(UI.colors.warning)
            GameTooltip:AddLine("Outside a rest area, so it gains about four times slower.", r, g, b, true)
        end
        if char.resting == nil then
            GameTooltip:AddLine("Log in on it once to update its rest area. Until then, this assumes it is outside one.", 0.6, 0.6, 0.6, true)
        end
        if not row.item.current then
            GameTooltip:AddLine("Estimated since the last logout.", 0.6, 0.6, 0.6, true)
        end
    end
    local mail, soon = ns.NextMail(char)
    if mail then
        local color = UI.colors[soon and "warning" or "text"]
        GameTooltip:AddDoubleLine("Next mail expires in", ns.Duration(mail), nil, nil, nil, unpack(color))
    end
    GameTooltip:AddLine("Click for level history.", 0.6, 0.6, 0.6, true)
    if not row.item.current then
        GameTooltip:AddLine("Right-click to remove from the list.", 0.6, 0.6, 0.6, true)
    end
    GameTooltip:Show()
end

local function CreateRow(list)
    local row = CreateFrame("Button", nil, list)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    UI.Fill(row, "HIGHLIGHT", 1, 1, 1, 0.05):SetAllPoints()
    row.marker = UI.AccentFill(row, "ARTWORK")
    row.marker:SetPoint("LEFT")

    row.name = UI.Text(row, "GameFontHighlight")
    row.name:SetPoint("TOPLEFT", 10, -6)
    row.detail = UI.Text(row, nil, "muted")
    row.detail:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)

    row.status = UI.Text(row)
    row.bar = UI.Bar(row, 6)

    row.money = UI.Text(row, nil, nil, "RIGHT")
    row.money:SetPoint("TOPRIGHT", -6, -6)
    row.seen = UI.Text(row, nil, "muted", "RIGHT")
    row.seen:SetPoint("TOPRIGHT", row.money, "BOTTOMRIGHT", 0, -4)

    row.pieces = { row.name, row.detail, row.status, row.money, row.seen }

    -- A ruleset's heading uses a row of its own.
    row.ruleset = UI.Text(row, "GameFontHighlight", "accent")
    row.ruleset:SetPoint("BOTTOMLEFT", 10, 7)
    row.rulesetMoney = UI.Text(row, nil, nil, "RIGHT")
    row.rulesetMoney:SetPoint("BOTTOMRIGHT", -6, 8)

    row:SetScript("OnEnter", ShowTooltip)
    row:SetScript("OnLeave", GameTooltip_Hide)
    row:SetScript("OnClick", function(self, button)
        if not self.item.char then return end
        if button == "LeftButton" then
            ns.ToggleLevels(self.item.key, window)
        elseif not self.item.current then
            StaticPopup_Show("ALTSTAR_REMOVE", self.item.char.name or UNKNOWN, nil, self.item.key)
        end
    end)
    return row
end

local function RowHeight()
    return 2 * ns.settings.textSize + 18
end

-- Everything in a row follows the text size.
local function LayoutRow(row)
    local size = ns.settings.textSize
    local scale = size / ns.defaults.textSize
    row.textSize = size
    for _, text in ipairs({ row.name, row.detail, row.status, row.money, row.seen, row.ruleset, row.rulesetMoney }) do
        UI.SetTextSize(text, size)
    end
    row.marker:SetSize(2, RowHeight() - 12)
    row.name:SetWidth(NAME_WIDTH * scale)
    row.detail:SetWidth(NAME_WIDTH * scale)
    local left = 20 + NAME_WIDTH * scale
    row.status:ClearAllPoints()
    row.status:SetPoint("TOPLEFT", left, -6)
    row.status:SetWidth(STATUS_WIDTH * scale)
    row.bar:ClearAllPoints()
    row.bar:SetPoint("TOPLEFT", left, -(size + 14))
    row.bar:SetWidth(STATUS_WIDTH * scale)
    row.money:SetWidth(MONEY_WIDTH * scale)
    row.seen:SetWidth(MONEY_WIDTH * scale)
end

local function UpdateRow(row, item)
    if row.textSize ~= ns.settings.textSize then
        LayoutRow(row)
    end
    local char, rested = item.char, item.rested
    for _, piece in ipairs(row.pieces) do
        piece:SetShown(char ~= nil)
    end
    row.ruleset:SetShown(char == nil)
    row.rulesetMoney:SetShown(char == nil)
    if not char then
        row.marker:Hide()
        row.bar:Hide()
        row.ruleset:SetText(item.ruleset)
        row.rulesetMoney:SetText(("%d character%s   %s"):format(item.count, item.count == 1 and "" or "s", ns.Money(item.money)))
        return
    end
    row.marker:SetShown(item.current)
    row.name:SetText(ns.ClassText(char, char.name) .. ("  |cff999999%d|r"):format(char.level or 0))
    local place = char.zone or "Unknown place"
    if char.resting ~= nil then
        place = (char.resting and "Resting" or "Not resting") .. (char.zone and ", " .. char.zone or "")
    end
    row.detail:SetText(place)
    local mail, soon = ns.NextMail(char)
    if soon then
        row.detail:SetText(UI.WARNING .. "Mail expires in " .. ns.Duration(mail) .. "|r")
    end
    row.money:SetText(char.money and ns.Money(char.money) or "")
    row.seen:SetText(item.current and "Playing now" or ns.Duration(GetServerTime() - char.lastSeen) .. " ago")

    row.bar:SetShown(rested ~= nil)
    if not rested then
        row.status:SetText(char.maxed and "|cff999999No rested XP needed|r" or "|cff999999No XP data yet|r")
        return
    end
    SetBar(row.bar, rested)
    local percent = ("%d%%"):format(rested.levels * 100)
    if rested.full then
        row.status:SetText(percent .. "  " .. UI.WARNING .. (item.current and "full" or "full, losing rested XP") .. "|r")
    else
        row.status:SetText(percent .. "  |cff999999" .. (item.current and "full if away " or "full in ")
            .. ns.Duration(rested.untilFull) .. "|r")
    end
end

-- The entry worth playing next: whoever comes first in the sorted list and can still use rested XP.
function ns.Advice(entries)
    local first = entries[1]
    if not first or not first.rested then
        return "No leveling characters yet", "Log in once on each character to add it here."
    end
    local name = ns.ClassText(first.char, first.char.name)
    if first.current then
        if first.rested.full then
            return "Keep playing " .. name, "Its rested XP is full, so kills now stop you from losing any."
        end
        return "Keep playing " .. name, "It would be the first to fill up, in " .. ns.Duration(first.rested.untilFull) .. " away."
    end
    if first.rested.full then
        return "Play " .. name .. " next", ("Rested XP is full. It loses about %.1f%% of a level per day."):format(first.rested.perDay * 100)
    end
    return "Play " .. name .. " next", "Nobody is losing rested XP. This one fills up first, in " .. ns.Duration(first.rested.untilFull) .. "."
end

local RULESETS = { "Normal", "PvP", "RP", "RP-PvP", "Hardcore" }
local UNSORTED = "Ruleset known after next login"

-- Puts a heading above each ruleset, the one being played first. With a single ruleset there is nothing to separate.
local function Group(entries)
    local groups, names, first = {}, {}, nil
    for _, entry in ipairs(entries) do
        local name = entry.char.ruleset or UNSORTED
        groups[name] = groups[name] or { ruleset = name, count = 0, money = 0 }
        local group = groups[name]
        group.count, group.money = group.count + 1, group.money + (entry.char.money or 0)
        table.insert(group, entry)
        if entry.current then
            first = name
        end
    end
    for _, name in ipairs({ first or UNSORTED, unpack(RULESETS) }) do
        if groups[name] and not tContains(names, name) then
            table.insert(names, name)
        end
    end
    if groups[UNSORTED] and not tContains(names, UNSORTED) then
        table.insert(names, UNSORTED)
    end
    if #names < 2 then
        return entries, #names
    end
    local items = {}
    for _, name in ipairs(names) do
        table.insert(items, groups[name])
        for _, entry in ipairs(groups[name]) do
            table.insert(items, entry)
        end
    end
    return items, #names
end

-- Sizes the window for its text and for at least nine characters, not counting the ruleset headings.
local function Layout(headings)
    local size = ns.settings.textSize
    local scale = size / ns.defaults.textSize
    local rowHeight = RowHeight()
    local top = 2 * size + 31                       -- the advice box
    local around = 30 + top + 6 + 6 + 40            -- title, gaps, list border and buttons
    local rows = math.min(MIN_ROWS + headings, math.floor((UIParent:GetHeight() - around) / rowHeight))
    local width = math.floor((NAME_WIDTH + STATUS_WIDTH + MONEY_WIDTH) * scale) + 46
    window:SetSize(width + 27, around + rows * rowHeight)
    window.advice:SetHeight(top)
    window.inset:ClearAllPoints()
    window.inset:SetPoint("TOPLEFT", 12, -(36 + top))
    window.inset:SetSize(width + 6, rows * rowHeight + 6)
    window.list:SetSize(width, rows * rowHeight)
    if window.textSize ~= size then
        window.textSize = size
        window.list:SetRowHeight(rowHeight)
        UI.SetTextSize(window.headline, size + 4)
        UI.SetTextSize(window.reason, size)
        UI.SetTextSize(window.total, size)
        -- The title and the buttons have a fixed height.
        for _, text in ipairs({ window.title, window.options.label, window.stats.label }) do
            UI.SetTextSize(text, math.min(size, 15))
        end
    end
end

local function Refresh()
    local entries, money = ns.GetAlts()
    local items, groups = Group(entries)
    local headline, reason = ns.Advice(entries)
    window.headline:SetText(headline)
    window.reason:SetText(reason)
    -- Gold can't move between rulesets, so each heading has its own total.
    window.total:SetText(("%d character%s"):format(#entries, #entries == 1 and "" or "s")
        .. (groups < 2 and "   " .. ns.Money(money) or ""))
    Layout(groups < 2 and 0 or groups)
    window.list:SetItems(items)
end

local function CreateWindow()
    window = UI.Panel("AltStarAltsWindow", 600, 560, ns.title)
    window:SetFrameStrata("HIGH")
    window:SetMovable(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relativePoint, x, y = self:GetPoint()
        ns.db.position = { point, relativePoint, x, y }
    end)
    local position = ns.db.position
    if position then
        window:SetPoint(position[1], UIParent, position[2], position[3], position[4])
    else
        window:SetPoint("CENTER")
    end
    table.insert(UISpecialFrames, "AltStarAltsWindow")

    local advice = UI.Inset(window)
    advice:SetPoint("TOPLEFT", 12, -30)
    advice:SetPoint("TOPRIGHT", -9, -30)
    window.advice = advice
    window.headline = UI.Text(advice, "GameFontHighlightLarge")
    window.headline:SetPoint("TOPLEFT", 12, -10)
    window.headline:SetPoint("RIGHT", -12, 0)
    window.reason = UI.Text(advice, nil, "muted")
    window.reason:SetPoint("TOPLEFT", window.headline, "BOTTOMLEFT", 0, -5)
    window.reason:SetPoint("RIGHT", -12, 0)

    local inset = UI.Inset(window)
    window.inset = inset
    window.list = UI.List(inset, RowHeight(), CreateRow, UpdateRow)
    window.list:SetPoint("TOPLEFT", 3, -3)

    window.total = UI.Text(window, nil, "muted")
    window.total:SetPoint("BOTTOMLEFT", 14, 14)
    local options = UI.Button(window, "Options", 90, ns.OpenOptions)
    options:SetPoint("BOTTOMRIGHT", -12, 9)
    local stats = UI.Button(window, "My stats", 90, function() ns.ToggleOwnStats() end)
    stats:SetPoint("RIGHT", options, "LEFT", -6, 0)
    window.options, window.stats = options, stats

    -- Keeps the countdowns current while the window is open.
    window:SetScript("OnShow", function(self)
        Refresh()
        self.ticker = C_Timer.NewTicker(30, Refresh)
    end)
    window:SetScript("OnHide", function(self)
        self.ticker:Cancel()
    end)
end

StaticPopupDialogs.ALTSTAR_REMOVE = {
    text = "Remove %s from the list? It comes back the next time you log in on it.",
    button1 = REMOVE,
    button2 = CANCEL,
    OnAccept = function(_, key)
        ns.RemoveCharacter(key)
        ns.RefreshAlts()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

function ns.RefreshAlts()
    ns.RefreshBroker()
    if window and window:IsShown() then
        Refresh()
    end
end

function ns.ToggleAlts()
    if not window then
        CreateWindow()
    end
    window:SetShown(not window:IsShown())
end
