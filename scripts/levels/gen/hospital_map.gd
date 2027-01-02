class_name HospitalMap
extends SchoolMap
## A generated community hospital, different every load: 1-4 storeys of rooms
## off a double-loaded corridor (the school's plan), in one of two styles: a
## modern one in white panels with ribbon windows (the user's first photo) or
## an older one in tan brick with punched windows (the third). The emergency
## department is a wing on one end with the ambulance bay under a canopy and
## EMERGENCY over it; the main entrance has a long canopy, and a tower over the
## lobby carries HOSPITAL in red letters. A parking lot out front where you start.
##
## Plan (x along the building, +z toward the parking lot):
##   ground floor, front: the main lobby (information desk, seats), the ER
##        waiting room at the ER's end, admitting, the gift shop, the chapel,
##        the outpatient pharmacy, offices
##   ground floor, back: imaging (CT, X-ray), the lab, operating rooms with
##        recovery (PACU) and sterile supply, restrooms; stairs at both ends;
##        sometimes a passage back to the cafeteria and its kitchen
##   upstairs: patient rooms down both sides, the nurses' station open to the
##        corridor in the middle of the back row, clean and soiled utility, a
##        staff lounge, a family lounge, restrooms; a top floor can be the ICU
##   the ER wing: curtained bays round the walls, its own nurses' station, the
##        trauma bay, the ambulance doors at the front
## Or a racetrack (most real wards are one): two corridors round a core with the nurses'
## station, the utility rooms and the lifts in it, patient rooms all the way round the
## outside. Or the same round an atrium: a hall as tall as the building under a skylight,
## every floor's corridors looking down into it. See _plan_ring_hospital.
## Sizes from hospital design guides: single patient rooms 12-15 ft wide, 8 ft
## corridors (here the school's 10 ft), operating rooms 20 x 20 ft+, ER bays
## 10 ft, CT rooms about 18 x 24 ft. 6-20 occupants.

const HOSP_ID := "hospital"
const NAMES := ["MERCY GENERAL HOSPITAL", "ST. LUKE'S HOSPITAL", "COUNTY GENERAL HOSPITAL", "RIVERSIDE MEDICAL CENTER",
	"VALLEY REGIONAL HOSPITAL", "MEMORIAL HOSPITAL", "GOOD SAMARITAN HOSPITAL", "LAKESIDE COMMUNITY HOSPITAL"]
const BAY := 3.0                 ## An ER bay along the wall, 10 ft.
## Departments some spare rooms become (own dice, after the plan: the building is the same).
const DEPARTMENTS := {physical_therapy = "Physical therapy", mri = "MRI", morgue = "Morgue", records = "Medical records",
	on_call = "On-call room", dialysis = "Dialysis", newborn_nursery = "Newborn nursery"}
var maternity_floor := -1        ## A floor of labor and delivery rooms (and the newborn nursery).

var modern := true               ## White panels and ribbon windows; false: tan brick, punched windows.
var hospital_name := ""
var er: Dictionary = {}          ## The emergency department wing.
var er_end := -1.0               ## Which end it's on (-x / +x).
var er_entry := Vector3.ZERO     ## The ambulance doors.
var lobby_room: Dictionary = {}
var helipad := false
var icu_floor := -1


func build() -> void:
	medical = true
	storey_h = SH
	batch_band = SH
	if batch_cell == 5.0:
		batch_cell = 10.0
	nav_cell = 0.15
	_rng.seed = layout_seed
	clear_text = "HOSPITAL CLEAR"
	if textures == null:
		textures = TexturePool.new(HOSP_ID, TexturePool.DEFAULT_ROOT, ["school", "bank"])
	var roll := _rng.randf()
	floors = 1 if roll < 0.1 else (2 if roll < 0.45 else (3 if roll < 0.8 else 4))
	modern = _rng.randf() < 0.6
	hospital_name = NAMES[_rng.randi() % NAMES.size()]
	helipad = floors >= 3 and _rng.randf() < 0.6
	_f = HospitalExtras.new(self, _rng)
	_environment()
	_materials()
	_f.set("flag_mat", _m.flag)
	await _step(0.02, "Planning the hospital")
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
	await _step(0.42, "Stairs, canopies and signs")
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
	nav_aabb = AABB(Vector3(site.position.x - 6.0, -1.0, site.position.y - 6.0), Vector3(site.size.x + 12.0, top + 1.0, site.size.y + 8.0))
	player_start = Vector3(entry.x, 0.05, lot_rect.end.y - 3.0)
	player_yaw = 0.0
	look_target = entry + Vector3(0, 1.5, 0)
	var extras: Array = []
	if plan_type != "block":
		extras.append({ring = "a racetrack", atrium = "round an atrium"}[plan_type])
	if has.cafeteria:
		extras.append("cafeteria")
	if icu_floor >= 0:
		extras.append("ICU")
	if helipad:
		extras.append("helipad")
	summary = "%s, %d-storey, %d rooms%s" % ["modern" if modern else "brick", floors, room_total, (", " + ", ".join(extras)) if not extras.is_empty() else ""]
	label3d("HOSPITAL  #%d\n%s" % [layout_seed, summary], Vector3(entry.x, 3.6, lot_z - 1.0), 40)


# ================================================================== plan

func _hitem(kind: String, label: String, wmin: float, wmax: float, stretch := false) -> Dictionary:
	return {kind = kind, label = label, w = _rng.randf_range(wmin, wmax), where = "any", stretch = stretch}


func _restrooms(items: Array) -> Array:
	var wc: Array = items.filter(func(i): return i.kind == "restroom")
	var rest: Array = items.filter(func(i): return i.kind != "restroom")
	_shuffle(rest)
	var at := _rng.randi_range(0, rest.size())
	return rest.slice(0, at) + wc + rest.slice(at)


func _patient() -> Dictionary:
	return _hitem("patient_room", "Room", 4.0, 4.6)


const HOSP_PLANS := {block = 44, ring = 32, atrium = 24}


func roll_plan() -> String:
	return _roll_plan(HOSP_PLANS, "hospital plan")


func _plan() -> void:
	has = {gym = false, auditorium = false, cafeteria = false, pool = false, lockers = false, fieldhouse = false}
	plan_type = roll_plan()
	if plan_type != "block":
		_plan_ring_hospital()
		return
	atrium = false
	_mirror = _rng.randf() < 0.5
	er_end = 1.0 if _mirror else -1.0
	has.cafeteria = floors >= 2 and _rng.randf() < 0.6
	icu_floor = floors - 1 if floors >= 3 and _rng.randf() < 0.5 else -1
	var rows := {}
	var keys: Array = []
	for f in floors:
		for side in ["front", "back"]:
			var k := "%d:%s" % [f, side]
			rows[k] = []
			keys.append(k)
	# Ground floor, front (before mirroring the ER is at -x): its waiting room on the
	# ER's end, then offices and shops either side of the lobby.
	var lobby_it := {kind = "lobby", label = "Main lobby", w = _rng.randf_range(9.0, 12.0), where = "fixed", stretch = true}
	var flank: Array = [_hitem("admitting", "Admitting", 4.2, 5.2)]
	if _rng.randf() < 0.75:
		flank.append(_hitem("gift_shop", "Gift shop", 5.0, 6.5))
	if _rng.randf() < 0.6:
		flank.append(_hitem("chapel", "Chapel", 5.0, 6.2))
	if _rng.randf() < 0.7:
		flank.append(_hitem("pharmacy", "Pharmacy", 5.0, 6.8))
	if _rng.randf() < 0.5:
		flank.append(_hitem("office", "Office", 3.6, 4.4))
	_shuffle(flank)
	var lo: Array = []
	var hi: Array = []
	for i in flank.size():
		(lo if i % 2 == 0 else hi).append(flank[i])
	rows["0:front"] = [_hitem("er_waiting", "ER waiting room", 7.0, 9.0, true)] + lo + [lobby_it] + hi
	# Ground floor, back: imaging and the lab, surgery (the operating rooms, recovery,
	# sterile supply) together, restrooms; the cafeteria passage at the far end.
	var imaging: Array = [_hitem("imaging", "CT scan", 7.5, 9.0)]
	if _rng.randf() < 0.8:
		imaging.append(_hitem("xray", "X-ray", 5.0, 6.0))
	var surgery: Array = []
	var ors := 1 if floors == 1 or _rng.randf() < 0.4 else 2
	for i in ors:
		surgery.append(_hitem("operating_room", "Operating room", 6.5, 7.5))
	surgery.append(_hitem("pacu", "Recovery (PACU)", 6.0, 8.0, true))
	if _rng.randf() < 0.7:
		surgery.append(_hitem("sterile", "Sterile supply", 3.0, 4.0))
	var groups: Array = [imaging, [_hitem("lab", "Laboratory", 6.0, 8.0, true)], surgery,
		[_hitem("restroom", "Men's restroom", 2.4, 2.9), _hitem("restroom", "Women's restroom", 2.4, 2.9)]]
	if _rng.randf() < 0.7:
		groups.append([_hitem("janitor", "Janitor's closet", 1.8, 2.2)])
	_shuffle(groups)
	var back0: Array = []
	for g: Array in groups:
		back0.append_array(g)
	if has.cafeteria:
		back0.append({kind = "passage", label = "Cafeteria passage", w = CW, where = "fixed", stretch = false, annex = "cafeteria", end = 1.0})
	rows["0:back"] = back0
	# Upstairs: patient rooms; the nurses' station in the middle of the back row.
	for f in range(1, floors):
		var fr: Array = []
		if f == icu_floor:
			fr.append(_hitem("icu", "ICU", 11.0, 14.0, true))
			if _rng.randf() < 0.5:
				fr.append(_hitem("icu", "ICU", 9.0, 12.0, true))
		else:
			if _rng.randf() < 0.6:
				fr.append(_hitem("family_lounge", "Family lounge", 4.8, 6.0, true))
		for i in _rng.randi_range(3, 5):
			fr.append(_patient())
		_shuffle(fr)
		rows["%d:front" % f] = fr
		var bk: Array = [_hitem("clean_utility", "Clean utility", 2.8, 3.4), _hitem("soiled_utility", "Soiled utility", 2.6, 3.2),
			_hitem("staff_lounge", "Staff lounge", 4.0, 5.0, true), _hitem("restroom", "Men's restroom", 2.4, 2.9),
			_hitem("restroom", "Women's restroom", 2.4, 2.9)]
		for i in _rng.randi_range(1, 3):
			bk.append(_patient())
		bk = _restrooms(bk)
		bk.insert(bk.size() / 2, {kind = "nurse_station", label = "Nurses' station", w = _rng.randf_range(5.0, 6.5), where = "fixed", stretch = false})
		rows["%d:back" % f] = bk
	if floors >= 2:
		for f in floors:
			rows["%d:back" % f].push_front({kind = "stair", label = "West stair", w = STAIR_W, where = "fixed", stretch = false, end = -1.0})
			rows["%d:back" % f].push_back({kind = "stair", label = "East stair", w = STAIR_W, where = "fixed", stretch = false, end = 1.0})
	# Wings out the back (own dice): patient wings upstairs, clinics and offices below.
	_plan_hosp_wings(rows)
	# Even the rows out: the longest sets the length; short rows get more rooms.
	var L := 24.0
	for k: String in keys:
		L = maxf(L, _row_len(rows[k]))
	for k: String in keys:
		var f := int(k.split(":")[0])
		var row: Array = rows[k]
		var guard := 0
		while _row_len(row) < L - 3.6 and guard < 10:
			guard += 1
			var it: Dictionary
			if f > 0:
				it = _patient()
			elif k.ends_with("front"):
				it = _hitem("office", "Office", 3.6, 4.4)
			else:
				it = [_hitem("storage", "Storage", 2.6, 3.4), _hitem("office", "Office", 3.6, 4.4), _hitem("lab", "Laboratory", 6.0, 7.0, true)][_rng.randi() % 3]
			var at := row.size() / 2 if k.ends_with("front") else 1 + _rng.randi_range(0, maxi(0, row.size() - 2))
			row.insert(clampi(at, 0, row.size()), it)
		_lay_row(row, L)
	L = _settle_wings(rows, keys, L)
	if _mirror:
		for k: String in keys:
			for it: Dictionary in rows[k]:
				var a: float = it.x0
				it.x0 = -it.x1
				it.x1 = -a
		_mirror_wings()
	X0 = -L / 2.0
	X1 = L / 2.0
	# Departments and patient-room kinds for the wings' rooms too.
	_lay_wings()
	var all_rows := rows.duplicate()
	var all_keys := keys.duplicate()
	for w: Dictionary in wings:
		for f in w.floors:
			for side in 2:
				var wk := "%d:wing%d%d" % [f, w.i, side]
				all_rows[wk] = w.rows[f][side]
				all_keys.append(wk)
	if not wing_court.is_empty():
		for f in wing_court.floors:
			all_rows["%d:court" % f] = wing_court.rows[f]
			all_keys.append("%d:court" % f)
	_departments(all_rows, all_keys)
	var DF := _rng.randf_range(7.0, 8.5)
	var DB := _rng.randf_range(7.0, 8.5)
	Z1 = CW / 2.0 + DF
	Z0 = -CW / 2.0 - DB
	# Rooms.
	var halls: Array = []
	for f in floors:
		halls.append(_room_of("Corridor (floor %d)" % (f + 1) if floors > 1 else "Corridor", "corridor", f, X0, X1, -CW / 2.0, CW / 2.0))
	var numbers := {}
	var waiting: Dictionary = {}
	for k: String in keys:
		var f := int(k.split(":")[0])
		var front := k.ends_with("front")
		for it: Dictionary in rows[k]:
			if it.kind == "wing":
				continue
			var nm: String = it.label
			if it.kind == "patient_room":
				numbers[f] = numbers.get(f, 0) + 1
				nm = "Room %d%02d" % [f + 1, numbers[f]]
			elif it.kind in ["restroom", "stair", "storage", "nurse_station", "clean_utility", "soiled_utility", "staff_lounge", "family_lounge", "office"] and floors > 1:
				nm = "%s (floor %d)" % [it.label, f + 1]
			var r := _room_of(nm, it.kind, f, it.x0, it.x1, CW / 2.0 if front else Z0, Z1 if front else -CW / 2.0)
			if it.has("variant"):
				r.variant = it.variant
			if it.kind == "stair":
				r.end = it.end
			if it.has("annex"):
				r.annex = it.annex
				r.end = signf((r.x0 + r.x1) / 2.0) if absf(r.x0 + r.x1) > 0.01 else -er_end
			if it.kind == "lobby":
				lobby_room = r
			if it.kind == "er_waiting":
				waiting = r
	_wing_rooms(halls, numbers)
	# The emergency department, on the end, the block's full depth.
	var ew := _rng.randf_range(15.0, 19.0)
	var ex0: float = X0 - ew if er_end < 0.0 else X1
	er = _room_of("Emergency department", "emergency", 0, ex0, ex0 + ew, Z0, Z1)
	er.special = true
	# The cafeteria and kitchen behind the back row (the school's annex).
	_specials(halls[0])
	# Doors.
	_connect(er, halls[0], "door", 1.8, _door("steel", true), 0.0)
	if not waiting.is_empty():
		_connect(er, waiting, "door", 1.8, _door("steel", true), (CW / 2.0 + Z1) / 2.0)
	for r: Dictionary in plan:
		if r.kind == "corridor" or r.get("special", false):
			continue
		_connect_ward(r, r.get("hall", halls[r.floor]))
	_count_rooms()
	_measure()


