extends "res://tools/tests/perk_case.gd"
## The Ghost and Scrapper perks past tier 1, tried with the buttons you'd use, in a yard
## with cover, doors and hostiles. (Fuse Box needs a building: perk_jobs_test.)
## Run: godot --headless --fixed-fps 60 -s tools/tests/perk_moves_test.gd

var E                                     ## The Enemy script (its State names).


func run() -> void:
	E = load("res://scripts/ai/enemy.gd")
	await yard()
	await _listening()
	await _bodies()
	await _knife()
	await _coin()
	await _nerves()
	await _slides()
	await _cover()
	await _shield()
	await _speed()


func _clear() -> void:
	var first := true
	for c in world.get_children():
		if c is StaticBody3D and first:
			first = false
			continue
		if c != p and c is Node3D:
			c.queue_free()


func _listening() -> void:
	# Ear to the Door: he paces behind it, you crouch at it.
	var d = door_wall(-2.0)
	var e = foe(Vector3(0.6, 0, -5))
	await put(Vector3(0, 0, -1.0))
	var seen := func() -> int:
		var n := 0
		for g in p.senses._figures:
			if g.visible:
				n += 1
		return n
	own("ear_to_the_door")
	p._set_crouch(true)
	e.velocity = Vector3(1.2, 0, 0)
	await seconds(1.6)
	check(seen.call() == 1 and p.senses._figures[0].global_position.distance_to(e.global_position) < 0.1, "Ear to the Door: an outline where he's walking")
	e.velocity = Vector3.ZERO
	await ticks(4)
	check(seen.call() == 0, "standing still you can't hear him")
	e.velocity = Vector3(1.2, 0, 0)
	p._set_crouch(false)
	await ticks(6)
	check(seen.call() == 0, "nor when you stand up")
	own("ear_to_the_door", false)
	e.velocity = Vector3.ZERO
	# Cased It.
	own("cased_it")
	await put(Vector3(0, 0, -1.2))
	p._set_crouch(true)
	await ticks(15)
	e.global_position = Vector3(0, 0, -6)
	look_at_point(d.interact_point())
	await ticks(3)
	press("aim", true)
	await seconds(1.0)
	check(p.keyhole.active and p.senses.marks.has(e), "Cased It: seen through the keyhole, marked")
	press("aim", false)
	p._set_crouch(false)
	await seconds(1.0)
	check(seen.call() == 1, "and you still see him through the door")
	await seconds(9.6)
	check(not p.senses.marks.has(e) and seen.call() == 0, "for ten seconds")
	own("cased_it", false)
	# Last Seen.
	own("last_seen")
	await put(Vector3(8, 0, 4))
	e.can_see_target = false
	e.state = E.State.SEARCH
	e.last_known = Vector3(-3, 0, 2)
	await ticks(4)
	check(p.senses._ghost != null and p.senses._ghost.visible and p.senses._ghost.global_position.distance_to(Vector3(-3, 0, 2)) < 0.01, "Last Seen: a ghost where he thinks you are")
	e.state = E.State.IDLE
	await ticks(4)
	check(not p.senses._ghost.visible, "gone once he's given up")
	own("last_seen", false)
	_clear()
	await ticks(4)


func _bodies() -> void:
	# Housekeeping.
	only(["housekeeping"])
	await put(Vector3(0, 0, 6))
	var e = foe(Vector3(0, 0, 4.6))
	await ticks(3)
	e.die(Vector3(0, 0, -5))
	await seconds(1.5)
	var body := func() -> Vector3: return e.model._pbones["UpperChest"].global_position
	var at: Vector3 = body.call()
	await put(Vector3(at.x, 0, at.z + 1.1))
	look_at_point(at)
	check(p.interact_target() == e, "Housekeeping: looking at the body")
	press("interact", true)
	await seconds(0.7)
	press("interact", false)
	check(p.moves.drag == e, "hold A and you've got hold of him")
	check(not p.can_act(), "hands full: no shooting")
	press("move_back", true)
	await seconds(3.0)
	press("move_back", false)
	var moved: float = Vector2(body.call().x - at.x, body.call().z - at.z).length()
	check(moved > 2.0, "he comes with you (%.1f m)" % moved)
	await tap("interact")
	check(p.moves.drag == null, "A lets go")
	var was: Vector3 = body.call()
	press("move_back", true)
	await seconds(1.0)
	press("move_back", false)
	check(Vector2(body.call().x - was.x, body.call().z - was.z).length() < 0.5, "and he stays there")
	only([])
	_clear()
	await ticks(4)


