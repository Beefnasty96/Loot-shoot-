extends "res://tools/tests/perk_case.gd"
## The Marksman and Breacher perks past tier 1, and the quirks about guns, each tried the
## way you'd use it: real shots, real charges, real grenades, in a yard.
## Run: godot --headless --fixed-fps 60 -s tools/tests/perk_guns_test.gd

var B
const TOP_OF := Vector3(0, 1.35, 0)


func run() -> void:
	B = root.get_node("/root/Ballistics")
	await yard()
	p.character.equipment.equip(GearInstance.create("chest_rig" if GearDB.get_item("chest_rig") else "plate_carrier"))
	await _kick()
	await _tracers()
	await _eyes()
	await _revolver()
	await _reloads()
	await _zone()
	await _quirks()
	await _grenades()
	await _doors()


func _rifle(rounds := 30) -> Object:
	var gun := InvItem.rifle(AmmoDB.get_ammo("556_1_m193"), rounds)
	p.character.equipment.arm(gun)
	p._set_weapon("rifle")              # drawn, even if "rifle" was already the weapon when you last went down
	var fa = p.primary_fa
	fa.stop_reload()
	return fa


## Fire one round now (as if the trigger was squeezed), `gap` seconds after the last.
func _shot(fa, gap := 1.0, auto := false) -> bool:
	fa._clock = fa._last_shot + gap
	fa._charge = 1.0
	fa._pump = 1.0
	if fa.viewmodel:
		fa.viewmodel._sprint = 0.0
		fa.viewmodel._wall = 0.0
	return fa._try_fire(fa._clock, auto)


func _kick() -> void:
	var fa = _rifle()
	own("double_tap")
	fa.mode = "semi"
	fa._shots_in_burst = 0
	check(_shot(fa, 3.0) and is_equal_approx(fa._perk_kick(), 1.0), "Double Tap: the first shot kicks as usual")
	_shot(fa, 0.25)
	check(is_equal_approx(fa._perk_kick(), 0.6), "the quick second kicks 40% less")
	_shot(fa, 0.25)
	check(is_equal_approx(fa._perk_kick(), 1.0), "a third is a new pair")
	_shot(fa, 0.8)
	check(is_equal_approx(fa._perk_kick(), 1.0), "and a slow second one is just a shot")
	own("double_tap", false)
	own("burst_discipline")
	fa.mode = "burst"
	fa._shots_in_burst = 0
	var ks := []
	for i in 7:
		_shot(fa, 0.08, true)
		ks.append(roundi(fa._perk_kick() * 100.0))
	check(ks == [70, 70, 70, 70, 70, 100, 100], "Burst Discipline: five rounds at 70%%, then full kick %s" % [ks])
	own("burst_discipline", false)
	fa.mode = "semi"
	# It reaches your view: the climb of one shot with and without.
	var climb := func() -> float:
		fa.mag_count = 20
		fa._shots_in_burst = 0
		var was: float = p.pitch
		_shot(fa, 3.0)
		var up: float = p.pitch - was
		p.pitch = was
		p._recoil_recover = 0.0
		return up
	var r := await both("glass_cannon", climb)
	check(r[0] > 0.0 and absf(r[1] / r[0] - 0.75) < 0.02, "Glass Cannon: the muzzle climbs %.2f deg, not %.2f" % [r[1], r[0]])


func _tracers() -> void:
	var fa = _rifle(6)
	own("last_call")
	p.pitch = 20.0
	p._process(0.0)
	var got := []
	for i in 7:
		_shot(fa, 0.5)
		got.append(B.bullets.back().tracer)
	check(got.slice(0, 3) == [false, false, false] and got.count(true) >= 3 and got[6] and got[5], "Last Call: only the end of the magazine burns %s" % [got])
	var n: int = got.count(true)
	check(n == 3 or n == 4, "three out of it (and the one left in the chamber): %d" % n)
	await ticks(3)
	check(B.tracers_visible() > 0, "and the streaks are drawn")
	own("last_call", false)


