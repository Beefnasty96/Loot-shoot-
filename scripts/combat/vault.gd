class_name Vault
extends RefCounted
## Vaulting and climbing up: A while pushing forward into something waist high or
## lower (a knee wall, a counter, a table, a car hood, a fence) goes over it if
## there's somewhere to land on the far side, or up onto it if it's deep (a ledge,
## a loading dock, a crate) and there's room to stand on top. Standing still, A at
## the same thing still takes cover. Heavy loads make it slower; too heavy to
## sprint, too heavy to vault.
## A short scripted move (lift, across, down): the player is moved along it and
## doesn't collide on the way, so the probe checks the whole path is clear first.

const MIN_H := 0.25           ## Lower than this you just walk/step over it.
const MAX_H := 1.25           ## Taller than this: no.
const REACH := 0.75           ## How far in front of you (past your body) it can be.
const MAX_OVER := 1.3         ## Thicker than this (top to the far edge) you climb up onto it.
const MAX_DROP := 2.6         ## Further down than this on the far side: no vaulting off.
const CLEAR := 0.1            ## Feet this far over the top on the way across.
const LIFT_SPEED := 3.0
const CROSS_SPEED := 3.2
const DROP_SPEED := 4.0
const MASK := 1 | 32          ## World and doors.

var p: CharacterBody3D        ## The Player.
var active := false
var kind := ""                ## "over" or "up".
var _path: Array[Vector3] = []
var _seg := 0
var _seg_t := 0.0
var _seg_len: Array[float] = []
var _speeds: Array[float] = []
var _rate := 1.0
var _fwd := Vector3.ZERO


func _init(player: CharacterBody3D) -> void:
	p = player


## A ray that passes through glass and light fixtures (as Cover does).
func _cast(from: Vector3, to: Vector3) -> Dictionary:
	var space := p.get_world_3d().direct_space_state
	var ex: Array[RID] = [p.get_rid()]
	for _i in 4:
		var q := PhysicsRayQueryParameters3D.create(from, to, MASK, ex)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return {}
		if BallisticMaterials.of(hit.collider) in ["light_fixture"]:
			ex.append((hit.collider as CollisionObject3D).get_rid())
			continue
		return hit
	return {}


## Would a body `h` tall with its feet at `feet` touch anything? (Glass counts.)
func _blocked(feet: Vector3, h: float) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = Player.RADIUS - 0.02
	cap.height = h
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * (h / 2.0 + 0.03))
	q.collision_mask = MASK | 2      # and people: don't land in someone
	q.exclude = [p.get_rid()]
	return not p.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## The ground (or a top) straight down at `xz` from `from_y` to `to_y`: its height, or NAN.
func _ground(xz: Vector3, from_y: float, to_y: float) -> float:
	var hit := _cast(Vector3(xz.x, from_y, xz.z), Vector3(xz.x, to_y, xz.z))
	if hit.is_empty() or (hit.normal as Vector3).y < 0.7:
		return NAN
	return (hit.position as Vector3).y