## A room's way in off its corridor.
func _connect_ward(r: Dictionary, corr: Dictionary) -> void:
	match r.kind:
		"lobby":
			_connect(r, corr, "open", minf(r.x1 - r.x0 - 1.2, 4.5), {head = 2.6}, (r.x0 + r.x1) / 2.0)
		"er_waiting":
			_connect(r, corr, "door", 1.8, _door("wood", true))
		"nurse_station":
			_connect(r, corr, "open", r.x1 - r.x0 - 1.0, {head = 2.6, edge = true}, (r.x0 + r.x1) / 2.0)
		"stair":
			_connect(r, corr, "open", 1.8, {head = 2.4}, (r.x0 + r.x1) / 2.0)
		"passage":
			_connect(r, corr, "open", CW - 0.4, {head = 2.6, edge = true}, (r.x0 + r.x1) / 2.0)
		"operating_room", "icu", "pacu":
			_connect(r, corr, "door", 1.6, _door("steel", true))
		"imaging", "xray", "mri", "morgue":
			_connect(r, corr, "door", 1.2, _door("steel"))
		"physical_therapy", "dialysis", "newborn_nursery":
			_connect(r, corr, "door", 1.2, _door("wood", true))
		"restroom", "janitor", "storage", "sterile", "clean_utility", "soiled_utility", "lab":
			_connect(r, corr, "door", 0.95, _door("steel"))
		"patient_room":
			_connect(r, corr, "door", 1.1, _door("wood"))
		_:
			_connect(r, corr, "door", 0.95, _door("wood"))



# ================================================================== the racetrack and the atrium

func _dep_rows(runs: Array) -> Dictionary:
	var out := {}
	for i in runs.size():
		out["%d:%d%s" % [runs[i][1], i, runs[i][2]]] = runs[i][0]
	return out


## Two corridors round a core: patient rooms (on the ground floor, offices and clinics) along
## the front and the back and on the ends, and inside, with no windows, everything a ward
## shares: the nurses' station open to both corridors, clean and soiled utility, the lounge,
## restrooms, the stairs; downstairs imaging and surgery. With an atrium, the core is open in
## the middle right up to a skylight. The ER is on the end and the cafeteria out the back, as ever.
func _plan_ring_hospital() -> void:
	wings = []
	wing_court = {}
	shape = "none"
	atrium = false
	var tall := plan_type == "atrium"
	floors = mini(floors, 3)
	if tall:
		floors = maxi(floors, 2)
		helipad = false                  # (the skylight's in the way)
	_mirror = _rng.randf() < 0.5
	er_end = 1.0 if _mirror else -1.0
	has.cafeteria = floors >= 2 and _rng.randf() < 0.6
	icu_floor = floors - 1 if floors >= 3 and _rng.randf() < 0.5 else -1
	var ends: Array = [0.0, 0.0]
	for i in 2:
		if _rng.randf() < (0.35 if tall else 0.6):
			ends[i] = _rng.randf_range(6.6, 8.0)
	var cores: Array
	if tall:
		cores = [_rng.randf_range(13.6, 15.2), _rng.randf_range(11.0, 16.0), _rng.randf_range(13.6, 15.2)]
	elif floors < 3 and _rng.randf() < 0.4:
		cores = [_rng.randf_range(15.0, 18.0), _rng.randf_range(14.0, 17.0)]
	else:
		cores = [_rng.randf_range(25.0, 32.0)]
	_ring_frame(ends, cores, 1 if tall else -1, _rng.randf_range(10.0, 13.0) if tall else _rng.randf_range(8.2, 9.6),
		_rng.randf_range(7.0, 8.5), _rng.randf_range(7.0, 8.5))
	_end_z0 = ring.zc1 - _rng.randf_range(7.5, 9.0)
	var office := func(): return _hitem("office", "Office", 3.6, 4.4)
	var ward := func(): return _patient()
	var clinic := func():
		var roll := _rng.randf()
		return _hitem("office", "Office", 3.6, 4.6) if roll < 0.55 else (_hitem("lab", "Laboratory", 6.0, 7.0, true) if roll < 0.75 else _hitem("storage", "Storage", 2.8, 3.8))
	var support := func():
		var roll := _rng.randf()
		return _hitem("storage", "Storage", 2.6, 3.4) if roll < 0.6 else _hitem("office", "Office", 3.4, 4.2)
	var runs: Array = []
	# The ground floor's front: the ER's waiting room at the ER's end, the lobby facing the
	# middle (the atrium, if there is one), shops and offices between.
	var lw := _rng.randf_range(9.0, 11.0)
	var cx: float = (ring.segs[1][0] + ring.segs[1][1]) / 2.0 if tall else _rng.randf_range(-0.1, 0.12) * (X1 - X0)
	var lobby_it := {kind = "lobby", label = "Main lobby", w = lw, where = "fixed", stretch = true, x0 = cx - lw / 2.0, x1 = cx + lw / 2.0}
	var flank: Array = [_hitem("admitting", "Admitting", 4.2, 5.2), _hitem("pharmacy", "Pharmacy", 5.0, 6.8)]
	if _rng.randf() < 0.75:
		flank.append(_hitem("gift_shop", "Gift shop", 5.0, 6.5))
	if _rng.randf() < 0.6:
		flank.append(_hitem("chapel", "Chapel", 5.0, 6.2))
	_shuffle(flank)
	runs.append([_fill_run(X0, lobby_it.x0, [_hitem("er_waiting", "ER waiting room", 7.0, 8.5, true)], [], flank, office), 0, "front"])
	runs.append([[lobby_it], 0, "front"])
	runs.append([_fill_run(lobby_it.x1, X1, [], [], flank, office), 0, "front"])
	# What has to be somewhere downstairs: the core takes what fits, the back row the rest.
	var surgery: Array = [_hitem("imaging", "CT scan", 7.5, 8.6), _hitem("operating_room", "Operating room", 6.5, 7.5), _hitem("pacu", "Recovery (PACU)", 6.0, 7.5, true)]
	if _rng.randf() < 0.8:
		surgery.append(_hitem("xray", "X-ray", 5.0, 6.0))
	if floors > 1 and _rng.randf() < 0.55:
		surgery.append(_hitem("operating_room", "Operating room", 6.5, 7.5))
	if _rng.randf() < 0.7:
		surgery.append(_hitem("sterile", "Sterile supply", 3.3, 4.0))
	var stair_far := floors >= 2 and _rng.randf() < 0.4
	for f in floors:
		for i in ring.segs.size():
			if i == ring.hole:
				continue
			var s: Array = ring.segs[i]
			var c0: Array = []
			var c1: Array = []
			var mine: Array = surgery if f == 0 else []
			if i == 0:
				if floors >= 2:
					c0.append(_stair_item(-1.0))
				c0.append(_hitem("restroom", "Men's restroom", 2.4, 2.8))
				c0.append(_hitem("restroom", "Women's restroom", 2.4, 2.8))
				if f == 0 and _rng.randf() < 0.7:
					c0.append(_hitem("janitor", "Janitor's closet", 1.9, 2.2))
			if i == ring.segs.size() - 1 and floors >= 2 and not stair_far:
				c1.append(_stair_item(1.0))
			if f > 0:
				var util: Array = [_hitem("clean_utility", "Clean utility", 2.8, 3.3), _hitem("soiled_utility", "Soiled utility", 2.6, 3.1)]
				var desk := [{kind = "nurse_station", label = "Nurses' station", w = _rng.randf_range(5.0, 6.5), where = "fixed", stretch = false}]
				var rest: Array = [_hitem("staff_lounge", "Staff lounge", 3.8, 4.6, true)]
				if ring.segs.size() == 1:
					mine = util + desk + rest
				else:
					mine = util if i == 0 else desk + rest
					if not tall and i == 0 and _rng.randf() < 0.5:
						mine = mine + [{kind = "nurse_station", label = "Nurses' station", w = 4.6, where = "fixed", stretch = false}]
			runs.append([_fill_run(s[0], s[1], c0, c1, mine, support), f, "core"])
		# The front row upstairs, and the back row of every floor.
		if f > 0:
			var nice: Array = []
			if f == icu_floor:
				nice.append(_hitem("icu", "ICU", 11.0, 14.0, true))
			elif _rng.randf() < 0.7:
				nice.append(_hitem("family_lounge", "Family lounge", 4.8, 6.0, true))
			runs.append([_fill_run(X0, X1, [], [], nice, ward), f, "front"])
		var b1: Array = []
		if f == 0 and has.cafeteria:
			b1.append({kind = "passage", label = "Cafeteria passage", w = CW, where = "fixed", stretch = false, annex = "cafeteria", end = 1.0})
		if stair_far:
			b1.append(_stair_item(1.0))
		var back: Array = []
		if f == 0:
			back = surgery + [_hitem("lab", "Laboratory", 6.0, 8.0, true)]
			surgery = []
		elif f == icu_floor and _rng.randf() < 0.5:
			back = [_hitem("icu", "ICU", 9.0, 12.0, true)]
		runs.append([_fill_run(X0, X1, [], b1, back, clinic if f == 0 else ward), f, "back"])
		for i in 2:
			if ends[i] > 0.0:
				var e0: float = X0 if i == 0 else X1 - ends[1]
				var it: Dictionary = _hitem("lab", "Laboratory", ends[i], ends[i], true) if f == 0 else _patient()
				runs.append([[it], f, "end%d" % i])
				it.w = ends[i]
				it.x0 = e0
				it.x1 = e0 + ends[i]
	var rows := _dep_rows(runs)
	# (The back row's labs are what _departments counts: one always stays a lab.)
	rows["0:back"] = []
	for e: Array in runs:
		if e[1] == 0:
			rows["0:back"].append_array(e[0].filter(func(i): return i.kind == "lab"))
	_departments(rows, rows.keys().filter(func(k): return k != "0:back"))
	# Rooms.
	var halls: Array = []
	for f in floors:
		halls.append(_ring_halls(f, "Corridor"))
	var numbers := {}
	var waiting: Dictionary = {}
	for e: Array in runs:
		var f: int = e[1]
		var ha: Dictionary = halls[f][0]
		var hb: Dictionary = halls[f][1]
		match e[2]:
			"front":
				for r: Dictionary in _make_run(e[0], f, CW / 2.0, Z1, ha, numbers):
					if r.kind == "lobby":
						lobby_room = r
					elif r.kind == "er_waiting":
						waiting = r
			"back":
				_make_run(e[0], f, Z0, ring.zb0, hb, numbers)
			"core":
				for r: Dictionary in _make_run(e[0], f, ring.zc0, ring.zc1, ha, numbers):
					if r.kind not in ["stair", "nurse_station"] and _rng.randf() < 0.5:
						r.hall = hb
					# The station is open to both corridors; some of the bigger rooms have a door on each.
					r.through = r.kind == "nurse_station" or (r.kind in ["pacu", "staff_lounge", "lab", "imaging", "operating_room"] and _rng.randf() < 0.45)
			_:
				var k := int(String(e[2]).right(1))
				var side: Dictionary = halls[f][2][0 if k == 0 else halls[f][2].size() - 1]
				var it: Dictionary = e[0][0]
				if it.kind == "patient_room":
					# Two patient rooms, one behind the other, off the cross corridor.
					var mid: float = (ring.zc0 + ring.zc1) / 2.0
					_make_run([it], f, mid, ring.zc1, side, numbers)
					_make_run([it.duplicate()], f, ring.zc0, mid, side, numbers)
				else:
					_make_run([it], f, ring.zc0, ring.zc1, side, numbers)
	if tall:
		_make_commons("Atrium", floors, halls[0][0], halls[0][1])
	# The emergency department, on the end.
	var ew := _rng.randf_range(15.0, 19.0)
	er = _room_of("Emergency department", "emergency", 0, X0 - ew, X0, _end_z0, Z1)
	er.special = true
	_specials(halls[0][0])
	_connect(er, halls[0][0], "door", 1.8, _door("steel", true), 0.0)
	if not waiting.is_empty():
		_connect(er, waiting, "door", 1.8, _door("steel", true), (CW / 2.0 + Z1) / 2.0)
	for r: Dictionary in plan:
		if r.kind in ["corridor", "commons"] or r.get("special", false):
			continue
		_connect_ward(r, r.hall)
		if r.get("through", false):
			_connect_ward(r, halls[r.floor][0] if r.hall == halls[r.floor][1] else halls[r.floor][1])
	_count_rooms()
	if _mirror:
		_flip_plan()
	_measure()


