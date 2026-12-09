local addonName = ...

local function ReadAddonVersion()
    local getMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    if type(getMetadata) == "function" then
        local ok, version = pcall(getMetadata, addonName or "AggroMeter", "Version")
        if ok and type(version) == "string" and version ~= "" then
            return version
        end
    end
    return "1.1.0"
end

local ADDON_VERSION = ReadAddonVersion()
local DISPLAY_STAGES = 20
local DEFAULT_WIDTH = 116
local DEFAULT_HEIGHT = 8
local DEFAULT_MAX_MARGIN = 20

local COLOR_SAFE = { 0.15, 0.80, 0.25 }
local COLOR_CAUTION = { 1.00, 0.72, 0.10 }
local COLOR_DANGER = { 0.90, 0.18, 0.12 }
local COLOR_UNKNOWN = { 0.45, 0.55, 0.70 }
local ROW_BG_NEUTRAL = { 0.03, 0.03, 0.03, 0.78 }

local TEXT_LIGHT = { 1.00, 1.00, 1.00 }

local MEDIA_PATH = "Interface\\AddOns\\" .. tostring(addonName or "AggroMeter") .. "\\"
local ADDON_ICON = MEDIA_PATH .. "Media\\Textures\\icon.tga"
local SOUND_SOFT = MEDIA_PATH .. "Sounds\\margin_soft.ogg"
local SOUND_MID = MEDIA_PATH .. "Sounds\\margin_mid.ogg"
local SOUND_DANGER = MEDIA_PATH .. "Sounds\\margin_danger.ogg"

local NATIVE_SOUND_SOFT    = SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856
local NATIVE_SOUND_MID     = SOUNDKIT and SOUNDKIT.READY_CHECK or 8960
local NATIVE_SOUND_DANGER  = SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959
local NATIVE_SOUND_STEALTH = SOUNDKIT and SOUNDKIT.ALARM_CLOCK_WARNING_3 or 12867

local function SanitizeMediaPath(path)
    if type(path) ~= "string" then return path end
    local lower = path:lower()
    if lower:find("^interface\\addons\\aggrowarning") then
        local tail = path:match("^[^\\]+\\[^\\]+\\[^\\]+\\(.+)$")
        if tail then
            path = MEDIA_PATH .. tail
        end
    end
    if path:find("\\Platynator\\", 1, true) then
        path = path:gsub("\\Platynator\\", "\\Styles\\")
    end
    return path
end

local function IsSecret(value)
    return type(issecretvalue) == "function" and issecretvalue(value)
end

local function AsBool(value, fallback)
    if IsSecret(value) then
        return fallback
    end
    if value == nil then
        return fallback
    end
    return value and true or false
end

local function Clamp(value, low, high)
    if value < low then return low end
    if value > high then return high end
    return value
end

local function Round(value)
    return math.floor(value + 0.5)
end

local function Lerp(a, b, t)
    t = Clamp(t or 0, 0, 1)
    return a + ((b - a) * t)
end

local function LerpColor(a, b, t)
    return Lerp(a[1], b[1], t), Lerp(a[2], b[2], t), Lerp(a[3], b[3], t)
end

local function SafeUnitName(unit)
    local name = UnitName(unit)
    if IsSecret(name) or type(name) ~= "string" then
        return nil
    end
    return name
end

local function SafeUnitIsDead(unit)
    if type(UnitIsDeadOrGhost) == "function" then
        local ok, dead = pcall(UnitIsDeadOrGhost, unit)
        if ok and not IsSecret(dead) and dead ~= nil then
            return dead and true or false
        end
    end

    if type(UnitIsDead) == "function" then
        local ok, dead = pcall(UnitIsDead, unit)
        if ok and not IsSecret(dead) and dead ~= nil then
            return dead and true or false
        end
    end

    if type(UnitHealth) == "function" then
        local ok, health = pcall(UnitHealth, unit)
        if ok and not IsSecret(health) and type(health) == "number" then
            return health <= 0
        end
    end

    return false
end

local function UnitHasThreatOnMob(memberUnit, mobUnit)
    if type(UnitThreatSituation) ~= "function" then return false end
    local ok, status = pcall(UnitThreatSituation, memberUnit, mobUnit)
    if ok and not IsSecret(status) and status ~= nil then
        return true
    end
    return false
end

local function SafeThreatState(unit)
    if type(UnitThreatSituation) ~= "function" then
        return false, nil, nil
    end

    local ok, status = pcall(UnitThreatSituation, "player", unit)
    if not ok or IsSecret(status) then
        return false, nil, nil
    end

    if status ~= nil then
        return true, true, status
    end

    if UnitExists("pet") and UnitHasThreatOnMob("pet", unit) then
        return true, true, 1
    end

    return true, false, nil
end

local function PlayerIsActiveAggroTargetInGroup(unit, threatStatus)
    local inGroup = (type(IsInGroup) == "function" and AsBool(IsInGroup(), false))
        or (type(IsInRaid) == "function" and AsBool(IsInRaid(), false))
    if not inGroup then return false end

    if type(threatStatus) == "number" and threatStatus >= 2 then
        return true
    end

    local targetUnit = unit .. "target"
    if UnitExists(targetUnit) and AsBool(UnitIsUnit(targetUnit, "player"), false) then
        if type(UnitAffectingCombat) == "function" then
            local ok, inCombat = pcall(UnitAffectingCombat, unit)
            if ok and not IsSecret(inCombat) and inCombat then
                return true
            end
        else
            return true
        end
    end

    return false
end

local function UnitInGroupCombat(unit)
    local targetUnit = unit .. "target"
    if UnitExists(targetUnit)
        and not AsBool(UnitIsUnit(targetUnit, "player"), false)
        and not AsBool(UnitIsUnit(targetUnit, "pet"), false) then
        if (type(UnitPlayerOrPetInParty) == "function" and AsBool(UnitPlayerOrPetInParty(targetUnit), false))
            or (type(UnitPlayerOrPetInRaid) == "function" and AsBool(UnitPlayerOrPetInRaid(targetUnit), false))
            or (type(UnitInParty) == "function" and AsBool(UnitInParty(targetUnit), false))
            or (type(UnitInRaid) == "function" and AsBool(UnitInRaid(targetUnit), false)) then
            return true
        end
    end

    -- A mob that is not in combat cannot have a threat entry for any group
    -- member, so skip the (potentially 40-member) threat scan below.
    if type(UnitAffectingCombat) == "function" then
        local ok, inCombat = pcall(UnitAffectingCombat, unit)
        if ok and not IsSecret(inCombat) and inCombat == false then
            return false
        end
    end

    if type(IsInRaid) == "function" and AsBool(IsInRaid(), false) then
        local n = (type(GetNumGroupMembers) == "function" and GetNumGroupMembers()) or 40
        for i = 1, n do
            local rUnit = "raid" .. i
            if UnitExists(rUnit) and not AsBool(UnitIsUnit(rUnit, "player"), false) then
                if UnitHasThreatOnMob(rUnit, unit) or UnitHasThreatOnMob("raidpet" .. i, unit) then
                    return true
                end
            end
        end
    elseif type(IsInGroup) == "function" and AsBool(IsInGroup(), false) then
        for i = 1, 4 do
            local pUnit = "party" .. i
            if UnitExists(pUnit) then
                if UnitHasThreatOnMob(pUnit, unit) or UnitHasThreatOnMob("partypet" .. i, unit) then
                    return true
                end
            end
        end
    end

    return false
end

local function UnitInOtherCombat(unit)
    if type(UnitIsTapDenied) == "function" then
        local ok, tapped = pcall(UnitIsTapDenied, unit)
        if ok and not IsSecret(tapped) and tapped then
            return true
        end
    end

    if type(UnitAffectingCombat) == "function" then
        local ok, inCombat = pcall(UnitAffectingCombat, unit)
        if ok and not IsSecret(inCombat) and inCombat then
            local _, selfActive = SafeThreatState(unit)
            if not selfActive and not UnitInGroupCombat(unit) then
                return true
            end
        end
    end

    return false
end

local function SafeUnitLevel(unit)
    local level = UnitLevel(unit)
    if IsSecret(level) or type(level) ~= "number" then
        return nil
    end
    return level
end

local function PlayerUsesStealthAggroModel()
    if type(UnitClass) ~= "function" or type(IsStealthed) ~= "function" then
        return false
    end

    local okClass, _, classFile = pcall(UnitClass, "player")
    if not okClass or IsSecret(classFile) or (classFile ~= "ROGUE" and classFile ~= "DRUID") then
        return false
    end

    local okStealth, stealthed = pcall(IsStealthed)
    if not okStealth or IsSecret(stealthed) then
        return false
    end

    return stealthed and true or false
end

local function NPCIDFromUnit(unit)
    local guid = UnitGUID(unit)
    if type(guid) ~= "string" or IsSecret(guid) then
        return nil
    end

    local unitType, _, _, _, _, npcID = strsplit("-", guid)
    if unitType ~= "Creature" and unitType ~= "Vehicle" then
        return nil
    end
    return tonumber(npcID)
end

local function ComputePullRadius(unit)
    local playerLevel = SafeUnitLevel("player")
    local mobLevel = SafeUnitLevel(unit)
    local uncertain = false
    local stealthModelActive = PlayerUsesStealthAggroModel()
    local baseRadius = stealthModelActive and 5 or 20
    local minimumRadius = stealthModelActive and 0 or 5

    if not playerLevel then
        return baseRadius, true, nil, nil, stealthModelActive
    end

    if not mobLevel then
        mobLevel = playerLevel
        uncertain = true
    elseif mobLevel < 0 then
        mobLevel = playerLevel + 10
        uncertain = true
    end

    local radius = Clamp(baseRadius + (mobLevel - playerLevel), minimumRadius, 45)
    local npcID = NPCIDFromUnit(unit)
    local override = npcID and AggroMeterOverrides and AggroMeterOverrides[npcID]

    if type(override) == "table" then
        if type(override.radius) == "number" then
            radius = Clamp(override.radius, 0, 100)
        elseif type(override.offset) == "number" then
            radius = Clamp(radius + override.offset, 0, 100)
        end
    end

    return radius, uncertain, npcID, override, stealthModelActive
end

-------------------------------------------------------------------------------
-- Distance brackets
-------------------------------------------------------------------------------

local HARM_ITEMS = {
    [5] = { 8149, 15826, 16308, 17117, 22259, 22432, 206466, 208760, 208855, 209027, 209057, 213036, 221199, 225943 },
    [10] = { 9606, 9618, 9619, 9620, 9621, 10699, 17626, 17689, 226472 },
    [15] = { 4559 },
    [20] = { 1191, 2012, 4388, 10645, 13892, 17757, 18209, 22048, 202251, 227936, 232344 },
    [25] = { 13289 },
    [30] = { 835, 1404, 1434, 1444, 1472, 1704, 1854, 1914, 1995, 2091, 3434, 3441, 4479, 4480, 4481, 4941, 5079, 5457, 6436, 7344, 7734, 9328, 9394, 10588, 10716, 10720, 11170, 11522, 11565, 12288, 12646, 12647, 13213, 13509, 13514, 17202, 17310, 20084, 20908, 21038, 21713, 22200, 22206, 22218, 220649, 228576, 233226 },
    [35] = { 1258, 1399, 1402, 8688, 18904, 220568, 233216 },
    [40] = { 4945, 8348, 191414, 208773, 208843, 209047 },
    [45] = { 221316 },
}

local itemForRange = {}
local pendingItems = {}
local spellCheckers = {}
local checkerCache = nil
local tradeCheckBroken = false
local interactBlocked = false
local interactYards = { [3] = 8, [2] = 9, [4] = 28 }

-- When no item of a bracket can be read for a unit, skip that bracket for a
-- short time instead of re-scanning every candidate item on each update.
-- Keyed by unit token (bounded set) and validated by GUID.
local ITEM_RANGE_RETRY_INTERVAL = 0.5
local itemRangeBackoff = {}

local function ClearItemRangeBackoff(unit)
    if unit then
        itemRangeBackoff[unit] = nil
    else
        wipe(itemRangeBackoff)
    end
end

local function ItemReady(itemID)
    if not (C_Item and C_Item.GetItemInfo) then
        return false
    end

    if C_Item.IsItemDataCachedByID and not C_Item.IsItemDataCachedByID(itemID) then
        return false
    end

    local ok, result = pcall(C_Item.GetItemInfo, itemID)
    return ok and result ~= nil
end

local function LoadRangeItems()
    if not (C_Item and C_Item.IsItemInRange) then
        return
    end

    for yards, ids in pairs(HARM_ITEMS) do
        for _, itemID in ipairs(ids) do
            if ItemReady(itemID) then
                if not itemForRange[yards] then
                    itemForRange[yards] = itemID
                end
            elseif C_Item.RequestLoadItemDataByID and not pendingItems[itemID] then
                pendingItems[itemID] = yards
                local ok = pcall(C_Item.RequestLoadItemDataByID, itemID)
                if not ok then pendingItems[itemID] = nil end
            end
        end
    end
    checkerCache = nil
end

local function OnItemLoaded(itemID, success)
    local yards = pendingItems[itemID]
    if not yards then return end
    pendingItems[itemID] = nil

    if success and not itemForRange[yards] and ItemReady(itemID) then
        itemForRange[yards] = itemID
    end
end

