class_name MissionLevel
extends LevelKit
## A level you clear: builds itself (build()), bakes a navmesh for the AI, puts the
## player at player_start with the HUD, spawns the occupants (_spawn_enemies())
## and counts them down with a timer. The fixed 1995 shoot house and every
## generated map type (MapTypes) sit on top of this.

var player: Player
var enemies: Array[Enemy] = []
var spawn_enemies := true        ## Tests turn this off to place their own.
var faction := ""                  ## Who's holding the place (Faction): the job says, or Test levels, or the mercenaries.
var rank_mix: Dictionary = EnemyRank.DEFAULT_MIX   ## Weights for thug / regular / veteran (a faction brings its own).
var leaders := 1                   ## How many of the level's hostiles are promoted to leader.
## Layout seed. 0 = pick a new one every time the level loads (generated levels).
var layout_seed := 0
## Room name -> a free spot on its floor (enemies are placed in and patrol between these).
var rooms := {}
var player_start := Vector3.ZERO
var player_yaw := 0.0            ## Degrees; 0 faces -Z.
## After the occupants are placed you're moved to the spawn_candidates() spot
## none of them can see (nearest player_start), facing this point.
var look_target := Vector3.INF
## How many occupants could see where you ended up (0 unless every spot was in view).
var start_seen_by := 0
var clear_text := "CLEAR"
var night := false                 ## A night job (Night): the job says, or Test levels.
var night_lights := {}             ## Night.apply's count of lights left on / turned off.
var bonus: MissionBonus             ## This job's bonus objective (on a mission that has one).
var duel := ""                      ## A duel's difficulty (Profiles.DUEL: easy, hard, brutal), or "" for an ordinary job.
var duelist: Enemy                  ## The one opponent of a duel (the first of them in a team duel).
var duel_size := 1                  ## How many a side: 1v1, 2v2, 3v3.
var crew: Array[Enemy] = []         ## The ones you brought (Crew).
var zombies := false                ## A Zombies run (ZombieRun) instead of the map's own hostiles: the job says, or a test.
var zombie_run: ZombieRun           ## Its director.
## What the navmesh is baked from (static colliders on layer 1 in here).
var nav_aabb := AABB(Vector3(-22, -1, -16), Vector3(42, 5, 32))
## Navmesh cell size (big levels use a coarser one so the bake stays quick).
var nav_cell := 0.1
var nav_bake_ms := 0                 ## How long the navmesh bake took (one main-thread step).

var _clock := 0.0
var _cleared := false
var extract_point: ExtractPoint      ## On a character's mission: where you came in and leave from.
var _hud: Node
var _nav: NavigationRegion3D


## Emitted when the level has finished building and everyone is placed (the
## loading screen waits for it).
signal loaded
var is_loaded := false


