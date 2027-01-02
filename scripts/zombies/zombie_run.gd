class_name ZombieRun
extends Node
## Zombies mode: the director of one run. MissionLevel adds it (instead of the map's
## own hostiles) when the job says `zombies`, on any of the existing maps.
##
##   - You start inside, in the room nearest where a job would have put you, with the
##     Zombies kit (ZombieKit.start_kit: a 1911, a knife, two grenades) and 500 points.
##     Your own kit is at home. Every new round makes your grenades up to two again.
##   - Rounds: each has more of the dead than the last, tougher, and faster from round 3.
##     At most MAX_ALIVE are up at once. They come in from outside through boarded
##     doorways and windows (Barricade), or up out of the floor in a room you can't see.
##   - Points: 10 a hit, 60 a kill, 100 for a headshot, 130 with the knife, 10 a board
##     you put back. They buy guns off the walls (WallBuy), a roll of the MysteryBox,
##     the machines' perks and the upgrade bench (ZombieMachine).
##   - Power-ups (PowerUp) drop now and then.
##   - Hits you take heal by themselves once they've left you alone for a few seconds.
##   - After every fifth round the exfil opens for a while: leave with full pay
##     (Profiles.zombies_end), or stay. Go down and the run's over, for half.

const MAX_ALIVE := 10
const EXFIL_EVERY := 5
const INTRO_TIME := 8.0
const BREAK_TIME := 10.0
const EXFIL_TIME := 40.0
const BODY_TIME := 10.0               ## s a body lies there before it's cleared away
const REGEN_DELAY := 5.0              ## s without being hit before you start to mend
const REGEN_HP := 14.0                ## HP a second
const DROP_CHANCE := 0.04
const DROPS_PER_ROUND := 4
const POWER_TIME := 30.0
const MAX_BARRICADES := 12
const WINDOW_GAP := 3.5                ## Boarded windows are at least this far from each other and from a boarded door.
const MAP_WAIT_MS := 10000            ## setup(): how long it waits for the level's walking map to answer.
const MACHINE_LAYER := 128            ## Physics layer 8: the box and the machines (the player only).
const COUNTS := [6, 8, 13, 18, 24, 27, 28, 28, 29, 33]
const HIT := 10
const KILL := {head = 100, knife = 130, body = 60, blast = 60}
const BOUNTY := 150                    ## A headshot kill with the Bounty perk.
const BOX_CHEAP := 650                 ## The box for a High Roller.
const VOLATILE_CHANCE := 1.0 / 6.0
const VOLATILE_REACH := 8.0 * 0.3048
const BUY_RADIUS := 40.0               ## Rooms this near the start get things to buy (a mall's a long walk).
const SPOT_GAP := 1.9                  ## No two things to buy nearer each other than this.
const SPOT_GAP_TIGHT := 1.35           ## ... unless the place is too small for all of them otherwise.
const WALL_STEP := 0.7                 ## _wall_spots: how far apart along a wall it looks,
const WALL_STEPS := 7                  ##   and how many steps each way from the middle.

var level: MissionLevel
var player: Player
var rng := RandomNumberGenerator.new()
var round_no := 0                     ## The round being fought (0 before the first).
var rounds_done := 0                  ## Rounds survived.
var phase := "intro"                  ## "intro", "round", "break"
var phase_t := INTRO_TIME
var points := 0
var earned := 0                       ## Every point made this run.
var kills := 0
var headshots := 0
var to_spawn := 0
var zombies: Array[Zombie] = []       ## The ones that are up.
var barricades: Array[Barricade] = []
var wall_buys: Array[WallBuy] = []
var machines: Array[ZombieMachine] = []
var box: MysteryBox
var perks := {}                       ## The machines' perks you own (the same dictionary as Player.run_perks).
var last_stands := 0                 ## Times Last Stand's been bought.
var insta_t := 0.0
var double_t := 0.0
var exfil_open := false
var over := false
var vaults := 0                       ## Times one's climbed in through a window.
var requeued := 0                     ## Ones that got nowhere and were sent round again (tests watch it stays low).
var start_at := Vector3.ZERO
var reach: Array = []                 ## The level's rooms the dead can walk to and from (where things go, where they rise).
var drops: Array[PowerUp] = []
var _map_ready := true
var _spawn_t := 0.0
var _drops := 0
var _hurt_t := 99.0
var _bodies: Array = []               ## [zombie, seconds left]
var _hit_frame := -1
var _nuking := false
var _check_t := 0.0
var _panel: Label
var _banner: Label
var _banner_t := 0.0
var _groan_audio: AudioStreamPlayer3D
var _groan_ms := 0