local function LoadSpellRangeChecks()
    wipe(spellCheckers)

    if not (C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and
            C_SpellBook.GetSpellBookSkillLineInfo and C_SpellBook.GetSpellBookItemInfo and
            C_Spell and C_Spell.GetSpellInfo and C_Spell.IsSpellInRange) then
        checkerCache = nil
        return
    end

    local playerBank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
    local seenRange = {}
    local okCount, numLines = pcall(C_SpellBook.GetNumSpellBookSkillLines)
    if not okCount or type(numLines) ~= "number" then
        checkerCache = nil
        return
    end

    for line = 1, numLines do
        local okLine, lineInfo = pcall(C_SpellBook.GetSpellBookSkillLineInfo, line)
        if okLine and type(lineInfo) == "table" then
            local offset = tonumber(lineInfo.itemIndexOffset) or 0
            local count = tonumber(lineInfo.numSpellBookItems) or 0

            for slot = offset + 1, offset + count do
                local okItem, bookInfo = pcall(C_SpellBook.GetSpellBookItemInfo, slot, playerBank)
                if okItem and type(bookInfo) == "table" and type(bookInfo.spellID) == "number" and not bookInfo.isPassive and not bookInfo.isOffSpec then
                    local spellID = bookInfo.spellID
                    local harmful = true
                    if C_Spell.IsSpellHarmful then
                        local okHarm, isHarm = pcall(C_Spell.IsSpellHarmful, spellID)
                        harmful = okHarm and not IsSecret(isHarm) and isHarm == true
                    elseif C_SpellBook.IsSpellBookItemHarmful then
                        local okHarm, isHarm = pcall(C_SpellBook.IsSpellBookItemHarmful, slot, playerBank)
                        harmful = okHarm and not IsSecret(isHarm) and isHarm == true
                    end

                    if harmful then
                        local okSpell, spellInfo = pcall(C_Spell.GetSpellInfo, spellID)
                        if okSpell and type(spellInfo) == "table" then
                            local minRange = tonumber(spellInfo.minRange) or 0
                            local maxRange = tonumber(spellInfo.maxRange) or 0
                            if minRange <= 0 and maxRange > 0 and maxRange <= 100 then
                                local yards = Round(maxRange)
                                if not seenRange[yards] then
                                    spellCheckers[#spellCheckers + 1] = { yards = yards, spell = spellID }
                                    seenRange[yards] = true
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    checkerCache = nil
end

local function SetRaceInteractRanges()
    local _, race = UnitRace("player")
    if race == "Tauren" then
        interactYards = { [3] = 6, [2] = 7, [4] = 25 }
    elseif race == "Scourge" then
        interactYards = { [3] = 7, [2] = 8, [4] = 27 }
    else
        interactYards = { [3] = 8, [2] = 9, [4] = 28 }
    end
    checkerCache = nil
end

local function GetCheckers()
    if checkerCache then return checkerCache end

    local checkers = {}
    if C_Item and C_Item.IsItemInRange then
        for yards, ids in pairs(HARM_ITEMS) do
            checkers[#checkers + 1] = { yards = yards, items = ids }
        end
    end

    for _, checker in ipairs(spellCheckers) do
        checkers[#checkers + 1] = checker
    end

    if CheckInteractDistance and not interactBlocked then
        for index, yards in pairs(interactYards) do
            if not (index == 2 and tradeCheckBroken) then
                checkers[#checkers + 1] = { yards = yards, interact = index }
            end
        end
    end

    table.sort(checkers, function(a, b)
        return a.yards < b.yards
    end)

    checkerCache = checkers
    return checkers
end

local function RunChecker(checker, unit)
    local ok, result

    if checker.items then
        if not (C_Item and C_Item.IsItemInRange) then return nil end

        local guid = UnitGUID(unit)
        if IsSecret(guid) or type(guid) ~= "string" then guid = nil end
        local now = GetTime and GetTime() or 0
        local backoff = itemRangeBackoff[unit]
        if backoff and backoff.guid ~= guid then
            wipe(backoff)
            backoff.guid = guid
        end
        local retryAt = backoff and backoff[checker.yards]
        if retryAt then
            if now < retryAt then return nil end
            backoff[checker.yards] = nil
        end

        local preferredItem = itemForRange[checker.yards]
        if preferredItem then
            ok, result = pcall(C_Item.IsItemInRange, preferredItem, unit)
            if ok and not IsSecret(result) and result ~= nil then
                return result
            end
        end
        for _, itemID in ipairs(checker.items) do
            if itemID ~= preferredItem then
                ok, result = pcall(C_Item.IsItemInRange, itemID, unit)
                if ok and not IsSecret(result) and result ~= nil then
                    itemForRange[checker.yards] = itemID
                    return result
                end
            end
        end

        if not backoff then
            backoff = { guid = guid }
            itemRangeBackoff[unit] = backoff
        end
        backoff[checker.yards] = now + ITEM_RANGE_RETRY_INTERVAL
        return nil
    elseif checker.spell then
        if not (C_Spell and C_Spell.IsSpellInRange) then return nil end
        ok, result = pcall(C_Spell.IsSpellInRange, checker.spell, unit)
    else
        if not CheckInteractDistance then return nil end
        ok, result = pcall(CheckInteractDistance, unit, checker.interact)
    end

    if not ok then
        if checker.interact then
            interactBlocked = true
            checkerCache = nil
        end
        return nil
    end

    if IsSecret(result) or result == nil then
        return nil
    end

    if checker.interact == 2 and result == false and not tradeCheckBroken then
        local duelOK, duel = pcall(CheckInteractDistance, unit, 3)
        if duelOK and not IsSecret(duel) and duel == true then
            tradeCheckBroken = true
            checkerCache = nil
            return nil
        end
    end

    return result and true or false
end

local function MeasureRangeBracket(unit)
    local low = 0
    local usedAny = false

    for _, checker in ipairs(GetCheckers()) do
        local result = RunChecker(checker, unit)
        if result ~= nil then
            usedAny = true
            if result then
                return low, checker.yards, true
            end
            low = checker.yards
        end
    end

    if usedAny and low > 0 then
        return low, nil, true
    end

    return nil, nil, false
end

-------------------------------------------------------------------------------
-- Nameplate UI
-------------------------------------------------------------------------------

local plateRows = {}
local activeRows = {}
local visiblePlateUnits = {}

local defaults = {
    enabled = true,
    showText = true,
    statusText = false,
    compactText = false,
    warningEnabled = true,
    alertsEnabled = true,
    soundEnabled = true,
    useNativeSounds = false,
    pullAlertEnabled = true,
    stealthNoticeEnabled = true,
    alertButtonPoint = "CENTER",
    alertButtonRelativePoint = "CENTER",
    alertButtonX = 145,
    alertButtonY = -155,
    barPosition = "below",
    barAlpha = 1.0,
    scale = 1.0,
    width = DEFAULT_WIDTH,
    height = DEFAULT_HEIGHT,
    maxMargin = DEFAULT_MAX_MARGIN,
    offsetY = -5,
    fontSize = 10,
    fontPath = STANDARD_TEXT_FONT,
    fontOutline = true,
    fontBold = false,
    fontShadow = true,
    fontMonochrome = false,
    invertBar = false,
    aggroGraphic = true,
    hideInCombatSelf = true,
    hideInCombatGroup = true,
    hideInCombatOther = true,
    keepGroupAggro = true,
    smoothBar = true,
    fadeNonTarget = false,
    hideFarMobs = false,
    barTexture = "Interface\\TargetingFrame\\UI-StatusBar",
    showFloatingButton = true,
    showMinimapButton = true,
    minimapAngle = 220,
    updateRate = 25,
    unitSystem = "yards",
    language = "auto",
}

local function CopyDefaults(source, target)
    for key, value in pairs(source) do
        if target[key] == nil then
            target[key] = value
        end
    end
end

local db
local ToggleConfigFrame

-------------------------------------------------------------------------------
-- Localization
-------------------------------------------------------------------------------

local STRINGS = {
    en = {
        SEC_PREVIEW          = "Preview",
        PREVIEW_HINT         = "Click the bar to change state",
        PREVIEW_DISABLED     = "AggroMeter is disabled",
        MOB_SAMPLE           = "Scarlet Guard",
        MASTER_ON            = "Enabled",
        MASTER_OFF           = "Disabled",
        DESC_ENABLED         = "Master switch. Turns all aggro bars and warnings on or off.",
        TAB_GENERAL          = "General",
        TAB_BAR              = "Bar",
        TAB_ALERTS           = "Alerts",
        TAB_VISIBILITY       = "Visibility",
        SAVED_AUTO           = "Changes save automatically",
        BTN_RESET_TAB        = "Reset tab",
        DESC_RESET_TAB       = "Restores only the options on this tab to their defaults.",
        BTN_RESET            = "Reset all...",
        DESC_BTN_RESET       = "Restores every setting, including button positions. Asks for confirmation first.",
        CONFIRM_RESET        = "Reset all AggroMeter settings?\nSizes, fonts, alerts and button positions return to their defaults.",
        BTN_CONFIRM_RESET    = "Reset",
        BTN_CANCEL           = "Cancel",
        VAL_ON               = "on",
        VAL_OFF              = "off",
        TIP_SLIDER           = "Mouse wheel: fine adjust. Right-click: default value.",
        SEC_PREFS            = "Preferences",
        LABEL_UNIT           = "Distance unit",
        DESC_BTN_UNIT        = "Switches every distance on bars and alerts between yards and meters.",
        LABEL_LANG           = "Language",
        LANG_AUTO            = "Auto",
        HINT_LANG_AUTO       = "Auto follows your game client language.",
        DESC_BTN_LANG        = "Language of menus, bar labels and alerts.",
        SEC_ACCESS           = "Access buttons",
        CHECK_MINIMAPBTN     = "Minimap button",
        DESC_MINIMAPBTN      = "Shows the AggroMeter button on the edge of your minimap.",
        CHECK_FLOATBTN       = "Floating screen button",
        DESC_FLOATBTN        = "Shows the small draggable quick-access button on your screen.",
        SEC_ADVANCED         = "Advanced",
        LABEL_RATE           = "Distance updates",
        RATE_ECO             = "Saver",
        RATE_NORMAL          = "Normal",
        RATE_FAST            = "Fast",
        HINT_RATE            = "Saver 10x/s, Normal 25x/s, Fast 60x/s. Faster reacts sooner, uses more CPU.",
        DESC_UPDATERATE      = "How many times per second distances are checked.",
        SEC_POSSIZE          = "Position & size",
        LABEL_POS            = "Position on nameplate",
        POS_ABOVE            = "Above",
        POS_BELOW            = "Below",
        DESC_BTN_POS         = "Places the AggroMeter bar above or below the enemy health bar.",
        SLIDER_OFFSETY       = "Vertical offset",
        DESC_OFFSETY         = "Moves the bar up or down relative to the enemy nameplate.",
        SLIDER_FONTSIZE      = "Font size",
        DESC_FONTSIZE        = "Size of the text inside the bar.",
        SLIDER_WIDTH         = "Width",
        DESC_WIDTH           = "Horizontal width of the bar.",
        SLIDER_HEIGHT        = "Height",
        DESC_HEIGHT          = "Thickness of the bar.",
        SLIDER_SCALE         = "Scale",
        DESC_SCALE           = "Multiplies the overall size of the bar and its text.",
        SLIDER_ALPHA         = "Opacity",
        DESC_ALPHA           = "Base transparency of the bars on enemy nameplates.",
        SEC_STYLE            = "Font & texture",
        FONT_SELECT_BTN      = "Font: %s",
        DESC_FONT_SELECT     = "Click to open the font list, or use < and > to cycle.",
        FONT_DEFAULT         = "Default (Friz Quadrata)",
        TEX_SELECT_BTN       = "Texture: %s",
        DESC_TEX_SELECT      = "Click to choose the bar fill texture, or use < and > to cycle.",
        TEX_DEFAULT          = "Default (Blizzard)",
        LABEL_OUTLINE        = "Text outline",
        OUTLINE_NONE         = "None",
        OUTLINE_THIN         = "Thin",
        OUTLINE_THICK        = "Thick",
        DESC_OUTLINE         = "Thin adds a black border around letters. Thick makes it heavier for busy backgrounds.",
        STYLE_SHADOW         = "Text shadow",
        DESC_STYLE_SHADOW    = "Draws a soft shadow behind the bar text.",
        STYLE_MONO           = "Pixel text",
        DESC_STYLE_MONO      = "Draws crisp pixel-aligned text without smoothing.",
        SEC_BARTEXT          = "Bar text",
        CHECK_SHOWTEXT       = "Show distance",
        DESC_SHOWTEXT        = "Shows the remaining safety margin and the estimated aggro range on the bar.",
        CHECK_STATUSTEXT     = "State prefix (SAFE / CAUTION)",
        DESC_STATUSTEXT      = "Adds the state word before the distance numbers.",
        CHECK_COMPACTTEXT    = "Margin only (hide total range)",
        DESC_COMPACTTEXT     = "Shows only the remaining margin, without repeating the total aggro range.",
        SEC_BEHAVIOR         = "Behavior",
        CHECK_SMOOTHBAR      = "Smooth motion",
        DESC_SMOOTHBAR       = "Glides the bar fill and color instead of jumping in steps.",
        CHECK_INVERTBAR      = "Fill the bar as danger rises",
        DESC_INVERTBAR       = "The bar starts empty when safe and fills up in red as you get closer to pulling.",
        SEC_SCREENALERTS     = "On screen",
        CHECK_WARNING        = "Warning at 5 %s from target",
        DESC_WARNING         = "Shows a center-screen warning and sound when your target is about to be pulled.",
        BTN_TEST             = "Test",
        DESC_TEST_ALERT      = "Previews the center-screen warning and plays its sound.",
        CHECK_PULLALERT      = "\"AGGRO!\" alert on pull",
        DESC_PULLALERT       = "Flashes 'AGGRO! - Mob name' in the center of the screen when a mob turns on you.",
        CHECK_STEALTH        = "Stealth detection warning (!)",
        DESC_STEALTH         = "For stealthed Rogues and Druids: flashes a red '!' before you enter a mob's detection range.",
        DESC_TEST_STEALTH    = "Previews the red stealth '!' and its sound.",
        SEC_SOUND            = "Sound",
        CHECK_SOUND          = "Play alert sounds",
        DESC_SOUND           = "Plays audio cues when you approach aggro range or stealth detection.",
        CHECK_NATIVESOUNDS   = "Use only built-in WoW sounds",
        DESC_NATIVESOUNDS    = "Uses the game's own sound effects instead of the addon's audio files.",
        SEC_BARAGGRO         = "On nameplate",
        CHECK_AGGROGRAPHIC   = "Flash AGGRO! on the bar when pulled",
        DESC_AGGROGRAPHIC    = "Briefly flashes red circles and 'AGGRO!' inside the bar when a mob aggros you.",
        CHECK_KEEPGROUPAGGRO = "Keep AGGRO! while the mob attacks me (group)",
        DESC_KEEPGROUPAGGRO  = "In party or raid, keeps the red 'AGGRO!' bar while that mob is targeting you.",
        SEC_COMBATHIDE       = "Hide the bar when the mob is already fighting...",
        CHECK_HIDESELF       = "...me or my pet",
        DESC_HIDESELF        = "Hides the bar once you or your pet are fighting that enemy.",
        CHECK_HIDEGROUP      = "...someone in my group",
        DESC_HIDEGROUP       = "Hides the bar if anyone in your party or raid is already fighting that enemy.",
        CHECK_HIDEOTHER      = "...another player",
        DESC_HIDEOTHER       = "Hides the bar if a player outside your group has already pulled or tapped that enemy.",
        SEC_DECLUTTER        = "Focus",
        CHECK_FADENONTAR     = "Dim mobs that aren't my target",
        DESC_FADENONTAR      = "Keeps your target, mouseover and DANGER mobs at full opacity and dims the rest to 55%.",
        CHECK_HIDEFAR        = "Hide far, safe mobs",
        DESC_HIDEFAR         = "Hides the bar on enemies whose margin is beyond the full bar; it appears as you approach.",
        UNIT_M               = "M",
        UNIT_YD              = "yd",
        LABEL_RANGE          = "Range",
        STATE_SAFE           = "SAFE",
        STATE_CAUTION        = "CAUTION",
        TEXT_ZERO_RANGE      = "DANGER",
        ALERT_PREFIX         = "AGGRO ALERT",
        ALERT_AT_RANGE       = "AGGRO ALERT - AT ESTIMATED RANGE",
        TIP_TITLE            = "AggroMeter",
        TIP_STATUS_ON        = "Status: ENABLED",
        TIP_STATUS_OFF       = "Status: DISABLED",
        TIP_LCLICK_CONFIG    = "Left-click: open settings",
        TIP_RCLICK_TOGGLE    = "Right-click: enable / disable",
        TIP_DRAG             = "Drag: move button",
        OPT_PANEL_DESC       = "Nameplate proximity & pull-radius bar with live styling, alerts and combat filters.",
        OPT_OPEN_BTN         = "Open AggroMeter Settings",
        LOGIN                = "v%s loaded (by Mynou). Enemy nameplates must be enabled. /am config",
        CHAT_LANGUAGE        = "language: %s",
        CHAT_LANG_USAGE      = "usage: /am lang [auto|en|pt|es|fr]",
        LANG_NAME            = "English",
    },
    pt = {
        SEC_PREVIEW          = "Pr\195\169-visualiza\195\167\195\163o",
        PREVIEW_HINT         = "Clique na barra para mudar o estado",
        PREVIEW_DISABLED     = "AggroMeter est\195\161 desativado",
        MOB_SAMPLE           = "Guarda Escarlate",
        MASTER_ON            = "Ativado",
        MASTER_OFF           = "Desativado",
        DESC_ENABLED         = "Chave geral. Liga ou desliga todas as barras e alertas do addon.",
        TAB_GENERAL          = "Geral",
        TAB_BAR              = "Barra",
        TAB_ALERTS           = "Alertas",
        TAB_VISIBILITY       = "Visibilidade",
        SAVED_AUTO           = "Salvo automaticamente",
        BTN_RESET_TAB        = "Restaurar aba",
        DESC_RESET_TAB       = "Restaura apenas as op\195\167\195\181es desta aba para o padr\195\163o.",
        BTN_RESET            = "Restaurar tudo...",
        DESC_BTN_RESET       = "Restaura todas as configura\195\167\195\181es, inclusive a posi\195\167\195\163o dos bot\195\181es. Pede confirma\195\167\195\163o antes.",
        CONFIRM_RESET        = "Restaurar todas as configura\195\167\195\181es do AggroMeter?\nTamanhos, fontes, alertas e posi\195\167\195\163o dos bot\195\181es voltam ao padr\195\163o.",
        BTN_CONFIRM_RESET    = "Restaurar",
        BTN_CANCEL           = "Cancelar",
        VAL_ON               = "ligado",
        VAL_OFF              = "desligado",
        TIP_SLIDER           = "Roda do mouse: ajuste fino. Clique direito: valor padr\195\163o.",
        SEC_PREFS            = "Prefer\195\170ncias",
        LABEL_UNIT           = "Unidade de dist\195\162ncia",
        DESC_BTN_UNIT        = "Alterna todas as dist\195\162ncias das barras e alertas entre jardas e metros.",
        LABEL_LANG           = "Idioma",
        LANG_AUTO            = "Auto",
        HINT_LANG_AUTO       = "Auto segue o idioma do seu cliente do jogo.",
        DESC_BTN_LANG        = "Idioma dos menus, textos da barra e alertas.",
        SEC_ACCESS           = "Bot\195\181es de acesso",
        CHECK_MINIMAPBTN     = "Bot\195\163o no minimapa",
        DESC_MINIMAPBTN      = "Exibe o bot\195\163o do AggroMeter na borda do minimapa.",
        CHECK_FLOATBTN       = "Bot\195\163o flutuante na tela",
        DESC_FLOATBTN        = "Exibe o pequeno bot\195\163o de acesso r\195\161pido, que pode ser arrastado pela tela.",
        SEC_ADVANCED         = "Avan\195\167ado",
        LABEL_RATE           = "Atualiza\195\167\195\163o da dist\195\162ncia",
        RATE_ECO             = "Econ\195\180mica",
        RATE_NORMAL          = "Normal",
        RATE_FAST            = "R\195\161pida",
        HINT_RATE            = "Econ\195\180mica 10x/s, Normal 25x/s, R\195\161pida 60x/s. Mais r\195\161pida reage antes e usa mais CPU.",
        DESC_UPDATERATE      = "Quantas vezes por segundo a dist\195\162ncia \195\169 verificada.",
        SEC_POSSIZE          = "Posi\195\167\195\163o e tamanho",
        LABEL_POS            = "Posi\195\167\195\163o na nameplate",
        POS_ABOVE            = "Acima",
        POS_BELOW            = "Abaixo",
        DESC_BTN_POS         = "Coloca a barra do AggroMeter acima ou abaixo da barra de vida do inimigo.",
        SLIDER_OFFSETY       = "Ajuste vertical",
        DESC_OFFSETY         = "Move a barra para cima ou para baixo em rela\195\167\195\163o \195\160 nameplate do inimigo.",
        SLIDER_FONTSIZE      = "Tamanho da fonte",
        DESC_FONTSIZE        = "Tamanho do texto dentro da barra.",
        SLIDER_WIDTH         = "Largura",
        DESC_WIDTH           = "Largura horizontal da barra.",
        SLIDER_HEIGHT        = "Altura",
        DESC_HEIGHT          = "Espessura da barra.",
        SLIDER_SCALE         = "Escala",
        DESC_SCALE           = "Multiplica o tamanho total da barra e do texto.",
        SLIDER_ALPHA         = "Opacidade",
        DESC_ALPHA           = "Transpar\195\170ncia padr\195\163o das barras nas nameplates inimigas.",
        SEC_STYLE            = "Fonte e textura",
        FONT_SELECT_BTN      = "Fonte: %s",
        DESC_FONT_SELECT     = "Clique para abrir a lista de fontes ou use < e > para alternar.",
        FONT_DEFAULT         = "Padr\195\163o (Friz Quadrata)",
        TEX_SELECT_BTN       = "Textura: %s",
        DESC_TEX_SELECT      = "Clique para escolher a textura da barra ou use < e > para alternar.",
        TEX_DEFAULT          = "Padr\195\163o (Blizzard)",
        LABEL_OUTLINE        = "Contorno do texto",
        OUTLINE_NONE         = "Nenhum",
        OUTLINE_THIN         = "Fino",
        OUTLINE_THICK        = "Grosso",
        DESC_OUTLINE         = "Fino adiciona uma borda preta nas letras. Grosso refor\195\167a a borda para fundos carregados.",
        STYLE_SHADOW         = "Sombra no texto",
        DESC_STYLE_SHADOW    = "Desenha uma sombra suave atr\195\161s do texto da barra.",
        STYLE_MONO           = "Texto pixelado",
        DESC_STYLE_MONO      = "Desenha o texto alinhado aos pixels, sem suaviza\195\167\195\163o.",
        SEC_BARTEXT          = "Texto na barra",
        CHECK_SHOWTEXT       = "Mostrar dist\195\162ncia",
        DESC_SHOWTEXT        = "Mostra a margem restante e o raio estimado de aggro na barra.",
        CHECK_STATUSTEXT     = "Prefixo de estado (SEGURO / ATEN\195\135\195\131O)",
        DESC_STATUSTEXT      = "Adiciona a palavra do estado antes dos n\195\186meros de dist\195\162ncia.",
        CHECK_COMPACTTEXT    = "S\195\179 a margem (sem o raio total)",
        DESC_COMPACTTEXT     = "Mostra s\195\179 a margem restante, sem repetir o raio total de aggro.",
        SEC_BEHAVIOR         = "Comportamento",
        CHECK_SMOOTHBAR      = "Anima\195\167\195\163o suave",
        DESC_SMOOTHBAR       = "Faz o preenchimento e a cor deslizarem em vez de pular em degraus.",
        CHECK_INVERTBAR      = "Encher a barra conforme o perigo aumenta",
        DESC_INVERTBAR       = "A barra come\195\167a vazia quando seguro e enche em vermelho conforme voc\195\170 se aproxima do pull.",
        SEC_SCREENALERTS     = "Na tela",
        CHECK_WARNING        = "Aviso a 5 %s do alvo",
        DESC_WARNING         = "Mostra um aviso no centro da tela e um som quando voc\195\170 est\195\161 prestes a puxar o alvo.",
        BTN_TEST             = "Testar",
        DESC_TEST_ALERT      = "Mostra uma pr\195\169via do aviso no centro da tela e toca o som.",
        CHECK_PULLALERT      = "Alerta \"AGGRO!\" ao puxar",
        DESC_PULLALERT       = "Exibe 'AGGRO! - Nome do mob' no centro da tela quando um inimigo vira em voc\195\170.",
        CHECK_STEALTH        = "Aviso de detec\195\167\195\163o em stealth (!)",
        DESC_STEALTH         = "Para Ladinos e Druidas furtivos: mostra um '!' vermelho antes de entrar no alcance de detec\195\167\195\163o.",
        DESC_TEST_STEALTH    = "Mostra uma pr\195\169via do '!' vermelho de stealth e toca o som.",
        SEC_SOUND            = "Som",
        CHECK_SOUND          = "Tocar sons de alerta",
        DESC_SOUND           = "Toca sons ao se aproximar do raio de aggro ou da detec\195\167\195\163o em stealth.",
        CHECK_NATIVESOUNDS   = "Usar s\195\179 sons do pr\195\179prio WoW",
        DESC_NATIVESOUNDS    = "Usa os sons do pr\195\179prio jogo em vez dos arquivos de \195\161udio do addon.",
        SEC_BARAGGRO         = "Na nameplate",
        CHECK_AGGROGRAPHIC   = "Piscar AGGRO! na barra ao puxar",
        DESC_AGGROGRAPHIC    = "Pisca c\195\173rculos vermelhos e 'AGGRO!' na barra por alguns segundos quando o mob \195\169 puxado.",
        CHECK_KEEPGROUPAGGRO = "Manter AGGRO! enquanto o mob me ataca (grupo)",
        DESC_KEEPGROUPAGGRO  = "Em grupo ou raide, mant\195\169m a barra vermelha 'AGGRO!' enquanto o inimigo estiver em voc\195\170.",
        SEC_COMBATHIDE       = "Esconder a barra quando o mob j\195\161 luta com...",
        CHECK_HIDESELF       = "...comigo ou meu pet",
        DESC_HIDESELF        = "Esconde a barra quando voc\195\170 ou seu pet j\195\161 est\195\163o lutando com o inimigo.",
        CHECK_HIDEGROUP      = "...algu\195\169m do meu grupo",
        DESC_HIDEGROUP       = "Esconde a barra se algu\195\169m do seu grupo ou raide j\195\161 estiver lutando com o inimigo.",
        CHECK_HIDEOTHER      = "...outro jogador",
        DESC_HIDEOTHER       = "Esconde a barra se um jogador de fora do grupo j\195\161 puxou ou marcou o inimigo.",
        SEC_DECLUTTER        = "Foco",
        CHECK_FADENONTAR     = "Esmaecer mobs que n\195\163o s\195\163o o alvo",
        DESC_FADENONTAR      = "Mant\195\169m seu alvo, o mouseover e mobs em PERIGO em 100% e reduz os demais para 55%.",
        CHECK_HIDEFAR        = "Esconder mobs longe e seguros",
        DESC_HIDEFAR         = "Esconde a barra de inimigos com margem al\195\169m da barra cheia; ela aparece quando voc\195\170 se aproxima.",
        UNIT_M               = "M",
        UNIT_YD              = "jd",
        LABEL_RANGE          = "Dist.",
        STATE_SAFE           = "SEGURO",
        STATE_CAUTION        = "ATEN\195\135\195\131O",
        TEXT_ZERO_RANGE      = "PERIGO",
        ALERT_PREFIX         = "ALERTA DE AGGRO",
        ALERT_AT_RANGE       = "ALERTA DE AGGRO - NO LIMITE DE PULL",
        TIP_TITLE            = "AggroMeter",
        TIP_STATUS_ON        = "Status: ATIVADO",
        TIP_STATUS_OFF       = "Status: DESATIVADO",
        TIP_LCLICK_CONFIG    = "Clique esquerdo: abrir configura\195\167\195\181es",
        TIP_RCLICK_TOGGLE    = "Clique direito: ativar / desativar",
        TIP_DRAG             = "Arrastar: mover bot\195\163o",
        OPT_PANEL_DESC       = "Barra de proximidade e raio de pull nas nameplates, com estilo ao vivo, alertas e filtros de combate.",
        OPT_OPEN_BTN         = "Abrir configura\195\167\195\181es do AggroMeter",
        LOGIN                = "v%s carregado (por Mynou). As nameplates inimigas precisam estar ativas. /am config",
        CHAT_LANGUAGE        = "idioma: %s",
        CHAT_LANG_USAGE      = "uso: /am lang [auto|en|pt|es|fr]",
        LANG_NAME            = "Portugu\195\170s",
    },
    es = {
        SEC_PREVIEW          = "Vista previa",
        PREVIEW_HINT         = "Haz clic en la barra para cambiar el estado",
        PREVIEW_DISABLED     = "AggroMeter est\195\161 desactivado",
        MOB_SAMPLE           = "Guardia Escarlata",
        MASTER_ON            = "Activado",
        MASTER_OFF           = "Desactivado",
        DESC_ENABLED         = "Interruptor general. Activa o desactiva todas las barras y alertas.",
        TAB_GENERAL          = "General",
        TAB_BAR              = "Barra",
        TAB_ALERTS           = "Alertas",
        TAB_VISIBILITY       = "Visibilidad",
        SAVED_AUTO           = "Guardado autom\195\161tico",
        BTN_RESET_TAB        = "Restablecer pesta\195\177a",
        DESC_RESET_TAB       = "Restablece solo las opciones de esta pesta\195\177a.",
        BTN_RESET            = "Restablecer todo...",
        DESC_BTN_RESET       = "Restablece toda la configuraci\195\179n, incluida la posici\195\179n de los botones. Pide confirmaci\195\179n antes.",
        CONFIRM_RESET        = "\194\191Restablecer toda la configuraci\195\179n de AggroMeter?\nTama\195\177os, fuentes, alertas y posici\195\179n de los botones vuelven a los valores predeterminados.",
        BTN_CONFIRM_RESET    = "Restablecer",
        BTN_CANCEL           = "Cancelar",
        VAL_ON               = "activado",
        VAL_OFF              = "desactivado",
        TIP_SLIDER           = "Rueda del rat\195\179n: ajuste fino. Clic derecho: valor predeterminado.",
        SEC_PREFS            = "Preferencias",
        LABEL_UNIT           = "Unidad de distancia",
        DESC_BTN_UNIT        = "Cambia todas las distancias de barras y alertas entre yardas y metros.",
        LABEL_LANG           = "Idioma",
        LANG_AUTO            = "Auto",
        HINT_LANG_AUTO       = "Auto sigue el idioma de tu cliente del juego.",
        DESC_BTN_LANG        = "Idioma de los men\195\186s, textos de la barra y alertas.",
        SEC_ACCESS           = "Botones de acceso",
        CHECK_MINIMAPBTN     = "Bot\195\179n en el minimapa",
        DESC_MINIMAPBTN      = "Muestra el bot\195\179n de AggroMeter en el borde del minimapa.",
        CHECK_FLOATBTN       = "Bot\195\179n flotante en pantalla",
        DESC_FLOATBTN        = "Muestra el peque\195\177o bot\195\179n de acceso r\195\161pido, que se puede arrastrar.",
        SEC_ADVANCED         = "Avanzado",
        LABEL_RATE           = "Actualizaci\195\179n de distancia",
        RATE_ECO             = "Econ\195\179mica",
        RATE_NORMAL          = "Normal",
        RATE_FAST            = "R\195\161pida",
        HINT_RATE            = "Econ\195\179mica 10x/s, Normal 25x/s, R\195\161pida 60x/s. M\195\161s r\195\161pida reacciona antes y usa m\195\161s CPU.",
        DESC_UPDATERATE      = "Cu\195\161ntas veces por segundo se comprueba la distancia.",
        SEC_POSSIZE          = "Posici\195\179n y tama\195\177o",
        LABEL_POS            = "Posici\195\179n en la placa",
        POS_ABOVE            = "Arriba",
        POS_BELOW            = "Abajo",
        DESC_BTN_POS         = "Coloca la barra de AggroMeter encima o debajo de la barra de vida del enemigo.",
        SLIDER_OFFSETY       = "Ajuste vertical",
        DESC_OFFSETY         = "Mueve la barra arriba o abajo respecto a la placa del enemigo.",
        SLIDER_FONTSIZE      = "Tama\195\177o de fuente",
        DESC_FONTSIZE        = "Tama\195\177o del texto dentro de la barra.",
        SLIDER_WIDTH         = "Ancho",
        DESC_WIDTH           = "Ancho horizontal de la barra.",
        SLIDER_HEIGHT        = "Alto",
        DESC_HEIGHT          = "Grosor de la barra.",
        SLIDER_SCALE         = "Escala",
        DESC_SCALE           = "Multiplica el tama\195\177o total de la barra y su texto.",
        SLIDER_ALPHA         = "Opacidad",
        DESC_ALPHA           = "Transparencia base de las barras en las placas enemigas.",
        SEC_STYLE            = "Fuente y textura",
        FONT_SELECT_BTN      = "Fuente: %s",
        DESC_FONT_SELECT     = "Haz clic para abrir la lista de fuentes o usa < y > para cambiar.",
        FONT_DEFAULT         = "Predeterminada (Friz Quadrata)",
        TEX_SELECT_BTN       = "Textura: %s",
        DESC_TEX_SELECT      = "Haz clic para elegir la textura de la barra o usa < y > para cambiar.",
        TEX_DEFAULT          = "Predeterminada (Blizzard)",
        LABEL_OUTLINE        = "Contorno del texto",
        OUTLINE_NONE         = "Ninguno",
        OUTLINE_THIN         = "Fino",
        OUTLINE_THICK        = "Grueso",
        DESC_OUTLINE         = "Fino a\195\177ade un borde negro a las letras. Grueso lo refuerza para fondos recargados.",
        STYLE_SHADOW         = "Sombra del texto",
        DESC_STYLE_SHADOW    = "Dibuja una sombra suave detr\195\161s del texto.",
        STYLE_MONO           = "Texto pixelado",
        DESC_STYLE_MONO      = "Dibuja el texto alineado a los p\195\173xeles, sin suavizado.",
        SEC_BARTEXT          = "Texto de la barra",
        CHECK_SHOWTEXT       = "Mostrar distancia",
        DESC_SHOWTEXT        = "Muestra el margen restante y el alcance estimado de aggro en la barra.",
        CHECK_STATUSTEXT     = "Prefijo de estado (SEGURO / CUIDADO)",
        DESC_STATUSTEXT      = "A\195\177ade la palabra del estado antes de los n\195\186meros.",
        CHECK_COMPACTTEXT    = "Solo el margen (sin el alcance total)",
        DESC_COMPACTTEXT     = "Muestra solo el margen restante, sin repetir el alcance total.",
        SEC_BEHAVIOR         = "Comportamiento",
        CHECK_SMOOTHBAR      = "Animaci\195\179n suave",
        DESC_SMOOTHBAR       = "Desliza el relleno y el color en lugar de saltar por pasos.",
        CHECK_INVERTBAR      = "Llenar la barra al subir el peligro",
        DESC_INVERTBAR       = "La barra empieza vac\195\173a cuando es seguro y se llena de rojo al acercarte.",
        SEC_SCREENALERTS     = "En pantalla",
        CHECK_WARNING        = "Aviso a 5 %s del objetivo",
        DESC_WARNING         = "Muestra un aviso en el centro de la pantalla y un sonido cuando est\195\161s a punto de atraer al objetivo.",
        BTN_TEST             = "Probar",
        DESC_TEST_ALERT      = "Muestra una vista previa del aviso y reproduce el sonido.",
        CHECK_PULLALERT      = "Alerta \"AGGRO!\" al atraer",
        DESC_PULLALERT       = "Muestra 'AGGRO! - Nombre' en el centro de la pantalla cuando un enemigo va a por ti.",
        CHECK_STEALTH        = "Aviso de detecci\195\179n en sigilo (!)",
        DESC_STEALTH         = "Para p\195\173caros y druidas en sigilo: muestra un '!' rojo antes de entrar en el alcance de detecci\195\179n.",
        DESC_TEST_STEALTH    = "Muestra una vista previa del '!' rojo de sigilo y su sonido.",
        SEC_SOUND            = "Sonido",
        CHECK_SOUND          = "Reproducir sonidos de alerta",
        DESC_SOUND           = "Reproduce sonidos al acercarte al alcance de aggro o de detecci\195\179n.",
        CHECK_NATIVESOUNDS   = "Usar solo sonidos de WoW",
        DESC_NATIVESOUNDS    = "Usa los sonidos del propio juego en lugar de los del addon.",
        SEC_BARAGGRO         = "En la placa",
        CHECK_AGGROGRAPHIC   = "Parpadear AGGRO! en la barra al atraer",
        DESC_AGGROGRAPHIC    = "Hace parpadear c\195\173rculos rojos y 'AGGRO!' en la barra cuando un enemigo te ataca.",
        CHECK_KEEPGROUPAGGRO = "Mantener AGGRO! mientras me ataca (grupo)",
        DESC_KEEPGROUPAGGRO  = "En grupo o banda, mantiene la barra roja 'AGGRO!' mientras ese enemigo te tenga como objetivo.",
        SEC_COMBATHIDE       = "Ocultar la barra si el enemigo ya combate con...",
        CHECK_HIDESELF       = "...conmigo o mi mascota",
        DESC_HIDESELF        = "Oculta la barra cuando t\195\186 o tu mascota ya est\195\161is combatiendo con ese enemigo.",
        CHECK_HIDEGROUP      = "...alguien de mi grupo",
        DESC_HIDEGROUP       = "Oculta la barra si alguien de tu grupo o banda ya combate con ese enemigo.",
        CHECK_HIDEOTHER      = "...otro jugador",
        DESC_HIDEOTHER       = "Oculta la barra si un jugador ajeno a tu grupo ya atrajo o marc\195\179 al enemigo.",
        SEC_DECLUTTER        = "Enfoque",
        CHECK_FADENONTAR     = "Atenuar enemigos que no son mi objetivo",
        DESC_FADENONTAR      = "Mantiene tu objetivo, el enemigo bajo el rat\195\179n y los que est\195\161n en PELIGRO al 100% y aten\195\186a el resto al 55%.",
        CHECK_HIDEFAR        = "Ocultar enemigos lejanos y seguros",
        DESC_HIDEFAR         = "Oculta la barra de enemigos cuyo margen supera la barra llena; aparece al acercarte.",
        UNIT_M               = "m",
        UNIT_YD              = "yd",
        LABEL_RANGE          = "Alcance",
        STATE_SAFE           = "SEGURO",
        STATE_CAUTION        = "CUIDADO",
        TEXT_ZERO_RANGE      = "PELIGRO",
        ALERT_PREFIX         = "ALERTA DE AGGRO",
        ALERT_AT_RANGE       = "ALERTA DE AGGRO - EN EL ALCANCE ESTIMADO",
        TIP_TITLE            = "AggroMeter",
        TIP_STATUS_ON        = "Estado: ACTIVADO",
        TIP_STATUS_OFF       = "Estado: DESACTIVADO",
        TIP_LCLICK_CONFIG    = "Clic izquierdo: abrir configuraci\195\179n",
        TIP_RCLICK_TOGGLE    = "Clic derecho: activar / desactivar",
        TIP_DRAG             = "Arrastrar: mover bot\195\179n",
        OPT_PANEL_DESC       = "Barra de proximidad y alcance de aggro en las placas, con estilo en vivo, alertas y filtros de combate.",
        OPT_OPEN_BTN         = "Abrir configuraci\195\179n de AggroMeter",
        LOGIN                = "v%s cargado (por Mynou). Las placas de nombre enemigas deben estar activadas. /am config",
        CHAT_LANGUAGE        = "idioma: %s",
        CHAT_LANG_USAGE      = "uso: /am lang [auto|en|pt|es|fr]",
        LANG_NAME            = "Espa\195\177ol",
    },
    fr = {
        SEC_PREVIEW          = "Aper\195\167u",
        PREVIEW_HINT         = "Cliquez sur la barre pour changer l'\195\169tat",
        PREVIEW_DISABLED     = "AggroMeter est d\195\169sactiv\195\169",
        MOB_SAMPLE           = "Garde \195\169carlate",
        MASTER_ON            = "Activ\195\169",
        MASTER_OFF           = "D\195\169sactiv\195\169",
        DESC_ENABLED         = "Interrupteur g\195\169n\195\169ral. Active ou d\195\169sactive toutes les barres et alertes.",
        TAB_GENERAL          = "G\195\169n\195\169ral",
        TAB_BAR              = "Barre",
        TAB_ALERTS           = "Alertes",
        TAB_VISIBILITY       = "Visibilit\195\169",
        SAVED_AUTO           = "Sauvegarde auto",
        BTN_RESET_TAB        = "R\195\169initialiser l'onglet",
        DESC_RESET_TAB       = "R\195\169tablit uniquement les options de cet onglet.",
        BTN_RESET            = "Tout r\195\169initialiser...",
        DESC_BTN_RESET       = "R\195\169tablit tous les r\195\169glages, y compris la position des boutons. Demande confirmation avant.",
        CONFIRM_RESET        = "R\195\169initialiser tous les r\195\169glages d'AggroMeter ?\nTailles, polices, alertes et position des boutons reviennent par d\195\169faut.",
        BTN_CONFIRM_RESET    = "R\195\169initialiser",
        BTN_CANCEL           = "Annuler",
        VAL_ON               = "activ\195\169",
        VAL_OFF              = "d\195\169sactiv\195\169",
        TIP_SLIDER           = "Molette : r\195\169glage fin. Clic droit : valeur par d\195\169faut.",
        SEC_PREFS            = "Pr\195\169f\195\169rences",
        LABEL_UNIT           = "Unit\195\169 de distance",
        DESC_BTN_UNIT        = "Bascule toutes les distances des barres et alertes entre yards et m\195\168tres.",
        LABEL_LANG           = "Langue",
        LANG_AUTO            = "Auto",
        HINT_LANG_AUTO       = "Auto suit la langue de votre client de jeu.",
        DESC_BTN_LANG        = "Langue des menus, textes de la barre et alertes.",
        SEC_ACCESS           = "Boutons d'acc\195\168s",
        CHECK_MINIMAPBTN     = "Bouton sur la minicarte",
        DESC_MINIMAPBTN      = "Affiche le bouton d'AggroMeter au bord de la minicarte.",
        CHECK_FLOATBTN       = "Bouton flottant \195\160 l'\195\169cran",
        DESC_FLOATBTN        = "Affiche le petit bouton d'acc\195\168s rapide, d\195\169pla\195\167able \195\160 l'\195\169cran.",
        SEC_ADVANCED         = "Avanc\195\169",
        LABEL_RATE           = "Mise \195\160 jour de la distance",
        RATE_ECO             = "\195\137conome",
        RATE_NORMAL          = "Normale",
        RATE_FAST            = "Rapide",
        HINT_RATE            = "\195\137conome 10x/s, Normale 25x/s, Rapide 60x/s. Plus rapide r\195\169agit plus t\195\180t, mais co\195\187te plus de CPU.",
        DESC_UPDATERATE      = "Nombre de v\195\169rifications de distance par seconde.",
        SEC_POSSIZE          = "Position et taille",
        LABEL_POS            = "Position sur la barre de nom",
        POS_ABOVE            = "Dessus",
        POS_BELOW            = "Dessous",
        DESC_BTN_POS         = "Place la barre d'AggroMeter au-dessus ou en dessous de la barre de vie de l'ennemi.",
        SLIDER_OFFSETY       = "D\195\169calage vertical",
        DESC_OFFSETY         = "D\195\169place la barre vers le haut ou le bas par rapport \195\160 la barre de nom.",
        SLIDER_FONTSIZE      = "Taille du texte",
        DESC_FONTSIZE        = "Taille du texte dans la barre.",
        SLIDER_WIDTH         = "Largeur",
        DESC_WIDTH           = "Largeur horizontale de la barre.",
        SLIDER_HEIGHT        = "Hauteur",
        DESC_HEIGHT          = "\195\137paisseur de la barre.",
        SLIDER_SCALE         = "\195\137chelle",
        DESC_SCALE           = "Multiplie la taille globale de la barre et de son texte.",
        SLIDER_ALPHA         = "Opacit\195\169",
        DESC_ALPHA           = "Transparence de base des barres sur les ennemis.",
        SEC_STYLE            = "Police et texture",
        FONT_SELECT_BTN      = "Police : %s",
        DESC_FONT_SELECT     = "Cliquez pour ouvrir la liste des polices, ou utilisez < et >.",
        FONT_DEFAULT         = "Par d\195\169faut (Friz Quadrata)",
        TEX_SELECT_BTN       = "Texture : %s",
        DESC_TEX_SELECT      = "Cliquez pour choisir la texture de la barre, ou utilisez < et >.",
        TEX_DEFAULT          = "Par d\195\169faut (Blizzard)",
        LABEL_OUTLINE        = "Contour du texte",
        OUTLINE_NONE         = "Aucun",
        OUTLINE_THIN         = "Fin",
        OUTLINE_THICK        = "\195\137pais",
        DESC_OUTLINE         = "Fin ajoute un bord noir aux lettres. \195\137pais le renforce sur les fonds charg\195\169s.",
        STYLE_SHADOW         = "Ombre du texte",
        DESC_STYLE_SHADOW    = "Ajoute une ombre douce derri\195\168re le texte.",
        STYLE_MONO           = "Texte pixelis\195\169",
        DESC_STYLE_MONO      = "Affiche un texte net align\195\169 sur les pixels, sans lissage.",
        SEC_BARTEXT          = "Texte de la barre",
        CHECK_SHOWTEXT       = "Afficher la distance",
        DESC_SHOWTEXT        = "Affiche la marge restante et la port\195\169e d'aggro estim\195\169e sur la barre.",
        CHECK_STATUSTEXT     = "Pr\195\169fixe d'\195\169tat (S\195\155R / PRUDENCE)",
        DESC_STATUSTEXT      = "Ajoute le mot d'\195\169tat avant les chiffres de distance.",
        CHECK_COMPACTTEXT    = "Marge seule (sans la port\195\169e totale)",
        DESC_COMPACTTEXT     = "Affiche seulement la marge restante, sans r\195\169p\195\169ter la port\195\169e totale.",
        SEC_BEHAVIOR         = "Comportement",
        CHECK_SMOOTHBAR      = "Animation fluide",
        DESC_SMOOTHBAR       = "Fait glisser le remplissage et la couleur au lieu de sauter par paliers.",
        CHECK_INVERTBAR      = "Remplir la barre quand le danger monte",
        DESC_INVERTBAR       = "La barre est vide en s\195\169curit\195\169 et se remplit de rouge \195\160 l'approche.",
        SEC_SCREENALERTS     = "\195\128 l'\195\169cran",
        CHECK_WARNING        = "Alerte \195\160 5 %s de la cible",
        DESC_WARNING         = "Affiche une alerte au centre de l'\195\169cran et un son quand vous \195\170tes sur le point d'attirer la cible.",
        BTN_TEST             = "Tester",
        DESC_TEST_ALERT      = "Affiche un aper\195\167u de l'alerte et joue son son.",
        CHECK_PULLALERT      = "Alerte \"AGGRO!\" \195\160 l'engagement",
        DESC_PULLALERT       = "Affiche 'AGGRO! - Nom' au centre de l'\195\169cran quand un ennemi vous prend pour cible.",
        CHECK_STEALTH        = "Alerte de d\195\169tection en camouflage (!)",
        DESC_STEALTH         = "Pour voleurs et druides camoufl\195\169s : affiche un '!' rouge avant d'entrer dans la zone de d\195\169tection.",
        DESC_TEST_STEALTH    = "Affiche un aper\195\167u du '!' rouge et joue son son.",
        SEC_SOUND            = "Son",
        CHECK_SOUND          = "Jouer les sons d'alerte",
        DESC_SOUND           = "Joue des sons \195\160 l'approche de la port\195\169e d'aggro ou de d\195\169tection.",
        CHECK_NATIVESOUNDS   = "Sons de WoW uniquement",
        DESC_NATIVESOUNDS    = "Utilise les sons du jeu au lieu des fichiers audio de l'addon.",
        SEC_BARAGGRO         = "Sur la barre de nom",
        CHECK_AGGROGRAPHIC   = "Faire clignoter AGGRO! sur la barre",
        DESC_AGGROGRAPHIC    = "Fait clignoter des cercles rouges et 'AGGRO!' dans la barre quand un ennemi vous attaque.",
        CHECK_KEEPGROUPAGGRO = "Garder AGGRO! tant qu'il m'attaque (groupe)",
        DESC_KEEPGROUPAGGRO  = "En groupe ou raid, garde la barre rouge 'AGGRO!' tant que l'ennemi vous cible.",
        SEC_COMBATHIDE       = "Masquer la barre si l'ennemi combat d\195\169j\195\160...",
        CHECK_HIDESELF       = "...moi ou mon familier",
        DESC_HIDESELF        = "Masque la barre d\195\168s que vous ou votre familier combattez cet ennemi.",
        CHECK_HIDEGROUP      = "...un membre de mon groupe",
        DESC_HIDEGROUP       = "Masque la barre si un membre du groupe ou du raid combat d\195\169j\195\160 cet ennemi.",
        CHECK_HIDEOTHER      = "...un autre joueur",
        DESC_HIDEOTHER       = "Masque la barre si un joueur hors de votre groupe a d\195\169j\195\160 engag\195\169 cet ennemi.",
        SEC_DECLUTTER        = "Focalisation",
        CHECK_FADENONTAR     = "Estomper les ennemis non cibl\195\169s",
        DESC_FADENONTAR      = "Garde votre cible, le survol et les ennemis en DANGER \195\160 100 % et estompe les autres \195\160 55 %.",
        CHECK_HIDEFAR        = "Masquer les ennemis \195\169loign\195\169s",
        DESC_HIDEFAR         = "Masque la barre des ennemis dont la marge d\195\169passe la barre pleine ; elle appara\195\174t \195\160 l'approche.",
        UNIT_M               = "m",
        UNIT_YD              = "yd",
        LABEL_RANGE          = "Port\195\169e",
        STATE_SAFE           = "S\195\155R",
        STATE_CAUTION        = "PRUDENCE",
        TEXT_ZERO_RANGE      = "DANGER",
        ALERT_PREFIX         = "ALERTE AGGRO",
        ALERT_AT_RANGE       = "ALERTE AGGRO - \195\128 LA PORT\195\137E ESTIM\195\137E",
        TIP_TITLE            = "AggroMeter",
        TIP_STATUS_ON        = "\195\137tat : ACTIV\195\137",
        TIP_STATUS_OFF       = "\195\137tat : D\195\137SACTIV\195\137",
        TIP_LCLICK_CONFIG    = "Clic gauche : ouvrir les r\195\169glages",
        TIP_RCLICK_TOGGLE    = "Clic droit : activer / d\195\169sactiver",
        TIP_DRAG             = "Glisser : d\195\169placer le bouton",
        OPT_PANEL_DESC       = "Barre de proximit\195\169 et de port\195\169e d'aggro sur les barres de nom, avec style en direct, alertes et filtres de combat.",
        OPT_OPEN_BTN         = "Ouvrir les r\195\169glages d'AggroMeter",
        LOGIN                = "v%s charg\195\169 (par Mynou). Les barres de nom ennemies doivent \195\170tre activ\195\169es. /am config",
        CHAT_LANGUAGE        = "langue : %s",
        CHAT_LANG_USAGE      = "usage : /am lang [auto|en|pt|es|fr]",
        LANG_NAME            = "Fran\195\167ais",
    },
}

local L = STRINGS.en  -- default; updated by ApplyLanguage() after db loads

local function ResolveLanguage(setting)
    if setting == "en" or setting == "pt" or setting == "es" or setting == "fr" then
        return setting
    end
    local locale = GetLocale and GetLocale() or "enUS"
    if locale == "ptBR" or locale == "ptPT" then return "pt" end
    if locale == "esES" or locale == "esMX" then return "es" end
    if locale == "frFR" then return "fr" end
    return "en"
end

-- Any key missing from a translation falls back to English instead of nil.
for code, tbl in pairs(STRINGS) do
    if code ~= "en" then
        setmetatable(tbl, { __index = STRINGS.en })
    end
end

local function ApplyLanguage()
    L = STRINGS[ResolveLanguage(db and db.language)] or STRINGS.en
end

-------------------------------------------------------------------------------
-- Quick-Access Floating Button & Minimap Button
-------------------------------------------------------------------------------

local alertControlFrame
local alertControlButton
local minimapButton
local configFrame
local RefreshAllPlates
local ResetProximityAlertState
local ResetStealthNoticeState

local function AlertModeName()
    if not db or not db.alertsEnabled then return "OFF" end
    if db.soundEnabled then return "ON" end
    return "ICON"
end

local function UpdateAlertControlButton()
    if not db then return end

    if alertControlFrame and alertControlButton then
        alertControlFrame:SetShown(db.showFloatingButton ~= false)
        local isEnabled = db.enabled ~= false
        if isEnabled then
            alertControlButton.border:SetColorTexture(0.28, 0.34, 0.42, 0.90)
            alertControlButton.fill:SetColorTexture(0.07, 0.08, 0.11, 0.85)
            alertControlButton.icon:SetDesaturated(false)
            alertControlButton.icon:SetVertexColor(1.0, 1.0, 1.0, 0.95)
            alertControlButton.dot:SetTexture("Interface\\COMMON\\Indicator-Green")
        else
            alertControlButton.border:SetColorTexture(0.22, 0.22, 0.24, 0.75)
            alertControlButton.fill:SetColorTexture(0.05, 0.05, 0.06, 0.75)
            alertControlButton.icon:SetDesaturated(true)
            alertControlButton.icon:SetVertexColor(0.55, 0.55, 0.55, 0.80)
            alertControlButton.dot:SetTexture("Interface\\COMMON\\Indicator-Red")
        end
    end

    if minimapButton then
        minimapButton:SetShown(db.showMinimapButton ~= false)
        local isEnabled = db.enabled ~= false
        if isEnabled then
            minimapButton.icon:SetDesaturated(false)
            minimapButton.icon:SetVertexColor(1.0, 1.0, 1.0, 1.0)
            minimapButton.dot:SetTexture("Interface\\COMMON\\Indicator-Green")
        else
            minimapButton.icon:SetDesaturated(true)
            minimapButton.icon:SetVertexColor(0.55, 0.55, 0.55, 0.85)
            minimapButton.dot:SetTexture("Interface\\COMMON\\Indicator-Red")
        end
    end
end

local function SetAlertMode(mode, announce)
    if not db then return end

    mode = (mode or ""):lower()
    if mode == "all" or mode == "on" or mode == "sound" then
        db.alertsEnabled = true
        db.soundEnabled = true
    elseif mode == "icon" or mode == "visual" or mode == "silent" then
        db.alertsEnabled = true
        db.soundEnabled = false
    elseif mode == "off" or mode == "none" then
        db.alertsEnabled = false
        db.soundEnabled = false
    else
        return false
    end

    UpdateAlertControlButton()
    if announce and DEFAULT_CHAT_FRAME then
        local state = AlertModeName()
        local message
        if state == "ON" then
            message = "alerts ON (sound + visual)"
        elseif state == "ICON" then
            message = "alerts ICON ONLY (visual, no sound)"
        else
            message = "alerts OFF"
        end
        DEFAULT_CHAT_FRAME:AddMessage("|cff62d8ffAggroMeter:|r " .. message)
    end
    return true
end

local function RefreshConfigIfShown()
    if configFrame and configFrame:IsShown() and configFrame.Refresh then
        configFrame:Refresh()
    end
end

local function SetAddonEnabled(enabled, skipConfigRefresh)
    if not db then return end
    db.enabled = enabled and true or false
    if ResetProximityAlertState then ResetProximityAlertState() end
    if ResetStealthNoticeState then ResetStealthNoticeState() end
    if RefreshAllPlates then RefreshAllPlates() end
    UpdateAlertControlButton()
    if not skipConfigRefresh then
        RefreshConfigIfShown()
    end
end

local function ToggleAddonEnabled()
    if not db then return end
    SetAddonEnabled(not db.enabled)
end

_G.AggroMeter_OnAddonCompartmentClick = function(_, buttonName)
    if buttonName == "RightButton" then
        ToggleAddonEnabled()
    elseif ToggleConfigFrame then
        ToggleConfigFrame()
    end
end

local function ShowQuickButtonTooltip(owner, anchor)
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner, anchor or "ANCHOR_TOP")
    GameTooltip:AddLine(L.TIP_TITLE or "AggroMeter", 1.00, 0.82, 0.00)
    if db and db.enabled then
        GameTooltip:AddLine(L.TIP_STATUS_ON, 0.40, 0.95, 0.50)
    else
        GameTooltip:AddLine(L.TIP_STATUS_OFF, 0.95, 0.35, 0.35)
    end
    GameTooltip:AddLine(L.TIP_LCLICK_CONFIG, 0.50, 0.85, 1.00)
    GameTooltip:AddLine(L.TIP_RCLICK_TOGGLE, 0.85, 0.88, 0.92)
    GameTooltip:AddLine(L.TIP_DRAG, 0.65, 0.68, 0.72)
    GameTooltip:Show()
end

local function SaveAlertControlPosition()
    if not alertControlFrame or not db then return end
    local point, _, relativePoint, x, y = alertControlFrame:GetPoint(1)
    db.alertButtonPoint = point or "CENTER"
    db.alertButtonRelativePoint = relativePoint or "CENTER"
    db.alertButtonX = x or 0
    db.alertButtonY = y or 0
end

local function UpdateMinimapButtonPosition()
    if not minimapButton or not Minimap or not db then return end
    local angle = math.rad(db.minimapAngle or 220)
    local w = (Minimap:GetWidth() or 140) / 2 + 6
    local h = (Minimap:GetHeight() or 140) / 2 + 6
    local x = math.cos(angle) * w
    local y = math.sin(angle) * h
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function CreateMinimapButton()
    if minimapButton or not Minimap or not db then
        UpdateMinimapButtonPosition()
        UpdateAlertControlButton()
        return
    end

    local btn = CreateFrame("Button", "AggroMeterMinimapButton", Minimap)
    btn:SetSize(32, 32)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel((Minimap:GetFrameLevel() or 2) + 8)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(24, 24)
    bg:SetPoint("CENTER", btn, "CENTER", 0, 1)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetVertexColor(0.08, 0.08, 0.10, 0.90)

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER", btn, "CENTER", 0, 1)
    icon:SetTexture(ADDON_ICON)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if btn.CreateMaskTexture and icon.AddMaskTexture then
        local mask = btn:CreateMaskTexture()
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(icon)
        icon:AddMaskTexture(mask)
    end
    btn.icon = icon

    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetSize(54, 54)
    border:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    local dot = btn:CreateTexture(nil, "OVERLAY")
    dot:SetSize(10, 10)
    dot:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -3, 3)
    dot:SetTexture("Interface\\COMMON\\Indicator-Green")
    btn.dot = dot

    btn:SetScript("OnClick", function(self, mouseButton)
        if self.suppressClick then return end
        if mouseButton == "RightButton" then
            ToggleAddonEnabled()
            if GameTooltip and GameTooltip:IsOwned(self) then
                ShowQuickButtonTooltip(self, "ANCHOR_LEFT")
            end
        else
            if ToggleConfigFrame then ToggleConfigFrame() end
        end
    end)

    btn:SetScript("OnDragStart", function(self)
        self.suppressClick = true
        self:SetScript("OnUpdate", function()
            if not Minimap then return end
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale() or 1
            cx, cy = cx / scale, cy / scale
            if mx and my then
                db.minimapAngle = math.deg(math.atan2(cy - my, cx - mx)) % 360
                UpdateMinimapButtonPosition()
            end
        end)
    end)

    btn:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        if C_Timer and C_Timer.After then
            C_Timer.After(0.10, function() self.suppressClick = nil end)
        else
            self.suppressClick = nil
        end
    end)

    btn:SetScript("OnEnter", function(self)
        ShowQuickButtonTooltip(self, "ANCHOR_LEFT")
    end)
    btn:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    minimapButton = btn
    UpdateMinimapButtonPosition()
end

local function CreateAlertControl()
    if not db then return end

    CreateMinimapButton()

    if alertControlFrame then
        UpdateAlertControlButton()
        return
    end

    alertControlFrame = CreateFrame("Frame", "AggroMeterAlertControlFrame", UIParent)
    alertControlFrame:SetSize(28, 28)
    alertControlFrame:SetMovable(true)
    alertControlFrame:SetClampedToScreen(true)
    alertControlFrame:ClearAllPoints()
    alertControlFrame:SetPoint(
        db.alertButtonPoint or "CENTER",
        UIParent,
        db.alertButtonRelativePoint or "CENTER",
        db.alertButtonX or 145,
        db.alertButtonY or -155
    )

    alertControlButton = CreateFrame("Button", "AggroMeterAlertControlButton", alertControlFrame)
    alertControlButton:SetAllPoints(alertControlFrame)
    alertControlButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    alertControlButton:RegisterForDrag("LeftButton")
    alertControlButton:SetAlpha(0.65)

    alertControlButton.border = alertControlButton:CreateTexture(nil, "BACKGROUND")
    alertControlButton.border:SetAllPoints(alertControlButton)

    alertControlButton.fill = alertControlButton:CreateTexture(nil, "BORDER")
    alertControlButton.fill:SetPoint("TOPLEFT", alertControlButton, "TOPLEFT", 1, -1)
    alertControlButton.fill:SetPoint("BOTTOMRIGHT", alertControlButton, "BOTTOMRIGHT", -1, 1)

    alertControlButton.icon = alertControlButton:CreateTexture(nil, "ARTWORK")
    alertControlButton.icon:SetPoint("TOPLEFT", alertControlButton, "TOPLEFT", 3, -3)
    alertControlButton.icon:SetPoint("BOTTOMRIGHT", alertControlButton, "BOTTOMRIGHT", -3, 3)
    alertControlButton.icon:SetTexture(ADDON_ICON)
    alertControlButton.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    alertControlButton.hl = alertControlButton:CreateTexture(nil, "HIGHLIGHT")
    alertControlButton.hl:SetPoint("TOPLEFT", alertControlButton, "TOPLEFT", 1, -1)
    alertControlButton.hl:SetPoint("BOTTOMRIGHT", alertControlButton, "BOTTOMRIGHT", -1, 1)
    alertControlButton.hl:SetColorTexture(0.45, 0.75, 1.00, 0.18)

    alertControlButton.dot = alertControlButton:CreateTexture(nil, "OVERLAY")
    alertControlButton.dot:SetSize(9, 9)
    alertControlButton.dot:SetPoint("BOTTOMRIGHT", alertControlButton, "BOTTOMRIGHT", 1, -1)
    alertControlButton.dot:SetTexture("Interface\\COMMON\\Indicator-Green")

    alertControlButton:SetScript("OnClick", function(self, mouseButton)
        if self.suppressClick or not db then return end
        if mouseButton == "RightButton" then
            ToggleAddonEnabled()
            if GameTooltip and GameTooltip:IsOwned(self) then
                ShowQuickButtonTooltip(self, "ANCHOR_TOP")
            end
        else
            if ToggleConfigFrame then
                ToggleConfigFrame()
            end
        end
    end)

    alertControlButton:SetScript("OnMouseDown", function(self, mouseButton)
        if mouseButton ~= "LeftButton" then return end
        self:SetScale(0.95)
    end)

    alertControlButton:SetScript("OnMouseUp", function(self)
        self:SetScale(1.00)
    end)

    alertControlButton:SetScript("OnDragStart", function(self)
        self:SetScale(1.00)
        self.suppressClick = true
        alertControlFrame:StartMoving()
    end)

    alertControlButton:SetScript("OnDragStop", function(self)
        alertControlFrame:StopMovingOrSizing()
        SaveAlertControlPosition()
        if C_Timer and C_Timer.After then
            C_Timer.After(0.10, function() self.suppressClick = nil end)
        else
            self.suppressClick = nil
        end
    end)

    alertControlButton:SetScript("OnEnter", function(self)
        self:SetAlpha(1.00)
        ShowQuickButtonTooltip(self, "ANCHOR_TOP")
    end)
    alertControlButton:SetScript("OnLeave", function(self)
        self:SetAlpha(0.65)
        if GameTooltip then GameTooltip:Hide() end
    end)

    UpdateAlertControlButton()
end

local function EvaluateHostility(unit)
    if AsBool(UnitIsUnit(unit, "player"), false) then
        return false, "self"
    end

    local exists = UnitExists(unit)
    if IsSecret(exists) or not exists then
        return false, "missing"
    end

    if SafeUnitIsDead(unit) then
        return false, "dead"
    end

    local attackable = UnitCanAttack("player", unit)
    if IsSecret(attackable) then
        return true, "attackability-secret"
    end
    if not attackable then
        return false, "not-attackable"
    end

    local enemy
    if type(UnitIsEnemy) == "function" then
        local ok, value = pcall(UnitIsEnemy, "player", unit)
        if ok and not IsSecret(value) then
            enemy = value and true or false
            if enemy then
                return true, "UnitIsEnemy"
            end
        end
    end

    local reaction
    if type(UnitReaction) == "function" then
        local ok, value = pcall(UnitReaction, "player", unit)
        if ok and not IsSecret(value) and type(value) == "number" then
            reaction = value
            if value <= 3 then
                return true, "UnitReaction=" .. tostring(value)
            end
        end
    end

    local selectionType
    if type(UnitSelectionType) == "function" then
        local ok, value = pcall(UnitSelectionType, unit, true)
        if ok and not IsSecret(value) and type(value) == "number" then
            selectionType = value
            if value == 0 or value == 1 then
                return true, "UnitSelectionType=" .. tostring(value)
            end
        end
    end

    if enemy == false then
        return false, "UnitIsEnemy=false"
    end
    if reaction ~= nil or selectionType ~= nil then
        return false, "neutral/friendly"
    end

    return true, "attackable-fallback"
end

local function UnitIsHostileMob(unit)
    local tracked = EvaluateHostility(unit)
    return tracked
end

local function PlateAnchor(plate)
    local unitFrame = plate.UnitFrame
    if unitFrame and not unitFrame:IsForbidden() and unitFrame.healthBar then
        return unitFrame.healthBar
    end
    return plate
end

local function BuildFontFlags()
    if not db then return "OUTLINE" end
    local parts = {}
    if db.fontMonochrome then
        parts[#parts + 1] = "MONOCHROME"
    end
    if db.fontBold then
        parts[#parts + 1] = "THICKOUTLINE"
    elseif db.fontOutline ~= false then
        parts[#parts + 1] = "OUTLINE"
    end
    return table.concat(parts, ",")
end

local DEFAULT_BAR_TEXTURE = "Interface\\TargetingFrame\\UI-StatusBar"

local function ApplyRowTexture(row)
    if not row or not row.bar then return end
    local tex = (db and db.barTexture) or DEFAULT_BAR_TEXTURE
    if type(tex) == "string" and tex:find("\\Platynator\\", 1, true) then
        tex = tex:gsub("\\Platynator\\", "\\Styles\\")
        if db then db.barTexture = tex end
    end
    local ok = pcall(row.bar.SetStatusBarTexture, row.bar, tex)
    if not ok then
        row.bar:SetStatusBarTexture(DEFAULT_BAR_TEXTURE)
    end
end

local function ApplyRowFont(row)
    if not row or not row.text then return end
    local fontPath = (db and db.fontPath) or STANDARD_TEXT_FONT
    local fontSize = (db and db.fontSize) or 10
    local flags = BuildFontFlags()
    local ok = pcall(row.text.SetFont, row.text, fontPath, fontSize, flags)
    if not ok then
        row.text:SetFont(STANDARD_TEXT_FONT, fontSize, flags)
    end
    if db and db.fontShadow == false then
        row.text:SetShadowColor(0, 0, 0, 0)
        row.text:SetShadowOffset(0, 0)
    else
        row.text:SetShadowColor(0, 0, 0, 1)
        row.text:SetShadowOffset(1, -1)
    end
    ApplyRowTexture(row)
end

local function CreatePlateRow(plate)
    local row = CreateFrame("Frame", nil, plate)
    row:SetFrameLevel(plate:GetFrameLevel() + 15)
    row:SetSize(db.width, db.height + 10)
    row:SetScale(db.scale or 1.0)

    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -1)
    row.bg:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 1)
    row.bg:SetColorTexture(unpack(ROW_BG_NEUTRAL))

    row.bar = CreateFrame("StatusBar", nil, row)
    row.bar:SetPoint("TOPLEFT", row, "TOPLEFT", 1, -2)
    row.bar:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -1, 2)
    ApplyRowTexture(row)
    row.bar:SetMinMaxValues(0, db.maxMargin)
    row.bar:SetValue(0)

    row.textOverlay = CreateFrame("Frame", nil, row)
    row.textOverlay:SetAllPoints(row)
    row.textOverlay:SetFrameLevel(row.bar:GetFrameLevel() + 5)

    row.text = row.textOverlay:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.text:SetPoint("CENTER", row.textOverlay, "CENTER", 0, 0)
    row.text:SetJustifyH("CENTER")
    row.text:SetTextColor(unpack(TEXT_LIGHT))
    row.text:SetShadowColor(0, 0, 0, 1)
    row.text:SetShadowOffset(1, -1)

    row.aggroCircleLeft = row.textOverlay:CreateTexture(nil, "OVERLAY")
    row.aggroCircleLeft:SetTexture("Interface\\COMMON\\Indicator-Red")
    row.aggroCircleLeft:SetSize(14, 14)
    row.aggroCircleLeft:SetPoint("LEFT", row.bar, "LEFT", 3, 0)
    row.aggroCircleLeft:Hide()

    row.aggroCircleRight = row.textOverlay:CreateTexture(nil, "OVERLAY")
    row.aggroCircleRight:SetTexture("Interface\\COMMON\\Indicator-Red")
    row.aggroCircleRight:SetSize(14, 14)
    row.aggroCircleRight:SetPoint("RIGHT", row.bar, "RIGHT", -3, 0)
    row.aggroCircleRight:Hide()

    ApplyRowFont(row)
    row.text:SetText("")
    row.lastSnapshot = { valid = false }

    return row
end

local function ResetSnapshot(row)
    local snap = row.lastSnapshot
    if snap then
        snap.valid = false
    end
end

local function SetSnapshot(row, radius, radiusUncertain, npcID, stealthModelActive, haveDistance, low, high, value, lowMargin, highMargin, state)
    local snap = row.lastSnapshot
    if not snap then
        snap = {}
        row.lastSnapshot = snap
    end
    snap.valid = true
    snap.radius = radius
    snap.radiusUncertain = radiusUncertain
    snap.npcID = npcID
    snap.stealthModelActive = stealthModelActive
    snap.haveDistance = haveDistance
    snap.low = low
    snap.high = high
    snap.value = value
    snap.lowMargin = lowMargin
    snap.highMargin = highMargin
    snap.state = state
end

local function FormatRadius(radius)
    local useMeters = db and db.unitSystem == "meters"
    local unit = useMeters and (L.UNIT_M or "M") or (L.UNIT_YD or "yd")
    local val  = useMeters and Round(radius * 0.9144) or Round(radius)
    return (L.LABEL_RANGE or "Range") .. " " .. val .. " " .. unit
end

local function FormatMargin(low, high, radius)
    if type(low) ~= "number" then
        return nil, nil, nil, "NO RANGE"
    end

    local useMeters = db and db.unitSystem == "meters"
    local YD_TO_M   = 0.9144
    local unit      = useMeters and (L.UNIT_M or "M") or (L.UNIT_YD or "yd")
    local lowMargin  = low - radius
    local highMargin = high and (high - radius) or nil

    local function FmtVal(yd)
        if useMeters then
            return math.max(0, Round(yd * YD_TO_M))
        else
            return math.max(0, Round(yd))
        end
    end

    if highMargin and highMargin <= 0 then
        return 0, lowMargin, highMargin, "0 " .. unit
    end

    if highMargin and lowMargin <= 0 then
        local upper = FmtVal(highMargin)
        local value = math.max(0, highMargin / 2)
        return value, lowMargin, highMargin, "0-" .. upper .. " " .. unit
    end

    if highMargin then
        local lo = FmtVal(lowMargin)
        local hi = math.max(lo, FmtVal(highMargin))
        local value = math.max(0, (lowMargin + highMargin) / 2)
        if lo == hi then
            return value, lowMargin, highMargin, lo .. " " .. unit
        end
        return value, lowMargin, highMargin, lo .. "-" .. hi .. " " .. unit
    end

    local lo    = FmtVal(lowMargin)
    local value = math.max(0, lowMargin + 2.5)
    return value, lowMargin, nil, lo .. "+ " .. unit
end

local function QuantizeMargin(value)
    local normalized = Clamp((value or 0) / db.maxMargin, 0, 1)
    if normalized <= 0 then return 0 end
    local stage = math.ceil(normalized * DISPLAY_STAGES)
    return (stage / DISPLAY_STAGES) * db.maxMargin
end

local function MarginState(value, lowMargin, highMargin)
    if highMargin and highMargin <= 0 then
        return "DANGER"
    end
    if highMargin and lowMargin and lowMargin <= 0 then
        return "DANGER"
    end
    if (value or 0) <= 8 then
        return "CAUTION"
    end
    return "SAFE"
end

local function MarginColor(value, lowMargin, highMargin)
    if highMargin and highMargin <= 0 then
        return unpack(COLOR_DANGER)
    end

    if highMargin and lowMargin and lowMargin <= 0 then
        return LerpColor(COLOR_DANGER, COLOR_CAUTION, 0.35)
    end

    value = Clamp(value or 0, 0, db.maxMargin or DEFAULT_MAX_MARGIN)

    if value <= 5 then
        return LerpColor(COLOR_DANGER, COLOR_CAUTION, value / 5)
    elseif value <= 15 then
        return LerpColor(COLOR_CAUTION, COLOR_SAFE, (value - 5) / 10)
    end

    return unpack(COLOR_SAFE)
end

local function ResetRowTextColor(row)
    row.text:SetTextColor(unpack(TEXT_LIGHT))
    row.text:SetAlpha(1)
end

local function SetAggroCirclesShown(row, shown)
    if row.aggroCircleLeft then row.aggroCircleLeft:SetShown(shown) end
    if row.aggroCircleRight then row.aggroCircleRight:SetShown(shown) end
end

-- Hides a row and forgets its measured/animated state.
local function HideRow(row)
    ResetSnapshot(row)
    SetAggroCirclesShown(row, false)
    row.currentBarValue = nil
    row.targetBarValue = nil
    row.currentR = nil
    row:Hide()
end

local function ApplyRowAlpha(row, unit, baseAlpha, allowFade)
    if allowFade and db.fadeNonTarget
        and not AsBool(UnitIsUnit(unit, "target"), false)
        and not AsBool(UnitIsUnit(unit, "mouseover"), false) then
        row:SetAlpha(baseAlpha * 0.55)
    else
        row:SetAlpha(baseAlpha)
    end
end

local function AnimateRowBar(row, frameDelta)
    if not row or not row:IsShown() or not row.bar then return end
    if row.pullFlashUntil and GetTime and GetTime() < row.pullFlashUntil then
        return
    end
    local target = row.targetBarValue
    if type(target) ~= "number" then return end

    if db and db.smoothBar == false then
        row.currentBarValue = target
        row.bar:SetValue(target)
        if row.targetR then
            row.currentR, row.currentG, row.currentB = row.targetR, row.targetG, row.targetB
            row.bar:SetStatusBarColor(row.targetR, row.targetG, row.targetB)
        end
        return
    end

    local dt = Clamp(frameDelta or 0.016, 0.001, 0.10)
    local current = row.currentBarValue
    if type(current) ~= "number" then
        row.currentBarValue = target
        row.bar:SetValue(target)
    else
        local diff = target - current
        local absDiff = math.abs(diff)
        if absDiff > 0.01 then
            local speed = math.max(3.2, absDiff * 3.6)
            local step = speed * dt
            if absDiff <= step then
                row.currentBarValue = target
            elseif diff > 0 then
                row.currentBarValue = current + step
            else
                row.currentBarValue = current - step
            end
            row.bar:SetValue(row.currentBarValue)
        elseif current ~= target then
            row.currentBarValue = target
            row.bar:SetValue(target)
        end
    end

    if row.targetR then
        if not row.currentR then
            row.currentR, row.currentG, row.currentB = row.targetR, row.targetG, row.targetB
        else
            local colorStep = Clamp(dt * 5.0, 0, 1)
            row.currentR = Lerp(row.currentR, row.targetR, colorStep)
            row.currentG = Lerp(row.currentG, row.targetG, colorStep)
            row.currentB = Lerp(row.currentB, row.targetB, colorStep)
        end
        row.bar:SetStatusBarColor(row.currentR, row.currentG, row.currentB)
    end
end

local function UpdateRow(row, unit)
    local plate = row:GetParent()
    if plate and not plate:IsForbidden() then
        row:SetFrameLevel(plate:GetFrameLevel() + 30)
        if row.textOverlay then
            row.textOverlay:SetFrameLevel(row:GetFrameLevel() + 5)
        end
    end

    if not db.enabled or not UnitIsHostileMob(unit) then
        HideRow(row)
        return
    end

    local threatKnown, threatActive, threatStatus = SafeThreatState(unit)
    local now = GetTime and GetTime() or 0
    local keepGroupAggro = (db.keepGroupAggro ~= false) and PlayerIsActiveAggroTargetInGroup(unit, threatStatus)
    local showPullGraphic = keepGroupAggro or ((db.aggroGraphic ~= false) and row.pullFlashUntil and (now < row.pullFlashUntil))

    if (threatKnown and threatActive) or keepGroupAggro then
        ResetSnapshot(row)
        if showPullGraphic then
            row:SetScale(db.scale or 1.0)
            row:SetAlpha(1.0)
            row.bar:SetMinMaxValues(0, db.maxMargin)
            row.bar:SetValue(db.maxMargin)
            row.currentBarValue = db.maxMargin
            row.targetBarValue = db.maxMargin
            local phase = math.floor((now * 8) % 2)
            if phase == 0 then
                row.bar:SetStatusBarColor(1.00, 0.08, 0.04)
                row.bg:SetColorTexture(0.55, 0.02, 0.01, 0.96)
                row.text:SetTextColor(1.00, 1.00, 1.00)
            else
                row.bar:SetStatusBarColor(0.75, 0.04, 0.02)
                row.bg:SetColorTexture(0.12, 0.01, 0.01, 0.92)
                row.text:SetTextColor(1.00, 0.35, 0.30)
            end
            row.text:SetText("AGGRO!")
            SetAggroCirclesShown(row, true)
            row:Show()
            return
        end
        if db.hideInCombatSelf ~= false then
            HideRow(row)
            return
        end
    end

    if (db.hideInCombatGroup ~= false and UnitInGroupCombat(unit))
        or (db.hideInCombatOther ~= false and UnitInOtherCombat(unit)) then
        HideRow(row)
        return
    end

    SetAggroCirclesShown(row, false)

    row:SetScale(db.scale or 1.0)

    local baseAlpha = Clamp((db and db.barAlpha) or 1.0, 0.25, 1.0)
    local radius, radiusUncertain, npcID, _, stealthModelActive = ComputePullRadius(unit)
    local low, high, haveDistance = MeasureRangeBracket(unit)

    row.bar:SetMinMaxValues(0, db.maxMargin)

    if not haveDistance then
        SetSnapshot(row, radius, radiusUncertain, npcID, stealthModelActive, false, nil, nil, nil, nil, nil, nil)
        row.targetBarValue = 0
        row.currentBarValue = 0
        row.bar:SetValue(0)
        row.targetR, row.targetG, row.targetB = unpack(COLOR_UNKNOWN)
        row.currentR, row.currentG, row.currentB = row.targetR, row.targetG, row.targetB
        row.bar:SetStatusBarColor(row.targetR, row.targetG, row.targetB)
        row.bg:SetColorTexture(unpack(ROW_BG_NEUTRAL))
        row.text:SetText(db.showText and FormatRadius(radius) or "")
        ResetRowTextColor(row)
        ApplyRowAlpha(row, unit, baseAlpha, true)
        row:Show()
        return
    end

    local value, lowMargin, highMargin, marginText = FormatMargin(low, high, radius)
    local state = MarginState(value, lowMargin, highMargin)
    SetSnapshot(row, radius, radiusUncertain, npcID, stealthModelActive, true, low, high, value, lowMargin, highMargin, state)

    if db.hideFarMobs and type(lowMargin) == "number" and lowMargin >= db.maxMargin then
        -- Keep the snapshot: stealth/target alerts may still read it.
        row.currentBarValue = nil
        row.targetBarValue = nil
        row.currentR = nil
        row:Hide()
        return
    end

    value = Clamp(value or 0, 0, db.maxMargin)
    local displayValue = (db.smoothBar ~= false) and value or QuantizeMargin(value)
    if db.invertBar then
        displayValue = Clamp(db.maxMargin - displayValue, 0, db.maxMargin)
    end

    local r, g, b = MarginColor(value, lowMargin, highMargin)
    row.targetBarValue = displayValue
    row.targetR, row.targetG, row.targetB = r, g, b

    if db.smoothBar == false or row.currentBarValue == nil or not row:IsShown() then
        row.currentBarValue = displayValue
        row.currentR, row.currentG, row.currentB = r, g, b
        row.bar:SetValue(displayValue)
        row.bar:SetStatusBarColor(r, g, b)
    end

    ResetRowTextColor(row)
    ApplyRowAlpha(row, unit, baseAlpha, state ~= "DANGER")

    local atZeroRange = (highMargin and highMargin <= 0) or (value <= 0)

    if db.showText then
        if atZeroRange then
            row.text:SetText(L.TEXT_ZERO_RANGE or "DANGER")
        else
            local prefix = radiusUncertain and "~" or ""
            local stateLabel = (state == "SAFE" and L.STATE_SAFE) or (state == "CAUTION" and L.STATE_CAUTION)
                or (L.TEXT_ZERO_RANGE or state)
            local statePrefix = db.statusText and (stateLabel .. "  ") or ""
            if db.compactText then
                row.text:SetText(statePrefix .. prefix .. marginText)
            else
                row.text:SetText(statePrefix .. prefix .. marginText .. "  " .. FormatRadius(radius))
            end
        end
    else
        row.text:SetText("")
    end

    if row.pullFlashUntil and GetTime and GetTime() < row.pullFlashUntil then
        local phase = math.floor((GetTime() * 10) % 2)
        if phase == 0 then
            row.bar:SetStatusBarColor(1.00, 0.05, 0.03)
            row.bg:SetColorTexture(0.45, 0.02, 0.01, 0.95)
        else
            row.bg:SetColorTexture(0.03, 0.03, 0.03, 0.90)
        end
    elseif atZeroRange then
        row.bg:SetColorTexture(0.42, 0.04, 0.02, 0.88)
    else
        row.bg:SetColorTexture(unpack(ROW_BG_NEUTRAL))
    end

    row:Show()
end

-------------------------------------------------------------------------------
-- Local target warning
-------------------------------------------------------------------------------

local lastWarningKey
local lastSoundKey

ResetProximityAlertState = function()
    lastWarningKey = nil
    lastSoundKey = nil
end

local function PlayAggroSound(tier, key, force)
    if not db then return end
    if not force then
        if not db.alertsEnabled or not db.soundEnabled then
            return
        end
        if key and key == lastSoundKey then
            return
        end
        lastSoundKey = key
    end

    if db.useNativeSounds and type(PlaySound) == "function" then
        local soundID = NATIVE_SOUND_SOFT
        if tier == "danger" then
            soundID = NATIVE_SOUND_DANGER
        elseif tier == "mid" then
            soundID = NATIVE_SOUND_MID
        end
        pcall(PlaySound, soundID, "Master")
        return
    end

    if type(PlaySoundFile) ~= "function" then
        return
    end

    local path = SOUND_SOFT
    if tier == "danger" then
        path = SOUND_DANGER
    elseif tier == "mid" then
        path = SOUND_MID
    end

    pcall(PlaySoundFile, path, "Master")
end

local STEALTH_NOTICE_REARM_MARGIN = 3
local STEALTH_NOTICE_GLOBAL_COOLDOWN = 0.80
local STEALTH_NOTICE_DISPLAY_TIME = 0.70
local stealthNoticeStates = {}
local stealthNoticeSeen = {}
local stealthNoticeLastAt = -100
local stealthNoticeFrame

local function CreateStealthNoticeFrame()
    if stealthNoticeFrame then return end
    stealthNoticeFrame = CreateFrame("Frame", "AggroMeterStealthNoticeFrame", UIParent)
    stealthNoticeFrame:SetSize(220, 150)
    stealthNoticeFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 135)
    stealthNoticeFrame:SetFrameStrata("HIGH")

    local glyph = stealthNoticeFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    glyph:SetPoint("CENTER")
    if STANDARD_TEXT_FONT and glyph.SetFont then
        pcall(glyph.SetFont, glyph, STANDARD_TEXT_FONT, 96, "THICKOUTLINE")
    end
    glyph:SetText("!")
    glyph:SetTextColor(1.00, 0.05, 0.03, 1.00)
    glyph:SetShadowColor(0, 0, 0, 1)
    glyph:SetShadowOffset(3, -3)
    stealthNoticeFrame.glyph = glyph
    stealthNoticeFrame:Hide()

    stealthNoticeFrame:SetScript("OnUpdate", function(self)
        if not self.hideAt then return end
        local now = GetTime and GetTime() or 0
        if now >= self.hideAt then
            self.hideAt = nil
            self:Hide()
            self:SetAlpha(1)
            return
        end
        local remaining = self.hideAt - now
        if remaining < 0.20 then
            self:SetAlpha(Clamp(remaining / 0.20, 0, 1))
        else
            self:SetAlpha(1)
        end
    end)
