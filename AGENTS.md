# AGENTS.md

Instructions for AI coding agents (and humans) working on this repository.

## Project

**Raid Lockouts** is a World of Warcraft **3.3.5a** addon (`## Interface: 30300`). It stores the
raid/dungeon lockouts, daily random heroic, weekly raid quest and the 5-instances-per-hour limit of
all characters of the account and shows them on a LibDataBroker display (Titan Panel, ElvUI info
texts), a minimap button and a pinnable window. See [README.md](README.md) for features.

### Layout

The repository root **is** the addon folder. Locally it must be cloned to
`<WoW>\Interface\AddOns\RaidLockouts\` (folder name must match the `.toc`).

| File | Purpose |
|---|---|
| `RaidLockouts.toc` | Manifest: interface version, **version number**, SavedVariables, **file list / load order** |
| `Libs/` | LibStub, CallbackHandler-1.0, LibDataBroker-1.1 (unmodified). **No Ace libraries** |
| `Core.lua` | Namespace `ns`, helpers (`FormatTime`, `ClassColor`), event/message bus, timers, SavedVariables + defaults |
| `Modules/Characters.lua` | One entry per character in `ns.db.chars`, visible list, hide/forget (`ns.Characters`) |
| `Modules/Resets.lua` | Next daily/weekly reset per realm (`ns.Resets`) |
| `Modules/Lockouts.lua` | Reads saved instances of the logged-in character (`ns.Lockouts`) |
| `Modules/Dailies.lua` | Daily random heroic + weekly raid quest; shares this week's quest with the guild (`RLO`, `WEEKLY:`) (`ns.Dailies`) |
| `Modules/InstanceLimit.lua` | Instances entered in the last hour (`ns.InstanceLimit`) |
| `Modules/Overview.lua` | Puts all data together for display (`ns.Overview.Build()`) |
| `Modules/Debug.lua` | `/lockouts debug` diagnostics dump (`ns.Debug`) |
| `Modules/VersionCheck.lua` | Guild-wide version check (addon prefix `RLO`) + update notice (`ns.VersionCheck`) |
| `UI/UpdatePopup.lua` | Update instructions popup with the release link (`ns.UpdatePopup`) |
| `UI/Grid.lua` | The characters × instances table (hover popup / pinned window). Draws `Overview` only (`ns.Grid`) |
| `UI/Broker.lua` | LibDataBroker data source `RaidLockouts` (Titan Panel, ElvUI) |
| `UI/MinimapButton.lua` | Minimap button (`ns.MinimapButton`) |
| `UI/Options.lua` | Interface Options panel, plain frames (`ns.Options`) |
| `Commands.lua` | Slash commands `/lockouts`, `/rlo` |
| `.github/workflows/release.yml` | Builds the zip and publishes a release on push to `main` |

The game only loads files listed in the `.toc`, in that order. A **new file** must be added to the
`.toc` (with `\` as separator), or neither the game nor the release zip will include it.

### Architecture

- Every file starts with `local _, ns = ...`. Each module is a table on `ns`.
- Load order: `Libs` → `Core` → `Modules/*` → `UI/*` → `Commands`. Modules loaded later are looked up
  at call time (`ns.Grid.ShowFor(...)`).
- Game events: `ns.RegisterEvent("EVENT", fn)`. Internal messages: `ns.Fire("RL_DATA_CHANGED")`
  whenever stored data changes, `RL_READY` once `ns.db` exists, `RL_SCAN` after a lockout scan,
  `RL_UPDATE_AVAILABLE`. UI listens with `ns.On(...)`; modules never call the UI directly.
- Timers: `ns.Schedule(key, sec, fn)` (no-op while pending), `ns.Repeat(key, sec, fn)`.
- Data is account-wide in `RaidLockoutsDB`: `chars["Name - Realm"]`, `realms[realm]`, `history`,
  `options`, `minimap`. Defaults are applied in `Core.lua`; don't break the format without a migration.

## Git workflow

Same as the maintainer's other addons:

1. `git checkout main && git pull origin main`
2. Work on your own branch (the maintainer uses `Kostas`).
3. Commit with clear messages, `git push -u origin <branch>`.
4. `gh pr create --base main --head <branch> --title "..." --body "<what changed, how it was tested in game>"`
   (add `--reviewer KostasSot` unless you are KostasSot).
5. Only `KostasSot` merges. **Never push to `main` directly**: every push to `main` can publish a release.

## Releases

Fully automatic, **don't create tags or releases by hand**.

- The repo `KostasSot/raid-lockouts` is public; players download from its releases:
  https://github.com/KostasSot/raid-lockouts/releases/latest (`ns.RELEASES_URL` in `Core.lua`).
- `main` is protected: it only changes through merged PRs (also for admins), no force pushes.
- On every push to `main` (= every merged PR) the workflow reads `## Version:` from
  `RaidLockouts.toc`. If release `v<version>` doesn't exist yet it builds `RaidLockouts.zip`
  (the `.toc` + every file it lists) and publishes it as a release of this repo, tagged
  `v<version>` on the merged commit, with the commit titles since the last tag as notes.
- Uses the built-in `GITHUB_TOKEN`; no secrets needed.
- **To ship a change, bump `## Version:` in the PR** (semver: fix `1.0.1`, feature `1.1.0`,
  breaking SavedVariables change `2.0.0`).

## Coding guidelines (WoW 3.3.5a)

- **Lua 5.1 and the 3.3.5 API only**: no `C_Timer`, no `C_*` namespaces, no `IsInGroup()`,
  no `BackdropTemplate`, no `GetSavedInstanceEncounterInfo` (boss progress doesn't exist in 3.3.5).
- **No Ace libraries.** They caused the errors this addon replaces. Options are plain frames.
- API used: `GetNumSavedInstances` / `GetSavedInstanceInfo(i)` (name, id, reset, difficulty, locked,
  extended, idMostSig, isRaid, maxPlayers, difficultyName), `RequestRaidInfo` → `UPDATE_INSTANCE_INFO`,
  `GetQuestResetTime`, `RequestLFDPlayerLockInfo` → `LFG_UPDATE_RANDOM_INFO`,
  `GetLFGDungeonRewards(262)` (doneToday of Random Lich King Heroic), `GetInstanceInfo`.
  Verify anything new with `/lockouts debug` on the server.
- **Avoid event loops**: `UPDATE_INSTANCE_INFO` only reads; requests are throttled (`Lockouts.Request`).
- Globals: only frame names, `SLASH_RAIDLOCKOUTS*`, `RaidLockoutsDB`.

## Testing

In game only:

1. Edit files, `/reload` (a new file or a `.toc` change needs a full client restart).
2. Hover the Titan/ElvUI text or the minimap button; `/lockouts` for the window; `/lockouts options`.
3. `/lockouts debug`, then `/reload`: raw API values are saved to
   `WTF\Account\<ACCOUNT>\SavedVariables\RaidLockouts.lua` (`debugLog`, last 5 runs).
4. `/lockouts testupdate` simulates a newer version (this session only).