func _eyes() -> void:
	# Size 'Em Up.
	await put(Vector3.ZERO)
	var fa = _rifle()
	var e = foe(Vector3(0, 0, -8))
	e.rotation.y = PI                          # facing you
	for slot in ["vest"]:
		e.model.equipment.unequip(slot)
	Armor.dress(e.model.equipment, RandomNumberGenerator.new(), "plate_iii")
	var plates := Armor.plates_of(e.model.equipment)
	plates.front.condition = 0.6
	await ticks(5)
	own("size_em_up")
	p.aiming = true
	Input.action_press("aim")
	look_at_point(Vector3(0, 1.3, -8))
	await ticks(12)
	check(p.senses.text == "front plate: III  60%", "Size 'Em Up: '%s'" % p.senses.text)
	e.rotation.y = 0.0
	await ticks(12)
	check(p.senses.text.begins_with("back plate") or p.senses.text == "no back plate", "from behind it's the back one: '%s'" % p.senses.text)
	# And that's the plate a bullet from there would meet.
	own("size_em_up", false)
	e.queue_free()
	# Wall Reader: what it says is what happens.
	own("wall_reader")
	var right := 0
	var said := {}
	for t: Array in [["drywall", 0.03], ["plywood", 0.02], ["concrete", 0.3], ["steel", 0.02], ["wood", 0.05], ["cmu", 0.2]]:
		var w := block(Vector3(3, 3, t[1]), Vector3(0, 1.5, -6), t[0])
		await ticks(12)
		look_at_point(Vector3(0.3, 1.4, -6))
		await ticks(12)
		var text: String = p.senses.text
		var out := [false]
		var on := func(info): out[0] = out[0] or (info.collider == w and info.result == "penetrated")
		B.impact.connect(on)
		B.fire(p.fp_camera.global_position, -p.fp_camera.global_transform.basis.z, fa.chambered, p.get_rid(), 1.0, p.hitbox_rids())
		await ticks(6)
		B.impact.disconnect(on)
		said[t[0]] = text
		if (text == "goes through") == out[0] and text != "":
			right += 1
		w.queue_free()
		await ticks(2)
	check(right == 6, "Wall Reader: right about all six walls %s" % said)
	own("wall_reader", false)
	# Bank Shot: a steel plate almost edge on.
	own("bank_shot")
	var s := block(Vector3(0.05, 3, 12), Vector3(1.0, 1.5, -6), "steel")
	await ticks(2)
	look_at_point(Vector3(0.975, 1.4, -8))
	await ticks(12)
	check(p.senses.text.begins_with("ricochet"), "Bank Shot: '%s' off steel at 7 degrees" % p.senses.text)
	look_at_point(Vector3(0.975, 1.4, -0.4))
	await ticks(12)
	check(not p.senses.text.begins_with("ricochet"), "nothing at a steep angle: '%s'" % p.senses.text)
	own("bank_shot", false)
	s.queue_free()
	p.aiming = false
	Input.action_release("aim")
	await ticks(3)


