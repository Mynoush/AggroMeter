<p align="center">
  <img src="docs/screenshots/hero_banner.png" alt="AggroMeter: Nameplate Proximity & Pull-Radius Bar for World of Warcraft">
</p>

<p align="center">
  <a href="https://github.com/Mynoush/AggroMeter/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/Mynoush/AggroMeter?style=flat-square&label=release&labelColor=10141b&color=f0b43c"></a>
  <img alt="WoW Forever 1.60.1" src="https://img.shields.io/badge/WoW_Forever-1.60.1-f0b43c?style=flat-square&labelColor=10141b">
  <img alt="English, Portuguese, Spanish and French" src="https://img.shields.io/badge/language-EN_%7C_PT--BR_%7C_ES_%7C_FR-26cc40?style=flat-square&labelColor=10141b">
  <a href="LICENSE"><img alt="MIT license" src="https://img.shields.io/badge/license-MIT-9ba7b6?style=flat-square&labelColor=10141b"></a>
</p>

<p align="center">
  <a href="https://github.com/Mynoush/AggroMeter/releases/latest"><b>Download</b></a>
  &nbsp;|&nbsp;
  <a href="https://mynoush.github.io/AggroMeter/"><b>Website & interactive demo</b></a>
  &nbsp;|&nbsp;
  <a href="https://www.curseforge.com/wow/addons/aggrometer-proximity-bar"><b>CurseForge</b></a>
</p>

**AggroMeter** puts a safety-margin bar under every hostile nameplate, showing how many yards (or meters) you can still walk before that mob pulls. No more guessing in Hardcore runs, caves, crowded quest hubs, or while sneaking past a camp.

<p align="center">
  <img src="docs/screenshots/demo.gif" alt="Top-down demo: the player walks toward a mob, the bar goes from green to amber to red, then AGGRO!" width="800">
  <br>
  <sub>Recorded from the <a href="https://mynoush.github.io/AggroMeter/">interactive demo</a>, which uses the addon's radius and colour rules with typical range steps (the pull is simulated at the radius; in game AGGRO! appears when the mob actually engages you). Try it with your own level difference, stealth, and units.</sub>
</p>

---

## Reading the bar

The number is your **safety margin**, not the raw distance. A mob's aggro radius starts at **20 yd** and grows or shrinks one yard per level of difference (between 5 and 45); AggroMeter subtracts that radius from your measured range. WoW only reports range in steps, so the bar shows a span like `5-8 yd  Range 22 yd` when it can't be exact.

<img src="docs/screenshots/bar_states.png" alt="Four bar states: Safe (green), Caution (amber), Danger, and AGGRO! with two warning dots" width="520">

Specific NPCs can get their own radius in `AggroMeter_Overrides.lua`. While a Rogue is in **Stealth** or a Druid in **Prowl**, a tighter detection estimate is used.

> [!NOTE]
> WoW addons don't receive exact coordinates or server-side aggro radii. AggroMeter estimates the margin from Blizzard's legal item, spell and interaction range checks, plus level-difference and stealth heuristics. Treat it as an awareness aid, especially on **Hardcore** characters, patrols, social pulls, or scripted NPCs with special detection.

---

## What it looks like in game

![In-game: approaching a Trogg Berserk with a green margin bar, then the AGGRO! indicator](docs/screenshots/showcase_en.png)

<details>
<summary><b>Portuguese (PT-BR) and meters</b></summary>

![AggroMeter em jogo, em português e metros](docs/screenshots/showcase_pt.png)

</details>

---

## Everything you can change in `/am config`

Open it with `/am config`, **Esc → Options → AddOns → AggroMeter**, or a left-click on the minimap / floating button.

<table>
<tr>
<td valign="top" width="50%">

### Pull alerts
- Center-screen `AGGRO! - Mob Name` alert, plus a flashing red pull indicator on the nameplate
- **Keep `AGGRO!` on Bar in Group** while the mob targets you
- Unit-aware, localized 5 yd / 5 m target proximity banner
- Bundled alert tones or **Use WoW Native Sounds Only**
- **Test Alert & Sound** button; real alerts are muted while dead or a ghost

### Stealth model
- Reduced detection radius for Rogue **Stealth** and Druid **Prowl**
- A crimson `!` with a native WoW sound when you're about to be seen
- **Test Stealth Cue (!)** button

</td>
<td valign="top" width="50%" rowspan="2">

<img src="docs/screenshots/settings_gui.jpg" alt="AggroMeter settings window" width="100%">

Four tabs: **General**, **Bar**, **Alerts**, **Visibility**, with a master switch in the header, an always-visible live preview that highlights what you change, hover tooltips, **Reset tab** and **Reset all** (with confirmation). **Yards / Meters** and **Auto / EN / PT / ES / FR** selectors.

</td>
</tr>
<tr>
<td valign="top">

### Your look
- **Live preview** above the tabs, always visible: each change is outlined in gold with a badge showing the new value; click it to cycle `SAFE → CAUTION → DANGER → AGGRO!`
- **41+ bar textures** and **23+ fonts**, with `LibSharedMedia-3.0` import, grid pickers and `<` / `>` cyclers
- **Outline**, **Bold**, **Shadow** and **Mono** text flags
- Width, height, scale, Y offset, font size, **25–100% opacity**, **above or below** the nameplate
- **Compact Text** (margin only), **Smooth Bar Motion**, **Fill Bar on Danger**

