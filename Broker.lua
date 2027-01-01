-- A data broker source, for bars such as EllesmereUI's DataBars: who to play next, and every alt in the tooltip.
-- The library comes from the bar addon. Without one there is nothing to show this on, so none is included.
local ADDON, ns = ...

local UI = ns.UI
local MAX_LINES = 12
local source

local function Text()
    local first = ns.GetAlts()[1]
    if not first or not first.rested then
        return ADDON
    end
    -- The surname stays in the tooltip, because space on a bar is short.
    local name = ns.ClassText(first.char, (first.char.name or "?"):match("^%S+"))
    if first.current then
        return "Keep playing " .. name
    elseif first.rested.full then
        return name .. ": " .. UI.WARNING .. "full|r"
    end
    return name .. ": full in " .. ns.Duration(first.rested.untilFull)
end

local function ShowTooltip(tooltip)
    local entries = ns.GetAlts()
    local headline, reason = ns.Advice(entries)
    tooltip:AddLine(headline, 1, 1, 1)
    tooltip:AddLine(reason, 0.6, 0.6, 0.6, true)

    local leveling, mail = {}, {}
    for _, entry in ipairs(entries) do
        if entry.rested then
            table.insert(leveling, entry)
        end
        local left, soon = ns.NextMail(entry.char)
        if soon then
            table.insert(mail, { entry.char, left })
        end
    end

    if #leveling > 0 then
        tooltip:AddLine(" ")
    end
    for index = 1, math.min(#leveling, MAX_LINES) do
        local entry = leveling[index]
        local char, rested = entry.char, entry.rested
        local status
        if entry.current then
            status = "playing now"
        elseif rested.full then
            status = UI.WARNING .. "full|r"
        else
            status = "full in " .. ns.Duration(rested.untilFull)
        end
        tooltip:AddDoubleLine(ns.ClassText(char, char.name) .. ("  |cff999999%d|r"):format(char.level or 0),
            ("%d%%  |cff999999%s|r"):format(rested.levels * 100, status), 1, 1, 1, 1, 1, 1)
    end
    if #leveling > MAX_LINES then
        tooltip:AddLine(("and %d more"):format(#leveling - MAX_LINES), 0.6, 0.6, 0.6)
    end

    if #mail > 0 then
        tooltip:AddLine(" ")
        for _, item in ipairs(mail) do
            tooltip:AddDoubleLine(ns.ClassText(item[1], item[1].name), UI.WARNING .. "mail expires in " .. ns.Duration(item[2]) .. "|r")
        end
    end

    tooltip:AddLine(" ")
    tooltip:AddLine("Click for your characters. Right-click for options.", 0.6, 0.6, 0.6)
end

function ns.RefreshBroker()
    if source then
        source.text = Text()
    end
end

-- By now every addon that could bring the library has loaded.
ns.On("PLAYER_ENTERING_WORLD", function()
    if not source then
        local broker = LibStub and LibStub:GetLibrary("LibDataBroker-1.1", true)
        source = broker and broker:NewDataObject(ADDON, {
            type = "data source",
            label = ADDON,
            text = ADDON,
            icon = "Interface\\Icons\\INV_Misc_Book_09",
            iconCoords = { 0.08, 0.92, 0.08, 0.92 },
            OnTooltipShow = ShowTooltip,
            OnClick = function(_, button)
                if button == "RightButton" then
                    ns.OpenOptions()
                else
                    ns.ToggleAlts()
                end
            end,
        })
        if source then
            C_Timer.NewTicker(60, ns.RefreshBroker)   -- keeps the countdown current
        end
    end
    ns.RefreshBroker()
end)