func _stab(e, stand: Vector3) -> void:
	await put(stand)
	look_at_point(e.global_position + Vector3(0, 1.25, 0))
	p._set_weapon("knife")
	await ticks(30)
	look_at_point(e.global_position + Vector3(0, 1.25, 0))
	p.knife._begin(p.knife.Attack.STAB)
	await seconds(1.0)


func _knife() -> void:
	p.character.equipment.arm(InvItem.create("kabar"))
	# Lights Out, Buddy: his back to you, no idea.
	var alive := []
	for id in ["", "lights_out_buddy"]:
		only([id] if id != "" else [])
		var e = foe(Vector3(0, 0, -1.0))         # facing -Z, away
		e.awareness = 0.0
		await _stab(e, Vector3(0, 0, 0))
		alive.append(not e.dead)
		_clear()
		await ticks(4)
	check(alive == [true, false], "Lights Out, Buddy: from behind one cut does it (it doesn't without)")
	var e2 = foe(Vector3(0, 0, -1.0))
	e2.rotation.y = PI                             # face to face
	await _stab(e2, Vector3(0, 0, 0))
	check(not e2.dead, "not from in front")
	_clear()
	await ticks(4)
	var e3 = foe(Vector3(0, 0, -1.0))
	e3.awareness = 1.0
	e3.state = E.State.COMBAT
	await _stab(e3, Vector3(0, 0, 0))
	check(not e3.dead, "nor someone who knows you're there")
	_clear()
	await ticks(4)
	# Long Arm: two feet further on a stab.
	var hits := []
	for id in ["", "long_arm"]:
		only([id] if id != "" else [])
		var e = foe(Vector3(0, 0, -1.5))
		await _stab(e, Vector3(0, 0, 0))
		hits.append(e.damage.wounds.size())
		_clear()
		await ticks(4)
	check(hits[0] == 0 and hits[1] > 0, "Long Arm: a stab reaches him 5 ft off %s" % [hits])
	# Knife Thrower.
	only(["knife_thrower"])
	var e4 = foe(Vector3(0, 0, -5))
	await put(Vector3.ZERO)
	p._set_weapon("knife")
	await ticks(30)
	look_at_point(e4.global_position + Vector3(0, 1.35, 0))
	press("fire", true)
	await seconds(0.5)
	check(p.character.equipment.get_weapon("melee") != null, "Knife Thrower: held back, not gone yet")
	press("fire", false)
	await seconds(1.0)
	check(e4.damage.wounds.size() > 0, "let go and it's in him at 16 ft")
	var lying = null
	for w in get_nodes_in_group("world_item"):
		if w.item.def.id == "kabar":
			lying = w
	check(p.character.equipment.get_weapon("melee") == null and lying != null, "and on the floor by him, for you to fetch")
	p.character.equipment.arm(InvItem.create("kabar"))
	p._set_weapon("knife")
	await ticks(35)
	await tap("fire")
	await ticks(2)
	check(p.character.equipment.get_weapon("melee") != null and p.knife.phase != p.knife.Phase.IDLE, "a tap is still a slash")
	await seconds(1.0)
	_clear()
	only([])
	await ticks(4)


func _coin() -> void:
	only(["penny_toss"])
	await put(Vector3(0, 0, 10))
	var e = foe(Vector3(2.5, 0, 4), "pistol", "regular", true)     # his back to you; it lands past him
	e.rotation.y = 0.0
	e._yaw_target = 0.0
	await ticks(20)
	e.awareness = 0.0
	e._set_state(E.State.IDLE)
	p._set_weapon("knife")
	await ticks(25)
	p.pitch = 5.0
	await tap("aim", 5)
	var coin = null
	for c in world.get_children():
		if c is RigidBody3D and is_equal_approx(c.mass, 0.02):
			coin = c
	check(coin != null, "Penny Toss: a tap of L2 and there it goes")
	await seconds(1.6)
	check(e.state == E.State.INVESTIGATE and coin and e.last_known.distance_to(coin.global_position) < 3.0, "he goes to see what that was")
	check(not e.can_see_target or e.awareness < 1.0, "not to see you")
	_clear()
	only([])
	await ticks(4)
	# Smoke Break: half the search.
	var gone := []
	for id in ["", "smoke_break"]:
		only([id] if id != "" else [])
		await put(Vector3(20, 0, 20))
		var e2 = foe(Vector3(-20, 0, -20), "pistol", "regular")
		e2.rotation.y = 0.0
		e2.target = p
		e2.awareness = 0.9
		e2.state = E.State.SEARCH
		for i in 20:
			e2._perceive(0.1)
		gone.append(0.9 - e2.awareness)
		_clear()
		await ticks(4)
	check(absf(gone[1] / gone[0] - 2.0) < 0.05, "Smoke Break: they lose interest twice as fast (%.2f, not %.2f in 2 s)" % [gone[1], gone[0]])
	only([])


