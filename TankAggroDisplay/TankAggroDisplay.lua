-- TankAggroDisplay
-- Shows, on each enemy nameplate, whether that enemy is on you (the tank):
--   green shield + green border  = tanking securely
--   yellow shield + yellow border = tanking, but someone is close to pulling
--   red ! + red border            = NOT on you (lost it / never had it)
--
-- How: UnitThreatSituation("player", unit) returns the threat status
-- (0 = not tanking, low threat; 1 = not tanking, high threat;
--  2 = tanking, insecurely; 3 = tanking securely; nil = not on its
-- threat table). The detailed threat numbers are secret values on
-- Forever/Mainline and are never read here; the status code is guarded
-- with issecretvalue() before any comparison, and a secret status
-- simply hides the indicator instead of erroring.
-- As a cross-check, the enemy's target (unit.."target") is compared
-- with the player when that answer is readable.

local addonName, ns = ...

local PREFIX = "|cff66ccffTankAggro|r: "

local defaults = {
    enabled = true,
    onlyInCombat = true,  -- only while fighting (default on)
    onlyInGroup = true,   -- solo, everything targets you anyway
    showSecure = true,    -- green "secure" state; off = only warn
    showBorder = true,    -- colored border around the health bar
    iconSize = 20,
    language = "auto",    -- auto | en | zh
}

local db
local plates = {} -- unit -> overlay frame

local function IsChinese()
    if db and db.language == "zh" then return true end
    if db and db.language == "en" then return false end
    local locale = GetLocale and GetLocale() or ""
    return locale == "zhCN" or locale == "zhTW"
end

local function L(en, zh)
    return IsChinese() and zh or en
end

-- Readable check: never compare a secret value.
local function Readable(v)
    if v == nil then return false end
    if type(issecretvalue) == "function" and issecretvalue(v) then
        return false
    end
    if type(canaccessvalue) == "function" and not canaccessvalue(v) then
        return false
    end
    return true
end

local COLORS = {
    secure  = { 0.25, 0.95, 0.35 }, -- green: on me, secure
    close   = { 1.00, 0.85, 0.20 }, -- yellow: on me, close to losing
    lost    = { 1.00, 0.25, 0.20 }, -- red: not on me
}

-- Returns "secure" | "close" | "lost" | nil (hide)
local function ThreatState(unit)
    if not db or not db.enabled then return nil end
    if not UnitExists(unit) then return nil end
    if UnitIsDead and UnitIsDead(unit) then return nil end

    local hostile = UnitCanAttack and UnitCanAttack("player", unit)
    if Readable(hostile) and not hostile then return nil end

    if db.onlyInCombat then
        local inCombat = UnitAffectingCombat and UnitAffectingCombat("player")
        if Readable(inCombat) and not inCombat then return nil end
    end
    if db.onlyInGroup then
        local grouped = (IsInGroup and IsInGroup()) or (IsInRaid and IsInRaid())
        if Readable(grouped) and not grouped then return nil end
    end

    -- Enemy must itself be in combat, otherwise every idle mob nearby
    -- would light up red.
    local unitCombat = UnitAffectingCombat and UnitAffectingCombat(unit)
    if Readable(unitCombat) and not unitCombat then return nil end

    local status = UnitThreatSituation and UnitThreatSituation("player", unit)
    if Readable(status) then
        if status >= 3 then
            return db.showSecure and "secure" or nil
        elseif status == 2 then
            return "close"
        else
            return "lost" -- 0 or 1: it is not on me
        end
    end

    -- Fallback: is it targeting me? (readable answer only)
    local targetingMe = UnitIsUnit and UnitIsUnit(unit .. "target", "player")
    if Readable(targetingMe) then
        if targetingMe then
            return db.showSecure and "secure" or nil
        end
        -- Targeting someone else while in combat: lost, but only claim
        -- that if it has a target at all.
        local hasTarget = UnitExists(unit .. "target")
        if Readable(hasTarget) and hasTarget then
            return "lost"
        end
    end
    return nil
end

