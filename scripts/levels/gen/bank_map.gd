class_name BankMap
extends SchoolMap
## A generated bank branch, different every load: 1-3 storeys, an old
## neoclassical bank (limestone, a columned portico up a flight of steps, a
## two-storey marble banking hall with brass teller cages and chandeliers) or a
## modern branch (brick with a white stucco entry tower and a glass vestibule,
## an open teller line, carpet and lay-in ceilings), most with a drive-up
## canopy on one end. A parking lot out front where you start. 5-14 occupants.
##
## Plan (x along the building, +z toward the parking lot), reusing the school's
## double-loaded corridor:
##   front row  z in [CW/2, Z1]     ground floor: the banking hall (teller line
##                                  across its back), offices either side, the
##                                  drive-up teller at the drive end
##   corridor   z in [-CW/2, CW/2]  staff corridor; the hall's staff door is
##                                  behind the teller line
##   back row   z in [Z0, -CW/2]    teller work room, the vault (round door),
##                                  cash room, break room, restrooms, IT, janitor;
##                                  stairs at both ends (2+ storeys)
##   upstairs   offices, conference / boardroom, open office, records; in a
##              classic bank the hall is two storeys tall and the upstairs
##              corridor is a gallery looking down into it
## Or the vault in the middle: two staff corridors round a core that holds the vault, the cash
## room and the teller work room, so you can come at it from any side. Or, in a bigger old
## bank, the same round a light court: a hall open to a skylight, the upstairs corridors
## looking down into it. See _plan_ring_bank.
## Sizes from bank design references: branches 2,400-3,500 sq ft (old ones far
## bigger), teller counters 42 in, vaults 14 x 14-16 ft x 8 ft, drive-up lanes
## 10 ft+ with the tube pedestals on islands, 3-4 cars stacked per lane.

const BANK_ID := "bank"
const PLINTH := 0.75             ## A classic bank's floor stands 2 ft 6 in above grade (5 steps).
const VEST_W := 3.8              ## Modern glass vestibule, 12 ft 6 in wide,
const VEST_D := 2.6              ## 8 ft 6 in deep.
const PORTICO_D := 3.2           ## Classic portico, 10 ft 6 in deep.
const LANE_W := 3.2              ## Drive-up lane, 10 ft 6 in.
const ISLAND_W := 0.9
const BEHIND := 2.0              ## Tellers' aisle behind the counter.
const COUNTER_D := 0.75
const CLASSIC_NAMES := ["FIRST NATIONAL BANK", "MERCHANTS SAVINGS BANK", "CITIZENS BANK & TRUST", "FARMERS STATE BANK", "UNION TRUST COMPANY", "PEOPLES SAVINGS BANK"]
const MODERN_NAMES := ["COMMUNITY BANK", "HERITAGE BANK", "SUMMIT BANK", "RIVERSIDE BANK", "KEYSTONE BANK", "PIONEER BANK"]

## Rooms some spare ones become (own dice after the rows are laid out: the building is the same).
const BACK_ROOMS := {security_office = "Security office", coin_room = "Coin room", viewing_room = "Safe-deposit viewing",
	wealth_office = "Wealth management", mail_room = "Mail room"}
const VAULTS := {gold = 45, cash = 25, art = 15, coins = 15}
var classic := false
var bank_name := ""
var drive_lanes := 0             ## 0: no drive-up.
var drive_end := 1.0             ## Which end the drive-up is on (+x / -x).
var drive_window := {}           ## {x, z}: the drive-up teller's window.
var drive_rect := Rect2()        ## The drive-up lanes under the canopy.
var hall: Dictionary = {}
var vestibule: Dictionary = {}
var counter_z := 0.0             ## Back face of the teller line.
var gate_x := 0.0                ## The gap in the teller line.


func build() -> void:
	storey_h = SH
	batch_band = SH
	if batch_cell == 5.0:
		batch_cell = 10.0
	nav_cell = 0.15
	_rng.seed = layout_seed
	clear_text = "BANK CLEAR"
	if textures == null:
		textures = TexturePool.new(BANK_ID, TexturePool.DEFAULT_ROOT, ["school"])
	# The style first: the materials and the furniture depend on it.
	var roll := _rng.randf()
	floors = 1 if roll < 0.45 else (2 if roll < 0.8 else 3)
	classic = _rng.randf() < (0.3 if floors == 1 else 0.55)
	ground_y = -PLINTH if classic else 0.0
	bank_name = (CLASSIC_NAMES if classic else MODERN_NAMES)[_rng.randi() % 6]
	_f = BankExtras.new(self, _rng)
	(_f as BankFurniture).classic = classic
	_environment()
	_materials()
	_f.set("flag_mat", _m.flag)
	await _step(0.02, "Planning the bank")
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
	await _step(0.42, "Stairs, vault and facade")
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
	if drive_lanes > 0:
		site = site.merge(drive_rect)
	nav_aabb = AABB(Vector3(site.position.x - 6.0, ground_y - 1.0, site.position.y - 6.0), Vector3(site.size.x + 12.0, top - ground_y + 1.0, site.size.y + 8.0))
	player_start = Vector3(entry.x, ground_y + 0.05, lot_rect.end.y - 2.5)
	player_yaw = 0.0
	look_target = entry + Vector3(0, 1.5, 0)
	summary = "%s, %d-storey, %d rooms%s%s" % ["classic" if classic else "modern", floors, room_total, (", %d-lane drive-up" % drive_lanes) if drive_lanes > 0 else "",  ({L = ", L-shaped", T = ", T-shaped", U = ", U-shaped"} as Dictionary).get(shape, "") + String({ring = ", the vault in the middle", court = ", round a light court"}.get(plan_type, ""))]
	label3d("BANK  #%d\n%s" % [layout_seed, summary], Vector3(entry.x, 3.4, (lot_z + Z1) / 2.0 + 1.0), 40)


# ================================================================== plan

func _bitem(kind: String, label: String, wmin: float, wmax: float, stretch := false) -> Dictionary:
	return {kind = kind, label = label, w = _rng.randf_range(wmin, wmax), where = "any", stretch = stretch}


## A row with the restroom pair kept together, the rest shuffled round them.
func _with_restrooms(items: Array) -> Array:
	var wc: Array = items.filter(func(i): return i.kind == "restroom")
	var rest: Array = items.filter(func(i): return i.kind != "restroom")
	_shuffle(rest)
	var at := _rng.randi_range(0, rest.size())
	return rest.slice(0, at) + wc + rest.slice(at)


const BANK_PLANS := {block = 48, ring = 30, court = 22}


func roll_plan() -> String:
	return _roll_plan(BANK_PLANS, "bank plan")


func _plan() -> void:
	has = {gym = false, auditorium = false, cafeteria = false, pool = false, lockers = false}
	plan_type = roll_plan()
	if plan_type != "block":
		_plan_ring_bank()
		return
	atrium = floors >= 2 and (classic or _rng.randf() < 0.35)
	drive_lanes = 0
	if _rng.randf() < (0.3 if classic else 0.85):
		drive_lanes = _rng.randi_range(1, 2 if classic else 3)
	_mirror = _rng.randf() < 0.5
	drive_end = -1.0 if _mirror else 1.0
	var HW := _rng.randf_range(12.0, 16.0) if classic else _rng.randf_range(9.0, 12.5)
	var rows := {}
	var keys: Array = []
	for f in floors:
		for side in ["front", "back"]:
			var k := "%d:%s" % [f, side]
			rows[k] = []
			keys.append(k)
	# Ground floor, front: offices either side of the hall, the drive-up teller on the end.
	var hall_it := {kind = "lobby", label = "Banking hall", w = HW, where = "fixed", stretch = true}
	var flank: Array = [_bitem("manager", "Branch manager", 3.8, 4.6), _bitem("loan_office", "Loan office", 3.4, 4.2)]
	if _rng.randf() < 0.7:
		flank.append(_bitem("conference", "Conference room", 4.8, 6.0))
	if _rng.randf() < 0.5:
		flank.append(_bitem("loan_office", "Loan office", 3.4, 4.2))
	_shuffle(flank)
	var lo: Array = []
	var hi: Array = []
	for i in flank.size():
		(lo if i % 2 == 0 else hi).append(flank[i])
	rows["0:front"] = lo + [hall_it] + hi
	if drive_lanes > 0:
		rows["0:front"].append(_bitem("drive_teller", "Drive-up teller", 4.2, 5.2))
	# Ground floor, back: the secure rooms in the middle (behind the hall), the rest round them.
	var secure: Array = [_bitem("teller_work", "Teller work room", 3.4, 4.4, true),
		_bitem("vault", "Vault", 5.6, 7.0) if classic else _bitem("vault", "Vault", 4.6, 5.4)]
	if classic or _rng.randf() < 0.6:
		secure.append(_bitem("cash_room", "Cash room", 2.8, 3.3))
	if _rng.randf() < 0.5:
		secure.reverse()
	var extra: Array = [_bitem("restroom", "Men's restroom", 2.4, 2.9), _bitem("restroom", "Women's restroom", 2.4, 2.9)]
	if floors == 1:
		extra.append(_bitem("break_room", "Break room", 3.8, 4.8, true))      # upstairs has the staff lounge
	if _rng.randf() < 0.7:
		extra.append(_bitem("janitor", "Janitor's closet", 1.8, 2.2))
	if _rng.randf() < 0.6:
		extra.append(_bitem("it_room", "IT room", 2.2, 2.8))
	var misc := _with_restrooms(extra)
	var cut := _rng.randi_range(1, misc.size() - 1)
	rows["0:back"] = misc.slice(0, cut) + secure + misc.slice(cut)
	# Upstairs.
	for f in range(1, floors):
		var fr: Array = []
		if f == floors - 1 and _rng.randf() < 0.75:
			fr.append(_bitem("boardroom", "Boardroom", 6.5, 8.0))
		else:
			fr.append(_bitem("conference", "Conference room", 4.8, 6.0))
		for i in _rng.randi_range(2, 3):
			fr.append(_bitem("office", "Office", 3.6, 4.4))
		if _rng.randf() < 0.7:
			fr.append(_bitem("open_office", "Open office", 8.0, 11.0, true))
		_shuffle(fr)
		if f == 1 and atrium:
			fr.insert(fr.size() / 2, {kind = "atrium", label = "", w = HW, where = "fixed", stretch = false})
		rows["%d:front" % f] = fr
		var bk: Array = [_bitem("restroom", "Men's restroom", 2.4, 2.9), _bitem("restroom", "Women's restroom", 2.4, 2.9),
			_bitem("records", "Records", 3.6, 5.0, true)]
		bk.append(_bitem("break_room", "Staff lounge", 4.0, 5.0, true) if f == 1 else _bitem("office", "Office", 3.6, 4.4))
		rows["%d:back" % f] = _with_restrooms(bk)
	if floors >= 2:
		for f in floors:
			rows["%d:back" % f].push_front({kind = "stair", label = "West stair", w = STAIR_W, where = "fixed", stretch = false, end = -1.0})
			rows["%d:back" % f].push_back({kind = "stair", label = "East stair", w = STAIR_W, where = "fixed", stretch = false, end = 1.0})
	# Wings out the back (own dice): offices, records and the back-office rooms.
	_plan_bank_wings(rows)
	# Even the rows out: the longest sets the length; short rows get another room.
	var L := 18.0
	for k: String in keys:
		if not (k == "1:front" and atrium):
			L = maxf(L, _row_len(rows[k]))
	for k: String in keys:
		if k == "1:front" and atrium:
			continue
		var f := int(k.split(":")[0])
		var row: Array = rows[k]
		var guard := 0
		while _row_len(row) < L - 3.5 and guard < 8:
			guard += 1
			var it: Dictionary
			if k.ends_with("front"):
				it = _bitem("loan_office", "Loan office", 3.4, 4.2) if f == 0 else _bitem("office", "Office", 3.6, 4.4)
				row.insert(0, it)
			else:
				var pick := _rng.randi() % 3
				it = [_bitem("storage", "Storage", 2.4, 3.2), _bitem("records", "Records", 3.6, 5.0), _bitem("office", "Office", 3.6, 4.4)][pick]
				row.insert(1 if row[0].kind == "stair" else 0, it)
	for k: String in keys:
		if k == "1:front" and atrium:
			continue
		_lay_row(rows[k], L)
	L = _settle_wings(rows, keys.filter(func(k): return not (k == "1:front" and atrium)), L)
	if atrium:
		# Upstairs over a two-storey hall: rooms either side of the void, each side filled to fit.
		var wanted: Array = rows["1:front"].filter(func(i): return i.kind in ["boardroom", "conference", "open_office"])
		var hole: Dictionary = rows["1:front"].filter(func(i): return i.kind == "atrium")[0]
		hole.x0 = hall_it.x0
		hole.x1 = hall_it.x1
		var left := _fill_span(-L / 2.0, hall_it.x0, wanted)
		var right := _fill_span(hall_it.x1, L / 2.0, wanted)
		rows["1:front"] = left + [hole] + right
	if _mirror:
		for k: String in keys:
			for it: Dictionary in rows[k]:
				var a: float = it.x0
				it.x0 = -it.x1
				it.x1 = -a
		_mirror_wings()
	X0 = -L / 2.0
	X1 = L / 2.0
	# The back-office rooms can land in the wings too.
	_lay_wings()
	var all_rows := rows.duplicate()
	var all_keys := keys.duplicate()
	for w: Dictionary in wings:
		for f in w.floors:
			for side in 2:
				var wk := "%d:wing%d%d" % [f, w.i, side]
				all_rows[wk] = w.rows[f][side]
				all_keys.append(wk)
	_back_rooms(all_rows, all_keys)
	var DF := _rng.randf_range(11.0, 13.5) if classic else _rng.randf_range(9.0, 11.0)
	var DB := _rng.randf_range(6.4, 8.0)
	Z1 = CW / 2.0 + DF
	Z0 = -CW / 2.0 - DB
	counter_z = CW / 2.0 + 0.08 + BEHIND
	# Rooms.
	var halls: Array = []
	for f in floors:
		halls.append(_room_of("Corridor (floor %d)" % (f + 1) if floors > 1 else "Corridor", "corridor", f, X0, X1, -CW / 2.0, CW / 2.0))
	var numbers := {}
	for k: String in keys:
		var f := int(k.split(":")[0])
		var front := k.ends_with("front")
		for it: Dictionary in rows[k]:
			if it.kind in ["atrium", "wing"]:
				continue
			var nm: String = it.label
			if it.kind == "office":
				numbers[f] = numbers.get(f, 0) + 1
				nm = "Office %d%02d" % [f + 1, numbers[f]]
			elif it.kind in ["restroom", "stair", "storage", "records", "break_room"] and floors > 1:
				nm = "%s (floor %d)" % [it.label, f + 1]
			var r := _room_of(nm, it.kind, f, it.x0, it.x1, CW / 2.0 if front else Z0, Z1 if front else -CW / 2.0)
			if it.has("variant"):
				r.variant = it.variant
			if it.kind == "stair":
				r.end = it.end
			if it.kind == "lobby":
				hall = r
				r.nb = 2 if (atrium or (classic and floors == 1)) else 1
	_wing_rooms(halls, numbers)
	_finish_bank(halls)


