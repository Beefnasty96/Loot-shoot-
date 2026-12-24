extends SceneTree
## Head shots: a 9 mm ball round through the head, from the front and the side, on a grid
## over the head's outline (no hat or helmet). Most kill on the spot (the brain, the
## cerebellum or the brainstem); the misses are low on the face, the jaw and glancing hits.
## Run: godot --headless --fixed-fps 60 -s tools/tests/headshot_test.gd

var f := 0
var fails := 0
var rs
var shots: Array = []      # [enemy, from, dir, label]
var i := 0
var t := 0
var res := {front = [0, 0], side = [0, 0], upper = [0, 0]}


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	rs = load("res://scenes/shoot_house.tscn").instantiate()
	root.add_child(rs)


func _head(e) -> Hitbox:
	for hb in e._hitboxes:
		if hb.zone == "head" and hb.bone_name == "Head":
			return hb
	return null


func _process(_d: float) -> bool:
	f += 1
	if f == 10:
		var base: Vector3 = rs.player.global_position + Vector3(0, 0, -40)
		var k := 0
		for side in ["front", "side"]:
			for x in [-0.06, -0.03, 0.0, 0.03, 0.06]:
				for y in [1.62, 1.65, 1.68, 1.71, 1.74, 1.77, 1.80]:
					if (x / 0.08) ** 2 + ((y - 1.70) / 0.11) ** 2 > 1.0:
						continue
					var at := base + Vector3((k % 10) * 1.6, 0.05, -(k / 10) * 1.6)
					k += 1
					var e = rs.add_enemy(at, at + Vector3(0, 0, 2), "pistol", "holder")
					e.set_physics_process(false)
					e.set_process(false)
					for slot in ["head", "face"]:
						e.model.equipment.unequip(slot)
					shots.append([e, x, y, side])
		t = f + 20
	if t > 0 and f == t and i < shots.size():
		var s: Array = shots[i]
		var e = s[0]
		var hb := _head(e)
		# Aim at a point on the head (rig space -> world, through the head hitbox).
		var rig := Vector3(s[1], s[2], 0.0) if s[3] == "front" else Vector3(0.0, s[2], 0.03 + s[1] * 1.3)
		var world: Vector3 = hb.global_transform * (hb.to_rig.affine_inverse() * rig)
		var dir: Vector3 = (e.global_transform.basis.z if s[3] == "front" else -e.global_transform.basis.x).normalized()
		root.get_node("Ballistics").fire(world - dir * 2.0, dir, AmmoDB.get_ammo("9_1_fmj124"), RID())
	if t > 0 and f == t + 8 and i < shots.size():
		var s: Array = shots[i]
		var key: String = s[3]
		res[key][1] += 1
		if s[0].dead:
			res[key][0] += 1
		if s[2] >= 1.68:
			res.upper[1] += 1
			if s[0].dead:
				res.upper[0] += 1
		i += 1
		t = f + 1
	if i >= shots.size() and t > 0:
		var fr: float = float(res.front[0]) / maxi(1, res.front[1])
		var sd: float = float(res.side[0]) / maxi(1, res.side[1])
		var up: float = float(res.upper[0]) / maxi(1, res.upper[1])
		print("  front %d/%d, side %d/%d, eye level and up %d/%d" % [res.front[0], res.front[1], res.side[0], res.side[1], res.upper[0], res.upper[1]])
		check(fr >= 0.65, "most 9 mm shots into the face kill (%.0f%%)" % (fr * 100.0))
		check(sd >= 0.6, "most into the side of the head kill (%.0f%%)" % (sd * 100.0))
		check(up >= 0.9, "from the eyes up, nearly all do (%.0f%%)" % (up * 100.0))
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
