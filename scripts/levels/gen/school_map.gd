class_name SchoolMap
extends PlanLevel
## A generated public school, different every load: 1-3 storeys of rooms off
## a double-loaded corridor, the front office by the entrance, a gym and an
## auditorium on the ends, the cafeteria and the pool behind, and a parking
## lot out front where you start. 5-30 rooms, 6-20 occupants (more in bigger
## schools).
##
## Plan (x along the corridor, +z toward the parking lot):
##   front row  z in [CW/2, Z1]     ground floor: lobby + office suite; classrooms
##   corridor   z in [-CW/2, CW/2]  on every floor, lockers down both walls
##   back row   z in [Z0, -CW/2]    stairs at both ends (2+ storeys), restrooms, labs
##   gym x < X0 and auditorium x > X1, two storeys tall and the block's full depth
##   cafeteria + kitchen and the natatorium (+ locker rooms) behind the back row,
##   reached through passages in it.
## Sizes from US school design guides: classrooms 750-900 sq ft (24 ft+ wide),
## 10 ft corridors, 9.5 ft drop ceilings, a 50 x 84 ft court, a 25 yd 6-lane pool.
## Every room also has `nb`: how many storeys tall it is (bands of SH).
##
## That's the "block" plan. A school can also be a loop of two halls round a core of inside
## rooms, a two-storey commons with the upstairs halls looking down into it, or a campus of
## separate buildings joined by covered walks: see plan_type and "ring plans" below.

const MAP_ID := "school"
const SH := 3.6                  ## Floor to floor, 11 ft 10 in.
const SLAB := 0.25
const CEIL := 2.9                ## Drop ceiling, 9 ft 6 in.
const CW := 3.0                  ## Corridor, 10 ft.
const EXT_T := 0.3               ## 8 in CMU + 4 in brick veneer.
const INT_T := 0.2               ## 8 in CMU partitions.
const ROOF_T := 0.3
const PARAPET := 0.9
const RISE := SH / 20.0          ## 7.1 in risers, 20 to a storey.
const TREAD := 0.28              ## 11 in.
const FLIGHT := 10               ## Risers per flight (two flights a storey, landing between).
const LANE := 1.4                ## Clear width of a flight.
const MID := 0.2                 ## Wall between the two flights.
const STAIR_W := 2.0 * LANE + MID + INT_T
const LANDING := 1.6
const DOOR_HEAD := 2.13          ## 7 ft doors.
const LOCKER_W := 7.0            ## Pool locker rooms (each side of the stub).
const LOCKER_D := 7.0
const POOL_L := 22.86            ## 25 yd.
const POOL_W := 12.8             ## 6 lanes of 7 ft.
const POOL_DEPTH := 1.4
const NAT_L := POOL_L + 2.0 * 4.57   ## 15 ft deck at the ends,
const NAT_W := POOL_W + 2.0 * 3.05   ## 10 ft at the sides.
const STRETCH := ["classroom", "science_lab", "library", "art_room", "music_room", "computer_lab", "teachers_lounge"]
## What some classrooms are instead (decided on their own dice once the plan is laid out,
## so the building comes out the same): label, and whether it needs the school to have a gym.
const SPECIALS := {wood_shop = "Wood shop", home_ec = "Home ec", robotics_lab = "Robotics lab", tv_studio = "TV studio",
	detention = "Detention", kindergarten = "Kindergarten", weight_room = "Weight room"}
const CLASS_LIKE := ["classroom", "wood_shop", "home_ec", "robotics_lab", "tv_studio", "detention", "kindergarten", "weight_room"]
## How an ordinary classroom is set out (r.layout, for tests).
const LAYOUTS := {rows = 50, pods = 30, pairs = 20}
const OFFICES := ["principal", "main_office", "nurse", "counselor", "teachers_lounge", "library"]

var floors := 1
var room_total := 0              ## Rooms (not halls, stairs, the lobby or passages).
var atrium := false              ## The lobby is two storeys tall, overlooked from the hall upstairs.
var has := {}                    ## gym, auditorium, cafeteria, pool, lockers -> bool
var X0 := 0.0                    ## Main block (before mirroring: the gym is at X0).
var X1 := 0.0
var Z0 := 0.0
var Z1 := 0.0
var lot_z := 0.0                 ## Where the parking lot starts (past the front walk).
var lot_rect := Rect2()
var entry := Vector3.ZERO        ## The front doors.
var pool_rect := Rect2()
var summary := ""
## The building's shape: "none" (one long block), "L", "T", "U", "E" or "courtyard".
var shape := "none"
## Wings off the back of the block: {i, frac, floors, dw, de, rows {floor -> [west items, east items]},
## slot (the back-row item it comes through), halls [], length}.
var wings: Array = []
## The back block that closes a courtyard: {floors, halls []} or {}.
var wing_court := {}
## The plan: "block" (one hall, the shapes above), "ring" (two halls round a core of inside
## rooms, joined at both ends, so there's always another way round), "commons" (the same round
## a tall open hall, the halls upstairs looking down into it) or "campus" (a school's separate
## buildings and covered walks). Own dice: one that stays a block comes out as it always did.
var plan_type := "block"
var want_plan := ""              ## Tests: this plan instead of a roll.
## A ring's frame: {depth, zc0, zc1 (the core), zb0, zb1 (the back hall), cross [[x0, x1]],
## segs [[x0, x1]] (the core's pieces), ends [w, e] (rooms outside the end cross halls), hole
## (index of the open piece, -1 none), halls_b [], crosses []} or {}.
var ring := {}
## A campus: {fingers [], walks [Rect2, high], posts [Vector3]} or {}.
var campus := {}
var _end_z0 := NAN               ## How far back the gym and auditorium on the ends run (NAN: the block's full depth).

var _budget := 0
var _mirror := false
var _pieces: Array = []          ## Outside wall pieces: {room, side, band, axis, c, lo, hi, inside, height, top, ops}
var _paints: Array = []
var _m := {}
var _names := {}
var _bounds := Rect2()
# Roof access: a ladder up the outside, and a little stair-less penthouse over a
# roof hatch in the top hall, with a ladder down into the hall.
var roof_access := {}            ## hatch (Rect2), hall, face_z, out_z, hx, room (Rect2), door_x, ext (outside ladder)
var ladders: Array[Ladder] = []
var ground_y := 0.0              ## Grade outside (the classic bank stands on a plinth above it).


func build() -> void:
	storey_h = SH
	batch_band = SH
	if batch_cell == 5.0:
		batch_cell = 10.0      # fewer, bigger static chunks (perf check: −25% draw calls)
	nav_cell = 0.15
	_rng.seed = layout_seed
	clear_text = "SCHOOL CLEAR"
	if textures == null:
		textures = TexturePool.new(MAP_ID)
	_f = SchoolExtras.new(self, _rng)
	_environment()
	_materials()
	_f.set("flag_mat", _m.flag)
	await _step(0.02, "Planning the school")
	_plan()
	_resolve_connections()
	_atrium_openings()
	_make_pieces()
	_exterior_openings()
	_plan_roof_access()
	await _step(0.06, "Building walls")
	await _build_walls()
	await _step(0.32, "Floors, ceilings and lights")
	_build_finishes()
	await _step(0.42, "Stairs, gym, stage and pool")
	_build_stairs()
	_build_specials()
	_build_roof_access()
	await _step(0.46, "Grounds and parking lot")
	_ground()
	_lot()
	await _step(0.5, "Furnishing rooms")
	await _furnish_all()
	floor_y = 0.0
	var top := floors * SH + 2.0
	nav_aabb = AABB(Vector3(_bounds.position.x - 6.0, -POOL_DEPTH - 1.0, _bounds.position.y - 6.0), Vector3(_bounds.size.x + 12.0, top + POOL_DEPTH + 1.0, lot_rect.end.y - _bounds.position.y + 6.0))
	player_start = Vector3(entry.x, 0.05, lot_z + 16.0)
	player_yaw = 0.0
	look_target = entry + Vector3(0, 1.5, 0)
	var extras: Array = []
	for k in ["gym", "fieldhouse", "auditorium", "cafeteria", "pool"]:
		if has.get(k, false):
			extras.append(k)
	if plan_type != "block":
		extras.push_front({ring = "two halls in a loop", commons = "round a commons", campus = "a campus of %d buildings" % (1 + campus.get("fingers", []).size())}[plan_type])
	if shape != "none":
		extras.push_front({L = "L-shaped", T = "T-shaped", U = "U-shaped", E = "three wings", courtyard = "courtyard"}[shape])
	summary = "%d-storey, %d rooms%s" % [floors, room_total, (", " + ", ".join(extras)) if not extras.is_empty() else ""]
	label3d("SCHOOL  #%d\n%s" % [layout_seed, summary], Vector3(entry.x, 3.9, Z1 + 1.2), 40)


# ================================================================== program

func _item(kind: String, label: String, wmin: float, wmax: float, where := "any", fl := 0) -> Dictionary:
	return {kind = kind, label = label, w = _rng.randf_range(wmin, wmax), where = where, fl = fl, stretch = kind in STRETCH}


func _take(n: int, p := 1.0) -> bool:
	if _rng.randf() >= p or _budget - n < 2:      # always keep two classrooms
		return false
	_budget -= n
	return true


## What this school has: sets `has`, returns the rooms that go in the main block's rows.
func _program(R: int) -> Array:
	has = {gym = false, auditorium = false, cafeteria = false, pool = false, lockers = false, fieldhouse = false}
	var items: Array = [_item("principal", "Principal's office", 4.0, 4.8, "office")]
	_budget = R - 1
	if R >= 6 and _take(1, 0.85):
		has.gym = true
	# Some bigger schools have a fieldhouse past the gym (decided on its own dice, so the
	# rest of the school comes out the same as it did before fieldhouses).
	var frng := RandomNumberGenerator.new()
	frng.seed = layout_seed * 31 + 7
	has.fieldhouse = has.gym and R >= 12 and frng.randf() < 0.45
	if R >= 7 and _take(1):
		items.append(_item("main_office", "Main office", 6.0, 7.5, "office"))
	if R >= 8 and _take(2):
		items.append(_item("restroom", "Boys' restroom", 4.4, 5.2, "back0"))
		items.append(_item("restroom", "Girls' restroom", 4.4, 5.2, "back0"))
	if R >= 9 and _take(2, 0.8):
		has.cafeteria = true                   # + kitchen
	if R >= 10 and _take(1, 0.9):
		items.append(_item("nurse", "Nurse", 4.0, 5.0, "office"))
	if R >= 11 and _take(1, 0.8):
		items.append(_item("library", "Library", 13.0, 17.0))
	if R >= 12:
		for i in _rng.randi_range(1, clampi(1 + (R - 12) / 6, 1, 3)):
			if _take(1):
				items.append(_item("science_lab", "Science lab", 9.0, 10.5))
		if _take(1, 0.8):
			items.append(_item("janitor", "Janitor's closet", 2.4, 3.0, "back0"))
	if R >= 13 and _take(1, 0.75):
		has.auditorium = true
	if R >= 16 and _take(3, 0.65):
		has.pool = true                        # + both locker rooms
		has.lockers = true
	elif has.gym and R >= 12 and _take(2, 0.8):
		has.lockers = true
		items.append(_item("locker_room", "Boys' locker room", 7.0, 8.5, "back0"))
		items.append(_item("locker_room", "Girls' locker room", 7.0, 8.5, "back0"))
	if R >= 14 and _take(1, 0.85):
		items.append(_item("counselor", "Counselor", 3.6, 4.2, "office"))
	if R >= 15 and _take(1, 0.8):
		items.append(_item("teachers_lounge", "Teachers' lounge", 6.0, 7.5))
	if R >= 16 and _take(1, 0.8):
		items.append(_item("art_room", "Art room", 8.5, 10.0))
	if R >= 18 and _take(1, 0.8):
		items.append(_item("music_room", "Music room", 9.0, 11.0))
	if R >= 20 and _take(1, 0.8):
		items.append(_item("computer_lab", "Computer lab", 8.0, 9.5))
	for i in _budget:
		items.append(_item("classroom", "Room", 7.6, 9.2))
	_budget = 0
	return items


## Some classrooms become something else: a wood shop, home ec, a robotics lab, a TV
## studio, detention, a kindergarten, a weight room (with a gym). Same size and place;
## own dice. At least two stay classrooms.
func _special_classrooms(order: Dictionary, keys: Array) -> void:
	var cr := RandomNumberGenerator.new()
	cr.seed = layout_seed * 53 + 11
	var cls: Array = []
	for k: String in keys:
		for it: Dictionary in order[k]:
			if it.kind == "classroom":
				cls.append(it)
	var pool: Array = SPECIALS.keys().filter(func(s): return s != "weight_room" or has.get("gym", false))
	for i in range(pool.size() - 1, 0, -1):
		var j := cr.randi() % (i + 1)
		var t = pool[i]
		pool[i] = pool[j]
		pool[j] = t
	var n := mini(roundi(cls.size() * cr.randf_range(0.2, 0.45)), maxi(0, cls.size() - 2))
	n = mini(n, pool.size())
	var pick: Array = cls.duplicate()
	for i in range(pick.size() - 1, 0, -1):
		var j := cr.randi() % (i + 1)
		var t = pick[i]
		pick[i] = pick[j]
		pick[j] = t
	for i in n:
		pick[i].kind = pool[i]
		pick[i].label = SPECIALS[pool[i]]


# ================================================================== plan

const PLAN_ODDS := {block = 46, ring = 19, commons = 20, campus = 15}


## Which plan this seed gets.
func roll_plan() -> String:
	return _roll_plan(PLAN_ODDS, "school plan")


func _plan() -> void:
	plan_type = roll_plan()
	match plan_type:
		"ring", "commons":
			_plan_ring_school()
			return
		"campus":
			_plan_campus()
			return
	# Storeys first (mostly two or three), then enough rooms to fill them.
	var roll := _rng.randf()
	floors = 1 if roll < 0.15 else (2 if roll < 0.55 else 3)
	var R := _rng.randi_range([5, 9, 18][floors - 1], [20, 30, 30][floors - 1])
	var items := _program(R)
	var movable := items.filter(func(i): return i.where == "any").size()
	# Every floor upstairs needs about three rooms that can go anywhere, or its rows
	# would be one classroom stretched down the whole block.
	while floors > 1 and movable < 3 * (floors - 1):
		floors -= 1
	# A restroom pair on every floor upstairs (out of the classrooms).
	for f in range(1, floors):
		var cls := items.filter(func(i): return i.kind == "classroom")
		if cls.size() >= 4:
			items.erase(cls[0])
			items.erase(cls[1])
			items.append(_item("restroom", "Boys' restroom", 4.4, 5.2, "back", f))
			items.append(_item("restroom", "Girls' restroom", 4.4, 5.2, "back", f))
	# Which end the annexes go: the pool behind the gym end, the cafeteria the other.
	var pool_end := -1.0 if (not has.cafeteria or _rng.randf() < 0.75) else 1.0
	var caf_end := -pool_end if has.pool else (-1.0 if _rng.randf() < 0.5 else 1.0)
	var rows := {}
	for f in floors:
		rows["%d:front" % f] = []
		rows["%d:back" % f] = []
	var lobby := _item("lobby", "Lobby", 6.5, 8.0, "fixed")
	rows["0:front"].append(lobby)
	# Two-storey lobby: keep its footprint clear in the row upstairs.
	atrium = floors >= 2 and _rng.randf() < 0.6
	var hole_it := {kind = "atrium", label = "", w = lobby.w, where = "fixed", stretch = false}
	if atrium:
		rows["1:front"].append(hole_it)
	if floors >= 2:
		for f in floors:
			rows["%d:back" % f].append({kind = "stair", label = "West stair", w = STAIR_W, where = "fixed", stretch = false, end = -1.0})
			rows["%d:back" % f].append({kind = "stair", label = "East stair", w = STAIR_W, where = "fixed", stretch = false, end = 1.0})
	if has.pool:
		rows["0:back"].append({kind = "passage", label = "Pool passage", w = CW, where = "fixed", stretch = false, end = pool_end, annex = "pool"})
	if has.cafeteria:
		rows["0:back"].append({kind = "passage", label = "Cafeteria passage", w = CW, where = "fixed", stretch = false, end = caf_end, annex = "cafeteria"})
	var loose: Array = []
	for it: Dictionary in items:
		match it.where:
			"office": rows["0:front"].append(it)
			"back0": rows["0:back"].append(it)
			"back": rows["%d:back" % it.fl].append(it)
			_: loose.append(it)
	# Wings off the back (own dice): they take some of the rooms that could go anywhere.
	_plan_wings(loose, rows)
	# The rest go wherever the row is shortest, biggest first, so the rows come out even.
	loose.sort_custom(func(a, b): return a.w > b.w)
	var keys: Array = rows.keys()
	for it: Dictionary in loose:
		var best: String = keys[0]
		for k: String in keys:
			if _row_len(rows[k]) < _row_len(rows[best]) - 0.01:
				best = k
		rows[best].append(it)
	var order := {}
	for k: String in keys:
		order[k] = _order(k, rows[k])
	# Wings that would stretch the block far past what its own rooms need (the classrooms
	# that keep them apart along the back) go, the middle one first.
	var l_cap := _wing_cap(order)
	while not wings.is_empty() and _longest(order) > l_cap:
		_drop_wing(wings.back(), rows)
		for k: String in keys:
			if k.ends_with("back"):
				order[k] = _order(k, rows[k])
		l_cap = _wing_cap(order)
	# Block length: the longest row (the others stretch their rooms to match), long
	# enough that the pool's and the cafeteria's annexes don't collide.
	var L := 0.0
	for k: String in keys:
		L = maxf(L, _row_len(order[k]))
	L = maxf(L, 18.0)
	for _i in 14:
		for k: String in keys:
			_lay_row(order[k], L)
		if atrium and not _lay_split(order["1:front"], L, lobby.x0, lobby.x1):
			# The rooms upstairs don't fit round the void: an ordinary lobby after all.
			atrium = false
			order["1:front"].erase(hole_it)
			for it in order["1:front"].filter(func(i): return i.get("auto", false)):
				order["1:front"].erase(it)
			_lay_row(order["1:front"], L)
		var gap := _annex_gap(order["0:back"])
		var clash := _wing_clash(order["0:back"], order["0:front"])
		if gap >= 1.0 and clash <= 0.0:
			break
		if clash > 0.0 and (_i >= 6 or L + clash > l_cap):
			# The wings won't spread out however long the block gets: drop the last one.
			_drop_wing(wings.back(), order)
			continue
		L += maxf(1.0 - gap, clash) + 0.3
	_pin_wings(order, L)
	X0 = -L / 2.0
	X1 = L / 2.0
	var DF := _rng.randf_range(8.2, 9.5)
	var DB := _rng.randf_range(8.2, 9.5)
	Z1 = CW / 2.0 + DF
	Z0 = -CW / 2.0 - DB
	# Rooms.
	var halls: Array = []
	for f in floors:
		var h := _room_of("Hall (floor %d)" % (f + 1), "corridor", f, X0, X1, -CW / 2.0, CW / 2.0)
		halls.append(h)
	_special_classrooms(order, keys)
	var counters := {}
	for k: String in keys:
		var f := int(k.split(":")[0])
		var front := k.ends_with("front")
		for it: Dictionary in order[k]:
			if it.kind in ["atrium", "wing"]:
				continue
			var nm: String = it.label
			if it.kind in ["classroom", "science_lab"]:
				counters[f] = counters.get(f, 0) + 1
				nm = "%s %d%02d" % [it.label, f + 1, counters[f]]
			elif it.kind in ["restroom", "stair", "janitor", "storage"] and floors > 1:
				nm = "%s (floor %d)" % [it.label, f + 1]
			var r := _room_of(nm, it.kind, f, it.x0, it.x1, CW / 2.0 if front else Z0, Z1 if front else -CW / 2.0)
			it.room = r
			if it.get("filler", false):
				r.filler = true
			if it.has("annex"):
				r.annex = it.annex
				r.end = it.end
			if it.kind == "stair":
				r.end = it.end
			if it.kind == "lobby" and atrium:
				r.nb = 2
	_wing_rooms(halls, counters)
	_count_rooms()
	_specials(halls[0])
	# Doors.
	var by_kind := func(k: String) -> Dictionary:
		for r: Dictionary in plan:
			if r.kind == k:
				return r
		return {}
	var main_office: Dictionary = by_kind.call("main_office")
	var lobby_r: Dictionary = by_kind.call("lobby")
	for r: Dictionary in plan:
		if r.floor >= floors or r.get("special", false):
			continue
		_connect_room(r, r.get("hall", halls[r.floor]), lobby_r, main_office)
	_finish_plan()


## A room's way in: off its hall, or off the lobby / the main office.
func _connect_room(r: Dictionary, hall: Dictionary, lobby_r: Dictionary, main_office: Dictionary) -> void:
	match r.kind:
		"corridor":
			pass
		"principal":
			_connect(r, main_office if not main_office.is_empty() else lobby_r, "door", 0.95, _door("wood"))
		"main_office":
			_connect(r, lobby_r, "door", 0.95, _door("wood"))
			_connect(r, hall, "door", 0.95, _door("wood"))
		"lobby":
			_connect(r, hall, "open", minf(r.x1 - r.x0 - 1.2, 4.5), {head = 2.6}, (r.x0 + r.x1) / 2.0)
		"stair":
			_connect(r, hall, "open", 1.8, {head = 2.4}, (r.x0 + r.x1) / 2.0)
		"passage":
			_connect(r, hall, "open", CW - 0.4, {head = 2.6, edge = true}, (r.x0 + r.x1) / 2.0)
		"restroom", "janitor", "locker_room", "storage", "kitchen":
			_connect(r, hall, "door", 0.95, _door("steel"))
		_:
			_connect(r, hall, "door", 0.95, _door("wood"))


## The last of the plan: half of them mirrored, then the footprint.
func _finish_plan() -> void:
	# Half of them the other way round (the gym on the east end).
	if _rng.randf() < 0.5:
		_mirror = true
		_flip_plan()
	_measure()


## Every room and door the other way round (x -> -x), before the openings are resolved.
func _flip_plan() -> void:
	for cn: Dictionary in _conns:
		# (One in a wall along z keeps its place. In a block they've always been flipped too,
		# the odd hall's end door a foot to the other side: left alone, so old seeds stay put.)
		if not is_nan(cn.at) and (plan_type == "block" or _edge(cn.a, cn.b).get("axis", "z") == "z"):
			cn.at = -cn.at
	for r: Dictionary in plan:
		var a: float = r.x0
		r.x0 = -r.x1
		r.x1 = -a


## The footprint (and where the pool is, if there is one).
func _measure() -> void:
	_bounds = Rect2()
	for r: Dictionary in plan:
		if r.kind == "natatorium":
			var c := Vector2(r.x0 + r.x1, r.z0 + r.z1) / 2.0
			pool_rect = Rect2(c.x - POOL_L / 2.0, c.y - POOL_W / 2.0, POOL_L, POOL_W)
		var rc := Rect2(r.x0, r.z0, r.x1 - r.x0, r.z1 - r.z0)
		_bounds = rc if _bounds.size == Vector2.ZERO else _bounds.merge(rc)


## Lay out the main block's rows. Key "floor:front|back".
func _order(k: String, row: Array) -> Array:
	var f := int(k.split(":")[0])
	var out: Array = []
	if k == "0:front":
		var lobby: Dictionary = row.filter(func(i): return i.kind == "lobby")[0]
		var left: Array = row.filter(func(i): return i.kind == "principal") + row.filter(func(i): return i.kind == "main_office")
		var right: Array = row.filter(func(i): return i.kind in ["nurse", "counselor"])
		var rest: Array = row.filter(func(i): return not (i in left or i in right or i == lobby or i.kind == "wing"))
		_shuffle(rest)
		var lo: Array = []
		var hi: Array = []
		for it in rest:
			if _rng.randf() < 0.5:
				lo.append(it)
			else:
				hi.append(it)
		out = lo + left + [lobby] + right + hi
		if _rng.randf() < 0.5:
			out.reverse()
		var slots: Array = row.filter(func(i): return i.kind == "wing")
		if not slots.is_empty():
			# Wings out the front go at the ends, either side of the offices and the lobby.
			for sl: Dictionary in slots:
				if _wing(sl.wing).frac == 0.0:
					out.push_front(sl)
				else:
					out.push_back(sl)
		return out
	if k.ends_with("front"):
		out = row.filter(func(i): return i.kind != "wing")
		_shuffle(out)
		return out + row.filter(func(i): return i.kind == "wing")
	# Back rows: stairs at the ends, the annex passages next to them (the pool's
	# locker rooms in the block go by the gym, at the west end).
	var west: Array = []
	var east: Array = []
	var mid: Array = []
	var slots: Array = row.filter(func(i): return i.kind == "wing")
	var stairs_w := row.filter(func(i): return i.kind == "stair" and i.end < 0.0)
	var stairs_e := row.filter(func(i): return i.kind == "stair" and i.end > 0.0)
	for it: Dictionary in row:
		if it.kind in ["stair", "wing"]:
			continue
		if it.kind == "passage":
			(west if it.end < 0.0 else east).append(it)
		elif it.kind == "locker_room":
			west.append(it)
		else:
			mid.append(it)
	var wc: Array = mid.filter(func(i): return i.kind in ["restroom", "janitor"])
	var others: Array = mid.filter(func(i): return i.kind not in ["restroom", "janitor"])
	_shuffle(others)
	var at := _rng.randi_range(0, others.size())
	mid = others.slice(0, at) + wc + others.slice(at)
	if not slots.is_empty():
		mid = _slot_wings(mid, slots, west, east, f)
	out = stairs_w + west + mid + east + stairs_e
	return out


func _row_len(row: Array) -> float:
	var t := 0.0
	for it: Dictionary in row:
		t += it.w
	return t


## x0 / x1 for each piece of a row, stretching the flexible rooms to length L.
func _lay_row(row: Array, L: float) -> void:
	var slack := L - _row_len(row)
	var flex: Array = row.filter(func(i): return i.stretch)
	if flex.is_empty():
		flex = row.filter(func(i): return i.where != "fixed" or i.kind == "lobby")
	if flex.is_empty() and slack > 0.5:
		# Nothing in the row to stretch (just stairs): a storeroom fills it.
		var st := {kind = "storage", label = "Storage", w = 0.0, where = "any", stretch = true}
		row.insert(row.size() / 2, st)
		flex = [st]
	var x := -L / 2.0
	for it: Dictionary in row:
		var w: float = it.w + (slack / flex.size() if it in flex else 0.0)
		it.x0 = x
		it.x1 = x + w
		x += w


