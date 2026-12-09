# Changelog

All notable changes to **AggroMeter** will be documented in this file.

---

## [1.2.0] - Settings Redesign & Spanish/French

### Settings window redesign
- **New layout:** four tabs by intent (**General**, **Bar**, **Alerts**, **Visibility**) instead of three mixed ones. Bar behavior options moved out of the typography card, minimap/floating buttons moved to General, and the update rate moved to an Advanced section.
- **Master switch in the header:** enable/disable now sits next to the title on every tab; when off, the window dims and the preview says so.
- **Bigger, fixed live preview:** the preview is always visible above the tabs, drawn 1.35x larger. Changing any setting shows a small badge with the setting and its new value.
- **Clear choices:** unit, language, bar position, text outline and update speed are now segmented controls (the active option is highlighted) instead of buttons that mixed the current state and the action in one label.
- **Text outline** is one None / Thin / Thick choice (replaces the overlapping Outline + Bold checkboxes); "Mono" is now "Pixel text".
- **Dependencies are visible:** "State prefix" and "Margin only" are indented under "Show distance" and disabled while it is off; same for "Built-in WoW sounds" under "Play alert sounds".
- **Safer reset:** "Reset all..." asks for confirmation; a new "Reset tab" restores only the current tab. The redundant Close button was replaced by a "Changes save automatically" note.
- **Sliders:** mouse wheel adjusts one step, right-click restores the default; min/max labels removed.
- **Visual identity:** slate and gold flat buttons replace the red Blizzard buttons; the title and section headers use the bundled Prototype font, with the addon icon and version in the header.

### Sounds
- **Custom alert sounds are audible again:** the bundled `margin_*.ogg` files peaked around -32 dBFS (barely audible in game); they are now about 29 dB louder, keeping the soft < mid < danger order.
- **"Play alert sounds" off now also silences the Test buttons** and `/am test`, so a test matches what you will hear.

### Languages
- **Spanish and French** added to menus, bar labels, alerts and tooltips.
- **Auto language (new default):** follows the game client (ptBR/ptPT, esES/esMX, frFR, otherwise English). Existing saved choices are kept.
- Bar state words (SAFE / CAUTION) are now translated in every language.
- Missing translations fall back to English instead of breaking.
- `/am lang [auto|en|pt|es|fr]`; with no argument it cycles through them.
- Strings live in `tools/locales.py`; `python3 tools/gen_locales.py` regenerates the Lua table.

### Fixes
- **AggroWarning import:** The `.toc` now lists AggroWarning as an optional dependency, so it loads first and its settings are actually imported on AggroMeter's first load.
- **Stale danger background:** Bars whose distance becomes unreadable now reset to the neutral background instead of keeping a previous red danger/aggro state.
- **Recycled nameplates:** A nameplate reused for a new mob no longer inherits the previous mob's `AGGRO!` flash or bar animation.
- **Test Stealth Cue:** The `Test Stealth Cue (!)` button and `/am test stealth` now stay visible for the full preview instead of being hidden on the next update when the player is not stealthed.
- **`/am debug`:** No longer errors when the nameplate API is unavailable.
- **Settings window sync:** Slash commands now refresh the settings window when it is open.

### Performance
- Item range checks back off for 0.5s on units where no range item is readable, instead of re-scanning every item on every update.
- The target proximity alert reuses the target nameplate's measurement instead of range-checking the target twice per update.
- Group-combat detection skips the party/raid threat scan for mobs that are not in combat.
- `SPELLS_CHANGED` bursts trigger a single spellbook rescan.
- Stealth pre-detection tracking no longer allocates new tables on every update.

### Code quality
- Slash commands are table-driven (`/am <toggle> [on|off]`, `/am <setting> <value>`); `/am help` now lists every command.
- Shared helpers for hiding rows, aggro circles, row alpha and enabling/disabling the addon.
- The addon version is read from the `.toc` metadata.

---

## [1.1.0] - Live Preview, Custom Icon, Native Options & Performance Upgrade

