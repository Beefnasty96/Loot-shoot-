extends SceneTree
## Vaulting: R1 facing something waist high or lower goes over it (a knee
## wall, a counter) or up onto it (a deep ledge); nothing for a tall wall, a knee wall
## with glass above it, something too low to bother with, or too heavy a load. R1
## with nothing to vault is a hop.
## Run: godot --headless --fixed-fps 60 -s tools/tests/vault_test.gd

var f := 0
var fails := 0
var world: Node3D
var p
var stage := 0
var t0 := 0
var start_pos := Vector3.ZERO


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _block(size: Vector3, pos: Vector3, layer := 1) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	b.position = pos
	world.add_child(b)
	return b


func _initialize() -> void:
	world = Node3D.new()
	root.add_child(world)
	_block(Vector3(80, 1, 80), Vector3(0, -0.5, 0))                 # ground
	# Lanes along -Z, 4 m apart; you stand at z 0 facing -Z, the thing 1 m ahead.
	_block(Vector3(2.0, 0.75, 0.3), Vector3(0, 0.375, -1.0))        # x 0: knee wall 2.5 ft
	_block(Vector3(2.0, 1.0, 3.0), Vector3(4, 0.5, -2.35))          # x 4: ledge 3.3 ft, deep
	_block(Vector3(2.0, 2.4, 0.3), Vector3(8, 1.2, -1.0))           # x 8: wall
	_block(Vector3(2.0, 0.6, 0.3), Vector3(12, 0.3, -1.0))          # x 12: knee wall + glass over it
	var glass := _block(Vector3(2.0, 2.0, 0.02), Vector3(12, 1.6, -1.0))
	glass.set_meta("material", "glass")
	_block(Vector3(2.0, 0.15, 0.3), Vector3(16, 0.075, -1.0))       # x 16: a curb
	_block(Vector3(2.0, 0.9, 0.6), Vector3(20, 0.45, -1.15))        # x 20: a counter
	p = load("res://scripts/player.gd").new()
	world.add_child(p)
	p.global_position = Vector3(0, 0.05, 0)


func _ev(action: String) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	return e


func _at(x: float) -> void:
	p.vault.active = false
	p.global_position = Vector3(x, 0.02, -0.3)
	p.velocity = Vector3.ZERO
	p.rotation = Vector3.ZERO


func _process(_d: float) -> bool:
	f += 1
	match f:
		10:
			_at(0)
		14:
			var v: Dictionary = p.vault.probe()
			check(v.get("kind", "") == "over", "knee wall 2.5 ft: vault over (%s)" % v.get("kind", "none"))
			var st0: float = p.stamina.value
			check(p._try_vault(), "R1 vaults")
			check(absf(st0 - p.stamina.value - 15.0) < 0.01, "for 15 stamina")
			check(not p.can_act(), "no shooting mid-vault")
		70:
			check(not p.vault.active, "done in about a second")
			check(p.global_position.z < -1.4 and p.global_position.y < 0.2, "landed on the far side (%.2f, %.2f)" % [p.global_position.y, p.global_position.z])
			_at(4)
		74:
			var v: Dictionary = p.vault.probe()
			check(v.get("kind", "") == "up", "deep ledge 3.3 ft: climb up (%s)" % v.get("kind", "none"))
			p.perks.owned.append("hurdler")
			var st1: float = p.stamina.value
			p._try_vault()
			check(absf(st1 - p.stamina.value - 7.5) < 0.01, "half that with the Hurdler perk")
		130:
			check(not p.vault.active and absf(p.global_position.y - 1.0) < 0.1, "standing on the ledge (y %.2f)" % p.global_position.y)
			_at(8)
		134:
			check(p.vault.probe().is_empty(), "8 ft wall: nothing")
			_at(12)
		138:
			check(p.vault.probe().is_empty(), "knee wall with glass over it: nothing")
			_at(16)
		142:
			check(p.vault.probe().is_empty(), "6 in curb: nothing (just walk)")
			_at(20)
		146:
			var v: Dictionary = p.vault.probe()
			check(v.get("kind", "") == "over", "counter 3 ft: vault over (%s)" % v.get("kind", "none"))
			check(Encumbrance.can_sprint(p.carried_weight()), "test kit is light enough to vault")
			p._unhandled_input(_ev("interact"))
			check(not p.cover.active, "A doesn't take cover any more")
			p._unhandled_input(_ev("cover"))
			check(p.cover.active, "L1 takes cover behind the counter")
			p._unhandled_input(_ev("vault"))
			check(p.vault.active and not p.cover.active, "R1 from cover vaults over it")
		150:
			# R1 on open ground: a hop.
			p.vault.active = false
			p.global_position = Vector3(30, 0.02, 0)
			p.velocity = Vector3.ZERO
		156:
			p.sprinting = true
			var ev := InputEventAction.new()
			ev.action = "vault"
			ev.pressed = true
			Input.action_press("move_forward")
			p._unhandled_input(ev)
			check(p.velocity.y > 3.0, "R1 with nothing to vault jumps (%.1f m/s up)" % p.velocity.y)
		172:
			check(p.global_position.y > 0.3, "in the air (%.2f)" % p.global_position.y)
			Input.action_release("move_forward")
		230:
			check(p.is_on_floor(), "back down")
			print("vault: %d failures" % fails)
			quit(1 if fails else 0)
	return false

