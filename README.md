> **Moved:** This addon now lives in the monorepo
> [SkyesWoWAddons](https://github.com/timtong1982/SkyesWoWAddons)
> ("Skye's WoW Addons"), with English as the base language and Chinese
> support in the `SkyesWoWAddons_zhCN` language-pack addon.
> This repository is kept for history and will not be updated.

# Tank Aggro Display

World of Warcraft: Forever addon (Interface 16001). For tanks: shows on
each enemy nameplate whether that enemy is actually on you.

| Indicator | Meaning |
|---|---|
| Green shield + green border | On you, secure |
| Yellow shield + yellow border | On you, but someone is close to pulling it off you |
| Red mark + red border | **Not on you** — lost it, or never had it |

English / Chinese UI, auto by client language (`/tad lang auto|en|zh`).

## Install

Copy the `TankAggroDisplay` folder into
`World of Warcraft\_forever_\Interface\AddOns\`, restart the client,
enable it on the character screen. Enemy nameplates must be on
(Options → Interface → Nameplates, or press V).

Note: this repo carries the icon source (`icon.svg`) plus
`tools/make_icon.py`, which generates `icon.png` and
`TankAggroDisplay/icon.tga`. Release zips already contain the `.tga`.

## Settings

Esc → Options → AddOns → Tank Aggro Display, or `/tad`, or click the
icon in the minimap addon compartment.

- Enabled
- Only in combat (default **on**)
- Only in a group (default **on** — solo everything targets you anyway)
- Show green when secure (off = only yellow/red warnings)
- Colored border on/off, icon size

Slash: `/tad on|off`, `/tad combat`, `/tad group`, `/tad lang auto|en|zh`,
`/tad reset`, `/tad help`.

## How it works

`UnitThreatSituation("player", unit)` gives the threat status per
nameplate (3 = tanking securely, 2 = tanking insecurely, 0–1 = not
tanking). Detailed threat numbers are secret values on Forever and are
never read; the status is guarded with `issecretvalue()` before any
comparison, with a target-of-target cross-check as fallback. The addon
only draws its own overlay frame next to the health bar — it does not
modify Blizzard's nameplate widgets, and it never casts or targets
for you.