## Lay out the row over a two-storey lobby: the void stays exactly over the
## lobby (a0..a1), the rooms split either side of it, stretched or squeezed (to
## 85%) to fill. False if they can't fit.
func _lay_split(row: Array, L: float, a0: float, a1: float) -> bool:
	for it in row.filter(func(i): return i.get("auto", false)):
		row.erase(it)
	var hole_it: Dictionary = row.filter(func(i): return i.kind == "atrium")[0]
	hole_it.x0 = a0
	hole_it.x1 = a1
	var others: Array = row.filter(func(i): return i.kind != "atrium")
	others.sort_custom(func(a, b): return a.w > b.w)
	var sides: Array = [[[], -L / 2.0, a0 + L / 2.0], [[], a1, L / 2.0 - a1]]      # [items, start, length]
	var free: Array = [sides[0][2], sides[1][2]]
	for it: Dictionary in others:
		var k := 0 if free[0] >= free[1] else 1
		sides[k][0].append(it)
		free[k] -= it.w
	for sd: Array in sides:
		var items: Array = sd[0]
		var length: float = sd[2]
		if items.is_empty():
			if length < 0.5:
				continue
			var st := {kind = "storage", label = "Storage", w = length, where = "any", stretch = true, auto = true}
			row.append(st)
			items.append(st)
		var total := _row_len(items)
		var slack := length - total
		var flex: Array = items.filter(func(i): return i.stretch)
		if flex.is_empty():
			flex = items
		if slack < 0.0:
			var give := 0.0
			for it: Dictionary in flex:
				give += it.w * 0.15
			if -slack > give:
				return false
		var x: float = sd[1]
		for it: Dictionary in items:
			var w: float = it.w + (slack / flex.size() if it in flex else 0.0)
			it.x0 = x
			it.x1 = x + w
			x += w
	return true


## Space between the pool's locker rooms and the cafeteria, along x (INF if not both).
func _annex_gap(row: Array) -> float:
	var p: Array = row.filter(func(i): return i.get("annex", "") == "pool")
	var c: Array = row.filter(func(i): return i.get("annex", "") == "cafeteria")
	if p.is_empty() or c.is_empty():
		return INF
	var pp: Dictionary = p[0]
	var cc: Dictionary = c[0]
	if pp.end < 0.0:
		return cc.x0 - (pp.x1 + LOCKER_W)
	return (pp.x0 - LOCKER_W) - cc.x1


# ================================================================== wings

## How often each shape comes up (out of 100).
const WING_SHAPES := [["none", 28], ["L", 22], ["T", 14], ["U", 15], ["E", 7], ["courtyard", 14]]
## The rooms that move out of the block into a wing.
const WING_ROOMS := ["classroom", "science_lab", "art_room", "music_room", "computer_lab", "library"]
const COURT_GAP := 7.0           ## A courtyard is at least 23 ft across,
const WING_GAP := 4.0            ## two wings at least 13 ft apart.

var _wrng: RandomNumberGenerator


func _wing(i: int) -> Dictionary:
	for w: Dictionary in wings:
		if w.i == i:
			return w
	return {}


## The shape (own dice, so a school with none comes out as it did before wings), the
## wings' storeys and depths, the rooms that move into them, and a slot in each back
## row they go up through.
func _plan_wings(loose: Array, rows: Dictionary) -> void:
	wings = []
	wing_court = {}
	shape = "none"
	_wrng = RandomNumberGenerator.new()
	_wrng.seed = hash([layout_seed, "school wings"])
	var wr := _wrng
	var roll := wr.randi_range(0, 99)
	var acc := 0
	for e: Array in WING_SHAPES:
		acc += e[1]
		if roll < acc:
			shape = e[0]
			break
	if loose.size() < 6 and shape not in ["none", "L"]:
		shape = "L" if wr.randf() < 0.5 else "none"
	elif loose.size() < 10 and shape == "E":
		shape = "U"
	if shape == "none":
		return
	# Behind the block the pool and the cafeteria hang off the ends of the back row, so a
	# wing at an end with one of them goes out the front instead. A U is two wings out
	# the front (a forecourt round the entrance) or, with both back ends free, out the
	# back; three wings: the front pair and one out the back in the middle; a courtyard
	# is a back U closed by a block across the wings' ends.
	var annex_w: bool = not rows["0:back"].filter(func(it): return it.has("annex") and it.end < 0.0).is_empty()
	var annex_e: bool = not rows["0:back"].filter(func(it): return it.has("annex") and it.end > 0.0).is_empty()
	var spots: Array = []                # [frac, front]
	match shape:
		"L":
			var fr := 0.0 if wr.randf() < 0.5 else 1.0
			var free: bool = not (annex_w if fr == 0.0 else annex_e)
			spots = [[fr, not free or wr.randf() < 0.3]]
		"T":
			spots = [[0.5, false]]
		"U":
			var back: bool = not annex_w and not annex_e and wr.randf() < 0.5
			spots = [[0.0, not back], [1.0, not back]]
		"E":
			spots = [[0.0, true], [1.0, true], [0.5, false]]
		"courtyard":
			spots = [[0.0, false], [1.0, false]]
	# Wings are two storeys at most (like most additions), so a big school doesn't double.
	var top := mini(floors, 2)
	var tall := wr.randi_range(1, top)
	# Single-loaded wings (rooms down one side, the hall along the other with windows)
	# are half as wide: most of the time round a courtyard or between wings.
	var single := wr.randf() < (0.3 if spots.size() == 1 else 0.7)
	var inward := wr.randf() < 0.5         # a front pair's rooms face the forecourt
	for i in spots.size():
		var wf: int = tall if (shape == "courtyard" or wr.randf() < 0.55) else wr.randi_range(1, top)
		var fr: float = spots[i][0]
		var w := {i = i, frac = fr, front = spots[i][1], floors = wf, dw = wr.randf_range(8.2, 9.5), de = wr.randf_range(8.2, 9.5), rows = {}, halls = [], length = 0.0, slot = {}}
		if single:
			# Out the back the rooms keep away from the pool or the cafeteria if one's out
			# there (else they go on the outside); out the front, either way.
			var keep_west: bool
			if fr == 0.5:
				keep_west = wr.randf() < 0.5
			elif w.front:
				keep_west = (fr == 0.0) != inward
			else:
				keep_west = (fr == 0.0 and not annex_w) or (fr == 1.0 and annex_e)
			if keep_west:
				w.de = 0.0
			else:
				w.dw = 0.0
		for f in wf:
			w.rows[f] = [[], []]
		wings.append(w)
	if shape == "courtyard":
		# The back block across the wings' ends is one storey (it closes the court, no more).
		wing_court = {floors = 1, halls = [], rows = {}, depth = wr.randf_range(8.2, 9.5)}
		for f in 1:
			wing_court.rows[f] = []
	# A two-storey lobby and wings out the front upstairs don't mix: an ordinary lobby.
	if atrium and not wings.filter(func(w): return w.front and w.floors > 1).is_empty():
		atrium = false
		for it in rows["1:front"].filter(func(i): return i.kind == "atrium"):
			rows["1:front"].erase(it)
	# Some of the rooms that could go anywhere move out, leaving the block's rows two each.
	var bins: Array = []
	for w: Dictionary in wings:
		for f in w.floors:
			if w.dw > 0.0:
				bins.append(w.rows[f][0])
			if w.de > 0.0:
				bins.append(w.rows[f][1])
	if not wing_court.is_empty():
		for f in wing_court.floors:
			bins.append(wing_court.rows[f])
	var keep := 2 * (2 * floors - 1)
	var movable: Array = loose.filter(func(i): return i.kind in WING_ROOMS)
	_shuffle(movable, wr)
	var take := clampi(int(loose.size() * wr.randf_range(0.35, 0.55)), 0, maxi(0, loose.size() - keep))
	for it: Dictionary in movable.slice(0, take):
		loose.erase(it)
		var best: Array = bins[0]
		for b: Array in bins:
			if _row_len(b) < _row_len(best) - 0.01:
				best = b
		best.append(it)
	# Every side of a wing has at least two rooms (more classrooms if it's short).
	for b: Array in bins:
		while b.size() < 2:
			b.append(_wing_classroom())
	for w: Dictionary in wings:
		for f in w.floors:
			rows["%d:%s" % [f, "front" if w.front else "back"]].append({kind = "wing", label = "", w = CW, where = "fixed", stretch = false, wing = w.i})


func _wing_classroom() -> Dictionary:
	return {kind = "classroom", label = "Room", w = _wrng.randf_range(7.6, 9.2), where = "any", fl = 0, stretch = true}


## A room to fill the back row where a wing needs keeping clear of an annex (the
## hospital and the others give their own).
func _wing_filler() -> Dictionary:
	return _wing_classroom()


## Where the slots go in the ground floor's back row: an end wing far enough in that its
## rooms clear the pool's locker rooms or the cafeteria, a middle one halfway along.
## Upstairs they go anywhere for now (_pin_wings lines them up over the ground floor's).
func _slot_wings(mid: Array, slots: Array, west: Array, east: Array, f: int) -> Array:
	var out := mid.duplicate()
	if f > 0:
		return out + slots
	var order := slots.duplicate()
	order.sort_custom(func(a, b): return _wing(a.wing).frac < _wing(b.wing).frac)
	# Where each would come by the row as it is (in its rooms' own widths).
	var total := _row_len(out)
	var seq: Array = []                  # [slot, wanted distance from the row's start]
	for sl: Dictionary in order:
		seq.append([sl, _wing(sl.wing).frac * total])
	var rooms := out.duplicate()
	out.clear()
	var a := 0.0
	for e: Array in seq:
		while not rooms.is_empty() and a + rooms[0].w / 2.0 <= e[1]:
			a += rooms[0].w
			out.append(rooms.pop_front())
		out.append(e[0])
	out.append_array(rooms)
	# Room enough between them: past an annex at either end, and between two wings
	# their rooms plus a gap. Classrooms fill whatever's short (they stretch, so a
	# longer block pulls the wings further apart).
	var gap := COURT_GAP if shape == "courtyard" else WING_GAP
	var cuts: Array = [-1]
	for i in out.size():
		if out[i].kind == "wing":
			cuts.append(i)
	cuts.append(out.size())
	var adds: Array = []                 # [index to insert before, width short]
	for k in range(cuts.size() - 1):
		var i0: int = cuts[k]
		var i1: int = cuts[k + 1]
		var have := 0.0
		for i in range(i0 + 1, i1):
			have += out[i].w
		var need := 0.0
		if i0 < 0 and i1 < out.size():
			need = _annex_reach(west, _wing(out[i1].wing).dw)
		elif i1 >= out.size() and i0 >= 0:
			need = _annex_reach(east, _wing(out[i0].wing).de)
		elif i0 >= 0 and i1 < out.size():
			need = _wing(out[i0].wing).de + _wing(out[i1].wing).dw + gap
		if need > have + 0.01:
			adds.append([i1, need - have])
	adds.reverse()
	for ad: Array in adds:
		var short: float = ad[1]
		if short < 3.0:
			# Just a little short: a storeroom that stretches does it.
			out.insert(ad[0], {kind = "storage", label = "Storage", w = maxf(short, 2.4), where = "any", stretch = true, filler = true})
			continue
		while short > 0.01:
			var c := _wing_filler()
			c.filler = true
			out.insert(ad[0], c)
			short -= c.w
	return out


## How far in from an annex passage a wing's rooms have to start.
func _annex_reach(end_items: Array, d: float) -> float:
	for it: Dictionary in end_items:
		match it.get("annex", ""):
			"pool": return LOCKER_W + d + 0.6
			"cafeteria": return d + 0.6
	return 0.0


func _index_after(list: Array, need: float) -> int:
	var i := 0
	var a := 0.0
	while i < list.size() and a < need - 0.01:
		a += list[i].w
		i += 1
	return i


## How much longer the block has to be before the wings clear each other and the
## annexes (0 if they do).
func _wing_clash(row0: Array, front0: Array = []) -> float:
	if wings.is_empty():
		return 0.0
	var need := 0.0
	for fam: Array in [[row0, false], [front0, true]]:
		var row: Array = fam[0]
		var spans: Array = []
		for w: Dictionary in wings:
			if w.front != fam[1]:
				continue
			var sl: Array = row.filter(func(i): return i.kind == "wing" and i.wing == w.i)
			if sl.is_empty():
				continue
			spans.append(Vector2(sl[0].x0 - w.dw, sl[0].x1 + w.de))
		spans.sort_custom(func(a, b): return a.x < b.x)
		var gap := COURT_GAP if (shape == "courtyard" or fam[1]) else WING_GAP
		for i in range(1, spans.size()):
			need = maxf(need, gap - (spans[i].x - spans[i - 1].y))
		if fam[1]:
			continue
		for it: Dictionary in row:
			if not it.has("annex"):
				continue
			var res: Vector2
			if it.annex == "pool":
				res = Vector2(minf(it.x0 - LOCKER_W, it.x1 + LOCKER_W - NAT_L), it.x1 + LOCKER_W) if it.end < 0.0 else Vector2(it.x0 - LOCKER_W, maxf(it.x1 + LOCKER_W, it.x0 - LOCKER_W + NAT_L))
			else:
				res = Vector2(it.x0 - 40.0, it.x1) if it.end < 0.0 else Vector2(it.x0, it.x1 + 40.0)
			for sp: Vector2 in spans:
				var over := minf(sp.y, res.y) - maxf(sp.x, res.x) + 0.6
				if over > 0.0:
					need = maxf(need, over)
	return need


func _longest(order: Dictionary) -> float:
	var L := 0.0
	for k: String in order:
		L = maxf(L, _row_len(order[k]))
	return L


## How long the block may get with its wings: about a third longer than its own rooms
## would make it.
func _wing_cap(order: Dictionary) -> float:
	var L := 18.0
	for k: String in order:
		L = maxf(L, _row_len(order[k].filter(func(i): return i.kind != "wing" and not i.get("filler", false))))
	return L * 1.45 + 6.0


func _drop_wing(w: Dictionary, order: Dictionary) -> void:
	for k: String in order:
		for it in order[k].filter(func(i): return i.kind == "wing" and i.wing == w.i):
			order[k].erase(it)
	wings.erase(w)
	wing_court = {}
	match wings.size():
		0: shape = "none"
		1: shape = "T" if wings[0].frac == 0.5 else "L"
		2: shape = "U"


## Line the wings' slots up the storeys over the ground floor's. If a storey's row won't
## fit round them, the wings stop a storey lower.
func _pin_wings(order: Dictionary, L: float) -> void:
	if wings.is_empty():
		return
	for w: Dictionary in wings:
		var fam := "front" if w.front else "back"
		w.slot = order["0:" + fam].filter(func(i): return i.kind == "wing" and i.wing == w.i)[0]
	for f in range(1, floors):
		var ok := true
		for fam in ["back", "front"]:
			var here := wings.filter(func(w): return w.floors > f and (w.front == (fam == "front")))
			if not here.is_empty() and not _lay_pinned(order["%d:%s" % [f, fam]], L, here):
				ok = false
		if ok:
			continue
		for w: Dictionary in wings:
			w.floors = mini(w.floors, f)
		if not wing_court.is_empty():
			wing_court.floors = mini(wing_court.floors, f)
		for g in range(f, floors):
			for fam in ["back", "front"]:
				var row: Array = order["%d:%s" % [g, fam]]
				for it in row.filter(func(i): return i.kind == "wing" or i.get("auto", false)):
					row.erase(it)
				_lay_row(row, L)
		break


## Lay a row round fixed slots: the rooms keep their order and fall into the gaps
## between the slots by where they'd come along the row, then stretch (or squeeze to
## 85%) to fill each gap. False if they can't.
func _lay_pinned(row: Array, L: float, here: Array) -> bool:
	for it in row.filter(func(i): return i.get("auto", false)):
		row.erase(it)
	var pins: Array = []
	for w: Dictionary in here:
		pins.append({slot = row.filter(func(i): return i.kind == "wing" and i.wing == w.i)[0], x0 = w.slot.x0, x1 = w.slot.x1})
	pins.sort_custom(func(a, b): return a.x0 < b.x0)
	var rest: Array = row.filter(func(i): return i.kind != "wing")
	var segs: Array = []
	var cur := -L / 2.0
	for p: Dictionary in pins:
		segs.append(Vector2(cur, p.x0))
		cur = p.x1
	segs.append(Vector2(cur, L / 2.0))
	var avail := 0.0
	for sg: Vector2 in segs:
		avail += maxf(0.0, sg.y - sg.x)
	var total := _row_len(rest)
	var buckets: Array = []
	for sg in segs:
		buckets.append([])
	var a := 0.0
	for it: Dictionary in rest:
		var t: float = (a + it.w / 2.0) / total * avail if total > 0.0 else 0.0
		a += it.w
		var k := 0
		var c := 0.0
		while k < segs.size() - 1 and t > c + (segs[k].y - segs[k].x):
			c += segs[k].y - segs[k].x
			k += 1
		buckets[k].append(it)
	for k in segs.size():
		var items: Array = buckets[k]
		var length: float = segs[k].y - segs[k].x
		if length < 0.0:
			return false
		var flex: Array = items.filter(func(i): return i.stretch)
		var slack := length - _row_len(items)
		if flex.is_empty() and slack > 1.8:
			# Room for a storeroom (wide enough for its door).
			var st := {kind = "storage", label = "Storage", w = 0.0, where = "any", stretch = true, auto = true}
			items.insert(items.size() if k == 0 else (0 if k == segs.size() - 1 else items.size() / 2), st)
			flex = [st]
		elif flex.is_empty():
			# A little over or short: the rooms that aren't stairs or stations take it up.
			flex = items.filter(func(i): return i.kind not in ["stair", "nurse_station"])
			if flex.is_empty():
				flex = items.filter(func(i): return i.kind != "stair")
			if flex.is_empty() and absf(slack) > 0.05:
				return false
		if slack < 0.0:
			var give := 0.0
			for it: Dictionary in flex:
				give += it.w * 0.15
			if -slack > give:
				return false
		var x: float = segs[k].x
		for it: Dictionary in items:
			var w: float = it.w + (slack / flex.size() if it in flex else 0.0)
			it.x0 = x
			it.x1 = x + w
			x += w
	row.clear()
	for k in segs.size():
		row.append_array(buckets[k])
		if k < pins.size():
			pins[k].slot.x0 = pins[k].x0
			pins[k].slot.x1 = pins[k].x1
			row.append(pins[k].slot)
	return true


## How long each wing is (its longest side; round a courtyard, both the same) and where
## its rooms come along it (x0 / x1 along the wing). Returns the longest.
func _lay_wings() -> float:
	var longest := 0.0
	for w: Dictionary in wings:
		w.length = 12.0
		for f in w.floors:
			for side in 2:
				w.length = maxf(w.length, _row_len(w.rows[f][side]))
		longest = maxf(longest, w.length)
	if not wing_court.is_empty():
		for w: Dictionary in wings:
			w.length = longest
	for w: Dictionary in wings:
		for f in w.floors:
			for side in 2:
				if not w.rows[f][side].is_empty():
					_lay_row(w.rows[f][side], w.length)
	return longest


## Spread the wings out (a longer block, or one fewer wing if it would get too long),
## then line their slots up the storeys. Returns the block's length.
func _settle_wings(rows: Dictionary, keys: Array, L: float) -> float:
	if wings.is_empty():
		return L
	var l_cap := _wing_cap(rows)
	while not wings.is_empty() and _longest(rows) > l_cap:
		_drop_wing(wings.back(), rows)
	for _i in 12:
		var clash := _wing_clash(rows["0:back"])
		if clash <= 0.0:
			break
		if _i >= 6 or L + clash > l_cap:
			_drop_wing(wings.back(), rows)
		else:
			L += clash + 0.3
		for k: String in keys:
			_lay_row(rows[k], L)
	_pin_wings(rows, L)
	return L


## After a map mirrors its rows (x -> -x) before the rooms are made: each wing's west
## side becomes its east (depths and room lists swap).
func _mirror_wings() -> void:
	for w: Dictionary in wings:
		var t: float = w.dw
		w.dw = w.de
		w.de = t
		for f: int in w.rows:
			w.rows[f] = [w.rows[f][1], w.rows[f][0]]


func _wing_label(it: Dictionary, f: int, counters: Dictionary) -> String:
	var nm: String = it.label
	if it.kind in ["classroom", "science_lab"]:
		counters[f] = counters.get(f, 0) + 1
		nm = "%s %d%02d" % [it.label, f + 1, counters[f]]
	elif it.kind in ["restroom", "stair", "janitor", "storage"] and floors > 1:
		nm = "%s (floor %d)" % [it.label, f + 1]
	return nm


## The wings' halls (through the back row to the block's hall) and rooms down both
## sides, and the courtyard's back block across their ends.
func _wing_rooms(halls: Array, counters: Dictionary) -> void:
	if wings.is_empty():
		return
	var longest := _lay_wings()
	for w: Dictionary in wings:
		var sx0: float = w.slot.x0
		var sx1: float = w.slot.x1
		var L: float = w.length
		var letter := String.chr(65 + w.i)
		for f in w.floors:
			var h := _room_of("Hall, wing %s (floor %d)" % [letter, f + 1], "corridor", f, sx0, sx1, CW / 2.0 if w.front else Z0 - L, Z1 + L if w.front else -CW / 2.0)
			h.wing = w.i
			w.halls.append(h)
			_connect(h, halls[f], "open", CW - 0.4, {head = 2.6, edge = true}, (sx0 + sx1) / 2.0)
			for side in 2:
				var row: Array = w.rows[f][side]
				for it: Dictionary in row:
					var x0: float = sx0 - w.dw if side == 0 else sx1
					var x1: float = sx0 if side == 0 else sx1 + w.de
					var z0: float = Z1 + (it.x0 + L / 2.0) if w.front else Z0 - (it.x1 + L / 2.0)
					var z1: float = Z1 + (it.x1 + L / 2.0) if w.front else Z0 - (it.x0 + L / 2.0)
					var r := _room_of(_wing_label(it, f, counters), it.kind, f, x0, x1, z0, z1)
					r.hall = h
					r.wing = w.i
					if it.has("variant"):
						r.variant = it.variant
					it.room = r
	if wing_court.is_empty() or wings.size() < 2:
		wing_court = {}
		return
	var ws := wings.duplicate()
	ws.sort_custom(func(p, q): return p.slot.x0 < q.slot.x0)
	var A: Dictionary = ws[0]
	var B: Dictionary = ws[ws.size() - 1]
	var zc: float = Z0 - longest
	var cx0: float = A.slot.x0 - A.dw
	var cx1: float = B.slot.x1 + B.de
	var span := cx1 - cx0
	for f in wing_court.floors:
		var h := _room_of("Hall, back (floor %d)" % (f + 1), "corridor", f, cx0, cx1, zc - CW, zc)
		h.wing = -1
		h.court = true
		wing_court.halls.append(h)
		for w: Dictionary in [A, B]:
			_connect(h, w.halls[f], "open", CW - 0.4, {head = 2.6, edge = true}, (w.slot.x0 + w.slot.x1) / 2.0)
		var row: Array = wing_court.rows[f]
		while row.is_empty() or span / row.size() > 11.0:
			row.append(_wing_filler())
		_lay_row(row, span)
		for it: Dictionary in row:
			var r := _room_of(_wing_label(it, f, counters), it.kind, f, (cx0 + cx1) / 2.0 + it.x0, (cx0 + cx1) / 2.0 + it.x1, zc - CW - wing_court.depth, zc - CW)
			r.hall = h
			r.wing = -1
			if it.has("variant"):
				r.variant = it.variant
			it.room = r


# ================================================================== ring plans

const CORE_MIN := 2.4            ## Narrowest room a leftover becomes.


func _roll_plan(odds: Dictionary, what: String) -> String:
	if want_plan != "":
		return want_plan
	var pr := RandomNumberGenerator.new()
	pr.seed = hash([layout_seed, what])
	var total := 0
	for k: String in odds:
		total += int(odds[k])
	var roll := pr.randi() % total
	for k: String in odds:
		roll -= int(odds[k])
		if roll < 0:
			return k
	return "block"


## Lay out a ring's frame round x = 0: the front row, the front hall, the core between two
## cross halls (its pieces `cores` wide, another cross hall between each two unless the
## middle one is the commons), the back hall, the back row. `ends`: the widths of the rooms
## outside the end cross halls (0: the cross hall is on the outside wall). Sets X0..Z1.
func _ring_frame(ends: Array, cores: Array, hole: int, depth: float, front: float, back: float) -> void:
	var L: float = ends[0] + ends[1] + 2.0 * CW
	for w: float in cores:
		L += w
	if hole < 0:
		L += CW * (cores.size() - 1)
	X0 = -L / 2.0
	X1 = L / 2.0
	Z1 = CW / 2.0 + front
	var zc1 := -CW / 2.0
	var zc0 := zc1 - depth
	Z0 = zc0 - CW - back
	ring = {depth = depth, zc0 = zc0, zc1 = zc1, zb0 = zc0 - CW, zb1 = zc0, cross = [], segs = [], ends = ends, hole = hole, halls_b = [], crosses = []}
	var x: float = X0 + ends[0]
	ring.cross.append([x, x + CW])
	x += CW
	for i in cores.size():
		ring.segs.append([x, x + cores[i]])
		x += cores[i]
		if i == cores.size() - 1 or hole < 0:
			ring.cross.append([x, x + CW])
			x += CW