func _revolver() -> void:
	var gun := InvItem.python(AmmoDB.get_ammo("357_2_jsp158"), 6)
	p.character.equipment.arm(gun)
	p.switch_weapon("pistol")
	var fa = p.sidearm_fa
	await ticks(40)
	var e = foe(Vector3(0, 0, -1.8), "pistol")
	var times := {}
	for id in ["", "six_for_six", "miss"]:
		only(["six_for_six"] if id != "" else [])
		give(InvItem.create("speedloader_357"))
		for g in p.character.equipment.grids(true):
			for en in g.entries:
				if en.item.def.id == "speedloader_357":
					en.item.shells.clear()
					for i in 6:
						en.item.tube_push(AmmoDB.get_ammo("357_2_jsp158"))
		fa.mag_item.shells.clear()
		for i in 6:
			fa.mag_item.tube_push(AmmoDB.get_ammo("357_2_jsp158"))
		fa.mag_item.fired = 0
		fa._rv_hits.clear()
		for i in 6:
			var sk: Skeleton3D = e.model.skeleton              # mid thigh, one leg then the other
			var leg: String = ["Left", "Right"][i % 2]
			var hip: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(leg + "UpperLeg")).origin
			var knee: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(leg + "LowerLeg")).origin
			look_at_point((hip + knee) / 2.0 if id != "miss" or i >= 3 else Vector3(3, 2.5, -1.8))
			p.aiming = true
			fa.bloom = 0.0
			_shot(fa, 1.0)
			await ticks(2)
			e.damage.reset()
		fa._start_revolver()
		var t0: float = fa._clock
		var n := 0
		while fa.reloading and n < 900:
			await ticks(1)
			n += 1
		times[id] = n / 60.0
	check(absf(times["six_for_six"] / times[""] - 0.5) < 0.06, "Six for Six: all six in him, reload %.2f s instead of %.2f" % [times["six_for_six"], times[""]])
	check(times["miss"] > times[""] * 0.95, "three misses: the usual %.2f s" % times["miss"])
	e.queue_free()
	only([])


func _reloads() -> void:
	# New York Reload.
	p.character.equipment.arm(InvItem.pistol(AmmoDB.get_ammo("45_1_fmj230"), 7, true))
	var fa = _rifle(1)
	fa.mode = "semi"
	await ticks(60)
	await put(Vector3.ZERO)
	only(["new_york_reload"])
	fa.mag_count = 0                            # one in the chamber
	press("fire", true)
	await ticks(30)
	check(p.active_weapon == "pistol", "New York Reload: the rifle runs dry with the trigger held, the 1911's up")
	press("fire", false)
	await ticks(3)
	only([])
	p.switch_weapon("rifle")
	await ticks(60)
	fa.chambered = AmmoDB.get_ammo("556_1_m193")
	fa.mag_count = 0
	press("fire", true)
	await ticks(30)
	press("fire", false)
	check(p.active_weapon == "rifle", "without it you're stood there with an empty rifle")
	# Mag Juggler.
	give(InvItem.magazine(AmmoDB.get_ammo("556_1_m193"), 30, "mag_stanag"))
	var length := func(chamber: bool) -> float:
		fa.stop_reload()
		fa.mag_count = 5 if chamber else 0
		fa.chambered = AmmoDB.get_ammo("556_1_m193") if chamber else null
		fa._start_reload()
		var l: float = fa._reload_len if fa.reloading else 0.0
		fa.stop_reload()
		return l
	var usual := [length.call(false), length.call(true)]
	only(["mag_juggler"])
	check(usual[0] > usual[1] and absf(length.call(false) - usual[1]) < 0.05, "Mag Juggler: from empty %.2f s, not %.2f (the same as with one chambered)" % [length.call(false), usual[0]])
	# Butterfingers: 30% faster, and one in twenty goes on the floor.
	only(["butterfingers"])
	check(absf(length.call(true) * 1.3 - usual[1]) < 0.02, "Butterfingers: %.2f s, not %.2f" % [length.call(true), usual[1]])
	var FA = load("res://scripts/weapons/firearm.gd")
	check(is_equal_approx(FA.FUMBLE, 0.05), "a 1 in 20 chance of a fumble")
	FA.FUMBLE = 1.0
	fa.mag_count = 2
	fa.chambered = AmmoDB.get_ammo("556_1_m193")
	var spares := count_of("mag_stanag")
	fa._start_reload()
	await ticks(200)
	var lying := 0
	for w in get_nodes_in_group("world_item"):
		if w.item.def.id == "mag_stanag":
			lying += 1
	check(lying == 1 and not fa.reloading and not fa.has_mag, "when it happens the magazine's on the floor and the gun has none (%d lying there)" % lying)
	check(count_of("mag_stanag") == spares, "the old one's in your pouch, nothing's lost (%d of %d)" % [count_of("mag_stanag"), spares])
	FA.FUMBLE = 0.05
	only([])


