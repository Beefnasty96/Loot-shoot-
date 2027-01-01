class_name PlanLevel
extends MissionLevel
## Shared machinery for levels built from a plan of rectangular rooms
## (SuburbanHouse, SchoolMap): rooms that tile each storey, connections between
## them that become doors / openings where they share an edge, walls along
## lines, guard rails, and furniture placement on a walkability grid so a
## piece never cuts a room off from one of its doorways (plus the free floor
## spots the AI is placed on).
##
## A room is a Dictionary: {name, kind, floor, x0, z0, x1, z1, group,
## openings[], spots[], items[]} (+ grid fields while furnishing).

const CELL := 0.15                       ## Walkability grid for furniture placement.
const CLEAR := 0.3                       ## Body clearance on that grid.
const EPS := 0.01

## Every room, all storeys.
var plan: Array = []
## Floor-to-floor height (furniture and spots go at floor * storey_h).
var storey_h := 2.74
var _conns: Array = []
var _f: Furniture


func _add_room(name: String, kind: String, fl: int, x0: float, x1: float, z0: float, z1: float, group := "") -> Dictionary:
	var r := {name = name, kind = kind, floor = fl, x0 = minf(x0, x1), x1 = maxf(x0, x1), z0 = minf(z0, z1), z1 = maxf(z0, z1), group = group, openings = [], spots = [], items = []}
	plan.append(r)
	return r


## Where a room's free spot goes (override: the house keeps the neighbours' apart).
func _register_spot(r: Dictionary, best: Vector3) -> void:
	rooms[r.name] = best


## Seeded shuffle (Array.shuffle() uses the global RNG, which would break "same seed, same house").
func _shuffle(a: Array, rng: RandomNumberGenerator = null) -> void:
	if rng == null:
		rng = _rng
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


func _connect(a: Dictionary, b: Dictionary, kind: String, w: float, door := {}, at := NAN) -> void:
	for cn: Dictionary in _conns:
		if (cn.a == a and cn.b == b) or (cn.a == b and cn.b == a):
			return
	_conns.append({a = a, b = b, kind = kind, w = w, door = door, at = at})


## The edge two rooms share: {axis = "x" (a line x = c) | "z", c, lo, hi, side_a, side_b} or {}.
func _shared(a: Dictionary, b: Dictionary) -> Dictionary:
	if a.floor != b.floor:
		return {}
	return _edge(a, b)


## The edge two rooms' footprints share, whatever floors they're on.
func _edge(a: Dictionary, b: Dictionary) -> Dictionary:
	for p in [[a.x1, b.x0, "xmax", "xmin"], [a.x0, b.x1, "xmin", "xmax"]]:
		if absf(p[0] - p[1]) < EPS:
			var lo := maxf(a.z0, b.z0)
			var hi := minf(a.z1, b.z1)
			if hi - lo > 0.05:
				return {axis = "x", c = p[0], lo = lo, hi = hi, side_a = p[2], side_b = p[3]}
	for p in [[a.z1, b.z0, "zmax", "zmin"], [a.z0, b.z1, "zmin", "zmax"]]:
		if absf(p[0] - p[1]) < EPS:
			var lo := maxf(a.x0, b.x0)
			var hi := minf(a.x1, b.x1)
			if hi - lo > 0.05:
				return {axis = "z", c = p[0], lo = lo, hi = hi, side_a = p[2], side_b = p[3]}
	return {}


