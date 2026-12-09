![AggroMeter Hero Banner](https://raw.githubusercontent.com/Mynoush/AggroMeter/main/docs/screenshots/hero_banner.png)

**AggroMeter** attaches a real-time proximity and pull-margin bar to hostile enemy nameplates. It estimates how many yards (or meters) you can still walk before a mob pulls, so you can avoid accidental body pulls in Hardcore runs, move through crowded camps, and sneak past enemies with confidence.

> **Important:** Make sure **Enemy Nameplates** are turned on in game (`V` by default). Type `/am config`, open **Esc → Options → AddOns → AggroMeter**, or left-click the AggroMeter icon on your minimap or screen to customize every detail.

![AggroMeter demo: walking toward a Ridge Boar, the bar goes from green to amber, then AGGRO!](https://raw.githubusercontent.com/Mynoush/AggroMeter/main/docs/screenshots/demo.gif)

*Recorded from the [interactive demo](https://mynoush.github.io/AggroMeter/), which uses the addon's radius and colour rules with typical range steps. In game, the steps depend on your items, spells and race, and AGGRO! appears when the mob actually engages you.*

---

## What's New in 1.2.0

* **Redesigned Settings Window:** Four tabs by intent (**General**, **Bar**, **Alerts**, **Visibility**), a master on/off switch in the header, and changes that save automatically.
* **Bigger, Always-Visible Live Preview:** A sample nameplate sits above the tabs and shows a small badge with each setting you change and its new value.
* **Clearer Controls:** Segmented choices for unit, language, bar position, text outline (**None / Thin / Thick**) and update speed. Dependent options are indented and disabled while their parent is off.
* **Safer Resets:** **Reset tab** restores only the current tab; **Reset all...** asks for confirmation. Sliders step with the mouse wheel and reset with a right-click.
* **Spanish & French:** Menus, bar labels, alerts and tooltips now come in **English, Portuguese (BR), Spanish and French**. The new **Auto** setting follows your game client.
* **Audible Alert Sounds:** The bundled alert tones are now about 29 dB louder. Turning sounds off also silences the **Test** buttons and `/am test`.

---

## Why Use AggroMeter?

Enemy aggro radius is normally invisible and changes with level differences and stealth. **AggroMeter** turns that hidden mechanic into clear feedback on every nearby hostile nameplate:

* **Green** — Comfortable safety margin remaining.
* **Amber** — Getting close: the colour fades from green to amber as the margin drops below about 15 yards (the text switches to `CAUTION` at 8 yards).
* **Red (`DANGER`)** — At or inside the estimated aggro radius.
* **`AGGRO!`** — The mob has engaged you; an optional center-screen alert and sound fire once.

This makes it especially useful for **Hardcore characters**, **Rogues & Druids** sneaking through dense camps or caves, and players exploring higher-level zones.

---

## Visual Showcase

### Real-Time Proximity → Pull Transition (English)

![AggroMeter In-Game Experience (English UI)](https://raw.githubusercontent.com/Mynoush/AggroMeter/main/docs/screenshots/showcase_en.png)

### Native Portuguese (PT-BR) & Metric Display

![AggroMeter Visual em Jogo (PT-BR)](https://raw.githubusercontent.com/Mynoush/AggroMeter/main/docs/screenshots/showcase_pt.png)

---

## Key Features

### Real-Time Proximity & Pull Estimation
* **Level-Scaled Pull Radius:** Starts at 20 yards and adjusts one yard per level of difference (between 5 and 45), with per-NPC overrides by NPC ID.
* **Rogue Stealth & Druid Prowl Mode:** Switches to a tighter detection estimate while Stealth or Prowl is active, and flashes a crimson **`!`** with a native WoW sound as you near the estimated detection range (an estimate, not a guarantee).
* **Unit-Aware, Localized Alerts:** An optional `5 yd / 5 m` countdown banner for your target, plus a center-screen **`AGGRO! - Mob Name`** pull alert (muted while dead or a ghost).
* **Lightweight Updates:** Scans visible nameplates right after login or `/reload` and updates at **5–60 Hz** (25 by default) with no per-frame memory allocations.

### Settings Window (`/am config`)
* **General:** Distance unit (yards or meters), language (**Auto / EN / PT / ES / FR**), minimap and floating buttons, update speed.
* **Bar:** Position above or below the nameplate, vertical offset, width, height, scale, **25%–100% opacity**, font and size, texture, outline, shadow, pixel text, state prefix, **Compact Text (margin only)**, **Smooth Bar Motion** and **Fill Bar on Danger**.
* **Alerts:** Target countdown, pull alert, stealth `!` cue, bundled tones or **Built-in WoW sounds only**, nameplate `AGGRO!` flash and **Keep `AGGRO!` in group**, with **Test** buttons for the countdown banner and the stealth cue.
* **Visibility:** Hide bars on mobs already fighting **you**, **your party/raid** or **other players**; dim mobs that aren't your target to 55%; hide far, safe mobs.
* **41+ Bar Textures & 23+ Fonts (`LibSharedMedia-3.0`):** Preview grids and `<` / `>` cyclers for fonts and statusbar textures, including additional choices registered through `LibSharedMedia-3.0`.
* **Custom Icon & Addon Compartment:** AggroMeter artwork in the AddOns list, Addon Compartment, minimap button and a draggable quick-access button (`Left-Click`: Settings, `Right-Click`: Enable/Disable).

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
* `/am test [stealth]` — Preview the countdown banner or the stealth cue
* `/am help` — List every command in game

---

## License, Inspiration & Notices

* **License:** **MIT License** (`Copyright (c) 2026 Mynou`).
* **Visual Inspiration:** Nameplate bar styling and typography curation were visually inspired by **Platynator** (by *plusmouse*) alongside the community `LibSharedMedia-3.0` ecosystem.
* **Third-Party Data & Assets:** Distance-range item data derives from **LibRangeCheck-3.0** (MIT License); bundled fonts originate from open-source font libraries (`SIL OFL 1.1` / `Apache 2.0`). This addon is free and non-commercial under Blizzard's AddOn policy, with no ownership claimed over third-party assets. See `THIRD_PARTY_NOTICES.txt` or [GitHub Issues](https://github.com/Mynoush/AggroMeter/issues) for notices and rights-holder contact.