## The vestibule, the gate through the teller line, every room's door, the footprint.
func _finish_bank(halls: Array) -> void:
	var hc: float = (hall.x0 + hall.x1) / 2.0
	if not classic:
		vestibule = _room_of("Vestibule", "vestibule", 0, hc - VEST_W / 2.0, hc + VEST_W / 2.0, Z1, Z1 + VEST_D)
	_count_rooms()
	# Doors. The gate through the teller line at one end, the staff door at the other.
	var gate_hi := _rng.randf() < 0.5
	gate_x = hall.x1 - 1.3 if gate_hi else hall.x0 + 1.3
	var staff_x: float = hall.x0 + 1.2 if gate_hi else hall.x1 - 1.2
	var public_z := (counter_z + COUNTER_D + Z1) / 2.0 + 0.4
	for r: Dictionary in plan:
		if r.kind in ["corridor", "commons"]:
			continue
		var corr: Dictionary = r.get("hall", halls[r.floor])
		var wood := _door("wood")
		match r.kind:
			"lobby":
				_connect(r, corr, "door", 0.95, wood, staff_x)
			"vestibule":
				_connect(r, hall, "door", 1.8, _door("glass", true), hc)
			"stair":
				_connect(r, corr, "open", 1.8, {head = 2.4}, (r.x0 + r.x1) / 2.0)
			"vault":
				# The doorway near one end, so the round door swings flat against the vault's own wall.
				_connect(r, corr, "open", 0.9, {head = 2.0}, r.x0 + 1.4 if _rng.randf() < 0.5 else r.x1 - 1.4)
			"restroom", "janitor", "it_room", "storage", "cash_room", "security_office", "coin_room", "viewing_room", "mail_room":
				_connect(r, corr, "door", 0.95, _door("steel"))
			_:
				_connect(r, corr, "door", 0.95, wood)
		# Offices beside the hall open onto it too, out in front of the teller line.
		if r.floor == 0 and r.z0 > 0.0 and r.kind not in ["lobby", "drive_teller", "vestibule"]:
			if absf(r.x1 - hall.x0) < 0.01 or absf(r.x0 - hall.x1) < 0.01:
				_connect(r, hall, "door", 0.95, wood, public_z)
	_measure()


# ================================================================== the vault core and the light court

## Two corridors round a core: the vault in the middle of the building with the cash room and
## the teller work room beside it, offices, records and the staff rooms across the back, both
## ends joined by cross corridors, so the vault can be come at from either side. A light court
## (two storeys or more) opens the middle of the core right up to a skylight instead, the
## galleries upstairs looking down into it, and the vault sits beside it.
func _plan_ring_bank() -> void:
	wings = []
	wing_court = {}
	shape = "none"
	var court := plan_type == "court"
	if court:
		floors = maxi(floors, 2)
	atrium = floors >= 2 and ((classic and not court) or _rng.randf() < 0.35)
	drive_lanes = 0
	if _rng.randf() < (0.3 if classic else 0.8):
		drive_lanes = _rng.randi_range(1, 2 if classic else 3)
	_mirror = _rng.randf() < 0.5
	drive_end = -1.0 if _mirror else 1.0
	var HW := _rng.randf_range(12.0, 15.0) if classic else _rng.randf_range(9.0, 12.0)
	# Long enough for the hall with an office either side (and the drive-up teller on the end).
	var need := HW + 4.6 + 4.2 + (5.4 if drive_lanes > 0 else 0.0) + _rng.randf_range(0.0, 4.0)
	var ends: Array = [_rng.randf_range(3.8, 4.8) if _rng.randf() < 0.35 else 0.0, _rng.randf_range(3.8, 4.8) if _rng.randf() < 0.25 else 0.0]
	var around: float = 2.0 * CW + ends[0] + ends[1]
	var cores: Array
	if court:
		var west := _rng.randf_range(8.8, 10.0)           # the stair and the vault
		var east := _rng.randf_range(7.4, 9.0)
		cores = [west, maxf(_rng.randf_range(8.0, 11.0), need - around - west - east), east]
	else:
		cores = [maxf(_rng.randf_range(15.0, 19.0), need - around)]
	_ring_frame(ends, cores, 1 if court else -1, _rng.randf_range(8.0, 10.5) if court else _rng.randf_range(6.6, 8.2),
		_rng.randf_range(11.0, 13.0) if classic else _rng.randf_range(9.0, 11.0), _rng.randf_range(6.0, 7.4))
	counter_z = CW / 2.0 + 0.08 + BEHIND
	var L := X1 - X0
	var right := 4.2 + (5.4 if drive_lanes > 0 else 0.0)
	var hx0: float = X0 + 4.6 + _rng.randf() * maxf(0.0, L - HW - 4.6 - right)
	if court:
		hx0 = clampf((ring.segs[1][0] + ring.segs[1][1] - HW) / 2.0, X0 + 4.6, X1 - HW - right)      # across from the court
	var hall_it := {kind = "lobby", label = "Banking hall", w = HW, where = "fixed", stretch = true, x0 = hx0, x1 = hx0 + HW}
	var office := func(): return _bitem("office", "Office", 3.6, 4.4)
	var loans := func(): return _bitem("loan_office", "Loan office", 3.4, 4.2)
	var back_more := func():
		var roll := _rng.randf()
		return _bitem("office", "Office", 3.6, 4.4) if roll < 0.5 else (_bitem("records", "Records", 3.6, 5.0, true) if roll < 0.75 else _bitem("storage", "Storage", 2.6, 3.4))
	var core_more := func():
		var roll := _rng.randf()
		return _bitem("storage", "Storage", 2.4, 3.2) if roll < 0.4 else (_bitem("records", "Records", 3.4, 4.6, true) if roll < 0.7 else _bitem("conference", "Conference room", 4.4, 5.6))
	var runs: Array = []
	var flank: Array = []
	if _rng.randf() < 0.7:
		flank.append(_bitem("conference", "Conference room", 4.8, 6.0))
	runs.append([_fill_run(X0, hall_it.x0, [], [_bitem("manager", "Branch manager", 3.8, 4.4)], flank, loans), 0, "front"])
	runs.append([[hall_it], 0, "front"])
	var far: Array = [_bitem("drive_teller", "Drive-up teller", 4.2, 5.2)] if drive_lanes > 0 else []
	runs.append([_fill_run(hall_it.x1, X1, [_bitem("loan_office", "Loan office", 3.4, 4.0)], far, flank, loans), 0, "front"])
	# What's left of the secure and staff rooms goes across the back.
	var spare: Array = [_bitem("teller_work", "Teller work room", 3.4, 4.4, true), _bitem("cash_room", "Cash room", 2.8, 3.3), _bitem("it_room", "IT room", 2.2, 2.8)]
	if floors == 1:
		spare.append(_bitem("break_room", "Break room", 3.8, 4.8, true))
	if _rng.randf() < 0.7:
		spare.append(_bitem("janitor", "Janitor's closet", 1.9, 2.2))
	var stair_far := floors >= 2 and (not court or _rng.randf() < 0.5)
	for f in floors:
		var wc: Array = [_bitem("restroom", "Men's restroom", 2.4, 2.7), _bitem("restroom", "Women's restroom", 2.4, 2.7)]
		if f == 0:
			spare.append_array(wc)
		for i in ring.segs.size():
			if i == ring.hole:
				continue
			var s: Array = ring.segs[i]
			var c0: Array = []
			var c1: Array = []
			if i == 0 and floors >= 2:
				c0.append(_stair_item(-1.0))
			if i == 0 and f == 0:
				c0.append(_bitem("vault", "Vault", 5.4, 6.6) if classic and not court else _bitem("vault", "Vault", 4.6, 5.4))
			if i == ring.segs.size() - 1 and floors >= 2 and not stair_far:
				c1.append(_stair_item(1.0))
			if f > 0 and i == ring.segs.size() - 1:
				c0.append_array(wc)
			var mine: Array = spare if f == 0 else ([_bitem("break_room", "Staff lounge", 3.8, 4.8, true)] if f == 1 and i == 0 else [])
			runs.append([_fill_run(s[0], s[1], c0, c1, mine, core_more), f, "core"])
		if f > 0:
			var nice: Array = [_bitem("boardroom", "Boardroom", 6.5, 8.0)] if f == floors - 1 and _rng.randf() < 0.75 else [_bitem("conference", "Conference room", 4.8, 6.0)]
			if _rng.randf() < 0.7:
				nice.append(_bitem("open_office", "Open office", 8.0, 11.0, true))
			if f == 1 and atrium:
				runs.append([_fill_run(X0, hall_it.x0, [], [], nice, office), f, "front"])
				runs.append([_fill_run(hall_it.x1, X1, [], [], nice, office), f, "front"])
			else:
				runs.append([_fill_run(X0, X1, [], [], nice, office), f, "front"])
		var back: Array = spare if f == 0 else ([_bitem("open_office", "Open office", 8.0, 10.0, true)] if _rng.randf() < 0.5 else [])
		var b1: Array = [_stair_item(1.0)] if stair_far else []
		runs.append([_fill_run(X0, X1, [], b1, back, back_more), f, "back"])
		if f == 0:
			spare = []
		for i in 2:
			if ends[i] > 0.0:
				var it := _bitem("office", "Office", ends[i], ends[i])
				it.x0 = X0 if i == 0 else X1 - ends[1]
				it.x1 = it.x0 + ends[i]
				runs.append([[it], f, "end%d" % i])
	# The back-office rooms and what's in the vault.
	var rows := {}
	for i in runs.size():
		rows["0:back" if runs[i][1] == 0 and runs[i][2] == "back" else "%d:%d%s" % [runs[i][1], i, runs[i][2]]] = runs[i][0]
	_back_rooms(rows, rows.keys())
	# Rooms.
	var halls: Array = []
	var fronts: Array = []
	for f in floors:
		halls.append(_ring_halls(f, "Corridor"))
		fronts.append(halls[f][0])
	var numbers := {}
	for e: Array in runs:
		var f: int = e[1]
		match e[2]:
			"front":
				for r: Dictionary in _make_run(e[0], f, CW / 2.0, Z1, halls[f][0], numbers):
					if r.kind == "lobby":
						hall = r
						r.nb = 2 if (atrium or (classic and floors == 1)) else 1
			"back":
				_make_run(e[0], f, Z0, ring.zb0, halls[f][1], numbers)
			"core":
				for r: Dictionary in _make_run(e[0], f, ring.zc0, ring.zc1, halls[f][0], numbers):
					# (The vault's round door is on the front corridor, where it has the wall to swing against.)
					if r.kind not in ["stair", "vault"] and _rng.randf() < 0.5:
						r.hall = halls[f][1]
			_:
				_make_run(e[0], f, ring.zc0, ring.zc1, halls[f][2][0 if String(e[2]).ends_with("0") else halls[f][2].size() - 1], numbers)
	if court:
		_make_commons("Light court", floors, halls[0][0], halls[0][1])
	if _mirror:
		_flip_plan()
	_finish_bank(fronts)