func _nerves() -> void:
	# Someone finds a body: he goes to look, whoever you are.
	await put(Vector3(25, 0, 25))
	block(Vector3(0.2, 3, 60), Vector3(15, 1.5, 0), "cmu")      # you can't be seen
	var dead_one = foe(Vector3(0, 0, -6))
	await ticks(3)
	dead_one.die()
	await seconds(1.5)
	var pals := []
	for i in 6:
		var x = foe(Vector3(-4.0 + i * 1.5, 0, 0), "pistol", "regular", true)
		x.rotation.y = 0.0
		x._yaw_target = 0.0
		pals.append(x)
	pals.append(foe(Vector3(0, 0, 25), "pistol", "regular", true))       # too far to care
	pals[6].rotation.y = PI
	pals[6]._yaw_target = PI
	await seconds(1.5)
	check(pals.slice(0, 6).any(func(x): return x.state == E.State.INVESTIGATE or x.state == E.State.SEARCH), "a dead friend in plain view gets looked into")
	check(not pals.any(func(x): return x.panicked), "calmly, normally")
	for x in pals:
		x.queue_free()
	await ticks(3)
	only(["urban_legend"])
	p.spotted = false
	pals = []
	for i in 6:
		var x = foe(Vector3(-4.0 + i * 1.5, 0, 0), "pistol", "regular", true)
		x.rotation.y = 0.0
		x._yaw_target = 0.0
		pals.append(x)
	pals.append(foe(Vector3(0, 0, 25), "pistol", "regular", true))
	pals[6].rotation.y = PI
	pals[6]._yaw_target = PI
	var aim: float = pals[0].aim_error_deg()
	await seconds(1.5)
	check(pals.slice(0, 6).all(func(x): return x.panicked) and not pals[6].panicked, "Urban Legend: everyone nearby loses their nerve, not the one across the yard")
	pals[0]._suppressed = 0.0
	check(pals[0].aim_error_deg() > aim * 1.4, "they aim worse (%.1f deg, not %.1f)" % [pals[0].aim_error_deg(), aim])
	var ran := 0
	for x in pals:
		if x.fleeing_t > 0.0:
			ran += 1
	check(ran < 6, "some run (%d of 6)" % ran)
	var r = pals[1]
	r.fleeing_t = 0.0
	r.run_away()
	var was: Vector3 = r.global_position
	await seconds(2.0)
	check(r.fleeing_t > 0.0 and r._flee_to != Vector3.INF, "and mean it")
	for x in pals:
		x.queue_free()
	await ticks(3)
	p.spotted = true
	var y = foe(Vector3(0, 0, 0), "pistol", "regular", true)
	y.rotation.y = 0.0
	y._yaw_target = 0.0
	await seconds(1.5)
	check(not y.panicked, "not once somebody's seen you")
	only([])
	_clear()
	await ticks(4)
	# Dynamic things aside, a tenth man: Reputation (Ironman) needs ten extracts.
	p.perks.owned.assign(["reputation"])
	p.perks.extracts = 9
	check(not p.perks.reputation(), "Reputation: not after nine extracts")
	p.perks.extracts = 10
	check(p.perks.reputation(), "after ten they've heard of you")
	await put(Vector3(0, 0, 8))
	var fled := {thug = 0, regular = 0}
	for rank in ["thug", "regular"]:
		for i in 14:
			var z = foe(Vector3(0, 0, -2.0 - i * 0.01), "pistol", rank)
			z.rotation.y = PI
			z.target = p
			z.awareness = 0.99
			for k in 4:
				z._perceive(0.1)
			if z.fleeing_t > 0.0:
				fled[rank] += 1
			z.free()
	check(fled.thug > 0 and fled.thug < 14 and fled.regular == 0, "some thugs run at the sight of you (%d of 14), regulars don't" % fled.thug)
	p.perks.extracts = 0
	only([])


func _sprint(dir_frames: int) -> void:
	p.vitals.damage.reset()
	p.stamina.value = p.stamina.max_value
	press("move_forward", true)
	await ticks(2)
	press("sprint", true)
	await ticks(2)
	press("sprint", false)
	await ticks(dir_frames)


