class_name Cover
extends RefCounted
## Snap to cover. A (with nothing to use in front of you) puts your back to the
## furniture or wall you're facing; you stay tight against it, and the left stick
## slides you along it, stopping at its edge. Pull away from it, press A, B or
## sprint to leave.
##   Low cover (a desk, a counter, a window sill: 2 ft 4 in to 4 ft 9 in tall):
##   you duck right down behind it, below its top. Hold L2 and you come up over it
##   with your sights up; let go and you duck back.
##   High cover (a wall, a door frame, a window jamb, tall shelving): you stand
##   against it. Near its edge, hold L2 and you step out round the edge and lean
##   (the side you're looking toward if both edges are close); let go and you step
##   back in.
## Glass doesn't count as cover (bullets go through it), so a wall under a window
## is low cover up to the sill and you peek up through the window.
## While you're ducked the AI aims at (and looks for) the parts of you above the
## cover's top only, so a desk or sill really hides you.

const REACH := 1.0            ## How far in front of you cover can be (beyond your body).
const GAP := 0.06             ## Between your body and the cover.
const LOW_MIN := 0.7          ## Shorter than this hides nothing.
const LOW_MAX := 1.45         ## Taller than this you can't see over: high cover.
const PEEK_REACH := 1.2       ## An edge this close can be peeked round.
const EDGE_STOP := 0.45       ## Sliding stops this far from an edge.
const PEEK_OUT := 0.32        ## How far past the edge your middle goes when you peek.
const SLIDE_SPEED := 1.6
const MASK := 1

var p: CharacterBody3D        ## The Player.
var active := false
var n := Vector3.ZERO         ## Out of the cover's face (toward you), level.
var top := 0.0
var low := false
var home := Vector3.ZERO      ## Where you sit against it.
var peek := 0.0               ## 0 tucked in .. 1 out.
var side := 0                 ## Which edge you're peeking round (along tangent()), 0 none.
var duck_h := 1.1             ## Body height while ducked behind low cover.
var face_t := 0.0             ## Turning to face the cover just after snapping.
var _peek_to := Vector3.ZERO


func _init(player: CharacterBody3D) -> void:
	p = player


func tangent() -> Vector3:
	return n.cross(Vector3.UP).normalized()


## A ray that passes through glass and light fixtures. Returns the hit or {}.
func _cast(from: Vector3, to: Vector3) -> Dictionary:
	var space := p.get_world_3d().direct_space_state
	var ex: Array[RID] = [p.get_rid()]
	for _i in 4:
		var q := PhysicsRayQueryParameters3D.create(from, to, MASK, ex)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return {}
		if BallisticMaterials.of(hit.collider) in ["glass", "light_fixture"]:
			ex.append((hit.collider as CollisionObject3D).get_rid())
			continue
		return hit
	return {}


## How tall the cover is at `point` (its face looking along `face_n`): the
## highest solid height going up from the bottom, up to 2 m.
func _top(point: Vector3, face_n: Vector3) -> float:
	var base := Vector3(point.x, p.global_position.y, point.z)
	var h := 0.3
	var last := 0.0
	while h <= 2.0:
		if _cast(base + face_n * 0.4 + Vector3.UP * h, base - face_n * 0.3 + Vector3.UP * h).is_empty():
			if h > 0.5:
				break
		else:
			last = h
		h += 0.05
	# Refine to the centimetre.
	if last > 0.0 and last < 1.99:
		var r := last + 0.01
		var stop := last + 0.05
		while r < stop and not _cast(base + face_n * 0.4 + Vector3.UP * r, base - face_n * 0.3 + Vector3.UP * r).is_empty():
			last = r
			r += 0.01
	return last


## What's in front of you to take cover behind: {point, n, top, low} or {}.
func probe() -> Dictionary:
	var fwd := -p.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var from := p.global_position + Vector3.UP * 0.5
	var best: Dictionary = {}
	var best_d := INF
	for a: float in [0.0, -0.45, 0.45]:
		var d := fwd.rotated(Vector3.UP, a)
		var hit := _cast(from, from + d * (Player.RADIUS + REACH))
		if hit.is_empty():
			continue
		var hn: Vector3 = hit.normal
		if absf(hn.y) > 0.35:
			continue
		var dist: float = from.distance_to(hit.position)
		if dist < best_d:
			best_d = dist
			best = hit
	if best.is_empty():
		return {}
	var face := Vector3(best.normal.x, 0.0, best.normal.z).normalized()
	var t := _top(best.position, face)
	if t < LOW_MIN:
		return {}
	return {point = best.position, n = face, top = t, low = t <= LOW_MAX}