## A storey's halls: the front one, the back one, and the cross halls joining them.
func _ring_halls(f: int, label := "Hall") -> Array:
	var tag := " (floor %d)" % (f + 1) if floors > 1 else ""
	var a := _room_of("%s%s" % [label, tag], "corridor", f, X0, X1, ring.zc1, CW / 2.0)
	var b := _room_of("Back %s%s" % [label.to_lower(), tag], "corridor", f, X0, X1, ring.zb0, ring.zb1)
	b.wing = -1
	b.loop = "back"
	ring.halls_b.append(b)
	var cs: Array = []
	for i in ring.cross.size():
		var c: Array = ring.cross[i]
		var r := _room_of("Cross %s %s%s" % [label.to_lower(), String.chr(65 + i), tag], "corridor", f, c[0], c[1], ring.zc0, ring.zc1)
		r.wing = -1
		r.loop = "cross"
		r.cross = true
		for h: Dictionary in [a, b]:
			_connect(r, h, "open", CW - 0.4, {head = 2.6, edge = true}, (c[0] + c[1]) / 2.0)
		cs.append(r)
	ring.crosses.append(cs)
	return [a, b, cs]


## Fill a..b along x: `first` at its start and `last` at its end (stretched only if there's
## nothing else), in between the `wanted` rooms that fit (taken off the list), then fillers;
## what's left over is shared out, or becomes a storeroom if it's big enough to be one.
## Returns the items in order with x0 / x1 set.
func _fill_run(a: float, b: float, first: Array, last: Array, wanted: Array, more: Callable) -> Array:
	var left := b - a
	for it: Dictionary in first + last:
		left -= it.w
	var mid: Array = []
	for it: Dictionary in wanted.duplicate():
		if it.w <= left + 0.01:
			mid.append(it)
			wanted.erase(it)
			left -= it.w
	var misses := 0
	while left > CORE_MIN and misses < 10:
		var it: Dictionary = more.call()
		if it.kind == "storage" and mid.any(func(m): return m.kind == "storage"):
			misses += 1                   # one storeroom a run is plenty
			continue
		if it.w <= left + 0.01:
			mid.append(it)
			left -= it.w
		else:
			misses += 1
	_shuffle(mid)
	if left >= CORE_MIN + 0.4 and not mid.any(func(m): return m.kind == "storage"):
		mid.insert(0 if _rng.randf() < 0.5 else mid.size(), {kind = "storage", label = "Storage", w = minf(left, 3.6), where = "any", stretch = true})
		left -= minf(left, 3.6)
	var out: Array = first + mid + last
	# The slack goes to the rooms that can take it, in proportion to their size.
	var flex: Array = mid.filter(func(i): return i.kind != "stair")
	if flex.is_empty():
		flex = out.filter(func(i): return i.kind not in ["stair", "passage"])
	var total := 0.0
	for it: Dictionary in flex:
		total += it.w
	var x := a
	for it: Dictionary in out:
		var w: float = it.w + (left * it.w / total if it in flex else 0.0)
		it.x0 = x
		it.x1 = x + w
		x += w
	if not out.is_empty():
		out.back().x1 = b
	return out


func _stair_item(end: float) -> Dictionary:
	return {kind = "stair", label = "West stair" if end < 0.0 else "East stair", w = STAIR_W, where = "fixed", stretch = false, end = end}


## Make the rooms of a laid-out run, from z0 to z1 on storey f, off `hall`.
func _make_run(items: Array, f: int, z0: float, z1: float, hall: Dictionary, counters: Dictionary) -> Array:
	var out: Array = []
	for it: Dictionary in items:
		if it.kind == "atrium":
			continue
		var r := _room_of(_wing_label(it, f, counters), it.kind, f, it.x0, it.x1, z0, z1)
		r.hall = hall
		for k: String in ["end", "annex", "variant"]:
			if it.has(k):
				r[k] = it[k]
		it.room = r
		out.append(r)
	return out


## The commons itself: the open piece of the core, `nb` storeys tall, with openings onto both halls.
func _make_commons(nm: String, nb: int, ha: Dictionary, hb: Dictionary) -> Dictionary:
	var s: Array = ring.segs[ring.hole]
	var c := _room_of(nm, "commons", 0, s[0], s[1], ring.zc0, ring.zc1, nb)
	c.hall = ha
	var w: float = s[1] - s[0]
	var n := maxi(2, int(w / 5.5))
	var ow := minf(3.8, w / n - 0.9)
	for h: Dictionary in [ha, hb]:
		for i in n:
			_conns.append({a = c, b = h, kind = "open", w = ow, door = {head = 2.6}, at = s[0] + w * (i + 0.5) / n})
	return c


# ------------------------------------------------------------------ the school's

## Rooms that want daylight (the outside rows) and ones that don't mind having none.
func _ring_wants() -> Array:
	var lit: Array = []
	if _rng.randf() < 0.6:
		lit.append(_item("library", "Library", 12.0, 15.0))
	for i in _rng.randi_range(1, 1 + floors):
		lit.append(_item("science_lab", "Science lab", 9.0, 10.5))
	if _rng.randf() < 0.75:
		lit.append(_item("art_room", "Art room", 8.5, 10.0))
	var dark: Array = []
	if _rng.randf() < 0.75:
		dark.append(_item("computer_lab", "Computer lab", 8.0, 9.5))
	if _rng.randf() < 0.7:
		dark.append(_item("music_room", "Music room", 8.0, 10.0))
	dark.append(_item("teachers_lounge", "Teachers' lounge", 5.5, 7.0))
	_shuffle(lit)
	_shuffle(dark)
	return [lit, dark]


func _core_more() -> Dictionary:
	var roll := _rng.randf()
	if roll < 0.3:
		return _item("storage", "Storage", 2.6, 3.6)
	if roll < 0.5:
		return _item("computer_lab", "Computer lab", 7.0, 9.0)
	return _item("classroom", "Room", 7.4, 9.0)


func _lit_more() -> Dictionary:
	return _item("classroom", "Room", 7.6, 9.2)


## A loop: classrooms round the outside of two halls, a core of inside rooms (restrooms,
## labs, the lounge, stores) between them, cross halls at both ends and through the middle
## of a long one. Or the same round a commons: a two-storey open hall where the school eats,
## its doors straight ahead through the lobby, the upstairs halls looking down into it.
func _plan_ring_school() -> void:
	wings = []
	wing_court = {}
	shape = "none"
	atrium = false
	var commons := plan_type == "commons"
	var roll := _rng.randf()
	floors = 1 if roll < 0.25 else (2 if roll < 0.8 else 3)
	has = {gym = _rng.randf() < 0.75, auditorium = _rng.randf() < 0.4, cafeteria = not commons and _rng.randf() < 0.75,
		pool = false, lockers = false, fieldhouse = false}
	has.pool = has.gym and not has.cafeteria and _rng.randf() < 0.4
	has.lockers = has.pool
	has.fieldhouse = has.gym and floors < 3 and _rng.randf() < 0.25
	var ends: Array = [0.0, 0.0]
	for i in 2:
		if _rng.randf() < (0.35 if commons else 0.55):
			ends[i] = _rng.randf_range(7.6, 9.0)
	var cores: Array
	if commons:
		cores = [_rng.randf_range(10.8, 12.6), _rng.randf_range(13.0, 19.0), _rng.randf_range(10.8, 12.6)]
	elif floors < 3 and _rng.randf() < 0.55:
		cores = [_rng.randf_range(13.0, 16.5), _rng.randf_range(11.5, 15.0)]
	else:
		cores = [_rng.randf_range(20.0, 27.0)]
	_ring_frame(ends, cores, 1 if commons else -1, _rng.randf_range(11.0, 14.5) if commons else _rng.randf_range(8.2, 9.8),
		_rng.randf_range(8.2, 9.5), _rng.randf_range(8.2, 9.5))
	_end_z0 = ring.zc1 - 9.0
	var stair_far := floors >= 2 and _rng.randf() < 0.5      # the east stair off the back hall, not the front
	# The front row: the lobby (facing the commons, if there is one), the offices beside it.
	var lw := _rng.randf_range(6.5, 8.0)
	var cx := 0.0
	if commons:
		cx = (ring.segs[1][0] + ring.segs[1][1]) / 2.0
	else:
		cx = _rng.randf_range(-0.15, 0.15) * (X1 - X0)
	var lobby_it := {kind = "lobby", label = "Lobby", w = lw, where = "fixed", stretch = true, x0 = cx - lw / 2.0, x1 = cx + lw / 2.0}
	atrium = floors >= 2 and _rng.randf() < 0.5
	var wants := _ring_wants()
	var lit: Array = wants[0]
	var dark: Array = wants[1]
	var runs: Array = []              # [items, floor, row ("front", "back", "core", "end0", "end1")]
	for f in floors:
		if f == 0:
			var near: Array = [_item("nurse", "Nurse", 4.0, 5.0)]
			if _rng.randf() < 0.7:
				near.append(_item("counselor", "Counselor", 3.6, 4.2))
			runs.append([_fill_run(X0, lobby_it.x0, [], [_item("principal", "Principal's office", 4.0, 4.8), _item("main_office", "Main office", 6.0, 7.5)], lit, _lit_more), f, "front"])
			runs.append([[lobby_it], f, "front"])
			runs.append([_fill_run(lobby_it.x1, X1, near, [], lit, _lit_more), f, "front"])
		elif f == 1 and atrium:
			runs.append([_fill_run(X0, lobby_it.x0, [], [], lit, _lit_more), f, "front"])
			runs.append([_fill_run(lobby_it.x1, X1, [], [], lit, _lit_more), f, "front"])
		else:
			runs.append([_fill_run(X0, X1, [], [], lit, _lit_more), f, "front"])
		# The back row: the way through to the pool (behind the gym end) or the cafeteria.
		var b0: Array = []
		var b1: Array = []
		if f == 0 and has.pool:
			b0.append({kind = "passage", label = "Pool passage", w = CW, where = "fixed", stretch = false, end = -1.0, annex = "pool"})
		if f == 0 and has.cafeteria:
			b1.append({kind = "passage", label = "Cafeteria passage", w = CW, where = "fixed", stretch = false, end = 1.0, annex = "cafeteria"})
		if stair_far:
			b1.append(_stair_item(1.0))
		runs.append([_fill_run(X0, X1, b0, b1, lit, _lit_more), f, "back"])
		# The core.
		for i in ring.segs.size():
			if i == ring.hole:
				continue
			var s: Array = ring.segs[i]
			var c0: Array = []
			var c1: Array = []
			if i == 0:
				if floors >= 2:
					c0.append(_stair_item(-1.0))
				c0.append(_item("restroom", "Boys' restroom", 3.4, 3.7))
				c0.append(_item("restroom", "Girls' restroom", 3.4, 3.7))
			if i == ring.segs.size() - 1 and floors >= 2 and not stair_far:
				c1.append(_stair_item(1.0))
			if commons and f == 0 and i == 2:
				c0.append(_item("kitchen", "Kitchen", 6.6, 7.4))
			runs.append([_fill_run(s[0], s[1], c0, c1, dark, _core_more), f, "core"])
		for i in 2:
			if ends[i] > 0.0:
				var e0: float = X0 if i == 0 else X1 - ends[1]
				runs.append([_fill_run(e0, e0 + ends[i], [], [], [], func(): return _item("classroom", "Room", ends[i], ends[i])), f, "end%d" % i])
	var order := {}
	for i in runs.size():
		order[str(i)] = runs[i][0]
	_special_classrooms(order, order.keys())
	# Rooms.
	var halls: Array = []
	for f in floors:
		halls.append(_ring_halls(f))
	var counters := {}
	var lobby_r: Dictionary = {}
	var office_r: Dictionary = {}
	for e: Array in runs:
		var f: int = e[1]
		var ha: Dictionary = halls[f][0]
		var hb: Dictionary = halls[f][1]
		match e[2]:
			"front":
				for r: Dictionary in _make_run(e[0], f, CW / 2.0, Z1, ha, counters):
					if r.kind == "lobby":
						lobby_r = r
						r.nb = 2 if atrium else 1
					elif r.kind == "main_office":
						office_r = r
			"back":
				_make_run(e[0], f, Z0, ring.zb0, hb, counters)
			"core":
				for r: Dictionary in _make_run(e[0], f, ring.zc0, ring.zc1, ha, counters):
					# Inside rooms open onto either hall; some of the bigger ones onto both.
					if r.kind != "stair" and _rng.randf() < 0.5:
						r.hall = hb
					r.through = r.kind in ["classroom", "computer_lab", "music_room", "teachers_lounge", "kitchen"] and _rng.randf() < 0.55
			_:
				var k := int(String(e[2]).right(1))
				_make_run(e[0], f, ring.zc0, ring.zc1, halls[f][2][0 if k == 0 else halls[f][2].size() - 1], counters)
	var cm: Dictionary = {}
	if commons:
		cm = _make_commons("Commons", 2, halls[0][0], halls[0][1])
	_count_rooms()
	_specials(halls[0][0])
	for r: Dictionary in plan:
		if r.get("special", false) or r.kind in ["corridor", "commons"]:
			continue
		_connect_room(r, r.hall, lobby_r, office_r)
		if r.get("through", false):
			_connect(r, halls[r.floor][0] if r.hall == halls[r.floor][1] else halls[r.floor][1], "door", 0.95, _door("steel" if r.kind == "kitchen" else "wood"))
		if r.kind == "kitchen" and not cm.is_empty():
			_connect(r, cm, "door", 0.95, _door("steel"))
	_finish_plan()


## The commons: lunch tables one side of a clear way through from the lobby, benches,
## planters and the trophy cases round the walls, banners up high, the serving line by the kitchen.
func _commons(r: Dictionary) -> void:
	var kit_side := ""
	for q: Dictionary in plan:
		if q.kind == "kitchen":
			var s := _edge(r, q)
			if not s.is_empty():
				kit_side = s.side_a
	var board := kit_side if kit_side != "" else "xmax"
	if kit_side != "":
		_place(r, "serving_line", minf(4.5, r.z1 - r.z0 - 4.0), 0.7, {sides = [kit_side]})
	_grid_of(r, board, "lunch_table", 3.0, 1.6, 3.9, 2.8, 2.6, 2.2, 1.9)
	var far := _opposite(board)
	_place(r, "trophy_case", 2.4, 0.5, {sides = [far], tall = true})
	_place(r, "vending_machine", 0.95, 0.85, {sides = [far], tall = true})
	_place(r, "vending_machine", 0.95, 0.85, {sides = [far], tall = true})
	_place(r, "display_case", 1.6, 0.5, {sides = [far, board], tall = true})
	for k in 3:
		_place(r, "plant", 0.6, 0.6, {})
	for k in 2:
		_place(r, "hall_bench", 1.8, 0.35, {sides = [far, board]})
	for k in 3:
		_place(r, "trash_can", 0.6, 0.6, {})
	_place(r, "condiment_cart", 1.2, 0.6, {sides = [board]})
	_place(r, "drinking_fountain", 0.5, 0.45, {sides = [far]})
	var mid: float = (r.z0 + r.z1) / 2.0
	for side: String in [far, board]:
		_hang_on(r, side, "banner", minf(3.6, r.z1 - r.z0 - 3.0), mid, [], true)
	_hang_on(r, far, "clock", 0.4, mid + 2.4)
	_hang_on(r, far, "bulletin_board", 2.0, mid - 2.6)
	_hang_on(r, board, "pa_speaker", 0.3, mid + 3.0, [], true)


# ------------------------------------------------------------------ campus

const WALK_W := 2.6              ## Covered walks, 8 ft 6 in.


## A campus: a small main building (the lobby, the offices, the library, restrooms) with the
## gym or the auditorium on its ends, and behind it, across a quad, two to four one-storey
## buildings of classrooms that open straight outside, the cafeteria in one of its own,
## all joined by covered walks. Mid-century California, and most of Florida.
func _plan_campus() -> void:
	wings = []
	wing_court = {}
	shape = "none"
	atrium = false
	ring = {}
	floors = 1
	has = {gym = _rng.randf() < 0.7, auditorium = _rng.randf() < 0.35, cafeteria = false, pool = false, lockers = false, fieldhouse = false}
	# The main building: front row, hall, back row with the way through to the quad.
	var L := _rng.randf_range(30.0, 40.0)
	X0 = -L / 2.0
	X1 = L / 2.0
	Z1 = CW / 2.0 + _rng.randf_range(8.2, 9.5)
	Z0 = -CW / 2.0 - _rng.randf_range(8.2, 9.5)
	var lw := _rng.randf_range(6.5, 8.0)
	var cx := _rng.randf_range(-3.0, 3.0)
	var wants: Array = [_item("library", "Library", 10.0, 12.5), _item("teachers_lounge", "Teachers' lounge", 5.5, 7.0)]
	if _rng.randf() < 0.6:
		wants.append(_item("computer_lab", "Computer lab", 8.0, 9.5))
	if _rng.randf() < 0.5:
		wants.append(_item("music_room", "Music room", 8.0, 10.0))
	_shuffle(wants)
	var near: Array = [_item("nurse", "Nurse", 3.8, 4.6)]
	var small := func():
		return _item("counselor", "Counselor", 3.4, 4.2) if _rng.randf() < 0.4 else _item("classroom", "Room", 7.0, 8.6)
	var gx := cx + _rng.randf_range(-3.0, 3.0)              # the way through to the quad, about opposite the doors
	var wc: Array = [_item("restroom", "Boys' restroom", 4.2, 4.8), _item("restroom", "Girls' restroom", 4.2, 4.8)]
	var order := {
		a = _fill_run(X0, cx - lw / 2.0, [], [_item("principal", "Principal's office", 3.8, 4.4), _item("main_office", "Main office", 5.6, 6.6)], wants, small),
		b = [{kind = "lobby", label = "Lobby", w = lw, x0 = cx - lw / 2.0, x1 = cx + lw / 2.0}],
		c = _fill_run(cx + lw / 2.0, X1, near, [], wants, small),
		d = _fill_run(X0, gx - CW / 2.0, [], wc if _rng.randf() < 0.5 else [], wants, small),
		e = [],
	}
	order.e = _fill_run(gx + CW / 2.0, X1, [] if wc[0].has("x0") else wc, [_item("janitor", "Janitor's closet", 2.4, 3.0)], wants, small)
	# The classroom buildings.
	var fingers: Array = []
	var n := _rng.randi_range(2, 4)
	var gap := _rng.randf_range(6.5, 10.0)                  # lawn between the walks of two buildings
	for i in n:
		var double := _rng.randf() < (0.35 if n >= 4 else 0.6)
		var west := double or _rng.randf() < 0.5
		fingers.append({dw = _rng.randf_range(7.8, 9.0) if west else 0.0, de = _rng.randf_range(7.8, 9.0) if double or not west else 0.0, count = _rng.randi_range(2, 4 if n < 4 else 3)})
	# The cafeteria and its kitchen in a building of their own, at one end or the other.
	if _rng.randf() < 0.8:
		has.cafeteria = true
		var cb := {caf = true, dw = 0.0, de = 0.0, w = _rng.randf_range(15.0, 18.0), depth = _rng.randf_range(12.0, 15.0), kd = _rng.randf_range(6.5, 8.0)}
		if _rng.randf() < 0.5:
			fingers.push_front(cb)
		else:
			fingers.append(cb)
	var span := 0.0
	for i in fingers.size():
		var fg: Dictionary = fingers[i]
		if not fg.has("w"):
			fg.w = fg.dw + fg.de
		fg.lead = WALK_W if fg.dw > 0.0 else 0.0
		fg.tail = WALK_W if fg.de > 0.0 else 0.0
		span += fg.w + fg.lead + fg.tail + (gap if i > 0 else 0.0)
	var quad := _rng.randf_range(8.0, 13.0)
	var zt := Z0 - quad - WALK_W - 0.5                     # the buildings' near ends
	var x := gx - span / 2.0
	for i in fingers.size():
		var fg: Dictionary = fingers[i]
		x += fg.lead
		fg.x0 = x
		fg.x1 = x + fg.w
		x += fg.w + fg.tail + gap
		order["f%dw" % i] = []
		order["f%de" % i] = []
		if fg.has("caf"):
			continue
		for k in fg.count:
			var d := _rng.randf_range(7.6, 9.2)
			for side: String in ["w", "e"]:
				if (fg.dw if side == "w" else fg.de) > 0.0:
					var it: Dictionary = _item("science_lab", "Science lab", d, d) if _rng.randf() < 0.14 else (_item("art_room", "Art room", d, d) if _rng.randf() < 0.1 else _item("classroom", "Room", d, d))
					it.w = d
					order["f%d%s" % [i, side]].append(it)
	_special_classrooms(order, order.keys())
	# Rooms: the main building first.
	var hall := _room_of("Hall", "corridor", 0, X0, X1, -CW / 2.0, CW / 2.0)
	var counters := {}
	var lobby_r: Dictionary = {}
	var office_r: Dictionary = {}
	for k: String in ["a", "b", "c", "d", "e"]:
		for r: Dictionary in _make_run(order[k], 0, CW / 2.0 if k in ["a", "b", "c"] else Z0, Z1 if k in ["a", "b", "c"] else -CW / 2.0, hall, counters):
			if r.kind == "lobby":
				lobby_r = r
			elif r.kind == "main_office":
				office_r = r
	var way := _room_of("Hall to the quad", "corridor", 0, gx - CW / 2.0, gx + CW / 2.0, Z0, -CW / 2.0)
	way.wing = -1
	_connect(way, hall, "open", CW - 0.4, {head = 2.6, edge = true}, gx)
	_specials(hall)
	for r: Dictionary in plan:
		if r.get("special", false) or r.kind == "corridor":
			continue
		_connect_room(r, r.hall, lobby_r, office_r)
	# Then the buildings behind, each room with a door straight outside, and the walks.
	var walks: Array = [[Rect2(gx - WALK_W / 2.0, zt + 0.5 + WALK_W, WALK_W, Z0 - zt - 0.5 - WALK_W), 2.96, "x"]]
	var lo := gx - WALK_W
	var hi := gx + WALK_W
	for i in fingers.size():
		var fg: Dictionary = fingers[i]
		if fg.has("caf"):
			var caf := _room_of("Cafeteria", "cafeteria", 0, fg.x0, fg.x1, zt - fg.depth, zt)
			caf.outdoor = "zmax"
			var kit := _room_of("Kitchen", "kitchen", 0, fg.x0, fg.x1, zt - fg.depth - fg.kd, zt - fg.depth)
			for r: Dictionary in [caf, kit]:
				r.detached = true
			_connect(caf, kit, "door", 0.95, _door("steel"))
			lo = minf(lo, (fg.x0 + fg.x1) / 2.0 - WALK_W)
			hi = maxf(hi, (fg.x0 + fg.x1) / 2.0 + WALK_W)
			fg.z0 = zt - fg.depth - fg.kd
			continue
		var z := zt
		for k in fg.count:
			var d := 0.0
			for side: String in ["w", "e"]:
				var row: Array = order["f%d%s" % [i, side]]
				if row.is_empty():
					continue
				var it: Dictionary = row[k]
				d = it.w
				var x0: float = fg.x0 if side == "w" else fg.x1 - fg.de
				var x1: float = fg.x0 + fg.dw if side == "w" else fg.x1
				var r := _room_of(_wing_label(it, 0, counters), it.kind, 0, x0, x1, z - d, z)
				r.outdoor = "xmin" if side == "w" else "xmax"
				r.door_lo = _rng.randf() < 0.5
				r.detached = true
			z -= d
		fg.z0 = z
		if fg.dw > 0.0:
			walks.append([Rect2(fg.x0 - WALK_W, z, WALK_W, zt + 0.5 - z), 2.84, "x0"])
			lo = minf(lo, fg.x0 - WALK_W)
			hi = maxf(hi, fg.x0)
		if fg.de > 0.0:
			walks.append([Rect2(fg.x1, z, WALK_W, zt + 0.5 - z), 2.84, "x1"])
			lo = minf(lo, fg.x1)
			hi = maxf(hi, fg.x1 + WALK_W)
	walks.append([Rect2(lo, zt + 0.5, hi - lo, WALK_W), 2.9, "z"])
	campus = {fingers = fingers, walks = walks, zt = zt, quad = Rect2(X0, zt + 0.5 + WALK_W, L, quad), gx = gx}
	_count_rooms()
	_finish_plan()
	if _mirror:
		campus.gx = -campus.gx
		for w: Array in campus.walks:
			var rc: Rect2 = w[0]
			w[0] = Rect2(-rc.end.x, rc.position.y, rc.size.x, rc.size.y)
			w[2] = {x0 = "x1", x1 = "x0"}.get(w[2], w[2])
		for fg: Dictionary in campus.fingers:
			var a: float = fg.x0
			fg.x0 = -fg.x1
			fg.x1 = -a
			var t: float = fg.dw
			fg.dw = fg.de
			fg.de = t
		for r: Dictionary in plan:
			if r.get("outdoor", "") in ["xmin", "xmax"]:
				r.outdoor = _opposite(r.outdoor)