func _ready() -> void:
	var pr := get_node_or_null("/root/Profiles")
	var on_mission: bool = pr != null and pr.on_mission()
	if layout_seed == 0 and on_mission:
		layout_seed = int(pr.mission.get("seed", 0))     # the layout the laptop offered
	if layout_seed == 0:
		var r := RandomNumberGenerator.new()
		r.randomize()
		layout_seed = r.randi_range(1, 999999)
	_pick_faction(String(pr.mission.get("faction", Faction.MERCS)) if on_mission else "")
	if on_mission:
		night = bool(pr.mission.get("night", false))
		duel = String(pr.mission.get("duel", ""))
		duel_size = clampi(int(pr.mission.get("size", 1)), 1, 3)
		zombies = zombies or bool(pr.mission.get("zombies", false))
	elif MapTypes.test_night:
		night = true
	DisplayServer.screen_set_keep_on(true)
	Ballistics.debug_enabled = false
	await build()
	await _step(0.8, "Merging meshes")
	floor_y = 0.0
	batch_meshes()
	if night:
		night_lights = Night.apply(self, layout_seed)
	else:
		Night.reset()
	batch_fixtures()
	await _step(0.84, "Mapping routes for the AI")
	var nav_it := NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map)
	_bake_navigation()
	await _nav_synced(nav_it)
	await _step(0.97, "Placing people")

	player = Player.new()
	player.name = "Player"
	player.position = player_start
	player.rotation.y = deg_to_rad(player_yaw)
	add_child(player)
	var hud: Node = load("res://scripts/hud.gd").new()
	hud.player = player
	add_child(hud)
	_hud = hud
	if zombies:
		# Zombies: nobody's home. The dead come in rounds (ZombieRun), and you start inside.
		zombie_run = ZombieRun.new()
		zombie_run.name = "ZombieRun"
		zombie_run.level = self
		add_child(zombie_run)
		await zombie_run.setup()
	elif spawn_enemies:
		_spawn_enemies()
		if duel != "":
			make_duel(duel, String(pr.mission.get("leader_gun", "")) if on_mission else "")
		else:
			_crown_leaders()
		await _safe_start()
		if duel != "" and duel_size > 1:
			make_teams(pr.mission.get("crew", []) if on_mission else [])
	if spawn_enemies and not zombies:
		_place_caches()
		if is_instance_valid(player):
			_perk_extras(pr if on_mission else null)
	if on_mission and is_instance_valid(player):
		# Where you came in is where you leave from.
		extract_point = ExtractPoint.new()
		extract_point.level = self
		add_child(extract_point)
		extract_point.global_position = player.global_position - Vector3(0, 0.05, 0)
		clear_text = "CLEAR - get back to where you came in (green marker) to extract"
		if duel != "":
			clear_text = "YOU WON - get back to where you came in (green marker) to collect"
		if not zombies and MissionBonus.ALL.has(String(pr.mission.get("bonus", ""))):
			bonus = MissionBonus.new(String(pr.mission.bonus), String(pr.mission.type))
			add_child(bonus)
		player.vitals.died.connect(func(_c): pr.mission_death(player))
	is_loaded = true
	loaded.emit()


## Daytime rules again for wherever you go next.
func _exit_tree() -> void:
	if night:
		Night.reset()


## Who's in here: the mission's crowd, else whatever `faction` was set to, else Test levels' pick.
func _pick_faction(job: String) -> void:
	if job != "":
		faction = job
	elif faction == "" and Faction.test_pick != "":
		var r := RandomNumberGenerator.new()
		r.randomize()
		faction = Faction.pick(r) if Faction.test_pick == "random" else Faction.test_pick
	if not Faction.FACTIONS.has(faction):
		faction = Faction.MERCS
	if rank_mix == EnemyRank.DEFAULT_MIX:
		rank_mix = Faction.info(faction).mix


## A build step: when the loading screen is up, report progress (0..1 of the
## level's build) and give a frame back so the bar redraws. Otherwise (tests,
## scenes run directly) it returns at once and the build stays all in one frame.
func _step(fraction: float, text: String) -> void:
	var ld := get_node_or_null("/root/Loader")
	if ld == null or not ld.active:
		return
	ld.level_progress(fraction, text)
	await get_tree().process_frame


## On the loading screen, wait for the navigation map to take in the new navmesh: a
## big building's takes the server a second or two, and until then nobody can find a
## path (everyone would stand still at the start). Tests don't wait.
func _nav_synced(before: int) -> void:
	if not _loading():
		return
	var map := get_world_3d().navigation_map
	var t0 := Time.get_ticks_msec()
	while NavigationServer3D.map_get_iteration_id(map) == before and Time.get_ticks_msec() - t0 < 8000:
		await get_tree().process_frame


func _loading() -> bool:
	var ld := get_node_or_null("/root/Loader")
	return ld != null and ld.active


## Places you could start (on the ground, outside). Empty = always player_start.
func spawn_candidates() -> Array[Vector3]:
	return []


## Can this occupant see someone standing at `pos` (head, chest or hips; any
## direction, since they turn round; through glass but not walls or closed doors)?
## margin > 0 also tries the spot that far to each side and the occupant's eye
## moved that far, so a spot right on the edge of a window's view doesn't count.
func seen_by(e: Node, pos: Vector3, margin := 0.0) -> bool:
	if not is_instance_valid(e) or e.dead:
		return false
	var eye0: Vector3 = e._eye_pos()
	var shifts: Array = [Vector3.ZERO]
	if margin > 0.0:
		shifts.append_array([Vector3(margin, 0, 0), Vector3(-margin, 0, 0), Vector3(0, 0, margin), Vector3(0, 0, -margin)])
	for se: Vector3 in shifts:
		var eye := eye0 + se * 0.6
		for sp: Vector3 in shifts:
			for h in [1.55, 1.15, 0.6]:
				var pt: Vector3 = pos + sp + Vector3(0, h, 0)
				if eye.distance_to(pt) < e.VIEW_RANGE and e._clear(eye, pt):
					return true
	return false


