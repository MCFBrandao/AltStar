-- The alts window: who to play next, then every character with its rested XP.
local _, ns = ...

local UI = ns.UI
local ROW_HEIGHT = 44
local window

local function SetBar(bar, rested)
    bar:SetMinMaxValues(0, rested.cap)
    bar:SetValue(rested.levels)
    bar:SetStatusBarColor(unpack(rested.full and UI.colors.warning or UI.colors.accent))
end

local function ShowTooltip(row)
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
        if not char.resting then
            local r, g, b = unpack(UI.colors.warning)
            GameTooltip:AddLine("Outside a rest area, so it gains about four times slower.", r, g, b, true)
        end
        if not row.item.current then
            GameTooltip:AddLine("Estimated since the last logout.", 0.6, 0.6, 0.6, true)
        end
    end
    if not row.item.current then
        GameTooltip:AddLine("Right-click to remove from the list.", 0.6, 0.6, 0.6, true)
    end
    GameTooltip:Show()
end

local function CreateRow(list)
    local row = CreateFrame("Button", nil, list)
    row:RegisterForClicks("RightButtonUp")
    UI.Fill(row, "HIGHLIGHT", 1, 1, 1, 0.05):SetAllPoints()
    row.marker = UI.AccentFill(row, "ARTWORK")
    row.marker:SetSize(2, ROW_HEIGHT - 12)
    row.marker:SetPoint("LEFT")

    row.name = UI.Text(row, "GameFontHighlight")
    row.name:SetPoint("TOPLEFT", 10, -7)
    row.name:SetWidth(170)
    row.detail = UI.Text(row, nil, "muted")
    row.detail:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)
    row.detail:SetWidth(170)

    row.status = UI.Text(row)
    row.status:SetPoint("TOPLEFT", 190, -8)
    row.status:SetWidth(210)
    row.bar = UI.Bar(row, 6)
    row.bar:SetPoint("TOPLEFT", 190, -27)
    row.bar:SetWidth(210)

    row.money = UI.Text(row, nil, nil, "RIGHT")
    row.money:SetPoint("TOPRIGHT", -6, -8)
    row.money:SetWidth(105)
    row.seen = UI.Text(row, nil, "muted", "RIGHT")
    row.seen:SetPoint("TOPRIGHT", -6, -25)
    row.seen:SetWidth(105)

    row:SetScript("OnEnter", ShowTooltip)
    row:SetScript("OnLeave", GameTooltip_Hide)
    row:SetScript("OnClick", function(self)
        if not self.item.current then
            StaticPopup_Show("ALTSTAR_REMOVE", self.item.char.name or UNKNOWN, nil, self.item.key)
        end
    end)
    return row
end

local function UpdateRow(row, item)
    local char, rested = item.char, item.rested
    row.marker:SetShown(item.current)
    row.name:SetText(ns.ClassText(char, char.name) .. ("  |cff999999%d|r"):format(char.level or 0))
    row.detail:SetText((char.resting and "Resting" or "Not resting") .. (char.zone and ", " .. char.zone or ""))
    row.money:SetText(ns.Money(char.money or 0))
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
local function Advice(entries)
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

local function Refresh()
    local entries, money = ns.GetAlts()
    local headline, reason = Advice(entries)
    window.headline:SetText(headline)
    window.reason:SetText(reason)
    window.total:SetText(("%d character%s   %s"):format(#entries, #entries == 1 and "" or "s", ns.Money(money)))
    window.list:SetItems(entries)
end

local function CreateWindow()
    window = UI.Panel("AltStarAltsWindow", 540, 444, ns.title)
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
    advice:SetHeight(54)
    window.headline = UI.Text(advice, "GameFontHighlightLarge")
    window.headline:SetPoint("TOPLEFT", 12, -10)
    window.headline:SetPoint("RIGHT", -12, 0)
    window.reason = UI.Text(advice, nil, "muted")
    window.reason:SetPoint("TOPLEFT", window.headline, "BOTTOMLEFT", 0, -5)
    window.reason:SetPoint("RIGHT", -12, 0)

    local inset = UI.Inset(window)
    inset:SetPoint("TOPLEFT", 12, -90)
    inset:SetSize(519, ROW_HEIGHT * 7 + 6)
    window.list = UI.List(inset, ROW_HEIGHT, CreateRow, UpdateRow)
    window.list:SetPoint("TOPLEFT", 3, -3)
    window.list:SetSize(513, ROW_HEIGHT * 7)

    window.total = UI.Text(window, nil, "muted")
    window.total:SetPoint("BOTTOMLEFT", 14, 14)
    local options = UI.Button(window, "Options", 90, ns.OpenOptions)
    options:SetPoint("BOTTOMRIGHT", -12, 9)
    local stats = UI.Button(window, "My stats", 90, function() ns.ToggleOwnStats() end)
    stats:SetPoint("RIGHT", options, "LEFT", -6, 0)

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