func _zone() -> void:
	var fa = _rifle()
	await ticks(60)
	await put(Vector3.ZERO)
	only(["the_zone"])
	var e = foe(Vector3(0, 0, -5))
	e.killed_zone = "head"
	e.die()
	await process_frame
	check(is_equal_approx(Engine.time_scale, p.moves.ZONE_SCALE), "The Zone: a headshot kill slows time to %d%%" % roundi(Engine.time_scale * 100.0))
	var n := 0
	while Engine.time_scale < 1.0 and n < 400:
		await process_frame
		n += 1
	check(absf(n / 60.0 - 1.0) < 0.1, "for a second (%.2f s)" % (n / 60.0))
	var e2 = foe(Vector3(1, 0, -5))
	e2.killed_zone = "head"
	e2.die()
	await process_frame
	check(Engine.time_scale == 1.0, "not again straight away")
	p.moves.zone_wait = 0.0
	var e3 = foe(Vector3(2, 0, -5))
	e3.killed_zone = "thorax"
	e3.die()
	await process_frame
	check(Engine.time_scale == 1.0, "nor for a body shot")
	for x in [e, e2, e3]:
		x.queue_free()
	only([])


func _quirks() -> void:
	var fa = _rifle()
	await ticks(40)
	only(["lucky_seven"])
	fa._mag_shots = 0
	var spreads := []
	for i in 13:
		fa.mag_count = 20
		_shot(fa, 1.0)
		spreads.append(fa.spread_degrees())
	check(spreads[6] == 0.0 and spreads[5] > 0.0 and spreads[7] > 0.0, "Lucky Seven: the 7th flies dead straight")
	check(spreads[12] > spreads[11] + 4.0, "the 13th goes wild (%.1f deg against %.1f)" % [spreads[12], spreads[11]])
	# Cowboy and Loud and Proud won't have it.
	only(["cowboy"])
	check(fa.quirk_refuses() == "", "Cowboy: iron sights are fine")
	fa.gun.mods.upper_rail = InvItem.create("holo")
	fa.refresh()
	check(fa.quirk_refuses() != "" and not _shot(fa, 1.0), "an optic isn't: '%s'" % fa.quirk_refuses())
	fa.gun.mods.erase("upper_rail")
	fa.refresh()
	p.character.equipment.arm(InvItem.python(AmmoDB.get_ammo("357_2_jsp158"), 6))
	var rv = p.sidearm_fa
	var bare: float = rv._reload_k()
	p.character.equipment.equip(GearInstance.create("cowboy_hat"))
	check(absf(rv._reload_k() / bare - 1.4) < 0.01 and is_equal_approx(fa._reload_k(), fa._handling()), "in the hat the Python reloads 40% faster, the rifle doesn't")
	p.character.equipment.unequip("head")
	only(["loud_and_proud"])
	check(fa.quirk_refuses() == "", "Loud and Proud: a bare muzzle is fine")
	fa.gun.mods.muzzle = InvItem.create("supp_556")
	fa.refresh()
	check(not _shot(fa, 1.0), "a suppressor isn't: '%s'" % fa.quirk_refuses())
	var loud := []
	var on := func(_o, _s, l): loud.append(l)
	B.gunshot.connect(on)
	only([])
	_shot(fa, 3.0)
	only(["whisper_quiet"])
	_shot(fa, 3.0)
	B.gunshot.disconnect(on)
	check(loud.size() == 2 and is_equal_approx(loud[1], loud[0] * 0.75), "Whisper Quiet: suppressed shots carry 25%% less far %s" % [loud])
	fa.gun.mods.erase("muzzle")
	fa.refresh()
	only([])


