class_name Ladder
extends Node3D
## A fixed steel ladder up a wall: two rails and a rung every foot.
## You get on at either end with interact; push forward to climb, back to go down.
## Reach the top still pushing forward and you climb off over the top (over the
## parapet, or out of a roof hatch). The AI uses it through its navigation link.

const CLIMB_SPEED := 1.0          ## m/s up or down the rungs
const RUNG := 0.3048              ## 12 in rung spacing
const HALF_W := 0.23              ## Rails 18 in apart (inside), plus the bar
const STANDOFF := 0.18            ## Rungs 7 in off the wall
const REACH := 0.38               ## Climber's centre this far out from the rungs

var face: Vector3                 ## Out from the wall, toward the climber (horizontal).
var rung_xz := Vector2.ZERO       ## Where the rungs are (middle of the ladder).
var bottom_y := 0.0               ## Climber's feet at the bottom.
var top_y := 0.0                  ## Climber's feet at the top rung they step off from.
var top_exit := Vector3.ZERO      ## Where you stand once off at the top.
var link: NavigationLink3D


## Builds a ladder. `wall_face` is the point on the wall's face at the ladder's middle
## (ground level y ignored), `out` points away from the wall. Rails run from `y0` to
## `rail_top`; `over` > 0 bends them over a parapet that deep (a gooseneck).
static func make(parent: Node3D, wall_face: Vector3, out: Vector3, y0: float, rail_top: float, climb_top: float, exit: Vector3, mat: Material, over := 0.0) -> Ladder:
	var l := Ladder.new()
	l.face = Vector3(out.x, 0.0, out.z).normalized()
	var rungs := wall_face + l.face * STANDOFF
	l.rung_xz = Vector2(rungs.x, rungs.z)
	l.bottom_y = y0
	l.top_y = climb_top
	l.top_exit = exit
	parent.add_child(l)
	l._build_mesh(wall_face, y0, rail_top, mat, over)
	# Collision: the rails and rungs, so you can't walk through it (and bullets ring off).
	var body := StaticBody3D.new()
	body.set_meta("material", "steel")
	var sh := BoxShape3D.new()
	var h := minf(rail_top, climb_top + 0.05) - y0
	sh.size = Vector3(HALF_W * 2.0 + 0.1, h, STANDOFF + 0.03) if absf(l.face.z) > 0.5 else Vector3(STANDOFF + 0.03, h, HALF_W * 2.0 + 0.1)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	body.add_child(cs)
	body.position = wall_face + l.face * (STANDOFF + 0.03) / 2.0
	body.position.y = y0 + h / 2.0
	parent.add_child(body)
	# Where you get on: the foot of the ladder, and the top.
	l._end(l.climb_point(y0) + Vector3(0, 0.9, 0), false)
	l._end(exit + Vector3(0, 0.9, 0), true)
	# The AI's way up and down. Ladders are slow: a high cost keeps them on the stairs
	# unless the roof is where they need to be.
	l.link = NavigationLink3D.new()
	l.link.bidirectional = true
	l.link.travel_cost = 4.0
	l.link.start_position = l.climb_point(y0) + l.face * 0.1
	l.link.end_position = exit
	l.link.set_meta("ladder", l)
	parent.add_child(l.link)
	return l


## Where a climber's feet are at height `y` on the rungs.
func climb_point(y: float) -> Vector3:
	return Vector3(rung_xz.x, y, rung_xz.y) + face * REACH


## Facing the rungs (a yaw for a body that looks down -Z).
func yaw_to_wall() -> float:
	return atan2(face.x, face.z)


func _end(at: Vector3, top: bool) -> void:
	var e := LadderEnd.new()
	e.ladder = self
	e.top = top
	e.position = at
	get_parent().add_child(e)


# ------------------------------------------------------------------ climbing

## Starts a climb. Returns the climb state to pass to step() each physics frame.
func begin(body: Node3D, from_top: bool) -> Dictionary:
	var at := body.global_position
	if from_top:
		# Up and over the edge, then onto the top rung.
		var hi := maxf(top_y, top_exit.y) + 0.15
		return {phase = "path", t = 0.0, pts = [at, Vector3(at.x, hi, at.z), climb_point(hi), climb_point(top_y)], dur = 0.8, then = "rungs"}
	var start := climb_point(clampf(at.y, bottom_y, top_y))
	return {phase = "path", t = 0.0, pts = [at, start], dur = 0.25, then = "rungs"}