## The light court: a stone basin in the middle (good cover), benches and planters round it.
func _light_court(r: Dictionary) -> void:
	var c := Vector2(r.x0 + r.x1, r.z0 + r.z1) / 2.0
	var y: float = r.floor * SH
	floor_y = y
	var R := minf(1.7, minf(r.x1 - r.x0, r.z1 - r.z0) * 0.2)
	cylinder(R, 0.5, Vector3(c.x, 0.25, c.y), _m.stone, "concrete")
	cylinder(R - 0.18, 0.02, Vector3(c.x, 0.505, c.y), _m.water, "concrete", false)
	cylinder(0.22, 1.1, Vector3(c.x, 0.55, c.y), _m.stone, "concrete")
	cylinder(0.6, 0.12, Vector3(c.x, 1.12, c.y), _m.stone, "concrete")
	var rc := Rect2(c - Vector2(R, R), Vector2(R, R) * 2.0)
	r.items.append(rc)
	_grid_mark(r, rc, 1)
	for side: String in ["xmin", "xmax"]:
		_place(r, "bench", 1.6, 0.45, {sides = [side]})
		_place(r, "plant", 0.6, 0.6, {sides = [side]})
	for i in 4:
		_place(r, "plant", 0.6, 0.6, {corner = true})
	for i in 2:
		_place(r, "check_desk", 1.4, 0.7, {center = true, tries = 12})
	for side: String in ["xmin", "xmax"]:
		_hang_on(r, side, "wall_art", 1.6, c.y)
	_hang_on(r, "xmin", "security_camera", 0.3, r.z0 + 0.8)



## Rooms to fill a..b exactly: the wanted ones that fit (taken off the list),
## then offices, the leftover shared out; a sliver becomes a storeroom.
# ================================================================== wings

const BANK_SHAPES := [["none", 35], ["L", 35], ["T", 15], ["U", 15]]


## Wings out the back (the hall, the portico or the vestibule are out the front): an
## L at the end away from the drive-up, a T from the middle, or (a bigger bank) a U,
## the drive end's wing keeping its rooms on the inside, clear of the lanes. Offices,
## records and the back-office rooms; one storey, or two on a bank that has them.
func _plan_bank_wings(rows: Dictionary) -> void:
	wings = []
	wing_court = {}
	shape = "none"
	_wrng = RandomNumberGenerator.new()
	_wrng.seed = hash([layout_seed, "bank wings"])
	var wr := _wrng
	var roll := wr.randi_range(0, 99)
	var acc := 0
	for e: Array in BANK_SHAPES:
		acc += e[1]
		if roll < acc:
			shape = e[0]
			break
	if shape == "U" and not (classic or floors >= 2):
		shape = "L"
	if shape == "none":
		return
	# (Before mirroring the drive-up is at +x.)
	var fracs: Array = {L = [0.0], T = [0.5], U = [0.0, 1.0]}[shape]
	var top := mini(floors, 2)
	# A U is always single-loaded (rooms on the west side of each), or it won't fit a bank.
	var single := shape == "U" or wr.randf() < 0.4
	for i in fracs.size():
		var fr: float = fracs[i]
		var wf: int = 1 if (top == 1 or wr.randf() < 0.5) else 2
		var w := {i = i, frac = fr, front = false, floors = wf, dw = wr.randf_range(6.4, 8.0), de = wr.randf_range(6.4, 8.0), rows = {}, halls = [], length = 0.0, slot = {}}
		if fr == 1.0:
			w.de = 0.0               # clear of the drive-up lanes down that end
		elif single:
			if fr == 0.0 or wr.randf() < 0.5:
				w.de = 0.0
			else:
				w.dw = 0.0
		for f in wf:
			w.rows[f] = [[], []]
			for side in 2:
				if (w.dw if side == 0 else w.de) <= 0.0:
					continue
				for n in wr.randi_range(2, 3):
					w.rows[f][side].append(_bank_wing_room(f))
		wings.append(w)
	var back0: Array = rows["0:back"]
	var stairs_w: Array = back0.filter(func(i): return i.kind == "stair" and i.end < 0.0)
	var stairs_e: Array = back0.filter(func(i): return i.kind == "stair" and i.end > 0.0)
	var mid: Array = back0.filter(func(i): return not (i in stairs_w or i in stairs_e))
	var slots: Array = []
	for w: Dictionary in wings:
		slots.append({kind = "wing", label = "", w = CW, where = "fixed", stretch = false, wing = w.i})
	rows["0:back"] = stairs_w + _slot_wings(mid, slots, [], [], 0) + stairs_e
	for w: Dictionary in wings:
		for f in range(1, w.floors):
			var row: Array = rows["%d:back" % f]
			row.insert(maxi(0, row.size() - 1), {kind = "wing", label = "", w = CW, where = "fixed", stretch = false, wing = w.i})


func _bank_wing_room(f: int) -> Dictionary:
	var wr := _wrng
	var roll := wr.randf()
	if f == 0:
		if roll < 0.4:
			return {kind = "office", label = "Office", w = wr.randf_range(3.6, 4.4), where = "any", stretch = false}
		if roll < 0.65:
			return {kind = "storage", label = "Storage", w = wr.randf_range(2.6, 3.4), where = "any", stretch = false}
		if roll < 0.85:
			return {kind = "records", label = "Records", w = wr.randf_range(3.6, 5.0), where = "any", stretch = true}
		return {kind = "break_room", label = "Break room", w = wr.randf_range(3.8, 4.8), where = "any", stretch = true}
	if roll < 0.55:
		return {kind = "office", label = "Office", w = wr.randf_range(3.6, 4.4), where = "any", stretch = false}
	if roll < 0.75:
		return {kind = "records", label = "Records", w = wr.randf_range(3.6, 5.0), where = "any", stretch = true}
	if roll < 0.9:
		return {kind = "conference", label = "Conference room", w = wr.randf_range(4.8, 6.0), where = "any", stretch = false}
	return {kind = "open_office", label = "Open office", w = wr.randf_range(8.0, 10.0), where = "any", stretch = true}


func _wing_filler() -> Dictionary:
	return _bank_wing_room(0)


func _wing_label(it: Dictionary, f: int, counters: Dictionary) -> String:
	if it.kind == "office":
		counters[f] = counters.get(f, 0) + 1
		return "Office %d%02d" % [f + 1, counters[f]]
	if it.kind in ["restroom", "storage", "records", "break_room"] and floors > 1:
		return "%s (floor %d)" % [it.label, f + 1]
	return it.label


