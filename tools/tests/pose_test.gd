extends SceneTree
## How people hold guns and stand. Every gun: at ease, ready, aimed, crouched and at a run,
## the hands are on it, the stock's in the shoulder (not out of their back), it points where
## they're aiming and it isn't in their face. Turning round on the spot they step instead of
## sliding. Reloads, throws and the knife move the right hands; the magazine goes back in.
## Run: godot --headless --fixed-fps 60 -s tools/tests/pose_test.gd

var fails := 0
var f := 0
var world: Node3D
var people := {}          ## gun id -> Enemy
var turner: Node
var tracks := [[], []]
var reloader: Node
var thrower: Node
var stabber: Node
var seen := {belt = false, mag_away = false, high = 0.0, reach = 0.0}

const EASE := 0
const READY := 3          ## INVESTIGATE
const COMBAT := 4


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _person(gun: String, seed_ := 5) -> Node:
	var e = load("res://scripts/ai/enemy.gd").new()
	world.add_child(e)
	e.set_physics_process(false)
	e.model.lod = false
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	e.setup(rng, gun, "holder", "regular", "mercs")
	return e


func _bone(e: Node, b: String) -> Vector3:
	var sk: Skeleton3D = e.model.skeleton
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b)).origin


## Their chest: rest-pose points to where they are now.
func _chest(e: Node) -> Transform3D:
	var sk: Skeleton3D = e.model.skeleton
	var i := sk.find_bone("UpperChest")
	return sk.global_transform * sk.get_bone_global_pose(i) * sk.get_bone_global_rest(i).affine_inverse()


func _each(state: int, crouch := 0.0, speed := 0.0) -> void:
	for id: String in people:
		var e: Node = people[id]
		e.state = state
		e.can_see_target = state == COMBAT
		e._unseen = 0.0 if state == COMBAT else 99.0
		e._aim_pitch = 0.12 if state == COMBAT else 0.0
		e.velocity = -e.global_transform.basis.z * speed
		e.model.set_meta("crouch", crouch)


## What's wrong with how each of them is holding it, if anything.
func _judge(what: String, state: int, running := false) -> void:
	var bad := []
	for id: String in people:
		var e: Node = people[id]
		var m: CharacterModel = e.model
		var h: GunHold = m.hold
		var g: Node3D = h.gun
		var long := h.stocked and m.pose_mode == CharacterModel.PoseMode.RIFLE
		var right := _bone(e, "RightHand").distance_to(h.grip_right.global_position)
		if right > 0.03:
			bad.append("%s: firing hand %.0f mm off" % [id, right * 1000])
		if long or state != EASE and not running:
			var left := g.global_transform.affine_inverse() * _bone(e, "LeftHand")
			var want := h.grip_left.position
			if Vector2(left.x - want.x, left.y - want.y).length() > 0.035 or left.z < want.z - 0.03 or left.z > want.z + (0.2 if state == EASE else 0.17):      # (it can sit further back on a long one)
				bad.append("%s: other hand %.0f mm off" % [id, left.distance_to(want) * 1000])
		var dir := -g.global_transform.basis.z
		var ahead := -(e as Node3D).global_transform.basis.z
		var muzzle := g.global_transform * Vector3(0, 0, h.muzzle_z)
		var butt := g.global_transform * Vector3(0, h.butt_y, h.butt_z)
		var head := _bone(e, "Head") + Vector3(0, 0.1, 0)
		if head.distance_to(Geometry3D.get_closest_point_to_segment(head, butt, muzzle)) < 0.1:
			bad.append(id + ": in their face")
		if state == COMBAT:
			var want_dir := ahead.rotated((e as Node3D).global_transform.basis.x.normalized(), 0.12)
			if rad_to_deg(dir.angle_to(want_dir)) > 2.0:
				bad.append("%s: pointing %.1f degrees off" % [id, rad_to_deg(dir.angle_to(want_dir))])
			if long:
				var at := _chest(e).affine_inverse() * butt
				if at.z < 0.0 or at.z > 0.16 or absf(at.x + 0.12) > 0.06 or absf(at.y - 1.42) > 0.09:
					bad.append("%s: butt at %s" % [id, at.snapped(Vector3.ONE * 0.01)])
		elif dir.y > (0.35 if running else 0.0):
			bad.append(id + ": muzzle up")
		if long and state != COMBAT:       # none of the stock through them and out of the back
			var back := _chest(e).affine_inverse() * butt
			if back.z < 0.0 and absf(back.x) < 0.17:
				bad.append("%s: stock out of the back (%s)" % [id, back.snapped(Vector3.ONE * 0.01)])
	check(bad.is_empty(), "%s: %d guns, hands on, held right%s" % [what, people.size(), "" if bad.is_empty() else "  " + str(bad)])


