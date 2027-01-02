extends "res://tools/tests/perk_case.gd"
## The Survivor perks past tier 1, what quirks do to your body, your eyes, your HUD and
## what you'll put on, and the inventory perks (Secure Pouch, Plate Doctor, Field Armorer).
## Run: godot --headless --fixed-fps 60 -s tools/tests/perk_body_test.gd

var hud
var v                                    ## Vitals.


func run() -> void:
	await yard()
	hud = load("res://scripts/hud.gd").new()
	hud.player = p
	world.add_child(hud)
	v = p.vitals
	await ticks(3)
	await _limbs()
	await _bleeding()
	await _plates()
	await _not_today()
	await _quirks()
	await _hud()
	await _inventory()
	_scars()
	_rules()


func _hit(zone: String, dmg: float, extra := {}) -> void:
	var info := {ammo = AmmoDB.get_ammo("45_1_fmj230"), zone = zone, damage = dmg, result = "stopped", bone = "", organs = [],
		wound = {zone = zone, bone = "", rate = 1.0, heavy = false, through = false, lost = 0.0}, position = p.global_position, exit_pos = null,
		normal = Vector3.UP, collider = p.hitboxes[0], direction = Vector3.FORWARD}
	info.merge(extra, true)
	p.take_hit(info)


func _cut(rate: float, inside := false) -> Dictionary:
	var w := {zone = "stomach" if inside else "arm_l", bone = "", rate = rate, heavy = false, through = false, lost = 0.0}
	if inside:
		w.internal = true
	v.damage.add_wound(w)
	return w


func _limbs() -> void:
	# Field Splint.
	var dm = v.damage
	dm.broken["leg_l"] = true
	var broken: float = dm.mobility()
	check(broken < 0.5 and not v.use_meds().begins_with("Splint"), "a broken leg: %.0f%% speed, and no fixing it" % (broken * 100.0))
	only(["field_splint"])
	check(v.use_meds() == "Splinting the leg..." and v.using == "improvised_splint", "Field Splint: D-pad up starts on it")
	await seconds(6.2)
	check(v.using == "" and dm.mobility() > broken * 1.8, "splinted: %.0f%% speed" % (dm.mobility() * 100.0))
	check(v.use_meds() != "Splinting the leg...", "once is enough")
	heal()
	# One-Handed.
	v.damage.hp.arm_r = 10.0
	var aim := func() -> float:
		v._process(0.0)
		return 1.0 - v.damage.steadiness()
	var r := await both("one_handed", aim)
	check(r[0] > 0.1 and absf(r[1] / r[0] - 0.5) < 0.02, "One-Handed: a hurt arm costs %.2f, not %.2f" % [r[1], r[0]])
	# Nerves of Steel: the worse it is the steadier you are.
	var fa = p.primary_fa
	p.switch_weapon("rifle")
	await ticks(20)
	p.aiming = true
	v.damage.hp.thorax = 25.0
	r = await both("nerves_of_steel", func() -> float: return fa.spread_degrees())
	heal()
	own("nerves_of_steel")
	var well: float = fa.spread_degrees()
	own("nerves_of_steel", false)
	check(r[1] < well * 0.9 and r[0] > well, "Nerves of Steel: hurt you shoot %.3f deg, better than the %.3f when you're fine (%.3f without it)" % [r[1], well, r[0]])
	p.aiming = false
	# Second Wind.
	only(["second_wind"])
	p.stamina.value = 1.0
	p.stamina.spend(5.0)
	p._exert(0.001)
	check(p.stamina.value >= p.stamina.max_value * 0.99 and not p.stamina.winded, "Second Wind: run dry and it all comes back")
	p.stamina.value = 1.0
	p.stamina.spend(5.0)
	p._exert(0.001)
	check(p.stamina.winded, "once")
	heal()
	only([])