## The covered walks (a flat roof on steel posts over a concrete path), and the quad and the
## courts between the buildings: picnic tables, planters, a few trees.
func _build_campus() -> void:
	if campus.is_empty():
		return
	floor_y = 0.0
	var post := flat("walk_post", Color(0.3, 0.34, 0.38), 0.5, 0.4)
	var roof := flat("walk_roof", Color(0.86, 0.87, 0.86), 0.6)
	var edge := flat("walk_fascia", [Color(0.2, 0.36, 0.5), Color(0.5, 0.18, 0.16), Color(0.2, 0.38, 0.26), Color(0.82, 0.62, 0.22)][layout_seed % 4], 0.6)
	for w: Array in campus.walks:
		var rc: Rect2 = w[0]
		var y: float = w[1]
		var c := rc.get_center()
		box(Vector3(rc.size.x, 0.02, rc.size.y), Vector3(c.x, 0.012, c.y), _m.concrete, "concrete", 0.0, false)
		box(Vector3(rc.size.x, 0.1, rc.size.y), Vector3(c.x, y, c.y), roof, "sheet_metal")
		var along_x: bool = w[2] == "z"
		var L: float = rc.size.x if along_x else rc.size.y
		# A coloured fascia down the open edges, posts under it every 12 ft or so.
		var lines: Array = []
		match w[2]:
			"x": lines = [rc.position.x + 0.1, rc.end.x - 0.1]
			"x0": lines = [rc.position.x + 0.1]
			"x1": lines = [rc.end.x - 0.1]
			"z": lines = [rc.end.y - 0.1]
		for ln: float in lines:
			box(Vector3(L, 0.24, 0.05) if along_x else Vector3(0.05, 0.24, L), Vector3(c.x, y, ln + signf(ln - c.y) * 0.12) if along_x else Vector3(ln + signf(ln - c.x) * 0.12, y, c.y), edge, "sheet_metal", 0.0, false)
			var n := maxi(2, int(L / 3.8) + 1)
			for i in n:
				var t: float = (rc.position.x if along_x else rc.position.y) + 0.3 + (L - 0.6) * i / (n - 1)
				if along_x and absf(t - campus.gx) < WALK_W / 2.0 + 0.1:
					continue                   # the link from the main building comes in here
				box(Vector3(0.1, y, 0.1), Vector3(t, y / 2.0, ln) if along_x else Vector3(ln, y / 2.0, t), post, "steel")
	# The quad, and the courts between the buildings.
	var gr := RandomNumberGenerator.new()
	gr.seed = hash([layout_seed, "campus grounds"])
	var lawns: Array = [campus.quad]
	var fs: Array = campus.fingers.duplicate()
	fs.sort_custom(func(a, b): return a.x0 < b.x0)
	for i in range(1, fs.size()):
		var a: Dictionary = fs[i - 1]
		var b: Dictionary = fs[i]
		var x0: float = a.x1 + (WALK_W if a.de > 0.0 else 0.0)
		var x1: float = b.x0 - (WALK_W if b.dw > 0.0 else 0.0)
		lawns.append(Rect2(x0, maxf(a.z0, b.z0), x1 - x0, campus.zt - maxf(a.z0, b.z0)))
	var used: Array = []
	for w: Array in campus.walks:
		used.append((w[0] as Rect2).grow(0.5))
	for lawn: Rect2 in lawns:
		if lawn.size.x < 4.0 or lawn.size.y < 4.0:
			continue
		var tries := int(lawn.get_area() / 28.0) + 3
		for i in tries:
			var tree := gr.randf() < 0.45
			var s := Vector2(1.2, 1.2) if tree else Vector2(2.6, 1.8)
			if lawn.size.x < s.x + 1.6 or lawn.size.y < s.y + 1.6:
				continue
			var at := Vector2(gr.randf_range(lawn.position.x + 0.8 + s.x / 2.0, lawn.end.x - 0.8 - s.x / 2.0), gr.randf_range(lawn.position.y + 0.8 + s.y / 2.0, lawn.end.y - 0.8 - s.y / 2.0))
			var rc := Rect2(at - s / 2.0, s)
			if used.any(func(u): return (u as Rect2).intersects(rc.grow(1.1))):
				continue
			used.append(rc)
			if tree:
				_campus_tree(Vector3(at.x, 0, at.y), gr)
			elif gr.randf() < 0.7:
				var n := Node3D.new()
				n.position = Vector3(at.x, 0.0, at.y)
				n.rotation_degrees.y = 90.0 if gr.randf() < 0.5 else 0.0
				add_child(n)
				_f.callv("lunch_table", [n, 1.8, 1.6])
			else:
				# A raised brick planter you can get down behind.
				box(Vector3(2.4, 0.55, 1.3), Vector3(at.x, 0.275, at.y), _m.brick, "brick")
				box(Vector3(2.1, 0.4, 1.0), Vector3(at.x, 0.72, at.y), flat("hedge", Color(0.16, 0.32, 0.14), 1.0), "upholstery", 0.0, false)


func _campus_tree(at: Vector3, gr: RandomNumberGenerator) -> void:
	cylinder(0.16, 2.8, at + Vector3(0, 1.4, 0), flat("bark", Color(0.3, 0.22, 0.15)), "wood")
	var crown := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = gr.randf_range(1.3, 1.9)
	sm.height = sm.radius * 1.7
	sm.radial_segments = 10
	sm.rings = 6
	crown.mesh = sm
	crown.material_override = flat("leaves", Color(0.2, 0.38, 0.16), 1.0)
	crown.position = at + Vector3(0, 2.8 + sm.radius * 0.55, 0)
	add_child(crown)


func _room_of(nm: String, kind: String, fl: int, x0: float, x1: float, z0: float, z1: float, nb := 1) -> Dictionary:
	var n := nm
	var i := 2
	while _names.has(n):
		n = "%s %d" % [nm, i]
		i += 1
	_names[n] = true
	var r := _add_room(n, kind, fl, x0, x1, z0, z1)
	r.nb = nb
	return r


func _count_rooms() -> void:
	room_total = 0
	for r: Dictionary in plan:
		if r.kind not in ["corridor", "stair", "lobby", "passage"]:
			room_total += 1
	for k in ["gym", "auditorium", "pool", "fieldhouse"]:
		if has.get(k, false):
			room_total += 1
	if has.pool:
		room_total += 2           # the locker rooms by the pool
	if has.cafeteria:
		room_total += 2           # + kitchen


## Gym and auditorium on the ends, cafeteria / pool annexes behind the back row.
func _specials(hall0: Dictionary) -> void:
	var ez0: float = Z0 if is_nan(_end_z0) else _end_z0
	if has.gym:
		var gw := _rng.randf_range(26.0, 30.0)
		var g := _room_of("Gym", "gym", 0, X0 - gw, X0, ez0, Z1, 2)
		g.special = true
		_connect(g, hall0, "door", 1.8, _door("steel", true), 0.0)
		if has.get("fieldhouse", false):
			# The fieldhouse past the gym: three storeys tall, deeper than the block (it
			# runs back behind it), a running track round an infield of courts.
			var frng := RandomNumberGenerator.new()
			frng.seed = layout_seed * 31 + 11
			var fw := frng.randf_range(36.0, 44.0)
			var back := frng.randf_range(6.0, 10.0)
			var fh := _room_of("Fieldhouse", "fieldhouse", 0, g.x0 - fw, g.x0, ez0 - back, Z1, 3)
			fh.special = true
			_connect(fh, g, "door", 1.8, _door("steel", true), (ez0 + Z1) / 2.0)
	if has.auditorium:
		var aw := _rng.randf_range(18.0, 24.0)
		var a := _room_of("Auditorium", "auditorium", 0, X1, X1 + aw, ez0, Z1, 2)
		a.special = true
		_connect(a, hall0, "door", 1.8, _door("wood", true), 0.0)
	for r: Dictionary in plan.duplicate():
		if r.kind != "passage":
			continue
		var px0: float = r.x0
		var px1: float = r.x1
		var e: float = r.end
		if r.annex == "pool":
			var stub := _room_of("Pool hall", "passage", 0, px0, px1, Z0 - LOCKER_D, Z0)
			stub.special = true
			_connect(stub, r, "open", CW - 0.4, {head = 2.6, edge = true}, (px0 + px1) / 2.0)
			var boys := _room_of("Boys' locker room", "locker_room", 0, px0 - LOCKER_W, px0, Z0 - LOCKER_D, Z0)
			var girls := _room_of("Girls' locker room", "locker_room", 0, px1, px1 + LOCKER_W, Z0 - LOCKER_D, Z0)
			# The natatorium runs out toward the school's end, past the locker rooms.
			var nx1 := px1 + LOCKER_W if e < 0.0 else px0 - LOCKER_W + NAT_L
			var nat := _room_of("Pool", "natatorium", 0, nx1 - NAT_L, nx1, Z0 - LOCKER_D - NAT_W, Z0 - LOCKER_D, 2)
			for q: Dictionary in [boys, girls, nat]:
				q.special = true
			_connect(stub, boys, "door", 0.95, _door("steel"))
			_connect(stub, girls, "door", 0.95, _door("steel"))
			_connect(boys, nat, "door", 0.95, _door("steel"))
			_connect(girls, nat, "door", 0.95, _door("steel"))
			_connect(stub, nat, "door", 1.8, _door("steel", true), (px0 + px1) / 2.0)
		else:
			var cw := _rng.randf_range(16.0, 20.0)
			var cd := _rng.randf_range(12.0, 15.0)
			var kw := _rng.randf_range(7.0, 9.0)
			var cx0 := px0 if e > 0.0 else px1 - cw
			var caf := _room_of("Cafeteria", "cafeteria", 0, cx0, cx0 + cw, Z0 - cd, Z0)
			var kx0 := cx0 + cw if e > 0.0 else cx0 - kw
			var kit := _room_of("Kitchen", "kitchen", 0, kx0, kx0 + kw, Z0 - cd, Z0 - cd + minf(cd, 10.0))
			caf.special = true
			kit.special = true
			_connect(caf, r, "open", CW - 0.4, {head = 2.6, edge = true}, (px0 + px1) / 2.0)
			_connect(caf, kit, "door", 0.95, _door("steel"))


## The upstairs hall's edge over the lobby counts as an opening (lockers and
## furniture keep off it, and the walkability check treats it as a way in).
func _atrium_openings() -> void:
	_commons_rails()
	if not atrium:
		return
	for r: Dictionary in plan:
		if r.kind != "lobby":
			continue
		for h: Dictionary in plan:
			if h.kind == "corridor" and h.floor == r.floor + 1 and not h.has("wing"):
				h.openings.append({side = "zmax", c = (r.x0 + r.x1) / 2.0, w = r.x1 - r.x0, kind = "rail"})
	# (A commons' are _commons_rails.)


## The halls round a commons' upper storeys: the same along each edge over it.
func _commons_rails() -> void:
	for r: Dictionary in plan:
		if r.kind != "commons":
			continue
		for h: Dictionary in plan:
			if h.kind != "corridor" or h.floor <= r.floor or h.floor >= r.floor + r.nb:
				continue
			var e := _edge(h, r)
			if not e.is_empty():
				h.openings.append({side = e.side_a, c = (e.lo + e.hi) / 2.0, w = e.hi - e.lo, kind = "rail"})


func _door(kind: String, double := false) -> Dictionary:
	match kind:
		"steel":
			return {ballistic = "steel_door", color = Color(0.55, 0.6, 0.62), label = "door", double = double}
		"glass":
			return {ballistic = "solid_door", color = Color(0.25, 0.22, 0.2), label = "front door", double = double}
	return {ballistic = "solid_door", color = Color(0.62, 0.46, 0.28), label = "door", double = double}


# ================================================================== walls

func _bands() -> Dictionary:
	var by := {}
	for r: Dictionary in plan:
		for b in range(r.floor, r.floor + r.nb):
			if not by.has(b):
				by[b] = []
			by[b].append(r)
	return by


func _overlap_area(a: Dictionary, b: Dictionary) -> float:
	return maxf(0.0, minf(a.x1, b.x1) - maxf(a.x0, b.x0)) * maxf(0.0, minf(a.z1, b.z1) - maxf(a.z0, b.z0))


## Outside wall: every stretch of a room's side, storey by storey, that no other
## room is on the other side of. The top storey's carries on up as a parapet.
func _make_pieces() -> void:
	var by := _bands()
	for b: int in by:
		var here: Array = by[b]
		for r: Dictionary in here:
			var top: bool = b == r.floor + r.nb - 1
			if top and by.has(b + 1):
				for q: Dictionary in by[b + 1]:
					if _overlap_area(r, q) > 0.01:
						top = false
			for side: String in ["xmin", "xmax", "zmin", "zmax"]:
				var span := _side_span(r, side)
				var cut: Array = []
				for q: Dictionary in here:
					if q == r:
						continue
					var s := _edge(r, q)
					if not s.is_empty() and s.side_a == side:
						cut.append(Vector2(s.lo, s.hi))
				cut.sort_custom(func(p, q): return p.x < q.x)
				var cur: float = span.x
				var free: Array = []
				for c: Vector2 in cut:
					if c.x > cur + 0.05:
						free.append(Vector2(cur, c.x))
					cur = maxf(cur, c.y)
				if span.y > cur + 0.05:
					free.append(Vector2(cur, span.y))
				var line: float = {xmin = r.x0, xmax = r.x1, zmin = r.z0, zmax = r.z1}[side]
				for p: Vector2 in free:
					_pieces.append({room = r, side = side, band = b, axis = "z" if side in ["zmin", "zmax"] else "x", c = line, lo = p.x, hi = p.y,
						inside = 1.0 if side in ["xmin", "zmin"] else -1.0, top = top, height = SH + (ROOF_T + PARAPET if top else 0.0), ops = []})


func _pieces_of(r: Dictionary, side: String, band := -1) -> Array:
	return _pieces.filter(func(p): return p.room == r and p.side == side and (p.band == (r.floor if band < 0 else band)))


func _add_op(p: Dictionary, c: float, w: float, kind: String, extra := {}) -> bool:
	if c - w / 2.0 < p.lo + 0.35 or c + w / 2.0 > p.hi - 0.35:
		return false
	for o: Dictionary in p.ops:
		if absf(o.c - c) < (o.w + w) / 2.0 + 0.25:
			return false
	var o := {c = c, w = w, kind = kind}
	o.merge(extra)
	p.ops.append(o)
	if p.band == p.room.floor:
		p.room.openings.append({side = p.side, c = c, w = w, kind = kind, sill = o.get("sill", 0.0)})
	return true


## A row of windows along a piece.
func _bank(p: Dictionary, w: float, sill: float, head: float, pitch: float, most := 6) -> void:
	var L: float = p.hi - p.lo - 0.8
	var n := clampi(int(L / pitch), 0, most)
	if n == 0 and L > w:
		n = 1
	for i in n:
		_add_op(p, p.lo + 0.4 + L * (i + 0.5) / n, w, "window", {sill = sill, head = head})


func _exterior_openings() -> void:
	# Doors first: the front entrance, then the gym's, the auditorium's, the kitchen's.
	for r: Dictionary in plan:
		match r.kind:
			"lobby":
				for p: Dictionary in _pieces_of(r, "zmax"):
					var c: float = (r.x0 + r.x1) / 2.0
					if _add_op(p, c, 1.9, "door", {door = _door("glass", true), head = DOOR_HEAD}):
						entry = Vector3(c, 0, r.z1)
						for s in [-1.0, 1.0]:
							_add_op(p, c + s * 1.85, 1.2, "window", {sill = 0.3, head = 2.4})
			"gym", "auditorium", "fieldhouse":
				# By the school's end (if a wing out the front covers that corner, none: the
				# hall door does, and one further along would come out among the seats).
				var near_end: float = r.x1 if absf(r.x1) < absf(r.x0) else r.x0
				for p: Dictionary in _pieces_of(r, "zmax"):
					if absf(p.hi - near_end) < 0.05:
						_add_op(p, p.hi - 3.5, 1.8, "door", {door = _door("steel", true), head = DOOR_HEAD})
					elif absf(p.lo - near_end) < 0.05:
						_add_op(p, p.lo + 3.5, 1.8, "door", {door = _door("steel", true), head = DOOR_HEAD})
			"kitchen":
				for p: Dictionary in _pieces_of(r, "zmin"):
					_add_op(p, (p.lo + p.hi) / 2.0, 0.95, "door", {door = _door("steel"), head = DOOR_HEAD})
			"corridor":
				if r.get("cross", false):
					pass                  # a loop's cross halls: windows, no doors
				elif r.floor == 0 and r.has("wing"):
					# A wing's hall: out at its far end; the courtyard block's at both ends and into the court.
					for side in ["xmin", "xmax", "zmin", "zmax"]:
						for p: Dictionary in _pieces_of(r, side):
							_add_op(p, (p.lo + p.hi) / 2.0, 1.8, "door", {door = _door("steel", true), head = DOOR_HEAD})
				elif r.floor == 0:
					for side in ["xmin", "xmax"]:
						for p: Dictionary in _pieces_of(r, side):
							_add_op(p, 0.0, 1.8, "door", {door = _door("steel", true), head = DOOR_HEAD})
		_outdoor_doors(r)
	# Keep a stretch of outside wall clear of windows for the roof ladder.
	_reserve_outside_ladder()
	# Windows.
	for p: Dictionary in _pieces:
		var r: Dictionary = p.room
		var rel: int = p.band - r.floor
		match r.kind:
			"commons":
				if rel >= 1:
					_bank(p, 2.0, 0.8, 2.9, 2.5, 12)         # glass all round above the roofs
			"classroom", "science_lab", "art_room", "music_room", "computer_lab", "library", "teachers_lounge", "storage", \
					"wood_shop", "home_ec", "robotics_lab", "tv_studio", "detention", "kindergarten", "weight_room":
				if rel == 0:
					_bank(p, 1.8, 0.85, 2.35, 2.7)
			"principal", "main_office", "nurse", "counselor":
				if rel == 0:
					_bank(p, 1.5, 0.85, 2.35, 2.6, 3)
			"cafeteria":
				_bank(p, 2.4, 0.6, 2.6, 3.4)
			"restroom", "locker_room", "janitor", "kitchen":
				_bank(p, 1.0, 1.9, 2.4, 3.5, 2)
			"corridor":
				if r.has("wing"):
					if p.hi - p.lo > 6.0:
						_bank(p, 1.6, 0.9, 2.35, 3.0)          # the courtyard side
					else:
						_add_op(p, (p.lo + p.hi) / 2.0, 1.2, "window", {sill = 0.9, head = 2.4})
				elif p.side in ["xmin", "xmax"]:
					_add_op(p, 0.0, 1.2, "window", {sill = 0.9, head = 2.4})
				elif not ring.is_empty():
					_bank(p, 1.6, 0.9, 2.35, 3.0)              # out over the commons' roof
			"stair":
				_add_op(p, (p.lo + p.hi) / 2.0, 1.0, "window", {sill = 2.3, head = 3.2})
			"gym", "natatorium":
				if rel == 1:
					_bank(p, 2.4, 0.9, 2.7, 4.0, 8)
			"fieldhouse":
				if rel == 2:
					_bank(p, 3.0, 0.8, 2.8, 4.6, 10)       # a band of clerestory glass up high
			"lobby":
				if rel == 1 and p.side == "zmax":
					_bank(p, 1.6, 0.3, 3.0, 1.9, 6)          # a wall of glass up the front
				elif p.side != "zmax":
					_bank(p, 1.5, 0.6, 2.4, 2.6, 3)


## A campus room opens straight outside, onto the covered walk along its side.
func _outdoor_doors(r: Dictionary) -> void:
	if not r.has("outdoor"):
		return
	var big: bool = r.kind in ["cafeteria"]
	for p: Dictionary in _pieces_of(r, r.outdoor):
		var c: float = (p.lo + p.hi) / 2.0 if big else (p.lo + 1.1 if r.get("door_lo", true) else p.hi - 1.1)
		_add_op(p, c, 1.8 if big else 0.95, "door", {door = _door("steel", big), head = DOOR_HEAD})


func _paint(r: Dictionary) -> Material:
	match r.kind:
		"natatorium":
			return _m.pool_wall
		"restroom", "locker_room", "kitchen":
			return _m.wall_tile
		"corridor", "lobby", "passage", "stair", "commons":
			return _m.hall_paint
		"gym", "fieldhouse":
			return _m.gym_paint
		"principal", "main_office", "counselor":
			if absi(hash(r.name)) % 2 == 0:
				return _m.office_paint
	return _paints[absi(hash(r.name + str(layout_seed))) % _paints.size()]


func _ops_between(a: Dictionary, b: Dictionary) -> Array:
	var ops: Array = []
	for cn: Dictionary in _conns:
		if cn.has("c") and ((cn.a == a and cn.b == b) or (cn.a == b and cn.b == a)):
			ops.append_array(_expand({c = cn.c, w = cn.w, kind = cn.kind, door = cn.door, head = cn.door.get("head", DOOR_HEAD)}))
	return ops


## A double door is two leaves side by side.
func _expand(o: Dictionary) -> Array:
	if o.kind != "door":
		return [o]
	var d: Dictionary = o.door.duplicate()
	var double: bool = d.get("double", false)
	d.erase("double")
	d.erase("head")
	d.erase("edge")
	var head: float = o.get("head", DOOR_HEAD)
	if not double:
		return [{c = o.c, w = o.w, kind = "door", door = d, head = head}]
	return [{c = o.c - o.w / 4.0, w = o.w / 2.0, kind = "door", door = d, head = head}, {c = o.c + o.w / 4.0, w = o.w / 2.0, kind = "door", door = d.merged({}), head = head}]


## Two rooms with no wall between them on this band (a map builds whatever's there instead,
## a balcony's front, say, and returns true).
func _open_edge(_a: Dictionary, _b: Dictionary, _band: int, _s: Dictionary) -> bool:
	return false


## Tall rooms the halls upstairs look down into over a railing.
const OVERLOOKED := ["lobby", "commons"]


func _build_walls() -> void:
	var by := _bands()
	var nb := by.size()
	var k := 0
	for b: int in by:
		await _step(0.06 + 0.2 * k / nb, "Building walls (floor %d)" % (b + 1) if b < floors else "Building walls (upper gym and pool)")
		k += 1
		var here: Array = by[b]
		floor_y = b * SH
		for i in here.size():
			for j in range(i + 1, here.size()):
				var a: Dictionary = here[i]
				var c: Dictionary = here[j]
				var s := _edge(a, c)
				if s.is_empty() or _open_edge(a, c, b, s):
					continue
				if (a.kind in OVERLOOKED and c.kind == "corridor" and b > a.floor) or (c.kind in OVERLOOKED and a.kind == "corridor" and b > c.floor):
					_railing(s, [])          # the upstairs hall looks down into the lobby
					# A bulkhead from the hall's drop ceiling up to the deck hides the plenum.
					floor_y = b * SH + CEIL
					_wall_along(s.axis, s.c, s.lo, s.hi, [[INT_T / 2.0, "cmu", _m.hall_paint], [INT_T / 2.0, "cmu", _m.hall_paint]], 1.0, [], SH - CEIL)
					floor_y = b * SH
					continue
				var ops: Array = _ops_between(a, c) if (a.floor == b and c.floor == b) else []
				var plus: Dictionary = c if s.side_a in ["xmax", "zmax"] else a      # the room on the +x / +z side
				var minus: Dictionary = a if plus == c else c
				_wall_along(s.axis, s.c, s.lo, s.hi, [[INT_T / 2.0, "cmu", _paint(plus)], [INT_T / 2.0, "cmu", _paint(minus)]], 1.0, ops, SH)
	for p: Dictionary in _pieces:
		floor_y = p.band * SH
		var ops: Array = []
		for o: Dictionary in p.ops:
			if o.kind != "ladder":
				ops.append_array(_expand(o))
		_wall_along(p.axis, p.c, p.lo, p.hi, [[INT_T, "cmu", _paint(p.room)], [EXT_T - INT_T, "brick", _ext_mat(p.room)]], p.inside, ops, p.height)
	_corner_posts()
	floor_y = 0.0


## The outside face of a room's walls (the bank's entry tower is stucco).
func _ext_mat(_r: Dictionary) -> Material:
	return _m.brick


func _covers(p: Dictionary, P: Vector2, q: Vector2i) -> bool:
	# (It has to reach P: another building's wall further along the same line doesn't count.)
	var t := P.x if p.axis == "z" else P.y
	var side := q.x if p.axis == "z" else q.y
	if absf((P.y if p.axis == "z" else P.x) - p.c) >= 0.01:
		return false
	return (p.lo < t - 0.01 and p.hi > t - 0.01) if side < 0 else (p.hi > t + 0.01 and p.lo < t + 0.01)


