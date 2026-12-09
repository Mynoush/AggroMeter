# FEATURE_MAP

How each user flow is checked. Scripts run with `lua5.1 verification/ui_harness.lua AggroMeter.lua` (a WoW API mock; exit 0 = pass). Set `WOW_LOCALE` (enUS, ptBR, esES, frFR, deDE) to test another client language. Final sign-off is always in game.

| Flow | Where the user starts | Steps (as the user does it) | Observable result | Script | Last check |
|---|---|---|---|---|---|
| Open settings | `/am config`, minimap or floating button | Open the window, switch tabs | Window with General / Bar / Alerts / Visibility tabs, no Lua errors | verification/ui_harness.lua | 2026-12-09 |
| Change language | General tab, Language segment, or `/am lang <auto/en/pt/es/fr>` | Pick a language | All labels switch; unknown keys fall back to English | verification/ui_harness.lua | 2026-12-09 |
| Meter unit label | General tab, Distance unit = m | Pick meters, then any language | Bar and labels show uppercase `M` (e.g. `14 M  Range 18 M`) in every language | verification/ui_harness.lua (UNITS lines) | 2026-12-09 |
| Reset all | Footer "Reset all..." | Confirm the popup | Defaults restored, language back to Auto | verification/ui_harness.lua | 2026-12-09 |
| Alert sounds | Alerts tab: "Play alert sounds", "Built-in WoW sounds", Test buttons; `/am test`, `/am test stealth` | Toggle sound options, press Test | Custom: plays Sounds/margin_danger.ogg on Master; built-in: WoW sound 8959 (stealth 12867); sounds off: banner only, silent | verification/ui_harness.lua (SOUND lines) | 2026-12-09 |
| Sound files audible | Sounds/*.ogg | Press Test with custom sounds | Peak level at least -12 dBFS | verification/sound_levels.sh | 2026-12-09 |
