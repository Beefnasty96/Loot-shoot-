class_name HotelMap
extends SchoolMap
## A generated hotel, different every load: 2-5 storeys of guest rooms down both sides
## of a narrow corridor (the school's plan with a 7 ft hall), in one of three styles
## from the user's photos: a select-service inn in colour-blocked panels over a brick
## base with a sign tower, an older full-service hotel in brick with ribbon windows and
## a heavy brick porte-cochere, or a pastel stucco resort with palms and a pool deck.
## The drive runs under the porte-cochere to the lobby doors; the lot out front is
## where you start. Four in ten are a straight block; the rest have wings out the back:
## an L (one wing at an end) or a U (one at each end, a court between them that's
## usually the pool deck), each wing with a stair tower on its far end.
##
## Plan (x along the building, +z toward the parking lot):
##   ground floor, front: the lobby (front desk, seats), the front office beside the
##        desk, the breakfast room and its pantry, a meeting room, the business
##        centre, guest rooms filling the ends
##   ground floor, back: stairs at both ends, the elevators, public restrooms, the
##        laundry (with the service door), the mechanical room, the fitness room,
##        the indoor pool, the staff break room, more guest rooms
##   upstairs: guest rooms down both sides; by the elevators a vending alcove with
##        the ice machine and the housekeeping closet behind it
## A guest room is a bay off the hall split three ways: the entry (the closet), the
## bathroom beside it (vanity, toilet, the tub across the end), and the bedroom (two
## queens or a king, the dresser and TV, a desk, a chair by the window with the air
## conditioner under it). Neighbours are mirrored so their bathrooms back onto each
## other. Rooms are unlit unless someone left the lamps on (about six in ten).
## Room partitions are studs and drywall: bullets go through them.
## Sizes: guest bays 13 ft 6 in - 14 ft 5 in wide and 27-30 ft deep, bathrooms 5 x 9 ft,
## a 7 ft corridor, queen beds 60 x 80 in, the porte-cochere 11 ft 4 in clear. 6-20 occupants.

const HOTEL_ID := "hotel"
const NAMES := ["NORTHGATE INN & SUITES", "THE CARLISLE HOTEL", "MAPLE COURT HOTEL", "LAKEVIEW LODGE", "STATELINE SUITES",
	"BLUE HERON INN", "SUNSET PALMS RESORT", "HOTEL ARBOR", "PINE RIDGE INN", "THE FAIRMOUNT ARMS", "HARBOR POINT HOTEL",
	"CEDAR CREEK INN & SUITES", "THE ALDEN HOUSE HOTEL", "COPPER VALLEY LODGE", "SEABREEZE RESORT HOTEL", "THE WILLOWBROOK"]
const HCW := 2.1                 ## The guest corridor, 7 ft.
const BATH_W := 1.7              ## A guest bathroom, 5 ft clear across,
const BATH_D := 2.9              ## 9 ft long.
const LOW_CEIL := 2.45           ## The dropped ceiling over the entry and the bathroom, 8 ft.
const ELEV_W := 3.4              ## The elevator shafts (two cars).
const PORTE_CLEAR := 3.45        ## Under the porte-cochere, 11 ft 4 in.
const STAIR_D := 6.3             ## The stair tower on the end of a wing, 20 ft 8 in deep.
const ROOM_CAP := 62.0           ## About as many guest rooms upstairs as a shaped hotel gets.
const STUD_KINDS := ["guest_room", "guest_entry", "guest_bath", "corridor", "vending", "housekeeping", "office", "meeting",
	"business", "market", "break_room", "storage", "lobby", "breakfast", "pantry", "fitness", "restroom"]
const CAN_KINDS := ["corridor", "lobby", "breakfast", "meeting", "business", "market", "fitness", "vending", "office"]

var style := "select"            ## select (panels over brick), classic (brick, ribbon windows), resort (pastel stucco).
var hotel_name := ""
var bay := 4.2                   ## One guest room's width.
var bays := 10                   ## Guest rooms along the front upstairs.
var lobby_room: Dictionary = {}
var indoor_pool := false
var outdoor_pool := false
var deck_rect := Rect2()         ## The outdoor pool's deck,
var out_pool := Rect2()          ## and its water.
var pool_side := 1.0             ## Which end of the building the deck is off.
var guest_total := 0             ## Guest rooms (suites count once).
var suites := 0
var lit_total := 0               ## Guest rooms with the lamps left on.
var service_door := Vector3.ZERO ## The laundry's door out the back.
## Wings out the back (`shape`: none, L = one at an end, U = one at each end round a court):
## {i, west (before mirroring), n (rooms along it), outer, inner (depths of the rooms on its
## outer and inner sides; inner 0 = a hall of windows on that side), x0, x1 (its hall),
## dir (-1 / +1: which way its outer side faces), length}.
var hwings: Array = []
var court := Rect2()             ## A U's courtyard (between the wings, behind the block).
var deck_court := false          ## The pool deck is the courtyard.

var _look: RandomNumberGenerator ## Looks only (lamps on, the facade's blocks): the plan keeps its own dice.
var _can_mesh: CylinderMesh
var _dome_mesh: CylinderMesh
var _bar_mesh: BoxMesh
var _shade_mesh: CylinderMesh
var _bays := {}                  ## Guest bays by their room's name: {room, entry, bath, rect, suite, lit, light}.


func build() -> void:
	storey_h = SH
	batch_band = SH
	if batch_cell == 5.0:
		batch_cell = 10.0
	nav_cell = 0.15
	_rng.seed = layout_seed
	_look = RandomNumberGenerator.new()
	_look.seed = hash([layout_seed, "hotel look"])
	clear_text = "HOTEL CLEAR"
	if textures == null:
		textures = TexturePool.new(HOTEL_ID, TexturePool.DEFAULT_ROOT, ["school", "bank", "hospital", "suburban_house"])
	var roll := _rng.randf()
	floors = 2 if roll < 0.2 else (3 if roll < 0.55 else (4 if roll < 0.85 else 5))
	roll = _rng.randf()
	style = "select" if roll < 0.5 else ("classic" if roll < 0.78 else "resort")
	hotel_name = _pick_name()
	_f = HotelFurniture.new(self, _rng)
	_environment()
	_materials()
	_f.set("flag_mat", _m.flag)
	await _step(0.02, "Planning the hotel")
	_plan()
	_resolve_connections()
	_make_pieces()
	_exterior_openings()
	_plan_roof_access()
	await _step(0.06, "Building walls")
	await _build_walls()
	await _step(0.32, "Floors, ceilings and lights")
	_build_finishes()
	await _step(0.42, "Stairs, the porte-cochere and signs")
	_build_stairs()
	_build_specials()
	_build_roof_access()
	await _step(0.46, "Grounds and parking lot")
	_ground()
	_lot()
	await _step(0.5, "Furnishing rooms")
	await _furnish_all()
	floor_y = 0.0
	var top := floors * SH + 6.0
	var site := _bounds.merge(lot_rect)
	if outdoor_pool:
		site = site.merge(deck_rect.grow(2.0))
	nav_aabb = AABB(Vector3(site.position.x - 6.0, -POOL_DEPTH - 1.0, site.position.y - 6.0), Vector3(site.size.x + 12.0, top + POOL_DEPTH + 1.0, site.size.y + 8.0))
	player_start = Vector3(entry.x, 0.05, lot_rect.end.y - 3.0)
	player_yaw = 0.0
	look_target = entry + Vector3(0, 1.5, 0)
	var extras: Array = []
	if shape != "none":
		extras.append({L = "L-shaped", U = "U-shaped"}[shape])
	if suites > 0:
		extras.append("%d suite%s" % [suites, "" if suites == 1 else "s"])
	if indoor_pool:
		extras.append("indoor pool")
	if outdoor_pool:
		extras.append("pool court" if deck_court else "pool deck")
	summary = "%s, %d-storey, %d guest rooms%s" % [{select = "select-service", classic = "full-service", resort = "resort"}[style], floors, guest_total,
		(", " + ", ".join(extras)) if not extras.is_empty() else ""]
	label3d("HOTEL  #%d\n%s" % [layout_seed, summary], Vector3(entry.x, PORTE_CLEAR + 1.6, lot_z - 0.6), 40)


func _pick_name() -> String:
	var fits: Array = []
	for nm: String in NAMES:
		var beachy := nm.contains("RESORT") or nm.contains("PALMS") or nm.contains("SEABREEZE")
		if beachy == (style == "resort"):
			fits.append(nm)
	return fits[_rng.randi() % fits.size()]


# ================================================================== plan

func _hitem(kind: String, label: String, wmin: float, wmax: float, stretch := false) -> Dictionary:
	return {kind = kind, label = label, w = _rng.randf_range(wmin, wmax), where = "any", stretch = stretch}


func _guest(n := 1) -> Dictionary:
	return {kind = "guest_room", label = "Room", w = bay * n, where = "any", stretch = false, suite = n > 1}


func _fixed(kind: String, label: String, w: float, extra := {}) -> Dictionary:
	var it := {kind = kind, label = label, w = w, where = "fixed", stretch = false}
	it.merge(extra)
	return it


## Guest rooms on the ends of a row of other rooms until it's as near L as whole bays get;
## what's left over stretches the rooms that can take it (or becomes a storeroom).
func _fill_row(inner: Array, L: float, lead: Array, tail: Array, tight := false) -> Array:
	var have := _row_len(inner) + _row_len(lead) + _row_len(tail)
	var n := maxi(0, int((L - have + 0.001) / bay))
	# (`tight`: no guest rooms between the lead and the rest. Behind them is a wing's inner
	# row of rooms, and a guest room there would have no window.)
	var west := 0 if tight else _rng.randi_range(0, n)
	var out: Array = lead.duplicate()
	for i in west:
		out.append(_guest())
	out.append_array(inner)
	for i in n - west:
		out.append(_guest())
	out.append_array(tail)
	var slack := L - _row_len(out)
	var flex: Array = out.filter(func(i): return i.stretch)
	if slack > 1.6 and (flex.is_empty() or slack / flex.size() > 2.4):
		var at := lead.size() + west + inner.size()
		out.insert(at, {kind = "storage", label = "Storage", w = slack, where = "any", stretch = false})
	return out


