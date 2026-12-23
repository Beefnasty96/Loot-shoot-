extends SceneTree
## Dynamite in the shoot house:
##  - Y brings a stick up when you carry one; holding R2 strikes a match and lights the
##    fuse (0.8 s), and from then it burns in your hand: you can see it go (the fuse
##    pieces go out from the tip) and the HUD counts it down. Letting go throws it, lit,
##    end over end; one fewer on you.
##  - It goes when the fuse is done (5.4 to 6.6 s from lighting, in your hand or not).
##    A hostile 0.7 m off in the open: down. No fragments: nothing lodged in him. (A
##    stick is ~0.25 kg of TNT: deadly close in, it stuns and deafens further out.)
##  - Hold it too long: it goes off at your feet. Die with it lit: it drops, still lit;
##    die while striking the match: nothing lit drops.
##  - Cowboys carry dynamite, not M67s, and throw it; it's in the "grenade" group so
##    the AI runs from it. The item: 1x2, the icon, the HUD.
## (No Enemy/Player class names: they depend on autoloads.)
## Run: godot --headless --fixed-fps 60 -s tools/tests/dynamite_test.gd

var f := 0
var fails := 0
var rs
var p
var near_e
var g
var lit_at := 0
var thrown_left := 0.0
var wounds_before := 0
var open_spot := Vector3.ZERO


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	rs = load("res://scenes/shoot_house.tscn").instantiate()
	root.add_child(rs)


