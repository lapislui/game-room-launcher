# Game Room Launcher

A walkable 3D room built in Godot 4.8 that launches the PC games installed on your machine. Each game stands on a pedestal as a 3D case: walk up, look at it, press E to play.

## Status

- [x] Phase 1: Walkable room with physics (first-person controller, pushable crates)
- [x] Phase 2: Game cases on pedestals, look + E to launch, in-room Add Game station, X to remove
- [ ] Phase 3: Library: auto-scan folders, read the Windows registry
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

## Controls

| Key | Action |
| --- | --- |
| W A S D / arrows | Move |
| Mouse | Look |
| Shift | Sprint |
| Space | Jump |
| E | Play the game you're looking at / use the Add Game stand |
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

It checks the room builds, the player lands on the floor, one case is created per game, looking at a case focuses it and shows the right prompt, the library saves, reloads, rejects duplicates and removes entries, name guessing works, and launching a missing exe reports an error. Exit code 0 means it passed.

## Structure

```
project.godot          Engine config
scenes/main.tscn       Entry scene (just a root node with main.gd)
scripts/main.gd        Room, lights, pedestals, HUD, dialogs, input bindings
scripts/player.gd      First-person controller + look-at focus ray
scripts/game_case.gd   The game case on a pedestal (title, highlight, prompt)
scripts/game_library.gd  games.json load/save/add/remove + name guessing
scripts/game_launcher.gd Starts an exe in its own folder
tests/smoke_test.gd    Headless smoke test
```

The room is generated in code rather than hand-placed in the editor, so its size, colors and layout are constants at the top of `main.gd`.