func _resolve_connections() -> void:
	for cn: Dictionary in _conns:
		var s := _shared(cn.a, cn.b)
		if s.is_empty():
			push_warning("%s: %s and %s don't touch" % [name, cn.a.name, cn.b.name])
			continue
		var span: float = s.hi - s.lo
		var w: float = minf(cn.w, span - (0.0 if cn.door.get("edge", false) else 0.3))
		if w < 0.6:
			push_warning("%s: no room for a door between %s and %s" % [name, cn.a.name, cn.b.name])
			continue
		var margin := 0.0 if cn.door.get("edge", false) else 0.15
		var lo: float = s.lo + w / 2.0 + margin
		var hi: float = s.hi - w / 2.0 - margin
		if cn.has("past"):               # only along this stretch of the wall (past a stair's foot)
			lo = maxf(lo, cn.past[0] + w / 2.0)
			hi = maxf(lo, minf(hi, cn.past[1] - w / 2.0 - margin))
		var c: float
		if not is_nan(cn.at):
			c = clampf(cn.at, lo, hi)
		elif cn.kind == "door":
			# Doors go near a corner, like they do (furniture fits the long walls).
			var r := _rng.randf()
			c = lo if r < 0.4 else (hi if r < 0.8 else _rng.randf_range(lo, hi))
		else:
			c = _rng.randf_range(lo, hi)
		cn.s = s
		cn.c = c
		cn.w = w
		cn.a.openings.append({side = s.side_a, c = c, w = w, kind = cn.kind})
		cn.b.openings.append({side = s.side_b, c = c, w = w, kind = cn.kind})


func _side_span(r: Dictionary, side: String) -> Vector2:
	return Vector2(r.x0, r.x1) if side in ["zmin", "zmax"] else Vector2(r.z0, r.z1)


func _wall_along(axis: String, c: float, lo: float, hi: float, layers: Array, inside: float, openings: Array, height := CEILING) -> void:
	var ops: Array = []
	for o: Dictionary in openings:
		var d := o.duplicate()
		d.at = o.c - lo
		ops.append(d)
	if axis == "z":
		wall(Vector2(lo, c), Vector2(hi, c), layers, inside, ops, height)
	else:
		wall(Vector2(c, lo), Vector2(c, hi), layers, inside, ops, height)


## A guard rail (36 in) along an edge open to the floor below, with gaps for `ops`.
func _railing(s: Dictionary, ops: Array) -> void:
	var white := flat("trim", Color(0.95, 0.94, 0.9), 0.5)
	var cuts: Array = []
	for o: Dictionary in ops:
		cuts.append(Vector2(o.c - o.w / 2.0, o.c + o.w / 2.0))
	cuts.sort_custom(func(p, q): return p.x < q.x)
	var pieces: Array = []
	var cur: float = s.lo
	for c: Vector2 in cuts:
		if c.x > cur:
			pieces.append(Vector2(cur, c.x))
		cur = maxf(cur, c.y)
	if cur < s.hi:
		pieces.append(Vector2(cur, s.hi))
	var h := 36.0 * IN
	for p: Vector2 in pieces:
		var L := p.y - p.x
		var mid := (p.x + p.y) / 2.0
		var pos := Vector3(mid, h, s.c) if s.axis == "z" else Vector3(s.c, h, mid)
		box(Vector3(L, 0.07, 0.09) if s.axis == "z" else Vector3(0.09, 0.07, L), pos, _f.wood, "wood")
		# Collision for the whole height so nobody walks off the edge, balusters to look at.
		_solid_body(Vector3(L, h, 0.05) if s.axis == "z" else Vector3(0.05, h, L), pos - Vector3(0, h / 2.0, 0), "wood")
		var n := int(L / 0.12)
		for i in n:
			var q := p.x + L * (i + 0.5) / n
			box(Vector3(0.03, h, 0.03), (Vector3(q, h / 2.0, s.c) if s.axis == "z" else Vector3(s.c, h / 2.0, q)), white, "wood", 0.0, false)


## Collision only, at the storey being built.
func _solid_body(size: Vector3, pos: Vector3, ballistic: String) -> void:
	var body := StaticBody3D.new()
	body.set_meta("material", ballistic)
	body.position = pos + Vector3(0, floor_y, 0)
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


func _inner(r: Dictionary) -> Rect2:
	return Rect2(r.x0 + 0.08, r.z0 + 0.08, r.x1 - r.x0 - 0.16, r.z1 - r.z0 - 0.16)