## Distance along the cover (toward `s` = -1/1 along tangent()) to its edge from
## `at`, if the space past the edge is open to step into; INF if there's no edge
## within reach or it's an inside corner.
func edge(s: int, at := Vector3.INF) -> float:
	var from := home if at == Vector3.INF else at
	var h := 0.45 if low else 1.3
	var t := tangent() * s
	var base := from + Vector3.UP * h
	var d := 0.05
	while d <= 1.6:
		var o := base + t * d
		if _cast(o, o - n * (Player.RADIUS + GAP + 0.35)).is_empty():
			if not _cast(base, base + t * (d + 0.6)).is_empty():
				return INF
			return d
		d += 0.1
	return INF


func enter(c: Dictionary) -> void:
	active = true
	n = c.n
	top = c.top
	low = c.low
	var pt: Vector3 = c.point
	home = Vector3(pt.x, p.global_position.y, pt.z) + n * (Player.RADIUS + GAP)
	peek = 0.0
	side = 0
	face_t = 0.25
	if low:
		duck_h = clampf(top - 0.05, 0.7, Player.CROUCH_HEIGHT)
		p.sprinting = false
		p.set_duck(true, duck_h)


func leave() -> void:
	if not active:
		return
	active = false
	peek = 0.0
	side = 0
	if p.ducked:
		p.set_duck(false)


## How high your eyes sit, ducked behind low cover.
func duck_eye() -> float:
	return clampf(top - 0.15, 0.5, Player.EYE_CROUCH)


## Heights (above your feet) the AI looks for and aims at.
func target_heights() -> Array:
	if active and low and p.ducked:
		return [top - 0.08, maxf(0.4, top - 0.3), 0.4]
	return []


## The lean (-1..1, your own left/right) to use while peeking round an edge.
func lean_for() -> float:
	if side == 0 or peek <= 0.01:
		return 0.0
	var right := p.global_transform.basis.x
	return signf(right.dot(tangent() * side)) * peek


## Turn toward the cover for a moment after snapping to it.
func face(delta: float) -> void:
	if face_t <= 0.0:
		return
	face_t -= delta
	var want := atan2(n.x, n.z)          # -basis.z faces -n
	p.rotation.y = lerp_angle(p.rotation.y, want, minf(1.0, delta * 14.0))


## One physics step in cover. Returns false when you've left it.
func step(input: Vector2, aiming: bool, delta: float) -> bool:
	var t := tangent()
	var want := p.transform.basis * Vector3(input.x, 0.0, input.y)
	want.y = 0.0
	if want.dot(n) > 0.65:
		leave()
		return false
	# Peeking: over the top of low cover, round an edge of high cover.
	if low:
		if aiming and p.ducked:
			p.set_duck(false)
		elif not aiming and not p.ducked:
			p.set_duck(true, duck_h)
		peek = move_toward(peek, 1.0 if aiming else 0.0, delta * 5.0)
	else:
		if aiming and side == 0:
			var e_l := edge(-1)
			var e_r := edge(1)
			var look := -p.global_transform.basis.z
			var pick := 0
			if e_l <= PEEK_REACH and e_r <= PEEK_REACH:
				pick = 1 if look.dot(t) > 0.0 else -1
			elif e_l <= PEEK_REACH:
				pick = -1
			elif e_r <= PEEK_REACH:
				pick = 1
			if pick != 0:
				side = pick
				_peek_to = home + t * side * ((e_r if side > 0 else e_l) + PEEK_OUT)
		peek = move_toward(peek, 1.0 if (aiming and side != 0) else 0.0, delta * 5.0)
		if peek <= 0.0 and not aiming:
			side = 0
	# Slide along it (not while peeking), stopping short of the edge.
	if peek <= 0.0:
		var slide := want.dot(t)
		if absf(slide) > 0.2:
			var s := 1 if slide > 0.0 else -1
			if edge(s) > EDGE_STOP:
				home += t * s * minf(absf(slide), 1.0) * SLIDE_SPEED * delta
		# Keep tight to the face; if it's gone (you slid off the end of it), leave.
		var h := 0.45 if low else 1.0
		var o := home + Vector3.UP * h
		var hit := _cast(o, o - n * (Player.RADIUS + GAP + 0.5))
		if hit.is_empty():
			leave()
			return false
		var hn := Vector3(hit.normal.x, 0.0, hit.normal.z).normalized()
		if hn.dot(n) > 0.7:
			n = n.lerp(hn, 0.3).normalized()
			var pt: Vector3 = hit.position
			home = Vector3(pt.x, home.y, pt.z) + n * (Player.RADIUS + GAP)
	var goal := home if low else home.lerp(_peek_to, peek) if side != 0 else home
	var to := goal - p.global_position
	to.y = 0.0
	var v := to * 12.0
	if v.length() > 4.0:
		v = v.normalized() * 4.0
	p.velocity.x = v.x
	p.velocity.z = v.z
	home.y = p.global_position.y
	return true
