extends SceneTree
## Blood, bullet holes and bullets don't outlive their scene (Ballistics is an autoload:
## they used to follow you to the main menu); a new character's starting kit.
## Run: godot --headless --fixed-fps 60 -s tools/tests/scene_clear_test.gd

var f := 0
var fails := 0
var bal
var marks: Array = []


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	change_scene_to_file("res://scenes/shooting_range.tscn")


func _process(_d: float) -> bool:
	f += 1
	if f == 20:
		bal = root.get_node("Ballistics")
		# Blood on the floor and a wall, a bullet hole, a bullet in the air.
		bal.blood.drip(Vector3(0, 1.0, 0), 40.0)
		for i in 3:
			var d := Decal.new()
			bal.blood.add_child(d)
			bal.blood._splats.append(d)
			marks.append(d)
		var h := Decal.new()
		bal.fx.add_child(h)
		bal.fx._decals.append(h)
		marks.append(h)
		bal.fire(Vector3(0, 1.6, 0), Vector3(0, 0, -1), AmmoDB.get_ammo("45_1_fmj230"), RID())
		check(bal.blood._splats.size() >= 3 and bal.fx._decals.size() >= 1 and bal.bullets.size() >= 1, "blood, a hole and a bullet in the range")
		change_scene_to_file("res://scenes/main_menu.tscn")
	if f == 40:
		check(current_scene != null and current_scene.scene_file_path.ends_with("main_menu.tscn"), "back at the main menu")
		check(bal.blood._splats.is_empty() and bal.blood._puddles.is_empty() and bal.blood._sprays.is_empty(), "no splatter, drips or puddles left")
		var gone := true
		for m in marks:
			gone = gone and not is_instance_valid(m)
		check(gone, "the decals themselves are freed")
		check(bal.fx._decals.is_empty() and bal.bullets.is_empty(), "no bullet holes, no bullets")

		# A new character's kit: the 1911 and two spare magazines, a first aid kit.
		var eq := Equipment.new()
		root.get_node("Profiles").start_kit(eq)
		var mags := 0
		var kit := false
		for g: InvGrid in eq.grids(true):
			for e: Dictionary in g.entries:
				var it: InvItem = e.item
				if it.def.category == ItemDef.Category.MAGAZINE:
					mags += 1
				kit = kit or it.def.id == "medkit"
		check(mags == 2, "two spare magazines (%d)" % mags)
		check(kit, "a car first aid kit")
		check(eq.weapons.has("sidearm") or eq.weapons.size() >= 1, "and the pistol")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