func _plan() -> void:
	has = {gym = false, auditorium = false, cafeteria = false, pool = false, lockers = false, fieldhouse = false}
	atrium = false
	wings = []
	wing_court = {}
	shape = "none"
	_mirror = _rng.randf() < 0.5
	bay = _rng.randf_range(4.1, 4.4)
	# Tall hotels are short along the ground, low ones long: 30-58 rooms upstairs either way.
	var budget := _rng.randi_range(30, 58)
	bays = clampi(roundi(budget / ((floors - 1) * 1.8)), 7, 14)
	# Its shape: a straight block, an L (a wing out the back at one end, rooms down both
	# sides or just the outer one), or a U (a wing at each end, rooms on their outer sides,
	# halls of windows onto the court between). A shaped hotel's block is shorter, and it
	# gives up rooms (then a wing) to stay near the cap.
	var sroll := _rng.randf()
	shape = "none" if sroll < 0.4 else ("L" if sroll < (0.75 if style != "resort" else 0.62) else "U")
	hwings = []
	if shape != "none":
		var wing_n := _rng.randi_range(3, 5)
		var both := shape == "L" and _rng.randf() < 0.7
		bays = clampi(bays - wing_n + 1, 9 if shape == "U" else 8, 14)
		for _g in 20:
			if _upstairs(wing_n, both) <= ROOM_CAP:
				break
			if wing_n > 3:
				wing_n -= 1
			elif bays > (9 if shape == "U" else 8):
				bays -= 1
			elif both:
				both = false
			elif shape == "U":
				shape = "L"
		hwings.append({i = 0, west = true, n = wing_n, outer = _rng.randf_range(8.2, 9.0), inner = _rng.randf_range(8.2, 9.0) if both else 0.0})
		if shape == "U":
			hwings.append({i = 1, west = false, n = wing_n, outer = _rng.randf_range(8.2, 9.0), inner = 0.0})
	var L := bays * bay
	indoor_pool = style != "resort" and L > 38.0 and _rng.randf() < 0.6
	if shape == "U":
		# The court between the wings gets the pool, most times.
		outdoor_pool = style == "resort" or (not indoor_pool and _rng.randf() < 0.75)
	else:
		outdoor_pool = style == "resort" or (not indoor_pool and _rng.randf() < 0.3)
	has.pool = indoor_pool
	pool_side = 1.0 if _rng.randf() < 0.5 else -1.0
	var rows := {}
	var keys: Array = []
	for f in floors:
		for side in ["front", "back"]:
			var k := "%d:%s" % [f, side]
			rows[k] = []
			keys.append(k)
	# Ground floor, front: the lobby with the office on one side and breakfast on the other.
	var lobby_it := {kind = "lobby", label = "Lobby", w = _rng.randf_range(10.5, 14.0), where = "fixed", stretch = true}
	var office_it := _hitem("office", "Front office", 3.6, 4.4)
	var breakfast_it := _hitem("breakfast", "Breakfast room", 8.0, 11.0, true)
	var pantry_it := _hitem("pantry", "Pantry", 3.2, 4.2)
	var over: float = office_it.w + lobby_it.w + breakfast_it.w + pantry_it.w - (L - 0.1)
	if over > 0.0:
		# A short building: the lobby and the breakfast room give way.
		var give: float = minf(over, lobby_it.w - 8.0 + breakfast_it.w - 6.5)
		var share: float = (lobby_it.w - 8.0) / maxf(0.01, lobby_it.w - 8.0 + breakfast_it.w - 6.5)
		lobby_it.w -= give * share
		breakfast_it.w -= give * (1.0 - share)
	var front0: Array = [office_it, lobby_it, breakfast_it, pantry_it]
	var extras_f: Array = []
	if _rng.randf() < 0.75:
		extras_f.append(_hitem("meeting", "Meeting room", 7.0, 10.0, true))
	if _rng.randf() < 0.55:
		extras_f.append(_hitem("business", "Business centre", 3.4, 4.2))
	if _rng.randf() < 0.45:
		extras_f.append(_hitem("market", "Sundry shop", 3.6, 4.6))
	_shuffle(extras_f)
	for it: Dictionary in extras_f:
		if _row_len(front0) + it.w <= L - 0.5:
			front0.push_front(it)
	rows["0:front"] = _fill_row(front0, L, [], [])
	# Ground floor, back: the elevators by the west stair, restrooms, the laundry and the
	# mechanical room, then whatever else fits.
	var back0: Array = [_hitem("restroom", "Men's restroom", 2.5, 3.0), _hitem("restroom", "Women's restroom", 2.5, 3.0),
		_hitem("laundry", "Laundry", 5.0, 6.5, true)]
	if shape != "U":
		back0.append(_hitem("mechanical", "Mechanical room", 3.0, 4.0))       # (a U's is in the corner by its east wing)
	var ends0: float = _row_len(_lead(0)) + _row_len(_tail(0))
	var extras_b: Array = [_hitem("fitness", "Fitness room", 5.5, 7.5, true)]
	if indoor_pool:
		extras_b.push_front(_hitem("natatorium", "Pool", 12.0, 15.0))
	if _rng.randf() < 0.6:
		extras_b.append(_hitem("break_room", "Staff break room", 3.8, 4.8))
	var took_pool := false
	for it: Dictionary in extras_b:
		if _row_len(back0) + it.w <= L - ends0 - 0.5:
			back0.append(it)
			took_pool = took_pool or it.kind == "natatorium"
	if indoor_pool and not took_pool:
		indoor_pool = false
		has.pool = false
		outdoor_pool = outdoor_pool or _rng.randf() < 0.5
	var both_sides: bool = not hwings.is_empty() and hwings[0].inner > 0.0
	rows["0:back"] = _fill_row(back0, L, _lead(0), _tail(0), both_sides)
	# Upstairs: guest rooms; the elevators, then the service bay (vending, housekeeping).
	for f in range(1, floors):
		var fr: Array = []
		var suite_w := _rng.randf() < 0.3
		var suite_e := _rng.randf() < 0.3
		var n := bays - (2 if suite_w else 0) - (2 if suite_e else 0)
		if suite_w:
			fr.append(_guest(2))
		for i in n:
			fr.append(_guest())
		if suite_e:
			fr.append(_guest(2))
		rows["%d:front" % f] = fr
		# (Behind a wing with rooms down both sides, the service bay and a store are in the lead.)
		var core: Array = [] if both_sides else [{kind = "service", label = "Vending", w = bay, where = "any", stretch = true}]
		rows["%d:back" % f] = _fill_row(core, L, _lead(f), _tail(f), both_sides)
	for k: String in keys:
		_lay_row(rows[k], L)
	if _mirror:
		for k: String in keys:
			for it: Dictionary in rows[k]:
				var a: float = it.x0
				it.x0 = -it.x1
				it.x1 = -a
	X0 = -L / 2.0
	X1 = L / 2.0
	var DF := _rng.randf_range(8.2, 9.0)
	var DB := _rng.randf_range(8.2, 9.0)
	Z1 = HCW / 2.0 + DF
	Z0 = -HCW / 2.0 - DB
	# Rooms.
	var halls: Array = []
	for f in floors:
		halls.append(_room_of("Corridor (floor %d)" % (f + 1), "corridor", f, X0, X1, -HCW / 2.0, HCW / 2.0))
	var numbers := {}
	var made := {}                 # item -> room, for the doors between neighbours
	for k: String in keys:
		var f := int(k.split(":")[0])
		var front := k.ends_with("front")
		var row: Array = rows[k]
		row.sort_custom(func(p, q): return p.x0 < q.x0)
		var gi := 0
		for it: Dictionary in row:
			if it.kind == "wingslot":
				# Where a wing's hall comes through the back row to the corridor.
				hwings[it.wing].x0 = it.x0
				hwings[it.wing].x1 = it.x1
				continue
			var nm: String = it.label
			if it.kind == "guest_room":
				numbers[f] = numbers.get(f, 0) + 1
				nm = "%s %d%02d" % ["Suite" if it.suite else "Room", f + 1, numbers[f]]
			elif it.kind in ["stair", "storage", "elevator", "service", "restroom"] and (f > 0 or it.kind in ["stair", "elevator"]):
				nm = "%s (floor %d)" % [it.label, f + 1]
			var r := _room_of(nm, it.kind, f, it.x0, it.x1, HCW / 2.0 if front else Z0, Z1 if front else -HCW / 2.0)
			r.hall = halls[f]
			it.room = r
			made[it.kind] = r
			match it.kind:
				"stair":
					r.end = it.end
				"lobby":
					lobby_room = r
				"guest_room":
					r.suite = it.suite
					r.flip = gi % 2 == 1
					gi += 1
					guest_total += 1
					suites += int(it.suite)
				"natatorium":
					pool_rect = Rect2(r.x0 + 1.7, r.z0 + 1.5, r.x1 - r.x0 - 3.4, r.z1 - r.z0 - 3.0)
	_wing_rooms_of(halls, numbers)
	# Doors.
	for r: Dictionary in plan.duplicate():
		if r.kind == "corridor":
			continue
		var corr: Dictionary = r.hall
		match r.kind:
			"guest_room":
				_split_guest(r, corr)
			"service":
				_split_service(r, corr)
			"elevator":
				pass                   # shafts: the doors are on the corridor wall
			"lobby":
				_connect(r, corr, "open", minf(r.x1 - r.x0 - 1.6, 6.0), {head = 2.6}, (r.x0 + r.x1) / 2.0)
			"stair":
				_connect(r, corr, "open", 1.8, {head = 2.4}, (r.x0 + r.x1) / 2.0)
			"natatorium":
				_connect(r, corr, "door", 1.8, _door("glass", true), (r.x0 + r.x1) / 2.0)
			"breakfast", "meeting", "fitness":
				_connect(r, corr, "door", 1.8, _door("wood", true))
			"restroom", "laundry", "mechanical", "storage", "pantry":
				_connect(r, corr, "door", 0.95, _door("steel"))
			_:
				_connect(r, corr, "door", 0.95, _door("wood"))
	# The office opens behind the front desk, breakfast is open to the lobby, the pantry serves it.
	if made.has("office"):
		_connect(made.office, lobby_room, "door", 0.95, _door("wood"), HCW / 2.0 + 1.4)
	_connect(made.breakfast, lobby_room, "open", 3.6, {head = 2.6}, (HCW / 2.0 + Z1) / 2.0 + 0.6)
	_connect(made.pantry, made.breakfast, "door", 0.95, _door("steel"), Z1 - 1.6)
	# The elevators' doors take a stretch of the hall's wall on every floor: carts and the
	# roof hatch's ladder keep off it.
	for r: Dictionary in plan:
		if r.kind == "elevator":
			halls[r.floor].openings.append({side = "zmin", c = (r.x0 + r.x1) / 2.0, w = 2.9, kind = "rail"})
	_count_rooms()
	_bounds = Rect2()
	for r: Dictionary in plan:
		var rc := Rect2(r.x0, r.z0, r.x1 - r.x0, r.z1 - r.z0)
		_bounds = rc if _bounds.size == Vector2.ZERO else _bounds.merge(rc)
	if hwings.size() == 2:
		var a: float = minf(hwings[0].x1, hwings[1].x1)
		var b: float = maxf(hwings[0].x0, hwings[1].x0)
		court = Rect2(a, Z0 - hwings[0].length, b - a, hwings[0].length)
	if outdoor_pool:
		_plan_deck()


## About how many guest rooms a shaped hotel has upstairs: the block's, plus its wings'
## (`n` a side, on `both` sides of an L's wing or down the outer side of each of a U's).
func _upstairs(n: int, both: bool) -> float:
	return (2.0 * bays - 3.5 + (2.0 if (shape == "U" or both) else 1.0) * n) * (floors - 1)


## The west end of a back row: the stair and the elevators, then, under a wing there, a
## closet that brings the row out to the depth of the wing's outer rooms, and the slot its
## hall comes through. All fixed widths, so they stand over each other floor to floor.
func _lead(f: int) -> Array:
	var out: Array = [_fixed("stair", "West stair", STAIR_W, {end = -1.0}), _fixed("elevator", "Elevators", ELEV_W)]
	for w: Dictionary in hwings:
		if w.west:
			out.append(_fixed("storage", "Electrical room" if f == 0 else "Linen store", w.outer - STAIR_W - ELEV_W))
			out.append(_fixed("wingslot", "", HCW, {wing = w.i}))
			if w.inner > 0.0 and f > 0:
				# The wing's inner rooms stand behind these two: rooms that want no window.
				out.append({kind = "service", label = "Vending", w = bay, where = "any", stretch = true})
				out.append(_fixed("storage", "Housekeeping store", w.inner - bay))
	return out


## The east end: under a wing there, its slot and the mechanical room (a linen store
## upstairs) in the corner; the stair.
func _tail(f: int) -> Array:
	var out: Array = []
	for w: Dictionary in hwings:
		if not w.west:
			out.append(_fixed("wingslot", "", HCW, {wing = w.i}))
			out.append(_fixed("mechanical" if f == 0 else "storage", "Mechanical room" if f == 0 else "Linen store", w.outer - STAIR_W))
	out.append(_fixed("stair", "East stair", STAIR_W, {end = 1.0}))
	return out


## The wings: each one's hall (from the corridor out through the back row), guest rooms
## down its outer side (and its inner side, when it has them), and a stair tower on its
## far end with a door out at the bottom. The doors are made with everyone else's.
func _wing_rooms_of(halls: Array, numbers: Dictionary) -> void:
	for w: Dictionary in hwings:
		var sx0: float = w.x0
		var sx1: float = w.x1
		var cx := (sx0 + sx1) / 2.0
		w.dir = -1.0 if cx < 0.0 else 1.0
		w.length = w.n * bay
		var zb: float = Z0 - w.length
		var side_name := "west" if w.dir < 0.0 else "east"
		for f in floors:
			var h := _room_of("Corridor, %s wing (floor %d)" % [side_name, f + 1], "corridor", f, sx0, sx1, zb, -HCW / 2.0)
			h.wing = w.i
			_connect(h, halls[f], "open", HCW - 0.3, {head = 2.6, edge = true}, cx)
			var st := _room_of("Stair, %s wing (floor %d)" % [side_name, f + 1], "stair", f, cx - STAIR_W / 2.0, cx + STAIR_W / 2.0, zb - STAIR_D, zb)
			st.end = w.dir
			st.wing = w.i
			st.hall = h
			for side in 2:
				var depth: float = w.outer if side == 0 else w.inner
				if depth <= 0.0:
					continue
				var d: float = w.dir if side == 0 else -float(w.dir)
				var x0: float = sx0 - depth if d < 0.0 else sx1
				var x1: float = sx0 if d < 0.0 else sx1 + depth
				# A suite on the end of the outer side, now and then.
				var suite_end: bool = f > 0 and side == 0 and w.n >= 4 and _rng.randf() < 0.3
				var k := 0
				var gi := 0
				while k < w.n:
					var span := 2 if (suite_end and k == w.n - 2) else 1
					numbers[f] = numbers.get(f, 0) + 1
					var r := _room_of("%s %d%02d" % ["Suite" if span > 1 else "Room", f + 1, numbers[f]], "guest_room", f, x0, x1, Z0 - (k + span) * bay, Z0 - k * bay)
					r.hall = h
					r.wing = w.i
					r.suite = span > 1
					r.flip = gi % 2 == 1
					gi += 1
					k += span
					guest_total += 1
					suites += int(span > 1)


## A guest bay becomes three rooms: the bedroom (the room itself, shortened), and on the
## hall side the bathroom (on the `flip` side, so neighbours' bathrooms back onto each
## other) and the entry beside it. `door_side` is the side toward the hall, `head_side`
## the bathroom's side (where the beds' heads go).
func _split_guest(r: Dictionary, hall: Dictionary) -> void:
	var s := _edge(r, hall)
	var c: String = s.side_a
	var along_x := c in ["zmin", "zmax"]
	var lo: float = r.x0 if along_x else r.z0         # the bay across
	var hi: float = r.x1 if along_x else r.z1
	var bw: float = BATH_W * (1.45 if r.suite else 1.0)
	var flip: bool = r.flip
	var cut: float = (hi - bw) if flip else (lo + bw)     # between the bathroom and the entry
	var h: String = ("xmax" if flip else "xmin") if along_x else ("zmax" if flip else "zmin")
	var near: float = {zmin = r.z0, zmax = r.z1, xmin = r.x0, xmax = r.x1}[c]
	var into := 1.0 if c in ["zmin", "xmin"] else -1.0
	var line: float = near + into * BATH_D                  # between them and the bedroom
	var bay_rect := Rect2(r.x0, r.z0, r.x1 - r.x0, r.z1 - r.z0)
	var b0 := cut if flip else lo
	var b1 := hi if flip else cut
	var e0 := lo if flip else cut
	var e1 := cut if flip else hi
	var bath: Dictionary
	var ent: Dictionary
	if along_x:
		bath = _room_of(r.name + " bathroom", "guest_bath", r.floor, b0, b1, minf(near, line), maxf(near, line))
		ent = _room_of(r.name + " entry", "guest_entry", r.floor, e0, e1, minf(near, line), maxf(near, line))
		if into > 0.0:
			r.z0 = line
		else:
			r.z1 = line
	else:
		bath = _room_of(r.name + " bathroom", "guest_bath", r.floor, minf(near, line), maxf(near, line), b0, b1)
		ent = _room_of(r.name + " entry", "guest_entry", r.floor, minf(near, line), maxf(near, line), e0, e1)
		if into > 0.0:
			r.x0 = line
		else:
			r.x1 = line
	for q: Dictionary in [r, bath, ent]:
		q.door_side = c
		q.head_side = h
		q.hall = hall
		q.bay = r.name
		q.suite = r.suite
		if r.has("wing"):
			q.wing = r.wing
	_bays[r.name] = {room = r, entry = ent, bath = bath, rect = bay_rect, suite = r.suite, lit = false, light = null}
	r.variant = "suite" if r.suite else ("king" if _rng.randf() < 0.35 else "queens")
	# The hall door by the bathroom wall, the bathroom's door off the entry, the entry open to the room.
	var dc := cut + (-0.78 if flip else 0.78)
	_connect(ent, hall, "door", 0.95, _door("guest"), dc)
	_connect(bath, ent, "door", 0.8, _door("bath"), near + into * 0.95)
	_connect(ent, r, "open", e1 - e0, {head = LOW_CEIL, edge = true}, (e0 + e1) / 2.0)


