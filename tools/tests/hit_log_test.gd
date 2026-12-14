extends SceneTree
## The hit log: every hit you make this round is kept (with the hit camera on or off),
## the pause menu has a "Hit log" button, and the hl lists the hits newest first and
## replays the highlighted one's x-ray, held up without fading.
## Run: godot --headless --fixed-fps 60 -s tools/tests/hit_log_test.gd

var f := 0
var fails := 0
var rs
var cam
var hud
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


func shoot(c: Vector3, ammo: String, shooter: RID) -> void:
	var hb = hitbox_for(npc, c)
	var world: Vector3 = hb.global_transform * (hb.to_rig.affine_inverse() * c)
	var wdir: Vector3 = (hb.global_transform.basis * (hb.to_rig.basis.inverse() * Vector3(0, 0, -1))).normalized()
	root.get_node("/root/Ballistics").fire(world - wdir * 3.0, wdir, AmmoDB.get_ammo(ammo), shooter)


func _process(_d: float) -> bool:
	f += 1
	var settings = root.get_node("/root/Settings")
	if f == 5:
		for n in rs.find_children("*", "", true, false):
			if hud == null and n.get("pause_buttons") != null:
				hud = n
			if npc == null and n.get("_hitboxes") != null and not n._hitboxes.is_empty():
				npc = n
		check(hud != null and npc != null, "found the HUD and a person on the range")
		if hud == null or npc == null:
			quit(1)
			return true
		cam = hud.hit_cam
		me = PhysicsServer3D.body_create()     # stands in for the player
		cam.shooter = me
		shoot(Vector3(-0.1, 1.38, 0.0), "9_1_fmj124", RID())
		wait = f + 30
		step = 1
	elif step == 1 and f >= wait:
		check(cam.history.is_empty(), "someone else's hit isn't logged")
		shoot(Vector3(0.025, 1.31, 0.0), "556_2_m855", me)
		wait = f + 30
		step = 2
	elif step == 2 and f >= wait:
		check(cam.history.size() == 1 and cam.visible, "your hit is logged and the hit camera shows it")
		settings.hit_cam = false
		shoot(Vector3(-0.08, 1.62, 0.0), "9_1_fmj124", me)
		wait = f + 30
		step = 3
	elif step == 3 and f >= wait:
		check(cam.history.size() == 2, "with the hit camera off, hits are still logged (%d)" % cam.history.size())
		settings.hit_cam = true
		var rec: Dictionary = cam.history[1]
		check(rec.n == 2 and rec.line.contains("ft") and not (rec.segs as Array).is_empty(), "each entry has its number, a summary line and the path: %s" % rec.line)
		hud._set_paused(true)
		var names := []
		for b in hud.pause_buttons:
			names.append(b.text)
		check("Hit log" in names, "the pause menu has a Hit log button (%s)" % [names])
		hud.pause_buttons[names.find("Hit log")].pressed.emit()
		wait = f + 3
		step = 4
	elif step == 4 and f >= wait:
		var hl = hud.hit_log
		check(hl.visible and not hud._pause_panel.visible, "it opens the hit log in place of the pause menu")
		check(hl.buttons.size() == 2 and hl.buttons[0].text.begins_with("#2"), "newest hit first (%s)" % (hl.buttons[0].text if hl.buttons else "none"))
		check(hl._view.visible and hl._view.hold, "the highlighted hit's x-ray is up")
		hl.buttons[1].grab_focus()
		wait = f + 60 * 6
		step = 5
	elif step == 5 and f >= wait:
		var hl = hud.hit_log
		check(hl._view.visible and hl._view._title.text == cam.history[0].title, "moving down replays the older hit, and it stays up: %s" % hl._view._title.text)
		hl.close()
		check(not hl.visible and hud._pause_panel.visible, "B goes back to the pause menu")
		hud._set_paused(false)
		print("%d failure(s)" % fails)
		quit(1 if fails > 0 else 0)
	return false