func _grenades() -> void:
	await put(Vector3(0, 0, 10))
	only(["cook_off"])
	for g in p.character.equipment.grids(true):
		for e in g.entries.duplicate():
			if e.item.def.id in ["m67"]:
				g.remove(e.item)
	give(InvItem.create("m67"))
	p.switch_weapon("grenade") if p.has_method("switch_weapon") else null
	p._set_weapon("grenade")
	await ticks(20)
	press("fire", true)
	await seconds(2.5)
	var burnt: float = p.grenade.burnt
	check(burnt > 1.2 and burnt < 2.5, "Cook-Off: it burns in your hand (%.1f s gone)" % burnt)
	press("fire", false)
	var g = null
	for i in 60:
		await ticks(1)
		var live := get_nodes_in_group("grenade")
		if not live.is_empty():
			g = live[0]
			break
	check(g != null and g.fuse > 1.0 and g.fuse < 3.2, "let go with %.1f s left on it" % (g.fuse if g else -1.0))
	if g:
		g.queue_free()
	await ticks(5)
	# Hold on too long.
	heal()
	give(InvItem.create("m67"))
	p._set_weapon("grenade")
	await ticks(20)
	press("fire", true)
	await seconds(6.5)
	press("fire", false)
	check(p.vitals.dead, "hold it too long and it's the last thing you do")
	heal()
	await ticks(10)
	p.take_blast(0.0, Vector3.ZERO)
	only([])
	# Return to Sender.
	await put(Vector3(0, 0, 10))
	heal()
	only(["return_to_sender"])
	var who = foe(Vector3(0, 0, -4))
	var stop := block(Vector3(6, 3, 0.3), Vector3(0, 1.5, -5.2), "cmu")       # (so it doesn't roll on past him)
	var TG = load("res://scripts/weapons/thrown_grenade.gd")
	var live = TG.throw_from(world, p.global_position + Vector3(0.6, 0.3, -0.8), Vector3.ZERO, who)
	live.fuse = 2.5
	await ticks(20)
	look_at_point(Vector3(0, 1.6, -4))
	check(p.interact_target() == live and live.prompt() == "A: THROW IT BACK", "Return to Sender: a live one at your feet offers itself")
	await tap("interact")
	check(live.thrower == p and live.linear_velocity.z < -5.0, "and goes back the way it came (%.0f m/s)" % -live.linear_velocity.z)
	await seconds(2.6)
	check(not p.vitals.dead and (who.dead or who.damage.wounds.size() > 0), "he gets it, you don't")
	own("return_to_sender", false)
	stop.queue_free()
	who.queue_free()
	heal()