## The service bay upstairs: the vending alcove open to the hall, housekeeping behind it.
func _split_service(r: Dictionary, hall: Dictionary) -> void:
	var s := _edge(r, hall)
	var c: String = s.side_a
	var near: float = r.z1 if c == "zmax" else r.z0
	var into := -1.0 if c == "zmax" else 1.0
	var line := near + into * 3.0
	var hk := _room_of("Housekeeping (floor %d)" % (r.floor + 1), "housekeeping", r.floor, r.x0, r.x1, minf(line, r.z0 if into < 0.0 else r.z1), maxf(line, r.z0 if into < 0.0 else r.z1))
	if into < 0.0:
		r.z0 = line
	else:
		r.z1 = line
	r.kind = "vending"
	hk.hall = hall
	hk.door_side = c
	r.door_side = c
	_connect(r, hall, "open", minf(r.x1 - r.x0 - 1.0, 2.6), {head = 2.4}, (r.x0 + r.x1) / 2.0)
	_connect(hk, r, "door", 0.95, _door("steel"))


## The outdoor pool: a walled deck off one end of the building, reached from the hall's end door.
func _plan_deck() -> void:
	if court.size.x > 12.0:
		# A U's court is the deck: paved wall to wall, the pool in the middle.
		deck_court = true
		var dd: float = minf(court.size.y - 0.5, 16.0)
		deck_rect = Rect2(court.position.x + EXT_T / 2.0, Z0 - EXT_T / 2.0 - dd, court.size.x - EXT_T, dd)
		var cw: float = minf(deck_rect.size.x - _rng.randf_range(7.0, 8.5), 16.0)
		var cd: float = deck_rect.size.y - _rng.randf_range(6.0, 7.0)
		out_pool = Rect2(deck_rect.get_center().x - cw / 2.0, deck_rect.get_center().y - cd / 2.0 + 0.5, cw, cd)
		return
	var w := _rng.randf_range(17.0, 21.0)
	var d := minf(Z1 - Z0 - 1.0, _rng.randf_range(14.0, 17.0))
	var x0: float = X1 + 3.0 if pool_side > 0.0 else X0 - 3.0 - w
	var zc := _rng.randf_range(-0.8, 0.8)
	deck_rect = Rect2(x0, zc - d / 2.0, w, d)
	var pw := w - _rng.randf_range(6.5, 8.0)
	var pd := d - _rng.randf_range(7.0, 8.5)
	out_pool = Rect2(deck_rect.get_center().x - pw / 2.0, deck_rect.get_center().y - pd / 2.0 + 0.6, pw, pd)


func _count_rooms() -> void:
	room_total = 0
	for r: Dictionary in plan:
		if r.kind not in ["corridor", "stair", "lobby", "elevator", "guest_entry", "guest_bath", "storage"]:
			room_total += 1


func _register_spot(r: Dictionary, best: Vector3) -> void:
	if r.kind in ["elevator", "guest_entry", "guest_bath"]:
		return                 # a shaft nobody can get into; the entry and bathroom belong to their room
	super(r, best)


func _door(kind: String, double := false) -> Dictionary:
	match kind:
		"guest":
			return {ballistic = "solid_door", color = _m.get("door_color", Color(0.4, 0.27, 0.17)), label = "door", double = double}
		"bath":
			return {ballistic = "hollow_door", color = Color(0.93, 0.91, 0.86), label = "door", double = double}
	return super(kind, double)


# ================================================================== walls and openings

func _exterior_openings() -> void:
	for r: Dictionary in plan:
		match r.kind:
			"lobby":
				for p: Dictionary in _pieces_of(r, "zmax"):
					var c: float = (r.x0 + r.x1) / 2.0
					if _add_op(p, c, 2.4, "door", {door = _door("glass", true), head = DOOR_HEAD + 0.2}):
						entry = Vector3(c, 0, r.z1)
			"laundry":
				for p: Dictionary in _pieces_of(r, "zmin"):
					if _add_op(p, (p.lo + p.hi) / 2.0, 0.95, "door", {door = _door("steel"), head = DOOR_HEAD}):
						service_door = Vector3((p.lo + p.hi) / 2.0, 0, r.z0)
			"stair":
				# A wing's stair tower: a door out at the bottom, on its outer side.
				if r.has("wing") and r.floor == 0:
					for p: Dictionary in _pieces_of(r, "xmin" if hwings[r.wing].dir < 0.0 else "xmax"):
						_add_op(p, r.z1 - 0.85, 0.95, "door", {door = _door("steel"), head = DOOR_HEAD})
			"corridor":
				if r.floor == 0 and r.has("wing"):
					# A hall of windows: a door out to the court (or the lawn) half way along.
					for side: String in ["xmin", "xmax"]:
						for p: Dictionary in _pieces_of(r, side):
							if p.hi - p.lo > 4.0:
								_add_op(p, (p.lo + p.hi) / 2.0, 0.95, "door", {door = _door("glass"), head = DOOR_HEAD})
				elif r.floor == 0:
					for side: String in ["xmin", "xmax"]:
						for p: Dictionary in _pieces_of(r, side):
							_add_op(p, 0.0, 0.95, "door", {door = _door("glass"), head = DOOR_HEAD})
	_reserve_outside_ladder()
	for p: Dictionary in _pieces:
		var r: Dictionary = p.room
		match r.kind:
			"guest_room":
				if p.side != _opposite(r.door_side):
					continue            # the end wall of the building: blank
				# One window a bay (a suite has two), moved over or narrowed where the roof
				# ladder's strip of wall is in the way.
				var n := 2 if (r.suite and p.hi - p.lo > 7.0) else 1
				var ww: float = {classic = 3.0, resort = 2.2}.get(style, 1.8)
				var sill: float = {classic = 0.9, resort = 0.55}.get(style, 0.75)
				for i in n:
					var mid: float = p.lo + (p.hi - p.lo) * (i + 0.5) / n
					for tryit: Array in [[0.0, ww], [0.0, 1.8], [0.85, 1.4], [-0.85, 1.4], [1.25, 1.1], [-1.25, 1.1]]:
						if _add_op(p, mid + tryit[0], minf(tryit[1], ww), "window", {sill = sill, head = 2.3}):
							break
			"lobby":
				if p.side == "zmax":
					_bank(p, 1.7, 0.25, 2.9, 1.9, 10)            # glass round the doors
			"breakfast", "meeting":
				if p.side == "zmax":
					_bank(p, 1.9, 0.6, 2.6, 2.6, 6)
			"fitness", "natatorium":
				if p.side in ["zmin", "zmax"]:
					_bank(p, 2.0, 0.5, 2.6, 2.7, 6)
			"office", "business", "market", "break_room":
				if p.side in ["zmin", "zmax"]:
					_bank(p, 1.3, 0.9, 2.3, 2.6, 2)
			"stair":
				_add_op(p, (p.lo + p.hi) / 2.0, 1.0, "window", {sill = 2.3, head = 3.2})
			"corridor":
				if r.has("wing"):
					if p.side in ["xmin", "xmax"] and p.hi - p.lo > 4.0:
						_bank(p, 1.5, 0.9, 2.3, 3.1, 8)
				elif p.side in ["xmin", "xmax"]:
					_add_op(p, 0.0, 1.1, "window", {sill = 0.9, head = 2.4})
			_:
				pass      # bathrooms, entries, the laundry, the mechanical room, shafts, stores: none


## The roof ladder goes up a blank wall, so no guest room gives up its window to it: the
## back of the elevator shafts, else (a wing stands there) the back or a side of a stair.
func _reserve_outside_ladder() -> void:
	for pick: Array in [["elevator", "zmin"], ["stair", "zmin"], ["stair", "xmin"], ["stair", "xmax"]]:
		var spots: Array = []
		for p: Dictionary in _pieces:
			if p.side != pick[1] or not p.top or p.band != floors - 1 or p.room.kind != pick[0]:
				continue
			var t: float = p.lo + 1.0
			while t < p.hi - 1.0:
				if _wall_clear_to_ground(p, t):
					spots.append({side = pick[1], c = p.c, t = t, axis = p.axis})
				t += 0.5
		if spots.is_empty():
			continue
		var s: Dictionary = spots[_rng.randi() % spots.size()]
		s.out = {xmin = Vector3.LEFT, xmax = Vector3.RIGHT, zmin = Vector3.FORWARD, zmax = Vector3.BACK}[pick[1]]
		s.top = floors * SH
		for p: Dictionary in _ladder_line(s):
			p.ops.append({c = s.t, w = 1.2, kind = "ladder"})
		_outside_ladder = s
		return
	super()


func _paint(r: Dictionary) -> Material:
	match r.kind:
		"guest_room", "guest_entry":
			return _m.suite_wall if r.suite else (_m.guest_wall2 if r.floor % 2 == 1 else _m.guest_wall)
		"guest_bath", "restroom":
			return _m.wall_tile
		"corridor", "stair", "vending":
			return _m.hall_paint
		"lobby", "breakfast":
			return _m.lobby_wall
		"natatorium":
			return _m.pool_wall
		"laundry", "mechanical", "housekeeping", "storage", "pantry", "elevator":
			return _m.white_wall
	return _paints[absi(hash(r.name + str(layout_seed))) % _paints.size()]


## The outside: a brick base under panels in blocks of two rooms with the hotel's colour
## at the tower and the ends (select), brick throughout (classic), or pastel stucco (resort).
func _ext_mat(r: Dictionary) -> Material:
	if style == "classic":
		return _m.brick
	var cx: float = (r.x0 + r.x1) / 2.0
	var in_wing: bool = r.has("wing")
	var by_lobby: bool = not in_wing and not lobby_room.is_empty() and cx > lobby_room.x0 and cx < lobby_room.x1
	# A wing: the hotel's colour on its far end and the stair tower.
	var wing_end := false
	if in_wing:
		wing_end = r.kind == "stair" or (r.z0 + r.z1) / 2.0 < Z0 - float(hwings[r.wing].length) + bay
	if style == "resort":
		return _m.ext_accent if (by_lobby or wing_end) else _m.stucco
	if r.floor == 0 and not by_lobby:
		return _m.brick
	if in_wing:
		if wing_end:
			return _m.ext_accent
		return _m.stucco if int(floor((Z0 - (r.z0 + r.z1) / 2.0) / (bay * 2.0))) % 2 == 1 else _m.stucco2       # blocks of two rooms
	if by_lobby or cx < X0 + bay or cx > X1 - bay:
		return _m.ext_accent
	return _m.stucco if int(floor((cx - X0) / (bay * 2.0))) % 2 == 0 else _m.stucco2


func _floor_mat(r: Dictionary) -> Material:
	match r.kind:
		"guest_room", "guest_entry":
			return _m.guest_carpet
		"guest_bath", "restroom":
			return _m.restroom_floor
		"corridor", "meeting", "office", "business":
			return _m.hall_carpet
		"lobby":
			return _m.lobby_floor
		"breakfast", "market", "vending":
			return _m.cafe_floor
		"fitness":
			return _m.stair_floor
		"natatorium":
			return _m.deck_floor
		"pantry":
			return _m.kitchen_floor
		"stair":
			return _m.stair_floor
	return _m.vct


## What a room's side of a partition is made of: block round the stairs, the shafts and
## the wet and plant rooms, studs and drywall everywhere else (bullets go through).
func _core(r: Dictionary) -> String:
	return "drywall_partition" if r.kind in STUD_KINDS else "cmu"


func _build_walls() -> void:
	var by := _bands()
	var nb := by.size()
	var k := 0
	for b: int in by:
		await _step(0.06 + 0.2 * k / nb, "Building walls (floor %d)" % (b + 1))
		k += 1
		var here: Array = by[b]
		floor_y = b * SH
		for i in here.size():
			for j in range(i + 1, here.size()):
				var a: Dictionary = here[i]
				var c: Dictionary = here[j]
				var s := _edge(a, c)
				if s.is_empty():
					continue
				var ops: Array = _ops_between(a, c) if (a.floor == b and c.floor == b) else []
				var plus: Dictionary = c if s.side_a in ["xmax", "zmax"] else a
				var minus: Dictionary = a if plus == c else c
				_wall_along(s.axis, s.c, s.lo, s.hi, [[INT_T / 2.0, _core(plus), _paint(plus)], [INT_T / 2.0, _core(minus), _paint(minus)]], 1.0, ops, SH)
	for p: Dictionary in _pieces:
		floor_y = p.band * SH
		var ops: Array = []
		for o: Dictionary in p.ops:
			if o.kind != "ladder":
				ops.append_array(_expand(o))
		_wall_along(p.axis, p.c, p.lo, p.hi, [[INT_T, "cmu", _paint(p.room)], [EXT_T - INT_T, "brick", _ext_mat(p.room)]], p.inside, ops, p.height)
	_corner_posts()
	floor_y = 0.0


# ================================================================== ceilings and lights

func _gyp(r: Dictionary, h: float) -> void:
	box(Vector3(r.x1 - r.x0, 0.02, r.z1 - r.z0), Vector3((r.x0 + r.x1) / 2.0, h + 0.01, (r.z0 + r.z1) / 2.0), _m.gyp, "drywall", 0.0, false)


