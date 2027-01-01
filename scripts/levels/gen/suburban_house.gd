class_name SuburbanHouse
extends PlanLevel
## Map type "suburban_house": a new house every time the level loads.
##
## Two families of plan to start with, both real-world builder layouts from the late '80s-'90s:
##   ranch      single storey, 54-70 ft wide: a public wing (foyer, living,
##              kitchen, dining, family) and a private wing down a hallway
##              (bedrooms, hall bath, laundry, office, master suite + bath).
##   colonial   two storeys, 34-44 ft wide: two-storey foyer with a straight
##              stair, living / dining / office / kitchen / family / powder room
##              downstairs, bedrooms, hall bath and master suite upstairs.
## And three more (_plan_bungalow, _plan_split, _plan_farmhouse), for over half the houses:
##   bungalow   single storey, narrow and deep, 1920s: a porch across the front, the door
##              straight into the living room, living / dining / kitchen in a line down one
##              side, bedrooms and the bath off a little hall down the other.
##   split      single storey, wide: the living room and kitchen in the middle, front to
##              back, the master suite off one side, the other bedrooms off the other.
##   farmhouse  two storeys, narrow and deep, a side hall: the stair up one wall, the living
##              room, dining room and a big kitchen behind one another, a landing upstairs.
## Some may have an attached two-car garage (door into the house), mirrored
## left/right. Room sizes, which rooms exist, where every door and window goes,
## materials and every piece of furniture come from the layout seed, so a seed
## rebuilds the same house (tests and bug reports) and 0 rolls a new one.
##
## The plan is a set of rectangles that tile the footprint; walls are made
## wherever two rooms meet (or a room meets the outside), with the openings the
## plan's connections ask for, so every room is reachable from the front door.
## Furniture is placed against walls / in the middle, keeping clear of door swings
## and windows, and a piece that would cut a room off from one of its doors is
## not placed (checked on a walkability grid).

const FLOOR_T := 0.3                     ## Joists + subfloor between storeys.
const FH := CEILING + FLOOR_T            ## Floor to floor, 9 ft.
const STEPS := 14
const TREAD := 10.0 * IN
const RISE := FH / STEPS                 ## ~7.7 in.
const STAIR_W := 36.0 * IN
const RUN := STEPS * TREAD               ## Horizontal length of the flight.

## Map registry entry.
const MAP_ID := "suburban_house"

var style := "ranch"
## This house's plan: "block" (a ranch or a colonial), "bungalow", "split" or "farmhouse"
## (own dice, each house on the street its own).
var plan_type := "block"
var want_plan := ""              ## Tests: this plan for the mission house instead of a roll.
var stories := 1
var porch_d := 0.0               ## A front porch this deep across the front (0: none).
var fx0 := 0.0
var fx1 := 0.0
var fz0 := 0.0
var fz1 := 0.0
var garage := {}
var stair := {}
var front_door_pos := Vector3.ZERO
var summary := ""
## The houses either side (furnished, enterable, no occupants): saved house state, see _save_house().
var neighbours: Array = []
## Tests: bake the navmesh over the neighbours too (the AI only needs the mission house).
var bake_neighbours := false
## Neighbour room name -> free floor spot (like `rooms`, for tests).
var neighbour_rooms := {}
var _is_main := true
var _house_rects: Array = []    ## Footprints (+eaves) of every house, to keep trees off the roofs.

var _mirror := false
var _ext_open: Array = []                ## Exterior openings: {room, side, c, w, kind, ...}
var _paint: Array = []
var _plain_paint: Material
var _siding: StandardMaterial3D
var _trim_col := Color.WHITE
var _counts := {}
## One-storey additions that change the house's outline: {rect (Rect2), axis (the
## ridge: "z" for one out the front or back, "x" for one off the end), attach (its
## side against the house), room, where ("front", "rear", "side")}.
var annexes: Array = []


func _register_spot(r: Dictionary, best: Vector3) -> void:
	if _is_main:
		rooms[r.name] = best
	else:
		neighbour_rooms["%s (%.0f)" % [r.name, fx0]] = best


func build() -> void:
	if batch_cell == 5.0:
		batch_cell = 8.0
	storey_h = FH
	_rng.seed = layout_seed
	clear_text = "HOUSE CLEAR"
	if textures == null:
		textures = TexturePool.new(MAP_ID)
	_environment()
	# The mission house, then a real (furnished, enterable) house on each side.
	_is_main = true
	await _step(0.02, "Building the house")
	await _build_house(0.0, 0.0, 0.02, 0.3)
	var main := _save_house()
	var lo := _x_lo()
	var hi := _x_hi()
	_house_rects.append(Rect2(lo - 0.6, fz0 - 0.6, hi - lo + 1.2, fz1 + porch_d - fz0 + 1.2))
	for a: Dictionary in annexes:
		_house_rects.append((a.rect as Rect2).grow(0.6))
	_is_main = false
	neighbours.clear()
	for side in [-1.0, 1.0]:
		_reset_house()
		var base := 0.32 if side < 0.0 else 0.54
		await _step(base, "Building the house next door")
		await _build_house(side, lo if side < 0 else hi, base, 0.22)
		var nlo := _x_lo()
		var nhi := _x_hi()
		_house_rects.append(Rect2(nlo - 0.6, fz0 - 0.6, nhi - nlo + 1.2, fz1 + porch_d - fz0 + 1.2))
		for a: Dictionary in annexes:
			_house_rects.append((a.rect as Rect2).grow(0.6))
		neighbours.append(_save_house())
	_load_house(main)
	_is_main = true
	await _step(0.77, "Street and yards")
	_street()
	for h: Dictionary in [main] + neighbours:
		_load_house(h)
		_yard()
	_load_house(main)
	floor_y = 0.0
	var ax0 := _x_lo() - 4.0
	var ax1 := _x_hi() + 4.0
	var az0 := _z_lo()
	if bake_neighbours:
		for h: Dictionary in neighbours:
			_load_house(h)
			ax0 = minf(ax0, _x_lo() - 4.0)
			ax1 = maxf(ax1, _x_hi() + 4.0)
			az0 = minf(az0, _z_lo())
		_load_house(main)
	nav_aabb = AABB(Vector3(ax0, -1.0, az0 - 4.0), Vector3(ax1 - ax0, 2.0 * FH + 2.0, 15.0 - az0 + 4.0))
	player_start = Vector3(front_door_pos.x, 0.05, 15.0)
	player_yaw = 0.0
	look_target = Vector3((fx0 + fx1) / 2.0, 1.2, (fz0 + fz1) / 2.0)
	var beds := 0
	for r: Dictionary in plan:
		if r.kind in ["bedroom", "master"] and r.group != "master_b":
			beds += 1
	var add := ""
	if not annexes.is_empty():
		add = {front = ", a wing out the front", rear = ", an addition out the back", side = ", a wing off the end"}[annexes[0].where]
	summary = "%s, %d bed%s%s%s" % [{ranch = "Ranch", colonial = "Two-storey colonial", bungalow = "Bungalow", split = "Split-bedroom ranch", farmhouse = "Two-storey farmhouse"}[style], beds, "s" if beds != 1 else "", ", attached garage" if not garage.is_empty() else "", add]
	label3d("SUBURBAN HOUSE  #%d\n%s" % [layout_seed, summary], Vector3(front_door_pos.x, 2.4, 12.4), 40)


## One whole house: plan, walls, stairs, furniture. side = 0 for the mission house
## (planned round x = 0); -1 / +1 for a neighbour, shifted to sit `GAP` past `edge`.
func _build_house(side := 0.0, edge := 0.0, base := 0.0, span := 0.0) -> void:
	_f = HouseExtras.new(self, _rng)
	if _kit == null:
		_kit = HouseKit.new(self)
	_look = HouseFurniture.new(_kit, _f, hash([layout_seed, side]), side == 0.0)
	_materials()
	plan_type = roll_plan(side)
	keep_standing = plan_type != "block"
	var flip := _rng.randf() < 0.5
	match plan_type:
		"bungalow": _plan_bungalow()
		"split": _plan_split()
		"farmhouse": _plan_farmhouse()
		_:
			if flip:
				_plan_ranch()
			else:
				_plan_colonial()
	_plan_annex()
	if side != 0.0:
		var lo := _x_lo()
		var hi := _x_hi()
		var gap := _rng.randf_range(GAP_MIN, GAP_MAX)
		_shift_house((edge - gap - hi) if side < 0.0 else (edge + gap - lo))
	_resolve_connections()
	_windows()
	await _step(base + span * 0.15, "Walls and roof")
	_build_structure()
	_build_stair()
	await _step(base + span * 0.5, "Furnishing")
	_furnish_all()


const GAP_MIN := 10.0       ## Side yards between houses (wall to wall), m.
const GAP_MAX := 13.0
const HOUSE_KEYS := ["plan", "fx0", "fx1", "fz0", "fz1", "garage", "stair", "front_door_pos", "style", "stories", "_mirror", "_conns", "_ext_open", "_counts", "_paint", "_plain_paint", "_siding", "annexes", "plan_type", "porch_d"]


func _all_rooms() -> Array:
	var out: Array = plan.duplicate()
	for h: Dictionary in neighbours:
		out.append_array(h.get("plan", []))
	return out


func _save_house() -> Dictionary:
	var d := {}
	for k: String in HOUSE_KEYS:
		d[k] = get(k)
	d.shingles = _mats.get("shingles")
	return d


func _load_house(d: Dictionary) -> void:
	for k: String in HOUSE_KEYS:
		set(k, d[k])
	_mats["shingles"] = d.shingles
	_mats["siding"] = d._siding


func _reset_house() -> void:
	plan = []
	_conns = []
	_ext_open = []
	garage = {}
	stair = {}
	front_door_pos = Vector3.ZERO
	_counts = {}
	_paint = []
	annexes = []
	porch_d = 0.0


## Slide a freshly planned house along the street by dx (before its openings are resolved).
func _shift_house(dx: float) -> void:
	fx0 += dx
	fx1 += dx
	for r: Dictionary in plan:
		r.x0 += dx
		r.x1 += dx
	if not garage.is_empty():
		garage.x0 += dx
		garage.x1 += dx
	if not stair.is_empty():
		stair.x0 += dx
		stair.x1 += dx
	if front_door_pos != Vector3.ZERO:      # a ranch's front door isn't placed until _windows()
		front_door_pos.x += dx
	for o: Dictionary in _ext_open:
		if o.side in ["zmin", "zmax"]:
			o.c += dx
	for a: Dictionary in annexes:
		a.rect = Rect2(a.rect.position + Vector2(dx, 0.0), a.rect.size)
	for cn: Dictionary in _conns:
		if not is_nan(cn.at):
			cn.at += dx          # only set on openings in walls that run along x


# ================================================================== plan


func _ux(u: float) -> float:
	return fx1 - u if _mirror else fx0 + u


## A room from plan coordinates (u along the width from the garage end, z world).
func _room(name: String, kind: String, fl: int, u0: float, u1: float, z0: float, z1: float, group := "") -> Dictionary:
	var a := _ux(u0)
	var b := _ux(u1)
	var r := {name = name, kind = kind, floor = fl, x0 = minf(a, b), x1 = maxf(a, b), z0 = z0, z1 = z1, group = group, openings = [], spots = [], items = []}
	plan.append(r)
	return r


func _name(kind: String) -> String:
	var n: int = _counts.get(kind, 0) + 1
	_counts[kind] = n
	if kind == "bedroom":
		return "bedroom%d" % (n + 1)      # the master is bedroom 1
	return kind if n == 1 else "%s%d" % [kind, n]


func _door_to(a: Dictionary, b: Dictionary) -> void:
	var bath: bool = a.kind in ["bath", "master_bath", "powder"] or b.kind in ["bath", "master_bath", "powder"]
	_connect(a, b, "door", 0.71 if bath else 0.76, {label = "bathroom door" if bath else "door", is_open = _rng.randf() < 0.35})


## Split `length` into pieces for `kinds` with [min, max] widths each, randomised.
func _split(length: float, kinds: Array, ranges: Dictionary) -> Array:
	var lo := 0.0
	var hi := 0.0
	for k: String in kinds:
		lo += ranges[k][0]
		hi += ranges[k][1]
	if length < lo - EPS or length > hi + EPS:
		return []
	var w: Array = []
	var t := clampf((length - lo) / maxf(hi - lo, 0.001), 0.0, 1.0)
	for k: String in kinds:
		w.append(lerpf(ranges[k][0], ranges[k][1], clampf(t + _rng.randf_range(-0.15, 0.15), 0.0, 1.0)))
	# Scale the slack back to the exact length, staying inside the ranges.
	for _i in 8:
		var s := 0.0
		for x: float in w:
			s += x
		var err := length - s
		if absf(err) < 0.001:
			break
		var room := 0.0
		for i in w.size():
			room += (ranges[kinds[i]][1] - w[i]) if err > 0 else (w[i] - ranges[kinds[i]][0])
		if room < 0.001:
			break
		for i in w.size():
			var r: float = (ranges[kinds[i]][1] - w[i]) if err > 0 else (w[i] - ranges[kinds[i]][0])
			w[i] += err * r / room
	return w


const PRIVATE := {
	bedroom = [2.7, 4.8], bath = [1.7, 2.7], laundry = [1.6, 2.4], office = [2.4, 3.6],
}


## Rooms for a run of a private row: returns [[kind, width], ...] or [] if nothing fits.
func _private_run(length: float, want: Array) -> Array:
	for _t in 60:
		var kinds: Array = want.duplicate()
		_shuffle(kinds)
		var w := _split(length, kinds, PRIVATE)
		if not w.is_empty():
			var out: Array = []
			for i in kinds.size():
				out.append([kinds[i], w[i]])
			return out
	return []


## Fill two private rows (and an optional third run) with bedrooms + one bath (+ maybe laundry / office).
## runs: [[u0, u1, z0, z1, floor, hall_room], ...]. Returns false if no mix fits.
func _fill_private(runs: Array, fl_extra: Array) -> bool:
	for _attempt in 200:
		var pools: Array = []
		var baths := 0
		var beds := 0
		var ok := true
		for run: Array in runs:
			var L: float = run[1] - run[0]
			if L < 1.6:
				pools.append([])
				continue
			var n := clampi(int(round(L / _rng.randf_range(3.0, 4.4))), 1, 3)
			var kinds: Array = []
			for i in n:
				kinds.append("bedroom")
			pools.append(kinds)
		# One hall bath somewhere, extras where they fit.
		var ri := _rng.randi() % pools.size()
		if pools[ri].is_empty():
			continue
		pools[ri][_rng.randi() % pools[ri].size()] = "bath"
		for extra: String in fl_extra:
			var rj := _rng.randi() % pools.size()
			if pools[rj].size() >= 2 and _rng.randf() < 0.8:
				var idx: int = _rng.randi() % pools[rj].size()
				if pools[rj][idx] == "bedroom":
					pools[rj][idx] = extra
		var fits: Array = []
		for i in runs.size():
			if pools[i].is_empty():
				fits.append([])
				continue
			var f := _private_run(runs[i][1] - runs[i][0], pools[i])
			if f.is_empty():
				ok = false
				break
			fits.append(f)
		if not ok:
			continue
		for f: Array in fits:
			for p: Array in f:
				if p[0] == "bath":
					baths += 1
				if p[0] == "bedroom":
					beds += 1
		if baths != 1 or beds < 1:
			continue
		for i in runs.size():
			var run: Array = runs[i]
			var u: float = run[0]
			for p: Array in fits[i]:
				var r := _room(_name(p[0]), p[0], run[4], u, u + p[1], run[2], run[3])
				_door_to(run[5], r)
				u += p[1]
		return true
	return false