## Spare rooms become a security office, a coin room, safe-deposit viewing booths, a
## wealth-management office or the mail room; the open office upstairs may be a trading
## floor or a call centre; the vault keeps gold, cash, art or coin. Own dice.
func _back_rooms(rows: Dictionary, keys: Array) -> void:
	var br := RandomNumberGenerator.new()
	br.seed = hash([layout_seed, "bank rooms"])      # (seeds a step apart give similar first rolls)
	var used := {}
	var loans := 0
	for k: String in keys:
		var f := int(k.split(":")[0])
		for it: Dictionary in rows[k]:
			var w: float = it.x1 - it.x0 if it.has("x1") else it.w
			var take := func(kind: String) -> bool:
				if used.has(kind):
					return false
				used[kind] = true
				it.kind = kind
				it.label = BACK_ROOMS[kind]
				return true
			match it.kind:
				"storage", "records", "office":
					if f == 0 and not k.ends_with("front"):
						var opts: Array = ["security_office", "coin_room", "viewing_room"] if w >= 2.8 else ["viewing_room"]
						for i in range(opts.size() - 1, 0, -1):
							var j := br.randi() % (i + 1)
							var t = opts[i]
							opts[i] = opts[j]
							opts[j] = t
						if br.randf() < 0.75:
							for o: String in opts:
								if take.call(o):
									break
					elif f > 0 and it.kind in ["records", "storage"] and br.randf() < 0.45:
						take.call("mail_room")
					elif f > 0 and it.kind == "office" and w >= 3.6 and br.randf() < 0.3:
						take.call("wealth_office")
				"loan_office":
					loans += 1
					if loans > 1 and br.randf() < 0.4:
						take.call("wealth_office")
				"open_office":
					var roll := br.randf()
					it.variant = "trading" if roll < 0.3 else ("call_center" if roll < 0.6 else "cubicles")
				"vault":
					var total := 0
					for v: String in VAULTS:
						total += VAULTS[v]
					var roll := br.randi() % total
					for v: String in VAULTS:
						roll -= VAULTS[v]
						if roll < 0:
							it.variant = v
							break
	# A security office every bank should have, if there's a spare room anywhere on the ground floor's back row.
	if not used.has("security_office"):
		for it: Dictionary in rows.get("0:back", []):
			if it.kind in ["storage", "records", "office", "it_room"] and (it.x1 - it.x0) >= 2.2 and br.randf() < 0.6:
				it.kind = "security_office"
				it.label = BACK_ROOMS.security_office
				break


func _fill_span(a: float, b: float, wanted: Array) -> Array:
	var out: Array = []
	var room := b - a
	if room < 0.5:
		return out
	if room < 3.0:
		out.append({kind = "storage", label = "Storage", w = room, where = "any", stretch = true})
	else:
		for it: Dictionary in wanted.duplicate():
			if it.w <= room:
				out.append(it)
				wanted.erase(it)
				room -= it.w
		while room >= 3.6:
			var o := _bitem("office", "Office", 3.6, minf(4.4, room))
			out.append(o)
			room -= o.w
		if out.is_empty():
			out.append(_bitem("office", "Office", room, room))
			room = 0.0
		var each := room / out.size()
		for it: Dictionary in out:
			it.w += each
	var x := a
	for it: Dictionary in out:
		it.x0 = x
		it.x1 = x + it.w
		x += it.w
	out.back().x1 = b
	return out


func _count_rooms() -> void:
	room_total = 0
	for r: Dictionary in plan:
		if r.kind not in ["corridor", "stair", "vestibule"]:
			room_total += 1


# ================================================================== walls and openings

func _exterior_openings() -> void:
	var drive_side := "xmax" if drive_end > 0.0 else "xmin"
	for r: Dictionary in plan:
		match r.kind:
			"vestibule":
				for p: Dictionary in _pieces_of(r, "zmax"):
					var c: float = (r.x0 + r.x1) / 2.0
					if _add_op(p, c, 1.9, "door", {door = _door("glass", true), head = DOOR_HEAD}):
						entry = Vector3(c, 0, r.z1)
			"lobby":
				if classic:
					for p: Dictionary in _pieces_of(r, "zmax"):
						var c: float = (r.x0 + r.x1) / 2.0
						if _add_op(p, c, 2.0, "door", {door = _door("wood", true), head = 2.6}):
							entry = Vector3(c, 0, r.z1)
			"corridor":
				if r.get("cross", false):
					pass                  # a loop's cross corridors: windows, no doors
				elif r.floor == 0 and r.has("wing"):
					for side: String in ["xmin", "xmax", "zmin", "zmax"]:
						if r.has("loop") and drive_lanes > 0 and side == drive_side:
							continue          # (onto the drive-up lanes)
						for p: Dictionary in _pieces_of(r, side):
							_add_op(p, (p.lo + p.hi) / 2.0, 0.95, "door", {door = _door("steel"), head = DOOR_HEAD})
				elif r.floor == 0:
					for side: String in ["xmin", "xmax"]:
						if drive_lanes > 0 and side == drive_side:
							continue          # that end opens onto the drive-up lanes
						for p: Dictionary in _pieces_of(r, side):
							_add_op(p, 0.0, 0.95, "door", {door = _door("steel"), head = DOOR_HEAD})
			"drive_teller":
				for p: Dictionary in _pieces_of(r, drive_side):
					var c: float = (p.lo + p.hi) / 2.0
					if _add_op(p, c, 1.5, "window", {sill = 1.1, head = 2.15}):
						drive_window = {x = p.c, z = c}
	_reserve_outside_ladder()
	for p: Dictionary in _pieces:
		var r: Dictionary = p.room
		var rel: int = p.band - r.floor
		match r.kind:
			"lobby":
				if p.side == "zmax":
					if classic:
						_bank(p, 1.3, 0.9 if rel == 0 else 0.5, 3.0 if rel == 0 else 3.1, 3.0, 6)
					else:
						_bank(p, 1.6, 0.25 if rel == 0 else 0.3, 2.75 if rel == 0 else 3.0, 1.9, 8)
				else:
					_bank(p, 1.2, 0.9 if rel == 0 else 0.6, 2.6 if rel == 0 else 2.9, 2.8, 4)
			"manager", "loan_office", "office", "conference", "boardroom", "open_office", "break_room", "drive_teller":
				if rel == 0:
					if classic:
						_bank(p, 1.1, 0.8, 2.6, 2.2, 5)
					else:
						_bank(p, 1.8, 0.75, 2.4, 2.6, 4)
			"restroom":
				_bank(p, 0.9, 1.9, 2.4, 3.0, 1)
			"stair":
				_add_op(p, (p.lo + p.hi) / 2.0, 1.0, "window", {sill = 2.3, head = 3.2})
			"corridor":
				if r.has("wing"):
					if p.hi - p.lo > 6.0:
						_bank(p, 1.4, 0.9, 2.4, 2.8, 6)
					else:
						_add_op(p, (p.lo + p.hi) / 2.0, 1.2, "window", {sill = 0.9, head = 2.4})
				elif p.side in ["xmin", "xmax"]:
					_add_op(p, 0.0, 1.2, "window", {sill = 0.9, head = 2.4})
			"commons":
				if rel >= 1:
					_bank(p, 1.6, 0.8, 2.9, 2.3, 10)          # glass round the top of a light court
			"vestibule":
				if p.side in ["xmin", "xmax"]:
					_add_op(p, (p.lo + p.hi) / 2.0, 1.2, "window", {sill = 0.3, head = 2.4})
			_:
				pass          # vault, cash room, IT, teller work, janitor, records, storage: none


func _paint(r: Dictionary) -> Material:
	match r.kind:
		"vault":
			return _m.vault_wall
		"cash_room", "it_room", "janitor", "teller_work", "storage":
			return _m.white_cmu
		"restroom":
			return _m.wall_tile
		"corridor", "stair", "vestibule":
			return _m.hall_paint
		"lobby", "commons":
			return _m.hall_wall
		"manager", "boardroom":
			if classic:
				return _m.paneling
	return _paints[absi(hash(r.name + str(layout_seed))) % _paints.size()]


func _ext_mat(r: Dictionary) -> Material:
	if r.kind == "vestibule":
		return _m.stucco
	return _m.brick


func _floor_mat(r: Dictionary) -> Material:
	match r.kind:
		"lobby", "commons":
			return _m.hall_floor
		"vestibule":
			return _m.porcelain
		"corridor":
			return _m.marble if classic and r.floor == 0 else _m.corridor_floor
		"manager", "loan_office", "office", "conference", "boardroom", "open_office", "drive_teller":
			return _m.carpet
		"break_room", "teller_work":
			return _m.lvp
		"vault":
			return _m.vault_floor
		"restroom":
			return _m.restroom_floor
		"stair":
			return _m.stair_floor
	return _m.vct


## Old banks: plaster ceilings out front. The vault: a concrete one.
func _ceiling(r: Dictionary, h: float) -> void:
	var act: Material = _m.act
	if r.kind == "vault":
		_m.act = _m.vault_wall
	elif classic and r.kind in ["corridor", "manager", "loan_office", "office", "conference", "boardroom"]:
		_m.act = _m.plaster
	_stains_ok = _m.act == act      # water stains only on lay-in tile
	super(r, h)
	_m.act = act
	_stains_ok = true


func _build_finishes() -> void:
	super()
	if not classic or hall.nb < 2:
		return
	# Chandeliers in the banking hall, one at each of its lights.
	var top: float = hall.nb * SH
	for c in get_children():
		var l := c as OmniLight3D
		if l == null or l.position.y < SH:
			continue
		if l.position.x < hall.x0 or l.position.x > hall.x1 or l.position.z < hall.z0 or l.position.z > hall.z1:
			continue
		var n := Node3D.new()
		n.position = Vector3(l.position.x, top, l.position.z)
		add_child(n)
		_f.call("chandelier", n, maxf(0.5, top - l.position.y - 0.2))


# ================================================================== the vault, the facade, the drive-up

func _build_specials() -> void:
	floor_y = 0.0
	for r: Dictionary in plan:
		if r.kind == "vault":
			_vault_door(r)
	if classic:
		_plinth_and_portico()
		_cornice()
		_stoops()
	else:
		_entry_tower()
	if drive_lanes > 0:
		_drive_up()


## The round vault door, swung open flat against the corridor wall beside its
## frame (a ring set in the wall round the doorway).
func _vault_door(r: Dictionary) -> void:
	var o: Dictionary = {}
	for q: Dictionary in r.openings:
		if q.kind == "open" and q.side == "zmax":
			o = q
	if o.is_empty():
		return
	var face: float = r.z1 + INT_T / 2.0
	var steel := flat("vault_door", Color(0.72, 0.74, 0.76), 0.35, 0.45)
	var dark := flat("vault_dark", Color(0.32, 0.33, 0.34), 0.4, 0.4)
	var R := 1.15
	var T := 0.42
	var yc := R + 0.03
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.05
	tm.outer_radius = 1.32
	tm.rings = 32
	tm.ring_segments = 8
	ring.mesh = tm
	ring.material_override = steel
	ring.rotation_degrees.x = 90.0
	ring.position = Vector3(o.c, yc, face + 0.03)
	add_child(ring)
	# Swung open flat against the vault's own wall, toward its far end.
	var s := 1.0 if (r.x0 + r.x1) / 2.0 > o.c else -1.0
	var x: float = o.c + s * (o.w / 2.0 + 0.2 + R)
	var z := face + T / 2.0 + 0.04
	var disk := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = R
	cm.bottom_radius = R
	cm.height = T
	cm.radial_segments = 28
	disk.mesh = cm
	disk.material_override = steel
	disk.rotation_degrees.x = 90.0
	disk.position = Vector3(x, yc, z)
	add_child(disk)
	_solid_body(Vector3(R * 1.7, R * 1.9, T), Vector3(x, yc, z), "steel")
	# Its locking bolts round the edge, the hub and the spokes of the wheel.
	for i in 12:
		var a := TAU * i / 12.0
		box(Vector3(0.09, 0.09, 0.1), Vector3(x + cos(a) * (R - 0.12), yc + sin(a) * (R - 0.12), z + T / 2.0 + 0.03), dark, "steel", 0.0, false)
	box(Vector3(0.2, 0.2, 0.16), Vector3(x, yc, z + T / 2.0 + 0.08), dark, "steel", 0.0, false)
	var wheel := MeshInstance3D.new()
	var wm := TorusMesh.new()
	wm.inner_radius = 0.36
	wm.outer_radius = 0.42
	wm.rings = 24
	wm.ring_segments = 6
	wheel.mesh = wm
	wheel.material_override = steel
	wheel.rotation_degrees.x = 90.0
	wheel.position = Vector3(x, yc, z + T / 2.0 + 0.2)
	add_child(wheel)
	for i in 3:
		var spoke := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.8, 0.04, 0.04)
		spoke.mesh = sm
		spoke.material_override = steel
		spoke.rotation_degrees.z = 60.0 * i + 15.0
		spoke.position = Vector3(x, yc, z + T / 2.0 + 0.19)
		add_child(spoke)
		var knob := MeshInstance3D.new()
		var km := SphereMesh.new()
		km.radius = 0.045
		km.height = 0.09
		knob.mesh = km
		knob.material_override = dark
		var a2 := deg_to_rad(60.0 * i + 15.0)
		for sgn: float in [1.0, -1.0]:
			var kk := knob.duplicate() as MeshInstance3D
			kk.position = Vector3(x + sgn * cos(a2) * 0.46, yc + sgn * sin(a2) * 0.46, z + T / 2.0 + 0.2)
			add_child(kk)
		knob.free()
	# The hinge between frame and door.
	box(Vector3(0.22, 1.6, 0.34), Vector3(o.c + s * (o.w / 2.0 + 0.12), yc, face + 0.18), dark, "steel")
	for q: Dictionary in plan:
		if q.kind == "corridor" and q.floor == 0:
			q.items.append(Rect2(x - R - 0.25, face - 0.05, 2.0 * R + 0.5, T + 0.25))