## The atrium: an information desk, seats in groups, planters, the coffee bar, a piano.
func _hosp_atrium(r: Dictionary) -> void:
	var inner := _inner(r)
	var c := inner.get_center()
	_place(r, "reception_counter", 3.2, 0.9, {at = Rect2(c.x - 1.6, c.y - 0.45, 3.2, 0.9), rot = 180.0, tries = 1})
	for i in 5:
		_place(r, "lobby_seats", 2.3, 0.8, {center = i % 2 == 0, tries = 12})
	for side: String in ["xmin", "xmax"]:
		_place(r, "lobby_seats", 1.6, 0.8, {sides = [side]})
		_place(r, "plant", 0.6, 0.6, {sides = [side]})
	for i in 4:
		_place(r, "plant", 0.6, 0.6, {})
	_place(r, "coffee_bar", 1.4, 0.6, {sides = ["xmin", "xmax"]})
	_place(r, "piano", 1.5, 0.6, {sides = ["xmin", "xmax"]})
	_place(r, "brochure_rack", 0.6, 0.3, {sides = ["xmin", "xmax"]})
	for i in 2:
		_place(r, "trash_can", 0.6, 0.6, {})
	for side: String in ["xmin", "xmax"]:
		_hang_on(r, side, "wall_art", 1.6, c.y + 1.5)
		_hang_on(r, side, "wall_art", 1.2, c.y - 2.5)


# ================================================================== wings

const HOSP_SHAPES := [["none", 30], ["L", 25], ["T", 15], ["U", 15], ["E", 5], ["courtyard", 10]]


## Wings out the back of the block (the ER and the drive are out the front): L at an
## end, T from the middle, U at both ends, three, or a courtyard closed by a block
## across their ends. Patient wings upstairs; clinics, offices and storage on the ground.
func _plan_hosp_wings(rows: Dictionary) -> void:
	wings = []
	wing_court = {}
	shape = "none"
	_wrng = RandomNumberGenerator.new()
	_wrng.seed = hash([layout_seed, "hospital wings"])
	var wr := _wrng
	var roll := wr.randi_range(0, 99)
	var acc := 0
	for e: Array in HOSP_SHAPES:
		acc += e[1]
		if roll < acc:
			shape = e[0]
			break
	if shape == "E" and floors > 2:
		shape = "U"               # three wings on a tall hospital would nearly double it
	if shape == "none":
		return
	# (Before mirroring: the ER is at -x, the cafeteria passage at +x.)
	var annex_e: bool = has.cafeteria
	var fracs: Array = {L = [0.0 if (annex_e or wr.randf() < 0.5) else 1.0], T = [0.5], U = [0.0, 1.0], E = [0.0, 1.0, 0.5], courtyard = [0.0, 1.0]}[shape]
	# Two storeys at most, like the school's, so a big hospital doesn't double.
	var top := mini(floors, 2)
	var tall := wr.randi_range(maxi(1, top - 1), top)
	var single := wr.randf() < (0.35 if fracs.size() == 1 else 0.7)
	for i in fracs.size():
		var wf: int = tall if (shape == "courtyard" or wr.randf() < 0.7) else wr.randi_range(1, top)
		var fr: float = fracs[i]
		var w := {i = i, frac = fr, front = false, floors = wf, dw = wr.randf_range(7.0, 8.5), de = wr.randf_range(7.0, 8.5), rows = {}, halls = [], length = 0.0, slot = {}}
		if single:
			var keep_west: bool = (fr == 0.0) or (fr == 1.0 and annex_e) or (fr == 0.5 and wr.randf() < 0.5)
			if keep_west:
				w.de = 0.0
			else:
				w.dw = 0.0
		for f in wf:
			w.rows[f] = [[], []]
			for side in 2:
				if (w.dw if side == 0 else w.de) <= 0.0:
					continue
				var row: Array = w.rows[f][side]
				for n in (wr.randi_range(3, 4) if f > 0 else wr.randi_range(2, 3)):
					row.append(_wing_room(f))
		wings.append(w)
	if shape == "courtyard":
		wing_court = {floors = 1, halls = [], rows = {0: []}, depth = wr.randf_range(7.0, 8.5)}
	# The slots: the ground floor's back row keeps each wing clear of the cafeteria.
	var back0: Array = rows["0:back"]
	var stairs_w: Array = back0.filter(func(i): return i.kind == "stair" and i.end < 0.0)
	var stairs_e: Array = back0.filter(func(i): return i.kind == "stair" and i.end > 0.0)
	var east: Array = back0.filter(func(i): return i.kind == "passage")
	var mid: Array = back0.filter(func(i): return not (i in stairs_w or i in stairs_e or i in east))
	var slots: Array = []
	for w: Dictionary in wings:
		slots.append({kind = "wing", label = "", w = CW, where = "fixed", stretch = false, wing = w.i})
	rows["0:back"] = stairs_w + _slot_wings(mid, slots, [], east, 0) + east + stairs_e
	for w: Dictionary in wings:
		for f in range(1, w.floors):
			var row: Array = rows["%d:back" % f]
			row.insert(maxi(0, row.size() - 1), {kind = "wing", label = "", w = CW, where = "fixed", stretch = false, wing = w.i})


## A room for a wing: patient rooms upstairs; downstairs a mix of patient rooms,
## offices, storage and the odd lab.
func _wing_room(f: int) -> Dictionary:
	var wr := _wrng
	if f > 0:
		if wr.randf() < 0.12:
			return {kind = "clean_utility", label = "Clean utility", w = wr.randf_range(2.8, 3.4), where = "any", stretch = false}
		return {kind = "patient_room", label = "Room", w = wr.randf_range(4.0, 4.6), where = "any", stretch = false}
	var roll := wr.randf()
	if roll < 0.4:
		return {kind = "patient_room", label = "Room", w = wr.randf_range(4.0, 4.6), where = "any", stretch = false}
	if roll < 0.7:
		return {kind = "office", label = "Office", w = wr.randf_range(3.6, 4.4), where = "any", stretch = false}
	if roll < 0.85:
		return {kind = "storage", label = "Storage", w = wr.randf_range(2.6, 3.4), where = "any", stretch = false}
	return {kind = "lab", label = "Laboratory", w = wr.randf_range(6.0, 7.0), where = "any", stretch = true}


