extends SceneTree
## XP, levels and perks:
##  - The curve (100 x n^1.5 in total, capped at 50), one point a level, costs by tier,
##    tiers opening with what you own in the tree.
##  - The list: 216 perks (6 Basics), 15 in each of the twelve trees, names and texts for all.
##  - Saved with the character; a save from before XP gets credit for its record.
##  - Every tier 1 perk changes what it says it changes, in the shoot house. (The rest:
##    perk_guns_test, perk_moves_test, perk_body_test, perk_jobs_test.)
##  - The perk screen: tabs, two presses to buy, reached from the Character page.
## (No Enemy/Player class names: they depend on autoloads.)
## Run: godot --headless --fixed-fps 60 -s tools/tests/perks_test.gd

var f := 0
var fails := 0
var rs
var p
var d
var side := Vector3.ZERO
var e
var hud
var v0 := 0.0
var lad: Ladder
var rates := []


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	rs = load("res://scenes/shoot_house.tscn").instantiate()
	root.add_child(rs)


func _own(id: String, on := true) -> void:
	p.perks.owned.erase(id)
	if on:
		p.perks.owned.append(id)
	p.perks.apply_items()


## A value with and without a perk: [without, with].
func _both(id: String, fn: Callable) -> Array:
	_own(id, false)
	var a = fn.call()
	_own(id)
	var b = fn.call()
	_own(id, false)
	return [a, b]


func _press(action: String) -> void:
	for down in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = down
		Input.parse_input_event(ev)


## Every script but the list itself, as one string.
func _all_code(dir: String) -> String:
	var out := ""
	for fn in DirAccess.get_files_at(dir):
		if fn.ends_with(".gd") and fn != "perk_db.gd":
			out += FileAccess.get_file_as_string(dir + "/" + fn)
	for d in DirAccess.get_directories_at(dir):
		out += _all_code(dir + "/" + d)
	return out


func _numbers() -> void:
	check(Perks.xp_for(1) == 100 and Perks.xp_for(2) == 283 and Perks.xp_for(50) == 35355, "levels at 100, 283 ... 35,355 XP in total")
	var pk := Perks.new()
	check(pk.level() == 0 and pk.points_left() == 0, "a new character: level 0, no points")
	var ok := true
	for lv in range(1, 51):
		pk.xp = Perks.xp_for(lv)
		ok = ok and pk.level() == lv
		pk.xp = Perks.xp_for(lv) - 1
		ok = ok and pk.level() == lv - 1
	check(ok, "every level starts exactly at its XP")
	pk.xp = 10000000
	check(pk.level() == 50 and pk.points_left() == 50 and pk.progress() == 1.0, "capped at 50")
	pk = Perks.new()
	var ups := []
	pk.leveled.connect(func(l): ups.append(l))
	check(pk.gain(560) == 3 and ups == [3] and pk.points_left() == 3, "560 XP: level 3, three points")
	# Buying.
	check(pk.why_not("hurdle") == "No such perk" and not pk.buy("hurdle"), "only perks there are")
	check(pk.why_not("double_tap").begins_with("Needs 3 more Marksman perks"), "tier 2 isn't open yet: '%s'" % pk.why_not("double_tap"))
	check(pk.buy("hurdler") and pk.has("hurdler") and pk.points_left() == 2, "a tier 1 perk costs a point")
	check(not pk.buy("hurdler") and pk.points_left() == 2, "only once")
	pk.buy("fireman")
	pk.buy("pack_mule")
	check(pk.points_left() == 0 and not pk.buy("follow_through"), "no points, no perk (%s)" % pk.why_not("follow_through"))
	check(pk.count_in("scrapper") == 3 and pk.count_in("ghost") == 0, "counted by tree")
	# The list.
	check(PerkDB.PERKS.size() == 216, "216 perks")
	var bad := []
	var ready := 0
	for id: String in PerkDB.PERKS:
		var i := PerkDB.info(id)
		if i.name == "" or i.text.length() < 15 or not i.tree in PerkDB.TREES:
			bad.append(id)
		if i.ready:
			ready += 1
	check(bad.is_empty(), "all with a name, a text and a tree %s" % [bad])
	check(ready == 216, "all of them in the game")
	# Something in the game asks about every one of them.
	var code := _all_code("res://scripts")
	var idle := []
	for id: String in PerkDB.PERKS:
		if not code.contains("\"%s\"" % id):
			idle.append(id)
	check(idle.is_empty(), "and every one does something somewhere %s" % [idle])
	for t: String in PerkDB.TIERED:
		if PerkDB.in_tree(t).size() != 15 or PerkDB.in_tree(t, 1).size() != 5 or PerkDB.in_tree(t, 4).size() != 1:
			check(false, "%s: 5 / 5 / 4 / 1" % t)
	# Tiers open.
	pk = Perks.new()
	pk.xp = Perks.xp_for(50)
	var seen := {}
	for tier in [1, 2, 3, 4]:
		seen[tier] = Perks.COST[tier]
	check(seen == {1: 1, 2: 2, 3: 3, 4: 5}, "1, 2, 3 and 5 points by tier")
	# Saving.
	pk.buy("haggler")
	var pr := Profile.new()
	pr.perks = pk
	var back := Profile.from_dict(JSON.parse_string(JSON.stringify(pr.to_dict())))
	check(back.perks.xp == pk.xp and back.perks.owned == ["haggler"], "saved with the character")
	var old := Profile.from_dict({name = "Old hand", stats = {missions = 6, extracts = 4, deaths = 2, kills = 40}})
	check(old.perks.xp == 40 * 20 + 4 * 300 and old.perks.level() == 7, "a save from before XP gets credit: 40 kills, 4 extractions = level %d" % old.perks.level())
	check(old.summary().contains("Level 7"), "and the character list says so (%s)" % old.summary())
	check(Perks.from_dict({xp = 5, owned = ["nonsense", "haggler", "haggler"]}).owned == ["haggler"], "junk in a save is dropped")


