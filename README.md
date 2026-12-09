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

**Stop body-pulling mobs you never saw coming.** AggroMeter puts a safety-margin bar under every hostile nameplate that tells you how many yards (or meters) you can still walk before that mob pulls. It's built for Hardcore runs, stealth routes, caves and crowded quest hubs, and it speaks **English, Portuguese, Spanish and French** out of the box.

<p align="center">
  <img src="docs/screenshots/demo.gif" alt="Top-down demo: the player walks toward a Ridge Boar; the bar goes from green to amber, then AGGRO! when the player crosses its aggro radius" width="800">
  <br>
  <sub>Recorded from the <a href="https://mynoush.github.io/AggroMeter/">interactive demo</a>, which applies the addon's radius and colour rules. Try it with your own level difference, stealth and units. In game, AGGRO! appears when the mob actually engages you.</sub>
</p>

## Why players install it

- **See the pull radius before you cross it.** Every hostile nameplate gets a bar that shows the room you have left, not the raw distance. The aggro radius scales with the level difference, so a mob 5 levels above you is treated very differently from a grey one.
- **Four states you read at a glance.** Green while you're safe, fading to amber as you close in, red `DANGER` at the estimated radius, and `AGGRO!` the moment the mob engages you. Turn on the state prefix to also see `SAFE` or `CAUTION` (from 8 yards) next to the number.
- **Alerts that reach you.** A center-screen `AGGRO! - Mob Name` banner, a 5 yd / 5 m countdown for your target, and alert sounds you can actually hear in game.
- **Made for Rogues and Druids.** In Stealth or Prowl the bar switches to a tighter detection estimate and a red `!` warns you as you get close.
- **Settings you can see.** A four-tab window with a live nameplate preview that updates as you change anything. 41+ bar textures, 23+ fonts and `LibSharedMedia-3.0` support let it match the rest of your UI.
- **Quiet when it should be.** Hide bars on mobs already fighting you, your group or other players, dim the ones you aren't targeting, and hide far, safe mobs.
- **Light on your frame rate.** 5 to 60 updates per second (25 by default) with no per-frame allocations.

---

## Plays in your language

AggroMeter is fully translated into **four languages**, and by default (**Auto**) it follows your game client, so most players never have to touch a setting. Portuguese (PT-BR or PT-PT client), Spanish (ES-ES or ES-MX client) and French clients get their language on first load; every other client gets English.

| | English | Português (BR) | Español | Français |
| :--- | :--- | :--- | :--- | :--- |
| **Safe** | `SAFE` | `SEGURO` | `SEGURO` | `SÛR` |
| **Getting close** | `CAUTION` | `ATENÇÃO` | `CUIDADO` | `PRUDENCE` |
| **At the radius** | `DANGER` | `PERIGO` | `PELIGRO` | `DANGER` |
| **Range label** | `Range` | `Dist.` | `Alcance` | `Portée` |
| **5 yd countdown banner** | `AGGRO ALERT` | `ALERTA DE AGGRO` | `ALERTA DE AGGRO` | `ALERTE AGGRO` |

The translation covers the settings window, every tooltip, the bar text, the alert banners, the minimap and floating button tooltips and the login message. Language and distance unit are separate choices, so you can play in English with meters or in French with yards. Switch any time in **General** or with `/am lang [auto|en|pt|es|fr]`.

---

## What's new in 1.2.0

| Area | Change |
| :--- | :--- |
| **Spanish and French** | Two new languages next to English and Portuguese. **Auto** (new default) follows the game client, and bar words such as `SAFE` and `CAUTION` are translated too. |
| **Settings window** | Rebuilt around four tabs (**General**, **Bar**, **Alerts**, **Visibility**), with a master on/off switch in the header and a footer note that changes save automatically. |
| **Live preview** | Always visible above the tabs and drawn larger. Each change shows a small badge with the setting and its new value, and the sample bar always fits. |
| **Clearer controls** | Segmented choices for unit, language, bar position, text outline and update speed. Dependent options are indented and disabled while their parent is off. |
| **Safer resets** | **Reset tab** restores only the current tab; **Reset all...** asks for confirmation. Sliders step with the mouse wheel and reset with a right-click. |
| **Sounds** | Bundled alert tones are about 29 dB louder and audible in game. Turning sounds off also silences the **Test** buttons and `/am test`. |