## Master suite at one end of a row: bedroom (L-shaped: two rects, no wall between) + bath + walk-in.
func _master_suite(u0: float, u1: float, z0: float, z1: float, fl: int, hall: Dictionary, hall_side_is_z1: bool) -> void:
	var depth := z1 - z0
	var bw := _rng.randf_range(1.8, 2.3)          # bath width along the row
	var bd := clampf(_rng.randf_range(2.1, 2.5), 1.8, depth - 1.3)   # bath depth from the outside wall
	var bath_at_u0 := _rng.randf() < 0.5
	var bu0 := u0 if bath_at_u0 else u1 - bw
	var bu1 := bu0 + bw
	# Outside side of the row is the one away from the hall.
	var bz0 := z0 if hall_side_is_z1 else z1 - bd
	var bz1 := bz0 + bd
	var a := _room("master", "master", fl, u0 + bw if bath_at_u0 else u0, u1 if bath_at_u0 else u1 - bw, z0, z1, "master")
	var bz_in0 := bz1 if hall_side_is_z1 else z0
	var bz_in1 := z1 if hall_side_is_z1 else bz0
	var b := _room("master_closet", "master_closet", fl, bu0, bu1, bz_in0, bz_in1, "master")
	var mb := _room("master_bath", "master_bath", fl, bu0, bu1, bz0, bz1)
	_door_to(hall, a)
	_door_to(b if _rng.randf() < 0.6 else a, mb)


func _garage_plan(gw: float, gd: float) -> void:
	var a := _ux(-gw)
	var b := _ux(0.0)
	garage = {x0 = minf(a, b), x1 = maxf(a, b), z0 = fz1 - gd, z1 = fz1}


func _plan_ranch() -> void:
	style = "ranch"
	stories = 1
	var W := _rng.randf_range(16.5, 21.0)
	var D := _rng.randf_range(9.2, 10.6)
	_mirror = _rng.randf() < 0.5
	fz1 = _rng.randf_range(3.8, 5.6)
	fz0 = fz1 - D
	fx0 = -W * _rng.randf_range(0.4, 0.55)
	fx1 = fx0 + W
	var dh := _rng.randf_range(1.1, 1.3)
	var df := _rng.randf_range(3.6, 4.4)
	var zb := fz0 + (D - df - dh)        # top of the back row
	var zh := zb + dh                    # front edge of the hall
	var wp := W * _rng.randf_range(0.44, 0.52)
	# Public wing: the front rooms run the full depth down to the back row.
	var fw := _rng.randf_range(1.8, 2.3)
	var arrangements := [
		[["kitchen", "foyer", "living"], ["dining", "family"]],
		[["living", "foyer", "dining"], ["kitchen", "family"]],
		[["dining", "foyer", "living"], ["kitchen", "family"]],
		[["living", "foyer"], ["kitchen", "dining"]],
	]
	var arr: Array = arrangements[_rng.randi() % arrangements.size()]
	var front: Array = []
	var others: int = arr[0].size() - 1
	var rest := wp - fw
	var widths: Array = []
	if others == 2:
		var t := _rng.randf_range(0.42, 0.58)
		widths = [rest * t, fw, rest * (1.0 - t)] if arr[0][1] == "foyer" else [rest * t, rest * (1.0 - t), fw]
	else:
		widths = [rest, fw]
	var u := 0.0
	for i in arr[0].size():
		var k: String = arr[0][i]
		front.append(_room(_name(k), k, 0, u, u + widths[i], zb, fz1))
		u += widths[i]
	var back: Array = []
	var t2 := _rng.randf_range(0.4, 0.6)
	back.append(_room(_name(arr[1][0]), arr[1][0], 0, 0.0, wp * t2, fz0, zb))
	back.append(_room(_name(arr[1][1]), arr[1][1], 0, wp * t2, wp, fz0, zb))
	for i in front.size() - 1:
		_connect(front[i], front[i + 1], "open", _rng.randf_range(1.0, 1.6) if "foyer" in [front[i].kind, front[i + 1].kind] else _rng.randf_range(1.4, 2.2))
	if _rng.randf() < 0.6:
		_connect(back[0], back[1], "open", _rng.randf_range(1.4, 2.4))
	for b: Dictionary in back:
		var best: Dictionary = {}
		var best_o := 0.0
		for f: Dictionary in front:
			var o := minf(f.x1, b.x1) - maxf(f.x0, b.x0)
			if f.kind != "foyer" and o > best_o:
				best_o = o
				best = f
		if best_o > 1.3:
			_connect(best, b, "open", minf(best_o - 0.4, _rng.randf_range(1.2, 2.4)))
		else:
			_connect(b, back[0] if b == back[1] else back[1], "open", 1.4)
	# Private wing down the hall.
	var hall := _room("hall", "hall", 0, wp, W, zb, zh)
	_connect(front[front.size() - 1], hall, "open", dh - 0.15 if front[front.size() - 1].kind == "foyer" else minf(dh - 0.15, 1.0))
	var lp := W - wp
	var mw := _rng.randf_range(4.8, 5.6)
	var master_back := _rng.randf() < 0.7
	var runs: Array
	if master_back:
		_master_suite(W - mw, W, fz0, zb, 0, hall, true)
		runs = [[wp, W - mw, fz0, zb, 0, hall], [wp, W, zh, fz1, 0, hall]]
	else:
		_master_suite(W - mw, W, zh, fz1, 0, hall, false)
		runs = [[wp, W, fz0, zb, 0, hall], [wp, W - mw, zh, fz1, 0, hall]]
	if not _fill_private(runs, ["laundry", "office"]):
		push_warning("suburban house: private wing didn't fit, using a plain split")
		for run: Array in runs:
			var r := _room(_name("bedroom"), "bedroom", 0, run[0], run[1], run[2], run[3])
			_door_to(hall, r)
	if _rng.randf() < 0.85:
		_garage_plan(_rng.randf_range(6.4, 7.2), minf(_rng.randf_range(6.4, 7.2), D - 0.5))
		var gfront: Dictionary = front[0]
		_ext_door_from_garage(gfront)


func _plan_colonial() -> void:
	style = "colonial"
	stories = 2
	var W := _rng.randf_range(10.6, 13.4)
	var D := _rng.randf_range(9.6, 10.8)
	_mirror = _rng.randf() < 0.5
	fz1 = _rng.randf_range(3.8, 5.6)
	fz0 = fz1 - D
	fx0 = -W * _rng.randf_range(0.4, 0.6)
	fx1 = fx0 + W
	var dh := _rng.randf_range(1.2, 1.4)
	var df := _rng.randf_range(RUN + 1.15, RUN + 1.45)    # a landing in front of the first step
	var zb := fz0 + (D - df - dh)
	var zh := zb + dh
	var fw := _rng.randf_range(2.4, 2.8)
	var left := 0.0
	if _rng.randf() > 0.25 and W - fw - 6.0 > 0.0:
		left = _rng.randf_range(3.0, W - fw - 3.0)
	var stair_low_u := _rng.randf() < 0.5     # stair lane against the foyer's low-u wall
	# ---- ground floor
	var hall := _room("hall", "hall", 0, 0.0, W, zb, zh)
	var foyer := _room("foyer", "foyer", 0, left, left + fw, zh, fz1)
	var segs: Array = []
	if left > 0.0:
		segs.append([0.0, left])
	segs.append([left + fw, W])
	var pub: Array = ["living", "dining", "office"]
	_shuffle(pub)
	pub.erase("living")
	pub.insert(0 if _rng.randf() < 0.6 else 1, "living")
	var pi := 0
	for s: Array in segs:
		var L: float = s[1] - s[0]
		if L > 6.4 and segs.size() == 1:
			var t := _rng.randf_range(0.45, 0.58)
			for part in [[s[0], s[0] + L * t], [s[0] + L * t, s[1]]]:
				var k: String = pub[pi]
				pi += 1
				var r := _room(_name(k), k, 0, part[0], part[1], zh, fz1)
				if k == "office":
					_connect(hall, r, "door", 0.81, {label = "door"})
				else:
					_connect(hall, r, "open", minf(part[1] - part[0] - 0.5, _rng.randf_range(1.2, 1.8)))
		else:
			var k: String = pub[pi]
			pi += 1
			var r := _room(_name(k), k, 0, s[0], s[1], zh, fz1)
			if k == "office":
				_connect(hall, r, "door", 0.81, {label = "door"})
			else:
				_connect(hall, r, "open", minf(L - 0.5, _rng.randf_range(1.2, 1.8)))
			var low_side: bool = s[1] <= left + EPS
			if k != "office" and low_side != stair_low_u and _rng.randf() < 0.6:
				_connect(foyer, r, "open", _rng.randf_range(1.0, 1.4))
	# Back row: kitchen + family (+ powder room / laundry).
	var kinds: Array = ["kitchen", "family"]
	if _rng.randf() < 0.5:
		kinds.reverse()
	var small: Array = ["powder"]
	if _rng.randf() < 0.55:
		small.append("laundry")
	var small_w := 0.0
	var small_ws: Array = []
	for k: String in small:
		var w := _rng.randf_range(1.5, 1.9) if k == "powder" else _rng.randf_range(1.7, 2.1)
		small_ws.append(w)
		small_w += w
	var big := W - small_w
	var t3 := _rng.randf_range(0.45, 0.58)
	var at_start := _rng.randf() < 0.5
	var u := 0.0
	var back: Array = []
	if at_start:
		for i in small.size():
			var r := _room(_name(small[i]), small[i], 0, u, u + small_ws[i], fz0, zb)
			_door_to(hall, r)
			u += small_ws[i]
	for k: String in kinds:
		var w := big * (t3 if k == kinds[0] else 1.0 - t3)
		var r := _room(_name(k), k, 0, u, u + w, fz0, zb)
		_connect(hall, r, "open", minf(w - 0.6, _rng.randf_range(1.4, 2.2)))
		back.append(r)
		u += w
	_connect(back[0], back[1], "open", _rng.randf_range(1.6, 2.6))
	if not at_start:
		for i in small.size():
			var r := _room(_name(small[i]), small[i], 0, u, u + small_ws[i], fz0, zb)
			_door_to(hall, r)
			u += small_ws[i]
	# Stair: in the foyer's stair lane, rising toward the hall.
	var lane_u0 := left if stair_low_u else left + fw - STAIR_W
	var a := _ux(lane_u0)
	var b := _ux(lane_u0 + STAIR_W)
	stair = {x0 = minf(a, b), x1 = maxf(a, b), z_top = zh, z_base = zh + RUN, foyer = foyer}
	var walk_u0 := left + STAIR_W if stair_low_u else left
	var walk_c := _ux(walk_u0 + (fw - STAIR_W) / 2.0)
	_connect(foyer, hall, "open", fw - STAIR_W - 0.25, {}, walk_c)
	front_door_pos = Vector3(walk_c, 0, fz1)
	_ext_open.append({room = foyer, side = "zmax", c = walk_c, w = 0.97, kind = "door", door = _front_door()})
	# ---- upper floor
	var uhall := _room("upstairs hall", "hall", 1, 0.0, W, zb, zh)
	var void_r := _room("open to below", "void", 1, left, left + fw, zh, fz1)
	_connect(void_r, uhall, "open", STAIR_W + 0.25, {edge = true}, (stair.x0 + stair.x1) / 2.0)
	var mw := _rng.randf_range(4.8, 5.6)
	var master_end_hi := _rng.randf() < 0.5
	var runs: Array = []
	if master_end_hi:
		_master_suite(W - mw, W, fz0, zb, 1, uhall, true)
		runs.append([0.0, W - mw, fz0, zb, 1, uhall])
	else:
		_master_suite(0.0, mw, fz0, zb, 1, uhall, true)
		runs.append([mw, W, fz0, zb, 1, uhall])
	if left > 0.0:
		runs.append([0.0, left, zh, fz1, 1, uhall])
	runs.append([left + fw, W, zh, fz1, 1, uhall])
	if not _fill_private(runs, [] if "laundry" in small else ["laundry"]):
		push_warning("suburban house: upstairs didn't fit, using a plain split")
		for run: Array in runs:
			var r := _room(_name("bedroom"), "bedroom", 1, run[0], run[1], run[2], run[3])
			_door_to(uhall, r)
	if _rng.randf() < 0.8:
		_garage_plan(_rng.randf_range(6.4, 7.2), clampf(_rng.randf_range(6.4, 7.2), df + dh + 0.3, D - 0.4))
		_ext_door_from_garage(hall)


# ================================================================== three more plans

const HOUSE_PLANS := {block = 43, bungalow = 19, split = 19, farmhouse = 19}


func roll_plan(side := 0.0) -> String:
	if want_plan != "" and side == 0.0:
		return want_plan
	var pr := RandomNumberGenerator.new()
	pr.seed = hash([layout_seed, side, "house plan"])
	var total := 0
	for k: String in HOUSE_PLANS:
		total += int(HOUSE_PLANS[k])
	var roll := pr.randi() % total
	for k: String in HOUSE_PLANS:
		roll -= int(HOUSE_PLANS[k])
		if roll < 0:
			return k
	return "block"


## An opening between `hall` and whichever of `rooms` shares the most wall with it.
func _open_to_best(hall: Dictionary, rooms_: Array, w: float) -> void:
	var best: Dictionary = {}
	var most := 0.0
	for r: Dictionary in rooms_:
		var e := _shared(hall, r)
		if not e.is_empty() and e.hi - e.lo > most:
			most = e.hi - e.lo
			best = r
	if most > 0.9:
		_connect(hall, best, "open", minf(w, most - 0.3))
	else:
		push_warning("suburban house: %s has nowhere to open to" % hall.name)


## Front door straight into a room (no foyer).
func _door_in(r: Dictionary, x: float) -> void:
	front_door_pos = Vector3(x, 0, fz1)
	_ext_open.append({room = r, side = "zmax", c = x, w = 0.97, kind = "door", door = _front_door()})