func _guns() -> void:
	var fa = p.primary_fa
	p.switch_weapon("rifle")
	# Topped Off.
	var len_of := func() -> float:
		fa.stop_reload()
		fa.mag_count = 5
		fa.chambered = AmmoDB.get_ammo("556_1_m193")
		fa._start_reload()
		var n: float = fa._reload_len if fa.reloading else 0.0
		fa.stop_reload()
		return n
	p.character.equipment.equip(GearInstance.create("chest_rig" if GearDB.get_item("chest_rig") else "plate_carrier"))
	check(p.character.equipment.store(InvItem.magazine(AmmoDB.get_ammo("556_1_m193"), 30, "mag_stanag")), "a spare magazine")
	var r := _both("topped_off", len_of)
	check(r[0] > 0.5 and absf(r[1] / r[0] - 0.75) < 0.01, "Topped Off: %.2f -> %.2f s with rounds still in it" % r)
	var empty_len := func() -> float:
		fa.stop_reload()
		fa.mag_count = 0
		fa.chambered = null
		fa._start_reload()
		var n: float = fa._reload_len
		fa.stop_reload()
		return n
	r = _both("topped_off", empty_len)
	check(absf(r[1] / r[0] - 1.0) < 0.01, "but not from empty")
	# Quick Draw, at each stage of a reload.
	for stage in [0.1, 0.45, 0.7]:
		for own in [false, true]:
			_own("quick_draw", own)
			p.switch_weapon("rifle")
			fa.mag_count = 0
			fa.chambered = null
			fa.slide_locked = true
			for g in p.character.equipment.grids():
				for en in g.entries:
					if en.item.def.id == "mag_stanag":
						en.item.mag_count = 30
			fa._start_reload()
			fa._reload_len = 1.0
			for i in int(stage * 100):
				fa._update_reload(0.01)
			p.switch_weapon()
			if own:
				check(p.active_weapon == "pistol" and not fa.reloading, "Quick Draw: Y at %d%% of the reload draws the 1911" % (stage * 100))
				check(fa.has_mag and (stage < 0.6 or fa.chambered != null), "   and the rifle still has a magazine in it")
				var held := 0
				for g in p.character.equipment.grids():
					for en in g.entries:
						held += 1 if en.item.def.id == "mag_stanag" else 0
				check(held == 1, "   and the other's in your gear (%d)" % held)
			else:
				check(p.active_weapon == "rifle" and fa.reloading, "without it you're stuck reloading (%d%%)" % (stage * 100))
				fa.stop_reload()
			fa.stop_reload()
	_own("quick_draw", false)
	p.switch_weapon("rifle")
	# Nimble Thumbs.
	r = _both("nimble_thumbs", func() -> float: return fa._thumbs())
	check(absf(r[1] / r[0] - 1.3) < 0.001, "Nimble Thumbs: loose rounds 30%% faster")
	# First Shot Counts.
	p.aiming = true
	p.velocity = Vector3(3, 0, 0)
	fa._rested = true
	r = _both("first_shot", func() -> float: return fa.spread_degrees())
	check(r[1] < 0.05 and r[0] > r[1] * 3.0, "First Shot Counts: %.3f -> %.3f deg" % r)
	fa._rested = false
	r = _both("first_shot", func() -> float: return fa.spread_degrees())
	check(is_equal_approx(r[0], r[1]), "only the first")
	p.aiming = false
	p.velocity = Vector3.ZERO
	# Braced.
	p.crouching = true
	r = _both("braced", func() -> float:
		var s := 0.0
		for i in 5:
			p.pitch = 0.0
			fa._shots_in_burst = 1
			fa._shoot(AmmoDB.get_ammo("556_1_m193"))
			s += p.pitch
		return s)
	check(r[0] > 0.0 and absf(r[1] / r[0] - 0.85) < 0.01, "Braced: crouched and still, %.2f -> %.2f deg of climb" % r)
	p.crouching = false
	r = _both("braced", func() -> float:
		p.pitch = 0.0
		fa._shots_in_burst = 1
		fa._shoot(AmmoDB.get_ammo("556_1_m193"))
		return p.pitch)
	check(absf(r[1] / r[0] - 1.0) < 0.01, "standing: no difference")
	p.pitch = 0.0
	p._recoil_recover = 0.0


