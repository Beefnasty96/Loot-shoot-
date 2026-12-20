extends SceneTree
## The hit camera: your bullets on a person open it with the path and organs drawn in;
## other people's bullets and wall hits don't; a wall first shows as "First through".
## Run: godot --headless --fixed-fps 60 -s tools/tests/hit_cam_test.gd

var f := 0
var fails := 0
var rs
var cam
var me := RID()
var npc
var step := 0
var wait := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	seed(3)
	rs = load("res://scenes/shooting_range.tscn").instantiate()
	root.add_child(rs)


func hitbox_for(n, c: Vector3):
	for hb in n._hitboxes:
		var local: Vector3 = hb.to_rig.affine_inverse() * c
		var half: Vector3 = (hb.get_child(0).shape as BoxShape3D).size / 2.0
		if absf(local.x) <= half.x and absf(local.y) <= half.y and absf(local.z) <= half.z:
			return hb
	return null


func shoot(c: Vector3, ammo: String, shooter: RID, back := 3.0) -> void:
	var hb = hitbox_for(npc, c)
	var world: Vector3 = hb.global_transform * (hb.to_rig.affine_inverse() * c)
	var wdir: Vector3 = (hb.global_transform.basis * (hb.to_rig.basis.inverse() * Vector3(0, 0, -1))).normalized()
	root.get_node("/root/Ballistics").fire(world - wdir * back, wdir, AmmoDB.get_ammo(ammo), shooter)


func _process(_d: float) -> bool:
	f += 1
	if f == 5:
		cam = load("res://scripts/ui/hit_cam.gd").new()
		root.add_child(cam)
		me = PhysicsServer3D.body_create()     # stands in for the player
		cam.shooter = me
		root.get_node("/root/Ballistics").impact.connect(cam.on_impact)
		for n in rs.find_children("*", "", true, false):
			if n.get("_hitboxes") != null and not n._hitboxes.is_empty():
				npc = n
				break
		check(npc != null, "found a person on the range")
		if npc == null:
			quit(1)
			return true
		# Somebody else's bullet: no hit camera.
		# (In the thigh: one in the chest has them clutch it, an arm across where the next one goes.)
		shoot(Vector3(-0.11, 0.70, 0.0), "9_1_fmj124", RID())
		wait = f + 30
		step = 1
	elif step == 1 and f >= wait:
		check(not cam.visible, "someone else's hit doesn't open it")
		shoot(Vector3(0.025, 1.31, 0.0), "556_2_m855", me)
		wait = f + 25
		step = 2
	elif step == 2 and f >= wait:
		check(cam.visible, "your hit on a person opens it")
		check(cam._paths.size() >= 2, "the path is drawn: tail in and through the body (%d pieces)" % cam._paths.size())
		var ids := []
		for e in cam._lit:
			ids.append(e[0])
		check("heart" in ids, "the heart lights up on a shot through it (%s)" % [ids])
		check(cam._title.text.contains("THORAX"), "title names the zone: %s" % cam._title.text)
		print("  ", cam._title.text, " | ", cam._text.get_parsed_text().replace("\n", " | "))
		wait = f + 60 * 5
		step = 3
	elif step == 3 and f >= wait:
		check(not cam.visible, "it goes away after a few seconds")
		quit(1 if fails > 0 else 0)
		print("%d failure(s)" % fails)
	return false