## Move you to a start nobody can see. Waits two physics frames so the level's
## colliders are in the physics space before it casts rays.
func _safe_start() -> void:
	var cands := spawn_candidates()
	if cands.is_empty() or enemies.is_empty():
		return
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_instance_valid(player):
		return
	var space := get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.4
	body.height = 1.8
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body
	q.collision_mask = 1
	var best := player_start
	var best_score := INF
	var best_seen := 0
	for c in cands:
		q.transform = Transform3D(Basis(), c + Vector3(0, 1.0, 0))
		if not space.intersect_shape(q, 1).is_empty():
			continue      # a tree, a fence, a mailbox
		var seen := 0
		for e in enemies:
			if seen_by(e, c, 0.5):      # with a margin: not on the edge of anyone's view
				seen += 1
		var score := seen * 1000.0 + c.distance_to(player_start)
		if score < best_score:
			best_score = score
			best = c
			best_seen = seen
	start_seen_by = best_seen
	player.global_position = best + Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	if look_target != Vector3.INF:
		var d := look_target - best
		player.rotation.y = atan2(-d.x, -d.z)
	# Anything they glimpsed in those two frames is forgotten.
	for e in enemies:
		if is_instance_valid(e):
			e.awareness = 0.0
			e.can_see_target = false


## Build the level geometry and fill rooms / player_start / nav_aabb.
func build() -> void:
	pass


func _spawn_enemies() -> void:
	pass


## Turn the place into a duel: everyone the map put in it goes but one, and he becomes
## the opponent - the armed one who starts furthest from where you come in, at the rank
## the difficulty says (Profiles.DUEL), carrying `gun` if the board named one, and
## playing it as what it is: one life each (Enemy.duelist).
func make_duel(tier: String, gun := "") -> Enemy:
	var table: Dictionary = load("res://scripts/save/profiles.gd").DUEL
	if not table.has(tier):
		tier = "easy"
	duel = tier
	leaders = 0
	if enemies.is_empty():
		return null
	var pool: Array = enemies.filter(func(e): return e.weapon == "gun")
	if pool.is_empty():
		pool = enemies.duplicate()
	pool.sort_custom(func(a, b): return (a as Node3D).position.distance_squared_to(player_start) > (b as Node3D).position.distance_squared_to(player_start))
	if pool.size() < duel_size:            # (a small place with few guns in it: the rest get one below)
		pool.append_array(enemies.filter(func(e): return not pool.has(e)))
	var picked: Array = pool.slice(0, duel_size)
	duelist = picked[0]
	for e in enemies:
		if not picked.has(e):
			remove_child(e)
			e.queue_free()
	enemies.assign(picked)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(layout_seed) + "duel" + tier)
	duelist.patrol.clear()
	duelist.role = "pusher"
	duelist.promote(String(table[tier].rank), rng)
	if gun == "" and Faction.themed(faction):
		gun = Faction.roll_gun(faction, rng, tier == "brutal")
	if gun != "":
		duelist.rearm(gun, rng)
	duelist.duelist = true
	duelist.duel_tier = (load("res://scripts/save/profiles.gd").DUEL_ORDER as Array).find(tier)
	duelist._hold = [1.5, 3.0, 4.5][clampi(duelist.duel_tier, 0, 2)] + rng.randf_range(0.0, 1.5)
	# The rest of his side: the same rank, except that a brutal side has one leader and veterans.
	for i in range(1, picked.size()):
		var e: Enemy = picked[i]
		e.patrol.clear()
		e.role = "pusher"
		e.promote("veteran" if tier == "brutal" else String(table[tier].rank), rng)
		e.rearm(Faction.roll_gun(faction, rng, false), rng)
		e.duelist = true
		e.duel_tier = duelist.duel_tier
		e.hunt_i = i
		e._hold = [1.5, 3.0, 4.5][clampi(e.duel_tier, 0, 2)] + rng.randf_range(0.0, 1.5)
	return duelist