func _wing_filler() -> Dictionary:
	var it := _wing_room(0)
	while it.kind == "patient_room":
		it = _wing_room(0)
	return it


func _wing_label(it: Dictionary, f: int, counters: Dictionary) -> String:
	if it.kind == "patient_room":
		counters[f] = counters.get(f, 0) + 1
		return "Room %d%02d" % [f + 1, counters[f]]
	if it.kind in ["restroom", "storage", "clean_utility", "soiled_utility", "office", "stair", "staff_lounge", "nurse_station", "family_lounge"] and floors > 1:
		return "%s (floor %d)" % [it.label, f + 1]
	return it.label


## Some spare rooms become departments, and patient rooms get their kind: private, a
## semi-private with two beds, a children's room, or (on a maternity floor) labor and
## delivery. Own dice, after the rows are laid out, so the building doesn't change.
func _departments(rows: Dictionary, keys: Array) -> void:
	var dr := RandomNumberGenerator.new()
	dr.seed = layout_seed * 71 + 5
	var used := {}
	var labs := 0
	for it: Dictionary in rows.get("0:back", []):
		labs += int(it.kind == "lab")
	var floors_up: Array = range(1, floors).filter(func(f): return f != icu_floor)
	maternity_floor = floors_up[dr.randi() % floors_up.size()] if floors >= 3 and not floors_up.is_empty() and dr.randf() < 0.4 else -1
	var peds_floor: int = floors_up[dr.randi() % floors_up.size()] if not floors_up.is_empty() and dr.randf() < 0.35 else -1
	if peds_floor == maternity_floor:
		peds_floor = -1
	for k: String in keys:
		var f := int(k.split(":")[0])
		for it: Dictionary in rows[k]:
			var w: float = it.x1 - it.x0
			var take := func(kind: String) -> bool:
				if used.has(kind):
					return false
				used[kind] = true
				it.kind = kind
				it.label = DEPARTMENTS[kind]
				return true
			match it.kind:
				"lab":
					if f == 0 and labs > 1 and w >= 6.0 and dr.randf() < 0.7:
						var opts: Array = ["physical_therapy", "mri", "morgue"]
						for i in range(opts.size() - 1, 0, -1):
							var j := dr.randi() % (i + 1)
							var t = opts[i]
							opts[i] = opts[j]
							opts[j] = t
						for o: String in opts:
							if take.call(o):
								labs -= 1
								break
				"storage", "office":
					if dr.randf() < 0.65:
						# (Rooms here are 23-28 ft deep: a 12 ft 6 in wide one takes an MRI or the parallel bars.)
						var opts: Array = []
						if f == 0 and not k.ends_with("front") and w >= 3.8:
							opts = ["morgue", "mri", "records", "on_call"]
						elif f == 0 and w >= 3.8:
							opts = ["physical_therapy", "records", "on_call"]
						else:
							opts = ["records", "on_call"]
						if opts[0] != "morgue":          # the back row offers the morgue first (it has nowhere else)
							for i in range(opts.size() - 1, 0, -1):
								var j := dr.randi() % (i + 1)
								var t = opts[i]
								opts[i] = opts[j]
								opts[j] = t
						for o: String in opts:
							if take.call(o):
								break
				"sterile":
					if w >= 3.3 and dr.randf() < 0.4:
						take.call("morgue")     # down the back corridor from surgery
				"xray":
					if dr.randf() < 0.35:
						take.call("mri")        # next to CT, the same steel door
				"family_lounge":
					if f == maternity_floor:
						take.call("newborn_nursery")
					elif dr.randf() < 0.35:
						take.call("dialysis")
				"patient_room":
					if f == maternity_floor:
						it.variant = "maternity"
					elif f == peds_floor:
						it.variant = "pediatric"
					elif w >= 4.3 and dr.randf() < 0.3:
						it.variant = "semi"
					else:
						it.variant = "private"


func _count_rooms() -> void:
	room_total = 0
	for r: Dictionary in plan:
		if r.kind not in ["corridor", "stair", "passage"]:
			room_total += 1


# ================================================================== walls and openings

func _exterior_openings() -> void:
	for r: Dictionary in plan:
		match r.kind:
			"lobby":
				for p: Dictionary in _pieces_of(r, "zmax"):
					var c: float = (r.x0 + r.x1) / 2.0
					if _add_op(p, c, 2.4, "door", {door = _door("glass", true), head = DOOR_HEAD + 0.2}):
						entry = Vector3(c, 0, r.z1)
			"emergency":
				for p: Dictionary in _pieces_of(r, "zmax"):
					var c: float = (r.x0 + r.x1) / 2.0
					if _add_op(p, c, 2.4, "door", {door = _door("glass", true), head = DOOR_HEAD + 0.2}):
						er_entry = Vector3(c, 0, r.z1)
			"kitchen":
				for p: Dictionary in _pieces_of(r, "zmin"):
					_add_op(p, (p.lo + p.hi) / 2.0, 0.95, "door", {door = _door("steel"), head = DOOR_HEAD})
			"corridor":
				if r.get("cross", false):
					pass                  # a racetrack's cross corridors: windows, no doors
				elif r.floor == 0 and r.has("wing"):
					for side: String in ["xmin", "xmax", "zmin", "zmax"]:
						for p: Dictionary in _pieces_of(r, side):
							_add_op(p, (p.lo + p.hi) / 2.0, 1.6, "door", {door = _door("steel", true), head = DOOR_HEAD})
				elif r.floor == 0:
					for side: String in ["xmin", "xmax"]:
						for p: Dictionary in _pieces_of(r, side):
							_add_op(p, 0.0, 0.95, "door", {door = _door("steel"), head = DOOR_HEAD})
	_reserve_outside_ladder()
	for p: Dictionary in _pieces:
		var r: Dictionary = p.room
		var rel: int = p.band - r.floor
		match r.kind:
			"patient_room", "icu", "family_lounge", "staff_lounge", "office", "admitting", "chapel", "gift_shop", "pharmacy", "er_waiting", \
					"physical_therapy", "dialysis", "newborn_nursery", "on_call":
				if modern:
					_bank(p, 1.7, 0.75, 2.45, 1.85, 12)        # ribbon windows
				else:
					_bank(p, 1.2, 0.85, 2.4, 2.4, 4)
			"lobby":
				if p.side == "zmax":
					_bank(p, 1.6, 0.25, 2.9, 1.75, 10)         # glass round the doors
				else:
					_bank(p, 1.4, 0.8, 2.5, 2.4, 4)
			"emergency":
				if p.side == "zmax":
					_bank(p, 1.4, 0.9, 2.4, 2.6, 6)
			"cafeteria":
				_bank(p, 2.2, 0.6, 2.6, 2.8)
			"lab", "pacu":
				_bank(p, 1.2, 1.2, 2.4, 3.0, 3)
			"stair":
				_add_op(p, (p.lo + p.hi) / 2.0, 1.0, "window", {sill = 2.3, head = 3.2})
			"corridor":
				if r.has("wing"):
					if p.hi - p.lo > 6.0:
						if modern:
							_bank(p, 1.7, 0.75, 2.45, 1.85, 12)
						else:
							_bank(p, 1.2, 0.85, 2.4, 2.4, 6)
					else:
						_add_op(p, (p.lo + p.hi) / 2.0, 1.2, "window", {sill = 0.9, head = 2.4})
				elif p.side in ["xmin", "xmax"]:
					_add_op(p, 0.0, 1.2, "window", {sill = 0.9, head = 2.4})
			"commons":
				if rel >= 1:
					_bank(p, 1.8, 0.7, 2.9, 2.3, 12)           # glass round the top of an atrium
			"restroom", "kitchen":
				_bank(p, 0.9, 1.9, 2.4, 3.0, 1)
			_:
				pass          # operating rooms, imaging, sterile, utility rooms: no windows


func _paint(r: Dictionary) -> Material:
	match r.kind:
		"operating_room", "sterile":
			return _m.or_wall
		"restroom":
			return _m.wall_tile
		"corridor", "stair", "passage", "nurse_station":
			return _m.hall_paint
		"lobby", "er_waiting", "commons":
			return _m.lobby_wall
		"imaging", "xray", "lab", "clean_utility", "soiled_utility", "janitor", "storage", "kitchen":
			return _m.white_wall
	return _paints[absi(hash(r.name + str(layout_seed))) % _paints.size()]


func _ext_mat(_r: Dictionary) -> Material:
	return _m.brick


func _floor_mat(r: Dictionary) -> Material:
	match r.kind:
		"lobby", "er_waiting", "commons":
			return _m.lobby_floor
		"corridor", "passage", "nurse_station", "emergency":
			return _m.sheet_vinyl
		"operating_room", "sterile", "imaging", "xray":
			return _m.epoxy
		"patient_room", "icu", "pacu":
			return _m.patient_floor
		"chapel", "admitting", "office", "family_lounge":
			return _m.carpet
		"restroom":
			return _m.restroom_floor
		"kitchen":
			return _m.kitchen_floor
		"stair":
			return _m.stair_floor
	return _m.vct


# ================================================================== canopies, signs, the roof

func _build_specials() -> void:
	floor_y = 0.0
	_main_entrance()
	_ambulance_bay()
	if helipad:
		_helipad()


## The main entrance: a long canopy out over the walk on slim posts, and the tower
## over the lobby with HOSPITAL in red letters near its top.
func _main_entrance() -> void:
	if lobby_room.is_empty():
		return
	var cx: float = (lobby_room.x0 + lobby_room.x1) / 2.0
	var front: float = Z1 + EXT_T / 2.0
	var cw: float = minf(lobby_room.x1 - lobby_room.x0 + 4.0, 16.0)
	var cd := 4.2
	var metal := flat("canopy_white", Color(0.86, 0.87, 0.88), 0.45, 0.3)
	var soffit := flat("canopy_soffit", Color(0.75, 0.77, 0.78), 0.6)
	box(Vector3(cw, 0.35, cd), Vector3(cx, DOOR_HEAD + 0.75, front + cd / 2.0), metal, "sheet_metal", 0.0, false)
	box(Vector3(cw - 0.1, 0.02, cd - 0.1), Vector3(cx, DOOR_HEAD + 0.56, front + cd / 2.0), soffit, "sheet_metal", 0.0, false)
	for s: float in [-1.0, 1.0]:
		cylinder(0.11, DOOR_HEAD + 0.6, Vector3(cx + s * (cw / 2.0 - 0.6), (DOOR_HEAD + 0.6) / 2.0, front + cd - 0.5), metal, "steel")
	# Downlights under the canopy.
	for i in 3:
		var l := OmniLight3D.new()
		l.position = Vector3(cx - cw / 3.0 + i * cw / 3.0, DOOR_HEAD + 0.45, front + cd / 2.0)
		l.light_color = Color(1.0, 0.96, 0.88)
		l.light_energy = 0.8
		l.omni_range = 5.0
		add_child(l)
	# The tower: up past the roof by a storey, as wide as the lobby's front.
	var tw: float = minf(lobby_room.x1 - lobby_room.x0, 9.0)
	var td := 3.2
	var top := floors * SH + ROOF_T + SH * 0.9 + 1.0
	var body: Material = _m.tower
	# (The tower stands on the lobby's front wall and rises above the roof: only the part
	# above the walls is built, so the doors and the glass below stay as they are.)
	var base := floors * SH + ROOF_T
	box(Vector3(tw, top - base, td), Vector3(cx, (base + top) / 2.0, Z1 + EXT_T / 2.0 + 0.25 - td / 2.0), body, "brick")
	box(Vector3(tw + 0.3, 0.25, td + 0.3), Vector3(cx, top + 0.125, Z1 + EXT_T / 2.0 + 0.25 - td / 2.0), _m.trim, "concrete", 0.0, false)
	# Vertical glass strip up the face (photo 1's tall window), from the canopy to the sign.
	var glass := flat("hosp_glass", Color(0.32, 0.42, 0.5), 0.1, 0.55)
	box(Vector3(tw * 0.55, base - DOOR_HEAD - 1.2, 0.04), Vector3(cx, (DOOR_HEAD + 1.0 + base - 0.2) / 2.0, front + 0.03), glass, "glass", 0.0, false)
	var sign := Label3D.new()
	sign.text = "HOSPITAL"
	sign.font_size = 160
	sign.pixel_size = 0.0075 * minf(1.0, tw / 7.0)
	sign.outline_size = 0
	sign.modulate = Color(0.78, 0.1, 0.12)
	sign.position = Vector3(cx, top - 0.9, Z1 + EXT_T / 2.0 + 0.27)
	add_child(sign)
	# A blue H over the doors for the older style.
	if not modern:
		var h := Label3D.new()
		h.text = "H"
		h.font_size = 200
		h.pixel_size = 0.006
		h.outline_size = 0
		h.modulate = Color(0.15, 0.35, 0.75)
		h.position = Vector3(cx + tw / 2.0 - 0.6, base - 0.9, front + 0.04)
		add_child(h)