end

-- Forget per-mob tracking only. Used on every update while the notice is
-- inactive, so it must not allocate or hide a notice that is still fading
-- out (e.g. the "Test Stealth Cue" preview).
local function ClearStealthNoticeTracking()
    if next(stealthNoticeStates) ~= nil then
        wipe(stealthNoticeStates)
    end
end

ResetStealthNoticeState = function()
    ClearStealthNoticeTracking()
    if stealthNoticeFrame then
        stealthNoticeFrame.hideAt = nil
        stealthNoticeFrame:Hide()
        stealthNoticeFrame:SetAlpha(1)
    end
end

local function ShowStealthNotice(force)
    if not force and SafeUnitIsDead("player") then return end
    CreateStealthNoticeFrame()
    local now = GetTime and GetTime() or 0
    stealthNoticeFrame.hideAt = now + STEALTH_NOTICE_DISPLAY_TIME
    stealthNoticeFrame:SetAlpha(1)
    stealthNoticeFrame:Show()

    if (force or (db and db.alertsEnabled and db.soundEnabled)) and type(PlaySound) == "function" then
        pcall(PlaySound, NATIVE_SOUND_STEALTH, "Master")
    end
end

local function UpdateStealthPreDetectionNotice()
    if not db or not db.enabled or not db.alertsEnabled or not db.warningEnabled or not db.stealthNoticeEnabled then
        ClearStealthNoticeTracking()
        return
    end
    if SafeUnitIsDead("player") or not PlayerUsesStealthAggroModel() then
        ClearStealthNoticeTracking()
        return
    end

    local now = GetTime and GetTime() or 0
    local bestState, bestScore
    local seen = stealthNoticeSeen
    wipe(seen)

    for unit, row in pairs(activeRows) do
        if UnitExists(unit) and not SafeUnitIsDead(unit) and UnitIsHostileMob(unit) then
            local guid = UnitGUID(unit)
            if not IsSecret(guid) and type(guid) == "string" then
                seen[guid] = true
                local state = stealthNoticeStates[guid]
                if not state then
                    state = {}
                    stealthNoticeStates[guid] = state
                end

                local known, threatActive = SafeThreatState(unit)
                local snap = row and row.lastSnapshot
                local lowMargin = snap and snap.lowMargin
                local highMargin = snap and snap.highMargin
                local readable = snap and snap.valid and snap.haveDistance and type(lowMargin) == "number"

                if known and threatActive then
                    state.alerted = false
                elseif readable then
                    local insideStealthDetection = lowMargin < 0
                    local clearlyOutside = lowMargin > STEALTH_NOTICE_REARM_MARGIN

                    if insideStealthDetection and not state.alerted then
                        local score = highMargin or lowMargin
                        if not bestState or score < bestScore then
                            bestState, bestScore = state, score
                        end
                    elseif clearlyOutside then
                        state.alerted = false
                    end
                end
            end
        end
    end

    for guid in pairs(stealthNoticeStates) do
        if not seen[guid] then
            stealthNoticeStates[guid] = nil
        end
    end

    if bestState and (now - stealthNoticeLastAt) >= STEALTH_NOTICE_GLOBAL_COOLDOWN then
        bestState.alerted = true
        stealthNoticeLastAt = now
        ShowStealthNotice()
    end