## Guest rooms: drywall, lower over the entry and the bathroom, and one light for the
## whole bay if the lamps are on. Shafts: nothing. Front-of-house rooms: drywall with
## downlights. Everything else: the school's lay-in tile and troffers.
func _ceiling(r: Dictionary, h: float) -> void:
	match r.kind:
		"elevator":
			return
		"guest_room":
			_gyp(r, h)
			_guest_light(r)
		"guest_entry":
			_gyp(r, LOW_CEIL)
			var c := Vector3((r.x0 + r.x1) / 2.0, floor_y + LOW_CEIL - 0.03, (r.z0 + r.z1) / 2.0)
			_fixture(_dome_mesh, Vector3(0.36, 0.08, 0.36), c, _bays[r.bay].light)
		"guest_bath":
			_gyp(r, LOW_CEIL)
			# The light bar over the vanity's mirror.
			var i := _inner(r)
			var rc := _uv(r, 0.05, 0.95, 0.0, 0.1)
			var along_z: bool = r.head_side in ["xmin", "xmax"]
			var pos := Vector3(rc.get_center().x, floor_y + 2.12, rc.get_center().y)
			match r.head_side:
				"xmin": pos.x = i.position.x + 0.03
				"xmax": pos.x = i.end.x - 0.03
				"zmin": pos.z = i.position.y + 0.03
				"zmax": pos.z = i.end.y - 0.03
			var f := _fixture(_bar_mesh, Vector3(0.1, 0.1, 0.62) if along_z else Vector3(0.62, 0.1, 0.1), pos, _bays[r.bay].light)
			if not along_z:
				(f.get_meta("lamp") as Node3D).rotation_degrees.y = 90.0
		_:
			var act: Material = _m.act
			if r.kind in ["lobby", "breakfast", "meeting", "corridor", "vending", "market", "business"]:
				_m.act = _m.gyp
			_stains_ok = _m.act == act
			super(r, h)
			_m.act = act
			_stains_ok = true


## One light for a guest bay (bedroom, entry and bathroom), when the lamps are on.
func _guest_light(r: Dictionary) -> void:
	var b: Dictionary = _bays[r.bay]
	b.lit = _look.randf() < 0.6
	if not b.lit:
		return
	lit_total += 1
	# Over the bedroom, reaching its corners: the entry and the bathroom get what spills
	# that far, and it stops short of the hall (whose long ceiling would otherwise collect
	# every room's light, and a mesh takes eight on mobile).
	var l := OmniLight3D.new()
	l.position = Vector3((r.x0 + r.x1) / 2.0, floor_y + CEIL - 0.4, (r.z0 + r.z1) / 2.0)
	l.light_color = Color(1.0, 0.92, 0.78)
	l.omni_range = clampf(Vector3((r.x1 - r.x0) / 2.0, CEIL - 0.4, (r.z1 - r.z0) / 2.0).length() + 0.8, 4.0, 9.0)
	l.omni_attenuation = 0.6
	l.light_energy = 1.25
	l.add_to_group(LightFixture.GROUP)
	add_child(l)
	b.light = l


## A lamp: a fixture feeding `light` (shoot it out and the room dims), or, with no light
## (the room's dark), the same lamp switched off.
func _fixture(mesh: Mesh, size: Vector3, pos: Vector3, light) -> Node3D:
	if light != null:
		var f := LightFixture.make(self, mesh, _m.lamp_lit, size, pos, [light])
		f.set_meta("lamp", f.lamp)
		return f
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _m.lamp_off
	mi.position = pos
	mi.set_meta("lamp", mi)
	add_child(mi)
	return mi


func _lights(r: Dictionary, h: float, troffers: bool) -> void:
	if not troffers or r.kind not in CAN_KINDS:
		super(r, h, troffers)
		return
	var w: float = r.x1 - r.x0
	var d: float = r.z1 - r.z0
	var lights: Array[OmniLight3D] = _hall_omnis(r, floor_y + h - 0.35) if r.kind == "corridor" else _room_omnis(r, floor_y + h - 0.35, Color(1.0, 0.94, 0.84), 1.3)
	var nx := maxi(1, roundi(w / 2.7))
	var nz := maxi(1, roundi(d / 2.7))
	for i in nx:
		for j in nz:
			var p := Vector3(r.x0 + w * (i + 0.5) / nx, floor_y + h - 0.012, r.z0 + d * (j + 0.5) / nz)
			if _is_hatch_room(r) and (roof_access.hatch as Rect2).grow(0.7).has_point(Vector2(p.x, p.z)):
				continue
			LightFixture.make(self, _can_mesh, _m.lamp_lit, Vector3(0.26, 0.06, 0.26), p, [_nearest(lights, p)])


## A hall's lights: one every 30 ft or so, each reaching only its own stretch (the school's
## two for a whole hall reach 40 ft, through every guest room's wall, so a room with its
## lamps off wouldn't be dark).
func _hall_omnis(r: Dictionary, y: float) -> Array[OmniLight3D]:
	var w: float = r.x1 - r.x0
	var d: float = r.z1 - r.z0
	var long_x := w >= d
	var L := w if long_x else d
	var n := clampi(ceili(L / 9.0), 1, 8)
	var out: Array[OmniLight3D] = []
	for i in n:
		var t := (i + 0.5) / n
		var l := OmniLight3D.new()
		l.position = Vector3(r.x0 + w * t if long_x else (r.x0 + r.x1) / 2.0, y, (r.z0 + r.z1) / 2.0 if long_x else r.z0 + d * t)
		l.light_color = Color(1.0, 0.94, 0.84)
		l.omni_range = Vector3(L / n / 2.0, y - floor_y, minf(w, d) / 2.0).length() + 0.8
		l.omni_attenuation = 0.6
		l.light_energy = 1.3
		l.add_to_group(LightFixture.GROUP)
		add_child(l)
		out.append(l)
	return out


## Long floors, slabs, ceilings and roofs go down in strips of 28 ft or less. One box the
## length of a hall would be touched by every light along it, and a mesh only takes eight
## (mobile): the rest would drop out and leave dark stretches.
var _strips := false


func box(size: Vector3, pos: Vector3, m: Material, ballistic := "concrete", rot_y_deg := 0.0, collide := true, parent: Node = null) -> Node3D:
	if not _strips or parent != null or rot_y_deg != 0.0 or size.y > 0.31 or maxf(size.x, size.z) <= 10.0:
		return super(size, pos, m, ballistic, rot_y_deg, collide, parent)
	var along_x := size.x >= size.z
	var L := size.x if along_x else size.z
	var n := ceili(L / 8.5)
	var last: Node3D
	for i in n:
		var c := -L / 2.0 + L * (i + 0.5) / n
		last = super(Vector3(L / n, size.y, size.z) if along_x else Vector3(size.x, size.y, L / n), pos + (Vector3(c, 0, 0) if along_x else Vector3(0, 0, c)), m, ballistic, 0.0, collide, null)
	return last


func _build_finishes() -> void:
	_strips = true
	super()
	_strips = false


# ================================================================== the porte-cochere, signs, the pools

func _build_specials() -> void:
	floor_y = 0.0
	_porte_cochere()
	_roof_sign()
	_window_grilles()
	if indoor_pool:
		for r: Dictionary in plan:
			if r.kind == "natatorium":
				_pool_basin(pool_rect)
				r.items.append(pool_rect.grow(0.3))
	if outdoor_pool:
		_pool_deck()


## The porte-cochere: a deep canopy from the lobby doors out over the walk and the drive,
## on piers in the island beyond, the hotel's name along its fascia, lights under it.
func _porte_cochere() -> void:
	if lobby_room.is_empty():
		return
	var cx: float = (lobby_room.x0 + lobby_room.x1) / 2.0
	var front: float = Z1 + EXT_T / 2.0
	var cw: float = clampf(lobby_room.x1 - lobby_room.x0 + 1.0, 9.0, 14.0)
	var cd := 10.6
	var y := PORTE_CLEAR
	var fascia: Material = _m.ext_accent if style != "classic" else _m.trim
	var soffit := flat("porte_soffit", Color(0.9, 0.89, 0.86), 0.7)
	box(Vector3(cw, 0.5, cd), Vector3(cx, y + 0.25, front + cd / 2.0), fascia, "concrete")
	box(Vector3(cw - 0.12, 0.02, cd - 0.12), Vector3(cx, y - 0.011, front + cd / 2.0), soffit, "sheet_metal", 0.0, false)
	if style == "classic":
		box(Vector3(cw + 0.3, 0.12, cd + 0.15), Vector3(cx, y + 0.56, front + cd / 2.0 + 0.07), _m.trim, "concrete", 0.0, false)
	# Piers beyond the drive (and a pair at the walk's edge on the wide ones).
	var pz := front + cd - 0.65
	for sx: float in [-1.0, 1.0]:
		var px := cx + sx * (cw / 2.0 - 0.6)
		match style:
			"classic":
				box(Vector3(0.95, y, 0.95), Vector3(px, y / 2.0, pz), _m.brick, "brick")
				box(Vector3(1.1, 0.12, 1.1), Vector3(px, 0.06, pz), _m.trim, "concrete", 0.0, false)
			"resort":
				for dz: float in [-0.35, 0.35]:
					cylinder(0.16, y, Vector3(px, y / 2.0, pz + dz), _m.trim, "concrete")
			_:
				box(Vector3(0.7, 1.1, 0.7), Vector3(px, 0.55, pz), _m.brick, "brick")
				box(Vector3(0.5, y - 1.1, 0.5), Vector3(px, 1.1 + (y - 1.1) / 2.0, pz), _m.stucco, "concrete")
	var sign := Label3D.new()
	sign.text = hotel_name
	sign.font_size = 96
	sign.pixel_size = minf(0.0036, (cw - 0.8) / (hotel_name.length() * 56.0))
	sign.outline_size = 0
	sign.modulate = Color(0.97, 0.96, 0.92) if style != "classic" else Color(0.45, 0.08, 0.1)
	sign.position = Vector3(cx, y + 0.25, front + cd + 0.012)
	add_child(sign)
	for i in 2:
		var l := OmniLight3D.new()
		l.position = Vector3(cx, y - 0.25, front + cd * (0.28 + 0.44 * i))
		l.light_color = Color(1.0, 0.95, 0.86)
		l.light_energy = 0.9
		l.omni_range = 7.5
		add_child(l)
	# A car or the shuttle waiting at the doors, now and then.
	if _rng.randf() < 0.45:
		var car := Node3D.new()
		car.position = Vector3(cx + _rng.randf_range(-1.5, 1.5), 0.0, front + 6.3)
		car.rotation_degrees.y = 90.0 if _rng.randf() < 0.5 else 270.0
		add_child(car)
		_f.car(car, 0.0, 0.0)


## The sign up top: a tower over the lobby rising past the roof with the name on it
## (select, resort) or a rooftop HOTEL sign on a frame (classic). Select-service ones
## sometimes get the stripe of colours up the front.
func _roof_sign() -> void:
	if lobby_room.is_empty():
		return
	var cx: float = (lobby_room.x0 + lobby_room.x1) / 2.0
	var base := floors * SH + ROOF_T
	var face: float = Z1 + EXT_T / 2.0
	if style == "classic":
		var y := base + PARAPET
		var steel := flat("sign_frame", Color(0.25, 0.26, 0.27), 0.5, 0.5)
		for sx: float in [-1.0, 1.0]:
			box(Vector3(0.1, 2.4, 0.1), Vector3(cx + sx * 3.2, y + 1.2, Z1 - 1.2), steel, "steel", 0.0, false)
		box(Vector3(6.6, 0.1, 0.1), Vector3(cx, y + 0.5, Z1 - 1.2), steel, "steel", 0.0, false)
		var l := Label3D.new()
		l.text = "HOTEL"
		l.font_size = 256
		l.pixel_size = 0.0085
		l.outline_size = 0
		l.modulate = Color(0.85, 0.12, 0.1)
		l.position = Vector3(cx, y + 1.55, Z1 - 1.13)
		add_child(l)
		var nm := Label3D.new()
		nm.text = hotel_name
		nm.font_size = 96
		nm.pixel_size = 0.0042
		nm.outline_size = 0
		nm.modulate = Color(0.95, 0.94, 0.9)
		nm.position = Vector3(cx, floors * SH - 0.75, face + 0.015)
		add_child(nm)
		return
	var tw: float = minf(lobby_room.x1 - lobby_room.x0, 10.0)
	var td := 2.6
	var top := base + PARAPET + (2.2 if style == "select" else 1.5)
	box(Vector3(tw, top - base, td), Vector3(cx, (base + top) / 2.0, Z1 + EXT_T / 2.0 + 0.2 - td / 2.0), _m.ext_accent, "brick")
	box(Vector3(tw + 0.3, 0.2, td + 0.3), Vector3(cx, top + 0.1, Z1 + EXT_T / 2.0 + 0.2 - td / 2.0), _m.trim, "concrete", 0.0, false)
	if style == "resort":
		# A stepped crown.
		box(Vector3(tw * 0.55, 0.9, td), Vector3(cx, top + 0.65, Z1 + EXT_T / 2.0 + 0.2 - td / 2.0), _m.ext_accent, "brick", 0.0, false)
		box(Vector3(tw * 0.55 + 0.3, 0.16, td + 0.3), Vector3(cx, top + 1.18, Z1 + EXT_T / 2.0 + 0.2 - td / 2.0), _m.trim, "concrete", 0.0, false)
	var words := hotel_name.split(" ")
	var text := hotel_name
	if hotel_name.length() > 14 and words.size() >= 2:
		var half := ceili(words.size() / 2.0)
		text = " ".join(words.slice(0, half)) + "\n" + " ".join(words.slice(half))
	var longest := 0
	for ln: String in text.split("\n"):
		longest = maxi(longest, ln.length())
	var s := Label3D.new()
	s.text = text
	s.font_size = 128
	var lines := text.count("\n") + 1
	s.pixel_size = minf(minf(0.0075, (tw - 0.8) / (longest * 74.0)), (top - base - PARAPET - 0.35) / (lines * 150.0))
	s.outline_size = 0
	s.modulate = Color(0.97, 0.96, 0.92)
	s.position = Vector3(cx, top - (top - base - PARAPET) / 2.0 - 0.1, face + 0.215)
	add_child(s)
	if style == "select" and _look.randf() < 0.5:
		# The stripe of colours up the front beside the tower.
		var cols: Array = [Color(0.85, 0.25, 0.2), Color(0.95, 0.65, 0.15), Color(0.95, 0.85, 0.25), Color(0.3, 0.65, 0.35), Color(0.2, 0.55, 0.75), Color(0.45, 0.3, 0.65)]
		var sx: float = cx + (tw / 2.0 + 0.9) * (1.0 if _look.randf() < 0.5 else -1.0)
		var y0 := SH + 0.2
		var y1 := floors * SH + ROOF_T + PARAPET - 0.2
		var n := cols.size()
		for i in n:
			var c: Color = cols[(i + _look.randi() % n) % n]
			box(Vector3(0.9, (y1 - y0) / n, 0.04), Vector3(sx, y0 + (y1 - y0) * (i + 0.5) / n, face + 0.03), flat("stripe_%s" % c.to_html(), c, 0.7), "concrete", 0.0, false)