## Keep-out rects: a door / opening's swing and the walk through it. A "shut" one (a garage
## door that never opens) only keeps furniture off it: a car parks right up to it.
func _keepouts(r: Dictionary, parking := false) -> Array:
	var out: Array = r.get("keepout", []).duplicate()
	for o: Dictionary in r.openings:
		if o.kind == "shut" and parking:
			continue
		if o.kind == "window":
			if o.get("sill", 1.0) < 0.3:       # slider
				out.append(_strip(r, o.side, o.c - o.w / 2.0 - 0.2, o.c + o.w / 2.0 + 0.2, 1.0))
			continue
		var depth := 0.6 if o.kind == "group" else 1.0
		out.append(_strip(r, o.side, o.c - o.w / 2.0 - 0.15, o.c + o.w / 2.0 + 0.15, depth))
	return out


## A rect `depth` into the room along `side` between a..b (coords along that side).
func _strip(r: Dictionary, side: String, a: float, b: float, depth: float) -> Rect2:
	match side:
		"zmin": return Rect2(a, r.z0, b - a, depth)
		"zmax": return Rect2(a, r.z1 - depth, b - a, depth)
		"xmin": return Rect2(r.x0, a, depth, b - a)
		_: return Rect2(r.x1 - depth, a, depth, b - a)


func _windows_on(r: Dictionary, side: String) -> Array:
	var out: Array = []
	for o: Dictionary in r.openings:
		if o.kind == "window" and o.side == side:
			out.append(Vector2(o.c - o.w / 2.0 - 0.1, o.c + o.w / 2.0 + 0.1))
	return out


func _grid_setup(r: Dictionary) -> void:
	var inner := _inner(r)
	var cols := maxi(1, int(inner.size.x / CELL))
	var rows := maxi(1, int(inner.size.y / CELL))
	r.gw = cols
	r.gh = rows
	var g := PackedByteArray()
	g.resize(cols * rows)
	g.fill(0)
	var m := CLEAR - 0.08
	for y in rows:
		for x in cols:
			var px := inner.position.x + (x + 0.5) * CELL
			var pz := inner.position.y + (y + 0.5) * CELL
			if px < inner.position.x + m or px > inner.end.x - m or pz < inner.position.y + m or pz > inner.end.y - m:
				g[y * cols + x] = 1
	r.grid = g
	# Doorway cells are always open, even next to the wall (that's where you come in).
	r.entries = []
	for o: Dictionary in r.openings:
		if o.kind in ["window", "shut"]:
			continue
		var p: Vector2
		match o.side:
			"zmin": p = Vector2(o.c, r.z0 + 0.45)
			"zmax": p = Vector2(o.c, r.z1 - 0.45)
			"xmin": p = Vector2(r.x0 + 0.45, o.c)
			_: p = Vector2(r.x1 - 0.45, o.c)
		r.entries.append(p)
	for it: Rect2 in r.items:
		_grid_mark(r, it, 1)


func _cell_of(r: Dictionary, p: Vector2) -> Vector2i:
	var inner := _inner(r)
	return Vector2i(clampi(int((p.x - inner.position.x) / CELL), 0, r.gw - 1), clampi(int((p.y - inner.position.y) / CELL), 0, r.gh - 1))


func _grid_mark(r: Dictionary, rect: Rect2, v: int) -> void:
	var grown := rect.grow(CLEAR)
	var a := _cell_of(r, grown.position)
	var b := _cell_of(r, grown.end)
	var g: PackedByteArray = r.grid
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			g[y * r.gw + x] = v
	r.grid = g


## Every doorway of the room can still reach every other one.
func _connected(r: Dictionary) -> bool:
	var entries: Array = r.entries
	if entries.size() == 0:
		r.reach = PackedByteArray()
		return true
	var g: PackedByteArray = r.grid
	var W: int = r.gw
	var H: int = r.gh
	var seen := PackedByteArray()
	seen.resize(W * H)
	seen.fill(0)
	var start := _cell_of(r, entries[0])
	var q: Array[int] = [start.y * W + start.x]
	seen[q[0]] = 1
	var count := 0
	var head := 0
	while head < q.size():
		var i: int = q[head]
		head += 1
		count += 1
		var x := i % W
		var y := i / W
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = x + d.x
			var ny: int = y + d.y
			if nx < 0 or ny < 0 or nx >= W or ny >= H:
				continue
			var j := ny * W + nx
			if seen[j] == 0 and g[j] == 0:
				seen[j] = 1
				q.append(j)
	r.reach = seen
	for e: Vector2 in entries:
		var c := _cell_of(r, e)
		if seen[c.y * W + c.x] == 0:
			return false
	# And leave a fair bit of floor to move around on.
	var free := 0
	for v in g:
		if v == 0:
			free += 1
	return count >= free * 0.6 or count > 60