local function MakeOverlay(plate)
    local unitFrame = plate.UnitFrame or plate
    local anchor = unitFrame.healthBar or unitFrame.HealthBar or unitFrame

    local overlay = CreateFrame("Frame", nil, plate)
    overlay:SetFrameStrata("HIGH")
    overlay:SetAllPoints(anchor)

    -- Border: four thin textures around the health bar. Our own frame,
    -- we never touch Blizzard's nameplate widgets.
    overlay.edges = {}
    for i = 1, 4 do
        overlay.edges[i] = overlay:CreateTexture(nil, "OVERLAY")
    end
    local t = 2 -- border thickness
    overlay.edges[1]:SetPoint("TOPLEFT", overlay, "TOPLEFT", -t, t)
    overlay.edges[1]:SetPoint("TOPRIGHT", overlay, "TOPRIGHT", t, t)
    overlay.edges[1]:SetHeight(t)
    overlay.edges[2]:SetPoint("BOTTOMLEFT", overlay, "BOTTOMLEFT", -t, -t)
    overlay.edges[2]:SetPoint("BOTTOMRIGHT", overlay, "BOTTOMRIGHT", t, -t)
    overlay.edges[2]:SetHeight(t)
    overlay.edges[3]:SetPoint("TOPLEFT", overlay, "TOPLEFT", -t, t)
    overlay.edges[3]:SetPoint("BOTTOMLEFT", overlay, "BOTTOMLEFT", -t, -t)
    overlay.edges[3]:SetWidth(t)
    overlay.edges[4]:SetPoint("TOPRIGHT", overlay, "TOPRIGHT", t, t)
    overlay.edges[4]:SetPoint("BOTTOMRIGHT", overlay, "BOTTOMRIGHT", t, -t)
    overlay.edges[4]:SetWidth(t)

    -- Icon left of the bar: shield when it is on me, "!" when it is not.
    overlay.icon = overlay:CreateTexture(nil, "OVERLAY")
    overlay.icon:SetPoint("RIGHT", overlay, "LEFT", -3, 0)

    overlay:Hide()
    return overlay
end

local function UpdatePlate(unit)
    local overlay = plates[unit]
    if not overlay then return end
    local state = ThreatState(unit)
    if not state then
        overlay:Hide()
        return
    end
    local c = COLORS[state]
    for _, edge in ipairs(overlay.edges) do
        edge:SetColorTexture(c[1], c[2], c[3], db.showBorder and 0.95 or 0)
    end
    local size = db.iconSize or 20
    overlay.icon:SetSize(size, size)
    if state == "lost" then
        -- Red warning mark.
        overlay.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_7")
        overlay.icon:SetTexCoord(0, 1, 0, 1)
        overlay.icon:SetVertexColor(1, 1, 1)
    else
        -- Shield, tinted green/yellow.
        overlay.icon:SetTexture("Interface\\Icons\\INV_Shield_06")
        overlay.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        overlay.icon:SetVertexColor(c[1], c[2], c[3])
    end
    overlay:Show()
end

local function UpdateAll()
    for unit in pairs(plates) do
        UpdatePlate(unit)
    end
end

local driver = CreateFrame("Frame")
driver:RegisterEvent("ADDON_LOADED")
driver:RegisterEvent("NAME_PLATE_UNIT_ADDED")
driver:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
driver:RegisterEvent("PLAYER_REGEN_ENABLED")
driver:RegisterEvent("PLAYER_REGEN_DISABLED")
driver:RegisterEvent("GROUP_ROSTER_UPDATE")

local RegisterSettings -- forward declaration

driver:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == addonName then
        TankAggroDisplayDB = TankAggroDisplayDB or {}
        db = TankAggroDisplayDB
        for k, v in pairs(defaults) do
            if db[k] == nil then db[k] = v end
        end
        if RegisterSettings then pcall(RegisterSettings) end
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit(arg1)
        if plate then
            plates[arg1] = MakeOverlay(plate)
            UpdatePlate(arg1)
        end
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        local overlay = plates[arg1]
        if overlay then
            overlay:Hide()
            overlay:SetParent(nil)
            plates[arg1] = nil
        end
    else
        UpdateAll()
    end
end)

-- Threat/target changes have no single reliable event for every plate,
-- so poll visible plates a few times a second. Plates are few; the
-- checks are cheap and secret-guarded.
local elapsed = 0
driver:SetScript("OnUpdate", function(_, dt)
    if not db then return end
    elapsed = elapsed + dt
    if elapsed < 0.15 then return end
    elapsed = 0
    UpdateAll()
end)

-- Settings panel (native Blizzard Settings, same pattern as
-- RangeFacingAlert). Guarded so slash commands survive API differences.
local settingsCategory

