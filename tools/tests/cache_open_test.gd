extends SceneTree
## Supply caches and the Jackpot weapons crate can be opened: standing next to one and
## looking at it, it's what you'd use (A: search ...), on every map type.
## Run: godot --headless --fixed-fps 60 -s tools/tests/cache_open_test.gd

const SCENES := ["res://scenes/suburban_house.tscn", "res://scenes/school.tscn", "res://scenes/bank.tscn"]

var fails := 0
var rs
var idx := -1
var wait := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_next()


func _next() -> void:
	idx += 1
	if rs:
		rs.free()
		rs = null
	if idx >= SCENES.size():
		print("FAILS: %d" % fails)
		quit(1 if fails else 0)
		return
	rs = load(SCENES[idx]).instantiate()
	rs.layout_seed = 3
	root.add_child(rs)
	wait = 0


## Stand 1 m off the container, look at its middle, and see what the crosshair finds.
func _can_open(c: Node3D) -> bool:
	var p = rs.player
	var mid: Vector3 = c.global_position + Vector3(0, 0.15, 0)
	var best := false
	for a in 8:
		var dir := Vector3(sin(TAU * a / 8.0), 0, cos(TAU * a / 8.0))
		p.global_position = c.global_position + dir * 1.0
		p.velocity = Vector3.ZERO
		p.look_toward(mid)
		if p.look_target() == c:
			best = true
			break
	return best


func _process(_d: float) -> bool:
	if rs == null:
		return true
	wait += 1
	if wait == 4:
		var tag: String = SCENES[idx].get_file().get_basename()
		for e in rs.enemies:
			e.process_mode = Node.PROCESS_MODE_DISABLED
		check(not rs.caches.is_empty(), "%s: has supply caches (%d)" % [tag, rs.caches.size()])
		var opened := 0
		for c in rs.caches:
			opened += int(_can_open(c))
		check(opened == rs.caches.size(), "%s: every supply cache can be looked at and opened (%d of %d)" % [tag, opened, rs.caches.size()])
		rs._place_jackpot(RandomNumberGenerator.new())
	if wait == 8:            # (a new collider joins the physics world on the next step)
		var tag: String = SCENES[idx].get_file().get_basename()
		check(rs.jackpot != null and _can_open(rs.jackpot), "%s: the Jackpot weapons crate can be opened" % tag)
		_next()
	return false