## Same answer as _connected() after marking `rect`, but usually without walking the
## whole room: if the free cells round the new block form one unbroken run, nothing
## that was connected can have been cut off (any way through the block can go round
## it along that run). Only when the run is broken (or a doorway is covered) does it
## fall back to the full search. Furnishing a school went from ~3 s to well under 1.
func _still_connected(r: Dictionary, before: PackedByteArray, rect: Rect2) -> bool:
	# Small rooms are cheap to search in full, and there the "leave a fair bit of floor"
	# rule can bite, which the ring doesn't see.
	if r.gw * r.gh < 2500 or not r.get("bfs_ok", false):
		r.bfs_ok = _connected(r)
		return r.bfs_ok
	var grown := rect.grow(CLEAR)
	var a := _cell_of(r, grown.position)
	var b := _cell_of(r, grown.end)
	for e: Vector2 in r.entries:
		var c := _cell_of(r, e)
		if c.x >= a.x and c.x <= b.x and c.y >= a.y and c.y <= b.y:
			return _connected(r)
	# Walk the ring of cells just outside the block, in order round it.
	var ring: Array[Vector2i] = []
	for x in range(a.x - 1, b.x + 2):
		ring.append(Vector2i(x, a.y - 1))
	for y in range(a.y, b.y + 1):
		ring.append(Vector2i(b.x + 1, y))
	for x in range(b.x + 1, a.x - 2, -1):
		ring.append(Vector2i(x, b.y + 1))
	for y in range(b.y, a.y - 1, -1):
		ring.append(Vector2i(a.x - 1, y))
	var W: int = r.gw
	var H: int = r.gh
	var runs := 0
	var prev := false
	var first := false
	for i in ring.size():
		var c: Vector2i = ring[i]
		var free := c.x >= 0 and c.y >= 0 and c.x < W and c.y < H and before[c.y * W + c.x] == 0
		if i == 0:
			first = free
		elif free and not prev:
			runs += 1
		prev = free
	if first and not prev:
		runs += 1          # the run that starts the ring
	elif first and prev and runs == 0:
		runs = 1           # free all the way round
	if runs <= 1:
		return true
	return _connected(r)


## Is there still somewhere to stand in the middle of things, not only a way past them?
## (A closet or a powder room needn't have one.)
func _standing_room(r: Dictionary) -> bool:
	var W: int = r.gw
	var H: int = r.gh
	if W * H * CELL * CELL < 3.5 or W * H > 2500:
		return true
	var g: PackedByteArray = r.grid
	var reach: PackedByteArray = r.get("reach", PackedByteArray())
	for y in range(1, H - 1):
		for x in range(1, W - 1):
			var i := y * W + x
			if g[i] == 0 and g[i - 1] == 0 and g[i + 1] == 0 and g[i - W] == 0 and g[i + W] == 0 and (reach.size() != g.size() or reach[i] != 0):
				return true
	return false


func _overlaps(rect: Rect2, list: Array, pad := 0.0) -> bool:
	for o: Rect2 in list:
		if rect.grow(pad).intersects(o, false) and rect.grow(pad).intersection(o).get_area() > 0.0005:
			return true
	return false


## Put piece `fn` (w along the wall, d deep) in room r.
## opts: sides (Array), tall, corner, center, rot, args (extra builder args), near (Rect2 to sit in front of).
## Rooms of every building in the level (the house adds its neighbours').
func _all_rooms() -> Array:
	return plan


