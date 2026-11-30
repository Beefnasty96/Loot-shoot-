extends SceneTree
## Walking and crouch-walking: planted feet stay put, the gait follows the travel direction.
## Run: godot --headless --fixed-fps 60 -s tools/tests/gait_test.gd

var fails := 0
var f := 0
var m: CharacterModel
var cases := [
	# name, facing yaw, world velocity, crouch
	["walk forward", 0.0, Vector3(0, 0, 1.4), 0.0],
	["walk forward, facing -Z", PI, Vector3(0, 0, -1.4), 0.0],
	["jog", 0.0, Vector3(0, 0, 3.0), 0.0],
	["crouch-walk", 0.0, Vector3(0, 0, 1.1), 1.0],
	["back up", 0.0, Vector3(0, 0, -1.2), 0.0],
	["side-step", 0.0, Vector3(1.2, 0, 0), 0.0],
]
var ci := -1
var t0 := 0
var samples := []       # per frame: [lfoot, rfoot, hips]
var rest := {}
const FRAMES := 240


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	m = CharacterModel.new()
	root.add_child(m)


func _bw(bone: String) -> Vector3:
	var sk := m.skeleton
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)).origin


func _process(dt: float) -> bool:
	f += 1
	if f == 3:
		rest = {l = _bw("LeftFoot") - m.global_position, r = _bw("RightFoot") - m.global_position, hips = _bw("Hips").y}
		_next()
		return false
	if ci < 0:
		return false
	if ci >= cases.size():
		return _finish()
	var c: Array = cases[ci]
	var v: Vector3 = c[2]
	m.global_position += v * dt
	m.move_velocity = v
	m.move_speed = v.length()
	m.crouch = c[3]
	if f - t0 > 60:     # let the gait settle first
		samples.append([_bw("LeftFoot"), _bw("RightFoot"), _bw("Hips")])
	if f - t0 >= FRAMES:
		_judge(c)
		_next()
	return false


func _next() -> void:
	ci += 1
	samples.clear()
	t0 = f
	if ci < cases.size():
		m.rotation.y = cases[ci][1]


func _judge(c: Array) -> void:
	var v: Vector3 = c[2]
	var name: String = c[0]
	var slide := 0.0
	var n := 0
	var reach := 0.0
	var hip_y := 0.0
	for k in 2:
		var lo := INF
		for s in samples:
			lo = minf(lo, (s[k] as Vector3).y)
		for j in range(1, samples.size()):
			var a: Vector3 = samples[j - 1][k]
			var b: Vector3 = samples[j][k]
			if a.y < lo + 0.012 and b.y < lo + 0.012:     # planted
				slide += Vector2(b.x - a.x, b.z - a.z).length() * 60.0
				n += 1
	for s in samples:
		reach = maxf(reach, absf(((s[0] as Vector3) - (s[1] as Vector3)).dot(v.normalized())))
		hip_y += (s[2] as Vector3).y
	hip_y /= samples.size()
	var planted_speed := slide / maxf(n, 1)
	print("      %s: planted foot moves %.2f m/s while the body moves %.2f; feet %.2f m apart along travel; %d planted frames" % [name, planted_speed, v.length(), reach, n])
	check(n > samples.size() * 0.5, name + ": a foot is on the ground most of the time")
	check(planted_speed < v.length() * 0.2, name + ": planted feet don't skate")
	check(reach > 0.25, name + ": the legs actually step along the travel direction")
	if c[3] > 0.5:
		check(hip_y < rest.hips - 0.3, "crouch-walk: hips stay low")


func _finish() -> bool:
	# Stop: feet come back under the body.
	if samples.is_empty():
		m.move_velocity = Vector3.ZERO
		m.move_speed = 0.0
		m.crouch = 0.0
		samples.append(f)
		return false
	if f - int(samples[0]) < 90:
		return false
	var l := _bw("LeftFoot") - m.global_position
	var r := _bw("RightFoot") - m.global_position
	check(l.distance_to(rest.l) < 0.03 and r.distance_to(rest.r) < 0.03, "standing still: feet settle back under the body")
	print("%d failure(s)" % fails)
	quit(1 if fails else 0)
	return true
