extends SceneTree
## Night vision helmets: three generations with their models (goggles down and flipped
## up), prices and armour; flipping the goggles (toggle_nvg, and hold D-pad up while a
## tap still takes meds); the view comes up and brightens the world; the helmet stops
## a handgun round to the top of the head but not to the face, and a rifle round goes
## through; hostiles and the pawn shop have them now and then.
## Run: godot --headless --fixed-fps 60 -s tools/tests/nvg_test.gd

const IDS := ["nvg_helmet_1", "nvg_helmet_2", "nvg_helmet_3"]

var f := 0
var fails := 0
var rs
var me := RID()
var step := 0
var wait := 0
var hits: Array = []
var people: Array = []
var exposure0 := 1.0
var NV
var EN


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	seed(7)
	rs = load("res://scenes/shooting_range.tscn").instantiate()
	root.add_child(rs)


func _head(n):
	for hb in n._hitboxes:
		if hb.zone == "head" and hb.bone_name == "Head":
			return hb
	return null


func _shoot(n, rig_pt: Vector3, rig_dir: Vector3, ammo: String) -> void:
	var hb = _head(n)
	var world: Vector3 = hb.global_transform * (hb.to_rig.affine_inverse() * rig_pt)
	var wdir: Vector3 = (hb.global_transform.basis * (hb.to_rig.basis.inverse() * rig_dir)).normalized()
	root.get_node("/root/Ballistics").fire(world - wdir * 3.0, wdir, AmmoDB.get_ammo(ammo), me)


func _on_impact(info: Dictionary) -> void:
	if info.get("shooter", RID()) == me and info.collider is Hitbox:
		hits.append(info)


func _visual_name(cm) -> String:
	for n: Node in cm._visuals.get("head", []):
		for c in n.find_children("*", "", true, false):
			if String(c.name).begins_with("nvg_helmet"):
				return String(c.name)
	return ""


func _press(down: bool) -> void:
	var e := InputEventAction.new()
	e.action = "use_meds"
	e.pressed = down
	Input.parse_input_event(e)


