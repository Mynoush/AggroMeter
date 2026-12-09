![AggroMeter Hero Banner](https://raw.githubusercontent.com/Mynoush/AggroMeter/main/docs/screenshots/hero_banner.png)

**Stop body-pulling mobs you never saw coming.** AggroMeter puts a safety-margin bar under every hostile nameplate that estimates how many yards (or meters) you can still walk before that mob pulls, from the level difference and the game's range checks. It's built for Hardcore runs, stealth routes, caves and crowded quest hubs, and it speaks **English, Portuguese, Spanish and French** out of the box.

> **Important:** Make sure **Enemy Nameplates** are turned on in game (`V` by default). Type `/am config`, open **Esc → Options → AddOns → AggroMeter**, or left-click the AggroMeter icon on your minimap or screen to customize every detail.

![AggroMeter demo: walking toward a Ridge Boar, the bar goes from green to amber, then AGGRO!](https://raw.githubusercontent.com/Mynoush/AggroMeter/main/docs/screenshots/demo.gif)

*Recorded from the [interactive demo](https://mynoush.github.io/AggroMeter/), which uses the addon's radius and colour rules with typical range steps. In game, the steps depend on your items, spells and race, and AGGRO! appears when the mob actually engages you.*

---

## Why Players Install It

* **See the pull radius before you cross it.** Every hostile nameplate gets a bar that shows the room you have left, not the raw distance. The aggro radius scales with the level difference, so a mob 5 levels above you is treated very differently from a grey one.
* **Four states you read at a glance.** Green while you're safe, fading to amber as you close in, red `DANGER` at the estimated radius, and `AGGRO!` the moment the mob engages you. Turn on the state prefix to also see `SAFE` or `CAUTION` (from 8 yards) next to the number.
* **Alerts that reach you.** A center-screen `AGGRO! - Mob Name` banner, a 5 yd / 5 m countdown for your target, and alert sounds you can actually hear in game.
* **Made for Rogues and Druids.** In Stealth or Prowl the bar switches to a tighter detection estimate and a red `!` warns you as you get close.
* **Settings you can see.** A four-tab window with a live nameplate preview that updates as you change anything. 41+ bar textures, 23+ fonts and `LibSharedMedia-3.0` support let it match the rest of your UI.
* **Quiet when it should be.** Hide bars on mobs already fighting you, your group or other players, dim the ones you aren't targeting, and hide far, safe mobs.
* **Light on your frame rate.** 5 to 60 updates per second (25 by default) with no per-frame allocations.

---

## Plays in Your Language

AggroMeter is fully translated into **four languages**, and by default (**Auto**) it follows your game client, so most players never have to touch a setting. Portuguese (PT-BR or PT-PT client), Spanish (ES-ES or ES-MX client) and French clients get their language on first load; every other client gets English.

* **English:** `SAFE` · `CAUTION` · `DANGER` · `Range`
* **Português (BR):** `SEGURO` · `ATENÇÃO` · `PERIGO` · `Dist.`
* **Español:** `SEGURO` · `CUIDADO` · `PELIGRO` · `Alcance`
* **Français:** `SÛR` · `PRUDENCE` · `DANGER` · `Portée`

The translation covers the settings window, every tooltip, the bar text, the alert banners, the minimap and floating button tooltips and the login message. Language and distance unit are separate choices, so you can play in English with meters or in French with yards. Switch any time in **General** or with `/am lang [auto|en|pt|es|fr]`.

---

## What's New in 1.2.0

* **Spanish & French:** Two new languages next to English and Portuguese. The new **Auto** setting (default) follows your game client, and bar words such as `SAFE` and `CAUTION` are translated too.
* **Redesigned Settings Window:** Four tabs by intent (**General**, **Bar**, **Alerts**, **Visibility**), a master on/off switch in the header, and changes that save automatically.
* **Bigger, Always-Visible Live Preview:** A sample nameplate sits above the tabs and shows a small badge with each setting you change and its new value.
* **Clearer Controls:** Segmented choices for unit, language, bar position, text outline (**None / Thin / Thick**) and update speed. Dependent options are indented and disabled while their parent is off.
* **Safer Resets:** **Reset tab** restores only the current tab; **Reset all...** asks for confirmation. Sliders step with the mouse wheel and reset with a right-click.
* **Audible Alert Sounds:** The bundled alert tones are now about 29 dB louder. Turning sounds off also silences the **Test** buttons and `/am test`.

---

## Reading the Bar

The number is your **safety margin**, not the raw distance. A mob's aggro radius starts at **20 yd** and changes by one yard per level of difference (between 5 and 45). While you're in Rogue Stealth or Druid Prowl, the estimate starts at **5 yd** instead and can go down to 0.

* **Green** — Comfortable safety margin remaining.
* **Amber** — Getting close: the colour fades from green to amber as the margin drops below about 15 yards (`CAUTION` from 8 yards, shown as text when the state prefix is on).
* **Red (`DANGER`)** — At or inside the estimated aggro radius.
* **`AGGRO!`** — The mob has engaged you; an optional center-screen alert and sound fire once.

WoW only reports range in steps, so the bar shows a span such as `5-8 yd  Range 22 yd` when it can't be exact. Specific NPCs can have their own radius in `AggroMeter_Overrides.lua`.

![Four bar states: Safe, Caution, Danger and AGGRO!](https://raw.githubusercontent.com/Mynoush/AggroMeter/main/docs/screenshots/bar_states.png)

---

## In Game

![AggroMeter in game (English)](https://raw.githubusercontent.com/Mynoush/AggroMeter/main/docs/screenshots/showcase_en.png)

The same scene in Portuguese with meters:

![AggroMeter em jogo, em português e metros](https://raw.githubusercontent.com/Mynoush/AggroMeter/main/docs/screenshots/showcase_pt.png)

---

## Settings Window (`/am config`)

* **General:** Distance unit (yards or meters), language (**Auto / EN / PT / ES / FR**), minimap and floating buttons, update speed.
* **Bar:** Position above or below the nameplate, vertical offset, width, height, scale, **25%–100% opacity**, font and size, texture, outline, shadow, pixel text, state prefix, **Compact Text (margin only)**, **Smooth Bar Motion** and **Fill Bar on Danger**.
* **Alerts:** Target countdown, pull alert, stealth `!` cue, bundled tones or **Built-in WoW sounds only**, nameplate `AGGRO!` flash and **Keep `AGGRO!` in group**, with **Test** buttons for the countdown banner and the stealth cue.
* **Visibility:** Hide bars on mobs already fighting **you**, **your party/raid** or **other players**; dim mobs that aren't your target to 55% (your target, mouseover and `DANGER` mobs stay at full opacity); hide far, safe mobs.
* **Custom Icon & Addon Compartment:** AggroMeter artwork in the AddOns list, Addon Compartment, minimap button and a draggable quick-access button (`Left-Click`: Settings, `Right-Click`: Enable/Disable).

Coming from the older **AggroWarning** addon? Keep it enabled for AggroMeter's first load and your settings are imported automatically.

---

## Important Note on Accuracy

World of Warcraft does not expose world coordinates or exact NPC aggro radii to addons. **AggroMeter** estimates distance brackets from Blizzard's item, spell and interaction range checks, combined with level-difference and stealth rules. Treat the bar as an extra situational-awareness buffer, especially on Hardcore characters or near patrols, social-aggro packs and bosses.

---

## Quick Slash Commands (`/am` or `/aggrometer`)

* `/am config` — Open the settings window
* `/am on` / `/am off` — Turn AggroMeter on or off
* `/am unit [meters|yards]` — Switch units
* `/am lang [auto|en|pt|es|fr]` — Switch language (Auto follows your client)
* `/am pos [below|above]` — Bar below or above the nameplate
* `/am alpha <0.25-1.00>` — Bar opacity
* `/am compact` — Margin-only bar text
* `/am alerts [all|icon|off]` — Visuals and sound, visuals only, or off
* `/am dim` — Dim mobs that aren't your target (target, mouseover and `DANGER` mobs stay at full opacity)
* `/am test [stealth]` — Preview the proximity banner and sound, or the stealth cue
* `/am help` — List every command in game

Full command list, changelog and source on [GitHub](https://github.com/Mynoush/AggroMeter).

---

## License, Inspiration & Notices

* **License:** **MIT License** (`Copyright (c) 2026 Mynou`).
* **Visual Inspiration:** Nameplate bar styling and typography curation were visually inspired by **Platynator** (by *plusmouse*) alongside the community `LibSharedMedia-3.0` ecosystem.
* **Third-Party Data & Assets:** Distance-range item data derives from **LibRangeCheck-3.0** (MIT License); bundled fonts originate from open-source font libraries (`SIL OFL 1.1` / `Apache 2.0`). This addon is free and non-commercial under Blizzard's AddOn policy, with no ownership claimed over third-party assets. See `THIRD_PARTY_NOTICES.txt` or [GitHub Issues](https://github.com/Mynoush/AggroMeter/issues) for notices and rights-holder contact.