## Indoors: every room, from under its floor slab to its ceiling-top (roofs sit above it,
## outer walls' brick skins outside the room line).
func _indoor_rects() -> Array:
	var out: Array = []
	for r: Dictionary in _all_rooms():
		var top: float = (r.floor + r.get("nb", 1)) * storey_h
		var bottom: float = -4.0 if r.floor == 0 else r.floor * storey_h - 0.6     # pools sink below the ground floor
		out.append([Rect2(r.x0, r.z0, r.x1 - r.x0, r.z1 - r.z0), bottom, top])
	return out


## Every piece of furniture placed: {fn, room, aabb} (world AABB of its meshes, taken
## before batching merges them). Tests use it to check doorways stay clear.
var furniture_log: Array = []
var keep_standing := false               ## Leave room to stand in every room (see _standing_room).


## World-space box round everything a piece drew.
func _piece_aabb(n: Node3D) -> AABB:
	if n.has_meta("look_box"):         # drawn some other way than by meshes on it
		return n.get_meta("look_box")
	var box := AABB()
	var first := true
	for v: Node in n.find_children("*", "VisualInstance3D", true, false):
		var vi := v as VisualInstance3D
		var b := vi.global_transform * vi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


## The space a doorway needs kept clear: the opening's width (less 5 cm a side), from
## just off the floor to door height, from the middle of the wall out 0.6 m into the room.
## Rugs and other flat things on the floor don't count; a hoop high over a door doesn't.
func doorway_zones(r: Dictionary) -> Array:
	var out: Array = []
	var fy: float = r.floor * storey_h
	for o: Dictionary in r.openings:
		if o.kind in ["window", "rail", "shut"]:
			continue
		var a: float = o.c - o.w / 2.0 + 0.05
		var b: float = o.c + o.w / 2.0 - 0.05
		var rc := _strip(r, o.side, a, b, 0.6)      # from the wall's centre line (where the hole is) into the room
		out.append(AABB(Vector3(rc.position.x, fy + 0.06, rc.position.y), Vector3(rc.size.x, 2.0, rc.size.y)))
	return out


func _blocks_doorway(r: Dictionary, box: AABB) -> bool:
	for z: AABB in doorway_zones(r):
		if z.intersects(box):
			return true
	return false


## Called with each piece the moment it's built (args: what its builder was given): a map
## can put a better-looking one in its place (SuburbanHouse does).
func _dress(_r: Dictionary, _n: Node3D, _fn: String, _args: Array) -> void:
	pass


## Keep a piece if it leaves the room's doorways clear (and log it); otherwise remove it.
func _keep_piece(r: Dictionary, n: Node3D, fn: String) -> bool:
	var box := _piece_aabb(n)
	if box.size != Vector3.ZERO and _blocks_doorway(r, box):
		n.get_parent().remove_child(n)
		n.queue_free()
		return false
	furniture_log.append({fn = fn, room = r, aabb = box})
	return true


