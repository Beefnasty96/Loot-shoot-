extends SceneTree
## You can walk DOWN the stairs. The invisible ramp along a flight's nosings used to
## carry on 0.3 m past its head, 16 cm proud of the floor above: you could drop off it
## going up, and never get onto it coming down. Checks that no stair ramp in a school,
## theater, bank, hospital or hotel stands above the floor at its head, then walks the player
## from the top floor down both flights of a school stair and of a theater's booth stair.
## Run: godot --headless --fixed-fps 60 -s tools/tests/stairs_down_test.gd

const SH := 3.6
const LANE := 1.4
const JOBS := [["school", 2, true], ["theater", 3, true], ["bank", 1, false], ["hospital", 1, false], ["hotel", 5, false], ["department_store", 3, false]]

var fails := 0
var rs
var job := -1
var f := 0
var st: Dictionary
var geo: Dictionary
var a0 := 0.0
var b0 := 0.0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_next()


func _next() -> void:
	job += 1
	if rs:
		rs.free()
		rs = null
	if job >= JOBS.size():
		print("stairs_down_test: %d failures" % fails)
		quit(1 if fails > 0 else 0)
		return
	rs = load("res://scenes/%s.tscn" % JOBS[job][0]).instantiate()
	rs.layout_seed = JOBS[job][1]
	rs.spawn_enemies = false
	root.add_child(rs)
	f = 0


func _ramps(n: Node, out: Array) -> void:
	if n is StaticBody3D and n.has_meta("ramp_head"):
		out.append(n)
	for c in n.get_children():
		_ramps(c, out)


func _floor_at(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.6, 0), p + Vector3(0, -1.5, 0), 1)
	var h: Dictionary = rs.get_world_3d().direct_space_state.intersect_ray(q)
	return -99.0 if h.is_empty() else float(h.position.y)


func _physics_process(_d: float) -> bool:
	if rs == null:
		return true
	f += 1
	var tag: String = JOBS[job][0]
	if f == 30:
		# No ramp stands over the floor it climbs to.
		var ramps: Array = []
		_ramps(rs, ramps)
		var worst := 0.0
		for r: StaticBody3D in ramps:
			var head: Vector3 = r.get_meta("ramp_head")
			var away: float = r.get_meta("ramp_away")
			for back: float in [0.02, 0.06, 0.12]:
				worst = maxf(worst, _floor_at(head - Vector3(0, 0, away * back)) - head.y)
		check(ramps.size() > 0 and worst < 0.02, "%s: none of its %d stair ramps stands over the floor at its head (highest %.1f cm)" % [tag, ramps.size(), worst * 100.0])
		if not JOBS[job][2]:
			_next()
			return false
		for r: Dictionary in rs.plan:
			if r.kind == "stair" and r.floor == rs.floors - 1 and rs.floors > 1:
				st = r
				break
		geo = rs._stair_geo(st)
		var west: bool = (st.end < 0.0) != rs._mirror
		a0 = geo.xa0 if west else geo.xb1 - LANE
		b0 = geo.xb1 - LANE if west else geo.xa0
		# Leg 1: from the top floor down the upper flight to the half landing.
		_put(Vector3(b0 + LANE / 2.0, st.floor * SH + 0.1, geo.zf + 1.2), 0.0)
	if f == 30 + 200:
		var y: float = rs.player.global_position.y
		var want: float = st.floor * SH - SH / 2.0
		check(absf(y - want) < 0.15, "%s: walked down the upper flight to the half landing (y %.2f of %.2f m)" % [tag, y, want])
		# Leg 2: across the landing and down the lower flight.
		_put(Vector3(a0 + LANE / 2.0, want + 0.1, geo.zl - 0.8), PI)
	if f == 30 + 400:
		Input.action_release("move_forward")
		var y: float = rs.player.global_position.y
		var want: float = (st.floor - 1) * SH
		check(absf(y - want) < 0.15, "%s: and down the lower flight to the floor below (y %.2f of %.2f m)" % [tag, y, want])
		_next()
	return false


func _put(at: Vector3, yaw: float) -> void:
	var p = rs.player
	p.global_position = at
	p.rotation.y = yaw
	p.velocity = Vector3.ZERO
	Input.action_press("move_forward")
