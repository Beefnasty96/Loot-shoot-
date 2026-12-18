extends SceneTree
## Hostiles can carry any gun in the game: every one is built loaded with spares, held
## the right way, fires its own pattern (bursts, pumps, bolts, pellets), reloads from its
## pockets and drops when they die. (No Enemy/Player class names: they depend on autoloads.)
## Run: godot --headless --fixed-fps 60 -s tools/tests/enemy_arms_test.gd

const STAGE := 780          # frames each gun gets: 90 settle, fires to 270, is emptied, reloads (and ducks into cover first), fires again
const START := 10

var f := 0
var rs
var p
var fails := 0
var ids: Array[String] = []
var e                       # the current hostile
var bal
var shots := []             # frame of each shot the current hostile fired
var seen := {}
var bullets := 0
var phase_b_loaded := false
var saw_reload := false
var shots_a := 0
var rounds_before := 0
var spare_before := 0
var emptied := false


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	rs = load("res://scenes/shoot_house.tscn").instantiate()
	rs.spawn_enemies = false
	root.add_child(rs)


func _rounds(it) -> int:
	var n: int = 1 if it.wpn_chamber != null else 0
	if it.wpn_mag:
		n += it.wpn_mag.mag_count
	return n


func _spare_rounds(who) -> int:
	var n := 0
	for g in who.model.equipment.grids(true):
		for en in g.entries:
			var it = en.item
			if it.def.is_mag() or it.def.is_ammo():
				n += it.mag_count if it.def.is_mag() else it.count
	return n


var live_ids: Array = []


func _statics() -> void:
	ids = EnemyArms.carried()
	var only := OS.get_environment("ARMS")     # ARMS=m4a1,mp5a4 runs only those in the live part
	var live := ids.duplicate()
	if only != "":
		live = Array(only.split(","))
	live_ids = live
	check(ids.size() >= 11, "every gun in the game is a candidate (%d of them)" % ids.size())
	check(not ids.has("kabar"), "knives aren't guns")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var seen_ids := {}
	var kinds := {}
	for i in 4000:
		var id := EnemyArms.roll(rng)
		seen_ids[id] = int(seen_ids.get(id, 0)) + 1
		var k: String = WeaponDB.weapon(id).kind
		kinds[k] = int(kinds.get(k, 0)) + 1
	check(seen_ids.size() == ids.size(), "the roll can land on any of them (%d of %d turned up)" % [seen_ids.size(), ids.size()])
	check(kinds.pistol > 1500 and kinds.pistol < 2100 and kinds.rifle > 700 and kinds.smg > 500 and kinds.shotgun > 250,
		"mostly sidearms, with SMGs, shotguns and rifles in the mix %s" % str(kinds))
	check(seen_ids.get("r700", 0) < seen_ids.get("akm", 0), "the sniper rifle is rarer than an AKM")
	var only_pistols := true
	for i in 400:
		only_pistols = only_pistols and WeaponDB.weapon(EnemyArms.roll(rng, "pistol")).kind == "pistol"
	check(only_pistols, "\"pistol\" rolls sidearms only")
	for id in ids:
		var b := EnemyArms.build(id, rng)
		var gun: InvItem = b.item
		var w := WeaponDB.weapon(id)
		var prof := EnemyArms.profile(gun)
		var revolver: bool = w.action == "revolver"
		check(gun.wpn_mag != null and gun.wpn_mag.mag_count > 0 and (gun.wpn_chamber != null or revolver), "%s: loaded (%d rounds, chamber %s)" % [id, _rounds(gun), gun.wpn_chamber != null])
		check(b.spares.size() >= 1 and gun.def.is_weapon(), "%s: carries spares (%d)" % [id, b.spares.size()])
		check(prof.gap.x > 0.0 and prof.squeeze.x >= 1 and prof.err > 0.0, "%s: handling %s squeeze %s" % [id, prof.pose, prof.squeeze])
	var ak := EnemyArms.profile(EnemyArms.build("akm", rng).item)
	var mp := EnemyArms.profile(EnemyArms.build("mp5a4", rng).item)
	var m5 := EnemyArms.profile(EnemyArms.build("m500", rng).item)
	var r7 := EnemyArms.profile(EnemyArms.build("r700", rng).item)
	var m16 := EnemyArms.profile(EnemyArms.build("m16a2", rng).item)
	var g := EnemyArms.profile(EnemyArms.build("m1911", rng).item)
	check(ak.squeeze.y >= 4 and mp.squeeze.y >= 5, "automatics fire bursts")
	check(m16.squeeze == Vector2i(3, 3), "the M16A2 fires three-round bursts")
	check(g.squeeze == Vector2i(2, 2), "a semi-auto pistol fires pairs")
	check(m5.squeeze == Vector2i(1, 1) and m5.rest.x > 0.85 and m5.per_round > 0.0, "a pump shotgun fires singles and loads shell by shell")
	check(r7.rest.x >= 1.7 and r7.err < ak.err, "the bolt rifle is slow and accurate")