## Old bank: a stone plinth under the whole building, the portico up its steps.
func _plinth_and_portico() -> void:
	var P := PLINTH
	# Under the block and under each wing (not the open corner between them).
	for b: Rect2 in _footprints():
		b = b.grow(EXT_T / 2.0)
		box(Vector3(b.size.x, P, b.size.y), Vector3(b.get_center().x, -P / 2.0, b.get_center().y), _m.rustic, "concrete")
	# Portico across the hall's front: platform, five steps down, columns, entablature, pediment.
	var x0: float = hall.x0 + 0.2
	var x1: float = hall.x1 - 0.2
	var W := x1 - x0
	var cx := (x0 + x1) / 2.0
	var zf := Z1 + EXT_T / 2.0
	var zp := zf + PORTICO_D
	box(Vector3(W, P, PORTICO_D), Vector3(cx, -P / 2.0, zf + PORTICO_D / 2.0), _m.stone, "concrete")
	var n := 5
	var rise := P / n
	for i in range(1, n):
		var top := -i * rise
		var h := top - ground_y
		box(Vector3(W, h, 0.3), Vector3(cx, ground_y + h / 2.0, zp + (i - 0.5) * 0.3), _m.stone, "concrete")
	_ramp(x0, x1, zp + n * 0.3, ground_y, zp, 0.0)      # along the nosings
	var top_h: float = hall.nb * SH
	var ent_lo := top_h - 0.8
	var ent_hi := top_h + ROOF_T + 0.4
	var cols := 6 if W > 13.0 else 4
	var cr := 0.36 if cols == 6 else 0.42
	var span := W - 1.2
	var stone_flat: Material = _m.stone
	for i in cols:
		var x := x0 + 0.6 + span * i / (cols - 1)
		var z := zp - 0.7
		box(Vector3(cr * 2.4, 0.3, cr * 2.4), Vector3(x, 0.15, z), stone_flat, "concrete")
		cylinder(cr, ent_lo - 0.55, Vector3(x, 0.3 + (ent_lo - 0.55) / 2.0, z), stone_flat, "concrete")
		box(Vector3(cr * 2.6, 0.25, cr * 2.6), Vector3(x, ent_lo - 0.125, z), stone_flat, "concrete", 0.0, false)
	box(Vector3(W + 0.4, ent_hi - ent_lo, PORTICO_D + 0.2), Vector3(cx, (ent_lo + ent_hi) / 2.0, zf + PORTICO_D / 2.0 + 0.1), stone_flat, "concrete")
	var ped := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(W + 0.6, minf(2.2, W * 0.16), PORTICO_D + 0.3)
	ped.mesh = pm
	ped.material_override = stone_flat
	ped.position = Vector3(cx, ent_hi + pm.size.y / 2.0, zf + PORTICO_D / 2.0 + 0.1)
	add_child(ped)
	# The bank's name cut in the frieze.
	var l := Label3D.new()
	l.text = bank_name
	l.font_size = 72
	l.pixel_size = 0.006
	l.outline_size = 0
	l.modulate = Color(0.25, 0.22, 0.18)
	l.position = Vector3(cx, (ent_lo + ent_hi) / 2.0, zp + 0.22)
	add_child(l)


## A projecting cornice round the top of the walls.
## The building's footprint as rectangles: the block, then each wing.
func _footprints() -> Array:
	var out: Array = [Rect2(X0, Z0, X1 - X0, Z1 - Z0)]
	for w: Dictionary in wings:
		var x0: float = w.slot.x0 - w.dw
		var x1: float = w.slot.x1 + w.de
		out.append(Rect2(x0, Z0 - w.length, x1 - x0, w.length))
	return out


func _cornice() -> void:
	for p: Dictionary in _pieces:
		if not p.top:
			continue
		var y: float = p.band * SH + p.height - 0.12
		var out: float = -p.inside * (EXT_T / 2.0 + 0.1)
		var L: float = p.hi - p.lo + 0.5
		var m: float = (p.lo + p.hi) / 2.0
		if p.axis == "z":
			box(Vector3(L, 0.24, 0.4), Vector3(m, y, p.c + out), _m.stone, "concrete", 0.0, false)
		else:
			box(Vector3(0.4, 0.24, L), Vector3(p.c + out, y, m), _m.stone, "concrete", 0.0, false)
		# And a base course where the walls meet the plinth.
		if p.band == 0:
			if p.axis == "z":
				box(Vector3(L - 0.4, 0.12, 0.1), Vector3(m, 0.06, p.c - p.inside * (EXT_T / 2.0 + 0.04)), _m.rustic, "concrete", 0.0, false)
			else:
				box(Vector3(0.1, 0.12, L - 0.4), Vector3(p.c - p.inside * (EXT_T / 2.0 + 0.04), 0.06, m), _m.rustic, "concrete", 0.0, false)


## Steps down from the plinth outside every other outside door.
func _stoops() -> void:
	var n := 5
	var rise := PLINTH / n
	for p: Dictionary in _pieces:
		if p.band != 0:
			continue
		for o: Dictionary in p.ops:
			if o.kind != "door" or p.room == hall:
				continue
			var out := -float(p.inside)
			var face: float = p.c + out * EXT_T / 2.0
			var w: float = o.w + 0.8
			var land := 1.1
			if p.axis == "z":
				box(Vector3(w, PLINTH, land), Vector3(o.c, -PLINTH / 2.0, face + out * land / 2.0), _m.stone, "concrete")
				for i in range(1, n):
					var h := -i * rise - ground_y
					box(Vector3(w, h, 0.3), Vector3(o.c, ground_y + h / 2.0, face + out * (land + (i - 0.5) * 0.3)), _m.stone, "concrete")
				_ramp(o.c - w / 2.0 + 0.1, o.c + w / 2.0 - 0.1, face + out * (land + n * 0.3), ground_y, face + out * land, 0.0)
			else:
				box(Vector3(land, PLINTH, w), Vector3(face + out * land / 2.0, -PLINTH / 2.0, o.c), _m.stone, "concrete")
				for i in range(1, n):
					var h := -i * rise - ground_y
					box(Vector3(0.3, h, w), Vector3(face + out * (land + (i - 0.5) * 0.3), ground_y + h / 2.0, o.c), _m.stone, "concrete")
				var xa: float = face + out * (land + n * 0.3)
				var xb: float = face + out * land
				_ramp_x(o.c - w / 2.0 + 0.1, o.c + w / 2.0 - 0.1, xa, ground_y, xb, 0.0)
				var link := NavigationLink3D.new()
				link.bidirectional = true
				link.start_position = Vector3(xa + out * 0.35, ground_y, o.c)
				link.end_position = Vector3(xb - out * 0.35, 0.0, o.c)
				add_child(link)


## Modern branch: the white stucco tower round the vestibule, an arched parapet
## up past the roof, a tall arched window and the BANK sign.
func _entry_tower() -> void:
	if vestibule.is_empty():
		return
	var v := vestibule
	var vx: float = (v.x0 + v.x1) / 2.0
	var TW := VEST_W + 0.6
	var front: float = v.z1 + EXT_T / 2.0
	var base_top := SH + ROOF_T + PARAPET
	var top := maxf(floors * SH + ROOF_T + PARAPET + 1.4, base_top + TW / 2.0 + 0.7)
	var yc := top - TW / 2.0
	var st: Material = _m.stucco
	for s: float in [-1.0, 1.0]:
		box(Vector3(0.5, top - 0.6, VEST_D + 0.45), Vector3(vx + s * (TW / 2.0 - 0.25), (top - 0.6) / 2.0, v.z0 + (VEST_D + 0.45) / 2.0), st, "brick")
	box(Vector3(TW, yc - base_top, EXT_T), Vector3(vx, (yc + base_top) / 2.0, v.z1), st, "brick")
	var arch := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = TW / 2.0
	cm.bottom_radius = TW / 2.0
	cm.height = EXT_T
	cm.radial_segments = 32
	arch.mesh = cm
	arch.material_override = st
	arch.rotation_degrees.x = 90.0
	arch.position = Vector3(vx, yc, v.z1)
	add_child(arch)
	# The tall arched window up the front (glass over the panel and the vestibule's wall).
	var glass := flat("tower_glass", Color(0.2, 0.28, 0.36), 0.08, 0.6)
	var gw := VEST_W - 1.4
	var g0 := DOOR_HEAD + 0.35
	var g1 := yc - 0.6
	box(Vector3(gw, g1 - g0, 0.02), Vector3(vx, (g0 + g1) / 2.0, front + 0.012), glass, "glass", 0.0, false)
	var top_glass := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = gw / 2.0
	gm.bottom_radius = gw / 2.0
	gm.height = 0.02
	gm.radial_segments = 24
	top_glass.mesh = gm
	top_glass.material_override = glass
	top_glass.rotation_degrees.x = 90.0
	top_glass.position = Vector3(vx, g1, front + 0.012)
	add_child(top_glass)
	for i in 3:
		var mx := vx - gw / 2.0 + gw * (i + 1) / 4.0
		box(Vector3(0.05, g1 - g0 + gw / 2.0, 0.03), Vector3(mx, (g0 + g1 + gw / 2.0) / 2.0, front + 0.025), flat("mullion", Color(0.85, 0.85, 0.83), 0.4, 0.3), "steel", 0.0, false)
	var sign := Label3D.new()
	sign.text = "BANK"
	sign.font_size = 128
	sign.pixel_size = 0.008
	sign.outline_size = 0
	sign.modulate = Color(0.1, 0.25, 0.5)
	sign.position = Vector3(vx, yc + TW * 0.18, front + 0.03)
	add_child(sign)
	# A low canopy over the doors.
	box(Vector3(VEST_W + 0.4, 0.15, 1.4), Vector3(vx, DOOR_HEAD + 0.35, front + 0.7), flat("canopy_metal", Color(0.22, 0.24, 0.26), 0.5, 0.5), "sheet_metal", 0.0, false)