## 2v2 and 3v3: put your people down beside you and tell both sides who's who.
func make_teams(bring: Array) -> void:
	var map := get_world_3d().navigation_map
	var right := player.global_transform.basis.x
	var back := player.global_transform.basis.z
	for i in mini(bring.size(), duel_size - 1):
		var want: Vector3 = player.global_position + right * (1.3 if i == 0 else -1.3) + back * 0.6
		var at := NavigationServer3D.map_get_closest_point(map, want)
		if at.distance_to(want) > 2.5:
			at = player.global_position + back * (1.0 + i)
		var who: Dictionary = (bring[i] as Dictionary).duplicate()
		if player.perks.has("company_vests"):
			who.armour = maxi(1, int(who.get("armour", 0)))
		var c := Crew.spawn(who, self, at + Vector3(0, 0.05, 0), player.rotation.y)
		c.boss = player
		c.patch_more = 2 if player.perks.has("first_aid_class") else 0
		c.hunt_i = i + 1
		crew.append(c)
	var us: Array = [player]
	us.append_array(crew)
	for e in enemies:
		e.foes = us
		e.mates = enemies
	for c in crew:
		c.foes = enemies
		c.mates = us


var medical := false                ## A hospital: the caches have medicine in them.
var caches: Array[LootContainer] = []     ## Supply caches the hostiles are sitting on.
var breaker: BreakerPanel          ## Fuse Box.
var jackpot: LootContainer         ## Jackpot.
var truck_bed: TruckBed            ## Truck Bed.
var reinforced := false            ## Double Down: the second wave's been called.


## What the player's perks put in the building.
func _perk_extras(pr: Node) -> void:
	var pk: Perks = player.perks
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed * 104729 + 7
	if pr != null:
		player.moves.spare_mag()
	if pk.has("headhunter"):
		for e in enemies:
			if is_instance_valid(e) and e.rank == "leader":
				e.model.equipment.store(InvItem.create("cash"))
				var good := ["supp_45", "supp_556", "supp_762", "prism_4x", "scope_mildot", "holo", "rds_micro"]
				e.model.equipment.store(InvItem.create(good[rng.randi() % good.size()]))
	if pk.has("jackpot"):
		_place_jackpot(rng)
	if pk.has("fuse_box"):
		_place_breaker(rng)
	if pk.has("truck_bed"):
		truck_bed = TruckBed.new()
		add_child(truck_bed)
		truck_bed.park_near(player, pr)


