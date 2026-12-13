# Game Room Launcher

A walkable 3D room built in Godot 4.7 that launches the PC games installed on your machine. Walk up to a game, look at it, press E to play.

## Status

- [x] Phase 1: Walkable room with physics (first-person controller, pushable props)
- [ ] Phase 2: Game objects in the room + launching a game's .exe
- [ ] Phase 3: Library: pick .exe manually, auto-scan folders, read the Windows registry
- [ ] Phase 4: Cover art from SteamGridDB on each game object
- [ ] Phase 5: Polish: shelves/arcade cabinets, sounds, settings, Windows export

## Run it

1. Install Godot 4.7 (standard build, not .NET): https://godotengine.org/download
2. Open Godot, click Import, select this folder's `project.godot`.
3. Press F5.

## Controls

| Key | Action |
| --- | --- |
| W A S D / arrows | Move |
| Mouse | Look |
| Shift | Sprint |
| Space | Jump |
| Esc | Free the mouse |
| Left click | Capture the mouse again |

## Tests

Headless smoke test (loads the room, lets physics settle, checks the player lands on the floor):

```
godot --headless --path . --script res://tests/smoke_test.gd
```

Exit code 0 means it passed.

## Structure

```
project.godot        Engine config
scenes/main.tscn     Entry scene (just a root node with main.gd)
scripts/main.gd      Builds the room, lights, props, HUD and input bindings in code
scripts/player.gd    First-person CharacterBody3D controller
tests/smoke_test.gd  Headless smoke test
```

The room is generated in code rather than hand-placed in the editor, so its size and colors are constants at the top of `main.gd`.