func _plan_bungalow() -> void:
	style = "bungalow"
	stories = 1
	_mirror = _rng.randf() < 0.5
	var wp := _rng.randf_range(4.3, 5.0)              # the living side
	var hw := _rng.randf_range(1.15, 1.3)
	var W := wp + hw + _rng.randf_range(3.3, 3.8)
	fz1 = _rng.randf_range(3.4, 4.8)
	fx0 = -W * _rng.randf_range(0.4, 0.6)
	fx1 = fx0 + W
	porch_d = _rng.randf_range(2.0, 2.5)
	# The bedroom side, front to back: a bedroom, the hall with the bath and a small bedroom off it, the big bedroom.
	var zf := fz1 - _rng.randf_range(3.3, 3.9)
	var bath_d := _rng.randf_range(1.9, 2.3)
	var bed_d := _rng.randf_range(3.2, 3.6)
	var zm := zf - bath_d - bed_d
	fz0 = zm - _rng.randf_range(3.4, 3.9)
	var D := fz1 - fz0
	var liv := D * _rng.randf_range(0.36, 0.4)
	var din := D * _rng.randf_range(0.26, 0.3)
	var zl := fz1 - liv
	var zd := zl - din
	var zk := fz0
	if zd - fz0 > 4.4 and _rng.randf() < 0.6:
		zk = fz0 + 1.7                                # a back porch turned laundry
	var living := _room(_name("living"), "living", 0, 0.0, wp, zl, fz1)
	var dining := _room(_name("dining"), "dining", 0, 0.0, wp, zd, zl)
	var kitchen := _room(_name("kitchen"), "kitchen", 0, 0.0, wp, zk, zd)
	# (The way through keeps to the hall's side, so the table has the other half of the room.)
	var w1 := _rng.randf_range(1.4, 2.0)
	var w2 := _rng.randf_range(1.0, 1.5)
	_connect(living, dining, "open", w1, {}, _ux(wp - 0.3 - w1 / 2.0))
	_connect(dining, kitchen, "open", w2, {}, _ux(wp - 0.3 - w2 / 2.0))
	var hall := _room("hall", "hall", 0, wp, wp + hw, zm, zf)
	_open_to_best(hall, [living, dining, kitchen], 1.0)
	_door_to(hall, _room(_name("bedroom"), "bedroom", 0, wp, W, zf, fz1))
	var bath_first := _rng.randf() < 0.5
	var z1 := zf - (bath_d if bath_first else bed_d)
	for k: String in (["bath", "bedroom"] if bath_first else ["bedroom", "bath"]):
		var top := zf if (k == "bath") == bath_first else z1
		var low := z1 if (k == "bath") == bath_first else zm
		_door_to(hall, _room(_name(k), k, 0, wp + hw, W, low, top))
	_door_to(hall, _room("master", "master", 0, wp, W, fz0, zm))
	if zk > fz0:
		var ld := _room(_name("laundry"), "laundry", 0, 0.0, wp, fz0, zk)
		_door_to(kitchen, ld)
		_ext_open.append({room = ld, side = "zmin", c = (ld.x0 + ld.x1) / 2.0 + _rng.randf_range(-1.0, 1.0), w = 0.86, kind = "door",
			door = {ballistic = "solid_door", color = Color(0.95, 0.94, 0.9), thickness = 0.045, label = "back door"}})
	_door_in(living, _ux(_rng.randf_range(wp * 0.55, wp - 0.9)))


func _plan_split() -> void:
	style = "split"
	stories = 1
	_mirror = _rng.randf() < 0.5
	var wl := _rng.randf_range(4.8, 5.5)              # the master suite's side
	var wc := _rng.randf_range(7.8, 9.3)              # the middle
	var wr := _rng.randf_range(4.3, 4.9)              # the other bedrooms'
	var hw := _rng.randf_range(1.15, 1.3)
	var W := wl + wc + wr
	var D := _rng.randf_range(10.2, 11.4)
	fz1 = _rng.randf_range(3.8, 5.4)
	fz0 = fz1 - D
	fx0 = -W * _rng.randf_range(0.42, 0.56)
	fx1 = fx0 + W
	# The middle: a small room, the foyer and the dining room across the front; the living
	# room and the kitchen behind them, open to each other, the kitchen behind the dining room.
	var df := _rng.randf_range(3.6, 4.2)
	var zb := fz1 - df
	var fw := _rng.randf_range(1.9, 2.3)
	var sw := _rng.randf_range(1.8, 2.3)
	var kw := wc * _rng.randf_range(0.38, 0.46)
	var flip := _rng.randf() < 0.5                    # the small room on the far side
	var U := func(a: float) -> float: return wl + (wc - a if flip else a)
	var mid := func(k: String, a: float, b: float, z0: float, z1: float) -> Dictionary:
		return _room(_name(k), k, 0, minf(U.call(a), U.call(b)), maxf(U.call(a), U.call(b)), z0, z1)
	var small: Dictionary = mid.call("laundry", 0.0, sw, zb, fz1)
	var foyer: Dictionary = mid.call("foyer", sw, sw + fw, zb, fz1)
	var dining: Dictionary = mid.call("dining", sw + fw, wc, zb, fz1)
	var living: Dictionary = mid.call("living", 0.0, wc - kw, fz0, zb)
	var kitchen: Dictionary = mid.call("kitchen", wc - kw, wc, fz0, zb)
	_connect(foyer, living, "open", minf(fw - 0.4, 1.8))
	_connect(foyer, dining, "open", _rng.randf_range(1.2, 1.9))
	_connect(dining, kitchen, "open", _rng.randf_range(1.2, 2.0))
	_connect(living, kitchen, "open", _rng.randf_range(2.2, 3.4))
	_door_to(living, small)
	# The master suite: the bedroom at the back, the closet and the bath, an office in front.
	var dm := _rng.randf_range(4.2, 4.7)
	var lm := _rng.randf_range(2.2, 2.6)
	var cw := _rng.randf_range(1.5, 1.8)
	var z1 := fz0 + dm
	var z2 := z1 + lm
	var master := _room("master", "master", 0, 0.0, wl, fz0, z1, "master")
	_room("master_closet", "master_closet", 0, 0.0, cw, z1, z2, "master")
	var mb := _room("master_bath", "master_bath", 0, cw, wl - hw, z1, z2)
	var hl := _room("hall", "hall", 0, wl - hw, wl, z1, z2)
	var office := _room(_name("office"), "office", 0, 0.0, wl, z2, fz1)
	_door_to(hl, master)
	_door_to(master, mb)
	_door_to(hl, office)
	_open_to_best(hl, [living, kitchen, small, dining], 1.05)
	# The other side: a bedroom front and back, the bath between them off its own little hall.
	var k := D / 9.5
	var zr1 := fz0 + 3.9 * k
	var zr2 := zr1 + 2.2 * k
	var hr := _room("bedroom hall", "hall", 0, wl + wc, wl + wc + hw, zr1, zr2)
	_door_to(hr, _room(_name("bedroom"), "bedroom", 0, wl + wc, W, fz0, zr1))
	_door_to(hr, _room(_name("bath"), "bath", 0, wl + wc + hw, W, zr1, zr2))
	_door_to(hr, _room(_name("bedroom"), "bedroom", 0, wl + wc, W, zr2, fz1))
	_open_to_best(hr, [living, kitchen, small, dining], 1.05)
	if _rng.randf() < 0.8:
		_garage_plan(_rng.randf_range(6.4, 7.2), _rng.randf_range(6.4, 7.2))
		_ext_door_from_garage(office)


func _plan_farmhouse() -> void:
	style = "farmhouse"
	stories = 2
	_mirror = _rng.randf() < 0.5
	var fw := _rng.randf_range(2.5, 2.8)              # the stair hall's side
	var W := fw + _rng.randf_range(5.5, 6.4)
	var df := _rng.randf_range(RUN + 1.2, RUN + 1.45)
	fz1 = _rng.randf_range(3.2, 4.6)
	fx0 = -W * _rng.randf_range(0.4, 0.6)
	fx1 = fx0 + W
	porch_d = _rng.randf_range(1.9, 2.3)
	var zh := fz1 - df
	# ---- upstairs decides how deep it is: the big bedroom over the living room, one in the
	# middle, one at the back, all three off the landing, the bath at the landing's end.
	var zmid := zh - 1.2
	var zub := zmid - _rng.randf_range(3.0, 3.4)
	fz0 = zub - _rng.randf_range(3.2, 3.6)
	var zbath := zub - 1.15
	# ---- ground floor
	var foyer := _room("foyer", "foyer", 0, 0.0, fw, zh, fz1)
	var zhl := zh - _rng.randf_range(1.4, 1.7)
	var zpw := zhl - _rng.randf_range(1.6, 1.9)
	var hall := _room("hall", "hall", 0, 0.0, fw, zhl, zh)
	var zl := fz1 - _rng.randf_range(4.7, 5.4)
	var living := _room(_name("living"), "living", 0, fw, W, zl, fz1)
	var dining := _room(_name("dining"), "dining", 0, fw, W, zpw, zl)
	var kitchen := _room(_name("kitchen"), "kitchen", 0, 0.0, W, fz0, zpw)
	var through := _rng.randf() < 0.5
	var pw := fw - 1.2 if through else fw
	var powder := _room(_name("powder"), "powder", 0, 0.0, pw, zpw, zhl)
	if through:
		# A way through to the kitchen beside it.
		var back := _room("back hall", "hall", 0, pw, fw, zpw, zhl)
		_connect(hall, back, "open", 0.95)
		_connect(back, kitchen, "open", 0.95)
		_door_to(hall, powder)
	else:
		_door_to(hall, powder)
	_connect(foyer, living, "open", _rng.randf_range(1.0, 1.3))
	_connect(living, dining, "open", _rng.randf_range(1.6, 2.4))
	_connect(dining, kitchen, "open", _rng.randf_range(1.2, 2.0))
	var e := _shared(hall, dining)
	if not e.is_empty() and e.hi - e.lo > 1.2:
		_connect(hall, dining, "open", minf(1.05, e.hi - e.lo - 0.3))
	else:
		_open_to_best(hall, [living, dining], 1.0)
	# The stair up the outside wall, or the wall by the living room.
	var outside := _rng.randf() < 0.6
	var lane := 0.0 if outside else fw - STAIR_W
	var a := _ux(lane)
	var b := _ux(lane + STAIR_W)
	stair = {x0 = minf(a, b), x1 = maxf(a, b), z_top = zh, z_base = zh + RUN, foyer = foyer}
	var walk_c := _ux((STAIR_W if outside else 0.0) + (fw - STAIR_W) / 2.0)
	_connect(foyer, hall, "open", fw - STAIR_W - 0.25, {}, walk_c)
	if not outside:
		# (The stair's against the living room's wall: that opening goes past its foot.)
		for cn: Dictionary in _conns:
			if (cn.a == foyer and cn.b == living) or (cn.a == living and cn.b == foyer):
				cn.w = minf(cn.w, fz1 - stair.z_base - 0.2)
				cn.past = [stair.z_base, fz1]
	_door_in(foyer, walk_c)
	# ---- upstairs
	var landing := _room("upstairs hall", "hall", 1, 0.0, fw, zbath, zh)
	var void_r := _room("open to below", "void", 1, 0.0, fw, zh, fz1)
	_connect(void_r, landing, "open", STAIR_W + 0.25, {edge = true}, (stair.x0 + stair.x1) / 2.0)
	var bw := _rng.randf_range(2.05, 2.3)
	var zc := zmid + _rng.randf_range(2.3, 2.6)
	var master := _room("master", "master", 1, fw, W - bw, zmid, fz1, "master")
	var mb := _room("master_bath", "master_bath", 1, W - bw, W, zmid, zc)
	_room("master_closet", "master_closet", 1, W - bw, W, zc, fz1, "master")
	_door_to(landing, master)
	_door_to(master, mb)
	_door_to(landing, _room(_name("bedroom"), "bedroom", 1, fw, W, zub, zmid))
	_door_to(landing, _room(_name("bedroom"), "bedroom", 1, fw, W, fz0, zub))
	_door_to(landing, _room(_name("bath"), "bath", 1, 0.0, fw, fz0, zbath))
	if _rng.randf() < 0.45:
		_garage_plan(_rng.randf_range(6.4, 7.2), clampf(_rng.randf_range(6.4, 7.2), fz1 - zhl + 0.3, fz1 - fz0 - 0.4))
		_ext_door_from_garage(hall)


## The roof of a narrow, deep house: the ridge runs front to back, a gable over the front.
func _front_gable(base: float, pitch: float) -> void:
	var ov := 0.45
	var p := deg_to_rad(pitch)
	var half := (fx1 - fx0) / 2.0
	var depth := half + ov
	var rise := tan(p) * half
	var len := depth / cos(p)
	var cx := (fx0 + fx1) / 2.0
	for sd in [-1.0, 1.0]:
		var b := box(Vector3(len, 0.12, fz1 - fz0 + 2.0 * ov), Vector3(cx + sd * depth / 2.0, base + rise / 2.0, (fz0 + fz1) / 2.0), _mats["shingles"], "exterior_sheathing")
		b.rotation_degrees.z = -sd * pitch
	var lift := tan(p) * ov / 2.0 - 0.06 / cos(p) - 0.01
	var poly := PackedVector2Array([Vector2(-half, -0.07), Vector2(half, -0.07), Vector2(half, lift), Vector2(0.0, rise + lift), Vector2(-half, lift)])
	for z: float in [fz0, fz1]:
		_gable_end(poly, Vector3(cx, floor_y + base, z), 0.15, _siding)
		(get_child(get_child_count() - 1) as Node3D).rotation_degrees.y = 90.0
	# A louvred vent up in the front gable.
	box(Vector3(0.6, 0.7, 0.04), Vector3(cx, base + rise * 0.45, fz1 + 0.1), flat("trim", Color(0.95, 0.94, 0.9), 0.5), "wood", 0.0, false)