func _slides() -> void:
	p._set_weapon("knife")
	await put(Vector3(0, 0, 20))
	# Baseball Slide.
	var far := []
	for id in ["", "baseball_slide"]:
		only([id] if id != "" else [])
		await put(Vector3(0, 0, 20))
		await _sprint(50)
		check(p.sprinting, "at a run")
		var z0: float = p.global_position.z
		await tap("crouch", 2)
		var slid: bool = p.moves.slide_t > 0.0
		press("move_forward", false)
		await seconds(1.2)
		far.append([slid, z0 - p.global_position.z])
		check(p.crouching, "down either way")
		p._set_crouch(false)
		await ticks(20)
	check(not far[0][0] and far[1][0] and far[1][1] > far[0][1] + 2.0, "Baseball Slide: %.1f m on the ground, against %.1f just crouching" % [far[1][1], far[0][1]])
	# Linebacker.
	only(["linebacker"])
	await put(Vector3(0, 0, 6))
	var e = foe(Vector3(0, 0, 0), "pistol", "regular", true)
	e.rotation.y = 0.0
	e.frozen_t = 2.0                       # (he'd step out of the way, or shoot)
	await _sprint(60)
	var flat := 0
	for i in 60:
		await ticks(1)
		if e.knocked_t > 0.0:
			flat += 1
	press("move_forward", false)
	check(flat > 20 and e.stunned > 0.0 and e.model.sit > 0.5, "Linebacker: he's on his back")
	await seconds(3.5)
	check(e.knocked_t == 0.0 and e.model.sit < 0.2, "and up again after a few seconds")
	_clear()
	only([])
	await ticks(3)
	# Steady Lungs.
	var fa = p.primary_fa
	p.character.equipment.arm(InvItem.rifle(AmmoDB.get_ammo("556_1_m193"), 30))
	p.switch_weapon("rifle")
	await ticks(30)
	p.aiming = true
	var gasp := func() -> float:
		p.stamina.value = 0.0
		return fa.spread_degrees()
	p.stamina.value = p.stamina.max_value
	var fresh: float = fa.spread_degrees()
	var r := await both("steady_lungs", gasp)
	check(r[0] > fresh and is_equal_approx(r[1], fresh), "Steady Lungs: out of breath %.3f deg, with it %.3f (fresh %.3f)" % [r[0], r[1], fresh])
	p.aiming = false
	heal()
	# Run and Gun.
	for id in ["", "run_and_gun"]:
		only([id] if id != "" else [])
		await put(Vector3(0, 0, 20))
		await _sprint(40)
		var n0: int = fa.mag_count
		press("fire", true)
		await ticks(6)
		press("fire", false)
		await ticks(4)
		var still: bool = p.sprinting
		var fired: int = n0 - fa.mag_count
		press("move_forward", false)
		await ticks(20)
		if id == "":
			check(fired == 0, "at a sprint the trigger does nothing")
		else:
			check(fired > 0 and still, "Run and Gun: it fires (%d) and you keep running" % fired)
	only([])


func _cover() -> void:
	# Two counters 6 m apart, low.
	var a := block(Vector3(2, 1.0, 0.6), Vector3(0, 0.5, 0), "wood")
	var b := block(Vector3(2, 1.0, 0.6), Vector3(6.0, 0.5, 0), "wood")
	p.switch_weapon("rifle")
	await put(Vector3(0, 0, 1.0))
	await ticks(20)
	await tap("cover")
	await ticks(20)
	check(p.cover.active, "behind the first counter")
	# Blind Fire.
	var fa = p.primary_fa
	fa.mag_count = 20
	var B = root.get_node("/root/Ballistics")
	var n0: int = fa.mag_count
	check(p.moves.blind_from() == Vector3.INF, "no Blind Fire without the perk")
	only(["blind_fire"])
	var eye: float = p.fp_camera.global_position.y
	check(eye < 1.0 and p.moves.blind_from().y > 1.0, "Blind Fire: the gun's over the top (%.2f m), your eye isn't (%.2f m)" % [p.moves.blind_from().y, eye])
	var from := [Vector3.ZERO]
	var on := func(o, _s, _l): from[0] = o
	B.gunshot.connect(on)
	press("fire", true)
	await ticks(3)
	press("fire", false)
	await ticks(2)
	B.gunshot.disconnect(on)
	check(fa.mag_count < n0 and from[0].y > 1.0 and p.cover.active and p.cover.peek < 0.01, "R2 fires from up there and you stay down")
	check(fa.spread_degrees() > 3.0 or fa._blind != Vector3.INF, "wildly")
	only([])
	# Cover to Cover: L1 with the stick toward the other one.
	press("move_right", true)
	await ticks(2)
	press("cover", true)
	await ticks(2)
	press("cover", false)
	press("move_right", false)
	await ticks(30)
	check(not p.cover.active and p.global_position.x < 3.0, "L1 without the perk just leaves cover")
	await put(Vector3(0, 0, 1.0))
	p.stamina.value = p.stamina.max_value
	await tap("cover")
	await ticks(20)
	only(["cover_to_cover"])
	# Its near face (x = 5) looks back at you.
	p.rotation.y = -PI / 2.0
	press("move_forward", true)
	await ticks(2)
	press("cover", true)
	await ticks(2)
	press("cover", false)
	press("move_forward", false)
	var t := 0
	while not p.moves.dash.is_empty() and t < 200:
		await ticks(1)
		t += 1
	await ticks(20)
	check(t > 20 and p.cover.active and p.global_position.x > 3.8, "Cover to Cover: straight to the other counter (%.1f m in %.1f s)" % [p.global_position.x, t / 60.0])
	p.cover.leave()
	only([])
	a.queue_free()
	b.queue_free()
	await ticks(4)