func _process(_d: float) -> bool:
	f += 1
	var p = rs.player
	if f == 3:
		NV = load("res://scripts/combat/night_vision.gd")
		EN = load("res://scripts/ai/enemy.gd")
		# ---------------------------------------------------------- the items
		var ok := true
		for i in 3:
			var gi := GearDB.get_item(IDS[i])
			ok = ok and gi != null and gi.nvg_gen == i + 1 and gi.slot == "head" and gi.armor_class > 0 and "head" in gi.armor_zones
			for path: String in [gi.scene_path, "res://assets/gear/%s_up/%s_up.glb" % [IDS[i], IDS[i]], gi.texture_path, "res://assets/icons/%s.png" % IDS[i]]:
				if not ResourceLoader.exists(path):
					ok = false
					print("  missing ", path)
		check(ok, "three night vision helmets (Gen 1-3): head slot, armour, models down and up, icons")
		var v := [ItemDB.get_def(IDS[0]).value, ItemDB.get_def(IDS[1]).value, ItemDB.get_def(IDS[2]).value]
		check(v[0] < v[1] and v[1] < v[2] and v[0] >= 400, "prices rise with the generation ($%d / $%d / $%d)" % v)
		# ---------------------------------------------------------- flipping them
		var eq: Equipment = p.character.equipment
		eq.equip(GearInstance.create("nvg_helmet_2"))
		check("_up" in _visual_name(p.character), "put on, the goggles are flipped up (%s)" % _visual_name(p.character))
		check(p.toggle_nvg() and NV.active_gen(eq) == 2, "flipped down: Gen 2 on")
		check(not "_up" in _visual_name(p.character), "and the model shows them down (%s)" % _visual_name(p.character))
		exposure0 = p._env_exposure if p._env else rs.get_world_3d().environment.tonemap_exposure
	if f == 40:
		check(p.night_vision.gen == 2 and p.night_vision.fade >= 0.99 and p.night_vision._rect.visible, "the view comes up through the tube")
		var env: Environment = rs.get_world_3d().environment
		check(env.tonemap_exposure > exposure0 * 1.2, "and the world is brighter through it (exposure x%.1f)" % (env.tonemap_exposure / maxf(exposure0, 0.001)))
		p.toggle_nvg()
	if f == 80:
		var env: Environment = rs.get_world_3d().environment
		check(p.night_vision.gen == 0 and not p.night_vision._rect.visible and absf(env.tonemap_exposure - exposure0) < 0.01, "flipped up: the view and the light go back to normal")
		# The button: a hold flips them, a tap is still meds.
		_press(true)
	if f == 80 + 45:
		_press(false)
		check(NV.active_gen(p.character.equipment) == 2, "holding D-pad up flips them down")
		p.med_notice = ""
		_press(true)
	if f == 80 + 48:
		_press(false)
	if f == 80 + 52:
		check(NV.active_gen(p.character.equipment) == 2 and p.med_notice != "" and not "night vision" in p.med_notice,
			"a tap is still meds ('%s')" % p.med_notice)
		# ---------------------------------------------------------- hostiles and the shop
		var rng := RandomNumberGenerator.new()
		var count := {thug = 0, regular = 0, veteran = 0, leader = 0}
		var gens := [0, 0, 0, 0]
		var themed := 0
		for i in 2000:
			rng.seed = i
			for r: String in count:
				var id: String = EN.roll_nvg(r, "mercs", rng)
				if id != "":
					count[r] += 1
					if r == "regular":
						gens[int(id.right(1))] += 1
			if EN.roll_nvg("leader", "gangsters", rng) != "":
				themed += 1
		check(count.thug == 0 and count.regular > 40 and count.regular < 170 and count.leader > 450 and count.leader < 750,
			"hostiles: no thugs, about 1 regular in 20, about 1 leader in 3 (%s of 2000)" % str(count))
		check(gens[1] > gens[3] and gens[3] > 0 and themed == 0, "regulars: mostly Gen 1, Gen 3 rare (%s); none in costume" % str(gens.slice(1)))
		var stocked := 0
		for i in 100:
			var gr := InvGrid.new(12, 14)
			var srng := RandomNumberGenerator.new()
			srng.seed = i * 7 + 1
			load("res://scripts/levels/strip_mall.gd").roll_pawn_stock(gr, srng)
			if gr.entries.any(func(e): return (e.item as InvItem).def.id.begins_with("nvg_helmet")):
				stocked += 1
		check(stocked > 30 and stocked < 70, "the pawn shop has one about half the time (%d of 100)" % stocked)
		# ---------------------------------------------------------- real shots
		for n in rs.get_tree().get_nodes_in_group("npc"):
			if not n.has_meta("plate_test") and people.size() < 3:
				people.append(n)
		for n in people:
			n.model.equipment.equip(GearInstance.create("nvg_helmet_1"))
		me = PhysicsServer3D.body_create()
		root.get_node("/root/Ballistics").impact.connect(_on_impact)
		_shoot(people[0], Vector3(0.0, 1.79, 0.25), Vector3(0, 0, -1), "9_1_fmj124")      # forehead, above the brow
		wait = f + 20
		step = 1
	elif step == 1 and f >= wait:
		var h: Dictionary = hits[0] if not hits.is_empty() else {}
		check(h.get("result", "") == "plate" and h.get("armor", {}).get("what", "") == "helmet", "9 mm to the front of the helmet: stopped (%s)" % h.get("result", "none"))
		check(not people[0].dead, "and he's still up (head %d HP)" % roundi(people[0].damage.hp.head))
		check(people[0].model.equipment.get_slot("head").condition < 1.0, "the helmet took wear (%.2f)" % people[0].model.equipment.get_slot("head").condition)
		hits.clear()
		_shoot(people[1], Vector3(0.0, 1.69, 0.25), Vector3(0, 0, -1), "9_1_fmj124")      # the face: open
		wait = f + 20
		step = 2
	elif step == 2 and f >= wait:
		var h: Dictionary = hits[0] if not hits.is_empty() else {}
		check(h.get("result", "") != "plate" and not h.has("armor"), "9 mm to the face: under the helmet (%s)" % h.get("result", "none"))
		hits.clear()
		_shoot(people[2], Vector3(0.0, 1.79, 0.25), Vector3(0, 0, -1), "556_1_m193")      # rifle to the forehead
		wait = f + 20
		step = 3
	elif step == 3 and f >= wait:
		var h: Dictionary = hits[0] if not hits.is_empty() else {}
		check(h.has("armor") and not h.armor.stopped and h.get("result", "") != "plate", "a rifle round goes through the helmet (%s)" % h.get("result", "none"))
		print("FAILS: %d" % fails)
		quit(1 if fails else 0)
	return false
