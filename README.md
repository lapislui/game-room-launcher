# Game Room Launcher

[![Test and build](https://github.com/lapislui/game-room-launcher/actions/workflows/build.yml/badge.svg)](https://github.com/lapislui/game-room-launcher/actions/workflows/build.yml)

**Moved:** new work continues at [game-room-launcher-kenney](https://github.com/lapislui/game-room-launcher-kenney), which has the full history plus Kenney CC0 models. This repo is no longer updated.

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

Look at the car and press Tab to open its boot: 12 slots for goods and pocketed things, separate from the passenger seat. Hard crashes dent it: the dashboard shows DAMAGED below 60%, and a battered car pulls less. A repair kit (LMB on the car, from outside) fixes half the damage.

It runs on fuel: a 40 litre tank that lasts about four and a half minutes flat out, shown on the dashboard. Fill up at the station at the west end of town (park by a pump, get out, E on the pump), or carry the jerrycan from the garage to the car and press RMB to pour in its 10 litres; RMB at a pump fills the jerrycan again. With an empty tank the engine does nothing.

## Inventory, the garden and solar power

You have a backpack: a hotbar of 9 slots along the bottom of the screen (1-9 or the mouse wheel to pick one) and 18 more slots behind it. Tab opens the backpack window: drag things between slots, Shift+click to move a stack straight across (to a crate or the car boot, or between hotbar and backpack), drag one out of the window to drop it.

Everything small goes in it. Tap E on the mug, a book, the remote, the controller or anything you've dropped and it goes into your backpack; pick its slot and it comes out into your hands, switch away and it goes back. Hold E still carries things in your hands (game cases only ever go in your hands that way; G pockets whatever you're carrying). Q drops one of what you've selected, Shift+Q the whole stack. If the backpack's full, tap E carries the thing instead, and goods you're given land at your feet.

The items are all original, in the spirit of solarpunk builders and road-trip games:

| Item | What it does |
| --- | --- |
| Solar panel | Charges battery banks within 12 m while the sun is up (nothing indoors or at night) |
| Wind turbine | A little power, day and night |
| Battery bank | Stores 100 units; four LEDs show how full it is |
| Garden lamp | Lights up at night if a charged battery bank is within 12 m, and slowly drains it |
| Planter box | Sow seeds with LMB, water it with the watering can, harvest with E when it's ripe (8 game hours of growing; each watering lasts 6). Tomatoes give 3, lettuce and sunflowers 1, plus 2 seeds back |
| Seeds | Tomato, lettuce and sunflower |
| Watering can | Holds 5 waterings (the blue bar on its slot). Fill it at a rain barrel or the garden tap on the garage's east wall |
| Rain barrel | Fills up slowly outdoors |
| Storage crate | 12 slots. Look at it and press E or Tab |
| Tomato, lettuce, sunflower | Your harvest. LMB eats one |
| Repair kit | Fixes half the car's damage |
| Camping lantern | Lights up around you while it's in your hand |

Placeable things (panels, batteries, turbines, lamps, planters, barrels, crates) show a green ghost where they'll go when selected: look at flat ground up to 5.5 m away, R turns it, LMB puts it down (the ghost turns red if something's in the way). Hold E on something you've put down to pick it back up; a planter with a crop or a crate with things in it says so first.

A starter crate in the garage has a couple of planters, seeds, the watering can, two panels, a battery bank, lamps, a rain barrel, repair kits, the lantern, a paraglider, a fishing rod, binoculars, building materials, two wall lamps and a potted plant. More is free in town: three market stalls on the pavement in front of the shops (SEED & SOIL, SUNWORKS and ROAD READY) hand out whatever you take with E. There's no hunger or survival: it's all just for building a little garden.

## Getting around: crouch, swim, glide, sleep, the map

- **Crouch and crawl**: hold Ctrl to crouch, or tap C: once to crouch, twice to crawl, a third time to stand. Crouched you fit under 1.2 m, crawling under 0.8 m (try the hollow log lying in the west yard: too low to crouch through). You only get up again once there's room over your head.
- **Slide**: sprint, then crouch (C or Ctrl): you skid along fast and low for most of a second, then stand.
- **Climb and vault**: jump facing something waist- to head-high (0.45 to 2 m) and you climb up onto it. If it's low and thin with ground beyond, like the yard fence, you vault clean over and keep running.
- **Ladders**: there's one on the garage's east wall. E gets on (from the bottom or the roof), W and S climb, at the top you step off onto the roof, and Space or E lets go. The garage and house roofs are solid now, so you can walk about up there or glide off.
- **Lean**: hold Alt and press A or D to peek round a corner without stepping out. You lean as far as the wall allows. (Keyboard only for now.)
- **Head bob, landing and footsteps**: your view sways gently as you walk and dips when you land from a height. Both can be turned off in the menu (Head bob and landing dip). Footsteps sound different on grass, sand, road, concrete and stone, wood floors and decks, and in shallow water; ladder rungs clank.
- **Swim**: walk out into the sea and once it's past your waist you swim. You float at the surface; Space swims up, Ctrl / C dives (the screen goes blue-green under water). Walk back up the beach to get out.
- **Paraglider**: with one in your backpack (one's in the starter crate, more at ROAD READY), jump again while in the air and it opens. You sink at about 1.8 m/s and fly forward at 8 m/s: W dives faster, S slows you down, A and D drift sideways, Space lets go. It folds away when you land or hit the water. The hills are the place to launch from.
- **Sleep**: sit on the bed, and from 6 pm press Z to sleep till 7:00. The night passes properly: watered crops grow, turbines charge batteries, rain barrels fill. The game saves as you wake.
- **Compass and map**: the bar at the top shows your heading and markers for home, the car, town, the fuel station and the market, with the distance to whichever you're facing. The minimap in the top-right corner turns with you. M opens the whole island map.

## Title screen and pause screen

The game opens on a title screen: Continue (or Start, the first time), New game (asks twice, then wipes the saved island), Settings, Controls, Credits and Quit. It works with the mouse, the keyboard's arrows and Enter, or a controller's d-pad and A.

Esc (Menu on a controller) pauses everything and shows the pause screen: Resume, Build mode, Journal, Planner, Photo mode, Settings, Controls, Save game, Main menu and Quit. Esc goes back a page, and from the pause screen back into the game. Settings has the sliders and options from before, plus Start over.

## Build mode: placing and building

B (or Build mode on the pause screen) opens build mode. Its bar takes the hotbar's place. Everything comes out of your backpack.

**Place** (like Nomad Drive): everything placeable you're carrying, with how many you have. Things snap to a 0.25 m grid shown under the ghost: on the ground, floors and roofs, on walls (the wall shelf, wall lamp and posters go on walls and only there), and on the car's roof rack, where they ride along when you drive (a solar panel up there still charges a battery bank nearby). R turns things a quarter turn at a time. The ghost goes red, with the reason in the prompt, if something's in the way or the spot's wrong.

**Build** (like Solarpunk): floors, walls, windows, doorways, glass walls, pillars, railings, stairs and roofs, in wood or stone (F switches). They snap to a 2 m grid: floors, stairs and roofs into cells, walls, windows, doorways and railings onto cell edges, pillars onto corners, and aiming at a floor's top builds on top of it, so you can stack levels (walls are 2.5 m). Stairs are two cells long and climb one level. Pieces can dig into a hillside, which makes good foundations. Each costs materials: a floor or wall 4 planks or stone blocks, a window 3 plus 2 glass, stairs 6, and so on (the bar shows the cost and goes red if you're short). Hold E on a piece to take it down and get its materials back.

Materials: planks, stone blocks and glass panes come free at the new BUILDERS' YARD stall at the start of town, some in the starter crate, and in some morning packages. The new HOME & GARDEN stall has decor: potted plants, rugs, benches (you can sit on them) and tables; BUILDERS' YARD also has wall shelves, wall lamps and posters.

In build mode: Tab switches Place and Build, 1-9 or the wheel picks, F changes the material, R rotates, LMB places, B or Esc leaves. On a controller: LB/RB pick, Y switches, D-pad up changes the material, D-pad right rotates, RT places, B leaves. Outside build mode, selecting a placeable in the hotbar still shows the same ghost and grid.

## Camera, zoom and photo mode

- **Third person**: V (or the menu's Third-person view) swings the camera behind your shoulder, pulled in so walls don't get in the way. You have a body now: it walks, runs, crouches, crawls, swims, glides, climbs and sits. In first person you only see its shadow.
- **Zoom**: hold the middle mouse button for 2x. **Binoculars** (in the starter crate, or free at ROAD READY) give 5x behind a binocular mask while you hold LMB; mouse look slows down to match.
- **Photo mode**: P (or the menu). The world pauses, the HUD disappears and a free camera floats where you were: WASD to fly, Space / C up and down, Shift faster, mouse to look, wheel to zoom; click or Enter takes the photo (H hides the hints, P or Esc goes back). Photos are saved in the game's photos folder and copied into your Pictures folder under "Game Room Launcher". On a controller: sticks, LT/RT down and up, LB/RB zoom, A for the photo, B back.

## Fishing

With the fishing rod in your hand (one's in the starter crate, more at ROAD READY), look out to sea within 25 m (from the beach, a jetty of rock, anywhere with open water) and LMB to cast. When the float dips with a splash and "Something's biting!", LMB within a second and a bit to reel it in, or it gets away and you wait again. Sardines and golden bream are common, mackerel less so, red snapper is rare, and the glowfin only bites at night. Sometimes it's an old boot. Rain makes them bite sooner. Fish stack in the backpack and LMB eats one.

## The journal: goals and achievements

J opens the journal: the next three goals to try, then all 30 achievements with a tick or their progress ("Grow your first tomato", "Drive to town", "Catch 10 fish", "Find all 30 shells and gems", "Glide 100 m", "Get caught in the rain", "Plan something in your planner"...). Finishing one plays a chime and says so.

## Shells and gems

Thirty glowing shells and gems are hidden round the island: up on the roofs, inside the hollow log, along every beach, on the sea floor in the shallows (dive!), on the hilltops, in the woods and meadows, round the town. Walk into one to pick it up. Each one you find appears on the collection shelf on the bedroom's south wall, with a count. Letters in the post drop hints.

## The mailbox

The mailbox at the gate gets post, and its red flag goes up when there's something in it. E (or Tab) opens it like a crate.

- **Your new games**: when a scan finds a game you've installed since last time, its case arrives in the mailbox instead of appearing on the shelf. Take it out and carry it to the shelves (it knows its spot: H sends it home too). Games you already had the first time count as delivered.
- **A care package every morning** at 7:00: seeds, a panel or lamp, sometimes a repair kit or a couple of fish.
- **Letters and postcards** on most days: a dozen of them, about the island and with hints for the shells and gems. Select one and LMB to read it.

## Weather

Clear, cloudy, windy, foggy or rainy, changing every few game hours. The sky greys and the sun weakens under cloud; fog pulls the view in close; rain falls round you outdoors. It does things too: rain waters your planters and fills rain barrels five times faster, cloud and rain cut what solar panels make, wind doubles what turbines make, and fish bite sooner in the rain.

## Life on the island

Flocks of birds wheel over the hills by day and gulls circle the shore; rabbits graze in the meadows and bolt if you get close; butterflies flit round the garden by day and fireflies drift over the yard at night.

Six people live in town (Asha, Ravi, Meera, Tom, Lina and Old Joe). They stroll the pavements and the market, stop to look at you when you're near, and E gets a line from them: news, tips and hints. At night most go home; the night owls stay out.

## Your planner, with reminders

N opens your planner: a to-do list and alarms on your real computer clock. Add what, an optional time, whether it repeats (once, every day, weekdays) and whether it should ring like an alarm. Ten minutes before a timed item you get a heads-up; when it's due a banner shows it, and an alarm keeps ringing until you dismiss it (E) or snooze it for 5 minutes (Z). You can also pick who from town brings each reminder (or leave it to whoever is nearest), and they tell you in person, like someone you asked to remind you:

- At the 10-minute heads-up they walk over and wait in your garden: on one of the two garden benches by the path to the front door, or on a bench you placed in the yard. They sit with a book or a cup of tea, wave and say hi when you come outside, and if you walk up and press E they tell you what they're waiting for. You can sit on the garden benches too.
- They set off early enough to reach you on time (from the bench that's a few seconds), wherever you are on the island, walking along the road and in through the yard gate instead of through walls. At night they come out specially, even if they'd normally be home.
- When they spot you they whistle, wave and call out; when they reach you they tell you ("There you are! It's time: Call mum!").
- If you walk off, they follow and say it again. Press E to tell them you've got it, and they head back to town.
- If you're indoors, they knock on the front door and call it through, then knock once more. Step outside and they come over.
- If you're swimming, they shout it from the beach. If you drive off, they give up after a few minutes and leave you a note on screen.

When you chat to them they mention what's next.

## Synvy: your task app, on the bench by the front door

Synvy sits on her own bench against the house, just right of the front door, with a tablet, day and night (the two benches by the path stay free for messengers). She's the in-game face of [Synvy](https://synvy.vercel.app), the task app with accounts, friends and task assignment. Press E on her to open Synvy:

- **Sign in or create an account.** The server address is on the sign-in page (default `https://synvy.vercel.app`) and is saved in `settings.json`. Signing in saves only the session token, in `synvy_session.cfg` in the launcher's user folder on this PC; your password is never stored. Sign out forgets the token.
- **Tasks.** Five lists: Open, Today (yours to do), Given to me, I gave away, and Done. Each task shows its due time, priority, category, and "From @alex" or "To @sarah". Mark it done (or reopen it), give it to a friend, or delete it. To add one: what, optional day (today or tomorrow) and time, priority, category, and who it's for (you or a friend).
- **Friends.** Your friends list, finding people by name or username, adding them (both of you can then give each other tasks) and removing them.
- **Alerts.** While you're signed in, the game checks Synvy every 20 seconds, even when it's hidden in the tray. When someone gives you a task:
  - Synvy waves and calls it out ("New task! @alex assigned you: ...").
  - A note pops up in the game, and a Windows notification shows.
  - The task list refreshes. The Alerts tab keeps the recent ones.
- **Your planner.** Every open task of yours with a due time (today or later) becomes a planner item, so you get the 10-minute heads-up, the banner and a Windows notification, and a townsperson brings it to you like any reminder. Ticking it off in the planner marks it done in Synvy. Finishing or deleting it in Synvy (here, on the web or on your phone) takes it out of the planner. Tasks you gave to someone else stay out of your planner.

Synvy greets you when you walk past: how many tasks you have today, and how many came from friends. The game always asks Synvy for JSON (the Accept header and `?format=json`), since the server answers some clients in plain text otherwise.

## Tray icon and Windows notifications

The launcher puts a Game Room icon in the Windows notification area (the system tray). Right-click or click it for its menu:

- Open Game Room, or open the Planner
- See what's next
- Snooze or dismiss a ringing alarm
- Turn Windows notifications on or off
- Turn "Start with Windows" on or off
- Quit

Windows notifications (the pop-ups bottom-right, which also stay in the notification centre) show for:

- Planner heads-ups and on-time reminders
- Alarms, which stay on screen with Snooze 5 min and Dismiss buttons that work even while the game is hidden
- A game starting ("Now playing"), a game closing (with how long you played), and a game still running when you quit

They show even while you're playing, and clicking one opens the game.

Closing the window asks: hide to the tray, or quit. In the tray the island pauses and nothing is drawn, so it uses almost no power, but reminders, alarms and game detection carry on. "Don't ask again" remembers the choice, and Settings has it as "Closing the window" (Ask me / Hide to tray / Quit), plus "Windows notifications" and "Start with Windows, in the tray". Start with Windows is on by default; it opens the game quietly in the tray when you sign in. Opening the game again while it's in the tray just brings the hidden copy back.

How it works: notifications go through the Windows PowerShell 5.1 that comes with Windows, so nothing needs installing. On start, the .exe registers three things under HKEY_CURRENT_USER (no admin needed): a "Game Room" identity for notifications, a gameroom: link handler for the notification buttons (a tiny script that passes the click back to the running game), and the "Start with Windows" entry. Godot can't hide its main window, so hiding to the tray minimises it and then hides it with the Windows ShowWindow call. Tick things off when they're done. The planner is kept in its own file (planner.json), so Start over doesn't wipe it.

## Music and sound

Calm background music, original and generated for the game: two day tunes, an evening one and a quiet night one, each followed by a little silence. It has its own volume slider in the menu. Underneath it, the island: birds by day and crickets at night (muffled indoors), waves that get louder near the shore, wind when it's windy or you're up high or gliding, and rain.

## Tidy up: it was all a dream

Made a mess? Press H (R3 on a controller). The room goes soft and lavender, a chime plays, and every loose thing (the mug, the books, the controller, the duck, the remote, the jerrycan, game cases left lying about, whatever's on the car seat, even what you're carrying) lifts up and drifts back along a gentle arc, trailing golden sparkles, and settles exactly where it was when the house was built. Things in your backpack, things you've put down yourself (panels, planters, crates) and the game in the console stay where they are, and something sitting in an open drawer is already in its place.

## Controllers

Xbox, PlayStation and generic USB pads all work (Godot maps them all to the same layout). Plug one in and press any button: the prompts and controls bar switch to that pad's button names (A/B/X/Y, or Cross/Circle/Square/Triangle); touch the keyboard or mouse and they switch back.

| Button (Xbox / PlayStation) | On foot | In the car |
| --- | --- | --- |
| Left stick | Move | Steer |
| Right stick | Look | Look round the cabin |
| A / Cross | Jump, climb a ledge, vault a fence, open the paraglider | Handbrake |
| B / Circle | Crouch, crawl, stand (sprinting: slide) | |
| X / Square | Use / pocket (tap), carry (hold) | Get out |
| Y / Triangle | Backpack; on the bed, sleep | Camera |
| RT / R2 | Use the selected item, throw | Accelerate |
| LT / L2 | Use what you're carrying | Brake, reverse |
| LB RB / L1 R1 | Previous / next hotbar slot | Headlights / radio |
| D-pad | Up flashlight, down drop, left pocket, right rotate | |
| L3 | Sprint | |
| R3 | Tidy up (everything floats home) | |
| View / Share | Map | Map |
| Menu / Options | Menu | Menu |

In the backpack window: the d-pad moves the highlight, A picks a slot up and A again puts it down (swapping or stacking), X sends it across to the crate or boot, LT drops it, B backs out. The Esc menu works with the d-pad and A too.

## Saving

The launcher picks up where you left it. It saves every minute, when you start a game, and when you quit (or close the window): where you are, or that you're in the car; the time of day; which doors and drawers are open; the room lights, TV and radio; where every loose object is (the mug, the remote, the jerrycan and how full it is...); the car: where it's parked, its fuel, headlights, radio, condition, its boot and what's on the passenger seat; your backpack and which slot is selected; and everything you've put down (with each planter's crop, each battery's charge, each barrel's water and each crate's contents) and anything you dropped. Game cases aren't saved: they live on their shelves, built from your library.

The save is `save.json` in the launcher's user folder (`%APPDATA%\Godot\app_userdata\Game Room Launcher` on Windows). It's written to a temporary file and then moved into place, so a crash mid-save can't break it; if it's ever unreadable, the house just starts fresh and says so. **Start over** in the Esc menu (click it twice) deletes the save and rebuilds everything as new.

## Controls

| Key | Action |
| --- | --- |
| W A S D / arrows | Move |
| Mouse | Look |
| Shift | Sprint |
| Space | Jump |
| E (tap) | Use what you're looking at: open a door, drawer or crate, flip a switch, turn the TV or radio on, sit down, open the PC library, play the arcade, close the running game (console or TV), harvest a ripe planter, take something from a stall. Small things (controller, mug, book, remote, dropped goods) go into your backpack. Game cases don't react to a tap: hold E to carry one to the console |
| E (hold) | Carry something in your hands (take a game case off its shelf); pick up something you put down |
| E (carrying) | Drop it. At the console with a game case: insert it and play |
| 1-9 / mouse wheel | Select a hotbar slot |
| Tab (or I) | Backpack window; looking at a crate or the car, theirs too |
| Left mouse | Throw what you're carrying, or use the selected item: put it down, sow, water, eat, repair |
| Q / Shift+Q | Drop one / the whole stack (or what you're carrying) |
| G | Put what you're carrying into the backpack |
| R | Turn the thing you're about to put down |
| Ctrl (hold) / C | Crouch (C again: crawl, again: stand); sprinting, slide; in the water, dive |
| Space at a ledge or fence | Climb up onto it / vault over it |
| Alt + A / D | Lean left / right |
| Space in mid-air | Open the paraglider (if you have one); Space again lets go |
| Z | On the bed, after 6 pm: sleep till morning |
| B | Build mode (Tab: Place / Build, F: material, R: rotate, LMB: place) |
| M | Island map |
| V | First / third person |
| Middle mouse (hold) | Zoom 2x (binoculars selected + LMB: 5x) |
| P | Photo mode |
| J | Journal: goals and achievements |
| N | Planner: to-dos, alarms and reminders |
| H | Tidy up: every loose thing floats back to its place |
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

**The smoke test** (`tests/smoke_test.gd`) builds both rooms with its own temporary library, settings and cover cache, then plays them like a person would. It checks the cases are real-size and sit correctly on their ledges (leaning back) and bookcases (spine-out, filled from eye level), the most recently played game comes first, cached covers land on cases, the TV and the posters; looking at a case focuses it with the right prompt and TV preview; tapping E on a case does nothing; holding E picks a case up and it turns to face you; inserting it into the console launches it, and one that fails to start floats back; a running game (from a fake process list) sits locked in the console and shows RUNNING on the TV, E closes it the normal way, a refused close says why, and the case goes home once the game exits; process matching handles starter .exes, letter case and shared folders; a shelf calls a dropped case home; the mug can be picked up and thrown; the door swings; the remote rides out in the nightstand drawer; light switches only switch their own room; the gaming chair, bean bag and bed each put your eyes at their own height; the radio plays; the remote flips TV channels; Esc opens the menu through Godot's real input pipeline and settings save; the PC opens the library; the arcade drops a game into the console. Outside: the world's parts are all there; the plot and town are flat and the sea floor is below the sea; the terrain collision matches the height map on the plot and up on the hills; the sun lights only the outside and no room light leaks out; you can walk out of the front door (the open doorway is really clear: the door's collision swings with it) and stand on the porch; outside, the ambient light becomes the sky's; 13:00 is day with the lamps off and 23:00 night with them on; the garage door rolls up; Battery saver draws less of the island than High. The car: parked in the garage on its four wheels; something you carry can be put in and rides along; getting in puts you in the cockpit with the driving controls shown; W drives it out of the garage and burns fuel; you can't get out at speed; C, L and R switch camera, headlights and radio; braking and the handbrake stop it, and you get out beside it on your feet; picking the cargo back up takes it out; with an empty tank it won't go; the jerrycan pours 10 litres and refills at a pump; parked at a pump it fills up; flipped on its roof, it rights itself. Inventory: the starter crate opens in the backpack window and Shift+click empties it; seeds stack and spill over; the mug pockets with a tap, comes out when its slot is selected, goes back when you switch away and leaves the backpack when dropped; a planter shows a green ghost on the lawn, goes down with LMB on the outdoor render layer, takes seeds and water, doesn't grow dry, ripens when kept watered, can't be picked up with a crop in it, harvests 3 tomatoes and goes back in the backpack with hold E; a tomato can be eaten; a midday panel charges a battery bank, a lamp lights from it at night and goes out when it's flat; the rain barrel and garden tap fill the watering can; Q drops a tomato and tap E pockets it again; with a full backpack goods land at your feet and objects get carried instead; the stalls give things away; the car boot takes the lantern, damage lowers the car's condition and a repair kit fixes half of it; the lantern lights only while selected; the hotbar shows the icons. Life: your body only casts a shadow in first person and shows in third (V puts the camera behind you and it crouches when you do); binoculars zoom 5x behind their mask and middle mouse 2x; photo mode pauses, hides the HUD, flies the camera and saves a PNG; from the beach a cast lands in the sea, a bite can be reeled in or gets away, glowfin only at night; goals tick off and the journal opens; 30 shells and gems lie above ground, walking into one collects it and the bedroom shelf counts it; the morning post leaves a letter you can read and raises the flag, and a newly found game's case waits in the mailbox until you take it out; rain waters planters, fills barrels faster and dims panels, fog closes the view in, the weather never changes to itself; birds by day, crickets at night, waves on the beach, muffled birds indoors, a day track at noon and music muting at 0; birds, gulls, rabbits (which bolt) and butterflies, fireflies at night; six townspeople talk and mention your next plan; the heads-up shows 10 minutes before; routes from town to the front door go along the road and through the gate, and yard routes go round the house; at the heads-up the person you picked goes to wait on a garden bench, sits there with a book or tea while the other bench stays free, waves when you step outside, chats while waiting, then gets up when it's nearly time and reaches the front door in seconds; there are two garden benches by the path; the messenger sets off in time, calls out, walks up and tells you, follows you when you walk off and says it again, and goes back when you say thanks; at night, with you indoors, someone who'd be home comes out, knocks at the front door, and comes over when you step outside; the alarm rings, snoozes 5 minutes and rings again, done items stay quiet, and the planner is saved to its own file. Moving about: C crouches and lowers your eyes, you stay crouched under something low and stand once there's room; in deep sea you float at the surface, crouch dives under (the screen turns blue-green) and you float back up; jumping in mid-air with a paraglider opens it, you sink slowly and fly forward, it folds when you land, and without one you can't glide. Sleep: refused at noon; from the bed at 22:00 you wake at 7:00, watered lettuce grows its 6 hours, a turbine charges a battery bank, the game saves. Controllers: pads are told apart by name, Xbox, PlayStation and generic prompts show their buttons, the main actions all have pad bindings, a pad button switches the prompts and a key switches them back, the right stick turns you, and the backpack window moves a slot with A, right, A. The map: deep sea is blue and the house is drawn on it, facing -Z reads north and +X east, home, town, fuel, market and the car are marked, and M opens and closes the full map. Building: build mode opens with its bar in place of the hotbar and previews a potted plant with the grid, which snaps to 0.25 m and places from the backpack, and R turns the next one; a wall lamp goes flat on the garage wall facing out, a poster on the ground is refused; a plant on the car's roof rack rides along when the car moves; a wooden floor sits in a 2 m cell and costs 4 planks, the same floor twice is refused, a wall stands on the floor's edge on top of it, a window uses 2 glass, nothing builds without planks, taking a floor down gives the planks back, leaving build mode brings the hotbar back, and you can walk up the stairs. The pause screen pauses the world, opens settings, goes back a page with Esc, lists the controls and resumes; the title screen covers the paused game, Continue goes in, and Settings from it comes back to it. More moves: C cycles crouch, crawl and stand, crawling lowers your body to 0.7 m; crouching won't get through the hollow log but crawling does and you can stand once out; sprint then crouch slides faster than a sprint and you stand up after; the yard fence is vaultable and Space vaults it; a 1.4 m block is climbable and Space puts you on top; the garage ladder takes you up onto the roof (which sounds like stone) and back down from the top; Alt+D leans right without moving and straightens when let go; walking bobs the view, not with head bob off; landing from 4 m dips the view; footsteps are grass on the lawn, road on the road, wood indoors, stone on the garage floor, sand on the beach and water in the shallows, and every footstep sound exists. Tidy up: the mug, controller and jerrycan scattered on the floor, the book on the car seat and the duck in your hands all float home and are solid again, the book is off the seat, the pocketed remote stays pocketed, the haze lifts with its message, and a second press says nothing's out of place. Saving: with the time, doors, a drawer, the lights, TV and radio, the mug, the jerrycan and the car (parked, fuel, headlights, condition, the boot, a book on the seat, you in the driver's seat), the backpack (with a pocketed controller) and a half-grown planter all changed, a brand new launcher loading the save gets every one of them back; a broken save file is refused with a message; Start over deletes the save. Windows: the tray menu has Open, Snooze, Dismiss and Quit; heads-ups and alarms become notifications with the text escaped, and an alarm's Snooze and Dismiss links (passed back through the commands file) snooze it, stop it and take the notification down, while one for another item is ignored; turning notifications off in the tray stops them; a game starting and closing each send one; closing the window asks, hiding to the tray pauses, stops drawing and remembers the choice, reminders keep coming while it's hidden, the next close goes straight to the tray, and a notification click brings it back; a fresh heartbeat from another copy hands over but a stale one doesn't; the Run entry, link handler, app identity and window-hiding scripts are right; and the new settings are saved. It also covers the library, settings, scanner (fake Unity, Unreal and repack install folders, sample registry output, the checklist flow) and the PowerShell launch script (direct start for .exe, shell for .lnk, admin fallback, safe quoting).

**The Synvy test** (`tests/synvy_test.gd`) talks real HTTP to `tests/mock_synvy.py`, a stand-in for the Synvy API with the same endpoints and response shapes (0/1 flags, notification data as a JSON string). With two players, Keval and Alex, it checks:
- An unreachable server says so.
- Registering signs you in, and a username comes from the email when left out.
- Signing out forgets the token. A wrong password is refused with the server's reason. The token is saved but the password never is, the session survives a restart, and it isn't used for another server address.
- Search finds people. Adding a friend connects both ways.
- 18:30 in India goes up as 13:00 UTC and comes back as 18:30.
- A task given to Alex shows "To @alex" for Keval and "From @keval" for Alex, and Alex gets exactly one alert. A task for someone who doesn't exist is refused.
- A timed task Alex gives Keval, and Keval's own timed task, become planner items at the right local time. A task given away or with no time stays out, and syncing twice doesn't duplicate.
- Ticking it off in the planner finishes it in Synvy and takes it out; finishing it in Synvy takes it out too.
- Deleting and unfriending work, and an expired token signs you out with a message.

The smoke test also checks Synvy sits on her own bench with her tablet, messengers never take it, she says hello, and E opens her window on the sign-in page. It also fails on any script error in its output.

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
scripts/items/item_db.gd  Every item: name, kind, stack size, icon, small model
scripts/items/inventory.gd  Slots, stacking, moving, pocketing real objects, saving
scripts/items/placeable.gd  Things you put down; placeables/ has the panel, battery, turbine, lamp, planter, barrel, crate
scripts/items/item_systems.gd  Runs solar power, garden lamps, growing and rain once a second
scripts/items/supply_stall.gd, supply_sample.gd, item_pickup.gd, garden_tap.gd, watering_can.gd
scripts/ui/inventory_ui.gd  The hotbar and the backpack window (drag and drop, or a controller)
scripts/ui/map_hud.gd     Compass bar, minimap and the full island map
scripts/ui/glyphs.gd      Button names in prompts for keyboard, Xbox, PlayStation and generic pads
shaders/terrain.gdshader  Grass, sand and rock blended by height and slope
shaders/sea.gdshader      The sea
scripts/materials.gd      Named PBR surfaces from the CC0 textures, and glTF model loading
scripts/player.gd         First-person controller: focus ray, tap/hold E, carry, throw, sit, crouch, crawl, slide, vault, climb, ladders, lean, head bob, footsteps by surface, swim, glide, flashlight, backpack, placing
scripts/props/ladder.gd   Ladders (one on the garage)
scripts/game_case.gd      A real-size game case: cover, spine, prompt (a Pickable)
scripts/props/            pickable, shelf (ledge/bookcase), door, drawer, light_switch, tv, tv_remote,
                          radio, chair (sofa/gaming chair/bean bag/bed), console, led_strip, pc_monitor,
                          arcade, ceiling_fan
scripts/build.gd          Geometry helpers (box/cylinder meshes and shapes, materials)
scripts/character_body_look.gd  The stylised body and its poses (you and the townspeople)
scripts/photo_mode.gd     P: pause, free camera, save photos
scripts/build/build_mode.gd  B: placing on the grid (ground, walls, the car's rack) and building
scripts/build/structure.gd   The building pieces: floors, walls, windows, doorways, stairs, roofs...
scripts/items/placeables/decor.gd, wall_lamp.gd  Shelves, posters, plants, rugs, benches, tables, wall lamps
scripts/ui/main_menu.gd   The title screen; ui/menu_keys.gd and main.gd's pause screen
scripts/ui/build_bar.gd   Build mode's bar
scripts/goals.gd          Goals and achievements; ui/journal_ui.gd shows them
scripts/planner.gd        To-dos and alarms on the real clock; ui/planner_ui.gd edits them
scripts/synvy/          Synvy task app: client (synvy_client.gd), planner link; ui/synvy_ui.gd is its window, synvy_helper.gd Synvy on her bench
scripts/desktop/        Windows tray icon (tray.gd), notifications (notifier.gd), links, start-up and one copy at a time (desktop_link.gd); ui/close_dialog.gd asks on close
scripts/items/fishing.gd  Casting, bites and catches
scripts/world/weather.gd  Clear, cloudy, windy, fog, rain, and what they do
scripts/world/wildlife.gd Birds, gulls, rabbits, butterflies, fireflies
scripts/world/townsperson.gd, town_people.gd  The six townspeople
scripts/world/collectibles.gd  The 30 shells and gems and the bedroom shelf
scripts/world/post.gd, mailbox.gd  Morning packages, letters, new-game deliveries
scripts/audio/soundscape.gd  Music and the island's ambient sound
scripts/dream_tidy.gd     H: everything floats back to its place, with a dreamy haze (shaders/dream.gdshader)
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