## The ambulance bay: a drive-through canopy in front of the ER's doors, EMERGENCY
## in red along its fascia, and an ambulance under it.
func _ambulance_bay() -> void:
	if er.is_empty():
		return
	var cx: float = (er.x0 + er.x1) / 2.0
	var front: float = Z1 + EXT_T / 2.0
	var cw: float = minf(er.x1 - er.x0 - 1.0, 13.0)
	var cd := 9.0
	var y := 4.2                       # clear for an ambulance (12 ft+)
	var metal := flat("er_canopy", Color(0.84, 0.85, 0.86), 0.45, 0.3)
	box(Vector3(cw, 0.6, cd), Vector3(cx, y + 0.3, front + cd / 2.0), metal, "sheet_metal", 0.0, false)
	for sx: float in [-1.0, 1.0]:
		for z: float in [front + cd - 0.6]:
			box(Vector3(0.45, y, 0.45), Vector3(cx + sx * (cw / 2.0 - 0.4), y / 2.0, z), _m.trim, "concrete")
	var fascia := flat("er_fascia", Color(0.95, 0.95, 0.94), 0.5)
	box(Vector3(cw, 0.9, 0.2), Vector3(cx, y + 0.45, front + cd + 0.1), fascia, "sheet_metal", 0.0, false)
	var sign := Label3D.new()
	sign.text = "EMERGENCY"
	sign.font_size = 120
	sign.pixel_size = 0.006
	sign.outline_size = 0
	sign.modulate = Color(0.82, 0.08, 0.1)
	sign.position = Vector3(cx, y + 0.45, front + cd + 0.21)
	add_child(sign)
	# The same sign on the wall over the doors.
	var s2 := sign.duplicate() as Label3D
	s2.position = Vector3(cx, minf(SH - 0.4, y - 0.6) if floors == 1 else SH - 0.35, front + 0.03)
	s2.pixel_size = 0.004
	add_child(s2)
	for i in 2:
		var l := OmniLight3D.new()
		l.position = Vector3(cx + (i - 0.5) * cw * 0.5, y - 0.2, front + cd / 2.0)
		l.light_color = Color(1.0, 0.97, 0.9)
		l.light_energy = 0.9
		l.omni_range = 7.0
		add_child(l)
	_ambulance(Vector3(cx + _rng.randf_range(-1.0, 1.0), 0.0, front + cd * 0.55))


## A box ambulance: the white box body, the red stripe, the cab in front.
func _ambulance(at: Vector3) -> void:
	var n := Node3D.new()
	n.position = at
	n.rotation_degrees.y = 180.0 if _rng.randf() < 0.5 else 0.0
	add_child(n)
	var white := flat("ambulance_white", Color(0.94, 0.94, 0.93), 0.4, 0.1)
	var red := flat("ambulance_red", Color(0.8, 0.1, 0.1), 0.45)
	var glass := flat("ambulance_glass", Color(0.15, 0.2, 0.25), 0.1, 0.4)
	var tyre := flat("tyre", Color(0.05, 0.05, 0.05), 0.9)
	box(Vector3(2.3, 2.3, 3.8), Vector3(0, 1.55, -0.8), white, "car", 0.0, true, n)
	box(Vector3(2.32, 0.3, 3.82), Vector3(0, 1.3, -0.8), red, "car", 0.0, false, n)
	box(Vector3(2.1, 1.5, 2.0), Vector3(0, 1.15, 2.1), white, "car", 0.0, true, n)
	box(Vector3(2.0, 0.65, 0.05), Vector3(0, 1.55, 3.11), glass, "glass", 0.0, false, n)
	box(Vector3(2.15, 0.6, 0.8), Vector3(0, 0.7, 3.2), white, "car", 0.0, false, n)
	box(Vector3(1.6, 0.12, 0.3), Vector3(0, 2.78, -0.2), red, "car", 0.0, false, n)          # the light bar
	for sx: float in [-1.0, 1.0]:
		for z: float in [-1.8, 2.2]:
			box(Vector3(0.3, 0.75, 0.75), Vector3(sx * 1.05, 0.38, z), tyre, "car", 0.0, false, n)
	var cross := Label3D.new()
	cross.text = "+"
	cross.font_size = 220
	cross.pixel_size = 0.006
	cross.modulate = Color(0.15, 0.35, 0.8)
	cross.rotation_degrees.y = 90.0
	cross.position = Vector3(1.17, 1.9, -0.8)
	n.add_child(cross)


## A helipad on the roof: the yellow-edged square, the H in its circle, edge lights.
func _helipad() -> void:
	var y := floors * SH + ROOF_T + 0.01
	var cx := (X0 + X1) / 2.0 + (X1 - X0) * 0.22 * -er_end
	var cz := (Z0 + Z1) / 2.0
	var size := minf(12.0, minf(X1 - X0, Z1 - Z0) - 3.0)
	if size < 8.0:
		helipad = false
		return
	box(Vector3(size, 0.02, size), Vector3(cx, y, cz), flat("helipad", Color(0.3, 0.32, 0.33), 0.8), "concrete", 0.0, false)
	var yellow := flat("helipad_yellow", Color(0.9, 0.75, 0.15), 0.6)
	var white := flat("helipad_white", Color(0.92, 0.92, 0.9), 0.6)
	for s: float in [-1.0, 1.0]:
		box(Vector3(size, 0.025, 0.3), Vector3(cx, y + 0.003, cz + s * (size / 2.0 - 0.15)), yellow, "concrete", 0.0, false)
		box(Vector3(0.3, 0.025, size), Vector3(cx + s * (size / 2.0 - 0.15), y + 0.003, cz), yellow, "concrete", 0.0, false)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = size * 0.33
	tm.outer_radius = size * 0.36
	tm.rings = 32
	tm.ring_segments = 4
	ring.mesh = tm
	ring.material_override = white
	ring.scale = Vector3(1.0, 0.02, 1.0)
	ring.position = Vector3(cx, y + 0.005, cz)
	add_child(ring)
	var hs := size * 0.3
	for s: float in [-1.0, 1.0]:
		box(Vector3(0.5, 0.025, hs), Vector3(cx + s * hs * 0.35, y + 0.006, cz), white, "concrete", 0.0, false)
	box(Vector3(hs * 0.7, 0.025, 0.5), Vector3(cx, y + 0.006, cz), white, "concrete", 0.0, false)


# ================================================================== grounds and lot

func _ground() -> void:
	floor_y = 0.0
	var site := _bounds.merge(Rect2(_bounds.position.x, Z1, _bounds.size.x, 50.0)).grow(30.0)
	box(Vector3(site.size.x, 2.0, site.size.y), Vector3(site.get_center().x, -1.0, site.get_center().y), _m.lawn, "concrete")


func _lot() -> void:
	floor_y = 0.0
	var bx0 := _bounds.position.x
	var bx1 := _bounds.end.x
	# The drive along the front (under the canopies), the walk, then the lot.
	var walk_d := 3.0
	box(Vector3(bx1 - bx0 + 4.0, 0.02, walk_d), Vector3((bx0 + bx1) / 2.0, 0.01, Z1 + walk_d / 2.0), _m.concrete, "concrete", 0.0, false)
	var drive_z := Z1 + walk_d
	var drive_d := 7.0
	box(Vector3(bx1 - bx0 + 8.0, 0.02, drive_d), Vector3((bx0 + bx1) / 2.0, 0.005, drive_z + drive_d / 2.0), _m.asphalt, "concrete", 0.0, false)
	box(Vector3(bx1 - bx0 + 4.0, 0.12, 0.2), Vector3((bx0 + bx1) / 2.0, 0.06, drive_z), flat("curb", Color(0.62, 0.62, 0.6)), "concrete", 0.0, false)
	var red := flat("fire_lane", Color(0.75, 0.12, 0.1), 0.6)
	box(Vector3(bx1 - bx0, 0.004, 0.12), Vector3((bx0 + bx1) / 2.0, 0.013, drive_z + 0.25), red, "concrete", 0.0, false)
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
			if ri == 0 and absf(cx - entry.x) < sw * 1.1:
				box(Vector3(sw - 0.2, 0.004, 5.2), Vector3(cx, 0.012, z0 + 2.65), blue, "concrete", 0.0, false)
				continue
			if _rng.randf() < 0.5:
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
	# The monument sign by the drive, the flag by the doors.
	var mx: float = lot_rect.end.x - 3.0 if er_end < 0.0 else lot_rect.position.x + 3.0
	var mz := lot_z - 0.9
	box(Vector3(3.6, 1.2, 0.5), Vector3(mx, 0.6, mz), _m.brick, "brick")
	box(Vector3(3.8, 0.1, 0.6), Vector3(mx, 1.25, mz), _m.trim, "concrete", 0.0, false)
	var l := Label3D.new()
	l.text = hospital_name
	l.font_size = 48
	l.pixel_size = 0.0035
	l.outline_size = 0
	l.modulate = Color(0.75, 0.1, 0.12) if modern else Color(0.95, 0.95, 0.92)
	l.position = Vector3(mx, 0.7, mz + 0.26)
	add_child(l)
	var fx: float = entry.x + (8.0 if er_end < 0.0 else -8.0)
	cylinder(0.07, 10.0, Vector3(fx, 5.0, Z1 + 1.6), flat("flagpole", Color(0.85, 0.86, 0.88), 0.3, 0.7), "steel")
	var flag := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(1.6, 1.0, 0.01)
	flag.mesh = fm
	flag.material_override = _m.flag
	flag.position = Vector3(fx + 0.85, 9.4, Z1 + 1.6)
	add_child(flag)