## The porch: a low deck the width of the house, posts, a rail either side of the steps, a
## shallow roof off the front wall.
func _porch() -> void:
	if porch_d <= 0.0:
		return
	floor_y = 0.0
	var white := flat("trim", Color(0.95, 0.94, 0.9), 0.5)
	var boards := textured("porch_boards", img_boards(Color(0.5, 0.52, 0.53), Color(0.34, 0.35, 0.36), 8, true), 0.9)
	var x0 := fx0 - 0.05
	var x1 := fx1 + 0.05
	var z0 := fz1 + EXT_WALL / 2.0
	var z1 := fz1 + porch_d
	var cx := (x0 + x1) / 2.0
	box(Vector3(x1 - x0, 0.05, z1 - z0), Vector3(cx, 0.045, (z0 + z1) / 2.0), boards, "wood", 0.0, false)
	# Its roof: down from the wall just under the upstairs windows (or the eaves) to a beam on the posts.
	var hi := CEILING + 0.32 if stories == 2 else CEILING - 0.02
	var lo := hi - 0.36
	var run := porch_d + 0.35
	var ang := atan2(hi - lo, run)
	var b := box(Vector3(x1 - x0 + 0.5, 0.09, run / cos(ang)), Vector3(cx, (hi + lo) / 2.0, fz1 + run / 2.0 + 0.04), _mats["shingles"], "exterior_sheathing")
	b.rotation.x = ang
	box(Vector3(x1 - x0 + 0.1, 0.16, 0.12), Vector3(cx, lo - 0.1, z1 - 0.12), white, "wood", 0.0, false)
	var n := maxi(3, int((x1 - x0) / 2.6) + 1)
	var door_x := front_door_pos.x
	var xs: Array = []
	for i in n:
		var x := x0 + 0.12 + (x1 - x0 - 0.24) * i / (n - 1)
		if absf(x - door_x) < 0.85:
			x = door_x + (0.85 if x >= door_x else -0.85)       # clear of the way in
		xs.append(x)
		box(Vector3(0.13, lo - 0.16, 0.13), Vector3(x, (lo - 0.16) / 2.0, z1 - 0.12), white, "wood")
	for i in range(1, n):
		var a: float = xs[i - 1]
		var c: float = xs[i]
		if door_x > a - 0.1 and door_x < c + 0.1:
			continue
		box(Vector3(c - a - 0.13, 0.06, 0.07), Vector3((a + c) / 2.0, 0.86, z1 - 0.12), white, "wood")
		_solid_body(Vector3(c - a - 0.13, 0.84, 0.04), Vector3((a + c) / 2.0, 0.43, z1 - 0.12), "wood")
		var m := int((c - a) / 0.16)
		for j in m:
			box(Vector3(0.03, 0.8, 0.03), Vector3(a + (c - a) * (j + 0.5) / m, 0.44, z1 - 0.12), white, "wood", 0.0, false)


func _front_door() -> Dictionary:
	var cols := [Color(0.12, 0.28, 0.2), Color(0.45, 0.08, 0.1), Color(0.1, 0.15, 0.3), Color(0.95, 0.94, 0.9), Color(0.35, 0.22, 0.12)]
	return {ballistic = "solid_door", color = cols[_rng.randi() % cols.size()], thickness = 0.045, label = "front door"}


## Door from the garage into `r` (on the house wall the garage is built against).
func _ext_door_from_garage(r: Dictionary) -> void:
	var side := "xmax" if _mirror else "xmin"
	var lo := maxf(r.z0, garage.z0) + 0.6
	var hi: float = r.z1 - 0.6
	if hi <= lo and r.kind != "hall":
		return
	_ext_open.append({room = r, side = side, c = _rng.randf_range(lo, hi) if r.kind != "hall" else (r.z0 + r.z1) / 2.0, w = 0.86, kind = "door",
		door = {ballistic = "solid_door", color = Color(0.95, 0.94, 0.9), thickness = 0.045, label = "garage door"}, garage = true})


# ================================================================== openings


func _on_boundary(r: Dictionary, side: String) -> bool:
	return not _free_spans(r, side).is_empty()


## The stretches of a room's side that are outside wall (no other room on the same
## floor against them): the whole side, unless an addition or a neighbour shares part.
func _free_spans(r: Dictionary, side: String) -> Array:
	var span := _side_span(r, side)
	var cut: Array = []
	for q: Dictionary in plan:
		if q == r or q.floor != r.floor:
			continue
		var e := _shared(r, q)
		if not e.is_empty() and e.side_a == side:
			cut.append(Vector2(e.lo, e.hi))
	cut.sort_custom(func(a, b): return a.x < b.x)
	var out: Array = []
	var cur: float = span.x
	for c: Vector2 in cut:
		if c.x > cur + 0.05:
			out.append(Vector2(cur, c.x))
		cur = maxf(cur, c.y)
	if span.y > cur + 0.05:
		out.append(Vector2(cur, span.y))
	return out


## Does another room's outside wall carry on along the same line past `p` (toward `dir`)?
func _continues(r: Dictionary, side: String, line: float, p: float, dir: float) -> bool:
	for q: Dictionary in plan:
		if q == r or q.floor != r.floor:
			continue
		var ql: float = {xmin = q.x0, xmax = q.x1, zmin = q.z0, zmax = q.z1}[side]
		if absf(ql - line) > EPS:
			continue
		for sp: Vector2 in _free_spans(q, side):
			if p + dir * 0.05 > sp.x and p + dir * 0.05 < sp.y:
				return true
	return false


## [side, span] for every stretch of outside wall a room has.
func _side_spans(r: Dictionary) -> Array:
	var out: Array = []
	for side: String in ["xmin", "xmax", "zmin", "zmax"]:
		for sp: Vector2 in _free_spans(r, side):
			out.append([side, sp])
	return out


func _line_of(r: Dictionary, side: String) -> float:
	return {xmin = r.x0, xmax = r.x1, zmin = r.z0, zmax = r.z1}[side]


## The house's extents along the street and at the back, with the garage and additions.
func _x_lo() -> float:
	var v := minf(fx0, garage.get("x0", fx0))
	for a: Dictionary in annexes:
		v = minf(v, a.rect.position.x)
	return v


func _x_hi() -> float:
	var v := maxf(fx1, garage.get("x1", fx1))
	for a: Dictionary in annexes:
		v = maxf(v, a.rect.end.x)
	return v


func _z_lo() -> float:
	var v := fz0
	for a: Dictionary in annexes:
		v = minf(v, a.rect.position.y)
	return v


## Now and then (own dice) a one-storey addition that changes the outline: a ranch's
## front room pushed out toward the street (an L), a family room built on out the back,
## or a colonial's den or family room off the end away from the garage.
func _plan_annex() -> void:
	annexes = []
	if style not in ["ranch", "colonial"]:
		return                       # (the others have outlines of their own)
	var ar := RandomNumberGenerator.new()
	ar.seed = hash([layout_seed, style, snappedf(fx0, 0.01), snappedf(fz0, 0.01), "annex"])
	if ar.randf() < 0.4:
		return
	var where: String = (["front", "front", "rear"] if style == "ranch" else ["rear", "side", "side"])[ar.randi() % 3]
	var pub := ["living", "dining", "kitchen", "family", "office"]
	var hosts: Array = []
	var far_side := "xmin" if _mirror else "xmax"       # away from the garage
	for r: Dictionary in plan:
		if r.floor != 0 or r.kind not in pub:
			continue
		match where:
			"front":
				if absf(r.z1 - fz1) < EPS and r.x1 - r.x0 >= 3.2:
					hosts.append(r)
			"rear":
				if absf(r.z0 - fz0) < EPS and r.x1 - r.x0 >= 3.2:
					hosts.append(r)
			"side":
				if absf(_line_of(r, far_side) - (fx0 if far_side == "xmin" else fx1)) < EPS and r.z1 - r.z0 >= 3.2:
					hosts.append(r)
	if hosts.is_empty():
		return
	var h: Dictionary = hosts[ar.randi() % hosts.size()]
	var rc: Rect2
	var attach: String
	if where in ["front", "rear"]:
		var w: float = minf(h.x1 - h.x0, ar.randf_range(3.2, 5.2))
		var x0: float = ar.randf_range(h.x0, h.x1 - w)
		var d := ar.randf_range(3.0, 4.0) if where == "front" else ar.randf_range(3.4, 4.6)
		rc = Rect2(x0, fz1, w, d) if where == "front" else Rect2(x0, fz0 - d, w, d)
		attach = "zmin" if where == "front" else "zmax"
	else:
		var dz: float = minf(h.z1 - h.z0, ar.randf_range(3.4, 5.0))
		var z0: float = ar.randf_range(h.z0, h.z1 - dz)
		var wx := ar.randf_range(3.4, 4.6)
		rc = Rect2(fx1, z0, wx, dz) if far_side == "xmax" else Rect2(fx0 - wx, z0, wx, dz)
		attach = "xmin" if far_side == "xmax" else "xmax"
	var kind := "family" if h.kind != "family" else "office"
	var r := {name = _name(kind), kind = kind, floor = 0, x0 = rc.position.x, x1 = rc.end.x, z0 = rc.position.y, z1 = rc.end.y, group = "", openings = [], spots = [], items = [], annex = where}
	plan.append(r)
	var along: float = (rc.size.x if where in ["front", "rear"] else rc.size.y)
	if kind == "office":
		_connect(h, r, "door", 0.81, {label = "door"})
	else:
		_connect(h, r, "open", minf(along - 0.6, ar.randf_range(1.8, 2.6)))
	annexes.append({rect = rc, axis = "z" if where in ["front", "rear"] else "x", attach = attach, room = r, where = where})


## Windows in every outside wall, plus the sliding door to the back yard.
func _windows() -> void:
	# Back door: a slider from the kitchen / family / dining room.
	if true:
		var cands: Array = []
		for r: Dictionary in plan:
			if r.floor == 0 and r.kind in ["kitchen", "family", "dining"]:
				for sp: Vector2 in _free_spans(r, "zmin"):
					if sp.y - sp.x > 2.6:
						cands.append([r, sp])
		if not cands.is_empty():
			var pick: Array = cands[_rng.randi() % cands.size()]
			var r: Dictionary = pick[0]
			var sp: Vector2 = pick[1]
			var c := _rng.randf_range(sp.x + 1.2, sp.y - 1.2)
			_ext_open.append({room = r, side = "zmin", c = c, w = 1.8, kind = "window", sill = 0.0, head = DOOR_H, slider = true, line = r.z0})
	if front_door_pos == Vector3.ZERO:
		for r: Dictionary in plan:
			if r.kind == "foyer":
				var c := _rng.randf_range(r.x0 + 0.65, r.x1 - 0.65)
				front_door_pos = Vector3(c, 0, fz1)
				_ext_open.append({room = r, side = "zmax", c = c, w = 0.97, kind = "door", door = _front_door()})
	for r: Dictionary in plan:
		for pair: Array in _side_spans(r):
			var side: String = pair[0]
			var span: Vector2 = pair[1]
			var lo := span.x + 0.35
			var hi := span.y - 0.35
			var taken: Array = []
			for o: Dictionary in _ext_open:
				if o.room == r and o.side == side:
					taken.append(Vector2(o.c - o.w / 2.0 - 0.3, o.c + o.w / 2.0 + 0.3))
			# The garage wall has no windows where the garage is.
			if not garage.is_empty() and r.floor == 0 and side == ("xmax" if _mirror else "xmin"):
				hi = minf(hi, garage.z0 - 0.35)
			var L := hi - lo
			if L < 0.8:
				continue
			var kind: String = r.kind
			var n := 1
			var w := 1.0
			var sill := 36.0 * IN
			var head := 82.0 * IN
			match kind:
				"bath", "powder", "master_bath", "laundry":
					w = 0.7
					sill = 1.4
				"hall", "master_closet":
					if _rng.randf() < 0.5:
						continue
					w = 0.6
				"kitchen":
					w = 1.4
					sill = 42.0 * IN
				"living", "family":
					if side == "zmax" and L > 3.0:
						w = _rng.randf_range(2.0, 2.6)
						sill = 0.55
					else:
						n = clampi(int(L / 2.6), 1, 2)
				"void":
					w = 1.0
					sill = 0.6
				"foyer":
					w = 0.35       # sidelight
					sill = 0.3
				_:
					n = clampi(int(L / 2.8), 1, 2)
					w = _rng.randf_range(0.9, 1.2)
			if kind == "garage":
				continue
			for i in n:
				var c := lo + L * (i + 0.5) / n
				var ww := minf(w, L / n - 0.2)
				var clash := false
				for t: Vector2 in taken:
					if c + ww / 2.0 > t.x and c - ww / 2.0 < t.y:
						clash = true
				if clash and kind == "foyer":
					# sidelight goes beside the door instead
					for o: Dictionary in _ext_open:
						if o.room == r and o.side == side and o.kind == "door":
							c = o.c + (o.w / 2.0 + 0.3) * (1.0 if o.c - r.x0 < r.x1 - o.c else -1.0)
							clash = c - ww / 2.0 < span.x + 0.15 or c + ww / 2.0 > span.y - 0.15
				if clash or ww < 0.3:
					continue
				_ext_open.append({room = r, side = side, c = c, w = ww, kind = "window", sill = sill, head = head, line = _line_of(r, side)})
	for o: Dictionary in _ext_open:
		o.room.openings.append({side = o.side, c = o.c, w = o.w, kind = o.kind, sill = o.get("sill", 0.0)})


# ================================================================== structure

func _materials() -> void:
	# Built-in procedural finishes, plus any uploaded textures (TexturePool) in the same pools.
	var paints := [Color(0.88, 0.85, 0.78), Color(0.9, 0.88, 0.84), Color(0.85, 0.82, 0.72), Color(0.82, 0.86, 0.84), Color(0.9, 0.84, 0.8), Color(0.83, 0.84, 0.9)]
	var builtin_paint: Array = []
	for i in paints.size():
		builtin_paint.append(textured("paint_%d" % i, img_noise(paints[i], 0.015, 16, 2 + i), 1.0, 0.9))
	_paint = textures.pool("walls", builtin_paint)
	_plain_paint = builtin_paint[0]
	var sidings := [Color(0.84, 0.82, 0.72), Color(0.92, 0.92, 0.9), Color(0.62, 0.68, 0.74), Color(0.85, 0.8, 0.55), Color(0.62, 0.68, 0.56), Color(0.75, 0.7, 0.62)]
	var builtin_siding: Array = []
	for sc: Color in sidings:
		builtin_siding.append(textured("siding_%s" % sc.to_html(), img_boards(sc, sc.darkened(0.25), 8), 0.8, 0.7))
	_siding = textures.pick("exterior/siding", builtin_siding, _rng)
	_mats["siding"] = _siding
	var builtin_roof: Array = []
	for shingle: Color in [Color(0.3, 0.28, 0.27), Color(0.25, 0.22, 0.2), Color(0.35, 0.32, 0.28), Color(0.2, 0.22, 0.25)]:
		builtin_roof.append(textured("shingles_%s" % shingle.to_html(), img_boards(shingle, shingle.darkened(0.4), 10, false, 64, 0.06), 1.0, 1.0))
	_mats["shingles"] = textures.pick("roofs", builtin_roof, _rng)
	ceiling_material = textures.pick("ceilings", [textured("popcorn", img_noise(Color(0.9, 0.89, 0.86), 0.05, 32, 4), 0.5, 1.0)], _rng)