## The drive-up: lanes along the end wall under a canopy, the first at the
## teller's window, the others with tube pedestals on islands (an ATM in the last).
func _drive_up() -> void:
	if drive_window.is_empty():
		return
	var s := drive_end
	var xe: float = drive_window.x + s * EXT_T / 2.0
	var wz: float = drive_window.z
	var total := drive_lanes * (LANE_W + ISLAND_W)
	var xa := xe
	var xb := xe + s * total
	drive_rect = Rect2(minf(xa, xb), wz - 4.5, absf(xb - xa), 9.0)
	var gy := ground_y
	var curb := flat("island_curb", Color(0.7, 0.7, 0.68), 0.8)
	var yellow := flat("bollard_yellow", Color(0.9, 0.75, 0.1), 0.5)
	var roof_y := gy + 4.3
	var fascia: Material = _m.stone if classic else _m.stucco
	box(Vector3(drive_rect.size.x + 0.6, 0.35, drive_rect.size.y), Vector3(drive_rect.get_center().x + s * 0.3, roof_y + 0.175, wz), _m.roof, "concrete", 0.0, false)
	box(Vector3(drive_rect.size.x + 0.7, 0.7, drive_rect.size.y + 0.1), Vector3(drive_rect.get_center().x + s * 0.3, roof_y + 0.6, wz), fascia, "concrete", 0.0, false)
	for i in drive_lanes:
		var island_c := xe + s * ((i + 1) * LANE_W + i * ISLAND_W + ISLAND_W / 2.0)
		box(Vector3(ISLAND_W, 0.15, 7.0), Vector3(island_c, gy + 0.075, wz), curb, "concrete")
		for zz: float in [wz - 3.2, wz + 3.2]:
			box(Vector3(0.4, roof_y - gy - 0.15, 0.4), Vector3(island_c, gy + 0.15 + (roof_y - gy - 0.15) / 2.0, zz), fascia, "brick")
			cylinder(0.1, 1.0, Vector3(island_c, gy + 0.65, zz + (1.0 if zz > wz else -1.0)), yellow, "steel")
		# The pedestal for the next lane out (the island's outer side), or an ATM.
		if i < drive_lanes - 1 or drive_lanes == 1:
			var n := Node3D.new()
			n.position = Vector3(island_c, gy + 0.15, wz)
			n.rotation_degrees.y = 90.0 if s > 0.0 else -90.0
			add_child(n)
			if i == drive_lanes - 1 or (drive_lanes == 3 and i == 1):
				_f.call("atm", n, 0.75, 0.6)
			else:
				_f.call("vat_pedestal", n, 0.6, 0.55)
		# Lane stripe.
		var lane_c := xe + s * (i * (LANE_W + ISLAND_W) + LANE_W / 2.0)
		box(Vector3(0.12, 0.005, 9.0), Vector3(lane_c + s * (LANE_W / 2.0 - 0.1), gy + 0.013, wz), flat("stripe", Color(0.92, 0.92, 0.88)), "concrete", 0.0, false)
		if _rng.randf() < 0.45:
			var car := Node3D.new()
			car.position = Vector3(lane_c, gy, wz + _rng.randf_range(-0.5, 0.5))
			car.rotation_degrees.y = 90.0 if s > 0.0 else 270.0
			add_child(car)
			_f.car(car, 0.0, 0.0)
	# The teller's sliding drawer under the window.
	box(Vector3(0.35, 0.12, 0.6), Vector3(xe + s * 0.17, 1.0, wz), flat("drawer_steel", Color(0.6, 0.62, 0.63), 0.35, 0.7), "steel", 0.0, false)


# ================================================================== site

func _ground() -> void:
	floor_y = 0.0
	var site := _bounds.merge(Rect2(_bounds.position.x, Z1, _bounds.size.x, 40.0))
	if drive_lanes > 0:
		site = site.merge(drive_rect)
	site = site.grow(28.0)
	box(Vector3(site.size.x, 2.0, site.size.y), Vector3(site.get_center().x, ground_y - 1.0, site.get_center().y), _m.lawn, "concrete")


func _lot() -> void:
	floor_y = 0.0
	var gy := ground_y
	var bx0 := _bounds.position.x
	var bx1 := _bounds.end.x
	var fz := Z1 + (VEST_D if not classic else PORTICO_D + 4 * 0.3) + EXT_T / 2.0
	lot_z = fz + 3.0
	# The front walk from the doors to the lot.
	box(Vector3(bx1 - bx0, 0.02, lot_z - Z1), Vector3((bx0 + bx1) / 2.0, gy, (Z1 + lot_z) / 2.0), _m.concrete, "concrete", 0.0, false)
	# The drive-up strip down the end and round behind.
	var lx0 := bx0 - 2.0
	var lx1 := bx1 + 2.0
	if drive_lanes > 0:
		var xe: float = bx1 if drive_end > 0.0 else bx0
		var xo: float = xe + drive_end * (drive_lanes * (LANE_W + ISLAND_W) + 1.5)
		var sx0 := minf(xe, xo)
		var sx1 := maxf(xe, xo)
		var z0 := Z0 - 7.0
		box(Vector3(sx1 - sx0, 0.02, lot_z - z0), Vector3((sx0 + sx1) / 2.0, gy, (z0 + lot_z) / 2.0), _m.asphalt, "concrete", 0.0, false)
		if wings.is_empty():
			box(Vector3(bx1 - bx0, 0.02, 6.0), Vector3((bx0 + bx1) / 2.0, gy, Z0 - 4.0 - EXT_T), _m.asphalt, "concrete", 0.0, false)
		lx0 = minf(lx0, sx0)
		lx1 = maxf(lx1, sx1)
	var depth := 18.0
	lot_rect = Rect2(lx0, lot_z, lx1 - lx0, depth)
	box(Vector3(lot_rect.size.x, 0.02, depth), Vector3(lot_rect.get_center().x, gy, lot_rect.get_center().y), _m.asphalt, "concrete", 0.0, false)
	box(Vector3(bx1 - bx0, 0.12, 0.2), Vector3((bx0 + bx1) / 2.0, gy + 0.06, lot_z), flat("curb", Color(0.62, 0.62, 0.6)), "concrete", 0.0, false)
	var white := flat("stripe", Color(0.92, 0.92, 0.88))
	var blue := flat("ada_blue", Color(0.15, 0.3, 0.7), 0.6)
	# Two rows of stalls, nosed in from a two-way aisle down the middle.
	var rows := [[lot_z + 0.3, 1.0], [lot_z + depth - 5.6, -1.0]]
	var sw := 2.75
	var n := int((lot_rect.size.x - 4.0) / sw)
	var x0 := lot_rect.get_center().x - n * sw / 2.0
	for ri in rows.size():
		var row: Array = rows[ri]
		var z0: float = row[0]
		for i in n + 1:
			box(Vector3(0.1, 0.005, 5.3), Vector3(x0 + i * sw, gy + 0.013, z0 + 2.65), white, "concrete", 0.0, false)
		for i in n:
			var cx := x0 + (i + 0.5) * sw
			if ri == 0 and absf(cx - entry.x) < sw * 0.6:
				box(Vector3(sw - 0.2, 0.004, 5.2), Vector3(cx, gy + 0.012, z0 + 2.65), blue, "concrete", 0.0, false)    # the accessible stall by the doors
				continue
			if _rng.randf() < 0.4:
				var car := Node3D.new()
				car.position = Vector3(cx + _rng.randf_range(-0.15, 0.15), gy, z0 + 2.65)
				car.rotation_degrees.y = (0.0 if row[1] > 0.0 else 180.0) + _rng.randf_range(-3.0, 3.0)
				add_child(car)
				_f.car(car, 0.0, 0.0)
	var pole := flat("pole", Color(0.35, 0.36, 0.37), 0.5, 0.5)
	for px: float in [lot_rect.position.x + 1.0, lot_rect.end.x - 1.0]:
		cylinder(0.1, 7.5, Vector3(px, gy + 3.75, lot_z + depth / 2.0), pole, "steel")
		box(Vector3(0.8, 0.18, 0.45), Vector3(px, gy + 7.5, lot_z + depth / 2.0), pole, "steel", 0.0, false)
	# A monument sign by the lot with the bank's name.
	var mx: float = lot_rect.end.x - 2.5 if drive_end < 0.0 or drive_lanes == 0 else lot_rect.position.x + 2.5
	var mz := lot_z - 1.4
	box(Vector3(2.6, 1.1, 0.5), Vector3(mx, gy + 0.55, mz), _m.stone if classic else _m.brick, "brick")
	box(Vector3(2.8, 0.1, 0.6), Vector3(mx, gy + 1.15, mz), _m.stone if classic else _m.stucco, "concrete", 0.0, false)
	var l := Label3D.new()
	l.text = bank_name
	l.font_size = 48
	l.pixel_size = 0.004
	l.outline_size = 0
	l.modulate = Color(0.12, 0.15, 0.2) if classic else Color(0.95, 0.95, 0.92)
	l.position = Vector3(mx, gy + 0.65, mz + 0.26)
	add_child(l)
	# The flag by the doors.
	var fx := entry.x + (6.5 if drive_end < 0.0 else -6.5)
	cylinder(0.07, 9.0, Vector3(fx, gy + 4.5, lot_z - 1.5), flat("flagpole", Color(0.85, 0.86, 0.88), 0.3, 0.7), "steel")
	var flag := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(1.5, 0.95, 0.01)
	flag.mesh = fm
	flag.material_override = _m.flag
	flag.position = Vector3(fx + 0.8, gy + 8.4, lot_z - 1.5)
	add_child(flag)


func spawn_candidates() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var x := lot_rect.position.x + 1.5
	while x < lot_rect.end.x - 1.0:
		for dz in [6.5, 9.0, 11.5]:
			out.append(Vector3(x, ground_y, lot_z + dz))
		x += 2.0
	return out


# ================================================================== materials