## The one crate worth coming for, in a room of its own.
func _place_jackpot(rng: RandomNumberGenerator) -> void:
	var spots: Array = rooms.values()
	if spots.is_empty():
		return
	# Clear of the furniture, with room to stand in front of it.
	var at := Vector3.INF
	var yaw := 0.0
	for k in 40:
		at = spots[rng.randi() % spots.size()] + Vector3(rng.randf_range(-0.9, 0.9), 0.0, rng.randf_range(-0.9, 0.9)) * minf(1.0, k / 12.0)
		yaw = rng.randf() * TAU
		if _clear_box(Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0, 0.3, 0)), Vector3(1.0, 0.36, 0.55)) \
				and _clear_box(Transform3D(Basis(Vector3.UP, yaw), at + Basis(Vector3.UP, yaw) * Vector3(0, 0.8, 0.55)), Vector3(0.5, 1.3, 0.5)):
			break
	jackpot = LootContainer.new("Weapons crate", 10, 6)
	jackpot.name = "Jackpot"
	add_child(jackpot)
	jackpot.global_position = at
	jackpot.rotation.y = yaw
	for p: Array in [[Vector3(0.9, 0.34, 0.45), 0.17, Color(0.16, 0.2, 0.28)], [Vector3(0.92, 0.05, 0.47), 0.36, Color(0.12, 0.14, 0.19)], [Vector3(0.1, 0.1, 0.02), 0.28, Color(0.75, 0.6, 0.25)]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = p[0]
		mi.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = p[2]
		m.roughness = 0.6
		mi.material_override = m
		mi.position = Vector3(0, p[1], 0.235 if (p[0] as Vector3).z < 0.1 else 0.0)
		jackpot.add_child(mi)
	_give_shape(jackpot, Vector3(0.92, 0.52, 0.47), Vector3(0, 0.26, 0))
	if rng.randf() < 0.35:
		jackpot.add(Armor.plate("plate_iv"))
		jackpot.add(Armor.plate("plate_iv"))
		jackpot.add(InvItem.create("ifak"))
		return
	var ammo := func(cal: String) -> AmmoType:
		var l := AmmoDB.all_for(cal)
		return l[rng.randi() % l.size()]
	var gun: InvItem
	var mag := ""
	match rng.randi() % 4:
		0:
			gun = InvItem.m14(ammo.call(".308 Win"))
			mag = "mag_m14"
		1:
			gun = InvItem.aug(ammo.call("5.56 NATO"))
			mag = "mag_aug"
		2:
			gun = InvItem.rifle(ammo.call("5.56 NATO"))
			mag = "mag_stanag"
			gun.mods.upper_rail = InvItem.create(["prism_4x", "holo"][rng.randi() % 2])
			gun.mods.muzzle = InvItem.create("supp_556")
		3:
			gun = InvItem.benelli(ammo.call("12 gauge"))
	jackpot.add(gun)
	var load: AmmoType = gun.wpn_chamber
	for i in 2:
		if mag != "":
			jackpot.add(InvItem.magazine(load, 99, mag))
		else:
			jackpot.add(InvItem.rounds(load.id, 20))


## Nothing solid in a box?
func _clear_box(xf: Transform3D, size: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	b.size = size
	q.shape = b
	q.collision_mask = 1 | 2 | 32
	q.transform = xf
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## A breaker panel on a flat bit of wall in one of the rooms.
func _place_breaker(rng: RandomNumberGenerator) -> void:
	var space := get_world_3d().direct_space_state
	var spots: Array = rooms.values()
	for k in 60:
		if spots.is_empty():
			return
		var from: Vector3 = spots[rng.randi() % spots.size()] + Vector3(0, 1.45, 0)
		var dir := Vector3.FORWARD.rotated(Vector3.UP, (rng.randi() % 4) * PI / 2.0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 9.0, 1))
		if hit.is_empty() or (hit.normal as Vector3).dot(-dir) < 0.99 or not String((hit.collider as Object).get_meta("material", "")) in WallHole.KINDS:
			continue
		var side := dir.cross(Vector3.UP)
		var flat := true
		for o: Vector2 in [Vector2(-0.3, -0.4), Vector2(0.3, -0.4), Vector2(-0.3, 0.4), Vector2(0.3, 0.4), Vector2(0.0, -1.0)]:
			var q := from + side * o.x + Vector3.UP * o.y
			var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(q, q + dir * 9.5, 1))
			if h.is_empty() or absf(((h.position as Vector3) - (hit.position as Vector3)).dot(dir)) > 0.02:
				flat = false
		var stand := (hit.position as Vector3) - dir * 0.55
		if not flat or not _clear_box(Transform3D(Basis(), Vector3(stand.x, from.y - 0.6, stand.z)), Vector3(0.5, 1.3, 0.5)):
			continue
		breaker = BreakerPanel.new()
		breaker.level = self
		add_child(breaker)
		breaker.global_position = hit.position
		breaker.rotation.y = atan2(-dir.x, -dir.z)
		return


## The main's off: every light in the place.
func kill_lights() -> void:
	for f: LightFixture in find_children("*", "LightFixture", true, false):
		f.power_off()
	for l: OmniLight3D in find_children("*", "OmniLight3D", true, false):
		if l.is_in_group(Settings.LOD_GROUP) and is_indoor_point(l.global_position):
			l.visible = false
	for e in enemies:
		if is_instance_valid(e) and not e.dead and e.state in [Enemy.State.IDLE, Enemy.State.PATROL]:
			e._set_state(Enemy.State.SUSPICIOUS)


## Double Down: more of them, coming for you, for double the money.
func reinforce() -> int:
	if reinforced or not _cleared:
		return 0
	reinforced = true
	_cleared = false
	var pr := get_node_or_null("/root/Profiles")
	if pr and pr.on_mission():
		pr.mission.double = true
	var spots: Array = rooms.values()
	spots.sort_custom(func(a: Vector3, b: Vector3): return a.distance_to(player.global_position) > b.distance_to(player.global_position))
	var n := clampi(ceili(enemies.size() * 0.6), 3, 10)
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed * 31 + 5
	for i in n:
		var at: Vector3 = spots[i % maxi(1, spots.size())] if not spots.is_empty() else player.global_position + Vector3(12, 0, 0)
		at += Vector3(rng.randf_range(-0.5, 0.5), 0.0, rng.randf_range(-0.5, 0.5)) * float(i / maxi(1, spots.size()))
		var e := add_enemy(at, player.global_position, "gun", "pusher", [], rng)
		e.target = player
		e.awareness = 0.7
		e.last_known = player.global_position
		e._set_state(Enemy.State.INVESTIGATE)
	clear_text = "CLEAR - that's everyone. Get out"
	return n