func _room_paint(r: Dictionary) -> Material:
	return _paint[absi(hash(r.name + str(layout_seed))) % _paint.size()]


func _ext_layers(r: Dictionary) -> Array:
	return [[0.016, "drywall", _room_paint(r)], [EXT_WALL - 0.016, "exterior_sheathing", _siding]]


func _int_layers(r: Dictionary) -> Array:
	return [[INT_WALL, "drywall_partition", _room_paint(r)]]


func _build_structure() -> void:
	var carpet_cols := [Color(0.72, 0.66, 0.56), Color(0.6, 0.47, 0.5), Color(0.3, 0.48, 0.48), Color(0.34, 0.4, 0.56), Color(0.55, 0.55, 0.5), Color(0.45, 0.5, 0.4)]
	var carpets: Array = []
	for c: Color in carpet_cols:
		carpets.append(textured("carpet_%s" % c.to_html(), img_noise(c, 0.04, 32, 11), 0.4, 1.0))
	carpets = textures.pool("floors/carpet", carpets)
	var vinyl: Material = textures.pick("floors/vinyl", [textured("vinyl", img_checker(Color(0.86, 0.82, 0.7), Color(0.75, 0.68, 0.55)), 0.6, 0.5)], _rng)
	var tile: Material = textures.pick("floors/tile", [textured("tile", img_checker(Color(0.93, 0.93, 0.9), Color(0.88, 0.88, 0.86), 32, 4), 0.6, 0.3)], _rng)
	var oak: Material = textures.pick("floors/wood", [textured("oak_floor", img_boards(Color(0.62, 0.45, 0.26), Color(0.45, 0.3, 0.17), 8, true), 0.9, 0.5)], _rng)
	var concrete: Material = textures.pick("ground/concrete", [textured("concrete", img_noise(Color(0.68, 0.67, 0.64), 0.04, 32, 8), 1.2, 0.95)], _rng)
	var subfloor := flat("floor_band", Color(0.8, 0.78, 0.72), 0.9)
	var house_carpet: Material = carpets[_rng.randi() % carpets.size()]
	# Slab under everything (the lawn underneath is what you stand on at ground level).
	box(Vector3(fx1 - fx0, 0.02, fz1 - fz0), Vector3((fx0 + fx1) / 2.0, 0.0, (fz0 + fz1) / 2.0), concrete, "concrete", 0.0, false)
	for fl in stories:
		floor_y = fl * FH
		var here: Array = plan.filter(func(r): return r.floor == fl)
		for r: Dictionary in here:
			if r.kind == "void":
				room(r.x0, r.z0, r.x1, r.z1, null, true, 0.9)
				continue
			var fm: Material = house_carpet
			match r.kind:
				"kitchen", "laundry", "dining": fm = vinyl if r.kind != "dining" or _rng.randf() < 0.5 else oak
				"bath", "master_bath", "powder": fm = tile
				"foyer": fm = oak if _rng.randf() < 0.6 else tile
				"bedroom": fm = carpets[_rng.randi() % carpets.size()]
			var ceil: bool = not (r.kind == "foyer" and stories == 2)
			room(r.x0, r.z0, r.x1, r.z1, fm, ceil, 0.0 if r.group == "master" and r.kind == "master_closet" else (0.6 if r.kind in ["hall", "master_closet", "powder", "laundry"] else 0.9))
			if fl == 1:
				# The floor under it (joists + subfloor), which is the ceiling of the room below.
				box(Vector3(r.x1 - r.x0, FLOOR_T, r.z1 - r.z0), Vector3((r.x0 + r.x1) / 2.0, -FLOOR_T / 2.0, (r.z0 + r.z1) / 2.0), subfloor, "wood")
		# Walls between rooms.
		for i in here.size():
			for j in range(i + 1, here.size()):
				var a: Dictionary = here[i]
				var b: Dictionary = here[j]
				var s := _shared(a, b)
				if s.is_empty():
					continue
				if a.group != "" and a.group == b.group:
					a.openings.append({side = s.side_a, c = (s.lo + s.hi) / 2.0, w = s.hi - s.lo, kind = "group"})
					b.openings.append({side = s.side_b, c = (s.lo + s.hi) / 2.0, w = s.hi - s.lo, kind = "group"})
					continue
				var ops: Array = []
				for cn: Dictionary in _conns:
					if cn.has("c") and ((cn.a == a and cn.b == b) or (cn.a == b and cn.b == a)):
						ops.append({c = cn.c, w = cn.w, kind = cn.kind, door = cn.door})
				var kinds := [a.kind, b.kind]
				if "void" in kinds and "hall" in kinds:
					_railing(s, ops)
					continue
				_wall_along(s.axis, s.c, s.lo, s.hi, _int_layers(a), 1.0, ops)
		# Outside walls: every stretch of a room's side with nothing against it. Where a
		# run ends at a corner (not carried on by the next room's), walls along x run out
		# over the corner and walls along z stop short of it, so corners close, in or out.
		for r: Dictionary in here:
			for pair: Array in _side_spans(r):
				var side: String = pair[0]
				var span: Vector2 = pair[1]
				var lo := span.x
				var hi := span.y
				var t := EXT_WALL / 2.0
				var line := _line_of(r, side)
				var zwall: bool = side in ["zmin", "zmax"]
				if not _continues(r, side, line, lo, -1.0):
					lo += -t if zwall else t
				if not _continues(r, side, line, hi, 1.0):
					hi += t if zwall else -t
				var ops: Array = []
				for o: Dictionary in _ext_open:
					if o.room == r and o.side == side and o.c > span.x and o.c < span.y:
						ops.append(o)
				var inside := 1.0 if side in ["xmin", "zmin"] else -1.0
				# Up to the floor above where there is one; an addition is one storey.
				var h := FH if (stories == 2 and fl == 0 and not r.has("annex")) else CEILING
				_wall_along("z" if zwall else "x", line, lo, hi, _ext_layers(r), inside, ops, h)
	floor_y = 0.0
	# Ceiling slab and roof over the top storey.
	var top := (stories - 1) * FH + CEILING
	box(Vector3(fx1 - fx0, 0.05, fz1 - fz0), Vector3((fx0 + fx1) / 2.0, top + 0.045, (fz0 + fz1) / 2.0), _plain_paint, "drywall")
	var pitch := _rng.randf_range(22.0, 32.0)
	if style in ["bungalow", "farmhouse"]:
		_front_gable(top + 0.07, pitch + (8.0 if style == "farmhouse" else 0.0))
	else:
		gable_roof(fx0, fz0, fx1, fz1, top + 0.07, pitch, _mats["shingles"])
	_porch()
	for a: Dictionary in annexes:
		var rc: Rect2 = a.rect
		box(Vector3(rc.size.x, 0.02, rc.size.y), Vector3(rc.get_center().x, 0.0, rc.get_center().y), concrete, "concrete", 0.0, false)
		box(Vector3(rc.size.x, 0.05, rc.size.y), Vector3(rc.get_center().x, CEILING + 0.045, rc.get_center().y), _plain_paint, "drywall")
		_annex_roof(a)
	_shutters()
	if not garage.is_empty():
		_build_garage()


## An addition's own gable roof, its ridge running out from the house: one gable end at
## the far end; the near end runs in under the house's roof (a ranch) or up to its wall.
func _annex_roof(a: Dictionary) -> void:
	var rc: Rect2 = a.rect
	var p := deg_to_rad(_rng.randf_range(24.0, 32.0))
	var base := CEILING + 0.07
	var ov := 0.4
	var into := 1.4 if stories == 1 else 0.0
	var m: Material = _mats["shingles"]
	var siding: Material = _mats["siding"] if _mats.has("siding") else flat("siding_flat", Color(0.85, 0.83, 0.75))
	var along_z: bool = a.axis == "z"
	var span: float = rc.size.x if along_z else rc.size.y          # across the ridge
	var half := span / 2.0
	var depth := half + ov
	var rise := tan(p) * half
	var slope_len := depth / cos(p)
	# Along the ridge: from inside the house (or its wall) to the far end plus the overhang.
	var lo: float = (rc.position.y if along_z else rc.position.x)
	var hi: float = (rc.end.y if along_z else rc.end.x)
	var far_hi: bool = a.attach in ["zmin", "xmin"]           # the house is at the low end
	if far_hi:
		lo -= into
		hi += ov
	else:
		lo -= ov
		hi += into
	var c := rc.get_center()
	for sd in [-1.0, 1.0]:
		if along_z:
			var b := box(Vector3(slope_len, 0.12, hi - lo), Vector3(c.x + sd * depth / 2.0, base + rise / 2.0, (lo + hi) / 2.0), m, "exterior_sheathing")
			b.rotation_degrees.z = -sd * rad_to_deg(p)
		else:
			var b := box(Vector3(hi - lo, 0.12, slope_len), Vector3((lo + hi) / 2.0, base + rise / 2.0, c.y + sd * depth / 2.0), m, "exterior_sheathing")
			b.rotation_degrees.x = sd * rad_to_deg(p)
	var lift := tan(p) * ov / 2.0 - 0.06 / cos(p) - 0.01
	var poly := PackedVector2Array([Vector2(-half, -0.07), Vector2(half, -0.07), Vector2(half, lift), Vector2(0.0, rise + lift), Vector2(-half, lift)])
	var end_at: float = (rc.end.y if along_z else rc.end.x) if far_hi else (rc.position.y if along_z else rc.position.x)
	if along_z:
		_gable_end(poly, Vector3(c.x, floor_y + base, end_at), 0.15, siding)
		(get_child(get_child_count() - 1) as Node3D).rotation_degrees.y = 90.0      # its triangle across x
	else:
		_gable_end(poly, Vector3(end_at, floor_y + base, c.y), 0.15, siding)


func _shutters() -> void:
	var cols := [Color(0.1, 0.12, 0.11), Color(0.15, 0.2, 0.32), Color(0.32, 0.1, 0.1), Color(0.2, 0.3, 0.22)]
	var c: Color = cols[_rng.randi() % cols.size()]
	var shutter := textured("shutter_%s" % c.to_html(), img_boards(c, c.darkened(0.6), 12), 0.4)
	for o: Dictionary in _ext_open:
		if o.side != "zmax" or o.kind != "window" or o.w < 0.8 or o.room.kind == "foyer":
			continue
		var y: float = o.room.floor * FH + (o.sill + o.head) / 2.0
		for side in [-1.0, 1.0]:
			box(Vector3(0.38, o.head - o.sill, 0.03), Vector3(o.c + side * (o.w / 2.0 + 0.24), y, o.get("line", fz1) + EXT_WALL / 2.0 + 0.02), shutter, "wood", 0.0, false)
	var porch := OmniLight3D.new()
	porch.position = Vector3(front_door_pos.x + 0.65, 2.0, fz1 + 0.3)
	porch.light_color = Color(1, 0.85, 0.6)
	porch.light_energy = 0.6
	porch.omni_range = 4.0
	add_child(porch)


func _build_garage() -> void:
	floor_y = 0.0
	var g := garage
	var paint: Material = _plain_paint
	var ext := [[0.016, "drywall", paint], [EXT_WALL - 0.016, "exterior_sheathing", _siding]]
	var t := EXT_WALL / 2.0
	var outer_x: float = g.x0 if not _mirror else g.x1
	var house_x: float = g.x1 if not _mirror else g.x0
	var sgn := -1.0 if not _mirror else 1.0       # from the house toward the outer wall
	# Front (with the overhead door) and back walls, stopping at the house's outside face.
	var a := minf(outer_x - sgn * t, house_x + sgn * t)
	var b := maxf(outer_x - sgn * t, house_x + sgn * t)
	var door_w := minf(16.0 * FT, (b - a) - 0.8)
	var dc := (a + b) / 2.0
	_wall_along("z", g.z1, a, b, ext, -1.0, [{c = dc, w = door_w, kind = "open", head = 7.0 * FT}])
	_wall_along("z", g.z0, a, b, ext, 1.0, [])
	_wall_along("x", outer_x, g.z0 + t, g.z1 - t, ext, -sgn, [{c = (g.z0 + g.z1) / 2.0, w = 0.86, kind = "window"}] if _rng.randf() < 0.6 else [])
	var gdoor := textured("garage_door", img_boards(Color(0.93, 0.93, 0.9), Color(0.7, 0.7, 0.68), 4), 0.55, 0.5)
	var gd := box(Vector3(door_w, 7.0 * FT, 0.05), Vector3(dc, 7.0 * FT / 2.0, g.z1), gdoor, "appliance")
	gd.set_meta("garage_door", true)      # shut: the way in is the side door
	box(Vector3(g.x1 - g.x0, 0.05, g.z1 - g.z0), Vector3((g.x0 + g.x1) / 2.0, CEILING + 0.045, (g.z0 + g.z1) / 2.0), paint, "drywall")
	# The overhang stops at the house wall (on a two-storey house it would poke into the upstairs).
	var ov := 0.3
	var t2 := EXT_WALL / 2.0
	if _mirror:
		gable_roof(g.x0 + ov + t2, g.z0, g.x1, g.z1, CEILING + 0.07, 22.0, _mats["shingles"], ov)
	else:
		gable_roof(g.x0, g.z0, g.x1 - ov - t2, g.z1, CEILING + 0.07, 22.0, _mats["shingles"], ov)
	room(g.x0, g.z0, g.x1, g.z1, flat("garage_floor", Color(0.55, 0.55, 0.53)), false, 0.7)
	var gr := {name = "garage", kind = "garage", floor = 0, x0 = g.x0, z0 = g.z0, x1 = g.x1, z1 = g.z1, group = "", openings = [], spots = [], items = []}
	for o: Dictionary in _ext_open:
		if o.get("garage", false):
			gr.openings.append({side = "xmin" if _mirror else "xmax", c = o.c, w = o.w, kind = "door"})
	gr.openings.append({side = "zmax", c = dc, w = door_w, kind = "shut"})
	plan.append(gr)