end

local function TriggerProximityBanner(message, soundTier, soundKey, force)
    if not db then return end
    if not force then
        if not db.alertsEnabled then return end
        if SafeUnitIsDead("player") then return end
    end

    if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo and ChatTypeInfo["RAID_WARNING"] then
        pcall(RaidNotice_AddMessage, RaidWarningFrame, message, ChatTypeInfo["RAID_WARNING"])
    elseif UIErrorsFrame and UIErrorsFrame.AddMessage then
        pcall(UIErrorsFrame.AddMessage, UIErrorsFrame, message, 1, 0.18, 0.10, 1)
    end

    if soundTier then
        PlayAggroSound(soundTier, soundKey or message, force)
    end
end

-- Returns the snapshot measured this update by the target's own nameplate
-- row, so the target is not range-checked twice per update.
local function TargetPlateSnapshot()
    if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return nil end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, "target")
    if not ok or not plate then return nil end
    local row = plateRows[plate]
    if not row or not row.unit or activeRows[row.unit] ~= row then return nil end
    local snap = row.lastSnapshot
    -- An unknown-distance snapshot (e.g. the plate token is in item-range
    -- backoff) is a cache miss: let the caller measure the target directly.
    if snap and snap.valid and snap.haveDistance then return snap end
    return nil
