-- Minimal WoW API mock to load AggroMeter.lua and drive the settings window.
local LOCALE = os.getenv("WOW_LOCALE") or "enUS"
local unpack = unpack or table.unpack

local Widget = {}
Widget.__index = function(t, k)
    local v = rawget(Widget, k)
    if v ~= nil then return v end
    if type(k) ~= "string" or k:sub(1, 1) == "_" or k:match("^%l") then return nil end
    
    return function() return nil end -- permissive no-op for any other API
end

local allFrames = {}

local function NewWidget(kind, name, parent)
    local w = setmetatable({ _kind = kind, _name = name, _parent = parent, _scripts = {}, _hooks = {},
        _shown = true, _text = nil, _checked = false, _value = 0, _min = 0, _max = 1, _enabled = true,
        _alpha = 1, _w = 0, _h = 0 }, Widget)
    if name then _G[name] = w end
    allFrames[#allFrames + 1] = w
    return w
end

function Widget:SetScript(event, fn) self._scripts[event] = fn end
function Widget:GetScript(event) return self._scripts[event] end
function Widget:HookScript(event, fn)
    self._hooks[event] = self._hooks[event] or {}
    table.insert(self._hooks[event], fn)
end
function Widget:Fire(event, ...)
    if self._scripts[event] then self._scripts[event](self, ...) end
    for _, fn in ipairs(self._hooks[event] or {}) do fn(self, ...) end
end
function Widget:GetName() return self._name end
function Widget:GetParent() return self._parent end
function Widget:Show() self._shown = true; if self._scripts.OnShow then self._scripts.OnShow(self) end end
function Widget:Hide() self._shown = false; if self._scripts.OnHide then self._scripts.OnHide(self) end end
function Widget:SetShown(s) if s then self:Show() else self:Hide() end end
function Widget:IsShown() return self._shown end
function Widget:IsVisible() return self._shown end
function Widget:SetText(t) self._text = t; if self._fs then self._fs._text = t end end
function Widget:GetText() return self._text end
function Widget:SetFormattedText(fmt, ...) self._text = string.format(fmt, ...) end
function Widget:GetStringWidth() return #(self._text or "") * 6 end
function Widget:SetFont(path, size, flags)
    assert(type(path) == "string" and type(size) == "number", "bad SetFont args")
    self._font = path; return true
end
function Widget:GetFont() return self._font, 12, "" end
function Widget:SetFontObject(o) self._font = self._font or "OBJ" end
function Widget:SetFontString(fs) self._fs = fs end
function Widget:GetFontString() return self._fs end
function Widget:SetChecked(c) self._checked = c and true or false end
function Widget:GetChecked() return self._checked end
function Widget:Enable() self._enabled = true end
function Widget:Disable() self._enabled = false end
function Widget:SetEnabled(e) self._enabled = e and true or false end
function Widget:IsEnabled() return self._enabled end
function Widget:SetMinMaxValues(a, b) self._min, self._max = a, b end
function Widget:GetMinMaxValues() return self._min, self._max end
function Widget:SetValue(v)
    if self._kind == "Slider" then
        v = math.max(self._min, math.min(self._max, v))
        local old = self._value
        self._value = v
        if old ~= v or true then self:Fire("OnValueChanged", v) end
    else
        self._value = v
    end
end
function Widget:GetValue() return self._value end
function Widget:SetAlpha(a) self._alpha = a end
function Widget:GetAlpha() return self._alpha end
function Widget:SetSize(w, h) self._w, self._h = w, h end
function Widget:SetWidth(w) self._w = w end
function Widget:SetHeight(h) self._h = h end
function Widget:GetWidth() return self._w end
function Widget:GetHeight() return self._h end
function Widget:GetFrameLevel() return 1 end
function Widget:GetNumPoints() return 0 end
function Widget:CreateTexture(name) return NewWidget("Texture", name, self) end
function Widget:CreateFontString(name) return NewWidget("FontString", name, self) end
function Widget:CreateMaskTexture(name) return NewWidget("MaskTexture", name, self) end
function Widget:CreateAnimationGroup() return NewWidget("AnimationGroup", nil, self) end
function Widget:CreateAnimation() return NewWidget("Animation", nil, self) end
function Widget:GetEffectiveScale() return 1 end
function Widget:GetCenter() return 0, 0 end
function Widget:GetPoint() return "CENTER", UIParent, "CENTER", 0, 0 end

function CreateFrame(kind, name, parent, template)
    local w = NewWidget(kind, name, parent)
    if template and name then
        if template:find("OptionsSliderTemplate") then
            NewWidget("FontString", name .. "Low", w)
            NewWidget("FontString", name .. "High", w)
            NewWidget("FontString", name .. "Text", w)
        elseif template:find("UICheckButtonTemplate") then
            NewWidget("FontString", name .. "Text", w)
        end
    end
    if template and template:find("UIPanelButtonTemplate") then
        w._fs = NewWidget("FontString", nil, w)
    end
    return w
end

UIParent = NewWidget("Frame", "UIParent")
Minimap = NewWidget("Frame", "Minimap")
GameTooltip = NewWidget("GameTooltip", "GameTooltip")
UISpecialFrames = {}
StaticPopupDialogs = {}
local popupShown
function StaticPopup_Show(which) popupShown = which; return true end
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
SOUNDKIT = {}
function GetLocale() return LOCALE end
function GetTime() return os.clock() end
function GetAddOnMetadata() return "1.2.0" end
function UnitLevel() return 60 end
function UnitExists() return false end
function UnitGUID() return nil end
function UnitIsDead() return false end
function UnitAffectingCombat() return false end
function UnitClass() return "Warrior", "WARRIOR" end
function IsInGroup() return false end
function IsInRaid() return false end
function GetNumGroupMembers() return 0 end
function IsStealthed() return false end
function PlaySound() end
function PlaySoundFile() end
function GetCursorPosition() return 0, 0 end
function InCombatLockdown() return false end
function hooksecurefunc() end
function tinsert(t, v) table.insert(t, v) end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
SlashCmdList = {}
C_Timer = { After = function(_, fn) fn() end, NewTicker = function() return { Cancel = function() end } end }
C_NamePlate = { GetNamePlates = function() return {} end, GetNamePlateForUnit = function() return nil end }
DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) print("[chat] " .. tostring(msg)) end }
print = print

