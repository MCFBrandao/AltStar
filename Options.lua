-- Adds the options screen to the game's own settings, under Options > AddOns.
local _, ns = ...

local category, rankSetting

function ns.RegisterOptions()
    local layout
    category, layout = Settings.RegisterVerticalLayoutCategory(ns.title)

    local function Add(key, label)
        return Settings.RegisterAddOnSetting(category, "AltStar_" .. key, key, ns.settings,
            type(ns.defaults[key]), label, ns.defaults[key])
    end

    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Characters window"))
    local textSize = Add("textSize", "Text size")
    local sizes = Settings.CreateSliderOptions(10, 18, 1)
    sizes:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right)
    Settings.CreateSlider(category, textSize, sizes, "The size of the text in the list of your characters. The window grows with it.")
    textSize:SetValueChangedCallback(function() ns.RefreshAlts() end)

    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Rested XP"))
    Settings.CreateCheckbox(category, Add("loginReminder", "Login reminder"),
        "Write one chat line at login when another character's rested XP is full.")
    rankSetting = Add("wellRestedRank", "Well Rested rank")
    local options = Settings.CreateSliderOptions(0, 5, 1)
    options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right)
    Settings.CreateSlider(category, rankSetting, options,
        "Your rank in the Well Rested Legacy perk. Each rank fills rested XP 4% faster and raises the limit by 4%.")
    rankSetting:SetValueChangedCallback(function() ns.RefreshAlts() end)

    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Mail"))
    Settings.CreateCheckbox(category, Add("mailReminder", "Mail reminder"),
        "Write one chat line at login when a character has money or items in the mail that expire within 3 days.")

    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Statistics"))
    Settings.CreateCheckbox(category, Add("showWithCharacter", "Show with the character window"),
        "Open your statistics whenever you open the character window.")
    Settings.CreateCheckbox(category, Add("showWithInspect", "Show when inspecting"),
        "Open the other player's statistics whenever you inspect someone.")

    Settings.RegisterAddOnCategory(category)
end

function ns.SetWellRestedRank(rank)
    rankSetting:SetValue(rank)
end

function ns.OpenOptions()
    -- The game doesn't let addons open the settings during combat.
    if InCombatLockdown() then
        ns.Print("the options can't be opened during combat.")
        return
    end
    Settings.OpenToCategory(category:GetID())
end