func _press(action: String, down: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = down
	Input.parse_input_event(ev)
	if down:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _sticks() -> Array:
	return rs.get_tree().get_nodes_in_group("grenade").filter(func(n): return n.get_script() == load("res://scripts/weapons/thrown_dynamite.gd"))


func _fuse_pieces_shown(model: Node) -> int:
	var n := 0
	for k in 8:
		var piece := model.find_child("Fuse%d" % k, true, false) as Node3D
		if piece and piece.visible:
			n += 1
	return n


func _wounds(e) -> int:
	return e.damage.wounds.size() if "wounds" in e.damage else 0


func _process(_d: float) -> bool:
	f += 1
	if f == 300:
		p = rs.player
		var def: ItemDef = ItemDB.get_def("dynamite")
		check(def != null and def.size == Vector2i(1, 2) and def.category == ItemDef.Category.EXPLOSIVE and ResourceLoader.exists(def.icon_path),
			"Dynamite: an explosive, 1x2, with its icon")
		for e in rs.enemies:
			e.set_physics_process(false)
		near_e = rs.enemies[0]
		for e in rs.enemies:
			if e != near_e:
				e.queue_free()
		for i in 2:
			check(p.character.equipment.store(InvItem.create("dynamite")), "a stick in your pockets (%d)" % (i + 1))
		check("dynamite" in p.available_weapons(), "Y offers the dynamite")
		p.switch_weapon("dynamite")
	if f == 330:
		check(p.active_weapon == "dynamite" and p.dynamite.active and p.dynamite.count() == 2, "a stick in your hand")
		check(rs._hud._ammo_big.text == "DYNAMITE x2", "HUD: '%s'" % rs._hud._ammo_big.text)
		_press("fire", true)
	if f == 345:
		check(p.dynamite.phase == 1 and p.dynamite.fuse_left() < 0.0, "striking the match (not lit yet)")
	if f == 390:
		lit_at = f
		var left: float = p.dynamite.fuse_left()
		check(p.dynamite.phase == 2 and left > 4.5 and left < 6.6, "lit: %.2f s of fuse to go" % left)
		check(rs._hud._mag_check.text.ends_with(" s") and rs._hud._ammo_info.text.begins_with("FUSE LIT"), "the HUD counts it down: '%s'" % rs._hud._mag_check.text)
	if f == 480:
		check(_fuse_pieces_shown(p.dynamite._nade) < 8, "you can see it burn down (%d of 8 pieces left)" % _fuse_pieces_shown(p.dynamite._nade))
		_press("fire", false)
	if f == 510:
		check(_sticks().size() == 1 and p.dynamite.count() == 1, "let go: thrown, lit, one fewer on you (%d left)" % p.dynamite.count())
		g = _sticks()[0] if not _sticks().is_empty() else null
		thrown_left = g.fuse if g else 0.0
		var burnt := (f - lit_at) / 60.0
		check(g != null and thrown_left > 2.0 and thrown_left < 6.6 - burnt + 0.2, "still burning: %.2f s left after %.1f s in your hand" % [thrown_left, burnt])
		check(g != null and g.linear_velocity.length() > 5.0 and g.angular_velocity.length() > 3.0, "in flight, end over end")
		# Put it 1.5 m from the hostile in the open, at rest.
		var e_pos: Vector3 = near_e.global_position
		var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
		var spot := e_pos
		for k in 16:
			var a := TAU * k / 16.0
			var cand := e_pos + Vector3(cos(a), 0, sin(a)) * 0.7 + Vector3(0, 0.25, 0)
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(e_pos + Vector3(0, 1.0, 0), cand, 1 | 32)).is_empty():
				spot = cand
				break
		g.global_position = spot
		open_spot = spot
		g.linear_velocity = Vector3.ZERO
		g.freeze = true
		wounds_before = _wounds(near_e)
		p.global_position = e_pos + (spot - e_pos).normalized() * -14.0
	if f == 900:
		check(_sticks().is_empty(), "it went off")
		check(near_e.dead or near_e.damage.hp.thorax < 60.0, "the hostile 0.7 m off: down (dead %s, thorax %d)" % [near_e.dead, near_e.damage.hp.thorax])
		check(_wounds(near_e) - wounds_before <= 2, "no storm of fragments: it's paper, not steel (%d wounds: the cap's bits at most)" % (_wounds(near_e) - wounds_before))
		# Hold it too long: it goes at your feet.
		p.switch_weapon("dynamite")
		p.global_position = Vector3(open_spot.x, open_spot.y - 0.2, open_spot.z)     # in the open
		near_e.queue_free()
	if f == 930:
		_press("fire", true)
	if f == 930 + 48 + 60 * 7:
		check(p.vitals.dead or p.vitals.damage.hp.thorax < 70.0,
			"held too long: it went off in your hand (dead %s, thorax %d)" % [p.vitals.dead, p.vitals.damage.hp.thorax])
		_press("fire", false)
		print("FAILS so far: %d" % fails)
	if f == 930 + 48 + 60 * 7 + 30:
		_cowboys()
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false


## Cowboys carry dynamite, not frags; their throw is a lit stick.
func _cowboys() -> void:
	check(Faction.throwable("cowboys") == "dynamite" and Faction.throwable("mercs") == "m67" and float(Faction.info("cowboys").frags) > 0.0,
		"cowboys throw dynamite, everyone else M67s")
	rs.faction = "cowboys"
	var en = rs.add_enemy(Vector3(0, 0.05, 0), Vector3(0, 0.05, -2), "pistol", "guard")
	en.set_physics_process(false)
	en.model.equipment.store(InvItem.create("dynamite"))
	check(not en._find_grenade().is_empty() and en._find_grenade().item.def.id == "dynamite", "a cowboy's stick is what he'd throw")
	en._throw_vel = Vector3(0, 3, -6)
	en._throwing = 0.5
	var before := _sticks().size()
	en._throw_step(0.1)
	check(_sticks().size() == before + 1, "he throws it: a lit stick in the air")
	var s = _sticks().back() if _sticks().size() > before else null
	check(s != null and s.fuse > 3.5 and s.is_in_group("grenade"), "lit (%.1f s to go), and the AI runs from it like a grenade" % (s.fuse if s else 0.0))
	if s:
		s.queue_free()
