extends SceneTree
## The model viewer (main menu > Model viewer): every gun, part and magazine model loads,
## the sight view puts the camera at your aiming eye, the action opens, the hands go on,
## and B goes back to the menu.
## Run: godot --headless --fixed-fps 60 -s tools/tests/model_viewer_test.gd

var f := 0
var fails := 0
var v


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	v = load("res://scenes/model_viewer.tscn").instantiate()
	root.add_child(v)


func _find(id: String) -> int:
	for i in v.entries.size():
		if v.entries[i].id == id:
			return i
	return -1


func _process(_d: float) -> bool:
	f += 1
	if f == 5:
		var kinds := {}
		for e in v.entries:
			kinds[e.kind] = int(kinds.get(e.kind, 0)) + 1
		check(int(kinds.get("gun", 0)) == WeaponDB.WEAPONS.size(), "every gun is listed (%d)" % int(kinds.get("gun", 0)))
		check(int(kinds.get("part", 0)) > 20 and int(kinds.get("mag", 0)) > 10, "with the parts and magazines (%s)" % kinds)
		var bad := []
		for i in v.entries.size():
			v._show(i)
			if v.model == null or v._bounds(v.holder).size.length() < 0.01:
				bad.append(v.entries[i].label)
		check(bad.is_empty(), "every model loads and has a size %s" % ("" if bad.is_empty() else str(bad)))
		check(int(kinds.get("person", 0)) == Faction.LOOKS.size() * 2, "and the factions' people: a regular and a leader of each (%d)" % int(kinds.get("person", 0)))
		v._show(_find("cowboys"))
		var had: CharacterModel = v.person
		check(v._info.text.contains("Gunslinger") and v._info.text.contains("Gun belt"), "a cowboy: what he's wearing is listed")
		v._toggle_action()
		check(v.person != null and v.person != had, "X dresses him again")
		v._show(_find("marlin1894"))
		check(v._info.text.contains("Length 35.9") and v._info.text.contains("Lever"), "the Marlin: its length and parts listed")
		var lever: Node3D = v.holder.find_child("Lever", true, false)
		v._toggle_action()
		v.action_open = 1.0
		v._pose_action()
		check(lever.rotation.x > deg_to_rad(40.0), "X works the action: the lever comes down")
		v._toggle_arms()
		check(v.arms != null and v.arms.visible, "A puts the hands on")
		v._toggle_sights()
	if f == 7:
		var eye: Vector3 = WeaponDB.sight(v._gun).eye
		check(v.cam.global_position.distance_to(v.holder.global_transform * eye) < 0.001, "Y: the camera sits at your aiming eye")
		var want := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(root.get_node("/root/Settings").fov)) / 2.0) / 1.5))
		check(absf(v.cam.fov - want) < 0.1, "zoomed 1.5x like the game (%.1f deg)" % v.cam.fov)
		v._back()
	if f == 12:
		check(current_scene != null and current_scene.scene_file_path.ends_with("main_menu.tscn"), "B: back to the main menu")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