## The air conditioner's grille in the wall under every guest room window.
func _window_grilles() -> void:
	var dark := flat("ptac_louvre", Color(0.3, 0.3, 0.31), 0.6, 0.3)
	for p: Dictionary in _pieces:
		if p.room.kind != "guest_room":
			continue
		for o: Dictionary in p.ops:
			if o.kind != "window":
				continue
			var out := -float(p.inside) * (EXT_T / 2.0 + 0.012)
			var y: float = p.band * SH + 0.34
			if p.axis == "z":
				box(Vector3(1.08, 0.42, 0.03), Vector3(o.c, y, p.c + out), dark, "sheet_metal", 0.0, false)
			else:
				box(Vector3(0.03, 0.42, 1.08), Vector3(p.c + out, y, o.c), dark, "sheet_metal", 0.0, false)


## A pool sunk in the ground: the tiled basin, coping round it, steps at one corner,
## the water. (The ground is left open under it by _ground.)
func _pool_basin(p: Rect2) -> void:
	var d := POOL_DEPTH
	var c := p.get_center()
	box(Vector3(p.size.x, 0.3, p.size.y), Vector3(c.x, -d - 0.15, c.y), _m.pool_tile, "concrete")
	for side: float in [-1.0, 1.0]:
		box(Vector3(p.size.x, d, 0.05), Vector3(c.x, -d / 2.0, c.y + side * (p.size.y / 2.0 - 0.025)), _m.pool_tile, "concrete", 0.0, false)
		box(Vector3(0.05, d, p.size.y), Vector3(c.x + side * (p.size.x / 2.0 - 0.025), -d / 2.0, c.y), _m.pool_tile, "concrete", 0.0, false)
	var coping := flat("coping", Color(0.85, 0.84, 0.8), 0.6)
	for side: float in [-1.0, 1.0]:
		box(Vector3(p.size.x + 0.6, 0.03, 0.3), Vector3(c.x, 0.015, c.y + side * (p.size.y / 2.0 + 0.15)), coping, "concrete", 0.0, false)
		box(Vector3(0.3, 0.03, p.size.y), Vector3(c.x + side * (p.size.x / 2.0 + 0.15), 0.015, c.y), coping, "concrete", 0.0, false)
	# Five broad steps (11 in risers, 16 in treads: gentle enough to walk, and for the AI's paths).
	var n := 5
	var rise := d / n
	var tread := 0.4
	for i in n:
		var top := -d + (i + 1) * rise
		var run := (n - i) * tread
		box(Vector3(run, top + d, 1.6), Vector3(p.position.x + run / 2.0, (top - d) / 2.0, p.position.y + 0.8), _m.pool_tile, "concrete")
	_ramp_x(p.position.y, p.position.y + 1.6, p.position.x + n * tread + tread, -d, p.position.x + tread, 0.0)
	var water := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(p.size.x, 0.02, p.size.y)
	water.mesh = bm
	water.material_override = _m.water
	water.position = Vector3(c.x, -0.22, c.y)
	add_child(water)


## The outdoor pool: the deck, a low wall round it with a gate toward the building,
## loungers down the sides, umbrella tables, palms at the corners, the towel stand.
func _pool_deck() -> void:
	var dk := deck_rect
	var p := out_pool
	for q: Rect2 in _minus(dk, p):
		box(Vector3(q.size.x, 0.04, q.size.y), Vector3(q.get_center().x, 0.02, q.get_center().y), _m.deck_floor, "concrete", 0.0, false)
	_pool_basin(p)
	var wall_m: Material = _m.stucco
	var h := 1.2
	var lr := RandomNumberGenerator.new()
	lr.seed = hash([layout_seed, "pool deck"])
	if deck_court:
		_court_deck(dk, p, wall_m, h, lr)
		return
	# The wall: 4 ft, capped, with a gate in the side facing the building.
	var gate_x: float = dk.position.x if pool_side > 0.0 else dk.end.x
	for side: float in [-1.0, 1.0]:
		var z := dk.get_center().y + side * dk.size.y / 2.0
		box(Vector3(dk.size.x + 0.2, h, 0.2), Vector3(dk.get_center().x, h / 2.0, z), wall_m, "cmu")
		box(Vector3(dk.size.x + 0.3, 0.06, 0.3), Vector3(dk.get_center().x, h + 0.03, z), _m.trim, "concrete", 0.0, false)
	for x: float in [dk.position.x, dk.end.x]:
		if absf(x - gate_x) < 0.01:
			var gz := 0.0
			var lo := dk.position.y
			var hi := dk.end.y
			box(Vector3(0.2, h, gz - 0.9 - lo), Vector3(x, h / 2.0, (lo + gz - 0.9) / 2.0), wall_m, "cmu")
			box(Vector3(0.2, h, hi - gz - 0.9), Vector3(x, h / 2.0, (gz + 0.9 + hi) / 2.0), wall_m, "cmu")
			box(Vector3(0.3, 0.06, gz - 0.9 - lo), Vector3(x, h + 0.03, (lo + gz - 0.9) / 2.0), _m.trim, "concrete", 0.0, false)
			box(Vector3(0.3, 0.06, hi - gz - 0.9), Vector3(x, h + 0.03, (gz + 0.9 + hi) / 2.0), _m.trim, "concrete", 0.0, false)
		else:
			box(Vector3(0.2, h, dk.size.y), Vector3(x, h / 2.0, dk.get_center().y), wall_m, "cmu")
			box(Vector3(0.3, 0.06, dk.size.y), Vector3(x, h + 0.03, dk.get_center().y), _m.trim, "concrete", 0.0, false)
	# The walk from the hall's end door to the gate.
	var bx: float = X1 if pool_side > 0.0 else X0
	box(Vector3(absf(gate_x - bx), 0.03, 2.0), Vector3((gate_x + bx) / 2.0, 0.015, 0.0), _m.concrete, "concrete", 0.0, false)
	# Loungers down both long sides, facing the water.
	for side: float in [-1.0, 1.0]:
		var z: float = (p.position.y - 1.9) if side < 0.0 else (p.end.y + 1.9)
		if absf(z - dk.get_center().y) > dk.size.y / 2.0 - 1.3:
			continue
		var x := p.position.x + 0.6
		while x < p.end.x - 0.4:
			if lr.randf() < 0.8:
				_outdoor_piece("pool_lounger", Vector3(x, 0.04, z), 0.0 if side < 0.0 else 180.0, [0.65, 1.9])
			x += 1.25 if lr.randf() < 0.6 else 2.1
	# Umbrella tables at the far end, palms in the corners, the towel stand by the gate.
	var far_x: float = dk.end.x - 1.9 if pool_side > 0.0 else dk.position.x + 1.9
	var tz := dk.position.y + 2.2
	while tz < dk.end.y - 1.8:
		_outdoor_piece("umbrella_table", Vector3(far_x, 0.04, tz), lr.randf() * 90.0, [2.0, 2.0])
		tz += lr.randf_range(3.4, 4.4)
	for cxs: float in [dk.position.x + 1.0, dk.end.x - 1.0]:
		for czs: float in [dk.position.y + 1.0, dk.end.y - 1.0]:
			if style == "resort" or lr.randf() < 0.4:
				_outdoor_piece("palm_tree", Vector3(cxs, 0.04, czs), lr.randf() * 360.0, [lr.randf_range(4.5, 6.5), 0.0])
			else:
				_outdoor_piece("shrub", Vector3(cxs, 0.04, czs), 0.0, [1.2, 0.0])
	var near_x: float = gate_x + (0.8 if pool_side > 0.0 else -0.8)
	_outdoor_piece("towel_stand", Vector3(near_x, 0.04, 2.2), 90.0 if pool_side > 0.0 else 270.0, [1.0, 0.45])
	var sign := Node3D.new()
	sign.position = Vector3(gate_x + (0.105 if pool_side > 0.0 else -0.105), -0.98, -2.4)
	sign.rotation_degrees.y = 90.0 if pool_side > 0.0 else 270.0
	add_child(sign)
	_f.call("wall_sign", sign, 1.0, "POOL RULES\nNO LIFEGUARD ON DUTY\nNO DIVING", Color(0.7, 0.1, 0.1))


## A U's court as the pool deck: the building on three sides, a low wall with a gate across
## the open end, loungers along that side of the water (the doors from the halls and the
## back of the block are left clear), umbrella tables and palms toward the far corners.
func _court_deck(dk: Rect2, p: Rect2, wall_m: Material, h: float, lr: RandomNumberGenerator) -> void:
	var z := dk.position.y
	var gx := dk.get_center().x
	for side: float in [-1.0, 1.0]:
		var a: float = dk.position.x if side < 0.0 else gx + 0.9
		var b: float = gx - 0.9 if side < 0.0 else dk.end.x
		box(Vector3(b - a, h, 0.2), Vector3((a + b) / 2.0, h / 2.0, z), wall_m, "cmu")
		box(Vector3(b - a, 0.06, 0.3), Vector3((a + b) / 2.0, h + 0.03, z), _m.trim, "concrete", 0.0, false)
	var lz := p.position.y - 1.7
	if lz - 1.0 > dk.position.y + 0.4:
		var x := p.position.x + 0.4
		while x < p.end.x - 0.3:
			if absf(x - gx) > 1.6 and lr.randf() < 0.8:       # (not across the way in from the gate)
				_outdoor_piece("pool_lounger", Vector3(x, 0.04, lz), 0.0, [0.65, 1.9])
			x += 1.25 if lr.randf() < 0.6 else 2.1
	for cxs: float in [dk.position.x + 1.3, dk.end.x - 1.3]:
		_outdoor_piece("umbrella_table", Vector3(cxs + (1.6 if cxs < gx else -1.6), 0.04, dk.position.y + 1.9), lr.randf() * 90.0, [2.0, 2.0])
		if style == "resort" or lr.randf() < 0.5:
			_outdoor_piece("palm_tree", Vector3(cxs - (0.2 if cxs < gx else -0.2), 0.04, dk.position.y + 3.6), lr.randf() * 360.0, [lr.randf_range(4.5, 6.5), 0.0])
		else:
			_outdoor_piece("shrub", Vector3(cxs - (0.5 if cxs < gx else -0.5), 0.04, dk.position.y + 0.9), 0.0, [1.2, 0.0])
	_outdoor_piece("towel_stand", Vector3(gx + 2.2, 0.04, dk.position.y + 0.45), 0.0, [1.0, 0.45])
	var sign := Node3D.new()
	sign.position = Vector3(gx - 2.4, -0.98, dk.position.y + 0.105)
	add_child(sign)
	_f.call("wall_sign", sign, 1.0, "POOL RULES\nNO LIFEGUARD ON DUTY\nNO DIVING", Color(0.7, 0.1, 0.1))


## A piece of furniture outdoors (not in any room): built where it's put.
func _outdoor_piece(fn: String, at: Vector3, rot: float, args: Array) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.rotation_degrees.y = rot
	add_child(n)
	var a: Array = [n]
	a.append_array(args)
	_f.callv(fn, a)
	return n


# ================================================================== grounds and lot

func _ground() -> void:
	floor_y = 0.0
	var site := _bounds.merge(Rect2(_bounds.position.x, Z1, _bounds.size.x, 50.0)).grow(30.0)
	if outdoor_pool:
		site = site.merge(deck_rect.grow(30.0))
	var parts: Array = [site]
	for hole: Rect2 in ([pool_rect] if indoor_pool else []) + ([out_pool] if outdoor_pool else []):
		var next: Array = []
		for q: Rect2 in parts:
			next.append_array(_minus(q, hole))
		parts = next
	for q: Rect2 in parts:
		box(Vector3(q.size.x, 2.0, q.size.y), Vector3(q.get_center().x, -1.0, q.get_center().y), _m.lawn, "concrete")