func spawn_candidates() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var x := lot_rect.position.x + 1.5
	while x < lot_rect.end.x - 1.0:
		for dz in [6.5, 9.0, 23.0, 25.0]:
			out.append(Vector3(x, 0.0, lot_z + dz))
		x += 2.0
	return out


# ================================================================== materials

func _img_panel(c: Color) -> Image:
	## Metal / EIFS panels 4 x 2 ft with dark joints (one repeat 8 x 4 ft).
	var img := Image.create(4, 4, false, Image.FORMAT_RGB8)
	img.fill(c)
	img.set_meta("hi", func(px: int) -> Image: return hi_blocks(px, c, c.darkened(0.22), 2, 2, 0.0, 1.0 / 128.0, 0.006, false, 0.035, 0, 77))
	return img


func _materials() -> void:
	super()
	if modern:
		var pc: Array = [Color(0.92, 0.92, 0.9), Color(0.9, 0.9, 0.88), Color(0.86, 0.87, 0.88)]
		var c: Color = pc[_rng.randi() % pc.size()]
		_m.brick = textured("hosp_panel_%s" % c.to_html(), _img_panel(c), 2.44, 0.7)
		_m.tower = _m.brick
	else:
		_m.brick = textures.pick_named("exterior/brick", ["tan", "roman_buff", "cream"], [_m.brick], _rng)
		_m.tower = textured("hosp_tower_panel", _img_panel(Color(0.9, 0.9, 0.88)), 2.44, 0.7)
	_m.trim = flat("hosp_trim", Color(0.85, 0.86, 0.86), 0.6)
	var stucco_b := flat("hosp_stucco", Color(0.92, 0.91, 0.88), 0.9)
	_m.stucco = textures.pick("exterior/stucco", [stucco_b], _rng)
	# Inside: pale hospital paints, white utility walls, tile in surgery.
	_paints = []
	for c: Color in [Color(0.9, 0.9, 0.86), Color(0.84, 0.88, 0.86), Color(0.86, 0.86, 0.9), Color(0.92, 0.88, 0.8), Color(0.82, 0.86, 0.9), Color(0.88, 0.9, 0.84)]:
		_paints.append(flat("hosp_paint_%s" % c.to_html(), c, 0.85))
	_m.hall_paint = _paints[_rng.randi() % _paints.size()]
	_m.white_wall = flat("hosp_white", Color(0.93, 0.93, 0.92), 0.8)
	var feature := [Color(0.25, 0.5, 0.55), Color(0.3, 0.42, 0.6), Color(0.62, 0.55, 0.45), Color(0.45, 0.55, 0.42)]
	var fc: Color = feature[_rng.randi() % feature.size()]
	_m.lobby_wall = flat("hosp_feature_%s" % fc.to_html(), fc, 0.8) if _rng.randf() < 0.5 else _m.hall_paint
	# The hospital's own textures (make_more_textures.py), on their own dice so the
	# layout rolls stay the same: linen wallcovering in the halls and some rooms; a
	# slat, ledge-stone or birch feature wall in the lobby.
	var look := RandomNumberGenerator.new()
	look.seed = hash([layout_seed, "hospital look"])
	for f: String in textures.files("walls"):
		if f.get_file().contains("hosp_wallcover"):
			_paints.append(textures.material_for(f, "walls"))
	if look.randf() < 0.45:
		_m.hall_paint = textures.pick_named("walls", ["hosp_wallcover"], [_m.hall_paint], look)
	if look.randf() < 0.6:
		_m.lobby_wall = textures.pick_named("walls", ["hosp_feature"], [_m.lobby_wall], look)
	_m.or_wall = textures.pick_named("walls/tile", ["white", "ceramic"], [_m.wall_tile], _rng)
	_m.lobby_floor = textures.pick_named("floors/terrazzo", ["cream", "grey", "black_white"], [_m.hall_floor], _rng) if _rng.randf() < 0.5 \
		else textures.pick_named("floors/tile", ["porcelain"], [_m.tile], _rng)
	_m.sheet_vinyl = textures.pick_named("floors/vinyl", ["sheet_vinyl", "speckle", "cream", "mint"], [_m.vct], _rng)
	_m.epoxy = textures.pick_named("floors/tile", ["epoxy"], [flat("epoxy_grey", Color(0.68, 0.7, 0.7), 0.4)], _rng)
	_m.patient_floor = textures.pick_named("floors/wood", ["lvp"], [_m.vct], _rng) if _rng.randf() < 0.5 else _m.sheet_vinyl
	_m.act = textures.pick_named("ceilings", ["act"], [_m.act], _rng)


# ================================================================== furniture

func _furnish_room(r: Dictionary) -> void:
	match r.kind:
		"corridor": _hosp_corridor(r)
		"lobby": _hosp_lobby(r)
		"er_waiting": _er_waiting(r)
		"emergency": _emergency(r)
		"patient_room": _patient_room(r)
		"physical_therapy": _physical_therapy(r)
		"mri": _mri_room(r)
		"morgue": _morgue(r)
		"records": _records(r)
		"on_call": _on_call(r)
		"dialysis": _dialysis(r)
		"newborn_nursery": _newborn_nursery(r)
		"icu": _icu(r)
		"nurse_station": _station(r)
		"operating_room": _operating_room(r)
		"pacu": _pacu(r)
		"imaging": _ct_room(r)
		"xray": _xray_room(r)
		"lab": _hosp_lab(r)
		"sterile", "clean_utility", "soiled_utility": _utility(r)
		"pharmacy": _pharmacy(r)
		"admitting", "office": _hosp_office(r)
		"gift_shop": _gift_shop(r)
		"chapel": _chapel(r)
		"staff_lounge", "family_lounge": _hosp_lounge(r)
		"restroom": _restroom(r)
		"janitor", "storage": _closet(r)
		"cafeteria": _cafeteria(r)
		"commons": _hosp_atrium(r)
		"kitchen": _kitchen(r)


func _door_side(r: Dictionary) -> String:
	for side: String in ["zmin", "zmax", "xmin", "xmax"]:
		if r.openings.any(func(o): return o.side == side and o.kind != "window"):
			return side
	return "zmin"


func _hosp_corridor(r: Dictionary) -> void:
	# A wing's corridor runs along z; the block's (and the courtyard block's) along x.
	var along_z: bool = (r.z1 - r.z0) > (r.x1 - r.x0)
	var sides: Array = ["xmin", "xmax"] if along_z else ["zmin", "zmax"]
	var ends: Array = ["zmin", "zmax"] if along_z else ["xmin", "xmax"]
	var lo: float = r.z0 if along_z else r.x0
	var hi: float = r.z1 if along_z else r.x1
	var mid: float = (r.x0 + r.x1) / 2.0 if along_z else (r.z0 + r.z1) / 2.0
	for o: Dictionary in r.openings:
		if o.kind == "open" and o.w < 2.5 and o.w > 1.5:
			_hang_on(r, o.side, "exit_sign", 0.4, o.c, [], true)
	for side in ends:
		if not _doors_on(r, side).is_empty():
			_hang_on(r, side, "exit_sign", 0.4, mid, [], true)
	var x: float = lo + _rng.randf_range(2.0, 4.0)
	while x < hi - 2.0:
		var side: String = sides[0] if _rng.randf() < 0.5 else sides[1]
		if not _hang_on(r, side, "hand_sanitizer", 0.2, x):
			_hang_on(r, _opposite(side), "fire_extinguisher", 0.35, x)
		x += _rng.randf_range(6.0, 10.0)
	_hang_on(r, sides[1], "clock", 0.4, _rng.randf_range(lo + 2.0, hi - 2.0))
	if (r.floor > 0 or floors == 1) and not r.has("wing"):
		for _t in 2:
			if _hang_on(r, "zmin", "elevator_doors", 1.1, _rng.randf_range(r.x0 + 3.0, r.x1 - 3.0)):
				break
	# Things parked along the walls.
	var parked := ["wheelchair", "gurney", "med_cart", "iv_pole", "crash_cart"]
	_shuffle(parked)
	for fn: String in parked.slice(0, _rng.randi_range(2, 4)):
		var dims: Vector2 = {"wheelchair": Vector2(0.65, 0.75), "gurney": Vector2(2.0, 0.75), "med_cart": Vector2(0.8, 0.55),
			"iv_pole": Vector2(0.35, 0.35), "crash_cart": Vector2(0.75, 0.55)}[fn]
		_place(r, fn, dims.x, dims.y, {sides = sides})


func _hosp_lobby(r: Dictionary) -> void:
	var inner := _inner(r)
	var cx := inner.get_center().x
	# The information desk across from the doors, back toward the corridor.
	_place(r, "reception_counter", minf(3.6, inner.size.x - 3.0), 0.9, {at = Rect2(cx - 1.8, inner.get_center().y - 0.2, minf(3.6, inner.size.x - 3.0), 0.9), rot = 180.0, tries = 1})
	for side: String in ["xmin", "xmax"]:
		_place(r, "lobby_seats", 2.3, 0.8, {sides = [side]})
		_place(r, "lobby_seats", 1.6, 0.8, {sides = [side]})
	_place(r, "plant", 0.6, 0.6, {corner = true})
	_place(r, "plant", 0.6, 0.6, {corner = true})
	_place(r, "brochure_rack", 0.6, 0.3, {sides = ["xmin", "xmax"]})
	_place(r, "wheelchair", 0.65, 0.75, {sides = ["zmax"]})
	_place(r, "coffee_bar", 1.4, 0.6, {sides = ["xmin", "xmax"]})
	for side: String in ["xmin", "xmax"]:
		var sp := _side_span(r, side)
		_hang_on(r, side, "wall_art", 1.2, (sp.x + sp.y) / 2.0)
	_hang_on(r, "zmin", "wall_tv", 1.2, cx + _rng.randf_range(-2.0, 2.0))
	_hang_on(r, "zmax", "security_camera", 0.3, inner.position.x + 0.5)


func _er_waiting(r: Dictionary) -> void:
	var board := _board_side(r, ["xmin", "xmax", "zmin", "zmax"])
	_grid_of(r, board, "waiting_chairs", 2.3, 0.6, 2.8, 1.6, 2.0, 1.0, 0.8)
	_place(r, "reception_counter", 2.4, 0.9, {sides = [board]})
	_place(r, "vending_machine", 0.95, 0.85, {tall = true})
	_place(r, "water_cooler", 0.35, 0.35, {corner = true})
	_place(r, "plant", 0.5, 0.5, {corner = true})
	_place(r, "wheelchair", 0.65, 0.75)
	_hang_on(r, _opposite(board), "wall_tv", 1.2, _across_mid(r, _opposite(board)))
	_hang_on(r, board, "hand_sanitizer", 0.2, _across_mid(r, board) + 1.6)