## Where two outside walls meet at a corner, each stops on the other's centre line:
## fill the square notch that leaves (inside or out).
func _corner_posts() -> void:
	var half := EXT_T / 2.0
	var by := {}
	for p: Dictionary in _pieces:
		if not by.has(p.band):
			by[p.band] = []
		by[p.band].append(p)
	var bands := _bands()
	for b: int in by:
		var ps: Array = by[b]
		var pts := {}
		for p: Dictionary in ps:
			for t: float in [p.lo, p.hi]:
				var P := Vector2(t, p.c) if p.axis == "z" else Vector2(p.c, t)
				pts["%.2f,%.2f" % [P.x, P.y]] = P
		floor_y = b * SH
		for key: String in pts:
			var P: Vector2 = pts[key]
			var hs := {}
			for q in [Vector2i(-1, -1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(1, 1)]:
				var h := 0.0
				for p: Dictionary in ps:
					if _covers(p, P, q):
						h = maxf(h, p.height)
				hs[q] = h
			for q: Vector2i in hs:
				if hs[q] > 0.0:
					continue
				var h1: float = hs[Vector2i(-q.x, q.y)]
				var h2: float = hs[Vector2i(q.x, -q.y)]
				if h1 <= 0.0 or h2 <= 0.0:
					continue
				var h := minf(h1, h2)
				var at := P + Vector2(q) * half / 2.0
				var m: Material = _m.brick
				for r: Dictionary in bands.get(b, []):
					if at.x > r.x0 and at.x < r.x1 and at.y > r.z0 and at.y < r.z1:
						m = _paint(r)
				box(Vector3(half, h, half), Vector3(at.x, h / 2.0, at.y), m, "brick")


# ================================================================== floors, ceilings, roofs

func _floor_mat(r: Dictionary) -> Material:
	match r.kind:
		"corridor", "lobby", "passage", "commons":
			return _m.hall_floor
		"principal", "main_office", "counselor", "teachers_lounge", "library", "auditorium":
			return _m.carpet
		"restroom":
			return _m.restroom_floor
		"locker_room":
			return _m.locker_floor
		"kitchen":
			return _m.kitchen_floor
		"natatorium":
			return _m.deck_floor
		"gym":
			return _m.maple
		"fieldhouse":
			return _m.sport_floor
		"stair":
			return _m.stair_floor
	return _m.vct


func _stair_geo(r: Dictionary) -> Dictionary:
	var zl: float = r.z0 + EXT_T / 2.0 + LANDING
	return {zl = zl, zf = zl + FLIGHT * TREAD, xa0 = r.x0 + INT_T / 2.0, xb1 = r.x1 - INT_T / 2.0}


func _build_finishes() -> void:
	var by := _bands()
	for r: Dictionary in plan:
		floor_y = r.floor * SH
		var rc := Rect2(r.x0, r.z0, r.x1 - r.x0, r.z1 - r.z0)
		var top_band: int = r.floor + r.nb - 1
		var roofed := true
		if by.has(top_band + 1):
			for q: Dictionary in by[top_band + 1]:
				if _overlap_area(r, q) > 0.01:
					roofed = false
		if r.kind == "stair":
			var g := _stair_geo(r)
			rc = Rect2(r.x0, g.zf, r.x1 - r.x0, r.z1 - g.zf)
		var finish: Array = [rc]
		if r.kind == "natatorium":
			finish = _minus(rc, pool_rect)
		for f: Rect2 in finish:
			box(Vector3(f.size.x, 0.02, f.size.y), Vector3(f.get_center().x, 0.01, f.get_center().y), _floor_mat(r), "concrete", 0.0, false)
			if r.floor > 0:
				box(Vector3(f.size.x, SLAB, f.size.y), Vector3(f.get_center().x, -SLAB / 2.0, f.get_center().y), _m.slab, "concrete")
		var h: float = r.nb * SH
		if roofed:
			var full := Rect2(r.x0, r.z0, r.x1 - r.x0, r.z1 - r.z0)
			var sky := _sky_rect(r)
			for q: Rect2 in (_minus(full, roof_access.hatch) if _is_hatch_room(r) else ([full] if sky.size == Vector2.ZERO else _minus(full, sky))):
				box(Vector3(q.size.x, ROOF_T, q.size.y), Vector3(q.get_center().x, h + ROOF_T / 2.0, q.get_center().y), _m.roof, "concrete")
			if sky.size != Vector2.ZERO:
				_roof_glass(sky, h)
		if r.nb > 1 or r.kind in ["cafeteria"]:
			# Open to the deck: painted joists and deck, lights hung down from them.
			var under: float = h - 0.012 if roofed else h - SLAB - 0.012       # under the roof, or under the floor above
			var whole := Rect2(r.x0, r.z0, r.x1 - r.x0, r.z1 - r.z0)
			var open := _sky_rect(r) if roofed else Rect2()
			for q: Rect2 in ([whole] if open.size == Vector2.ZERO else _minus(whole, open)):
				box(Vector3(q.size.x, 0.02, q.size.y), Vector3(q.get_center().x, under, q.get_center().y), _m.deck, "concrete", 0.0, false)
			_lights(r, h - (1.2 if r.nb > 1 else 0.4), false)
		elif r.kind == "stair":
			if r.floor == floors - 1:
				_ceiling(r, CEIL)
			var l := OmniLight3D.new()
			l.position = Vector3((r.x0 + r.x1) / 2.0, floor_y + 2.6, (r.z1 - 0.8))
			l.light_color = Color(0.95, 0.97, 1.0)
			l.light_energy = 1.1
			l.omni_range = 4.5
			add_child(l)
			# A wall pack over the door from the hall.
			var wp := BoxMesh.new()
			wp.size = Vector3(0.5, 0.14, 0.12)
			LightFixture.make(self, wp, _m.troffer, Vector3(0.5, 0.14, 0.12), Vector3(l.position.x, floor_y + 2.75, r.z1 - INT_T / 2.0 - 0.07), [l])
		else:
			_ceiling(r, CEIL)
	floor_y = 0.0


## The skylight over a commons (none over anything else).
func _sky_rect(r: Dictionary) -> Rect2:
	if r.kind != "commons":
		return Rect2()
	var full := Rect2(r.x0, r.z0, r.x1 - r.x0, r.z1 - r.z0)
	return full.grow(-minf(full.size.x, full.size.y) * 0.26)


## Glass in the roof over a rect, `h` above the floor being built: panes on a white frame.
func _roof_glass(rc: Rect2, h: float) -> void:
	var glass := mat("roof_glass", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.75, 0.86, 0.95, 0.3)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.1
		m.emission_enabled = true
		m.emission = Color(0.55, 0.68, 0.85)
		m.emission_energy_multiplier = 0.35
		return m)
	var frame := flat("roof_frame", Color(0.93, 0.93, 0.92), 0.5)
	var top := h + ROOF_T
	var c := rc.get_center()
	var g := box(Vector3(rc.size.x, 0.03, rc.size.y), Vector3(c.x, top - 0.02, c.y), glass, "glass", 0.0, false) as MeshInstance3D
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_solid_body(Vector3(rc.size.x, 0.05, rc.size.y), Vector3(c.x, top - 0.02, c.y), "glass")
	var nx := maxi(2, int(rc.size.x / 1.5))
	for i in nx + 1:
		box(Vector3(0.08, 0.14, rc.size.y), Vector3(rc.position.x + rc.size.x * i / nx, top - 0.08, c.y), frame, "steel", 0.0, false)
	for s in [0.0, 1.0]:
		box(Vector3(rc.size.x, 0.16, 0.08), Vector3(c.x, top - 0.08, rc.position.y + rc.size.y * s), frame, "steel", 0.0, false)


## The parts of a rect outside a hole (up to four).
func _minus(rc: Rect2, hole: Rect2) -> Array:
	if not rc.intersects(hole):
		return [rc]
	var out: Array = []
	var hy0 := maxf(hole.position.y, rc.position.y)
	var hy1 := minf(hole.end.y, rc.end.y)
	if hole.position.y > rc.position.y:
		out.append(Rect2(rc.position.x, rc.position.y, rc.size.x, hole.position.y - rc.position.y))
	if hole.end.y < rc.end.y:
		out.append(Rect2(rc.position.x, hole.end.y, rc.size.x, rc.end.y - hole.end.y))
	if hole.position.x > rc.position.x:
		out.append(Rect2(rc.position.x, hy0, hole.position.x - rc.position.x, hy1 - hy0))
	if hole.end.x < rc.end.x:
		out.append(Rect2(hole.end.x, hy0, rc.end.x - hole.end.x, hy1 - hy0))
	return out


## 2x4 lay-in ceiling with fluorescent troffers.
func _ceiling(r: Dictionary, h: float) -> void:
	var full := Rect2(r.x0, r.z0, r.x1 - r.x0, r.z1 - r.z0)
	for q: Rect2 in (_minus(full, roof_access.hatch) if _is_hatch_room(r) else [full]):
		box(Vector3(q.size.x, 0.02, q.size.y), Vector3(q.get_center().x, h + 0.01, q.get_center().y), _m.act, "drywall", 0.0, false)
		_stains(q, h)
	_lights(r, h, true)


const STAIN_COUNT := 6       ## assets/textures/common/decals/ceiling_stain_0..5.png
var _stain_rng: RandomNumberGenerator
var _stain_tex: Array = []
var _stains_ok := true       ## off while a subclass lays a ceiling that isn't lay-in tile


## Now and then a water stain on a lay-in ceiling: about one room in six, each a different
## shape, size, turn and strength. Its own generator, so the layout doesn't change.
func _stains(q: Rect2, h: float) -> void:
	if _stain_rng == null:
		_stain_rng = RandomNumberGenerator.new()
		_stain_rng.seed = layout_seed * 151 + 7
		for i in STAIN_COUNT:
			var t = load("res://assets/textures/common/decals/ceiling_stain_%d.png" % i)
			if t:
				_stain_tex.append(t)
	if not _stains_ok or _stain_tex.is_empty() or q.size.x < 2.0 or q.size.y < 2.0:
		return
	var n := 0
	if _stain_rng.randf() < 0.17:
		n = 2 if _stain_rng.randf() < 0.15 else 1
	for i in n:
		var d := SurfaceMark.new()      # flat on the tiles (a Decal could show through)
		var s := _stain_rng.randf_range(0.45, 1.3)
		d.size = Vector3(s, 0.3, s * _stain_rng.randf_range(0.7, 1.3))
		d.texture_albedo = _stain_tex[_stain_rng.randi() % _stain_tex.size()]
		d.modulate = Color(1, 1, 1, _stain_rng.randf_range(0.55, 1.0))
		d.normal_fade = 0.3                 # the ceiling's underside only
		d.distance_fade_enabled = true
		d.distance_fade_begin = 18.0
		d.distance_fade_length = 4.0
		d.cull_mask = LevelKit.INDOOR_LAYER     # the ceiling, not people walking under it
		d.position = Vector3(_stain_rng.randf_range(q.position.x + 0.7, q.end.x - 0.7), floor_y + h, _stain_rng.randf_range(q.position.y + 0.7, q.end.y - 0.7))
		d.rotation = Vector3(PI, _stain_rng.randf() * TAU, 0)     # projects up onto the tiles
		add_child(d)


func _is_hatch_room(r: Dictionary) -> bool:
	return not roof_access.is_empty() and roof_access.hall == r


var _troffer_meshes := {}


## One or two real lights for a whole room (the user's call, for speed: a big map used
## to put up to six in a room and thirty in an anchor store). Two, at the quarter
## points along the long side, once that's 14 m or more. Each reaches its half of the
## room out to the far corner at floor level, with a flatter fall-off; the fixtures in
## the room (troffers, hung lamps, cans) all feed the nearest one, so shooting them out
## still dims it and the last one puts it out.
func _room_omnis(r: Dictionary, y: float, color: Color, energy: float) -> Array[OmniLight3D]:
	var w: float = r.x1 - r.x0
	var d: float = r.z1 - r.z0
	var long_x := w >= d
	var L := w if long_x else d
	var n := 2 if L >= 14.0 else 1
	var out: Array[OmniLight3D] = []
	for i in n:
		var t := (i + 0.5) / n
		var l := OmniLight3D.new()
		l.position = Vector3(r.x0 + w * t if long_x else (r.x0 + r.x1) / 2.0, y, (r.z0 + r.z1) / 2.0 if long_x else r.z0 + d * t)
		l.light_color = color
		var corner := Vector3(L / n / 2.0, y - floor_y, minf(w, d) / 2.0).length()
		l.omni_range = clampf(corner + 1.0, 4.0, 30.0)
		l.omni_attenuation = 0.6
		l.light_energy = energy * clampf(l.omni_range / 10.0, 1.0, 1.6)
		l.add_to_group(LightFixture.GROUP)
		add_child(l)
		out.append(l)
	return out


## The one of `lights` nearest a point (on the floor plan).
static func _nearest(lights: Array[OmniLight3D], p: Vector3) -> OmniLight3D:
	var near: OmniLight3D = lights[0]
	for l in lights:
		if Vector2(l.position.x - p.x, l.position.z - p.z).length() < Vector2(near.position.x - p.x, near.position.z - p.z).length():
			near = l
	return near


## A room's lights: one or two real OmniLights (_room_omnis), fed by fixtures you can
## shoot out: lay-in troffers (each feeds the nearest light, so the room dims as you
## shoot them and goes dark with the last) or, in tall rooms, hung lamps down the room.
func _lights(r: Dictionary, h: float, troffers: bool) -> void:
	var w: float = r.x1 - r.x0
	var d: float = r.z1 - r.z0
	var long_x := w >= d
	var L := w if long_x else d
	var lights := _room_omnis(r, floor_y + h - 0.35, Color(0.94, 0.97, 1.0), 1.35 if r.nb == 1 else 2.0)
	if troffers:
		var nx := maxi(1, roundi(w / 2.8))
		var nz := maxi(1, roundi(d / 2.8))
		var along_z: bool = d >= w or r.kind == "corridor"
		var size := Vector3(0.6, 0.012, 1.2) if along_z else Vector3(1.2, 0.012, 0.6)
		if not _troffer_meshes.has(along_z):
			var bm := BoxMesh.new()
			bm.size = size
			_troffer_meshes[along_z] = bm
		for i in nx:
			for j in nz:
				var p := Vector3(r.x0 + w * (i + 0.5) / nx, floor_y + h - 0.008, r.z0 + d * (j + 0.5) / nz)
				if _is_hatch_room(r) and (roof_access.hatch as Rect2).grow(0.7).has_point(Vector2(p.x, p.z)):
					continue   # no troffer where the roof hatch comes through
				LightFixture.make(self, _troffer_meshes[along_z], _m.troffer, size + Vector3(0, 0.04, 0), p, [_nearest(lights, p)])
	else:
		# Hung lamps down the room, as many as there used to be lights (one per ~9 m).
		var cm := CylinderMesh.new()
		cm.top_radius = 0.2
		cm.bottom_radius = 0.3
		cm.height = 0.3
		cm.radial_segments = 10
		var n := clampi(int(L / 9.0) + 1, 1, 6) if r.nb == 1 else clampi(int(L / 8.0) + 1, 2, 4)
		for i in n:
			var t := (i + 0.5) / n
			var p := Vector3(r.x0 + w * t if long_x else (r.x0 + r.x1) / 2.0, floor_y + h - 0.15, (r.z0 + r.z1) / 2.0 if long_x else r.z0 + d * t)
			LightFixture.make(self, cm, _m.troffer, Vector3(0.6, 0.3, 0.6), p, [_nearest(lights, p)])


# ================================================================== stairs

## Two flights a storey, side by side with a wall between: up from the landing by
## the corridor to a half landing at the back, then back up to the next floor's
## landing. Solid treads (collision) under an invisible ramp along the nosings.
func _build_stairs() -> void:
	floor_y = 0.0
	for r: Dictionary in plan:
		if r.kind != "stair":
			continue
		var g := _stair_geo(r)
		var y0: float = r.floor * SH
		var west: bool = (r.end < 0.0) != _mirror
		# Up-flight lane A (toward the back), down... lane B returns.
		var a0: float = g.xa0 if west else g.xb1 - LANE
		var b0: float = g.xb1 - LANE if west else g.xa0
		var m0: float = minf(a0, b0) + LANE
		var zl: float = g.zl
		var zf: float = g.zf
		var bz0: float = r.z0 + EXT_T / 2.0
		if r.floor < floors - 1:
			for i in FLIGHT:
				var top := y0 + (i + 1) * RISE
				var bot := y0 if r.floor == 0 else maxf(top - 0.45, y0 - SLAB)     # flush under the landing slab
				var zz := zf - i * TREAD - TREAD / 2.0
				box(Vector3(LANE, top - bot, TREAD), Vector3(a0 + LANE / 2.0, (top + bot) / 2.0, zz), _m.tread, "concrete")
				var top2 := y0 + SH / 2.0 + (i + 1) * RISE
				var bot2 := y0 if r.floor == 0 else top2 - 0.45
				var zz2 := zl + i * TREAD + TREAD / 2.0
				box(Vector3(LANE, top2 - bot2, TREAD), Vector3(b0 + LANE / 2.0, (top2 + bot2) / 2.0, zz2), _m.tread, "concrete")
			# Half landing across both lanes.
			var ly := y0 + SH / 2.0
			var lb := y0 if r.floor == 0 else ly - 0.25
			box(Vector3(g.xb1 - g.xa0, ly - lb, zl - bz0), Vector3((g.xa0 + g.xb1) / 2.0, (ly + lb) / 2.0, (bz0 + zl) / 2.0), _m.slab, "concrete")
			box(Vector3(g.xb1 - g.xa0, 0.02, zl - bz0), Vector3((g.xa0 + g.xb1) / 2.0, ly + 0.01, (bz0 + zl) / 2.0), _m.stair_floor, "concrete", 0.0, false)
			_ramp(a0, a0 + LANE, zf + TREAD, y0, zl + TREAD, ly)
			_ramp(b0, b0 + LANE, zl - TREAD, ly, zf - TREAD, y0 + SH)
			# The wall between the flights.
			box(Vector3(MID, SH, zf - zl), Vector3(m0 + MID / 2.0, y0 + SH / 2.0, (zl + zf) / 2.0), _m.hall_paint, "cmu")
		else:
			# Top floor: a rail across the well, the wall between the flights carries on as a guard.
			var gh := 1.07
			box(Vector3(MID, gh, zf - zl), Vector3(m0 + MID / 2.0, y0 + gh / 2.0, (zl + zf) / 2.0), _m.hall_paint, "cmu")
			_solid_body(Vector3(LANE, gh, 0.06), Vector3(a0 + LANE / 2.0, y0 + gh / 2.0, zf - 0.03), "steel")
			box(Vector3(LANE, 0.05, 0.06), Vector3(a0 + LANE / 2.0, y0 + gh, zf - 0.03), _m.rail, "steel", 0.0, false)
			for k in 8:
				box(Vector3(0.02, gh, 0.02), Vector3(a0 + LANE * (k + 0.5) / 8.0, y0 + gh / 2.0, zf - 0.03), _m.rail, "steel", 0.0, false)
	floor_y = 0.0


## Invisible ramp (collision only) along a flight's nosings, from its foot (z_a, y_a)
## to its head (z_b, y_b), over x0..x1.
func _ramp(x0: float, x1: float, z_a: float, y_a: float, z_b: float, y_b: float) -> void:
	if y_a > y_b:
		var tz := z_a
		var ty := y_a
		z_a = z_b
		y_a = y_b
		z_b = tz
		y_b = ty
	# A navigation link foot to head, so pathfinding always has the flight even
	# where the baked navmesh leaves a seam at a landing.
	var link := NavigationLink3D.new()
	link.bidirectional = true
	var mx := (x0 + x1) / 2.0
	var away := signf(z_b - z_a)
	link.start_position = Vector3(mx, y_a, z_a - away * 0.35)
	link.end_position = Vector3(mx, y_b, z_b + away * 0.35)
	add_child(link)
	var head := Vector3(mx, y_b, z_b)
	# The foot carries on 0.3 m down into the floor below, so it meets that floor in
	# an overlap, not a seam, and rides 3 cm over the nosings there. The head stops
	# dead level with the floor above: carried on up the slope it stood 16 cm proud
	# of that floor, a lip you could drop off going up but never step over coming
	# down.
	var dir := Vector2(z_b - z_a, y_b - y_a).normalized()
	z_a -= dir.x * RAMP_FOOT
	y_a -= dir.y * RAMP_FOOT - RAMP_LIFT
	var dz := z_b - z_a
	var dy := y_b - y_a
	var L := Vector2(dz, dy).length()
	# The box's top face is the line foot to head: its middle sits half its thickness
	# below that line.
	var up := Vector2(-dy, dz) / L
	if up.y < 0.0:
		up = -up
	var body := StaticBody3D.new()
	body.set_meta("material", "concrete")
	body.set_meta("ramp_head", head)
	body.set_meta("ramp_away", away)
	body.position = Vector3(mx, (y_a + y_b) / 2.0 - up.y * RAMP_T / 2.0, (z_a + z_b) / 2.0 - up.x * RAMP_T / 2.0)
	body.rotation.x = -atan2(dy, dz)
	var sh := BoxShape3D.new()
	sh.size = Vector3(x1 - x0, RAMP_T, L)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	body.add_child(cs)
	add_child(body)


const RAMP_FOOT := 0.3           ## How far a stair ramp carries on below its foot.
const RAMP_LIFT := 0.03          ## How far it rides over the nosings at the foot (none at the head).
const RAMP_T := 0.04


# ================================================================== roof access

const HATCH := 1.0               ## Roof hatch, 3 ft 3 in square.
const PH_W := 2.8                ## Roof access room, 9 ft 2 in square outside,
const PH_D := 2.7
const PH_H := 2.6                ## 8 ft 6 in tall.


## Where the roof hatch, its little room and the outside ladder go.
func _plan_roof_access() -> void:
	var hall: Dictionary = {}
	for r: Dictionary in plan:
		if r.kind == "corridor" and r.floor == floors - 1 and not r.has("wing"):
			hall = r
	if hall.is_empty():
		return
	var by := _bands()
	# The hatch ladder stands against a hall wall: one with no door or atrium near it.
	var options: Array = []
	for side: String in ["zmin", "zmax"]:
		var bad: Array = []
		for o: Dictionary in hall.openings:
			if o.side == side:
				bad.append(Vector2(o.c - o.w / 2.0 - 0.8, o.c + o.w / 2.0 + 0.8))
		var exterior := not _pieces_of(hall, side, floors - 1).is_empty()
		for q: Dictionary in by.get(floors - 1, []):
			if q.kind in OVERLOOKED:
				var e := _edge(hall, q)
				if not e.is_empty() and e.side_a == side:
					bad.append(Vector2(e.lo - 1.0, e.hi + 1.0))
		var x: float = hall.x0 + 2.0
		while x < hall.x1 - 2.0:
			var ok := true
			for b: Vector2 in bad:
				if x > b.x - 0.5 and x < b.y + 0.5:
					ok = false
					break
			if ok:
				options.append({side = side, x = x, exterior = exterior})
			x += 0.25
	if options.is_empty():
		return
	# Interior walls first (an outside wall would put the room on the parapet).
	var inner := options.filter(func(o): return not o.exterior)
	var pick: Dictionary = (inner if not inner.is_empty() else options)[_rng.randi() % (inner if not inner.is_empty() else options).size()]
	var out_z := 1.0 if pick.side == "zmin" else -1.0          # from the wall into the hall
	var line: float = hall.z0 if pick.side == "zmin" else hall.z1
	var face_z := line + out_z * ((EXT_T if pick.exterior else INT_T) / 2.0)
	var hx: float = pick.x
	var hz0 := minf(face_z, face_z + out_z * HATCH)
	# The room: the hatch at one end, the door at the other (whichever end fits the hall).
	var toward := 1.0 if hx + PH_W < hall.x1 - 0.5 else -1.0
	var rx0 := hx - 0.75 if toward > 0.0 else hx + 0.75 - PH_W
	var rz0 := line if out_z > 0.0 else line - PH_D
	roof_access = {
		hall = hall, hx = hx, face_z = face_z, out_z = out_z, line = line, toward = toward,
		hatch = Rect2(hx - HATCH / 2.0, hz0, HATCH, HATCH),
		room = Rect2(rx0, rz0, PH_W, PH_D),
	}
	roof_access.ext = _outside_ladder
	# Keep lockers and the like off the wall under the hatch.
	hall.openings.append({side = pick.side, c = hx, w = 1.4, kind = "ladder"})


var _outside_ladder := {}


## A stretch of outside wall that runs from the ground to the main roof with no
## door near: back of the school first, then the ends, then the front. Claimed
## before the windows go in, so they leave it clear.
func _reserve_outside_ladder() -> void:
	for side: String in ["zmin", "xmin", "xmax", "zmax"]:
		var spots: Array = []
		for p: Dictionary in _pieces:
			if p.side != side or not p.top or p.band != floors - 1 or p.room.floor + p.room.nb != floors or p.room.get("detached", false):
				continue
			var t: float = p.lo + 1.0
			while t < p.hi - 1.0:
				if _wall_clear_to_ground(p, t):
					spots.append({side = side, c = p.c, t = t, axis = p.axis})
				t += 0.5
		if spots.is_empty():
			continue
		var s: Dictionary = spots[_rng.randi() % spots.size()]
		s.out = {xmin = Vector3.LEFT, xmax = Vector3.RIGHT, zmin = Vector3.FORWARD, zmax = Vector3.BACK}[side]
		s.top = floors * SH
		for p: Dictionary in _ladder_line(s):
			p.ops.append({c = s.t, w = 1.2, kind = "ladder"})      # nothing built, just spacing
		_outside_ladder = s
		return


## The outside wall pieces, ground to roof, a ladder at `s` goes up.
func _ladder_line(s: Dictionary) -> Array:
	return _pieces.filter(func(p): return p.side == s.side and absf(p.c - s.c) < 0.01 and p.lo < s.t and p.hi > s.t)


func _wall_clear_to_ground(top: Dictionary, t: float) -> bool:
	for b in floors:
		var found := false
		for p: Dictionary in _pieces:
			if p.band != b or p.side != top.side or absf(p.c - top.c) > 0.01 or p.lo > t - 0.9 or p.hi < t + 0.9:
				continue
			found = true
			for o: Dictionary in p.ops:
				if absf(o.c - t) < o.w / 2.0 + 0.7:
					return false
		if not found:
			return false
	# Nothing built right outside (another wing, the pool house).
	var out: Vector2 = {xmin = Vector2(-1, 0), xmax = Vector2(1, 0), zmin = Vector2(0, -1), zmax = Vector2(0, 1)}[top.side]
	var P := (Vector2(t, top.c) if top.axis == "z" else Vector2(top.c, t)) + out * 1.4
	for r: Dictionary in plan:
		if Rect2(r.x0, r.z0, r.x1 - r.x0, r.z1 - r.z0).grow(0.3).has_point(P):
			return false
	return true


func _build_roof_access() -> void:
	if roof_access.is_empty():
		return
	var steel := mat("ladder_steel", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.62, 0.64, 0.66)
		m.metallic = 0.55
		m.roughness = 0.45
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m)
	var H := floors * SH
	var deck := H + ROOF_T
	var ra := roof_access
	var hx: float = ra.hx
	var oz: float = ra.out_z
	var face_z: float = ra.face_z
	var hatch: Rect2 = ra.hatch
	# Shaft lining through the plenum, hall ceiling to roof deck.
	floor_y = (floors - 1) * SH + CEIL
	var lining := SH - CEIL
	var far_z := face_z + oz * HATCH
	box(Vector3(HATCH + 0.08, lining, 0.04), Vector3(hx, lining / 2.0, far_z + oz * 0.02), _m.hall_paint, "drywall")
	for sx in [-1.0, 1.0]:
		box(Vector3(0.04, lining, HATCH), Vector3(hx + sx * (HATCH / 2.0 + 0.02), lining / 2.0, hatch.get_center().y), _m.hall_paint, "drywall")
	# The room on the roof.
	floor_y = deck
	var rm: Rect2 = ra.room
	var x0 := rm.position.x
	var x1 := rm.end.x
	var z0 := rm.position.y
	var z1 := rm.end.y
	var T := 0.2
	var layers := [[0.1, "cmu", _m.hall_paint], [0.1, "brick", _m.brick]]
	var door_x: float = x1 if ra.toward > 0.0 else x0
	var door := {c = (z0 + z1) / 2.0 + oz * 0.25, w = 0.95, kind = "door", door = _door("steel"), head = DOOR_HEAD}
	_wall_along("z", z0, x0 - T / 2.0, x1 + T / 2.0, layers, 1.0, [], PH_H)
	_wall_along("z", z1, x0 - T / 2.0, x1 + T / 2.0, layers, -1.0, [], PH_H)
	_wall_along("x", x0, z0 + T / 2.0, z1 - T / 2.0, layers, 1.0, _expand(door) if door_x == x0 else [], PH_H)
	_wall_along("x", x1, z0 + T / 2.0, z1 - T / 2.0, layers, -1.0, _expand(door) if door_x == x1 else [], PH_H)
	box(Vector3(PH_W + T + 0.1, 0.2, PH_D + T + 0.1), Vector3(rm.get_center().x, PH_H + 0.1, rm.get_center().y), _m.roof, "concrete")
	ra.door_x = door_x
	# A guard rail along the open side of the hatch.
	_railing({axis = "z", c = far_z + oz * 0.05, lo = hx - HATCH / 2.0, hi = hx + HATCH / 2.0}, [])
	# One caged light over the hatch.
	var l := OmniLight3D.new()
	l.position = Vector3(rm.get_center().x, deck + PH_H - 0.4, rm.get_center().y)
	l.light_color = Color(1.0, 0.92, 0.78)
	l.light_energy = 0.9
	l.omni_range = 3.2
	l.add_to_group(LightFixture.GROUP)
	add_child(l)
	var bulb := SphereMesh.new()
	bulb.radius = 0.08
	bulb.height = 0.16
	bulb.radial_segments = 10
	bulb.rings = 5
	LightFixture.make(self, bulb, _m.troffer, Vector3(0.18, 0.18, 0.18), Vector3(l.position.x, deck + PH_H - 0.12, l.position.z), [l])
	floor_y = 0.0
	# Ladder down the hatch into the hall: off at the top beside the hatch, toward the door.
	var exit := Vector3(hx + ra.toward * (HATCH / 2.0 + 0.45), deck, face_z + oz * 0.55)
	ladders.append(Ladder.make(self, Vector3(hx, 0.0, face_z), Vector3(0, 0, oz), (floors - 1) * SH, deck + 1.0, deck, exit, steel))
	# The ladder up the outside, over the parapet onto the roof.
	var ext: Dictionary = ra.ext
	if not ext.is_empty():
		var out: Vector3 = ext.out
		var along := Vector3(ext.t, 0.0, ext.c) if ext.axis == "z" else Vector3(ext.c, 0.0, ext.t)
		var face := along + out * (EXT_T / 2.0)
		var top := deck + PARAPET
		var on_roof := along - out * (EXT_T / 2.0 + 0.65)
		on_roof.y = deck
		ladders.append(Ladder.make(self, face + Vector3(0, ground_y, 0), out, ground_y, top + 1.05, top, on_roof, steel, EXT_T))