func _body() -> void:
	var v = p.vitals
	# Pressure Dressing.
	r = _both("pressure_dressing", func() -> float:
		v._process(0.0)
		var dm := DamageModel.new()
		dm.bleed_k = v.damage.bleed_k
		dm.add_wound({zone = "arm_l", bone = "", rate = 10.0, heavy = true, through = false, lost = 0.0})
		return dm.tick(1.0))
	check(r[0] > 0.0 and absf(r[1] / r[0] - 0.8) < 0.01, "Pressure Dressing: %.1f -> %.1f ml a second" % r)
	# Pocket Medic, Dry Swallow.
	p.character.equipment.store(InvItem.create("painkillers"))
	r = _both("pocket_medic", func() -> float:
		v.pain = 1.0
		v.painkiller_time = 0.0
		v.use_meds()
		var t: float = v.use_left
		v._cancel_use()
		return t)
	check(r[0] > 0.0 and absf(r[1] / r[0] - 0.75) < 0.01, "Pocket Medic: painkillers in %.2f, not %.2f s" % [r[1], r[0]])
	r = _both("dry_swallow", func() -> float:
		p.character.equipment.store(InvItem.create("painkillers"))
		v.pain = 1.0
		v.painkiller_time = 0.0
		v.use_meds()
		v._finish_use()
		return v.painkiller_time)
	check(r == [120.0, 180.0], "Dry Swallow: %d -> %d s" % r)
	v.painkiller_time = 0.0
	v.pain = 0.0
	# Thick Skin.
	var frag = load("res://scripts/combat/explosion.gd").steel_frag()
	var hurt := func(a: AmmoType) -> float:
		var info := {ammo = a, zone = "leg_l", damage = 10.0, result = "stopped", bone = "", organs = [], wound = {zone = "leg_l", bone = "", rate = 1.0, heavy = false, through = false, lost = 0.0}, position = p.global_position, exit_pos = null, normal = Vector3.UP, collider = p.hitboxes[0], direction = Vector3.FORWARD}
		var before: float = v.damage.hp.leg_l
		v.take_hit(info)
		var lost: float = before - v.damage.hp.leg_l
		v.damage = DamageModel.new()
		v.damage.set_body_mass(p.character.body_mass_kg())
		return lost
	r = _both("thick_skin", hurt.bind(frag))
	check(r[0] > 0.0 and absf(r[1] / r[0] - 0.75) < 0.01, "Thick Skin: a fragment takes %.1f, not %.1f" % [r[1], r[0]])
	r = _both("thick_skin", hurt.bind(AmmoDB.get_ammo("45_1_fmj230")))
	check(is_equal_approx(r[0], r[1]), "a bullet hits as hard as ever")
	v.flash = 0.0
	v.pain = 0.0
	# Good Posture.
	var Arm = load("res://scripts/combat/armor.gd")
	r = _both("good_posture", func() -> float:
		var plate = Arm.plate("plate_iii")
		var hb = p.hitboxes.filter(func(h): return h.zone == "thorax")[0]
		var hit := {item = plate, side = "front", wear = 0.8 if p.perks.has("good_posture") else 1.0}
		check(hb.receiver == p, "   (your hit boxes report to you)")
		Arm.resolve(hit, AmmoDB.get_ammo("45_1_fmj230"), 250.0, 500.0)
		return 1.0 - plate.condition)
	check(r[0] > 0.0 and absf(r[1] / r[0] - 0.8) < 0.01, "Good Posture: a plate loses %.4f, not %.4f" % [r[1], r[0]])
	p.character.equipment.equip(GearInstance.create("plate_carrier"))
	p.character.equipment.get_slot("vest").grids[0].place(Arm.plate("plate_iii"), Vector2i.ZERO)
	var wear := []
	for own in [false, true]:
		_own("good_posture", own)
		for hb in p.hitboxes:
			if hb.zone == "thorax":
				var at: Vector3 = hb.global_transform * (hb.to_rig.affine_inverse() * Vector3(0.0, 1.3, 0.1))
				var ph: Dictionary = Arm.plate_hit(hb, at, p.global_transform.basis.z)
				if not ph.is_empty():
					wear.append(ph.wear)
					break
	check(wear == [1.0, 0.8], "worked out from whose plate it is %s" % [wear])
	_own("good_posture", false)
	# Hurdler, Pack Mule, Catch Your Breath, Follow Through.
	r = _both("pack_mule", func() -> float: return p.felt_weight())
	check(absf((r[0] - r[1]) - 4.536) < 0.01, "Pack Mule: 10 lb off")
	r = _both("catch_your_breath", func() -> float:
		p.stamina.value = 20.0
		p.stamina.winded = true
		p._exert(0.001)
		return 1.0 if p.stamina.winded else 0.0)
	check(r == [1.0, 0.0], "Catch Your Breath: at 20% you're off again")
	p.stamina.winded = false
	p.stamina.value = 3.0
	p.stamina.spend(6.0)
	check(p.stamina.winded, "a swing with 3 stamina left winds you")
	p.stamina.refund(6.0)
	check(not p.stamina.winded and p.stamina.value > 0.0, "Follow Through: unless it hit someone")
	p.stamina.value = p.stamina.max_value
	# Foam Earplugs.
	r = _both("foam_earplugs", func() -> float:
		p.ears_ringing = 0.0
		p.feel_blast(43.0)
		var s: float = p.ears_ringing
		p.ears_ringing = 0.0
		p.blast_shake = 0.0
		return s)
	check(absf(r[1] / r[0] - 0.5) < 0.01, "Foam Earplugs: ears ring %.0f, not %.0f s" % [r[1], r[0]])
	# Quick Stick, Peephole Pro.
	r = _both("quick_stick", func() -> float: return p.place_time())
	check(r == [0.8, 0.4], "Quick Stick: C4 in 0.4 s, not 0.8")
	r = _both("peephole_pro", func() -> float:
		p.keyhole._yaw = 0.0
		p.keyhole.look(500.0, 0.0)
		return p.keyhole._yaw)
	check(r == [35.0, 65.0], "Peephole Pro: 65 degrees round, not 35")
	p.keyhole._yaw = 0.0
	# Grenade Pockets.
	_own("grenade_pockets")
	var gr := InvGrid.new(1, 1)
	var a := InvItem.create("m67")
	gr.place(a, Vector2i.ZERO)
	check(gr.merge_stacks(InvItem.create("m67")) == 0 and a.count == 2, "Grenade Pockets: two in a square")
	check(gr.merge_stacks(InvItem.create("m67")) == 1, "not three")
	var Hand = load("res://scripts/weapons/grenade_hand.gd")
	Hand.take_one({item = a, grid = gr})
	check(a.count == 1 and gr.entries.size() == 1, "throwing one leaves the other")
	Hand.take_one({item = a, grid = gr})
	check(gr.entries.is_empty(), "then none")
	a.count = 2
	check(SaveCodec.item_from(SaveCodec.item_to(a)).count == 2, "a pair saves")
	_own("grenade_pockets", false)
	gr.place(InvItem.create("m67"), Vector2i.ZERO)
	check(gr.merge_stacks(InvItem.create("m67")) == 1, "without it: one to a square")