end

local function GetTargetProximityAlert(unit)
    if not UnitIsHostileMob(unit) then return nil end

    local radius, low, high, haveDistance
    local snap = (unit == "target") and TargetPlateSnapshot()
    if snap then
        radius, low, high, haveDistance = snap.radius, snap.low, snap.high, snap.haveDistance
    else
        radius = ComputePullRadius(unit)
        low, high, haveDistance = MeasureRangeBracket(unit)
    end
    if not haveDistance or type(low) ~= "number" or type(high) ~= "number" or type(radius) ~= "number" then
        return nil
    end

    local lowMargin = low - radius
    local highMargin = high - radius

    if highMargin <= 0 then
        return (L.ALERT_AT_RANGE or "AGGRO ALERT - AT ESTIMATED RANGE"), "danger", "range"
    end

    if lowMargin > 5 then
        return nil
    end

    local useMeters = db and db.unitSystem == "meters"
    local mult = useMeters and 0.9144 or 1.0
    local unitLabel = useMeters and (L.UNIT_M or "M") or (L.UNIT_YD or "yd")
    local prefix = L.ALERT_PREFIX or "AGGRO ALERT"

    local lo = math.max(0, lowMargin)
    local hi = math.max(0, highMargin)
    local ceilLo = math.ceil(lo)
    local ceilHi = math.ceil(hi)
    local tier = "soft"
    if ceilHi <= 1 then
        tier = "danger"
    elseif ceilHi <= 3 then
        tier = "mid"
    end

    if ceilLo == ceilHi and ceilHi >= 1 and ceilHi <= 5 then
        return prefix .. " - " .. Round(ceilHi * mult) .. " " .. unitLabel, tier, tostring(ceilHi)
    end

    local shownLo = math.max(0, math.floor(lo))
    local shownHi = math.max(shownLo, math.ceil(hi))
    if shownHi <= 1 then
        tier = "danger"
    elseif shownHi <= 3 then
        tier = "mid"
    else
        tier = "soft"
    end
    local valLo = Round(shownLo * mult)
    local valHi = Round(shownHi * mult)
    if valLo == valHi then
        return prefix .. " - " .. valLo .. " " .. unitLabel, tier, shownLo .. "-" .. shownHi
    end
    return prefix .. " - " .. valLo .. "-" .. valHi .. " " .. unitLabel, tier, shownLo .. "-" .. shownHi
end

local function UpdateTargetProximityAlert()
    if not db or not db.enabled or not db.alertsEnabled or not db.warningEnabled then
        ResetProximityAlertState()
        return
    end

    if SafeUnitIsDead("player") then
        ResetProximityAlertState()
        return
    end

    local targetExists = UnitExists("target")
    if IsSecret(targetExists) or not targetExists then
        ResetProximityAlertState()
        return
    end

    local guid = UnitGUID("target")
    if IsSecret(guid) then guid = nil end

    if SafeUnitIsDead("target") then
        ResetProximityAlertState()
        return
    end

    local threatKnown, targetThreatActive = SafeThreatState("target")
    if threatKnown and targetThreatActive then
        ResetProximityAlertState()
        return
    end

    if db.hideInCombatGroup ~= false and UnitInGroupCombat("target") then
        ResetProximityAlertState()
        return
    end

    if db.hideInCombatOther ~= false and UnitInOtherCombat("target") then
        ResetProximityAlertState()
        return
    end

    local text, tier, bucket = GetTargetProximityAlert("target")
    if not text then
        ResetProximityAlertState()
        return
    end

    local key = tostring(guid or "target") .. "|" .. text
    if key ~= lastWarningKey then
        lastWarningKey = key
        TriggerProximityBanner(text, tier, tostring(guid or "target") .. "|" .. tostring(bucket or text))
    end
end

-------------------------------------------------------------------------------
-- Actual aggro transition detection
-------------------------------------------------------------------------------

local engagementStates = {}

local function TriggerActualAggroAlert(row, unit, guid)
    if row and GetTime and (db.aggroGraphic ~= false) then
        row.pullFlashUntil = GetTime() + 2.20
        UpdateRow(row, unit)
    end

    if db.alertsEnabled and db.pullAlertEnabled then
        local name = SafeUnitName(unit)
        local message = name and ("AGGRO! - " .. name) or "AGGRO!"
        TriggerProximityBanner(message, "danger", tostring(guid or unit) .. "|actual-aggro")
    end
end

local function UpdateEngagementState(unit, row)
    if SafeUnitIsDead(unit) then
        local deadGUID = UnitGUID(unit)
        if not IsSecret(deadGUID) and type(deadGUID) == "string" then
            engagementStates[deadGUID] = nil
        end
        return
    end

    if not UnitIsHostileMob(unit) then return end

    local guid = UnitGUID(unit)
    if IsSecret(guid) or type(guid) ~= "string" then return end

    local known, threatActive = SafeThreatState(unit)
    if not known then return end

    if row then
        row.engagementGUID = guid
    end

    local state = engagementStates[guid]
    if not state then
        state = {}
        engagementStates[guid] = state
    end

    if state.initialized and threatActive and not state.threatActive then
        TriggerActualAggroAlert(row, unit, guid)
    end

    state.initialized = true
    state.threatActive = threatActive
end

local function ClearUnitEngagementState(unit)
    local guid = UnitGUID(unit)
    if not IsSecret(guid) and type(guid) == "string" then
        engagementStates[guid] = nil
    end
end

local function OnPlateAdded(unit)
    visiblePlateUnits[unit] = true
    ClearItemRangeBackoff(unit)

    local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
    if not plate or plate:IsForbidden() then return end

    local row = plateRows[plate]
    if not row then
        row = CreatePlateRow(plate)
        plateRows[plate] = row
    end

    row:SetSize(db.width, db.height + 10)
    row:SetScale(db.scale or 1.0)
    row:ClearAllPoints()
    if db.barPosition == "above" then
        row:SetPoint("BOTTOM", PlateAnchor(plate), "TOP", 0, db.offsetY)
    else
        row:SetPoint("TOP", PlateAnchor(plate), "BOTTOM", 0, db.offsetY)
    end
    ApplyRowFont(row)
    row.unit = unit
    activeRows[unit] = row
    UpdateRow(row, unit)
end

local function ScanVisibleNameplates()
    if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
    local ok, plates = pcall(C_NamePlate.GetNamePlates)
    if not ok or type(plates) ~= "table" then return end
    for _, plate in ipairs(plates) do
        if plate and not plate:IsForbidden() then
            local unit = plate.namePlateUnitToken
            if type(unit) == "string" and UnitExists(unit) then
                OnPlateAdded(unit)
            end
        end
    end
end

local function OnPlateRemoved(unit)
    visiblePlateUnits[unit] = nil
    ClearItemRangeBackoff(unit)
    local row = activeRows[unit]
    if row and row.engagementGUID then
        engagementStates[row.engagementGUID] = nil
        row.engagementGUID = nil
    else
        ClearUnitEngagementState(unit)
    end
    if row then
        -- Nameplate frames are recycled between mobs: drop any animation or
        -- pull-flash state so it cannot show up on the next unit.
        row:Hide()
        row.unit = nil
        row.pullFlashUntil = nil
        row.currentBarValue = nil
        row.targetBarValue = nil
        row.currentR = nil
        ResetSnapshot(row)
        activeRows[unit] = nil
    end
end

RefreshAllPlates = function()
    for unit, row in pairs(activeRows) do
        row:Hide()
        row.unit = nil
        activeRows[unit] = nil
    end

    if next(visiblePlateUnits) == nil then
        ScanVisibleNameplates()
    else
        for unit in pairs(visiblePlateUnits) do
            OnPlateAdded(unit)
        end
    end

    if configFrame and configFrame:IsShown() and configFrame.UpdatePreview then
        configFrame:UpdatePreview()
    end
end

-------------------------------------------------------------------------------
-- Config Window (UI)
-------------------------------------------------------------------------------

local function GetSharedMedia()
    local stubType = type(LibStub)
    if stubType ~= "table" and stubType ~= "function" then return nil end
    local ok, media = pcall(LibStub, "LibSharedMedia-3.0", true)
    if ok and type(media) == "table" and type(media.List) == "function" and type(media.Fetch) == "function" then
        return media
    end
end

local CONFIG_WIDTH, CONFIG_HEIGHT = 440, 724
local HEADER_HEIGHT, PREVIEW_HEIGHT = 46, 92
local TITLE_FONT = MEDIA_PATH .. "Media\\Fonts\\Prototype.ttf"

-- Gold / slate palette shared with the website and README.
local COLOR_GOLD = { 0.95, 0.76, 0.19 }
local COLOR_TEXT = { 0.92, 0.93, 0.96 }
local COLOR_MUTED = { 0.62, 0.66, 0.72 }

local function SetCustomFont(fs, path, size, flags, fallbackObject)
    pcall(fs.SetFont, fs, path, size, flags or "")
    if not fs:GetFont() then
        fs:SetFontObject(fallbackObject)
    end
end

local function CreateFlatButton(parent, width, height)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(width or 120, height or 22)

    btn.border = btn:CreateTexture(nil, "BACKGROUND")
    btn.border:SetAllPoints(btn)
    btn.border:SetColorTexture(0.30, 0.33, 0.40, 1.0)

    btn.bg = btn:CreateTexture(nil, "BORDER")
    btn.bg:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1)
    btn.bg:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
    btn.bg:SetColorTexture(0.13, 0.15, 0.20, 1.0)

    local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("LEFT", btn, "LEFT", 6, 0)
    fs:SetPoint("RIGHT", btn, "RIGHT", -6, 0)
    fs:SetWordWrap(false)
    btn:SetFontString(fs)
    btn:SetPushedTextOffset(1, -1)

    btn:SetScript("OnEnter", function(self)
        self.border:SetColorTexture(COLOR_GOLD[1], COLOR_GOLD[2], COLOR_GOLD[3], 1.0)
        local label = self:GetFontString()
        if label then label:SetTextColor(COLOR_GOLD[1], COLOR_GOLD[2], COLOR_GOLD[3]) end
    end)
    btn:SetScript("OnLeave", function(self)
        self.border:SetColorTexture(0.30, 0.33, 0.40, 1.0)
        local label = self:GetFontString()
        if label then label:SetTextColor(COLOR_TEXT[1], COLOR_TEXT[2], COLOR_TEXT[3]) end
    end)
    return btn
end