## The flight from the foyer up to the hall: solid treads (collision) under an
## invisible ramp along the nosings, so feet and the AI's navmesh both see a slope.
func _build_stair() -> void:
	if stair.is_empty():
		return
	floor_y = 0.0
	var x0: float = stair.x0
	var x1: float = stair.x1
	var zt: float = stair.z_top
	var zb: float = stair.z_base
	var tread := textured("stair_carpet", img_noise(Color(0.62, 0.56, 0.48), 0.04, 32, 21), 0.4, 1.0)
	var riser := flat("trim", Color(0.95, 0.94, 0.9), 0.5)
	var w := x1 - x0
	var cx := (x0 + x1) / 2.0
	for i in STEPS:
		var top := (i + 1) * RISE
		var zf := zb - i * TREAD            # front edge (nosing) of this tread
		# One block per step, side by side (stacked overlapping blocks flickered on the stair's side).
		box(Vector3(w, top, TREAD), Vector3(cx, top / 2.0, zf - TREAD / 2.0), tread, "wood")
		box(Vector3(w - 0.004, RISE - 0.02, 0.01), Vector3(cx, top - RISE / 2.0, zf + 0.006), riser, "wood", 0.0, false)
	# Ramp through the nosings, 1 cm proud.
	var z_lo := zb + TREAD
	var z_hi := zt + TREAD
	var L := Vector2(z_lo - z_hi, FH).length()
	var ang := atan2(FH, z_lo - z_hi)
	var thick := 0.04
	var mid := Vector3(cx, FH / 2.0 + 0.01, (z_lo + z_hi) / 2.0) - Vector3(0, cos(ang), sin(ang)) * (thick / 2.0) * Vector3(0, 1, 1)
	var ramp := StaticBody3D.new()
	ramp.set_meta("material", "wood")
	ramp.position = mid
	ramp.rotation.x = ang        # rises toward -Z
	var sh := BoxShape3D.new()
	sh.size = Vector3(w, thick, L)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	ramp.add_child(cs)
	add_child(ramp)
	# Handrail on the open side.
	var foyer: Dictionary = stair.foyer
	var open_x := x1 if absf(x0 - foyer.x0) < EPS else x0
	# Starts at the newel on the second tread, so the foot of the stair stays open on both sides.
	# Ends a tread short of the top so it doesn't hang over the landing.
	var skip := 0.75
	var skip_top := 0.45
	var rail := StaticBody3D.new()
	rail.set_meta("material", "wood")
	rail.position = Vector3(open_x, FH / 2.0 + 0.5, (z_lo + z_hi) / 2.0) + Vector3(0, sin(ang), -cos(ang)) * ((skip - skip_top) / 2.0)
	rail.rotation.x = ang
	L -= skip + skip_top
	var rs := BoxShape3D.new()
	rs.size = Vector3(0.05, 0.9, L)
	var rcs := CollisionShape3D.new()
	rcs.shape = rs
	rail.add_child(rcs)
	add_child(rail)
	var rm := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.07, 0.07, L)
	rm.mesh = bm
	rm.material_override = _f.wood
	rm.position = Vector3(0, 0.42, 0)
	rail.add_child(rm)
	for i in range(2, STEPS):
		var zf := zb - i * TREAD - TREAD / 2.0
		var y0 := (i + 1) * RISE
		box(Vector3(0.03, 0.88, 0.03), Vector3(open_x, y0 + 0.44, zf), riser, "wood", 0.0, false)
	box(Vector3(0.1, 1.05, 0.1), Vector3(open_x, 2 * RISE + 0.52, zb - 1.5 * TREAD), _f.wood, "wood", 0.0, false)     # newel post
	foyer.items.append(Rect2(x0, zt, w, zb - zt + 0.05))
	foyer.keepout = [Rect2(x0 - 0.1, zb, w + 0.2, 0.9)]


# ================================================================== furniture


func _ext_sides(r: Dictionary) -> Array:
	return ["xmin", "xmax", "zmin", "zmax"].filter(func(s): return _on_boundary(r, s) and not (r.floor == 0 and not garage.is_empty() and s == ("xmax" if _mirror else "xmin") and r.z0 < garage.z1 and r.z1 > garage.z0))


## The furniture's modelled looks (one kit for all three houses, a look for each).
var _kit: HouseKit
var _look: HouseFurniture


func _dress(r: Dictionary, n: Node3D, fn: String, args: Array) -> void:
	_look.dress(r, n, fn, args)


func batch_fixtures(cell := 12.0) -> int:
	if _kit:
		_kit.batch()
	return super.batch_fixtures(cell)


## What a room is used for, past its kind: a spare bedroom that's a home gym, a
## family room that's a game room, a garage workshop... (RoomUses; r.use, for tests).
const USES := {
	bedroom = {kid = 30, teen = 20, adult = 25, shared = 10},
	spare = {bedroom = 25, nursery = 10, guest = 15, gym = 12, craft = 10, music = 10, library = 8, junk = 10},
	family = {family = 50, game_room = 20, home_theater = 15, playroom = 15},
	office = {office = 55, gaming = 25, library = 20},
	garage = {garage = 45, workshop = 25, gym = 15, band = 10, hoard = 5},
}


func _pick_use(table: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0
	for k: String in table:
		total += int(table[k])
	var roll := rng.randi() % total
	for k: String in table:
		roll -= int(table[k])
		if roll < 0:
			return k
	return table.keys()[0]


func _assign_uses() -> void:
	# Its own dice, so the plan and the other rooms don't shift with it.
	var ur := RandomNumberGenerator.new()
	ur.seed = hash([layout_seed, fx0, "uses"])
	var beds: Array = plan.filter(func(r): return r.kind == "bedroom")
	beds.sort_custom(func(a, b): return (a.x1 - a.x0) * (a.z1 - a.z0) < (b.x1 - b.x0) * (b.z1 - b.z0))
	for i in beds.size():
		var r: Dictionary = beds[i]
		r.use = _pick_use(USES.spare if (i == 0 and beds.size() >= 2) else USES.bedroom, ur)
		if r.use == "bedroom":
			r.use = _pick_use(USES.bedroom, ur)
	for r: Dictionary in plan:
		if r.has("use"):
			continue
		var inner := _inner(r)
		var short := minf(inner.size.x, inner.size.y)
		match r.kind:
			"family":
				r.use = _pick_use(USES.family, ur)
				if r.use == "game_room" and short < 3.7:
					r.use = "family"
			"office":
				r.use = _pick_use(USES.office, ur)
			"garage":
				r.use = _pick_use(USES.garage, ur)
			_:
				r.use = r.kind


func _furnish_all() -> void:
	_assign_uses()
	for r: Dictionary in plan:
		if r.kind == "void":
			continue
		_grid_setup(r)
		floor_y = r.floor * FH
		match r.kind:
			"living": _living(r)
			"family":
				match r.use:
					"game_room": _game_room(r)
					"home_theater": _home_theater(r)
					"playroom": _playroom(r)
					_: _family(r)
			"kitchen": _kitchen(r)
			"dining": _dining(r)
			"bedroom":
				match r.use:
					"nursery": _nursery(r)
					"guest": _guest(r)
					"gym": _gym(r)
					"craft": _craft(r)
					"music": _music(r)
					"library": _library(r)
					"junk": _junk(r)
					"teen": _teen(r)
					"shared": _bunk_room(r)
					_: _bedroom(r, r.use == "kid")
			"master": _master(r)
			"master_closet": _walk_in(r)
			"bath", "master_bath", "powder": _bath(r)
			"laundry": _laundry(r)
			"office":
				match r.use:
					"gaming": _gaming_den(r)
					"library": _library(r)
					_: _office(r)
			"foyer": _foyer(r)
			"hall": _hall(r)
			"garage": _garage_stuff(r)
		_spots(r)
	floor_y = 0.0


func _living(r: Dictionary) -> void:
	var sofa := _place(r, "sofa", _rng.randf_range(1.9, 2.3), 0.9)
	if not sofa.is_empty():
		var ct := _front_of(sofa, 0.45, _rng.randf_range(1.0, 1.2), 0.6)
		_place(r, "coffee_table", ct.size.x if sofa.side in ["zmin", "zmax"] else ct.size.y, ct.size.y if sofa.side in ["zmin", "zmax"] else ct.size.x, {at = ct, rot = sofa.rot, tries = 1})
		_decor(r, "rug", ct.grow(0.45), sofa.rot)
		for s in [-1.0, 1.0]:
			if _rng.randf() < 0.6:
				var b := _beside(sofa, 0.5, 0.5, s)
				_place(r, "end_table", 0.5, 0.5, {at = b.rect, rot = b.rot, tries = 1})
		var opp := _opposite(sofa.side)
		if _rng.randf() < 0.5:
			_place(r, "entertainment_centre", 1.6, 0.5, {sides = [opp], tall = true})
		else:
			_place(r, "tv_stand", _rng.randf_range(1.0, 1.4), 0.45, {sides = [opp]})
	if _rng.randf() < 0.7:
		_place(r, "recliner", 0.9, 0.95)
	if _rng.randf() < 0.4:
		_place(r, "sofa", 1.5, 0.85)
	if _rng.randf() < 0.35 and not _ext_sides(r).is_empty():
		_place(r, "fireplace", 1.8, 0.55, {sides = _ext_sides(r), tall = true})
	if _rng.randf() < 0.2:
		_place(r, "piano", 1.5, 0.6, {tall = true})
	if _rng.randf() < 0.3:
		_place(r, "armchair", 0.85, 0.85)
	if _rng.randf() < 0.15:
		_place(r, "aquarium", 1.0, 0.4)
	if _rng.randf() < 0.5:
		_place(r, "bookshelf", _rng.randf_range(0.8, 1.2), 0.32, {tall = true})
	if _rng.randf() < 0.6:
		_place(r, "plant", 0.4, 0.4, {corner = true})
	if _rng.randf() < 0.5:
		_place(r, "floor_lamp", 0.35, 0.35, {corner = true})
	if _rng.randf() < 0.5:
		_fan(r)
	for i in _rng.randi_range(1, 2):
		_hang(r, "picture", _rng.randf_range(0.5, 0.8))


func _family(r: Dictionary) -> void:
	if _rng.randf() < 0.5 and not _ext_sides(r).is_empty():
		_place(r, "fireplace", 1.8, 0.55, {sides = _ext_sides(r), tall = true})
	var sofa := _place(r, "sofa", _rng.randf_range(2.0, 2.4), 0.9)
	if not sofa.is_empty():
		var opp := _opposite(sofa.side)
		_place(r, "tv_stand", _rng.randf_range(1.0, 1.4), 0.45, {sides = [opp]})
		var ct := _front_of(sofa, 0.45, 1.1, 0.6)
		_place(r, "coffee_table", 1.1, 0.6, {at = ct, rot = sofa.rot, tries = 1})
		_decor(r, "rug", ct.grow(0.45), sofa.rot)
	if _rng.randf() < 0.6:
		_place(r, "sofa", _rng.randf_range(1.5, 2.0), 0.9)
	if _rng.randf() < 0.5:
		_place(r, "recliner", 0.9, 0.95)
	if _rng.randf() < 0.3:
		_place(r, "beanbag", 0.75, 0.75)
	if _rng.randf() < 0.6:
		_place(r, "bookshelf", _rng.randf_range(0.8, 1.2), 0.32, {tall = true})
	if _rng.randf() < 0.4:
		_place(r, "plant", 0.4, 0.4, {corner = true})
	if _rng.randf() < 0.6:
		_fan(r)
	_hang(r, "picture", _rng.randf_range(0.5, 0.8))


func _kitchen(r: Dictionary) -> void:
	# Sink counter under a window if there is one.
	var ext := _ext_sides(r)
	var win_side := ""
	for s: String in ext:
		if not _windows_on(r, s).is_empty():
			win_side = s
	if win_side != "":
		var w: Vector2 = _windows_on(r, win_side)[0]
		var cx := (w.x + w.y) / 2.0
		var L := _rng.randf_range(2.2, 3.2)
		var inner := _inner(r)
		var rect: Rect2
		var rot := 0.0
		match win_side:
			"zmin": rect = Rect2(cx - L / 2.0, inner.position.y, L, 0.62); rot = 0.0
			"zmax": rect = Rect2(cx - L / 2.0, inner.end.y - 0.62, L, 0.62); rot = 180.0
			"xmin": rect = Rect2(inner.position.x, cx - L / 2.0, 0.62, L); rot = 90.0
			_: rect = Rect2(inner.end.x - 0.62, cx - L / 2.0, 0.62, L); rot = 270.0
		rect = rect.intersection(inner)
		var L2 := rect.size.x if win_side in ["zmin", "zmax"] else rect.size.y
		_place(r, "counter", L2, 0.62, {at = rect, rot = rot, tries = 1, args = [false, true]})
	_place(r, "fridge", 0.8, 0.75, {tall = true, corner = true})
	var st := _place(r, "stove", 0.76, 0.66, {})
	if not st.is_empty():
		for s in [-1.0, 1.0]:
			var b := _beside(st, _rng.randf_range(0.6, 1.2), 0.62, s)
			var up := _rng.randf() < 0.7
			_place(r, "counter", b.rect.size.x if st.side in ["zmin", "zmax"] else b.rect.size.y, 0.62, {at = b.rect, rot = b.rot, tries = 1, args = [up, false], tall = up, side = st.side})
	for i in 2:
		_place(r, "counter", _rng.randf_range(1.0, 2.0), 0.62, {args = [true, false], tall = true})
	var inner2 := _inner(r)
	if minf(inner2.size.x, inner2.size.y) > 3.6:
		_place(r, "island", _rng.randf_range(1.2, 1.8), 0.9, {center = true})
	elif inner2.get_area() > 12.0:
		_place(r, "dining_set", 1.6, 1.9, {center = true})


func _dining(r: Dictionary) -> void:
	var inner := _inner(r)
	var long := maxf(inner.size.x, inner.size.y)
	var short := minf(inner.size.x, inner.size.y)
	var w := clampf(long - 1.6, 1.4, 2.8)
	var d := clampf(short - 1.2, 1.7, 2.1)
	if _place(r, "dining_set", w, d, {center = true, rot = 0.0 if inner.size.x >= inner.size.y else 90.0}).is_empty():
		_fit_table(r, w, d)
	if _rng.randf() < 0.6:
		_place(r, "hutch", _rng.randf_range(1.2, 1.5), 0.45, {tall = true})
	if _rng.randf() < 0.5:
		_place(r, "sideboard", _rng.randf_range(1.2, 1.6), 0.45)
	if _rng.randf() < 0.4:
		_place(r, "plant", 0.4, 0.4, {corner = true})
	_hang(r, "picture", _rng.randf_range(0.6, 0.9))


## A dining room always gets its table. When the middle of the room won't take the one it
## should have (doorways all round), look over the whole floor for the spot nearest the
## middle that will, for that table, then for smaller ones.
func _fit_table(r: Dictionary, w: float, d: float) -> bool:
	var inner := _inner(r)
	var along := 0.0 if inner.size.x >= inner.size.y else 90.0
	for size: Vector2 in [Vector2(w, d), Vector2(minf(w, 2.3), 1.8), Vector2(minf(w, 1.9), 1.7), Vector2(1.4, 1.7)]:
		for rot: float in [along, 90.0 - along]:
			var foot := size if rot == 0.0 else Vector2(size.y, size.x)
			for gap: float in [0.3, 0.05]:          # room to pull a chair out, if there is any
				var free := inner.grow_individual(-gap - foot.x / 2.0, -gap - foot.y / 2.0, -gap - foot.x / 2.0, -gap - foot.y / 2.0)
				if free.size.x < 0.0 or free.size.y < 0.0:
					continue
				var spots: Array = []
				for i in int(free.size.x / 0.15) + 1:
					for j in int(free.size.y / 0.15) + 1:
						spots.append(free.position + Vector2(i, j) * 0.15)
				var mid := inner.get_center()
				spots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(mid) < b.distance_squared_to(mid))
				for c: Vector2 in spots:
					if not _place(r, "dining_set", size.x, size.y, {at = Rect2(c - foot / 2.0, foot), rot = rot, tries = 1}).is_empty():
						return true
	return false