## The emergency department: curtained bays down the back and the end wall, the
## nurses' station in the middle, the trauma bay by the ambulance doors.
func _emergency(r: Dictionary) -> void:
	var inner := _inner(r)
	var end_side := "xmin" if er_end < 0.0 else "xmax"
	# Bays along the back wall (zmin).
	var n := int((inner.size.x - 1.0) / BAY)
	var bx0 := inner.get_center().x - n * BAY / 2.0
	for i in n:
		var c := bx0 + (i + 0.5) * BAY
		_place(r, "hospital_bed", 1.0, 2.2, {at = _against(r, "zmin", c - 0.5, c + 0.5, 2.2), rot = ROT.zmin, tries = 1})
		_hang_on(r, "zmin", "headwall", 1.1, c, [], true)
		_place(r, "vitals_monitor", 0.45, 0.45, {at = _against(r, "zmin", c + 0.75, c + 1.2, 0.45), rot = ROT.zmin, tries = 1})
		if i < n:
			var cxx := bx0 + (i + 1) * BAY
			if i < n - 1:
				_place(r, "privacy_curtain", 2.6, 0.05, {at = Rect2(cxx - 0.025, inner.position.y + 0.1, 0.05, 2.6), rot = 90.0, tries = 1})
		# The front curtain, drawn back to one side of the bay.
		var fw := (BAY - 0.2) * 0.4
		var fx := c - (BAY - 0.2) / 2.0 if i % 2 == 0 else c + (BAY - 0.2) / 2.0 - fw
		_place(r, "privacy_curtain", fw, 0.05, {at = Rect2(fx, inner.position.y + 2.75, fw, 0.05), rot = 0.0, tries = 1})
	# The nurses' station in the middle of the floor.
	var sw := minf(4.5, inner.size.x * 0.35)
	var sc := Vector2(inner.get_center().x, inner.get_center().y + 1.6)
	_place(r, "nurse_station", sw, 2.0, {at = Rect2(sc.x - sw / 2.0, sc.y - 1.0, sw, 2.0), rot = 180.0, tries = 1})
	_place(r, "crash_cart", 0.75, 0.55, {sides = [end_side]})
	_place(r, "gurney", 0.75, 2.0, {sides = ["zmax"]})
	_place(r, "gurney", 0.75, 2.0, {sides = ["zmax", end_side]})
	_place(r, "wheelchair", 0.65, 0.75, {sides = ["zmax"]})
	_place(r, "med_cart", 0.8, 0.55, {sides = [end_side]})
	_place(r, "iv_pole", 0.35, 0.35)
	_hang_on(r, end_side, "whiteboard_small", 1.8, inner.get_center().y)
	_hang_on(r, "zmax", "hand_sanitizer", 0.2, inner.position.x + 1.0)
	_hang_on(r, "zmax", "security_camera", 0.3, inner.end.x - 0.6)


func _patient_room(r: Dictionary) -> void:
	match r.get("variant", "private"):
		"semi":
			_semi_private(r)
			return
		"pediatric":
			_peds_room(r)
			return
		"maternity":
			_maternity_room(r)
			return
	var door := _door_side(r)
	# The bed's head against a side wall (not the door's, not the window's).
	var sides: Array = ["xmin", "xmax"] if door in ["zmin", "zmax"] else ["zmin", "zmax"]
	var side: String = sides[_rng.randi() % 2]
	var sp := _side_span(r, side)
	var t := (sp.x + sp.y) / 2.0 + (0.4 if door == "zmin" else -0.4) * (1.0 if side in ["xmin", "xmax"] else 0.0)
	if _place(r, "hospital_bed", 1.0, 2.2, {at = _against(r, side, t - 0.5, t + 0.5, 2.2), rot = ROT[side], tries = 1}).is_empty():
		_place(r, "hospital_bed", 1.0, 2.2, {sides = [side, _opposite(side)]})
	_hang_on(r, side, "headwall", 1.2, t, [], true)
	_place(r, "vitals_monitor", 0.45, 0.45, {at = _against(r, side, t + 0.7, t + 1.15, 0.45), rot = ROT[side], tries = 1})
	_place(r, "iv_pole", 0.35, 0.35, {at = _against(r, side, t - 1.15, t - 0.8, 0.35), rot = ROT[side], tries = 1})
	_place(r, "overbed_table", 0.9, 0.45)
	_place(r, "visitor_chair", 0.65, 0.7, {sides = [_opposite(door)]})
	_place(r, "wardrobe", 0.9, 0.6, {sides = [door, _opposite(side)], tall = true})
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})
	if _rng.randf() < 0.3:
		_place(r, "balloons", 0.4, 0.3, {corner = true})
	_hang_on(r, _opposite(side), "wall_tv", 1.0, t)
	_hang_on(r, door, "hand_sanitizer", 0.2, (_side_span(r, door).x + _side_span(r, door).y) / 2.0 + 1.0)
	_hang_on(r, _opposite(side), "whiteboard_small", 0.9, t + 1.4)


## Two beds along the wall away from the door, a curtain between them.
func _semi_private(r: Dictionary) -> void:
	var door := _door_side(r)
	var back := _opposite(door)
	var sp := _side_span(r, back)
	var mid := (sp.x + sp.y) / 2.0
	for s in [-1.0, 1.0]:
		var c: float = mid + s * 1.05
		_place(r, "hospital_bed", 1.0, 2.2, {at = _against(r, back, c - 0.5, c + 0.5, 2.2), rot = ROT[back], tries = 1})
		_hang_on(r, back, "headwall", 1.0, c, [], true)
		_place(r, "iv_pole", 0.35, 0.35, {at = _against(r, back, c + s * 0.75 - 0.175, c + s * 0.75 + 0.175, 0.35), rot = ROT[back], tries = 1})
	var inner := _inner(r)
	var cl: Rect2
	match back:
		"zmin": cl = Rect2(mid - 0.025, inner.position.y + 0.1, 0.05, 2.4)
		"zmax": cl = Rect2(mid - 0.025, inner.end.y - 2.5, 0.05, 2.4)
		"xmin": cl = Rect2(inner.position.x + 0.1, mid - 0.025, 2.4, 0.05)
		_: cl = Rect2(inner.end.x - 2.5, mid - 0.025, 2.4, 0.05)
	_place(r, "privacy_curtain", 2.4, 0.05, {at = cl, rot = 90.0 if back in ["zmin", "zmax"] else 0.0, tries = 1})
	_place(r, "vitals_monitor", 0.45, 0.45)
	for i in 2:
		_place(r, "visitor_chair", 0.65, 0.7)
	_place(r, "wardrobe", 0.9, 0.6, {sides = [door], tall = true})
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})
	_hang_on(r, door, "hand_sanitizer", 0.2, (_side_span(r, door).x + _side_span(r, door).y) / 2.0 + 1.0)


func _peds_room(r: Dictionary) -> void:
	var door := _door_side(r)
	var sides: Array = ["xmin", "xmax"] if door in ["zmin", "zmax"] else ["zmin", "zmax"]
	var side: String = sides[_rng.randi() % 2]
	var sp := _side_span(r, side)
	var t := (sp.x + sp.y) / 2.0
	if _place(r, "peds_crib", 0.9, 1.6, {at = _against(r, side, t - 0.45, t + 0.45, 1.6), rot = ROT[side], tries = 1}).is_empty():
		_place(r, "peds_crib", 0.9, 1.6, {sides = [side, _opposite(side)]})
	_hang_on(r, side, "headwall", 1.0, t, [], true)
	_place(r, "iv_pole", 0.35, 0.35)
	_place(r, "visitor_chair", 0.65, 0.7)
	_place(r, "toy_box", 0.7, 0.4)
	_hang_on(r, _opposite(side), "mural", minf(2.4, sp.y - sp.x - 0.8), t)
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})
	if _rng.randf() < 0.6:
		_place(r, "balloons", 0.4, 0.3, {corner = true})


## Labor and delivery: the bed, the baby warmer, a bassinet, the monitor, a chair for the partner.
func _maternity_room(r: Dictionary) -> void:
	var door := _door_side(r)
	var sides: Array = ["xmin", "xmax"] if door in ["zmin", "zmax"] else ["zmin", "zmax"]
	var side: String = sides[_rng.randi() % 2]
	var sp := _side_span(r, side)
	var t := (sp.x + sp.y) / 2.0
	if _place(r, "hospital_bed", 1.0, 2.2, {at = _against(r, side, t - 0.5, t + 0.5, 2.2), rot = ROT[side], tries = 1}).is_empty():
		_place(r, "hospital_bed", 1.0, 2.2, {sides = [side, _opposite(side)]})
	_hang_on(r, side, "headwall", 1.2, t, [], true)
	_place(r, "infant_warmer", 0.8, 0.6, {tall = true})
	_place(r, "bassinet", 0.5, 0.8)
	_place(r, "vitals_monitor", 0.45, 0.45)
	_place(r, "visitor_chair", 0.65, 0.7)
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})
	if _rng.randf() < 0.5:
		_place(r, "balloons", 0.4, 0.3, {corner = true})


func _physical_therapy(r: Dictionary) -> void:
	if _place(r, "parallel_bars", 3.0, 0.9, {center = true}).is_empty():
		_place(r, "parallel_bars", 3.0, 0.9)
	for i in _rng.randi_range(2, 3):
		_place(r, "treatment_table", 1.9, 0.75)
	for i in _rng.randi_range(1, 2):
		_place(r, "exercise_bike", 0.5, 1.1)
	if _inner(r).get_area() > 30.0:
		_place(r, "therapy_stairs", 2.4, 0.9)
	_place(r, "wheelchair", 0.65, 0.95)
	_place(r, "storage_cabinet", 0.9, 0.45, {tall = true, corner = true})
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})


func _mri_room(r: Dictionary) -> void:
	var door := _door_side(r)
	_place(r, "mri_machine", 2.0, 3.6, {sides = [_opposite(door)]})
	_place(r, "storage_cabinet", 0.9, 0.45, {tall = true, corner = true})
	_place(r, "gurney", 0.75, 2.0)
	_hang_on(r, door, "hand_sanitizer", 0.2, (_side_span(r, door).x + _side_span(r, door).y) / 2.0 + 1.0)


func _morgue(r: Dictionary) -> void:
	var door := _door_side(r)
	_place(r, "morgue_cooler", minf(3.2, maxf(_side_span(r, _opposite(door)).y - _side_span(r, _opposite(door)).x - 0.8, 1.6)), 0.9, {sides = [_opposite(door)], tall = true})
	_place(r, "autopsy_table", 2.1, 0.8, {center = true})
	_place(r, "gurney", 0.75, 2.0)
	_place(r, "instrument_table", 0.8, 0.5)
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})


func _records(r: Dictionary) -> void:
	for i in _rng.randi_range(3, 5):
		_place(r, "chart_shelves", _rng.randf_range(1.2, 1.8), 0.4, {tall = true})
	_place(r, "filing_cabinet", 0.5, 0.65, {tall = true, corner = true})
	_place(r, "teacher_desk", 1.4, 1.2)
	_place(r, "copier", 0.9, 0.65)


func _on_call(r: Dictionary) -> void:
	_place(r, "on_call_bed", 0.95, 2.0, {corner = true})
	_place(r, "teacher_desk", 1.2, 1.1)
	_place(r, "wardrobe", 0.9, 0.6, {tall = true})
	_place(r, "microwave", 0.5, 0.4)
	_hang_on(r, _door_side(r), "clock", 0.4, (_side_span(r, _door_side(r)).x + _side_span(r, _door_side(r)).y) / 2.0)


func _dialysis(r: Dictionary) -> void:
	for i in _rng.randi_range(3, 5):
		_place(r, "dialysis_chair", 1.4, 1.0)
	_place(r, "med_cart", 0.8, 0.55)
	_place(r, "crash_cart", 0.75, 0.55, {corner = true})