var r: Array = []


func _trade() -> void:
	var Shop = load("res://scripts/levels/shop_counter.gd")
	var s = Shop.new("Test shop")
	var it := InvItem.create("m67")       # worth $300
	r = _both("haggler", func() -> float: return float(s.buy_price(it)))
	check(r == [375.0, 345.0], "Haggler: a $300 grenade costs $%d, not $%d" % [r[1], r[0]])
	r = _both("silver_tongue", func() -> float: return float(s.sell_price(it)))
	check(r == [120.0, 150.0], "Silver Tongue: sells for $%d, not $%d" % [r[1], r[0]])
	var P = root.get_node("/root/Profiles")
	var eq: Equipment = P._rainy_day_kit()
	var gun: InvItem = eq.get_weapon("sidearm")
	check(gun.wpn_mag.mag_count == 7 and gun.wpn_chamber != null and eq.get_slot("legs").grids[0].entries.size() == 1, "Rainy Day Kit: a loaded 1911 and a spare")
	var eq2 := Equipment.new()
	SaveCodec.equipment_from(JSON.parse_string(JSON.stringify(SaveCodec.equipment_to(eq))), eq2)
	check(s.sell_price(eq2.get_weapon("sidearm")) == 0 and s.sell_price(eq2.get_slot("legs").grids[0].entries[0].item) == 0, "worth nothing at the pawn shop, even after a save")
	check(s.sell_price(InvItem.pistol(AmmoDB.get_ammo("45_1_fmj230"))) > 100, "an ordinary one still is")
	s.free()