func _bedroom(r: Dictionary, kid := false) -> void:
	var inner := _inner(r)
	var small := minf(inner.size.x, inner.size.y) < 3.1
	var bed_w := 0.99 if small or (kid and _rng.randf() < 0.6) else 1.37
	if _rng.randf() < 0.12 and kid:
		_place(r, "crib", 0.75, 1.35)
	var bed := _place(r, "bed", bed_w, 1.95)
	if not bed.is_empty():
		var b := _beside(bed, 0.45, 0.4, -1.0 if _rng.randf() < 0.5 else 1.0)
		_place(r, "nightstand", 0.45, 0.4, {at = b.rect, rot = b.rot, tries = 1})
	if _rng.randf() < 0.6:
		_place(r, "closet", _rng.randf_range(1.5, 2.0), 0.65, {tall = true})
	_place(r, "dresser", _rng.randf_range(0.9, 1.3), 0.48)
	if _rng.randf() < 0.45:
		_place(r, "desk", 1.1, 0.95)
	if kid:
		if _rng.randf() < 0.6:
			if _rng.randf() < 0.5:
				_place(r, "toy_chest", 0.8, 0.45)
			else:
				_place(r, "beanbag", 0.75, 0.75)
		for i in _rng.randi_range(1, 3):
			_hang(r, "poster", 0.55, [Color.from_hsv(_rng.randf(), 0.7, 0.8)])
	else:
		if _rng.randf() < 0.4:
			_place(r, "bookshelf", 0.8, 0.3, {tall = true})
		_hang(r, "picture", 0.6)


## A teenager's room: a full bed, a gaming desk with two screens, posters, a guitar.
func _teen(r: Dictionary) -> void:
	var bed := _place(r, "bed", 1.37, 1.95)
	if not bed.is_empty():
		var b := _beside(bed, 0.45, 0.4, -1.0 if _rng.randf() < 0.5 else 1.0)
		_place(r, "nightstand", 0.45, 0.4, {at = b.rect, rot = b.rot, tries = 1})
	_place(r, "gaming_desk", 1.4, 1.0)
	_place(r, "dresser", _rng.randf_range(0.9, 1.2), 0.48)
	if _rng.randf() < 0.45:
		_place(r, "guitar_amp", 0.9, 0.3)
	if _rng.randf() < 0.5:
		_place(r, "beanbag", 0.75, 0.75)
	if _rng.randf() < 0.5:
		_place(r, "closet", _rng.randf_range(1.5, 2.0), 0.65, {tall = true})
	_place(r, "hamper", 0.4, 0.4, {corner = true})
	for i in _rng.randi_range(2, 4):
		_hang(r, "poster", 0.55, [Color.from_hsv(_rng.randf(), 0.75, 0.75)])


## Two kids in one room: bunk beds, a toy chest, a little desk.
func _bunk_room(r: Dictionary) -> void:
	_place(r, "bunk_bed", 0.99, 1.95, {tall = true})
	_place(r, "dresser", _rng.randf_range(0.9, 1.2), 0.48)
	_place(r, "toy_chest", 0.8, 0.45)
	if _rng.randf() < 0.5:
		_place(r, "play_tent", 1.1, 1.1)
	if _rng.randf() < 0.5:
		_place(r, "desk", 1.0, 0.95)
	for i in _rng.randi_range(1, 3):
		_hang(r, "poster", 0.5, [Color.from_hsv(_rng.randf(), 0.7, 0.85)])


func _nursery(r: Dictionary) -> void:
	_place(r, "crib", 0.75, 1.35)
	_place(r, "changing_table", 0.9, 0.5)
	_place(r, "rocking_chair", 0.7, 0.9, {corner = true})
	_place(r, "dresser", 1.0, 0.48)
	if _rng.randf() < 0.6:
		_place(r, "toy_chest", 0.8, 0.45)
	_decor(r, "rug", _inner(r).grow(-0.9), 0.0)
	for i in 2:
		_hang(r, "picture", 0.4)


func _guest(r: Dictionary) -> void:
	var bed := _place(r, "bed", 1.37, 1.95)
	if not bed.is_empty():
		for s in [-1.0, 1.0]:
			var b := _beside(bed, 0.45, 0.4, s)
			_place(r, "nightstand", 0.45, 0.4, {at = b.rect, rot = b.rot, tries = 1})
	_place(r, "luggage", 0.5, 0.3)
	_place(r, "dresser", 1.1, 0.48)
	if _rng.randf() < 0.5:
		_place(r, "armchair", 0.85, 0.85)
	if _rng.randf() < 0.5:
		_place(r, "boxes", 0.5, 0.4)
	_hang(r, "picture", 0.6)


func _gym(r: Dictionary) -> void:
	_place(r, "treadmill", 0.8, 1.8)
	_place(r, "weight_bench", 1.4, 1.4)
	_place(r, "dumbbell_rack", 1.1, 0.45)
	if _rng.randf() < 0.5:
		_place(r, "punching_bag", 0.5, 0.6)
	if r.kind == "garage" or _rng.randf() < 0.3:
		_place(r, "squat_rack", 1.85, 1.2, {tall = true})
	_hang(r, "poster", 0.6, [Color(0.85, 0.15, 0.1)])


func _craft(r: Dictionary) -> void:
	_place(r, "sewing_table", 1.2, 0.95)
	_place(r, "dress_form", 0.45, 0.45, {corner = true})
	_place(r, "shelving", 0.9, 0.4, {tall = true})
	_place(r, "boxes", 0.5, 0.4)
	if _rng.randf() < 0.5:
		_place(r, "ironing_board", 1.3, 0.4)
	if _rng.randf() < 0.5:
		_place(r, "bookshelf", 0.8, 0.3, {tall = true})
	_hang(r, "picture", 0.5)


func _music(r: Dictionary) -> void:
	_place(r, "drum_kit", 1.6, 1.4)
	_place(r, "guitar_amp", 1.0, 0.35)
	if _rng.randf() < 0.5:
		_place(r, "piano", 1.5, 0.6, {tall = true})
	if _rng.randf() < 0.5:
		_place(r, "guitar_amp", 0.9, 0.3)
	for i in _rng.randi_range(1, 3):
		_hang(r, "poster", 0.6, [Color.from_hsv(_rng.randf(), 0.6, 0.6)])


func _library(r: Dictionary) -> void:
	for i in _rng.randi_range(2, 4):
		_place(r, "bookshelf", _rng.randf_range(0.8, 1.2), 0.32, {tall = true})
	var ch := _place(r, "armchair", 0.9, 0.9)
	if not ch.is_empty():
		var b := _beside(ch, 0.5, 0.5, 1.0)
		_place(r, "end_table", 0.5, 0.5, {at = b.rect, rot = b.rot, tries = 1})
	_place(r, "floor_lamp", 0.35, 0.35, {corner = true})
	if _rng.randf() < 0.5:
		_place(r, "desk", 1.2, 0.95)
	_decor(r, "rug", _inner(r).grow(-0.8), 0.0)
	_hang(r, "picture", 0.6)


## Where everything goes that has nowhere else: boxes to the ceiling, an old mattress.
func _junk(r: Dictionary) -> void:
	for i in _rng.randi_range(5, 9):
		_place(r, "boxes", _rng.randf_range(0.4, 0.6), _rng.randf_range(0.35, 0.5))
	_place(r, "shelving", 0.9, 0.4, {tall = true})
	if _rng.randf() < 0.5:
		_place(r, "luggage", 0.5, 0.3)
	if _rng.randf() < 0.4:
		_place(r, "treadmill", 0.8, 1.8)
	if _rng.randf() < 0.4:
		_place(r, "armchair", 0.85, 0.85)


func _game_room(r: Dictionary) -> void:
	_place(r, "pool_table", 2.3, 1.3, {center = true})
	_place(r, "arcade_cabinet", 0.7, 0.8, {tall = true})
	if _rng.randf() < 0.6:
		_place(r, "arcade_cabinet", 0.7, 0.8, {tall = true})
	if _rng.randf() < 0.5:
		_place(r, "foosball", 1.4, 0.75)
	_place(r, "sofa", _rng.randf_range(1.6, 2.0), 0.9)
	_hang(r, "dartboard", 0.6)
	if _rng.randf() < 0.5:
		_place(r, "aquarium", 1.0, 0.4)
	_hang(r, "poster", 0.6, [Color.from_hsv(_rng.randf(), 0.6, 0.6)])


func _home_theater(r: Dictionary) -> void:
	var tv := _place(r, "flat_tv", _rng.randf_range(1.8, 2.2), 0.45, {tall = true})
	if tv.is_empty():
		tv = _place(r, "flat_tv", 1.4, 0.45)        # (windows all round: a smaller one, under one of them if need be)
	var opp := _opposite(tv.side) if not tv.is_empty() else ""
	var sofa := _place(r, "sofa", _rng.randf_range(2.0, 2.4), 0.95, {sides = [opp]} if opp != "" else {})
	if not sofa.is_empty():
		var ct := _front_of(sofa, 0.45, 1.1, 0.6)
		_place(r, "coffee_table", 1.1, 0.6, {at = ct, rot = sofa.rot, tries = 1})
	for i in 2:
		_place(r, "recliner", 0.9, 0.95)
	if _rng.randf() < 0.5:
		_place(r, "arcade_cabinet", 0.7, 0.8, {tall = true})
	_hang(r, "poster", 0.6, [Color.from_hsv(_rng.randf(), 0.6, 0.6)])


func _playroom(r: Dictionary) -> void:
	_place(r, "play_kitchen", 0.9, 0.35)
	_place(r, "play_tent", 1.1, 1.1)
	for i in 2:
		_place(r, "toy_chest", 0.8, 0.45)
	_place(r, "beanbag", 0.75, 0.75)
	_place(r, "tv_stand", 1.2, 0.45)
	_place(r, "bookshelf", 0.8, 0.3, {tall = true})
	_decor(r, "rug", _inner(r).grow(-0.9), 0.0)
	for i in _rng.randi_range(1, 3):
		_hang(r, "poster", 0.5, [Color.from_hsv(_rng.randf(), 0.7, 0.9)])


func _gaming_den(r: Dictionary) -> void:
	_place(r, "gaming_desk", _rng.randf_range(1.4, 1.7), 1.0)
	_place(r, "bookshelf", 0.8, 0.32, {tall = true})
	if _rng.randf() < 0.5:
		_place(r, "arcade_cabinet", 0.7, 0.8, {tall = true})
	if _rng.randf() < 0.5:
		_place(r, "beanbag", 0.75, 0.75)
	if _rng.randf() < 0.4:
		_place(r, "aquarium", 1.0, 0.4)
	for i in _rng.randi_range(1, 3):
		_hang(r, "poster", 0.6, [Color.from_hsv(_rng.randf(), 0.7, 0.7)])


func _master(r: Dictionary) -> void:
	var king := _rng.randf() < 0.35 and minf(_inner(r).size.x, _inner(r).size.y) > 3.6
	var bw := 1.93 if king else 1.52
	var bed := _place(r, "bed", bw, 2.03)
	if not bed.is_empty():
		for s in [-1.0, 1.0]:
			var b := _beside(bed, 0.5, 0.42, s)
			_place(r, "nightstand", 0.5, 0.42, {at = b.rect, rot = b.rot, tries = 1})
		_place(r, "dresser", _rng.randf_range(1.3, 1.7), 0.5, {sides = [_opposite(bed.side)]})
	if _rng.randf() < 0.4:
		_place(r, "dresser", 1.2, 0.5)
	if _rng.randf() < 0.4:
		_place(r, "armoire", 1.0, 0.6, {tall = true})
	if _rng.randf() < 0.35:
		_place(r, "gun_safe", 0.75, 0.6, {tall = true, corner = true})
	if _rng.randf() < 0.3:
		_place(r, "recliner", 0.9, 0.95)
	if _rng.randf() < 0.6:
		_fan(r)
	_hang(r, "picture", _rng.randf_range(0.6, 0.9))


func _walk_in(r: Dictionary) -> void:
	var o := {tall = true}
	if plan_type != "block" and minf(r.x1 - r.x0, r.z1 - r.z0) < 2.2:
		# (Narrow: rails down one side and across the end, or there's no walking in.)
		o.sides = ["xmin" if _rng.randf() < 0.5 else "xmax", "zmin", "zmax"] if r.z1 - r.z0 > r.x1 - r.x0 else ["zmin" if _rng.randf() < 0.5 else "zmax", "xmin", "xmax"]
	for i in 3:
		_place(r, "closet", _rng.randf_range(1.0, 1.6), 0.6, o.duplicate(true))
	if _rng.randf() < 0.4:
		_place(r, "shelving", 0.9, 0.45, {tall = true})


func _bath(r: Dictionary) -> void:
	var inner := _inner(r)
	if r.kind != "powder":
		var shower: bool = r.kind == "master_bath" and _rng.randf() < 0.5
		if shower:
			_place(r, "shower", 0.9, 0.9, {corner = true, tall = true})
		else:
			var long := maxf(inner.size.x, inner.size.y)
			var sides: Array = ["zmin", "zmax"] if inner.size.x >= inner.size.y else ["xmin", "xmax"]
			_place(r, "tub", minf(1.52, long - 0.05), 0.76, {corner = true, sides = sides})
	_place(r, "toilet", 0.5, 0.7)
	var vw := 1.5 if r.kind == "master_bath" and maxf(inner.size.x, inner.size.y) > 2.6 else (0.6 if r.kind == "powder" else 0.9)
	_place(r, "vanity", vw, 0.55)
	if r.kind != "powder" and _rng.randf() < 0.4:
		_place(r, "hamper", 0.4, 0.4, {corner = true})


