# Game Room Launcher

[![Test and build](https://github.com/lapislui/game-room-launcher/actions/workflows/build.yml/badge.svg)](https://github.com/lapislui/game-room-launcher/actions/workflows/build.yml)

A walkable 3D game room built in Godot 4.8 that launches the PC games installed on your machine. Each game stands on a pedestal as a 3D case. Walk up and press E to play, or pick the case up, carry it to the console and drop it in. The room is meant to be handled like Phasmophobia or Nomad Drive: doors, drawers, light switches, a flashlight, a TV, a radio, a chair, things to pick up and throw.

![The game room: cases with cover art, console and TV](docs/room.png)

| Lounge with working drawers, radio and chair | Lights off, flashlight on |
| --- | --- |
| ![Lounge](docs/lounge.png) | ![Flashlight](docs/flashlight.png) |
| **Shelves for big libraries** | **Esc menu** |
| ![Shelves](docs/shelves.png) | ![Menu](docs/menu.png) |

*Renders from the project. Cover art in these shots is placeholder posters; in use it comes from SteamGridDB.*

## Status

- [x] Phase 1: Walkable room with physics (first-person controller, pushable crates)
- [x] Phase 2: Game cases on pedestals, look + E to launch, in-room Add Game station, X to remove
- [x] Phase 3: Scan stand + startup check: scan folders and the Windows installed-programs list, tick what to add
- [x] Phase 4: Hands-on room: carry/throw, console insert, door to a lounge, drawers, light switches, flashlight, TV, radio, chair
- [x] Phase 5: Cover art from SteamGridDB on each case and on the TV, cached on disk
- [x] Phase 6: Shelves for big libraries, generated sound effects and footsteps, Esc settings menu, Windows .exe built by CI

## Download

Every push to `main` is tested and built by GitHub Actions. Grab `GameRoomLauncher.exe` from the latest run's artifacts on the [Actions tab](https://github.com/lapislui/game-room-launcher/actions), or from [Releases](https://github.com/lapislui/game-room-launcher/releases) for tagged versions. It is a single file with the game embedded; no install, no Godot needed.

## Run from source

1. Install Godot 4.8 (standard or .NET build, the project is pure GDScript): https://godotengine.org/download
2. Open Godot, click Import, select this folder's `project.godot`.
3. Press F5.

To build the .exe yourself: install the 4.8 export templates (Editor > Manage Export Templates), then Project > Export > Windows Desktop. The preset is in `export_presets.cfg`.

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

## Cover art

Each case shows the game's box art from [SteamGridDB](https://www.steamgriddb.com). Get a free API key from your SteamGridDB profile (Preferences > API), then open the blue Scan stand, paste it into the Cover art field and press Save key. The key is stored in `settings.json` in Godot's user folder, never in the project. Setting the `SGDB_API_KEY` environment variable works too.

For every game the launcher searches SteamGridDB by name, takes the best match, asks for a static 600x900 grid (any size if there is none), downloads it and saves it as a PNG under `covers/` next to `games.json`. Each game is looked up once: art is cached, and games SteamGridDB doesn't know are remembered so they aren't asked about again. Network or key problems are not remembered, so those games are retried next start. "Re-download all art" in the Scan window starts over.

New games get their art as soon as they're added. Until then, or when there is none, the case shows the title in big letters.

## Controls

| Key | Action |
| --- | --- |
| W A S D / arrows | Move |
| Mouse | Look |
| Shift | Sprint |
| Space | Jump |
| E (tap) | Use what you're looking at: play a game, open a door or drawer, flip a switch, turn the TV or radio on, sit down. Small things (crates, mug, book, remote) get picked up |
| E (hold) | Pick up a game case |
| E (carrying) | Drop it. At the console with a game case: insert it and play |
| Left mouse | Throw what you're carrying |
| Right mouse | Use what you're carrying (the TV remote changes channel) |
| F | Flashlight |
| X | Remove the game you're looking at from the room (it stays installed) |
| Esc | Menu: mouse sensitivity, field of view, volume, invert Y, show/hide the controls bar, quit |

## The rooms

The main room holds the game stands, the green Add Game and blue Scan stands, and a desk with a console and a TV in front of the spawn. The TV shows whichever game you look at, and "Now playing" when one launches. Carry a game case to the console and press E, or just throw it in: it slides into the slot, the game launches, and the case floats back to its pedestal. A case left lying around can be called back by pressing E on its empty pedestal.

A door in the east wall leads to the lounge: a cabinet with three drawers that slide out (the TV remote is in the top one, things inside ride along), a radio on top that plays a chiptune loop generated in code, a chair you can sit in, a side table with a mug and a book, and a pile of crates. Each room has its own light switch by the door. With the lights off the flashlight is how you find your way.

Past twelve games, the rest go on bookcases: three shelves of four smaller cases each, along the south wall behind the spawn first, then free-standing in the middle of the room, then in the lounge. Press E on a shelf to put back any of its cases you carried off.

Everything is built in code from boxes and cylinders, no imported models, textures or audio files. That includes the sound: switch clicks, the door creak and latch, drawers sliding, pick-up blips, throws, thuds when things land (louder the harder they hit), the console chime and footsteps are all synthesized from sine waves and filtered noise the first time they play.

## How launching works

Games are started with their own folder as the working directory, because many games only find their data files that way. On Windows the launcher hands the job to PowerShell and .NET `ProcessStartInfo`, so paths with brackets (common in repack folder names) and games that need admin rights (UAC prompt) both work.

## Tests

CI runs every test on each push with GDScript warnings promoted to errors (`tests/strict_warnings.cfg`), then exports the Windows build.

Run everything locally with one command (needs Python 3 for the mock API server):

```
GODOT=/path/to/godot tests/run_tests.sh
```

Or one at a time. The headless smoke test uses its own temporary library and never touches your real `games.json`:

```
godot --headless --path . --script res://tests/smoke_test.gd
```

The cover art test talks real HTTP to `tests/mock_sgdb.py`, a small stand-in for the SteamGridDB API with the same endpoints. It checks the 600x900 lookup, the any-size fallback, games with no art, the disk cache surviving a restart, a wrong API key (one failed request, nothing remembered, retried once the key is fixed), an unreachable server, and re-downloading:

```
python3 tests/mock_sgdb.py 8765 &
MOCK_SGDB=http://127.0.0.1:8765/api/v2 godot --headless --path . --script res://tests/cover_art_test.gd
```

It checks the room builds, the player lands on the floor, one case is created per game, looking at a case focuses it and shows the right prompt, the library and settings save and reload, duplicates are rejected, name guessing works, and launching a missing exe reports an error. It also plays the room like a person would: focuses a case and checks the HUD prompt and TV preview, taps E to launch, holds a case and checks it floats at the carry point, inserts it into the console and checks it launches and returns to its pedestal, calls a dropped case back from its pedestal, picks up and throws the mug, opens and closes the door, opens a drawer and checks the remote rides out with it, flips the light switch, sits in the chair at the right eye height, turns the radio on and off, and flips TV channels with the remote. For the scanner it builds fake install folders (Unity-style, Unreal-style with a Shipping exe and CrashReportClient, a repack with `_CommonRedist`, an empty folder) and checks the right exe is picked for each, parses sample registry output, and drives the checklist: ticked games are added, unticked ones are ignored on the next scan. Exit code 0 means it passed.

## Structure

```
project.godot          Engine config
scenes/main.tscn       Entry scene (just a root node with main.gd)
scripts/main.gd        Rooms, lounge, lights, pedestals, HUD, dialogs, scan flow, input bindings
scripts/player.gd      First-person controller: focus ray, tap/hold E, carry, throw, sit, flashlight
scripts/build.gd       Geometry helpers (box/cylinder meshes and shapes, materials)
scripts/game_case.gd   The game case on a pedestal (title, highlight, prompt), a Pickable
scripts/props/         pickable, pedestal, shelf, door, drawer, light_switch, tv, tv_remote, radio, chair, console
export_presets.cfg     Windows Desktop export (single .exe, game embedded)
.github/workflows/     CI: strict tests, then the Windows build
scripts/game_library.gd  games.json load/save/add/remove + name guessing
scripts/game_launcher.gd Starts an exe in its own folder
scripts/game_scanner.gd  Finds games in scan folders and the Windows registry
scripts/cover_art.gd     SteamGridDB lookups, downloads and the on-disk cover cache
scripts/sfx.gd           Sound effects synthesized in code
scripts/launcher_settings.gd  settings.json: scan folders, ignored games, SteamGridDB key
tests/smoke_test.gd    Headless play-through of the room, library and scanner
tests/cover_art_test.gd  Cover art over real HTTP against the mock API
tests/mock_sgdb.py     Stand-in SteamGridDB API server for the cover art test
tests/run_tests.sh     Runs both
tests/strict_warnings.cfg  Turns GDScript warnings into errors for CI
```

The room is generated in code rather than hand-placed in the editor, so its size, colors and layout are constants at the top of `main.gd`.