func _materials() -> void:
	super()
	var stone_b := textured("bank_stone", img_noise(Color(0.84, 0.8, 0.7), 0.04, 32, 21), 1.2, 0.85)
	_m.stone = textures.pick_named("exterior/stone", ["ashlar"], [stone_b], _rng)
	_m.rustic = textures.pick_named("exterior/stone", ["rusticated"], [_m.stone], _rng)
	_m.stucco = textures.pick("exterior/stucco", [flat("eifs", Color(0.93, 0.92, 0.88), 0.9)], _rng)
	if classic:
		_m.brick = _m.stone
	_m.marble = textures.pick_named("floors/marble", ["checker", "carrara", "crema"] if classic else ["carrara", "crema"], [flat("marble_b", Color(0.9, 0.88, 0.84), 0.2)], _rng)
	_m.porcelain = textures.pick_named("floors/tile", ["porcelain"], [_m.tile], _rng)
	_m.lvp = textures.pick_named("floors/wood", ["lvp"], [_m.vct], _rng)
	_m.carpet = textures.pick_named("floors/carpet", ["bank_carpet"], [_m.carpet], _rng)
	_m.paneling = textures.pick("walls/paneling", [_f.wood], _rng)
	_m.travertine = textures.pick_named("walls", ["travertine"], [_m.stone], _rng)
	_m.plaster = textures.pick_named("ceilings", ["plaster"], [flat("plaster", Color(0.95, 0.94, 0.9), 0.9)], _rng)
	_m.act = textures.pick_named("ceilings", ["act"], [_m.act], _rng)
	_m.vault_wall = flat("vault_liner", Color(0.6, 0.61, 0.6), 0.6, 0.35)
	# Riveted steel plate on the vault's walls (own dice).
	var vr := RandomNumberGenerator.new()
	vr.seed = hash([layout_seed, "vault steel"])
	var plates: Array = Array(textures.files("walls")).filter(func(f): return f.get_file().contains("vault_steel"))
	if not plates.is_empty():
		var src := textures.material_for(plates[vr.randi() % plates.size()], "walls") as StandardMaterial3D
		_m.vault_wall = mat("metal_" + src.resource_name, func():
			var m: StandardMaterial3D = src.duplicate()
			m.metallic = 0.55
			m.roughness = 0.45
			return m)
	_m.vault_floor = flat("vault_floor", Color(0.55, 0.55, 0.53), 0.5)
	_m.white_cmu = textures.pick_named("walls", ["cmu_white", "cmu_ivory", "cmu_grey"], [_paints[0]], _rng)
	# Offices: painted drywall in bank colours.
	_paints = []
	for c: Color in [Color(0.88, 0.86, 0.8), Color(0.82, 0.83, 0.82), Color(0.86, 0.82, 0.74), Color(0.78, 0.82, 0.86), Color(0.92, 0.91, 0.88), Color(0.8, 0.78, 0.72)]:
		_paints.append(flat("bank_paint_%s" % c.to_html(), c, 0.85))
	_m.hall_paint = _paints[_rng.randi() % _paints.size()]
	if classic:
		_m.hall_wall = _m.paneling if _rng.randf() < 0.5 else _m.travertine
		_m.hall_floor = _m.marble
		_m.corridor_floor = _m.carpet
		_m.deck = _m.plaster
	else:
		var feature := [Color(0.18, 0.3, 0.48), Color(0.9, 0.9, 0.88), Color(0.6, 0.62, 0.6), Color(0.35, 0.45, 0.4)]
		var fc: Color = feature[_rng.randi() % feature.size()]
		_m.hall_wall = flat("hall_feature_%s" % fc.to_html(), fc, 0.8) if _rng.randf() < 0.5 else _m.hall_paint
		_m.hall_floor = _m.porcelain if _rng.randf() < 0.7 else _m.lvp
		_m.corridor_floor = _m.vct if _rng.randf() < 0.5 else _m.lvp


# ================================================================== furniture

func _furnish_room(r: Dictionary) -> void:
	match r.kind:
		"corridor": _bank_corridor(r)
		"lobby": _banking_hall(r)
		"commons": _light_court(r)
		"vestibule": _vestibule(r)
		"manager", "loan_office", "office": _bank_office(r)
		"conference", "boardroom": _conference(r)
		"open_office": _open_office(r)
		"records": _records(r)
		"teller_work": _teller_work(r)
		"vault": _vault(r)
		"cash_room": _cash_room(r)
		"break_room": _break_room(r)
		"it_room": _it_room(r)
		"drive_teller": _drive_teller(r)
		"restroom": _restroom(r)
		"janitor", "storage": _closet(r)
		"security_office": _security_office(r)
		"coin_room": _coin_room(r)
		"viewing_room": _viewing_room(r)
		"wealth_office": _wealth_office(r)
		"mail_room": _mail_room(r)


func _bank_corridor(r: Dictionary) -> void:
	# A wing's corridor runs along z; the block's along x.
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
	var x: float = lo + _rng.randf_range(2.0, 5.0)
	while x < hi - 2.0:
		_hang_on(r, sides[0] if _rng.randf() < 0.5 else sides[1], "fire_extinguisher", 0.35, x)
		x += _rng.randf_range(12.0, 18.0)
	_hang_on(r, sides[1], "clock", 0.4, _rng.randf_range(lo + 2.0, hi - 2.0))
	for _t in 3:
		if _hang_on(r, sides[0] if _rng.randf() < 0.5 else sides[1], "security_camera", 0.3, _rng.randf_range(lo + 1.0, hi - 1.0)):
			break
	if _rng.randf() < 0.6:
		_place(r, "water_cooler", 0.35, 0.35, {sides = sides})
	if r.floor > 0 and _rng.randf() < 0.5:
		_place(r, "storage_cabinet", 0.9, 0.45, {sides = sides, tall = true})


## The banking hall: the teller line across the back (a gate at one end), the
## queue in front of it, check desks out on the floor, seats and desks round the walls.
func _banking_hall(r: Dictionary) -> void:
	var inner := _inner(r)
	var a0 := inner.position.x
	var a1 := inner.end.x
	for run: Vector2 in [Vector2(a0, gate_x - 0.55), Vector2(gate_x + 0.55, a1)]:
		var w := run.y - run.x
		if w < 0.3:
			continue
		var rect := Rect2(run.x, counter_z, w, COUNTER_D)
		if w >= 1.4:
			_place(r, "teller_counter", w, COUNTER_D, {at = rect, rot = 0.0, tries = 1, args = [classic, true]})
		else:
			_place(r, "counter_gate", w, COUNTER_D, {at = rect, rot = 0.0, tries = 1})
	# Behind the line, against the back wall.
	_place(r, "cash_recycler", 0.7, 0.75, {sides = ["zmin"]})
	_place(r, "storage_cabinet", 0.9, 0.45, {sides = ["zmin"], tall = true})
	_place(r, "shredder", 0.4, 0.3, {sides = ["zmin"]})
	var bsp := _side_span(r, "zmin")
	_hang_on(r, "zmin", "rate_board", 1.6, (bsp.x + bsp.y) / 2.0 + _rng.randf_range(-1.5, 1.5))
	# Modern branches: a self-service kiosk or two on the side walls, out front of the line.
	if not classic and _rng.randf() < 0.6:
		for k in _rng.randi_range(1, 2):
			_place(r, "self_kiosk", 0.55, 0.45, {sides = ["xmin", "xmax"], tall = true})
	# The queue: a stanchion line out from the counter, toward the gate end.
	var qz := counter_z + COUNTER_D + 1.5
	var qL := minf(5.0, (a1 - a0) * 0.4)
	var qx: float = (a0 + a1) / 2.0 + (1.0 if gate_x > (a0 + a1) / 2.0 else -1.0) * (a1 - a0) * 0.15
	_place(r, "stanchions", qL, 0.15, {at = Rect2(qx - qL / 2.0, qz, qL, 0.15), rot = 0.0, tries = 1})
	# Check desks out on the floor.
	var pz0 := qz + 0.8
	var pz1 := inner.end.y - 1.4
	var desks := 2 if a1 - a0 > 11.0 else 1
	for i in desks:
		var dx := a0 + (a1 - a0) * (i + 1) / (desks + 1) + _rng.randf_range(-0.6, 0.6)
		var dz := (pz0 + pz1) / 2.0 + _rng.randf_range(-0.5, 0.5)
		_place(r, "check_desk", 1.6, 0.6, {at = Rect2(dx - 0.8, dz - 0.3, 1.6, 0.6), rot = 0.0, tries = 1})
	var sides := ["xmin", "xmax"]
	_shuffle(sides)
	if classic:
		# The officers' platform: desks along one side wall behind a low rail.
		for i in 2:
			_place(r, "executive_desk", 1.6, 2.4, {sides = [sides[0]]})
		var sp := _side_span(r, sides[0])
		var rx: float = (inner.position.x + 2.9) if sides[0] == "xmin" else (inner.end.x - 2.9 - 0.12)
		var rz0: float = maxf(sp.x, counter_z + COUNTER_D + 1.2)
		var rl: float = minf(4.0, sp.y - rz0 - 1.6)
		if rl > 1.2:
			_place(r, "officer_rail", rl, 0.12, {at = Rect2(rx, rz0 + 0.4, 0.12, rl), rot = 90.0, tries = 1})
		_place(r, "bench", 1.8, 0.5, {sides = [sides[1]]})
		_place(r, "bench", 1.8, 0.5, {sides = ["zmax"]})
		_hang_on(r, sides[1], "wall_flag", 0.3, sp.y - 1.0, [], true)
	else:
		_place(r, "executive_desk", 1.5, 2.3, {sides = [sides[0]]})
		_place(r, "lobby_seats", 2.3, 0.8, {sides = [sides[1], "zmax"]})
		_place(r, "lobby_seats", 1.6, 0.8, {sides = [sides[1], "zmax"]})
		_place(r, "coffee_bar", 1.4, 0.6, {sides = [sides[1]]})
		if _rng.randf() < 0.5:
			_place(r, "coin_machine", 0.7, 0.7, {sides = [sides[0], sides[1]]})
	_place(r, "brochure_rack", 0.6, 0.3, {sides = [sides[1], "zmax"]})
	_place(r, "plant", 0.5, 0.5, {sides = ["zmax"], corner = true})
	_place(r, "plant", 0.5, 0.5, {sides = ["zmax"], corner = true})
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})
	for side: String in sides:
		var ssp := _side_span(r, side)
		_hang_on(r, side, "wall_art", 1.2, (ssp.x + ssp.y) / 2.0 + 1.0)
	_hang_on(r, sides[1], "clock", 0.4, (inner.position.y + inner.end.y) / 2.0 - 1.0)
	var fsp := _side_span(r, "zmax")
	for t: float in [fsp.x + 0.6, fsp.y - 0.6]:
		_hang_on(r, "zmax", "security_camera", 0.3, t)


func _vestibule(r: Dictionary) -> void:
	_place(r, "atm", 0.75, 0.6, {sides = ["xmin", "xmax"]})
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})


func _bank_office(r: Dictionary) -> void:
	var board := _board_side(r, ["xmin", "xmax", "zmin", "zmax"])
	var w := minf(1.6, _across_len(r, board) - 1.4)
	_place(r, "executive_desk", w, 2.4, {sides = [board]})
	_place(r, "credenza", 1.4, 0.5, {sides = [board, _opposite(board)]})
	_place(r, "bookshelf", 1.0, 0.35, {tall = true})
	_place(r, "filing_cabinet", 0.5, 0.65, {tall = true})
	_place(r, "plant", 0.5, 0.5, {corner = true})
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})
	if r.kind == "manager":
		_place(r, "office_safe", 0.6, 0.6, {corner = true})
		if classic:
			_hang_on(r, board, "wall_flag", 0.3, _across_mid(r, board) + 1.2)
	if r.x1 - r.x0 > 4.0 and r.z1 - r.z0 > 4.0:
		_place(r, "waiting_chairs", 1.2, 0.55)
	var sp := _side_span(r, _opposite(board))
	_hang_on(r, _opposite(board), "wall_art", 1.0, (sp.x + sp.y) / 2.0)