func _bleeding() -> void:
	# Field Surgeon.
	p.character.equipment.equip(GearInstance.create("cargo_pants" if GearDB.get_item("cargo_pants") else "pants"))
	give(InvItem.create("ifak"))
	give(InvItem.create("ifak"))
	var w := _cut(12.0, true)
	check(v.use_meds() != "Operating. Hold still..." and v.using != "surgery", "bleeding inside: nothing for it")
	v._cancel_use()
	only(["field_surgeon"])
	var kits := count_of("ifak")
	check(v.use_meds() == "Operating. Hold still...", "Field Surgeon: an IFAK and 15 seconds")
	press("move_forward", true)
	var at: Vector3 = p.global_position
	await seconds(1.0)
	press("move_forward", false)
	check(p.global_position.distance_to(at) < 0.1, "you can't walk about while you do it")
	await seconds(14.5)
	check(w.rate == 0.0 and count_of("ifak") == kits - 1, "it's stopped")
	heal()
	# Stitch in Time: half the blood back if you start within five seconds.
	only(["stitch_in_time"])
	give(InvItem.create("ifak"))
	var backs := []
	for late in [false, true]:
		heal()
		var c := _cut(30.0)
		await seconds(6.0 if late else 2.0)
		v.use_meds()
		await seconds(5.3)
		backs.append(v.damage.blood_max - v.damage.blood_ml - float(c.lost))
		give(InvItem.create("ifak"))
	check(backs[0] < -20.0 and absf(backs[1]) < 5.0, "Stitch in Time: %.0f ml back when you're quick, %.0f when you're not" % [-backs[0], -backs[1]])
	heal()
	# Blood Bank's pint.
	only([])
	give(InvItem.create("blood_bag"))
	v.damage.blood_ml = v.damage.blood_max * 0.75
	var low: float = v.damage.blood_ml
	check(v.use_meds() == "Hanging the blood...", "a pint of your own: D-pad up hangs it")
	await seconds(8.3)
	check(absf(v.damage.blood_ml - low - 473.0) < 2.0 and count_of("blood_bag") == 0, "473 ml back, and that was the only one")
	heal()
	# Glass Cannon bleeds faster.
	var r := await both("glass_cannon", func() -> float:
		v._process(0.0)
		return v.damage.bleed_k)
	check(r == [1.0, 1.25], "Glass Cannon: you bleed 25% faster")
	# Adrenaline Junkie: no pills.
	give(InvItem.create("painkillers"))
	r = await both("adrenaline_junkie", func() -> bool:
		v.pain = 1.0
		v.use_meds()
		var took: bool = v.using == "painkillers"
		v._cancel_use()
		return took)
	check(r == [true, false], "Adrenaline Junkie: painkillers do nothing for you")
	heal()
	v.pain = 0.0
	only(["adrenaline_junkie", "loud_and_proud"])
	var e = foe(Vector3(0, 0, -8), "pistol", "thug")
	p.on_kill(e)
	check(is_equal_approx(e.xp_mult, 1.25), "Loud and Proud: a kill's worth 25% more")
	v.damage.hp.thorax = 20.0
	p.on_kill(e)
	check(is_equal_approx(e.xp_mult, 2.5), "and double that for the Adrenaline Junkie when he's badly hurt")
	var P = root.get_node("/root/Profiles")
	check(P.kill_xp(e) == roundi(P.RANK_XP.thug * 2.5), "it's in the XP (%d for a thug)" % P.kill_xp(e))
	e.queue_free()
	heal()
	only([])


func _plates() -> void:
	# Spall Guard, Shake It Off.
	var plate := func() -> Dictionary:
		return {result = "plate", damage = 6.0, armor = {stopped = true, spall = {zone = "arm_l", damage = 8.0, rate = 4.0}, level = "III", material = "steel"}}
	var r := await both("spall_guard", func() -> int:
		heal()
		_hit("thorax", 6.0, plate.call())
		return v.damage.wounds.size())
	check(r == [1, 0], "Spall Guard: a steel plate's splinters stay out of your arms")
	r = await both("shake_it_off", func() -> float:
		heal()
		p.pitch = 0.0
		p._recoil_recover = 0.0
		var yaw: float = p.rotation.y
		_hit("thorax", 20.0, plate.call())
		return absf(p.pitch) + absf(rad_to_deg(p.rotation.y - yaw)))
	check(r[0] > 0.0 and r[1] == 0.0, "Shake It Off: a stopped round doesn't move your aim (%.1f deg without)" % r[0])
	heal()