Full history in the [changelog](CHANGELOG.md).

---

## Reading the bar

The number is your **safety margin**, not the raw distance. A mob's aggro radius starts at **20 yd** and changes by one yard per level of difference (between 5 and 45). The bar is green with plenty of room, fades to amber as the margin drops below about 15 yards, counts as `CAUTION` from 8 yards (shown as text when the state prefix is on) and turns red with `DANGER` at the estimated radius. WoW only reports range in steps, so the bar shows a span such as `5-8 yd  Range 22 yd` when it can't be exact.

<img src="docs/screenshots/bar_states.png" alt="Four bar states: Safe (green), Caution (amber), Danger, and AGGRO! with two warning dots" width="520">

Specific NPCs can have their own radius in `AggroMeter_Overrides.lua`. While a Rogue is in **Stealth** or a Druid in **Prowl**, a tighter detection estimate is used.

> [!NOTE]
> WoW addons don't receive exact coordinates or server-side aggro radii. AggroMeter estimates the margin from Blizzard's item, spell and interaction range checks, plus level-difference and stealth rules. Treat it as an awareness aid, especially on **Hardcore** characters, near patrols, social pulls, or scripted NPCs with special detection.

---

## In game

![In game: approaching a Trogg Berserk with a green margin bar, then the AGGRO! indicator](docs/screenshots/showcase_en.png)

The same scene in Portuguese with meters:

![AggroMeter em jogo, em português e metros](docs/screenshots/showcase_pt.png)

---

## Settings (`/am config`)

Open the window with `/am config`, **Esc → Options → AddOns → AggroMeter**, or a left-click on the minimap or floating button (right-click turns the addon on or off). Hover any option for a tooltip.

| Tab | What you set there |
| :--- | :--- |
| **General** | Distance unit (yards or meters), language (Auto, EN, PT, ES, FR), minimap and floating buttons, update speed |
| **Bar** | Position above or below the nameplate, vertical offset, width, height, scale, opacity, font and size, texture, outline (None, Thin, Thick), shadow, pixel text, bar text and state prefix, compact margin-only text, smooth motion, fill on danger |
| **Alerts** | 5 yd / 5 m target countdown, center-screen pull banner, stealth `!` cue, alert sounds or built-in WoW sounds only, `AGGRO!` flash on the nameplate, keep `AGGRO!` while grouped, with **Test** buttons |
| **Visibility** | Hide bars on mobs already fighting you, your group or other players; dim mobs that aren't your target to 55%, except your target, mouseover and DANGER mobs; hide far, safe mobs |

The live preview above the tabs shows a sample nameplate with your current style. Click it to cycle `SAFE → CAUTION → DANGER → AGGRO!`.

---

## Install

