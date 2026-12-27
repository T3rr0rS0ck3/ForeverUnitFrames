![ForeverUnitFrames](Images/banner_en.png)

# ForeverUnitFrames

Clean, flat **player and target frames** for World of Warcraft with buffs, debuffs, portraits and profiles – every frame configured on its own, with a live preview in the settings.

![Features](Images/features_en.png)

## Features

- **Separate player, target, target-of-target and focus frames** – own scale, bar sizes, colors, texture and portrait for each
- **Health bars** – class color, by health or custom color; four text modes; built-in textures plus everything from [LibSharedMedia](https://www.curseforge.com/wow/addons/libsharedmedia-3-0)
- **Fonts and info line** – pick a font (built-in or LibSharedMedia) and outline per frame; move, resize or trim the level/class line and choose where the level appears
- **Portraits** in six shapes (round, rounded, square, diamond, hexagon, octagon) with adjustable size and position
- **Buffs & debuffs** – filters (own, short, dispellable/stealable), adjustable icon size and count, highlighting of dispellable enemy buffs
- **Dragon ornament** – Elite, Rare Elite or Boss; matches the target automatically
- **Combo points** on the target – dots, diamonds, squares, segmented bar or number; above, below or beside the frame with free offset
- **Cast bars** for player, target, target of target and focus – each below or above its frame or free in Edit Mode; the player bar can replace Blizzard's; icon, spell name, time, texture and colors adjustable; uninterruptible and interrupted casts are marked
- **Profiles** – any number of profiles, one per character, copy settings between them
- **Edit Mode support** – move the frames with Blizzard's Edit Mode
- **Visibility per frame** – hide in or out of combat or always, show or hide in groups and raids, fade with adjustable opacity, reveal on mouseover
- **Shift + left-click** on a frame sets the focus
- Optionally hides Blizzard's player/target/focus frames and buff/debuff bars

![Portrait shapes](Images/portraits_en.png)

![Bar styles](Images/bars_en.png)

## Installation

1. Download the latest release zip (or the CurseForge file).
2. Extract it into `World of Warcraft\_retail_\Interface\AddOns\`, so the folder structure is:
   ```
   Interface\AddOns\ForeverUnitFrames\ForeverUnitFrames.toc
   ```
3. Restart the game or type `/reload`.

To install from source, clone the repository into a folder named exactly `ForeverUnitFrames` – WoW only loads the addon if the folder name matches the `.toc` file.

## Usage

| Command | Description |
|---|---|
| `/ff` | Open the settings |
| `/ff unlock` | Open Edit Mode to move the frames |
| `/foreverframes` | Same as `/ff` |

Settings are also available under **Options → AddOns → ForeverUnitFrames**.

**Notes**
- The settings UI is currently in **German** only.
- Showing Blizzard's frames again only takes effect after `/reload`.
- Right-click a buff on the player frame to cancel it.

## Project Structure

| File | Purpose |
|---|---|
| `ForeverUnitFrames.toc` | Addon metadata and load order |
| `Core.lua` | Saved variables, profiles, events, slash commands |
| `Auras.lua` | Buff and debuff handling |
| `Frames.lua` | Player and target frames, bars, portraits, ornaments |
| `Options.lua` | Settings panels with live preview |
| `Media/` | Logo and portrait masks (`.tga`) |
| `Images/` | Promo images for the README and CurseForge (not part of the addon) |

Settings are stored in the saved variable `ForeverUnitFramesDB`.