## Build the run into the level: where you start, the boards, what there is to buy. Call
## once the level's player, HUD and navmesh exist.
func setup() -> void:
	player = level.player
	rng.seed = hash(str(level.layout_seed) + "zombies")
	points = int(player.perks.pick("pocket_change", 1000, ZombieKit.START_POINTS))
	perks = player.run_perks
	# (Two physics frames, so the level's colliders are there to cast rays at.)
	await get_tree().physics_frame
	await get_tree().physics_frame
	# (And until the level's walking map has been taken in: the run asks it what joins up.)
	var map := level.get_world_3d().navigation_map
	# (It's built in the background: for a few frames after the bake every question gets (0, 0, 0).)
	var probe: Vector3 = level.rooms.values()[0] if not level.rooms.is_empty() else level.player_start
	# (By the clock, not in frames: it's a thread's work, and a big school on a busy machine takes a while.)
	var t0 := Time.get_ticks_msec()
	_map_ready = false
	while Time.get_ticks_msec() - t0 < MAP_WAIT_MS:
		if NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_closest_point(map, probe) != Vector3.ZERO:
			_map_ready = true
			break
		await get_tree().physics_frame
	if not is_instance_valid(player) or not is_instance_valid(level):
		return
	_pick_start()
	reach = level.rooms.values().filter(func(r: Vector3): return r == start_at or _walkable(r))
	if reach.is_empty():
		reach = level.rooms.values()
	_build_barricades()
	_place_buyables()
	_build_hud()
	player.collision_mask |= MACHINE_LAYER
	player.vitals.arcade = true
	player.vitals.hurt.connect(func(_i): _hurt_t = 0.0)
	player.vitals.treated.connect(func(t: String):
		if t == "LAST RITES.":
			nuke.call_deferred())
	if player.perks.has("trunk_gun"):
		ZombieKit.give_gun(player, "m500")
	if player.perks.has("spare_coffin"):
		perks["last_stand"] = true
		player.vitals.last_stand = true
	_groan_audio = AudioStreamPlayer3D.new()
	_groan_audio.unit_size = 9.0
	_groan_audio.max_distance = 45.0
	_groan_audio.volume_db = -4.0
	var path := "res://assets/audio/zombie_groan.wav"
	if ResourceLoader.exists(path):
		_groan_audio.stream = load(path)
	add_child(_groan_audio)


# ------------------------------------------------------------------ the place

## Inside, on the ground floor, in the room nearest where a job would have started you.
func _pick_start() -> void:
	var best := Vector3.INF
	var best_d := INF
	for spot: Vector3 in level.rooms.values():
		if spot.y > level.floor_y + 1.2 or spot.y < level.floor_y - 0.6:
			continue
		if not level.indoor_zones().is_empty() and not level.is_indoor_point(spot + Vector3(0, 1.0, 0)):
			continue
		if not _on_map(spot):
			continue         # (a neighbour's house: the dead can't walk there)
		var d := spot.distance_to(level.player_start)
		if d < best_d:
			best_d = d
			best = spot
	if best == Vector3.INF:
		best = player.global_position
	start_at = best
	player.global_position = best + Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO


## Is there floor the dead can walk on here (the level's navmesh, within a step)?
func _on_map(p: Vector3) -> bool:
	if not _map_ready:
		return true              # (it never answered: better everything everywhere than nothing at all)
	var q := NavigationServer3D.map_get_closest_point(level.get_world_3d().navigation_map, p)
	return Vector2(q.x - p.x, q.z - p.z).length() < 0.7 and absf(q.y - p.y) < 0.7


## Can the dead walk from here to where you start? Some of a level is off their map
## (the houses next door), and nothing of the run goes there.
func _walkable(p: Vector3) -> bool:
	if not _map_ready:
		return true
	if not _on_map(p):
		return false
	var map := level.get_world_3d().navigation_map
	# (As far a search as the dead themselves make: the default one gives up partway across
	# a four-floor store.)
	var q := NavigationPathQueryParameters3D.new()
	q.map = map
	q.start_position = p
	q.target_position = start_at
	q.path_search_max_polygons = 16384
	var res := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(q, res)
	var path := res.path
	if path.is_empty():
		return false
	var end := path[path.size() - 1]
	return Vector2(end.x - start_at.x, end.z - start_at.z).length() < 1.0 and absf(end.y - start_at.y) < 1.0


## Which way is outside through an opening at `p` (chest height) with normal `n`:
## +1 along n, -1 against it, 0 if it isn't an outside opening.
func _outside(p: Vector3, n: Vector3) -> int:
	var a := level.is_indoor_point(p + n * 0.9)
	var b := level.is_indoor_point(p - n * 0.9)
	if a == b:
		return 0
	return -1 if a else 1


func _floor_under(p: Vector3) -> float:
	var space := level.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.2, p + Vector3.DOWN * 1.5, 1))
	return (hit.position as Vector3).y if not hit.is_empty() else INF


func _standing_room(at: Vector3) -> bool:
	return level._clear_box(Transform3D(Basis(), at + Vector3(0, 0.95, 0)), Vector3(0.5, 1.5, 0.5))