# ================================================================== gym, stage, pool

func _build_specials() -> void:
	floor_y = 0.0
	for r: Dictionary in plan:
		match r.kind:
			"natatorium":
				_build_pool(r)
			"auditorium":
				_build_stage(r)
	_build_campus()


func _build_pool(r: Dictionary) -> void:
	var p := pool_rect
	var d := POOL_DEPTH
	var c := p.get_center()
	box(Vector3(p.size.x, 0.3, p.size.y), Vector3(c.x, -d - 0.15, c.y), _m.pool_tile, "concrete")
	for side in [-1.0, 1.0]:
		box(Vector3(p.size.x, d, 0.05), Vector3(c.x, -d / 2.0, c.y + side * (p.size.y / 2.0 - 0.025)), _m.pool_tile, "concrete", 0.0, false)
		box(Vector3(0.05, d, p.size.y), Vector3(c.x + side * (p.size.x / 2.0 - 0.025), -d / 2.0, c.y), _m.pool_tile, "concrete", 0.0, false)
	# Lane lines on the bottom, coping round the edge.
	var dark := flat("lane_tile", Color(0.1, 0.14, 0.25), 0.3)
	for i in 6:
		box(Vector3(p.size.x - 3.0, 0.01, 0.25), Vector3(c.x, -d + 0.006, p.position.y + p.size.y * (i + 0.5) / 6.0), dark, "concrete", 0.0, false)
	var coping := flat("coping", Color(0.85, 0.84, 0.8), 0.6)
	for side in [-1.0, 1.0]:
		box(Vector3(p.size.x + 0.6, 0.03, 0.3), Vector3(c.x, 0.015, c.y + side * (p.size.y / 2.0 + 0.15)), coping, "concrete", 0.0, false)
		box(Vector3(0.3, 0.03, p.size.y), Vector3(c.x + side * (p.size.x / 2.0 + 0.15), 0.015, c.y), coping, "concrete", 0.0, false)
	# Steps out at one corner of the shallow end.
	var n := 4
	var rise := d / n
	var sx0 := p.position.x
	var sz0 := p.position.y
	for i in n:
		var top := -d + (i + 1) * rise
		var run := (n - i) * 0.32
		box(Vector3(run, top + d, 1.6), Vector3(sx0 + run / 2.0, (top - d) / 2.0, sz0 + 0.8), _m.pool_tile, "concrete")
	_ramp_x(sz0, sz0 + 1.6, sx0 + n * 0.32 + 0.32, -d, sx0 + 0.32, 0.0)
	var water := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(p.size.x, 0.02, p.size.y)
	water.mesh = bm
	water.material_override = _m.water
	water.position = Vector3(c.x, -0.22, c.y)
	add_child(water)
	r.items.append(p.grow(0.3))


## Like _ramp, rising along -x from (x_a, y_a) to (x_b, y_b).
func _ramp_x(z0: float, z1: float, x_a: float, y_a: float, x_b: float, y_b: float) -> void:
	var dx := x_b - x_a
	var dy := y_b - y_a
	var body := StaticBody3D.new()
	body.set_meta("material", "concrete")
	body.position = Vector3((x_a + x_b) / 2.0, (y_a + y_b) / 2.0 + 0.01, (z0 + z1) / 2.0)
	body.rotation.z = atan2(dy, dx)
	var sh := BoxShape3D.new()
	sh.size = Vector3(Vector2(dx, dy).length(), 0.04, z1 - z0)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	body.add_child(cs)
	add_child(body)


## The stage at the far end, with steps up at both sides.
func _build_stage(r: Dictionary) -> void:
	var far_x := not _mirror           # the stage is at the end away from the school
	var depth := 6.5
	var h := 0.9
	var sx0: float = r.x1 - depth if far_x else r.x0
	var sx1: float = sx0 + depth
	box(Vector3(depth, h, r.z1 - r.z0 - 0.2), Vector3((sx0 + sx1) / 2.0, h / 2.0, (r.z0 + r.z1) / 2.0), _m.stage, "wood")
	box(Vector3(depth, 0.02, r.z1 - r.z0 - 0.2), Vector3((sx0 + sx1) / 2.0, h + 0.01, (r.z0 + r.z1) / 2.0), _m.stage, "wood", 0.0, false)
	var front: float = sx0 if far_x else sx1
	var dir := -1.0 if far_x else 1.0
	for zs: float in [r.z0 + 1.2, r.z1 - 1.2]:
		for i in 3:
			var top := h * (3 - i) / 4.0
			box(Vector3(0.3, top, 1.6), Vector3(front + dir * (0.15 + i * 0.3), top / 2.0, zs), _m.stage, "wood")
		_ramp_x(zs - 0.8, zs + 0.8, front + dir * 1.2, 0.0, front, h)
	r.items.append(Rect2(minf(sx0, front + dir * 1.2), r.z0, depth + 1.2, r.z1 - r.z0))
	# Curtain.
	var curtain := flat("curtain", Color(0.45, 0.06, 0.08), 0.9)
	box(Vector3(0.05, r.nb * SH - h - 1.2, r.z1 - r.z0 - 0.4), Vector3(front - dir * 1.0, h + (r.nb * SH - h - 1.2) / 2.0, (r.z0 + r.z1) / 2.0), curtain, "upholstery", 0.0, false)


# ================================================================== site

func _ground() -> void:
	floor_y = 0.0
	var site := _bounds.merge(Rect2(_bounds.position.x, _bounds.end.y, _bounds.size.x, 45.0)).grow(30.0)
	var holes: Array = [pool_rect] if has.pool else []
	var parts: Array = [site]
	for h: Rect2 in holes:
		var next: Array = []
		for p: Rect2 in parts:
			next.append_array(_minus(p, h))
		parts = next
	for p: Rect2 in parts:
		box(Vector3(p.size.x, 2.0, p.size.y), Vector3(p.get_center().x, -1.0, p.get_center().y), _m.lawn, "concrete")


func _lot() -> void:
	floor_y = 0.0
	var bx0 := _bounds.position.x
	var bx1 := _bounds.end.x
	# Front walk along the building (past the ends of any wings out the front, with a walk
	# up the forecourt to the doors), then the lot: a bus lane and three rows of stalls.
	var fz: float = maxf(Z1, _bounds.end.y)
	box(Vector3(bx1 - bx0 + 4.0, 0.02, 4.0), Vector3((bx0 + bx1) / 2.0, 0.01, fz + 2.0), _m.concrete, "concrete", 0.0, false)
	if fz > Z1 + 0.5:
		box(Vector3(4.0, 0.02, fz - Z1), Vector3(entry.x, 0.01, (Z1 + fz) / 2.0), _m.concrete, "concrete", 0.0, false)
	lot_z = fz + 4.0
	var depth := 32.0
	lot_rect = Rect2(bx0 - 2.0, lot_z, bx1 - bx0 + 4.0, depth)
	box(Vector3(lot_rect.size.x, 0.02, depth), Vector3(lot_rect.get_center().x, 0.0, lot_rect.get_center().y), _m.asphalt, "concrete", 0.0, false)
	box(Vector3(lot_rect.size.x, 0.12, 0.2), Vector3(lot_rect.get_center().x, 0.06, lot_z), flat("curb", Color(0.62, 0.62, 0.6)), "concrete", 0.0, false)
	var white := flat("stripe", Color(0.92, 0.92, 0.88))
	var yellow := flat("lane", Color(0.85, 0.7, 0.2))
	box(Vector3(lot_rect.size.x - 4.0, 0.005, 0.12), Vector3(lot_rect.get_center().x, 0.013, lot_z + 3.5), yellow, "concrete", 0.0, false)
	var rows := [[lot_z + 7.0, 1.0], [lot_z + 19.5, -1.0], [lot_z + 25.0, 1.0]]     # [front edge z, nose direction]
	var sw := 2.75
	var n := int((lot_rect.size.x - 6.0) / sw)
	var x0 := lot_rect.get_center().x - n * sw / 2.0
	for row: Array in rows:
		var z0: float = row[0]
		for i in n + 1:
			box(Vector3(0.1, 0.005, 5.3), Vector3(x0 + i * sw, 0.013, z0 + 2.75), white, "concrete", 0.0, false)
		for i in n:
			if _rng.randf() < 0.45:
				var car := Node3D.new()
				car.position = Vector3(x0 + (i + 0.5) * sw + _rng.randf_range(-0.15, 0.15), 0.0, z0 + 2.75)
				car.rotation_degrees.y = (0.0 if row[1] > 0.0 else 180.0) + _rng.randf_range(-3.0, 3.0)
				add_child(car)
				_f.car(car, 0.0, 0.0)
	# Light poles down the island between the back rows.
	var pole := flat("pole", Color(0.35, 0.36, 0.37), 0.5, 0.5)
	var x := x0 + 8.0
	while x < x0 + n * sw - 4.0:
		cylinder(0.12, 9.0, Vector3(x, 4.5, lot_z + 25.0), pole, "steel")
		box(Vector3(0.9, 0.2, 0.5), Vector3(x, 9.0, lot_z + 25.0), pole, "steel", 0.0, false)
		x += 18.0
	# Flag pole by the front walk, a canopy over the doors.
	var fx := entry.x + (7.0 if fz <= Z1 + 0.5 else 3.2)
	var fzp := Z1 + (2.5 if fz <= Z1 + 0.5 else 6.0)
	cylinder(0.07, 10.0, Vector3(fx, 5.0, fzp), flat("flagpole", Color(0.85, 0.86, 0.88), 0.3, 0.7), "steel")
	var flag := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(1.6, 1.0, 0.01)
	flag.mesh = fm
	flag.material_override = _m.flag
	flag.position = Vector3(fx + 0.85, 9.4, fzp)
	add_child(flag)
	box(Vector3(5.0, 0.15, 3.0), Vector3(entry.x, 3.05, Z1 + 1.5), flat("canopy", Color(0.3, 0.32, 0.34), 0.5, 0.4), "sheet_metal")
	for s in [-1.0, 1.0]:
		cylinder(0.08, 3.0, Vector3(entry.x + s * 2.3, 1.5, Z1 + 2.8), pole, "steel")


func spawn_candidates() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var x := lot_rect.position.x + 1.5
	while x < lot_rect.end.x - 1.0:
		for dz in [2.0, 5.0, 10.0, 15.0, 22.5, 28.0, 31.0]:
			out.append(Vector3(x, 0.0, lot_z + dz))
		x += 2.0
	return out


# ================================================================== materials

func _img_cmu(c: Color, seed_v: int) -> Image:
	## 8 x 16 in block, two to a row, four rows (one repeat = 32 in).
	var img := Image.create(4, 4, false, Image.FORMAT_RGB8)
	img.fill(c)
	img.set_meta("hi", func(px: int) -> Image: return hi_blocks(px, c, c.darkened(0.12), 2, 4, 0.5, 1.0 / 64.0, 0.012, false, 0.07, 40, seed_v))
	return img


func _img_act() -> Image:
	## 2 x 4 ft lay-in tiles in a white grid (one repeat = 4 ft).
	var c := Color(0.89, 0.89, 0.87)
	var img := Image.create(4, 4, false, Image.FORMAT_RGB8)
	img.fill(c)
	img.set_meta("hi", func(px: int) -> Image: return hi_blocks(px, c, Color(0.97, 0.97, 0.96), 1, 2, 0.0, 1.0 / 64.0, 0.0, false, 0.09, 48, 31))
	return img


func _img_flag() -> Image:
	var img := Image.create(64, 40, false, Image.FORMAT_RGB8)
	for y in 40:
		var stripe := int(y * 13 / 40.0)
		for x in 64:
			var c := Color(0.7, 0.1, 0.14) if stripe % 2 == 0 else Color(0.95, 0.95, 0.95)
			if x < 26 and stripe < 7:
				c = Color(0.15, 0.18, 0.4)
				if (x % 4 == 2) and (y % 4 == 2):
					c = Color(0.95, 0.95, 0.95)
			img.set_pixel(x, y, c)
	return img


func _materials() -> void:
	var cmu_cols := [Color(0.88, 0.85, 0.76), Color(0.9, 0.88, 0.8), Color(0.78, 0.84, 0.88), Color(0.8, 0.87, 0.8), Color(0.9, 0.86, 0.68), Color(0.85, 0.85, 0.84)]
	var builtin: Array = []
	for i in cmu_cols.size():
		builtin.append(textured("cmu_%d" % i, _img_cmu(cmu_cols[i], 40 + i), 0.81, 0.85))
	# Rooms get the everyday paints; the school colours (maroon, navy, gold) and
	# glazed block go in the halls now and then.
	const ACCENT := ["maroon", "navy", "gold", "glazed"]
	_paints = textures.pool_except("walls", ACCENT + ["drywall"], builtin)
	_m.hall_paint = _paints[_rng.randi() % _paints.size()]
	if _rng.randf() < 0.45:
		_m.hall_paint = textures.pick_named("walls", ACCENT, [_m.hall_paint], _rng)
	_m.office_paint = textures.pick_named("walls", ["drywall"], [_paints[0]], _rng)
	_m.gym_paint = textures.pick("walls", [textured("cmu_gym", _img_cmu(Color(0.86, 0.84, 0.8), 61), 0.81, 0.85)], _rng)
	_m.wall_tile = textures.pick("walls/tile", [textured("wall_tile", img_checker(Color(0.92, 0.92, 0.9), Color(0.86, 0.87, 0.86), 32, 8), 1.2, 0.3)], _rng)
	var bricks: Array = []
	for c: Color in [Color(0.55, 0.25, 0.18), Color(0.62, 0.34, 0.24), Color(0.7, 0.55, 0.4), Color(0.48, 0.22, 0.18)]:
		bricks.append(textured("brick_%s" % c.to_html(), img_brick(c, Color(0.75, 0.73, 0.68)), 0.6, 0.9))
	_m.brick = textures.pick("exterior/brick", bricks, _rng)
	var vcts: Array = []
	for pair: Array in [[Color(0.86, 0.84, 0.76), Color(0.7, 0.66, 0.56)], [Color(0.85, 0.85, 0.83), Color(0.55, 0.6, 0.66)], [Color(0.9, 0.88, 0.82), Color(0.82, 0.8, 0.74)]]:
		vcts.append(textured("vct_%s" % pair[1].to_html(), img_checker(pair[0], pair[1], 32, 4), 1.22, 0.5))
	_m.vct = textures.pick("floors/vinyl", vcts, _rng)
	var terrazzo: Material = textures.pick("floors/terrazzo", [textured("terrazzo", img_noise(Color(0.78, 0.76, 0.72), 0.09, 64, 13), 0.8, 0.3)], _rng)
	_m.hall_floor = terrazzo if _rng.randf() < 0.5 else _m.vct
	var tile_b := [textured("floor_tile", img_checker(Color(0.82, 0.8, 0.76), Color(0.76, 0.74, 0.7), 32, 4), 0.6, 0.35)]
	_m.tile = textures.pick("floors/tile", tile_b, _rng)
	# Each wet room gets the tile it would really have.
	_m.restroom_floor = textures.pick_named("floors/tile", ["hex", "ceramic"], tile_b, _rng)
	_m.kitchen_floor = textures.pick_named("floors/tile", ["quarry"], tile_b, _rng)
	_m.locker_floor = textures.pick_named("floors/tile", ["epoxy", "ceramic"], tile_b, _rng)
	_m.deck_floor = textures.pick_named("floors/tile", ["pool"], tile_b, _rng)
	_m.pool_wall = textures.pick_named("walls/tile", ["mosaic"], [_m.wall_tile], _rng)
	_m.maple = textures.pick_named("floors/wood", ["gym"], [textured("maple", img_boards(Color(0.82, 0.64, 0.42), Color(0.7, 0.52, 0.32), 16, true, 64, 0.03), 1.0, 0.3)], _rng)
	_m.sport_floor = flat("sport_floor", Color(0.3, 0.34, 0.4), 0.8)      # the fieldhouse's poured rubber (no dice drawn)
	_m.carpet = textures.pick("floors/carpet", [textured("school_carpet", img_noise(Color(0.32, 0.36, 0.45), 0.05, 32, 17), 0.4, 1.0)], _rng)
	# Lay-in tile only: not the mall's gypsum or metal slats, the bank's plaster or the
	# theater's starfield, black acoustic tile or coffers (malls borrow those folders).
	var acts := textures.pool_except("ceilings", ["starfield", "acoustic_black", "coffer", "gypsum", "metal_linear", "plaster"],
		[textured("act", _img_act(), 1.22, 1.0)])
	_m.act = acts[_rng.randi() % acts.size()]
	_m.roof = textures.pick("roofs", [textured("flat_roof", img_noise(Color(0.55, 0.55, 0.53), 0.08, 32, 19), 1.0, 1.0)], _rng)
	_m.concrete = textures.pick("ground/concrete", [textured("concrete", img_noise(Color(0.68, 0.67, 0.64), 0.04, 32, 8), 1.2, 0.95)], _rng)
	_m.asphalt = textures.pick("ground/asphalt", [textured("asphalt", img_noise(Color(0.2, 0.2, 0.21), 0.05, 32, 9), 1.0, 0.95)], _rng)
	_m.lawn = textures.pick("ground/lawn", [textured("lawn", img_noise(Color(0.3, 0.45, 0.2), 0.06, 32, 7), 1.5, 1.0)], _rng)
	_m.slab = flat("slab_edge", Color(0.7, 0.7, 0.68), 0.9)
	_m.deck = flat("deck", Color(0.88, 0.88, 0.86), 0.9)
	_m.stair_floor = textures.pick("floors/rubber", [flat("stair_rubber", Color(0.18, 0.18, 0.19), 0.8)], _rng)
	_m.tread = textures.pick_named("floors/rubber", ["disc", "tread"], [flat("stair_tread", Color(0.2, 0.2, 0.21), 0.8)], _rng)
	_m.rail = flat("rail", Color(0.92, 0.92, 0.9), 0.4, 0.3)
	_m.stage = textures.pick_named("floors/wood", ["stage"], [textured("stage", img_boards(Color(0.4, 0.28, 0.18), Color(0.3, 0.2, 0.12), 8, true, 64, 0.05), 1.0, 0.5)], _rng)
	_m.pool_tile = textured("pool_tile", img_checker(Color(0.62, 0.82, 0.9), Color(0.55, 0.76, 0.86), 32, 8), 0.6, 0.3)
	_m.troffer = mat("troffer", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.97, 0.98, 1.0)
		m.emission_enabled = true
		m.emission = Color(0.92, 0.96, 1.0)
		m.emission_energy_multiplier = 1.1
		return m)
	_m.water = mat("water", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.3, 0.6, 0.75, 0.45)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.05
		m.metallic = 0.2
		return m)
	var flag_img := _img_flag()
	_m.flag = mat("flag", func():
		var m := StandardMaterial3D.new()
		m.albedo_texture = ImageTexture.create_from_image(flag_img)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m)


func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.58, 0.7, 0.86)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.62, 0.68)
	env.ambient_light_energy = 0.13       # low, so a room with its lights shot out goes dark
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.72, 0.85)
	env.fog_density = 0.003
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(_rng.randf_range(-55, -35), _rng.randf_range(-60, 60), 0)
	sun.light_energy = 1.15
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)


# ================================================================== furniture

const ROT := {zmin = 0.0, zmax = 180.0, xmin = 90.0, xmax = 270.0}


func _furnish_all() -> void:
	var n := plan.size()
	for i in n:
		var r: Dictionary = plan[i]
		if r.kind == "stair":
			continue
		if i % 2 == 0:
			await _step(0.5 + 0.28 * i / n, "Furnishing: %s" % r.name)
		_grid_setup(r)
		floor_y = r.floor * SH
		_furnish_room(r)
		_spots(r)
	floor_y = 0.0


## What goes in a room (the bank overrides this with its own rooms).
func _furnish_room(r: Dictionary) -> void:
	match r.kind:
		"corridor": _hall(r)
		"lobby": _lobby(r)
		"classroom": _classroom(r)
		"wood_shop": _wood_shop(r)
		"home_ec": _home_ec(r)
		"robotics_lab": _robotics(r)
		"tv_studio": _tv_studio(r)
		"detention": _detention(r)
		"kindergarten": _kindergarten(r)
		"weight_room": _weight_room(r)
		"science_lab": _lab(r)
		"art_room": _art(r)
		"computer_lab": _computers(r)
		"music_room": _music(r)
		"library": _library(r)
		"teachers_lounge": _lounge(r)
		"principal", "counselor": _office(r)
		"main_office": _main_office(r)
		"nurse": _nurse(r)
		"restroom": _restroom(r)
		"locker_room": _locker_room(r)
		"janitor", "storage": _closet(r)
		"gym": _gym(r)
		"fieldhouse": _fieldhouse(r)
		"auditorium": _auditorium(r)
		"cafeteria": _cafeteria(r)
		"commons": _commons(r)
		"kitchen": _kitchen(r)
		"natatorium": _natatorium(r)


func _doors_on(r: Dictionary, side: String) -> Array:
	return r.openings.filter(func(o): return o.side == side and o.kind != "window")


func _wins_on(r: Dictionary, side: String) -> Array:
	return r.openings.filter(func(o): return o.side == side and o.kind == "window")


## The side to teach from: a wall with no doors or windows (else the fewest), between `sides`.
func _board_side(r: Dictionary, sides: Array) -> String:
	var best: String = sides[0]
	var score := INF
	for s: String in sides:
		var v: float = _doors_on(r, s).size() * 10.0 + _wins_on(r, s).size() * 3.0 + _rng.randf()
		if v < score:
			score = v
			best = s
	return best


## Rect `depth` deep against `side`, `a`..`b` along it (inside the room's inner rect).
func _against(r: Dictionary, side: String, a: float, b: float, depth: float) -> Rect2:
	var i := _inner(r)
	match side:
		"zmin": return Rect2(a, i.position.y, b - a, depth)
		"zmax": return Rect2(a, i.end.y - depth, b - a, depth)
		"xmin": return Rect2(i.position.x, a, depth, b - a)
	return Rect2(i.end.x - depth, a, depth, b - a)


## Stretches of a wall clear of doors / low windows (for lockers and counters).
func _runs(r: Dictionary, side: String, pad := 0.3, low_windows := false, end_pad := 0.3) -> Array:
	var span := _side_span(r, side)
	var cuts: Array = []
	for o: Dictionary in r.openings:
		if o.side != side or (o.kind == "window" and not (low_windows and o.get("sill", 1.0) < 1.0)):
			continue
		cuts.append(Vector2(o.c - o.w / 2.0 - pad, o.c + o.w / 2.0 + pad))
	cuts.sort_custom(func(p, q): return p.x < q.x)
	var out: Array = []
	var cur: float = span.x + end_pad
	for c: Vector2 in cuts:
		if c.x > cur:
			out.append(Vector2(cur, minf(c.x, span.y - end_pad)))
		cur = maxf(cur, c.y)
	if span.y - end_pad > cur:
		out.append(Vector2(cur, span.y - end_pad))
	return out


## Something on a wall at `t` along it (no footprint).
func _hang_on(r: Dictionary, side: String, fn: String, w: float, t: float, args: Array = [], doors_ok := false) -> bool:
	if not doors_ok:
		for o: Dictionary in r.openings:
			if o.side == side and absf(o.c - t) < o.w / 2.0 + w / 2.0 + 0.1:
				return false
	var n := Node3D.new()
	var inset := INT_T / 2.0 + 0.005
	match side:
		"zmin": n.position = Vector3(t, 0, r.z0 + inset)
		"zmax": n.position = Vector3(t, 0, r.z1 - inset)
		"xmin": n.position = Vector3(r.x0 + inset, 0, t)
		"xmax": n.position = Vector3(r.x1 - inset, 0, t)
	n.rotation_degrees.y = ROT[side]
	n.position.y = r.floor * SH
	add_child(n)
	var a: Array = [n, w]
	a.append_array(args)
	_f.callv(fn, a)
	# Nothing hung low behind something already standing against the wall (lockers,
	# shelves), and whatever it is, nothing below door height goes across a doorway.
	var box := _piece_aabb(n)
	if box.size != Vector3.ZERO and box.position.y - r.floor * SH < 1.95:
		if _overlaps(Rect2(box.position.x, box.position.z, box.size.x, box.size.z), r.items):
			n.get_parent().remove_child(n)
			n.queue_free()
			return false
	return _keep_piece(r, n, fn)