func _shield() -> void:
	only(["human_shield"])
	p.character.equipment.arm(InvItem.pistol(AmmoDB.get_ammo("45_1_fmj230"), 7, true))
	p.switch_weapon("rifle")
	await put(Vector3(0, 0, 3))
	heal()
	var e = foe(Vector3(0, 0, 1.7), "pistol", "regular", true)
	await ticks(4)
	look_at_point(e.global_position + Vector3(0, 1.2, 0))
	check(p.moves.special_target() == null, "Human Shield: not someone on his feet")
	e.stunned = 3.0
	await ticks(2)
	check(p.interact_target() == e and e.prompt() == "A: grab him", "a dazed one, yes")
	await tap("interact")
	check(p.moves.shield == e and e.held, "got him")
	await ticks(40)
	check(p.active_weapon == "pistol", "the pistol's in your other hand")
	check(e.global_position.distance_to(p.global_position) < 0.7, "he's right in front of you")
	# A shot from in front goes into him.
	var B = root.get_node("/root/Ballistics")
	var hp0: float = p.vitals.damage.hp.thorax
	for i in 5:
		B.fire(Vector3(-0.28 + i * 0.02, 1.2, -4), Vector3(0, 0, 1), AmmoDB.get_ammo("45_2_jhp230") if AmmoDB.get_ammo("45_2_jhp230") else AmmoDB.get_ammo("45_1_fmj230"), RID(), 1.0, [] as Array[RID])
		await ticks(3)
	check(e.damage.wounds.size() > 0, "he takes the bullets")
	check(p.vitals.damage.hp.thorax >= hp0 - 30.0, "you mostly don't (%.0f of %.0f)" % [p.vitals.damage.hp.thorax, hp0])
	# You can shoot past him.
	if e.dead:
		check(p.moves.shield == null, "a dead one's no use: you've let go")
	else:
		await tap("interact")
		check(p.moves.shield == null and not e.held, "A shoves him off")
	_clear()
	await ticks(4)
	var e2 = foe(Vector3(0, 0, 1.7), "pistol", "regular", true)
	e2.stunned = 3.0
	heal()
	await ticks(2)
	p.moves.grab(e2)
	await ticks(3)
	var walk := func() -> float:
		var z0: float = p.global_position.z
		press("move_back", true)
		await seconds(1.0)
		press("move_back", false)
		return p.global_position.z - z0
	var slow: float = await walk.call()
	check(p.moves.shield == e2 and e2.global_position.distance_to(p.global_position) < 0.8 and slow > 0.5, "he goes where you go (%.1f m)" % slow)
	await tap("interact")
	check(p.moves.shield == null and e2.knocked_t > 0.0, "and lands on his back when you shove him")
	_clear()
	only([])
	heal()
	await ticks(4)


func _speed() -> void:
	only(["momentum"])
	p.stamina.value = 5.0
	check(is_equal_approx(p.moves.speed_mult(), 1.0), "Momentum: nothing yet")
	var ks := []
	for i in 4:
		var e = foe(Vector3(i, 0, -10))
		e.die()
		ks.append(snappedf(p.moves.speed_mult(), 0.01))
	check(p.stamina.value >= p.stamina.max_value * 0.99, "a kill and you've got your breath back")
	check(absf(ks[0] - 1.1) < 0.001 and absf(ks[2] - 1.3) < 0.001 and absf(ks[3] - 1.3) < 0.001, "10%% faster each, three at most %s" % [ks])
	await seconds(5.2)
	check(is_equal_approx(p.moves.speed_mult(), 1.0), "for five seconds")
	_clear()
	only([])
	await ticks(3)