## Boards over the outside doorways (the doors are gone) and over some ground-floor
## windows (the glass is gone), MAX_BARRICADES at most, spread round the building.
func _build_barricades() -> void:
	if level.indoor_zones().is_empty():
		return
	var doors: Array = []
	var windows: Array = []
	for d: Door in get_tree().get_nodes_in_group("door"):
		if not level.is_ancestor_of(d) or d.broken:
			continue
		var c := d.global_position
		if c.y > level.floor_y + 1.0 or c.y < level.floor_y - 0.6:
			continue
		var n := d.global_transform.basis.z
		n = Vector3(n.x, 0.0, n.z).normalized()
		var side := _outside(c + Vector3(0, 1.0, 0), n)
		if side != 0 and _walkable(c + n * 0.8) and _walkable(c - n * 0.8):
			doors.append({at = c, out = n * float(side), w = d.width, top = d.height, sill = 0.0, node = d, window = false})
	for g: GlassPane in level.find_children("*", "GlassPane", true, false):
		var c := g.global_position
		var bottom := c.y - g.size.y / 2.0
		if g.size.x < 0.6 or g.size.x > 2.2 or g.size.y < 0.6:
			continue
		if bottom < level.floor_y + 0.35 or bottom > level.floor_y + 1.3:
			continue         # one you could climb through, on the ground floor
		var n := g.global_transform.basis.z
		n = Vector3(n.x, 0.0, n.z).normalized()
		var side := _outside(Vector3(c.x, level.floor_y + 1.0, c.z), n)
		if side == 0:
			continue
		var out := n * float(side)
		var flat := Vector3(c.x, level.floor_y, c.z)
		var y_in := _floor_under(flat - out * 0.8)
		var y_out := _floor_under(flat + out * 0.8)
		if y_in == INF or y_out == INF or absf(y_in - y_out) > 0.7 or bottom - y_in > 1.3:
			continue
		var p_in := Vector3(flat.x, y_in, flat.z) - out * 0.8
		var p_out := Vector3(flat.x, y_out, flat.z) + out * 0.8
		if not _standing_room(p_in) or not _standing_room(p_out):
			continue         # a bed under it, a hedge outside it
		if not _walkable(p_in) or not _walkable(p_out):
			continue         # the house next door
		windows.append({at = Vector3(c.x, y_in, c.z), out = out, w = g.size.x + 0.06, top = c.y + g.size.y / 2.0 + 0.03 - y_in,
			sill = bottom - 0.03 - y_in, node = g, window = true, p_in = p_in, p_out = p_out})
	for list: Array in [doors, windows]:
		for k in range(list.size() - 1, 0, -1):
			var j := rng.randi_range(0, k)
			var tmp = list[k]
			list[k] = list[j]
			list[j] = tmp
	var chosen: Array = []
	for o: Dictionary in doors:
		if chosen.size() < MAX_BARRICADES - 2:
			chosen.append(o)
	for o: Dictionary in windows:
		if chosen.size() >= MAX_BARRICADES:
			break
		var clear := true
		for c: Dictionary in chosen:
			if (c.at as Vector3).distance_to(o.at) < WINDOW_GAP:
				clear = false
				break
		if clear:
			chosen.append(o)
	for o: Dictionary in chosen:
		var b := Barricade.new()
		b.run = self
		b.width = float(o.w)
		b.top = float(o.top)
		b.sill = float(o.sill)
		b.is_window = bool(o.window)
		b.out_dir = o.out
		b.position = o.at
		b.rotation.y = atan2((o.out as Vector3).x, (o.out as Vector3).z)
		level.add_child(b)
		barricades.append(b)
		var node: Node = o.node
		node.get_parent().remove_child(node)
		node.queue_free()
		if b.is_window:
			var link := NavigationLink3D.new()
			link.bidirectional = false
			link.set_meta("barricade", b)
			level.add_child(link)
			link.global_position = Vector3.ZERO
			link.start_position = (o.p_out as Vector3) + Vector3.UP * 0.05
			link.end_position = (o.p_in as Vector3) + Vector3.UP * 0.05
			b.link = link


## Flat bits of wall to hang things on and stand things against: [{at, into, floor, d}]
## (`at` on the wall at 1.25 m, `into` pointing into the room, `d` how far from the
## start). From the middle of every room within BUY_RADIUS, each of its four walls is
## tried straight ahead and at steps along it, so a sofa or a window in the middle of a
## wall doesn't rule the whole wall out.
func _wall_spots() -> Array:
	var out: Array = []
	var space := level.get_world_3d().direct_space_state
	var indoors := not level.indoor_zones().is_empty()
	for spot: Vector3 in reach:
		if spot.distance_to(start_at) > BUY_RADIUS:
			continue
		var centre := spot + Vector3(0, 1.25, 0)
		for k in 4:
			var dir := Vector3.FORWARD.rotated(Vector3.UP, float(k) * PI / 2.0)
			var side := dir.cross(Vector3.UP)
			for sign_k: float in [1.0, -1.0]:
				for step in WALL_STEPS:
					if step == 0 and sign_k < 0.0:
						continue
					var from := centre + side * (sign_k * float(step) * WALL_STEP)
					if step > 0 and not space.intersect_ray(PhysicsRayQueryParameters3D.create(centre, from, 1)).is_empty():
						break            # a wall that way: the rest is the next room's
					var s := _wall_spot(space, from, dir, k, spot.y, indoors)
					if not s.is_empty():
						out.append(s)
	out.sort_custom(func(a, b): return float(a.d) < float(b.d))
	return out