func _doors() -> void:
	# Master Key: shells into a wood door from arm's length.
	var shells := {}
	for id in ["", "master_key"]:
		only([id] if id != "" else [])
		var d = door_wall(-3.0)
		await ticks(4)
		var a := AmmoDB.get_ammo("12_1_00buck") if AmmoDB.get_ammo("12_1_00buck") else AmmoDB.all_for("12 gauge")[0]
		await put(Vector3(0, 0, -1.6))
		look_at_point(Vector3(0.1, 1.1, -3.0))
		var n := 0
		while n < 12 and is_instance_valid(d) and not d.broken:
			n += 1
			for i in a.pellets:
				B.fire(p.fp_camera.global_position, -p.fp_camera.global_transform.basis.z.rotated(Vector3.UP, randf_range(-0.01, 0.01)), a, p.get_rid(), 1.0, p.hitbox_rids())
			await ticks(4)
		shells[id] = n
		_clear_walls()
		await ticks(4)
	check(shells["master_key"] == 2 and shells[""] > 2, "Master Key: two shells, not %d" % shells[""])
	# Fatal Funnel.
	var fa = _rifle()
	await ticks(60)
	await put(Vector3(0, 0, 0))
	only(["fatal_funnel"])
	var aim_time := func() -> float:
		p.aiming = false
		fa.viewmodel._aim = 0.0
		press("aim", true)
		var n := 0
		while fa.viewmodel._aim < 1.0 and n < 200:
			await ticks(1)
			n += 1
		press("aim", false)
		await ticks(20)
		return n / 60.0
	var slow: float = await aim_time.call()
	var d2 = door_wall(-4.0)
	await ticks(4)
	d2.break_apart(Vector3(0, 0, -1), 1.0)
	await ticks(2)
	var quick: float = await aim_time.call()
	check(quick < slow * 0.9, "Fatal Funnel: a door goes and your sights are up in %.2f s, not %.2f" % [quick, slow])
	await seconds(3.0)
	check(p.moves.funnel_t == 0.0, "for three seconds")
	_clear_walls()
	# Ripple Fire: three charges, half a second apart.
	only(["ripple_fire"])
	await put(Vector3(0, 0, 14))
	var bc = load("res://scripts/weapons/breach_charge.gd")
	var when := []
	var clock := [0]
	for i in 3:
		var w = _door_at(Vector3(-6.0 + i * 6.0, 0, -12))
		await ticks(2)
		var c = bc.place(w, w.global_position + Vector3(0, 0, 1), InvItem.create("c4_charge"), p)
		c.fired.connect(func(_c): when.append([i, clock[0]]))
	p._set_weapon("detonator")
	await ticks(30)
	check(p.detonator.squeeze() == 3, "Ripple Fire: one squeeze, three charges")
	for i in 90:
		await ticks(1)
		clock[0] += 1
	check(when.size() == 3 and when.map(func(x): return x[0]) == [0, 1, 2] and absi(when[1][1] - when[0][1] - 30) < 3 and absi(when[2][1] - when[1][1] - 30) < 3,
		"in the order you set them, half a second apart %s" % [when])
	_clear_walls()
	heal()
	# A door charge with someone behind it: Shaped Charge, Shock and Awe, Dynamic Entry, Boom Stick.
	var bang := func(ids: Array) -> Dictionary:
		only(ids)
		heal()
		await put(Vector3(1.6, 0, 1.6))
		var d3 = door_wall(0.0)
		var e = foe(Vector3(0.5, 0, -5.0))
		await ticks(4)
		var c = bc.place(d3, Vector3(0, 1, 1), InvItem.create("c4_charge"), p)
		var ex := [null]
		var on := func(n): if n.get_script() == load("res://scripts/combat/explosion.gd"): ex[0] = n
		node_added.connect(on)
		var before: int = B.bullets.size()
		c.fire()
		await process_frame
		node_added.disconnect(on)
		var out := {me = 0.0, him = 0.0, stunned = e.stunned, frozen = e.frozen_t, splinters = B.bullets.size() - before, ring = p.ears_ringing}
		for x in ex[0].effects:
			if x.who == p:
				out.me = x.kpa
			elif x.who == e:
				out.him = x.kpa
		await ticks(30)
		e.queue_free()
		_clear_walls()
		p.ears_ringing = 0.0
		await ticks(6)
		return out
	var plain: Dictionary = await bang.call([])
	var shaped: Dictionary = await bang.call(["shaped_charge"])
	check(shaped.me < plain.me * 0.5 and shaped.him > plain.him * 0.9, "Shaped Charge: %.0f kPa back at you instead of %.0f, all of it for him" % [shaped.me, plain.me])
	check(shaped.splinters > plain.splinters, "and more splinters into the room (%d, not %d)" % [shaped.splinters, plain.splinters])
	var awe: Dictionary = await bang.call(["shock_and_awe"])
	check(plain.stunned > 0.0 and absf(awe.stunned / plain.stunned - 1.5) < 0.1, "Shock and Awe: dazed %.1f s, not %.1f" % [awe.stunned, plain.stunned])
	var dyn: Dictionary = await bang.call(["dynamic_entry"])
	check(plain.frozen == 0.0 and dyn.frozen > 1.8, "Dynamic Entry: frozen for %.1f s" % dyn.frozen)
	var boom: Dictionary = await bang.call(["boom_stick"])
	check(boom.him > plain.him * 1.2 and boom.ring > plain.ring * 1.7, "Boom Stick: %.0f kPa, not %.0f, and your ears ring %.1f s, not %.1f" % [boom.him, plain.him, boom.ring, plain.ring])
	# Booby Trap: yours to walk through, not theirs.
	only(["booby_trap"])
	check(bc.settings(p.perks) == [0, 5, 10, 20, -1] and bc.mode_text(-1) == "trap", "Booby Trap: a fifth setting on a charge")
	await put(Vector3(1.6, 0, 9))
	var td = door_wall(0.0)
	await ticks(4)
	var it := InvItem.create("c4_charge")
	it.set_meta("timer", -1)
	check(SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(it)))).get_meta("timer", 0) == -1, "it's saved")
	var tc = bc.place(td, Vector3(0, 1, 1), it, p)
	check(tc.trap and not p.detonator.charges().has(tc), "the clacker leaves it alone")
	td.use(p)
	await seconds(1.0)
	check(is_instance_valid(tc) and not tc.gone, "you can open it")
	td.close()
	await seconds(1.0)
	var guy = foe(Vector3(0, 0, -1.0))
	td.open_from(guy.global_position)
	td.opened_by = guy
	await seconds(1.0)
	check(not is_instance_valid(tc) or tc.gone, "he can't")
	check(guy.dead or guy.damage.blood_fraction() < 1.0 or guy.damage.wounds.size() > 0, "and it's the last door he opens")
	guy.queue_free()
	_clear_walls()
	await _mouse_hole()