func _place(r: Dictionary, fn: String, w: float, d: float, opts := {}) -> Dictionary:
	var inner := _inner(r)
	var tries: int = opts.get("tries", 24)
	var keep := _keepouts(r, opts.get("parking", false))
	for _t in tries:
		var side: String
		var rot := 0.0
		var rect: Rect2
		var centre: Vector2
		if opts.has("at"):
			rect = opts.at
			centre = rect.get_center()
			rot = opts.get("rot", 0.0)
			side = opts.get("side", "")
		elif opts.get("center", false):
			var vertical: bool = opts.get("rot", -1.0) == 90.0 or (opts.get("rot", -1.0) == -1.0 and inner.size.y > inner.size.x and _rng.randf() < 0.7)
			var sw := d if vertical else w
			var sd := w if vertical else d
			var mx := (inner.size.x - sw) / 2.0 - 0.5
			var mz := (inner.size.y - sd) / 2.0 - 0.5
			if mx < 0.0 or mz < 0.0:
				return {}
			centre = inner.get_center() + Vector2(_rng.randf_range(-mx, mx) * 0.5, _rng.randf_range(-mz, mz) * 0.5)
			rect = Rect2(centre - Vector2(sw, sd) / 2.0, Vector2(sw, sd))
			rot = 90.0 if vertical else 0.0
		else:
			var sides: Array = opts.get("sides", ["xmin", "xmax", "zmin", "zmax"])
			side = sides[_rng.randi() % sides.size()]
			var along := Vector2(inner.position.x, inner.end.x) if side in ["zmin", "zmax"] else Vector2(inner.position.y, inner.end.y)
			if along.y - along.x < w:
				continue
			var t: float
			if opts.get("corner", false):
				t = along.x + w / 2.0 if _rng.randf() < 0.5 else along.y - w / 2.0
			else:
				t = _rng.randf_range(along.x + w / 2.0, along.y - w / 2.0)
			match side:
				"zmin":
					rect = Rect2(t - w / 2.0, inner.position.y, w, d); rot = 0.0
				"zmax":
					rect = Rect2(t - w / 2.0, inner.end.y - d, w, d); rot = 180.0
				"xmin":
					rect = Rect2(inner.position.x, t - w / 2.0, d, w); rot = 90.0
				"xmax":
					rect = Rect2(inner.end.x - d, t - w / 2.0, d, w); rot = 270.0
			centre = rect.get_center()
		if not inner.encloses(rect.grow(-0.005)):
			continue
		if _overlaps(rect, keep) or _overlaps(rect, r.items, -0.01):
			continue
		if opts.get("tall", false) and side != "":
			var bad := false
			for win: Vector2 in _windows_on(r, side):
				var a := rect.position.x if side in ["zmin", "zmax"] else rect.position.y
				var b := rect.end.x if side in ["zmin", "zmax"] else rect.end.y
				if b > win.x and a < win.y:
					bad = true
			if bad:
				continue
		var before: PackedByteArray = r.grid.duplicate()
		_grid_mark(r, rect, 1)
		if not _still_connected(r, before, rect) or (keep_standing and not _standing_room(r)):
			r.grid = before
			continue
		r.items.append(rect)
		var n := Node3D.new()
		n.position = Vector3(centre.x, r.floor * storey_h, centre.y)
		n.rotation_degrees.y = rot
		add_child(n)
		var args: Array = [n, w, d]
		args.append_array(opts.get("args", []))
		_f.callv(fn, args)
		_dress(r, n, fn, args)
		if not _keep_piece(r, n, fn):      # it reaches into a doorway after all
			r.items.pop_back()
			r.grid = before
			continue
		return {rect = rect, side = side, rot = rot, node = n}
	return {}


## Something on the wall (posters, pictures): no footprint, kept off doors and windows.
func _hang(r: Dictionary, fn: String, w: float, args: Array = []) -> void:
	for _t in 12:
		var side: String = ["xmin", "xmax", "zmin", "zmax"][_rng.randi() % 4]
		var span := _side_span(r, side)
		if span.y - span.x < w + 0.6:
			continue
		var t := _rng.randf_range(span.x + w / 2.0 + 0.3, span.y - w / 2.0 - 0.3)
		var bad := false
		for o: Dictionary in r.openings:
			if o.side == side and absf(o.c - t) < o.w / 2.0 + w / 2.0 + 0.1:
				bad = true
		if bad:
			continue
		var inset := 0.065
		var n := Node3D.new()
		match side:
			"zmin": n.position = Vector3(t, 0, r.z0 + inset); n.rotation_degrees.y = 0.0
			"zmax": n.position = Vector3(t, 0, r.z1 - inset); n.rotation_degrees.y = 180.0
			"xmin": n.position = Vector3(r.x0 + inset, 0, t); n.rotation_degrees.y = 90.0
			"xmax": n.position = Vector3(r.x1 - inset, 0, t); n.rotation_degrees.y = 270.0
		n.position.y = r.floor * storey_h
		add_child(n)
		var a: Array = [n, w]
		a.append_array(args)
		_f.callv(fn, a)
		_dress(r, n, fn, a)
		if _keep_piece(r, n, fn):
			return