## The wall straight ahead of `from` (1.25 m up), if there's a flat, bare bit of it at
## that height with somewhere to stand in front. `stand`: it's bare down to the floor too,
## with room for a cabinet against it (the box and the machines need that; a gun can
## hang over a sofa).
func _wall_spot(space: PhysicsDirectSpaceState3D, from: Vector3, dir: Vector3, k: int, floor_y: float, indoors: bool) -> Dictionary:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 9.0, 1))
	if hit.is_empty() or (hit.normal as Vector3).dot(-dir) < 0.99 or not String((hit.collider as Object).get_meta("material", "")) in WallHole.KINDS:
		return {}
	var side := dir.cross(Vector3.UP)
	var at: Vector3 = hit.position
	var flat := func(points: Array) -> bool:
		for o: Vector2 in points:
			var q := from + side * o.x + Vector3.UP * o.y
			var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(q, q + dir * 9.5, 1))
			if h.is_empty() or absf(((h.position as Vector3) - at).dot(dir)) > 0.02:
				return false
		return true
	if not flat.call([Vector2(-0.65, 0.3), Vector2(0.65, 0.3), Vector2(-0.65, -0.3), Vector2(0.65, -0.3), Vector2(0.0, 0.5)]):
		return {}
	var turned := Basis(Vector3.UP, float(k) * PI / 2.0)
	var foot := Vector3(at.x, floor_y, at.z)
	# Nothing standing out from the wall where the gun hangs, and somewhere to stand to reach it.
	if not level._clear_box(Transform3D(turned, at - dir * 0.14), Vector3(1.3, 0.7, 0.22)):
		return {}
	var reach := false
	for back: float in [0.9, 1.3, 1.7]:
		var p := foot - dir * back
		if _standing_room(p) and (not indoors or level.is_indoor_point(p + Vector3(0, 1.0, 0))) \
				and space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.55, 0), at - dir * 0.05, 1)).is_empty():
			reach = true
			break
	if not reach:
		return {}
	var stand: bool = flat.call([Vector2(-0.65, -0.9), Vector2(0.65, -0.9), Vector2(0.0, -1.1)]) \
		and level._clear_box(Transform3D(turned, foot - dir * 0.36 + Vector3(0, 1.0, 0)), Vector3(1.25, 1.7, 0.62)) \
		and _standing_room(foot - dir * 1.1)
	return {at = at, into = -dir, floor = floor_y, d = foot.distance_to(start_at), stand = stand}


## Take the free spot nearest `want` (0 nearest the start .. 1 furthest) that's clear of
## everything placed so far. `stand`: one with room for a cabinet (a gun on the wall
## takes one without if it can, and leaves those for the machines).
func _take_spot(spots: Array, want: float, used: Array, stand: bool) -> Dictionary:
	for pass_k in 3:
		# (First the kind it wants; then a gun takes any; then, in a small place, closer together.)
		var pool: Array = spots.filter(func(s): return bool(s.stand) == stand) if pass_k != 1 else (spots if not stand else [])
		var gap := SPOT_GAP if pass_k < 2 else SPOT_GAP_TIGHT
		if pool.is_empty():
			continue
		var target := int(clampf(want, 0.0, 1.0) * float(pool.size() - 1))
		var order: Array = range(pool.size())
		order.sort_custom(func(a, b): return absi(a - target) < absi(b - target))
		for i: int in order:
			var s: Dictionary = pool[i]
			var clear := true
			for u: Vector3 in used:
				if u.distance_to(s.at) < gap:
					clear = false
					break
			if clear:
				used.append(s.at)
				return s
	return {}


func _place(node: Node3D, s: Dictionary, on_wall: bool) -> void:
	var into: Vector3 = s.into
	var at: Vector3 = s.at
	node.position = (at + into * 0.01) if on_wall else Vector3(at.x, float(s.floor), at.z)
	node.rotation.y = atan2(into.x, into.z)
	level.add_child(node)


## The box, the wall guns, the machines and the upgrade bench, through the building:
## the cheap guns near where you start, the upgrade bench as far in as it goes.
func _place_buyables() -> void:
	var spots := _wall_spots()
	var used: Array = []
	var by_tier := [[], [], []]
	for id: String in ZombieKit.WALL:
		(by_tier[int(ZombieKit.WALL[id][1])] as Array).append(id)
	for t: Array in by_tier:
		t.sort()
		for k in range(t.size() - 1, 0, -1):
			var j := rng.randi_range(0, k)
			var tmp = t[k]
			t[k] = t[j]
			t[j] = tmp
	# [what, id, how far in]: the things a run most needs first, in case walls run short.
	var plan: Array = [
		["wall", by_tier[0][0], 0.0], ["box", "", 0.45], ["wall", by_tier[1][0], 0.3], ["perk", "thick_hide", 0.25],
		["wall", by_tier[2][0], 0.7], ["perk", "last_stand", 0.1], ["upgrade", "", 1.0], ["perk", "speed_reload", 0.55],
		["wall", by_tier[0][1], 0.15], ["perk", "heavy_hitter", 0.8], ["wall", by_tier[1][1], 0.5], ["perk", "long_legs", 0.65],
		["wall", by_tier[2][1], 0.9], ["wall", by_tier[1][2], 0.6],
	]
	for p: Array in plan:
		var s := _take_spot(spots, float(p[2]), used, String(p[0]) != "wall")
		if s.is_empty():
			continue
		match String(p[0]):
			"wall":
				var wb := WallBuy.new()
				wb.run = self
				wb.gun_id = String(p[1])
				wb.cost = int(ZombieKit.WALL[wb.gun_id][0])
				_place(wb, s, true)
				wall_buys.append(wb)
			"box":
				box = MysteryBox.new()
				box.run = self
				_place(box, s, false)
			"perk", "upgrade":
				var m := ZombieMachine.new()
				m.run = self
				m.kind = "upgrade" if p[0] == "upgrade" else String(p[1])
				_place(m, s, false)
				machines.append(m)


