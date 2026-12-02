extends SceneTree
## The stash house: a character arrives with their stash filled from the save,
## what you put in the stash is saved, the laptop opens the missions screen, the
## stairs go up to the loft and down to the basement, and the range is out back.
## Run: godot --headless --fixed-fps 60 -s tools/tests/stash_house_test.gd

var f := 0
var fails := 0
var P
var p: Profile
var lv
var pl
var t0 := 0
var phase := ""


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _walk(at: Vector3, yaw: float) -> void:
	pl.global_position = at
	pl.velocity = Vector3.ZERO
	pl.rotation.y = yaw
	Input.action_press("move_forward")


func _process(_d: float) -> bool:
	f += 1
	if f == 2:
		P = root.get_node("/root/Profiles")
		P.dir = "user://test_characters_stash/"
		DirAccess.make_dir_recursive_absolute(P.dir)
		for fn in DirAccess.get_files_at(P.dir):
			DirAccess.remove_absolute(P.dir + fn)
		check(P.HOME_SCENE == "res://scenes/stash_house.tscn", "picking a character goes to the stash house")
		p = P.create("Stash Tester", Appearance.new(), false)
		var safe := InvGrid.new(8, 10, "Gun safe")
		safe.place(InvItem.rifle(AmmoDB.get_ammo("556_1_m193"), 30, false), Vector2i(0, 0))
		p.stash = [SaveCodec.grid_to(safe)]
		P.save(p)
		P.current = p
		lv = load("res://scenes/stash_house.tscn").instantiate()
		root.add_child(lv)
	if f == 8:
		pl = lv.player
		var names: Array = lv.containers.map(func(c): return c.title)
		check(names == ["Gun safe", "Storage shelves", "Gear locker", "Footlocker"], "four stash containers: %s" % ", ".join(names))
		var rifle: InvItem = lv.containers[0].grid.item_at(Vector2i(0, 0))
		check(rifle != null and rifle.def.id == "m4a1" and rifle.wpn_mag.mag_count == 30, "the gun safe has the M4 from the save")
		check(pl.character.equipment.get_weapon("sidearm") != null and pl.character.equipment.get_weapon("primary") == null, "you arrive with your own kit")
		lv.containers[3].grid.place(InvItem.create("water"), Vector2i(0, 0))
		lv._save()
		var back: Profile = P.load_profile(p.id)
		var saved := {}
		for d: Dictionary in back.stash:
			saved[d.label] = d
		check(saved.size() == 4 and saved["Footlocker"].items.size() == 1 and saved["Gun safe"].items.size() == 1, "stash saved: the water in the footlocker, the M4 still in the safe")
		# Only things on your own floor: stand right next to each interactable on its floor
		# (in reach), then directly over it one floor up and under it one floor down.
		var same_ok := 0
		var leaks := []
		var total := 0
		for n in root.get_tree().get_nodes_in_group("interactable"):
			if n == pl or not (n is Node3D) or not n.is_inside_tree():
				continue
			var at: Vector3 = n.interact_point() if n.has_method("interact_point") else n.global_position
			var floor_y := at.y - (1.0 if n.has_method("interact_point") or n.get_class() == "Node3D" else 0.0)
			total += 1
			for dy in [0.0, lv.SH, -lv.SH]:
				pl.global_position = Vector3(at.x, floor_y + dy, at.z + 0.5)
				pl.rotation.y = 0.0          # facing -Z, towards it
				var t = pl.interact_target()
				if dy == 0.0:
					if t == n:
						same_ok += 1
				elif t == n:
					leaks.append("%s from %s" % [n.name, "above" if dy > 0.0 else "below"])
		check(leaks.is_empty(), "nothing on another floor is usable: %d interactables, leaks %s" % [total, leaks])
		check(same_ok >= total - 2, "but they are on their own floor (%d of %d)" % [same_ok, total])
		# Pines: every trunk ends inside its top cone, with needles round it.
		var poking := 0
		for tx: Transform3D in lv.pine_trunks:
			var top_y := tx.origin.y + tx.basis.y.length() * 0.5
			var trunk_r := tx.basis.x.length() * 0.45
			var best := -1.0
			for cx: Transform3D in lv.pine_crowns:
				if Vector2(cx.origin.x - tx.origin.x, cx.origin.z - tx.origin.z).length() > 0.01:
					continue
				var h := cx.basis.y.length()
				var apex := cx.origin.y + h * 0.5
				if top_y < cx.origin.y - h * 0.5 or top_y > apex:
					continue
				best = maxf(best, cx.basis.x.length() * (apex - top_y) / h * cos(PI / 8.0))
			if best < trunk_r + 0.1:
				poking += 1
		check(lv.pine_trunks.size() > 100 and poking == 0, "no trunk pokes out of the top of its pine (%d of %d do)" % [poking, lv.pine_trunks.size()])
		# The laptop.
		pl.global_position = Vector3(-2.55, 0.05, 2.45)
		pl.rotation.y = PI          # facing south, at the desk
	if f == 12:
		check(pl.is_on_floor() and absf(pl.global_position.y) < 0.1, "standing on the ground floor (y %.2f)" % pl.global_position.y)
		var t = pl.interact_target()
		check(t != null and t.name == "Laptop", "at the desk, A uses the laptop (%s)" % [t])
		t.use(pl)
		check(lv.laptop_screen.is_open() and pl.ui_locked, "the missions screen opens and holds the player")
		check(lv.laptop_screen.find_children("*", "Button", true, false).size() >= 4, "it lists the map types")
		lv.laptop_screen.close()
		check(not pl.ui_locked, "Close lets you move again")
		# Up the stairs.
		_walk(Vector3(-4.3, 0.05, 2.75), 0.0)
		t0 = f
	if f == t0 + 330 and t0 > 0 and phase == "":
		Input.action_release("move_forward")
		print("after the stairs up: %s" % pl.global_position)
		check(pl.global_position.y > SH_Y() - 0.15 and pl.global_position.z < -1.0, "walked up the stairs to the loft")
		var t = pl.interact_target()
		check(t == null or t.get("title") != "Storage shelves", "the basement's containers aren't in reach from upstairs")
		phase = "down"
		_walk(Vector3(0.2, 0.05, -3.1), -PI / 2.0)
		t0 = f
	if phase == "down" and f == t0 + 330:
		Input.action_release("move_forward")
		print("after the stairs down: %s" % pl.global_position)
		check(pl.global_position.y < -2.6 and pl.global_position.x > 3.5, "walked down to the basement")
		var steel := 0
		for n in lv.find_children("*", "StaticBody3D", true, false):
			if n.get_meta("material", "") == "steel" and n.global_position.z < -15.0:
				steel += 1
		check(steel >= 3, "steel targets out on the range (%d)" % steel)
		check(lv.get_node_or_null("Trunks") != null and lv.get_node("Trunks").multimesh.instance_count > 100, "pines round the clearing (%d)" % lv.get_node("Trunks").multimesh.instance_count)
		P.current = null
		for fn in DirAccess.get_files_at(P.dir):
			DirAccess.remove_absolute(P.dir + fn)
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false


func SH_Y() -> float:
	return 2.74