RegisterSettings = function()
    if settingsCategory then return end
    if not (Settings and Settings.RegisterVerticalLayoutCategory) then return end

    local category = Settings.RegisterVerticalLayoutCategory(
        L("Tank Aggro Display", "坦克仇恨显示"))
    settingsCategory = category

    local function Checkbox(key, en, zh, tipEn, tipZh)
        local setting = Settings.RegisterAddOnSetting(
            category, "TankAggroDisplay_" .. key, key, db,
            Settings.VarType.Boolean, L(en, zh), defaults[key])
        Settings.CreateCheckbox(category, setting, L(tipEn, tipZh))
        setting:SetValueChangedCallback(function() UpdateAll() end)
    end

    Checkbox("enabled", "Enabled", "启用",
        "Show aggro state on enemy nameplates.",
        "在敌方姓名板上显示仇恨状态。")
    Checkbox("onlyInCombat", "Only in combat", "仅战斗中",
        "Only show while you are fighting.",
        "仅在战斗中显示。")
    Checkbox("onlyInGroup", "Only in a group", "仅组队时",
        "Solo, everything targets you anyway; hide the indicator.",
        "单人时所有敌人本来就打你，隐藏指示。")
    Checkbox("showSecure", "Show green when secure", "安全时显示绿色",
        "Green shield when the enemy is securely on you. Off = only yellow/red warnings.",
        "敌人稳稳打你时显示绿色盾牌。关闭则只显示黄/红警告。")
    Checkbox("showBorder", "Colored border", "彩色边框",
        "Draw a colored border around the enemy health bar.",
        "在敌方血条周围画彩色边框。")

    local sizeSetting = Settings.RegisterAddOnSetting(
        category, "TankAggroDisplay_iconSize", "iconSize", db,
        Settings.VarType.Number, L("Icon size", "图标大小"), defaults.iconSize)
    Settings.CreateSlider(category, sizeSetting,
        Settings.CreateSliderOptions(12, 40, 1),
        L("Size of the shield / warning icon.", "盾牌/警告图标的大小。"))
    sizeSetting:SetValueChangedCallback(function() UpdateAll() end)

    Settings.RegisterAddOnCategory(category)
end

local function OpenSettings()
    if settingsCategory and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(settingsCategory:GetID())
    else
        print(PREFIX .. L("settings panel unavailable; use /tad help.",
            "设置面板不可用，请用 /tad help。"))
    end
end

-- Addon compartment (minimap grid) callbacks: must be globals.
function TankAggroDisplay_OnAddonCompartmentClick()
    OpenSettings()
end

function TankAggroDisplay_OnAddonCompartmentEnter(addonNameArg, menuButtonFrame)
    GameTooltip:SetOwner(menuButtonFrame or UIParent, "ANCHOR_LEFT")
    GameTooltip:SetText(L("Tank Aggro Display", "坦克仇恨显示"))
    GameTooltip:AddLine(L(
        "Green = on you. Yellow = close to losing. Red = not on you. Click for settings.",
        "绿色=打你。黄色=快丢了。红色=没打你。点击打开设置。"),
        1, 1, 1, true)
    GameTooltip:Show()
end

function TankAggroDisplay_OnAddonCompartmentLeave()
    GameTooltip:Hide()
end

local function PrintHelp()
    print(PREFIX .. L("commands:", "命令："))
    print("  /tad                - " .. L("open settings", "打开设置"))
    print("  /tad on|off         - " .. L("enable/disable", "启用/禁用"))
    print("  /tad combat         - " .. L("toggle only-in-combat", "切换仅战斗中")
        .. " (" .. (db.onlyInCombat and "on" or "off") .. ")")
    print("  /tad group          - " .. L("toggle only-in-group", "切换仅组队时")
        .. " (" .. (db.onlyInGroup and "on" or "off") .. ")")
    print("  /tad lang auto|en|zh")
    print("  /tad reset")
end

SLASH_TANKAGGRODISPLAY1 = "/tad"
SLASH_TANKAGGRODISPLAY2 = "/tankaggro"
SlashCmdList["TANKAGGRODISPLAY"] = function(msg)
    if not db then return end
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local cmd, rest = msg:match("^(%S+)%s*(.-)$")
    cmd = cmd or ""
    if cmd == "" or cmd == "config" or cmd == "settings" or cmd == "options" then
        OpenSettings()
    elseif cmd == "help" then
        PrintHelp()
    elseif cmd == "on" then
        db.enabled = true; UpdateAll()
        print(PREFIX .. L("enabled.", "已启用。"))
    elseif cmd == "off" then
        db.enabled = false; UpdateAll()
        print(PREFIX .. L("disabled.", "已禁用。"))
    elseif cmd == "combat" then
        db.onlyInCombat = not db.onlyInCombat; UpdateAll()
        print(PREFIX .. L("only in combat ", "仅战斗中 ")
            .. (db.onlyInCombat and "on." or "off."))
    elseif cmd == "group" then
        db.onlyInGroup = not db.onlyInGroup; UpdateAll()
        print(PREFIX .. L("only in group ", "仅组队时 ")
            .. (db.onlyInGroup and "on." or "off."))
    elseif cmd == "lang" and (rest == "auto" or rest == "en" or rest == "zh") then
        db.language = rest
        print(PREFIX .. "language = " .. rest)
    elseif cmd == "reset" then
        for k, v in pairs(defaults) do db[k] = v end
        UpdateAll()
        print(PREFIX .. L("settings reset.", "设置已重置。"))
    else
        PrintHelp()
    end
end