# ------------------------------------------------------------------ rounds

static func count_for(r: int) -> int:
	return int(COUNTS[r - 1]) if r <= COUNTS.size() else int(COUNTS[COUNTS.size() - 1]) + (r - COUNTS.size()) * 3


static func cap_for(r: int) -> int:
	return mini(MAX_ALIVE, 4 + r)


static func toughness_for(r: int) -> float:
	return 1.0 + 0.18 * float(r - 1)


## Shamble, jog or run: nobody jogs before round 3 or runs before round 6.
static func pace_for(r: int, roll: float) -> int:
	var run_p := clampf(float(r - 5) * 0.1, 0.0, 0.7)
	var jog_p := clampf(float(r - 2) * 0.2, 0.0, 0.6)
	if roll < run_p:
		return 2
	return 1 if roll < run_p + jog_p else 0


func _physics_process(delta: float) -> void:
	if over or player == null or not is_instance_valid(player) or player.vitals == null or player.vitals.dead:
		return
	_regen(delta)
	insta_t = maxf(0.0, insta_t - delta)
	double_t = maxf(0.0, double_t - delta)
	_clear_bodies(delta)
	match phase:
		"intro", "break":
			phase_t -= delta
			if phase_t <= 0.0:
				start_round()
		"round":
			_spawn_tick(delta)
			_check_t -= delta
			if _check_t <= 0.0:
				_check_t = 2.0
				_unstick()
			if to_spawn <= 0 and zombies.is_empty():
				end_round()
	_hud_tick(delta)


func start_round() -> void:
	round_no += 1
	exfil_open = false
	to_spawn = count_for(round_no)
	_drops = 0
	_spawn_t = 1.5
	phase = "round"
	if round_no > 1 and is_instance_valid(player):
		ZombieKit.top_up_grenades(player)
	banner("ROUND %d" % round_no, 3.5)


func end_round() -> void:
	rounds_done = round_no
	phase = "break"
	if round_no % EXFIL_EVERY == 0:
		exfil_open = true
		phase_t = EXFIL_TIME
		banner("ROUND %d SURVIVED\nExfil is open: the green marker, or stay for more" % round_no, 6.0)
	else:
		phase_t = BREAK_TIME
		banner("Round %d survived" % round_no, 3.0)


func left() -> int:
	return to_spawn + zombies.size()


func _spawn_tick(delta: float) -> void:
	_spawn_t -= delta
	if to_spawn <= 0 or _spawn_t > 0.0 or zombies.size() >= cap_for(round_no):
		return
	_spawn_t = maxf(0.5, 2.2 - 0.15 * float(round_no))
	var s := _spawn_spot()
	if s.is_empty():
		return
	spawn(s.at, bool(s.rising))
	to_spawn -= 1


## One of the dead, at `at`.
func spawn(at: Vector3, rising := false) -> Zombie:
	var z := Zombie.new()
	z.position = at
	var d := player.global_position - at
	z.rotation.y = atan2(-d.x, -d.z)
	level.add_child(z)
	z.run = self
	z.target = player
	var zr := RandomNumberGenerator.new()
	zr.seed = rng.randi()
	z.become(zr, pace_for(round_no, rng.randf()), toughness_for(maxi(1, round_no)), rising)
	level.enemies.append(z)
	zombies.append(z)
	return z


func _sees(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 32)
	return level.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## A spot outside a barricade for one to start from, on ground they can walk.
func _staging(b: Barricade) -> Vector3:
	var map := level.get_world_3d().navigation_map
	var side := b.out_dir.cross(Vector3.UP)
	for k in 6:
		var p := b.global_position + b.out_dir * rng.randf_range(3.5, 9.0) + side * rng.randf_range(-3.0, 3.0)
		var q := NavigationServer3D.map_get_closest_point(map, p)
		if q.distance_to(p) > 2.5 or absf(q.y - b.global_position.y) > 1.5:
			continue
		if level.is_indoor_point(q + Vector3(0, 1.0, 0)):
			continue
		return q
	return Vector3.INF


