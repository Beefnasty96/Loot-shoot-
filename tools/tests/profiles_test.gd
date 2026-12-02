extends SceneTree
## Characters and saves: creating a character (starting kit, looks, Ironman),
## the save file round trip (guns with parts, magazines, a shotgun tube, a bag with
## things in it), the player built from the save, saving what they carry, deleting,
## and the main menu's character list and creator.
## Run: godot --headless --fixed-fps 60 -s tools/tests/profiles_test.gd

var f := 0
var fails := 0
var P                 # the Profiles autoload
var p: Profile
var rs
var menu


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _wipe() -> void:
	var da := DirAccess.open(P.dir)
	if da:
		for fn in da.get_files():
			da.remove(fn)


func _process(_d: float) -> bool:
	f += 1
	if f == 2:
		P = root.get_node("/root/Profiles")
		P.dir = "user://test_characters/"
		DirAccess.make_dir_recursive_absolute(P.dir)
		_wipe()
		var a := Appearance.new()
		a.skin_tone = Appearance.SKIN_TONES[5]
		a.hair_color = Appearance.HAIR[3]
		a.beard = 0.95
		a.scalp_hair = 0.0
		a.height = 1.05
		p = P.create("  Test Guy  ", a, false)
		check(FileAccess.file_exists(P.dir + p.id + ".json"), "new character saved to its own file (%s)" % p.id)
		check(p.name == "Test Guy" and not p.ironman, "name trimmed, standard mode")
		var iron: Profile = P.create("Iron Man", Appearance.new(), true)
		var list: Array = P.list()
		check(list.size() == 2, "two characters listed")
		var back: Profile = P.load_profile(p.id)
		check(back.appearance.skin_tone.is_equal_approx(a.skin_tone) and back.appearance.hair_color.is_equal_approx(a.hair_color)
			and is_equal_approx(back.appearance.beard, 0.95) and back.appearance.scalp_hair == 0.0 and is_equal_approx(back.appearance.height, 1.05),
			"looks come back from the file")
		check(P.load_profile(iron.id).ironman, "Ironman flag saved")
		var eq := Equipment.new()
		SaveCodec.equipment_from(back.equipment, eq)
		var pistol: InvItem = eq.get_weapon("sidearm")
		check(pistol != null and pistol.def.id == "m1911" and pistol.wpn_mag.mag_count == 7 and pistol.wpn_chamber != null, "starting 1911: 7 in the magazine, one chambered")
		check(eq.get_weapon("melee") != null and eq.get_weapon("primary") == null, "a knife, no rifle")
		check(eq.worn.has("torso_inner") and eq.worn.has("legs") and eq.worn.has("feet") and not eq.worn.has("hands"), "T-shirt, pants, boots")
		var spare: InvItem = eq.get_slot("legs").grids[0].item_at(Vector2i.ZERO)
		check(spare != null and spare.def.is_mag() and spare.mag_count == 7, "one spare magazine in a pocket")

		# Round trip of a loaded-up kit through JSON.
		var kit := Equipment.new()
		P.start_kit(kit)
		var m4 := InvItem.rifle(AmmoDB.get_ammo("556_2_m855"), 23, true)
		m4.mods.muzzle = InvItem.create("fh_a2")
		m4.mods.erase("upper_rail")
		m4.mods.upper_rail = InvItem.create("holo")
		m4.mods.handguard.mods.tactical = InvItem.create("light_m3")
		kit.arm(m4)
		var pack := GearInstance.create("backpack", 1)
		pack.condition = 0.8
		kit.equip(pack)
		pack.grids[0].auto_place(InvItem.create("556_1_m193", 40))
		var bag := InvItem.create("water")
		pack.grids[0].auto_place(bag)
		var first := SaveCodec.equipment_to(kit)
		var parsed = JSON.parse_string(JSON.stringify(first))
		var kit2 := Equipment.new()
		SaveCodec.equipment_from(parsed, kit2)
		var second := SaveCodec.equipment_to(kit2)
		check(JSON.stringify(first) == JSON.stringify(second), "a full kit survives the save file unchanged")
		var m4b: InvItem = kit2.get_weapon("primary")
		check(m4b.wpn_mag.mag_count == 23 and m4b.wpn_mag.mag_ammo.id == "556_2_m855" and m4b.wpn_chamber.id == "556_2_m855", "M4: 23 rounds of M855, one chambered")
		check(m4b.mods.upper_rail.def.id == "holo" and not m4b.mods.has("rear_sight") and m4b.mods.handguard.mods.tactical.def.id == "light_m3",
			"M4: holo on the rail, light on the handguard, no carry handle")
		var sg: InvItem = SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(InvItem.shotgun(AmmoDB.get_ammo("12_5_slug"), 3, false)))))
		check(sg.def.id == "m500" and sg.wpn_mag.shells.size() == 3 and sg.wpn_chamber == null, "shotgun: 3 slugs in the tube, chamber empty")
		check(is_equal_approx(kit2.get_slot("back").condition, 0.8) and kit2.get_slot("back").color_index == 1, "bag keeps its colour and wear")

		# Play the character: the player is built from the save.
		P.current = back
		rs = load("res://scenes/shooting_range.tscn").instantiate()
		root.add_child(rs)
	if f == 6:
		var pl = rs.player
		var ch: CharacterModel = pl.character
		check(ch.appearance.skin_tone.is_equal_approx(p.appearance.skin_tone) and is_equal_approx(ch.appearance.beard, 0.95), "the player looks like the character")
		check(ch.equipment.get_weapon("primary") == null and ch.equipment.get_weapon("sidearm").def.id == "m1911", "and carries the character's kit, not the test kit")
		ch.equipment.get_slot("legs").grids[1].place(InvItem.create("painkillers"), Vector2i.ZERO)
		P.store_player(pl)
		var again: Profile = P.load_profile(p.id)
		var eq3 := Equipment.new()
		SaveCodec.equipment_from(again.equipment, eq3)
		check(eq3.get_slot("legs").grids[1].item_at(Vector2i.ZERO) != null, "what you pick up is saved")
		pl.vitals.dead = true
		ch.equipment.get_slot("legs").grids[2].place(InvItem.create("ifak"), Vector2i.ZERO)
		P.store_player(pl)
		var eq4 := Equipment.new()
		SaveCodec.equipment_from(P.load_profile(p.id).equipment, eq4)
		check(eq4.get_slot("legs").grids[2].item_at(Vector2i.ZERO) == null, "a dead player isn't saved over the character")
		rs.queue_free()
		P.current = null
	if f == 10:
		menu = load("res://scenes/main_menu.tscn").instantiate()
		root.add_child(menu)
	if f == 14:
		menu._show("characters")
		var plays: Array = menu._pages.characters.find_children("Play_*", "Button", true, false)
		check(plays.size() == 2, "character list shows both characters")
		menu._new_character()
		check(menu._pages.create.visible and menu._preview.visible and not menu._gun.visible, "creator open with the character preview")
		menu._look.beard = 0
		menu._cycle("beard", 1)
		check(is_equal_approx(menu._preview.appearance.beard, 0.35), "changing an option updates the preview (stubble)")
		menu._cycle("hair", -10)
		check(menu._rows.hair.text.contains("Hair:"), "option rows are labelled")
		var before: int = P.list().size()
		var del: Button = menu._pages.characters.find_child("Delete_" + p.id, true, false)
		menu._show("characters")
		del = menu._pages.characters.find_child("Delete_" + p.id, true, false)
		del.pressed.emit()
		check(P.list().size() == before, "first Delete press only asks")
		del = menu._pages.characters.find_child("Delete_" + p.id, true, false)
		check(del.text == "Sure?", "...'Sure?'")
		del.pressed.emit()
		check(P.list().size() == before - 1 and not FileAccess.file_exists(P.dir + p.id + ".json"), "second press deletes the character")
		_wipe()
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