## What A would do right now going forward: {kind = "over"/"up", path = [points]}
## or {} for nothing to vault.
func probe() -> Dictionary:
	if not p.is_on_floor() or p.get("ladder") != null:
		return {}
	var fwd := -p.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length() < 0.1:
		return {}
	fwd = fwd.normalized()
	var feet := p.global_position
	var y0 := feet.y
	# The face of it, at shin height (then knee height, for something on legs).
	var hit := {}
	for h: float in [0.2, 0.45]:
		hit = _cast(feet + Vector3.UP * h, feet + Vector3.UP * h + fwd * (Player.RADIUS + REACH))
		if not hit.is_empty() and absf((hit.normal as Vector3).y) < 0.35:
			break
		hit = {}
	if hit.is_empty():
		return {}
	var dir := -Vector3((hit.normal as Vector3).x, 0.0, (hit.normal as Vector3).z).normalized()
	if dir.dot(fwd) < 0.6:
		return {}               # glancing: face it more squarely
	var face: Vector3 = hit.position
	face.y = y0
	# Its top, just past the face.
	var top_y := _ground(face + dir * 0.1, y0 + MAX_H + 0.25, y0 + 0.1)
	if is_nan(top_y):
		return {}
	var top := top_y - y0
	if top < MIN_H or top > MAX_H:
		return {}
	# A wall above the top (a window over a knee wall, a shelf): no.
	if not _cast(Vector3(face.x, top_y + 0.35, face.z) - dir * 0.3, Vector3(face.x, top_y + 0.35, face.z) + dir * 0.5).is_empty():
		return {}
	# How deep it is: walk across the top until it drops away.
	var edge := -1.0
	var s := 0.1
	while s <= MAX_OVER + 0.05:
		var g := _ground(face + dir * s, top_y + 0.3, top_y - 0.3)
		if is_nan(g):
			edge = s
			break
		s += 0.1
	# Up and forward to the near edge (hands on the top), then across.
	var lift := face - dir * (Player.RADIUS + 0.02)
	lift.y = top_y + CLEAR
	var path: Array[Vector3] = [feet]
	if edge > 0.0:
		# Over: across the top, past the far edge, down to the ground there.
		var across := face + dir * (edge + Player.RADIUS + 0.12)
		across.y = top_y + CLEAR
		var land_y := _ground(across, top_y + 0.2, top_y - MAX_DROP)
		if is_nan(land_y):
			return {}
		var land := Vector3(across.x, land_y, across.z)
		# Room the whole way: crouched over the top, standing where you land.
		var probe_h := 1.05
		for k in 5:
			if _blocked(lift.lerp(across, k / 4.0), probe_h):
				return {}
		if _blocked(land, Player.STAND_HEIGHT * 0.95):
			return {}
		path.append_array([lift, across, land])
		return {kind = "over", path = path, top = top}
	# Up onto it: step onto the top just past the face and stand there.
	var onto := face + dir * (Player.RADIUS + 0.15)
	onto.y = top_y
	if _blocked(lift, 1.05) or _blocked(onto, Player.STAND_HEIGHT * 0.95):
		return {}
	path.append_array([lift, Vector3(onto.x, top_y + CLEAR * 0.5, onto.z), onto])
	return {kind = "up", path = path, top = top}


## Go. `rate` speeds it up or slows it down (load, wounds).
func start(v: Dictionary, rate := 1.0) -> void:
	kind = v.kind
	_path = []
	for q: Vector3 in v.path:
		_path.append(q)
	_seg_len = []
	_speeds = []
	for i in _path.size() - 1:
		_seg_len.append(maxf(_path[i].distance_to(_path[i + 1]), 0.001))
		var d := _path[i + 1] - _path[i]
		_speeds.append(LIFT_SPEED if d.y > 0.05 else (DROP_SPEED if d.y < -0.2 else CROSS_SPEED))
	_seg = 0
	_seg_t = 0.0
	_rate = clampf(rate, 0.4, 1.3)
	_fwd = -p.global_transform.basis.z
	_fwd.y = 0.0
	_fwd = _fwd.normalized()
	active = true
	p.velocity = Vector3.ZERO


## One physics step along the move; false when it's done.
func step(delta: float) -> bool:
	if not active:
		return false
	var left := delta * _rate
	while left > 0.0 and _seg < _seg_len.size():
		var need := (_seg_len[_seg] - _seg_t) / _speeds[_seg]
		if left < need:
			_seg_t += left * _speeds[_seg]
			left = 0.0
		else:
			left -= need
			_seg += 1
			_seg_t = 0.0
	if _seg >= _seg_len.size():
		p.global_position = _path[_path.size() - 1]
		active = false
		p.velocity = _fwd * (1.2 if kind == "over" else 0.0)
		return false
	var a := _path[_seg]
	var b := _path[_seg + 1]
	var t := _seg_t / _seg_len[_seg]
	p.global_position = a.lerp(b, smoothstep(0.0, 1.0, t) if _seg == 0 else t)
	return true


## 0..1 through the move (for the body's pose).
func progress() -> float:
	if not active:
		return 0.0
	var total := 0.0
	var done := 0.0
	for i in _seg_len.size():
		total += _seg_len[i]
		if i < _seg:
			done += _seg_len[i]
	return clampf((done + _seg_t) / total, 0.0, 1.0)