func _not_today() -> void:
	only(["not_today"])
	var e = foe(Vector3(0, 0, -6), "pistol", "regular", true)
	_hit("thorax", 500.0)
	check(not v.dead and v.down_t > 2.0 and v.damage.hp.thorax > 0.0, "Not Today: that should have killed you")
	check(p.crouching and not p.can_act(), "you're on the floor")
	check(e._target_dead(), "and they think it did")
	await seconds(3.7)
	check(p.can_act() and not v.dead, "then you're up")
	_hit("thorax", 500.0)
	check(v.dead, "not twice")
	heal()
	v.cheated = false
	for i in 6:                                # (one that misses the brain is capped)
		_hit("head", 500.0)
	check(v.dead, "and not from a shot to the head")
	heal()
	v.close_call = false
	e.queue_free()
	only([])
	p._set_crouch(false)
	await ticks(5)


func _quirks() -> void:
	# Minimalist.
	var eq: Equipment = p.character.equipment
	for s in ["vest", "back", "torso_outer"]:
		eq.unequip(s)
	for s in ["primary"]:
		eq.disarm(s)
	for g in eq.grids(true):
		g.entries.clear()
	check(p.carried_weight() < 9.0, "%.0f lb on you" % (p.carried_weight() / 0.4536))
	var r := await both("minimalist", func() -> float: return p.moves.speed_mult())
	check(absf(r[1] / r[0] - 1.1) < 0.001, "Minimalist: 10% faster")
	eq.equip(GearInstance.create("backpack"))
	for i in 6:
		give(InvItem.create("gold"))
	eq.arm(InvItem.m14(AmmoDB.all_for(".308 Win")[0]))
	r = await both("minimalist", func() -> Array: return [p.moves.speed_mult(), p.felt_weight()])
	check(is_equal_approx(r[1][0], r[0][0]) and absf(r[1][1] / r[0][1] - 1.25) < 0.01, "not with %.0f lb, which feels like %.0f" % [p.carried_weight() / 0.4536, r[1][1] / 0.4536])
	eq.unequip("back")
	eq.disarm("primary")
	# Night Owl.
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_energy = 0.3
	world.add_child(env)
	await ticks(3)
	only(["night_owl"])
	var dark: Array = _light(env, 0.05)
	var bright: Array = _light(env, 1.0)
	check(dark[0] > 0.9 and is_equal_approx(dark[1], 1.0), "Night Owl: a dark room's lit up (ambient %.2f)" % dark[0])
	check(bright[1] > 2.0 and bright[0] < 0.35, "a bright one's washed out (exposure %.1f)" % bright[1])
	only([])
	p._night_eyes(0.01)
	check(is_equal_approx(env.environment.tonemap_exposure, 1.0) and is_equal_approx(env.environment.ambient_light_energy, 0.3), "drop it and your eyes are your own again")
	env.queue_free()
	await ticks(2)


func _light(env: WorldEnvironment, lit: float) -> Array:
	p._env = env.environment
	p._env_base = 0.3
	p._env_exposure = 1.0
	for i in 240:
		p._dark_t = 1.0                        # (the yard has no lamps: say how light it is)
		p._dark_goal = 1.0 - smoothstep(0.15, 0.55, lit)
		p._glare_goal = smoothstep(0.6, 1.0, lit)
		p._night_eyes(1.0 / 60.0)
	return [env.environment.ambient_light_energy, env.environment.tonemap_exposure]


