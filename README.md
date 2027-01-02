# Loot Shoot

Tactical roguelike shooter for the AYN Thor, built in Godot 4.7. Clear procedurally generated buildings, loot them, extract.

Design doc: https://claude.ai/artifact/98AoDBrsEHESiDWXZy5zdc

## Install on the Thor

Every push to `main` builds an APK automatically (GitHub Actions, about 5 minutes).

1. On the Thor, open https://github.com/Beefnasty96/Loot-shoot-/releases/latest
2. Tap **LootShoot.apk** to download, then open it and install (allow your browser to install apps if asked).
3. New builds install over the old one.

## Current step: shooting range (v0.4)

The game opens on a main menu (Play / Test levels / Settings / Quit; Play opens your characters, see *Characters and saves*; Settings has field of view, look sensitivity, aim sensitivity (while aiming down sights), invert look, crouch toggle/hold, bullet paths and **Credits**, and a **Graphics** column: frame rate 30 / 60 / uncapped (30 by default), render scale 100 / 85 / 70%, lighting High / Low; the same Settings page is in the pause menu). See *Performance settings*. Aiming down sights magnifies the view 1.5x at any field of view. The shooting range is a grey-box yard with cover, a range running out of the yard: five close lanes (targets at 25 ft and 25 / 50 / 75 / 100 yd) between walls, then an open field with **hanging steel at 200 / 300 / 500 / 800 / 1,000 yd** and a berm beyond (see *Long range*), a **barrier test row** (1/2 in drywall stud wall, 3/4 in plywood, 1/4 in glass, car door, 1/8 in and 1/4 in steel, 4 in brick, 6 in concrete) with a dummy behind each, a brick house with a drywall partition (dummy hiding behind it), and stairs to a platform.

| Thor control | Action |
| --- | --- |
| R2 | Fire (semi; full auto runs while held) |
| X | Reload (hold: check magazine) |
| D-pad left / right | Load for your **next** magazine (aiming a variable scope: magnification down / up) |
| D-pad down | Bullet paths + ballistics readout |
| Select | Inventory |
| A | Use: search a crate or body, pick up an item, open a door, trade (mirror: new look) |
| Left stick | Move |
| Right stick | Look |
| L3 | Sprint (third person, standing still: swap shoulder) |
| R3 | First / third person |
| L2 | Aim (zoom, always first person) |
| L1 | **Take cover** against what's in front of you (L1 again leaves) |
| R1 | **Vault** over / **climb up** onto what's in front; nothing to vault: **jump** |
| B | Crouch |
| Y | Next weapon (rifle, pistol, Ka-Bar); hold: fire selector SEMI / AUTO |
| Start | Pause + controls |

One job per button: A uses things, L1 is cover, R1 is vault/jump. There's no free lean; you lean out by peeking round the edge of cover with L2.

