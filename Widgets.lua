-- Shared pieces of the windows: flat dark panels in the spirit of EllesmereUI. When EllesmereUI is installed it
-- paints them itself, in the player's own theme, through its public skinning API.
local _, ns = ...

local WHITE = "Interface\\Buttons\\WHITE8X8"
local UI = {}
ns.UI = UI

UI.colors = {
    accent = { 0.86, 0.65, 0.50 },   -- replaced by the player's EllesmereUI accent color
    warning = { 0.93, 0.35, 0.30 },
    text = { 1.00, 1.00, 1.00 },
    muted = { 0.60, 0.60, 0.60 },
}
UI.WARNING = "|cffed594d"

local skin
local waiting = {}   -- { method, object } for pieces made before EllesmereUI handed over its painter
local accented = {}  -- { region, method } for everything drawn in the accent color

local function Skin(method, object)
    if skin then
        skin[method](object)
    else
        table.insert(waiting, { method, object })
    end
end

local function Accent(region, method)
    table.insert(accented, { region, method })
    region[method](region, unpack(UI.colors.accent))
end

local function ReadAccent()
    UI.colors.accent = { skin.GetAccentColor() }
    for _, entry in ipairs(accented) do
        entry[1][entry[2]](entry[1], unpack(UI.colors.accent))
    end
    ns.RefreshAlts()
end

if EllesmereUI and EllesmereUI.RegisterSkin then
    EllesmereUI.RegisterSkin("AltStar", function(painter)
        skin = painter
        for _, entry in ipairs(waiting) do
            skin[entry[1]](entry[2])
        end
        waiting = {}
        ReadAccent()
        skin.OnLooksChanged(ReadAccent)
    end)
end

-- Text uses the game's font objects, so it follows whatever font the player gave the game. If the game still has
-- its own font, EllesmereUI's font is used, so the window matches the rest of that interface.
local function ApplyFont(text)
    if STANDARD_TEXT_FONT:lower():find("^fonts[\\/]") then
        Skin("Font", text)
    end
end

function UI.Fill(parent, layer, r, g, b, a)
    local texture = parent:CreateTexture(nil, layer)
    texture:SetTexture(WHITE)
    texture:SetVertexColor(r, g, b, a or 1)
    return texture
end

function UI.AccentFill(parent, layer)
    local texture = UI.Fill(parent, layer, 1, 1, 1)
    Accent(texture, "SetVertexColor")
    return texture
end

function UI.Text(parent, font, color, justify)
    local text = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    ApplyFont(text)
    if color == "accent" then
        Accent(text, "SetTextColor")
    else
        text:SetTextColor(unpack(UI.colors[color or "text"]))
    end
    text:SetJustifyH(justify or "LEFT")
    text:SetWordWrap(false)
    return text
end

-- Changes only the size, so the text keeps the font it was given.
function UI.SetTextSize(text, size)
    local path, _, flags = text:GetFont()
    text:SetFont(path, size, flags)
end