func _process(_d: float) -> bool:
	f += 1
	if f == 1:
		world = Node3D.new()
		root.add_child(world)
		return false
	if f == 2:
		for id: String in WeaponDB.WEAPONS:
			if WeaponDB.weapon(id).get("kind", "") != "knife" and String(WeaponDB.weapon(id).get("caliber", "")) != "":
				people[id] = _person(id, 5 + people.size())
		var stocked: Array = people.keys().filter(func(id): return people[id].model.hold.stocked)
		var folded: Array = people.keys().filter(func(id): return String(WeaponDB.weapon(id).slot) == "primary" and not people[id].model.hold.stocked)
		check(people.size() >= 26 and folded.is_empty(), "%d guns, %d with a stock in the shoulder; no long gun carried with its stock folded %s" % [people.size(), stocked.size(), folded])
		turner = _person("akm")
		reloader = _person("m4a1")
		thrower = _person("mp5a4")
		stabber = _person("knife")
		_each(EASE)
	for id: String in people:
		var m: CharacterModel = people[id].model
		m.crouch = float(m.get_meta("crouch", 0.0)) * 1.0667      # (the enemy eases it back a frame's worth)
	match f:
		60:
			_judge("at ease", EASE)
			var level := true
			for id: String in people:
				var sk: Skeleton3D = people[id].model.skeleton
				var fwd := (sk.global_transform.basis * sk.get_bone_global_pose(sk.find_bone("Head")).basis * Vector3.BACK).normalized()
				level = level and absf(fwd.y) < 0.12
			check(level, "and they look ahead, not at the floor")
			_each(READY)
		120:
			_judge("ready", READY)
			_each(COMBAT)
		180:
			_judge("aimed", COMBAT)
			var up := people.akm.model.hold.gun.global_position.y - _bone(people.akm, "Neck").y as float
			people.akm.set_meta("up", up)
			_each(COMBAT, 1.0)
		260:
			_judge("aimed, on one knee", COMBAT)
			var up: float = people.akm.model.hold.gun.global_position.y - _bone(people.akm, "Neck").y
			check(absf(up - float(people.akm.get_meta("up"))) < 0.04, "crouched, the gun comes down with them (%.0f mm different)" % (absf(up - float(people.akm.get_meta("up"))) * 1000))
			_each(READY, 0.0, 4.0)
		340:
			_judge("at a run", READY, true)
			_each(EASE)
	_turning()
	_acting()
	if f == 420:
		print("%d failure(s)" % fails)
		quit(1 if fails else 0)
		return true
	return false


## Half a turn on the spot: a foot on the floor stays put; the feet end up under them.
func _turning() -> void:
	turner.state = COMBAT
	turner.can_see_target = true
	if f > 60 and f <= 90:
		turner.rotation.y += deg_to_rad(5.0)
	if f > 55:
		tracks[0].append(_bone(turner, "LeftToes"))
		tracks[1].append(_bone(turner, "RightToes"))
	if f != 200:
		return
	var slid := 0.0
	var steps := 0
	for k in 2:
		var low := INF
		for p: Vector3 in tracks[k]:
			low = minf(low, p.y)
		var up := false
		for j in range(1, tracks[k].size()):
			var a: Vector3 = tracks[k][j - 1]
			var b: Vector3 = tracks[k][j]
			if a.y < low + 0.006 and b.y < low + 0.006:
				slid += Vector2(b.x - a.x, b.z - a.z).length()
				up = false
			elif not up and b.y > low + 0.02:
				up = true
				steps += 1
	var l := turner.to_local(_bone(turner, "LeftFoot")) as Vector3
	var r := turner.to_local(_bone(turner, "RightFoot")) as Vector3
	check(steps >= 3 and steps <= 9 and slid < 0.15, "turning round on the spot takes steps (%d), feet on the floor slide %.0f mm in all" % [steps, slid * 1000])
	check(l.z < -0.05 and r.z > 0.05 and l.x < -0.05 and r.x > 0.05, "and they end up in a shooting stance, left foot forward")


func _acting() -> void:
	for e in [reloader, thrower, stabber]:
		e.state = COMBAT
		e.can_see_target = true
	if f == 60:
		reloader.model.reload(1.5)
		thrower.model.throw(0.9)
		stabber.model.stab(0.5)
		check(reloader.model.hold.mag != null, "the M4's magazine comes off")
	if f > 60 and f < 150:
		var h: GunHold = reloader.model.hold
		var hand: Vector3 = reloader.to_local(_bone(reloader, "LeftHand"))
		seen.belt = seen.belt or hand.y < 1.12 * reloader.model.appearance.height and f > 80
		seen.mag_away = seen.mag_away or h.mag.position.distance_to(h.mag_rest.origin) > 0.1
		if f < 95:
			seen.high = maxf(seen.high, _bone(thrower, "RightHand").y - _bone(thrower, "Head").y)
			seen.reach = maxf(seen.reach, -stabber.to_local(_bone(stabber, "RightHand")).z)
	if f == 170:
		var h: GunHold = reloader.model.hold
		check(seen.belt and seen.mag_away and h.mag.transform.is_equal_approx(h.mag_rest) and h.mag.visible, "a reload: the magazine out, a hand to the belt, and a magazine back in")
		check(seen.high > 0.15, "a throw goes over the top (hand %.0f cm above the chin)" % (seen.high * 100))
		check(seen.reach > 0.5, "a lunge reaches out (%.0f cm)" % (seen.reach * 100))