func _laundry(r: Dictionary) -> void:
	var w := _place(r, "washer", 0.69, 0.68)
	if not w.is_empty():
		var b := _beside(w, 0.69, 0.68, -1.0 if _rng.randf() < 0.5 else 1.0)
		_place(r, "washer", 0.69, 0.68, {at = b.rect, rot = b.rot, tries = 1})   # the dryer
	if _rng.randf() < 0.5:
		_place(r, "utility_sink", 0.6, 0.55)
	if garage.is_empty():
		_place(r, "water_heater", 0.6, 0.6, {tall = true, corner = true})
	if _rng.randf() < 0.5:
		_place(r, "shelving", 0.9, 0.4, {tall = true})
	if _rng.randf() < 0.4:
		_place(r, "ironing_board", 1.3, 0.4)
	if _rng.randf() < 0.4:
		_place(r, "drying_rack", 0.8, 0.5)
	if _rng.randf() < 0.5:
		_place(r, "hamper", 0.4, 0.4, {corner = true})


func _office(r: Dictionary) -> void:
	_place(r, "desk", _rng.randf_range(1.3, 1.6), 1.05)
	_place(r, "filing_cabinet", 0.45, 0.6, {tall = true})
	for i in _rng.randi_range(1, 2):
		_place(r, "bookshelf", _rng.randf_range(0.8, 1.0), 0.32, {tall = true})
	if _rng.randf() < 0.4:
		_place(r, "gun_safe", 0.75, 0.6, {tall = true, corner = true})
	_hang(r, "picture", 0.5)


func _foyer(r: Dictionary) -> void:
	if _rng.randf() < 0.5:
		_place(r, "coat_rack", 0.4, 0.4, {corner = true})
	if _rng.randf() < 0.7:
		_place(r, ["bench", "sideboard"][_rng.randi() % 2], _rng.randf_range(0.8, 1.1), 0.4)
	if _rng.randf() < 0.3:
		_place(r, "plant", 0.4, 0.4, {corner = true})
	if _rng.randf() < 0.45:
		_place(r, "shoe_rack", 0.8, 0.3)
	if _rng.randf() < 0.35:
		_place(r, "console_table", 1.0, 0.35)
	_hang(r, "picture", 0.5)


func _hall(r: Dictionary) -> void:
	if _rng.randf() < 0.3 and minf(_inner(r).size.x, _inner(r).size.y) > 1.3:
		_place(r, "console_table", 0.9, 0.3)
	for i in _rng.randi_range(0, 2):
		_hang(r, "picture", _rng.randf_range(0.4, 0.6))


func _garage_stuff(r: Dictionary) -> void:
	var inner := _inner(r)
	var cars := _rng.randi_range(0, 2)
	if r.get("use", "garage") in ["workshop", "gym", "band"]:
		cars = mini(cars, 1)        # the other bay is the hobby's
	# A bay each side, the one by the house far enough off to walk in at the door.
	var lanes: Array = [inner.position.x + (1.35 if not _mirror else 2.05), inner.end.x - (1.35 if _mirror else 2.05)]
	_shuffle(lanes)
	for i in cars:
		var cx: float = lanes[i]
		var rect := Rect2(cx - 0.95, inner.end.y - 4.9 - _rng.randf_range(0.2, 0.6), 1.9, 4.8)
		_place(r, "car", 1.9, 4.8, {at = rect, rot = 0.0, tries = 1, parking = true})
	_place(r, "workbench", _rng.randf_range(1.8, 2.4), 0.6, {sides = ["zmin"]})
	_place(r, "shelving", 1.2, 0.45, {tall = true})
	match r.get("use", "garage"):
		"workshop":
			_place(r, "table_saw", 1.0, 0.8)
			_place(r, "workbench", _rng.randf_range(1.5, 2.0), 0.6)
			_place(r, "tool_chest", 0.7, 0.45)
		"gym":
			_place(r, "squat_rack", 1.85, 1.2, {tall = true})
			_place(r, "weight_bench", 1.4, 1.4)
			_place(r, "dumbbell_rack", 1.1, 0.45)
			_place(r, "punching_bag", 0.5, 0.6)
		"band":
			_place(r, "drum_kit", 1.6, 1.4)
			_place(r, "guitar_amp", 1.0, 0.35)
			_place(r, "guitar_amp", 0.9, 0.3)
			_place(r, "sofa", 1.8, 0.9)
		"hoard":
			for i in _rng.randi_range(6, 10):
				_place(r, "boxes", _rng.randf_range(0.45, 0.6), _rng.randf_range(0.4, 0.5))
	if _rng.randf() < 0.5:
		_place(r, "tool_chest", 0.7, 0.45)
	if _rng.randf() < 0.6:
		_place(r, "mower", 0.55, 0.9)
	if _rng.randf() < 0.35:
		_place(r, "chest_freezer", 1.1, 0.65)
	_place(r, "water_heater", 0.6, 0.6, {tall = true, corner = true})
	for i in _rng.randi_range(0, 3):
		_place(r, "boxes", _rng.randf_range(0.4, 0.6), _rng.randf_range(0.35, 0.5))


# ================================================================== outside

func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.58, 0.7, 0.86)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.62, 0.68)
	env.ambient_light_energy = 0.2       # low, so a room with its lights shot out goes dark
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.72, 0.85)
	env.fog_density = 0.004
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(_rng.randf_range(-55, -35), _rng.randf_range(-60, 60), 0)
	sun.light_energy = 1.15
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 45.0
	add_child(sun)


func _street() -> void:
	floor_y = 0.0
	var lawn: Material = textures.pick("ground/lawn", [textured("lawn", img_noise(Color(0.3, 0.45, 0.2), 0.06, 32, 7), 1.5, 1.0)], _rng)
	var concrete: Material = textures.pick("ground/concrete", [textured("concrete", img_noise(Color(0.68, 0.67, 0.64), 0.04, 32, 8), 1.2, 0.95)], _rng)
	var asphalt: Material = textures.pick("ground/asphalt", [textured("asphalt", img_noise(Color(0.22, 0.22, 0.23), 0.05, 32, 9), 1.0, 0.95)], _rng)
	_mats["yard_concrete"] = concrete
	var L := 240.0
	box(Vector3(L, 1, 90), Vector3(0, -0.5, -12), lawn, "concrete")
	# Ground layers sit 1 cm apart (street, sidewalk/driveway, walk, stoop) so their tops never share a plane.
	box(Vector3(L, 0.02, 1.5), Vector3(0, 0.01, 12.0), concrete, "concrete", 0.0, false)
	box(Vector3(L, 0.02, 8.0), Vector3(0, 0.0, 17.5), asphalt, "concrete", 0.0, false)
	var yellow := flat("lane", Color(0.85, 0.7, 0.2))
	for i in 35:
		box(Vector3(2.0, 0.005, 0.12), Vector3(-119.0 + i * 7.0, 0.012, 17.5), yellow, "concrete", 0.0, false)
	box(Vector3(L, 0.12, 0.2), Vector3(0, 0.06, 13.4), flat("curb", Color(0.6, 0.6, 0.58)), "concrete", 0.0, false)


## One house's yard: driveway, front walk and stoop, back fence and deck, trees, mailbox, hedges.
func _yard() -> void:
	floor_y = 0.0
	var concrete: Material = _mats["yard_concrete"]
	if not garage.is_empty():
		var gw: float = garage.x1 - garage.x0
		box(Vector3(gw - 0.3, 0.02, 12.0 - fz1 - 0.75), Vector3((garage.x0 + garage.x1) / 2.0, 0.01, (fz1 + 11.25) / 2.0), concrete, "concrete", 0.0, false)
	var fdx := front_door_pos.x
	box(Vector3(1.0, 0.02, 12.0 - fz1 - 0.75), Vector3(fdx, 0.02, (fz1 + 11.25) / 2.0), concrete, "concrete", 0.0, false)
	box(Vector3(1.6, 0.03, 1.4), Vector3(fdx, 0.025, fz1 + 0.7), concrete, "concrete", 0.0, false)
	# Back yard: privacy fence, deck off the slider.
	var lx0 := _x_lo() - 2.0
	var lx1 := _x_hi() + 2.0
	var fence: Material = textures.pick("fences", [textured("fence", img_boards(Color(0.6, 0.48, 0.32), Color(0.4, 0.3, 0.2), 8, true), 1.2)], _rng)
	var fy := 6.0 * FT
	var back := minf(fz0 - _rng.randf_range(7.0, 10.0), _z_lo() - 3.0)
	box(Vector3(lx1 - lx0, fy, 0.05), Vector3((lx0 + lx1) / 2.0, fy / 2.0, back), fence, "wood")
	for x in [lx0, lx1]:
		box(Vector3(0.05, fy, fz0 - back + 1.0), Vector3(x, fy / 2.0, (back + fz0 + 1.0) / 2.0), fence, "wood")
	var deck := textured("deck", img_boards(Color(0.55, 0.42, 0.28), Color(0.35, 0.25, 0.15), 8, true), 0.9)
	for o: Dictionary in _ext_open:
		if o.get("slider", false):
			var dz: float = o.get("line", fz0)
			var dw := _rng.randf_range(4.0, 5.5)
			# Keep the deck off an addition built on out the back.
			for a: Dictionary in annexes:
				var ar: Rect2 = a.rect
				if Rect2(o.c - dw / 2.0, dz - 3.2, dw, 3.2).intersects(ar.grow(0.1)):
					dw = 2.4 if not Rect2(o.c - 1.2, dz - 3.2, 2.4, 3.2).intersects(ar.grow(0.1)) else 0.0
			if dw > 0.0:
				box(Vector3(dw, 0.04, 3.2), Vector3(o.c, 0.02, dz - 1.6), deck, "wood", 0.0, false)
				if dw > 3.0:
					cylinder(0.3, 0.6, Vector3(o.c + 1.6, 0.6, dz - 2.4), flat("grill", Color(0.08, 0.08, 0.08), 0.4, 0.3), "sheet_metal")
	var bark := flat("bark", Color(0.3, 0.22, 0.15))
	var leaves := flat("leaves", Color(0.2, 0.38, 0.16), 1.0)
	for i in _rng.randi_range(2, 4):
		var t := Vector3(_rng.randf_range(lx0, lx1), 0, _rng.randf_range(back + 1.5, fz0 - 2.0)) if i % 2 == 0 else Vector3(_rng.randf_range(lx0, lx1), 0, _rng.randf_range(fz1 + 2.5, 10.5))
		var crown_r := _rng.randf_range(1.6, 2.2)
		if absf(t.x - fdx) < 2.0 or (not garage.is_empty() and t.x > garage.x0 - 1.5 and t.x < garage.x1 + 1.5 and t.z > fz1):
			continue
		var clear := true
		for hr: Rect2 in _house_rects:      # the crown mustn't reach into any roof
			if hr.grow(crown_r + 0.3).has_point(Vector2(t.x, t.z)):
				clear = false
		if not clear:
			continue
		cylinder(0.18, 3.0, t + Vector3(0, 1.5, 0), bark, "wood")
		var crown := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = crown_r
		sm.height = 3.2
		sm.radial_segments = 10
		sm.rings = 6
		crown.mesh = sm
		crown.material_override = leaves
		crown.position = t + Vector3(0, 4.0, 0)
		add_child(crown)
	cylinder(0.05, 1.1, Vector3(fdx + 2.2, 0.55, 11.5), flat("post", Color(0.3, 0.3, 0.3)), "wood")
	box(Vector3(0.2, 0.22, 0.48), Vector3(fdx + 2.2, 1.2, 11.5), flat("mailbox", Color(0.12, 0.12, 0.12), 0.4, 0.5), "sheet_metal")
	# Hedges under the front windows.
	var hedge := flat("hedge", Color(0.16, 0.32, 0.14), 1.0)
	for o: Dictionary in _ext_open:
		if porch_d <= 0.0 and o.side == "zmax" and o.kind == "window" and o.room.floor == 0 and o.w > 0.8:
			box(Vector3(o.w + 0.6, 0.8, 0.7), Vector3(o.c, 0.4, o.get("line", fz1) + 0.55), hedge, "upholstery")


# ================================================================== occupants

## Where you might start: along the sidewalk and the far side of the street,
## and in the side yards between this house and the neighbours. MissionLevel
## picks the one no occupant can see that's nearest the front walk.
func spawn_candidates() -> Array[Vector3]:
	var lx0 := _x_lo() - 2.0
	var lx1 := _x_hi() + 2.0
	var out: Array[Vector3] = []
	var x := lx0 - 8.0
	while x <= lx1 + 8.0:
		for z in [12.6, 15.0, 20.6]:
			out.append(Vector3(x, 0.0, z))
		x += 1.5
	for sx in [lx0 - 3.5, lx1 + 3.5]:
		for z in [fz1 + 2.0, (fz0 + fz1) / 2.0, fz0 + 1.5]:
			out.append(Vector3(sx, 0.0, z))
	return out

func _spawn_enemies() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed * 7 + 3
	var pool: Array = plan.filter(func(r): return r.kind not in ["void", "hall", "master_closet"] and r.spots.size() > 4)
	var n := rng.randi_range(4, 6) if stories == 1 else rng.randi_range(5, 7)
	n = mini(n, pool.size())
	_shuffle(pool, rng)
	# Someone always covers the front door from the foyer or the room next to it.
	var first: Dictionary = {}
	for r: Dictionary in pool:
		if r.kind in ["foyer", "living"] and r.floor == 0:
			first = r
			break
	if not first.is_empty():
		pool.erase(first)
		pool.insert(0, first)
	if stories == 2:
		var up: Array = pool.filter(func(r): return r.floor == 1)
		var down: Array = pool.filter(func(r): return r.floor == 0)
		var want_up := maxi(2, n / 2)
		pool = [pool[0]]
		for r in up.slice(0, want_up):
			pool.append(r)
		for r in down:
			if r != pool[0]:
				pool.append(r)
	var knives := 1 if n >= 5 else 0
	for i in n:
		var r: Dictionary = pool[i % pool.size()]
		var spots: Array = r.spots
		var at: Vector3 = spots[rng.randi() % spots.size()] + Vector3(0, 0.05, 0)
		var look := Vector3((r.x0 + r.x1) / 2.0, at.y, (r.z0 + r.z1) / 2.0)
		var doors: Array = r.openings.filter(func(o): return o.kind != "window")
		if not doors.is_empty():
			var o: Dictionary = doors[0]
			look = _opening_point(r, o) + Vector3(0, at.y, 0)
		if i == 0:
			look = Vector3(front_door_pos.x, 0, fz1)
		var role := "holder" if (i == 0 or rng.randf() < 0.5) else "pusher"
		var weapon := "gun"
		if knives > 0 and i == n - 1:
			weapon = "knife"
			role = "holder"
		var patrol: Array[Vector3] = []
		if role == "pusher":
			patrol.append(rooms[r.name])
			var same: Array = plan.filter(func(q): return q.floor == r.floor and q != r and rooms.has(q.name) and q.kind != "garage")
			_shuffle(same, rng)
			for q in same.slice(0, 2):
				patrol.append(rooms[q.name])
		add_enemy(at, look, weapon, role, patrol, rng)