setmetatable(_G, { __index = function(_, k)
    if type(k) == "string" and k:match("^Unit") or k == "GetSpellInfo" or k == "IsSpellKnown" or k == "GetItemInfo"
        or k == "GetInventoryItemID" or k == "IsUsableSpell" or k == "IsItemInRange" or k == "CheckInteractDistance"
        or k == "GetRealZoneText" or k == "IsInInstance" or k == "GetNumSkillLines" or k == "GetShapeshiftForm" then
        return function() return nil end
    end
    return nil
end })
-- Load addon

AggroMeterOverrides = {}
local addon = assert(loadfile(arg[1] or "AggroMeter.lua"))
addon("AggroMeter", {})

-- Find the event frame and fire load events
local function fireEvent(ev, ...)
    for _, w in ipairs(allFrames) do
        if w._scripts.OnEvent then w._scripts.OnEvent(w, ev, ...) end
    end
end
fireEvent("ADDON_LOADED", "AggroMeter")
fireEvent("PLAYER_LOGIN")
fireEvent("PLAYER_ENTERING_WORLD")

local slash = SlashCmdList.AGGROMETER
assert(slash, "slash command missing")
slash("config")
local cfg = assert(_G.AggroMeterConfigFrame, "config frame not created")
assert(cfg:IsShown(), "config frame not shown")

-- Click every button / checkbox / segment created in the config window (depth-first)
local function isDescendant(w, root)
    local p = w
    while p do
        if p == root then return true end
        p = p._parent
    end
    return false