**Vault / climb / jump** (`scripts/combat/vault.gd`): face something 10 in to 4 ft high (a knee wall, a counter, a table, a fence, a ledge) and press R1. If it's thin and there's somewhere to land, you vault over (dropping up to 8 ft down the far side). If it's deep, you climb up onto it, as long as there's room to stand. The prompt says "R1  vault over" or "R1  climb up". It works from cover too (vault over the counter you're ducked behind). It takes about a second, and you can't shoot during it. Nothing happens if there's glass or a wall above it, or if you're too loaded down to sprint. A heavy load or hurt legs make it slower. R1 with nothing to vault is a hop about 2 ft high.

**Snap to cover** (`scripts/combat/cover.gd`): face furniture, a wall, a door frame or a window and press L1 (the prompt says "L1  take cover"). You snap tight against it.
- **Low cover** (2 ft 4 in to 4 ft 9 in: desks, counters, the wall under a window sill): you duck right down behind it, body and head below its top. Hold **L2** and you come up over it with your sights up; let go and you duck back.
- **High cover** (walls, door frames, window jambs, tall shelving): you stand against it. Within 4 ft of its edge, hold **L2** to step out round the edge and lean (toward the side you're looking if both edges are close); let go and you step back.
- **Left stick** slides you along it and stops short of its edge; pull away from it, or press L1, B or sprint, to leave.
- Glass isn't cover (bullets go through it), so the wall under a window is low cover up to the sill and you peek up through the window.
- While you're ducked, the AI looks for and aims at only what's above the cover's top, so behind a desk or a sill you really are hidden.

**Phones (e.g. Galaxy S25 Ultra):** with no gamepad connected, an on-screen Xbox-layout controller appears: floating move stick on the left half (L3 beside it = sprint), drag anywhere on the right half to look (also while holding RT, so you can fire and steer with one thumb), RT fire, LT aim (tap = stays on, hold = while held), LB cover, RB vault/jump, A B X Y, the D-pad, R3 view, View (inventory) and Menu (pause). It disappears the moment a gamepad connects or is used, and comes back when it disconnects; on the Thor it never shows. The HUD readouts move to the top corners while it's up.

PC testing: WASD, mouse, V view, Shift sprint, C shoulder, Q cover, Space vault/jump, F use, Ctrl crouch, right mouse aim, Esc pause.

All measurements shown in game are US units (feet, inches, pounds, fps, ft-lbs); the engine works in metres internally (`scripts/units.gd`).

## Characters and saves

Main menu > **Play** lists your characters (last played first). Press one to play it, press Delete twice to delete it, or make a **New character**:

- **Name** (or Random) and **looks**: skin tone, hair colour, hair (bald / buzzed / short), beard (clean-shaven / stubble / full), eye colour, height (5'7" / 5'10" / 6'1"). The character turns on the right as you change them. Left / right on the D-pad changes the highlighted option; A or a tap steps it forward.
- **Ironman:** permadeath. Die on a mission and the character and everything they own are deleted. Standard characters lose what they were carrying and keep their stash.
- **Starting kit:** T-shirt, cargo pants, work boots, a 1911 with one spare magazine (FMJ) and a Ka-Bar. Everything else comes from missions.

Each character is one save file (`user://characters/<name>_<time>.json`): looks, Ironman, money, record (missions, extractions, deaths, kills), what they wear and carry (guns with every part, magazines and their rounds, shotgun tubes shell by shell, bags and their contents), and their stash. Files are written to a temporary file and renamed, so a crash mid-save can't corrupt one. The game saves when you go back to the main menu and when the app is closed or sent to the background. A dead player is never saved over the character: deaths will be settled by the mission (step 3).

Picking a character takes you to the **stash house** (below).

Code: `scripts/save/save_codec.gd` (items, gear, kit, looks <-> dictionaries), `profile.gd` (one character), `profiles.gd` (autoload `Profiles`: list / create / save / delete / play).

## Stash house (home base)

Where a character lives between missions (`scripts/levels/stash_house.gd`, `scenes/stash_house.tscn`): a two-storey, 32 x 24 ft log cabin with a basement, in a clearing in the pines. Gravel drive and a covered porch out front, a small range out back.

- **Ground floor:** a leather sofa and armchair on a lodge rug round a river-stone fireplace with a live fire, a green kitchen with a farmhouse sink in the corner, an oak trestle table under a pendant lamp, coats and boots by the door, and the **laptop** on a walnut desk beside the map board. A on the laptop opens FIELD OPS: your record (missions, extractions, duels won, deaths, kills, cash), the mission board, the duels, your crew and Zombies (see *Missions*).
- **Upstairs:** a loft with a couch, a TV and the **gear locker** (8 x 10), and a bedroom with a log bed, a dresser with a working mirror and a **footlocker** (10 x 4) with your character's name on the lid.
- **Basement:** poured concrete under the joists, shop lights, the **gun safe** (8 x 10), **storage shelves** (14 x 8), a gunsmith's workbench with its pegboard, a table in the middle, a training corner and the washing machines.
- **Porch:** two Adirondack chairs, a wood stack and lanterns.
- **The furniture** is 81 modelled pieces (`assets/furniture/cabin/cabin_furniture.glb`, about 196k triangles) built by `tools/blender/cabin_furniture_build.py`; the shapes and finishing are in `tools/blender/furniture_kit.py`.
  - Every edge is chamfered with area-weighted normals. Vertex colours hold each part's tint and its baked occlusion, so about 25 shared materials cover everything.
  - "contact" patches darken the floor round each piece (the room lights cast no shadows).
  - `CabinKit` (`scripts/levels/cabin_kit.gd`) places pieces, gives materials their textures by name and merges everything (about 140 meshes for the whole cabin). `put()`, `against()` (a wall) and `lamp()` are what you use to move or add things in `stash_house.gd`. Colliders are in `cabin_pieces.gd`, written by the build.
  - A piece called `X__lamp` is X's lit part and can be shot out.
  - Textures: `assets/textures/cabin/`, all original, from `tools/textures/make_cabin_textures.py`.
  - The bedroom mirror looks its reflection up in a picture of the room (`shaders/mirror.gdshader`). If you change the bedroom, take it again with `tools/textures/bake_mirror.gd`.
- **Range:** out the back door. Firing line with a bench, four lanes: a dummy at 7 yd, steel silhouettes at 15 and 25 yd, a 12 in plate at 50 yd, into a dirt berm with side banks.
- **The stash:** the four containers are the character's stash. They fill from the save when you arrive and save when you close the inventory, when you quit to the menu, and when the app closes or goes to the background.
- Built the same every time (not generated). The pines (170) and brush are two MultiMeshes, with a collider per trunk. A on a container or the laptop only reaches things on your own floor.
- **The truck:** a maroon early-2000s extended-cab pickup parked on the drive. A on it drives you to the strip mall (a loading screen; what you wear and carry is saved first).

## Performance settings

Settings → Graphics (saved; changes apply straight away):
- **Frame rate:** capped at **30 fps** by default, which holds steady in the biggest malls and theaters on the Thor. You can pick 60 or uncapped instead. Physics and AI still run at 60 steps a second.
- **Render scale:** 100%, 85% or 70%. The 3D view is drawn at that size and stretched to the screen. The HUD stays sharp. (The Mobile renderer scales bilinear; FSR sharpening is Forward+ only.)
- **Lighting:**
  - **High** keeps each level light on out to 25 m, or twice its reach if that's further. It then fades out over 6 m. Small details draw to 40 m, medium ones (shelving, counters, racks) to 64 m. The sun's shadows (people only) use two cascades, out to 50 m at most.
  - **Low** switches lights off past 12 m (1.2× their reach), small details past 22 m and medium ones past 35 m, and gives the sun one shadow cascade, out to 30 m.

- **One or two lights a room** (school, mall, theater): every room, concourse, anchor store and lobby gets one real light, or two if its long side is 14 m or more (`SchoolMap._room_omnis`). Each reaches its half of the room out to the far corner at floor level, with a flatter fall-off. The troffers, lamps and cans are all still there, each feeding the nearest of those lights. Cinemas get one house light (two cans) plus the screen glow.
  - Mall #1 went from 203 lights to 107, theater #3 from 109 to 77, school #4 from 63 to 52.

How it works:
- `LevelKit.batch_meshes` batches small pieces (longest side under 1.2 m) and medium ones (under 3 m) apart from walls, floors and ceilings. Those chunks get a visibility range; structure always draws.
- `LevelKit.lod_lights()` runs after `batch_fixtures`. It gives every level light distance fade, and the sun its cascade setting. Signs and labels get a visibility range too. The player's and enemies' own lights are left alone.
- Door knobs stop drawing past 12 m and cast no shadows.
- The AI's "how lit is this spot" probe ignores the fade, so the setting doesn't change how well enemies see you.

Measured with `tools/tests/perf_report.gd` (lavapipe, 1280×720; Before → After):

| Level, viewpoint | Draw calls | Shadow draw calls | Level lights in reach |
|---|---|---|---|
| Mall #3, start | 2,706 → 1,782 (−34%) | 464 → 366 | 9 |
| Mall #3, big room | 3,616 → 2,748 (−24%) | 987 → 775 | 21 |
| Theater #3, start | 2,993 → 1,841 (−38%) | | |
| Theater #3, hall | 3,069 → 2,296 (−25%) | 768 → 637 | 98 → 27 |
| Theater #3, big room | 3,436 → 2,650 (−23%) | 983 → 850 | 100 → 28 |

## Strip mall (`scripts/levels/strip_mall.gd`, `scenes/strip_mall.tscn`)

A safe stop between missions, a drive from the cabin: no hostiles. A one-storey row of five shops, 60 ft deep, behind a covered sidewalk on brick piers, with a parking lot out front, light poles, a pylon sign by the road and pines round it. You step out beside the truck in the lot. A on the truck drives you home.

- **Lucky Pawn (unit 101, 30 ft wide):** barred windows with neon PAWN and OPEN signs, a glass door. Inside: VCT floor, a lay-in ceiling with troffers, slatwall. Glass cases across the back with handguns lying on the velvet, more cases down the west wall, a pegboard gun wall behind the counter with long guns stood in a rack (the real models, parts and all), guitars, power tools, a TV wall, gondolas, a bike. A back room through the door behind the counter has steel shelving, a safe and a desk.
- **Trading:** A at the register on the counter (the pawnbroker stands behind it) opens your inventory with the shop's stock on the right (12 x 14) and your cash in the header. Taking something out of the stock buys it. Putting something of yours into an empty spot in the stock (or onto a stack of the same thing) sells it. The info box shows the price, or what the shop would pay.
  - **Prices:** what the item is worth, plus everything fitted to it, the magazine and rounds in it, and whatever's packed in it. The shop sells at 125% of that and buys at 40%. A roll of cash is taken at face value.
  - You can't buy what you can't afford. With a stack of rounds you buy as many as you can afford.
  - **Stock:** 2-3 handguns, 2-3 long guns (sold unloaded), 3-5 empty magazines, 4-6 boxes of rounds, 3-5 gun parts, 1-2 optics and some gear. It's rolled per character and changes after every mission. What you sell stays in it until then. It's saved with the character when you close the inventory, drive off or the app closes.
  - **Kill the pawnbroker and the shop is closed** until after your next mission.
- **Pine Creek Drug (unit 102):** see below.
- **Units 103-105:** storefronts with their glass papered over, "COMING SOON" (the next shops go here).

### Pine Creek Drug (unit 102) and the medicine cabinet

The pharmacy sells everything medical (`scripts/inventory/med_db.gd`: `STOCK`), a new delivery after every mission, and only buys medical things. Kill the pharmacist and it's closed until your next mission. D-pad up uses the right thing for what's wrong; Y on something medical in the inventory uses that one (and won't if it'd do nothing).

| Item | What it does | Seconds | Worth |
| --- | --- | --- | --- |
| Gauze bandage (5 to a square) | stops ordinary bleeding | 2.5 | $12 |
| Tourniquet | stops everything in one arm or leg, arteries too | 2 | $40 |
| Clotting gauze | stops any bleed on the outside | 3.5 | $85 |
| Trauma kit (IFAK) | the same, slower | 5 | $120 |
| Car first aid kit | ordinary bleeding, +15 HP | 4 | $60 |
| Medic's bag (2x2, five uses) | any outside bleed, +25 HP | 4 | $90 a use |
| Chest seal kit | a hit lung: you can breathe and sprint again | 4 | $75 |
| Surgery kit | bleeding inside; no moving (half the time for a Field Surgeon) | 20 | $450 |
| Splint | a broken arm or leg | 5 | $35 |
| Bag of saline | half a liter of blood volume, up to 90% | 8 | $90 |
| Ibuprofen | a bit under half the pain, 5 min | 1.5 | $12 |
| Painkillers | three quarters of it, 2 min | 1.5 | $30 |
| Morphine injector | all of it, 5 min; stamina comes back 30% slower | 1 | $160 |
| Adrenaline injector (Y only) | full stamina, sprinting costs half for 45 s | 1 | $110 |
| Caffeine pills (Y only) | stamina comes back 35% faster for 6 min | 1.5 | $10 |

Shops charge 25% over worth. Bodies and caches have most of these now; hospitals' caches have extra. Surgery kits and medic's bags only come from the pharmacy and hospitals.

## Missions

The laptop's mission board offers three jobs, each a map type and a layout (house $400, school $700, bank $900, plus $60 a kill). Pick one and you go in with what you're wearing and carrying.

- **Clear it:** the HUD counts the hostiles still able to fight. When it's clear, a green marker goes up where you came in (the HUD shows how far, in feet).
- **Extract:** A at the marker. You go home with everything you carry, get paid, earn XP (see *XP, levels and perks*), and the board gets three new jobs.
- **Die:** settled the moment it happens, so closing the game doesn't undo it.
  - Standard character: everything you carried is gone. You're back at the stash house in a T-shirt, pants and boots, and the stash is untouched.
  - **Ironman:** the character and their save are deleted, and you go back to the main menu.
- **Abandon:** the pause menu's *Abandon mission* (press twice) takes you home but counts as missing in action: you lose what you carried. There's no Restart on a mission.
- **Closing the game mid-mission:** nothing is saved while you're out. The save remembers you left, so the next time you play that character, the mission counts as missing in action (kit lost).
- The stash house (or the main menu after an Ironman death) shows how the last mission went.

Code: `Profiles.start_mission / extract / mission_death / after_death / abandon_mission / roll_offers`, `scripts/levels/extract_point.gd`, `MissionLevel.cleared() / hostiles_left()`.

### Duels (the laptop's second tab)

The laptop has four tabs: **MISSION BOARD**, **DUELS**, **CREW** and **ZOMBIES** (all below). A duel is one opponent in one of the ordinary places (any map, any layout, day or night), one life each: kill him, get back to where you came in, and the prize is yours. Die and you lose what you carried, as on any job.

| Difficulty | Opponent | Prize |
|---|---|---|
| EASY | a regular | $400 |
| HARD | a veteran | $800 |
| BRUTAL | a leader, in good plates | $1,500 |

A night duel pays 25% more, like a night job. The prize is the whole pay: nothing by the head. You keep his kit if you carry it out. Three new duels are rolled whenever the board is (each somewhere different, against someone from a different crowd), and the record shows "Duels won".

- **Bonuses:** each duel has a bonus objective too, from the ones that make sense against one man (no "three headshots", no leader ones, no clock): 28 of them, with the usual easy / hard / brutal odds and pay.
- **He knows it's one life each** (`Enemy.duelist`). He has no post to stand: he sweeps the place room by room, a floor at a time, and goes round again when he's been everywhere (the easy one works outward from where he starts, the hard one from the middle, the brutal one from where you came in). In a fight he shoots for two or three seconds and gets back behind cover, and always takes cover when hit. When he loses sight of you he holds the angle first (about 2 s easy, 4 s hard, 5 s brutal) and then comes on, creeping if he's hard or brutal. Out of your sight and bleeding, he dresses the wound (once easy, twice hard, three times brutal; the better ones stop arterial bleeds too). Hurt, he stays in cover longer. He doesn't panic and doesn't run.
- **Nobody gets stuck** (`Enemy._unstick`, every hostile, not only duelists): walking and getting nowhere for 0.4 s, they step back and aside and plan again, shoulder past an open door's leaf, and step over a supply cache that's in the only way through.
- **The rest:** the place keeps its supply cache, Case the Joint shows the gun he carries, and Double Down doesn't apply (there's no second wave to a duel).

### 2v2, 3v3 and your crew (`scripts/save/crew.gd`)

The duels tab has **1 v 1**, **2 v 2** and **3 v 3**, each at the three difficulties. Prizes are half as big again for 2v2 and double for 3v3: $3,000 for a brutal 3v3. An easy side is all regulars, a hard one all veterans, a brutal one a leader and veterans. Everyone has one life; if you die it's over, whoever's left.

- **Hiring:** the CREW tab always has three people looking for work (a cheap one, a decent one and a good one, about $450 to $2,500), new ones after every job. You pay once and keep them: four at most. Press one to bring him or leave him at home: one comes to a 2v2, two to a 3v3. You can go in outnumbered.
- **Upgrades:** everyone who walks out of a duel you won gets a point, another if he killed someone, and another if it was brutal. A point and some cash buys one step of Shooting (5), Fitness (5), Tactics (2: patience, and dressing his own wounds), Gun (M9, Uzi, MP5A4, AKM, M4A1, SCAR-L) or Armor (none to Level IV).
- **Dead is dead:** whoever dies is off your crew for good. If you die, the ones still alive get home, without points.
- **On the job:** they have their names over their heads. They stay a few steps behind you, crouch when you do, fight whoever they see and won't shoot through you. Look at one and press A to send him hunting by himself, or to call him back. Their kills are theirs: they don't count for or against your bonus.
- **How sides work:** `Enemy.side`, `foes` and `mates` (`MissionLevel.make_teams`). With `foes` empty the player is the only target, as in every other mission.

### Zombies (the laptop's fourth tab, `scripts/zombies/`)

Rounds of the dead, on any of the maps: pick one on the **ZOMBIES** tab, which also shows your best round on each, your runs and your kills. It isn't a job: your own kit stays at the cabin and nothing you own is at risk, Ironman or not.

- **What you go in with:** plain clothes, a chest rig, a belt and a pack, a 1911 with four spare magazines, a Ka-Bar, two M67s and **500 points**. You start inside, in the room nearest where a job would have put you. Every new round makes your grenades up to two again.
- **Rounds:** 6 of them in round 1, 24 by round 5, three more every round past 10, with at most 10 up at once. They shamble for two rounds, some jog from round 3 and some run from round 6. Each round their bodies take 18% more. **A round through the brain always drops one.** They don't bleed out, but bones still break: take one's legs and it crawls after you.
- **How they get in:** the outside doorways and some ground-floor windows are boarded up (12 at most). They pull the boards off one at a time, climb in over a window's sill, and open the doors inside. Upstairs or deep in a big building, some come up out of the floor of a room you can't see. **A** at the boards puts one back for 10 points.
- **Points:** 10 a hit, 60 a kill, 100 for a headshot kill, 130 with the knife.
- **What points buy** (all within about 150 ft of where you start):
  - **Guns on the walls** (7 of 15, the cheap ones nearest the start): 250 to 2,000 points. Standing at one you already hold buys its ammunition at half price.
  - **The mystery box** (950): rolls for a couple of seconds and stops on one of 25 guns you don't hold. **A** again takes it.
  - **Machines:** Thick Hide (2,500: their hits hurt half as much), Speed Reload (3,000), Last Stand (1,500: what would have killed you puts you on the floor instead, up to three times a run), Long Legs (2,000: sprint twice as long), Heavy Hitter (2,000: bullets hit a third harder).
  - **The upgrade bench** (5,000, as far in as it goes): the gun in your hands hits 2.5 times as hard, is filled up, and goes gold.
- **Power-ups** drop now and then (4 a round at most): Max Ammo, Insta-Kill and Double Points (30 s each), Nuke (+400), Carpenter (+200).
- **Hurt:** their claws don't go for your head, and a few seconds after the last hit you start to mend by yourself.
- **Getting out:** after every fifth round the exfil (the green marker where you started) opens for 40 seconds. Leave and you're paid **$100 a round survived plus $250 for every fifth**; stay and the next round starts. Go down and the run pays half. XP either way: 4 a kill, 40 a round. Abandoning, or the game closing, pays nothing and costs nothing.
- **How it's built:** `MissionLevel.zombies` swaps the map's hostiles, caches and bonus for a `ZombieRun` (the rounds, points, spawning and HUD lines). `Zombie` is an `Enemy` with a different head on it. `Barricade`, `WallBuy`, `MysteryBox`, `ZombieMachine` and `PowerUp` are the things in the level; `ZombieKit` is the kit and the price lists. Everything is placed on ground the level's navmesh reaches from where you start (a suburban house's neighbours are off it, so nothing goes there). A zombie's collision body is slimmer than a hostile's (0.13 m against the navmesh's 0.15 m margin), and when it walks into something it takes a fresh route and follows it corner by corner for a moment (`Zombie._unstick`), so it doesn't catch on the end of a wall.

### Bonus objectives (`scripts/levels/mission_bonus.gd`)

Every job on the board comes with a bonus objective, shown on the laptop under the job so you can kit up for it before you go. Do it and extract to get extra cash (added to the pay) and XP. If you skip it or break it, nothing bad happens: you just don't get the bonus.

- **Difficulty:** about 45% are EASY, 35% HARD and 20% BRUTAL. They pay $300 / $600 / $1,200 and 150 / 300 / 600 XP, plus a quarter more for each step up in map size (a mall pays 1.75x a house).
- **There are 42:** 10 easy, 22 hard, 10 brutal.
- **Easy:**
  - Marksman: 3 headshot kills.
  - Rifleman: every kill with a rifle.
  - Travel light: no plates and nothing armoured, the whole way.
  - Sharpshooter: at least half of your shots hit a hostile.
  - Steady pace: never sprint.
  - One-two: two kills within 3 seconds.
  - Icebreaker: your first kill with the knife.
  - Finders keepers: open every supply cache.
  - Trigger discipline: never fire on full auto or burst.
  - Old faithful: every kill with the same weapon.
- **Hard:**
  - Sidearm only: every kill with a pistol.
  - Bullet hose: every kill with an SMG.
  - Scattergun: every kill with a shotgun.
  - Old school: never fire a gun with an optic on it.
  - Quiet professional: every shot through a suppressor.
  - Make them count: no more than 3 rounds per hostile, reinforcements included.
  - Walk it off: use no medical supplies.
  - In and out: clear it and extract in time (7:00 for a house, 13:30 for a mall).
  - Deadeye: three quarters of your shots hit a hostile.
  - Up close: every kill from within 25 feet (blasts don't count).
  - Period piece: every kill with a gun from WWII or before (the 1911 and the WWI 1911, Garand, Kar98k, Thompson, MP40, PPSh, StG 44, both 1897s, the Marlin).
  - Cowboy up: every kill with the Python or the Marlin.
  - One at a time: every kill with a bolt or lever action (Remington, Kar98k, Marlin).
  - From the hip: never fire while aiming down your sights.
  - Decapitation: kill their leader before anyone else.
  - Best for last: kill their leader last.
  - Message sent: kill their leader with a headshot.
  - Hat trick: three kills within 5 seconds.
  - Fire in the hole: at least 3 kills with explosives.
  - Variety pack: kills with three kinds of weapon (rifle, pistol, SMG, shotgun, knife, explosives).
  - Featherweight: carry no more than 30 lb, the whole way.
  - Clean work: at least half of your kills headshots.
- **Brutal:**
  - Untouchable: don't get hit.
  - Blade work: every kill with a knife; thrown knives count.
  - Ghost: never be spotted.
  - Bare minimum: pistol kills only, and no armour.
  - Headhunter: every kill a headshot.
  - Blitz: clear it and extract in 60% of In and out's time (4:30 for a house).
  - Demolition: every kill with explosives.
  - Surgeon: every kill a headshot with a pistol.
  - One shot, one kill: fire no more rounds than there are hostiles.
  - Iron will: no armour, and no medical supplies.
- **How shots are counted:** a round "hits" when it strikes a hostile; one bullet counts once however many parts of him it goes through, and each shotgun pellet counts for its share of the shell.
- **On the mission:** the HUD shows the bonus under the objective, with a live count where it has one (time left, rounds fired, headshots, percent on target, caches opened). The moment you break it, a note says so and why. A kill counts for whatever of yours hit that hostile last, so bleeding out counts too, and a grenade or C4 blast counts as an explosive. The record on the laptop counts the bonuses you've done.

## Model viewer (main menu > Model viewer, `scripts/ui/model_viewer.gd`)

Look over every model in the game to spot things to fix: all the guns (built as the game builds them, with their default parts), every part, and every magazine.
- **Pick:** LB / RB, or the list (D-pad, A). D-pad right leaves the list so the sticks move the view; D-pad left goes back to it.
- **Look:** right stick turns the model, left stick moves it, LT / RT zoom. With a mouse: drag to turn, right-drag to move, wheel to zoom. On the touch screen: drag to turn.
- **Y:** look down the sights from where your eye sits when you aim, at the game's 1.5x.
- **X:** work the action. The bolt or slide comes back, a lever comes down, a pump's forend comes back, a revolver's cylinder swings out, and the magazine comes out.
- **A:** hands on or off. These are the first-person arms, so they end past the elbow.
- **SELECT:** wireframe. **START:** labels on the model's parts and markers. **B:** back to the menu.
- The text at the top gives the length, height and width in inches (and mm), the triangle count, the calibre, action and barrel, the sights, and the names of the model's parts. The grid is in inches: a heavier line every 6 in, and a red one every foot.

## Stats and stamina (`scripts/character/skills.gd`, `stamina.gd`)

Four stats, each from level 0 to 50. Level 50 is about 30% better than a fresh character. They go up as you use them, are saved with the character (mid-mission progress too), and stay when a standard character dies. See them on the pause menu's **Character** page.

| Stat | What it does (at level 50) | Trained by |
|---|---|---|
| Strength | A load feels 30% lighter: slowed from 72 lb instead of 55, no sprinting from 129 lb instead of 99. Knife hits 30% harder. | Moving under a load (over 22 lb, full rate from 88 lb), knife hits |
| Stamina | A 130-point stamina meter instead of 100 (about 14 s of sprinting instead of 11), refilling 30% faster. | Sprinting, jumping, vaulting |
| Agility | Walk, sprint, crouch and vault 30% faster. | Moving about (more for sprinting and vaulting) |
| Marksmanship | Recoil, aim spread and reload times cut to 77%. | Hits on people and targets; a little for every shot and reload |

A level takes 10% more practice than the one before: the first Stamina level is a minute of sprinting, the top is about 3 hours.

**Stamina meter** (the upright bar beside the body outline, bottom left):
- Sprinting drains it (9 a second). A jump costs 12, a vault 15 and a knife swing 6.
- It starts refilling 1.2 s after you stop: 14 a second standing, slower on the move.
- Run it dry and you're winded (grey bar): no sprinting, jumping or vaulting until it's back over 30%.
- While it's low your aimed shots spread more (out of breath).

## XP, levels and perks (`scripts/character/perks.gd`, `perk_db.gd`, `scripts/ui/perk_page.gd`)

Missions pay XP. Every level, up to 50, gives one perk point. Level *n* takes 100 x *n*^1.5 XP in total: 100 for the first, 283 for the second, 35,355 for the last. Level, XP and perks are saved with the character and stay when a standard character dies.

| XP for | How much |
|---|---|
| A kill (thug / regular / veteran / leader) | 10 / 20 / 35 / 60, half again for a headshot |
| Clearing the place | 200 x its tier (house 1, school and theater 2, bank 3, mall 4) |
| Getting out | 100 |
| Loot | A tenth of the value you brought out over what you went in with |

Dying still pays for the kills. Missing in action pays nothing. A character saved before there was XP gets credit for their record: 20 a kill and 300 an extraction.

**Basics:** a new character starts without six things everyone used to have: **Sprint**, the hip **Crosshair**, the **Ammo Counter** (holding X to check the magazine still works), the **Stamina Meter**, the **Body Check** diagram and the **Head Count** on the objective line ("Clear the building" until then). They're on their own Basics tab, 1 point each, no tier rules: one a level early on. Shoulder Check, Baseball Slide, Linebacker and Run and Gun need Sprint first. Characters made before the Basics came in, test levels and tests know them all already (`Perks.fresh` is false for them).

**Perks:** 216 of them. The six Basics, twelve trees of 15 (Marksman, Breacher, Ghost, Survivor, Scrapper, Scavenger, Enforcer, Tactician, Gunslinger, and the newest: Gunner for automatics and shotguns, Duelist for duels and your crew, Undertaker for Zombies), plus 20 quirks and 10 for Ironman characters. In a tree, tier 1 costs a point each, tier 2 two (once you own 3 in that tree), tier 3 three (own 6), and the capstone five (own 10). All of them work.

- **The perk screen:** pause > Character > Perks, or Perks on the laptop. L1 / R1 changes tree, A picks a perk and A again buys it. There are no refunds, and no buying on a mission.
- **Enforcer** (standing your ground): Walking Fire, Hip Shooter, Pin Down, Brace for It, Stopping Power; Stand Your Ground, Kneecapper, Hard Target, Mag Dump, Dug In; Point Blank, Iron Shoulders, Cut the Head Off, Adrenaline Rush; capstone Unstoppable.
- **Tactician** (reading the fight): Range Finder, Confirmed Kill, Hair on Your Neck, Low Profile, Duck Walk; Ambush, Count Their Rounds, Wound Tracker, Head on a Swivel, Flank Speed; Spotter, Fire in the Hole, Read the Room, On a Roll; capstone The Plan.
- **Gunslinger** (pistols, wheel guns and old iron): Mad Minute, Clip Fed, Peep Sight, Pistolero, Wood and Steel; Slam Fire, Quick Hands, Dead Eye, Last Round, Old Iron; Stare Down, Fan the Hammer, Hold Your Breath, Showdown; capstone High Noon.
- **New quirks:** Sprinter, Show-Off, Graveyard Shift, Tunnel Vision. **New Ironman perks:** Hazard Pay, Lucky Charm.
- **Where the newer ones live:** damage and XP multipliers, kill timers and "who can see you" are in `PerkMoves` (`hit_mult`, `kill_xp`, `on_kill`, `_watch`); what you see is in `PerkSenses` (`_read_aim`, `mark_near`, `_plan`, `_warn`); the HUD draws the grenade warning and the hit mark.
- **Test levels** give you all 50 points to try perks with. Nothing there is saved.
- **Quirks** are free, two at most, and can be dropped again at the cabin. Trust Fund is only for a new character (on the creation screen). **Ironman perks** cost two points each and are only for Ironman characters.
- **Where they live:** most are a line where the thing happens (search for the id). Things you *do* are in `perk_moves.gd` (sliding, tackling, dashing between cover, blind fire, dragging bodies, holding someone in front of you, the coin, slow time), things you *see* in `perk_senses.gd` (what you're aiming at, outlines, the last-seen ghost). They all use the buttons the game already had.
- **Some worth knowing:** Mouse Hole (`scripts/levels/wall_hole.gd`) cuts a real hole in an inside wall: colliders, the merged meshes and the AI's way through. Fuse Box (`breaker_panel.gd`), Jackpot and Truck Bed (`truck_bed.gd`) add things to a building without touching how it's generated. The dead Ironman characters' plaques and last will are in `estate.dat` next to the saves.
- **To add one:** add it to PerkDB and check `player.perks.has("its_id")` where it matters (or `pick(id, with, without)` for a number).

**Doors make noise now.** A hostile within 23 ft hears you open or close one (10 ft if you're crouched) and turns to look. With Slow Hands, a crouched one is silent. Doors that hostiles open make a sound too.

**Enemies find bodies now.** A hostile who sees a dead friend within 40 ft goes to look, then searches. (With the Urban Legend perk that scares them.) **The mission board decides the leader's gun:** it's rolled with the job, so Case the Joint can show it.

## Characters and gear

Everyone (player in third person, NPCs) is the same **base body** (`assets/characters/base/body.glb`, ~1.5k tris) built from the source mesh by `tools/blender/body_build.py`:

- Five-finger hands, 53-bone skeleton named after Godot's humanoid profile (animation retargeting later).
- Split into regions (`Body_head`, `Body_torso`, `Body_upper_arms`, `Body_forearms`, `Body_hands`, `Body_hips`, `Body_thighs`, `Body_shins`, `Body_feet`, `Body_neck`). Gear hides the regions it covers.
- Appearance masks (skin shading, brows, scalp hair, beard, underwear, eyes, lips) tinted by `shaders/body.gdshader` from an `Appearance` (skin tone, hair/eye colour, bald/hair, beard, height).

Gear (`scripts/character/`):

| Piece | Role |
| --- | --- |
| `GearItem` | Definition: slot, SKINNED (clothes on the body's skeleton) or RIGID (on a bone), hidden regions, weight, storage litres, colour choices; armour fields reserved |
| `GearDB` | Catalogue |
| `GearInstance` | One copy: colour, condition, contents (for bags) |
| `Equipment` | Slots: head, face, shirt, jacket, vest, hands, legs, feet, back, belt, accessory; totals weight/storage |
| `CharacterModel` | Builds the visuals: rebinds clothes to the character's skeleton, mounts rigid items on bones, hides covered regions, applies appearance, procedural pose (footwork, IK arms and legs, how the gun's held, reloads, throws, ladder climbing) |
| `GunHold` | How one gun is held, worked out from its model: where each hand goes, how far back the stock reaches, where the magazine is |

**Walking** is procedural and foot-planted. A foot on the ground slides back under the body at exactly the walking speed, so it doesn't skate. Cadence and stride come from the speed. It's direction-aware: walking backwards lands toes first, and side-steps are quicker and shorter so the legs don't cross. The heel strikes, the foot rolls over its toes (they stay flat while the heel comes up), and the hips ride as high as the legs allow. They sway over the planted leg, turn and tip with the swinging one, and the chest turns back against them. At a run they lean in, both feet leave the ground, and the trailing foot kicks up behind. **Crouch-walking** takes short, quick steps on a wider base.

**Standing:** each foot stays exactly where it is until the body has turned or moved too far from it, then it takes a step, one foot at a time (`_feet`). At ease the weight shifts from leg to leg and they look around; ready to shoot, the left foot goes forward and the right one back and turned out; crouched and still, they're down on the right knee.

**Holding a gun:** the body holds the gun, not the other way round. `CharacterModel.take_gun(GunHold)` hands it over and `readiness` says how up it is: 0 at ease (a long gun across the front, muzzle down; a pistol in one hand by the thigh), 0.5 ready (in the shoulder, muzzle down), 1 aimed. The butt goes in the shoulder and the longer the gun, the more side-on they stand, so the other hand reaches the handguard. At a run a long gun comes low across the chest and a pistol goes in one hand. Plates and pouches push it out so it clears them. The head stays level and leans to the stock. A new gun needs only `tp = {grip, left}` in its rig: the middle of the pistol grip, and about where the other hand goes.

**On top of that:** `kick()` (recoil, and working a pump's forend), `reload()` (the magazine goes to the belt in the left hand and a fresh one comes back; rounds go in one at a time for tubes and cylinders), `throw()`, `stab()`. `tools/tests/pose_test.gd` checks every gun in every stance.

## Clothing

68 pieces of clothing and gear, all built by `tools/blender/gear_build.py`:

| Slot | Pieces |
| --- | --- |
| Shirt (next to the skin) | T-shirt, long-sleeve tee, tank top, flannel shirt, button-up shirt, combat shirt, polo, sweater, dress shirt, sports jersey |
| Jacket (over the top) | field jacket, hoodie, windbreaker, puffer, softshell, work jacket, coveralls (covers the legs too), denim jacket, leather jacket, parka (fur-trimmed hood), fleece, bomber, rain jacket, blazer |
| Legs | cargo pants, jeans, cargo shorts, sweatpants, combat pants (knee pads), chinos, dress pants, bib overalls |
| Feet | work boots, sneakers, tactical boots, hiking boots, dress shoes, cowboy boots |
| Head | beanie, baseball cap, boonie hat, hard hat, bucket hat, cowboy hat |
| Face | sunglasses, shooting glasses, balaclava, bandana mask, neck gaiter, medical mask, gas mask |
| Hands | shooting gloves, work gloves, fingerless gloves |
| Vest | chest rig, hi-vis vest, plate carrier, low-profile plate carrier |
| Belt | leather belt, battle belt (two mag pouches, IFAK, dump pouch) |
| Back | sling bag (5 cells), hydration pack (6), school backpack (14), daypack (20), assault pack (33: main, front, two side pouches), military rucksack (42: frame, three outside pockets), hiking pack (44: lid, bottle pockets, hip belt, sleeping pad) |
| Accessory | hearing protection |

Most pieces have pockets of their own, from the hoodie's kangaroo pocket to the coveralls' five.

**How clothes fit** (`tools/blender/drape.py`, no cloth physics): shirts, jackets and pants start as the body's own skin pushed out, then get reshaped to hang like cloth.
- **Bridged, not hugging:** each slice of the body (across the torso, each leg, each arm) is wrapped in its convex outline, so fabric spans the hollows: no pecs, abs, spine or crotch showing through.
- **Hanging:** below the chest a shirt or coat falls from the widest point above it. Pant legs fall straight from the knee (1.5 cm narrower per metre), and sleeves are loose tubes from the shoulder seam. Ribbed hems and cuffs (hoodie, sweater, bomber, sweatpants) gather back in.
- **Clean edges:** garments are cut along flat planes for straight hems, waistbands and sleeve ends. Every open edge is turned under so cloth has thickness, and collared shirts and jackets get a standing collar.
- **Layers stay in order:** shirts tuck 3 in into the pants, pants have a thick waistband, a belt sits on it and under any jacket, and a battle belt cinches over everything. `clothes_fit_test` checks this with rays against the real triangles.
- **Creases** are painted into the detail texture, not modelled: inside the elbow, behind the knee, at the lap, where pants stack on the shoe and where a tucked shirt blouses.

**Colours and patterns:** every piece has a palette of 3–11 choices. A choice can be a plain colour or a pattern the cloth shader draws (`shaders/cloth.gdshader`):
- woodland, desert and multi-terrain camo
- red, blue and green plaid
- navy and red stripes
- heather grey and navy

There are about 40 pattern variants across the catalogue: camo on the combat shirt's sleeves, the combat pants, softshell, boonie and caps; plaid flannels; striped tees and shirts; heather hoodies and sweats.
- **How patterns stay put:** `gear_build.py` stores each vertex's rest-pose position in its vertex colour (`bake_rest`), and the shader draws the pattern in that space. So camo and plaid stay put on the cloth however the body moves, with no seams.
- **Saved:** the choice is saved as the colour index, and the inventory names it ("Woodland camo").

**Who wears what** (`CharacterModel.OUTFITS`): people dress by style.
- **Civilians:** mostly tees, polos, sweaters, flannels, hoodies, fleeces, jeans, chinos and sneakers, with bookbags, daypacks and sling bags. Some wear work gear (coveralls, overalls, hi-vis, hard hats, work gloves), a few dress up (blazer, dress shirt and shoes), and a few wear something tactical.
- **Hostiles:** lean tactical: combat shirts and pants, softshells, fleeces, tactical boots, boonies, balaclavas, neck gaiters, the odd gas mask, battle belts, assault packs and rucksacks.
- **Levels don't change:** the choice of piece comes from a generator of its own, so the level's generator makes exactly the draws it always did and generated layouts stay the same.

## Body armour (`scripts/combat/armor.gd`)

**Carriers** go in the vest slot. Both have a **Front plate** and a **Back plate** pocket (2x3), which take plates and nothing else.
- **Plate carrier** (3.1 lb): three rifle-magazine pouches and an admin pouch.
- **Low-profile carrier** (1.3 lb): slick, just the plate pockets and a small admin pouch.

A carrier protects only with plates in.

**Plates** are 10 x 12 in (SAPI medium) items you find, swap and carry. They cover the chest and upper belly, front or back, from the base of the throat down: about 9.5 in wide by 12.5 in tall. Side shots and shots under the arm get past them.

| Plate | Weight | Stops | Notes |
| --- | --- | --- | --- |
| Level IIIA soft panel (aramid) | 1.5 lb | handguns (.357 from the Python too), buckshot, slugs | rifle rounds go straight through; the most blunt trauma |
| Level III steel (AR500) | 7.9 lb | handguns, rifle ball (M193, PS, M80) | barely wears; throws spall into the arms or neck on about half its rifle stops; fast rounds punch through (M193 above ~2,950 fps, M855 above ~2,600, so up close) |
| Level III+ polyethylene | 3.5 lb | handguns, rifle ball, M855 green tip at full speed | light; AP gets through (slowed to 75%); wears with rifle hits |
| Level IV ceramic | 7.3 lb | everything, AP (7N23, M61) included | the ceramic cracks a little with every rifle hit |

- **Threat classes:** each round counts as handgun (pistol loads and 12 gauge), rifle ball, steel-core rifle (M855) or armour piercing (7N23, M61), from its calibre and construction.
- **When a plate stops it:**
  - There's no hole and no bleeding, just blunt trauma: HP off that zone (about 8 HP for M855 into a IV; soft armour bruises about twice as much), pain and a jolt.
  - The hit readout says "STOPPED by the IV plate". The hit camera titles it PLATE and shows the plate's wear.
- **When it doesn't stop it:** the round goes on into the body, slower. A hard plate also leaves a rifle round tumbling and flattens a hollow point.
- **Wear:** every hit wears a plate, in proportion to the hit's energy^0.7.
  - A new IV takes three rifle hits for sure; after four or five it can't be trusted.
  - A worn plate can fail even against what it's rated for, more often the more worn it is.
  - The tile shows the plate's condition (%), the tooltip its level, condition and what it stops. Wear is saved.
- **Where to find them:**
  - **Range:** the **ARMOUR** locker next to the supply crate has both carriers and two plates of each level.
  - **Range plate test:** a row of four people in carriers, one per level (front and back plates).
  - **Enemies:** about a third of hostiles wear a carrier, usually the full one, with a random level. Plates come a bit used; the back plate is there 60% of the time. Search their bodies for it.

## Night missions (`scripts/levels/night.gd`)

About 3 in 10 laptop jobs are at night: the board marks them NIGHT, and they pay 25% more.

- The sun becomes a dim blue moon and the sky goes dark with stars (`shaders/night_sky.gdshader`, drawn once).
- About a quarter of the rooms keep their lights on (the crew is using them), and so do most porch and parking lights. Everything else is off, with dark fixtures; big halls go on or off in 16 ft patches.
- The AI judges open ground by moonlight (`LightFixture.sky_light`), so the dark hides you outside too. Hostiles are three times as likely to wear night vision, and with goggles down they see in the dark almost as well as by day.
- Test levels: the "Time" button goes round Day, Night, then Night with a Gen 1, 2 or 3 night vision helmet in the test kit.

## Night vision helmets (`scripts/combat/night_vision.gd`)

Three helmets, all a high-cut Level IIIA ballistic shell with side rails and a shroud, carrying night vision goggles (models: `tools/blender/nvg_build.py`).

| Helmet | Goggles | View | Price |
| --- | --- | --- | --- |
| Gen 1 | a single tube over the right eye on a J-arm | a small green circle, grainy and soft, lights flare; the other eye sees the dark world beside it | $650 |
| Gen 2 | one housing, one objective lens, both eyes | a bigger, cleaner green circle, less grain and flare | $1,600 |
| Gen 3 | dual tubes (white phosphor), a battery pack on the back | two wide overlapping circles, white, sharp, almost no grain; gates itself down in bright light | $3,800 |

- **Hold D-pad up** (half a second) to flip the goggles down or up. A tap still takes meds. The model shows them down or flipped up in front of the helmet.
- **What they do:** the world is brightened (more ambient light and exposure, like Night Eyes but stronger) and drawn through the tube (`shaders/night_vision.gdshader`): one colour, a soft curve, halos round bright lights, grain and the odd speck, the tube's round edge. Bright light washes Gen 1 and Gen 2 out; Gen 3 stays steady.
- **Armour:** the shell stops handgun rounds and buckshot (Level IIIA) over the brow, the top, high over the ears and down the back of the head (`Armor.helmet_hit`), and wears like a plate. The face and neck are open, and rifle rounds go through.
- **Where they come from:** the pawn shop has one about half the time (Gen 3 rarely); about 1 supply cache in 12; on hostiles, none on thugs, about 1 regular in 20, 1 veteran in 7 and 1 leader in 3, better goggles on better men, none in costume (`Enemy.roll_nvg`, `Enemy.nvg_mult` scales it).
- **Hostiles with them** flip them down when it's dark where they're looking and up in the light. Down, they see you in the dark almost as well as in the light (`NightVision.GENS.ai_sight`), and your dark clothes don't hide you from them.

## Inventory (grid, Tarkov-style)

Press **Select** (or **A** at a crate). Worn gear on the left, the storage your gear gives you in the middle, an open container on the right.

- **Storage comes from what you wear.** Cargo pants: 4 pockets + 2 cargo pockets. Field jacket: 2 chest + 2 hand pockets. Chest rig: 4 mag pouches, 2 utility, 1 admin pouch. Daypack: 4x5 main compartment. T-shirt/underwear: nothing.
- **Items have a shape** (width x height squares) and can be rotated. Ammo stacks to 50. Magazines remember their rounds. Gear can be stored with its contents.
- **Weight matters:** worn gear + contents + pistol. Up to 55 lb no penalty; 55-99 lb slower; over 99 lb overweight (no sprint, much slower). Same rule (`Encumbrance`) will apply to enemies.
- **Reloads use real magazines** from your rig and pockets (not the backpack); the empty goes back where the full one was. D-pad left/right picks which load to reach for. Drop loose rounds on a magazine to load it; Y on a magazine unloads it.

| Controller | Inventory action |
| --- | --- |
| D-pad / left stick | Move cursor |
| A | Pick up / put down (on a slot: equip) |
| Y | Rotate held item / unload magazine |
| X | Quick move (crate <-> you; wearables from the crate go straight on) |
| B / Select | Close |

Touch: drag and drop, or tap to pick up and tap to drop.

**The right-hand panel** is whatever you're searching:
- a **container** (A at a crate),
- a **body** (A at someone you've killed): their equipment slots plus their rig/pockets/backpack. Take anything, including what they're wearing; X on a worn item puts it straight on you if your slot is free,
- otherwise the **Ground**: items lying within ~8 ft show up here, and anything you put here is dropped at your feet when you close. Dropped items lie in the world; stand over one and press A to pick it up.

The range's random people (`Npc`) have hitboxes on their bones, the same body-part damage as the dummies, and random loot in whatever pockets their clothes have.

Code: `scripts/inventory/` (ItemDef, ItemDB, InvItem, InvGrid, Encumbrance, LootContainer, WorldItem), `scripts/character/npc.gd`, `scripts/ui/inventory_screen.gd`. Icons: `tools/blender/render_icons.py` (gear, magazine) and `tools/icons/draw_icons.py` (loot, ammo).

## Ballistics

Every bullet is simulated: G1 drag (Cd from the G1 table x sectional density / BC) + gravity each physics tick, so drop and velocity loss follow the real load. Barrel length changes muzzle velocity per load (.45: ~1.8% per inch around 5 in; 5.56: ~35 fps per inch under 20 in, so an M4 runs ~190 fps slower than the reference figures). Sights are zeroed per gun: the 1911 at 25 yd for 230gr ball, the M4 at 50 yd for M193 (crossing again near 200 yd).

On impact a bullet either ricochets (shallow angle on hard surfaces), turns to dust (frangible on hard surfaces), or penetrates: the thickness it crosses is measured from the geometry, converted to gel-equivalent millimetres for that material, and compared with what the bullet can still penetrate at its current speed (scaled from published 10% gel results). It stops inside (all energy delivered) or exits slower, possibly deflected. Hollow points expand in flesh above their opening speed, may plug in drywall/wood, and get crushed shut by steel/glass. Damage = energy deposited in the body part + tissue crushed by the (expanded) diameter.

**Hit camera** (`scripts/ui/hit_cam.gd`, on by default, *Settings → Hit camera*): when one of your bullets hits someone, a box on the right shows an x-ray of the body, like War Thunder's.
- **The view:** the body's zones are drawn as wireframe boxes, with the organs and bones inside. The bullet's path draws in over about half a second, and each organ or bone lights up as the path reaches it.
- **The path:** it is drawn from the entry to the exit, or to a red marker where the bullet stopped. A bullet that goes through an arm and into the chest is drawn as one path, and the pellets of one shotgun shot show together.
- **The text:**
  - where it hit, and KILL, DOWN or HIT
  - the round, its speed in and out (ft/s) and the range
  - how far it went through the body, and whether it expanded, fragmented or tumbled
  - anything it went through first (drywall, a door)
  - the organs and bones it hit, and the damage
- **Timing:** the box stays up 4 s after the last hit, then fades. The 3D view only renders while the box is up.
- **Hit log** (`scripts/ui/hit_log.gd`, *pause → Hit log*): every hit you've made this round, newest first, numbered, with where it hit, KILL / DOWN / HIT, the round and the range. Move through the list with the D-pad or stick and the x-ray of the highlighted hit replays beside it and stays up. A replays the path, B goes back. Hits are logged even with the hit camera turned off; the log starts empty on each new level.

| Load (.45 ACP, 5" barrel) | Muzzle | Energy | Gel | Notes |
| --- | --- | --- | --- | --- |
| 230gr FMJ | 835 fps | 356 ft-lb | ~30" | Deep, narrow, overpenetrates, best on hard barriers |
| 230gr JHP (bonded) | 890 fps | 404 ft-lb | ~13" / .87" | Expands; 17.5" when crushed by steel |
| 185gr JHP +P | 1050 fps | 453 ft-lb | ~15" / .72" | Flatter, more recoil |
| 185gr Solid Copper HP +P | 1000 fps | 411 ft-lb | ~14" / .76" | Rarely plugs, tough through barriers |
| 200gr Lead SWC | 850 fps | 321 ft-lb | ~24" | Practice load, smears on hard targets |
| 155gr Frangible | 1100 fps | 416 ft-lb | ~8" | Dust on steel/masonry: no ricochets |

**5.56 NATO behaves like a rifle bullet.** It goes in nose-first for 4.7-5.5" of tissue (the "neck"), losing little speed, then turns sideways. If it's still fast enough when it turns it fragments: a much bigger wound (x2-2.7 the bore) that stops sooner, with the biggest piece keeping 55-70% of the weight. Slower (longer range, shorter barrel, through a wall) and it just tumbles: deeper, smaller wound. A thin limb or a graze never reaches the neck: a small "icepick" hole straight through that leaves ~7% of the energy behind. Walls knock it off balance, so it arrives at whatever is behind already tumbling. On steel it punches nose-first; M855's steel penetrator does much better there. Tracers (M856) draw a glowing streak from ~12 m out until they burn out at ~800 m, debug view or not.

| Load (5.56 NATO, 20" ref.) | From the M4 (14.5") | Energy | Fragments (impact) | Under 2700 fps at | Group (M4) | Notes |
| --- | --- | --- | --- | --- | --- | --- |
| M193 55gr ball | 2986 fps | 1089 ft-lb | above 2700 fps; splits 2500-2700 | ~100 m | ~2.5 MOA | Violent fragmentation up close; can't get through 1/4 in mild steel |
| M855 62gr green tip | 2887 fps | 1148 ft-lb | above 2700 fps; splits 2500-2700 | ~78 m | ~3.4 MOA | Steel penetrator: through 1/4 in mild steel; less accurate (off-centre core) |
| M856 63.7gr tracer | 2858 fps | 1155 ft-lb | above 2750 fps; splits 2550-2750 | - | ~4.3 MOA | Trace to ~800 m: shows where you shoot - and where you are |

Velocities from the M4 are the Army's figures. Group = the M4's barrel (1.5 MOA) combined with each load's own dispersion, plus shot-to-shot velocity spread (25-35 fps) that strings shots vertically at range. Between "splits" and "fragments" the bullet breaks in two at the cannelure: a wound between tumbling and full fragmentation.

**12 gauge fires every pellet as its own projectile.** Each pellet is a lead ball with sphere drag, its own gel penetration and its own wound, spread round the aim point in the load's pattern (denser in the middle, like a real one). From a cylinder bore 00 buck opens about an inch per yard: a 7 in pattern at 7 yd. The tight-pattern wad holds about half that. Only the first pellet tells the AI there was a shot. Recoil comes from the whole shot charge. Hardened lead balls flatten on hard targets and skip off them easily. Shotshells lose about 9 fps per inch of barrel under the 30 in test barrel, so the Mossberg's 18.5 in runs ~100 fps under the box figures.

| Load (12 gauge, 2 3/4 in) | Pellets | From the Mossberg (18.5") | Energy | Gel per pellet | Pattern at 7 yd | Notes |
| --- | --- | --- | --- | --- | --- | --- |
| 00 buck | 9 x .33 in, 53.8gr | 1222 fps | 1605 ft-lb | ~15" | ~7 in | The classic: each pellet about a 9mm's worth |
| Reduced-recoil 00 buck | 8 x .33 in | 1053 fps | 1060 ft-lb | ~14" | ~3.5 in | Softer kick, tight-pattern wad (duty load) |
| #1 buck | 16 x .30 in, 40gr | 1146 fps | 1868 ft-lb | ~13" | ~7.5 in | More, smaller holes, still deep enough |
| #4 buck | 27 x .24 in, 20.7gr | 1222 fps | 1852 ft-lb | ~9" | ~8 in | Shallow, and stopped by most walls |
| 1 oz rifled slug | 1 x .715 in, 437.5gr | 1445 fps | 2029 ft-lb | ~15.5" / .95" | ~4.5 MOA group | Flattens; through a stud wall still ~14" deep |

**9x19mm** is quoted from a 4 in pistol barrel and picks up 24-28 fps per inch from the MP5's 8.86 in, so it leaves about 130 fps faster than the box says.

| Load (9x19mm, 4" ref.) | From the MP5 (8.86") | Energy | Gel | Notes |
| --- | --- | --- | --- | --- |
| 124gr FMJ (NATO) | 1286 fps | 455 ft-lb | 26 in, doesn't expand | The range load; what the gun is zeroed for |
| 124gr JHP +P (bonded) | 1356 fps | 506 ft-lb | 13.5 in, .60 in | Duty load |
| 147gr JHP (subsonic) | 1107 fps | 400 ft-lb | 15 in, .65 in | Stays under the speed of sound, even from the MP5: quieter with a can |
| 115gr FMJ (range) | 1316 fps | 442 ft-lb | 24 in | Cheap practice ball |
| 100gr Frangible | 1386 fps | 427 ft-lb | 9 in | Turns to dust on steel; no ricochets |

**.308 Winchester** is quoted from the 24 in SAAMI test barrel and loses about 25 fps per inch from the Remington 700's 20 in.

| Load (.308 Win, 24" ref.) | From the R700 (20") | Energy | Gel | Notes |
| --- | --- | --- | --- | --- |
| M80 147gr ball | 2700 fps | 2380 ft-lb | yaws at 6.3 in, breaks up when fast, ~24 in | Military ball, ~2.5 MOA |
| M118LR 175gr match (SMK) | 2554 fps | 2535 ft-lb | yaws at 5.5 in, ~26 in | The long-range load: flattest, least wind drift, ~0.9 MOA; what the rifle is zeroed for (100 yd) |
| 168gr match HPBT | 2554 fps | 2433 ft-lb | yaws early (4 in), breaks up | Police sniper load, ~1 MOA |
| 150gr soft point | 2720 fps | 2464 ft-lb | 18 in, .60 in | Hunting: expands, stays in; poor on steel |
| M61 150gr AP (black tip) | 2700 fps | 2429 ft-lb | 28 in, doesn't break up | Hardened steel core: through plate, cars, masonry |

**7.62x39mm** is quoted from the AKM's own 16.3 in (415 mm) barrel, the usual test length for it (about 20 fps per inch either way). Bullets are .310-.311 in.

| Load (7.62x39, 16.3" ref.) | From the AKM | Energy | Gel | Notes |
| --- | --- | --- | --- | --- |
| 57-N-231 123gr ball (PS) | 2330 fps (710 m/s) | 1483 ft-lb | yaws only at ~10 in, ~26 in | Soviet ball, mild steel core: deep and good through cover, small wounds up close; what the rifle is zeroed for (100 yd) |
| M67 123gr ball (lead core) | 2360 fps | 1521 ft-lb | yaws at ~3.5 in, ~22 in | Yugoslav ball: yaws much sooner, much worse wounds; softer through steel |
| 7N23 123gr AP | 2395 fps (730 m/s) | 1567 ft-lb | ~28 in | Hardened steel core: through plate, cars, brick |
| US 193gr subsonic | 985 fps (300 m/s) | 416 ft-lb | ~24 in | For the can: no crack, just a thump; drops fast past 100 m |
| 123gr soft point | 2350 fps | 1509 ft-lb | 15 in, .55 in | Hunting: expands, stays in; poor on steel and glass |

Data: `scripts/ballistics/ammo_db.gd`. Materials: `scripts/ballistics/materials.gd`.

## Weapons

| Weapon | Status | Preview |
| --- | --- | --- |
| Colt Government Model (.45 ACP) | Holster (the starting gun). Fires all six loads; 7+1, reloads, slide lock, mag check | `assets/weapons/m1911/m1911.glb` |
| M1911 (WWI) (.45 ACP) | Holster. Long trigger, lanyard loop, tiny sights, worn bluing; 7+1 | `assets/weapons/m1911_ww1/m1911_ww1.glb` |
| 1911 Tactical (.45 ACP) | Holster. Rail, beavertail, ambi safety, Novak-style sights; 8+1 with an 8-round magazine | `assets/weapons/m1911_tac/m1911_tac.glb` |
| Glock 30 Gen4 (.45 ACP) | Holster. 10+1 (13+1 with a Glock 21 magazine), slide lock, polymer sights, accessory rail, optic cut | `assets/weapons/glock30/glock30.glb` |
| Beretta M9 (9mm) | Holster. 15+1 (20+1 with the extended magazine), slide lock, exposed hammer, three-dot sights | `assets/weapons/m9/m9.glb` |
| Colt Python 6" (.357 Magnum) | Holster. 6-shot double-action revolver; also fires .38 Special. Speedloaders or loose rounds | `assets/weapons/python/python.glb` |
| M4A1 (5.56 NATO) | Primary slot. Semi / full auto (800 rpm), 30+1, bolt hold-open, charging handle, selector, iron sights (carry-handle rear aperture + A2 front post) | `assets/weapons/m4a1/m4a1.blend` |
| M16A2 (5.56 NATO) | Primary slot. Semi / 3-round burst (800 rpm), 30+1, 20 in barrel, fixed A2 stock, round handguards, fixed carry handle with the A2 rear sight; M4 magazines and muzzle devices | `assets/weapons/m16a2/m16a2.glb` |
| Mossberg 500 (12 gauge) | Primary slot. Pump action, 5+1 tube, five loads (buckshot pellets simulated one by one, slugs), bead sight, shell-by-shell loading | `assets/weapons/m500/m500.blend` |
| Benelli M4 Super 90 (12 gauge) | Primary slot. Gas-operated semi-auto, the bolt cycles itself, 7+1 tube, ghost-ring rear sight and post, Picatinny rail for an optic, pistol grip, telescoping stock | `assets/weapons/benelli/benelli.glb` |
| UMP45 (.45 ACP) | Primary slot. Semi / full auto (600 rpm), 25+1, aperture + post, side-folding stock, top / bottom / side rails | `assets/weapons/ump45/ump45.glb` |
| Glock 18 (9x19mm) | Sidearm slot. Semi / auto (~1,150 rpm), selector lever on the slide's left rear, every Glock 9mm magazine (17, 19 with a +2 extension, the 33-round stick), polymer sights, rail | `assets/weapons/glock18/glock18.glb` |
| M1 Garand (.30-06) | Primary slot. Semi only, 8-round en-bloc clip that pings out after the last shot, aperture rear sight between ears + post with ears, walnut stock | `assets/weapons/garand/garand.glb` |
| StG 44 (7.92x33 Kurz) | Primary slot. Semi / auto (550 rpm), 30-round curved magazine, tangent V-notch rear sight + hooded post (a high sight line), wood butt and grip | `assets/weapons/stg44/stg44.glb` |
| FN SCAR-L (5.56 NATO) | Primary slot. Semi / auto (600 rpm), STANAG magazines, full-length top rail, folding peep and hooded post, side-folding stock | `assets/weapons/scar/scar.glb` |
| Saiga-12K (12 gauge) | Primary slot. Semi only, AK action, 8-round box magazine, AK notch + post, polymer stock folding to the right side | `assets/weapons/saiga/saiga.glb` |
| MP40 (9x19mm) | Primary slot. Full auto only (550 rpm), open bolt, 32-round stick, hooded post + flip notch, underfolding stock, bakelite frame and grip | `assets/weapons/mp40/mp40.glb` |
| Thompson M1A1 (.45 ACP) | Primary slot. Semi / full auto (700 rpm), open bolt, 30-round stick (a 20-round one fits), hooded peep + post, wood stock / grip / forend | `assets/weapons/thompson/thompson.glb` |
| PPSh-41 (7.62x25 Tokarev) | Primary slot. Semi / full auto (1,000 rpm), open bolt, 71-round drum or 35-round curved box, flip notch + hooded post, slotted barrel jacket with a slanted compensator, birch stock | `assets/weapons/ppsh/ppsh.glb` |
| M14 (7.62x51 NATO) | Primary slot. Semi / full auto (700 rpm), 20+1, aperture + post, walnut stock, no rail | `assets/weapons/m14/m14.glb` |
| FN FAL (7.62x51 NATO) | Primary slot. Semi / full auto (650 rpm), its own 20-round magazines, aperture between ears + post between ears, polymer stock and handguard, no rail | `assets/weapons/fal/fal.glb` |
| Steyr AUG A1 (5.56 NATO) | Primary slot. Bullpup, semi / full auto (680 rpm), built-in 1.5x scope (ring reticle), own 30/42-round magazines, folding front grip | `assets/weapons/aug/aug.glb` |
| Karabiner 98k (7.92x57 Mauser) | Primary slot. Bolt action, 5 in the internal box, loads off stripper clips, tangent V-notch rear sight + hooded post, walnut | `assets/weapons/k98/k98.glb` |
| Winchester 1897 Trench / Riot (12 gauge) | Primary slot. Pump, 5 in the tube, exposed hammer, slam fire (hold the trigger), bead; the trench gun has the ventilated heat shield and bayonet adapter | `assets/weapons/m1897/m1897_trench.glb`, `m1897_riot.glb` |
| Marlin 1894 Classic (.357 Magnum) | Primary slot. Lever action, 9 in the tube (.38 Special fits), semi-buckhorn + hooded brass bead, walnut | `assets/weapons/marlin/marlin.glb` |
| AKM (7.62x39) | Primary slot. Semi / full auto (600 rpm), 30+1, tangent rear sight + hooded post, slant brake, wood furniture | `assets/weapons/akm/akm.glb` |
| HK MP5A4 (9x19mm) | Primary slot. Semi / 3-round burst / full auto (800 rpm), 30+1, drum rear sight + hooded post | `assets/weapons/mp5/mp5.glb` |
| Ingram MAC-10 (.45 ACP) | Holster. Semi / full auto (1,090 rpm) from an open bolt, 30+1, peep + post, folding wire stock | `assets/weapons/mac10/mac10.glb` |
| Remington 700 SPS Tactical (.308 Win) | Primary slot. Bolt action, 4+1 internal box, round-by-round loading, no iron sights (Picatinny base for a scope) | `assets/weapons/r700/r700.glb` |
| Desert Eagle Mark XIX (.50 AE) | Holster. Semi, 7+1, gas-operated, 6 in fixed barrel with a ported brake, rails top and bottom, brushed stainless, 4 lb 6 oz; the hardest-hitting pistol | `assets/weapons/deagle/deagle.glb` |
| S&W Model 29 6.5" (.44 Magnum) | Holster. 6-shot double-action revolver, polished blue with target grips and a red-ramp front sight; also fires .44 Special. Its own speedloaders, or loose rounds | `assets/weapons/m29/m29.glb` |
| IMI Uzi (9x19mm) | Primary slot. Semi / full auto (600 rpm) from an open bolt, 32-round magazine through the grip, peep + post between ears, folding steel stock | `assets/weapons/uzi/uzi.glb` |
| Intratec TEC-9 (9x19mm) | Holster. Semi / full auto (850 rpm, a converted one), 32+1, ventilated shroud, notch + post, no stock | `assets/weapons/tec9/tec9.glb` |
| HK MP7A1 (4.6x30mm) | Primary slot. Semi / full auto (950 rpm), 40+1, flip-up sights on a full-length rail (takes an optic), foregrip, sliding stock | `assets/weapons/mp7/mp7.glb` |
| KRISS Vector (.45 ACP) | Primary slot. Semi / 2-round burst / full auto (1,200 rpm), Glock 21 magazines (13, or 25 with the extension), very little climb, rail, folding stock | `assets/weapons/vector/vector.glb` |
| FN P90 (5.7x28mm) | Primary slot. Bullpup, semi / full auto (900 rpm), 50-round magazine along the top, built-in ring sight (circle and dot) | `assets/weapons/p90/p90.glb` |
| FAMAS F1 (5.56 NATO) | Primary slot. Bullpup, semi / 3-round burst / full auto (950 rpm), its own 25-round magazines, sights along the top of the carrying handle | `assets/weapons/famas/famas.glb` |
| M60 (7.62x51 NATO) | Primary slot. Belt-fed machine gun, full auto only (550 rpm) from an open bolt, 100-round belt, 23 lb, 7 s to reload | `assets/weapons/m60/m60.glb` |
| Franchi SPAS-12 (12 gauge) | Primary slot. Gas-operated semi-auto or pump (hold Y to switch), 8+1 tube, ghost ring + blade, folding stock with the hook | `assets/weapons/spas12/spas12.glb` |
| Sawed-off double barrel (12 gauge) | Holster (3 x 1 squares). Break action, two shots, or both barrels at once (hold Y) | `assets/weapons/sawedoff/sawedoff.glb` |

**Movie classics and modern oddballs (eleven guns):** the Desert Eagle, the Model 29, the Uzi, the SPAS-12, a sawed-off double barrel and the M60; the P90, the Vector, the FAMAS, the MP7 and the TEC-9. Each has its own model built to its maker's dimensions, first-person arms, sounds, magazines and icons.
- **New calibres:** .50 AE (two loads, about 1,450 ft-lb from the Desert Eagle), .44 Magnum (two) and .44 Special (two; it fits the magnum's cylinder), 5.7x28mm (SS190 steel-tipped and SS197 V-Max) and 4.6x30mm (DM11 steel, the copper Action load and ball). The two small ones tumble instead of expanding, kick very little and go through soft armour with their steel loads. The M60 takes the .308 loads, the Uzi and TEC-9 the 9mm, the Vector .45 ACP, the FAMAS 5.56, the shotguns 12 gauge.
- **Sawed-off (break action):** two chambers, no magazine. A pull fires one barrel; hold Y for BOTH and one pull fires the two together (twice the kick). X breaks it open: the barrels hinge down, the fired hulls drop out and shells go in one at a time from your rig and pockets (any mix of loads). It goes in the holster and takes 3 x 1 squares. 12.5 in barrels: 00 buck leaves about 160 fps slower than from a full-length gun. No stock: its recoil factor is 1.5 against the Mossberg's 1.0.
- **SPAS-12 (two ways to work it):** on SEMI the gas cycles the bolt, a shot a pull, like the Benelli. Hold Y for PUMP and it works like the Mossberg: the hull stays in until you let go of the trigger, then the forend comes back 90 mm (0.44 s a stroke). Same 8-shell tube and loading either way. The steel stock folds over the top (Y on it in the gun's parts): out, it's a square longer with much less kick.
- **Model 29:** handled like the Python, with its own speedloaders (.44 Magnum or .44 Special; a .357 speedloader doesn't fit, and the other way round). Six for Six and Fan the Hammer work with either revolver.
- **Desert Eagle:** 7 + 1 from a single-stack magazine, slide lock on the last round. It kicks about 1.8 times as hard as a 1911 with ball, the second shot is slow, and it is the heaviest thing that fits the holster.
- **Uzi, MP7, Vector:** folding or sliding stocks, a piece of each model (folded they're 3 x 2; out, a square longer, steadier and with your eye up close to the rear sight). The Vector's burst is 2 rounds and its `auto_climb` is under half the MAC-10's: the bolt drops into the housing ahead of the trigger instead of coming straight back. Its 25-round magazine is a Glock 21 magazine with an extension, so it fits the .45 Glocks, and their magazines fit it. The MP7 and the Vector take an optic on the top rail.
- **TEC-9:** a holster gun with no stock; your other hand goes round the 32-round magazine. This one has been converted: SEMI / AUTO at about 850 a minute, and it is the least accurate of the lot.
- **P90:** the ring sight is part of the gun (an amber circle and dot drawn on its glass, no magnification), so it counts as an optic. The 50-round magazine lies along the top and lifts off upward. Empties drop out underneath.
- **FAMAS:** you aim along the top of the carrying handle: an arched aperture block and a post in a trough, a wall each side. SEMI / 3-round BURST / AUTO at 950 a minute.
- **M60:** the bandolier and belt are its "magazine": a 100-round belt item (2 x 1 squares, about 4 lb full) you can top up with loose .308. Auto only, open bolt, 550 a minute; 7 s to change a belt (8 s from empty). 23 lb before the belt: slow to bring up, a wide hip spread, and the lightest recoil per round of the .308s.
- **Where to get them:** a "NEW GUNS" crate at the range has every one, loaded, with spare magazines and the new calibres. One mission cache in eight has one (with a magazine or speedloader and some rounds); the pawn shop stocks one or two, sold empty, with a magazine and a box of what it takes. Hostiles carry them: mercenaries any of them (the M60 and the Desert Eagle are rare), the cartel Uzis, TEC-9s and the odd Desert Eagle (a quarter of kingpins have a gold-plated one), cowboys Model 29s and sawed-offs, gangsters and pirates sawed-offs, the football players SPAS-12s.
- **The models:** 1,800 to 4,900 tris each, built by `tools/blender/<gun>_build.py` on a shared kit (`fun_kit.py`: the materials, rounded furniture, rails, magazines, sights, the export), finished by `tools/weapons/apply_finishes.py` like the rest. All eleven are traced from the owner's side photos, point by point (each builder's `P(x, y)` turns a photo pixel into mm, and its header names the photo), and checked by laying the model's silhouette over the photo's. Where a photo and the maker's figures disagree the header says which won: the Uzi's and MP7's stocks are set to the makers' lengths, the SPAS-12's stock arm is a compromise (about 43 in overall when out), the M60's bipod is folded, the Vector's sights stand up, and the P90 has the plain ring sight.
- **Test:** `fun_guns_test` (below).

**Remington 700 SPS Tactical (our first sniper rifle):** 20 in heavy barrel, overmoulded stock, 39.6 in overall, 7.5 lb (8.9 lb with the scope), 4 + 1 in .308 Win, sub-MOA (0.75 MOA mechanical; the load adds its own).
- **Working the bolt:** fire, and the case stays in the chamber until you let go of the trigger. Then your right hand leaves the grip for the knob, lifts it 60 degrees, pulls it back (the case flies out), pushes it home (the next round comes up from the box), turns it down and goes back to the grip: about a second. You can't fire mid-cycle.
- **Loading:** X opens the bolt (a fired case flies out) and presses loose rounds into the internal box one at a time (0.55 s each), your chosen load first (D-pad left/right). Tap fire to stop. Then it closes the bolt: on the top round if the chamber was empty. A live round in the chamber stays, so you can top up to 4 + 1. The box is last in, first out: load an AP round last and it fires next. Hold X to see what's in it.
- **Sights:** none of its own. Bare, you can only point it (aimed shots are much less accurate). A scope goes on the one-piece Picatinny base on the receiver (27 mm over the bore), and the red dot, holo and 4x fit it too.
- **Accuracy:** aimed and still, about 1.7 MOA with M118LR (the rifle's 0.75 MOA and the load's 0.9 combined, plus a little for your hold; crouching tightens it). Moving, hurt or right after a shot it opens up; from the hip it's very poor. The kick is about 3.7 degrees of muzzle climb.
- **At the range:** a scoped R700 with four M118LR in the box (chamber empty: work the bolt) on the gun bench. The supply crate has a 20-round box of each .308 load, plus two more of the match loads.
- **Loot:** about 1 long gun in 10 in mission caches is an R700, 6 in 10 of them with the scope; .308 turns up loose too.
- **The model:** ~2,570 tris, built by `tools/blender/r700_build.py`. Its outline is traced from a right-side photo at 1.0255 mm per pixel (39.6 in overall, Remington's figure), with the stock lofted along the traced top and bottom lines, the barrel's measured taper (1.09 in at the shank to 0.81 in), the round receiver with the ejection port cut through it, the bolt (turns and runs back) and shroud, the bottom metal and sling studs. Measurements go to `r700_dims.json`, which the bolt-gun arms (`arms_build.py ... bolt`) are built from: the left hand wraps the forend's middle, 0.7 in under the bore.

**M16A2:** 39.63 in overall, 20 in barrel, 7.5 lb without a magazine, 30 + 1 in 5.56. SAFE / SEMI / BURST: hold the trigger on BURST and it fires three and stops; let go early and it stops early. There's no full auto.
- **Ballistics:** the longer barrel gives M855 about 3,100 fps (vs 2,890 from the M4's 14.5 in). Rifle-length gas and the extra weight make it kick less than the M4, but it's longer to swing and a size bigger in the pack (6x2).
- **Sights:** the fixed carry handle with the A2 aperture, 19.75 in sight radius (the M4's is 14.5 in), at 1.5x. There's no rail, so no optics.
- **Parts:** the M4's STANAG magazines and its muzzle devices (birdcage, three-prong, brake, can) on the same thread, 5.5 in further out. The handguards and stock are fixed.
- **Where to get one:** the range's gun bench (M855 in, chamber empty), the pawn shop's long-gun rack, and as loot: about a third of the 5.56 rifles that turn up are M16s.
- **The model:** built by `m16a2_import.py` from the same source model as the M4A1 (by Beefnasty96), at the same scale, checked against a side photo.
  - **Rifle length:** everything ahead of the middle of the handguard (front sight base, front cap, flash hider) moves forward 5.5 in. The round ribbed handguards, heat shield and gas tube stretch evenly between the caps, so the ribs stay evenly spaced.
  - **Stock:** the A2 fixed stock replaces the six-position stock and buffer tube. Its side outline is traced from the photo, 1.75 in wide at the butt and 1.3 in at the receiver, with chamfered edges, a butt plate and a sling swivel.
  - About 10,400 tris; measurements go to `m16a2_dims.json`. The arms hold it with the left hand at the middle of the long handguard.

**AKM (our first Kalashnikov):** 16.3 in barrel with the slant brake, wood stock and handguards, 34.6 in overall, 6.8 lb without a magazine, 30 + 1 in 7.62x39.
- **Selector:** hold Y for SEMI / AUTO; the safety lever on the right side moves with it (auto in the middle notch, semi at the bottom). Auto is 600 rounds a minute, 10 a second.
- **Kick:** a third more than the M4 (recoil 1.3), climbing in auto; the slant brake holds the muzzle down a little.
- **Aiming:** the real sights, 1.5x: the U notch on the tangent leaf over the front trunnion and the post inside the front sight's two ears, 14.9 in apart (378 mm, the published figure), 1.9 in over the bore (48.5 mm). Zeroed at 100 yd with PS ball.
- **Magazines:** curved 30-round steel mags (1x2, their own family: STANAGs don't fit). Reload with X (2.6 s; 3.1 s from empty, as you pull the charging handle).
- **At the range:** an AKM on the gun bench (now 12 x 14) with a full mag of PS (chamber empty: charge it). The supply crate has two loaded mags and 50 loose rounds of each 7.62x39 load, and two empties.
- **Loot:** about 1 long gun in 6 in mission caches is an AKM with 7.62x39, a quarter of them with a side mount and an optic; 7.62x39 turns up loose too.
- **The model:** ~3,300 tris, built by `tools/blender/akm_build.py`. Traced from your right-side photo at 1.945 mm per pixel (880 mm overall, the published figure; the 415 mm barrel puts the bolt face over the front of the magazine), and checked by laying the render over the photo. Angular like the real gun: the stamped receiver with its port, rivets, magazine dimple and the optic dovetail on the left; the top cover (flat top, chamfered shoulders, ribs); the tangent rear sight; the gas block and tube; the front sight tower; the slant brake; wood handguards with chamfered edges and finger grooves; the traced stock with its comb hump and steel butt plate; the grip; the stamped guard and the mag catch; the safety lever; the carrier with its charging handle (it runs back 105 mm on each shot); the curved magazine with its pressed ribs. Measurements go to `akm_dims.json`, which its arms (`arms_build.py ... akm`) are built from.

**HK UMP45:** .45 ACP submachine gun, 7.9 in threaded barrel, 27.2 in with the stock out (17.2 in folded), 5.1 lb without a magazine, 25 + 1.
- **Selector:** hold Y for SEMI / AUTO (ambidextrous lever). Auto is 600 rounds a minute, 10 a second. Ball leaves its barrel at about 880 fps (835 from a 1911).
- **Stock:** the skeleton stock folds along the right side. Open the gun (Y) and press Y on the stock. Out, it's on your shoulder: about 30% less kick and climb, the eye 3.5 in behind the aperture. Folded, the gun is a square shorter (3x2 instead of 4x2), and you hold it out in front.
- **Aiming:** the real sights, 1.5x: the aperture tab standing in the front of HK's rear sight block (at the back of the top rail; its top slopes down to the hinge knuckle at the rear) and the post between the front sight's ears, 12.8 in apart, 2.4 in over the bore. Zeroed at 25 yd with 230gr ball.
- **Rails:** optics go straight on the top rail (red dot, holo, 4x). The **vertical foregrip** clamps on the bottom rail (steadier, a little less kick, and your left hand moves to it). A **light** goes on the right side rail up front. The **.45 can** screws onto the thread (about a quarter as loud, no flash).
- **Magazines:** 25-round polymer mags (1x2, their own family). Reload with X (2.5 s; 3.2 s from empty, with the charge).
- **At the range:** a UMP45 with ball on the gun bench (stock out, chamber empty: charge it), the can and the foregrip on it too. The supply crate has two loaded mags and two empties.
- **Loot:** about 1 long gun in 25 in mission caches is a UMP45 with .45, sometimes with an optic, the foregrip, a light or the can. The pawn shop stocks UMPs and their magazines.
- **The model:** ~3,800 tris, built by `tools/blender/ump45_build.py`. Traced from your side photo (the gun's left side) at 1.217 mm per pixel (690 mm overall with the stock out, HK's figure; the 200 mm barrel puts the bolt face over the magazine well), and checked by laying its silhouette over the photo. Angular: the chamfered receiver with its slots and ejection port, the front sight's ears and post, the top rail with HK's rear sight (the sloped block, its pivot boss, the aperture tab), the bottom and side rails, the magazine well, the trigger housing and guard, the raked grip, the left charging handle, the selector both sides, the skeleton stock (out, and folded along the right side), the raked 25-round magazine. Measurements go to `ump45_dims.json`, which its arms (`arms_build.py ... ump45`, and `ump45_vfg` with the left hand on the foregrip) are built from. Parts: `ump45_parts_build.py` (the can, the foregrip).

**Karabiner 98k (7.92x57 Mauser bolt action):** 23.6 in barrel, 43.7 in overall, 8.6 lb, 5 + 1.
- **New cartridge, 7.92x57 Mauser:** s.S. ball (198 gr heavy boat-tail, 2,480 fps, the zero load), S.m.K. (178 gr steel core: armour piercing, through plates III and III+), 196 gr soft point. Counts as a rifle round for armour.
- **The bolt:** like the Remington 700: after a shot the case stays in until you let go of the trigger, then your hand turns the bolt a quarter turn up, pulls it back (out flies the case), pushes it home on the next round and turns it down.
- **Stripper clips:** X with the box empty and at least five of the chosen load on you: the bolt opens and the five go in at once off a clip pushed down through the clip guide (1.5 s), then the bolt closes on the top one. With rounds already in the box (or fewer than five of a load), X loads a round at a time, the last in firing first.
- **Sights:** a V notch at the back of the tangent leaf (on the barrel ahead of the receiver, set to 100 m) and an inverted-V post under a round hood at the muzzle, 20.7 in apart; the post's tip sits level with the notch's shoulders, the hood ring above the leaf. Aimed at 3.75x (the one exception to 1.5x irons) with your eye 2.8 in behind the cocking piece (your sight picture): the back of the bolt, the safety wing and the knob fill the bottom, the notch and hooded post above.
- **Where:** on the range's gun bench (five s.S. in the box, chamber empty) with every load loose in the crate; about 1 long gun in 33 in loot (from the M4's share); sometimes on the pawn shop's rare rack; 7.92 Mauser in pawn stock and mission caches. Hostiles can carry it like any rifle.
- **The model:** `tools/blender/k98_build.py`, traced from your left-side photo at 2.461 mm a pixel (turned half a degree to level the bore), with the bolt handle, hood and nose cap from the other two: the walnut stock and handguard (semi-pistol grip, comb, steel butt plate, the sling slot and the discs), the receiver (front ring, the walls with the thumb cut, the rear bridge and its clip guide), the stepped barrel, the rear sight, the front sight in its hood, nose cap with the bayonet lug, both bands (a sling loop on the lower), the cleaning rod, the bottom metal and trigger, the bolt with its turned-down knob and the sleeve with the wing safety. Measurements in `k98_dims.json` for its hands (`arms_build.py ... k98`).

**Winchester Model 1897 (12 gauge pump):** 20 in barrel, 39.25 in overall, 5 + 1. Two versions from one model: the trench gun (8 lb: the ventilated steel heat shield over the barrel, the bayonet adapter with its sling swivel, lug and muzzle ring) and the riot gun (7.5 lb, a plain barrel).
- **Pumping:** like the Mossberg: after a shot the hull stays in until you let go of the trigger, then you pump (the slide comes back and the bolt runs out of the back of the receiver over the wrist, the hull flies out, the exposed hammer is cocked; forward: the next shell).
- **Slam fire:** the 1897 has no trigger disconnector. Keep holding the trigger after a shot and you pump with it held: it fires the moment the slide closes, every stroke, about a shot every 0.6 s until the tube's dry. A fresh press of the trigger never slam-fires; it has to be held from the shot before.
- **Loading:** X loads shells one at a time through the loading port, your chosen load first; the last one in fires first. Tap fire to stop.
- **Sights:** a brass bead on a short blade at the muzzle, standing just clear of the heat shield; you look along the top of the receiver to it, at 1.5x.
- **Where:** the trench gun on the range's gun bench (tube full, chamber empty: pump it); about 1 long gun in 50 in loot is an 1897 (a riot gun, sometimes a trench gun, from half of the Mossberg's share); a riot gun on the pawn shop's rack. Gangsters and cowboys carry riot guns.
- **The model:** `tools/blender/m1897_build.py`, traced from your side photo at 2.385 mm per pixel (39.25 in overall): the receiver with the long ejection port and the bolt way out the back, the hammer (traced down, resting cocked), trigger and guard, the barrel and magazine band, the tube, the grooved walnut slide on its action bar, the straight stock with the swell under the wrist and the butt plate. Measurements in `m1897_dims.json` for its arms (`arms_build.py ... m1897`).

**Marlin 1894 Classic (.357 Magnum lever action):** 18.63 in barrel, 36 in overall, 6.2 lb, 9 + 1.
- **The lever:** after a shot the fired case stays in the chamber until you let go of the trigger. Then your hand throws the lever down (the bolt runs back, the brass case flies out, the hammer is cocked) and back up (the next round from the tube).
- **Loading:** X pushes rounds in through the loading gate on the right, one at a time, your chosen load first. The last one in fires first, so you can top up with something special. Tap fire to stop. .38 Special fits too. The real tube holds 10 of the shorter .38s; the game's holds 9 of either.
- **Sights:** a semi-buckhorn rear on the barrel and a brass bead under a hood, 15.5 in apart, zeroed at 50 yd for 158 gr JSP. You aim through the real sights at 1.5x. No rail.
- **At the range:** a Marlin on the gun bench (tube full, chamber empty: work the lever). The .357 and .38 loose rounds are already there for the Python.
- **Loot and shops:** about 1 long gun in 25 in mission caches (with .357 or .38). One stands on the pawn shop's rack. Enemies can carry it and work the lever between shots.
- **The model:** built by `tools/blender/marlin_build.py`, traced from your side photo at 1.684 mm per pixel (36 in overall): walnut straight stock and forend, the receiver with the side port, loading gate and cross-bolt safety, the hammer, the lever with its two loops, the bands, the tube.

**Steyr AUG A1 (5.56 NATO bullpup):** 20 in barrel in a 31.1 in gun, 7.9 lb with its scope, 30 + 1.
- **Scope, built in:** 1.5x with a thick black ring: a man fits inside the ring at 300 m; put the target in the middle. 70 mm of eye relief. Aiming zooms 1.5x like the iron sights and shows the scope picture in a big circle. The scope is part of the receiver: it comes off only at a bench, and only for another AUG scope. There is no rail, so no other optic goes on.
- **Fire:** gas operated, closed bolt. Hold Y for SEMI / AUTO, about 680 rpm. The charging handle rides on the bolt carrier.
- **Magazines:** its own translucent polymer ones (not STANAG): 30 rounds (1x2) and the long 42 (1x3). Reload with X.
- **At the range:** an AUG on the gun bench; the supply crate has loaded 30s, a loaded 42 and an empty.
- **Loot:** about 1 long gun in 25 in mission caches. The pawn shop stocks its magazines. Enemies can carry it (it joins the rifle share).
- **The model:** "Steyr AUG A1 (Low-Poly)" by GoldbergR (CC BY 4.0, see CREDITS.md), converted by `tools/blender/aug_import.py`: turned to the game's axes, scaled to 790 mm and split into game parts. The 42-round magazine is the 30 stretched.

**FN FAL (7.62x51mm NATO battle rifle):** 21 in barrel, 43.5 in overall, 9.4 lb empty, semi / auto at about 650 rounds a minute, 20 + 1.
- **Magazines:** its own 20-round steel box (metric pattern, 1x2); M14 magazines don't fit it, and its don't fit the M14. Every .308 load works.
- **Sights:** an aperture between two tall protective ears on the back of the receiver, a post between ears on the gas block, 22.3 in apart, as in your sight picture: the eye 3 in behind the aperture, so the front sight's ears fill about 0.7 of the hole. 1.5x.
- **Flash hider:** the long slotted one is its own part (`fh_fal`): take it off and the muzzle is at the crown, with a bigger flash.
- **Where:** on the range bench, two loaded magazines and an empty in the crate; in loot as half of the M14's share (about 1 long gun in 30); its magazines at the pawn shop; enemies can carry it.
- **The model:** `tools/blender/fal_build.py`, traced from your right-side photo (1.81 mm a pixel, from FN's figures; the photo's short barrel run out to the standard 21 in). About 3,100 tris.

**M14 (7.62x51mm NATO battle rifle):** 22 in barrel, 44.3 in overall, about 9 lb, 20 + 1.
- **Ammo:** it fires the game's ".308 Win" loads, which are the 7.62x51 NATO ones (M80 ball, M61 AP, M118LR...), so the bolt gun and the M14 share ammo.
- **Fire:** gas operated, closed bolt. Hold Y for SEMI / AUTO, about 700 rpm. It climbs hard on auto.
- **Sights:** an aperture on the elevation knob at the back, a post on the flash suppressor at the front, 25 in apart. You aim through the real geometry, at 1.5x. No rail: no optics.
- **Magazines:** steel boxes (20 rounds 1x2, 10 rounds 1x1). Reload with X.
- **At the range:** an M14 with ball on the gun bench (chamber empty: charge it); the supply crate has loaded and empty magazines.
- **Loot:** about 1 long gun in 20 in mission caches. The pawn shop stocks its magazines. Enemies can carry it (it joins the rifle share).
- **The model:** built by `tools/blender/m14_build.py`, traced from your side photo (the rifle's right side) at 2.12 mm per pixel (44.3 in overall): walnut stock with butt plate and sling loop, the tall handguard with its op-rod channel, the receiver with the ejection port and op-rod handle, aperture sight on its knob, gas cylinder, flash suppressor, round trigger guard.

**PPSh-41 (7.62x25 Tokarev submachine gun):** 10.6 in barrel, 33.3 in overall, 8 lb empty, 71 + 1 with the drum (35 + 1 with the box).
- **New cartridge, 7.62x25 Tokarev:** Soviet Pst (85 gr steel core, steel case, 1,650 fps), Type P ball (86 gr, 1,640 fps), 85 gr JHP. A hot, fast pistol round: the steel core goes through soft armour (IIIA), plates stop all three.
- **Fires from an open bolt:** the bolt rests back, cocked, and runs forward to fire; it stays forward when the magazine runs dry (charge it after the reload). Hold Y for SEMI / AUTO, about 1,000 rpm: the drum empties in four and a half seconds. The compensator keeps the climb down, but it still climbs.
- **Magazines:** the 71-round drum (2x2, 2.3 lb, slow to reload) or the curved 35-round box (1x2, 0.7 lb). Either goes in; the model shows whichever is in.
- **Sights:** a flip rear notch on the receiver between two guards, a post in a round hood at the front of the jacket, 14.7 in apart. Aimed through at 1.5x, the eye 5.5 in behind the notch, the ringed receiver rear below it (your sight picture). No rails: no optics.
- **Where:** on the range bench with a full drum, bolt back; a drum, boxes (ball, steel core, one empty) and every Tokarev load in the crate; about 1 long gun in 50 in loot (from the UMP45's share), now and then with a box in; magazines and Tokarev at the pawn shop; Tokarev in mission caches. Enemies can carry it (it joins the SMG share): the drum in the gun, spare boxes in their pouches.
- **The model:** `tools/blender/ppsh_build.py`, traced from your side photo (2.58 mm per pixel, 33.2 in overall): the receiver with its ringed rear, port and handle slot, the slotted jacket and slanted compensator, the wooden stock and butt plate, the wire trigger guard with the selector inside, the bolt and its handle and safety, the drum (140 mm across, hung with its faces fore and aft so it shows edge-on from the side, the winding key on its front cover) and the box. The jacket has five big oval cooling slots a side, a row along the top and the oval compensator port; the butt has its sling slot.

**Thompson M1A1 (.45 ACP submachine gun):** 10.5 in barrel, 32 in overall, 10.5 lb empty, 30 + 1 (a 20-round stick fits too).
- **Fires from an open bolt:** the bolt rests back, cocked; pull the trigger and it runs forward and fires. It stays forward when the stick runs dry (charge it after the reload). Hold Y for SEMI / AUTO, about 700 rpm.
- **Sights:** a hooded wedge peep at the back, a post in two ears at the front, 21.8 in apart. You aim through the real geometry, at 1.5x, no overlay. No rails: no optics.
- **Magazines:** steel sticks (1x2). The 30 is 8.5 in long; the 20 is shorter. Reload with X.
- **At the range:** a Thompson, bolt back, on the gun bench; the supply crate has loaded and empty sticks.
- **Loot:** about 1 long gun in 25 in mission caches is a Thompson with .45. The pawn shop stocks its magazines. Enemies can carry it (it joins the SMG share).
- **The model:** built by `tools/blender/thompson_build.py`, traced from your side photo (the gun's right side) at 0.8575 mm per pixel (32 in overall, 10.5 in barrel): wood stock with its butt plate and sling loop, raked wood pistol grip, straight wood forend with its side grooves and swivel, the black receiver with the cocking slot and ejection port, a round trigger guard.

**Glock 18 (9x19mm machine pistol):** the select-fire Glock 17. 4.49 in barrel, 186 mm slide, 620 g empty.
- **Auto:** hold Y to switch semi / auto (the lever on the slide's left rear). About 1,150 rounds a minute: 19 rounds go in about a second, and it climbs hard.
- **Magazines:** every Glock 9mm magazine fits, and the model shows the one that's in: the flush 17 (1x1), the 19 with its +2 extension (1x1, as in your photos, the one it comes with) and the 33-round stick (1x2).
- **Sights:** the Glock's polymer U notch with its white outline and the white-dot post, 6.5 in apart, at 1.5x. A rail for a light.
- **Where:** on the range bench with a 17 and a 33-round stick beside it; now and then at the pawn shop (from the MAC-10's share), with its magazines; enemies can carry it.
- **The model:** `tools/blender/glock18_build.py`, from the Glock 30 builder to Glock's G17/G18 figures, with the Gen3 frame's three finger grooves and the selector.

**The 1911s (.45 ACP):** three guns built from one shape, traced from your photo of a stainless Colt Government Model (0.49 mm a pixel: 8.6 in overall, 5.4 in high). All have a 5 in barrel and take every 1911 magazine (7 and 8 rounds) and every 1911 part.
- **Colt Government Model** (`m1911`, the starting gun): stainless, rosewood double-diamond grips, small black GI-style sights, a spur hammer, the short grip-safety tang, a lowered port and the relief cut behind the trigger. 37.5 oz.
- **M1911 (WWI)** (`m1911_ww1`): worn blued steel, the long trigger, a flat mainspring housing with a lanyard loop, a wide spur hammer, fine rear serrations, a small port, tiny sights and walnut double-diamonds. No relief cut. $1,400.
- **1911 Tactical** (`m1911_tac`): black, with a Picatinny rail on a longer dust cover (a light clamps straight on), a beavertail grip safety with a memory bump, a skeleton hammer, an ambidextrous extended safety, slanted front and rear serrations, Novak-style 3-dot sights, a flat trigger, G10 grips and a flared magwell. It comes with an 8-rounder on the range bench.
- **Grips and sights are their own parts now:** each gun is built with its own (a node of its model), and the others' fit any 1911: rosewood, WWI walnut, G10 and the rubber wraparounds; GI, Novak-style and tritium sights. Every sight set's tops are 20.4 mm over the bore, so any of them lines up with the same eye. The 1911 hands (`arms_m1911.glb`) are laid on the new grip (17 degrees, 51 mm deep).
- **Where:** all three on the range bench (with the WWI grips, G10 grips and Novak-style sights); the pawn shop's cases and stock (the WWI gun is the rare one); enemies can carry any of them.
- **The model:** `tools/blender/m1911_family_build.py` (all three and the 1911 parts: grips, sights, night sights, rubber grips, rail adapter, threaded barrel). The old `m1911_build.py` keeps the shared helpers and the hold the other pistols' hands are laid out from.

**M1 Garand (.30-06):** 24 in barrel, 43.6 in, 9.5 lb empty, semi only, 8 + 1.
- **En-bloc clip:** the 8 rounds come in a spring-steel clip pushed down into the top of the open action; the bolt slams home on its own (no charging). After the 8th shot the empty clip flies out with its "ping" and the bolt stays open. X with a part-used clip in pulls the op rod back (you catch the chambered round in a pocket) and the clip latch pops the clip out into your pocket. Clips are 1x1 items: refill them like magazines.
- **New cartridge, .30-06:** M2 ball (152 gr, 2,805 fps), M2 AP (166 gr, black tip, steel core), M72 match (173 gr, ~1.3 MOA), 150 gr and 180 gr soft points. Counts as a rifle round for armour.
- **Sights:** an aperture (a 5 mm hole so the game's view doesn't black out) between two protective ears, the elevation and windage drums either side of the base; a post with ears up front, 27.4 in apart. Aimed through at 1.5x, the eye 3.5 in behind the aperture.
- **Where:** on the range bench with a clip in, clips and every .30-06 load in the crate; about 1 long gun in 25 in loot; clips and .30-06 at the pawn shop; .30-06 in mission caches.
- **The model:** `tools/blender/garand_build.py`, traced from your side photo (1.97 mm per pixel): the stock and handguards lofted from rounded sections, the receiver and rear sight (rebuilt to your sight picture), the gas cylinder and front sight, the bolt, op rod and handle, the clip with 8 rounds.

**StG 44 (7.92x33 Kurz):** 16.5 in barrel, 37 in, 10.1 lb empty, semi / auto at 550 rpm, 30 + 1.
- **New cartridge, 7.92x33 Kurz:** wartime PP43 m.E. ball (124 gr steel core, lacquered steel case, 2,250 fps), modern 124 gr FMJ, 125 gr soft point. Counts as a rifle round for armour.
- **Sights:** very high over the bore (2.2 in: the gas piston runs above the barrel). The rear sight is a tall block with the V notch on its flat top and a knob each side, the post in a hood on a tower up front (your sight picture). Aimed through at 1.5x, the eye 10.6 in behind the notch over the comb.
- **Magazine:** the curved 30-round steel magazine with its fine ribs, the reinforced top panel and its two tabs (from your magazine photos).
- **Where:** on the range bench (charge it), magazines and every Kurz load in the crate; about 1 long gun in 25 in loot; magazines and Kurz at the pawn shop; Kurz in mission caches.
- **The model:** `tools/blender/stg44_build.py`, traced from your photos (the butt from the real StG 44: tall where it wraps the receiver, the straight slope to a deep toe, the sling slot).

**FN SCAR-L (5.56 NATO):** 16 in barrel (your sheet's), 26 in folded / 36.4 in with the stock out, 7.2 lb empty, semi / auto at about 600 rounds a minute, 30 + 1.
- **STANAG magazines:** any 30-rounder the M4 takes. The charging handle is on the left and rides with the carrier.
- **Rails:** a Picatinny rail the length of the upper takes an optic; the bottom rail up front takes a light; the 1/2-28 thread takes any 5.56 muzzle device or the can. Its own flash hider (a slotted tube) fits the M4 too.
- **Folding sights:** a peep at the back and a hooded post in front, both on the gun's own model. Put an optic on and they fold flat (the rear forward, the front back). On the sights the peep is hidden, because up close it's out of focus and you look straight through it, as in your sight picture: the hooded post on its tall tower over the rear sight's drums, at 1.5x. The eye is 6 in behind the peep with the stock out.
- **Side-folding stock:** open the gun (Y) and press Y on the stock to fold it along the right side or swing it out. Out it's on your shoulder (less kick); folded the gun is a square shorter and held out.
- **Where:** on the range bench (stock out); in loot as a share of the M4's (about 1 long gun in 27); enemies can carry it.
- **The model:** `tools/blender/scar_build.py`, traced from your left-side photo (1.62 mm per pixel, from the STANAG), with the barrel run out to 16 in. About 8,200 tris.

**Saiga-12K (12 gauge):** 16.9 in barrel, 26 in folded / 35.7 in with the stock out, 7.9 lb empty, semi only, 8 + 1.
- **AK action, box magazines:** 8-round polymer magazines rock in like an AK's (X); charge with the AK handle on the right. Every 12 gauge load works: buckshot or slugs.
- **Side-folding stock:** open the gun (Y) and press Y on the stock to fold it along the right side or swing it out. Out it's on your shoulder (less kick); folded the gun is a square shorter and held out.
- **Sights:** AK notch on the trunnion, a post between two ears at the front of the handguard's rail. Aimed through at 1.5x.
- **Where:** on the range bench (stock folded), magazines of 00 buck and slugs in the crate; about 1 long gun in 33 in loot (from the Benelli's share); magazines at the pawn shop.
- **The model:** `tools/blender/saiga_build.py`, traced from your photo (1.70 mm per pixel).

**MP40 (9x19mm submachine gun):** 9.9 in barrel, 24.8 in overall with the stock folded and 32.8 in with it out, 8.75 lb empty, 32 + 1.
- **Fires from an open bolt:** the bolt rests back, cocked. Full auto only, a slow, steady 550 rpm: about 9 rounds a second. It stays forward when the stick runs dry (charge it after the reload).
- **Underfolding stock:** open the gun (Y) and press Y on the stock to fold it under or pull it out. Out, it's on your shoulder: much less kick and climb, but the gun takes a square more. Folded, you hold it out in front of you.
- **Sights:** a post in a round hood at the front, a flip notch at the back (the 100 m leaf up, the 200 m leaf folded), 16.1 in apart. You aim through the real geometry, at 1.5x, no overlay. No rails: no optics.
- **Magazines:** 32-round steel sticks (1x2). Reload with X. The support hand holds the magazine housing.
- **At the range:** an MP40, bolt back, stock out, on the gun bench; the supply crate has two loaded sticks and an empty.
- **Loot:** about 1 long gun in 25 in mission caches is an MP40 with 9mm, some with the stock folded. The pawn shop stocks its magazines. Enemies can carry it (it joins the SMG share).
- **The model:** built by `tools/blender/mp40_build.py`, traced from your side photo (the gun's left side, stock folded) at 0.428 mm per pixel (630 mm folded, 251 mm barrel): the knurled muzzle nut, the hooded front post, the barrel rest under the barrel, the hex barrel nut, the receiver tube with the bolt slot and safety notch on the left, the ribbed magazine housing, the bakelite frame and grip, the hinge plate with its sling slot, and the stock both ways.

**HK MP5A4 (our first submachine gun):** 8.86 in barrel, fixed stock, 26.8 in overall, 5.6 lb, 30 + 1 in 9x19mm.
- **Selector:** hold Y to go SEMI -> BURST -> AUTO. On BURST, one pull fires three rounds at 800 rpm. Let go early and it stops.
- **Aiming:** you look through the gun's own rear sight, modelled after HK's part: a knurled drum (the knurling is a texture: colour and normal maps made by `mp5_build.py`) tipped toward the muzzle so its rim arches over the aperture, standing between two thick side wings on a saddle that hooks onto the receiver. The aperture is a real hole through the drum's back wall; through it the thin front ring nearly fills the view with the post tip in the middle ("ring in ring"). Aiming magnifies 1.5x, as with every gun's irons. The sight radius is 13.4 in, HK's figure. It's zeroed at 25 yd with 124gr FMJ. It kicks much less than the M4 (recoil 0.55 vs 1.0) and climbs less on auto.
- **Magazines:** curved 30-round MP5 mags (1x2, its own family: STANAGs don't fit). Reload with X as on the M4 (2.4 s; 3.1 s from empty, as the bolt has to be charged).
- **At the range:** an MP5 sits on the gun bench. The supply crate has two loaded mags of each 9 mm load, 50 loose rounds of each, and two empty mags.
- **Loot:** about 1 in 4 long guns in mission caches are MP5s with 9 mm.
- **The model:** ~1,190 tris, built by `tools/blender/mp5_build.py`. Its outline is traced point by point from a side photo of an MP5A4 at 1.283 mm per pixel (680 mm overall, HK's figure): the receiver tube with the cocking-tube notches, the slim handguard, the hooded front sight, the drum rear sight, the trigger group, the curved magazine and the fixed stock with its pad. Measurements go to `mp5_dims.json`, which the SMG arms (`arms_build.py ... smg`) are built from.

**Glock 30 Gen4 (subcompact .45):** 3.78 in barrel, 7.0 in overall, 1.5 lb without a magazine, 10 + 1 in .45 ACP. It goes in the holster, in place of the 1911.
- **Magazines:** its own 10-rounder (1x1), and the Glock 21's 13-rounder (1x2), which fits and sticks out 0.7 in under the short grip; the model shows whichever is in (a rig's `mag_models`). 1911 magazines don't fit, and its magazines don't fit the 1911. Reload is 1.6 s (2.1 s from empty: the slide locks back on the last shot and drops when the new magazine is in).
- **Aiming:** the polymer sights through the real gun, 1.5x: a U notch with a white outline at the back and a post with a white dot up front, 5.9 in apart (Glock's figure). Zeroed at 25 yd with 230gr FMJ. It's a hair snappier than the 1911 (lighter gun, recoil 1.1) and gives up about 20 fps of speed with its short barrel.
- **The rail:** the frame's accessory rail takes the weapon light.
- **At the range:** a loaded Glock 30 with a spare 10 and a 13-rounder on the gun bench; the threaded barrel, the adapter plate and the pistol dot are on the parts bench.
- **Enemies:** hostiles can carry one (see Enemy weapons).
- **The model:** ~3,000 tris, built by `tools/blender/glock30_build.py` to Glock's published dimensions (172 mm slide 28.5 mm wide, 122 mm high with the magazine, 22 degree grip, 72.5 mm trigger reach). The slide is extruded from its real cross-section (flat sides, 45 degree top chamfers), with the bevelled nose, the recoil spring hole and guide rod, nine rear serrations running up into the chamfer, the port, the extractor and the optic cut under a cover plate (MosCover). The grip is angular like the real one: lofted from flat-sided sections square to its axis with their corners chamfered off, two shallow finger grooves down the front strap, the flare at the magazine well, the Gen4 rough texture as a normal map. The frame has the universal rail in its dust cover, the thumb rests, the flat-band square guard with its hook, the slide stop, mag catch, ribbed takedown tabs and pins; the trigger is a curved blade with its safety lever; the sights are ramped polymer, wider at the foot. Both magazines (Mag10, Mag13) have witness holes and the stepped floor plate. Its arms (`arms_build.py ... glock30`) are the pistol hold laid on its grip (`pistol_grip()`).

**Beretta M9 (US service 9mm):** 4.92 in barrel, 8.5 in overall, about 2.1 lb without a magazine, 15 + 1 in 9mm. It goes in the holster.
- **Magazines:** its own 15-rounder (1x1), and a 20-round extended one (1x2) that sticks out an inch under the grip. The model shows whichever is in. Reload is 1.7 s (2.2 s from empty: the slide locks back on the last shot).
- **Aiming:** three-dot sights through the real gun, at 1.5x. A dovetailed rear notch with a dot on each side, and the front blade on the slide's bridge with its dot, about 6.3 in apart. Zeroed at 25 yd with 124gr FMJ. It's the softest-shooting pistol (recoil 0.85), and its long barrel adds ~25 fps over the 4 in reference.
- **Where to get one:**
  - **Range:** a loaded M9, a spare 15 and a 20-rounder on the gun bench.
  - **Pawn shop:** it sells them unloaded, and two lie in its display cases.
  - **Enemies:** hostiles can carry one (see Enemy weapons).
- **The model:** ~5,500 tris, built by `tools/blender/m9_build.py`. Its outlines are traced from a side photo of the real gun, scaled so its 306 px are the M9's 217 mm. The grip, panels, trigger guard, trigger and the frame under the dust cover come straight from the photo's silhouette: `tools/blender/m9_trace_photo.py` finds them with OpenCV contours and writes `m9_trace.py`.
  - **Slide:** the open top, with the barrel showing over low walls. The tall front bridge wraps round the guide rod, with the integral front blade. The rear is full height with eleven serrations, and the top edges are chamfered (angular). There's the port on the right and the curved safety/decocker paddle on each side with the red dot under it.
  - **Frame:** the dust cover, the band over the trigger, and the tang sweeping back under the hammer.
  - **Trigger and guard:** a band round the photo's opening, and a curved blade.
  - **Grip:** angular, with checkered panels (a normal map), a plain round medallion and two screws.
  - **Controls and fittings:** the slide stop, takedown lever and button, magazine release, lanyard loop and pins.
  - **Hammer:** cocked, with the ring in its spur; it falls on the shot.
  - **Magazines:** steel, with witness holes and a polymer floor plate.
  - **Arms:** `arms_build.py ... m9` lays the pistol hold on its 14 degree, 56 mm grip.

**Colt Python (6 in, stainless, .357 Magnum):** 11.5 in overall, about 3 lb, six shots. It goes in the holster.
- **Ammo:** .357 Magnum (125gr JHP, 158gr JSP, 158gr FMJ), and .38 Special (158gr LRN, 125gr JHP +P, 148gr wadcutter), which fits the same cylinder, as on the real gun. The 125gr JHP leaves the 6 in barrel at about 1,550 fps. Recoil is 1.0 (like a 1911 with ball); .38s are much softer.
- **Double action:** each pull turns the cylinder a chamber and drops the hammer. It's a long pull, so there's a short beat between shots. Fired cases stay in the cylinder until you open it, and an empty chamber just clicks.
- **Reloading (X):** the crane swings the cylinder out to the left, and the fired cases drop.
  - **Speedloader:** if you carry a loaded one with more rounds than are still live in the cylinder, the live rounds go back in your pockets and all six go in at once (about 1.7 s in all).
  - **Loose rounds:** otherwise it loads one round at a time (0.85 s each) until it's full, you run out, or you pull the trigger to stop and close it.
  - **Loading a speedloader:** in the inventory, drop rounds on it, as with magazines.
- **HUD:** rounds / 6, the next round under the hammer, how many fired cases are in it, and how many loose rounds and speedloaders you have for it.
- **Where to get one:**
  - **Range:** a loaded Python on the gun bench, and a crate with 50 of each load, two loaded speedloaders and an empty one.
  - **Pawn shop:** now and then one is for sale (unloaded) with a speedloader, and one lies in the display case.
  - **Enemies:** hostiles can carry one (see Enemy weapons); they thumb loose rounds into the cylinder.
- **The model:** ~6,100 tris, built by `tools/blender/python_build.py`. Traced from a side photo of a 2020 Python, scaled so 220 px are 292 mm. `tools/blender/python_trace_photo.py` (OpenCV) writes `python_trace.py`: the silhouette, frame, grip frame, trigger guard, hammer, trigger and walnut.
  - **Barrel:** the vent rib (3 vents), full underlug, and the ramp front sight with its green insert.
  - **Frame:** a black adjustable rear sight with notch, about 7.5 in sight radius. The cylinder latch on the left, and the hammer and trigger on their pivots.
  - **Cylinder:** fluted, six chambers, on a crane that swings out on its hinge, with the ejector rod.
  - **Grips:** walnut, about 1.15 in across, checkered (a normal map), with the gold medallion. They taper at the top so they don't crowd the sight picture.
  - **Finish:** brushed stainless.
  - **Arms:** `arms_build.py ... python` lays the pistol hold on its grip.

**Ingram MAC-10 (our first machine pistol):** 5.75 in threaded barrel, 11.6 in long with the wire stock folded (21.6 in pulled out), 6.3 lb empty, 30 + 1 in .45 ACP. It goes in the holster, in place of the 1911.
- **Open bolt:** cocked, the bolt (and the cocking knob on top, which rides with it) sits back; pull the trigger and it runs forward, fires and comes back. When the magazine runs dry the bolt stays forward: the reload ends with you pulling the knob back (2.2 s; 2.9 s from empty). The knob has a slot through it so you can see the front post past it, as on the real gun.
- **Selector:** hold Y for SEMI / AUTO. Auto is about 1,090 rounds a minute: 18 a second, a magazine in under two seconds. It climbs hard.
- **The stock:** the telescoping wire stock is folded over the receiver. Open the gun in the inventory (Y on it) and press Y on its STOCK row to pull it out (Y again folds it): recoil 35% lower and it goes to your shoulder (your eye comes up 3.5 in behind the peep instead of held out at 12 in), but the gun takes a square more and handles a little slower. It stays the way you leave it, saves included. Without a stock it still fires.
- **Aiming:** a peep in two ears at the back and a post in two ears up front, 7.6 in apart, through the real gun (no overlay), 1.5x like every gun's irons. Zeroed at 25 yd with 230gr FMJ (about 850 fps from this barrel).
- **Magazines:** straight 30-round .45 mags (1x2, their own family: 1911 mags don't fit; drop loose .45 on them to load).
- **At the range:** a cocked MAC-10 with two more full mags, plus its suppressor, strap and rail mount, on the gun bench.
- **Loot:** now and then (about 1 cache in 10) a mission cache has a MAC-10 in place of a long gun, partly loaded, sometimes with the strap or the can on, often with a spare mag.
- **The model:** ~3,100 tris, built by `tools/blender/mac10_build.py`. Traced from a right-side photo at 0.831 mm per pixel (295 mm folded, the published figure): the upper and lower stampings with the ejection port and the knob slot cut through, the front plate with its strap hook, the threaded barrel, the grip (magazine well and plastic back panel), the wire guard, the trigger, the selector, the magazine with its pressed ribs, and the U-shaped wire stock folded (StockFolded) and pulled out (StockOut). Measurements go to `mac10_dims.json`, which its arms (`arms_build.py ... mac10`, left hand round the front of the receiver; `mac10_strap`, left hand through the strap) are built from.

**Mossberg 500 (shotguns):** 18.5 in cylinder-bore barrel, bead sight, standard synthetic stock, 6.75 lb, 5 + 1.
- **Pumping:** after a shot the empty hull stays in the chamber until you let go of the trigger. Then it pumps: forend back, the hull (in the load's colour) flies out, forward, and the next shell comes up from the tube. The left hand rides the forend.
- **Loading:** X loads shells into the tube one at a time (about 0.4 s each) from loose shells in your rig and pockets. Your chosen load (D-pad left/right) goes first. Tap fire to stop after the shell in your hand. If the chamber is empty when you stop, it pumps one in. The tube is last in, first out, so top it up with a slug and the slug fires next. Tap X with the tube full and the chamber empty to pump. Hold X to check: it lists what's in the tube, next shell first.
- **Inventory:** drop shells on the shotgun to load the tube. In the gun's parts view, Y on its magazine slot empties the tube back into your gear.
- **Aiming:** the sight picture is the bead sitting on top of the receiver. The bead is regulated for 00 buck at 25 yd.
- **At the range:** shells (40 of each load) are in the supply crate. A Mossberg is on the gun bench "cruiser ready" (tube full, chamber empty: pump it to make it ready). People can have a few shells in their pockets.
- **The model:** ~2,600 tris, built by `tools/blender/m500_build.py` to Mossberg's figures. The trigger guard and the standard stock's outline (wrist, semi-pistol-grip hook, comb, deep butt, thick pad) are traced point by point from a photo. 39.5 in overall, as Mossberg lists, 1.25 in receiver with its ejection and loading ports, 1 in magazine tube, ribbed forend on twin action bars with a 3.5 in stroke, tang safety, brass bead. Measurements go to `m500_dims.json`, which the shotgun arms (`arms_build.py ... shotgun`) are built from.

**Benelli M4 Super 90 (semi-auto shotgun):** 18.5 in barrel, 8.4 lb empty, 7 + 1, about 40 in with the stock out. Same 12 gauge loads, pellets and shell loading as the Mossberg, but gas-operated.
- **Firing:** every pull of the trigger is a shot (semi only). Right after each one the bolt runs back through the ejection port (the hull flies out) and forward again (the next shell comes up) by itself, about a tenth of a second, so there's nothing to do but pull again. Only the bolt moves: the forend and the left hand stay put. Softer than the pump (it's heavy and the gas takes some of it).
- **Loading:** like the Mossberg: X puts shells into the 7-shell tube one at a time from your rig and pockets, tap fire to stop, last in first out. With the chamber empty it chambers one at the end.
- **Aiming:** through the real ghost ring and post (no overlay): the ring's thin rim, the post's two ears inside it, the Picatinny rail below the sight line. Sights are at 1.5x like the others. A red dot, holo or 4x scope goes on the rail (an optic slot on the gun) and takes over.
- **At the range:** a Benelli with the tube full (7 buck) and the chamber empty on the gun bench. In the pawn shop's rack of long guns.
- **Loot:** about a quarter of the shotguns in mission caches and on bodies are Benelli M4s, with up to 7 shells, now and then a red dot on the rail.
- **The model:** ~2,000 tris, built by `tools/blender/benelli_build.py` and traced from a side photo (1.0576 mm a pixel, 1,010 mm overall as Benelli lists): the receiver and its slope into the stock tube, the ejection port with the bolt and its handle showing, the loading port, the Picatinny rail, the ghost ring (two ears and a ring plate), the pistol grip, trigger guard, telescoping stock with its cheek riser and butt frame, the squared forend, the barrel and extension tube with the clamp, sling loop and cap, and the front sight. Measurements and the aim pose go to `benelli_dims.json`; the arms (`arms_build.py ... benelli`) put the right hand on the pistol grip and the left under the forend.

Models are built by script with Blender's Python module, so they can be rebuilt or tweaked exactly:

```
pip install bpy numpy pillow
python3 tools/blender/m1911_family_build.py .                         # the three 1911s and their grips, sights, rail adapter and threaded barrel
python3 tools/blender/arms_build.py assets/viewmodels/arms m1911       # the hands on the 1911s
python3 tools/blender/render_icons.py . m1911                          # their icons
python3 tools/blender/arms_build.py assets/viewmodels/arms     # gloved first-person arms, rigged
python3 tools/blender/body_build.py assets/characters/base/source/base_mesh.fbx assets/characters/base
python3 tools/blender/gear_build.py assets/characters/base/body.blend assets/gear    # all gear (or add ids: ... assets/gear plate_carrier plate_carrier_lp)
python3 tools/blender/render_icons.py . gear plate_carrier plate_carrier_lp            # gear icons (all of them with no ids)
python3 tools/blender/render_gear.py assets/characters/base/body.blend assets/gear /tmp/fit.png tshirt,pants,boots
python3 tools/blender/render_fp.py assets/viewmodels/arms/arms_m1911.blend assets/weapons/m1911/m1911.blend /tmp/fp
python3 tools/blender/m4_import.py assets/weapons/m4a1/source/M4A1_New.blend assets/weapons/m4a1   # M4A1 from the source model
python3 tools/blender/m16a2_import.py assets/weapons/m4a1/source/M4A1_New.blend assets/weapons/m16a2   # M16A2 from the same source model
python3 tools/blender/arms_build.py assets/viewmodels/arms m16a2       # arms holding the M16A2
python3 tools/blender/render_icons.py . m16a2                          # M16A2 icon
python3 tools/blender/stanag_build.py assets/weapons/stanag           # 30-round STANAG (also seated in the M4 by m4_import.py)
python3 tools/blender/arms_build.py assets/viewmodels/arms rifle      # arms holding the M4
python3 tools/blender/render_fp.py assets/viewmodels/arms/arms_rifle.blend assets/weapons/m4a1/m4a1.blend /tmp/fp 24 rifle
python3 tools/textures/make_cabin_textures.py                          # the cabin's textures
python3 tools/blender/cabin_furniture_build.py .                       # the cabin's furniture and its colliders
python3 tools/textures/make_house_textures.py                          # the houses' furniture textures
python3 tools/blender/house_furniture_build.py .                       # the houses' furniture and its sizes
python3 tools/blender/vehicles_build.py .                              # the parked cars and their collision shapes
python3 tools/blender/render_icons.py . m4                            # M4, STANAG and furniture icons
python3 tools/blender/benelli_build.py assets/weapons/benelli          # Benelli M4 (+ benelli_dims.json)
python3 tools/blender/arms_build.py assets/viewmodels/arms benelli      # arms holding the Benelli
python3 tools/blender/render_icons.py . benelli                         # its icon
python3 tools/blender/m500_build.py assets/weapons/m500                # Mossberg 500 (+ m500_dims.json)
python3 tools/blender/arms_build.py assets/viewmodels/arms shotgun    # arms holding the Mossberg
python3 tools/blender/render_icons.py . m500                          # its icon (shell icons: tools/icons/draw_icons.py)
python3 tools/blender/mp5_build.py assets/weapons/mp5                  # HK MP5A4 + its magazine (+ mp5_dims.json)
python3 tools/blender/mp5_parts_build.py .                             # MP5 suppressor, A3 stock, claw mount, light handguard
python3 tools/blender/arms_build.py assets/viewmodels/arms smg        # arms holding the MP5
python3 tools/blender/render_icons.py . mp5                           # MP5, magazine, slim handguard and fixed stock icons
python3 tools/blender/render_icons.py . mp5parts                      # MP5 part icons
python3 tools/blender/mac10_build.py assets/weapons/mac10              # MAC-10 + its magazine (+ mac10_dims.json)
python3 tools/blender/mac10_parts_build.py .                           # MAC-10 suppressor, strap, rail mount
python3 tools/blender/arms_build.py assets/viewmodels/arms mac10      # arms holding the MAC-10 (and ... mac10_strap: left hand in the strap)
python3 tools/blender/render_icons.py . mac10                          # MAC-10, magazine, stock and part icons
python3 tools/blender/akm_build.py assets/weapons/akm                  # AKM + its magazine (+ akm_dims.json)
python3 tools/blender/akm_parts_build.py .                             # AKM suppressor, side-rail optic mount
python3 tools/blender/arms_build.py assets/viewmodels/arms akm        # arms holding the AKM
python3 tools/blender/render_icons.py . akm                            # AKM, magazine, slant brake and part icons
python3 tools/blender/ump45_build.py assets/weapons/ump45              # UMP45 + its magazine (+ ump45_dims.json)
python3 tools/blender/ump45_parts_build.py .                           # UMP45 suppressor, vertical foregrip
python3 tools/blender/arms_build.py assets/viewmodels/arms ump45      # arms holding the UMP45 (ump45_vfg: on the foregrip)
python3 tools/blender/render_icons.py . ump45                          # UMP45, magazine, stock and part icons
python3 tools/blender/glock18_build.py assets/weapons/glock18       # Glock 18 (Mag17 / Mag19 / Mag33) + the three magazines (+ glock18_dims.json)
python3 tools/blender/arms_build.py assets/viewmodels/arms glock18    # the pistol hold on the Glock 18
python3 tools/blender/render_icons.py . glock18                       # Glock 18 and magazine icons
python3 tools/blender/garand_build.py assets/weapons/garand          # M1 Garand + its clip (8 rounds) + the empty clip that flies out (+ garand_dims.json)
python3 tools/blender/stg44_build.py assets/weapons/stg44            # StG 44 + its 30-round magazine (+ stg44_dims.json)
python3 tools/blender/scar_build.py .                                  # FN SCAR-L (StockOut / StockFolded, folding sights, Peep) + fh_scar.glb (+ scar_dims.json)
python3 tools/blender/arms_build.py assets/viewmodels/arms scar        # arms holding the SCAR
python3 tools/blender/render_icons.py . scar                           # its icons
python3 tools/blender/saiga_build.py assets/weapons/saiga            # Saiga-12K (StockOut / StockFolded) + its 8-round magazine (+ saiga_dims.json)
python3 tools/blender/arms_build.py assets/viewmodels/arms garand     # (and stg44, saiga): arms holding each
python3 tools/blender/render_icons.py . garand                        # (and stg44, saiga): gun, magazine/clip and stock icons
python3 tools/blender/mp40_build.py assets/weapons/mp40              # MP40 (StockFolded / StockOut) + its 32-round magazine (+ mp40_dims.json)
python3 tools/blender/arms_build.py assets/viewmodels/arms mp40       # arms holding the MP40
python3 tools/blender/render_icons.py . mp40                          # MP40, magazine and stock icons
python3 tools/blender/ppsh_build.py .                                 # PPSh-41 + its 71-round drum and 35-round box (+ ppsh_dims.json)
python3 tools/blender/arms_build.py assets/viewmodels/arms ppsh       # arms holding the PPSh-41
python3 tools/blender/render_icons.py . ppsh                          # PPSh-41, drum and box icons
for g in deagle m29 uzi tec9 mp7 vector p90 famas m60 spas12 sawedoff; do python3 -I tools/blender/${g}_build.py assets/weapons/$g; done   # the eleven newer guns, their magazines and dims (then apply_finishes.py)
for g in deagle m29 uzi tec9 mp7 vector p90 famas m60 spas12 sawedoff; do python3 -I tools/blender/arms_build.py assets/viewmodels/arms $g; done   # their first-person arms
python3 -I tools/blender/render_icons.py . fun                        # their icons (add ids to do only some: fun uzi m60)
python3 tools/blender/thompson_build.py assets/weapons/thompson      # Thompson M1A1 + its 30- and 20-round magazines (+ thompson_dims.json)
python3 tools/blender/arms_build.py assets/viewmodels/arms thompson   # arms holding the Thompson
python3 tools/blender/render_icons.py . thompson                      # Thompson and magazine icons
python3 tools/blender/fal_build.py .                                   # FN FAL + its magazine + fh_fal.glb (+ fal_dims.json)
python3 tools/blender/arms_build.py assets/viewmodels/arms fal         # arms holding the FAL
python3 tools/blender/render_icons.py . fal                            # FAL, magazine and flash hider icons
python3 tools/blender/m14_build.py assets/weapons/m14                  # M14 + its 20- and 10-round magazines (+ m14_dims.json)
python3 tools/blender/arms_build.py assets/viewmodels/arms m14         # arms holding the M14
python3 tools/blender/render_icons.py . m14                            # M14 and magazine icons
python3 -I tools/blender/aug_import.py assets/weapons/aug/source/steyr_aug_a1_low-poly.glb assets/weapons/aug   # AUG A1 + 30/42 magazines (+ aug_dims.json), from GoldbergR's CC BY model
python3 tools/blender/arms_build.py assets/viewmodels/arms aug         # arms holding the AUG (grip + front grip)
python3 tools/blender/render_icons.py . aug                            # AUG, its magazines and its scope
python3 tools/blender/marlin_build.py assets/weapons/marlin           # Marlin 1894 (+ marlin_dims.json)
python3 tools/blender/k98_build.py .                                 # Kar98k (+ k98_dims.json)
python3 tools/blender/arms_build.py assets/viewmodels/arms k98       # arms holding the Kar98k
python3 tools/blender/render_icons.py . k98                          # its icon
python3 tools/blender/m1897_build.py .                               # Winchester 1897 trench and riot guns (+ m1897_dims.json)
python3 tools/blender/arms_build.py assets/viewmodels/arms m1897     # arms holding the 1897
python3 tools/blender/render_icons.py . m1897                        # both 1897 icons
python3 tools/blender/arms_build.py assets/viewmodels/arms marlin      # arms holding the Marlin (wrist, forend)
python3 tools/blender/render_icons.py . marlin                         # Marlin icon
python3 tools/blender/glock30_build.py assets/weapons/glock30          # Glock 30 + its 10- and 13-round magazines (+ glock30_dims.json)
python3 tools/blender/glock30_parts_build.py .                         # Glock 30 threaded barrel, optic adapter plate
python3 tools/blender/optics_build.py . rds_pistol                     # the pistol red dot alone
python3 tools/blender/arms_build.py assets/viewmodels/arms glock30    # arms holding the Glock 30
python3 tools/blender/render_icons.py . glock30                        # Glock 30, magazines and part icons
python3 tools/blender/m9_build.py assets/weapons/m9                    # Beretta M9 + its 15- and 20-round magazines (+ m9_dims.json)
python3 tools/blender/arms_build.py assets/viewmodels/arms m9          # arms holding the M9
python3 tools/blender/render_icons.py . m9                             # M9 and magazine icons
python3 tools/blender/python_trace_photo.py <photo> tools/blender/python_trace.py  # trace the Python photo (OpenCV)
python3 tools/blender/python_build.py assets/weapons/python            # Colt Python + speedloader (+ python_dims.json)
python3 tools/blender/arms_build.py assets/viewmodels/arms python      # arms holding the Python
python3 tools/blender/render_icons.py . python                         # Python and speedloader icons
python3 tools/blender/r700_build.py assets/weapons/r700                # Remington 700 SPS Tactical (+ r700_dims.json)
python3 tools/blender/arms_build.py assets/viewmodels/arms bolt       # arms holding the R700 (the right hand works the bolt in game)
python3 tools/blender/render_icons.py . r700                          # R700 icon
python3 tools/blender/render_icons.py . scope                         # 3.5-10x scope icon (optics_build.py builds the scope)
```

M4A1: ~10,100 tris, from Beefnasty96's model in `assets/weapons/m4a1/source/`. `m4_import.py` scales it to real size: 14.5 in barrel (bolt face to muzzle), 33.0 in overall with the stock on its last notch (29.75 in collapsed), 2.5 in wide, 8.45 in tall without a magazine (10.1 in with a 30-rounder), sight line 2.56 in over the bore. It swaps the round handguards for a four-rail handguard (top rail level with the flat-top rail, all four the same height) and names the moving parts for the game: bolt carrier (seen through the open ejection port, locks back on empty), charging handle, selector, trigger, magazine. The carry handle sits on the flat-top rail as its own part, ready to come off for optics. Measurements go to `m4_dims.json`, which the rifle arms are built from. The magazine is our own STANAG model (`stanag_build.py`, ~1,100 tris), shaped after a photo of a black USGI 30-rounder: 7 in tall, 0.88 in wide (1 in over the ribs), straight where it sits in the well, then a 20-degree forward curve below it, with the bottom edge square to the curve (sloping up toward the front), so it hangs in the rifle leaning forward like the real thing. Four stiffening ribs down each side (one at the front with a rounded top, one in the middle, a close pair at the rear), a thin flush floorplate with a small front lip, a tan follower and the top round showing. Dropped magazines lie on the floor as that model.

First-person arms: 1,120 tris, 34 bones (forearm, hand, 3 per finger), rigid skinning. Rest pose = the gun's grip (two-handed 1911, or M4: right hand on the pistol grip, left under the rail); they share the gun's coordinate space, so both .glb files line up under one parent. Each gun's poses (hip, aim, sprint, reload, recoil, third-person hold) live in its `rig` in WeaponDB.

The `.blend` file is also committed if you want to open it in Blender.

## Layout

- `scenes/shooting_range.tscn` – shooting range (built in `scripts/shooting_range.gd`)
- `scripts/levels/` – `LevelKit` (walls, rooms, roofs), `MissionLevel` (player, HUD, navmesh, occupants), `MapTypes`, the fixed shoot house and the generators in `gen/`
- `scripts/player.gd` – movement, camera rig, first/third person
- `scripts/viewmodel.gd` – first-person arms + gun: hip/aim/sprint poses, sway, bob, wall pull-back
- `scripts/weapons/firearm.gd` – one per gun slot (holster, primary): chamber/magazine, ammo selection, semi/auto, selector, reload, aim/zero, spread, recoil, slide or bolt animation, flash, brass; builds its own viewmodel and third-person gun
- `scripts/ballistics/` – ammo data, materials, flight + terminal simulation, impact effects
- `scripts/combat/` – damage model, hitboxes, target dummies
- `tools/audio/synth_sfx.py` – generates the placeholder sound effects
- `scripts/hud.gd` – HUD and pause panel
- `scripts/input_setup.gd` – all control bindings
- `.github/workflows/android.yml` – APK build + release

## Tests

Headless checks (run from the repo root with Godot 4.7):

```
godot --headless --import
godot --headless -s tools/tests/flight_gel_test.gd   # velocity/energy/drop at 25/50/100 yd + gel depth per load
godot --headless -s tools/tests/barrier_test.gd      # every load vs every barrier, then gel behind
godot --headless --fixed-fps 60 -s tools/tests/fire_test.gd  # firing, slide lock, reload, mag check, 25 yd zero
godot --headless --fixed-fps 60 -s tools/tests/vault_test.gd  # vault over / climb up / nothing (wall, glass, curb), sprint hop
godot --headless --fixed-fps 60 -s tools/tests/strip_mall_test.gd  # the trucks, five storefronts, buying/selling at the pawn counter, the stock, the pharmacy
godot --headless --fixed-fps 60 -s tools/tests/medicine_test.gd    # every medical item: what it fixes and what it doesn't, D-pad up's choice, Y in the inventory, the drugs, loot and the pharmacy's stock: 42 checks
godot --headless --fixed-fps 60 -s tools/tests/layouts_test.gd       # the other plans of each map type (MAP=school, PLAN=ring, N=6 seeds each, FIRST=1): no overlaps; every room can be walked to; doorways clear and a body fits; furnished; occupants on walkable floor, out of sight; same seed same layout; each plan has what makes it that plan; the map's own roll gives them all
godot --headless --fixed-fps 60 -s tools/tests/school_wings_test.gd  # school shapes over 40 schools: one block, L, T, U, three wings and courtyard all come up; no overlaps; every room can be walked to; wing halls join the main hall, go outside at the far end; the lot clears front wings
godot --headless --fixed-fps 60 -s tools/tests/school_rooms_test.gd  # school variety over 18 schools: wood shop, home ec, robotics lab, TV studio, detention, kindergarten, weight room (gym only) with their pieces; two classrooms always stay; rows, pods and pair tables
godot --headless --fixed-fps 60 -s tools/tests/hotel_gen_test.gd     # hotels over 10 seeds: 2-5 storeys; select-service, full-service and resort; straight, L-shaped and U-shaped (each wing's hall, rooms and stair tower with its door out; the court, and the pool deck in it); the lobby and front desk, breakfast buffet, laundry, elevators lined up floor to floor; every guest room is a bedroom, entry and bathroom filling its bay with beds, dresser, closet, vanity, toilet, tub, a window with the air conditioner under it and its number by the door; lit rooms have one light and three lamps; every room (and the pool, down its steps) can be walked to; 6-20 occupants; same seed, same hotel
godot --headless --fixed-fps 60 -s tools/tests/hospital_wings_test.gd # hospital shapes over 30 hospitals: one block, L, T, U, three wings and courtyard come up; no overlaps; every room can be walked to; wing corridors join the main one and go outside at the far end; wing patient rooms get beds
godot --headless --fixed-fps 60 -s tools/tests/hospital_rooms_test.gd # hospital variety over 18 hospitals: physical therapy, MRI, morgue, records, on-call, dialysis, newborn nursery with their pieces; private, semi-private, children's and maternity rooms with the right beds; the lab always stays
godot --headless --fixed-fps 60 -s tools/tests/bank_wings_test.gd    # bank shapes over 30 banks: one block, L, T, U come up; no overlaps; every room can be walked to; wing corridors join the main one and go outside at the far end; wing rooms furnished; clear of the drive-up
godot --headless --fixed-fps 60 -s tools/tests/bank_rooms_test.gd    # bank variety over 20 banks: security office, coin room, viewing booths, wealth office, mail room with their pieces; cubicles, trading floor, call centre; gold, cash, art and coin in the vault; kiosks
godot --headless --fixed-fps 60 -s tools/tests/dept_store_test.gd  # department stores over 10 seeds: 2-4 floors, three styles, both layouts; floors filled wall to wall; every department stocked; every room reachable; the escalators walked up and down by occupants and by you
godot --headless --fixed-fps 60 -s tools/tests/mall_tee_test.gd     # mall shapes over 16 malls: dumbbell and T come up; no overlaps; every room can be walked to; stores down the T face it, have a service door and are stocked; the T's anchor
godot --headless --fixed-fps 60 -s tools/tests/house_annex_test.gd  # house outlines over 90 houses (30 blocks): plain, front wing, rear addition and side wing come up; no overlaps; off the garage and out of the sidewalk; it opens onto the house, has windows and is furnished
godot --headless --fixed-fps 60 -s tools/tests/house_uses_test.gd   # house variety over 32 houses: every room use comes up (spare-room gym, nursery, craft, music, library, junk; teen, bunks; game room, home theater, playroom; gaming den; garage workshop, gym, band, hoard) with its signature piece; the small touches turn up
godot --headless --fixed-fps 60 -s tools/tests/mall_stores_test.gd  # mall variety over 10 malls: all 23 kinds of store come up, each new kind has its own fixtures, no repeated names, clothing under 30%, kiosks and massage chairs
godot --headless --fixed-fps 60 -s tools/tests/theater_wings_test.gd # theater back blocks over 28 theaters: none, T and L come up; no overlaps; every room can be walked to; back-block auditoriums have seats, screen, port, projector, door and exit; the back row exits onto the back corridor
godot --headless --fixed-fps 60 -s tools/tests/films_test.gd        # theater films: 48 with posters and screen frames; a different film in every auditorium, its title over the door, its frame on the screen; marquee, road sign and posters from the same lineup
godot --headless --fixed-fps 60 -s tools/tests/inventory_test.gd  # grids, stacking, mag loading, reload from pockets, weight
godot --headless --fixed-fps 60 -s tools/tests/loot_test.gd       # drop/pick up from the ground, shoot + search a body, take their backpack
godot --headless --fixed-fps 60 -s tools/tests/interact_test.gd   # A is only what you look at: the door over a body, the body itself, not the wall beside the door, not out of reach
godot --headless --fixed-fps 60 -s tools/tests/door_break_test.gd  # doors give way to a lot of gunfire (hollow ~30 rounds of 9 mm, solid ~45 of 5.56), steel only to a charge on it; blast curve
godot --headless --fixed-fps 60 -s tools/tests/c4_test.gd          # C4: hold A to place / take back, the clacker fires it, the hostile behind the door is down, a 5 s timer charge, settings save
godot --headless --fixed-fps 60 -s tools/tests/keyhole_test.gd     # crouched at a closed door, L2 peeks through the keyhole (far-side view, limited look, no moving/shooting); let go / stand / door opens ends it
godot --headless --fixed-fps 60 -s tools/tests/dynamite_test.gd    # dynamite: strike, lit, burns down in your hand (HUD countdown), thrown end over end, goes off: a hostile 0.7 m off down, no fragment storm; held too long kills you; cowboys throw it
godot --headless --fixed-fps 60 -s tools/tests/grenade_test.gd     # M67: Y, hold R2 pin out, let go throws; 4-5 s fuse; fragments hit a hostile 3 m off; ~25 m aimed 30° up; dropped live if you go down
godot --headless --fixed-fps 60 -s tools/tests/hitbox_fit_test.gd   # rounds through the neck and the outer edge of the arms hit; one 3 in clear of the arm misses
godot --headless --fixed-fps 60 -s tools/tests/enemy_grenade_test.gd # enemies run from a live grenade (out of sight or well clear), lob one where they last saw you, and not again soon (cooldowns)
godot --headless --fixed-fps 60 -s tools/tests/ragdoll_test.gd    # body + gear mass, flinch, FMJ vs JHP push, ragdolls settle, corpses take hits
godot --headless --fixed-fps 60 -s tools/tests/blood_test.gd      # wound bleed rates, arterial bleeds, clotting, bleeding out, blood decals
godot --headless --fixed-fps 60 -s tools/tests/surface_mark_test.gd # bullet holes are flat marks on the face they hit (entry and exit), no projected decals in the world
godot --headless --fixed-fps 60 -s tools/tests/wounded_test.gd    # limp, limp arm, clutching wounds, hunching, going down, shock
godot --headless --fixed-fps 60 -s tools/tests/knife_test.gd      # Ka-Bar: switching, stab/slash wounds, clothing, blade blood, spurts
godot --headless --fixed-fps 60 -s tools/tests/shoot_house_test.gd # house: rooms, doors, walls vs bullets, windows
godot --headless --fixed-fps 60 -s tools/tests/shotgun_test.gd     # 12 gauge loads, patterns, gel; the Mossberg: pellets, pump, 5+1, shell loading, last in first out, bead, left hand on the pump
godot --headless --fixed-fps 60 -s tools/tests/enemy_ai_test.gd   # navmesh, sight, hearing, doors, shooting, knife, cover, meds, death
godot --headless --fixed-fps 60 -s tools/tests/enemy_arms_test.gd # hostiles with every gun: the roll, loaded with spares, pose, bursts / pumps / bolts / pellets, reloads from their pockets, dropped lootable on death (ARMS=m4a1,m500 runs only those)
godot --headless --fixed-fps 60 -s tools/tests/weapon_mod_test.gd # guns as items, attachment tree, stats, models, light, suppressor + hearing, drops
godot --headless --fixed-fps 60 -s tools/tests/workbench_test.gd   # workbench vs field rules, 3 s field swaps on a mission, parts loot weights, long-gun loot, supply caches (same layout, same caches)
godot --headless --fixed-fps 60 -s tools/tests/m500_parts_test.gd  # Mossberg parts: 20 in barrel muzzle, heat shield, pistol-grip stock + hands, light forend rides the pump, side saddle fill / reload / save
godot --headless --fixed-fps 60 -s tools/tests/mp5_test.gd        # MP5A4: 9 mm loads from 8.86 in, 30-rd mag, SEMI/BURST/AUTO (burst = 3), its parts visible, muzzle + 13.4 in sight radius, reload, TP hold, save, loot
godot --headless --fixed-fps 60 -s tools/tests/long_range_test.gd # long range: steel at 200-1,000 yd, an aimed R700 hit swings the 200 yd plate (ring delayed by sound travel), a held-over shot reaches 1,000 yd, clear lines of fire
godot --headless --fixed-fps 60 -s tools/tests/r700_test.gd       # R700: .308 loads from 20 in, 4+1 box, no irons, 3.5-10x scope (zoom steps, mil-dot, eye relief), bolt cycle (case stays till you let go, hand to the knob, next round), loading + top-up to 4+1, last in fires first, save, loot
godot --headless --fixed-fps 60 -s tools/tests/ump45_test.gd      # UMP45: .45 from 7.9 in, 2.3 kg, SEMI/AUTO 600 rpm, folding stock, aperture/post aim at 1.5x, reload + charge, holo, foregrip hands, side light, can, save, loot, range
godot --headless --fixed-fps 60 -s tools/tests/m1911s_test.gd  # the three 1911s: one magazine family, their own grips and sights (and anyone else's), the Tactical's rail, the hands, sights in line, they fire
godot --headless --fixed-fps 60 -s tools/tests/basics_perks_test.gd  # Basics: a new character learns sprint, crosshair, ammo counter, stamina, body and head count (1 point each); old ones keep them
godot --headless --fixed-fps 60 -s tools/tests/glock18_test.gd  # Glock 18: 9mm, semi / auto ~1,150 rpm, the 17 / 19 / 33 magazines fit and show, notch/post at 1.5x, range, pawn shop, saves
godot --headless --fixed-fps 60 -s tools/tests/garand_test.gd  # M1 Garand: .30-06, 8 shots then the clip pings out and the bolt stays open, a clip in closes the bolt, a part-used clip pops out and you catch the round, aperture/post at 1.5x, loot, range, pawn shop, saves
godot --headless --fixed-fps 60 -s tools/tests/stg44_test.gd   # StG 44: 7.92 Kurz, AUTO 550 rpm, 30-round magazine, notch/post at 1.5x, loot, range, pawn shop, saves
godot --headless --fixed-fps 60 -s tools/tests/scar_test.gd    # FN SCAR-L: 5.56 semi / auto ~600 rpm, STANAGs, its flash hider, folding stock and irons (down under an optic), peep hidden on the sights
godot --headless --fixed-fps 60 -s tools/tests/saiga_test.gd   # Saiga-12K: 12 gauge semi, 8-round magazine, side-folding stock, notch/post at 1.5x both ways, loot, range, pawn shop, saves
godot --headless --fixed-fps 60 -s tools/tests/mp40_test.gd  # MP40: 9mm, 9.9 in, 4 kg, open bolt, AUTO 550 rpm, 32-round stick, underfolding stock, notch/post aim at 1.5x both ways, loot, range, pawn shop, saves
godot --headless --fixed-fps 60 -s tools/tests/thompson_test.gd  # Thompson: .45, 10.5 in, 4.7 kg, open bolt, SEMI/AUTO 700 rpm, 30/20-round sticks, peep/post aim at 1.5x, loot, range, pawn shop, saves
godot --headless --fixed-fps 60 -s tools/tests/ppsh_test.gd  # PPSh-41: 7.62 Tokarev (steel core vs IIIA), 10.6 in, 3.6 kg, open bolt, SEMI/AUTO 1,000 rpm, drum and box (each shows), notch/post at 1.5x, loot, range, pawn shop, saves
godot --headless --fixed-fps 60 -s tools/tests/fal_test.gd  # FN FAL: 7.62 NATO from 21 in, 4.25 kg, semi / auto ~650 rpm, its own 20-round magazines, flash hider on / off, aperture + post at 1.5x
godot --headless --fixed-fps 60 -s tools/tests/m14_test.gd  # M14: 7.62 NATO (.308 loads) from 22 in, 4.1 kg, SEMI/AUTO 700 rpm, 20/10-round magazines, peep/post aim at 1.5x, loot, range, pawn shop, saves
godot --headless --fixed-fps 60 -s tools/tests/aug_test.gd  # AUG A1: 5.56, 20 in, 3.6 kg, SEMI/AUTO 680 rpm, 30/42-round mags, built-in 1.5x scope (ring, 70 mm eye relief, bench-only), loot, range, pawn shop, saves
godot --headless --fixed-fps 60 -s tools/tests/k98_test.gd     # Kar98k: the Mauser loads, 5 + 1, the bolt (a quarter turn), stripper clip into an empty box, a round at a time otherwise, notch and post at 1.5x, loot, range, pawn shop, saves
godot --headless --fixed-fps 60 -s tools/tests/m1897_test.gd   # Winchester 1897: trench and riot, 5 + 1, pump on release (hammer falls, cocks), slam fire held to the end of the tube, loading, bead aim at 1.5x, loot, range, factions, saves
godot --headless --fixed-fps 60 -s tools/tests/marlin_test.gd  # Marlin 1894: .357 lever action, 9 + 1, lever cycle (bolt, hammer, brass, hand), loading gate, .38 fits, buckhorn/bead aim at 1.5x, loot, range, pawn shop, saves
godot --headless --fixed-fps 60 -s tools/tests/skills_test.gd  # stats: levels 0-50, +30% at the top, training, saving; stamina meter (sprint, winded, refill); agility speed, strength load, marksmanship spread; Character page
godot --headless --fixed-fps 60 -s tools/tests/perks_test.gd     # XP curve, perk costs and tiers, saving, what each tier 1 perk changes, the perk screen
godot --headless --fixed-fps 60 -s tools/tests/perk_guns_test.gd   # Marksman and Breacher past tier 1, the gun quirks (real shots, charges, grenades)
godot --headless --fixed-fps 60 -s tools/tests/perk_moves_test.gd  # Ghost and Scrapper past tier 1, enemies finding bodies
godot --headless --fixed-fps 60 -s tools/tests/perk_body_test.gd   # Survivor past tier 1, the other quirks, inventory perks, quirk and Ironman rules
godot --headless --fixed-fps 60 -s tools/tests/perk_jobs_test.gd   # Scavenger past tier 1, Fuse Box, Blood Bank, Ironman perks, through whole missions
godot --headless --fixed-fps 60 -s tools/tests/perk_more_test.gd   # the 51 newer perks (Enforcer, Tactician, Gunslinger, four quirks, two Ironman), each tried in a yard: 121 checks
godot --headless --fixed-fps 60 -s tools/tests/perk_third_test.gd  # the third batch of 51 (Gunner, Duelist, Undertaker, four quirks, two Ironman): in a yard, a real 3v3 and a real Zombies run: 86 checks
godot --headless --fixed-fps 60 -s tools/tests/faction_test.gd    # factions: 69 pieces of gear, everyone in uniform with one of the faction's guns and spares, ninjas suppressed, plates in their own armour, leaders, football teams and numbers, gold-plated guns, a house of each (same places), the mission board
godot --headless --fixed-fps 60 -s tools/tests/enemy_rank_test.gd  # enemy ranks: the mix, stats per rank, one leader per level (gun, III+/IV plates), aim/speed/melee/stamina by rank, rank on the searched body
godot --headless --fixed-fps 60 -s tools/tests/model_viewer_test.gd  # model viewer: every gun, part and magazine loads; sight view at the aiming eye (1.5x); action opens; hands; back to the menu
godot --headless --fixed-fps 60 -s tools/tests/benelli_test.gd     # Benelli M4: 3.82 kg / 18.5 in / 7+1, one pull one shot, the bolt cycles by itself (forend and left hand still), 8 shots, shell loading, ghost ring + post at 1.5x, holo on the rail, save, loot, range, pawn shop
godot --headless --fixed-fps 60 -s tools/tests/m16a2_test.gd      # M16A2: 20 in / 39.63 in / 19.75 in sight radius, M855 ~3,100 fps, SEMI/BURST (3 per pull, no auto) + selector, M4 mags and muzzle devices, aperture/post at 1.5x, reload, can, save, loot, range, pawn shop
godot --headless --fixed-fps 60 -s tools/tests/akm_test.gd        # AKM: five 7.62x39 loads (speeds, yaw, subsonic US), 3.1 kg, SEMI/AUTO 600 rpm + safety lever, 378 mm sight radius 48.5 mm over the bore, notch/post aim at 1.5x, reload + charge, side mount + optic, can, save, loot, range
godot --headless --fixed-fps 60 -s tools/tests/fun_guns_test.gd   # the eleven newer guns (Desert Eagle, Model 29, Uzi, TEC-9, MP7, Vector, P90, FAMAS, M60, SPAS-12, sawed-off): data, models, sights, firing, break action, pump/semi, bursts, belt, stocks, hostiles, loot: 72 checks
godot --headless --fixed-fps 60 -s tools/tests/python_test.gd     # Colt Python: .357/.38, DA cylinder turn, fired cases stay, click, speedloader + loose reload, sights line up, save
godot --headless --fixed-fps 60 -s tools/tests/m9_test.gd         # Beretta M9: holster gun, ~950 g, 15+1, 20-rounder (fits, shows longer), ~158 mm sight radius, slide lock, three-dot aim at 1.5x, save
godot --headless --fixed-fps 60 -s tools/tests/glock30_test.gd    # Glock 30: holster gun, 675 g, 10+1, G21 13-rounder (fits, shows longer), 150 mm sight radius, slide lock, notch/post aim at 1.5x, threaded barrel + can, optic plate + pistol dot (only there), rail light, save
godot --headless --fixed-fps 60 -s tools/tests/mac10_test.gd      # MAC-10: holster gun, 30-rd mag, SEMI/AUTO ~1,090 rpm, open bolt (back cocked, forward empty), folding stock (recoil, size, aim pose, model, save, inventory Y), peep/post aim, can/strap/rail parts, loot
godot --headless --fixed-fps 60 -s tools/tests/mp5_parts_test.gd  # MP5 parts: A3 stock (3x2), light handguard beam, claw mount + optics (irons under it), 3-lug can (muzzle, flash, loudness, subsonic sound), save, loot
godot --headless --fixed-fps 60 -s tools/tests/m4_parts_test.gd   # M4 handguards (light slot or not), muzzle devices (flash position, recoil, loudness, suppressor), stock parts hidden when off
godot --headless --fixed-fps 60 -s tools/tests/profiles_test.gd   # characters: create (kit, looks, Ironman), save file round trip, player built from the save, saving, delete, menu list + creator
godot --headless --fixed-fps 60 -s tools/tests/stash_house_test.gd # stash house: stash from the save, stash saved, laptop screen, stairs up and down, range, forest, furniture (merged, no overlaps, everything can be walked up to)
godot --headless --fixed-fps 60 -s tools/tests/vehicles_test.gd   # parked cars: models, collision against what's drawn, how often each kind and colour turns up, cars in garages, a table in every dining room
godot --headless --fixed-fps 60 -s tools/tests/house_furniture_test.gd # the houses' modelled furniture: every kind of piece has a look, 8 houses laid out exactly as without it, triangle budget
godot --headless --fixed-fps 60 -s tools/tests/duel_test.gd        # duels: the laptop's second tab, three difficulties and prizes, one opponent at the right rank, how he plays it (hunts, cover, holds, patches up, no running), win and loss: 44 checks
godot --headless --fixed-fps 60 -s tools/tests/duel_team_test.gd   # 2v2 and 3v3: hiring, upgrades, who is on whose side, orders, who lives and dies, and a 3v3 that plays itself out: 38 checks
godot --headless --fixed-fps 60 -s tools/tests/duel_hunt_test.gd   # a duel's opponent keeps moving on layouts where he used to jam, and finds and shoots at a player who stands still
godot --headless --fixed-fps 60 -s tools/tests/bonus_test.gd       # bonus objectives: on every job and the laptop, easy/hard/brutal odds and pay, HUD line, each rule lost the moment it breaks, kills by what hit last, paid when done, nothing lost when missed
godot --headless --fixed-fps 60 -s tools/tests/bonus_more_test.gd  # the 27 newer bonuses in a real house: what loses each on the spot, and what each makes of your kills
godot --headless --fixed-fps 60 -s tools/tests/bonus_third_test.gd # the third batch of 27 bonuses in real houses, each tried missed and done: 46 checks
godot --headless --fixed-fps 60 -s tools/tests/missions_test.gd    # missions end to end: laptop job, offered layout, no mid-mission saves, extract (loot + pay), death, Ironman death, MIA
godot --headless --fixed-fps 60 -s tools/tests/optics_test.gd     # M4 flat-top: carry handle vs optic + BUIS, eye on each sight, reticle glass, 4x zoom + overlay, picture-in-picture
godot --headless --fixed-fps 60 -s tools/tests/rifle_556_test.gd  # M4 + 5.56: barrel velocity, fragmentation, icepick, walls, steel, tracers, auto, selector, sights, reload
godot --headless --fixed-fps 60 -s tools/tests/anatomy_test.gd    # organs/bones: wound paths, heart, brain, femur, spine, lungs, liver, dummies, x-ray
godot --headless --fixed-fps 60 -s tools/tests/hit_cam_test.gd    # hit camera: only your hits open it, path and organs drawn in, it closes after a few seconds
godot --headless --fixed-fps 60 -s tools/tests/clothing_test.gd   # clothing: 57 new pieces and 7 backpacks (model, texture, icon, size), patterns + rest-pose vertex colours, everything goes on a person, outfit variety by style, level rng draws unchanged, patterns saved
godot --headless --fixed-fps 60 -s tools/tests/nvg_test.gd        # night vision helmets: models down and up, prices, armour, flipping them (hold D-pad up, a tap is still meds), the view and the brightening, a helmet stopping 9 mm (not the face, not a rifle), hostiles and the pawn shop
godot --headless --fixed-fps 60 -s tools/tests/night_test.gd      # night missions: 3 in 10 jobs, 25% more pay, the board line, moon and night sky, most rooms dark (fixtures too), moonlight for the AI, more goggles, daylight again after
godot --headless --fixed-fps 60 -s tools/tests/clothes_fit_test.gd   # clothes hang instead of hugging: tucked shirts inside the pants, pants inside the belt, belt under jackets, battle belt over them (rays against the real triangles), jackets hang from the chest, pant legs fall straight
godot --headless --fixed-fps 60 -s tools/tests/armor_test.gd      # armour: carriers + plate-only pockets, four levels vs each threat, fast rounds through steel, worn plates failing, blunt trauma, spall, wear saved, real shots on the plate-test row (front, back, side), armoured enemies
godot --headless --fixed-fps 60 -s tools/tests/hit_log_test.gd    # hit log: your hits logged (camera on or off), pause button, newest first, replays held up, B back
godot --headless --fixed-fps 60 -s tools/tests/touch_test.gd      # on-screen controller: stick, look, fire, aim toggle, buttons, hides for a gamepad
godot --headless --fixed-fps 60 -s tools/tests/texture_rule_test.gd # the texture rule: every tagged file is 36 px per foot; every map is built and every world-tiled texture on it measured
godot --headless --fixed-fps 60 -s tools/tests/gun_finish_test.gd # gun finishes: every gun, magazine and part wears the shared wood, steel and polymer textures with its class's roughness and metal
godot --headless --fixed-fps 60 -s tools/tests/texture_pool_test.gd # uploaded textures: folders, size tags, normal maps, per-map pools, used in a house
godot --headless --fixed-fps 60 -s tools/tests/pad_menu_test.gd  # menus on a gamepad: D-pad/stick move (wrapping), A press, B back, pause menu buttons
godot --headless --fixed-fps 60 -s tools/tests/cover_test.gd      # snap to cover: duck, peek over / round, slide, leave, window sills, the AI's view
godot --headless --fixed-fps 60 -s tools/tests/settings_test.gd   # 1.5x ADS zoom, aim sensitivity, crouch toggle/hold, no free lean, saved settings
godot --headless --fixed-fps 60 -s tools/tests/glass_test.gd     # panes: 6-12 pieces, 2-4 holes, breaks, pieces fall, some stay, range panel comes back
godot --headless --fixed-fps 60 -s tools/tests/house_gen_test.gd  # generated houses: 12 seeds walkable from the street, both plans, same seed = same house, climb the stairs
godot --headless --fixed-fps 60 -s tools/tests/gait_test.gd       # walk, jog, crouch-walk, back up, side-step: planted feet don't skate, feet settle when you stop
godot --headless --fixed-fps 60 -s tools/tests/stairs_down_test.gd # stairs: no stair ramp stands over the floor at its head (school, theater, bank, hospital), and the player walks down both flights of a school stair and a theater's booth stair
godot --headless --fixed-fps 60 -s tools/tests/pose_test.gd       # every gun at ease, ready, aimed, on a knee and at a run: hands on it, stock in the shoulder, not in their face; stepping round, reloads, throws, knife lunges
godot --headless --fixed-fps 60 -s tools/tests/perf_report.gd     # per level: build time, nodes/meshes/tris/lights, frame cost, AI and animation share (add a renderer for draw calls; PERF_ONLY="school" to pick levels)
godot --headless --fixed-fps 60 -s tools/tests/perf_settings_test.gd # 30 fps cap, render scale, lighting High/Low: light fade distance, detail draw distance, sun cascades, door knobs
godot --headless --fixed-fps 60 -s tools/tests/optimization_test.gd # fixtures drawn in groups (shooting one still works), only people cast sun shadows and indoors is off the sun's layer, low-poly knobs/domes, pose LOD, enemies don't re-plan paths every frame
godot --headless --fixed-fps 60 -s tools/tests/doorway_test.gd    # 6 schools, 6 houses, 4 banks: no furniture in any doorway, a body-sized box sweeps into every one
godot --headless --fixed-fps 60 -s tools/tests/bank_gen_test.gd    # 12 banks: storeys, both styles, teller line, vault, drive-up, every room reachable, 5-14 occupants, same seed same bank, portico steps and stairs climb
godot --headless --fixed-fps 60 -s tools/tests/roof_access_test.gd # every school: outside ladder, roof room + hatch, AI paths, you climb up and down, an enemy climbs
```

## Bodies and hit reactions

Physics runs on Jolt. Every person weighs 78 kg × height³ (about 143–205 lb) plus what they wear and carry, spread over 14 ragdoll bodies by real body-segment shares (head 8%, trunk 50%, thigh 10% ...). A vest or loaded backpack makes the chest heavier, boots the feet, and so on.

A hit pushes with the momentum the bullet lost plus 0.02 kg·m/s per joule it left behind. Alive, the struck part flinches by its own mass (an arm jerks more than a chest) and the person staggers by their total mass. Dead, they go limp and the push goes into the part that was hit; corpses keep their hitboxes, so you can still shoot them around.

## Blood and bleeding

Every bullet that hits a person opens a wound with a bleed rate in ml/s. The rate depends on the wound channel (an expanded hollow point bleeds about 2x ball), how long the channel is, the area hit (chest and belly bleed most) and whether it went through (two holes). Some hits open a major vessel, more often with bigger wound channels: an arterial bleed of 10–35 ml/s that doesn't clot. Light bleeds clot over a few minutes. People carry 70 ml of blood per kg; at 20% lost they start to sag, and at 40% lost they collapse and die.

What you see: entry and exit holes and a stain that spreads on clothes as the wound bleeds (both follow the body and the ragdoll), mist at the entry, spray and a splatter on the wall behind exit wounds, drips that pool where someone stands or lies (sized by volume, about 2 mm deep), and puddles that darken as they dry. The debug hit list (D-pad down) shows each wound's bleed rate. `DamageModel.treat()` is ready for bandages, tourniquets and IFAKs once enemies can shoot back.

## Organs and bones

Everyone - you, enemies, the range civilians and the target dummies - has organs, major vessels, bones and joints inside (people have feet now too: a hitbox on each foot) (`scripts/combat/anatomy.gd`), laid out in the rig's rest pose and carried by the hitboxes. Every bullet and stab traces its actual path through them; a bullet that stops short spares what's beyond it.

| Hit | What happens |
| --- | --- |
| Brain, brainstem | Dead on the spot |
| Spinal cord | Neck: everything paralysed and breathing stops (~20 s). Chest or lower back: legs paralysed, they collapse |
| Heart | Torrential bleeding; the heart stops in 8-14 s (they can keep shooting until then) |
| Aorta, vena cava, subclavian, iliac | Arterial bleed inside the chest/belly - no tourniquet or packing reaches it |
| Carotids, brachial, femoral | Arterial bleed an IFAK can stop |
| Lungs | Bleeding into the chest, short of breath: slower, shakier, no sprinting. Both lungs: barely breathing |
| Liver, spleen, kidneys, intestines | Internal bleeding no dressing stops |
| Femur, tibia, pelvis | Leg won't hold them: down, crawling at best |
| Knee, ankle (shattered joint) | Leg won't hold them, and the pain never settles (worse than a clean break) |
| Behind the knee | Popliteal artery: arterial bleed an IFAK can stop |
| Foot bones | A bad limp and no running, but still walking (both feet: shuffling) |
| Humerus, forearm bones | The arm hangs useless (aim falls apart; both arms out = can't fight) |
| Elbow (shattered joint) | The arm is useless, with lasting agony |
| Skull | Extra protection over the brain |

Bones are ~2.5-3x denser than tissue, so a bullet that crosses one loses more penetration. Head hits that miss the brain and brainstem (jaw, face, neck) no longer kill outright - the bleeding might. Arterial bleeds come only from vessels actually on the wound path (no more dice roll). The HUD lists what you've taken ("Left lung", "Broken right femur", "BLEEDING INSIDE", "Short of breath"), the hit readout and the dummies name the organs hit, and the debug view (hold D-pad down) shows everyone's anatomy x-ray style.

## Acting wounded

Shot but alive, people show it (CharacterModel `hurt`/`pain`/`shock`/`kneel`/`sit`/`clutch`, driven by Npc from its DamageModel):
- **Leg:** weight shifts onto the good leg, the hurt foot rests on its toes, and they limp. A leg at 70% damage puts them on one knee. Both legs hurt, or one leg gone, puts them on the ground, propped up on a hand.
- **Arm:** the arm hangs limp and the other hand holds the wound.
- **Torso:** they hunch over with a hand pressed on the wound and curl toward it.
- **Pain:** spikes with each hit, then settles: fast breathing and trembling.
- **Blood loss (shock):** skin goes pale and the head droops. They sink to a knee, then to the floor, before bleeding out.
- `DamageModel.mobility()` and `steadiness()` give move-speed and aim penalties for the AI (and the player later).

## Ka-Bar and blade wounds

Y swaps between the 1911 and a USMC Ka-Bar (tools/blender/kabar_build.py: 7 in clip-point blade, 1.5 in wide, stacked leather handle; 1 lb with the sheath). With the knife out, R2 slashes (alternating forehand and backhand) and L2 + R2 stabs. Each attack has a wind-up, a short live window and a recovery. While the blade moves, rays sweep its arc (`Melee`).

- **Stab:** a 60 J thrust drives the blade up to its full 7 in. Clothing soaks some of it up (`Melee.CUT_RESIST`: T-shirt 2 J, jacket 8 J, vest 6 J). Ribs can deflect the point and the skull stops it. Damage and the chance of hitting a vessel or organ grow with depth: a full-depth chest stab does about 36 HP and opens a vessel close to half the time.
- **Slash:** about 3/4 in deep in bare skin along a 3½–7½ in cut, but only a scratch through a jacket. It does little damage (10–14 HP) but bleeds freely and is slow to clot. It's worst across the throat, forearms and wrists.
- **Blood:** a stab leaves a slit and gushes as the blade comes out. A slash leaves a long cut and throws blood off along the swing onto walls and the floor. Arterial bleeds (gunshot or blade) spurt with the heartbeat. The blade gets bloodier with each hit.

## Generated levels (map types)

Main menu > Test levels > "Random mission" picks a map type for the level; "Suburban house", "School", "Bank", "Movie theater", "Mall", "Hospital", "Hotel" and "Department store" go straight to one (test kit, nothing saved). Each map type is a `MissionLevel` scene that builds a fresh layout every time it loads. Restarting from the pause menu builds a new one too. The registry is `scripts/levels/map_types.gd`. Suburban house, school, bank, movie theater, mall, hospital, hotel and department store are ready. Capitol building, car shop, museum and airplane are listed as coming soon. The generators sit on `PlanLevel` (`scripts/levels/gen/plan_level.gd`): rooms as rectangles, doors where two rooms share an edge, walls, rails, and furniture placed on a walkability grid.

### Parked cars (`scripts/levels/vehicles.gd`)
The cars in every lot, drive-up lane and garage, in the same angular style as the pickup you drive.
- **Seven 1990s bodies, no brands:** sedan, hatchback, wagon, wagon with wood panels, minivan, SUV and a small pickup, in 11 faded colours. `ODDS` says how often each turns up. Which one stands where depends on the spot, so a seed always has the same cars.
- **To park one:** put a `Node3D` where it should stand (nose toward +Z) and call `Vehicles.park(node)`, or name a kind and a colour. `LevelKit.batch_meshes()` draws them.
- **Collision** follows the body: a sloping bonnet and windscreen, a pickup bed you can get into. Bullets stop within about 6 cm of what's drawn.
- **Cost:** about 2,000 triangles each, 600 past 34 m. A kind is one draw call per 24 m of lot, however many are parked there. One shader does them all (`shaders/vehicle.gdshader`): the paint is a colour per car.
- **The AI's walking map** sees each car as one plain box (`plain_for_nav()`). Their real shapes cut the ground into so many pieces that path searches in the biggest theater gave up.
- **The models** come from `tools/blender/vehicles_build.py`, where a car is a table of measurements (`CARS`). It also writes the collision shapes, `scripts/levels/vehicle_shapes.gd`.

### Suburban house (`scripts/levels/gen/suburban_house.gd`)

- **Two kinds of plan to start with:**
  - **Ranch:** one storey, 54-70 ft wide. A public wing (foyer, living, kitchen, dining, family) and a hallway to the private wing (2-3 bedrooms, hall bath, sometimes laundry or an office, and a master suite with its own bath and walk-in closet).
  - **Colonial:** two storeys, 35-44 ft wide. A two-storey foyer with a straight 14-step stair (7.7 in rise, 10 in tread) and a railing round the open landing. Downstairs: living room, dining room or office, kitchen, family room, powder room and maybe a laundry. Upstairs: bedrooms, hall bath and the master suite.
  - Either plan can have an attached two-car garage with a door into the house, and either can be mirrored.
- **Three more plans (`SuburbanHouse.plan_type`, own dice, each house on the street its own):** about 4 houses in 10 are a ranch or a colonial. The rest are split evenly:
  - **Bungalow:** one storey, narrow and deep. A porch across the front, the door straight into the living room, then the dining room and kitchen in a line behind it. Bedrooms and the bath are off a short hall down the other side. No garage.
  - **Split-bedroom ranch:** one storey, 55-65 ft wide. The living room and kitchen are in the middle, open to each other. The master suite and an office are off one side, the other bedrooms and their bath off the other. Usually a garage.
  - **Farmhouse:** two storeys, narrow and deep, a steep gable over the front and a porch. The stair goes up one wall of a tall foyer. Living room, dining room and a kitchen the width of the house behind one another. Three bedrooms off a landing that looks down into the foyer. Sometimes a garage.
- **Additions (`SuburbanHouse.annexes`, own dice):** 6 houses in 10 get a one-storey addition that changes the outline:
  - **Ranch:** its front room pushed out toward the street (an L with a front gable), or a family room built on out the back.
  - **Colonial:** a family room out the back, or a den or family room off the end away from the garage.
  - **Inside:** the addition opens onto the room it's built off (a den gets a door) and is furnished like any room of its kind.
  - **Roof:** its own gable, the ridge running out from the house: a cross gable under the ranch's roof, or up against the colonial's wall.
  - **Walls:** outside walls are now worked out from the wall that's actually exposed, not the footprint's edges, so corners close inside and out. Windows, the back slider, shutters, hedges and the deck follow the real walls.
  - **Yard:** the deck keeps off an addition out the back, and the fences, trees and side yards allow for it.
- **What changes every time:** the plan, room sizes, which rooms there are, where every door and window goes, which doors are open, paint, carpet and siding colours, shutters, the front door colour, roof pitch, yard, trees, neighbours and every piece of furniture. The occupants change too: 4-6 in a one-storey house and 5-7 in a two-storey one. One always covers the front door, and a two-storey house always has at least two upstairs.
- **Furniture (`scripts/levels/gen/furniture.gd`):**
  - Living and family rooms: sofas and loveseats, recliners, a coffee table and rug, end tables, a TV stand or entertainment centre, a brick fireplace, an upright piano, bookshelves, plants, floor lamps and ceiling fans.
  - Kitchen: counters with uppers and a sink under the window, fridge, stove, an island or a table.
  - Dining room: always a table and chairs (a smaller set if the doorways leave little floor), hutch, sideboard.
  - Bedrooms: twin, full, queen or king beds, a crib, nightstands, dressers (mirror or TV on top), built-in closets, desks with beige PCs, toy chests, beanbags and posters.
  - Master suite: armoire and gun safe.
  - Baths: tub or shower, toilet, vanity.
  - Laundry: washer and dryer, utility sink, water heater, shelving.
  - Office: desk, filing cabinet, bookshelves, safe.
  - Foyer: coat rack and bench.
  - Garage: 0-2 cars nosed up to the garage door (which never opens), workbench, tool chest, shelving, mower, freezer and boxes.
  - Every piece has a real size and the right ballistic material.
- **Rooms put to other uses** (`SuburbanHouse.USES`, own dice; each room's `use`):
  - Bedrooms: a kid's room, a teenager's (gaming desk with two screens, guitar and amp, posters), an adult's, or two kids sharing bunk beds. The smallest bedroom in a house with two or more is the spare room: a bedroom, a nursery (crib, changing table, rocking chair), a guest room (luggage), a home gym (treadmill, weight bench, dumbbells, punching bag), a craft room (sewing table, dress form), a music room (drum kit, amps, a piano), a library (shelves, an armchair and lamp) or a junk room (boxes everywhere).
  - Family room: a family room, a game room (pool table, arcade cabinets, foosball, a dartboard), a home theater (a big flat screen, sofa and recliners) or a playroom (play kitchen, play tent, toy chests).
  - Office: an office, a gaming den or a library.
  - Garage: a garage, a workshop (table saw, a second bench), a gym (squat rack), a band space (drum kit, amps, an old sofa) or a hoarder's; a garage with a hobby parks one car at most.
  - Small touches: a shoe rack and a console table with a mirror in the foyer or hall, an ironing board, drying rack and hamper in the laundry, a hamper in the baths, an armchair or an aquarium in the living room.
  - The new pieces are in `scripts/levels/gen/house_extras.gd` (plain modelled boxes, like the mall's).
- **What it looks like (`house_furniture.gd`, `house_kit.gd`):** `furniture.gd` still decides which pieces go where, how big they are and what stops a bullet, with plain boxes. `HouseFurniture.dress()` then takes the boxes' pictures off and hangs modelled pieces on them, stretched to fit. A seed gives the same rooms with or without it.
  - 115 pieces (`assets/furniture/house/house_furniture.glb`, about 222k triangles), built by `tools/blender/house_furniture_build.py` with the cabin's shape kit. The size of each is in `house_pieces.gd`, written by the build.
  - Each house picks its own woods, upholstery (one suite a room), bedding, cabinets (wood or painted), brick, shower curtain, and style of sofa, table, chair, lamp and bed frame. It follows what the plain catalogue picked, uploaded woods and fabrics included. The materials named `wood1`, `wood2`, `cab`, `fab`, `fab2`, `sheet`, `appl`, `brick`, `col` and `rug` in the glb are the ones a house fills in.
  - It rolls its own dice, never the generator's. A model is drawn in to the plain piece's box if it would stick out of it, so doorways stay clear.
  - Three pieces have their own colliders, to match their shape: the fireplace (open firebox), the tool chest and the worktops.
  - Pictures aren't hung behind tall furniture, and mirrors aren't hung over windows. Mirrors show a made-up plain room (`shaders/soft_mirror.gdshader`).
  - About half the lamps are on and can be shot out. They don't light the room: its ceiling light does.
  - To add a kind of piece: a builder in `furniture.gd`, a model in the build script, and a `_name()` in `house_furniture.gd`. Without the last it shows as plain boxes.
- **How it fits together:**
  - The plan is a set of rectangles that tile the footprint. Walls go wherever two rooms meet, with the doors or openings the plan asks for, so every room can be reached from the front door.
  - Furniture stands against walls or in the middle of a room. It stays clear of door swings and windows (tall pieces don't block windows), and a piece is left out if it would cut a room off from one of its doors. This is checked on a 6 in walkability grid.
  - The stairs are solid treads with an invisible ramp along the nosings, so you and the AI's navmesh both treat them as a slope.
- **Neighbours:** the houses either side are generated the same way (any of the five plans, furnished, lit, doors that open), 10-13 m away across side yards, each with its own yard. They're empty: the occupants are only in the mission house.
- **Your own textures:** image files dropped into `assets/textures/` join the pools the generator picks walls, floors, ceilings, siding, roofs, ground, fences, furniture wood/fabric and countertops from. `common/` is used by every map type and `<map type>/` by just that one. The folder list and naming rules (`@4ft` size tags, `_normal` maps) are in `assets/textures/README.md`; the code is `scripts/levels/texture_pool.gd`. `assets/textures/suburban_house/` ships with 61 original textures (wallpapers, paneling, beadboard, carpets, hardwood, tile, vinyl, siding, brick, shakes, shingles, lawn, concrete, asphalt, fences, veneers, fabrics, countertops) made by `tools/textures/make_textures.py`, most with normal maps.
- **The third texture pack (`tools/textures/make_more_textures.py`, 166 textures):** one set of builders (sheet vinyl, terrazzo, tile grids, planks, parquet, herringbone, marble, carpets, wallcoverings, paneling, slats, stone, brick, siding, shingles, ceilings, stucco, laminate, steel plate, drapes, velvet) and a table per pool. The names carry the words each map picks by, so they turn up without more code:
  - **Hospital (28, its first own pool; it used to borrow the school's and the bank's):** speckled sheet vinyl in four colours, terrazzo with zinc strips, porcelain, quartz epoxy, plank vinyl, fine and washable ceiling tile, seafoam, white and blue-banded ceramic for surgery, linen wallcovering in four colours (halls and some rooms), a maple slat, ledge-stone or birch panel feature wall in the lobby, tan and cream brick, EIFS.
  - **Bank (21):** verde and rosso marble checkers, gold-veined carrara, four woven carpets (trellis, pin dot, fleur, ogee), raised mahogany, golden oak and cherry paneling, two more travertines, plaster and oak coffers, granite, deep-rusticated limestone and white marble outside, slate porcelain, riveted steel plate on the vault's walls.
  - **Theater (25):** arcade planets, starbursts, gold confetti, an emerald lattice and navy diamonds underfoot, two plain auditorium carpets, deco fans, emerald and gold velvet, walnut slats, mahogany panels, three more acoustic fabrics, two drapes, black and oxblood coffers, a deep-blue starfield, plum terrazzo, a boomerang counter.
  - **Mall (34):** rose and green granite, a nero checker, crema marble, noce travertine, four porcelains, two terrazzos, dark herringbone, honey parquet, driftwood plank, two carpet tiles, sage, blush and sky plaster, sandstone and slate ledge, ash and ebony slats, charcoal painted brick, three wallpapers, green mosaic, black subway tile, tegular and linear ceilings, two EIFS.
  - **School (21):** five more VCT patterns, maroon and navy terrazzo, three bricks, orange and sky glazed tile, a green mosaic, blue subway tile, charcoal quarry tile, green ceramic, two carpets, a smooth ceiling tile, split-face and ground-face block.
  - **House (37):** five wallpapers, four paints, oak wainscot, four carpets, wide pine, walnut and parquet floors, two vinyls, terracotta and slate-blue tile, three lap sidings, board and batten, painted and brown brick, architectural and three-tab shingles in four colours, three counters, a swirl ceiling, two fences.
- **Gun finishes: one set for every gun.** Each gun was built with its own flat colours (wood anywhere from cream to orange, steel with whatever shine its script gave it) and only the 1911s had finish textures. Now every gun, magazine and part takes its look from one list, `tools/weapons/apply_finishes.py`:
  - **22 finish classes** by material name: walnut, birch, AK laminate, bakelite, blued, black oxide, parkerized, gunmetal, worn, bright, stainless and polished steel, anodized, polymer, rubber, FDE, brass, copper. A class sets the colour, roughness and metal, so the Garand's walnut is the Kar98k's walnut and every parkerized part is the same grey-green.
  - **Six shared textures** in `assets/weapons/finish/` (made by `tools/weapons/make_finishes.py`): wood grain, worn bluing, matte steel, brushed steel, polymer stipple and bakelite, with normal maps for wood, matte steel and polymer. They are pale detail maps; the class colour tints them. They are mapped by box projection in the gun's own space, grain and brush marks along the barrel, so every gun has the same detail per inch. The files are linked from each `.glb`, not copied into it.
  - Left alone: anything with its own colour texture (the 1911s' finishes and roll marks, the STANAG body, the MP5 drum), paint dots, glass, and the grenades and charges. Grip texture and checkering maps (Glock, M9, Python) stay and take the class colour.
  - **After rebuilding a gun** with its Blender script, run `python3 tools/weapons/apply_finishes.py` again (it works on the `.glb` directly, no Blender; running it twice changes nothing) and re-render its icon. `--check` fails if any gun is out of date, and `gun_finish_test.gd` checks every material in the game.
- **The six plainest guns, touched up.** The M14, Marlin, Thompson, MP5, Benelli M4 and R700 were the simplest models (1,600 to 2,600 triangles, slab-sided wood). Their build scripts now use `tools/blender/detail_kit.py`:
  - `round_prism()` replaces the slab-sided stocks, forends, grips and butt plates: the side outline from the photo stays exactly as it was and only the long edges are pulled in, three flat facets round each (angular, not a box). Ends that meet a butt plate or steel stay square. Lengths, heights, sight lines and every `*_dims.json` are unchanged.
  - Small parts that were missing: the M14's front band, flash suppressor slots, bayonet lug, clip guide, bolt stop, safety and magazine catch; the Marlin's filler screws and tube plug; the Thompson's safety, selector and magazine catch levers, frame pins, stock bolt and front sight band; the MP5's side ribs, cocking slot, push pins, paddle and button magazine releases and sling loop; the Benelli's bolt release, drop lever and trigger group pins; the R700's recoil lug, floorplate latch, action screws and bipod stud.
  - They come to 2,300 to 2,850 triangles each. Rear and front sights were not touched.
- **The other 24 guns, checked.** Every gun was rendered from two angles and measured against the real one's length (all within a few percent; the differences are barrel and stock variants). Most were already rounded: the Garand, Kar98k, StG 44, PPSh, Saiga, SCAR, FAL, M500 and M1897 stocks are lofted. Three still had slab sides and got `round_prism()`:
  - **AKM:** the stock, butt plate and pistol grip.
  - **M16A2:** the fixed stock, rounded over the top like the real moulding, and now polymer like the M4's stock (it was the receiver's anodized finish).
  - **Colt Python:** the walnut grips.
  - `inset_outline` now blends each corner's move with its neighbours, so a closely traced outline (the Python's grips) doesn't throw spikes.
- **The texture rule: 36 pixels per foot.** Every tiled texture on a building has the same detail, on every map (it was 68 at first; 36 is about a quarter of that texture memory again):
  - **Files** in `assets/textures/` are sized by `tools/textures/set_density.py` from the repeat in their name (`@2ft` is 72 px). To try another density, run it with the number (`set_density.py 48`, then `--untagged` for the cabin's and houses' own) and change `LevelKit.PX_PER_FT` and the test's constant to match.
  - **Textures drawn in code** (`LevelKit.textured` with `img_noise`, `img_boards`, `img_checker`, `img_brick`, `img_floral`, the school's block and ceiling tile, the hospital's panels, the bank's deposit boxes, the range's checker) are drawn at the rule's size for their repeat (`LevelKit.rule_px`). They used to be 16 to 64 px whatever they covered, so 2 to 50 px a foot. They're drawn with whole-image operations (a noise canvas with the pattern's colours filled over it), so a level's dozen cost a few milliseconds.
  - **The cabin's surfaces** repeat at what their file's size says, whatever the piece asked for.
  - **The range's field** is mown grass now: its 16 ft checker would have needed a texture over 1,000 px across.
  - `tools/tests/texture_rule_test.gd` checks every file, then builds every map and measures every world-tiled texture on it.
- **Start:** you start outside where none of the occupants can see you: the spot along the street (either side) or in a side yard nearest the front walk with no line of sight from any of them (through glass counts; walls and closed doors block). The 1995 shoot house does the same.
- **Seeds:** the layout seed is shown on the sign by the sidewalk. Setting `layout_seed` before the level loads rebuilds that exact house (`0` means a new one).

### School (`scripts/levels/gen/school_map.gd`)

- **Size:** 1 to 3 storeys and 5 to 30 rooms in the main block, picked fresh every load (wings add more, up to about 50 in all). Most schools are two or three storeys (about 12% one, 45% two, 43% three). Bigger schools get more of the special rooms.
- **Plan:** a double-loaded corridor (10 ft wide, metal lockers down both walls) on every floor, with a row of rooms on each side.
  - **Ground floor front:** the lobby with glass double doors and a canopy, the main office, the principal's office (through the main office), the nurse and the counselor.
  - **Two-storey lobby:** in most schools with more than one storey (about 6 in 10), the lobby is two storeys tall. It has a wall of glass up the front, a school banner and a flag, and lamps hung from the ceiling. The hall upstairs runs along a railing that looks down into it, so someone up there can watch the front doors.
  - **Back rows:** stairwells at both ends when there's more than one storey, plus boys' and girls' restrooms (on every floor), the janitor's closet and the locker rooms.
  - **Ends:** the gym (a 50 x 84 ft court, bleachers, hoops) and the auditorium (a stage with a curtain and steps, rows of seats). Both are two storeys tall.
  - **Behind:** the cafeteria and kitchen, and the pool: a 25 yd, 6-lane natatorium with starting blocks, a lifeguard chair and steps out of the shallow corner, reached past the boys' and girls' locker rooms.
  - **Other rooms:** classrooms, science labs, library, art room, music room, computer lab, teachers' lounge. Half the schools are mirrored.
- **Plans (`SchoolMap.plan_type`, own dice):** about half the schools are the one-hall block above, with its shapes below. A seed that stays a block keeps the rooms and doors it always had. The others:
  - **Loop (1 in 5):** two halls round a core of inside rooms, joined by cross halls at both ends and through the middle of a long one. Classrooms round the outside, rooms that don't need windows inside. There's always another way round.
  - **Commons (1 in 5):** the same round a two-storey open hall where the school eats, straight ahead through the lobby. A skylight, lunch tables, planters and trophy cases. The halls upstairs, where there are any, run round it behind a railing, looking down.
  - **Campus (1 in 7):** a small main building with the gym or auditorium on its ends. Behind it, across a quad, two to four one-storey buildings of classrooms that open straight outside, and the cafeteria in its own. Covered walks join them all.
- **Shapes (`SchoolMap.shape`, own dice):** about 3 schools in 10 are one long block. The rest have wings, each with its own corridor and rooms off the main hall, one or two storeys tall:
  - **L:** one wing at an end, out the back or out the front.
  - **T:** one wing out the back from the middle.
  - **U:** two wings out the front, making a forecourt round the main doors (the walk runs up it from the lot). Out the back instead when neither end of the back row has the pool or the cafeteria on it.
  - **Three wings:** the front pair and one out the back from the middle.
  - **Courtyard:** two wings out the back, joined across their far ends by a one-storey block. Its hall has doors out at both ends and a door into the court.
  - **Wing width:** a wing is double-loaded (rooms both sides) or single-loaded (rooms down one side, a hall of windows down the other). Single-loaded wings are narrower, so they're the usual choice between two wings. Out the back, a single-loaded wing's rooms stay on the side away from the pool or the cafeteria.
  - **Rooms:** wings take some of the block's classrooms and labs and add classrooms of their own. Each ground-floor wing hall has a door out at its far end.
  - **Limits:** where the pool or the cafeteria is in the way, the back row gets extra classrooms to keep a wing clear of it. A wing that would stretch the block much past what its own rooms need is dropped.
  - **Parking lot:** it moves out past the ends of any front wings.
- **Construction:** painted 8 in concrete block inside, brick outside, VCT or terrazzo corridors, 2 x 4 ft lay-in ceilings at 9 ft 6 in with fluorescent troffers, flat roofs with parapets. Storeys are 11 ft 10 in floor to floor. The stairs are two flights a storey (7 in risers, 11 in treads) with a half landing. Each flight also has a navigation link from foot to head, so the AI always finds the stairs. Concrete block has its own ballistic material (`cmu`), and so do hollow steel doors and lockers.
- **Furniture (`scripts/levels/gen/school_furniture.gd`):**
  - Classrooms: student desk-chairs in rows, in pods of four or at tables for two (`r.layout`), facing a chalkboard or whiteboard, the teacher's steel desk, a clock and a bookshelf, a flag on the wall, a CRT on a wall bracket or an AV cart, a pull-down screen, a bulletin board, posters, cubbies or coat hooks, a globe, a filing cabinet, a pencil sharpener, a wastebasket and a recycling bin.
  - Some classrooms are other rooms (`SchoolMap.SPECIALS`, own dice once the plan is laid out, so the building doesn't change; two always stay classrooms): a wood shop (maple benches with vises and stools, table saw, drill press, band saw, lumber rack, dust collector), home ec (kitchen stations with ranges and sinks, sewing tables, a round table), a robotics lab (a fenced field with robots and game cubes, build tables), a TV studio (green screen, news desk, cameras, softbox lights, sound desk), detention (desks spread out facing a blank wall), a kindergarten (little round tables, a big rug, toy shelves, cubbies, a reading chair) and, where there's a gym, a weight room (power racks, benches, dumbbells, a cable machine). The pieces are in `scripts/levels/gen/school_extras.gd`.
  - Labs: black-top benches with sinks and stools, a counter, a fume hood, a skeleton, a display case, a periodic table and sometimes an aquarium. The art room has big tables, easels, a kiln and a drying rack. The computer lab has beige PCs and a copier. The music room has chairs with stands, a piano, a drum kit and a podium.
  - Library: book stacks, tables, the circulation desk, a card catalogue, a magazine rack, reading chairs, computers, a globe and a copier.
  - Offices: a reception counter, desks, filing cabinets, teachers' mailboxes, a copier, waiting chairs, a water cooler and bulletin boards. The nurse has cots, a scale and a sink counter. The teachers' lounge has a vending machine, a copier and mailboxes.
  - Cafeteria: lunch tables, the serving line, vending machines, a milk cooler and trash cans. The kitchen has steel counters, a range, a walk-in cooler, shelving and a fridge.
  - Restrooms: toilet stalls, urinals, a sink counter with a mirror, a hand dryer and paper towels. Locker rooms: lockers, benches, showers and trash cans. Janitor's closet: a mop bucket, a janitor's cart and a floor buffer.
  - Gym: bleachers, hoops, wall pads, a scoreboard, a flag, a ball cart, mats and a drinking fountain. Auditorium: a podium and a piano on the stage. Pool: lane ropes, starting blocks, two lifeguard chairs, a kickboard rack and benches.
  - Halls: lockers, benches, drinking fountains, clocks, PA speakers, fire extinguishers, exit signs, and a trophy case, display case, aquarium and bulletin board in the lobby.
  - More fittings (third set): steel storage cabinets, book carts, kidney tables and pull-down maps in classrooms. Labs get an eyewash station, a safety shower, a flammables cabinet and a lab cart. The library gets study carrels and a book return. The kitchen gets a dish machine, a mixer, a prep sink and an ice machine, and the cafeteria a condiment cart. The gym gets climbing ropes and stall bars, and the music room an instrument cabinet and choir risers. The art room gets pottery wheels, and the nurse a privacy screen, a wheelchair and a first-aid cabinet. Offices get a shredder (a safe in the principal's), and the lounge a round table. Restrooms get changing stations, the janitor a wet-floor sign, and halls fire-alarm pulls and bottle fillers. The auditorium gets a sound desk, and the pool life rings and a rescue board.
- **Doorways stay clear:** every piece of furniture, on the floor or hung on a wall, is checked after it's built. Anything below door height that reaches into the space a doorway needs (its width, 2 ft into the room) is removed, and for floor pieces another spot is tried. Low wall pieces also won't hang behind furniture already against the wall. The gym's wall pads come in panels either side of any door.
- **Occupants:** 6 to 20, more in bigger schools, spread over every floor. One always watches the front doors.
- **Start:** in the parking lot out front (three rows of stalls, parked cars, light poles, a flag pole), at the spot nobody inside can see.
- **Textures:** `assets/textures/school/` ships with 150 original textures made by `tools/textures/make_school_textures.py`. The third set adds 6 more block paints, split-face, stack-bond and glazed blue and green block, painted brick, old plaster, yellow, blue and grey wall tile, green subway, aqua and navy pool mosaics, Roman, grey, dark red and painted brick, 4 VCTs and marbled sheet vinyl, 3 terrazzos, beige, blue and penny-round ceramic, tan quarry, tan epoxy, a blue pool deck, a worn gym floor and a pine stage, burgundy loop, berber and blue carpet tile, grey disc and blue speckle rubber, 3 more ceilings, a dark ballast roof and a grey membrane, counters, walnut and cherry laminates, white formica, green and maroon velour, blue tweed, exposed aggregate and cracked asphalt. The first two sets: painted and glazed block in 15 colours, drywall, glazed and subway wall tile, pool mosaic, 9 bricks, 10 VCT patterns, 5 terrazzos, hex, quarry, ceramic and epoxy floors, pool-deck tile, 3 gym maples and a stage floor, 6 carpets, rubber stair treads, 6 lay-in ceilings (the water-stained one isn't used as a whole ceiling: stains are rare decals, about one room in six), 4 flat roofs, lot asphalt, sidewalks, a worn lawn, counters, desk laminates and auditorium velour. Each kind of room gets what it would really have: hex or ceramic tile in restrooms, quarry tile in the kitchen, epoxy in locker rooms, mosaic round the pool, and the school colours (maroon, navy, gold) only in the halls. Drop more in to add to the pools (`assets/textures/README.md`).
- **Roof access:** every school has a steel ladder up an outside wall (round the back when it can be, on a stretch kept clear of windows), with the rails bending over the parapet. On the roof is a small brick access room (9 ft square, steel door). Inside it, a roof hatch with a guard rail opens onto a ladder down into the top-floor hall, through a lined shaft in the ceiling. The lockers leave that bit of wall clear.
- **Seeds:** the seed and a summary are on the sign over the front doors. `layout_seed` rebuilds that exact school.

### Hospital (`scripts/levels/gen/hospital_map.gd`)

A community hospital on the school's plan: the ER wing on one end, the main lobby, imaging, the lab and surgery downstairs, patient floors upstairs (sometimes an ICU floor), and a parking lot out front.

- **Departments in spare rooms** (`HospitalMap.DEPARTMENTS`, own dice once the rows are laid out, so the building doesn't change):
  - physical therapy (parallel bars, treatment tables, exercise bikes, practice stairs);
  - MRI (sometimes in place of the X-ray room, next to CT);
  - the morgue (a wall of body drawers, an autopsy table; in a spare back-row room or the sterile supply room);
  - medical records (shelves of colour-tabbed charts);
  - an on-call room (a narrow bed, a desk);
  - dialysis (treatment recliners with their machines, in a family lounge);
  - the newborn nursery (bassinets and a baby warmer, on a maternity floor).
- **Patient rooms** (`r.variant`): private, semi-private (two beds and a curtain between), a children's floor (railed cribs, toy boxes, a mural on the wall) and, in some hospitals of three storeys or more, a labor and delivery floor (the bed, a baby warmer, a bassinet).
- The pieces are in `scripts/levels/gen/hospital_extras.gd`.
- **Plans (`HospitalMap.plan_type`, own dice):** a bit under half are the one-corridor block, with its shapes below, and a seed that stays one keeps the rooms and doors it always had. The others:
  - **Racetrack (1 in 3):** two corridors round a core, as most real wards are. Patient rooms all the way round the outside. In the core: the nurses' station open to both corridors, clean and soiled utility, the lounge, restrooms and the stairs, with imaging and surgery downstairs.
  - **Atrium (1 in 4):** the same round a hall as tall as the building, under a skylight, with every floor's corridors looking down into it. An information desk, seats in groups, planters, the coffee bar and a piano.
- **Shapes (`HospitalMap.shape`, own dice):** about 3 in 10 stay one block. The rest have wings out the back (the ER and the drive are out the front):
  - **L:** one wing at an end. **T:** one from the middle. **U:** both ends. **Three wings:** both ends and the middle (one or two storeys only). **Courtyard:** both ends, closed by a one-storey block across their far ends.
  - Each wing has its own corridor off the main one and is one or two storeys. Upstairs it's a patient wing, whose rooms get the floor's kind (children's, maternity and so on). The ground floor has patient rooms, offices, storage and the odd lab, and spare rooms there can become departments too. Ground-floor wing corridors have double doors out at the far end.
  - **Wing width:** a wing is double- or single-loaded (patient rooms down one side, a corridor of windows down the other). Single-loaded wings keep their rooms away from the cafeteria. Where the cafeteria would be in the way, the back row gets extra offices or storage to keep a wing clear of it.
  - **Pathfinding:** a big hospital's navmesh has over 10,000 polygons, so the AI's path search budget is raised to 16,384 (Godot's default of 4,096 gave up part way across). (`scripts/levels/gen/bank_map.gd`)

Built on the school's generator (same storey height, staff corridor, stairs, roof ladder and hatch), with its own rooms, facade and site.

- **Size:** 1 to 3 storeys (about 45% one, 35% two, 20% three), roughly 13 to 40 rooms. Most are 60 to 130 ft long.
- **Two styles:**
  - **Old bank (neoclassical):** about 3 in 10 one-storey banks and half the taller ones. Limestone walls with a cornice, standing on a rusticated stone plinth 2 ft 6 in above the lot. A portico of 4 or 6 columns, an entablature with the bank's name cut in it and a pediment, up five steps. Every other outside door has its own steps. The banking hall is two storeys tall, with marble or checkerboard floors, wood paneling or travertine walls, a plaster ceiling, brass chandeliers and brass teller cages. In a bank with an upper floor, the corridor up there is a gallery looking down into the hall. Offices get plaster ceilings, and the manager's and the boardroom are paneled.
  - **Modern branch:** brick, with a white stucco entry tower round a glass vestibule. The tower has an arched top above the roof, a tall arched window and the BANK sign. Storefront glass across the hall, an open teller line, porcelain or vinyl plank floors, carpeted offices, lay-in ceilings.
- **Drive-up:** most modern branches (and a few old ones) have 1 to 3 lanes under a canopy on one end. The first lane is at the drive-up teller's window (with a drawer). The others have tube pedestals on curbed islands, and an ATM in the last one. The lanes run on round the back of the building.
- **Ground floor:** the banking hall in the middle of the front, offices either side (manager, loan officers, conference room) and the drive-up teller on the drive end. The teller line runs across the back of the hall with a gate at one end, and the staff door to the corridor is behind it. Out front: a queue of stanchions, check desks, seats, a coffee bar or the officers' platform behind a low rail, an ATM in the vestibule. Behind the corridor: the teller work room, the vault, the cash room, restrooms, a break room (one-storey banks), IT and the janitor's closet.
- **The vault:** concrete-lined, safe-deposit boxes floor to 7 ft round three walls, cash carts, money bags and a pallet of gold bars. Its round steel door (7 ft 6 in across, locking bolts round the edge, a handle wheel) stands open flat against the vault's wall beside its frame.
- **Upper floors:** offices, a conference room or boardroom, an open office (cubicles, a trading floor of six-screen desks, or a call centre of headset stations), records rooms, a staff lounge, restrooms.
- **More rooms** (`BankMap.BACK_ROOMS`, own dice once the rows are laid out, so the building doesn't change): a security office (a wall of camera monitors, a desk, a gun locker, a key cabinet), a coin room (coin sorters, piles of coin bags), safe-deposit viewing booths, a wealth-management office (a chesterfield, a bar cart, a globe bar), a mail room (a sorting rack, mail carts).
- **What's in the vault** (`r.variant`): gold (as before), shrink-wrapped pallets of cash, crated paintings and a jewellery case, or piles of coin bags. Modern halls get a self-service kiosk or two. The pieces are in `scripts/levels/gen/bank_extras.gd`.
- **Plans (`BankMap.plan_type`, own dice):** about half are the one-corridor block, with its shapes below, and a seed that stays one keeps the rooms and doors it always had. The others:
  - **Vault core (3 in 10):** the vault in the middle of the building, with the cash room and the teller work room beside it and a corridor all the way round. It can be come at from either side.
  - **Light court (1 in 5, two storeys or more):** the middle is open right up to a skylight, with a stone basin, benches and planters. The galleries upstairs look down into it, and the vault sits beside it.
- **Shapes (`BankMap.shape`, own dice):** about a third stay one block. The rest have wings out the back, since the hall, portico or vestibule is out the front:
  - **L:** a wing at the end away from the drive-up. **T:** a wing from the middle. **U:** both ends, on classic or two-storey banks.
  - **Rooms:** each wing is one or two storeys of offices, storage, records, a break room and, upstairs, a conference room or open office. The back-office rooms (security office, coin room, viewing booths, mail room, wealth office) can land in a wing too.
  - **Wing width:** a wing at the drive-up end keeps its rooms on the inside, clear of the lanes. A U is always single-loaded.
  - **Outside:** wing halls have a door out at the far end. A classic bank's plinth runs under each wing, not across the open corner, with steps down from each door. The drive-up strip round the back is left off when wings are in the way.
- **Site:** a parking lot with two rows of stalls (the accessible stall by the doors), lot lights, a flag, and a monument sign by the lot with the bank's name.
- **Occupants:** 5 to 14, more in bigger banks. One watches the front doors from the hall, and one guards the vault.
- **Furniture (`scripts/levels/gen/bank_furniture.gd`):** teller counters (42 in, a 34 in ADA position, brass cages in old banks), counter gates, stanchions, check desks, ATMs, coin machines, brochure racks, coffee bars, lobby seats, executive desks, credenzas, board tables, cubicles, safe-deposit walls, cash carts, gold pallets, money bags, count tables, coin sorters, cash recyclers, server racks, tube terminals, lane pedestals, officers' rails, rate boards, wall art, security cameras and chandeliers. Most of the school's pieces are used too.
- **Textures:** `assets/textures/bank/` has 29 new textures made by `tools/textures/make_bank_textures.py`: 5 marbles (carrara, crema, nero, verde, checkerboard), 3 large porcelain tiles, 3 vinyl planks, 3 bank carpets, limestone, grey and sandstone ashlar, rusticated limestone, travertine, 3 stucco finishes, mahogany, walnut and oak paneling, 3 granite counters and smooth plaster. The bank also uses the school's textures.
- **Seeds:** the seed and a summary are on the sign out front. `layout_seed` rebuilds that exact bank.

### Hotel (`scripts/levels/gen/hotel_map.gd`)

A hotel on the school's plan with a narrower hall (7 ft): guest rooms down both sides of every floor, the lobby and the rest of the ground floor's rooms out front, a porte-cochere over the drive, and a parking lot where you start. Main menu > Test levels > "Hotel".

- **Size:** 2 to 5 storeys (about 20 / 35 / 30 / 15%). Tall ones are short along the ground and low ones long, so there are about 30 to 58 guest rooms upstairs either way (up to about 62 with wings), plus a few on the ground floor. 90 to 200 ft long.
- **Shapes** (`HotelMap.shape`, wings in `hwings`): about 4 in 10 are a straight block. The rest have wings out the back, as tall as the block:
  - **L:** one wing at an end, with rooms down both sides of its hall (7 in 10) or only the outer side.
  - **U:** a wing at each end with rooms down their outer sides and a hall of windows facing the court between them. Most times the court is the pool deck.
  - Each wing is 3 to 5 rooms long, with a stair tower on its far end (a door out at the bottom). A one-sided wing's hall has a glass door out half way along on the ground floor.
  - The elevators are at the corner where the first wing meets the block. A shaped hotel's block is shorter, and a tall one gives up rooms, then a wing, to stay near 62 rooms upstairs: five-storey hotels are straight or L-shaped.
  - Behind a two-sided wing the block's back row has the vending alcove, housekeeping and a store (restrooms and the laundry downstairs): no guest room is left without a window.
- **Styles** (from the photos the user sent):
  - **Select-service** (half): colour-blocked panels over a brick base, punched windows, the hotel's colour on the tower over the lobby and at the ends, its name on the tower. Half of these have a stripe of colours up the front.
  - **Full-service** (about 3 in 10): brick throughout, ribbon windows, brick piers under the porte-cochere, a red HOTEL sign on a frame on the roof.
  - **Resort** (about 2 in 10): pastel stucco, wide windows, a stepped crown on the tower, palms along the front, always a pool deck.
- **A guest room** is one bay off the hall (13 ft 6 in to 14 ft 5 in wide, 27 to 30 ft deep) split into three rooms:
  - the **entry** (the closet with its hangers, ironing board and safe) under a dropped ceiling;
  - the **bathroom** beside it (5 x 9 ft: vanity and mirror, toilet, the tub across the end with its curtain);
  - the **bedroom**: two queens or a king (about 1 room in 3), the nightstand and its lamp, the long dresser with the TV, a desk, a fridge cabinet and an armchair where there's room, the air conditioner under the window, drapes.
  - Neighbours are mirrored, so their bathrooms back onto each other.
  - **Suites** (two bays wide, at the ends of some floors): a king, a sofa and table, a wet bar, a bigger bathroom, two windows.
  - Every door has its room number beside it (floor and room: 204).
- **Lamps on or off:** about 6 rooms in 10 have the lamps on. A lit room has one light for the whole bay, fed by the bedside lamp, the entry's ceiling light and the bar over the bathroom mirror: shoot those out and the room goes dark. The rest are dark until you bring a light (or it's daylight at the window).
- **Thin walls:** partitions between guest rooms, and between rooms and the hall, are studs and drywall. Bullets go through them. The stairs, the elevator shafts, the laundry, the mechanical room and the pool are block.
- **Ground floor, front:** the lobby (front desk with the key rack behind it, sofas on a rug, bell carts), the front office behind the desk, the breakfast room (open to the lobby: buffet, tables) and its pantry; sometimes a meeting room, a business centre, a sundry shop. Guest rooms fill the ends.
- **Ground floor, back:** stairs at both ends, the elevators, restrooms, the laundry (big washers and dryers, a door out the back), the mechanical room, a fitness room, sometimes a staff break room, more guest rooms.
- **Upstairs:** by the elevators, a vending alcove (ice machine, vending machines) with the housekeeping closet behind it. Housekeeping carts stand in the halls.
- **Pools:** an indoor pool in the back row of longer hotels (6 in 10 of those that aren't resorts), or an outdoor one with loungers, umbrella tables and palms (every resort, some others). A U-shaped hotel's is in its court, paved wall to wall, with a low wall and a gate across the open end. Otherwise it's a walled deck off one end with a gate facing the hall's end door. All have steps you can walk down.
- **Outside:** the porte-cochere (11 ft 4 in clear) with the name on its fascia, a monument sign, three flags, shrubs under the windows, an air conditioner grille under every guest room window. The roof ladder goes up the back of the elevator shafts (or a stair's wall where a wing stands behind them).
- **Occupants:** 6 to 20 by size, dealt round the floors; one watches the front doors from the lobby.
- **Pieces:** `scripts/levels/gen/hotel_furniture.gd` (`HotelFurniture`, on top of the hospital's, the bank's and the school's).
- **Textures:** borrowed for now from the school, bank, hospital and house folders (patterned bank carpet in the halls, house wallpaper and paint in the rooms). It has no folder of its own yet.
- **Not done yet:** balconies, a two-storey lobby, a bar or restaurant, its own textures. Frame rate on the Thor not measured. A straight hotel is about the size of the biggest schools (4,200 to 5,000 meshes, 440k to 520k triangles, about 100 lights). The biggest shaped one (four storeys, U, 63 rooms) is bigger: 6,200 meshes, 580k triangles, 142 lights, between the biggest school and the mall.

### Movie theater (`scripts/levels/gen/theater_map.gd`)

Built on the school's generator (corridor, stairs, roof ladder and hatch), with its own rooms, auditoriums, facades and site. Laid out from cinema design guides (UNIC, SMPTE EG18, THX) and real multiplex plans.

- **Four kinds of building:**
  - **Multiplex** (8-16 screens): colour-blocked panel walls (purple, yellow, red, teal, orange), a glass lobby front, a sign tower with the screen count, the name across the glass, a canopy over the doors.
  - **Rotunda** (8-14 screens): brick, with an eight-sided brick drum at the doors, glass doors and tall windows, a dome with a lantern, a chandelier inside.
  - **Downtown** (2-6 screens): brick, a marquee over the doors (letter boards on three sides, chaser lights, a lit soffit), a neon blade sign with the name down it, a ticket booth out front, a cornice.
  - **Strip mall** (4-9 screens): a low stucco box, red letters over a canopy along the front.
- **Plan:** a long corridor with auditoriums both sides. The lobby (two storeys) is in the middle of the front, with a bay beside it (restrooms off the corridor, the party room or manager's office behind, opening off the lobby). A staff bay at the end of the back row (both ends in a big theater) has the stair up to the booth, a break room and two stock rooms. The **projection booth** runs the length of the building upstairs over the corridor, with a projector, a server rack and a port at every auditorium (film platters and cans in some).
- **Auditoriums:** two storeys tall, the screen on the outside wall, the seats rising toward the corridor. You come in from the corridor down a passage along one side wall to the screen end, where the exit door is (doors left or right of the screen, like real multiplexes). Three kinds of house: **stadium** (2-3 flat rows, a crossover aisle, then 15-18 in risers, 21 in rocker seats in rows 44-48 in apart), **recliners** (35 in seats, rows 70 in apart, bigger risers) and the **old sloped** house (shallow 5-6 in steps). Aisles by the passage, at the far wall when rows would be too long to it, and down the middle (14-16 seats between aisles at most). Aisle steps (two a riser) with step lights and a handrail; the wall between the passage and the stadium steps up with it. Seats are one MultiMesh per auditorium with a collider per row. Drapes (red, charcoal, navy, burgundy) or acoustic panels on the walls, a black ceiling, sconces, surround speakers, two dimmed house lights you can shoot out, the screen's glow lighting the room, and the projector beam in the dark.
- **Lobby:** the concession stand across the back or along a side (back counter with popcorn machines, soda towers and a hot dog roller, a front counter with lit candy cases and registers, lit menu boards), the ticket taker's podium at the corridor, a box office counter with stanchions (or ticket kiosks), Pic'n'Mix, arcade cabinets and a claw machine, lit poster cases, standees, lobby seats and high tops, neon wall art and a neon cove, pendant lights you can shoot out, the confetti carpet (a burgundy and gold lattice downtown).
- **Corridor:** each auditorium's number over its door, poster cases between the doors, exit signs at the end doors.
- **Site:** a big parking lot (five rows of stalls, lot lights) and a pylon sign with the name and a letter board.
- **Occupants:** 6 to 16, more in bigger theaters. One watches the doors from the lobby, one is up in the booth.
- **Furniture (`scripts/levels/gen/theater_furniture.gd`):** concession counters, menu boards, popcorn carts, Pic'n'Mix, ticket kiosks, the ticket podium, arcade cabinets, claw machines, poster cases, standees, neon art, high tops, trash cabinets, screen numbers, projectors, film platters and cans, and the auditorium seats. The bank's and school's pieces are used too.
- **Textures:** `assets/textures/theater/` has 58 textures made by `tools/textures/make_theater_textures.py` (the second pack, 28 more, is appended so the first files stay byte-identical):
  - Carpets: three confetti carpets (navy, black, purple), a burgundy lattice carpet, and charcoal and burgundy auditorium carpet.
  - Auditorium walls: four pleated drapes and four acoustic panels.
  - Lobby finishes:
    - walls: gold and silver deco fluted panels, teal and burgundy deco wallpaper, red and blue crushed velvet, dark wood slats, glossy black panels
    - floors: black-and-gold and oxblood terrazzo, polished concrete
    - ceilings: a walnut-and-gold coffered ceiling, black acoustic tile, a starfield for over the seats
    - concession counters: red and black-sparkle laminate
  - The second pack:
    - lobby carpets: teal and red confetti, an 80s neon arcade pattern, a red-and-gold diamond, a navy starburst
    - auditorium carpets: navy, forest and plum
    - drapes: gold, purple, green; acoustic panels: purple, teal, tan, ribbed charcoal
    - lobby walls: a gold deco sunburst, gold deco wallpaper, purple velvet, green marble with brass joints, cherry panelling, mirror strips between chrome fins
    - floors: teal and cream-and-brass terrazzo, a black-and-white checker, black penny tile
    - ceilings: a blue nebula starfield, a white-and-gold coffer; a purple sparkle laminate
  - **Films:** 48 made-up films (`tools/textures/make_posters.py`, into `assets/textures/theater/posters/`): sixteen hand-drawn one-sheets and 32 more from art styles (sea, mountain, desert, road, city by day and by night, forest, snow, underwater, jungle temple, space, robot, sports, cartoon animal, musical, disaster, spy). Each has an original title and tagline, a billing block of invented names, a rating box and a date; nothing on them is a real film. The script also writes a wide frame of each film's art for the auditorium screen (`screens/`) and `films.json` (title, genre, rating, the frame's average colour to light the room).
  - **What's playing** (`scripts/levels/gen/films.gd`): each theater takes a lineup from its layout number, one film per auditorium and the rest coming soon. Each auditorium's screen shows its film, the title glows under the number over its door, the marquee and the road sign carry what's playing, and the poster cases and standees show what's playing first, then a few coming soon.
  - How often they show up: about 2 lobbies in 3 get one of the new wall finishes, 1 in 3 gets terrazzo or concrete instead of carpet, half get the coffered or black ceiling, and 3 in 10 auditoriums get stars.
  - The theater also uses the school's and the bank's textures.
- **Plans (`TheaterMap.plan_type`, own dice):** a bit over half are the one-corridor plan above, with its back blocks below, and a seed that stays one keeps the rooms and doors it always had. The others:
  - **Loop (1 in 4):** the back row's auditoriums sit between two corridors joined at both ends, with more screens down the far side of the second. The booth goes round over them too.
  - **Movie palace (1 in 5):** a downtown theater with one grand house three storeys tall: a stage under the screen, a flat floor of old seats, and a balcony over the back of it, off the mezzanine, with a stair up at each end. A small screen or two either side of the lobby.
- **Back block (`TheaterMap.back_block`, own dice):**
  - **Where:** 6 multiplexes in 10 have more screens in a block behind the back row, reached by a corridor that takes a slot between two of the back row's auditoriums. About 1 downtown or strip-mall theater in 3 has an annex of a screen or two the same way.
  - **Shape:** with the corridor through the middle, the block makes a T. One in from an end, it runs off toward the other end and often past it, making an L or a Z.
  - **Layout:** the block's auditoriums face away from its own corridor (screens on the far wall, an exit by each screen). The back row's auditoriums behind that corridor now exit onto it.
  - **Booth:** upstairs, the projection booth carries on over the corridor through (a bridge) and along the back corridor, with a projector at every new port.
  - **Exits:** the back corridor has doors out at both ends.
  - Screens are numbered on round, and the lineup, signs and summary count them.

### Department store (`scripts/levels/gen/dept_store_map.gd`)

A store standing on its own, built on the mall's generator (its escalators, glass railings and racks) with its own floor plan, fixtures (`dept_furniture.gd`) and site. Pays like a mall, tier 3, 9-20 hostiles.

- **Buildings:** downtown (3-4 floors: limestone, rows of tall windows, awnings over the show windows, a bronze canopy, a blade sign; on a street with parked cars, lamps and a building each side, and a small lot across it where you start), 1960s (2-4 floors: a pale box with thin fins and a long flat canopy) or modern (2-4 floors: stone, a wall of glass over the doors). 130-190 ft wide.
- **A floor:** a 10 ft aisle runs round the well where the escalators are stacked, a pair from each floor to the next. Half the stores have a light court beside it, open from the ground floor to a skylight. Departments fill the space out to the walls. On the ground floor the main aisle runs in from two pairs of front doors with cosmetics by them, and two stores in three have side doors.
- **Departments:** 36 kinds, each with its own fixtures, floor and hanging sign. Cosmetics, jewelry, handbags, shoes and menswear are at street level; women's above; then children's, toys and luggage; furniture, beds, lamps, rugs, china, housewares, appliances, TVs and a tea room at the top. They're open to the aisles. Between them it's open, or a partition with a wide gap (more partitions downtown, fewer in a modern store). Up to two a floor are shops of their own, walled off with one way in.
- **Behind the scenes:** a strip along the back wall. A stair at each end (with a fire door outside), the elevators, stockrooms with pallet racking, receiving with its dock door and a back door, the security office and its camera screens, fitting rooms with stalls you can step into, restrooms, offices and the break room. The staff's rooms join up with doors, so there's a way round behind the sales floor.
- **Show windows:** dressed mannequins on a raised floor with a panel behind them, so the street can't see in past them.
- **Christmas:** 1 in 5, like the mall: a tree in the light court, presents in the windows, Santa's chair in the toy department.
- **Lights:** one a department (two in a long one), the aisles on a few between them. They stay on from further off than in other maps (`far`, read by `Settings.fade_light`), since you can see clear across a floor.
- **Cover:** most racks stop sight but not bullets. Partitions are studs and drywall; the stairs, shafts and stockrooms are block.
- **Not done yet:** frame rate on the Thor not measured (the four-floor one is about the size of a two-level mall). The escalators and elevators don't run.

### Mall (`scripts/levels/gen/mall_map.gd`)

Built on the school's generator, with its own open concourse, walkways, escalators, skylights, stores and site. Laid out from mall design guides and tenant criteria: the classic "dumbbell" plan, concourse 30-40 ft, inline stores 20-40 ft wide and 40-60 ft deep, 10 ft storefront glass, escalators at 30 degrees, the food court where the walks meet.

- **New layout every load:** wing lengths, store sizes and what each store sells, one or two levels, the building style, how many anchors, side entrances, the court size, where the food court is and whether an anchor has closed all change with the seed.
- **Plan:** a department store anchor at each end of a long concourse lined with stores, a center court in the middle with the main entrance off the lot in front of it and the food court behind it. About a third of big malls have a third anchor behind the court (the food court moves into a wing). Some wings have a side entrance off the lot. Service corridors run behind both rows of stores (a back door from every store, exit doors outside). A service bay in each wing has the restrooms and the stairs (or the mall office on one level). Now and then an anchor has closed ("FOR LEASE", a few boxes left).
- **Plans (`MallMap.plan_type`, own dice):** half are the one-concourse dumbbell above, and a seed that stays one keeps the rooms and doors it always had. The others are one level:
  - **Racetrack (1 in 4):** two concourses round islands of stores back to back, joined at both ends in front of the anchors and through the court. A service corridor runs down the inside of each island.
  - **Village (1 in 4):** the same kind of place out of doors. A street of brick and stucco shopfronts under the sky with awnings, lamp posts and trees, a square with the fountain, and open passages through both rows out to the lot.
- **A T (`MallMap.tee`, own dice):** about 4 in 10 malls with a wing long enough to take the food court get a third concourse running back from the court.
  - **Stores:** down both sides, facing across it. Each kind of store is fitted out the same way on any side, and the sign and storefront go on whichever side faces the concourse. There's a small unit either side by the court.
  - **Back of house:** service corridors behind the stores join the back row's.
  - **Anchor:** the third anchor runs across the end of the T, and the food court moves into a wing.
  - **Height:** the T is one storey, tall with clerestory windows and a skylight in a one-level mall.
  - **Fixes:** a service bay squeezed at the end of a wing no longer leaves a restroom too narrow for its door. A big mall that runs out of names for a kind of store picks another kind rather than repeat a name.
- **One level:** a tall concourse with clerestory windows over the store roofs, a skylight down the middle, hung globe lights.
- **Two levels:** open walkways along both sides of the concourse over a void, glass railings with a white fascia, a ring of walkway round the court, a pair of escalators up from the court (you can ride them) and stairs in the service bays, skylights over the voids, a glass dome over the court. Stores on both levels; the food court is upstairs with a big store under it.
- **Three kinds of building:** 1980s (white panels, an arched truss over the doors with the name above, two flag poles), modern (stone panels, a glass front, a lit cantilever canopy, palms along the front) or stucco (tan with a brown cap, brick piers, an awning).
- **Stores:** 23 kinds, each fitted out its own way. Each has a glass front (double doors, display windows) or an open front under a rolled-up grille, and a lit name sign (about 120 made-up names, none repeated in a mall).
  - Apparel (racks, rails, tables, mannequins, fitting rooms), kids' clothes (short rails, small racks), shoes, jewelry, sporting goods, toys.
  - Electronics, phones (lit phone walls, a device table), game rooms (arcade cabinets, a claw machine), record stores (LP bins down the middle).
  - Pharmacies (aisle shelves, the pharmacy counter at the back with its bottle shelves), beauty (lit cosmetics walls, counters, a makeup chair), salons, eyeglasses (lit frame walls), books.
  - Pet stores (fish tanks down one wall, puppy pens down the other), home goods (tables of lamps, vases and candles, an armchair), hats and sunglasses (cap walls, spinners), candy (pick'n'mix walls), formalwear (bridal gowns or suits on forms, the fitting rooms and a mirror platform), portrait studios (a paper backdrop, softboxes), snacks and vacant units.
  - Clothing is about one store in six; small units (under 16 ft) get the kinds that fit them.
- **Anchors:** 16 department store names. Inside: cosmetics cases by the mall doors, departments of racks and tables, wall shelving, fitting rooms, registers.
- **Concourse:** planters with a dozen kinds of plant (palm, fig, ficus, olive, bird of paradise, dracaena, bamboo, snake plant, ferns, boxwood with flowers, a clipped cone, shrubs), all faceted, benches, directories, a fountain at the court or, in 1 mall in 5, a Christmas tree. Kiosks sell knick-knacks, phone cases, sunglasses, jewelry (with an ear-piercing stool), pretzels and lemonade, or calendars; now and then there's a pair of massage chairs instead.
- **Food court:** 3-6 counters out of 19 kinds of stall, with kitchen lines, menu boards and lit signs, tables with chairs.
- **Site:** a big parking lot and a pylon sign with the mall's name and its anchors.
- **Occupants:** 8 to 18, more in bigger malls.
- **Textures:** `assets/textures/mall/` has 30 textures made by `tools/textures/make_mall_textures.py`:
  - Floors: grey and black granite, travertine, a cream-and-rose diamond marble checker, terrazzo with brass strips (cream, rose), beige and grey porcelain, wood-look porcelain, terracotta and red quarry tile for the food court, oak herringbone, walnut parquet, and slate and taupe carpet tile.
  - Walls: trowelled plaster (white, warm, grey), limestone cladding, oak and walnut slats, board-formed concrete, painted brick, striped and damask wallpaper, blue and terracotta mosaic.
  - Ceilings: smooth gypsum, white 2x2 lay-in, linear metal slats.
  - How often they show up: about 3 malls in 4 get textured concourse walls, most food courts get tile walls, and stores pick from wallpapers, brick and slats as well as paint.
  - New finishes are chosen with their own dice, so the same layout seed still builds the same mall.
- **Furniture (`scripts/levels/gen/mall_furniture.gd`):** clothing rails, round racks, display tables, mannequins, fitting rooms, cash wraps, wall shelving, shoe walls, try-on benches, jewelry cases, device tables, salon stations, aisle shelves (gondolas), a pharmacy counter, record bins, phone walls, puppy pens, eyeglass frame walls, cosmetics walls, home goods tables, cap walls, sunglass spinners, gown forms, a mirror platform, a portrait backdrop, softboxes, massage chairs, food counters and tables, planters, benches, kiosk carts, directories, a fountain and a Christmas tree. The theater's, bank's and school's pieces are used too.

## Performance (for the Thor)

Measured with `tools/tests/perf_report.gd` (numbers and method in the project notes).
- **Only people cast shadows:** no level geometry is in the sun's shadow pass. Instead the sun doesn't light indoors at all: each level says where its insides are (plan levels: every room; the strip mall, shoot house and stash house: their buildings, canopy and porch), and indoor geometry goes on its own render layer (`LevelKit.INDOOR_LAYER`) that the sun skips. People, the player's body and gun, and dropped items swap on and off that layer four times a second as they go in and out, so someone indoors is lit by the room and their shadow can't land outside through a wall. Level lights have dim highlights (`light_specular` 0.15), and polished floors are a bit rougher, so there are no bright ovals on the floor under every light.
- **Hit box check:** `python3 tools/blender/check_hitboxes.py` checks the people's hit boxes (`Npc.HITBOXES`) against the body mesh: every part but the hands must be inside a box (within 12 mm for clothes). All parts are at 100% since the December 2026 fit (there was no neck box, and the arm boxes were 4 in square).
- **Model check:** `python3 tools/blender/check_gaps.py <model.glb>` lists any piece of a model that floats (touches nothing). Every gun, magazine and attachment passes as of the December 2026 audit.
- **Marks on walls (bullet holes, blood, stains):** flat quads laid on the surface (`SurfaceMark`), not projected `Decal`s. On the Mobile renderer a decal shares its per-object slots with lights, so near lamps they could show as black squares, and they projected through thin walls. Only wounds on people (on their hitboxes) are still decals.
- **What A does:** only what you're looking right at, within 8 ft: the crosshair's ray picks the door, body, container, item or switch, and a wall in the way blocks it. Looking at the wall beside a door doesn't open it. Things with no solid body of their own (items on the floor, the laptop, the workbench, ladder ends, the breaker panel, the extraction stake) carry an invisible zone only that ray sees (`Interact`, physics layer 7). At the pawn shop, look at the counter or the pawnbroker to trade.
- **No black squares where lights shine through walls and floors:** Godot's highlight uses the half-vector normalize(V + L). Where a light behind a wall or floor lines up exactly with your eye, V + L is zero, and the Thor's GPU turned that into NaN, a black square. Lambert diffuse is forced in the project settings, `LevelKit.matte()` turns specular off on every surface in a level (people and loose items keep theirs), and the cloth and lampshade shaders have no specular either.
- **Water stains on lay-in ceilings:** six irregular tide-mark decals (`tools/textures/make_stain_decals.py`), about one room in six, each a different size, turn and strength. Their own random generator, so the layout doesn't change.
- **Bigger merged chunks:** small static pieces merge in 10 m cells in schools and 8 m in houses (5 m elsewhere). Big pieces (a room's ceiling or floor, long walls) stay in 5 m cells, so no chunk loses lights to the mobile renderer's 8-lights-per-mesh limit.
- **Light fixtures drawn in groups:** lamps sharing a mesh and material are drawn as one MultiMesh per 12 m cell and storey (160 fixtures → 19 draws in a 2-storey school). A shot-out fixture shrinks out of its group and shows its own dark lamp.
- **Low-poly round things:** door knobs, ceiling domes (one shared mesh), bulbs and life rings no longer use Godot's default 64 × 32 sphere (about 4,000 triangles each).
- **Faster furnishing:** a new piece only triggers the full walkability search of the room when the free floor around it is broken into more than one stretch, or it covers a doorway. Small rooms always get the full search.
- **Cheaper animation:** each bone's role is worked out once instead of by name every frame. People close to the camera, or on screen within 25 m, are posed every frame; on screen further away, every 2nd frame; off screen, every 4th. The first pose is immediate, and after that people are spread over different frames.
- **Enemy AI:** an enemy only re-plans its path when its goal really moves (more than 0.2 m, or 0.75 m when chasing). Godot re-plans the whole path every time a NavigationAgent's target is set, even to the same spot, and patrolling or guarding enemies did that every frame: about 110 µs each in a big school, two-thirds of all AI time. A path that ran out short of its goal is asked for again at most once a second. Enemies standing still on the floor skip most physics moves. Mobility and down/disabled checks refresh with their thinking (10 times a second, and straight away when hit) rather than every frame. The door-ahead check runs about 7 times a second. Everyone's thinking is spread over different frames. AI in the biggest school: 3.3 → 0.6 ms a frame calm, 1.9 → 0.8 ms in a firefight.
- Result in the biggest school: about 36% fewer draw calls (5,500 → 3,500 from the parking lot), on-screen triangles down from 1.16 M to 0.3 M, frame CPU 8.2 → 3.9 ms (median), animation 3.0 → 1.9 ms. The 3-storey school builds in 3.0 s instead of 4.6 s.

## Ladders (`scripts/levels/ladder.gd`)

- Walk up to either end and press A ("Climb ladder" / "Climb down"). Push forward to climb, back to go down, about 3 ft a second.
- Keep pushing at the top and you climb off: over the parapet onto the roof, or out of the hatch beside it. Push back at the bottom to step off.
- Your hands are full on a ladder: no shooting, crouching or using things until you're off.
- The AI uses ladders too. Each one has a navigation link, so enemies can follow you onto the roof. They sling the gun while they climb and can't shoot until they're off. Ladders cost more than stairs to the pathfinder, so enemies only use them when the roof is where they need to be.

## Loading screen

Starting a level from the menu, restarting from the pause menu or going back to the menu shows a loading card (`scripts/ui/loader.gd`, autoload `Loader`). It has the level's name, a progress bar, what it's doing now ("Building walls (floor 2)", "Furnishing: Room 104", "Mapping routes for the AI"…) and a tip.

- **File load:** the scene file loads on a background thread.
- **Build steps:** the school and suburban house build in small steps, and each step hands a frame back so the bar keeps moving. Each floor's walls is one step, and so is every couple of rooms of furniture.
- **When it closes:** the card fades out once you and the enemies are placed.
- **One longer step:** the AI's navigation map still bakes in one go on the main thread. In Godot 4.7 a bake started on another thread never finishes. That step is about a quarter of a second on a desktop, longer on the Thor, and the card says "Mapping routes for the AI" while it runs.
- **Direct loads:** levels opened without the loader (tests, the editor) still build all in one frame.

## Keyhole peek (`scripts/combat/keyhole.gd`)
- **Starting it:** crouched at a closed door you're looking at, the prompt adds "L2: peek through the keyhole". Hold L2 to put your eye to it instead of aiming.
- **The view:** a camera just under the knob on the far side (0.84 m up, 62° FOV), looking into the room. It's framed by a keyhole cut-out (a canvas shader), and the HUD is hidden.
- **Looking around:** the stick moves your eye 35° each way and 20° up and down. Your body doesn't turn, and you can't move or shoot.
- **Ending it:** let go of L2, stand up, or the door opens or is blown.

## Breaking doors, C4 and grenades (`scripts/levels/door.gd`, `scripts/combat/explosion.gd`, `scripts/weapons/breach_charge.gd`, `detonator.gd`)
- **Shooting a door down:** each hit takes the square root of its energy (J) off the door's HP.
  - Hollow-core: 700 (about 30 rounds of 9 mm, 16 of 5.56, 5 buckshot shells).
  - Solid: 1,800 (about 45 rounds of 5.56).
  - Steel: bullets do nothing; only a C4 charge stuck on it takes it down.
  - A broken wood door comes apart into ragged pieces and splinters; a steel one comes off whole. The pieces are on the debris layer (8): they hit the world, not you or bullets, and they freeze once they've landed. The doorway stays open.
- **C4 breaching charge** (item `c4_charge`, 1x2, needs a rig or pack):
  - Hold A at a door to stick one on your side, on the lock side. A tap still opens and closes the door. Holding A on your charge takes it back.
  - **Clacker** (the default setting): placing it puts the clacker in your hands. R2 fires every charge of yours on it; Y swaps to your guns and back while any are out. It's put away once none are left.
  - **Timer:** Y on the charge in the inventory cycles clacker / 5 / 10 / 20 s. A timer charge beeps (faster in the last 3 s) and goes by itself. The setting shows on its tile and saves.
  - Found in the range crate (four on the clacker, two on 10 s), sometimes in the pawn shop, on about half the enemy leaders, and now and then in mission loot.
- **M67 frag grenade** (item `m67`, 1x1; `scripts/weapons/grenade_hand.gd`, `thrown_grenade.gd`, model `tools/blender/m67_build.py`):
  - **In hand:** Y brings it up when you carry one. Hold R2 to pull the pin (you keep the spoon held, so nothing burns yet).
  - **Throwing:** let go of R2 to throw it overhand along your aim at 17 m/s (about 12 m aimed level, 25-29 m aimed 30° up). Hold L2 as you let go for an underhand roll (7 m/s).
  - **Fuze:** the spoon flies off and the fuze burns 4-5 s from the throw. It bounces off walls, doors and people.
  - **The blast:** 6.5 oz of Comp B (0.18 kg C4 equivalent) and about 2,000 fragments.
    - Each person in sight gets their statistical share of fragments, fired at them as real projectiles: about 4 hits at 5 m and 1 at 10 m.
    - Another 40 fly at random, for walls and glass.
  - **Going down with the pin out** drops it at your feet, live. The last one thrown puts your hand away.
  - **Where to get it:** the range crate (6), sometimes the pawn shop (1-3), about half of enemy leaders, and now and then mission loot.
- **Dynamite** (item `dynamite`, 1x2; `scripts/weapons/dynamite_hand.gd`, `thrown_dynamite.gd`, `dynamite_fuse.gd`, model `tools/blender/dynamite_build.py`):
  - **The stick:** 8 in of waxed red paper, 1 1/4 in across, "DYNAMITE" down it, a short safety fuse curling out of the top.
  - **Lighting it:** Y brings it up. Hold R2 to strike a match and light the fuse (0.8 s).
  - **The fuse:** from the moment it catches it burns, in your hand or not: 5.4 to 6.6 s (no two fuses are quite the same). You see it burn down, sparks spitting at the burn point, and hear it sizzle; the HUD counts the seconds.
  - **Throwing:** let go of R2 to throw it, overhand or underhand (hold L2), as with the M67; it tumbles end over end. Hold it too long and it goes off in your hand.
  - **The blast:** about 0.25 kg of TNT (0.19 kg C4 equivalent), no fragments: deadly within a couple of feet, hurts and stuns to a few yards, deafens further, breaks doors.
  - **Going down** with it lit drops it at your feet, still burning; while you're still striking the match nothing is lit.
  - **Where to get it:** the range crate (6), the pawn shop sometimes (2-4), mission loot now and then (more often in a cowboys' hideout).
  - **Building it:** `python3 tools/blender/dynamite_build.py assets/weapons/dynamite` (the label texture is drawn with PIL), icon `python3 tools/blender/render_icons.py . dynamite`, sounds (match_strike, fuse_sizzle, dynamite_blast) appended to `tools/audio/synth_sfx.py`.
  - **Cowboys** carry dynamite instead of grenades, a little more often than others carry grenades, and throw it the same way (lit as the arm goes back). Everyone runs from a lit stick like a grenade, and Return to Sender throws it back.
- **Enemies and grenades** (`scripts/ai/enemy.gd`, "grenades"):
  - **Running:** a hostile who sees a live grenade within 9 m (or hears one clunk within 5) freezes a beat (by rank), then runs. He goes 7+ m clear in the open, or 3+ m behind a wall (preferred). He doesn't shoot while he runs.
  - **Who carries one:** 5% of thugs, 15% of regulars, 35% of veterans and half of leaders.
  - **When he throws:** only at you once you've gone to ground: unseen for 3+ s, at 7-22 m.
  - **How he throws:** a lob (35° or 55° over cover) onto where he last saw you, a little off by rank, with the arc checked clear of walls. Then he takes cover.
  - **No spam:**
    - None if a friend is within 6 m of that spot, or another enemy grenade is still live.
    - 25 s before the same man throws again, and 15 s between anyone's throws.
    - Even then only about a 25% chance a second.
- **The blast** (`Explosion.detonate`):
  - The charge is 4 oz of C4 (1.34x TNT).
  - **Overpressure:** Kinney-Graham free-air curve: about 240 kPa at 1 m, 24 kPa at 3 m. It's cut to a third with a wall or closed door in the way.
  - **What it does to people** (`DamageModel.apply_blast`): eardrums go at 35 kPa, lungs from 70 (blast lung past 140/200), a concussion past 180, and it's usually fatal around 300. Enemies are stunned for a few seconds (no shooting).
  - **What it does to you:** you're shoved, the view shakes, and your ears ring with the sound muffled. The ringing lasts up to 15 s.
  - **Splinters and fragments:** a breached wood door sprays splinters into the room beyond (real projectiles through Ballistics), and the cap throws small fragments every way.
  - **Surroundings:** wood doors within about 1.2 m are blown in, windows within a few metres shatter, lights close by go out, and loose bodies and debris are thrown.
  - **Effects and sound:** a flash, a fireball, smoke and a scorch mark. Enemies hear it a long way off.

## Lights you can shoot out

Ceiling lights in the generated levels and the shoot house are `LightFixture`s (`scripts/levels/light_fixture.gd`): the school's 2 x 4 ft troffers, hung lamps in the gym, pool, cafeteria and two-storey lobby, the stairwell wall packs, and the houses' ceiling domes.

- **Shooting one:** a bullet through the lens breaks it with a spark shower and the glass sound, and the fixture goes dark.
- **Rooms go dark:** in the school, mall and theater each room has one real light, or two if it's 14 m or more long (at the quarter points). Every fixture feeds the one nearest it. Shoot out some of a light's fixtures and it dims in proportion; shoot out the last one and it flickers and dies. A classroom with all its troffers gone is dark.
- **Light stays in its room:** each light only reaches the corners of its own share of the room, so the rooms next door don't light it through the walls. The lights cast no shadows, which keeps them cheap on the Thor. The base (ambient) light indoors is low, so a dead room really is dim.
- **The AI sees less in the dark:** enemies judge how lit you are: open sky is daylight, and indoors it's the working lights that can reach you. In the dark they see you from a quarter as far and take longer to be sure. Your weapon light gives you away.

## Glass

Every window, sliding door, shower screen and the range's glass panel is a `GlassPane` (`scripts/ballistics/glass_pane.gd`):

- **Pieces:** each pane is cut into 6-12 pieces (Voronoi cells of well-spread random points). The pieces tile the pane exactly, and each one is its own "glass" collider.
- **Holes first:** each pane rolls how many hits it takes, 2 to 4. Until then, every bullet that goes through leaves a hole with a spider-web crack on the piece it hit.
- **Then it breaks:** on the last hit, the pieces nearest that hole (50-85% of them) fall out as loose rigid bodies with a crash, a spray of glitter, and a tinkle when they land. The rest stay in the frame, more often the ones along its edge. Shooting a piece that's left knocks it out.
- **Cost:** an unbroken pane draws as one mesh. Loose pieces don't block people or bullets, and the oldest are cleared past 25 in the scene. House glass stays broken; the range panel is whole again 5 s later.

## Shoot house (test level)

Main menu > Test levels > "1995 shoot house": the original fixed layout, kept for the tests. It's a 1995 suburban ranch house built in code (`scripts/levels/shoot_house.gd` on `LevelKit`): 64 x 32 ft with an attached two-car garage, a lawn, driveway, street, a fenced back yard and a deck.

- **Rooms:** kitchen, dining nook, foyer, living room, laundry, two bedrooms and an office along the front; a hallway; then the family room (wood paneling, brick fireplace), a bathroom, a kid's room and the master bedroom with its own bathroom. Builder-grade 1995 details: popcorn ceilings, beige and mauve carpet, almond appliances, oak cabinets, a geese wallpaper border, floral sofas and CRT TVs.
- **Construction is real to bullets:** interior walls are 2x4 and drywall (a .45 goes through), exterior walls are siding, OSB, batts and drywall, interior doors are hollow-core and the front door is solid. Brick, porcelain, appliance steel and the car stop or slow rounds by their material. Windows take a few holes, then break into pieces (see Glass) and stay broken.
- **Doors:** A opens a door away from you and closes it.
- **Performance:** static meshes are merged per material in 5 m cells (`LevelKit.batch_meshes`), about 600 draw calls down to about 200.

## Enemy AI

The shoot house has five armed occupants (`scripts/ai/enemy.gd`, built on `Npc`): "holders" covering the front door and the master bedroom door, "pushers" patrolling the kitchen/dining and family/hall, and a knife man waiting by the kid's-room door. Everyone but the knife man can carry any gun in the game (see Enemy weapons). The HUD counts them down and times you; the house is clear when they're all dead or can't fight.

- **Sight:** a vision cone (almost all round once alert), with line of sight through glass but not walls or closed doors. Awareness builds faster the closer you are and slower if you're crouched.
- **Hearing:** gunshots through walls (close ones give away where you are) and running footsteps within a few meters. A round cracking close by makes them take cover.
- **States:** idle/patrol, then suspicious, investigate, combat, cover, search, and back to idle. Holders hold their spot; pushers come and find you.
- **Shooting:** a reaction delay when they first spot you, then aimed pairs. The error grows with distance, your movement, their own movement, and their wounds (hurt arms, blood loss, pain). They carry real magazines or loose rounds (lootable from the body), reload behind cover and drop the gun when they die. What they carry and how they shoot it: see Enemy weapons.
- **Knife enemies:** they rush you and stab or slash with the same blade model as your Ka-Bar.
- **Crouching:** they duck once they reach cover, and crouch-walk slowly (about 2.5 mph) when they creep up on where they last saw or heard you, or search in the dark. Crouched, their eyes and gun sit 2 ft lower, so low cover hides them.
- **Movement:** a navmesh is baked from the level at load. Doors are on their own physics layer, so paths go through doorways and the AI opens doors on the way. Wounded enemies limp and go down like anyone else, and they still shoot from the floor if their arms work.

## Enemy ranks (`scripts/ai/enemy_rank.gd`)

Hostiles come in ranks. Each rank rolls the same four stats you have (Strength, Stamina, Agility, Marksmanship) somewhere in its range, and adds what only the AI needs:

| Rank | Stats (levels) | Aim (x error) | Reaction | Noticing you | Plate carrier |
|---|---|---|---|---|---|
| Thug | 0-8 | 1.45 | x1.4 slower | x0.8 | 15%, IIIA / III |
| Regular | 6-18 | 1.0 | x1.0 | x1.0 | 35%, any |
| Veteran | 18-32 | 0.75 | x0.8 | x1.15 | 65%, III / III+ / IV |
| Leader | 32-48 | 0.6 | x0.65 | x1.3 | always, III+ / IV |

- Their stats work as yours do. Marksmanship tightens their aim, steadies a long burst and quickens reloads; Agility makes them faster; Strength puts more into a knife; Stamina lets them run longer. Hostiles now get winded running and drop to a jog.
- A leader aims about twice as tight as a thug, reacts faster, spots you sooner and is always in good plates.
- **A level's mix:** 30% thugs, 50% regulars, 20% veterans, then one gun-carrying hostile is promoted to leader (a holder first). `MissionLevel.rank_mix` and `leaders` set this; a faction brings its own mix (see Factions).
- Searching a body tells you its rank ("Hostile - Leader").
- Ranks, stats and armour come from generators of their own, so generated layouts don't change.

## Factions (`scripts/ai/faction.gd`)

Every building is held by somebody. The laptop's mission board says who (three jobs, three different crowds), and Main menu > Test levels has a "Hostiles" button that goes round Random, Mercenaries, Gangsters, Cowboys, Ninjas, Football players, Pirates, Cartel, Nazis and US Army.

| Faction | Guns | Leader's gun | Thug / regular / veteran / leader | Mix | Armour goes in |
|---|---|---|---|---|---|
| Mercenaries | any gun in the game (see Enemy weapons), or a knife | any | Thug, Regular, Veteran, Leader | 30 / 50 / 20 | plate carriers |
| Gangsters (the 1920s mob) | Thompson 36%, Government Model 19%, Mossberg and 1897 riot gun 14%, Python 12%, WWI M1911 11%, sawed-off 8% | Thompson 70%, or a Mossberg or 1911 | Goon, Soldier, Enforcer, Boss | 40 / 45 / 15 | steel-leaf vest |
| Cowboys | Marlin 1894 32%, Python 30%, Model 29 14%, Mossberg and 1897 riot gun 14%, sawed-off 10% | Marlin 55%, Python 45% | Ranch hand, Gunslinger, Outlaw, Gang leader | 25 / 50 / 25 | boiler-iron breastplate |
| Ninjas | MP5 30%, UMP45 24%, MAC-10 18%, 1911 Tactical 14%, Glock 30 14%, all suppressed | MP5 or UMP45 | Initiate, Shinobi, Shadow, Master | 15 / 50 / 35 | lacquered cuirass |
| Football players | shotguns 54% (Benelli M4, Mossberg, Saiga-12K, SPAS-12), pistols 46% (M9, Glock 30, 1911 Tactical, Glock 18): the two formations | Benelli M4 40%, Saiga-12K 40%, 1911 Tactical 20% | Rookie, Starter, All-star, Team captain | 30 / 50 / 20 | shoulder pads |
| Pirates | Mossberg 30%, Python 24%, WWI M1911 18%, Marlin 1894 16%, sawed-off 12% | Python 55%, Mossberg 45% | Deckhand, Buccaneer, Corsair, Captain | 35 / 45 / 20 | boarding cuirass (the captain: a concealed vest) |
| Cartel | AKM 32%, M4A1 13%, Glock 18 13%, Uzi 10%, TEC-9 10%, Saiga-12K 9%, FN FAL 6%, Government Model 4%, Desert Eagle 3% | AKM 40%, Desert Eagle 25%, Government Model 20%, Glock 18 15%, gold-plated | Lookout, Gunman, Hitman, Kingpin | 30 / 45 / 25 | assault carrier (the kingpin: a concealed vest) |
| Nazis (WWII Germans) | Kar98k 45%, MP40 30%, StG 44 25% | MP40 55%, StG 44 45% | Grenadier, Gefreiter, Feldwebel, Hauptmann | 25 / 50 / 25 | steel lame breastplate |
| US Army (WWII) | M1 Garand 50%, Thompson 25%, Government Model 13%, M1897 12% | Thompson 60%, M1 Garand 40% | Private, Private first class, Sergeant, Lieutenant | 25 / 50 / 25 | M12 flak vest |

- **Everyone in the themed factions carries a gun.** The spot a level gives its knife man goes to another gunman.
- **Same people underneath:** ranks, stats and AI are the ones in Enemy ranks. What changes is the mix, the clothes, the guns, the names (on the body, the XP line and the "Gangsters: 5" counter) and a few odds: gangsters and cowboys wear plates 0.6 times as often as their rank usually does, ninjas 0.8 times (leaders always do), cowboys don't carry grenades, and only ninjas (and mercenaries) put optics on. Football players and pirates wear plates 0.6 times as often, the cartel 1.3 times; football players carry 2.2 times the usual grenades, pirates 1.6, the cartel 1.2; football players and the cartel use optics.
- **Football teams:** everyone in a building plays for the same made-up side, one of six (`Faction.TEAMS`, picked by the layout number). Team clothes come in six colours in the same order, each with its own second colour (`GearItem.accents`). A jersey has a number from 1 to 99 on the chest and back (`GearInstance.number`, drawn by `shaders/jersey.gdshader` from `digits.png`, saved with the jersey, shown in its tooltip), and pads worn over it have the same one.
- **Gold-plated guns:** the kingpin's gun has a finish (`InvItem` meta `finish`, `WeaponDB.FINISHES`): its steel is repainted gold wherever the gun's shown, it's called "Gold-plated AKM", its square in the backpack is gold, it's worth $3,500 more, and it's saved that way. It shoots like any other.
- **Treasure** (`Faction.TREASURE`): a duffel of cash has one to three rolls ($500 each) in it. A treasure chest often has a roll or two, and one in twenty has a gold bar ($60,000).
- **Pirates don't shave:** seven in ten have a full beard (`Faction.groom`).
- **Clothes come as whole looks** (`Faction.LOOKS`), so a suit's trousers match its jacket and a ninja is one colour. When a hostile is promoted he changes into a leader's look, and what was in his pockets moves with him. If nothing he wears holds a magazine he puts on a shoulder holster or violin case, a gun belt or saddlebags, a sash or a bundle, a hand warmer or team bag, a pirate's sash or treasure chest, a thigh rig or duffel.
- **All of it is loot**: 69 pieces you can take off a body and wear. Each kind of faction armour takes the same 10 x 12 in plates as a plate carrier (Sunday Best counts them as one).
  - **Gangsters (11):** fedora, newsboy cap, double-breasted suit jacket, suit trousers, waistcoat, overcoat, silk tie, shoulder holster, Oxfords with spats, violin case, steel-leaf vest.
  - **Cowboys (12):** outlaw hat, western shirt, leather vest, duster, serape, jeans and chaps, gun belt, shell bandolier, neckerchief, riding boots and spurs, saddlebags, boiler-iron breastplate. They wear the older cowboy hat, cowboy boots, bandana and jeans too. The outlaw hat counts for the Cowboy quirk.
  - **Ninjas (10):** shinobi hood, cloth mask, lacquered war mask, jacket, trousers, tabi boots, arm wraps, sash, straight sword (worn, not drawn) with a bundle, lacquered cuirass.
  - **Football players (10):** helmet with a cage (a costume: it stops nothing), jersey, pants and team socks, cleats, receiver gloves, eye black, hand warmer (holds magazines), shoulder pads, varsity jacket, team bag.
  - **Pirates (15):** tricorn, captain's hat, head scarf, eyepatch (you can see fine), sea shirt, waistcoat, captain's coat, canvas breeches, sea boots, buckle shoes, sash with two seized flintlocks, cutlass on a baldric (worn, not drawn), parrot, treasure chest, boarding cuirass.
  - **Cartel (11):** skull balaclava, gold aviators, printed silk shirt, gold chains, radio headset, assault carrier (plates and four magazine pouches), concealed vest (goes under a shirt), thigh rig, trophy buckle belt, ostrich boots, duffel of cash. They mix it with combat clothes, jeans, polos and caps.
  - **Nazis (11, plus the shared two):** in field grey, with plain uniforms and no insignia. M35 steel helmet (sometimes whitewashed), M43 field cap, officer's peaked cap, M36 field tunic (dark green collar), greatcoat, marching boots, rifleman's belt kit (two triple pouches, Y-straps, bread bag, canteen, gas-mask can, spade, bayonet), MP40 belt kit, cowhide pack, steel lame breastplate (Sappenpanzer style, takes plates).
  - **US Army (7, plus the shared two):** in olive drab. M1 helmet with netting, garrison cap, M41 field jacket, leggings and service shoes, M1923 cartridge belt with suspenders and canteen, musette bag with an e-tool, M12 flak vest (canvas over steel, takes plates). Some are in olive flannel shirtsleeves.
  - **Both:** wool field trousers and binoculars (leaders). The steel helmets stop handgun rounds and buckshot to the head, like the night vision helmets.
- **Looking them over:** Main menu > Model viewer has a regular and a leader of each at the end of the list (LB from the top). X dresses them again; what they're wearing is listed by name.
- **Layouts don't change:** the level's generator makes the same draws whoever's in the building, so a layout has its people in the same places.
- **Adding a faction:** an entry in `Faction.FACTIONS`, its looks in `LOOKS`, its gear in `GearDB`.
- **The models:** `python3 tools/blender/faction_gear_build.py assets/characters/base/body.blend assets/gear [ids]` (gangsters, cowboys, ninjas) and `faction_gear_more.py` the same way (football players, pirates, cartel), `ww2_gear_build.py` too (the WWII pair), icons with `render_icons.py . gear [ids]`. Clothes are cut along planes for clean hems and lapels, coats have skirts that swing with the thighs, and the detail texture's blue channel is a third colour (`GearItem.trim`: brass, steel, pearl). The cloth shader gained pinstripes, serape stripes and printed silk. The jersey numerals: `python3 tools/textures/make_digits.py .`

## Enemy weapons (`scripts/ai/enemy_arms.gd`)

Hostiles can spawn with any gun in the game. `Enemy.setup(rng, with, role)` takes `"knife"`, `"pistol"` (a sidearm), `"gun"` (anything, rolled by `EnemyArms.roll`) or a WeaponDB id for that exact gun. Every generated level and the shoot house now send `"gun"` (and the knife man a knife). A gun added to WeaponDB later shows up on hostiles without touching the AI.

- **The newer guns** are in the roll too, by kind (the TEC-9 and the sawed-off among the sidearms); the M60 turns up about a third as often as another rifle and the Desert Eagle half as often as another pistol.
- **The roll:** by kind, then evenly among the guns of that kind: pistols 45% (the three 1911s, Glock 30, Glock 18, M9, Python, MAC-10), SMGs 20% (MP5, UMP45), shotguns 12%, rifles 23% (M4A1, M16A2, SCAR-L, AKM, M14, FN FAL, and the Remington 700 at about a third of an even share, so the sniper is rare). The shares are `EnemyArms.KIND_SHARE` and `RARE`.
- **The gun:** built loaded (full magazine, one chambered; a tube, box magazine or cylinder full) with a random load for its calibre, now and then an optic on guns that take one. Spares in their pockets match the gun: one or two magazines, or loose rounds for tube guns and the revolver. Searching the body gets all of it, and the gun lies where it fell with the rounds still in it.
- **How they handle it** (all read from the gun's own data, `EnemyArms.profile`):
  - **Pistols** fire aimed pairs, as before. The Python fires singles half a second apart.
  - **Automatics** (M4A1, AKM, MP5, UMP45) fire 3 to 6-round bursts at the gun's rate of fire; the M16A2 fires three-round bursts. The muzzle climbs through a long burst, so later rounds go wide. The MAC-10 sprays 4 to 8 rounds and is the least accurate.
  - **Pump shotgun:** one shell, then a pause to work the pump. A load throws all its pellets (nine for 00 buck). A semi-auto shotgun fires pairs and triples.
  - **Bolt rifle:** one shot every couple of seconds, and the best aim of anything they carry, even at range.
  - **Reloading:** a magazine takes about 2.3 s for a pistol, 2.7 s for the rest. A tube or cylinder takes about half a second a round (the Python less) from the loose rounds in their pockets, up to 4 s. Holders and some pushers still duck into cover to do it.
  - **Holding it:** the pistol hold for sidearms (including the MAC-10), in the shoulder for everything else, folding stocks pulled out (see Characters: Holding a gun). At ease on patrol, ready while they search, aimed when they've seen you. Its shot sound is the gun's own, and the flash comes from the muzzle.
- **Levels don't shift:** the level's own random numbers take the same four draws whatever a hostile carries, and the gun comes from a generator of its own, so a layout comes out the same either way.
- **Test:** `enemy_arms_test` (below) spawns one of every gun and checks it all.

## Your body

You have the same hitboxes, DamageModel, wounds and bleeding as everyone else (`Vitals`). Hurt legs slow you and stop you sprinting. Hurt arms, pain and blood loss widen your spread and shake your aim. Losing blood greys out your vision, and at 40% lost you die. The HUD shows a body diagram (bottom left) with your bleed status and blood level.

D-pad up treats you with what you carry (with a night vision helmet on: tap; hold flips the goggles), taking a few seconds with no shooting meanwhile. (All of them: "Pine Creek Drug" under Strip mall.) The IFAK stops every bleed (arterial too), the car kit bandages light bleeds and gives +15 HP, and painkillers dull the pain for 2 minutes. You start with an IFAK in your pocket. When you die, your body ragdolls, the camera pulls back, and you can choose A to try again or Y for the main menu.

## Workbench, field swaps and parts loot

**Gun work rules** (when you're playing a character; Test levels stay free):

- **Anywhere, by hand:** things on a rail or a quick-detach mount (optics, the flip-up rear sight, the M4's carry handle, weapon lights), suppressors, and magazines. On a mission a part swap takes **3 seconds**, during which the inventory is busy and can't be closed. At home it's instant.
- **Workbench only:** barrels, handguards, stocks, forends, muzzle devices that need a wrench (flash hiders, the brake), the heat shield, the side saddle, and 1911 internals (barrels, grips, sights, rail).
- The **workbench** is in the stash house basement. A on it opens the inventory as a workbench, where anything comes off or goes on. The inventory tells you which rules apply, and why a swap was refused.
- `WeaponDB.field_swappable(item)` decides: part types in `FIELD_TYPES`, or `field = true` on the part (the suppressors).

**Parts as loot**

- About one body in seven carries a gun part (`Npc.PART_CHANCE`; rolled on its own generator so it never changes a generated layout).
- Every mission has one or two **supply caches** (a hard case on the floor where a hostile starts): 40% of the time a long gun (an MP5, a UMP45, an M4, an AKM, a Mossberg, a Benelli M4 or a Remington 700, partly loaded, sometimes already fitted with an optic, light, pistol-grip stock or side saddle) with ammunition, otherwise now and then a MAC-10 and a spare magazine, plus 1-3 parts, some ammunition and maybe a med kit. The same layout always has the same caches.
- `WeaponDB.LOOT_PARTS` weights the parts: ribbed handguards and flash hiders are common, red dots and the 20 in barrel uncommon, the 4x scope and suppressors rare.

## Mossberg 500 parts

The 500's barrel, stock and forend are real parts now (its standard ones are pieces of its own model; the new ones are built in gun space by `tools/blender/m500_parts_build.py`). On the range "Gun parts" bench:

| Part | Weight | Effect |
|---|---|---|
| 18.5 in barrel, stock | 1.65 lb | - |
| 20 in barrel | 1.79 lb | 20 in for the ballistics (a little more velocity), ergonomics -2, muzzle 1.5 in further out |
| Heat shield (on either barrel) | 0.2 lb | ergonomics +1 |
| Standard stock | 0.99 lb | - |
| Pistol-grip stock | 1.15 lb | ergonomics +3, recoil -6%; first-person hands on the pistol grip (`arms_shotgun_pg.glb`) |
| Ribbed forend, stock | 0.33 lb | - |
| Weapon-light forend | 0.79 lb | built-in light (D-pad down); it moves with the pump; ergonomics -2 |
| Side saddle | 0.22 lb | carries 6 shells on the left of the receiver |

- **Side saddle:** with the tube full, X fills the saddle from your pockets. Reloading the tube takes from the saddle first, 30% faster per shell. The shells show on the gun in their hull colours and are saved with it.
- The forend slot rides the pump (`parent = "Forend"`); the ribbed forend's mesh is hidden but its node keeps moving (`model_mesh_only`). A part can bring its own first-person arms (`arms`) and move the muzzle (`muzzle_z`); a built-in light says where it shines from (`beam_at`).
- The gun's own weight is now 1.71 kg plus its parts (3.06 kg as it comes).
- Models: 20 in barrel 190 tris, heat shield 256, pistol-grip stock 188, light forend 670, side saddle 332.

## MP5 parts

The MP5's handguard and stock are real parts (the slim handguard and fixed stock are pieces of its own model; the new ones are built in gun space by `tools/blender/mp5_parts_build.py`). All four are on the range "Gun parts" bench and turn up as loot.

| Part | Weight | Effect |
|---|---|---|
| Slim handguard, stock | 0.2 lb | - |
| Weapon-light handguard | 0.66 lb | built-in light in its nose (D-pad down), pressure pads; ergonomics -2 (fatter) |
| Fixed stock (A2), stock | 0.71 lb | - |
| Retractable stock (A3) | 1.46 lb | the gun takes 3x2 in your gear instead of 4x2; ergonomics +2, recoil +6% (thin cheek weld); 6.3 lb all together, like the real A3 |
| Claw mount | 0.4 lb | clamps on the receiver notches (field swap, no tools); a Picatinny rail 2.4 in over the bore for the red dot, holo or 4x. See-through: the irons still work under it |
| 3-lug suppressor | 0.79 lb | 7.9 in long, field swap; about 35% as loud, no flash, recoil -10%, ergonomics -6, one square longer |

- **Suppressed 9 mm:** 124gr and 115gr leave the MP5 supersonic, so the bullet still cracks: 35% as loud. 147gr subsonic has no crack: about 21% as loud, with its own quieter sound (just the "thup" and the bolt). (A can can have a quieter figure for loads under 1,125 fps from that barrel; the .45 can's 30% already assumes subsonic .45.)
- **Optics on the claw mount sit high** (the holo's window is 4.2 in over the bore), as on the real gun.
- The gun's own weight is now 2.13 kg plus its parts (2.54 kg as it comes).
- **Loot MP5s:** 30% come with an A3 stock, 25% with a claw mount and an optic, 20% with the light handguard, a few with the can.
- Models: suppressor 440 tris, A3 stock 228, claw mount 276, light handguard 400.

## AKM parts

The slant brake is a piece of the gun's own model; the can and the side mount are built in gun space by `tools/blender/akm_parts_build.py`. Both are on the range parts bench and turn up as loot.

| Part | Weight | Effect |
|---|---|---|
| Slant brake, stock | 1 oz | recoil -8%: the gas pushes the muzzle down and left against the climb |
| 7.62x39 suppressor | 1.2 lb | 7.5 in, 1.8 in across, on the 14x1 left-hand thread in place of the brake (field swap); ball still cracks (supersonic): about 40% as loud; with **US subsonic** about 22% and just a thump and the action (`shot_762_supp_sub`); no flash, recoil -15%, ergonomics -8, one square longer |
| Side-rail optic mount | 0.55 lb | clamps on the dovetail down the left of the receiver (field swap) and holds a Picatinny rail 1.7 in over the bore, above the top cover: the red dot, holo or 4x. The optic sits high, as on a real side mount; the irons are under it |

- New sounds (`tools/audio/synth_sfx.py`): `shot_762` (between the 5.56 and the .308, with the carrier's clunk), `shot_762_supp`, `shot_762_supp_sub`.
- A rig's `selector_angles` sets how far the selector turns for each mode (the AK's lever moves a notch, not a quarter turn).

## Glock 30 parts

The stock barrel and the optic cut's cover plate are pieces of the gun's own model; the threaded barrel and the adapter plate are built in gun space by `tools/blender/glock30_parts_build.py`, the pistol dot by `optics_build.py`. All three are on the range parts bench and turn up as loot.

| Part | Weight | Effect |
|---|---|---|
| Barrel, 3.78 in, stock | 3.9 oz | - |
| Threaded barrel, 4.35 in | 4.4 oz | sticks out 0.6 in past the slide, cut .578-28 for the **.45 suppressor** (the 1911's can); a little more speed. Workbench |
| Cover plate, stock | 0.3 oz | fills the optic cut |
| Optic adapter plate | 0.7 oz | screws into the optic cut (workbench) and takes the pistol dot |
| Pistol red dot (3.25 MOA) | 1.2 oz | open-emitter dot on the plate, rides the slide; its window is 0.55 in over the plate, the stock irons sit below it. Only goes on a plate cut for it (a slot's `ids`, the part's `needs_ids`), and rifle optics don't go on the plate |

## MAC-10 parts

Built in gun space by `tools/blender/mac10_parts_build.py`; the stock is a piece of the gun's own model. All of them are on the range "Gun parts" bench; the strap, mount and can turn up as loot.

| Part | Weight | Effect |
|---|---|---|
| Wire stock, stock | 0.66 lb | folded: nothing; pulled out (Y on it in the gun's parts): recoil -35%, ergonomics -4, one square longer, shouldered aim. Workbench to take off |
| Suppressor | 1.2 lb | the long Sionics-style can, 11.5 in, 2.1 in across, screws on the thread (field swap); about 25% as loud, no flash, recoil -15%, ergonomics -8, two squares longer |
| Strap | 0.09 lb | a nylon loop from the hook under the barrel to the guard (field swap); your left hand goes through it (its own arms): recoil -12%, ergonomics +4 |
| Rail mount | 0.31 lb | clamps on the receiver's sides and bridges over the knob (field swap); a Picatinny rail 2 in over the bore for the red dot, holo or 4x. See-through: the irons still work under it |

- A part's `fold` values (a folding stock) replace its own while the item has meta `extended`, including `model_node` (the other piece of the model is shown) and `view` (first-person poses over the rig's: `WeaponDB.view_pose`). `WeaponDB.toggle_fold` flips it; the inventory refuses if the longer gun wouldn't fit where it's lying.
- The rig's `open_bolt` makes the bolt rest back and run forward to fire (`Firearm._animate`).
- **Loot MAC-10s:** 35% have the strap on, 15% the can.
- Models: suppressor 1,036 tris, strap 128, rail mount 348.

## M4 handguards and muzzle devices

The M4's furniture is real parts now. The ones it comes with (quad rail, six-position stock, A2 birdcage, carry handle) are pieces of its own model and vanish when you take them off (`model_node`); the new ones are their own models. On the range "Gun parts" bench:

| Part | Weight | Effect |
|---|---|---|
| Quad rail (RIS), stock | 0.64 lb | light slot underneath |
| Ribbed M4 handguard | 0.44 lb | ergonomics +3, no light slot |
| Polymer M-LOK handguard | 0.33 lb | ergonomics +5, rail section underneath for a light |
| A2 birdcage, stock | 0.13 lb | - |
| Three-prong flash hider | 0.15 lb | a third of the flash |
| Muzzle brake | 0.20 lb | 22% less recoil, 25% louder, bigger flash |
| 5.56 suppressor (6.3 in) | 0.99 lb | 40% as loud, no flash, recoil -15%, ergonomics -8, gun one cell longer. The bullet still cracks: 5.56 is supersonic |

- Muzzle devices thread on at the barrel's shoulder; the muzzle flash moves to the tip of whatever is on there, or to the end of the barrel with nothing on (it still works).
- No handguard: the gun isn't usable (you'd be holding the barrel).
- Models: `tools/blender/m4_parts_build.py` (ribbed handguard 144 tris, M-LOK 136, three-prong 180, brake 108, suppressor 224).

## Long range

Past the close lanes the shooting range opens into a field out to a berm beyond 1,000 yd (thin fog: about 58% of the light gets through at 1,000 yd).

- **Steel:** IPSC-style silhouettes hang on chains at 200, 300 and 500 yd (18 x 30 in) and at 800 and 1,000 yd (a third bigger), painted white. Each has a mark on the firing line between the close lanes; stand on it and the line of fire is clear.
- **Hits:** the plate swings back on its chains, and it rings. The ring travels at the speed of sound, so far off you see the swing first and hear it later: 0.5 s at 200 yd, 2.7 s at 1,000 yd (`scripts/levels/steel_target.gd`; reactive targets hook into impacts through the collider meta `shot_target`).
- **Distance boards** every 100 yd on the right of the line of fire, with a painted line across. Each target's distance is on a board beside it, readable through the scope.
- **Holdover** with the R700 (M118LR, 100 yd zero): about 10.5 mils at 1,000 yd. Read the rest off the mil-dots by trial: watch for the swing.

## Optics

The M4's carry handle comes off the flat-top rail. In its place goes an optic, and behind it a flip-up rear sight (BUIS) if you want backup irons. The carry handle covers the BUIS spot, so it's one or the other. With the carry handle off and nothing on, you only have the front post: aimed shots are less accurate.

Range "Gun parts" bench:

| Optic | Magnification | Reticle | Weight | Notes |
|---|---|---|---|---|
| Micro red dot | 1x | 2 MOA dot | 0.24 lb | lower-1/3 co-witness: the front post shows low in the window |
| Holographic (EXPS3-style) | 1x | 68 MOA ring + 1 MOA dot | 0.71 lb | 1.2 x 0.8 in window under a hood, 1.74 in over the rail, ergonomics -3 |
| 4x32 prism | 4x, 7 degree field | lit chevron, holdover bars for 300-600 m | 0.99 lb | 1.5 in eye relief, slower to aim, ergonomics -6 |
| 3.5-10x40 tactical scope | 3.5x-10x (5.7-2 degree field) | mil-dot, first focal plane | 1.37 lb | in 30 mm rings, 3.6 in eye relief, 2 in over the rail, ergonomics -8 |
| Flip-up rear sight | - | aperture | 0.13 lb | folds flat when an optic is on |

- **Where your eye goes:** aiming puts your eye on the sight: behind the irons, on a red dot's axis (1.57 in over the rail, 2.77 in over the bore), or at a scope's eye relief. `WeaponDB.sight(gun)` works it out from the build.
- **Red dot / holographic:** the reticle is drawn on the glass at infinity (`shaders/reticle_lens.gdshader`), so it stays on the target wherever your eye is, and the edge of the window cuts it off if you look in from the side. It's never drawn smaller than about a pixel, so a 2 MOA dot doesn't vanish on the Thor's screen.
- **Magnified scopes** have two modes (Settings: *Scopes*):
  - **Zoom** (default): the whole view zooms to the scope's magnification, with the scope's round field of view and reticle drawn over it. The gun model is hidden once you're fully on the scope. Cheap.
  - **Picture-in-picture:** the view stays at the normal 1.5x aiming zoom and the magnified picture is drawn inside the eyepiece by a second camera (384 px). Move your eye off-centre and the dark ring closes in. Costs a second render while you aim, nothing when you don't.
  - Either way, looking around through a scope is slowed by the magnification, so the picture moves at the same speed as on the irons.

- **Variable scopes** (the 3.5-10x): while aiming, D-pad left/right turn the power down/up in six steps (3.5, 4.3, 5.3, 6.6, 8.1, 10x), with a click. Not aiming, the D-pad picks loads as usual. The HUD shows the power. The setting stays with the scope until the game is closed.
- **Mil-dot reticle:** a fine black cross with 0.25 mil dots 1 mil apart out to 4 mils each way, then heavy half-mil posts. It's in the first focal plane, so it measures true at every power: 1 mil is 3.6 in at 100 yd, 10.8 in at 300 yd. Use it for holdover (the rifle's zeroed at 100 yd with M118LR) and for ranging (a 6 ft man who's 2 mils tall is 1,000 yd away).
- **Scope picture size (zoom mode):** the view closes in until the scope's true field of view fills 85% of the screen's height (`Player.SCOPE_FILL`). You see exactly what the scope shows (5.7 degrees across at 3.5x, 2 degrees at 10x), as big as the Thor's screen allows; a scope's eyepiece only shows about 20-28 degrees, which at true size was a small circle a quarter of the screen high. This applies to every magnified optic in zoom mode (the 4x prism too). Looking around is slowed to match. Picture-in-picture is unchanged.

Models: `tools/blender/optics_build.py` (red dot 226 tris, holographic 250, prism 682, BUIS 132, 3.5-10x scope 1,450).

## Guns, knives and attachments (WeaponDB)

Weapons are inventory items. You have three weapon slots: Primary (for long guns), Holster and Sheath. Enemies have the same slots and drop their weapon on death, magazine, chambered round and parts included. Guns lie on the floor as their models; A picks one up, straight into an empty slot. Y cycles through what you carry, or leaves you unarmed if you carry nothing.

Everything is data in `scripts/weapons/weapon_db.gd`:
- **Adding a gun** is one `WEAPONS` entry: kind, slot, caliber, action, rpm, barrel length, weight, size, ergonomics, recoil, accuracy, model, sound and slots. Each slot lists the part types it accepts, whether it's required, the default part, the attach point and the model node it rides on (e.g. the slide).
- **Adding an attachment** is one `PARTS` entry plus a model (`tools/blender/parts_build.py`). A part can change weight, size, ergonomics, recoil, barrel length (which sets velocity), loudness, aim speed, glowing sights, a light, muzzle length, muzzle flash and the gunshot sound. It can also bring slots of its own.
- **Builds are a tree**, like Tarkov. The 1911's threaded barrel brings a muzzle slot for the suppressor, and the rail adapter brings a tactical slot for the light. Magazines plug into a slot that accepts a magazine family, so the same well takes 7- and 8-round 1911 magazines.
- **Stats:** `WeaponDB.stats(gun)` adds up the whole build. `WeaponDB.assemble(gun, model)` builds the part models on the first-person gun, the third-person gun, enemy guns and guns lying on the floor.

In the inventory, drop a magazine or part on a gun (in a grid or in your holster) to fit it; a magazine swaps with the one inside. Y on a gun opens it up: the slot tree with the totals (weight, ergonomics, recoil, barrel length and velocity, loudness). Required parts (barrel, grips, sights) can only be swapped, not left empty. A longer gun (with a suppressor) takes more squares.

1911 parts so far (the range's "Gun parts" bench): a threaded 5.5 in barrel, a .45 suppressor, a dust-cover rail adapter, an M3-style weapon light, wraparound rubber grips, rosewood, WWI walnut and G10 grips, GI, Novak-style and tritium night sights, and 8-round magazines.
- **Suppressor:** shots are about 30% as loud. Enemies hear them at about a third of the distance, there's no muzzle flash, and recoil is 12% softer, but the gun is slower to handle.
- **Light:** D-pad down turns it on; hold D-pad down for the bullet-path readout.

**M4A1:** you start with one on the sling (30 rounds of M193, one chambered). Its slots are the handguard, the stock, the flat-top upper rail (carry handle or an optic), a flip-up rear sight spot at the back of that rail, the muzzle thread and a STANAG magazine well. See *M4 handguards and muzzle devices* below. The range's supply crate has 30-round magazines of M193, M855 and M856, empties and loose rounds; the parts bench has a spare M4. STANAG magazines are 1x2, so carry spares in a chest rig.