### Less clutter
- Hide bars on mobs fighting **you**, **your group**, or **other players**
- **Focus on Target**: target, mouseover and DANGER mobs stay bright, others dim to 55%
- Hide distant safe mobs
- **5–60 Hz** updates (default 25), zero per-frame allocations, instant scan on login and `/reload`
- Custom icon in the AddOns list, Addon Compartment, minimap ring and a draggable quick button (left-click: settings, right-click: on/off)

</td>
</tr>
</table>

---

## Install

1. Download the [latest release](https://github.com/Mynoush/AggroMeter/releases/latest) (or get it from [CurseForge](https://www.curseforge.com/wow/addons/aggrometer-proximity-bar)).
2. Place the `AggroMeter` folder in `World of Warcraft\_...\Interface\AddOns\AggroMeter\`.
3. Type `/reload`, then `/am config` to customize. Bars appear on visible hostile nameplates right away.

> [!IMPORTANT]
> **Enemy Nameplates** must be enabled in game (default key: `V`).

Upgrading from the older AggroWarning addon? Keep it enabled for AggroMeter's first load and your settings are imported automatically; you can remove it afterwards.

---

## Slash commands

Use `/am` or `/aggrometer`. Toggles accept `on` or `off`; without it they flip the current value. `/am help` lists everything in game.

| Command | Description |
| :--- | :--- |
| `/am config` *(or `ui`, `menu`, `options`)* | Open or close the Settings window |
| `/am on` / `/am off` | Enable or disable AggroMeter |
| `/am unit [meters\|yards]` | Switch readout and alerts between **Meters (`M`)** and **Yards (`yd`)** |
| `/am lang [auto\|en\|pt\|es\|fr]` | Language of menus, alerts and bar labels: **Auto** (game client), **English**, **Portuguese**, **Spanish** or **French** |
| `/am text` | Toggle distance text inside nameplate bars |
| `/am compact [on\|off]` | Toggle margin-only compact bar text |
| `/am status [on\|off]` | Toggle `SAFE` / `CAUTION` / `DANGER` prefix before distance |
| `/am pos [below\|above]` | Anchor the bar below or above the enemy nameplate |
| `/am alpha <0.25-1.00>` | Set bar opacity (`0.25` to `1.00`) |
| `/am warning [on\|off]` | Toggle 5 m / 5 yd target proximity countdown banner |
| `/am alerts [all\|icon\|off]` | Cycle alert mode (`all`, `icon`, `off`) |
| `/am sound [on\|off]` | Toggle warning sound cues |
| `/am nativesound [on\|off]` | Use built-in WoW SoundKits only |
| `/am test [stealth]` | Preview the center proximity banner + audio (or stealth `!` cue) |
| `/am pullalert [on\|off]` | Toggle center-screen `AGGRO!` pull banner |
| `/am stealthnotice [on\|off]` | Toggle Rogue/Druid stealth red `!` detection alert |
| `/am scale <0.75-1.50>` | Set bar widget scale |
| `/am width <80-220>` | Set bar width in pixels |
| `/am height <4-20>` | Set bar height in pixels |
| `/am offsety <-50 to 50>` | Set vertical bar offset relative to the nameplate |
| `/am fontsize <6-24>` | Set bar font size |
| `/am font <friz\|arial\|morpheus\|skurri\|2002\|2002b\|friends\|nimrod\|path>` | Set bar font |
| `/am rate <5-60>` | Set update frequency in Hz (default `25`) |
| `/am invert [on\|off]` | Toggle Fill Bar on Danger mode |
| `/am smooth [on\|off]` | Toggle smooth fill & color animation |
| `/am dim [on\|off]` | Toggle Focus on Target (dims non-target safe bars to 55%) |
| `/am hidefar [on\|off]` | Toggle hiding bars on distant safe mobs |
| `/am hideself [on\|off]` | Hide bar on mobs already fighting you/your pet |
| `/am hidegroup [on\|off]` | Hide bar on mobs already fighting your party/raid |
| `/am hideother [on\|off]` | Hide bar on mobs tapped/pulled by players outside your group |
| `/am keepaggro [on\|off]` | Keep red `AGGRO!` indicator active in party/raid while mob targets you |
| `/am debug` / `/am reload` | Print target range diagnostics or refresh spell/item range tables |

---

## License, inspiration & third-party notices

- **License:** Released under the **MIT License** (`Copyright (c) 2026 Mynou`). See `LICENSE`.
- **Visual Inspiration:** Nameplate bar styling aesthetics and typography choices were visually inspired by **Platynator** (by *plusmouse*) and the World of Warcraft `LibSharedMedia-3.0` community ecosystem.
- **Distance-Range Item Data:** Derived from [LibRangeCheck-3.0](https://github.com/WeakAuras/LibRangeCheck-3.0) by The WoWUIDev Community (MIT License).
- **Fonts, Media & Rights-Holder Notice:** Bundled fonts come from open-source font libraries (`SIL OFL 1.1` / `Apache 2.0`), and stealth detection cues play native WoW client SoundKits. AggroMeter is free and non-commercial under Blizzard Entertainment's AddOn policy; no ownership is claimed over third-party assets or trademarks. Full notices and the takedown contact procedure are in `THIRD_PARTY_NOTICES.txt` (or via [GitHub Issues](https://github.com/Mynoush/AggroMeter/issues)).

<p align="center"><sub>Not affiliated with Blizzard Entertainment. Found a bug or want a feature? <a href="https://github.com/Mynoush/AggroMeter/issues">Open an issue</a>.</sub></p>