local function CreateConfigFrame()
    if configFrame then return configFrame end

    local f = CreateFrame("Frame", "AggroMeterConfigFrame", UIParent)
    f:SetSize(CONFIG_WIDTH, CONFIG_HEIGHT)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetClampedToScreen(true)
    f:Hide()

    tinsert(UISpecialFrames, "AggroMeterConfigFrame")

    -- Window chrome: slate body, darker header, gold rule under the header.
    f.border = f:CreateTexture(nil, "BACKGROUND")
    f.border:SetAllPoints(f)
    f.border:SetColorTexture(0.24, 0.26, 0.32, 1.0)

    f.bg = f:CreateTexture(nil, "BORDER")
    f.bg:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    f.bg:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
    f.bg:SetColorTexture(0.075, 0.085, 0.11, 0.97)

    f.headerBg = f:CreateTexture(nil, "ARTWORK")
    f.headerBg:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    f.headerBg:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
    f.headerBg:SetHeight(HEADER_HEIGHT - 1)
    f.headerBg:SetColorTexture(0.045, 0.05, 0.065, 1.0)

    f.headerLine = f:CreateTexture(nil, "ARTWORK")
    f.headerLine:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -HEADER_HEIGHT)
    f.headerLine:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -HEADER_HEIGHT)
    f.headerLine:SetHeight(1)
    f.headerLine:SetColorTexture(0.79, 0.59, 0.10, 1.0)

    local icon = f:CreateTexture(nil, "OVERLAY")
    icon:SetSize(32, 32)
    icon:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -7)
    icon:SetTexture(ADDON_ICON)

    local titleText = f:CreateFontString(nil, "OVERLAY")
    SetCustomFont(titleText, TITLE_FONT, 18, "", "GameFontNormalLarge")
    titleText:SetPoint("LEFT", icon, "RIGHT", 9, 0)
    titleText:SetTextColor(COLOR_GOLD[1], COLOR_GOLD[2], COLOR_GOLD[3])
    titleText:SetShadowColor(0, 0, 0, 1)
    titleText:SetShadowOffset(1, -1)
    titleText:SetText("AggroMeter")

    local versionText = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    versionText:SetPoint("BOTTOMLEFT", titleText, "BOTTOMRIGHT", 7, 1)
    versionText:SetText("v" .. tostring(ADDON_VERSION))

    local closeX = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeX:SetPoint("TOPRIGHT", f, "TOPRIGHT", -3, -7)

    local function AttachTooltip(widget, getTitleFn, getDescFn, getExtraFn)
        widget:HookScript("OnEnter", function(self)
            if not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if getTitleFn then
                GameTooltip:AddLine(getTitleFn(), 1.00, 0.82, 0.00)
            end
            if getDescFn then
                local desc = getDescFn()
                if desc and desc ~= "" then
                    GameTooltip:AddLine(desc, 0.90, 0.94, 1.00, true)
                end
            end
            if getExtraFn then
                GameTooltip:AddLine(getExtraFn(), 0.55, 0.60, 0.68, true)
            end
            GameTooltip:Show()
        end)
        widget:HookScript("OnLeave", function()
            if GameTooltip then GameTooltip:Hide() end
        end)
    end

    -- Master switch in the header, visible on every tab.
    local master = CreateFrame("Button", nil, f)
    master:SetSize(40, 20)
    master:SetPoint("RIGHT", closeX, "LEFT", -6, 0)
    master.track = master:CreateTexture(nil, "BACKGROUND")
    master.track:SetAllPoints(master)
    master.knob = master:CreateTexture(nil, "ARTWORK")
    master.knob:SetSize(16, 16)
    master.knob:SetColorTexture(0.95, 0.96, 0.98, 1.0)
    master.label = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    master.label:SetPoint("RIGHT", master, "LEFT", -7, 0)
    master:SetHitRectInsets(-80, 0, -4, -4)

    local function UpdateMaster()
        local on = db and db.enabled
        master.knob:ClearAllPoints()
        if on then
            master.track:SetColorTexture(0.25, 0.70, 0.40, 1.0)
            master.knob:SetPoint("RIGHT", master, "RIGHT", -2, 0)
            master.label:SetText(L.MASTER_ON)
            master.label:SetTextColor(0.45, 0.90, 0.55)
        else
            master.track:SetColorTexture(0.28, 0.30, 0.36, 1.0)
            master.knob:SetPoint("LEFT", master, "LEFT", 2, 0)
            master.label:SetText(L.MASTER_OFF)
            master.label:SetTextColor(0.90, 0.45, 0.42)
        end
    end
    AttachTooltip(master, function() return db and db.enabled and L.MASTER_ON or L.MASTER_OFF end,
        function() return L.DESC_ENABLED end)

    -- Fixed live preview strip under the header (shared by all tabs).
    local previewArea = CreateFrame("Frame", nil, f)
    previewArea:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -(HEADER_HEIGHT + 1))
    previewArea:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -(HEADER_HEIGHT + 1))
    previewArea:SetHeight(PREVIEW_HEIGHT)
    previewArea.bg = previewArea:CreateTexture(nil, "BACKGROUND")
    previewArea.bg:SetAllPoints(previewArea)
    previewArea.bg:SetColorTexture(0.035, 0.045, 0.065, 1.0)
    previewArea.line = previewArea:CreateTexture(nil, "ARTWORK")
    previewArea.line:SetPoint("BOTTOMLEFT", previewArea, "BOTTOMLEFT", 0, 0)
    previewArea.line:SetPoint("BOTTOMRIGHT", previewArea, "BOTTOMRIGHT", 0, 0)
    previewArea.line:SetHeight(1)
    previewArea.line:SetColorTexture(0.22, 0.24, 0.30, 1.0)

    local previewTitle = previewArea:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    previewTitle:SetPoint("TOPLEFT", previewArea, "TOPLEFT", 12, -7)

    local previewHint = previewArea:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    previewHint:SetPoint("TOPRIGHT", previewArea, "TOPRIGHT", -12, -7)

    -- Change badge: tells the player which setting just moved and its value.
    local badge = CreateFrame("Frame", nil, previewArea)
    badge:SetHeight(16)
    badge:SetPoint("BOTTOM", previewArea, "BOTTOM", 0, 5)
    badge:SetFrameLevel(previewArea:GetFrameLevel() + 20)
    badge.bg = badge:CreateTexture(nil, "BACKGROUND")
    badge.bg:SetAllPoints(badge)
    badge.bg:SetColorTexture(COLOR_GOLD[1], COLOR_GOLD[2], COLOR_GOLD[3], 0.95)
    badge.text = badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    badge.text:SetPoint("CENTER", badge, "CENTER", 0, 0)
    badge.text:SetTextColor(0.08, 0.07, 0.03)
    badge.text:SetShadowOffset(0, 0)
    badge:Hide()

    local highlightEdges = {}
    local badgeTimer = 0
    local BADGE_SECONDS = 1.6

    local function SetHighlight(shown)
        for _, edge in ipairs(highlightEdges) do
            edge:SetShown(shown)
        end
    end

    badge:SetScript("OnUpdate", function(self, elapsed)
        badgeTimer = badgeTimer - elapsed
        if badgeTimer <= 0 then
            self:Hide()
            SetHighlight(false)
        elseif badgeTimer < 0.4 then
            self:SetAlpha(badgeTimer / 0.4)
        end
    end)

    local function NotifyChange(text)
        if not text or text == "" then return end
        badge.text:SetText(text)
        badge:SetWidth(badge.text:GetStringWidth() + 16)
        badge:SetAlpha(1)
        badgeTimer = BADGE_SECONDS
        badge:Show()
        SetHighlight(true)
    end

    -- Tabs (1=General, 2=Bar, 3=Alerts, 4=Visibility)
    local TAB_COUNT = 4
    local TABS_TOP = HEADER_HEIGHT + 1 + PREVIEW_HEIGHT
    local pagesContainer = CreateFrame("Frame", nil, f)
    pagesContainer:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -(TABS_TOP + 34))
    pagesContainer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 44)

    local pages = {}
    local tabBtns = {}
    local activeTab = 2
    local tabLabelFns = {
        function() return L.TAB_GENERAL end,
        function() return L.TAB_BAR end,
        function() return L.TAB_ALERTS end,
        function() return L.TAB_VISIBILITY end,
    }
    local tabWidth = math.floor((CONFIG_WIDTH - 2) / TAB_COUNT)

    for i = 1, TAB_COUNT do
        local page = CreateFrame("Frame", nil, pagesContainer)
        page:SetAllPoints(pagesContainer)
        page:Hide()
        pages[i] = page

        local btn = CreateFrame("Button", nil, f)
        btn:SetSize(tabWidth, 28)
        btn:SetPoint("TOPLEFT", f, "TOPLEFT", 1 + (i - 1) * tabWidth, -TABS_TOP)

        btn.bg = btn:CreateTexture(nil, "BACKGROUND")
        btn.bg:SetAllPoints(btn)

        btn.bottomLine = btn:CreateTexture(nil, "ARTWORK")
        btn.bottomLine:SetHeight(2)
        btn.bottomLine:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 0)
        btn.bottomLine:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 0, 0)

        btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        btn.label:SetPoint("CENTER", btn, "CENTER", 0, 1)

        tabBtns[i] = btn
    end

    local sectionHeaders = {}
    local function CreateSectionCard(parent, getHeaderFn, yTop, height)
        local card = CreateFrame("Frame", nil, parent)
        card:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, yTop)
        card:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, yTop)
        card:SetHeight(height)

        card.border = card:CreateTexture(nil, "BACKGROUND")
        card.border:SetAllPoints(card)
        card.border:SetColorTexture(0.22, 0.24, 0.30, 0.90)

        card.bg = card:CreateTexture(nil, "BORDER")
        card.bg:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
        card.bg:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -1, 1)
        card.bg:SetColorTexture(0.05, 0.06, 0.08, 0.85)

        local header = card:CreateFontString(nil, "OVERLAY")
        SetCustomFont(header, TITLE_FONT, 13, "", "GameFontNormal")
        header:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -8)
        header:SetPoint("RIGHT", card, "RIGHT", -10, 0)
        header:SetJustifyH("LEFT")
        header:SetWordWrap(false)
        header:SetTextColor(COLOR_GOLD[1], COLOR_GOLD[2], COLOR_GOLD[3])
        header.getHeaderFn = getHeaderFn
        header:SetText(getHeaderFn())
        sectionHeaders[#sectionHeaders + 1] = header

        return card
    end

    -- A row label on the left of a card, used next to segmented controls.
    local rowLabels = {}
    local function CreateRowLabel(parent, getTextFn, yOffset)
        local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        fs:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, yOffset - 4)
        fs:SetTextColor(COLOR_TEXT[1], COLOR_TEXT[2], COLOR_TEXT[3])
        fs.getTextFn = getTextFn
        fs:SetText(getTextFn())
        rowLabels[#rowLabels + 1] = fs
        return fs
    end

    local function CreateHint(parent, getTextFn, yOffset)
        local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        fs:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, yOffset)
        fs:SetPoint("RIGHT", parent, "RIGHT", -12, 0)
        fs:SetJustifyH("LEFT")
        fs.getTextFn = getTextFn
        fs:SetText(getTextFn())
        rowLabels[#rowLabels + 1] = fs
        return fs
    end

    local UpdatePreview = function() end
    local RefreshControls = function() end

    local sliders = {}
    -- opts: label, desc, min, max, step, key, fmt (string or function)
    local function CreateSlider(parent, name, xOffset, yOffset, opts)
        local slider = CreateFrame("Slider", "AggroMeterSlider_" .. name, parent, "OptionsSliderTemplate")
        slider:SetPoint("TOPLEFT", parent, "TOPLEFT", xOffset, yOffset)
        slider:SetWidth(176)
        slider:SetMinMaxValues(opts.min, opts.max)
        slider:SetValueStep(opts.step)
        slider:SetObeyStepOnDrag(true)

        local lowText  = _G[slider:GetName() .. "Low"]
        local highText = _G[slider:GetName() .. "High"]
        local text     = _G[slider:GetName() .. "Text"]
        if lowText then lowText:Hide() end
        if highText then highText:Hide() end
        if text then
            text:SetFontObject("GameFontHighlightSmall")
            text:SetTextColor(COLOR_TEXT[1], COLOR_TEXT[2], COLOR_TEXT[3])
        end

        local function FormatValue(val)
            if type(opts.fmt) == "function" then
                return opts.fmt(val)
            end
            return string.format(opts.fmt or "%d", val)
        end

        local function Normalize(value)
            if opts.step >= 1 then
                return Round(value)
            end
            return math.floor(value * 100 + 0.5) / 100
        end

        local function UpdateLabel(val)
            if text then
                text:SetText(opts.label() .. ": |cfff2c230" .. FormatValue(val) .. "|r")
            end
        end

        slider:SetScript("OnValueChanged", function(self, value)
            if self.suppress then return end
            value = Normalize(value)
            UpdateLabel(value)
            db[opts.key] = value
            UpdatePreview()
            RefreshAllPlates()
            NotifyChange(opts.label() .. ": " .. FormatValue(value))
        end)

        slider:EnableMouseWheel(true)
        slider:SetScript("OnMouseWheel", function(self, delta)
            local lo, hi = self:GetMinMaxValues()
            self:SetValue(Clamp(Normalize(self:GetValue() + delta * opts.step), lo, hi))
        end)

        slider:HookScript("OnMouseUp", function(self, button)
            if button == "RightButton" and defaults[opts.key] ~= nil then
                self:SetValue(defaults[opts.key])
            end
        end)

        slider.Refresh = function(self)
            self.suppress = true
            local val = db[opts.key]
            if val == nil then val = defaults[opts.key] end
            self:SetValue(val)
            UpdateLabel(Normalize(val))
            self.suppress = nil
        end

        AttachTooltip(slider, opts.label, opts.desc, function() return L.TIP_SLIDER end)
        sliders[#sliders + 1] = slider
        return slider
    end

    -- Segmented control: one button per option, the active one filled in gold.
    local segments = {}
    -- opts: options = { { value = x, label = fn }, ... }, get, set, notifyLabel (fn), desc (fn), width
    local function CreateSegmented(parent, yOffset, opts)
        local seg = CreateFrame("Frame", nil, parent)
        local count = #opts.options
        local btnWidth = opts.width or 62
        seg:SetSize(count * btnWidth + (count + 1), 22)
        seg:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -12, yOffset)

        seg.border = seg:CreateTexture(nil, "BACKGROUND")
        seg.border:SetAllPoints(seg)
        seg.border:SetColorTexture(0.30, 0.33, 0.40, 1.0)

        seg.buttons = {}
        for i, option in ipairs(opts.options) do
            local b = CreateFrame("Button", nil, seg)
            b:SetSize(btnWidth, 20)
            b:SetPoint("TOPLEFT", seg, "TOPLEFT", 1 + (i - 1) * (btnWidth + 1), -1)
            b.bg = b:CreateTexture(nil, "BORDER")
            b.bg:SetAllPoints(b)
            b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            b.label:SetPoint("LEFT", b, "LEFT", 2, 0)
            b.label:SetPoint("RIGHT", b, "RIGHT", -2, 0)
            b.label:SetWordWrap(false)
            b.option = option
            b:SetScript("OnClick", function(self)
                opts.set(self.option.value)
                RefreshControls()
                UpdatePreview()
                RefreshAllPlates()
                if opts.notifyLabel then
                    NotifyChange(opts.notifyLabel() .. ": " .. self.option.label())
                end
            end)
            b:SetScript("OnEnter", function(self)
                if opts.get() ~= self.option.value then
                    self.bg:SetColorTexture(0.20, 0.23, 0.30, 1.0)
                end
            end)
            b:SetScript("OnLeave", function() seg:Refresh() end)
            if opts.desc then
                AttachTooltip(b, opts.notifyLabel, opts.desc)
            end
            seg.buttons[i] = b
        end

        seg.Refresh = function(self)
            local current = opts.get()
            for _, b in ipairs(self.buttons) do
                b.label:SetText(b.option.label())
                if b.option.value == current then
                    b.bg:SetColorTexture(COLOR_GOLD[1], COLOR_GOLD[2], COLOR_GOLD[3], 1.0)
                    b.label:SetTextColor(0.08, 0.07, 0.03)
                    b.label:SetShadowOffset(0, 0)
                else
                    b.bg:SetColorTexture(0.10, 0.11, 0.15, 1.0)
                    b.label:SetTextColor(COLOR_MUTED[1], COLOR_MUTED[2], COLOR_MUTED[3])
                    b.label:SetShadowOffset(1, -1)
                end
            end
        end

        segments[#segments + 1] = seg
        return seg
    end

    local fontMenu = CreateFrame("Frame", "AggroMeterFontMenu", f)
    fontMenu:SetWidth(520)
    fontMenu:SetFrameStrata("TOOLTIP")
    fontMenu:SetFrameLevel(f:GetFrameLevel() + 30)
    fontMenu:EnableMouse(true)
    fontMenu:SetClampedToScreen(true)
    fontMenu:Hide()

    fontMenu.border = fontMenu:CreateTexture(nil, "BACKGROUND")
    fontMenu.border:SetAllPoints(fontMenu)
    fontMenu.border:SetColorTexture(0.35, 0.35, 0.40, 0.98)

    fontMenu.bg = fontMenu:CreateTexture(nil, "BORDER")
    fontMenu.bg:SetPoint("TOPLEFT", fontMenu, "TOPLEFT", 1, -1)
    fontMenu.bg:SetPoint("BOTTOMRIGHT", fontMenu, "BOTTOMRIGHT", -1, 1)
    fontMenu.bg:SetColorTexture(0.06, 0.06, 0.08, 0.98)

    local texMenu = CreateFrame("Frame", "AggroMeterTextureMenu", f)
    texMenu:SetWidth(520)
    texMenu:SetFrameStrata("TOOLTIP")
    texMenu:SetFrameLevel(f:GetFrameLevel() + 30)
    texMenu:EnableMouse(true)
    texMenu:SetClampedToScreen(true)
    texMenu:Hide()

    texMenu.border = texMenu:CreateTexture(nil, "BACKGROUND")
    texMenu.border:SetAllPoints(texMenu)
    texMenu.border:SetColorTexture(0.35, 0.35, 0.40, 0.98)

    texMenu.bg = texMenu:CreateTexture(nil, "BORDER")
    texMenu.bg:SetPoint("TOPLEFT", texMenu, "TOPLEFT", 1, -1)
    texMenu.bg:SetPoint("BOTTOMRIGHT", texMenu, "BOTTOMRIGHT", -1, 1)
    texMenu.bg:SetColorTexture(0.06, 0.06, 0.08, 0.98)

    local UpdateFontSelectBtn = function() end
    local UpdateTextureSelectBtn = function() end

    local checkboxes = {}
    -- opts: label, desc, get, set, parent (fn: dependency; disabled when false), indent
    local function CreateCheck(card, name, xOffset, yOffset, opts)
        local cb = CreateFrame("CheckButton", "AggroMeterCheck_" .. name, card, "UICheckButtonTemplate")
        cb:SetPoint("TOPLEFT", card, "TOPLEFT", xOffset + (opts.parent and 18 or 0), yOffset)
        cb:SetSize(22, 22)

        local cbText = _G[cb:GetName() .. "Text"]
        if cbText then
            cbText:SetFontObject("GameFontHighlight")
            cbText:SetTextColor(COLOR_TEXT[1], COLOR_TEXT[2], COLOR_TEXT[3])
            cbText:SetWordWrap(false)
        end
        cb.labelFn = opts.label
        cb.parentFn = opts.parent

        cb:SetHitRectInsets(0, -(opts.width or 300), 0, 0)
        cb:SetScript("OnClick", function(self)
            local checked = self:GetChecked() and true or false
            opts.set(checked)
            UpdateFontSelectBtn()
            RefreshControls()
            UpdatePreview()
            RefreshAllPlates()
            NotifyChange(opts.label() .. ": " .. (checked and L.VAL_ON or L.VAL_OFF))
        end)

        cb:HookScript("OnEnter", function(self)
            local lbl = _G[self:GetName() .. "Text"]
            if lbl and self:IsEnabled() then lbl:SetTextColor(COLOR_GOLD[1], COLOR_GOLD[2], COLOR_GOLD[3]) end
        end)
        cb:HookScript("OnLeave", function(self)
            self:RefreshState()
        end)
        AttachTooltip(cb, opts.label, opts.desc)

        cb.RefreshState = function(self)
            local lbl = _G[self:GetName() .. "Text"]
            local enabled = not self.parentFn or self.parentFn()
            if enabled then
                self:Enable()
                if lbl then lbl:SetTextColor(COLOR_TEXT[1], COLOR_TEXT[2], COLOR_TEXT[3]) end
            else
                self:Disable()
                if lbl then lbl:SetTextColor(0.42, 0.44, 0.48) end
            end
        end

        cb.Refresh = function(self)
            self:SetChecked(opts.get() and true or false)
            local lbl = _G[self:GetName() .. "Text"]
            if lbl then lbl:SetText(opts.label()) end
            self:RefreshState()
        end
        checkboxes[#checkboxes + 1] = cb
        return cb
    end

    -- =========================================================================
    -- LIVE PREVIEW (fixed above the tabs)
    -- =========================================================================
    do
        local previewBtn = CreateFrame("Button", nil, previewArea)
        previewBtn:SetPoint("TOPLEFT", previewArea, "TOPLEFT", 8, -20)
        previewBtn:SetPoint("BOTTOMRIGHT", previewArea, "BOTTOMRIGHT", -8, 22)
        if previewBtn.SetClipsChildren then
            previewBtn:SetClipsChildren(true)
        end

        -- Everything in the stage is drawn 1.35x so size changes are easy to see.
        local stage = CreateFrame("Frame", nil, previewBtn)
        stage:SetScale(1.35)
        stage:SetSize(300, 40)
        stage:SetPoint("CENTER", previewBtn, "CENTER", 0, 0)

        local previewPlate = CreateFrame("Frame", nil, stage)
        previewPlate:SetSize(116, 13)

        previewPlate.border = previewPlate:CreateTexture(nil, "BACKGROUND")
        previewPlate.border:SetAllPoints(previewPlate)
        previewPlate.border:SetColorTexture(0, 0, 0, 0.95)

        previewPlate.hp = previewPlate:CreateTexture(nil, "ARTWORK")
        previewPlate.hp:SetPoint("TOPLEFT", previewPlate, "TOPLEFT", 1, -1)
        previewPlate.hp:SetPoint("BOTTOMRIGHT", previewPlate, "BOTTOMRIGHT", -1, 1)
        previewPlate.hp:SetTexture(DEFAULT_BAR_TEXTURE)
        previewPlate.hp:SetVertexColor(0.76, 0.14, 0.12, 0.95)

        previewPlate.name = previewPlate:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        previewPlate.name:SetPoint("CENTER", previewPlate, "CENTER", 0, 0)
        previewPlate.name:SetTextColor(1.0, 0.92, 0.90)

        local pRow = CreateFrame("Frame", nil, stage)
        pRow.bg = pRow:CreateTexture(nil, "BACKGROUND")
        pRow.bg:SetPoint("TOPLEFT", pRow, "TOPLEFT", 0, -1)
        pRow.bg:SetPoint("BOTTOMRIGHT", pRow, "BOTTOMRIGHT", 0, 1)
        pRow.bg:SetColorTexture(0.03, 0.03, 0.03, 0.78)

        pRow.bar = CreateFrame("StatusBar", nil, pRow)
        pRow.bar:SetPoint("TOPLEFT", pRow, "TOPLEFT", 1, -2)
        pRow.bar:SetPoint("BOTTOMRIGHT", pRow, "BOTTOMRIGHT", -1, 2)
        pRow.bar:SetMinMaxValues(0, DEFAULT_MAX_MARGIN)

        pRow.textOverlay = CreateFrame("Frame", nil, pRow)
        pRow.textOverlay:SetAllPoints(pRow)
        pRow.textOverlay:SetFrameLevel(pRow.bar:GetFrameLevel() + 5)

        pRow.text = pRow.textOverlay:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        pRow.text:SetPoint("CENTER", pRow.textOverlay, "CENTER", 0, 0)
        pRow.text:SetJustifyH("CENTER")

        pRow.aggroCircleLeft = pRow.textOverlay:CreateTexture(nil, "OVERLAY")
        pRow.aggroCircleLeft:SetTexture("Interface\\COMMON\\Indicator-Red")
        pRow.aggroCircleLeft:SetSize(14, 14)
        pRow.aggroCircleLeft:SetPoint("LEFT", pRow.bar, "LEFT", 3, 0)

        pRow.aggroCircleRight = pRow.textOverlay:CreateTexture(nil, "OVERLAY")
        pRow.aggroCircleRight:SetTexture("Interface\\COMMON\\Indicator-Red")
        pRow.aggroCircleRight:SetSize(14, 14)
        pRow.aggroCircleRight:SetPoint("RIGHT", pRow.bar, "RIGHT", -3, 0)

        -- Dashed-looking gold frame around the bar while the change badge is up.
        local edgeSpecs = {
            { "TOPLEFT", "TOPRIGHT", 0, 1 },
            { "BOTTOMLEFT", "BOTTOMRIGHT", 0, -1 },
            { "TOPLEFT", "BOTTOMLEFT", -1, 0 },
            { "TOPRIGHT", "BOTTOMRIGHT", 1, 0 },
        }
        for i, spec in ipairs(edgeSpecs) do
            local edge = pRow.textOverlay:CreateTexture(nil, "OVERLAY")
            edge:SetColorTexture(COLOR_GOLD[1], COLOR_GOLD[2], COLOR_GOLD[3], 1.0)
            edge:SetPoint(spec[1], pRow, spec[1], spec[3] * 2, spec[4] * 2)
            edge:SetPoint(spec[2], pRow, spec[2], spec[3] * 2, spec[4] * 2)
            if i <= 2 then edge:SetHeight(1) else edge:SetWidth(1) end
            edge:Hide()
            highlightEdges[#highlightEdges + 1] = edge
        end

        local previewState = 1 -- 1=SAFE, 2=CAUTION, 3=DANGER, 4=AGGRO!

        UpdatePreview = function()
            if not db then return end
            previewTitle:SetText(L.SEC_PREVIEW)
            previewPlate.name:SetText(L.MOB_SAMPLE)
            if db.enabled then
                previewHint:SetText(L.PREVIEW_HINT)
                previewHint:SetTextColor(COLOR_MUTED[1], COLOR_MUTED[2], COLOR_MUTED[3])
            else
                previewHint:SetText(L.PREVIEW_DISABLED)
                previewHint:SetTextColor(0.95, 0.45, 0.42)
            end

            local w = Clamp(db.width or DEFAULT_WIDTH, 80, 220)
            local h = Clamp(db.height or DEFAULT_HEIGHT, 4, 20)
            local sc = Clamp(db.scale or 1.0, 0.75, 1.15)
            local alpha = Clamp(db.barAlpha or 1.0, 0.25, 1.0)
            local offset = Clamp(db.offsetY or -5, -10, 10)

            previewPlate:ClearAllPoints()
            pRow:ClearAllPoints()
            if db.barPosition == "above" then
                previewPlate:SetPoint("BOTTOM", stage, "BOTTOM", 0, 2)
                pRow:SetPoint("BOTTOM", previewPlate, "TOP", 0, math.max(1, offset))
            else
                previewPlate:SetPoint("TOP", stage, "TOP", 0, -2)
                pRow:SetPoint("TOP", previewPlate, "BOTTOM", 0, math.min(-1, offset))
            end

            pRow:SetSize(w, h + 10)
            pRow:SetScale(sc)
            ApplyRowFont(pRow)

            local useMeters = db.unitSystem == "meters"
            local unitStr = useMeters and (L.UNIT_M or "M") or (L.UNIT_YD or "yd")
            local rangeVal = useMeters and 18 or 20
            local rangeText = (L.LABEL_RANGE or "Range") .. " " .. rangeVal .. " " .. unitStr

            if previewState == 4 then
                pRow:SetAlpha(1.0)
                pRow.bar:SetValue(DEFAULT_MAX_MARGIN)
                pRow.bar:SetStatusBarColor(1.00, 0.08, 0.04)
                pRow.bg:SetColorTexture(0.55, 0.02, 0.01, 0.96)
                pRow.text:SetTextColor(1.00, 1.00, 1.00)
                pRow.text:SetText("AGGRO!")
                pRow.aggroCircleLeft:Show()
                pRow.aggroCircleRight:Show()
                return
            end

            pRow.aggroCircleLeft:Hide()
            pRow.aggroCircleRight:Hide()
            pRow:SetAlpha(alpha)
            pRow.text:SetTextColor(1.00, 1.00, 1.00)

            local rawMargin, lowM, highM, stateName
            if previewState == 1 then
                rawMargin, lowM, highM, stateName = 15, 14, 16, L.STATE_SAFE
                pRow.bg:SetColorTexture(0.03, 0.03, 0.03, 0.78)
            elseif previewState == 2 then
                rawMargin, lowM, highM, stateName = 5, 4, 6, L.STATE_CAUTION
                pRow.bg:SetColorTexture(0.03, 0.03, 0.03, 0.78)
            else
                rawMargin, lowM, highM, stateName = 0, -1, 0, L.TEXT_ZERO_RANGE
                pRow.bg:SetColorTexture(0.42, 0.04, 0.02, 0.88)
            end

            local fillVal = db.invertBar and (DEFAULT_MAX_MARGIN - rawMargin) or rawMargin
            pRow.bar:SetValue(Clamp(fillVal, 0, DEFAULT_MAX_MARGIN))
            local r, g, b = MarginColor(rawMargin, lowM, highM)
            pRow.bar:SetStatusBarColor(r, g, b)

            if not db.showText then
                pRow.text:SetText("")
            elseif previewState == 3 then
                pRow.text:SetText(L.TEXT_ZERO_RANGE or "DANGER")
            else
                local shownVal = useMeters and Round(rawMargin * 0.9144) or rawMargin
                local statePrefix = db.statusText and (stateName .. "  ") or ""
                if db.compactText then
                    pRow.text:SetText(statePrefix .. shownVal .. " " .. unitStr)
                else
                    pRow.text:SetText(statePrefix .. shownVal .. " " .. unitStr .. "  " .. rangeText)
                end
            end
        end

        previewBtn:SetScript("OnClick", function()
            previewState = (previewState % 4) + 1
            UpdatePreview()
        end)
    end

    -- =========================================================================
    -- TAB 1: GENERAL (units, language, access buttons, update rate)
    -- =========================================================================
    do
        local cardPrefs = CreateSectionCard(pages[1], function() return L.SEC_PREFS end, -2, 104)
        CreateRowLabel(cardPrefs, function() return L.LABEL_UNIT end, -32)
        CreateSegmented(cardPrefs, -32, {
            width = 44,
            options = {
                { value = "yards",  label = function() return "yd" end },
                { value = "meters", label = function() return "m" end },
            },
            get = function() return db.unitSystem == "meters" and "meters" or "yards" end,
            set = function(v) db.unitSystem = v end,
            notifyLabel = function() return L.LABEL_UNIT end,
            desc = function() return L.DESC_BTN_UNIT end,
        })
        CreateRowLabel(cardPrefs, function() return L.LABEL_LANG end, -60)
        CreateSegmented(cardPrefs, -60, {
            width = 40,
            options = {
                { value = "auto", label = function() return L.LANG_AUTO end },
                { value = "en",   label = function() return "EN" end },
                { value = "pt",   label = function() return "PT" end },
                { value = "es",   label = function() return "ES" end },
                { value = "fr",   label = function() return "FR" end },
            },
            get = function() return db.language or "auto" end,
            set = function(v)
                db.language = v
                ApplyLanguage()
                f:Refresh()
            end,
            notifyLabel = function() return L.LABEL_LANG end,
            desc = function() return L.DESC_BTN_LANG end,
        })
        CreateHint(cardPrefs, function() return L.HINT_LANG_AUTO end, -86)

        local cardAccess = CreateSectionCard(pages[1], function() return L.SEC_ACCESS end, -112, 84)
        CreateCheck(cardAccess, "ShowMinimapBtn", 10, -30, {
            label = function() return L.CHECK_MINIMAPBTN end, desc = function() return L.DESC_MINIMAPBTN end,
            get = function() return db.showMinimapButton ~= false end,
            set = function(v) db.showMinimapButton = v; UpdateAlertControlButton() end,
        })
        CreateCheck(cardAccess, "ShowFloatBtn", 10, -54, {
            label = function() return L.CHECK_FLOATBTN end, desc = function() return L.DESC_FLOATBTN end,
            get = function() return db.showFloatingButton ~= false end,
            set = function(v) db.showFloatingButton = v; UpdateAlertControlButton() end,
        })

        local cardAdvanced = CreateSectionCard(pages[1], function() return L.SEC_ADVANCED end, -202, 92)
        CreateRowLabel(cardAdvanced, function() return L.LABEL_RATE end, -32)
        CreateSegmented(cardAdvanced, -32, {
            width = 60,
            options = {
                { value = 10, label = function() return L.RATE_ECO end },
                { value = 25, label = function() return L.RATE_NORMAL end },
                { value = 60, label = function() return L.RATE_FAST end },
            },
            get = function() return db.updateRate or 25 end,
            set = function(v) db.updateRate = v end,
            notifyLabel = function() return L.LABEL_RATE end,
            desc = function() return L.DESC_UPDATERATE end,
        })
        local rateHint = CreateHint(cardAdvanced, function() return L.HINT_RATE end, -60)
        rateHint:SetWordWrap(true)
    end

    -- =========================================================================
    -- TAB 2: BAR (position & size, font & texture, bar text, behavior)
    -- =========================================================================
    local cardStyle
    do
        local cardDims = CreateSectionCard(pages[2], function() return L.SEC_POSSIZE end, -2, 170)
        CreateRowLabel(cardDims, function() return L.LABEL_POS end, -30)
        CreateSegmented(cardDims, -30, {
            width = 66,
            options = {
                { value = "above", label = function() return L.POS_ABOVE end },
                { value = "below", label = function() return L.POS_BELOW end },
            },
            get = function() return db.barPosition == "above" and "above" or "below" end,
            set = function(v) db.barPosition = v end,
            notifyLabel = function() return L.LABEL_POS end,
            desc = function() return L.DESC_BTN_POS end,
        })

        CreateSlider(cardDims, "OffsetY", 14, -78, {
            label = function() return L.SLIDER_OFFSETY end, desc = function() return L.DESC_OFFSETY end,
            min = -50, max = 50, step = 1, key = "offsetY",
        })
        CreateSlider(cardDims, "FontSize", 212, -78, {
            label = function() return L.SLIDER_FONTSIZE end, desc = function() return L.DESC_FONTSIZE end,
            min = 6, max = 24, step = 1, key = "fontSize",
        })
        CreateSlider(cardDims, "Width", 14, -112, {
            label = function() return L.SLIDER_WIDTH end, desc = function() return L.DESC_WIDTH end,
            min = 80, max = 220, step = 2, key = "width",
        })
        CreateSlider(cardDims, "Height", 212, -112, {
            label = function() return L.SLIDER_HEIGHT end, desc = function() return L.DESC_HEIGHT end,
            min = 4, max = 20, step = 1, key = "height",
        })
        CreateSlider(cardDims, "Scale", 14, -146, {
            label = function() return L.SLIDER_SCALE end, desc = function() return L.DESC_SCALE end,
            min = 0.75, max = 1.50, step = 0.05, key = "scale", fmt = "%.2f",
        })
        CreateSlider(cardDims, "BarAlpha", 212, -146, {
            label = function() return L.SLIDER_ALPHA end, desc = function() return L.DESC_ALPHA end,
            min = 0.25, max = 1.00, step = 0.05, key = "barAlpha",
            fmt = function(v) return string.format("%d%%", Round(v * 100)) end,
        })

        cardStyle = CreateSectionCard(pages[2], function() return L.SEC_STYLE end, -178, 140)
        local function BuildFontList()
            local fontDir = MEDIA_PATH .. "Media\\Fonts\\"
            local list = {
                { label = L.FONT_DEFAULT,              path = "Fonts\\FRIZQT__.TTF" },
                { label = "Arial Narrow",              path = "Fonts\\ARIALN.TTF"   },
                { label = "Roboto Condensed Bold",     path = fontDir .. "RobotoCondensed-Bold.ttf" },
                { label = "Lato Regular",              path = fontDir .. "Lato-Regular.ttf" },
                { label = "Poppins SemiBold",          path = fontDir .. "Poppins-SemiBold.ttf" },
                { label = "Diablo Heavy",              path = fontDir .. "DiabloHeavy.ttf" },
                { label = "Atkinson Hyperlegible",     path = fontDir .. "AtkinsonHyperlegibleNext-Regular.otf" },
                { label = "Expressway",                path = fontDir .. "Expressway.ttf" },
                { label = "PT Sans Narrow Bold",       path = fontDir .. "PTSansNarrow-Bold.ttf" },
                { label = "FiraSans Bold",             path = fontDir .. "FiraSans-Bold.ttf" },
                { label = "Oswald Regular",            path = fontDir .. "Oswald-Regular.ttf" },
                { label = "Prototype",                 path = fontDir .. "Prototype.ttf" },
                { label = "Accidental Presidency",     path = fontDir .. "AccidentalPresidency.ttf" },
                { label = "Forced Square",             path = fontDir .. "ForcedSquare.ttf" },
                { label = "Trajan Pro SemiBold",       path = fontDir .. "TrajanPro3SemiBold.ttf" },
                { label = "Homespun (Pixel)",          path = fontDir .. "Homespun.ttf" },
                { label = "TrashHand",                 path = fontDir .. "TrashHand.ttf" },
                { label = "Morpheus",                  path = "Fonts\\MORPHEUS.TTF" },
                { label = "Skurri",                    path = "Fonts\\SKURRI.TTF"   },
                { label = "2002",                      path = "Fonts\\2002.TTF"     },
                { label = "2002 Bold",                 path = "Fonts\\2002B.TTF"    },
                { label = "Friends",                   path = "Fonts\\FRIENDS.TTF"  },
                { label = "Nimrod MT",                 path = "Fonts\\NIM_____.ttf" },
            }
            local seen = {}
            for _, item in ipairs(list) do
                seen[item.path:lower()] = true
            end
            local lsm = GetSharedMedia()
            if lsm then
                local names = lsm:List("font")
                if type(names) == "table" then
                    for _, name in ipairs(names) do
                        if #list >= 30 then break end
                        local path = lsm:Fetch("font", name)
                        if type(path) == "string" and not seen[path:lower()] then
                            seen[path:lower()] = true
                            list[#list + 1] = { label = name, path = path }
                        end
                    end
                end
            end
            return list
        end

        local function CurrentFontName()
            local current = (db and db.fontPath) or STANDARD_TEXT_FONT
            local list = BuildFontList()
            for _, item in ipairs(list) do
                if item.path:lower() == current:lower() then
                    return item.label
                end
            end
            return current:match("([^\\/]+)%.[^%.]+$") or current
        end

        local fontPrevBtn = CreateFlatButton(cardStyle)
        fontPrevBtn:SetSize(26, 22)
        fontPrevBtn:SetPoint("TOPLEFT", cardStyle, "TOPLEFT", 12, -32)
        fontPrevBtn:SetText("<")

        local fontSelectBtn = CreateFlatButton(cardStyle)
        fontSelectBtn:SetSize(320, 22)
        fontSelectBtn:SetPoint("LEFT", fontPrevBtn, "RIGHT", 4, 0)
        AttachTooltip(fontSelectBtn, function() return string.format(L.FONT_SELECT_BTN, CurrentFontName()) end, function() return L.DESC_FONT_SELECT end)

        local fontNextBtn = CreateFlatButton(cardStyle)
        fontNextBtn:SetSize(26, 22)
        fontNextBtn:SetPoint("LEFT", fontSelectBtn, "RIGHT", 4, 0)
        fontNextBtn:SetText(">")

        fontMenu:SetPoint("TOP", fontSelectBtn, "BOTTOM", 0, -2)
        local fontMenuItems = {}

        UpdateFontSelectBtn = function()
            fontSelectBtn:SetText(string.format(L.FONT_SELECT_BTN, CurrentFontName()))
            local fs = fontSelectBtn:GetFontString()
            if fs then
                local path = (db and db.fontPath) or STANDARD_TEXT_FONT
                local flags = BuildFontFlags()
                local ok = pcall(fs.SetFont, fs, path, 11, flags)
                if not ok then
                    fs:SetFont(STANDARD_TEXT_FONT, 11, flags)
                end
                if db and db.fontShadow == false then
                    fs:SetShadowColor(0, 0, 0, 0)
                    fs:SetShadowOffset(0, 0)
                else
                    fs:SetShadowColor(0, 0, 0, 1)
                    fs:SetShadowOffset(1, -1)
                end
            end
        end

        local function CycleFont(delta)
            local list = BuildFontList()
            if #list == 0 then return end
            local current = ((db and db.fontPath) or STANDARD_TEXT_FONT):lower()
            local idx = 1
            for i, item in ipairs(list) do
                if item.path:lower() == current then
                    idx = i
                    break
                end
            end
            idx = ((idx - 1 + delta) % #list) + 1
            db.fontPath = list[idx].path
            NotifyChange(string.format(L.FONT_SELECT_BTN, CurrentFontName()))
            UpdateFontSelectBtn()
            UpdatePreview()
            if fontMenu:IsShown() then fontMenu:Hide() end
            RefreshAllPlates()
        end

        fontPrevBtn:SetScript("OnClick", function() CycleFont(-1) end)
        fontNextBtn:SetScript("OnClick", function() CycleFont(1) end)

        local function BuildTextureList()
            local texDir    = MEDIA_PATH .. "Media\\Textures\\"
            local stylesDir = MEDIA_PATH .. "Media\\Textures\\Styles\\"
            local list = {
                { label = L.TEX_DEFAULT,             path = "Interface\\TargetingFrame\\UI-StatusBar" },
                { label = "Fade Bottom",             path = stylesDir .. "fade-bottom.png" },
                { label = "Fade Top",                path = stylesDir .. "fade-top.png" },
                { label = "Fade Left",               path = stylesDir .. "fade-left.png" },
                { label = "Fade Right",              path = stylesDir .. "fade-right.png" },
                { label = "Bevelled",                path = stylesDir .. "bevelled.png" },
                { label = "Bevelled Edge",           path = stylesDir .. "bevelled-edge.png" },
                { label = "Bevelled Edge (Inv)",     path = stylesDir .. "bevelled-edge-inverted.png" },
                { label = "Bevelled Grey",           path = stylesDir .. "bevelled-grey.png" },
                { label = "Blizzard Cast Bar",       path = stylesDir .. "blizzard-cast-bar.png" },
                { label = "Blizzard Cast (Grey)",    path = stylesDir .. "blizzard-cast-bar-grey.png" },
                { label = "Absorb Narrow",           path = stylesDir .. "blizzard-absorb-narrow.png" },
                { label = "Absorb Narrow (Grey)",    path = stylesDir .. "blizzard-absorb-grey-narrow.png" },
                { label = "Absorb Wide",             path = stylesDir .. "blizzard-absorb.png" },
                { label = "Absorb Wide (Grey)",      path = stylesDir .. "blizzard-absorb-grey.png" },
                { label = "Painted Edge",            path = stylesDir .. "gw2.png" },
                { label = "Clear Glass",             path = stylesDir .. "glass.png" },
                { label = "Glossy",                  path = stylesDir .. "glossy.png" },
                { label = "Segmented Pips",          path = stylesDir .. "ow-pips.png" },
                { label = "Segmented Pips (Narrow)", path = stylesDir .. "ow-pips-narrow.png" },
                { label = "Modern Pips",             path = stylesDir .. "ow2-pips.png" },
                { label = "Modern Pips (BG)",        path = stylesDir .. "ow2-pips-bg.png" },
                { label = "Solid Black",             path = stylesDir .. "black.png" },
                { label = "Solid Grey",              path = stylesDir .. "grey.png" },
                { label = "Solid Grey (Light)",      path = stylesDir .. "light-grey.png" },
                { label = "Solid Grey (Raid)",       path = stylesDir .. "grey-raid.png" },
                { label = "Solid White",             path = stylesDir .. "white.png" },
                { label = "Minimalist",              path = texDir .. "Minimalist.tga" },
                { label = "Smooth",                  path = texDir .. "Smooth.tga" },
                { label = "Flat",                    path = texDir .. "Flat.tga" },
                { label = "Glaze",                   path = texDir .. "Glaze.blp" },
                { label = "BantoBar",                path = texDir .. "BantoBar.tga" },
                { label = "Frosted Glass",           path = texDir .. "Glass.tga" },
                { label = "Vidro",                   path = texDir .. "Vidro.tga" },
                { label = "Texture 2020",            path = texDir .. "Texture2020.tga" },
                { label = "Split Bar",               path = texDir .. "SplitBar.tga" },
                { label = "Hyanda",                  path = texDir .. "Hyanda.tga" },
                { label = "Dark With Line",          path = texDir .. "DarkWithLine.tga" },
                { label = "Raid Bar",                path = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill" },
                { label = "Skills Bar",              path = "Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar" },
                { label = "BarFill Smooth",          path = "Interface\\TargetingFrame\\BarFill2" },
            }
            local seen = {}
            for _, item in ipairs(list) do
                seen[item.path:lower()] = true
            end
            local lsm = GetSharedMedia()
            if lsm then
                local names = lsm:List("statusbar")
                if type(names) == "table" then
                    for _, name in ipairs(names) do
                        if #list >= 60 then break end
                        local path = lsm:Fetch("statusbar", name)
                        if type(path) == "string" and not seen[path:lower()] then
                            seen[path:lower()] = true
                            list[#list + 1] = { label = name, path = path }
                        end
                    end
                end
            end
            return list
        end

        local function CurrentTextureName()
            local current = (db and db.barTexture) or DEFAULT_BAR_TEXTURE
            local list = BuildTextureList()
            for _, item in ipairs(list) do
                if item.path:lower() == current:lower() then
                    return item.label
                end
            end
            return current:match("([^\\/]+)$") or current
        end

        local texPrevBtn = CreateFlatButton(cardStyle)
        texPrevBtn:SetSize(26, 22)
        texPrevBtn:SetPoint("TOPLEFT", cardStyle, "TOPLEFT", 12, -58)
        texPrevBtn:SetText("<")

        local texSelectBtn = CreateFlatButton(cardStyle)
        texSelectBtn:SetSize(320, 22)
        texSelectBtn:SetPoint("LEFT", texPrevBtn, "RIGHT", 4, 0)
        AttachTooltip(texSelectBtn, function() return string.format(L.TEX_SELECT_BTN, CurrentTextureName()) end, function() return L.DESC_TEX_SELECT end)

        local texNextBtn = CreateFlatButton(cardStyle)
        texNextBtn:SetSize(26, 22)
        texNextBtn:SetPoint("LEFT", texSelectBtn, "RIGHT", 4, 0)
        texNextBtn:SetText(">")

        texMenu:SetPoint("TOP", texSelectBtn, "BOTTOM", 0, -2)
        local texMenuItems = {}

        UpdateTextureSelectBtn = function()
            texSelectBtn:SetText(string.format(L.TEX_SELECT_BTN, CurrentTextureName()))
        end

        local function CycleTexture(delta)
            local list = BuildTextureList()
            if #list == 0 then return end
            local current = ((db and db.barTexture) or DEFAULT_BAR_TEXTURE):lower()
            local idx = 1
            for i, item in ipairs(list) do
                if item.path:lower() == current then
                    idx = i
                    break
                end
            end
            idx = ((idx - 1 + delta) % #list) + 1
            db.barTexture = list[idx].path
            NotifyChange(string.format(L.TEX_SELECT_BTN, CurrentTextureName()))
            UpdateTextureSelectBtn()
            UpdatePreview()
            if texMenu:IsShown() then texMenu:Hide() end
            RefreshAllPlates()
        end

        texPrevBtn:SetScript("OnClick", function() CycleTexture(-1) end)
        texNextBtn:SetScript("OnClick", function() CycleTexture(1) end)

        local function PopulateTextureMenu()
            local list = BuildTextureList()
            local itemHeight = 20
            local cols = 3
            local colWidth = 168
            local rows = math.ceil(#list / cols)
            texMenu:SetHeight(rows * itemHeight + 8)
            for i, entry in ipairs(list) do
                local item = texMenuItems[i]
                if not item then
                    item = CreateFrame("Button", nil, texMenu)
                    item:SetSize(colWidth, itemHeight)

                    item.preview = item:CreateTexture(nil, "BACKGROUND")
                    item.preview:SetPoint("TOPLEFT", item, "TOPLEFT", 2, -2)
                    item.preview:SetPoint("BOTTOMRIGHT", item, "BOTTOMRIGHT", -2, 2)

                    item.hl = item:CreateTexture(nil, "BORDER")
                    item.hl:SetAllPoints(item)
                    item.hl:SetColorTexture(1.0, 1.0, 1.0, 0.22)
                    item.hl:Hide()

                    item.label = item:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    item.label:SetPoint("LEFT", item, "LEFT", 6, 0)
                    item.label:SetJustifyH("LEFT")

                    item:SetScript("OnEnter", function(self) self.hl:Show() end)
                    item:SetScript("OnLeave", function(self) self.hl:Hide() end)
                    texMenuItems[i] = item
                end
                local col = (i - 1) % cols
                local rowIdx = math.floor((i - 1) / cols)
                item:ClearAllPoints()
                item:SetPoint("TOPLEFT", texMenu, "TOPLEFT", 4 + (col * (colWidth + 4)), -4 - (rowIdx * itemHeight))

                local isSelected = ((db and db.barTexture) or DEFAULT_BAR_TEXTURE):lower() == entry.path:lower()
                item.label:SetText((isSelected and "> " or "   ") .. entry.label)
                pcall(item.preview.SetTexture, item.preview, entry.path)
                if isSelected then
                    item.preview:SetVertexColor(0.20, 0.72, 0.30, 0.85)
                    item.label:SetTextColor(0.40, 0.95, 1.00)
                else
                    item.preview:SetVertexColor(0.18, 0.45, 0.25, 0.55)
                    item.label:SetTextColor(1.00, 1.00, 1.00)
                end
                local chosenTex = entry.path
                item:SetScript("OnClick", function()
                    db.barTexture = chosenTex
                    NotifyChange(string.format(L.TEX_SELECT_BTN, CurrentTextureName()))
                    texMenu:Hide()
                    UpdateTextureSelectBtn()
                    UpdatePreview()
                    RefreshAllPlates()
                end)
                item:Show()
            end
            for i = #list + 1, #texMenuItems do
                texMenuItems[i]:Hide()
            end
        end

        local function PopulateFontMenu()
            local list = BuildFontList()
            local itemHeight = 20
            local cols = 3
            local colWidth = 168
            local rows = math.ceil(#list / cols)
            fontMenu:SetHeight(rows * itemHeight + 8)
            local flags = BuildFontFlags()
            for i, entry in ipairs(list) do
                local item = fontMenuItems[i]
                if not item then
                    item = CreateFrame("Button", nil, fontMenu)
                    item:SetSize(colWidth, itemHeight)

                    item.hl = item:CreateTexture(nil, "BACKGROUND")
                    item.hl:SetAllPoints(item)
                    item.hl:SetColorTexture(0.25, 0.50, 0.80, 0.35)
                    item.hl:Hide()

                    item.label = item:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    item.label:SetPoint("LEFT", item, "LEFT", 6, 0)
                    item.label:SetPoint("RIGHT", item, "RIGHT", -4, 0)
                    item.label:SetJustifyH("LEFT")

                    item:SetScript("OnEnter", function(self) self.hl:Show() end)
                    item:SetScript("OnLeave", function(self) self.hl:Hide() end)
                    fontMenuItems[i] = item
                end
                local col = (i - 1) % cols
                local rowIdx = math.floor((i - 1) / cols)
                item:ClearAllPoints()
                item:SetPoint("TOPLEFT", fontMenu, "TOPLEFT", 4 + (col * (colWidth + 4)), -4 - (rowIdx * itemHeight))

                local isSelected = ((db and db.fontPath) or STANDARD_TEXT_FONT):lower() == entry.path:lower()
                item.label:SetText((isSelected and "> " or "   ") .. entry.label)
                local ok1 = pcall(item.label.SetFont, item.label, entry.path, 12, flags)
                if not ok1 then
                    item.label:SetFont(STANDARD_TEXT_FONT, 12, flags)
                end
                if isSelected then
                    item.label:SetTextColor(0.40, 0.90, 1.00)
                else
                    item.label:SetTextColor(1.00, 1.00, 1.00)
                end
                local chosenPath = entry.path
                item:SetScript("OnClick", function()
                    db.fontPath = chosenPath
                    NotifyChange(string.format(L.FONT_SELECT_BTN, CurrentFontName()))
                    fontMenu:Hide()
                    UpdateFontSelectBtn()
                    UpdatePreview()
                    RefreshAllPlates()
                end)
                item:Show()
            end
            for i = #list + 1, #fontMenuItems do
                fontMenuItems[i]:Hide()
            end
        end

        fontSelectBtn:SetScript("OnClick", function()
            texMenu:Hide()
            if fontMenu:IsShown() then
                fontMenu:Hide()
            else
                PopulateFontMenu()
                fontMenu:Show()
            end
        end)

        texSelectBtn:SetScript("OnClick", function()
            fontMenu:Hide()
            if texMenu:IsShown() then
                texMenu:Hide()
            else
                PopulateTextureMenu()
                texMenu:Show()
            end
        end)

        CreateRowLabel(cardStyle, function() return L.LABEL_OUTLINE end, -88)
        CreateSegmented(cardStyle, -88, {
            width = 62,
            options = {
                { value = "none",  label = function() return L.OUTLINE_NONE end },
                { value = "thin",  label = function() return L.OUTLINE_THIN end },
                { value = "thick", label = function() return L.OUTLINE_THICK end },
            },
            get = function()
                if db.fontBold then return "thick" end
                if db.fontOutline ~= false then return "thin" end
                return "none"
            end,
            set = function(v)
                db.fontOutline = (v ~= "none")
                db.fontBold = (v == "thick")
                UpdateFontSelectBtn()
            end,
            notifyLabel = function() return L.LABEL_OUTLINE end,
            desc = function() return L.DESC_OUTLINE end,
        })
        CreateCheck(cardStyle, "StyleShadow", 10, -114, {
            label = function() return L.STYLE_SHADOW end, desc = function() return L.DESC_STYLE_SHADOW end,
            get = function() return db.fontShadow ~= false end, set = function(v) db.fontShadow = v end,
            width = 150,
        })
        CreateCheck(cardStyle, "StyleMono", 208, -114, {
            label = function() return L.STYLE_MONO end, desc = function() return L.DESC_STYLE_MONO end,
            get = function() return db.fontMonochrome and true or false end, set = function(v) db.fontMonochrome = v end,
            width = 150,
        })

        local cardBarText = CreateSectionCard(pages[2], function() return L.SEC_BARTEXT end, -324, 100)
        local function TextShown() return db.showText and true or false end
        CreateCheck(cardBarText, "ShowText", 10, -28, {
            label = function() return L.CHECK_SHOWTEXT end, desc = function() return L.DESC_SHOWTEXT end,
            get = function() return db.showText end, set = function(v) db.showText = v end,
        })
        CreateCheck(cardBarText, "StatusText", 10, -52, {
            label = function() return L.CHECK_STATUSTEXT end, desc = function() return L.DESC_STATUSTEXT end,
            get = function() return db.statusText end, set = function(v) db.statusText = v end,
            parent = TextShown,
        })
        CreateCheck(cardBarText, "CompactText", 10, -76, {
            label = function() return L.CHECK_COMPACTTEXT end, desc = function() return L.DESC_COMPACTTEXT end,
            get = function() return db.compactText and true or false end, set = function(v) db.compactText = v end,
            parent = TextShown,
        })

        local cardBehavior = CreateSectionCard(pages[2], function() return L.SEC_BEHAVIOR end, -430, 76)
        CreateCheck(cardBehavior, "SmoothBar", 10, -28, {
            label = function() return L.CHECK_SMOOTHBAR end, desc = function() return L.DESC_SMOOTHBAR end,
            get = function() return db.smoothBar ~= false end, set = function(v) db.smoothBar = v end,
        })
        CreateCheck(cardBehavior, "InvertBar", 10, -52, {
            label = function() return L.CHECK_INVERTBAR end, desc = function() return L.DESC_INVERTBAR end,
            get = function() return db.invertBar and true or false end, set = function(v) db.invertBar = v end,
        })
    end

    -- =========================================================================
    -- TAB 3: ALERTS (screen, sound, nameplate)
    -- =========================================================================
    local testButtons = {}
    do
        local cardScreen = CreateSectionCard(pages[3], function() return L.SEC_SCREENALERTS end, -2, 108)
        CreateCheck(cardScreen, "Warning", 10, -28, {
            label = function()
                local unit = (db and db.unitSystem == "meters") and (L.UNIT_M or "M") or (L.UNIT_YD or "yd")
                return string.format(L.CHECK_WARNING, unit)
            end,
            desc = function() return L.DESC_WARNING end,
            get = function() return db.warningEnabled end,
            set = function(v) db.warningEnabled = v; ResetProximityAlertState() end,
            width = 260,
        })
        CreateCheck(cardScreen, "PullAlert", 10, -54, {
            label = function() return L.CHECK_PULLALERT end, desc = function() return L.DESC_PULLALERT end,
            get = function() return db.pullAlertEnabled end, set = function(v) db.pullAlertEnabled = v end,
        })
        CreateCheck(cardScreen, "StealthNotice", 10, -80, {
            label = function() return L.CHECK_STEALTH end, desc = function() return L.DESC_STEALTH end,
            get = function() return db.stealthNoticeEnabled end,
            set = function(v) db.stealthNoticeEnabled = v; ResetStealthNoticeState() end,
            width = 260,
        })

        local testAlertBtn = CreateFlatButton(cardScreen, 74, 20)
        testAlertBtn:SetPoint("TOPRIGHT", cardScreen, "TOPRIGHT", -10, -29)
        testAlertBtn:SetScript("OnClick", function()
            local useMeters = db and db.unitSystem == "meters"
            local unitLabel = useMeters and (L.UNIT_M or "M") or (L.UNIT_YD or "yd")
            local sampleVal = useMeters and "3" or "4"
            local msg = (L.ALERT_PREFIX or "AGGRO ALERT") .. " - " .. sampleVal .. " " .. unitLabel
            TriggerProximityBanner(msg, "danger", "test-preview", true)
        end)
        AttachTooltip(testAlertBtn, function() return L.BTN_TEST end, function() return L.DESC_TEST_ALERT end)
        testButtons[#testButtons + 1] = testAlertBtn

        local testStealthBtn = CreateFlatButton(cardScreen, 74, 20)
        testStealthBtn:SetPoint("TOPRIGHT", cardScreen, "TOPRIGHT", -10, -81)
        testStealthBtn:SetScript("OnClick", function()
            ShowStealthNotice(true)
        end)
        AttachTooltip(testStealthBtn, function() return L.BTN_TEST end, function() return L.DESC_TEST_STEALTH end)
        testButtons[#testButtons + 1] = testStealthBtn

        local cardSound = CreateSectionCard(pages[3], function() return L.SEC_SOUND end, -116, 78)
        CreateCheck(cardSound, "SoundEnabled", 10, -28, {
            label = function() return L.CHECK_SOUND end, desc = function() return L.DESC_SOUND end,
            get = function() return db.soundEnabled ~= false end,
            set = function(v) db.soundEnabled = v; lastSoundKey = nil end,
        })
        CreateCheck(cardSound, "UseNativeSounds", 10, -52, {
            label = function() return L.CHECK_NATIVESOUNDS end, desc = function() return L.DESC_NATIVESOUNDS end,
            get = function() return db.useNativeSounds and true or false end,
            set = function(v) db.useNativeSounds = v; lastSoundKey = nil end,
            parent = function() return db.soundEnabled ~= false end,
        })

        local cardBarAggro = CreateSectionCard(pages[3], function() return L.SEC_BARAGGRO end, -202, 78)
        CreateCheck(cardBarAggro, "AggroGraphic", 10, -28, {
            label = function() return L.CHECK_AGGROGRAPHIC end, desc = function() return L.DESC_AGGROGRAPHIC end,
            get = function() return db.aggroGraphic ~= false end, set = function(v) db.aggroGraphic = v end,
        })
        CreateCheck(cardBarAggro, "KeepGroupAggro", 10, -52, {
            label = function() return L.CHECK_KEEPGROUPAGGRO end, desc = function() return L.DESC_KEEPGROUPAGGRO end,
            get = function() return db.keepGroupAggro ~= false end, set = function(v) db.keepGroupAggro = v end,
        })
    end

    -- =========================================================================
    -- TAB 4: VISIBILITY (combat filters, focus)
    -- =========================================================================
    do
        local cardCombatHide = CreateSectionCard(pages[4], function() return L.SEC_COMBATHIDE end, -2, 102)
        CreateCheck(cardCombatHide, "HideSelf", 10, -28, {
            label = function() return L.CHECK_HIDESELF end, desc = function() return L.DESC_HIDESELF end,
            get = function() return db.hideInCombatSelf ~= false end, set = function(v) db.hideInCombatSelf = v end,
        })
        CreateCheck(cardCombatHide, "HideGroup", 10, -52, {
            label = function() return L.CHECK_HIDEGROUP end, desc = function() return L.DESC_HIDEGROUP end,
            get = function() return db.hideInCombatGroup ~= false end, set = function(v) db.hideInCombatGroup = v end,
        })
        CreateCheck(cardCombatHide, "HideOther", 10, -76, {
            label = function() return L.CHECK_HIDEOTHER end, desc = function() return L.DESC_HIDEOTHER end,
            get = function() return db.hideInCombatOther ~= false end, set = function(v) db.hideInCombatOther = v end,
        })

        local cardDeclutter = CreateSectionCard(pages[4], function() return L.SEC_DECLUTTER end, -110, 78)
        CreateCheck(cardDeclutter, "FadeNonTarget", 10, -28, {
            label = function() return L.CHECK_FADENONTAR end, desc = function() return L.DESC_FADENONTAR end,
            get = function() return db.fadeNonTarget and true or false end, set = function(v) db.fadeNonTarget = v end,
        })
        CreateCheck(cardDeclutter, "HideFarMobs", 10, -52, {
            label = function() return L.CHECK_HIDEFAR end, desc = function() return L.DESC_HIDEFAR end,
            get = function() return db.hideFarMobs and true or false end, set = function(v) db.hideFarMobs = v end,
        })
    end

    -- Tab switching logic
    local function SelectTab(idx)
        activeTab = idx
        fontMenu:Hide()
        texMenu:Hide()
        for i = 1, TAB_COUNT do
            pages[i]:SetShown(i == idx)
            local btn = tabBtns[i]
            btn.label:SetText(tabLabelFns[i]())
            if i == idx then
                btn.bg:SetColorTexture(0.11, 0.13, 0.17, 1.0)
                btn.bottomLine:SetColorTexture(COLOR_GOLD[1], COLOR_GOLD[2], COLOR_GOLD[3], 1.0)
                btn.label:SetTextColor(COLOR_GOLD[1], COLOR_GOLD[2], COLOR_GOLD[3])
            else
                btn.bg:SetColorTexture(0.06, 0.07, 0.09, 1.0)
                btn.bottomLine:SetColorTexture(0.22, 0.24, 0.30, 1.0)
                btn.label:SetTextColor(COLOR_MUTED[1], COLOR_MUTED[2], COLOR_MUTED[3])
            end
        end
    end

    for i = 1, TAB_COUNT do
        tabBtns[i]:SetScript("OnClick", function() SelectTab(i) end)
    end

    RefreshControls = function()
        UpdateMaster()
        pagesContainer:SetAlpha(db and db.enabled and 1.0 or 0.55)
        for _, seg in ipairs(segments) do seg:Refresh() end
        for _, cb in ipairs(checkboxes) do cb:Refresh() end
    end

    master:SetScript("OnClick", function()
        SetAddonEnabled(not db.enabled, true)
        RefreshControls()
        UpdatePreview()
        NotifyChange(db.enabled and L.MASTER_ON or L.MASTER_OFF)
    end)

    -- Footer: saved note on the left, reset buttons on the right.
    local footerLine = f:CreateTexture(nil, "ARTWORK")
    footerLine:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, 38)
    footerLine:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 38)
    footerLine:SetHeight(1)
    footerLine:SetColorTexture(0.22, 0.24, 0.30, 1.0)

    local resetBtn = CreateFlatButton(f, 120, 22)
    resetBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 9)
    local resetTabBtn = CreateFlatButton(f, 110, 22)
    resetTabBtn:SetPoint("RIGHT", resetBtn, "LEFT", -6, 0)

    local savedText = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    savedText:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 15)
    savedText:SetPoint("RIGHT", resetTabBtn, "LEFT", -8, 0)
    savedText:SetJustifyH("LEFT")
    savedText:SetWordWrap(false)
    savedText:SetTextColor(0.40, 0.82, 0.52)

    local function FitButton(btn, text)
        btn:SetText(text)
        local fs = btn:GetFontString()
        local width = fs and fs:GetStringWidth() or 80
        btn:SetWidth(math.max(72, math.floor(width + 20)))
    end

    local TAB_RESET_KEYS = {
        { "unitSystem", "language", "showMinimapButton", "showFloatingButton", "updateRate" },
        { "barPosition", "offsetY", "fontSize", "width", "height", "scale", "barAlpha", "fontPath", "barTexture",
          "fontOutline", "fontBold", "fontShadow", "fontMonochrome", "showText", "statusText", "compactText",
          "smoothBar", "invertBar" },
        { "warningEnabled", "pullAlertEnabled", "stealthNoticeEnabled", "soundEnabled", "useNativeSounds",
          "aggroGraphic", "keepGroupAggro" },
        { "hideInCombatSelf", "hideInCombatGroup", "hideInCombatOther", "fadeNonTarget", "hideFarMobs" },
    }

    local function AfterReset()
        ApplyLanguage()
        ResetProximityAlertState()
        ResetStealthNoticeState()
        lastSoundKey = nil
        UpdateAlertControlButton()
        f:Refresh()
        RefreshAllPlates()
    end

    resetTabBtn:SetScript("OnClick", function()
        for _, key in ipairs(TAB_RESET_KEYS[activeTab]) do
            db[key] = defaults[key]
        end
        AfterReset()
        NotifyChange(L.BTN_RESET_TAB .. ": " .. tabLabelFns[activeTab]())
    end)
    AttachTooltip(resetTabBtn, function() return L.BTN_RESET_TAB end, function() return L.DESC_RESET_TAB end)

    local function ResetAll()
        for key, value in pairs(defaults) do
            db[key] = value
        end
        ApplyLanguage()
        if alertControlFrame then
            alertControlFrame:ClearAllPoints()
            alertControlFrame:SetPoint(
                db.alertButtonPoint,
                UIParent,
                db.alertButtonRelativePoint,
                db.alertButtonX,
                db.alertButtonY
            )
        end
        UpdateMinimapButtonPosition()
        AfterReset()
    end

    resetBtn:SetScript("OnClick", function()
        if not (StaticPopupDialogs and StaticPopup_Show) then
            ResetAll()
            return
        end
        StaticPopupDialogs["AGGROMETER_RESET_ALL"] = {
            text = L.CONFIRM_RESET,
            button1 = L.BTN_CONFIRM_RESET,
            button2 = L.BTN_CANCEL,
            OnAccept = ResetAll,
            timeout = 0,
            whileDead = 1,
            hideOnEscape = 1,
            showAlert = 1,
            preferredIndex = 3,
        }
        StaticPopup_Show("AGGROMETER_RESET_ALL")
    end)
    AttachTooltip(resetBtn, function() return L.BTN_RESET end, function() return L.DESC_BTN_RESET end)

    f.UpdatePreview = UpdatePreview
    f.Refresh = function(self)
        SelectTab(activeTab)
        for _, hdr in ipairs(sectionHeaders) do
            if hdr.getHeaderFn then hdr:SetText(hdr.getHeaderFn()) end
        end
        for _, fs in ipairs(rowLabels) do
            fs:SetText(fs.getTextFn())
        end
        for _, s in ipairs(sliders) do s:Refresh() end
        RefreshControls()
        UpdateFontSelectBtn()
        UpdateTextureSelectBtn()
        for _, btn in ipairs(testButtons) do
            FitButton(btn, L.BTN_TEST)
        end
        fontMenu:Hide()
        texMenu:Hide()
        FitButton(resetBtn, L.BTN_RESET)
        FitButton(resetTabBtn, L.BTN_RESET_TAB)
        savedText:SetText(L.SAVED_AUTO)
        UpdatePreview()
    end

    f:SetScript("OnShow", function(self)
        self:Refresh()
    end)
    f:SetScript("OnHide", function()
        fontMenu:Hide()
        texMenu:Hide()
    end)

    configFrame = f
    return f
end

local blizzOptionsRegistered = false
local function RegisterBlizzardOptions()
    if blizzOptionsRegistered then return end
    blizzOptionsRegistered = true

    local panel = CreateFrame("Frame", "AggroMeterOptionsPanel")

    local logo = panel:CreateTexture(nil, "ARTWORK")
    logo:SetSize(42, 42)
    logo:SetPoint("TOPLEFT", panel, "TOPLEFT", 18, -18)
    logo:SetTexture(ADDON_ICON)

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", logo, "TOPRIGHT", 12, -2)
    title:SetText("AggroMeter  |cff62d8ffv" .. ADDON_VERSION .. "|r")

    local sub = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    sub:SetWidth(520)
    sub:SetJustifyH("LEFT")
    sub:SetText(L.OPT_PANEL_DESC)

    local openBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    openBtn:SetSize(220, 28)
    openBtn:SetPoint("TOPLEFT", logo, "BOTTOMLEFT", 0, -22)
    openBtn:SetText(L.OPT_OPEN_BTN)
    openBtn:SetScript("OnClick", function()
        if SettingsPanel and SettingsPanel:IsShown() and HideUIPanel then
            pcall(HideUIPanel, SettingsPanel)
        elseif InterfaceOptionsFrame and InterfaceOptionsFrame:IsShown() and HideUIPanel then
            pcall(HideUIPanel, InterfaceOptionsFrame)
        end
        if ToggleConfigFrame then
            ToggleConfigFrame()
        end
    end)

    panel:SetScript("OnShow", function()
        sub:SetText(L.OPT_PANEL_DESC)
        openBtn:SetText(L.OPT_OPEN_BTN)
    end)

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, "AggroMeter")
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        panel.name = "AggroMeter"
        InterfaceOptions_AddCategory(panel)
    end
end

ToggleConfigFrame = function()
    local f = CreateConfigFrame()
    if f:IsShown() then
        f:Hide()
    else
        f:Show()
    end
end

-------------------------------------------------------------------------------
-- Commands / diagnostics
-------------------------------------------------------------------------------

local function Print(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cff62d8ffAggroMeter:|r " .. tostring(message))
end

local function DebugTarget()
    local targetExists = UnitExists("target")
    if IsSecret(targetExists) or not targetExists then
        Print("No readable target.")
        return
    end

    local radius, uncertain, npcID, override = ComputePullRadius("target")
    local low, high, haveDistance = MeasureRangeBracket("target")
    local level = SafeUnitLevel("target")

    local bracket
    if not haveDistance then
        bracket = "unavailable"
    elseif high then
        bracket = low .. "-" .. high .. " yd"
    else
        bracket = low .. "+ yd"
    end

    local name = SafeUnitName("target")
    local attackable
    if type(UnitCanAttack) == "function" then
        local ok, value = pcall(UnitCanAttack, "player", "target")
        if ok and not IsSecret(value) then attackable = value and true or false end
    end
    local reaction
    if type(UnitReaction) == "function" then
        local ok, value = pcall(UnitReaction, "player", "target")
        if ok and not IsSecret(value) and type(value) == "number" then reaction = value end
    end
    local selectionType
    if type(UnitSelectionType) == "function" then
        local ok, value = pcall(UnitSelectionType, "target", true)
        if ok and not IsSecret(value) and type(value) == "number" then selectionType = value end
    end
    local enemy
    if type(UnitIsEnemy) == "function" then
        local ok, value = pcall(UnitIsEnemy, "player", "target")
        if ok and not IsSecret(value) then enemy = value and true or false end
    end

    Print("target=" .. tostring(name) ..
        " level=" .. tostring(level) ..
        " npcID=" .. tostring(npcID) ..
        " attackable=" .. tostring(attackable) ..
        " reaction=" .. tostring(reaction) ..
        " selection=" .. tostring(selectionType) ..
        " enemy=" .. tostring(enemy))
    local tracked, hostilityReason = EvaluateHostility("target")
    Print("radius=" .. (uncertain and "~" or "") .. tostring(Round(radius)) .. " yd" ..
        " distance=" .. bracket ..
        " tracked=" .. tostring(tracked) ..
        " via=" .. tostring(hostilityReason))

    if override and override.note then
        Print("override: " .. tostring(override.note))
    end
end

-- Parses "on" / "off" / "" (toggle). Returns the new boolean, or nil when the
-- argument is not recognised.
local function ParseToggle(arg, current)
    local choice = (arg or ""):lower()
    if choice == "on" then return true end
    if choice == "off" then return false end
    if choice == "" then return not current end
    return nil
end

local function RefreshPlatesAfterChange()
    RefreshAllPlates()
end

local function ForgetLastSound()
    lastSoundKey = nil
end

-- Boolean settings: /am <command> [on|off]
local TOGGLE_COMMANDS = {
    text          = { key = "showText", label = "text", after = RefreshPlatesAfterChange },
    compact       = { key = "compactText", label = "compactText", after = RefreshPlatesAfterChange },
    status        = { key = "statusText", label = "SAFE/CAUTION/DANGER text", after = RefreshPlatesAfterChange },
    warning       = { key = "warningEnabled", label = "warning", after = function() ResetProximityAlertState() end },
    nativesound   = { key = "useNativeSounds", label = "useNativeSounds", after = ForgetLastSound },
    stealthnotice = { key = "stealthNoticeEnabled", label = "Stealth pre-detection alert", after = function() ResetStealthNoticeState() end },
    sound         = { key = "soundEnabled", label = "sound", after = function() ForgetLastSound(); UpdateAlertControlButton() end },
    pullalert     = { key = "pullAlertEnabled", label = "actual aggro alert" },
    invert        = { key = "invertBar", label = "invertBar", after = RefreshPlatesAfterChange },
    hideself      = { key = "hideInCombatSelf", label = "hideInCombatSelf", after = RefreshPlatesAfterChange },
    hidegroup     = { key = "hideInCombatGroup", label = "hideInCombatGroup", after = RefreshPlatesAfterChange },
    hideother     = { key = "hideInCombatOther", label = "hideInCombatOther", after = RefreshPlatesAfterChange },
    smooth        = { key = "smoothBar", label = "smoothBar", after = RefreshPlatesAfterChange },
    dim           = { key = "fadeNonTarget", label = "fadeNonTarget", after = RefreshPlatesAfterChange },
    hidefar       = { key = "hideFarMobs", label = "hideFarMobs", after = RefreshPlatesAfterChange },
    keepaggro     = { key = "keepGroupAggro", label = "keepGroupAggro", after = RefreshPlatesAfterChange },
}
TOGGLE_COMMANDS.native = TOGGLE_COMMANDS.nativesound
TOGGLE_COMMANDS.stealthalert = TOGGLE_COMMANDS.stealthnotice
TOGGLE_COMMANDS.invertbar = TOGGLE_COMMANDS.invert
TOGGLE_COMMANDS.fade = TOGGLE_COMMANDS.dim
TOGGLE_COMMANDS.groupaggro = TOGGLE_COMMANDS.keepaggro

-- Numeric settings: /am <command> <value>
local NUMBER_COMMANDS = {
    alpha    = { key = "barAlpha", min = 0.25, max = 1.00, format = "barAlpha %.2f", usage = "/am alpha <0.25-1.00>" },
    scale    = { key = "scale", min = 0.75, max = 1.50, format = "scale %.2f", usage = "/am scale <0.75-1.50>" },
    width    = { key = "width", min = 80, max = 220, format = "width %d", usage = "/am width <80-220>", round = true },
    height   = { key = "height", min = 4, max = 20, format = "height %d", usage = "/am height <4-20>", round = true },
    offsety  = { key = "offsetY", min = -50, max = 50, format = "offsetY %d", usage = "/am offsety <-50 to 50>", round = true },
    fontsize = { key = "fontSize", min = 6, max = 24, format = "fontSize %d", usage = "/am fontsize <6-24>", round = true },
    rate     = { key = "updateRate", min = 5, max = 60, usage = "/am rate <5-60>", round = true, refreshPlates = false,
                 message = function(v) return string.format("updateRate %d Hz (%d ms)", v, Round(1000 / v)) end },
}
NUMBER_COMMANDS.opacity = NUMBER_COMMANDS.alpha
NUMBER_COMMANDS.y = NUMBER_COMMANDS.offsety
NUMBER_COMMANDS.size = NUMBER_COMMANDS.fontsize
NUMBER_COMMANDS.updaterate = NUMBER_COMMANDS.rate
NUMBER_COMMANDS.fps = NUMBER_COMMANDS.rate

local FONT_SHORTCUTS = {
    default  = "Fonts\\FRIZQT__.TTF",
    friz     = "Fonts\\FRIZQT__.TTF",
    arial    = "Fonts\\ARIALN.TTF",
    morpheus = "Fonts\\MORPHEUS.TTF",
    skurri   = "Fonts\\SKURRI.TTF",
    ["2002"] = "Fonts\\2002.TTF",
    ["2002b"] = "Fonts\\2002B.TTF",
    ["2002bold"] = "Fonts\\2002B.TTF",
    friends  = "Fonts\\FRIENDS.TTF",
    nimrod   = "Fonts\\NIM_____.ttf",
}

SLASH_AGGROMETER1 = "/aggrometer"
SLASH_AGGROMETER2 = "/am"
SlashCmdList.AGGROMETER = function(input)
    if not db then return end
    local command, arg = (input or ""):match("^%s*(%S*)%s*(.-)%s*$")
    command = (command or ""):lower()
    arg = arg or ""
    local choice = arg:lower()

    if command == "" or command == "help" then
        Print("/am config (open settings) | on | off | alerts [all|icon|off] | test [stealth] | debug | reload")
        Print("/am text | status | compact | warning | sound | nativesound | stealthnotice | pullalert  [on|off]")
        Print("/am invert | smooth | dim | hidefar | hideself | hidegroup | hideother | keepaggro  [on|off]")
        Print("/am pos [below|above] | alpha <0.25-1.00> | scale <0.75-1.50> | width <80-220> | height <4-20>")
        Print("/am offsety <-50 to 50> | fontsize <6-24> | rate <5-60> | font <friz|arial|morpheus|skurri|path>")
        Print("/am unit [meters|yards] | lang [en|pt]")
        return
    end

    local toggle = TOGGLE_COMMANDS[command]
    if toggle then
        local value = ParseToggle(arg, db[toggle.key])
        if value == nil then
            Print("usage: /am " .. command .. " [on|off]")
            return
        end
        db[toggle.key] = value
        if toggle.after then toggle.after() end
        RefreshConfigIfShown()
        Print(toggle.label .. " " .. (value and "on" or "off"))
        return
    end

    local number = NUMBER_COMMANDS[command]
    if number then
        local value = tonumber(arg)
        if not value then
            Print("usage: " .. number.usage)
            return
        end
        if number.round then value = Round(value) end
        value = Clamp(value, number.min, number.max)
        db[number.key] = value
        if number.refreshPlates ~= false then RefreshAllPlates() end
        RefreshConfigIfShown()
        Print(number.message and number.message(value) or string.format(number.format, value))
        return
    end

    if command == "config" or command == "options" or command == "ui" or command == "menu" then
        ToggleConfigFrame()
    elseif command == "on" or command == "off" then
        SetAddonEnabled(command == "on")
        Print(command == "on" and "enabled" or "disabled")
    elseif command == "pos" or command == "position" then
        if choice == "above" or choice == "top" then
            db.barPosition = "above"
        elseif choice == "below" or choice == "bottom" then
            db.barPosition = "below"
        elseif choice == "" then
            db.barPosition = (db.barPosition == "above") and "below" or "above"
        else
            Print("usage: /am pos [below|above]")
            return
        end
        RefreshConfigIfShown()
        RefreshAllPlates()
        Print("barPosition " .. db.barPosition)
    elseif command == "test" then
        if choice == "stealth" then
            ShowStealthNotice(true)
        else
            local useMeters = db.unitSystem == "meters"
            local unitLabel = useMeters and (L.UNIT_M or "M") or (L.UNIT_YD or "yd")
            TriggerProximityBanner((L.ALERT_PREFIX or "AGGRO ALERT") .. " - 3 " .. unitLabel, "danger", "test-slash", true)
        end
    elseif command == "alerts" or command == "alert" then
        if choice == "" then
            local mode = AlertModeName()
            if mode == "ON" then choice = "icon"
            elseif mode == "ICON" then choice = "off"
            else choice = "all" end
        end
        if SetAlertMode(choice, true) then
            RefreshConfigIfShown()
        else
            Print("usage: /am alerts [all|icon|off]")
        end
    elseif command == "font" then
        if FONT_SHORTCUTS[choice] then
            db.fontPath = FONT_SHORTCUTS[choice]
        elseif arg ~= "" then
            db.fontPath = arg
        else
            Print("usage: /am font <friz|arial|morpheus|skurri|2002|2002b|friends|nimrod|path\\to\\font.ttf>")
            return
        end
        RefreshConfigIfShown()
        RefreshAllPlates()
        Print("font " .. tostring(db.fontPath))
    elseif command == "debug" then
        local _, build, _, interface = GetBuildInfo()
        local checkerCount = #GetCheckers()
        local plateCount = 0
        for _ in pairs(activeRows) do plateCount = plateCount + 1 end
        Print("v=" .. ADDON_VERSION .. " build=" .. tostring(build) .. " interface=" .. tostring(interface) ..
            " checkers=" .. checkerCount .. " spells=" .. #spellCheckers .. " stages=" .. DISPLAY_STAGES ..
            " activePlates=" .. plateCount)
        DebugTarget()
    elseif command == "reload" then
        ClearItemRangeBackoff()
        LoadRangeItems()
        LoadSpellRangeChecks()
        SetRaceInteractRanges()
        wipe(engagementStates)
        RefreshAllPlates()
        Print("range data refreshed")
    elseif command == "unit" or command == "units" then
        if choice == "meters" or choice == "m" then
            db.unitSystem = "meters"
        elseif choice == "yards" or choice == "y" or choice == "yd" then
            db.unitSystem = "yards"
        elseif choice == "" then
            db.unitSystem = (db.unitSystem == "meters") and "yards" or "meters"
        else
            Print("usage: /am unit [meters|yards]")
            return
        end
        RefreshConfigIfShown()
        RefreshAllPlates()
        Print("unit: " .. (db.unitSystem == "meters" and "meters (M)" or "yards (yd)"))
    elseif command == "lang" or command == "language" then
        local aliases = {
            auto = "auto", en = "en", english = "en", pt = "pt", portugues = "pt", ["portugu\195\170s"] = "pt",
            es = "es", espanol = "es", ["espa\195\177ol"] = "es", fr = "fr", francais = "fr", ["fran\195\167ais"] = "fr",
        }
        local order = { "auto", "en", "pt", "es", "fr" }
        if choice == "" then
            local current = db.language or "auto"
            local nextIdx = 1
            for i, code in ipairs(order) do
                if code == current then nextIdx = (i % #order) + 1 end
            end
            db.language = order[nextIdx]
        elseif aliases[choice] then
            db.language = aliases[choice]
        else
            Print(L.CHAT_LANG_USAGE)
            return
        end
        ApplyLanguage()
        RefreshConfigIfShown()
        RefreshAllPlates()
        local shown = L.LANG_NAME
        if db.language == "auto" then shown = (L.LANG_AUTO or "Auto") .. " (" .. L.LANG_NAME .. ")" end
        Print(string.format(L.CHAT_LANGUAGE, shown))
    else
        Print("unknown command. Use /am help")
    end
end

-------------------------------------------------------------------------------
-- Events / update loop
-------------------------------------------------------------------------------

local eventFrame = CreateFrame("Frame")
local spellRescanPending = false
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("PLAYER_LEVEL_UP")
eventFrame:RegisterEvent("NAME_PLATE_UNIT_ADDED")
eventFrame:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
eventFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
eventFrame:RegisterEvent("SPELLS_CHANGED")
eventFrame:RegisterEvent("PLAYER_TARGET_CHANGED")

eventFrame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        local loaded = ...
        if loaded ~= addonName then return end
        AggroMeterDB = AggroMeterDB or {}
        if next(AggroMeterDB) == nil and type(_G.AggroWarningDB) == "table" then
            for key, value in pairs(_G.AggroWarningDB) do
                if key ~= "calibration" and key ~= "calibrationEnabled" and key ~= "calibrationDefault060" then
                    AggroMeterDB[key] = value
                end
            end
        end
        if AggroMeterDB.alertButtonPoint == nil and AggroMeterDB.aiButtonPoint ~= nil then
            AggroMeterDB.alertButtonPoint = AggroMeterDB.aiButtonPoint
            AggroMeterDB.alertButtonRelativePoint = AggroMeterDB.aiButtonRelativePoint
            AggroMeterDB.alertButtonX = AggroMeterDB.aiButtonX
            AggroMeterDB.alertButtonY = AggroMeterDB.aiButtonY
        end
        CopyDefaults(defaults, AggroMeterDB)
        AggroMeterDB.barTexture = SanitizeMediaPath(AggroMeterDB.barTexture)
        AggroMeterDB.fontPath = SanitizeMediaPath(AggroMeterDB.fontPath)
        db = AggroMeterDB
        ApplyLanguage()
        eventFrame:UnregisterEvent("ADDON_LOADED")
        return
    end

    if not db then return end

    if event == "PLAYER_LOGIN" then
        SetRaceInteractRanges()
        LoadRangeItems()
        LoadSpellRangeChecks()
        CreateAlertControl()
        RegisterBlizzardOptions()
        ScanVisibleNameplates()
        Print(string.format(L.LOGIN, ADDON_VERSION))
    elseif event == "PLAYER_ENTERING_WORLD" then
        ScanVisibleNameplates()
    elseif event == "PLAYER_LEVEL_UP" then
        LoadSpellRangeChecks()
        RefreshAllPlates()
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        local unit = ...
        OnPlateAdded(unit)
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        local unit = ...
        OnPlateRemoved(unit)
    elseif event == "SPELLS_CHANGED" then
        -- SPELLS_CHANGED fires in bursts (login, talents, form changes):
        -- rescan the spellbook once per burst.
        if C_Timer and C_Timer.After then
            if not spellRescanPending then
                spellRescanPending = true
                C_Timer.After(0.2, function()
                    spellRescanPending = false
                    LoadSpellRangeChecks()
                    RefreshAllPlates()
                end)
            end
        else
            LoadSpellRangeChecks()
            RefreshAllPlates()
        end
    elseif event == "PLAYER_TARGET_CHANGED" then
        ClearItemRangeBackoff("target")
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        local itemID, success = ...
        OnItemLoaded(itemID, success)
    end
end)

local elapsed = 0
eventFrame:SetScript("OnUpdate", function(_, delta)
    if not db or not db.enabled then return end

    if db.smoothBar ~= false then
        for _, row in pairs(activeRows) do
            AnimateRowBar(row, delta)
        end
    end

    elapsed = elapsed + delta
    local interval = 1 / Clamp(db.updateRate or 25, 5, 60)
    if elapsed < interval then return end
    elapsed = 0

    for unit, row in pairs(activeRows) do
        if UnitExists(unit) then
            UpdateRow(row, unit)
            UpdateEngagementState(unit, row)
        else
            OnPlateRemoved(unit)
        end
    end

    UpdateTargetProximityAlert()
    UpdateStealthPreDetectionNotice()
end)