func _door_at(at: Vector3):
	var d = load("res://scripts/levels/door.gd").new()
	d.position = at
	world.add_child(d)
	return d


## Everything but the floor and the player.
func _clear_walls() -> void:
	var keep := 0
	for c in world.get_children():
		if c is StaticBody3D and keep == 0:
			keep = 1
			continue
		if c == p:
			continue
		if c is StaticBody3D or c.is_in_group("door") or c is RigidBody3D or c is MeshInstance3D:
			c.queue_free()


func _mouse_hole() -> void:
	await ticks(3)
	only(["mouse_hole"])
	heal()
	await put(Vector3(0, 0, 0))
	for x in get_nodes_in_group("world_item"):
		x.queue_free()
	var w := block(Vector3(8, 2.7, 0.2), Vector3(0, 1.35, -1.2), "cmu")
	await ticks(3)
	for g in p.character.equipment.grids(true):
		for e in g.entries.duplicate():
			if e.item.def.id == "c4_charge":
				g.remove(e.item)
	look_at_point(Vector3(0, 1.4, -1.2))
	check(p.wall_prompt() == "", "Mouse Hole: no C4, no hole")
	p._wall_hint_t = 0.0
	give(InvItem.create("c4_charge"))
	check(p.wall_prompt() == "hold A: C4 on the wall", "with some: '%s'" % p.wall_prompt())
	press("interact", true)
	await seconds(p.place_time() + 0.3)
	press("interact", false)
	await ticks(3)
	var c = p.wall_charge()
	check(c != null and p.active_weapon == "detonator" and count_of("c4_charge") == 0, "it goes on the wall and the clacker's in your hand")
	await put(Vector3(3.2, 0, 3.0))
	p.detonator.squeeze()
	await ticks(10)
	check(not p.vitals.dead, "you're alive 14 ft away")
	heal()
	await put(Vector3(0, 0, 0.5))
	press("move_forward", true)
	await seconds(1.6)
	press("move_forward", false)
	check(p.global_position.z < -1.8, "and you walk through the wall (to %.1f m)" % p.global_position.z)
	await put(Vector3(2.5, 0, 0.5))
	press("move_forward", true)
	await seconds(1.6)
	press("move_forward", false)
	check(p.global_position.z > -1.0, "not beside the hole")
	# Not through anything thick.
	_clear_walls()
	await ticks(3)
	block(Vector3(8, 2.7, 0.5), Vector3(0, 1.35, -1.5), "concrete")
	await put(Vector3.ZERO)
	give(InvItem.create("c4_charge"))
	look_at_point(Vector3(0, 1.4, -1.2))
	p._wall_hint_t = 0.0
	check(p.wall_prompt() == "", "not through 20 inches of concrete")
	only([])