## Where the next one comes from: {at, rising}. Mostly through the boards near you; out
## of the floor of a room you can't see when you're upstairs or a long way in.
func _spawn_spot() -> Dictionary:
	var pp := player.global_position
	var ground := pp.y < level.floor_y + 2.0
	var near: Array = barricades.filter(func(b: Barricade): return b.global_position.distance_to(pp) < 45.0)
	near.sort_custom(func(a: Barricade, b: Barricade): return a.global_position.distance_squared_to(pp) < b.global_position.distance_squared_to(pp))
	var closest: float = (near[0] as Barricade).global_position.distance_to(pp) if not near.is_empty() else INF
	var breach_p := 0.0
	if not near.is_empty():
		breach_p = (0.75 if closest < 22.0 else 0.45) if ground else 0.25
	if rng.randf() < breach_p:
		var at := _staging(near[rng.randi() % mini(4, near.size())])
		if at != Vector3.INF:
			return {at = at, rising = false}
	var eye := pp + Vector3(0, 1.5, 0)
	var rooms: Array = []
	for spot: Vector3 in reach:
		var d := spot.distance_to(pp)
		if d < 9.0 or d > 45.0 or _sees(eye, spot + Vector3(0, 1.2, 0)):
			continue
		rooms.append([d + absf(spot.y - pp.y) * 6.0, spot])
	if not rooms.is_empty():
		rooms.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
		var pick: Vector3 = rooms[rng.randi() % mini(5, rooms.size())][1]
		return {at = pick + Vector3(rng.randf_range(-0.3, 0.3), 0.0, rng.randf_range(-0.3, 0.3)), rising = true}
	if not near.is_empty():
		var at := _staging(near[0])
		if at != Vector3.INF:
			return {at = at, rising = false}
	# Nowhere better: the room furthest from you.
	var far := Vector3.INF
	var far_d := -1.0
	for spot: Vector3 in reach:
		if spot.distance_to(pp) > far_d:
			far_d = spot.distance_to(pp)
			far = spot
	return {at = far, rising = true} if far != Vector3.INF and far_d > 4.0 else {}


## One that's getting nowhere (no way to you, wedged, left behind) goes back in the
## queue to come from somewhere else. No points either way.
func _unstick() -> void:
	for z: Zombie in zombies.duplicate():
		if not is_instance_valid(z) or z.dead:
			zombies.erase(z)
			continue
		var d := z.global_position.distance_to(player.global_position)
		var busy := z.tearing != null or d < 3.0 or z.climbing() or z.rising()
		if z.progress_at == Vector3.INF or z.global_position.distance_to(z.progress_at) > 1.5 or busy:
			z.progress_at = z.global_position
			z.progress_t = 0.0
		else:
			z.progress_t += 2.0
		if z.progress_t >= 14.0 or d > 70.0 or z.global_position.y < level.floor_y - 6.0:
			zombies.erase(z)
			level.enemies.erase(z)
			z.queue_free()
			to_spawn += 1
			requeued += 1


func _clear_bodies(delta: float) -> void:
	for i in range(_bodies.size() - 1, -1, -1):
		_bodies[i][1] = float(_bodies[i][1]) - delta
		if float(_bodies[i][1]) <= 0.0:
			var z: Zombie = _bodies[i][0]
			_bodies.remove_at(i)
			if is_instance_valid(z):
				level.enemies.erase(z)
				z.queue_free()


# ------------------------------------------------------------------ what the dead ask

## Boards in reach of this one: it stops and pulls at them. Anywhere along them (a mall's
## doorway is three yards wide), within arm's length of their face. (A window's only
## from outside.)
func boards_near(z: Zombie) -> Barricade:
	var best: Barricade = null
	var best_d := 1.2
	for b: Barricade in barricades:
		if b.boards <= 0:
			continue
		var to := z.global_position - b.global_position
		if absf(to.y) > 1.6:
			continue
		var out := to.dot(b.out_dir)
		if b.is_window and out < -0.1:
			continue
		if absf(to.dot(b.out_dir.cross(Vector3.UP))) > b.width / 2.0 + 0.3:
			continue
		if absf(out) < best_d:
			best_d = absf(out)
			best = b
	return best


func claw_mult() -> float:
	return (0.5 if perks.has("thick_hide") else 1.0) * player.perks.pick("leather_jacket", 0.8, 1.0)


func insta_kill() -> bool:
	return insta_t > 0.0


## What your hit is multiplied by: the machines, an upgraded gun, your own perks.
func damage_mult(info: Dictionary, z: Zombie) -> float:
	var k := 1.0
	if info.get("weapon", "") != "blade":
		if perks.has("heavy_hitter"):
			k *= 1.33
		if player.firearm and ZombieKit.upgraded(player.firearm.gun):
			k *= ZombieKit.UPGRADE_DAMAGE
		k *= float(player.moves.hit_mult(info, z))
	else:
		k *= player.perks.pick("bayonet_drill", 3.0, 1.0)
	return k


func player_clawed() -> void:
	_hurt_t = 0.0


func zombie_hit(_z: Zombie) -> void:
	var f := Engine.get_physics_frames()
	if f == _hit_frame:
		return               # (a shell's pellets: once)
	_hit_frame = f
	award(HIT)


func zombie_died(z: Zombie) -> void:
	zombies.erase(z)
	_bodies.append([z, BODY_TIME])
	kills += 1
	if z.killed_by == "head":
		headshots += 1
	if _nuking:
		return
	var worth := int(KILL.get(z.killed_by, KILL.body))
	if z.killed_by == "head" and player.perks.has("bounty"):
		worth = BOUNTY
	var n := award(worth)
	if z.killed_by == "head" and player.perks.has("volatile") and rng.randf() < VOLATILE_CHANCE:
		burst(z)
	if level._hud:
		level._hud.show_xp("+%d%s" % [n, "   headshot" if z.killed_by == "head" else ("   knife" if z.killed_by == "knife" else "")])
	if _drops < int(player.perks.pick("grave_robber", 6, DROPS_PER_ROUND)) and rng.randf() < DROP_CHANCE * player.perks.pick("grave_robber", 1.5, 1.0):
		_drops += 1
		drop(z.global_position, _roll_drop())


