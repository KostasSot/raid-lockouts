# Raid Lockouts

A World of Warcraft **3.3.5a** (Wrath of the Lich King) addon that shows the raid and dungeon
lockouts of **all your characters** in one table, on **Titan Panel**, an **ElvUI info text** or the
**minimap**. A modern, lightweight replacement for the old SavedInstances: no Ace libraries, no
config errors.

## Features

- **Lockouts of every character**: raids (10/25, heroic marked `H`) and heroic dungeons, with the
  time left until each lockout resets. Extended lockouts are shown in blue. Expired lockouts are
  removed automatically.
- **Characters × instances table**, class-coloured, the character you're on first.
- **Daily random heroic**: done today or not, per character.
- **Weekly raid quest** (Archmage Lan'dalock, "... Must Die!"): done this week, in your quest log,
  or not taken, per character. Only this week's quest counts; the addon learns which one it is when
  you pick it up, hand it in or talk to Lan'dalock on any character, or from a guildmate who
  also uses Raid Lockouts. Nothing to type.
- **5 instances per hour limit**: how many instances you've entered in the last hour and when you
  can enter the next one.
- **Reset countdowns**: next daily and weekly reset.
- **Titan Panel / ElvUI / any LibDataBroker display**: shows `Lockouts: 3` (raid lockouts of the
  character you're on) and `(2/5)` once you've entered instances this hour.
  - Hover: the table. Left-click: pin it as a movable window. Right-click: options
    (in Titan Panel right-click is Titan's own menu; use `/lockouts options`).
- **Minimap button** (draggable, works with round and square minimaps).
- **Options** in *Interface → AddOns → Raid Lockouts*: minimap button, heroic dungeons, low-level
  characters, other realms, the bar text, and hiding or forgetting characters.
- **Update notice**: tells you when a guildmate has a newer version, with a link to download it.

Characters are added when you log in on them once with the addon installed.

## Install

1. Download **RaidLockouts.zip** from the latest release:
   https://github.com/KostasSot/raid-lockouts/releases/latest
2. Close WoW and extract it into `World of Warcraft\Interface\AddOns\` so that you get
   `Interface\AddOns\RaidLockouts\RaidLockouts.toc`.
3. Start WoW and enable **Raid Lockouts** in the AddOns list.
4. Titan Panel: right-click the bar → **General** (or *Information*) → **Lockouts** to add it.
   ElvUI: `/ec` → *DataTexts* → pick **RaidLockouts** for a slot.

If you used SavedInstances before, you can disable it.

## Commands

| Command | What it does |
|---|---|
| `/lockouts` or `/rlo` | Open / close the lockout window |
| `/lockouts options` | Options panel |
| `/lockouts minimap` | Show / hide the minimap button |
| `/lockouts weekly <boss>` | Tell the addon this week's weekly raid quest, e.g. `/lockouts weekly marrowgar` (usually learned automatically) |
| `/lockouts version` | Your version and how to update |
| `/lockouts debug` | Save diagnostics (for bug reports) |

## Libraries

Embeds LibStub, CallbackHandler-1.0 and LibDataBroker-1.1 (the standard way to appear on
Titan Panel and other broker displays).