## One or two supply caches (a hard case on the floor) where some of the hostiles
## start: a long gun now and then, gun parts, ammunition, a med kit. Same layout,
## same caches.
func _place_caches() -> void:
	if enemies.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed * 7919 + 13
	var posts: Array = enemies.map(func(e): return e.post)
	var n := mini(posts.size(), 1 + int(posts.size() >= 5))
	for i in n:
		var at: Vector3 = posts.pop_at(rng.randi() % posts.size())
		var c := LootContainer.new("Supply cache", 10, 6)
		c.name = "SupplyCache%d" % i
		add_child(c)
		var spot := _cache_spot(at, rng)
		c.global_position = spot.at
		c.rotation.y = spot.yaw
		var case_mesh := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.95, 0.16, 0.38)
		case_mesh.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.2, 0.24, 0.16)
		m.roughness = 0.7
		case_mesh.material_override = m
		case_mesh.position.y = 0.08
		c.add_child(case_mesh)
		_give_shape(c, bm.size, case_mesh.position)
		_fill_cache(c, rng)
		caches.append(c)


## Clear floor beside a guard post, 3-5 ft off it. On the post itself the guard stood on
## the case, and once shot he lay across it: the crosshair found his body, so A searched
## him and never the case.
func _cache_spot(post: Vector3, rng: RandomNumberGenerator) -> Dictionary:
	var space := get_world_3d().direct_space_state
	for k in 48:
		var ang := rng.randf() * TAU
		var at := post + Vector3(sin(ang), 0.0, cos(ang)) * rng.randf_range(0.9, 1.5)
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 0.4, 1))
		if down.is_empty() or absf(down.position.y - post.y) > 0.12:
			continue
		at.y = down.position.y
		var yaw := rng.randf() * TAU
		# Room for the case, and nothing between it and the post (no wall in the way).
		if not _clear_box(Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0, 0.14, 0)), Vector3(1.05, 0.24, 0.5)):
			continue
		var mid := Vector3(0, 0.5, 0)
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(post + mid, at + mid, 1)).is_empty():
			continue
		return {at = at, yaw = yaw}
	return {at = post + Vector3(rng.randf_range(-0.3, 0.3), 0.0, rng.randf_range(-0.3, 0.3)), yaw = rng.randf() * TAU}