## Pieces in rows facing `board`: w across, d deep, from front_gap to back_gap off the walls.
func _grid_of(r: Dictionary, board: String, fn: String, w: float, d: float, pitch_w: float, pitch_d: float, front_gap: float, back_gap: float, side_gap: float, args: Array = []) -> int:
	var inner := _inner(r)
	var depth_x := board in ["xmin", "xmax"]
	var deep: float = inner.size.x if depth_x else inner.size.y
	var across: float = inner.size.y if depth_x else inner.size.x
	var a0: float = inner.position.y if depth_x else inner.position.x
	var cols := int((across - 2.0 * side_gap - w) / pitch_w) + 1
	if cols < 1:
		return 0
	var start := a0 + across / 2.0 - (cols - 1) * pitch_w / 2.0
	var placed := 0
	var t := front_gap + d / 2.0
	while t + d / 2.0 <= deep - back_gap + 0.001:
		for c in cols:
			var s := start + c * pitch_w
			var rect: Rect2
			match board:
				"zmin": rect = Rect2(s - w / 2.0, inner.position.y + t - d / 2.0, w, d)
				"zmax": rect = Rect2(s - w / 2.0, inner.end.y - t - d / 2.0, w, d)
				"xmin": rect = Rect2(inner.position.x + t - d / 2.0, s - w / 2.0, d, w)
				_: rect = Rect2(inner.end.x - t - d / 2.0, s - w / 2.0, d, w)
			if not _place(r, fn, w, d, {at = rect, rot = ROT[board], tries = 1, args = args}).is_empty():
				placed += 1
		t += pitch_d
	return placed


## A piece at a spot `t` deep from `board` and `s` across (centre), facing the board (or away).
func _at(r: Dictionary, board: String, fn: String, w: float, d: float, t: float, s: float, away := false, args: Array = []) -> Dictionary:
	var inner := _inner(r)
	var rect: Rect2
	match board:
		"zmin": rect = Rect2(s - w / 2.0, inner.position.y + t - d / 2.0, w, d)
		"zmax": rect = Rect2(s - w / 2.0, inner.end.y - t - d / 2.0, w, d)
		"xmin": rect = Rect2(inner.position.x + t - d / 2.0, s - w / 2.0, d, w)
		_: rect = Rect2(inner.end.x - t - d / 2.0, s - w / 2.0, d, w)
	return _place(r, fn, w, d, {at = rect, rot = fmod(ROT[board] + (180.0 if away else 0.0), 360.0), tries = 1, args = args})


func _across_mid(r: Dictionary, board: String) -> float:
	return (r.z0 + r.z1) / 2.0 if board in ["xmin", "xmax"] else (r.x0 + r.x1) / 2.0


func _across_len(r: Dictionary, board: String) -> float:
	return r.z1 - r.z0 if board in ["xmin", "xmax"] else r.x1 - r.x0


func _hall(r: Dictionary) -> void:
	# A wing's hall runs along z; the block's (and the courtyard block's) along x.
	var along_z: bool = (r.z1 - r.z0) > (r.x1 - r.x0)
	var sides: Array = ["xmin", "xmax"] if along_z else ["zmin", "zmax"]
	var ends: Array = ["zmin", "zmax"] if along_z else ["xmin", "xmax"]
	var lo: float = r.z0 if along_z else r.x0
	var hi: float = r.z1 if along_z else r.x1
	var mid: float = (r.x0 + r.x1) / 2.0 if along_z else (r.z0 + r.z1) / 2.0
	for side: String in sides:
		for run: Vector2 in _runs(r, side, 0.25, true):
			var L := run.y - run.x
			if L < 0.61:
				continue
			if _rng.randf() < 0.12 and L > 2.0:
				# A drinking fountain in the run now and then.
				var c := run.x + 0.3
				_place(r, "drinking_fountain", 0.5, 0.45, {at = _against(r, side, c - 0.25, c + 0.25, 0.45), rot = ROT[side], tries = 1})
				run.x += 0.7
				L = run.y - run.x
			_place(r, "lockers", L, 0.38, {at = _against(r, side, run.x, run.y, 0.38), rot = ROT[side], side = side, tries = 1})
	for side: String in sides:
		var t := _rng.randf_range(lo + 4.0, hi - 4.0)
		_hang_on(r, side, "clock", 0.4, t)
	# Exit signs over the stairwells and the outside doors, extinguishers every ~20 m.
	for o: Dictionary in r.openings:
		if o.kind == "open" and o.w < 2.5:
			_hang_on(r, o.side, "exit_sign", 0.4, o.c, [], true)
	for side in ends:
		if not _doors_on(r, side).is_empty():
			_hang_on(r, side, "exit_sign", 0.4, mid, [], true)
	var x: float = lo + _rng.randf_range(3.0, 8.0)
	while x < hi - 2.0:
		var side: String = sides[_rng.randi() % 2]
		_hang_on(r, side, "fire_extinguisher", 0.35, x, [], true)
		x += _rng.randf_range(16.0, 24.0)
	# Benches down the middle now and then (like between locker rows).
	var bx: float = lo + _rng.randf_range(4.0, 9.0)
	while bx < hi - 4.0:
		if _rng.randf() < 0.35:
			var at := Rect2(mid - 0.175, bx - 0.9, 0.35, 1.8) if along_z else Rect2(bx - 0.9, mid - 0.175, 1.8, 0.35)
			_place(r, "hall_bench", 1.8, 0.35, {at = at, rot = 90.0 if along_z else 0.0, tries = 1})
		bx += _rng.randf_range(8.0, 14.0)
	_hang_on(r, sides[0] if _rng.randf() < 0.5 else sides[1], "pa_speaker", 0.3, _rng.randf_range(lo + 2.0, hi - 2.0), [], true)
	# Fire alarm pulls near each end; a bottle-filler fountain somewhere along the way.
	for end in [lo + 1.2, hi - 1.2]:
		_hang_on(r, sides[0], "fire_alarm", 0.12, end) or _hang_on(r, sides[1], "fire_alarm", 0.12, end)
	for _t in 4:
		var fx: float = _rng.randf_range(lo + 3.0, hi - 3.0)
		var fs: String = sides[0] if _rng.randf() < 0.5 else sides[1]
		if _hang_on(r, fs, "bottle_filler", 0.5, fx):
			break


func _lobby(r: Dictionary) -> void:
	var sides := ["xmin", "xmax"]
	_shuffle(sides)
	_place(r, "trophy_case", minf(2.4, r.z1 - r.z0 - 2.5), 0.5, {sides = [sides[0]], tall = true})
	_place(r, "bench", 1.6, 0.45, {sides = [sides[1]]})
	_place(r, "plant", 0.5, 0.5, {sides = ["zmax"], corner = true})
	_place(r, "plant", 0.5, 0.5, {sides = ["zmax"], corner = true})
	_hang_on(r, sides[1], "bulletin_board", 1.8, (r.z0 + r.z1) / 2.0 + 1.5)
	_place(r, "display_case", 1.6, 0.5, {sides = [sides[1]], tall = true})
	_place(r, "aquarium", 1.2, 0.45, {sides = ["zmax", sides[0]]})
	if r.nb > 1:
		_hang_on(r, sides[0], "banner", minf(3.6, r.z1 - r.z0 - 2.0), (r.z0 + r.z1) / 2.0, [], true)
		_hang_on(r, sides[1], "wall_flag", 0.3, r.z1 - 1.0, [], true)


func _classroom(r: Dictionary) -> void:
	var board := _board_side(r, ["xmin", "xmax", "zmin", "zmax"])
	var mid := _across_mid(r, board)
	_hang_on(r, board, "chalkboard", minf(3.6, _across_len(r, board) - 2.0), mid, [_rng.randf() < 0.4])
	_hang_on(r, _opposite(board), "clock", 0.4, mid)
	var off := _rng.randf_range(1.2, 2.0) * (1.0 if _rng.randf() < 0.5 else -1.0)
	_at(r, board, "teacher_desk", 1.5, 1.25, 1.1, mid + off, true)
	var lr := RandomNumberGenerator.new()
	lr.seed = hash([layout_seed, r.name, "layout"])
	var roll := lr.randi() % 100
	r.layout = "rows" if roll < LAYOUTS.rows else ("pods" if roll < LAYOUTS.rows + LAYOUTS.pods else "pairs")
	match r.layout:
		"pods":
			if _grid_of(r, board, "desk_pod", 1.24, 1.8, 2.2, 2.6, 2.6, 1.0, 0.9) == 0:
				_grid_of(r, board, "student_desk", 0.62, 0.9, 1.25, 1.35, 2.6, 1.0, 0.8)
		"pairs":
			if _grid_of(r, board, "pair_table", 1.3, 0.95, 1.75, 1.45, 2.6, 1.0, 0.8) == 0:
				_grid_of(r, board, "student_desk", 0.62, 0.9, 1.25, 1.35, 2.6, 1.0, 0.8)
		_:
			_grid_of(r, board, "student_desk", 0.62, 0.9, 1.25, 1.35, 2.6, 1.0, 0.8)
	_place(r, "bookshelf", 1.2, 0.35, {sides = [_opposite(board)], tall = true})
	_classroom_extras(r, board)


## The bits every classroom has: flag, TV, posters, a bulletin board, the bin.
func _classroom_extras(r: Dictionary, board: String) -> void:
	var span := _side_span(r, board)
	var corner: float = span.x + 0.5 if _rng.randf() < 0.5 else span.y - 0.5
	_hang_on(r, board, "wall_flag", 0.3, corner)
	if _rng.randf() < 0.5:
		_hang_on(r, board, "projector_screen", minf(2.0, (span.y - span.x) * 0.4), (span.x + span.y) / 2.0, [], true)
	var back := _opposite(board)
	var bs := _side_span(r, back)
	if _rng.randf() < 0.7:
		_hang_on(r, back, "wall_tv", 0.6, bs.x + 0.8 if _rng.randf() < 0.5 else bs.y - 0.8)
	_hang_on(r, back, "bulletin_board", minf(2.4, (bs.y - bs.x) - 3.0), (bs.x + bs.y) / 2.0)
	for side in [board, back, "xmin", "xmax", "zmin", "zmax"]:
		if _rng.randf() < 0.5:
			var sp := _side_span(r, side)
			_hang_on(r, side, "school_poster", 0.55, _rng.randf_range(sp.x + 1.0, sp.y - 1.0))
	_hang_on(r, board, "pencil_sharpener", 0.15, span.y - 1.0 if corner < (span.x + span.y) / 2.0 else span.x + 1.0)
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})
	if _rng.randf() < 0.5:
		_place(r, "recycling_bin", 0.4, 0.32, {corner = true})
	if _rng.randf() < 0.4:
		_place(r, "globe", 0.4, 0.4, {corner = true, tall = true})
	if _rng.randf() < 0.35:
		_place(r, "tv_cart", 0.75, 0.5, {corner = true, tall = true})
	elif _rng.randf() < 0.35:
		_place(r, "overhead_projector", 0.6, 0.45)
	if _rng.randf() < 0.4:
		_place(r, "cubbies", 1.8, 0.4, {sides = [back], tall = true})
	else:
		var free := _runs(r, back, 0.3)
		if not free.is_empty():
			var run: Vector2 = free[0]
			_hang_on(r, back, "coat_hooks", minf(2.4, run.y - run.x - 0.2), (run.x + run.y) / 2.0)
	_place(r, "filing_cabinet", 0.5, 0.65, {tall = true, corner = true})
	if _rng.randf() < 0.5:
		_place(r, "storage_cabinet", 0.9, 0.45, {tall = true, corner = true})
	if _rng.randf() < 0.25:
		_place(r, "kidney_table", 1.8, 1.4)
	if _rng.randf() < 0.2:
		_place(r, "book_cart", 0.9, 0.4)
	if _rng.randf() < 0.35:
		var ms: String = ["xmin", "xmax", "zmin", "zmax"].filter(func(sd): return sd != board and sd != back)[_rng.randi() % 2]
		var msp := _side_span(r, ms)
		_hang_on(r, ms, "map_rack", 1.4, (msp.x + msp.y) / 2.0)


func _wood_shop(r: Dictionary) -> void:
	var board := _board_side(r, ["xmin", "xmax", "zmin", "zmax"])
	_hang_on(r, board, "chalkboard", minf(2.4, _across_len(r, board) - 2.0), _across_mid(r, board), [true])
	_grid_of(r, board, "shop_bench", 2.1, 1.7, 2.9, 2.5, 2.4, 1.6, 0.9)
	var back := _opposite(board)
	_place(r, "table_saw", 1.0, 0.8)
	_place(r, "drill_press", 0.45, 0.55, {tall = true})
	_place(r, "band_saw", 0.5, 0.5, {tall = true})
	_place(r, "lumber_rack", 2.4, 0.55, {sides = [back], tall = true})
	_place(r, "dust_collector", 0.6, 0.6, {corner = true, tall = true})
	_place(r, "storage_cabinet", 0.9, 0.45, {tall = true, corner = true})
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})
	_hang_on(r, back, "school_poster", 0.6, (_side_span(r, back).x + _side_span(r, back).y) / 2.0)


func _home_ec(r: Dictionary) -> void:
	var board := _board_side(r, ["xmin", "xmax", "zmin", "zmax"])
	_hang_on(r, board, "chalkboard", minf(2.6, _across_len(r, board) - 2.0), _across_mid(r, board), [true])
	for side: String in ["xmin", "xmax", "zmin", "zmax"]:
		if side == board:
			continue
		for i in 2:
			_place(r, "kitchen_station", 2.4, 0.65, {sides = [side], tall = true})
	_place(r, "round_table", 1.4, 1.4, {center = true})
	for i in _rng.randi_range(2, 3):
		_place(r, "sewing_table", 1.1, 0.95)
	_place(r, "stand_mixer", 0.4, 0.4)
	_place(r, "microwave", 0.5, 0.4)
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})
	_hang_on(r, board, "school_poster", 0.55, _side_span(r, board).x + 1.0)


func _robotics(r: Dictionary) -> void:
	var board := _board_side(r, ["xmin", "xmax", "zmin", "zmax"])
	_hang_on(r, board, "chalkboard", minf(3.0, _across_len(r, board) - 2.0), _across_mid(r, board), [true])
	_place(r, "robot_arena", 3.6, 3.6, {center = true})
	for i in _rng.randi_range(2, 4):
		_place(r, "robotics_table", 1.8, 1.25)
	_place(r, "shelving", 1.2, 0.45, {tall = true})
	_place(r, "shelving", 1.2, 0.45, {tall = true})
	_place(r, "storage_cabinet", 0.9, 0.45, {tall = true, corner = true})
	_hang_on(r, _opposite(board), "banner", 2.0, _across_mid(r, _opposite(board)))
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})


func _tv_studio(r: Dictionary) -> void:
	var board := _board_side(r, ["xmin", "xmax", "zmin", "zmax"])
	_hang_on(r, board, "green_screen", minf(4.0, _across_len(r, board) - 1.6), _across_mid(r, board))
	_at(r, board, "news_desk", 2.0, 1.4, 1.4, _across_mid(r, board), false)
	for i in 2:
		_place(r, "studio_camera", 0.5, 0.5, {tall = true})
	for i in 2:
		_place(r, "studio_light", 0.45, 0.45, {tall = true})
	_place(r, "sound_desk", 1.6, 0.8)
	_place(r, "computer_desk", 1.0, 1.1)
	_place(r, "storage_cabinet", 0.9, 0.45, {tall = true, corner = true})
	_hang_on(r, _opposite(board), "wall_tv", 0.6, _across_mid(r, _opposite(board)))


## Detention: desks in rows, a long way apart, facing a blank wall; the clock where you can see it.
func _detention(r: Dictionary) -> void:
	var board := _board_side(r, ["xmin", "xmax", "zmin", "zmax"])
	var mid := _across_mid(r, board)
	_hang_on(r, board, "clock", 0.4, mid)
	_at(r, _opposite(board), "teacher_desk", 1.5, 1.25, 1.1, mid, true)
	_grid_of(r, board, "student_desk", 0.62, 0.9, 2.0, 1.9, 2.0, 2.4, 1.2)
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})
	_hang_on(r, board, "school_poster", 0.55, mid + 1.6)


func _kindergarten(r: Dictionary) -> void:
	var board := _board_side(r, ["xmin", "xmax", "zmin", "zmax"])
	_hang_on(r, board, "chalkboard", minf(3.0, _across_len(r, board) - 2.0), _across_mid(r, board), [true])
	_decor(r, "rug", _inner(r).grow(-2.2), 0.0)
	for i in _rng.randi_range(3, 5):
		_place(r, "kid_table", 1.5, 1.5)
	_place(r, "toy_shelf", 1.5, 0.4, {sides = [_opposite(board)]})
	_place(r, "toy_shelf", 1.2, 0.4)
	_place(r, "cubbies", 1.8, 0.4, {tall = true})
	_place(r, "reading_chair", 0.8, 0.8, {corner = true})
	_place(r, "teacher_desk", 1.5, 1.25, {corner = true})
	if _rng.randf() < 0.4:
		_place(r, "piano_upright", 1.4, 0.6, {tall = true})
	for side in ["xmin", "xmax", "zmin", "zmax"]:
		var sp := _side_span(r, side)
		_hang_on(r, side, "school_poster", 0.55, _rng.randf_range(sp.x + 1.0, sp.y - 1.0))


func _weight_room(r: Dictionary) -> void:
	for i in _rng.randi_range(2, 3):
		_place(r, "power_rack", 1.9, 1.7, {tall = true})
	for i in _rng.randi_range(2, 3):
		_place(r, "weight_bench", 1.0, 1.4)
	_place(r, "dumbbell_rack", 1.6, 0.5)
	_place(r, "cable_machine", 1.2, 1.3, {tall = true})
	if _rng.randf() < 0.5:
		_place(r, "gym_mats", 2.0, 1.2)
	_place(r, "water_cooler", 0.4, 0.4, {corner = true})
	var sp := _side_span(r, "zmin")
	_hang_on(r, "zmin", "banner", 2.0, (sp.x + sp.y) / 2.0)


func _lab(r: Dictionary) -> void:
	var board := _board_side(r, ["xmin", "xmax", "zmin", "zmax"])
	var mid := _across_mid(r, board)
	_hang_on(r, board, "chalkboard", minf(4.0, _across_len(r, board) - 2.0), mid, [_rng.randf() < 0.5])
	_at(r, board, "teacher_desk", 1.8, 1.25, 1.1, mid, true)
	_grid_of(r, board, "lab_bench", 1.8, 1.25, 2.4, 1.9, 2.6, 1.6, 0.6)
	var back := _opposite(board)
	for run: Vector2 in _runs(r, back, 0.3, true):
		if run.y - run.x > 1.5:
			_place(r, "counter", minf(run.y - run.x, 4.0), 0.65, {at = _against(r, back, run.x, run.x + minf(run.y - run.x, 4.0), 0.65), rot = ROT[back], tries = 1, args = [false, true]})
			break
	_place(r, "fume_hood", 1.5, 0.8, {tall = true})
	_place(r, "skeleton", 0.45, 0.35, {corner = true, tall = true})
	_place(r, "display_case", 1.4, 0.45, {tall = true})
	_hang_on(r, back, "periodic_table", 1.6, (_side_span(r, back).x + _side_span(r, back).y) / 2.0 + 1.2)
	_hang_on(r, board, "wall_flag", 0.3, _side_span(r, board).x + 0.5)
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})
	if _rng.randf() < 0.5:
		_place(r, "aquarium", 1.0, 0.4)
	_place(r, "safety_shower", 0.6, 0.6, {corner = true, tall = true})
	_place(r, "flammables_cabinet", 0.9, 0.45)
	_place(r, "storage_cabinet", 0.9, 0.45, {tall = true})
	if _rng.randf() < 0.6:
		_place(r, "lab_cart", 0.8, 0.5)
	for side in ["xmin", "xmax", "zmin", "zmax"]:
		if side != board and side != back:
			var esp := _side_span(r, side)
			if _hang_on(r, side, "eyewash_station", 0.35, esp.x + 1.0) or _hang_on(r, side, "eyewash_station", 0.35, esp.y - 1.0):
				break


func _art(r: Dictionary) -> void:
	var board := _board_side(r, ["xmin", "xmax", "zmin", "zmax"])
	_hang_on(r, board, "chalkboard", minf(3.0, _across_len(r, board) - 2.0), _across_mid(r, board), [true])
	_grid_of(r, board, "work_table", 2.4, 2.0, 3.0, 2.7, 1.6, 0.9, 0.5)
	var back := _opposite(board)
	_place(r, "counter", 2.4, 0.65, {sides = [back], args = [true, true]})
	_place(r, "shelving", 1.2, 0.45, {sides = [board, back], tall = true})
	for k in _rng.randi_range(2, 4):
		_place(r, "easel", 0.6, 0.5)
	_place(r, "kiln", 0.8, 0.8, {corner = true})
	_place(r, "drying_rack", 0.9, 0.5, {tall = true})
	for k in _rng.randi_range(1, 2):
		_place(r, "pottery_wheel", 0.6, 1.0)
	_place(r, "storage_cabinet", 0.9, 0.45, {tall = true, corner = true})
	for side in ["xmin", "xmax", "zmin", "zmax"]:
		var sp := _side_span(r, side)
		_hang_on(r, side, "school_poster", 0.6, _rng.randf_range(sp.x + 1.0, sp.y - 1.0))
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})


func _computers(r: Dictionary) -> void:
	var board := _board_side(r, ["xmin", "xmax", "zmin", "zmax"])
	_hang_on(r, board, "chalkboard", minf(3.0, _across_len(r, board) - 2.0), _across_mid(r, board), [true])
	_at(r, board, "teacher_desk", 1.5, 1.25, 1.1, _across_mid(r, board) + 1.5, true)
	_grid_of(r, board, "computer_desk", 1.0, 1.1, 1.2, 1.6, 2.6, 0.9, 0.6)
	_place(r, "copier", 0.9, 0.65, {corner = true})
	_place(r, "storage_cabinet", 0.9, 0.45, {tall = true, corner = true})
	_hang_on(r, board, "wall_flag", 0.3, _side_span(r, board).x + 0.5)
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})


func _music(r: Dictionary) -> void:
	var board := _board_side(r, ["xmin", "xmax", "zmin", "zmax"])
	_hang_on(r, board, "chalkboard", minf(3.0, _across_len(r, board) - 2.0), _across_mid(r, board), [true])
	_place(r, "piano", 1.5, 0.6, {sides = [board], corner = true})
	_place(r, "drum_kit", 1.3, 0.9, {sides = [_opposite(board)], corner = true})
	if _rng.randf() < 0.6:
		_place(r, "choir_risers", 3.6, 1.8, {sides = [_opposite(board)]})
	_grid_of(r, board, "band_chair", 0.6, 0.9, 0.85, 1.2, 2.2, 1.6, 0.8)
	_place(r, "podium", 0.6, 0.5, {sides = [board]})
	_place(r, "shelving", 1.2, 0.45, {tall = true})
	_place(r, "instrument_cabinet", 1.8, 0.5, {tall = true, sides = [_opposite(board)]})
	_hang_on(r, board, "wall_flag", 0.3, _side_span(r, board).y - 0.5)


func _library(r: Dictionary) -> void:
	var board := _board_side(r, ["xmin", "xmax"])
	var deep: float = r.x1 - r.x0
	_place(r, "circulation_desk", 2.4, 0.9, {center = true, rot = 0.0})
	# Stacks in the half away from the desk, tables in the other.
	_grid_of(r, board, "stack", 2.7, 0.5, 3.4, 1.7, 0.9, deep * 0.5, 0.8)
	_grid_of(r, _opposite(board), "work_table", 2.3, 1.9, 3.0, 2.6, 1.0, deep * 0.55, 0.8)
	for side in ["zmin", "zmax"]:
		_place(r, "bookshelf", 1.8, 0.35, {sides = [side], tall = true})
		_place(r, "bookshelf", 1.8, 0.35, {sides = [side], tall = true})
	_place(r, "card_catalog", 1.2, 0.5, {tall = true})
	_place(r, "magazine_rack", 1.2, 0.4, {tall = true})
	for k in 2:
		_place(r, "reading_chair", 0.9, 0.9)
	_place(r, "computer_desk", 1.0, 1.1)
	_place(r, "computer_desk", 1.0, 1.1)
	_place(r, "globe", 0.4, 0.4, {corner = true, tall = true})
	_place(r, "copier", 0.9, 0.65, {corner = true})
	for k in _rng.randi_range(2, 4):
		_place(r, "study_carrel", 0.9, 0.9, {sides = ["zmin", "zmax"]})
	for k in 2:
		_place(r, "book_cart", 0.9, 0.4)
	_place(r, "book_return", 0.6, 0.5)
	_hang_on(r, board, "bulletin_board", 2.0, (r.z0 + r.z1) / 2.0)


func _lounge(r: Dictionary) -> void:
	_place(r, "work_table", 2.6, 2.1, {center = true})
	_place(r, "sofa", 2.0, 0.9)
	_place(r, "counter", 2.4, 0.65, {args = [true, true]})
	_place(r, "fridge", 0.8, 0.75, {tall = true})
	_place(r, "vending_machine", 0.95, 0.85, {tall = true})
	_place(r, "copier", 0.9, 0.65)
	_place(r, "mailboxes", 1.5, 0.45, {tall = true})
	_place(r, "water_cooler", 0.35, 0.35, {corner = true})
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})
	if _rng.randf() < 0.6:
		_place(r, "round_table", 1.6, 1.6)
	var sp := _side_span(r, "xmin")
	_hang_on(r, "xmin", "bulletin_board", 1.5, (sp.x + sp.y) / 2.0)


