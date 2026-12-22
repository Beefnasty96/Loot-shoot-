extends SceneTree
## What the perk tests share: a flat yard with the player in it, walls, doors and hostiles
## where a test wants them, and buttons to press. Extend it and write run().
## (No Enemy/Player class names: they depend on autoloads.)

var fails := 0
var world: Node3D
var p                                    ## The player.


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	await process_frame
	await run()
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)


func run() -> void:
	pass


func ticks(n: int) -> void:
	for i in n:
		await physics_frame
	await process_frame


func seconds(s: float) -> void:
	await ticks(ceili(s * 60.0))


## A 60 m yard, with the player at `at` facing -Z.
func yard(at := Vector3.ZERO) -> void:
	world = Node3D.new()
	world.name = "Yard"
	root.add_child(world)
	current_scene = world
	block(Vector3(60, 1, 60), Vector3(0, -0.5, 0), "concrete")
	p = load("res://scripts/player.gd").new()
	p.position = at + Vector3(0, 0.02, 0)
	world.add_child(p)
	await ticks(30)


func block(size: Vector3, at: Vector3, material: String) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.set_meta("material", material)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	b.add_child(mi)
	b.position = at
	world.add_child(b)
	return b


## A shut door in a wall across Z = `z` (6 m of it, 2.6 m high, a doorway in the middle).
func door_wall(z: float, material := "cmu") -> Node3D:
	for s in [-1.0, 1.0]:
		block(Vector3(2.6, 2.6, 0.12), Vector3(s * (0.4 + 1.3), 1.3, z), material)
	block(Vector3(0.8, 0.5, 0.12), Vector3(0, 2.35, z), material)
	var d = load("res://scripts/levels/door.gd").new()
	d.width = 0.76
	d.position = Vector3(0, 0, z)
	world.add_child(d)
	return d


## A hostile (standing still and doing nothing unless `awake`).
func foe(at: Vector3, with := "pistol", rank := "regular", awake := false):
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(at)
	var e = load("res://scripts/ai/enemy.gd").new()
	e.position = at
	world.add_child(e)
	e.setup(rng, with, "holder", rank)
	e.post = at
	e.target = p
	if not awake:
		sleep(e)
	return e


func sleep(e) -> void:
	e.set_physics_process(false)
	e.set_process(false)


func own(id: String, on := true) -> void:
	p.perks.owned.erase(id)
	if on:
		p.perks.owned.append(id)
	p.perks.apply_items()
	p.perks_changed()


func only(ids: Array) -> void:
	p.perks.owned.assign(ids)
	p.perks.apply_items()
	p.perks_changed()


## A value without and with a perk: [without, with].
func both(id: String, fn: Callable) -> Array:
	own(id, false)
	var a = await fn.call()
	own(id)
	var b = await fn.call()
	own(id, false)
	return [a, b]


func look_at_point(at: Vector3) -> void:
	var d: Vector3 = at - p.fp_camera.global_position
	p.rotation.y = atan2(-d.x, -d.z)
	p.pitch = rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length()))
	p._process(0.0)


func put(at: Vector3, yaw := 0.0) -> void:
	p.global_position = at + Vector3(0, 0.02, 0)
	p.rotation.y = yaw
	p.pitch = 0.0
	p.velocity = Vector3.ZERO
	await ticks(3)


## Press (true) or let go of (false) a button, as the pad would.
func press(action: String, down: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = down
	Input.parse_input_event(ev)
	if down:
		Input.action_press(action)
	else:
		Input.action_release(action)


func tap(action: String, frames := 4) -> void:
	press(action, true)
	await ticks(frames)
	press(action, false)
	await ticks(2)


func give(it: InvItem) -> bool:
	return p.character.equipment.store(it)


func count_of(id: String) -> int:
	var n := 0
	for g in p.character.equipment.grids(true):
		for e in g.entries:
			if e.item.def.id == id:
				n += e.item.count
	return n


func heal() -> void:
	p.vitals.damage.reset()
	p.vitals.dead = false
	p.vitals.using = ""
	if p.ui_locked:                     # (they'd died)
		p.ui_locked = false
		p.view = 0
		p._apply_view()
	p.vitals.painkiller_time = 0.0
	p.stamina.value = p.stamina.max_value
	p.stamina.winded = false