func _hud() -> void:
	p.switch_weapon("pistol")
	await ticks(10)
	var showing := func() -> int:
		var n := 0
		for c in [hud._crosshair, hud._status, hud._ammo_big, hud._ammo_info, hud._load, hud._prompt, hud._objective, hud._body_root, hud._hint]:
			if c.visible:
				n += 1
		return n
	check(showing.call() >= 8, "a HUD")
	only(["old_school"])
	await ticks(3)
	check(showing.call() == 0, "Old School: none")
	hud.open_inventory()
	await ticks(2)
	check(hud.inventory.is_open(), "you can still go through your pockets")
	hud.inventory.close()
	only([])
	await ticks(3)
	check(showing.call() >= 8, "drop it and it's back")


func _find(inv, kind: String, key: String) -> int:
	for i in inv._targets.size():
		var t: Dictionary = inv._targets[i]
		if t.kind == kind and String(t.get("slot", "")) == key:
			return i
	return -1


func _cell(inv, grid, cell := Vector2i.ZERO) -> int:
	for i in inv._targets.size():
		var t: Dictionary = inv._targets[i]
		if t.kind == "cell" and t.grid == grid and t.cell == cell:
			return i
	return -1


func _inventory() -> void:
	var inv = hud.inventory
	var eq: Equipment = p.character.equipment
	# Secure Pouch.
	check(eq.pouch == null, "no pouch")
	own("secure_pouch")
	check(eq.pouch != null and eq.pouch.size == Vector2i(1, 2), "Secure Pouch: 1 x 2")
	hud.open_inventory()
	await ticks(1)
	check(_cell(inv, eq.pouch) >= 0 and inv._labels.any(func(l): return l.text == "SECURE POUCH"), "it's in the inventory")
	inv._held = InvItem.create("gold")
	inv._cursor = _cell(inv, eq.pouch)
	inv._drop()
	check(eq.pouch.item_at(Vector2i.ZERO) != null, "gold goes in it")
	var back := Equipment.new()
	SaveCodec.equipment_from(JSON.parse_string(JSON.stringify(SaveCodec.equipment_to(eq))), back)
	check(back.pouch != null and back.pouch.item_at(Vector2i.ZERO).def.id == "gold", "and is saved")
	eq.pouch.entries.clear()
	inv.close()
	# Plate Doctor.
	var pl := Armor.plate("plate_iv")
	pl.condition = 0.4
	eq.pouch = InvGrid.new(6, 6, "Secure pouch")
	eq.pouch.place(pl, Vector2i.ZERO)
	hud.inventory.open(null, true)
	await ticks(1)
	inv._cursor = _cell(inv, eq.pouch)
	await tap("switch_weapon", 1)
	check(pl.condition < 0.5, "a cracked plate stays cracked")
	own("plate_doctor")
	inv._cursor = _cell(inv, eq.pouch)
	await tap("switch_weapon", 1)
	check(pl.condition == 1.0 and inv.busy > 2.0 and inv._message.contains("$105"), "Plate Doctor: Y makes it new: '%s'" % inv._message)
	await seconds(3.1)
	inv.close()
	pl.condition = 0.4
	hud.inventory.open(null, false)
	await ticks(1)
	inv._cursor = _cell(inv, eq.pouch)
	await tap("switch_weapon", 1)
	check(pl.condition == 0.4 and inv._message.contains("workbench"), "only at a workbench: '%s'" % inv._message)
	inv.close()
	# What quirks won't let you put on.
	var gun := InvItem.rifle(AmmoDB.get_ammo("556_1_m193"), 30)
	eq.arm(gun)
	hud.inventory.open(null, true)
	await ticks(1)
	inv._cursor = _find(inv, "wslot", "primary")
	for t in [["cowboy", "holo"], ["loud_and_proud", "supp_556"]]:
		only([])
		check(not inv._slot_for(gun, InvItem.create(t[1])).is_empty(), "a %s goes on the rifle" % t[1])
		only([t[0]])
		inv._held = InvItem.create(t[1])
		inv._drop()
		check(inv._held != null and gun.mods.values().all(func(m): return m.def.id != t[1]), "%s: '%s'" % [PerkDB.info(t[0]).name, inv._message])
		inv._held = null
	only(["sunday_best"])
	inv._held = InvItem.create("plate_carrier")
	inv._cursor = _find(inv, "slot", "vest")
	eq.unequip("vest")
	inv._drop()
	check(eq.get_slot("vest") == null, "Sunday Best: '%s'" % inv._message)
	inv._held = null
	inv.close()
	var P = load("res://scripts/save/profiles.gd")
	check(not P.in_sunday_best(eq), "trainers and a T-shirt aren't it")
	eq.equip(GearInstance.create("blazer"))
	eq.equip(GearInstance.create("dress_pants"))
	eq.equip(GearInstance.create("dress_shoes"))
	check(P.in_sunday_best(eq), "blazer, dress pants and dress shoes are")
	eq.equip(GearInstance.create("plate_carrier"))
	check(not P.in_sunday_best(eq), "not under a plate carrier")
	eq.unequip("vest")
	only([])