func _stealth() -> void:
	var eq: Equipment = p.character.equipment
	eq.unequip("vest")
	eq.equip(GearInstance.create("tshirt", 2))       # black
	eq.equip(GearInstance.create("pants", GearDB.get_item("pants").colors.find(GearDB.COLOR_NAMES.black)))
	check(p.dark_clothes(), "black T-shirt and trousers are dark")
	r = _both("dressed_for_it", func() -> float: return p.hidden_mult(0.1))
	check(r == [1.0, 0.7], "Dressed for It: seen from 30% less far in the dark")
	_own("dressed_for_it")
	check(p.hidden_mult(0.9) == 1.0, "not in the light")
	eq.equip(GearInstance.create("tshirt", 0))       # white
	check(not p.dark_clothes() and p.hidden_mult(0.1) == 1.0, "nor in a white T-shirt")
	_own("dressed_for_it", false)
	# Soft Soles: a hostile with his back to you, 3 m off, you walking.
	r = _both("soft_soles", func() -> float:
		e.awareness = 0.0
		e.state = 0
		e.target = p
		e.global_position = p.global_position + Vector3(0, 0, 3.0)
		e.rotation.y = PI
		p.velocity = Vector3(2.5, 0, 0)
		e._perceive(0.1)
		p.velocity = Vector3.ZERO
		return e.awareness)
	check(r[0] > 0.3 and r[1] < 0.05, "Soft Soles: walking 10 ft behind him, awareness %.2f -> %.2f" % r)
	# Doors: heard close by, less so crouched, not at all with Slow Hands.
	var heard := func(crouched: bool, dist: float) -> bool:
		p.crouching = crouched
		e.awareness = 0.0
		e.state = 0
		e.can_see_target = false
		e.global_position = d.interact_point() - Vector3(0, 1, 0) + side * dist
		d.use(p)
		p.crouching = false
		return e.awareness > 0.2
	check(heard.call(false, 5.0), "a hostile 16 ft off hears you open a door")
	check(not heard.call(false, 9.0), "not one 30 ft off")
	check(not heard.call(true, 5.0) and heard.call(true, 2.0), "crouched: only right by it")
	_own("slow_hands")
	check(not heard.call(true, 2.0), "Slow Hands: crouched, not even then")
	check(heard.call(false, 5.0), "standing up you're as loud as ever")
	_own("slow_hands", false)
	if d.is_open:
		d.close()
	# Bad Bulb.
	var fa = p.primary_fa
	var lights: Array = []
	for n in rs.find_children("*", "StaticBody3D", true, false):
		if n.has_meta("light_fixture") and not n.dead:
			lights.append(n)
	check(not lights.is_empty(), "a light to shoot at")
	var L: Vector3 = lights[0].global_position
	check(fa._aimed_at_light(L + Vector3(0.4, -1.2, 0), (L - (L + Vector3(0.4, -1.2, 0))).normalized()), "Bad Bulb knows a shot at a light")
	check(not fa._aimed_at_light(L + Vector3(0.4, -1.2, 0), Vector3.DOWN), "from one at the floor")
	var loud := []
	var on_shot := func(_o, _s, l): loud.append(l)
	root.get_node("/root/Ballistics").gunshot.connect(on_shot)
	p.global_position = L + Vector3(0.6, -2.3, 0)
	p.head.position.y = 1.62
	var v: Vector3 = L - p.fp_camera.global_position
	p.rotation.y = atan2(-v.x, -v.z)
	p.pitch = rad_to_deg(atan2(v.y, Vector2(v.x, v.z).length()))
	p._process(0.0)
	var was: float = fa.stats.loudness
	for can in [1.0, 0.3]:
		fa.stats.loudness = can
		for own in [false, true]:
			_own("bad_bulb", own)
			fa._rested = true
			_own("first_shot")
			p.aiming = true
			fa._shoot(AmmoDB.get_ammo("556_1_m193"))
			p.aiming = false
	root.get_node("/root/Ballistics").gunshot.disconnect(on_shot)
	check(loud == [1.0, 1.0, 0.3, 0.02], "Bad Bulb: a suppressed shot at a light isn't heard, a bare one is %s" % [loud])
	fa.stats.loudness = was
	_own("bad_bulb", false)
	_own("first_shot", false)