func _lot() -> void:
	floor_y = 0.0
	var bx0 := _bounds.position.x
	var bx1 := _bounds.end.x
	# The walk along the front, the drive under the porte-cochere, an island, then the lot.
	var walk_d := 3.0
	box(Vector3(bx1 - bx0 + 4.0, 0.02, walk_d), Vector3((bx0 + bx1) / 2.0, 0.01, Z1 + walk_d / 2.0), _m.concrete, "concrete", 0.0, false)
	var drive_z := Z1 + walk_d
	var drive_d := 7.0
	box(Vector3(bx1 - bx0 + 8.0, 0.02, drive_d), Vector3((bx0 + bx1) / 2.0, 0.005, drive_z + drive_d / 2.0), _m.asphalt, "concrete", 0.0, false)
	box(Vector3(bx1 - bx0 + 4.0, 0.12, 0.2), Vector3((bx0 + bx1) / 2.0, 0.06, drive_z), flat("curb", Color(0.62, 0.62, 0.6)), "concrete", 0.0, false)
	lot_z = drive_z + drive_d + 1.5
	var depth := 26.0
	lot_rect = Rect2(bx0 - 2.0, lot_z, bx1 - bx0 + 4.0, depth)
	box(Vector3(lot_rect.size.x, 0.02, depth), Vector3(lot_rect.get_center().x, 0.0, lot_rect.get_center().y), _m.asphalt, "concrete", 0.0, false)
	box(Vector3(lot_rect.size.x, 0.12, 0.2), Vector3(lot_rect.get_center().x, 0.06, lot_z), flat("curb", Color(0.62, 0.62, 0.6)), "concrete", 0.0, false)
	var white := flat("stripe", Color(0.92, 0.92, 0.88))
	var blue := flat("ada_blue", Color(0.15, 0.3, 0.7), 0.6)
	var rows := [[lot_z + 0.5, 1.0], [lot_z + 12.0, -1.0], [lot_z + 17.5, 1.0]]
	var sw := 2.75
	var n := int((lot_rect.size.x - 6.0) / sw)
	var x0 := lot_rect.get_center().x - n * sw / 2.0
	for ri in rows.size():
		var row: Array = rows[ri]
		var z0: float = row[0]
		for i in n + 1:
			box(Vector3(0.1, 0.005, 5.3), Vector3(x0 + i * sw, 0.013, z0 + 2.65), white, "concrete", 0.0, false)
		for i in n:
			var cx := x0 + (i + 0.5) * sw
			if ri == 0 and absf(cx - entry.x) < 7.5:
				# Nobody parks under the porte-cochere's piers; the stall either side is the blue one.
				if absf(cx - entry.x) > 5.5:
					box(Vector3(sw - 0.2, 0.004, 5.2), Vector3(cx, 0.012, z0 + 2.65), blue, "concrete", 0.0, false)
				continue
			if _rng.randf() < 0.55:
				var car := Node3D.new()
				car.position = Vector3(cx + _rng.randf_range(-0.15, 0.15), 0.0, z0 + 2.65)
				car.rotation_degrees.y = (0.0 if row[1] > 0.0 else 180.0) + _rng.randf_range(-3.0, 3.0)
				add_child(car)
				_f.car(car, 0.0, 0.0)
	var pole := flat("pole", Color(0.35, 0.36, 0.37), 0.5, 0.5)
	var x := x0 + 8.0
	while x < x0 + n * sw - 4.0:
		cylinder(0.12, 9.0, Vector3(x, 4.5, lot_z + 17.5), pole, "steel")
		box(Vector3(0.9, 0.2, 0.5), Vector3(x, 9.0, lot_z + 17.5), pole, "steel", 0.0, false)
		x += 18.0
	# The monument sign at one end of the island, three flags at the other side of the doors.
	var ms := 1.0 if _rng.randf() < 0.5 else -1.0
	var mx: float = clampf(entry.x + ms * 13.0, lot_rect.position.x + 3.0, lot_rect.end.x - 3.0)
	var mz := lot_z - 0.85
	box(Vector3(4.2, 1.5, 0.5), Vector3(mx, 0.75, mz), _m.brick if style != "resort" else _m.stucco, "brick")
	box(Vector3(4.4, 0.1, 0.6), Vector3(mx, 1.55, mz), _m.trim, "concrete", 0.0, false)
	box(Vector3(3.8, 0.8, 0.52), Vector3(mx, 0.85, mz), _m.ext_accent if style != "classic" else flat("sign_green", Color(0.1, 0.22, 0.16), 0.6), "concrete", 0.0, false)
	for side: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = hotel_name
		l.font_size = 48
		l.pixel_size = minf(0.0045, 3.8 / (hotel_name.length() * 26.0))
		l.outline_size = 0
		l.modulate = Color(0.96, 0.95, 0.9)
		l.position = Vector3(mx, 0.85, mz + side * 0.265)
		l.rotation_degrees.y = 0.0 if side > 0.0 else 180.0
		add_child(l)
	var fm := BoxMesh.new()
	fm.size = Vector3(1.6, 1.0, 0.01)
	var flag_cols: Array = [null, Color(0.12, 0.2, 0.5), Color(0.85, 0.85, 0.82)]
	for i in 3:
		var fx: float = clampf(entry.x - ms * (10.0 + i * 1.8), lot_rect.position.x + 2.0, lot_rect.end.x - 2.0)
		cylinder(0.06, 9.0, Vector3(fx, 4.5, mz), flat("flagpole", Color(0.85, 0.86, 0.88), 0.3, 0.7), "steel")
		var flag := MeshInstance3D.new()
		flag.mesh = fm
		flag.material_override = _m.flag if flag_cols[i] == null else flat("flag_%d" % i, flag_cols[i], 0.8)
		flag.position = Vector3(fx + 0.85, 8.4, mz)
		add_child(flag)
	# Planting along the front: shrubs under the windows, palms by the doors at a resort.
	var green := RandomNumberGenerator.new()
	green.seed = hash([layout_seed, "hotel planting"])
	var sx := bx0 + 1.2
	while sx < bx1 - 1.0:
		if absf(sx - entry.x) > 7.0:
			_outdoor_piece("shrub", Vector3(sx, 0.02, Z1 + EXT_T / 2.0 + 0.55), 0.0, [green.randf_range(0.7, 1.1), 0.0])
		sx += green.randf_range(1.6, 3.2)
	if style == "resort":
		for s2: float in [-1.0, 1.0]:
			for k in 2:
				var px: float = entry.x + s2 * (8.0 + k * 6.5)
				if px > bx0 + 1.0 and px < bx1 - 1.0:
					_outdoor_piece("palm_tree", Vector3(px, 0.0, lot_z - 0.8), green.randf() * 360.0, [green.randf_range(5.5, 7.5), 0.0])


func spawn_candidates() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var x := lot_rect.position.x + 1.5
	while x < lot_rect.end.x - 1.0:
		for dz in [6.5, 9.0, 23.0, 25.0]:
			out.append(Vector3(x, 0.0, lot_z + dz))
		x += 2.0
	return out


# ================================================================== materials

func _stucco_mat(name: String, c: Color) -> Material:
	return textured("hotel_%s_%s" % [name, c.to_html()], img_noise(c, 0.035, 64, 23), 1.2, 0.9)


func _materials() -> void:
	super()
	var wood_doors: Array = [Color(0.4, 0.27, 0.17), Color(0.3, 0.2, 0.14), Color(0.5, 0.36, 0.22), Color(0.82, 0.8, 0.74)]
	_m.door_color = wood_doors[_rng.randi() % wood_doors.size()]
	_m.trim = flat("hotel_trim", Color(0.88, 0.87, 0.83), 0.6)
	# Outside.
	var accents: Array = [Color(0.16, 0.24, 0.42), Color(0.55, 0.2, 0.16), Color(0.12, 0.38, 0.4), Color(0.3, 0.32, 0.35), Color(0.24, 0.4, 0.26), Color(0.5, 0.3, 0.12)]
	var ac: Color = accents[_rng.randi() % accents.size()]
	match style:
		"classic":
			_m.brick = textures.pick_named("exterior/brick", ["red", "brown", "tan", "buff", "flemish"], [_m.brick], _rng)
			_m.stucco = _stucco_mat("stucco", Color(0.86, 0.84, 0.78))
			_m.stucco2 = _m.stucco
			_m.ext_accent = _m.brick
		"resort":
			var pastel: Array = [[Color(0.96, 0.86, 0.72), Color(0.9, 0.55, 0.42)], [Color(0.93, 0.9, 0.8), Color(0.2, 0.6, 0.6)], [Color(0.97, 0.88, 0.8), Color(0.88, 0.45, 0.5)],
				[Color(0.88, 0.93, 0.9), Color(0.25, 0.5, 0.7)], [Color(0.98, 0.92, 0.75), Color(0.85, 0.6, 0.2)]]
			var pc: Array = pastel[_rng.randi() % pastel.size()]
			_m.stucco = _stucco_mat("stucco", pc[0])
			_m.stucco2 = _m.stucco
			ac = pc[1]
			_m.ext_accent = _stucco_mat("accent", ac)
		_:
			var lights: Array = [[Color(0.9, 0.88, 0.82), Color(0.78, 0.76, 0.7)], [Color(0.86, 0.86, 0.85), Color(0.68, 0.69, 0.7)], [Color(0.92, 0.9, 0.86), Color(0.76, 0.7, 0.6)]]
			var lc: Array = lights[_rng.randi() % lights.size()]
			_m.stucco = _stucco_mat("stucco", lc[0])
			_m.stucco2 = _stucco_mat("stucco", lc[1])
			_m.ext_accent = _stucco_mat("accent", ac)
	# The furniture's colours follow the hotel's.
	_f.set("accent", flat("hotel_accent_%s" % ac.to_html(), ac.lerp(Color(0.2, 0.2, 0.22), 0.15), 0.9))
	_f.set("accent2", flat("hotel_accent2_%s" % ac.to_html(), ac.lerp(Color(0.86, 0.8, 0.68), 0.75), 0.9))
	# Inside: one wallcovering for the rooms (a second on alternate floors), another for
	# the halls, a feature wall in the lobby, white paint back of house.
	var room_walls: Array = []
	var hall_walls: Array = []
	for f: String in textures.files("walls"):
		var nm := f.get_file()
		if nm.contains("paint_") or nm.contains("wallpaper_mini") or nm.contains("grasscloth") or nm.contains("hosp_wallcover"):
			room_walls.append(f)
		if nm.contains("wallpaper_damask") or nm.contains("stripe") or nm.contains("grasscloth") or nm.contains("hosp_wallcover"):
			hall_walls.append(f)
	var plain: Array = []
	for c: Color in [Color(0.9, 0.87, 0.8), Color(0.86, 0.86, 0.82), Color(0.9, 0.84, 0.76), Color(0.82, 0.86, 0.86)]:
		plain.append(flat("hotel_paint_%s" % c.to_html(), c, 0.9))
	_paints = plain
	_m.guest_wall = textures.material_for(room_walls[_rng.randi() % room_walls.size()], "walls") if not room_walls.is_empty() else plain[0]
	_m.guest_wall2 = textures.material_for(room_walls[_rng.randi() % room_walls.size()], "walls") if not room_walls.is_empty() else plain[1]
	_m.suite_wall = textures.material_for(hall_walls[_rng.randi() % hall_walls.size()], "walls") if not hall_walls.is_empty() else plain[2]
	_m.hall_paint = textures.material_for(hall_walls[_rng.randi() % hall_walls.size()], "walls") if not hall_walls.is_empty() else plain[3]
	_m.white_wall = flat("hotel_white", Color(0.92, 0.92, 0.9), 0.85)
	_m.lobby_wall = textures.pick_named("walls", ["hosp_feature", "paneling_walnut", "paneling_oak"] if style != "resort" else ["hosp_feature_stone", "hosp_feature_panel"], [plain[0]], _rng)
	# Painted drywall ceilings in the rooms and halls; lay-in tile back of house.
	_m.gyp = textured("hotel_gyp", img_noise(Color(0.93, 0.93, 0.91), 0.025, 32, 31), 0.6, 0.95)
	_m.act = textures.pick_named("ceilings", ["act_"], [_m.act], _rng)
	_m.wall_tile = textures.pick_named("walls/tile", ["glazed_4in_white", "glazed_4in_buff", "glazed_4in_sky", "glazed_4in_mint", "subway_3x6_white", "square_6in_grey", "hosp_ceramic_white", "hosp_ceramic_seafoam"], [_m.wall_tile], _rng)
	# Floors: a patterned carpet down the halls, a plain one in the rooms, stone in the lobby.
	_m.hall_carpet = textures.pick_named("floors/carpet", ["trellis", "fleur", "ogee", "pindot"], [_m.carpet], _rng)
	_m.guest_carpet = textures.pick_named("floors/carpet", ["plush", "berber", "loop", "bank_carpet_navy", "bank_carpet_burgundy", "bank_carpet_charcoal"], [_m.carpet], _rng)
	_m.lobby_floor = textures.pick_named("floors/marble", ["marble"], [_m.hall_floor], _rng) if _rng.randf() < 0.5 \
		else textures.pick_named("floors/tile", ["porcelain"], [_m.tile], _rng)
	_m.cafe_floor = textures.pick_named("floors/wood", ["lvp"], [_m.vct], _rng) if _rng.randf() < 0.6 else _m.tile
	_m.restroom_floor = textures.pick_named("floors/tile", ["hex_2in", "ceramic_2in_beige", "ceramic_3in_grey", "penny_round", "ceramic_white", "travertine"], [_m.tile], _rng)
	_m.lamp_lit = mat("hotel_lamp_lit", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.95, 0.82)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.9, 0.7)
		m.emission_energy_multiplier = 1.2
		return m)
	_m.lamp_off = flat("hotel_lamp_off", Color(0.8, 0.77, 0.68), 0.8)
	_can_mesh = CylinderMesh.new()
	_can_mesh.top_radius = 0.1
	_can_mesh.bottom_radius = 0.1
	_can_mesh.height = 0.02
	_can_mesh.radial_segments = 10
	_dome_mesh = CylinderMesh.new()
	_dome_mesh.top_radius = 0.17
	_dome_mesh.bottom_radius = 0.13
	_dome_mesh.height = 0.07
	_dome_mesh.radial_segments = 12
	_bar_mesh = BoxMesh.new()
	_bar_mesh.size = Vector3(0.08, 0.09, 0.6)
	_shade_mesh = CylinderMesh.new()
	_shade_mesh.top_radius = 0.11
	_shade_mesh.bottom_radius = 0.17
	_shade_mesh.height = 0.2
	_shade_mesh.radial_segments = 10