## Flat things with no footprint (rugs) on a world rect.
func _decor(r: Dictionary, fn: String, rect: Rect2, rot: float) -> void:
	rect = rect.intersection(_inner(r))
	var n := Node3D.new()
	n.position = Vector3(rect.get_center().x, r.floor * storey_h, rect.get_center().y)
	var along_x := int(rot) % 180 == 0
	add_child(n)
	n.rotation_degrees.y = rot
	var args := [n, rect.size.x if along_x else rect.size.y, rect.size.y if along_x else rect.size.x]
	_f.callv(fn, args)
	_dress(r, n, fn, args)


## In front of a placed piece (coffee table before the sofa, rug under it).
func _front_of(p: Dictionary, gap: float, w: float, d: float) -> Rect2:
	var rc: Rect2 = p.rect
	var c := rc.get_center()
	match p.side:
		"zmin": return Rect2(c.x - w / 2.0, rc.end.y + gap, w, d)
		"zmax": return Rect2(c.x - w / 2.0, rc.position.y - gap - d, w, d)
		"xmin": return Rect2(rc.end.x + gap, c.y - w / 2.0, d, w)
		_: return Rect2(rc.position.x - gap - d, c.y - w / 2.0, d, w)


func _opposite(side: String) -> String:
	return {xmin = "xmax", xmax = "xmin", zmin = "zmax", zmax = "zmin"}.get(side, "zmin")


func _beside(p: Dictionary, w: float, d: float, which: float) -> Dictionary:
	## Rect next to piece p along its wall (which = -1/+1), same wall.
	var rc: Rect2 = p.rect
	match p.side:
		"zmin": return {rect = Rect2((rc.position.x - w - 0.05) if which < 0 else rc.end.x + 0.05, rc.position.y, w, d), rot = 0.0}
		"zmax": return {rect = Rect2((rc.position.x - w - 0.05) if which < 0 else rc.end.x + 0.05, rc.end.y - d, w, d), rot = 180.0}
		"xmin": return {rect = Rect2(rc.position.x, (rc.position.y - w - 0.05) if which < 0 else rc.end.y + 0.05, d, w), rot = 90.0}
		_: return {rect = Rect2(rc.end.x - d, (rc.position.y - w - 0.05) if which < 0 else rc.end.y + 0.05, d, w), rot = 270.0}


func _fan(r: Dictionary) -> void:
	var n := Node3D.new()
	n.position = Vector3((r.x0 + r.x1) / 2.0, r.floor * storey_h, (r.z0 + r.z1) / 2.0)
	add_child(n)
	_f.ceiling_fan(n)
	_dress(r, n, "ceiling_fan", [n])


## Free floor spots (for the AI): cells clear of furniture and reachable from the doors.
func _spots(r: Dictionary) -> void:
	_connected(r)
	var g: PackedByteArray = r.grid
	var reach: PackedByteArray = r.get("reach", PackedByteArray())
	var inner := _inner(r)
	var best := Vector3.ZERO
	var best_d := INF
	var c := inner.get_center()
	var spots: Array = []
	for y in r.gh:
		for x in r.gw:
			if g[y * r.gw + x] != 0 or (reach.size() == g.size() and reach[y * r.gw + x] == 0):
				continue
			# A bit more room than walking past needs.
			var ok := true
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx < 0 or ny < 0 or nx >= r.gw or ny >= r.gh or g[ny * r.gw + nx] != 0:
					ok = false
			if not ok:
				continue
			var p := Vector3(inner.position.x + (x + 0.5) * CELL, r.floor * storey_h, inner.position.y + (y + 0.5) * CELL)
			spots.append(p)
			var dd := Vector2(p.x, p.z).distance_to(c)
			if dd < best_d:
				best_d = dd
				best = p
	if spots.is_empty():
		best = Vector3(c.x, r.floor * storey_h, c.y)
		spots.append(best)
	r.spots = spots
	if r.kind != "void":
		_register_spot(r, best)


func _opening_point(r: Dictionary, o: Dictionary) -> Vector3:
	match o.side:
		"zmin": return Vector3(o.c, 0, r.z0)
		"zmax": return Vector3(o.c, 0, r.z1)
		"xmin": return Vector3(r.x0, 0, o.c)
		_: return Vector3(r.x1, 0, o.c)