## A box collider for a container built from bare meshes: without one the look ray
## (Player.look_target) went straight through it and it couldn't be opened.
func _give_shape(c: LootContainer, size: Vector3, center: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = center
	c.add_child(cs)


func _fill_cache(c: LootContainer, rng: RandomNumberGenerator) -> void:
	# Now and then a night vision helmet (its own dice: the rest of the cache as it was).
	var nrng := RandomNumberGenerator.new()
	nrng.seed = hash(str(rng.state) + "nvg")
	if nrng.randf() < 0.08:
		var roll := nrng.randf()
		var nid := "nvg_helmet_1" if roll < 0.55 else ("nvg_helmet_2" if roll < 0.9 else "nvg_helmet_3")
		c.add(InvItem.from_gear(GearInstance.create(nid, nrng.randi() % GearDB.get_item(nid).colors.size())))
	# One cache in eight has one of the odd ones in it, with a magazine and some rounds
	# (dice of its own too).
	var frng := RandomNumberGenerator.new()
	frng.seed = hash(str(rng.state) + "fun")
	if frng.randf() < 0.125:
		for it in WeaponDB.loot_fun_gun(frng):
			c.add(it)
	if rng.randf() < 0.4:
		var gun := WeaponDB.loot_long_gun(rng)
		c.add(gun)
		var cal: String = WeaponDB.stats(gun).caliber
		var loads := AmmoDB.all_for(cal)
		c.add(InvItem.rounds(loads[rng.randi() % loads.size()].id, rng.randi_range(8, 30)))
		if cal == "5.56 NATO" and rng.randf() < 0.6:
			c.add(InvItem.magazine(loads[rng.randi() % loads.size()], rng.randi_range(10, 30), "mag_stanag"))
		if cal == "9x19mm" and rng.randf() < 0.6:
			c.add(InvItem.magazine(loads[rng.randi() % loads.size()], rng.randi_range(10, 30), "mag_mp5"))
	elif rng.randf() < 0.15:
		# Now and then a MAC-10 instead, and a spare magazine for it.
		c.add(WeaponDB.loot_machine_pistol(rng))
		var fortyfives := AmmoDB.all_for(".45 ACP")
		if rng.randf() < 0.6:
			c.add(InvItem.magazine(fortyfives[rng.randi() % fortyfives.size()], rng.randi_range(10, 30), "mag_mac10"))
	for i in rng.randi_range(1, 3):
		c.add(WeaponDB.loot_part(rng))
	var cals2 := [".45 ACP", "12 gauge", "5.56 NATO", "9x19mm", ".308 Win", "7.62x39", ".30-06", "7.92x33 Kurz", "7.92x57 Mauser", "7.62x25 Tokarev"]
	var cal2 := cals2[rng.randi() % cals2.size()] as String
	var l2 := AmmoDB.all_for(cal2)
	c.add(InvItem.rounds(l2[rng.randi() % l2.size()].id, rng.randi_range(10, 25)))
	if rng.randf() < 0.5:
		c.add(MedDB.vary(["ifak", "painkillers"][rng.randi() % 2], rng))
	if medical:                                      # a hospital: they've been through the cupboards
		var mrng := RandomNumberGenerator.new()
		mrng.seed = hash(str(rng.state) + "ward")
		var ids: Array = MedDB.STOCK.keys()
		for i in mrng.randi_range(2, 4):
			var id: String = ids[mrng.randi() % ids.size()]
			c.add(MedDB.make(id, mrng.randi_range(2, 5) if id == "bandage" else 1))
	var crng := RandomNumberGenerator.new()          # its own dice: the rest of the loot doesn't change
	crng.seed = hash(str(rng.state) + "c4")
	if crng.randf() < 0.08:
		c.add(InvItem.create("c4_charge"))
	if crng.randf() < 0.08:
		c.add(InvItem.create("m67"))
	var drng := RandomNumberGenerator.new()
	drng.seed = hash(str(rng.state) + "dynamite")
	if drng.randf() < (0.2 if faction == "cowboys" else 0.06):     # cowboys keep it about
		c.add(InvItem.create("dynamite"))


## Everyone's down (dead or can't fight back).
func cleared() -> bool:
	if zombie_run:
		return zombie_run.exfil_open       # (the way out: open for a while after every fifth round)
	return _cleared


func hostiles_left() -> int:
	var left := 0
	for e in enemies:
		if is_instance_valid(e) and not e.dead and not e.incapacitated():
			left += 1
	return left


var _xp_shown := {}                  ## Hostiles whose XP has been shown.


func _on_mission() -> bool:
	var pr := get_node_or_null("/root/Profiles")
	return pr != null and pr.on_mission()


func _process(delta: float) -> void:
	if _hud == null or zombie_run:
		return                     # (a Zombies run writes its own HUD lines)
	if enemies.is_empty():
		_hud.objective_text = ""
		return
	var left := 0
	for e in enemies:
		if is_instance_valid(e) and not e.dead and not e.incapacitated():
			left += 1
		elif is_instance_valid(e) and e.dead and not _xp_shown.has(e):
			_xp_shown[e] = true
			if _on_mission():
				var head: bool = e.killed_zone == "head"
				_hud.show_xp("+%d XP   %s%s" % [get_node("/root/Profiles").kill_xp(e), Faction.rank_name(e.faction, e.rank), "   headshot" if head else ""])
	if not _cleared:
		_clock += delta
	if left == 0 and not _cleared:
		_cleared = true
	var t := "%d:%02d" % [int(_clock) / 60, int(_clock) % 60]
	var extra := ""
	if _cleared and extract_point and is_instance_valid(player):
		extra = "  (%d ft)" % roundi(player.global_position.distance_to(extract_point.global_position) * 3.28084)
	var counting: bool = not is_instance_valid(player) or player.perks.has("basic_head_count")     # Head Count (Basics)
	_hud.objective_text = ("%s%s  -  %s" % [clear_text, extra, t]) if _cleared else (("%s: %d    %s" % [Faction.info(faction).count, left, t]) if counting else ("Clear the building    %s" % t))
	if duel != "" and not _cleared:
		_hud.objective_text = "DUEL - one life each. He's in here, hunting you.    %s" % t
		if duel_size > 1:
			var up: Array = crew.filter(func(c): return is_instance_valid(c) and not c.dead).map(func(c): return c.title)
			_hud.objective_text = "%dV%d - one life each.   Them: %d   With you: %s    %s" % [duel_size, duel_size, left, ", ".join(up) if not up.is_empty() else "nobody", t]
	if bonus:
		_hud.objective_text += "\n" + bonus.hud_text()


## Navmesh for the AI, baked from the static level geometry at load (doors are on their own layer).
func _bake_navigation() -> void:
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.15          # with 0.1 m cells, 30 in interior doors stay open (capsules slide past the frames)
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.25
	nm.cell_size = nav_cell
	nm.cell_height = 0.05
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.filter_baking_aabb = nav_aabb
	var map := get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, nm.cell_size)
	NavigationServer3D.map_set_cell_height(map, nm.cell_height)
	var src := NavigationMeshSourceGeometryData3D.new()
	Vehicles.plain_for_nav(self, true)
	NavigationServer3D.parse_source_geometry_data(nm, src, self)
	Vehicles.plain_for_nav(self, false)
	# (Baking on a worker thread would keep the loading bar moving, but in Godot
	# 4.7 a bake started off the main thread never finishes - neither the async
	# call nor a WorkerThreadPool task - so it stays here; the loading screen
	# shows "Mapping routes for the AI" for this one longer step.)
	var t0 := Time.get_ticks_msec()
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	nav_bake_ms = Time.get_ticks_msec() - t0
	_nav = NavigationRegion3D.new()
	_nav.navigation_mesh = nm
	add_child(_nav)