func _spawn(id: String) -> void:
	e = rs.add_enemy(Vector3(3.2, 0.05, 2.6), Vector3(-1.0, 0, 2.6), id, "holder")
	p.global_position = Vector3(-0.6, 0.05, 2.6)
	p.velocity = Vector3.ZERO
	p.rotation = Vector3(0, deg_to_rad(-90.0), 0)
	_tough()
	shots.clear()
	seen.clear()
	bullets = 0
	saw_reload = false
	emptied = false
	phase_b_loaded = false


## Keep the player on his feet: wounds cleared, a lot of hit points.
func _tough() -> void:
	p.vitals.dead = false              # a head shot or a cardiac timer can still kill him between resets
	p.vitals.damage.reset()
	for z in p.vitals.damage.hp:
		p.vitals.damage.hp[z] = 100000.0


func _on_shot(_at, who, _loud) -> void:
	if e and is_instance_valid(e) and who == e.get_rid():
		shots.append(f)


func _count_bullets() -> void:
	for b in bal.bullets:
		var key: int = b.get_instance_id()
		if not seen.has(key):
			seen[key] = true
			if e and is_instance_valid(e) and b.shooter == e.get_rid():
				bullets += 1


func _burst_len() -> int:
	# The longest run of rounds fired within 0.2 s of each other.
	var best := 0
	var run := 0
	for i in shots.size():
		run = run + 1 if i > 0 and shots[i] - shots[i - 1] <= 12 else 1
		best = maxi(best, run)
	return best