# ================================================================== furniture

func _furnish_room(r: Dictionary) -> void:
	match r.kind:
		"corridor": _hotel_corridor(r)
		"lobby": _hotel_lobby(r)
		"guest_room": _guest_room(r)
		"guest_entry": _guest_entry(r)
		"guest_bath": _guest_bath(r)
		"breakfast": _breakfast(r)
		"pantry": _pantry(r)
		"office": _front_office(r)
		"meeting": _meeting(r)
		"business": _business(r)
		"market": _market(r)
		"fitness": _fitness(r)
		"natatorium": _pool_room(r)
		"restroom": _restroom(r)
		"laundry": _laundry(r)
		"mechanical": _mechanical(r)
		"break_room": _break_room(r)
		"storage": _hotel_storage(r)
		"vending": _vending(r)
		"housekeeping": _housekeeping(r)


func _door_side(r: Dictionary) -> String:
	if r.has("door_side"):
		return r.door_side
	for side: String in ["zmin", "zmax", "xmin", "xmax"]:
		if r.openings.any(func(o): return o.side == side and o.kind != "window"):
			return side
	return "zmin"


## A rect in a guest room's own frame: u from the hall side toward the window, v from the
## head wall (the bathroom's side) across the bay.
func _uv(r: Dictionary, u0: float, u1: float, v0: float, v1: float) -> Rect2:
	var i := _inner(r)
	var c: String = r.door_side
	var h: String = r.head_side
	var a0: float          # along the hall's normal
	var a1: float
	var b0: float
	var b1: float
	if c in ["zmin", "xmin"]:
		var o: float = i.position.y if c == "zmin" else i.position.x
		a0 = o + u0
		a1 = o + u1
	else:
		var o: float = i.end.y if c == "zmax" else i.end.x
		a0 = o - u1
		a1 = o - u0
	if h in ["xmin", "zmin"]:
		var o: float = i.position.x if h == "xmin" else i.position.y
		b0 = o + v0
		b1 = o + v1
	else:
		var o: float = i.end.x if h == "xmax" else i.end.y
		b0 = o - v1
		b1 = o - v0
	if c in ["zmin", "zmax"]:
		return Rect2(b0, a0, b1 - b0, a1 - a0)
	return Rect2(a0, b0, a1 - a0, b1 - b0)


## How deep (hall to window) and how wide a guest room's inside is.
func _uv_size(r: Dictionary) -> Vector2:
	var i := _inner(r)
	return Vector2(i.size.y, i.size.x) if r.door_side in ["zmin", "zmax"] else Vector2(i.size.x, i.size.y)


## A piece in a guest room at a _uv rect, its back to wall `side`.
func _put(r: Dictionary, fn: String, rc: Rect2, side: String, args: Array = []) -> Dictionary:
	var along_x := side in ["zmin", "zmax"]
	var w: float = rc.size.x if along_x else rc.size.y
	var d: float = rc.size.y if along_x else rc.size.x
	return _place(r, fn, w, d, {at = rc, rot = ROT[side], side = side, tries = 1, args = args})


## Hung on a wall whatever stands under it (a picture over a headboard).
func _hang_over(r: Dictionary, side: String, fn: String, w: float, t: float, args: Array = []) -> void:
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
	_keep_piece(r, n, fn)


## World x/z of a point along a _uv rect's wall, for hanging things.
func _wall_t(rc: Rect2, side: String) -> float:
	return rc.get_center().x if side in ["zmin", "zmax"] else rc.get_center().y


func _guest_room(r: Dictionary) -> void:
	var c: String = r.door_side
	var h: String = r.head_side
	var tvw := _opposite(h)
	var win := _opposite(c)
	var sz := _uv_size(r)
	var D := sz.x
	var W := sz.y
	var bed_l := 2.08
	var u := 1.06                  # clear of the way in from the entry
	var lamp_at := Vector2.ZERO
	match r.variant:
		"queens":
			_put(r, "hotel_bed", _uv(r, u, u + 1.52, 0.0, bed_l), h)
			var ns := _uv(r, u + 1.57, u + 2.12, 0.0, 0.5)
			_put(r, "hotel_nightstand", ns, h)
			lamp_at = ns.get_center()
			_put(r, "hotel_bed", _uv(r, u + 2.17, u + 3.69, 0.0, bed_l), h)
			_put(r, "luggage_rack", _uv(r, 0.1, 0.75, 0.0, 0.45), h)
		_:
			var ns0 := _uv(r, 0.42, 0.97, 0.0, 0.5)
			_put(r, "hotel_nightstand", ns0, h)
			_put(r, "hotel_bed", _uv(r, u, u + 1.93, 0.0, bed_l), h)
			var ns := _uv(r, u + 1.98, u + 2.53, 0.0, 0.5)
			_put(r, "hotel_nightstand", ns, h)
			lamp_at = ns.get_center()
			if D - (u + 2.6) > 1.5:
				_put(r, "armchair", _uv(r, u + 2.75, u + 3.55, 0.0, 0.8), h)
	# The bedside lamp: brass base, the shade a light you can shoot out.
	cylinder(0.045, 0.32, Vector3(lamp_at.x, 0.76, lamp_at.y), flat("brass", Color(0.78, 0.62, 0.25), 0.35, 0.8), "sheet_metal", false)
	_fixture(_shade_mesh, Vector3(0.34, 0.22, 0.34), Vector3(lamp_at.x, r.floor * SH + 1.02, lamp_at.y), _bays[r.bay].light)
	# Across from the beds: the dresser and TV, then the desk. In a suite they're across the
	# sitting area instead, with a sofa, a table and the wet bar.
	if r.variant == "suite":
		_put(r, "sofa", _uv(r, 1.2, 3.2, W - 0.9, W), tvw)
		_put(r, "coffee_table", _uv(r, 1.65, 2.75, W - 1.95, W - 1.4), tvw)
		if D > 4.6:
			_put(r, "hotel_desk", _uv(r, 3.4, 4.5, W - 0.8, W), tvw)
		var mid := W / 2.0
		_put(r, "hotel_dresser", _uv(r, D - 0.5, D, mid - 0.9, mid + 0.9), win)
		_put(r, "wet_bar", _uv(r, 0.02, 0.62, 0.1, 1.5), c)
		_place(r, "armchair", 0.8, 0.8, {sides = [win], tries = 12})
	else:
		_put(r, "hotel_dresser", _uv(r, 1.15, 2.95, W - 0.5, W), tvw)
		if D > 4.3:
			_put(r, "hotel_desk", _uv(r, 3.05, 4.15, W - 0.8, W), tvw)
		if D > 5.2:
			_put(r, "refreshment_center", _uv(r, 4.25, 4.85, W - 0.55, W), tvw)
	# Under the window: the air conditioner; drapes either side of it; a chair in the corner.
	for o: Dictionary in r.openings:
		if o.kind != "window" or o.side != win:
			continue
		var rc := _against(r, win, o.c - 0.53, o.c + 0.53, 0.24)
		_place(r, "ptac", 1.06, 0.24, {at = rc, rot = ROT[win], side = win, tries = 1})
		_hang_over(r, win, "drapes", o.w, o.c)
	if r.variant == "queens" and D > 5.72:
		_put(r, "armchair", _uv(r, D - 0.85, D - 0.05, W - 0.85, W - 0.05), tvw)
	_place(r, "wastebasket", 0.3, 0.3, {sides = [tvw, win], corner = true, tries = 6})
	# A picture over the beds.
	var art := _uv(r, u + 0.2, u + 3.4, 0.0, 0.1)
	_hang_over(r, h, "wall_art", 1.1, _wall_t(art, h))


func _guest_entry(r: Dictionary) -> void:
	var sz := _uv_size(r)
	var W := sz.y
	var tvw := _opposite(r.head_side)
	var long: float = 1.6 if r.suite else 1.25
	_put(r, "hotel_closet", _uv(r, 0.03, 0.03 + long, W - 0.6, W), tvw)
	if r.suite:
		_put(r, "refreshment_center", _uv(r, 0.1, 0.7, W - 2.6, W - 2.05), r.door_side)


func _guest_bath(r: Dictionary) -> void:
	var sz := _uv_size(r)
	var D := sz.x
	var W := sz.y
	var h: String = r.head_side
	var vw := 0.9 if W < 2.0 else 1.25
	var van := _uv(r, 0.05, 0.05 + vw, 0.0, 0.5)
	_put(r, "hotel_vanity", van, h)
	_put(r, "hotel_toilet", _uv(r, D - 0.76 - 0.06 - 0.46, D - 0.76 - 0.06, 0.0, 0.66), h)
	_place(r, "hotel_tub", W, 0.76, {at = _uv(r, D - 0.76, D, 0.0, W), rot = ROT[_opposite(r.door_side)], side = _opposite(r.door_side), tries = 1})
	if W >= 2.0:
		# A suite's bigger bathroom: towels on the wall by the door.
		var t := _uv(r, 0.3, 1.0, W - 0.1, W)
		_hang_over(r, _opposite(h), "towel_shelf", 0.6, _wall_t(t, h))


func _hotel_corridor(r: Dictionary) -> void:
	# A wing's hall runs along z; the block's along x.
	var along_z: bool = (r.z1 - r.z0) > (r.x1 - r.x0)
	var sides: Array = ["xmin", "xmax"] if along_z else ["zmin", "zmax"]
	var ends: Array = ["zmin", "zmax"] if along_z else ["xmin", "xmax"]
	var lo: float = r.z0 if along_z else r.x0
	var hi: float = r.z1 if along_z else r.x1
	# Room numbers by the doors.
	for e: Dictionary in plan:
		if e.kind != "guest_entry" or e.hall != r:
			continue
		var side := _opposite(e.door_side)
		var mid: float = (e.z0 + e.z1) / 2.0 if along_z else (e.x0 + e.x1) / 2.0
		for o: Dictionary in e.openings:
			if o.kind == "door" and o.side == e.door_side:
				var num: String = String(e.bay).split(" ")[1]
				var away := 0.72 if o.c < mid else -0.72
				_hang_on(r, side, "room_number", 0.2, o.c + away, [num], true)
	# The elevators' doors in the wall of their shafts.
	if not r.has("wing"):
		for q: Dictionary in plan:
			if q.kind == "elevator" and q.floor == r.floor:
				var c: float = (q.x0 + q.x1) / 2.0
				for s: float in [-0.8, 0.8]:
					_hang_on(r, "zmin", "elevator_doors", 1.1, c + s, [], true)
	for o: Dictionary in r.openings:
		if (o.kind == "open" and o.w < 2.5) or (o.kind == "door" and o.has("sill")):      # stairs, a wing's hall, doors outside
			_hang_on(r, o.side, "exit_sign", 0.4, o.c, [], true)
	var x: float = lo + _rng.randf_range(3.0, 7.0)
	while x < hi - 2.0:
		var side: String = sides[0] if _rng.randf() < 0.5 else sides[1]
		if not _hang_on(r, side, "fire_extinguisher", 0.35, x):
			_hang_on(r, _opposite(side), "wall_art", 0.9, x)
		x += _rng.randf_range(9.0, 14.0)
	for _t in 3:
		_hang_on(r, sides[0] if _rng.randf() < 0.5 else sides[1], "wall_art", 0.9, _rng.randf_range(lo + 2.0, hi - 2.0))
	# Housekeeping's cart outside a room it's doing; a bell cart left by a door.
	if r.floor > 0 or _rng.randf() < 0.4:
		for i in _rng.randi_range(0, 2):
			_place(r, "housekeeping_cart", 1.3, 0.5, {sides = sides, tries = 12})
	if _rng.randf() < 0.45:
		_place(r, "bell_cart", 1.15, 0.6, {sides = sides, tries = 12})
	if _rng.randf() < 0.5:
		_place(r, "plant", 0.45, 0.45, {sides = ends, corner = true, tries = 6})


func _hotel_lobby(r: Dictionary) -> void:
	var inner := _inner(r)
	# The desk stands off the office's wall (else the west one), facing the room.
	var desk_side := "xmin"
	for q: Dictionary in plan:
		if q.kind == "office":
			var s := _edge(r, q)
			if not s.is_empty():
				desk_side = s.side_a
	var dw := clampf(inner.size.y - 4.2, 2.4, 5.0)
	var dz := inner.get_center().y + 0.9
	var drc := Rect2(inner.position.x + 1.25, dz - dw / 2.0, 0.85, dw) if desk_side == "xmin" else Rect2(inner.end.x - 2.1, dz - dw / 2.0, 0.85, dw)
	_place(r, "front_desk", dw, 0.85, {at = drc, rot = ROT[desk_side], side = desk_side, tries = 1})
	_hang_on(r, desk_side, "key_rack", minf(2.4, dw - 0.6), dz + 0.6)
	_hang_on(r, desk_side, "clock", 0.4, dz - dw / 2.0 + 0.2)
	# The seats on the other side: sofas round a table on a rug.
	var far := _opposite(desk_side)
	var sofa := _place(r, "sofa", 2.0, 0.9, {sides = [far]})
	if not sofa.is_empty():
		_decor(r, "rug", (sofa.rect as Rect2).grow(1.3), 0.0)
		_place(r, "coffee_table", 1.1, 0.55, {at = _front_of(sofa, 0.55, 1.1, 0.55), rot = sofa.rot, tries = 1})
	for i in 2:
		_place(r, "armchair", 0.8, 0.8, {sides = [far, "zmax"]})
	_place(r, "lobby_seats", 1.6, 0.8, {sides = [far, "zmax"]})
	if inner.size.x > 11.5:
		_place(r, "flower_table", 1.1, 1.1, {center = true})
	for i in _rng.randi_range(1, 2):
		_place(r, "bell_cart", 1.15, 0.6, {sides = ["zmax"]})
	_place(r, "brochure_rack", 0.6, 0.3, {sides = [far, "zmax"]})
	_place(r, "plant", 0.6, 0.6, {corner = true})
	_place(r, "plant", 0.6, 0.6, {corner = true})
	if _rng.randf() < 0.45:
		_place(r, "atm", 0.6, 0.6, {sides = [far], tall = true})
	var sp := _side_span(r, far)
	_hang_on(r, far, "wall_art", 1.2, sp.x + (sp.y - sp.x) * 0.35)
	_hang_on(r, far, "wall_art", 1.2, sp.x + (sp.y - sp.x) * 0.7)
	_hang_on(r, "zmax", "security_camera", 0.3, inner.position.x + 0.5)