func _conference(r: Dictionary) -> void:
	var long_x: bool = r.x1 - r.x0 >= r.z1 - r.z0
	var L: float = (r.x1 - r.x0 if long_x else r.z1 - r.z0) - 1.8
	var D: float = minf(2.6, (r.z1 - r.z0 if long_x else r.x1 - r.x0) - 2.0)
	if r.kind == "boardroom":
		L = minf(L, 6.0)
	else:
		L = minf(L, 4.2)
	if L > 2.2 and D > 1.8:
		_place(r, "board_table", L, D, {center = true, rot = 0.0 if long_x else 90.0})
	var end_side := "xmin" if long_x else "zmin"
	var sp := _side_span(r, end_side)
	_hang_on(r, end_side, "projector_screen" if classic else "wall_tv", 1.6, (sp.x + sp.y) / 2.0)
	_place(r, "credenza", 1.8, 0.5, {sides = ["zmin", "zmax"] if long_x else ["xmin", "xmax"]})
	_place(r, "plant", 0.5, 0.5, {corner = true})
	_hang_on(r, _opposite(end_side), "wall_art", 1.2, (sp.x + sp.y) / 2.0)
	if r.kind == "boardroom":
		_place(r, "water_cooler", 0.35, 0.35, {corner = true})


func _open_office(r: Dictionary) -> void:
	var board := _board_side(r, ["zmin", "zmax"])
	match r.get("variant", "cubicles"):
		"trading":
			_grid_of(r, board, "trading_desk", 1.6, 1.2, 1.8, 1.7, 1.2, 1.0, 0.7)
			_hang_on(r, board, "rate_board", minf(4.0, _across_len(r, board) - 1.0), _across_mid(r, board))
		"call_center":
			_grid_of(r, board, "headset_desk", 3.3, 1.2, 3.6, 1.7, 1.0, 1.0, 0.6)
		_:
			_grid_of(r, board, "cubicle", 1.8, 1.8, 2.0, 2.6, 1.2, 1.2, 0.7)
	_place(r, "copier", 0.9, 0.65)
	_place(r, "filing_cabinet", 0.5, 0.65, {tall = true})
	_place(r, "plant", 0.5, 0.5, {corner = true})


func _records(r: Dictionary) -> void:
	var board := _board_side(r, ["xmin", "xmax", "zmin", "zmax"])
	_grid_of(r, board, "shelving", 1.2, 0.45, 1.3, 1.8, 1.2, 1.4, 1.0)
	for i in 3:
		_place(r, "filing_cabinet", 0.5, 0.65, {tall = true})
	_place(r, "boxes", 0.6, 0.5)


func _teller_work(r: Dictionary) -> void:
	_place(r, "counter", 2.4, 0.65, {args = [true, false]})
	_place(r, "desk", 1.5, 1.3)
	_place(r, "desk", 1.5, 1.3)
	_place(r, "coin_sorter", 0.7, 0.6)
	_place(r, "cash_cart", 0.9, 0.6)
	_place(r, "copier", 0.9, 0.65)
	_place(r, "shredder", 0.4, 0.3, {corner = true})
	_place(r, "storage_cabinet", 0.9, 0.45, {tall = true})
	var sp := _side_span(r, "xmin")
	_hang_on(r, "xmin", "bulletin_board", 1.2, (sp.x + sp.y) / 2.0)


## The vault: safe-deposit boxes round the walls, the cash carts and the gold in the middle.
func _vault(r: Dictionary) -> void:
	var i := _inner(r)
	for side: String in ["zmin", "xmin", "xmax"]:
		for run: Vector2 in _runs(r, side, 0.3, false, 0.1):
			if side != "zmin":
				run.x = maxf(run.x, i.position.y + 0.52)       # past the back wall's boxes
				run.y = minf(run.y, i.end.y - 0.05)
			if run.y - run.x >= 0.8:
				_place(r, "sdb_wall", run.y - run.x, 0.5, {at = _against(r, side, run.x, run.y, 0.5), rot = ROT[side], tries = 1})
	match r.get("variant", "gold"):
		"cash":
			for k in 2:
				_place(r, "cash_pallet", 1.2, 1.0, {center = true})
			_place(r, "cash_cart", 0.9, 0.6, {center = true})
			_place(r, "money_bags", 1.0, 0.8, {center = true})
		"art":
			for k in _rng.randi_range(2, 3):
				_place(r, "art_crate", 1.2, 0.2, {center = true})
			_place(r, "jewelry_case", 1.2, 0.55, {center = true})
			_place(r, "cash_cart", 0.9, 0.6, {center = true})
		"coins":
			for k in 3:
				_place(r, "coin_bags", 1.0, 0.8, {center = true})
			_place(r, "cash_cart", 0.9, 0.6, {center = true})
		_:
			_place(r, "gold_pallet", 1.2, 1.0, {center = true})
			_place(r, "cash_cart", 0.9, 0.6, {center = true})
			_place(r, "cash_cart", 0.9, 0.6, {center = true})
			_place(r, "money_bags", 1.0, 0.8, {center = true})
			_place(r, "money_bags", 1.0, 0.8, {center = true})
	var sp := _side_span(r, "zmax")
	_hang_on(r, "zmax", "security_camera", 0.3, sp.x + 0.5)


func _security_office(r: Dictionary) -> void:
	var side := _board_side(r, ["xmin", "xmax", "zmin", "zmax"])
	var sp := _side_span(r, side)
	_hang_on(r, side, "cctv_wall", minf(2.4, sp.y - sp.x - 0.4), (sp.x + sp.y) / 2.0)
	_at(r, side, "security_desk", minf(1.8, sp.y - sp.x - 0.4), 1.2, 0.9, (sp.x + sp.y) / 2.0, false)
	_place(r, "gun_locker", 0.9, 0.5, {tall = true, corner = true})
	var o := _opposite(side)
	var osp := _side_span(r, o)
	_hang_on(r, o, "key_cabinet", 0.6, (osp.x + osp.y) / 2.0)
	_place(r, "filing_cabinet", 0.5, 0.65, {tall = true})


func _coin_room(r: Dictionary) -> void:
	_place(r, "coin_sorter", 0.7, 0.6)
	_place(r, "coin_sorter", 0.7, 0.6)
	_place(r, "count_table", 1.6, 0.75)
	for i in 2:
		_place(r, "coin_bags", 1.0, 0.7)
	_place(r, "cash_cart", 0.9, 0.6)
	var sp := _side_span(r, "zmin")
	_hang_on(r, "zmin", "security_camera", 0.3, sp.x + 0.4)


func _viewing_room(r: Dictionary) -> void:
	var side := _board_side(r, ["xmin", "xmax", "zmin", "zmax"])
	var sp := _side_span(r, side)
	var n := clampi(int((sp.y - sp.x) / 1.15), 1, 4)
	for i in n:
		var c := sp.x + (i + 0.5) * (sp.y - sp.x) / n
		_place(r, "viewing_booth", 1.05, 1.3, {at = _against(r, side, c - 0.525, c + 0.525, 1.3), rot = ROT[side], tries = 1})
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})


func _wealth_office(r: Dictionary) -> void:
	_place(r, "executive_desk", 1.9, 1.6)
	_place(r, "chesterfield", 1.9, 0.9)
	_place(r, "bar_cart", 0.8, 0.45)
	_place(r, "globe_bar", 0.6, 0.6, {corner = true})
	_place(r, "credenza", 1.6, 0.5)
	_place(r, "plant", 0.5, 0.5, {corner = true})
	for side in ["xmin", "xmax"]:
		var sp := _side_span(r, side)
		_hang_on(r, side, "wall_art", 1.0, (sp.x + sp.y) / 2.0)


func _mail_room(r: Dictionary) -> void:
	_place(r, "mail_sorter", 2.0, 0.7)
	for i in 2:
		_place(r, "mail_cart", 0.9, 0.6)
	_place(r, "shelving", 1.2, 0.45, {tall = true})
	_place(r, "boxes", 0.6, 0.5)
	_place(r, "copier", 0.9, 0.65)


func _cash_room(r: Dictionary) -> void:
	_place(r, "count_table", 1.8, 0.75)
	_place(r, "coin_sorter", 0.7, 0.6)
	_place(r, "office_safe", 0.8, 0.7, {corner = true})
	_place(r, "cash_cart", 0.9, 0.6)
	_place(r, "money_bags", 0.9, 0.7)
	var sp := _side_span(r, "zmin")
	_hang_on(r, "zmin", "security_camera", 0.3, sp.y - 0.4)


func _break_room(r: Dictionary) -> void:
	_place(r, "counter", 2.4, 0.65, {args = [true, true]})
	_place(r, "fridge", 0.8, 0.75, {tall = true})
	_place(r, "round_table", 1.6, 1.6, {center = true})
	if r.x1 - r.x0 > 4.4:
		_place(r, "vending_machine", 0.95, 0.85, {tall = true})
	_place(r, "water_cooler", 0.35, 0.35, {corner = true})
	_place(r, "wastebasket", 0.35, 0.35, {corner = true})
	if _rng.randf() < 0.5:
		_place(r, "sofa", 1.8, 0.9)
	var sp := _side_span(r, "xmin")
	_hang_on(r, "xmin", "bulletin_board", 1.2, (sp.x + sp.y) / 2.0)


func _it_room(r: Dictionary) -> void:
	var side := _board_side(r, ["xmin", "xmax", "zmin"])
	for i in 3:
		_place(r, "server_rack", 0.6, 1.0, {sides = [side], tall = true})
	_place(r, "storage_cabinet", 0.9, 0.45, {tall = true})
	_place(r, "boxes", 0.6, 0.5)


func _drive_teller(r: Dictionary) -> void:
	var wside := "xmax" if drive_end > 0.0 else "xmin"
	if not drive_window.is_empty():
		var z: float = drive_window.z
		var i := _inner(r)
		var x: float = i.end.x - COUNTER_D if wside == "xmax" else i.position.x
		_place(r, "teller_counter", 1.8, COUNTER_D, {at = Rect2(x, z - 0.9, COUNTER_D, 1.8), rot = fmod(ROT[wside] + 180.0, 360.0), tries = 1, args = [false, false]})
	_place(r, "tube_terminal", 0.6, 0.6, {sides = [wside]})
	_place(r, "cash_recycler", 0.7, 0.75, {sides = [wside, "zmin"]})
	_place(r, "desk", 1.4, 1.3)
	_place(r, "storage_cabinet", 0.9, 0.45, {tall = true})
	_hang_on(r, "zmin", "security_camera", 0.3, r.x0 + 0.6)


# ================================================================== occupants

func _spawn_enemies() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed * 7 + 5
	var n := clampi(4 + roundi(room_total * 0.32) + rng.randi_range(-1, 1), 5, 14)
	var cands: Array = plan.filter(func(r): return r.kind not in ["stair", "storage", "janitor", "vestibule"] and r.spots.size() > 4)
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
	# Someone watches the front doors from the banking hall, someone sits on the vault.
	for kind: String in ["vault", "lobby"]:
		for r: Dictionary in pool:
			if r.kind == kind:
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
		var role := "holder" if (i <= 1 or rng.randf() < 0.55) else "pusher"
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