func _newborn_nursery(r: Dictionary) -> void:
	var inner := _inner(r)
	var n := clampi(int(inner.get_area() / 3.0), 4, 10)
	for i in n:
		_place(r, "bassinet", 0.5, 0.8)
	_place(r, "infant_warmer", 0.8, 0.6, {tall = true})
	_place(r, "visitor_chair", 0.65, 0.7)
	_place(r, "storage_cabinet", 0.9, 0.45, {tall = true, corner = true})
	_hang_on(r, _opposite(_door_side(r)), "mural", minf(2.4, inner.size.x - 1.0), inner.get_center().x)


func _icu(r: Dictionary) -> void:
	var door := _door_side(r)
	var back := _opposite(door)
	var inner := _inner(r)
	var span := _side_span(r, back)
	var n := maxi(1, int((span.y - span.x - 0.6) / 3.4))
	var a0 := (span.x + span.y) / 2.0 - n * 3.4 / 2.0
	for i in n:
		var c := a0 + (i + 0.5) * 3.4
		_place(r, "hospital_bed", 1.0, 2.2, {at = _against(r, back, c - 0.5, c + 0.5, 2.2), rot = ROT[back], tries = 1})
		_hang_on(r, back, "headwall", 1.2, c, [], true)
		_place(r, "vitals_monitor", 0.45, 0.45, {at = _against(r, back, c + 0.75, c + 1.2, 0.45), rot = ROT[back], tries = 1})
		_place(r, "iv_pole", 0.35, 0.35, {at = _against(r, back, c - 1.2, c - 0.85, 0.35), rot = ROT[back], tries = 1})
		if i < n - 1:
			var cx := a0 + (i + 1) * 3.4
			var y0: float = inner.end.y - 2.7 if back == "zmax" else inner.position.y + 0.1
			_place(r, "privacy_curtain", 2.6, 0.05, {at = Rect2(cx - 0.025, y0, 0.05, 2.6), rot = 90.0, tries = 1})
	_place(r, "nurse_station", 3.0, 1.6, {sides = [door]})
	_place(r, "crash_cart", 0.75, 0.55, {corner = true})
	_place(r, "med_cart", 0.8, 0.55)


func _station(r: Dictionary) -> void:
	var inner := _inner(r)
	var w := inner.size.x - 1.6
	var front := _door_side(r)       # the side open to the corridor
	var z: float = inner.end.y - 1.2 - 2.0 if front == "zmax" else inner.position.y + 1.2
	_place(r, "nurse_station", w, 2.0, {at = Rect2(inner.position.x + 0.8, z, w, 2.0), rot = 0.0 if front == "zmax" else 180.0, tries = 1})
	var back := _opposite(front)
	_place(r, "filing_cabinet", 0.5, 0.65, {sides = [back], tall = true})
	_place(r, "med_cart", 0.8, 0.55, {sides = [back]})
	_place(r, "storage_cabinet", 0.9, 0.45, {sides = [back], tall = true})
	_place(r, "copier", 0.9, 0.65, {sides = ["xmin", "xmax"]})
	_hang_on(r, back, "whiteboard_small", 2.0, inner.get_center().x)
	_hang_on(r, back, "clock", 0.4, inner.get_center().x + 1.6)


func _operating_room(r: Dictionary) -> void:
	var inner := _inner(r)
	var c := inner.get_center()
	var long_z := inner.size.y >= inner.size.x
	var rot := 90.0 if not long_z else 0.0
	var tw := 0.6
	var tl := 2.0
	var rect := Rect2(c.x - tw / 2.0, c.y - tl / 2.0, tw, tl) if long_z else Rect2(c.x - tl / 2.0, c.y - tw / 2.0, tl, tw)
	_place(r, "operating_table", tw, tl, {at = rect, rot = rot, tries = 1})
	var lamp := Node3D.new()
	lamp.position = Vector3(c.x, r.floor * SH, c.y)
	lamp.rotation_degrees.y = rot
	add_child(lamp)
	_f.call("surgical_light", lamp, 1.2, CEIL)
	_place(r, "anesthesia_machine", 0.8, 0.7, {sides = ["xmin", "xmax", "zmin", "zmax"]})
	_place(r, "instrument_table", 1.2, 0.6)
	_place(r, "instrument_table", 0.9, 0.5)
	_place(r, "crash_cart", 0.75, 0.55, {corner = true})
	_place(r, "storage_cabinet", 0.9, 0.45, {tall = true})
	_place(r, "storage_cabinet", 0.9, 0.45, {tall = true})
	_place(r, "sink_counter", 1.8, 0.6, {sides = [_door_side(r)]})
	var board := _opposite(_door_side(r))
	_hang_on(r, board, "wall_tv", 1.2, _across_mid(r, board))
	_hang_on(r, board, "clock", 0.4, _across_mid(r, board) + 1.4)


func _pacu(r: Dictionary) -> void:
	var door := _door_side(r)
	var back := _opposite(door)
	var span := _side_span(r, back)
	var n := maxi(1, int((span.y - span.x - 0.6) / 2.8))
	var a0 := (span.x + span.y) / 2.0 - n * 2.8 / 2.0
	for i in n:
		var c := a0 + (i + 0.5) * 2.8
		_place(r, "gurney", 0.75, 2.0, {at = _against(r, back, c - 0.375, c + 0.375, 2.0), rot = ROT[back], tries = 1})
		_place(r, "vitals_monitor", 0.45, 0.45, {at = _against(r, back, c + 0.6, c + 1.05, 0.45), rot = ROT[back], tries = 1})
		_hang_on(r, back, "headwall", 1.0, c, [], true)
	_place(r, "nurse_station", 2.6, 1.4, {sides = [door]})
	_place(r, "crash_cart", 0.75, 0.55, {corner = true})
	_place(r, "iv_pole", 0.35, 0.35)


func _ct_room(r: Dictionary) -> void:
	var inner := _inner(r)
	var c := inner.get_center()
	var back := _opposite(_door_side(r))
	_place(r, "ct_scanner", 2.2, 3.6, {at = _against(r, back, (_side_span(r, back).x + _side_span(r, back).y) / 2.0 - 1.1 + 0.8, (_side_span(r, back).x + _side_span(r, back).y) / 2.0 + 1.1 + 0.8, 3.6), rot = ROT[back], tries = 1})
	_place(r, "desk", 1.5, 1.3, {sides = ["xmin", "xmax"]})
	_place(r, "storage_cabinet", 0.9, 0.45, {tall = true})
	_place(r, "gurney", 0.75, 2.0, {sides = [_door_side(r)]})


func _xray_room(r: Dictionary) -> void:
	_place(r, "xray_machine", 0.9, 2.2, {center = true})
	_place(r, "desk", 1.4, 1.2)
	_place(r, "storage_cabinet", 0.9, 0.45, {tall = true})
	_place(r, "wheelchair", 0.65, 0.75)


func _hosp_lab(r: Dictionary) -> void:
	for i in 3:
		_place(r, "lab_analyzer", 1.8, 0.7)
	_place(r, "lab_fridge", 0.75, 0.7, {tall = true})
	_place(r, "lab_fridge", 0.75, 0.7, {tall = true})
	if r.x1 - r.x0 > 5.5 and r.z1 - r.z0 > 5.0:
		_place(r, "lab_bench", 3.0, 1.4, {center = true})
	_place(r, "sink_counter", 1.6, 0.6)
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})
	_hang_on(r, "xmin", "sharps_box", 0.3, (r.z0 + r.z1) / 2.0)


func _utility(r: Dictionary) -> void:
	var board := _board_side(r, ["xmin", "xmax", "zmin", "zmax"])
	_grid_of(r, board, "shelving", 1.2, 0.45, 1.3, 1.6, 1.2, 1.2, 0.8)
	if r.kind == "sterile":
		_place(r, "sterilizer", 1.2, 0.9, {tall = true})
	if r.kind == "soiled_utility":
		_place(r, "utility_sink", 0.8, 0.6)
	_place(r, "med_cart", 0.8, 0.55)
	_place(r, "boxes", 0.6, 0.5)


func _pharmacy(r: Dictionary) -> void:
	var door := _door_side(r)
	_place(r, "reception_counter", 2.6, 0.9, {sides = [door]})
	var back := _opposite(door)
	_grid_of(r, back, "shelving", 1.2, 0.45, 1.3, 1.6, 2.6, 0.8, 0.8)
	_place(r, "lab_fridge", 0.75, 0.7, {tall = true})
	_place(r, "desk", 1.4, 1.2)
	_place(r, "waiting_chairs", 1.8, 0.55, {sides = [door]})


func _hosp_office(r: Dictionary) -> void:
	var board := _board_side(r, ["xmin", "xmax", "zmin", "zmax"])
	_place(r, "executive_desk", minf(1.5, _across_len(r, board) - 1.4), 2.3, {sides = [board]})
	if r.kind == "admitting":
		_place(r, "desk", 1.5, 1.3)
		_place(r, "waiting_chairs", 1.8, 0.55)
		_place(r, "wheelchair", 0.65, 0.75, {corner = true})
	_place(r, "filing_cabinet", 0.5, 0.65, {tall = true})
	_place(r, "bookshelf", 1.0, 0.35, {tall = true})
	_place(r, "plant", 0.5, 0.5, {corner = true})
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})
	var sp := _side_span(r, _opposite(board))
	_hang_on(r, _opposite(board), "wall_art", 1.0, (sp.x + sp.y) / 2.0)


func _gift_shop(r: Dictionary) -> void:
	var door := _door_side(r)
	_place(r, "reception_counter", 1.8, 0.9, {sides = [door, "xmin", "xmax"]})
	for i in 3:
		_place(r, "gift_rack", 1.6, 0.5, {sides = ["xmin", "xmax", _opposite(door)]})
	if r.x1 - r.x0 > 5.5:
		_place(r, "gift_rack", 1.6, 0.5, {center = true})
	_place(r, "balloons", 0.4, 0.3, {corner = true})
	_place(r, "balloons", 0.4, 0.3, {corner = true})
	_place(r, "plant", 0.5, 0.5, {corner = true})


func _chapel(r: Dictionary) -> void:
	var door := _door_side(r)
	var front := _opposite(door)
	_place(r, "altar", 1.6, 0.7, {at = _against(r, front, _across_mid(r, front) - 0.8, _across_mid(r, front) + 0.8, 0.7), rot = ROT[front], tries = 1})
	_grid_of(r, front, "pew", 2.4, 0.8, 2.9, 1.2, 2.2, 1.4, 0.9)
	_place(r, "plant", 0.5, 0.5, {sides = [front], corner = true})
	_place(r, "plant", 0.5, 0.5, {sides = [front], corner = true})
	_hang_on(r, front, "wall_art", 1.0, _across_mid(r, front))


func _hosp_lounge(r: Dictionary) -> void:
	_place(r, "sofa", 1.8, 0.9)
	_place(r, "round_table", 1.4, 1.4, {center = true})
	_place(r, "counter", 2.2, 0.65, {args = [true, true]})
	_place(r, "fridge", 0.8, 0.75, {tall = true})
	if r.x1 - r.x0 > 4.4:
		_place(r, "vending_machine", 0.95, 0.85, {tall = true})
	_place(r, "water_cooler", 0.35, 0.35, {corner = true})
	_place(r, "plant", 0.5, 0.5, {corner = true})
	var board := _board_side(r, ["xmin", "xmax"])
	_hang_on(r, board, "wall_tv", 1.0, _across_mid(r, board))
	_hang_on(r, _opposite(board), "bulletin_board", 1.2, _across_mid(r, _opposite(board)))