## Volatile: this one goes off, and takes the ones round it along.
func burst(z: Zombie) -> void:
	var at := z.global_position
	for o: Zombie in zombies.duplicate():
		if is_instance_valid(o) and not o.dead and o.global_position.distance_to(at) <= VOLATILE_REACH:
			var d := o.global_position - at
			o.take_blast(400.0, Vector3(d.x, 0.0, d.z).normalized())
	var path := "res://assets/audio/impact_flesh.wav"
	if ResourceLoader.exists(path):
		var ap := AudioStreamPlayer3D.new()
		ap.stream = load(path)
		ap.unit_size = 12.0
		ap.volume_db = 6.0
		ap.pitch_scale = 0.45
		level.add_child(ap)
		ap.global_position = at + Vector3(0, 1.0, 0)
		ap.finished.connect(ap.queue_free)
		ap.play()


## Every one that's up drops dead (the Nuke, Last Rites).
func nuke() -> void:
	_nuking = true
	for z: Zombie in zombies.duplicate():
		if is_instance_valid(z) and not z.dead:
			z.killed_by = "blast"
			z.damage._kill("blast")
			z.die(Vector3.UP * 60.0, z.global_position + Vector3(0, 1.0, 0), "")
	_nuking = false


func groan(z: Zombie) -> void:
	var now := Time.get_ticks_msec()
	if _groan_audio == null or _groan_audio.stream == null or now - _groan_ms < 1800:
		return
	_groan_ms = now
	_groan_audio.global_position = z.global_position + Vector3(0, 1.5, 0)
	_groan_audio.pitch_scale = rng.randf_range(0.8, 1.15)
	_groan_audio.play()


# ------------------------------------------------------------------ points

func award(n: int) -> int:
	if double_t > 0.0:
		n *= 2
	points += n
	earned += n
	return n


func spend(n: int) -> bool:
	if points < n:
		note("Not enough points: that's %d, you have %d" % [n, points])
		return false
	points -= n
	return true


func note(text: String) -> void:
	if is_instance_valid(player):
		player._med_note(text)


func has_perk(id: String) -> bool:
	return perks.has(id)


func can_rebuy_last_stand() -> bool:
	return not player.vitals.last_stand and last_stands < ZombieKit.LAST_STAND_MAX


func repaired(_b: Barricade) -> void:
	award(repair_points())


## What putting a board back pays (Good Carpenter: double).
func repair_points() -> int:
	return Barricade.REPAIR_POINTS * (2 if player and player.perks.has("good_carpenter") else 1)


func box_cost() -> int:
	return BOX_CHEAP if player and player.perks.has("high_roller") else ZombieKit.BOX_COST


## What a machine ("upgrade": the bench) costs you (Regular Customer: a fifth less).
func machine_cost(kind: String) -> int:
	var n: int = ZombieKit.UPGRADE_COST if kind == "upgrade" else int(ZombieKit.PERKS[kind].cost)
	return roundi(n * (0.8 if player and player.perks.has("regular_customer") else 1.0) / 10.0) * 10


func buy_wall(wb: WallBuy, p: Player) -> bool:
	var have := ZombieKit.held(p, wb.gun_id)
	if have:
		if not spend(wb.ammo_cost()):
			return false
		ZombieKit.refill(p, have)
		note("%s: full" % ZombieKit.name_of(wb.gun_id))
		return true
	if not spend(wb.cost):
		return false
	ZombieKit.give_gun(p, wb.gun_id)
	note(ZombieKit.name_of(wb.gun_id))
	return true


func buy_perk(id: String, p: Player) -> bool:
	if not ZombieKit.PERKS.has(id):
		return false
	if id == "last_stand":
		if p.vitals.last_stand:
			note("You have Last Stand")
			return false
		if last_stands >= ZombieKit.LAST_STAND_MAX:
			note("The machine's empty")
			return false
	elif perks.has(id):
		note("You have %s" % ZombieKit.PERKS[id].name)
		return false
	if not spend(machine_cost(id)):
		return false
	perks[id] = true
	if id == "last_stand":
		last_stands += 1
		p.vitals.last_stand = true
	note("%s: %s" % [ZombieKit.PERKS[id].name, ZombieKit.PERKS[id].what])
	return true


func buy_upgrade(p: Player) -> bool:
	var gun: InvItem = p.firearm.gun if p.firearm and p.active_weapon in ["rifle", "pistol"] else null
	if gun == null:
		note("Have the gun you want upgraded in your hands")
		return false
	if ZombieKit.upgraded(gun):
		note("That one's been upgraded")
		return false
	if not spend(machine_cost("upgrade")):
		return false
	ZombieKit.upgrade(p, gun)
	note("%s: upgraded" % gun.def.display_name)
	return true


## A gun from the box that you don't already hold.
func roll_box(p: Player) -> String:
	var total := 0
	var pool := {}
	for id: String in ZombieKit.BOX:
		if ZombieKit.held(p, id) == null and not WeaponDB.weapon(id).is_empty():
			pool[id] = int(ZombieKit.BOX[id])
			total += int(ZombieKit.BOX[id])
	var pick := rng.randi() % maxi(1, total)
	var last := ""
	for id: String in pool:
		last = id
		pick -= int(pool[id])
		if pick < 0:
			return id
	return last