func _breakfast(r: Dictionary) -> void:
	# The buffet along the pantry's wall, tables over the rest.
	var side := ""
	for q: Dictionary in plan:
		if q.kind == "pantry":
			var s := _edge(r, q)
			if not s.is_empty():
				side = s.side_a
	if side == "":
		side = _board_side(r, ["xmin", "xmax"])
	var sp := _side_span(r, side)
	var runs := _runs(r, side, 0.4)
	var done := false
	for run: Vector2 in runs:
		# (As long as fits, clear of the doors' swings: shorter, then further along, till it does.)
		var bw := minf(run.y - run.x - 0.2, 4.6)
		while bw >= 2.2 and not done:
			var a := run.x + 0.1
			while a + bw <= run.y - 0.1 + 0.001 and not done:
				done = not _place(r, "breakfast_buffet", bw, 0.65, {at = _against(r, side, a, a + bw, 0.65), rot = ROT[side], side = side, tries = 1}).is_empty()
				a += 0.4
			bw -= 0.6
		if done:
			break
	_grid_of(r, side, "cafe_table", 1.75, 1.75, 2.25, 2.25, 2.4, 0.5, 0.5)
	_place(r, "coffee_bar", 1.4, 0.6, {sides = [_opposite(side), "zmin"]})
	_place(r, "trash_can", 0.6, 0.6, {corner = true})
	_place(r, "plant", 0.5, 0.5, {corner = true})
	_hang_on(r, _opposite(side), "wall_tv", 1.2, (sp.x + sp.y) / 2.0)
	_hang_on(r, "zmin", "wall_art", 1.0, (r.x0 + r.x1) / 2.0 + 2.0)


func _pantry(r: Dictionary) -> void:
	_place(r, "counter", 2.2, 0.65, {args = [true, true]})
	_place(r, "fridge", 0.8, 0.75, {tall = true})
	_place(r, "fridge", 0.8, 0.75, {tall = true})
	_place(r, "steel_counter", 1.8, 0.75)
	_place(r, "dish_machine", 1.6, 0.75)
	_place(r, "shelving", 1.2, 0.45, {tall = true})
	_place(r, "trash_can", 0.6, 0.6, {corner = true})
	_place(r, "boxes", 0.6, 0.5)


func _front_office(r: Dictionary) -> void:
	_place(r, "desk", 1.5, 1.3)
	_place(r, "desk", 1.5, 1.3)
	_place(r, "office_safe", 0.6, 0.6, {corner = true})
	_place(r, "filing_cabinet", 0.5, 0.65, {tall = true})
	_place(r, "filing_cabinet", 0.5, 0.65, {tall = true})
	_place(r, "copier", 0.9, 0.65)
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})
	var board := _board_side(r, ["xmin", "xmax"])
	_hang_on(r, board, "bulletin_board", 1.2, _across_mid(r, board))
	_hang_on(r, _opposite(board), "clock", 0.4, _across_mid(r, board))


func _meeting(r: Dictionary) -> void:
	var inner := _inner(r)
	var board := _board_side(r, ["xmin", "xmax"])
	if inner.size.x < 8.2:
		_place(r, "board_table", minf(inner.size.x - 2.2, 4.6), 2.6, {center = true, rot = 0.0})
	else:
		_grid_of(r, board, "round_table", 1.9, 1.9, 2.8, 2.8, 2.8, 1.0, 1.0)
	_place(r, "podium", 0.6, 0.5, {sides = [board]})
	_hang_on(r, board, "projector_screen", 2.0, _across_mid(r, board))
	_place(r, "folding_table", 1.8, 0.75, {sides = [_opposite(board)]})
	_place(r, "coffee_bar", 1.4, 0.6, {sides = [_opposite(board), "zmin"]})
	_place(r, "plant", 0.5, 0.5, {corner = true})
	_place(r, "trash_can", 0.6, 0.6, {corner = true})


func _business(r: Dictionary) -> void:
	for i in 3:
		_place(r, "computer_desk", 1.2, 1.25, {sides = ["xmin", "xmax"]})
	_place(r, "copier", 0.9, 0.65)
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})
	_place(r, "plant", 0.5, 0.5, {corner = true})
	_hang_on(r, "zmax", "wall_art", 0.9, (r.x0 + r.x1) / 2.0)


func _market(r: Dictionary) -> void:
	var door := _door_side(r)
	_place(r, "reception_counter", 1.6, 0.9, {sides = [door]})
	for i in 3:
		_place(r, "gift_rack", 1.6, 0.5, {sides = ["xmin", "xmax", _opposite(door)]})
	_place(r, "milk_cooler", 1.2, 0.7, {sides = ["xmin", "xmax", _opposite(door)]})
	_place(r, "vending_machine", 0.95, 0.85, {tall = true})


func _fitness(r: Dictionary) -> void:
	var door := _door_side(r)
	var back := _opposite(door)
	# Treadmills in a row facing the windows, the rest round the walls, a mirror down one side.
	var sp := _side_span(r, back)
	var n := clampi(int((sp.y - sp.x - 1.0) / 1.3), 1, 4)
	var a0 := (sp.x + sp.y) / 2.0 - n * 1.3 / 2.0
	for i in n:
		var c := a0 + (i + 0.5) * 1.3
		var fn: String = "treadmill" if i % 3 != 2 else "elliptical"
		var rc := _against(r, back, c - 0.45, c + 0.45, 2.7)
		# (Standing off the wall so its front end points at the window.)
		match back:
			"zmin": rc = Rect2(c - 0.45, rc.position.y + 0.7, 0.9, 1.9)
			"zmax": rc = Rect2(c - 0.45, rc.position.y + 0.1, 0.9, 1.9)
		_place(r, fn, 0.9, 1.9, {at = rc, rot = ROT[back], tries = 1})
	_place(r, "exercise_bike", 0.5, 1.1)
	_place(r, "dumbbell_rack_small", 1.6, 0.5, {sides = ["xmin", "xmax"]})
	_place(r, "gym_bench", 0.35, 1.2)
	_place(r, "gym_mats", 1.8, 1.2)
	_place(r, "water_cooler", 0.35, 0.35, {corner = true})
	_place(r, "towel_stand", 1.0, 0.45, {sides = [door], tall = true})
	var side := _board_side(r, ["xmin", "xmax"])
	var ss := _side_span(r, side)
	_hang_on(r, side, "gym_mirror", minf(3.0, ss.y - ss.x - 2.0), (ss.x + ss.y) / 2.0)
	_hang_on(r, _opposite(side), "wall_tv", 1.2, (ss.x + ss.y) / 2.0)


func _pool_room(r: Dictionary) -> void:
	var p := pool_rect
	var inner := _inner(r)
	# Loungers along the window wall, a table or two at the ends, towels by the door.
	var x := p.position.x + 0.2
	while x < p.end.x - 2.0:
		if _rng.randf() < 0.75:
			_place(r, "pool_lounger", 0.65, 1.9, {at = Rect2(x, inner.position.y + 0.1, 1.9, 0.65), rot = 90.0, tries = 1})
		x += 2.4
	# (One end only, so the way round the pool stays open.)
	var door_x := inner.get_center().x
	for o: Dictionary in r.openings:
		if o.kind == "door":
			door_x = o.c
	var ex: float = inner.position.x + 0.05 if door_x > inner.get_center().x else inner.end.x - 1.25
	_place(r, "round_table", 1.2, 1.2, {at = Rect2(ex, inner.get_center().y - 0.6, 1.2, 1.2), rot = 0.0, tries = 1})
	_place(r, "towel_stand", 1.0, 0.45, {sides = ["zmax"], tall = true})
	_place(r, "plant", 0.6, 0.6, {corner = true})
	_place(r, "plant", 0.6, 0.6, {corner = true})
	for side: String in ["xmin", "xmax"]:
		var sp := _side_span(r, side)
		_hang_on(r, side, "life_ring", 0.65, (sp.x + sp.y) / 2.0, [], true)
	_hang_on(r, "zmax", "wall_sign", 1.0, inner.position.x + 1.4, ["POOL RULES\nNO LIFEGUARD ON DUTY\nNO DIVING", Color(0.7, 0.1, 0.1)])
	_hang_on(r, "zmax", "clock", 0.4, inner.end.x - 1.2)


func _laundry(r: Dictionary) -> void:
	var side := _board_side(r, ["xmin", "xmax"])
	var sp := _side_span(r, side)
	var n := clampi(int((sp.y - sp.x - 1.2) / 1.15), 2, 6)
	var a := sp.x + 0.5
	for i in n:
		var fn := "big_washer" if i < (n + 1) / 2 else "big_dryer"
		_place(r, fn, 1.0, 1.0, {at = _against(r, side, a, a + 1.0, 1.0), rot = ROT[side], side = side, tries = 1})
		a += 1.15
	_place(r, "folding_counter", 2.0, 0.8, {center = true})
	for i in _rng.randi_range(2, 3):
		_place(r, "laundry_bin", 1.0, 0.65)
	_place(r, "linen_shelves", 1.5, 0.5, {sides = [_opposite(side)], tall = true})
	_place(r, "linen_shelves", 1.5, 0.5, {sides = [_opposite(side)], tall = true})
	_place(r, "utility_sink", 0.6, 0.55)
	_place(r, "boxes", 0.6, 0.5)


func _mechanical(r: Dictionary) -> void:
	_place(r, "water_heater", 0.6, 0.6, {corner = true})
	_place(r, "water_heater", 0.6, 0.6)
	_place(r, "server_rack", 0.7, 0.9, {tall = true})
	_place(r, "shelving", 1.2, 0.45, {tall = true})
	_place(r, "boxes", 0.6, 0.5)
	_place(r, "mop_bucket", 0.45, 0.45)


func _break_room(r: Dictionary) -> void:
	_place(r, "round_table", 1.4, 1.4, {center = true})
	_place(r, "counter", 2.2, 0.65, {args = [true, true]})
	_place(r, "fridge", 0.8, 0.75, {tall = true})
	_place(r, "vending_machine", 0.95, 0.85, {tall = true})
	var side := _board_side(r, ["xmin", "xmax"])
	for run: Vector2 in _runs(r, side, 0.3):
		if run.y - run.x > 1.5:
			var lw := minf(run.y - run.x, 2.4)
			_place(r, "lockers", lw, 0.38, {at = _against(r, side, run.x, run.x + lw, 0.38), rot = ROT[side], side = side, tries = 1})
			break
	_place(r, "trash_can", 0.6, 0.6, {corner = true})
	_hang_on(r, _opposite(side), "bulletin_board", 1.2, _across_mid(r, side))


func _hotel_storage(r: Dictionary) -> void:
	_place(r, "linen_shelves", 1.2, 0.5, {tall = true})
	_place(r, "shelving", 1.2, 0.45, {tall = true})
	_place(r, "boxes", 0.6, 0.5)
	_place(r, "boxes", 0.6, 0.5)
	if r.x1 - r.x0 > 2.6:
		_place(r, "folding_table", 1.8, 0.75)
		_place(r, "cot", 0.75, 1.9)


func _vending(r: Dictionary) -> void:
	var back := _opposite(_door_side(r))
	_place(r, "ice_machine", 0.8, 0.75, {sides = [back], tall = true})
	_place(r, "vending_machine", 0.95, 0.85, {sides = [back, "xmin", "xmax"], tall = true})
	_place(r, "vending_machine", 0.95, 0.85, {sides = ["xmin", "xmax"], tall = true})
	_place(r, "trash_can", 0.6, 0.6, {corner = true})


func _housekeeping(r: Dictionary) -> void:
	_place(r, "linen_shelves", 1.5, 0.5, {tall = true})
	_place(r, "linen_shelves", 1.5, 0.5, {tall = true})
	for i in _rng.randi_range(1, 2):
		_place(r, "housekeeping_cart", 1.3, 0.5)
	_place(r, "laundry_bin", 1.0, 0.65)
	_place(r, "utility_sink", 0.6, 0.55)
	_place(r, "mop_bucket", 0.45, 0.45)
	_place(r, "boxes", 0.6, 0.5)


# ================================================================== occupants

func _spawn_enemies() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed * 7 + 5
	var n := clampi(6 + roundi((room_total - 12) * 14.0 / 50.0) + rng.randi_range(-1, 1), 6, 20)
	var cands: Array = plan.filter(func(r): return r.kind not in ["stair", "elevator", "storage", "guest_entry", "guest_bath", "vending", "housekeeping"] and r.spots.size() > 4)
	var per: Array = []
	for f in floors:
		var a: Array = cands.filter(func(r): return r.floor == f)
		_shuffle(a, rng)
		# Two guest rooms, then a hall or a front-of-house room, and round again.
		var mixed: Array = []
		var pub: Array = a.filter(func(r): return r.kind != "guest_room")
		var gst: Array = a.filter(func(r): return r.kind == "guest_room")
		while not pub.is_empty() or not gst.is_empty():
			if not gst.is_empty():
				mixed.append(gst.pop_front())
			if not gst.is_empty():
				mixed.append(gst.pop_front())
			if not pub.is_empty():
				mixed.append(pub.pop_front())
		per.append(mixed)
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
	# Someone watches the front doors from the lobby.
	for r: Dictionary in pool:
		if r.kind == "lobby":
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