func _scars() -> void:
	var cm = p.character
	cm.set_scars(0)
	check(cm._scars == null, "Scar Tissue: a clean face")
	cm.set_scars(1)
	var one: int = cm._scars.get_child(0).mesh.surface_get_arrays(0)[0].size()
	cm.set_scars(3)
	check(cm._scars.get_child(0).mesh.surface_get_arrays(0)[0].size() == one * 3, "a cut for every close call")
	cm.set_scars(40)
	check(cm._scars.get_child(0).mesh.surface_get_arrays(0)[0].size() == one * 8, "until you run out of face")
	p.perks.scars = 5
	p._exert(0.0)
	check(is_equal_approx(p.stamina.max_value, p.skills.stamina_max() * 1.05), "and 1% more stamina each")
	p.perks.scars = 0


func _rules() -> void:
	# Quirks: free, two at most, and you can drop them.
	var pk := Perks.new()
	check(pk.buy("cowboy") and pk.buy("lucky_seven") and pk.points_spent() == 0, "quirks are free")
	check(pk.why_not("butterfingers").begins_with("Two quirks at most"), "two at most: '%s'" % pk.why_not("butterfingers"))
	check(pk.drop("cowboy") and pk.buy("butterfingers"), "drop one, take another")
	check(pk.why_not("trust_fund") == "Only when you make a character" and not pk.buy("trust_fund"), "no trust fund later on")
	pk.owned.append("trust_fund")
	check(not pk.drop("trust_fund"), "and no giving it back")
	# Ironman perks.
	pk = Perks.new()
	pk.xp = Perks.xp_for(3)
	check(pk.why_not("scar_tissue") == "Only for Ironman characters", "Ironman perks: '%s'" % pk.why_not("scar_tissue"))
	pk.ironman = true
	check(pk.buy("scar_tissue") and pk.points_left() == 1 and not pk.buy("last_will"), "two points each")
	check(not pk.drop("scar_tissue"), "for good")
	check(pk.why_not("insurance").begins_with("No use to an Ironman") and pk.why_not("rainy_day_kit").begins_with("No use"), "and nothing that only helps after you die")
	# XP.
	pk = Perks.new()
	check(pk.xp_mult() == 1.0, "XP as it comes")
	pk.owned.append("trust_fund")
	check(is_equal_approx(pk.xp_mult(), 0.75), "Trust Fund: 25% less")
	pk.owned.assign(["old_school"])
	check(is_equal_approx(pk.xp_mult(), 1.3), "Old School: 30% more")
	pk.owned.assign(["war_stories"])
	var ks := []
	for s in [0, 1, 4, 10, 25]:
		pk.streak = s
		ks.append(roundi(pk.xp_mult() * 100.0))
	check(ks == [100, 105, 120, 150, 150], "War Stories: 5%% an extraction, to 50%% %s" % [ks])