### New Features
- **Interactive Live Preview (`/am config`):** Added a real-time enemy nameplate preview inside the **Appearance** tab that reflects every font, texture, opacity, dimension, anchor position, compact-text, invert, unit, and language change immediately. Click the preview bar to cycle **SAFE → CAUTION → DANGER → AGGRO!**.
- **Bar Anchor Position (`Below` / `Above`):** Added option to place the AggroMeter bar either **Below Nameplate** or **Above Nameplate** (`/am pos [below|above]` or in Settings).
- **Bar Opacity Slider (`25%–100%`):** Added configurable base transparency for nameplate bars (`/am alpha <0.25-1.00>` or in Settings).
- **Compact Text Mode (Margin Only):** Added toggle to show only remaining safety margin on bars without repeating total aggro radius (`/am compact [on|off]`).
- **`LibSharedMedia-3.0` StatusBar Textures:** Expanded texture discovery to import custom `statusbar` textures registered by other addons via `LibSharedMedia-3.0` alongside the 41 built-in bar styles.
- **Test Alert & Test Stealth Cue Buttons:** Added **`Test Alert & Sound`** and **`Test Stealth Cue (!)`** buttons in the **Alerts & Text** tab (plus `/am test [stealth]`).
- **WoW Native Sound Option & Zero-Copyright Stealth Audio:** Removed `Sounds\stealth_notice.ogg` and switched stealth pre-detection cues to World of Warcraft's built-in SoundKit alerts, plus added a **Use WoW Native Sounds Only** toggle (`/am nativesound [on|off]`).
- **Custom AddOn Icon & Blizzard Options Integration:**
  - Bundled `Media\Textures\icon.tga` for the WoW AddOns list (`## IconTexture:`), Addon Compartment button (`## AddonCompartmentFunc:`), floating button, and circular-masked minimap button.
  - Registered an entry under WoW's native **Options → AddOns → AggroMeter** menu with a shortcut to open Settings.

### Fixes & Performance
- **Unit-Aware & Bilingual Proximity Banner:** Fixed the 5 yd / 5 m target proximity alert banner to respect the chosen unit (**Yards `yd`** vs **Meters `M`**) and **English / PT-BR** localization (`ALERTA DE AGGRO`).
- **Zero-Allocation Nameplate Updates:** Reused `row.lastSnapshot` tables in-place inside `UpdateRow` to eliminate per-frame garbage collection allocations during `25–60 Hz` polling.
- **Immediate Scan After `/reload`:** Added `PLAYER_ENTERING_WORLD` handling and `ScanVisibleNameplates()` so bars appear right away on visible hostile nameplates after login or `/reload`.
- **Complete Reset Defaults:** Clicking **Reset Defaults** now restores all `v1.1.0` controls, alert toggles, minimap angle, and floating button screen position.

---

## [1.0.0] - Initial Public Release

- **Core Nameplate Proximity & Pull-Margin Engine:**
  - Real-time safety-margin bar attached to hostile enemy nameplates with progressive **Green → Amber → Red** state colors.
  - Level-difference radius scaling plus per-NPC override support via `AggroMeter_Overrides.lua`.
  - Dedicated **Rogue Stealth / Druid Prowl** reduced detection model and crimson `!` pre-detection alert.
  - Target 5 m / 5 yd countdown banner and center-screen `AGGRO! - Mob Name` pull alert, with automatic suppression while dead or a ghost.
- **Full 3-Tab Settings UI (`/am config`):**
  - **Appearance**, **Alerts & Text**, and **Visibility** tabs with hover tooltips and **Reset Defaults**.
  - **41 StatusBar textures** (`Media\Textures\` + `Media\Textures\Styles\` + WoW built-in bars; bar styling visually inspired by Platynator) with visual grid preview and `<` / `>` cyclers.
  - **23 fonts** (`Media\Fonts\` + WoW built-in fonts) plus `LibSharedMedia-3.0` integration and **Outline**, **Bold**, **Shadow**, and **Mono** toggles.
  - **Smooth Bar Motion**, **Fill Bar on Danger** (`invertBar`), configurable **Width / Height / Scale / Y-Offset / Font Size**, and **5–60 Hz** update rate (default `25 Hz`).
- **Quick-Access Controls & Declutter Filters:**
  - Draggable **Minimap Button** and **Floating Quick-Access Button** (`Left-Click`: Config, `Right-Click`: Enable/Disable).
  - Nameplate `AGGRO!` flash and **Keep `AGGRO!` on Bar in Group** option.
  - Independent combat filters (My Combat / Group Combat / Others' Combat), **Focus on Target** (`fadeNonTarget`), and **Hide Far Safe Mobs** (`hideFarMobs`).
- **Units & Bilingual Support:**
  - Instant **Yards (`yd`) / Meters (`M`)** switch and full **English (`en`) / Portuguese (`pt`)** localization.
- **Packaging & Licensing:**
  - Open-source release under the **MIT License** (`LICENSE`) with automatic legacy `AggroWarningDB` preference import on first load.