func _process(_dt: float) -> bool:
	f += 1
	if f == 2:
		_numbers()
	if f == 200:
		p = rs.player
		hud = rs._hud
		for x in rs.enemies:
			x.set_physics_process(false)
			x.set_process(false)
		e = rs.enemies[0]
		check(p.perks.level() == 50 and p.perks.owned.is_empty(), "test levels: 50 points to try perks with")
		var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
		for door in rs.get_tree().get_nodes_in_group("door"):
			if door.is_open or door.ballistic == "steel_door":
				continue
			var dp: Vector3 = door.interact_point()
			var n: Vector3 = door.global_transform.basis.z
			n = Vector3(n.x, 0, n.z).normalized()
			for sv in [n, -n]:
				if d == null and space.intersect_ray(PhysicsRayQueryParameters3D.create(dp + sv * 4.0, dp, 1)).is_empty() and space.intersect_ray(PhysicsRayQueryParameters3D.create(dp - sv * 2.0, dp, 1)).is_empty():
					d = door
					side = sv
		check(d != null, "a shut wood door with a run up to it")
		_guns()
		_body()
		_trade()
		_stealth()
	# Shoulder Check: first without the perk, then with it.
	if f == 220 or f == 320:
		_own("shoulder_check", f == 320)
		p.stamina.value = p.stamina.max_value
		p.stamina.winded = false
		p.global_position = d.interact_point() - Vector3(0, 1.0, 0) + side * 3.6
		p.velocity = Vector3.ZERO
		p.rotation.y = atan2(side.x, side.z)
		Input.action_press("move_forward")
		v0 = p.stamina.value
	if (f > 220 and f < 300) or (f > 320 and f < 400):
		p.sprinting = true
	if f == 300:
		check(not d.broken, "sprinting into a door just stops you")
		Input.action_release("move_forward")
	if f == 400:
		Input.action_release("move_forward")
		p.sprinting = false
		check(d.broken, "Shoulder Check: you go through it")
		check((p.global_position - d.global_position).dot(side) < 0.0, "and out the other side (%.1f m)" % (p.global_position - d.global_position).dot(side))
	# Night Eyes: the lights go out.
	if f == 410:
		for n in rs.find_children("*", "StaticBody3D", true, false):
			if n.has_meta("light_fixture"):
				n.shoot_out()
		v0 = p.get_world_3d().environment.ambient_light_energy
		p.global_position = rs.rooms.values()[0]
	if f == 520:
		check(is_equal_approx(p.get_world_3d().environment.ambient_light_energy, v0), "in the dark, dark (%.2f)" % v0)
		_own("night_eyes")
	if f == 660:
		var now: float = p.get_world_3d().environment.ambient_light_energy
		check(now > v0 + 0.25, "Night Eyes: your eyes get used to it (%.2f -> %.2f)" % [v0, now])
		_own("night_eyes", false)
		# Nose for Loot.
		var c = rs.caches[0]
		c.searched = false
		p.global_position = c.global_position + Vector3(3.0, 0.1, 0)
		hud._ping_t = 0.0
	if f == 664:
		check(not hud._ping.visible, "caches keep quiet")
		_own("nose_for_loot")
		hud._ping_t = 0.0
	if f == 667:
		check(hud._ping.visible and hud._ping.text.begins_with("SUPPLY CACHE"), "Nose for Loot: '%s'" % hud._ping.text)
		for c in rs.caches:
			c.searched = true
		hud._ping_t = 0.0
	if f == 669:
		check(not hud._ping.visible, "not once you've been in it")
		_own("nose_for_loot", false)
	# The screen.
	if f == 670:
		p.perks.owned.clear()
		hud._set_paused(true)
		hud._open_character()
	if f == 675:
		var page = hud.character_page
		check(page.visible and page._level.text == "LEVEL 50" and page.perks_button.text == "Perks  (50 points)", "the Character page shows the level and the points (%s)" % page.perks_button.text)
		check(root.gui_get_focus_owner() == page.perks_button, "Perks is highlighted")
		page.perks_button.pressed.emit()
	if f == 680:
		var pg = hud.perk_page
		check(pg.visible and not hud.character_page.visible and pg.buttons.size() == 15, "it opens the perks: 15 in the first tree")
		check(root.gui_get_focus_owner() == pg.buttons.topped_off, "the first one's highlighted")
		_press("vault")
	if f == 686:
		var pg = hud.perk_page
		check(pg.tree_id == "breacher", "R1: the next tree (%s)" % pg.tree_id)
		_press("cover")
	if f == 692:
		_press("cover")
	if f == 698:
		var pg = hud.perk_page
		check(pg.tree_id == "basics" and pg.buttons.size() == 6, "L1 twice: back past the first to the Basics (%s)" % pg.tree_id)
		pg.show_tree("scavenger")
	if f == 704:
		var pg = hud.perk_page
		pg.buttons.haggler.pressed.emit()
		check(not p.perks.has("haggler") and pg._status.text.contains("again"), "one press asks (%s)" % pg._status.text)
		pg.buttons.haggler.pressed.emit()
		check(p.perks.has("haggler") and pg._points.text.begins_with("49"), "two buy it (%s)" % pg._points.text)
		pg.buttons.jackpot.pressed.emit()
		pg.buttons.jackpot.pressed.emit()
		check(not p.perks.has("jackpot") and pg._status.text.contains("Needs"), "a capstone wants more first: '%s'" % pg._status.text)
		# Quirks: taken for nothing, and dropped the same way.
		pg.show_tree("quirks")
		pg.buttons.cowboy.pressed.emit()
		check(pg._status.text.contains("take it"), "a quirk's free: '%s'" % pg._status.text)
		pg.buttons.cowboy.pressed.emit()
		check(p.perks.has("cowboy") and pg._points.text.begins_with("49"), "taken: '%s'" % pg._status.text)
		pg.buttons.cowboy.pressed.emit()
		pg.buttons.cowboy.pressed.emit()
		check(not p.perks.has("cowboy"), "and dropped again")
		_press("ui_cancel")
	if f == 712:
		check(not hud.perk_page.visible and hud.character_page.visible, "B: back to the Character page")
		hud._set_paused(false)
		p.perks.owned.clear()
		check(not hud.character_page.visible and not hud.perk_page.visible, "and resuming closes it all")
		lad = Ladder.make(rs, Vector3(200, 0, 200), Vector3(0, 0, 1), 0.0, 9.0, 8.0, Vector3(200, 8, 199), null)
	# Fireman: a second on the ladder up, then down, without and with it.
	if f in [720, 860]:
		_own("fireman", f == 860)
		p.global_position = lad.climb_point(3.0)
		p.start_climb(lad, false)
		p._climb = {phase = "rungs"}
		v0 = p.global_position.y
		Input.action_press("move_forward")
	if f in [780, 920]:
		rates.append(p.global_position.y - v0)
		v0 = p.global_position.y
		Input.action_release("move_forward")
		Input.action_press("move_back")
	if f in [810, 950]:
		rates.append((v0 - p.global_position.y) * 2.0)
		Input.action_release("move_back")
		p.ladder = null
	if f == 960:
		check(absf(rates[2] / rates[0] - 1.5) < 0.1 and absf(rates[3] / rates[1] - 3.0) < 0.3, "Fireman: up %.1f -> %.1f m/s, down %.1f -> %.1f" % [rates[0], rates[2], rates[1], rates[3]])
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
