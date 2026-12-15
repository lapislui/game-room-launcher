# Game Room Launcher

[![Test and build](https://github.com/lapislui/game-room-launcher/actions/workflows/build.yml/badge.svg)](https://github.com/lapislui/game-room-launcher/actions/workflows/build.yml)

A game launcher you walk around in. Your installed PC games are real-size game cases in a 3D gamer's room built in Godot 4.8: your most recently played stand face-out on wall ledges by the TV, the rest spine-out in bookcases. Pick one up, turn it over, carry it to the console and drop it in, and the game starts. The launcher knows when a game is running, however you started it, and can close it for you. The room is meant to be handled like Phasmophobia or Nomad Drive: doors, drawers, light switches, a flashlight, a TV and a remote, a radio, chairs and a bed to sit in, things to pick up and throw. Step out of the front door and the house sits on an island, with a yard and garage, a road into a small town, woods and hills, the sea, and a sun and moon going round. There's a sports car in the garage.

![The game room: RGB strips, neon sign, wall TV, recently played games on the ledges, sofa, PC desk, arcade cabinet](docs/room.png)

| From the sofa | The PC corner |
| --- | --- |
| ![TV wall from the sofa](docs/tv-wall.png) | ![PC desk](docs/desk.png) |
| **Carrying a game to the console** | **The rest of the library, spine-out** |
| ![Carrying a case](docs/carry.png) | ![Bookcase](docs/bookcase.png) |
| **The bedroom** | **Bedroom door, back to the game room** |
| ![Bedroom](docs/bedroom.png) | ![Bedroom door](docs/bedroom-door.png) |
| **The house from the road** | **Out of the front door** |
| ![The house, yard and garage](docs/house.png) | ![The front door open onto the yard](docs/front-door.png) |
| **The hills** | **Town at night** |
| ![Hills and woods](docs/hills.png) | ![The town street at night](docs/town-night.png) |
| **On the road** | **Behind the wheel** |
| ![The car on the road to town](docs/car.png) | ![The cockpit view](docs/cockpit.png) |

*Renders from the project. Cover art in these shots is placeholder posters; in use it comes from SteamGridDB.*

## Download

Every push to `main` is tested and built by GitHub Actions. Grab `GameRoomLauncher.exe` from the latest run's artifacts on the [Actions tab](https://github.com/lapislui/game-room-launcher/actions), or from [Releases](https://github.com/lapislui/game-room-launcher/releases) for tagged versions. It is a single file with the game embedded; no install, no Godot needed. Windows SmartScreen will warn about an unknown publisher the first time (the build is not code-signed): More info > Run anyway.

## Run from source

1. Install Godot 4.8 (standard or .NET build, the project is pure GDScript): https://godotengine.org/download
2. Open Godot, click Import, select this folder's `project.godot`.
3. Press F5.

To build the .exe yourself: install the 4.8 export templates (Editor > Manage Export Templates), then Project > Export > Windows Desktop. The preset is in `export_presets.cfg`.

## The rooms

**The game room.** An exposed brick wall behind the TV, dark trowelled stucco on the others, a laminate wood floor, RGB LED strips around the ceiling that flow through the colours, a "GAME ON" neon sign over a wall-mounted TV with bias lighting, a media stand with the console and a controller, a leather sofa under a pendant lamp, a coffee table and a velvet bean bag on a rug, a PC desk with an arm lamp, a succulent and a rubber duck (pick it up, throw it), an arcade cabinet, potted plants, a dartboard, a wall clock, a cardboard box, a floor lamp, and three framed posters that show the covers of your three most recently played games.

- **The TV** shows whichever game you look at, and its glow tints the room in the colour on screen. While a game is running it shows "RUNNING" and how long it's been going, and E on the TV closes the game. The TV remote (in the bedroom) flips it through every game in the room.
- **The console** on the media stand: carry a game case to it and press E, or just throw it in. The case slides into the slot and the game starts. The case stays in the slot for as long as the game runs; E on the console closes the game, and once it has exited the case floats back to its shelf.
- **The ledges** beside the TV hold your 20 most recently played games face-out. Everything else stands spine-out in bookcases, filled from eye level. Hold E on a case to take it off the shelf: it turns its cover towards you. Press E on a shelf to put back any of its cases you left lying around.
- **The PC** opens the game library: add one game by picking its .exe, scan for games, and set the cover art key.
- **The arcade cabinet** drops a random game from your library into the console.

**The bedroom**, through the door, lit for the evening by a violet LED strip and the bedside lamp: a herringbone parquet floor, plastered walls, a bed with linen sheets, a knitted blanket and throw pillows that you can sit on, a dresser with three working drawers, a nightstand with a drawer (the TV remote is in it, and things in drawers ride along when you open them), a boombox playing a chiptune loop generated in code, an alarm clock, a bedside lamp, a ceiling fan that turns, a wall clock, a framed photo on the dresser, a picture frame over the bed, a wicker basket, a rug, a poster, and a window onto a moonlit night.

Each room has its own light switch by the door. With the lights off the RGB strips, TV and monitor still glow, and F turns on a flashlight.

The furniture, decor and surfaces use free CC0 photo-scanned textures and models from [Poly Haven](https://polyhaven.com), listed in [CREDITS.md](CREDITS.md). Surfaces are box geometry built in code with the textures (colour, normal, roughness and ambient occlusion maps) mapped triplanar, so they tile at real-world scale on any size of wall, shelf or drawer. The lighting is done in Godot's Forward+ renderer: LED strips in fixed colours (cyan, purple, magenta) with spotlights washing down the walls, warm LED tape under the ledges, a neon sign with a halo, screen-space reflections in the waxed floor, screen-space ambient occlusion and indirect light, ACES tonemapping and bloom. There are no audio files: switch clicks, the door creak and latch, drawers sliding, pick-up blips, throws, thuds when things land (louder the harder they hit), the console chime and footsteps are all synthesized from sine waves and filtered noise the first time they play.

## The island

Out of the front door (the south wall of the game room) is the yard: a path to the gate and the mailbox, a fence round the plot, a fire pit with benches, and the garage, whose roller door opens with E (it's empty for now: the car comes later). The road runs past the gate, over the hills and into town: an arcade, a game shop, a cafe, a mart, a workshop, a diner and a block of flats round one street, with neon signs, benches and street lamps. Beyond that it's hills and woods down to the beach and the sea; invisible walls out in the water stop you walking off the edge.

A day lasts 24 minutes (a game hour a real minute). The sun rises in the east and sets in the west, the sky goes from blue through sunset orange to night, and at night the street lamps, the porch light and the town's windows come on. The rooms keep their own neon lighting whatever the time: only the outside is lit by the sun and moon (it's on its own render layer), and the ambient light eases between the room's and the sky's as you walk through a door.

Everything outside is generated when the launcher starts, from one height function (`scripts/world/island.gd`): noise hills inside an island mask, pressed flat under the plot, the road and the town. The same heights drive the terrain mesh, its collision, the road and where trees grow. Trees are low-poly and built in code, drawn with MultiMeshes in 60 m chunks; rocks, bushes and ferns are Poly Haven models.

## The car

A purple sports car waits in the garage (open the roller door with E). E on the car gets you in; you drive from the driver's seat, looking round the cabin with the mouse, or press C for a chase camera behind it. W accelerates, S brakes and then reverses, A and D steer, Space is the handbrake (the back end steps out), L the headlights, R the radio (the same chiptune as the bedroom's), E gets you out once you've stopped. The handling is arcade: grippy all-wheel drive, little body roll, downforce that grows with speed, steering that tightens at speed, and if it ends up on its roof it rolls itself back over after a couple of seconds.

Anything you're carrying can go in it: look at the car and press E, and it rides on the passenger seat (four things at most); pick it up to take it out again.

It runs on fuel: a 40 litre tank that lasts about four and a half minutes flat out, shown on the dashboard. Fill up at the station at the west end of town (park by a pump, get out, E on the pump), or carry the jerrycan from the garage to the car and press RMB to pour in its 10 litres; RMB at a pump fills the jerrycan again. With an empty tank the engine does nothing.

## Saving

The launcher picks up where you left it. It saves every minute, when you start a game, and when you quit (or close the window): where you are, or that you're in the car; the time of day; which doors and drawers are open; the room lights, TV and radio; where every loose object is (the mug, the remote, the jerrycan and how full it is...); and the car: where it's parked, its fuel, headlights, radio and what's on the passenger seat. Game cases aren't saved: they live on their shelves, built from your library.

The save is `save.json` in the launcher's user folder (`%APPDATA%\Godot\app_userdata\Game Room Launcher` on Windows). It's written to a temporary file and then moved into place, so a crash mid-save can't break it; if it's ever unreadable, the house just starts fresh and says so. **Start over** in the Esc menu (click it twice) deletes the save and rebuilds everything as new.

## Controls

| Key | Action |
| --- | --- |
| W A S D / arrows | Move |
| Mouse | Look |
| Shift | Sprint |
| Space | Jump |
| E (tap) | Use what you're looking at: open a door or drawer, flip a switch, turn the TV or radio on, sit down, open the PC library, play the arcade, close the running game (console or TV). Small things (controller, mug, book, remote) get picked up. Game cases don't react to a tap: hold E to carry one to the console |
| E (hold) | Take a game case off its shelf |
| E (carrying) | Drop it. At the console with a game case: insert it and play |
| Left mouse | Throw what you're carrying |
| Right mouse | Use what you're carrying (the TV remote changes channel) |
| F | Flashlight |
| X | Remove the game you're looking at from the room (it stays installed) |
| Esc | Menu: mouse sensitivity, field of view, volume, invert Y, show/hide the controls bar, graphics, start over, quit |

In the car:

| Key | Action |
| --- | --- |
| W | Accelerate |
| S | Brake, then reverse |
| A D | Steer |
| Space | Handbrake |
| Mouse | Look round the cabin |
| C | Cockpit / chase camera |
| L | Headlights |
| R | Radio |
| E | Get out (once stopped) |

## Adding games

Sit down at the PC (or just look at its monitor) and press E to open the library.

**One game:** "Add one game" lets you pick its `.exe` (or a `.lnk` shortcut) and confirm the name. The name is guessed from the game's folder, skipping generic folders like `bin`, `x64` or `Binaries/Win64`.

**Scanning:** add the folders your games live in (for example `D:/Games`) and press Scan now. Every subfolder counts as one game, and Windows' installed-programs list (the registry Uninstall keys) is always checked too. For each game folder the scanner picks the most likely main exe: name closest to the folder name, shallowest, largest. It skips uninstallers, crash reporters, redistributables and anti-cheat helpers, and ignores folders such as `_CommonRedist` and Unreal's `Engine`.

Results come up as a checklist. Games found in your folders are pre-ticked. Programs from the registry are pre-ticked only when their path looks like a game (contains `game` or `steamapps`), since that list also holds browsers and tools. Anything you untick, or later remove with X, is remembered and not suggested again; "Forget ignored" resets that. A quick scan also runs in the background every time the launcher starts, and tells you when it finds something new.

The library is saved to `games.json`, scan folders and ignored games to `settings.json`, both in Godot's user folder:

```
%APPDATA%\Godot\app_userdata\Game Room Launcher\
```

## Cover art

Each case shows the game's box art from [SteamGridDB](https://www.steamgriddb.com). Get a free API key from your SteamGridDB profile (Preferences > API), open the library on the PC, paste it into the Cover art field and press Save key. The key is stored in `settings.json`, never in the project. Setting the `SGDB_API_KEY` environment variable works too.

For every game the launcher searches SteamGridDB by name, takes the best match, asks for a static 600x900 grid (any size if there is none), downloads it and saves it as a PNG under `covers/` next to `games.json`. Each game is looked up once: art is cached, and games SteamGridDB doesn't know are remembered so they aren't asked about again. Network or key problems are not remembered, so those games are retried next start. "Re-download all art" starts over. Until art arrives, or when there is none, a case shows its title.

## How launching works

A game only starts from the console: drop or throw its case in.

Games start with their own folder as the working directory, because many games only find their data files that way. On Windows the launcher hands the job to PowerShell and .NET `ProcessStartInfo`, with literal paths, so brackets and apostrophes in folder names (common in repacks) are safe.

Games start directly (CreateProcess), the way Steam and Playnite start them. Starting them through the Windows shell instead would make Windows show "Open File - Security Warning" for every game whose files came out of a downloaded zip. The shell is only used where it's needed: for `.lnk` shortcuts, and as a fallback for games that must run as administrator (CreateProcess fails with error 740), which then get the normal UAC prompt.

## Graphics and power

The Esc menu has three graphics modes. **Battery saver** is the default: no reflections, bounce light, ambient occlusion, shadows or wall-wash lights, the 3D drawn at 75% and upscaled with FSR, no MSAA, capped at 30 fps. **Balanced** brings back the lights, shadows and ambient occlusion at 60 fps. **High** adds reflections in the floor and coloured bounce light, at the monitor's refresh rate.

Outside, the modes also set how far you can see (170 m, 300 m, 500 m, with fog before the edge), how much of the woods is drawn (55%, 85%, all), and how far the sun's shadows reach (35 m with two cascades on battery, up to 120 m with four on High). Trees cast shadows on Balanced and High only.

Whatever the mode, the launcher stops drawing completely while it's minimised or while a game is running in front of it, and drops to 10 fps when you tab away to something else. The TV and PC screens only redraw when what they show changes, and the running-game check runs every 8 seconds.

## Running games

Every 3 seconds, on a background thread, the launcher lists the computer's processes (PowerShell `Get-Process`) and checks them against your library. A game counts as running when a process has the same name as its .exe, or runs from inside the game's own folder. The folder check catches games whose .exe only starts the real one (`Game.exe` starting `Binaries/Win64/Game-Win64-Shipping.exe`). It is skipped for shared folders like `C:/Games` or `Program Files`, so one game can't claim every other game in them. That way a game counts whether you started it here, from Steam or from a desktop shortcut, and a game that's already running when the launcher opens goes straight into the console.

Closing is always the normal kind: the launcher runs `taskkill` without `/F`, which sends the game's windows the same close message as clicking X, so the game can save. It never force-kills. Some games ask "are you sure?" or ignore the request; then the console and TV keep saying they're waiting, and E asks again. A game running as administrator can't be closed by a launcher that isn't. A game that never shows up as running within 45 seconds of starting (one that hands off to a process outside its folder) has its case given back.

## Tests

CI runs every test on each push with GDScript warnings promoted to errors (`tests/strict_warnings.cfg`), then exports the Windows build.

Run everything locally with one command (needs Python 3 for the mock API server):

```
GODOT=/path/to/godot tests/run_tests.sh
```

**The smoke test** (`tests/smoke_test.gd`) builds both rooms with its own temporary library, settings and cover cache, then plays them like a person would. It checks the cases are real-size and sit correctly on their ledges (leaning back) and bookcases (spine-out, filled from eye level), the most recently played game comes first, cached covers land on cases, the TV and the posters; looking at a case focuses it with the right prompt and TV preview; tapping E on a case does nothing; holding E picks a case up and it turns to face you; inserting it into the console launches it, and one that fails to start floats back; a running game (from a fake process list) sits locked in the console and shows RUNNING on the TV, E closes it the normal way, a refused close says why, and the case goes home once the game exits; process matching handles starter .exes, letter case and shared folders; a shelf calls a dropped case home; the mug can be picked up and thrown; the door swings; the remote rides out in the nightstand drawer; light switches only switch their own room; the gaming chair, bean bag and bed each put your eyes at their own height; the radio plays; the remote flips TV channels; Esc opens the menu through Godot's real input pipeline and settings save; the PC opens the library; the arcade drops a game into the console. Outside: the world's parts are all there; the plot and town are flat and the sea floor is below the sea; the terrain collision matches the height map on the plot and up on the hills; the sun lights only the outside and no room light leaks out; you can walk out of the front door (the open doorway is really clear: the door's collision swings with it) and stand on the porch; outside, the ambient light becomes the sky's; 13:00 is day with the lamps off and 23:00 night with them on; the garage door rolls up; Battery saver draws less of the island than High. The car: parked in the garage on its four wheels; something you carry can be put in and rides along; getting in puts you in the cockpit with the driving controls shown; W drives it out of the garage and burns fuel; you can't get out at speed; C, L and R switch camera, headlights and radio; braking and the handbrake stop it, and you get out beside it on your feet; picking the cargo back up takes it out; with an empty tank it won't go; the jerrycan pours 10 litres and refills at a pump; parked at a pump it fills up; flipped on its roof, it rights itself. Saving: with the time, doors, a drawer, the lights, TV and radio, the mug, the jerrycan and the car (parked, fuel, headlights, a book on the seat, you in the driver's seat) all changed, a brand new launcher loading the save gets every one of them back; a broken save file is refused with a message; Start over deletes the save. It also covers the library, settings, scanner (fake Unity, Unreal and repack install folders, sample registry output, the checklist flow) and the PowerShell launch script (direct start for .exe, shell for .lnk, admin fallback, safe quoting).

**The cover art test** talks real HTTP to `tests/mock_sgdb.py`, a small stand-in for the SteamGridDB API with the same endpoints. It checks the 600x900 lookup, the any-size fallback, games with no art, the disk cache surviving a restart, a wrong API key (one failed request, nothing remembered, retried once the key is fixed), an unreachable server, and re-downloading.

## Structure

```
project.godot             Engine config
export_presets.cfg        Windows Desktop export (single .exe, game embedded)
scenes/main.tscn          Entry scene (just a root node with main.gd)
scripts/main.gd           Wiring: rooms, lights, shelves of games, HUD, menu, dialogs, scan and art flow
scripts/rooms/game_room.gd  The gamer's room: shell, RGB lighting, TV wall, seating, PC corner, decor
scripts/rooms/bedroom.gd    The bedroom: bed, dresser, nightstand, radio, lamp, window
scripts/rooms/furniture.gd  Shared furniture: drawer units, plant and decor models, rugs, posters, lamps, small items
scripts/world/island.gd   The island's shape: one height function, flat plot, road and town
scripts/world/world.gd    Terrain mesh and collision, sea, edge walls; puts it all on the outdoor layer
scripts/world/day_night.gd  Sun, moon, sky colours, fog, night lights
scripts/world/house_exterior.gd  Cladding, roofs, porch, windows, garage, path, fence, mailbox, fire pit
scripts/world/town.gd     The road and the town: buildings, signs, pavements, benches, street lamps
scripts/world/nature.gd   Trees, rocks, bushes and ferns in MultiMesh chunks
scripts/world/garage_door.gd, mailbox.gd
scripts/vehicles/car.gd   The sports car: arcade driving, cockpit and chase cameras, lights, radio, fuel, cargo
scripts/vehicles/fuel_pump.gd, jerrycan.gd
shaders/terrain.gdshader  Grass, sand and rock blended by height and slope
shaders/sea.gdshader      The sea
scripts/materials.gd      Named PBR surfaces from the CC0 textures, and glTF model loading
scripts/player.gd         First-person controller: focus ray, tap/hold E, carry, throw, sit, flashlight
scripts/game_case.gd      A real-size game case: cover, spine, prompt (a Pickable)
scripts/props/            pickable, shelf (ledge/bookcase), door, drawer, light_switch, tv, tv_remote,
                          radio, chair (sofa/gaming chair/bean bag/bed), console, led_strip, pc_monitor,
                          arcade, ceiling_fan
scripts/build.gd          Geometry helpers (box/cylinder meshes and shapes, materials)
scripts/save_game.gd      Saving and loading the house, the island and the car
scripts/game_library.gd   games.json: load/save/add/remove, recently played, name guessing
scripts/game_launcher.gd  Starts a game in its own folder (PowerShell + ProcessStartInfo)
scripts/game_monitor.gd   Which library games are running, and closing them the normal way
scripts/game_scanner.gd   Finds games in scan folders and the Windows registry
scripts/cover_art.gd      SteamGridDB lookups, downloads and the on-disk cover cache
scripts/sfx.gd            Sound effects synthesized in code
scripts/launcher_settings.gd  settings.json: scan folders, ignored games, SteamGridDB key, menu options
tests/smoke_test.gd       Headless play-through of both rooms, the island, the library and the scanner
tests/cover_art_test.gd   Cover art over real HTTP against the mock API
tests/mock_sgdb.py        Stand-in SteamGridDB API server for the cover art test
tests/run_tests.sh        Runs both
tests/strict_warnings.cfg Turns GDScript warnings into errors for CI
assets/textures/          CC0 textures (albedo, normal, roughness) from Poly Haven
assets/models/            CC0 glTF models from Poly Haven
CREDITS.md                Where every asset comes from
.github/workflows/        CI: strict tests, then the Windows build
```