## One physics step. `dir` +1 climbs, -1 goes down, 0 holds on; `speed_k` times the
## usual pace on the rungs (Fireman). Returns false once off.
func step(body: CharacterBody3D, st: Dictionary, dir: float, delta: float, speed_k := 1.0) -> bool:
	match st.phase:
		"path":
			st.t += delta / st.dur
			var pts: Array = st.pts
			var k := clampf(st.t, 0.0, 1.0) * (pts.size() - 1)
			var i := mini(int(k), pts.size() - 2)
			body.global_position = (pts[i] as Vector3).lerp(pts[i + 1], smoothstep(0.0, 1.0, k - i))
			body.velocity = Vector3.ZERO
			if st.t >= 1.0:
				st.phase = st.then
		"rungs":
			var y := body.global_position.y
			if dir > 0.0 and y >= top_y - 0.01:
				# Climb off the top: up, over, down onto the roof.
				var hi := maxf(top_y, top_exit.y) + 0.15
				st.merge({phase = "path", t = 0.0, pts = [body.global_position, climb_point(hi), Vector3(top_exit.x, hi, top_exit.z), top_exit], dur = 0.8, then = "off"}, true)
				return true
			if dir < 0.0 and y <= bottom_y + 0.01:
				st.phase = "off"
				return false
			var want := climb_point(clampf(y + dir * CLIMB_SPEED * speed_k * delta, bottom_y, top_y))
			var to := want - body.global_position
			body.velocity = Vector3(to.x * 10.0, to.y / delta, to.z * 10.0)
			body.move_and_slide()
		"off":
			return false
	return st.phase != "off"


# ------------------------------------------------------------------ looks

func _build_mesh(wall_face: Vector3, y0: float, rail_top: float, mat: Material, over: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := Vector3(-face.z, 0.0, face.x)          # along the wall
	var rail := wall_face + face * STANDOFF
	var y_end := rail_top
	for s: float in [-1.0, 1.0]:
		var c := rail + side * s * HALF_W
		_box(st, Vector3(c.x, (y0 + y_end) / 2.0, c.z), side * 0.012, Vector3(0, (y_end - y0) / 2.0, 0), face * 0.032)
		# Brackets back to the wall every 6 ft.
		var by := y0 + 0.6
		while by < minf(y_end, top_y + 0.2):
			var bc := (wall_face + rail) / 2.0 + side * s * HALF_W
			_box(st, Vector3(bc.x, by, bc.z), side * 0.01, Vector3(0, 0.03, 0), face * STANDOFF / 2.0)
			by += 1.83
		if over > 0.0:
			# Gooseneck: the rail turns over the parapet and down to the roof.
			var top_c := c + face * 0.0
			var across := top_c - face * (STANDOFF + over + 0.25)
			var mid := (top_c + across) / 2.0
			_box(st, Vector3(mid.x, y_end, mid.z), side * 0.012, Vector3(0, 0.016, 0), face * (STANDOFF + over + 0.25) / 2.0)
			var drop := 0.9
			_box(st, Vector3(across.x, y_end - drop / 2.0, across.z), side * 0.012, Vector3(0, drop / 2.0, 0), face * 0.016)
	var y := y0 + RUNG
	while y < minf(y_end, top_y + 0.05):
		_box(st, Vector3(rail.x, y, rail.z), side * HALF_W, Vector3(0, 0.0127, 0), face * 0.0127)
		y += RUNG
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)


## An oriented box: centre plus three half-axis vectors.
func _box(st: SurfaceTool, c: Vector3, ax: Vector3, ay: Vector3, az: Vector3) -> void:
	var p := func(i: float, j: float, k: float) -> Vector3: return c + ax * i + ay * j + az * k
	var faces := [
		[Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1), Vector3(1, -1, 1)],
		[Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(-1, 1, -1), Vector3(-1, -1, -1)],
		[Vector3(-1, 1, -1), Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, -1)],
		[Vector3(-1, -1, 1), Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1)],
		[Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)],
		[Vector3(1, -1, -1), Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(1, 1, -1)],
	]
	# Keep the winding outward whichever way the axes turn out to be handed.
	var flip := ax.cross(ay).dot(az) < 0.0
	for f: Array in faces:
		var q: Array[Vector3] = []
		for v: Vector3 in f:
			q.append(p.call(v.x, v.y, v.z))
		if flip:
			q.reverse()
		for idx in [0, 2, 1, 0, 3, 2]:
			st.add_vertex(q[idx])


## One end of a ladder: an interactable spot ("Climb ladder" / "Climb down").
class LadderEnd extends Node3D:
	var ladder: Ladder
	var top := false

	func _ready() -> void:
		add_to_group("interactable")
		# Look at the ladder to climb it: the rails from the floor up to head height at
		# the foot; at the top, the ladder's head and the drop in front of you.
		var y0 := ladder.top_y - 0.7 if top else ladder.bottom_y
		var y1 := ladder.top_y + 1.1 if top else ladder.bottom_y + 2.0
		var c := Vector3(ladder.rung_xz.x, (y0 + y1) / 2.0, ladder.rung_xz.y)
		Interact.zone(self, Vector3(0.6, y1 - y0, 0.6), c - position)

	func prompt() -> String:
		return "Climb down" if top else "Climb ladder"

	func use(user: Node3D) -> void:
		if user.has_method("start_climb"):
			user.start_climb(ladder, top)