func add_enemy(at: Vector3, look_at_point: Vector3, weapon: String, role: String, patrol: Array[Vector3] = [], rng: RandomNumberGenerator = null) -> Enemy:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	# Their rank, from the level's mix (a generator of its own: the layout doesn't change).
	var rrng := RandomNumberGenerator.new()
	rrng.seed = hash(str(rng.state) + "rank")
	var r := EnemyRank.pick(rrng, rank_mix)
	var e := Enemy.new()
	e.position = at
	var d := look_at_point - at
	e.rotation.y = atan2(-d.x, -d.z)
	e.patrol = patrol
	e.outfit_team = posmod(layout_seed, Faction.TEAMS)          # (everyone in the building plays for the same side)
	add_child(e)
	e.post = at
	e.post_facing = e.rotation.y
	e._yaw_target = e.rotation.y
	e.setup(rng, weapon, role, r, faction)
	enemies.append(e)
	return e


## Promote `leaders` of the level's hostiles to leader once they've all spawned: those
## with guns, holders first (the ones guarding something).
func _crown_leaders() -> void:
	if leaders <= 0 or enemies.is_empty():
		return
	var lrng := RandomNumberGenerator.new()
	lrng.seed = hash(str(enemies.size()) + str((enemies[0] as Node3D).position) + "leader")
	var pool: Array = enemies.filter(func(e): return e.weapon == "gun" and e.role == "holder")
	if pool.is_empty():
		pool = enemies.filter(func(e): return e.weapon == "gun")
	if pool.is_empty():
		pool = enemies.duplicate()
	for i in mini(leaders, pool.size()):
		var e: Enemy = pool.pop_at(lrng.randi() % pool.size())
		e.promote("leader", lrng)
		# The gun the mission board said (Case the Joint shows it there), or one that suits
		# a leader of theirs.
		var pr := get_node_or_null("/root/Profiles")
		var gun := String(pr.mission.get("leader_gun", "")) if i == 0 and pr and pr.on_mission() else ""
		if gun == "" and Faction.themed(faction):
			gun = Faction.roll_gun(faction, lrng, true)
		if gun != "":
			e.rearm(gun, lrng)