func buy_box(b: MysteryBox, p: Player) -> bool:
	if b.state != "shut" or not spend(box_cost()):
		return false
	b.roll(roll_box(p))
	return true


func take_box(b: MysteryBox, p: Player) -> bool:
	if b.state != "ready" or b.offer == "":
		return false
	ZombieKit.give_gun(p, b.offer)
	note(ZombieKit.name_of(b.offer))
	b.shut()
	return true


# ------------------------------------------------------------------ power-ups

func _roll_drop() -> String:
	var pool := ["max_ammo", "max_ammo", "insta_kill", "double_points", "nuke"]
	if barricades.any(func(b: Barricade): return b.boards < b.max_boards):
		pool.append("carpenter")
	return pool[rng.randi() % pool.size()]


func drop(at: Vector3, kind: String) -> PowerUp:
	var pu := PowerUp.new()
	pu.kind = kind
	pu.run = self
	pu.position = at
	level.add_child(pu)
	drops.append(pu)
	return pu


func collect(kind: String) -> void:
	banner(String(PowerUp.KINDS[kind].name), 2.5)
	match kind:
		"max_ammo":
			ZombieKit.refill(player)
			ZombieKit.top_up_grenades(player)
		"insta_kill":
			insta_t = player.perks.pick("long_party", 45.0, POWER_TIME)
		"double_points":
			double_t = player.perks.pick("long_party", 45.0, POWER_TIME)
		"nuke":
			nuke()
			award(400)
		"carpenter":
			for b: Barricade in barricades:
				b.fill()
			award(200)


# ------------------------------------------------------------------ you

## Left alone for a few seconds, you mend: bleeds stop, health and blood come back.
func _regen(delta: float) -> void:
	_hurt_t += delta
	if _hurt_t < player.perks.pick("quick_mend", 3.0, REGEN_DELAY):
		return
	var dm: DamageModel = player.vitals.damage
	if dm.dead:
		return
	if dm.external_bleed_rate() > 0.0:
		dm.treat(true)
	if player.vitals._hp_missing() > 0.0:
		player.vitals._heal(REGEN_HP * delta)
	elif not dm.wounds.is_empty() and dm.internal_bleed_rate() <= 0.0:
		dm.wounds.clear()
	dm.blood_ml = minf(dm.blood_max, dm.blood_ml + 60.0 * delta)


## What the run's worth so far: {rounds, kills, headshots, points}.
func result() -> Dictionary:
	return {rounds = rounds_done, kills = kills, headshots = headshots, points = earned}


# ------------------------------------------------------------------ HUD

func _build_hud() -> void:
	var hud: Node = level._hud
	if hud == null:
		return
	_panel = Label.new()
	_panel.add_theme_font_size_override("font_size", 30)
	_panel.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
	_panel.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_panel.add_theme_constant_override("outline_size", 6)
	_panel.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.position += Vector2(-28, 18)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_panel)
	_banner = Label.new()
	_banner.add_theme_font_size_override("font_size", 56)
	_banner.add_theme_color_override("font_color", Color(0.9, 0.16, 0.12))
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_banner.add_theme_constant_override("outline_size", 8)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.position += Vector2(0, 120)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_banner)


func banner(text: String, seconds := 3.0) -> void:
	if _banner == null:
		return
	_banner.text = text
	_banner_t = seconds


func hud_lines() -> String:
	var lines: Array[String] = ["ROUND %d" % maxi(round_no, 1), "%d points" % points]
	if insta_t > 0.0:
		lines.append("INSTA-KILL %d" % ceili(insta_t))
	if double_t > 0.0:
		lines.append("DOUBLE POINTS %d" % ceili(double_t))
	for id: String in ZombieKit.PERK_ORDER:
		if perks.has(id) and (id != "last_stand" or player.vitals.last_stand):
			lines.append(String(ZombieKit.PERKS[id].name))
	return "\n".join(lines)


func objective() -> String:
	match phase:
		"intro":
			return "The dead are coming. Round 1 in %d s" % ceili(phase_t)
		"break":
			if exfil_open and level.extract_point and is_instance_valid(player):
				var ft := roundi(player.global_position.distance_to(level.extract_point.global_position) * 3.28084)
				return "EXFIL OPEN %d s  -  green marker, %d ft  -  leave with $%d, or stay" % [ceili(phase_t), ft, pay_now(true)]
			return "Round %d in %d s" % [round_no + 1, ceili(phase_t)]
	return "Zombies left: %d" % left()


## What leaving now (or dying now) pays.
func pay_now(exfil: bool) -> int:
	return load("res://scripts/save/profiles.gd").zombies_pay(rounds_done, exfil or player.perks.has("paid_in_full"))


func _hud_tick(delta: float) -> void:
	if level._hud:
		level._hud.objective_text = objective()
	if _panel:
		_panel.text = hud_lines()
	if _banner:
		_banner_t = maxf(0.0, _banner_t - delta)
		_banner.modulate.a = clampf(_banner_t / 0.6, 0.0, 1.0)
