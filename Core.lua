-- Shared table, saved settings, events and slash commands.
local ADDON, ns = ...

ns.title = C_AddOns.GetAddOnMetadata(ADDON, "Title") or ADDON

ns.defaults = {
    showWithCharacter = true,
    showWithInspect = true,
    loginReminder = true,
    mailReminder = true,
    wellRestedRank = 0,
    textSize = 14,
}

-- The client can hand addons "secret" values that raise an error when compared or stored.
function ns.Safe(value)
    if issecretvalue and issecretvalue(value) then
        return nil
    end
    return value
end

-- Characters in Forever have a first name and a surname, which the game returns separately.
-- Returns nil while the name is hidden or hasn't loaded.
function ns.FullName(unit)
    local first, surname = UnitFullName(unit)
    first, surname = ns.Safe(first), ns.Safe(surname)
    if not first or first == "" or first == UNKNOWN then
        return nil
    end
    return surname and surname ~= "" and first .. " " .. surname or first
end

function ns.Print(text)
    print("|cff7fd5ff" .. ns.title .. ":|r " .. text)
end

local frame = CreateFrame("Frame")
local handlers = {}

function ns.On(event, handler)
    if not handlers[event] then
        handlers[event] = {}
        frame:RegisterEvent(event)
    end
    table.insert(handlers[event], handler)
end

frame:SetScript("OnEvent", function(_, event, ...)
    for _, handler in ipairs(handlers[event]) do
        handler(...)
    end
end)

ns.On("ADDON_LOADED", function(name)
    if name ~= ADDON then return end

    AltStarDB = AltStarDB or {}
    local db = AltStarDB
    db.characters = db.characters or {}
    -- Before version 2, logging out could save "not resting" and no money. Those are unknown until the next login.
    if (db.version or 1) < 2 then
        for _, char in pairs(db.characters) do
            char.resting = char.resting or nil
            char.money = char.money ~= 0 and char.money or nil
        end
    end
    db.version = 2
    db.expanded = db.expanded or {}
    db.settings = db.settings or {}
    for key, value in pairs(ns.defaults) do
        if db.settings[key] == nil then
            db.settings[key] = value
        end
    end
    ns.db = db
    ns.settings = db.settings
    ns.RegisterOptions()
end)

SLASH_ALTSTAR1 = "/altstar"
SLASH_ALTSTAR2 = "/alts"
SlashCmdList.ALTSTAR = function(input)
    local command = strtrim(input or ""):lower()
    if command == "" then
        ns.ToggleAlts()
    elseif command == "stats" then
        ns.ToggleOwnStats()
    elseif command == "levels" then
        ns.ToggleLevels(ns.CurrentKey())
    elseif command == "options" then
        ns.OpenOptions()
    elseif command == "check" then
        ns.PrintRestCheck()
    else
        ns.Print("commands:")
        print("  /altstar - your characters and their rested XP")
        print("  /altstar stats - your own statistics")
        print("  /altstar levels - your level history")
        print("  /altstar options - settings")
        print("  /altstar check - compare the last rested XP estimate with the game's value")
    end
end

function AltStar_OnCompartmentClick()
    ns.ToggleAlts()
end