-- A one pixel outline inside the frame's edge.
local function Outline(frame, shade)
    for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
        { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local line = UI.Fill(frame, "BORDER", shade, shade, shade)
        line:SetPoint(side[1])
        line:SetPoint(side[2])
        line:SetSize(1, 1)
    end
end

-- The darker box that holds content.
function UI.Inset(parent)
    local inset = CreateFrame("Frame", nil, parent)
    UI.Fill(inset, "BACKGROUND", 0, 0, 0, 0.3):SetAllPoints()
    return inset
end

function UI.Panel(name, width, height, title)
    local panel = CreateFrame("Frame", name, UIParent)
    panel:SetSize(width, height)
    panel:SetClampedToScreen(true)
    panel:EnableMouse(true)
    panel:Hide()
    UI.Fill(panel, "BACKGROUND", 0.07, 0.06, 0.05, 0.96):SetAllPoints()
    local top = UI.Fill(panel, "BORDER", 0, 0, 0, 0.5)
    top:SetPoint("TOPLEFT")
    top:SetPoint("TOPRIGHT")
    top:SetHeight(25)
    Outline(panel, 0.2)

    panel.title = UI.Text(panel, "GameFontHighlight", nil, "CENTER")
    panel.title:SetPoint("TOPLEFT", 28, -6)
    panel.title:SetPoint("TOPRIGHT", -28, -6)
    panel.title:SetText(title or "")

    local close = CreateFrame("Button", nil, panel)
    close:SetSize(25, 25)
    close:SetPoint("TOPRIGHT")
    close:SetScript("OnClick", function() panel:Hide() end)
    local glyph = close:CreateTexture(nil, "OVERLAY")
    glyph:SetAtlas("common-search-clearbutton")
    glyph:SetSize(14, 14)
    glyph:SetPoint("CENTER")
    Skin("Shell", panel)
    Skin("CloseButton", close)
    return panel
end

-- Opens a panel against a window's right edge, past the tabs when they stick out there. EllesmereUI can move the
-- tabs below the window, so their place is measured rather than assumed.
function UI.PlaceBeside(panel, window)
    local tabs, edge = window.ModeTabs, window:GetRight()
    local tabsRight = tabs and tabs:IsShown() and tabs:GetRight()
    local gap = edge and tabsRight and math.max(0, tabsRight - edge) or 0
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", window, "TOPRIGHT", gap + 4, 0)
end

function UI.Button(parent, label, width, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, 22)
    UI.Fill(button, "BACKGROUND", 0.08, 0.08, 0.08, 0.92):SetAllPoints()
    Outline(button, 0.2)
    UI.Fill(button, "HIGHLIGHT", 1, 1, 1, 0.05):SetAllPoints()
    button.label = UI.Text(button, nil, nil, "CENTER")
    button.label:SetPoint("CENTER")
    button.label:SetText(label)
    button:SetScript("OnClick", onClick)
    Skin("Button", button)
    return button
end

function UI.Bar(parent, height)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetHeight(height)
    bar:SetStatusBarTexture(WHITE)
    UI.Fill(bar, "BACKGROUND", 0, 0, 0, 0.6):SetAllPoints()
    return bar
end

-- A list that only creates as many rows as fit on screen.
function UI.List(parent, rowHeight, createRow, updateRow)
    local list = CreateFrame("Frame", nil, parent)
    list:SetClipsChildren(true)
    list:EnableMouseWheel(true)
    list.rows, list.items = {}, {}

    local slider = CreateFrame("Slider", nil, list)
    slider:SetOrientation("VERTICAL")
    slider:SetPoint("TOPRIGHT")
    slider:SetPoint("BOTTOMRIGHT")
    slider:SetWidth(6)
    slider:SetMinMaxValues(0, 0)
    slider:SetValueStep(1)
    slider:SetObeyStepOnDrag(true)
    slider:SetThumbTexture(WHITE)
    slider:GetThumbTexture():SetSize(4, 36)
    slider:GetThumbTexture():SetVertexColor(1, 1, 1, 0.35)
    slider:SetValue(0)

    local function Place(row, index)
        row:ClearAllPoints()
        row:SetHeight(rowHeight)
        row:SetPoint("TOPLEFT", 0, -(index - 1) * rowHeight)
        row:SetPoint("RIGHT", -10, 0)
    end

    local function Draw()
        local offset = math.floor(slider:GetValue() + 0.5)
        local visible = math.max(0, math.floor(list:GetHeight() / rowHeight + 0.01))
        for index = 1, math.max(visible, #list.rows) do
            local item = index <= visible and list.items[index + offset]
            local row = list.rows[index]
            if item and not row then
                row = createRow(list)
                Place(row, index)
                list.rows[index] = row
            end
            if row then
                row.item = item or nil
                row:SetShown(item and true or false)
                if item then
                    updateRow(row, item)
                end
            end
        end
    end

    -- Takes effect with the next SetItems.
    function list.SetRowHeight(_, height)
        rowHeight = height
        for index, row in ipairs(list.rows) do
            Place(row, index)
        end
    end

    function list.SetItems(_, items)
        list.items = items
        local visible = math.floor(list:GetHeight() / rowHeight + 0.01)
        local last = math.max(0, #items - visible)
        slider:SetMinMaxValues(0, last)
        slider:SetShown(last > 0)
        if slider:GetValue() > last then
            slider:SetValue(last)
        end
        Draw()
    end

    function list.ScrollToTop()
        slider:SetValue(0)
    end

    slider:SetScript("OnValueChanged", Draw)
    list:SetScript("OnMouseWheel", function(_, delta)
        slider:SetValue(slider:GetValue() - delta * 3)
    end)
    return list
end

function ns.ClassText(char, text)
    local color = char.class and RAID_CLASS_COLORS[char.class]
    return color and color:WrapTextInColorCode(text or "?") or text or "?"
end

function ns.Money(copper)
    copper = math.floor(copper)
    local gold, silver = math.floor(copper / 10000), math.floor(copper / 100) % 100
    if gold >= 1000 then
        return BreakUpLargeNumbers(gold) .. "|cffffd700g|r"
    elseif gold > 0 then
        return ("%d|cffffd700g|r %d|cffc7c7cfs|r"):format(gold, silver)
    end
    return ("%d|cffc7c7cfs|r %d|cffeda55fc|r"):format(silver, copper % 100)
end

function ns.Duration(seconds)
    local minutes = math.floor(seconds / 60)
    local hours = math.floor(minutes / 60)
    local days = math.floor(hours / 24)
    if days > 0 then
        return ("%dd %dh"):format(days, hours % 24)
    elseif hours > 0 then
        return ("%dh %dm"):format(hours, minutes % 60)
    end
    return ("%dm"):format(math.max(1, minutes))
end