end

local clicks = 0
local function clickAll()
    local snapshot = {}
    for _, w in ipairs(allFrames) do snapshot[#snapshot + 1] = w end
    for _, w in ipairs(snapshot) do
        if isDescendant(w, cfg) and w ~= cfg and (w._kind == "Button" or w._kind == "CheckButton") then
            if w._kind == "CheckButton" then w._checked = not w._checked end
            w:Fire("OnEnter"); w:Fire("OnClick", "LeftButton"); w:Fire("OnLeave")
            clicks = clicks + 1
        elseif isDescendant(w, cfg) and w._kind == "Slider" then
            w:Fire("OnEnter"); w:Fire("OnMouseWheel", 1); w:Fire("OnMouseWheel", -1)
            w:Fire("OnMouseUp", "RightButton"); w:Fire("OnLeave")
            clicks = clicks + 1
        end
    end
end

for _, lang in ipairs({ "auto", "en", "pt", "es", "fr" }) do
    slash("lang " .. lang)
    clickAll()
    clickAll() -- toggle back
end
print("clicks:", clicks)

-- Reset-all popup path
local popup = StaticPopupDialogs.AGGROMETER_RESET_ALL
assert(popup and popup.OnAccept, "reset popup not defined")
assert(popup.text and popup.button1 and popup.button2, "reset popup strings missing")
popup.OnAccept()
assert(AggroMeterDB.language == "auto", "reset should restore language=auto, got " .. tostring(AggroMeterDB.language))

-- Every visible text must be a string (no nil labels)
local nilTexts = 0
for _, w in ipairs(allFrames) do
    if isDescendant(w, cfg) and (w._kind == "FontString") and w._text ~= nil and type(w._text) ~= "string" then
        nilTexts = nilTexts + 1
    end
end
assert(nilTexts == 0, "non-string label texts: " .. nilTexts)

slash("lang")
slash("lang xx")
slash("help")
print("OK locale=" .. LOCALE .. " language=" .. tostring(AggroMeterDB.language))
slash("lang auto")
cfg:Refresh()
local labels = {}
for _, w in ipairs(allFrames) do
    if isDescendant(w, cfg) and w._kind == "FontString" and type(w._text) == "string" and w._text ~= "" then
        labels[#labels + 1] = w._text
    end
end
print("sample labels:", table.concat(labels, " | ", 1, math.min(#labels, 14)))

-- Flow check: the meter unit is uppercase "M" in every language (bar + preview).
local function collectTexts()
    local out = {}
    for _, w in ipairs(allFrames) do
        if w._kind == "FontString" and type(w._text) == "string" and w._text ~= "" then
            out[#out + 1] = w._text
        end
    end
    return out
end
-- The preview button is the Button that contains the sample StatusBar.
local previewBtn
for _, w in ipairs(allFrames) do
    if w._kind == "StatusBar" and isDescendant(w, cfg) then
        local p = w._parent
        while p do
            if p._kind == "Button" and p._scripts.OnClick then previewBtn = p; break end
            p = p._parent
        end
        if previewBtn then break end
    end
end
slash("meters")
AggroMeterDB.unitSystem = "meters"
local unitFail = 0
for _, lang in ipairs({ "en", "pt", "es", "fr" }) do
    slash("lang " .. lang)
    cfg:Refresh()
    local shown = {}
    -- Cycle the preview (SAFE/CAUTION/DANGER/AGGRO!) until the bar shows a distance.
    for _ = 1, 4 do
        shown = {}
        local barShown = false
        for _, t in ipairs(collectTexts()) do
            if t:find("%d+ M%f[%A]") or t:find("%d+ m%f[%A]") then
                shown[#shown + 1] = t
                if not t:find("^%a+ a ") and not t:find(" at ") then barShown = barShown or t:find("%d+ [Mm]  ") ~= nil end
            end
        end
        if barShown or not previewBtn then break end
        previewBtn._scripts.OnClick(previewBtn, "LeftButton")
    end
    local bad = false
    for _, t in ipairs(shown) do
        if t:find("%d+ m%f[%A]") then bad = true end
    end
    if #shown == 0 then bad = true end
    print(string.format("UNITS lang=%s %s :: %s", lang, bad and "FAIL" or "PASS", table.concat(shown, " | ")))
    if bad then unitFail = unitFail + 1 end
end
if unitFail > 0 then os.exit(1) end
print("UNITS OK")

-- Flow check: alert sounds (Alerts tab Test buttons and /am test).
local soundCalls = {}
PlaySoundFile = function(path, channel) soundCalls[#soundCalls + 1] = { "file", path, channel } end
PlaySound = function(id, channel) soundCalls[#soundCalls + 1] = { "kit", id, channel } end
local function fileExists(p)
    local f = io.open(p, "rb")
    if f then f:close() return true end
    return false
end
local function soundCase(name, setup, action, expect)
    soundCalls = {}
    setup()
    action()
    local got = soundCalls[1]
    local ok
    if expect == nil then
        ok = #soundCalls == 0
    elseif expect[1] == "file" then
        local local_path = got and got[1] == "file" and got[2]:gsub("^Interface\\AddOns\\AggroMeter\\", ""):gsub("\\", "/")
        ok = #soundCalls == 1 and got[2]:find(expect[2], 1, true) ~= nil and got[3] == "Master" and fileExists(local_path)
    else
        ok = #soundCalls == 1 and got[1] == "kit" and got[2] == expect[2]
    end
    local desc = got and (got[1] .. ":" .. tostring(got[2])) or "(silence)"
    print(string.format("SOUND %-34s %s :: %d call(s) %s", name, ok and "PASS" or "FAIL", #soundCalls, desc))
    return ok
end
local function on() AggroMeterDB.alertsEnabled = true; AggroMeterDB.soundEnabled = true; AggroMeterDB.useNativeSounds = false end
local soundFail = 0
local cases = {
    { "test, custom sounds", on, function() slash("test") end, { "file", "Sounds\\margin_danger.ogg" } },
    { "test, built-in WoW sounds", function() on(); AggroMeterDB.useNativeSounds = true end, function() slash("test") end, { "kit", 8959 } },
    { "test, sounds off", function() on(); AggroMeterDB.soundEnabled = false end, function() slash("test") end, nil },
    { "test stealth", on, function() slash("test stealth") end, { "kit", 12867 } },
    { "test stealth, sounds off", function() on(); AggroMeterDB.soundEnabled = false end, function() slash("test stealth") end, nil },
    { "test with alerts muted (/am alerts off)", function() on(); AggroMeterDB.alertsEnabled = false end, function() slash("test") end, { "file", "Sounds\\margin_danger.ogg" } },
}
for _, c in ipairs(cases) do
    if not soundCase(c[1], c[2], c[3], c[4]) then soundFail = soundFail + 1 end
end
-- Same path through the Alerts tab "Test" button(s).
slash("lang en")
cfg:Refresh()
local clickedTest = 0
for _, w in ipairs(allFrames) do
    if w._kind == "Button" and isDescendant(w, cfg) and w._text == "Test" and w._scripts.OnClick then
        clickedTest = clickedTest + 1
        local expect = clickedTest == 1 and { "file", "Sounds\\margin_danger.ogg" } or { "kit", 12867 }
        if not soundCase("Alerts tab Test button #" .. clickedTest, on, function() w._scripts.OnClick(w, "LeftButton") end, expect) then
            soundFail = soundFail + 1
        end
    end
end
if clickedTest ~= 2 then print("SOUND Alerts tab Test buttons found: " .. clickedTest .. " (expected 2) FAIL"); soundFail = soundFail + 1 end
if soundFail > 0 then os.exit(1) end
print("SOUND OK")