1. Download the [latest release](https://github.com/Mynoush/AggroMeter/releases/latest) or get it from [CurseForge](https://www.curseforge.com/wow/addons/aggrometer-proximity-bar).
2. Put the `AggroMeter` folder in `World of Warcraft\_forever_\Interface\AddOns\`.
3. Restart the game (a new install needs it), then open `/am config`.

> [!IMPORTANT]
> **Enemy Nameplates** must be on in game (default key: `V`).

Coming from the older AggroWarning addon? Keep it enabled for AggroMeter's first load and your settings are imported automatically. You can remove it afterwards.

---

## Slash commands

Use `/am` or `/aggrometer`. Toggles accept `on` or `off`; without it they flip the current value. `/am help` lists everything in game.

<details open>
<summary><b>General</b></summary>

| Command | What it does |
| :--- | :--- |
| `/am config` | Open or close the settings window (also `ui`, `menu`, `options`) |
| `/am on` / `/am off` | Turn AggroMeter on or off |
| `/am unit [meters\|yards]` | Switch between meters (`M`) and yards (`yd`) |
| `/am lang [auto\|en\|pt\|es\|fr]` | Language of menus, alerts and bar text; no argument cycles |
| `/am rate <5-60>` | Updates per second (default `25`) |

</details>

<details>
<summary><b>Bar look</b></summary>

| Command | What it does |
| :--- | :--- |
| `/am pos [below\|above]` | Bar below or above the nameplate |
| `/am offsety <-50 to 50>` | Move the bar up or down |
| `/am width <80-220>` / `/am height <4-20>` | Bar size in pixels |
| `/am scale <0.75-1.50>` | Bar scale |
| `/am alpha <0.25-1.00>` | Bar opacity |
| `/am fontsize <6-24>` | Text size |
| `/am font <friz\|arial\|morpheus\|skurri\|2002\|2002b\|friends\|nimrod\|path>` | Text font, by name or file path |
| `/am text` / `/am status` / `/am compact` | Show the text, the `SAFE` / `CAUTION` prefix, or the margin only |
| `/am smooth` / `/am invert` | Smooth motion; fill the bar as danger grows |

</details>

<details>
<summary><b>Alerts and sounds</b></summary>

| Command | What it does |
| :--- | :--- |
| `/am alerts [all\|icon\|off]` | Alert mode: visuals and sound, visuals only, or off |
| `/am warning` | 5 yd / 5 m countdown banner for your target |
| `/am pullalert` | Center-screen `AGGRO!` banner when a mob engages you |
| `/am stealthnotice` | Red `!` cue for Rogue Stealth and Druid Prowl |
| `/am sound` / `/am nativesound` | Alert sounds; use built-in WoW sounds only |
| `/am keepaggro` | Keep `AGGRO!` on the bar in a group while the mob targets you |
| `/am test [stealth]` | Preview the proximity banner and sound, or the stealth cue |

</details>

<details>
<summary><b>Visibility and tools</b></summary>

| Command | What it does |
| :--- | :--- |
| `/am hideself` / `/am hidegroup` / `/am hideother` | Hide bars on mobs fighting you, your group, or other players |
| `/am dim` | Dim mobs that aren't your target to 55% — your target, mouseover and DANGER mobs stay at full opacity |
| `/am hidefar` | Hide far, safe mobs |
| `/am debug` / `/am reload` | Range diagnostics for your target; rescan nameplates and range tables |

</details>

---

## License, inspiration & third-party notices

- **License:** Released under the **MIT License** (`Copyright (c) 2026 Mynou`). See `LICENSE`.
- **Visual Inspiration:** Nameplate bar styling aesthetics and typography choices were visually inspired by **Platynator** (by *plusmouse*) and the World of Warcraft `LibSharedMedia-3.0` community ecosystem.
- **Distance-Range Item Data:** Derived from [LibRangeCheck-3.0](https://github.com/WeakAuras/LibRangeCheck-3.0) by The WoWUIDev Community (MIT License).
- **Fonts, Media & Rights-Holder Notice:** Bundled fonts come from open-source font libraries (`SIL OFL 1.1` / `Apache 2.0`), and stealth detection cues play native WoW client SoundKits. AggroMeter is free and non-commercial under Blizzard Entertainment's AddOn policy; no ownership is claimed over third-party assets or trademarks. Full notices and the takedown contact procedure are in `THIRD_PARTY_NOTICES.txt` (or via [GitHub Issues](https://github.com/Mynoush/AggroMeter/issues)).

<p align="center"><sub>Not affiliated with Blizzard Entertainment. Found a bug or want a feature? <a href="https://github.com/Mynoush/AggroMeter/issues">Open an issue</a>.</sub></p>