func _process(_d: float) -> bool:
	f += 1
	if f == 3:
		p = rs.player
		bal = root.get_node("/root/Ballistics")
		bal.gunshot.connect(_on_shot)
		_statics()
	if f < START:
		return false
	var i := (f - START) / STAGE
	var t := (f - START) % STAGE
	if i >= live_ids.size():
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
		return true
	var id: String = live_ids[i]
	if t == 0:
		_spawn(id)
		var w := WeaponDB.weapon(id)
		check(e.weapon_item.def.weapon_id == id and e.gun_id == id and e.gun != null, "%s: hostile spawns with it" % id)
		var want := 1 if w.slot == "sidearm" else 3     # PoseMode.PISTOL / RIFLE
		check(e.model.pose_mode == want and e.model.grip_right != null and e.model.grip_left != null, "%s: held in the %s pose" % [id, "pistol" if want == 1 else "rifle"])
		check(_spare_rounds(e) > 0, "%s: spare ammo in the pockets (%d)" % [id, _spare_rounds(e)])
	if e == null or not is_instance_valid(e):
		return false
	_count_bullets()
	if t % 20 == 0:
		_tough()
	# Hold the scene still: you stay put; he goes back to his post once he's done ducking
	# into cover to reload (what he does with the gun is what's under test, not his nerve).
	if p.vitals.dead:
		_tough()
	p.global_position = Vector3(-0.6, 0.05, 2.6)
	p.velocity = Vector3.ZERO
	if t > 90 and not e.dead and e.state != 4 and e.reloading <= 0.0:
		e.global_position = Vector3(3.2, 0.05, 2.6)
		e.velocity = Vector3.ZERO
		e.rotation.y = e.post_facing
		e._set_state(4)
	if OS.get_environment("ARMS_DEBUG") != "" and t % 30 == 0:
		print("      t=%d state=%d sees=%s aware=%.2f react=%.2f reload=%.2f loaded=%s rounds=%d shots=%d dead=%s blood=%.2f" % [t, e.state, e.can_see_target, e.awareness, e._react, e.reloading, e.loaded(), _rounds(e.weapon_item), shots.size(), p.vitals.dead, p.vitals.damage.blood_fraction()])
	if t == 270:
		# Phase A done: it has been shooting. Now run it dry.
		shots_a = shots.size()
		var pellets: int = e.weapon_item.wpn_chamber.pellets if e.weapon_item.wpn_chamber else 1
		check(shots_a >= 1, "%s: opens fire (%d rounds in 4.5 s, longest burst %d)" % [id, shots_a, _burst_len()])
		check(bullets >= shots_a * pellets and (pellets == 1 or bullets == shots_a * pellets), "%s: %d projectile(s) a shot, %d bullets for %d shots" % [id, pellets, bullets, shots_a])
		var action: String = WeaponDB.weapon(id).action
		var m = e.weapon_item.wpn_mag
		if m.def.mag_tube:
			while m.tube_pop() != null:
				pass
		else:
			m.mag_count = 0
		e.weapon_item.wpn_chamber = null
		spare_before = _spare_rounds(e)
		emptied = true
		_check_cadence(id, action)
		shots.clear()
	if emptied and e.reloading > 0.0:
		saw_reload = true
	if t == STAGE - 2:
		check(saw_reload, "%s: reloads when empty" % id)
		check(_spare_rounds(e) < spare_before, "%s: the reload comes out of their pockets (%d -> %d)" % [id, spare_before, _spare_rounds(e)])
		check(shots.size() >= 1, "%s: fires again after reloading (%d rounds)" % [id, shots.size()])
		# Dies: the gun lands on the floor with its rounds in it.
		var held = e.weapon_item
		e.damage.apply("head", 100000.0)
		e.die()
		set_meta("held", held)
	if t == STAGE - 1:
		var held = get_meta("held")
		check(e.dead and e.gun == null, "%s: dropped when they die" % id)
		var found := false
		for n in rs.get_children():
			if n.has_method("get") and n.get("item") == held:
				found = true
		check(found, "%s: the actual gun (%d rounds) is lootable" % [id, _rounds(held)])
		e.queue_free()
		rs.enemies.erase(e)
		e = null
	return false


## Pacing of the rounds fired so far: bursts on the automatics, a long gap between pumped
## or bolted shots.
func _check_cadence(id: String, action: String) -> void:
	var w := WeaponDB.weapon(id)
	var modes: Array = w.modes
	var gap_min := 9999
	for i in range(1, shots.size()):
		gap_min = mini(gap_min, shots[i] - shots[i - 1])
	if "auto" in modes and shots.size() >= 4:
		check(_burst_len() >= 3, "%s: fires bursts (%d)" % [id, _burst_len()])
	elif "burst" in modes and shots.size() >= 4:
		check(_burst_len() == 3, "%s: fires three-round bursts (%d)" % [id, _burst_len()])
	elif action == "pump" and shots.size() >= 2:
		check(gap_min >= 50, "%s: pumps between shots (shortest gap %d frames)" % [id, gap_min])
	elif action == "bolt" and shots.size() >= 2:
		check(gap_min >= 95, "%s: works the bolt between shots (shortest gap %d frames)" % [id, gap_min])
	elif action == "revolver" and shots.size() >= 2:
		check(gap_min >= 30, "%s: one at a time (shortest gap %d frames)" % [id, gap_min])
