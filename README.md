# Game Room Launcher

A walkable 3D room built in Godot 4.8 that launches the PC games installed on your machine. Each game stands on a pedestal as a 3D case: walk up, look at it, press E to play.

## Status

- [x] Phase 1: Walkable room with physics (first-person controller, pushable crates)
- [x] Phase 2: Game cases on pedestals, look + E to launch, in-room Add Game station, X to remove
- [x] Phase 3: Scan stand + startup check: scan folders and the Windows installed-programs list, tick what to add
- [ ] Phase 4: Cover art from SteamGridDB on each case
- [ ] Phase 5: Polish: shelves/arcade cabinets, sounds, settings, Windows export

## Run it

1. Install Godot 4.8 (standard or .NET build, the project is pure GDScript): https://godotengine.org/download
2. Open Godot, click Import, select this folder's `project.godot`.
3. Press F5.

## Adding a game

Walk to the green **+ ADD GAME** stand, look at it, press E. Pick the game's `.exe` (or a `.lnk` shortcut), confirm the name, and a new case appears in the room. The name is guessed from the game's folder, skipping generic folders like `bin`, `x64` or `Binaries/Win64`.

The list is saved to `games.json` in Godot's user folder:

```
%APPDATA%\Godot\app_userdata\Game Room Launcher\games.json
```

## Scanning for installed games

The blue **SCAN GAMES** stand opens the scan window. Add the folders your games live in (for example `D:/Games`): every subfolder counts as one game. Windows' installed-programs list (the registry Uninstall keys) is always checked too.

For each game folder the scanner picks the most likely main exe: name closest to the folder name, shallowest, largest. It skips uninstallers, crash reporters, redistributables and anti-cheat helpers, and ignores folders such as `_CommonRedist` and Unreal's `Engine`.

Results come up as a checklist. Games found in your folders are pre-ticked. Programs from the registry are pre-ticked only when their path looks like a game (contains `game` or `steamapps`), since that list also holds browsers and tools. Anything you untick, or later remove with X, is remembered and not suggested again. "Forget ignored" in the scan window resets that.

A quick scan also runs in the background every time the launcher starts, and tells you when it finds something new.

Scan folders and ignored games are saved to `settings.json` next to `games.json`.

## Controls

| Key | Action |
| --- | --- |
| W A S D / arrows | Move |
| Mouse | Look |
| Shift | Sprint |
| Space | Jump |
| E | Play the game you're looking at / use the Add Game or Scan stand |
| X | Remove the game you're looking at from the room (it stays installed) |
| Esc | Free the mouse |
| Left click | Capture the mouse again |

## How launching works

Games are started with their own folder as the working directory, because many games only find their data files that way. On Windows the launcher hands the job to PowerShell and .NET `ProcessStartInfo`, so paths with brackets (common in repack folder names) and games that need admin rights (UAC prompt) both work.

## Tests

Headless smoke test. It uses its own temporary library and never touches your real `games.json`:

```
godot --headless --path . --script res://tests/smoke_test.gd
```

It checks the room builds, the player lands on the floor, one case is created per game, looking at a case focuses it and shows the right prompt, the library and settings save and reload, duplicates are rejected, name guessing works, and launching a missing exe reports an error. For the scanner it builds fake install folders (Unity-style, Unreal-style with a Shipping exe and CrashReportClient, a repack with `_CommonRedist`, an empty folder) and checks the right exe is picked for each, parses sample registry output, and drives the checklist: ticked games are added, unticked ones are ignored on the next scan. Exit code 0 means it passed.

## Structure

```
project.godot          Engine config
scenes/main.tscn       Entry scene (just a root node with main.gd)
scripts/main.gd        Room, lights, pedestals, HUD, dialogs, scan flow, input bindings
scripts/player.gd      First-person controller + look-at focus ray
scripts/game_case.gd   The game case on a pedestal (title, highlight, prompt)
scripts/game_library.gd  games.json load/save/add/remove + name guessing
scripts/game_launcher.gd Starts an exe in its own folder
scripts/game_scanner.gd  Finds games in scan folders and the Windows registry
scripts/launcher_settings.gd  settings.json: scan folders, ignored games
tests/smoke_test.gd    Headless smoke test
```

The room is generated in code rather than hand-placed in the editor, so its size, colors and layout are constants at the top of `main.gd`.