func _office(r: Dictionary) -> void:
	_place(r, "desk", 1.6, 1.3)
	_place(r, "bookshelf", 1.0, 0.35, {tall = true})
	_place(r, "filing_cabinet", 0.5, 0.65, {tall = true})
	_place(r, "end_table", 0.5, 0.5)
	if r.x1 - r.x0 > 4.0:
		_place(r, "plant", 0.5, 0.5, {corner = true})
	_place(r, "waiting_chairs", 1.2, 0.55)
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})
	if r.kind == "principal":
		_place(r, "office_safe", 0.6, 0.6, {corner = true})
	if _rng.randf() < 0.5:
		_place(r, "shredder", 0.4, 0.3, {corner = true})
	if _rng.randf() < 0.4:
		_place(r, "storage_cabinet", 0.9, 0.45, {tall = true})
	_hang_on(r, "xmin", "wall_flag", 0.3, r.z0 + 0.6)
	for side in ["xmin", "xmax"]:
		var sp := _side_span(r, side)
		_hang_on(r, side, "school_poster", 0.5, (sp.x + sp.y) / 2.0)


func _main_office(r: Dictionary) -> void:
	var lobby_side := ""
	for o: Dictionary in r.openings:
		if o.kind == "door" and o.side in ["xmin", "xmax"]:
			lobby_side = o.side
	if lobby_side != "":
		var i := _inner(r)
		var x := i.position.x + 1.3 if lobby_side == "xmin" else i.end.x - 1.3 - 0.9
		var L := minf(3.0, r.z1 - r.z0 - 3.4)
		_place(r, "reception_counter", L, 0.9, {at = Rect2(x, (r.z0 + r.z1) / 2.0 - L / 2.0, 0.9, L), rot = 270.0 if lobby_side == "xmin" else 90.0, tries = 1})
	for i in 2:
		_place(r, "desk", 1.5, 1.3)
	_place(r, "filing_cabinet", 0.5, 0.65, {tall = true})
	_place(r, "filing_cabinet", 0.5, 0.65, {tall = true})
	_place(r, "copier", 0.9, 0.65)
	_place(r, "mailboxes", 1.5, 0.45, {tall = true})
	_place(r, "waiting_chairs", 2.4, 0.55)
	_place(r, "water_cooler", 0.35, 0.35, {corner = true})
	_place(r, "plant", 0.5, 0.5, {corner = true})
	_place(r, "shredder", 0.4, 0.3, {corner = true})
	_place(r, "storage_cabinet", 0.9, 0.45, {tall = true})
	for side in ["zmin", "zmax"]:
		var sp := _side_span(r, side)
		_hang_on(r, side, "bulletin_board", 1.5, (sp.x + sp.y) / 2.0)
	_hang_on(r, "xmax" if lobby_side == "xmin" else "xmin", "clock", 0.4, (r.z0 + r.z1) / 2.0)


func _nurse(r: Dictionary) -> void:
	_place(r, "cot", 0.8, 1.9)
	_place(r, "cot", 0.8, 1.9)
	_place(r, "desk", 1.4, 1.3)
	_place(r, "filing_cabinet", 0.5, 0.65, {tall = true})
	_place(r, "scale_upright", 0.35, 0.45, {corner = true, tall = true})
	_place(r, "counter", 1.8, 0.65, {args = [true, true]})
	_place(r, "waiting_chairs", 1.2, 0.55)
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})
	_place(r, "privacy_screen", 1.5, 0.4)
	_place(r, "wheelchair", 0.65, 0.75)
	_place(r, "storage_cabinet", 0.9, 0.45, {tall = true})
	var sp := _side_span(r, "xmin")
	_hang_on(r, "xmin", "school_poster", 0.5, (sp.x + sp.y) / 2.0)
	for side in ["xmax", "zmin", "zmax"]:
		var asp := _side_span(r, side)
		if _hang_on(r, side, "first_aid_cabinet", 0.45, (asp.x + asp.y) / 2.0):
			break


func _restroom(r: Dictionary) -> void:
	var door_side := "zmax"
	for o: Dictionary in r.openings:
		if o.kind == "door":
			door_side = o.side
	var back := _opposite(door_side)
	var w := 0.9
	var n := clampi(int((r.x1 - r.x0 - 0.4) / w), 1, 6)
	var i := _inner(r)
	var start := i.position.x + 0.05
	for k in n:
		var x := start + k * w
		_place(r, "stall", w, 1.5, {at = _against(r, back, x, x + w, 1.5), rot = ROT[back], tries = 1})
	var boys: bool = r.name.begins_with("Boys") or r.name.begins_with("Men")
	var side := "xmin" if _rng.randf() < 0.5 else "xmax"
	if boys:
		for k in 2:
			_place(r, "urinal", 0.5, 0.35, {sides = [side]})
	var sink_side: String = _opposite(side) if boys else side
	_place(r, "sink_counter", minf(2.4, r.z1 - r.z0 - 4.0), 0.55, {sides = [sink_side]})
	var ss := _side_span(r, sink_side)
	_hang_on(r, sink_side, "hand_dryer", 0.3, ss.y - 0.8)
	_hang_on(r, sink_side, "paper_towels", 0.3, ss.x + 0.8)
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})
	if _rng.randf() < 0.6:
		var cs := _side_span(r, door_side)
		_hang_on(r, door_side, "changing_station", 0.9, cs.x + 0.8) or _hang_on(r, door_side, "changing_station", 0.9, cs.y - 0.8)


func _locker_room(r: Dictionary) -> void:
	var sides := ["xmin", "xmax", "zmin", "zmax"]
	var wet: String = sides[_rng.randi() % 4]
	for side: String in sides:
		if side == wet:
			continue
		for run: Vector2 in _runs(r, side, 0.3, false, 0.55):
			if run.y - run.x >= 0.61:
				_place(r, "lockers", run.y - run.x, 0.38, {at = _against(r, side, run.x, run.y, 0.38), rot = ROT[side], tries = 1})
	var runs := _runs(r, wet, 0.4)
	if not runs.is_empty():
		var run: Vector2 = runs[0]
		if run.y - run.x > 1.8:
			_place(r, "shower_wall", run.y - run.x, 1.2, {at = _against(r, wet, run.x, run.y, 1.2), rot = ROT[wet], tries = 1})
	for k in 2:
		_place(r, "locker_bench", 2.4, 0.35, {center = true})
	_place(r, "trash_can", 0.6, 0.6, {corner = true})
	var sp := _side_span(r, wet)
	_hang_on(r, wet, "hand_dryer", 0.3, sp.x + 0.6, [], false)
	for side in ["xmin", "xmax", "zmin", "zmax"]:
		var spp := _side_span(r, side)
		_hang_on(r, side, "clock", 0.4, (spp.x + spp.y) / 2.0)
		break


func _closet(r: Dictionary) -> void:
	if r.kind == "janitor":
		_place(r, "utility_sink", 0.6, 0.55)
		_place(r, "mop_bucket", 0.45, 0.45)
	_place(r, "shelving", 1.2, 0.45, {tall = true})
	_place(r, "shelving", 1.2, 0.45, {tall = true})
	_place(r, "boxes", 0.6, 0.5)
	if r.kind == "janitor":
		_place(r, "janitor_cart", 1.0, 0.5)
		_place(r, "floor_buffer", 0.6, 0.6)
		_place(r, "trash_can", 0.6, 0.6)
		_place(r, "wet_floor_sign", 0.35, 0.3, {corner = true})
	else:
		_place(r, "boxes", 0.6, 0.5)
		_place(r, "folding_table", 1.8, 0.75)


func _gym(r: Dictionary) -> void:
	var dark := flat("court_line", Color(0.85, 0.85, 0.82), 0.4)
	var c := Vector2(r.x0 + r.x1, r.z0 + r.z1) / 2.0
	var L := minf(25.6, r.x1 - r.x0 - 3.0)
	var W := minf(15.2, r.z1 - r.z0 - 5.5)
	for zs in [-1.0, 1.0]:
		box(Vector3(L, 0.004, 0.05), Vector3(c.x, 0.022, c.y + zs * W / 2.0), dark, "concrete", 0.0, false)
	for xs in [-1.0, 0.0, 1.0]:
		box(Vector3(0.05, 0.004, W), Vector3(c.x + xs * L / 2.0, 0.022, c.y), dark, "concrete", 0.0, false)
	for xs in [-1.0, 1.0]:
		var key := Rect2(c.x + xs * (L / 2.0 - 2.9) - 2.9, c.y - 1.83, 5.8, 3.66)
		for zs in [-1.0, 1.0]:
			box(Vector3(5.8, 0.004, 0.05), Vector3(key.get_center().x, 0.022, c.y + zs * 1.83), dark, "concrete", 0.0, false)
		box(Vector3(0.05, 0.004, 3.66), Vector3(c.x + xs * (L / 2.0 - 5.8), 0.022, c.y), dark, "concrete", 0.0, false)
	# Hoops on the end walls (they're high: doors underneath are fine).
	for side in ["xmin", "xmax"]:
		_hang_on(r, side, "hoop", 1.8, c.y, [], true)
		# Wall pads behind the baskets, in panels either side of any door.
		var pw := minf(12.0, r.z1 - r.z0 - 4.0)
		for run: Vector2 in _runs(r, side, 0.15):
			var a := maxf(run.x, c.y - pw / 2.0)
			var b := minf(run.y, c.y + pw / 2.0)
			if b - a > 1.0:
				_hang_on(r, side, "wall_pads", b - a, (a + b) / 2.0, [], true)
	var sb_side := "zmin" if _rng.randf() < 0.5 else "zmax"
	_hang_on(r, sb_side, "scoreboard", 3.0, c.x, [], true)
	_hang_on(r, _opposite(sb_side), "wall_flag", 0.3, c.x, [], true)
	_place(r, "ball_cart", 1.0, 0.6, {corner = true})
	_place(r, "gym_mats", 1.8, 1.2, {corner = true})
	_place(r, "folding_table", 1.8, 0.75)
	_place(r, "trash_can", 0.6, 0.6, {corner = true})
	_place(r, "drinking_fountain", 0.5, 0.45)
	for k in _rng.randi_range(2, 3):
		_place(r, "climbing_rope", 0.3, 0.3, {sides = ["zmin", "zmax"]})
	if _rng.randf() < 0.5:
		var ss := _opposite(sb_side)
		for run: Vector2 in _runs(r, ss, 0.3):
			if run.y - run.x > 3.0:
				_hang_on(r, ss, "stall_bars", 2.4, run.x + 1.5)
				break
	# Bleachers down a long wall.
	var sides := ["zmin", "zmax"]
	_shuffle(sides)
	for side: String in sides:
		var runs := _runs(r, side, 0.6)
		runs.sort_custom(func(a, b): return a.y - a.x > b.y - b.x)
		if not runs.is_empty() and runs[0].y - runs[0].x > 6.0:
			var run: Vector2 = runs[0]
			var bw := minf(run.y - run.x, 22.0)
			var a := (run.x + run.y) / 2.0 - bw / 2.0
			if not _place(r, "bleachers", bw, 2.4, {at = _against(r, side, a, a + bw, 2.4), rot = ROT[side], tries = 1}).is_empty():
				break


## The fieldhouse: a four-lane running track round the floor (rounded at the
## corners), basketball courts across the infield with portable hoops, bleachers
## along the front wall, hurdles, high-jump mats, a batting cage, the scoreboard.
func _fieldhouse(r: Dictionary) -> void:
	var inner := _inner(r)
	var y: float = r.floor * SH + 0.026      # over the floor finish (its top is at 0.02)
	var track_m := flat("track_red", Color(0.62, 0.24, 0.16), 0.85)
	var line := flat("court_line", Color(0.85, 0.85, 0.82), 0.4)
	var lane := 1.07                       # 42 in lanes
	var lanes := 4
	var band := lane * lanes
	# The track's outer edge 1 m off the walls, 3.4 m clear along the front for the bleachers.
	var outer := Rect2(inner.position.x + 1.0, inner.position.y + 1.0, inner.size.x - 2.0, inner.size.y - 2.0 - 3.4)
	var rc := band + 1.2                   # corner radius (outer edge)
	var straights: Array = [
		Rect2(outer.position.x + rc, outer.position.y, outer.size.x - 2.0 * rc, band),
		Rect2(outer.position.x + rc, outer.end.y - band, outer.size.x - 2.0 * rc, band),
		Rect2(outer.position.x, outer.position.y + rc, band, outer.size.y - 2.0 * rc),
		Rect2(outer.end.x - band, outer.position.y + rc, band, outer.size.y - 2.0 * rc)]
	for s: Rect2 in straights:
		box(Vector3(s.size.x, 0.004, s.size.y), Vector3(s.get_center().x, y - floor_y, s.get_center().y), track_m, "concrete", 0.0, false)
	var corners := [[Vector2(outer.position.x + rc, outer.position.y + rc), PI], [Vector2(outer.end.x - rc, outer.position.y + rc), PI / 2.0],
		[Vector2(outer.end.x - rc, outer.end.y - rc), 0.0], [Vector2(outer.position.x + rc, outer.end.y - rc), -PI / 2.0]]
	for c: Array in corners:
		_arc(c[0], rc - band, rc, c[1], c[1] + PI / 2.0, track_m, y, 10)
		for i in lanes + 1:
			_arc(c[0], rc - band + i * lane - 0.025, rc - band + i * lane + 0.025, c[1], c[1] + PI / 2.0, line, y + 0.002, 10)
	# Lane lines down the straights.
	for i in lanes + 1:
		var o := i * lane
		for s in 2:
			var z: float = outer.position.y + o if s == 0 else outer.end.y - o
			box(Vector3(outer.size.x - 2.0 * rc, 0.004, 0.05), Vector3(outer.get_center().x, y + 0.002 - floor_y, z), line, "concrete", 0.0, false)
			var x: float = outer.position.x + o if s == 0 else outer.end.x - o
			box(Vector3(0.05, 0.004, outer.size.y - 2.0 * rc), Vector3(x, y + 0.002 - floor_y, outer.get_center().y), line, "concrete", 0.0, false)
	# The start / finish line across the front straight.
	box(Vector3(0.08, 0.004, band), Vector3(outer.get_center().x, y + 0.003 - floor_y, outer.end.y - band / 2.0), line, "concrete", 0.0, false)
	# The infield: courts across it, side by side.
	var infield := Rect2(outer.position.x + band + 0.8, outer.position.y + band + 0.8, outer.size.x - 2.0 * band - 1.6, outer.size.y - 2.0 * band - 1.6)
	var cl := minf(25.6, infield.size.y)        # a court across the infield (its length along z)
	var cwid := minf(15.2, infield.size.x)
	var n := clampi(int(infield.size.x / (cwid + 1.5)), 1, 3)
	var pitch := infield.size.x / n
	for k in n:
		var c := Vector2(infield.position.x + pitch * (k + 0.5), infield.get_center().y)
		var W := minf(cwid, pitch - 1.5)
		var L := cl - 1.0
		for xs in [-1.0, 1.0]:
			box(Vector3(0.05, 0.004, L), Vector3(c.x + xs * W / 2.0, y + 0.002 - floor_y, c.y), line, "concrete", 0.0, false)
		for zs in [-1.0, 0.0, 1.0]:
			box(Vector3(W, 0.004, 0.05), Vector3(c.x, y + 0.002 - floor_y, c.y + zs * L / 2.0), line, "concrete", 0.0, false)
		for zs in [-1.0, 1.0]:
			var kz: float = c.y + zs * (L / 2.0 - 2.9)
			box(Vector3(3.66, 0.004, 5.8), Vector3(c.x, y + 0.001 - floor_y, kz), flat("court_key", Color(0.55, 0.22, 0.16), 0.7), "concrete", 0.0, false)
			# A portable hoop at each end, facing the court.
			_place(r, "portable_hoop", 1.8, 1.6, {at = Rect2(c.x - 0.9, c.y + zs * (L / 2.0 + 0.4) - 0.8, 1.8, 1.6), rot = 0.0 if zs < 0.0 else 180.0, tries = 1})
	# Bleachers along the front wall, between the doors.
	var runs := _runs(r, "zmax", 0.6)
	runs.sort_custom(func(a, b): return a.y - a.x > b.y - b.x)
	for run: Vector2 in runs.slice(0, 2):
		if run.y - run.x > 5.0:
			var bw := minf(run.y - run.x, 24.0)
			var a := (run.x + run.y) / 2.0 - bw / 2.0
			_place(r, "bleachers", bw, 2.8, {at = _against(r, "zmax", a, a + bw, 2.8), rot = ROT.zmax, tries = 1})
	_hang_on(r, "zmin", "scoreboard", 3.0, (r.x0 + r.x1) / 2.0, [], true)
	_hang_on(r, "zmin", "wall_flag", 0.3, (r.x0 + r.x1) / 2.0 + 6.0, [], true)
	for side in ["xmin", "xmax"]:
		var sp := _side_span(r, side)
		_hang_on(r, side, "wall_pads", minf(10.0, sp.y - sp.x - 4.0), (sp.x + sp.y) / 2.0, [], true)
	# Off to the sides of the infield: hurdles, the high-jump pit, a batting cage.
	for k in _rng.randi_range(3, 6):
		_place(r, "hurdle", 1.2, 0.4, {center = true, tries = 6})
	_place(r, "gym_mats", 4.0, 3.0, {center = true, tries = 8})
	if infield.size.x > 30.0 and _rng.randf() < 0.6:
		_place(r, "batting_cage", 3.6, 16.0, {center = true, rot = 90.0, tries = 6})
	_place(r, "ball_cart", 1.0, 0.6, {corner = true})
	_place(r, "trash_can", 0.6, 0.6, {corner = true})
	_place(r, "drinking_fountain", 0.5, 0.45)


## A ring segment on the floor: boxes fanned round centre c from r_in to r_out, angles a0..a1
## (0 = +z, PI/2 = +x).
func _arc(c: Vector2, r_in: float, r_out: float, a0: float, a1: float, m: Material, y: float, n: int) -> void:
	var da := (a1 - a0) / n
	var w := r_out * da * 1.08 + 0.01
	for i in n:
		var a := a0 + da * (i + 0.5)
		var rm := (r_in + r_out) / 2.0
		box(Vector3(w, 0.004, r_out - r_in), Vector3(c.x + sin(a) * rm, y - floor_y, c.y + cos(a) * rm), m, "concrete", rad_to_deg(a), false)


func _auditorium(r: Dictionary) -> void:
	var stage := "xmax" if not _mirror else "xmin"
	var deep: float = r.x1 - r.x0
	var across: float = r.z1 - r.z0
	var bank := (across - 1.2 * 3.0) / 2.0
	for side in [-1.0, 1.0]:
		var s: float = (r.z0 + r.z1) / 2.0 + side * (0.6 + bank / 2.0)
		var t := 6.5 + 1.2 + 2.0
		while t + 0.45 < deep - 1.4:
			_at(r, stage, "seat_row", bank, 0.8, t, s)
			t += 0.95
	# On the stage: a podium and the piano.
	var stage_y: float = 0.9 + r.floor * SH
	var sx: float = r.x1 - 4.0 if stage == "xmax" else r.x0 + 4.0
	var pod := Node3D.new()
	pod.position = Vector3(sx - (1.0 if stage == "xmax" else -1.0), stage_y, (r.z0 + r.z1) / 2.0 + 2.0)
	pod.rotation_degrees.y = ROT[stage] + 180.0
	add_child(pod)
	_f.podium(pod, 0.6, 0.5)
	var pia := Node3D.new()
	pia.position = Vector3(sx + (1.5 if stage == "xmax" else -1.5), stage_y, r.z0 + 2.0)
	pia.rotation_degrees.y = ROT[stage]
	add_child(pia)
	_f.piano(pia, 1.5, 0.6)
	_hang_on(r, _opposite(stage), "exit_sign", 0.4, (r.z0 + r.z1) / 2.0, [], true)
	_place(r, "sound_desk", 1.8, 0.8, {sides = [_opposite(stage)]})


func _cafeteria(r: Dictionary) -> void:
	var kit_side := ""
	for q: Dictionary in plan:
		if q.kind == "kitchen":
			var s := _edge(r, q)
			if not s.is_empty():
				kit_side = s.side_a
	if kit_side != "":
		_place(r, "serving_line", minf(4.0, _side_span(r, kit_side).y - _side_span(r, kit_side).x - 3.0), 0.7, {sides = [kit_side]})
	var board := kit_side if kit_side != "" else "xmin"
	_grid_of(r, board, "lunch_table", 3.0, 1.6, 3.8, 2.7, 2.2, 1.6, 0.9)
	var back := _opposite(board)
	_place(r, "vending_machine", 0.95, 0.85, {sides = [back], tall = true})
	_place(r, "vending_machine", 0.95, 0.85, {sides = [back], tall = true})
	_place(r, "milk_cooler", 1.2, 0.7, {sides = [board] if board != "" else [back]})
	for k in 3:
		_place(r, "trash_can", 0.6, 0.6)
	_place(r, "water_cooler", 0.35, 0.35, {corner = true})
	_place(r, "condiment_cart", 1.2, 0.6, {sides = [board]})
	for side in ["xmin", "xmax", "zmin", "zmax"]:
		var sp := _side_span(r, side)
		_hang_on(r, side, "school_poster", 0.7, _rng.randf_range(sp.x + 1.0, sp.y - 1.0))
	_hang_on(r, back, "clock", 0.4, (_side_span(r, back).x + _side_span(r, back).y) / 2.0)


func _kitchen(r: Dictionary) -> void:
	_place(r, "walk_in", 2.4, 2.0, {corner = true, tall = true})
	_place(r, "commercial_range", 1.8, 0.9)
	_place(r, "dish_machine", 2.0, 0.75)
	_place(r, "stand_mixer", 0.6, 0.65, {corner = true})
	for k in 3:
		_place(r, "steel_counter", 2.0, 0.75)
	_place(r, "steel_counter", 2.4, 1.0, {center = true})
	_place(r, "counter", 2.4, 0.65, {args = [false, true]})
	_place(r, "shelving", 1.2, 0.45, {tall = true})
	_place(r, "shelving", 1.2, 0.45, {tall = true})
	_place(r, "trash_can", 0.6, 0.6, {corner = true})
	_place(r, "fridge", 0.8, 0.75, {tall = true})
	_place(r, "prep_sink", 2.0, 0.75)
	_place(r, "ice_machine", 0.8, 0.75, {tall = true})


func _natatorium(r: Dictionary) -> void:
	var p := pool_rect
	# Starting blocks along the deep end, a lifeguard chair on the side deck.
	var deep_x := p.end.x + 0.5
	for i in 6:
		var z := p.position.y + p.size.y * (i + 0.5) / 6.0
		_place(r, "starting_block", 0.5, 0.5, {at = Rect2(deep_x - 0.25, z - 0.25, 0.5, 0.5), rot = 90.0, tries = 1})
	_place(r, "lifeguard_chair", 0.7, 0.5, {at = Rect2(p.get_center().x - 0.35, p.end.y + 0.6, 0.7, 0.5), rot = 180.0, tries = 1})
	_place(r, "locker_bench", 2.4, 0.4, {sides = ["zmin", "zmax"]})
	_place(r, "locker_bench", 2.4, 0.4, {sides = ["zmin", "zmax"]})
	_place(r, "kickboard_rack", 1.2, 0.4, {corner = true})
	_place(r, "lifeguard_chair", 0.7, 0.5, {at = Rect2(p.get_center().x - 0.35, p.position.y - 1.1, 0.7, 0.5), rot = 0.0, tries = 1})
	for side in ["xmin", "xmax"]:
		var sp := _side_span(r, side)
		_hang_on(r, side, "clock", 0.4, (sp.x + sp.y) / 2.0, [], true)
	for side in ["zmin", "zmax"]:
		var sp := _side_span(r, side)
		_hang_on(r, side, "life_ring", 0.65, sp.x + (sp.y - sp.x) * 0.3)
		_hang_on(r, side, "life_ring", 0.65, sp.x + (sp.y - sp.x) * 0.7)
	var bsp := _side_span(r, "xmin")
	_hang_on(r, "xmin", "rescue_board", 0.45, bsp.x + 1.5)
	# Lane ropes across the water.
	var rope := flat("lane_rope", Color(0.85, 0.2, 0.15), 0.5)
	for i in range(1, 6):
		var z := p.position.y + p.size.y * i / 6.0
		var m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = 0.05
		cm.height = p.size.x
		cm.radial_segments = 8
		m.mesh = cm
		m.material_override = rope
		m.rotation_degrees.z = 90.0
		m.position = Vector3(p.get_center().x, r.floor * SH - 0.2, z)
		add_child(m)


# ================================================================== occupants

func _spawn_enemies() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed * 7 + 5
	var n := clampi(6 + roundi((room_total - 5) * 14.0 / 25.0) + rng.randi_range(-1, 1), 6, 20)
	var cands: Array = plan.filter(func(r): return r.kind not in ["stair", "passage", "storage", "janitor"] and r.spots.size() > 4)
	# Spread over the floors: deal them out floor by floor.
	var per: Array = []
	for f in floors:
		var a: Array = cands.filter(func(r): return r.floor == f)
		_shuffle(a, rng)
		per.append(a)
	var pool: Array = []
	var any := true
	var k := 0
	while any:
		any = false
		for a: Array in per:
			if k < a.size():
				pool.append(a[k])
				any = true
		k += 1
	# Someone watches the front doors from the lobby or the office.
	for r: Dictionary in pool:
		if r.kind in ["lobby", "main_office"]:
			pool.erase(r)
			pool.insert(0, r)
			break
	var knives := 1 if n >= 8 else 0
	for i in n:
		var r: Dictionary = pool[i % pool.size()]
		var spots: Array = r.spots
		var at: Vector3 = spots[rng.randi() % spots.size()] + Vector3(0, 0.05, 0)
		var look := Vector3((r.x0 + r.x1) / 2.0, at.y, (r.z0 + r.z1) / 2.0)
		var doors: Array = r.openings.filter(func(o): return o.kind != "window")
		if not doors.is_empty():
			look = _opening_point(r, doors[rng.randi() % doors.size()]) + Vector3(0, at.y, 0)
		if i == 0:
			look = entry
		var role := "holder" if (i == 0 or rng.randf() < 0.55) else "pusher"
		var weapon := "gun"
		if knives > 0 and i == n - 1:
			weapon = "knife"
			role = "holder"
		var patrol: Array[Vector3] = []
		if role == "pusher":
			patrol.append(rooms[r.name])
			var same: Array = plan.filter(func(q): return q.floor == r.floor and q != r and rooms.has(q.name))
			_shuffle(same, rng)
			for q in same.slice(0, 2):
				patrol.append(rooms[q.name])
		add_enemy(at, look, weapon, role, patrol, rng)
