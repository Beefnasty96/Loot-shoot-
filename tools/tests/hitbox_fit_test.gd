extends SceneTree
## Hit boxes fit the body: a round through the neck, or just inside the outer edge of a
## hanging arm, hits (before, the neck had no box and the arm boxes were 4 in square on a
## 5-7 in arm, so those went clean through). A round 3 in clear of the arm misses.
## Run: godot --headless --fixed-fps 60 -s tools/tests/hitbox_fit_test.gd

var f := 0
var fails := 0
var rs
var people: Array = []
var shots: Array = []      # [person, from, to, label, want_hit, zone]
var k := 0
var before := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	rs = load("res://scenes/shooting_range.tscn").instantiate()
	root.add_child(rs)


func _bone(n, bone: String) -> Vector3:
	var sk: Skeleton3D = n.model.skeleton
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)).origin


func _shot(n, at: Vector3, label: String, want: bool, zone: String) -> void:
	var fwd: Vector3 = -n.global_transform.basis.z           # they face the shooter's side
	shots.append([n, at + fwd * 3.0, at, label, want, zone])


func _process(_d: float) -> bool:
	f += 1
	if f == 30:
		for n in rs.get_tree().get_nodes_in_group("npc"):
			if not n.is_in_group("enemy") and n.global_position.z > 11.0 and n.global_position.z < 12.0:
				people.append(n)
		check(people.size() >= 5, "the loot-test row (%d)" % people.size())
		# Neck: halfway between the neck bone and the head bone.
		var a = people[0]
		_shot(a, (_bone(a, "Neck") * 0.6 + _bone(a, "Head") * 0.4), "the neck", true, "head")
		# Upper arm: 2.5 in out from its middle, just inside the outer edge.
		for side in [["Left", 1], ["Right", 2]]:
			var n = people[side[1]]
			var mid: Vector3 = (_bone(n, side[0] + "UpperArm") + _bone(n, side[0] + "LowerArm")) / 2.0
			var out: Vector3 = mid - n.global_position
			out.y = 0.0
			var lat: Vector3 = n.global_transform.basis.x * signf(n.global_transform.basis.x.dot(out))
			_shot(n, mid + lat * 0.064, "the outer edge of the %s upper arm" % side[0].to_lower(), true, "arm_" + side[0].to_lower().left(1))
		# Forearm: 1.8 in out from its middle (the mesh is 1.9-2 in there).
		var c = people[3]
		var fm: Vector3 = (_bone(c, "LeftLowerArm") + _bone(c, "LeftHand")) / 2.0
		var fo: Vector3 = fm - c.global_position
		fo.y = 0.0
		var flat: Vector3 = c.global_transform.basis.x * signf(c.global_transform.basis.x.dot(fo))
		_shot(c, fm + flat * 0.045, "the outer edge of the left forearm", true, "arm_l")
		# Clear of the arm: a miss.
		var d = people[4]
		var dm: Vector3 = (_bone(d, "RightUpperArm") + _bone(d, "RightLowerArm")) / 2.0
		var dlat: Vector3 = d.global_transform.basis.x * signf(d.global_transform.basis.x.dot(dm - d.global_position))
		_shot(d, dm + dlat * 0.14, "3 in clear of the arm", false, "")
	if f >= 40 and k < shots.size() and (f - 40) % 30 == 0:
		var s: Array = shots[k]
		before = s[0].damage.wounds.size()
		var none: Array[RID] = []
		root.get_node("/root/Ballistics").fire(s[1], (s[2] - s[1]).normalized(), AmmoDB.get_ammo("9_1_fmj124"), RID(), 1.0, none, 0.0, false)
	if f >= 40 and k < shots.size() and (f - 40) % 30 == 25:
		var s: Array = shots[k]
		var ws: Array = s[0].damage.wounds
		var hit: bool = ws.size() > before
		var zone: String = ws[ws.size() - 1].zone if hit else ""
		if s[4]:
			check(hit and zone == s[5], "%s: hit (%s)" % [s[3], zone if hit else "went through"])
		else:
			check(not hit, "%s: a miss" % s[3])
		k += 1
		if k == shots.size():
			print("FAILS: %d" % fails)
			quit(1 if fails > 0 else 0)
	return false
