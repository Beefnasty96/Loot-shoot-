class_name DeptStoreMap
extends MallMap
## A generated department store standing on its own, different every load: two to four
## floors of departments round a pair of stacked escalators, the back rooms along the rear
## wall. Three kinds of building: a grand one downtown (limestone, tall windows, awnings
## over the show windows, a blade sign; on a street, with a small lot across it), a 1960s
## one (a pale box with fins and a long thin canopy) or a modern one (stone, glass over the
## doors). You start in the parking lot. 9-20 occupants.
##
## Plan of a floor (x along the front, +z toward the lot):
##   front band   z in [rz1, Z1]    departments; on the ground floor the main aisle from the
##                                  front doors runs through it, show windows either side
##   ring         a 10-11 ft aisle round the escalators' well (and, in half of them, a
##                light court beside it: open from the ground floor to a skylight)
##   side bands   departments west and east of the ring; sometimes an aisle out to side doors
##   back band    z in [zs, rz0]    departments, the elevator lobby through it
##   back strip   z in [Z0, zs]     stairs at both ends, elevators, stockrooms, receiving and
##                                  its dock, security, fitting rooms, restrooms, offices;
##                                  doors join them, so there's a way round behind the store
## Departments are open to the aisles and mostly to each other. Some have a partition
## between them with a wide opening; one or two a floor are shops of their own, walled off
## with a single way in.
## Each storey has its own trades: cosmetics, jewelry, shoes and menswear at street level,
## women's over that, then children's and toys, furniture and housewares at the top.
## Sizes: aisles 10 ft, escalators at 30 degrees, departments 1,000-2,500 sq ft, stairs in
## fire walls at both ends, a dock door 8 x 9 ft.

const DEPT_ID := "department_store"
const DEPT_STYLES := ["grand", "midcentury", "modern"]
const OPENISH := ["aisle", "well"]
const BACK := 6.7                ## Depth of the back strip, 22 ft (the stairs need it).
const MAIN_W := 5.2              ## The main aisle, 17 ft: two pairs of doors.
const LIFT_W := 3.6              ## The elevator lobby and the two shafts behind it.
## Rooms behind the scenes, joined to each other by doors.
const STAFF := ["stock", "receiving", "security", "office", "break_room"]
## Fixture sets: [function, width, depth, weight].
const CLOTHES := [["round_rack", 1.0, 1.0, 3], ["four_way", 1.2, 1.2, 4], ["clothing_rail", 1.8, 0.6, 2], ["display_table", 1.4, 0.9, 2], ["mannequin", 0.5, 0.5, 1]]
const CLOTHES_WALL := [["wall_rail", 2.4, 0.6], ["wall_rail", 2.4, 0.6], ["wall_shelves", 2.0, 0.45]]
## Every department: its sign, its floor (carpet, wood, marble, tile), what stands on the
## floor and along the walls, and how far apart the pieces are.
const DEPTS := {
	cosmetics = {sign = "COSMETICS", floor = "marble", pitch = [3.9, 3.6], fix = [["cosmetics_island", 2.6, 2.3, 3], ["cosmetics_counter", 2.4, 0.6, 2]], wall = [["cosmetics_wall", 2.4, 0.45]]},
	fragrance = {sign = "FRAGRANCE", floor = "marble", pitch = [2.7, 2.6], fix = [["perfume_table", 1.3, 1.3, 3], ["cosmetics_counter", 1.8, 0.6, 3]], wall = [["cosmetics_wall", 2.4, 0.45]]},
	jewelry = {sign = "FINE JEWELRY", floor = "carpet", pitch = [3.0, 2.5], fix = [["jewelry_case", 2.2, 0.6, 1]], wall = [["jewelry_case", 2.2, 0.6]], shop = true},
	handbags = {sign = "HANDBAGS", floor = "marble", pitch = [2.7, 2.5], fix = [["handbag_wall", 1.5, 0.4, 2], ["tie_table", 1.5, 0.8, 2]], wall = [["handbag_wall", 2.5, 0.4]]},
	womens_shoes = {sign = "WOMEN'S SHOES", floor = "carpet", pitch = [2.8, 2.4], fix = [["shoe_table", 1.6, 0.9, 2], ["shoe_seats", 2.0, 0.65, 2]], wall = [["shoe_wall", 2.6, 0.45]]},
	accessories = {sign = "ACCESSORIES", floor = "marble", pitch = [2.5, 2.4], fix = [["tie_table", 1.5, 0.8, 3], ["sunglass_spinner", 0.6, 0.6, 1], ["display_table", 1.4, 0.9, 1]], wall = [["hat_wall", 2.0, 0.4], ["handbag_wall", 2.5, 0.4]]},
	mens_furnishings = {sign = "MEN'S FURNISHINGS", floor = "wood", pitch = [2.6, 2.4], fix = [["tie_table", 1.5, 0.8, 3], ["display_table", 1.4, 0.9, 2]], wall = [["shirt_wall", 2.4, 0.5]]},
	mens_suits = {sign = "MEN'S SUITS", floor = "wood", pitch = [2.8, 2.3], fix = [["clothing_rail", 2.0, 0.6, 4], ["mannequin", 0.5, 0.5, 1]], wall = [["wall_rail", 2.4, 0.6], ["shirt_wall", 2.4, 0.5]], shop = true},
	mens_casual = {sign = "MEN'S SPORTSWEAR", floor = "wood", pitch = [2.5, 2.4], fix = CLOTHES, wall = CLOTHES_WALL},
	mens_shoes = {sign = "MEN'S SHOES", floor = "wood", pitch = [2.8, 2.4], fix = [["shoe_table", 1.6, 0.9, 2], ["shoe_seats", 2.0, 0.65, 1]], wall = [["shoe_wall", 2.6, 0.45]]},
	gifts = {sign = "GIFTS", floor = "tile", pitch = [2.8, 2.3], fix = [["gondola", 2.0, 0.8, 2], ["china_table", 1.5, 0.9, 1], ["tie_table", 1.5, 0.8, 1]], wall = [["wall_shelves", 2.0, 0.45]]},
	dresses = {sign = "DRESSES", floor = "carpet", pitch = [2.5, 2.4], fix = [["clothing_rail", 1.8, 0.6, 3], ["four_way", 1.2, 1.2, 2], ["gown_form", 0.6, 0.6, 1]], wall = CLOTHES_WALL},
	womens = {sign = "WOMEN'S SPORTSWEAR", floor = "carpet", pitch = [2.5, 2.4], fix = CLOTHES, wall = CLOTHES_WALL},
	career = {sign = "CAREER COLLECTIONS", floor = "carpet", pitch = [2.5, 2.4], fix = CLOTHES, wall = CLOTHES_WALL},
	petites = {sign = "PETITES", floor = "carpet", pitch = [2.5, 2.4], fix = CLOTHES, wall = CLOTHES_WALL},
	juniors = {sign = "JUNIORS", floor = "wood", pitch = [2.5, 2.4], fix = CLOTHES, wall = CLOTHES_WALL},
	coats = {sign = "COATS", floor = "carpet", pitch = [2.8, 2.3], fix = [["clothing_rail", 2.0, 0.6, 4], ["round_rack", 1.0, 1.0, 2]], wall = [["wall_rail", 2.4, 0.6]], shop = true},
	sleepwear = {sign = "SLEEPWEAR & ROBES", floor = "carpet", pitch = [2.5, 2.4], fix = CLOTHES, wall = CLOTHES_WALL},
	denim = {sign = "DENIM", floor = "wood", pitch = [2.5, 2.4], fix = [["display_table", 1.4, 0.9, 3], ["four_way", 1.2, 1.2, 2]], wall = [["shirt_wall", 2.4, 0.5]]},
	bridal = {sign = "BRIDAL SALON", floor = "carpet", pitch = [2.9, 2.7], fix = [["gown_form", 0.6, 0.6, 4], ["clothing_rail", 2.0, 0.6, 2], ["shoe_seats", 1.3, 0.65, 1]], wall = [["wall_rail", 2.4, 0.6]], shop = true},
	girls = {sign = "GIRLS", floor = "carpet", pitch = [2.4, 2.3], fix = CLOTHES, wall = CLOTHES_WALL},
	boys = {sign = "BOYS", floor = "carpet", pitch = [2.4, 2.3], fix = CLOTHES, wall = CLOTHES_WALL},
	infants = {sign = "INFANTS", floor = "carpet", pitch = [2.6, 2.4], fix = [["crib", 1.4, 0.8, 2], ["round_rack", 0.9, 0.9, 2], ["display_table", 1.4, 0.9, 1]], wall = CLOTHES_WALL},
	toys = {sign = "TOYS", floor = "tile", pitch = [2.9, 2.2], fix = [["gondola", 2.2, 0.8, 4], ["toy_bin", 1.2, 0.9, 2]], wall = [["wall_shelves", 2.0, 0.45]]},
	luggage = {sign = "LUGGAGE", floor = "carpet", pitch = [2.9, 2.1], fix = [["luggage_row", 2.2, 0.5, 1]], wall = [["luggage_row", 2.2, 0.5], ["wall_shelves", 2.0, 0.45]]},
	linens = {sign = "BED & BATH", floor = "carpet", pitch = [3.4, 3.1], fix = [["bed_set", 2.2, 2.1, 2], ["gondola", 2.2, 0.8, 3]], wall = [["wall_shelves", 2.0, 0.45]]},
	furniture = {sign = "FURNITURE", floor = "wood", pitch = [4.6, 3.9], fix = [["living_set", 3.3, 2.6, 4], ["dining_set", 1.8, 1.9, 1]], wall = [["hutch", 1.3, 0.45], ["sideboard", 1.5, 0.45], ["armoire", 1.1, 0.6]]},
	bedroom = {sign = "BEDROOMS", floor = "carpet", pitch = [3.5, 3.5], fix = [["bed_set", 2.2, 2.1, 1]], wall = [["dresser", 1.4, 0.5], ["armoire", 1.1, 0.6]]},
	dining = {sign = "DINING ROOMS", floor = "wood", pitch = [3.6, 3.6], fix = [["dining_set", 1.8, 1.9, 1]], wall = [["hutch", 1.3, 0.45], ["sideboard", 1.5, 0.45]]},
	lamps = {sign = "LAMPS", floor = "wood", pitch = [2.7, 2.3], fix = [["lamp_table", 1.7, 0.9, 1]], wall = [["lamp_table", 1.7, 0.6], ["wall_shelves", 2.0, 0.45]]},
	rugs = {sign = "FLOOR COVERINGS", floor = "wood", pitch = [3.6, 2.9], fix = [["rug_pile", 2.6, 1.7, 1]], wall = [["rug_rolls", 2.2, 0.5]]},
	china = {sign = "CHINA & CRYSTAL", floor = "carpet", pitch = [2.7, 2.3], fix = [["china_table", 1.6, 0.9, 3], ["jewelry_case", 2.0, 0.6, 1]], wall = [["hutch", 1.3, 0.45], ["wall_shelves", 2.0, 0.45]], shop = true},
	kitchen = {sign = "HOUSEWARES", floor = "tile", pitch = [2.9, 2.2], fix = [["cookware_table", 1.7, 0.9, 2], ["gondola", 2.2, 0.8, 3]], wall = [["wall_shelves", 2.0, 0.45]]},
	electronics = {sign = "TV & STEREO", floor = "carpet", pitch = [2.8, 2.4], fix = [["device_table", 2.0, 0.9, 2], ["gondola", 2.0, 0.8, 1], ["record_bin", 1.4, 0.8, 1]], wall = [["tv_wall", 2.4, 0.5]], shop = true},
	appliances = {sign = "APPLIANCES", floor = "tile", pitch = [3.2, 2.7], fix = [["appliance_row", 2.4, 0.7, 1]], wall = [["appliance_row", 2.4, 0.7]]},
	cafe = {sign = "TEA ROOM", floor = "tile", pitch = [2.7, 2.7], fix = [["food_table", 1.8, 1.8, 1]], wall = [["planter", 0.9, 0.9]]},
}
## What each storey sells, best spots first ("main" ones get the front of the ground floor).
const MAIN := ["cosmetics", "fragrance", "jewelry"]
const STREET := ["handbags", "womens_shoes", "accessories", "mens_furnishings", "mens_suits", "mens_casual", "mens_shoes", "gifts", "jewelry", "denim"]
const WOMENS := ["dresses", "womens", "career", "petites", "juniors", "coats", "sleepwear", "denim", "bridal", "womens_shoes"]
const FAMILY := ["girls", "boys", "infants", "toys", "luggage", "linens", "gifts", "electronics"]
const HOME := ["furniture", "bedroom", "dining", "lamps", "rugs", "china", "kitchen", "electronics", "appliances", "linens", "cafe"]
## Departments where people try clothes on: fitting rooms go on floors that have them.
const WORN := ["dresses", "womens", "career", "petites", "juniors", "coats", "sleepwear", "denim", "bridal", "mens_suits", "mens_casual", "girls", "boys"]

var layout := "well"             ## "well" (the escalators alone) or "court" (a light court beside them).
var want_layout := ""            ## Tests: this one instead of a roll.
var want_floors := 0
var store_name := ""
var esc := Rect2()               ## The escalators' well.
var light_court := Rect2()       ## The light court, or empty.
var hub := Rect2()              ## The aisle round them, its outside.
var zs := 0.0                    ## Where the sales floor ends and the back strip starts.
var depts: Array = []            ## Every department room.
var side_doors := 0              ## Side doors on the west (-1) or east (1), 0 none.
var dock := Vector3.ZERO         ## The receiving dock's door outside.
var lift_doors := 0              ## Elevator doors hung (two a floor).
var _open := {}                  ## Pairs of rooms with no wall between them ("name|name").
var _strips := false
var _aisle_lights := {}          ## Floor -> the lights of its front and back aisles.


func build() -> void:
	storey_h = SH
	batch_band = SH
	if batch_cell == 5.0:
		batch_cell = 10.0
	nav_cell = 0.15
	_rng.seed = layout_seed
	clear_text = "STORE CLEAR"
	if textures == null:
		textures = TexturePool.new(MALL_ID, TexturePool.DEFAULT_ROOT, ["school", "bank", "theater", "suburban_house"])
	style = DEPT_STYLES[_rng.randi() % DEPT_STYLES.size()]
	var t := _rng.randf()
	floors = 2 if t < 0.32 else (3 if t < 0.75 else 4)
	if style == "grand":
		floors = 3 if t < 0.55 else 4            # downtown they went up, not out
	if want_floors > 0:
		floors = want_floors
	layout = "court" if _rng.randf() < 0.5 else "well"
	if want_layout != "":
		layout = want_layout
	ground_y = 0.0
	var deco := RandomNumberGenerator.new()
	deco.seed = layout_seed * 31 + 7
	xmas = deco.randf() < 0.2            # dressed for Christmas, 1 in 5 like the mall
	_f = DeptFurniture.new(self, _rng)
	_environment()
	_materials()
	_f.set("flag_mat", _m.flag)
	await _step(0.02, "Planning the store")
	_plan()
	_resolve_connections()
	_open_edges()
	_make_pieces()
	_exterior_openings()
	await _step(0.06, "Building walls")
	await _build_walls()
	await _step(0.32, "Floors, ceilings and lights")
	_strips = true
	_build_finishes()
	_strips = false
	await _step(0.4, "Escalators and stairs")
	_build_stairs()
	_build_specials()
	await _step(0.46, "The street and the parking lot")
	_ground()
	_lot()
	await _step(0.5, "Stocking the departments")
	await _furnish_all()
	floor_y = 0.0
	var site := _bounds.merge(lot_rect)
	nav_aabb = AABB(Vector3(site.position.x - 6.0, -1.0, site.position.y - 6.0), Vector3(site.size.x + 12.0, floors * SH + 3.0, site.size.y + 8.0))
	player_start = Vector3(entry.x, 0.05, lot_rect.end.y - 2.5)
	player_yaw = 0.0
	look_target = entry + Vector3(0, 1.5, 0)
	summary = "%s, %d floors, %d departments%s" % [style, floors, depts.size(), ", a light court" if layout == "court" else ""]
	label3d("DEPARTMENT STORE  #%d\n%s" % [layout_seed, summary], Vector3(entry.x, 3.9, front_line + 1.0), 40)


# ================================================================== plan

func roll_plan() -> String:
	return "block"


## Cut a..b into pieces about `want` wide, the cuts pushed about a little.
func _cut(a: float, b: float, want: float) -> Array:
	var L := b - a
	var n := maxi(1, roundi(L / want))
	var at: Array = [a]
	for i in range(1, n):
		at.append(a + L * i / n + _rng.randf_range(-0.12, 0.12) * L / n)
	at.append(b)
	var out: Array = []
	for i in n:
		out.append(Vector2(at[i], at[i + 1]))
	return out


func _plan() -> void:
	has = {gym = false, auditorium = false, cafeteria = false, pool = false, lockers = false}
	atrium = false
	_mirror = false
	var W := _rng.randf_range(40.0, 50.0) if floors == 4 else _rng.randf_range(44.0, 58.0)
	var court_on := layout == "court"
	var vz := _rng.randf_range(7.0, 8.6) if court_on else _rng.randf_range(4.6, 6.0)
	var aw := _rng.randf_range(3.0, 3.4)
	var lw := _rng.randf_range(6.5, 9.0) if court_on else 0.0
	var front := _rng.randf_range(8.5, 11.0)
	var back := _rng.randf_range(7.5, 9.5)
	X0 = -W / 2.0
	X1 = W / 2.0
	Z1 = vz / 2.0 + aw + front
	zs = -(vz / 2.0 + aw + back)
	Z0 = zs - BACK
	# The ring: the well, the light court on one side of it, an aisle round them both.
	var rw := ESC_RUN + 2.0 * aw + ((aw + lw) if court_on else 0.0)
	var cx := clampf(_rng.randf_range(-0.1, 0.1) * W, X0 + 8.5 + rw / 2.0, X1 - 8.5 - rw / 2.0)
	hub = Rect2(cx - rw / 2.0, -vz / 2.0 - aw, rw, vz + 2.0 * aw)
	var esc_west := _rng.randf() < 0.5
	var ex0 := hub.position.x + aw if (esc_west or not court_on) else hub.end.x - aw - ESC_RUN
	esc = Rect2(ex0, -vz / 2.0, ESC_RUN, vz)
	if court_on:
		light_court = Rect2(ex0 + ESC_RUN + aw if esc_west else hub.position.x + aw, -vz / 2.0, lw, vz)
	var rz0 := hub.position.y
	var rz1 := hub.end.y
	var bx := clampf(cx + _rng.randf_range(-0.3, 0.3) * rw, X0 + 14.0, X1 - 14.0)
	side_doors = [-1, 1, 0][_rng.randi() % 3]
	entry = Vector3(cx, 0.0, Z1)
	for f in floors:
		# Aisles.
		var tag := "" if f == 0 else " (floor %d)" % (f + 1)
		_room_of("Front aisle" + tag, "aisle", f, hub.position.x, hub.end.x, vz / 2.0, rz1)
		_room_of("Back aisle" + tag, "aisle", f, hub.position.x, hub.end.x, rz0, -vz / 2.0)
		_room_of("West aisle" + tag, "aisle", f, hub.position.x, hub.position.x + aw, -vz / 2.0, vz / 2.0)
		_room_of("East aisle" + tag, "aisle", f, hub.end.x - aw, hub.end.x, -vz / 2.0, vz / 2.0)
		if court_on:
			var mx := maxf(esc.position.x, light_court.position.x)
			_room_of("Landing" + tag, "aisle", f, mx - aw, mx, -vz / 2.0, vz / 2.0)
		var wells: Array = [["Escalators", esc]] + ([["Light court", light_court]] if court_on else [])
		for w: Array in wells:
			var rc: Rect2 = w[1]
			var q := _room_of(w[0] + tag, "well" if f == 0 else "void", f, rc.position.x, rc.end.x, rc.position.y, rc.end.y)
			q.court = w[0] == "Light court"
			if f > 0:
				_rails_for(f)
		var lobby := _room_of("Elevator lobby" + tag, "aisle", f, bx - LIFT_W / 2.0, bx + LIFT_W / 2.0, zs, rz0)
		lobby.lift = true
		# Departments round them.
		var here: Array = []
		var fronts: Array = []
		if f == 0:
			var ma := _room_of("Main aisle", "aisle", 0, cx - MAIN_W / 2.0, cx + MAIN_W / 2.0, rz1, Z1)
			ma.main = true
			fronts = _cut(X0, cx - MAIN_W / 2.0, 12.0) + _cut(cx + MAIN_W / 2.0, X1, 12.0)
		else:
			fronts = _cut(X0, X1, 13.0)
		for p: Vector2 in fronts:
			here.append({x0 = p.x, x1 = p.y, z0 = rz1, z1 = Z1, near = absf((p.x + p.y) / 2.0 - cx)})
		for side in [-1, 1]:
			var a := X0 if side < 0 else hub.end.x
			var b := hub.position.x if side < 0 else X1
			if f == 0 and side_doors == side:
				var sa := _room_of("Side aisle", "aisle", 0, a, b, -1.6, 1.6)
				sa.side = side
				here.append({x0 = a, x1 = b, z0 = rz0, z1 = -1.6, near = 50.0})
				here.append({x0 = a, x1 = b, z0 = 1.6, z1 = rz1, near = 50.0})
			else:
				here.append({x0 = a, x1 = b, z0 = rz0, z1 = rz1, near = 40.0})
		for p: Vector2 in _cut(X0, bx - LIFT_W / 2.0, 12.5) + _cut(bx + LIFT_W / 2.0, X1, 12.5):
			here.append({x0 = p.x, x1 = p.y, z0 = zs, z1 = rz0, near = 60.0})
		_assign(here, f)
		_back_strip(f, bx)
	_join_floors()
	store_name = ANCHORS[_rng.randi() % ANCHORS.size()]
	_finish_looks()
	room_total = depts.size()
	_measure()
	front_line = _bounds.end.y + (4.0 if style == "grand" else 2.5)


## Gaps in the railing for the escalators: where the ones from below arrive, and, on every
## floor but the top one, where the next pair sets off.
func _rails_for(f: int) -> void:
	var h := ESC_W + 0.15 + 0.12
	for c: float in ([esc.end.x, esc.position.x] if f < floors - 1 else [esc.end.x]):
		_rail_gaps.append({axis = "x", c = c, lo = -h, hi = h, band = f})


## Which department goes where on a floor.
func _assign(here: Array, f: int) -> void:
	var list: Array
	if f == 0:
		list = STREET.duplicate()
	elif floors == 2:
		list = _some(WOMENS, 4) + _some(FAMILY, 2) + _some(HOME, 5)
	elif f == 1:
		list = WOMENS.duplicate()
	elif floors == 3:
		list = _some(FAMILY, 4) + _some(HOME, 7)
	elif f == 2:
		list = FAMILY.duplicate() + _some(["mens_casual", "sleepwear", "juniors", "womens"], 2)
	else:
		list = HOME.duplicate()
	_shuffle(list)
	if f == 0:
		here.sort_custom(func(p, q): return p.near < q.near)
		list = MAIN.slice(0, 2) + list
	var k := 0
	var used := {}
	for h: Dictionary in here:
		var id: String = list[k % list.size()]
		while used.has(id) and k < list.size() - 1:
			k += 1
			id = list[k % list.size()]
		k += 1
		used[id] = true
		var r := _room_of(_title(DEPTS[id].sign), "dept", f, h.x0, h.x1, h.z0, h.z1)
		r.dept = id
		depts.append(r)


func _title(s: String) -> String:
	return s.left(1) + s.substr(1).to_lower()


func _some(from: Array, n: int) -> Array:
	var a := from.duplicate()
	_shuffle(a)
	return a.slice(0, n)


## The back strip of a floor: a stair on each end, the elevators behind their lobby, and
## the rooms between.
func _back_strip(f: int, bx: float) -> void:
	for s in [-1.0, 1.0]:
		var a := X0 if s < 0.0 else X1 - STAIR_W
		var st := _room_of("West stair" if s < 0.0 else "East stair", "stair", f, a, a + STAIR_W, Z0, zs)
		st.end = s
	_room_of("Elevators", "elevator", f, bx - LIFT_W / 2.0, bx + LIFT_W / 2.0, Z0, zs)
	var runs: Array = [Vector2(X0 + STAIR_W, bx - LIFT_W / 2.0), Vector2(bx + LIFT_W / 2.0, X1 - STAIR_W)]
	if runs[1].y - runs[1].x > runs[0].y - runs[0].x:
		runs.reverse()                   # the long one first
	var worn := depts.any(func(r): return r.floor == f and r.dept in WORN)
	var top := f == floors - 1
	var wants: Array
	if f == 0:
		wants = [[["receiving", "Receiving", 7.5]], [["security", "Security office", 3.8]]]
	elif top:
		wants = [[["restroom", "Men's restroom", 3.3], ["restroom", "Women's restroom", 3.3]], [["office", "Store manager's office", 4.2], ["break_room", "Employee break room", 4.6]]]
		if worn:
			wants[0].append(["fitting", "Fitting rooms", 5.4])
	else:
		wants = [[["fitting", "Fitting rooms", 5.4]], [["fitting", "Fitting rooms", 5.4]]] if worn else [[["office", "Credit office", 4.2]], []]
	for i in 2:
		_fill_strip(f, runs[i], wants[i])


func _fill_strip(f: int, run: Vector2, want: Array) -> void:
	var L := run.y - run.x
	var items := want.duplicate()
	var used := 0.0
	for it: Array in items:
		used += it[2]
	while used > L and not items.is_empty():
		used -= items.pop_back()[2]
	var rest := L - used
	if items.is_empty() or rest >= 3.0:
		var n := 1 if rest < 13.0 else 2
		for i in n:
			items.insert(_rng.randi_range(0, items.size()), ["stock", "Stockroom", rest / n])
		rest = 0.0
	var x := run.x
	for it: Array in items:
		var w: float = it[2] + rest / items.size()
		_room_of(it[1], it[0], f, x, x + w, Z0, zs)
		x += w


func _pair(a: Dictionary, b: Dictionary) -> String:
	return "%s|%s" % [a.name, b.name] if a.name < b.name else "%s|%s" % [b.name, a.name]


func _is_open(a: Dictionary, b: Dictionary) -> bool:
	return _open.has(_pair(a, b))


## What's between every two rooms on a floor that touch: nothing, a partition with a wide
## opening, a door, or a plain wall.
func _join_floors() -> void:
	var p_open: float = {grand = 0.3, midcentury = 0.5, modern = 0.65}[style]
	for f in floors:
		var here: Array = plan.filter(func(r): return r.floor == f)
		var sales: Array = here.filter(func(r): return r.kind == "dept")
		var aisles: Array = here.filter(func(r): return r.kind == "aisle")
		# One or two departments are shops of their own, if they have a good stretch of aisle.
		var mouths := {}
		for r: Dictionary in sales:
			for q: Dictionary in aisles:
				var s := _shared(r, q)
				if not s.is_empty() and s.hi - s.lo > 3.0 and (not mouths.has(r.name) or s.hi - s.lo > mouths[r.name].w):
					mouths[r.name] = {room = q, w = s.hi - s.lo}
		var shops := 0
		for r: Dictionary in sales:
			if shops < 2 and mouths.has(r.name) and DEPTS[r.dept].get("shop", false) and _rng.randf() < 0.6:
				r.shop = true
				shops += 1
		for i in here.size():
			for j in range(i + 1, here.size()):
				var a: Dictionary = here[i]
				var b: Dictionary = here[j]
				var s := _shared(a, b)
				if s.is_empty():
					continue
				var span: float = s.hi - s.lo
				if a.kind in OPENISH and b.kind in OPENISH:
					_open[_pair(a, b)] = true
				elif (a.kind == "aisle" and b.kind == "dept") or (a.kind == "dept" and b.kind == "aisle"):
					var d: Dictionary = a if a.kind == "dept" else b
					var q: Dictionary = b if d == a else a
					if d.get("shop", false):
						if mouths[d.name].room == q:
							_connect(d, q, "open", minf(3.4, span - 1.0), {head = 2.7}, (s.lo + s.hi) / 2.0)
					elif span > 1.3:
						_open[_pair(a, b)] = true
				elif a.kind == "dept" and b.kind == "dept" and span > 2.4:
					var shut: bool = a.get("shop", false) or b.get("shop", false)
					if shut and mouths.has(a.name) and mouths.has(b.name):
						continue
					if not shut and _rng.randf() < p_open:
						_open[_pair(a, b)] = true
					else:
						_connect(a, b, "open", clampf(span * 0.4, 1.8, 4.0), {head = 2.7}, (s.lo + s.hi) / 2.0)
		# The back strip: each room onto the floor, and the staff's onto each other.
		for r: Dictionary in here:
			if r.kind in ["dept", "aisle", "well", "void", "elevator"]:
				continue
			var best: Dictionary = {}
			var bw := 0.0
			for q: Dictionary in sales + aisles:
				var s := _shared(r, q)
				if not s.is_empty() and s.hi - s.lo > bw:
					bw = s.hi - s.lo
					best = q
			if bw < 1.3:
				continue
			var e := _shared(r, best)
			match r.kind:
				"fitting":
					_connect(r, best, "open", 1.4, {head = 2.3}, clampf((r.x0 + r.x1) / 2.0, e.lo, e.hi))
				"stair":
					_connect(r, best, "door", 0.95, _door("steel"), (r.x0 + r.x1) / 2.0)
				_:
					_connect(r, best, "door", 0.95, _door("wood" if r.kind in ["office", "restroom"] else "steel"))
			if r.kind in STAFF:
				for q: Dictionary in here:
					if q.kind in STAFF and q.x0 > r.x0 and not _shared(r, q).is_empty():
						_connect(r, q, "door", 0.95, _door("steel"), Z0 + BACK * 0.5)


## Floors and walls by department.
func _finish_looks() -> void:
	var t := textures
	var look := RandomNumberGenerator.new()
	look.seed = layout_seed * 57 + 5
	var carpets: Array = []
	var kinds: Array = ["mall_carpet_tile_slate", "mall_carpet_tile_taupe", "mall_carpet_tile_plum", "mall_carpet_tile_teal", "bank_carpet_navy", "bank_carpet_charcoal", "pindot", "ogee", "bank_carpet_burgundy"]
	_shuffle(kinds, look)
	for i in 4:
		carpets.append(t.pick_named("floors/carpet", [kinds[i]], [_m.carpet], look))
	var woods: Array = []
	for i in 2:
		woods.append(t.pick_named("floors/wood", ["herringbone", "parquet", "oak", "lvp"], [_m.vct], look))
	var tiles: Array = [t.pick_named("floors/tile", ["porcelain"], [_m.vct], look), t.pick_named("floors/vinyl", ["vct_white", "vct_cream", "vct_speckle"], [_m.vct], look)]
	for r: Dictionary in depts:
		var set: Array = {carpet = carpets, wood = woods, tile = tiles, marble = [_m.cosmetic_floor]}[DEPTS[r.dept].floor]
		r.floor_m = set[look.randi() % set.size()]
		r.wall = _paints[look.randi() % _paints.size()] if look.randf() < 0.55 else _m.mall_wall


## Every stretch with no wall is an opening as far as furniture is concerned: kept clear.
## (Round the escalators it's only a keep-out: you can't walk in from the ends.)
func _open_edges() -> void:
	for i in plan.size():
		for j in range(i + 1, plan.size()):
			var a: Dictionary = plan[i]
			var b: Dictionary = plan[j]
			if a.floor != b.floor or not _is_open(a, b):
				continue
			var s := _shared(a, b)
			var esc_well: bool = (a.kind == "well" and not a.court) or (b.kind == "well" and not b.court)
			var kind := "rail" if esc_well else "group"
			for q: Array in [[a, s.side_a], [b, s.side_b]]:
				q[0].openings.append({side = q[1], c = (s.lo + s.hi) / 2.0, w = s.hi - s.lo, kind = kind})


func _register_spot(r: Dictionary, best: Vector3) -> void:
	if r.kind == "elevator" or (r.kind == "well" and not r.court):
		r.spots = []                     # the shafts; the strip beside the escalators
		return
	super(r, best)


# ================================================================== walls and openings

func _exterior_openings() -> void:
	for r: Dictionary in plan:
		if r.floor > 0:
			continue
		match r.kind:
			"aisle":
				if r.get("main", false):
					for p: Dictionary in _pieces_of(r, "zmax"):
						for s in [-1.0, 1.0]:
							_add_op(p, entry.x + s * 1.1, 1.9, "door", {door = _door("glass", true), head = DOOR_HEAD})
				elif r.has("side"):
					for p: Dictionary in _pieces_of(r, "xmin" if r.side < 0 else "xmax"):
						_add_op(p, 0.0, 1.9, "door", {door = _door("glass", true), head = DOOR_HEAD})
			"stair":
				for p: Dictionary in _pieces_of(r, "xmin" if r.end < 0.0 else "xmax"):
					_add_op(p, zs - 1.0, 0.95, "door", {door = _door("steel"), head = DOOR_HEAD})
			"receiving":
				for p: Dictionary in _pieces_of(r, "zmin"):
					_add_op(p, p.lo + 1.1, 0.95, "door", {door = _door("steel"), head = DOOR_HEAD})
					dock = Vector3(p.hi - 2.1, 0.0, Z0)
	for p: Dictionary in _pieces:
		var r: Dictionary = p.room
		match r.kind:
			"dept":
				if r.floor == 0:
					if p.side == "zmax":
						_bank(p, 2.4, 0.4, 2.75, 3.3 if style != "midcentury" else 4.6, 5)      # show windows
				elif style == "grand":
					_bank(p, 1.5, 0.8, 2.85, 3.0, 12)
				elif style == "midcentury":
					if p.side == "zmax":
						_bank(p, 0.5, 0.6, 2.8, 4.0, 12)                                          # slots between the fins
				elif p.side == "zmax":
					var x := entry.x - 5.4                                                       # a wall of glass over the doors
					while x < entry.x + 5.5:
						_add_op(p, x, 1.8, "window", {sill = 0.25, head = 3.1})
						x += 2.16
			"stair":
				if p.side == "zmin":
					_add_op(p, (p.lo + p.hi) / 2.0, 1.0, "window", {sill = 2.3, head = 3.2})
			"office", "break_room":
				if p.side == "zmin":
					_bank(p, 1.2, 0.95, 2.3, 2.4, 2)


func _paint(r: Dictionary) -> Material:
	match r.kind:
		"aisle", "well", "void":
			return _m.mall_wall
		"dept":
			return r.get("wall", _m.mall_wall)
		"stock", "receiving", "stair", "elevator", "security", "break_room":
			return _m.service_wall
		"restroom":
			return _m.wall_tile
	return _paints[absi(hash(r.name + str(layout_seed))) % 4]


func _ext_mat(r: Dictionary) -> Material:
	if r.floor == 0 and r.z1 > hub.end.y:
		return _m.base_ext
	return _m.ext_main if r.z0 > Z0 + 0.1 else _m.back_ext


func _floor_mat(r: Dictionary) -> Material:
	match r.kind:
		"aisle", "well":
			return _m.mall_floor
		"dept":
			return r.get("floor_m", _m.carpet)
		"stock", "receiving":
			return _m.sealed
		"stair":
			return _m.stair_floor
		"restroom":
			return _m.restroom_floor
		"fitting", "office":
			return _m.carpet
	return _m.vct


func _build_walls() -> void:
	var by := _bands()
	var k := 0
	for b: int in by:
		await _step(0.06 + 0.2 * k / by.size(), "Building walls (floor %d)" % (b + 1))
		k += 1
		var here: Array = by[b]
		floor_y = b * SH
		for i in here.size():
			for j in range(i + 1, here.size()):
				var a: Dictionary = here[i]
				var c: Dictionary = here[j]
				var s := _edge(a, c)
				if s.is_empty() or _is_open(a, c):
					continue
				if a.kind == "void" or c.kind == "void":
					_glass_railing(s, b)
					continue
				var plus: Dictionary = c if s.side_a in ["xmax", "zmax"] else a
				var minus: Dictionary = a if plus == c else c
				var core := "cmu" if _heavy(a) or _heavy(c) else "drywall_partition"
				_wall_along(s.axis, s.c, s.lo, s.hi, [[INT_T / 2.0, core, _paint(plus)], [INT_T / 2.0, core, _paint(minus)]], 1.0, _ops_between(a, c), SH)
	for p: Dictionary in _pieces:
		floor_y = p.band * SH
		var ops: Array = []
		for o: Dictionary in p.ops:
			ops.append_array(_expand(o))
		_wall_along(p.axis, p.c, p.lo, p.hi, [[INT_T, "cmu", _paint(p.room)], [EXT_T - INT_T, "brick", _ext_mat(p.room)]], p.inside, ops, p.height)
	_corner_posts()
	floor_y = 0.0


## Block walls round the stairs, the shafts and the stock; studs everywhere else.
func _heavy(r: Dictionary) -> bool:
	return r.kind in ["stair", "elevator", "stock", "receiving"]


# ================================================================== floors, ceilings, lights

## Long floors and ceilings go down in pieces (see HotelMap): a mesh only takes eight lights.
func box(size: Vector3, pos: Vector3, m: Material, ballistic := "concrete", rot_y_deg := 0.0, collide := true, parent: Node = null) -> Node3D:
	if not _strips or parent != null or rot_y_deg != 0.0 or size.y > 0.31 or maxf(size.x, size.z) <= 7.5:
		return super(size, pos, m, ballistic, rot_y_deg, collide, parent)
	var nx := ceili(size.x / 7.5)
	var nz := ceili(size.z / 7.5)
	var last: Node3D
	for i in nx:
		for j in nz:
			last = super(Vector3(size.x / nx, size.y, size.z / nz), pos + Vector3(-size.x / 2.0 + size.x * (i + 0.5) / nx, 0, -size.z / 2.0 + size.z * (j + 0.5) / nz), m, ballistic, 0.0, collide, null)
	return last


func _build_finishes() -> void:
	for r: Dictionary in plan:
		floor_y = r.floor * SH
		var top: bool = r.floor == floors - 1
		var full := Rect2(r.x0, r.z0, r.x1 - r.x0, r.z1 - r.z0)
		var c := full.get_center()
		if r.kind == "void":
			if top:
				_strips = false
				if r.court or style != "midcentury":
					_skylight(full, floors * SH)
					floor_y = r.floor * SH
				else:
					box(Vector3(full.size.x, ROOF_T, full.size.y), Vector3(c.x, SH + ROOF_T / 2.0, c.y), _m.roof, "concrete")
				# White round the opening, from the top floor's ceiling up to the glass.
				for s in [-1.0, 1.0]:
					box(Vector3(full.size.x + 0.12, SH + ROOF_T - CEIL, 0.06), Vector3(c.x, (SH + ROOF_T + CEIL) / 2.0, c.y + s * (full.size.y / 2.0 + 0.03)), _m.fascia, "drywall", 0.0, false)
					box(Vector3(0.06, SH + ROOF_T - CEIL, full.size.y), Vector3(c.x + s * (full.size.x / 2.0 + 0.03), (SH + ROOF_T + CEIL) / 2.0, c.y), _m.fascia, "drywall", 0.0, false)
				_strips = true
			continue
		if top:
			box(Vector3(full.size.x, ROOF_T, full.size.y), Vector3(c.x, SH + ROOF_T / 2.0, c.y), _m.roof, "concrete")
		if r.kind == "elevator":
			continue
		var rc := full
		if r.kind == "stair":
			var g := _stair_geo(r)
			rc = Rect2(r.x0, g.zf, r.x1 - r.x0, r.z1 - g.zf)
		box(Vector3(rc.size.x, 0.02, rc.size.y), Vector3(rc.get_center().x, 0.01, rc.get_center().y), _floor_mat(r), "concrete", 0.0, false)
		if r.floor > 0:
			box(Vector3(rc.size.x, SLAB, rc.size.y), Vector3(rc.get_center().x, -SLAB / 2.0, rc.get_center().y), _m.slab_white, "concrete")
		match r.kind:
			"stair":
				if top:
					_ceiling(r, CEIL)
				var l := OmniLight3D.new()
				l.position = Vector3(c.x, floor_y + 2.6, r.z1 - 0.8)
				l.light_color = Color(0.95, 0.97, 1.0)
				l.light_energy = 1.1
				l.omni_range = 4.5
				add_child(l)
			"well":
				pass                          # open to the floors above
			_:
				_ceiling(r, CEIL)
	# The edge of each floor round a well, from the drop ceiling up to the railing's fascia.
	for r: Dictionary in plan:
		if r.kind == "void":
			floor_y = (r.floor - 1) * SH
			for s in [-1.0, 1.0]:
				box(Vector3(r.x1 - r.x0, SH - CEIL, 0.06), Vector3((r.x0 + r.x1) / 2.0, (SH + CEIL) / 2.0, (r.z0 if s < 0.0 else r.z1) + s * 0.03), _m.fascia, "drywall", 0.0, false)
				box(Vector3(0.06, SH - CEIL, r.z1 - r.z0), Vector3((r.x0 if s < 0.0 else r.x1) + s * 0.03, (SH + CEIL) / 2.0, (r.z0 + r.z1) / 2.0), _m.fascia, "drywall", 0.0, false)
	floor_y = 0.0


## Fewer lights than the school's rule would give: the departments are side by side with
## nothing between them, with a floor of lights above and below, and a mesh only takes
## eight. One each (two in a long one), two or so along the front and back aisles; the
## lamps in the other aisles feed those. They stay on from further off, since you can see
## clear across a floor (Settings reads "far").
func _room_omnis(r: Dictionary, y: float, color: Color, energy: float) -> Array[OmniLight3D]:
	if r.kind not in ["dept", "aisle"]:
		return super(r, y, color, energy)
	var ends: bool = r.name.begins_with("Front") or r.name.begins_with("Back")
	if r.kind == "aisle" and not ends and not r.get("main", false) and not r.has("side"):
		return _aisle_lights[r.floor]
	var w: float = r.x1 - r.x0
	var d: float = r.z1 - r.z0
	var L := maxf(w, d)
	var n := 2 if L >= (14.0 if r.kind == "aisle" else 15.5) else 1
	var out: Array[OmniLight3D] = []
	for i in n:
		var t := (i + 0.5) / n
		var l := OmniLight3D.new()
		l.position = Vector3(r.x0 + w * t if w >= d else (r.x0 + r.x1) / 2.0, y, (r.z0 + r.z1) / 2.0 if w >= d else r.z0 + d * t)
		l.light_color = Color(1.0, 0.95, 0.87)
		l.omni_range = clampf(Vector3(L / n / 2.0, 2.5, minf(w, d) / 2.0).length() + 1.5, 7.0, 10.0)
		l.omni_attenuation = 0.55
		l.light_energy = energy * 1.35
		l.set_meta("far", 42.0)
		l.add_to_group(LightFixture.GROUP)
		add_child(l)
		out.append(l)
	if ends:
		if not _aisle_lights.has(r.floor):
			_aisle_lights[r.floor] = [] as Array[OmniLight3D]
		_aisle_lights[r.floor].append_array(out)
	return out


# ================================================================== escalators, signs, the front

func _build_specials() -> void:
	floor_y = 0.0
	for f in floors - 1:
		for i in 2:
			var z := (i - 0.5) * (ESC_W + 0.3)
			escalators.append({x0 = esc.position.x, x1 = esc.end.x, z = z, up = i == 0, floor = f})
			_escalator(esc.position.x, esc.end.x, z, f * SH)
	for r: Dictionary in depts:
		_dept_sign(r)
	_store_front_signs()
	# Receiving: the dock door, its bumpers and a light over it.
	if dock != Vector3.ZERO:
		for s in [-1.0, 1.0]:
			var n := Node3D.new()
			n.position = dock + Vector3(0, 0, INT_T / 2.0 + 0.005 if s > 0.0 else -EXT_T / 2.0 - 0.005)
			n.rotation_degrees.y = 0.0 if s > 0.0 else 180.0
			add_child(n)
			(_f as DeptFurniture).dock_door(n, 2.5)
			if s < 0.0:
				box(Vector3(0.25, 0.6, 0.2), n.position + Vector3(-1.5, 0.6, -0.1), _m.rail_black, "steel", 0.0, false)
				box(Vector3(0.25, 0.6, 0.2), n.position + Vector3(1.5, 0.6, -0.1), _m.rail_black, "steel", 0.0, false)


## The department's name over the aisle it opens on: a board hung from the ceiling, or
## over the way in to a walled one.
func _dept_sign(r: Dictionary) -> void:
	var best := {}
	for q: Dictionary in plan:
		if q.kind == "aisle" and q.floor == r.floor:
			var s := _shared(r, q)
			if not s.is_empty() and (best.is_empty() or s.hi - s.lo > best.hi - best.lo):
				best = s
	var y: float = r.floor * SH
	var txt: String = DEPTS[r.dept].sign
	if best.is_empty():
		best = {axis = "z", c = (r.z0 + r.z1) / 2.0, lo = r.x0, hi = r.x1, side_a = "zmin"}
	var along_z: bool = best.axis == "z"
	var mid: float = (best.lo + best.hi) / 2.0
	var w := 0.5 + txt.length() * 0.135
	var at := Vector3(mid, y + 2.56, best.c) if along_z else Vector3(best.c, y + 2.56, mid)
	# (A shop of its own has a wall there: the board goes on the aisle side of it, over the opening.)
	var into := -1.0 if best.side_a in ["zmin", "xmin"] else 1.0      # from the department toward the aisle
	if r.get("shop", false):
		at += (Vector3(0, 0.3, into * 0.16) if along_z else Vector3(into * 0.16, 0.3, 0))
		at.y = y + 2.79
	box(Vector3(w, 0.26, 0.05) if along_z else Vector3(0.05, 0.26, w), at, _m.sign_back, "sheet_metal", 0.0, false)
	for s in [-1.0, 1.0]:
		if not r.get("shop", false):
			box(Vector3(0.015, CEIL - 2.69, 0.015), at + (Vector3(s * w * 0.4, 0.235, 0) if along_z else Vector3(0, 0.235, s * w * 0.4)), _m.chrome, "steel", 0.0, false)
		_label(txt, at + (Vector3(0, 0, s * 0.03) if along_z else Vector3(s * 0.03, 0, 0)), 20, Color(1.0, 0.96, 0.88), (0.0 if s > 0.0 else PI) if along_z else s * PI / 2.0)


func _store_front_signs() -> void:
	floor_y = 0.0
	var cx := entry.x
	var top := floors * SH
	var face := Z1 + EXT_T / 2.0
	var W := X1 - X0
	match style:
		"grand":
			# Bands of moulding at the first floor and the roof, a deep cornice, flat piers
			# between the windows, awnings over the show windows, a bronze canopy on chains
			# over the doors, the name in bronze and down a blade sign on the corner.
			for b in [[SH - 0.05, 0.35, 0.22], [top - 0.1, 0.3, 0.2], [top + ROOF_T + PARAPET - 0.1, 0.45, 0.55]]:
				box(Vector3(W + 0.6, b[1], b[2]), Vector3(0, b[0], face + b[2] / 2.0), _m.trim, "concrete", 0.0, false)
				for s in [-1.0, 1.0]:
					box(Vector3(b[2], b[1], Z1 - Z0 + 0.3), Vector3(s * (W / 2.0 + EXT_T / 2.0 + b[2] / 2.0), b[0], (Z0 + Z1) / 2.0), _m.trim, "concrete", 0.0, false)
			box(Vector3(MAIN_W + 2.6, 0.22, 3.2), Vector3(cx, 3.0, face + 1.6), _m.bronze, "sheet_metal")
			box(Vector3(MAIN_W + 2.2, 0.03, 2.8), Vector3(cx, 2.88, face + 1.6), _m.can_glow, "sheet_metal", 0.0, false)
			for s in [-1.0, 1.0]:
				var rod := box(Vector3(0.04, 0.04, 3.5), Vector3(cx + s * (MAIN_W / 2.0 + 0.9), 3.95, face + 1.4), _m.bronze, "steel", 0.0, false)
				rod.rotation.x = 0.55
			_label(store_name, Vector3(cx, top + ROOF_T + 0.45, face + 0.06), 120, Color(0.3, 0.2, 0.1))
			_awnings(face)
			var bx := X1 - 0.6 if _rng.randf() < 0.5 else X0 + 0.6
			var bh := minf(top - SH - 0.3, 7.5)
			box(Vector3(0.35, bh, 1.5), Vector3(bx, SH + 0.5 + bh / 2.0, face + 1.05), _m.bronze, "sheet_metal", 0.0, false)
			for s in [-1.0, 1.0]:
				var letters := "\n".join(store_name.replace(" ", "").replace("'", "").replace("&", "").split(""))
				_label(letters, Vector3(bx + s * 0.19, SH + 0.5 + bh / 2.0, face + 1.05), int(clampf(bh * 100.0 / maxf(5.0, store_name.length() * 1.35), 30.0, 90.0)), Color(1.0, 0.85, 0.55), s * PI / 2.0)
		"midcentury":
			# Thin fins up the front, a flat canopy the whole length on steel posts, the name
			# big and low on one side.
			var x := X0 + 1.0
			while x < X1 - 0.5:
				box(Vector3(0.12, top - SH + 0.9, 0.4), Vector3(x, SH + (top - SH + 0.9) / 2.0 + 0.2, face + 0.2), _m.trim, "concrete", 0.0, false)
				x += 2.0
			box(Vector3(W + 1.0, 0.18, 3.0), Vector3(0, 3.15, face + 1.5), _m.trim, "concrete")
			x = X0 + 2.0
			while x < X1:
				if absf(x - cx) > MAIN_W / 2.0 + 0.6:
					cylinder(0.05, 3.06, Vector3(x, 1.53, face + 2.7), _m.chrome, "steel")
				x += 5.5
			box(Vector3(13.0, 2.0, 0.5), Vector3(cx, top + 0.15, face + 0.3), _m.sign_panel, "sheet_metal", 0.0, false)
			_label(_title(store_name), Vector3(cx, top + 0.15, face + 0.58), 170, Color(1, 1, 1))
		_:
			# A stone frame round the glass, a steel canopy, lit letters.
			for s in [-1.0, 1.0]:
				box(Vector3(0.9, top + 1.4, 0.7), Vector3(cx + s * 7.2, (top + 1.4) / 2.0, face + 0.35), _m.trim, "concrete")
			box(Vector3(15.3, 1.5, 0.7), Vector3(cx, top + 1.1, face + 0.35), _m.trim, "concrete", 0.0, false)
			box(Vector3(MAIN_W + 4.0, 0.25, 2.8), Vector3(cx, 3.1, face + 1.4), _m.canopy, "sheet_metal")
			box(Vector3(MAIN_W + 3.6, 0.03, 2.4), Vector3(cx, 2.97, face + 1.4), _m.can_glow, "sheet_metal", 0.0, false)
			_label(store_name, Vector3(cx, top + 1.1, face + 0.74), 130, Color(0.98, 0.98, 0.98), 0.0, Color(0.1, 0.1, 0.1, 0.6))
			box(Vector3(W, 0.4, 0.3), Vector3(0, top + ROOF_T + PARAPET, face + 0.1), _m.trim, "concrete", 0.0, false)
	if side_doors != 0:
		var xf := (X0 - EXT_T / 2.0) if side_doors < 0 else (X1 + EXT_T / 2.0)
		box(Vector3(2.0, 0.18, 3.6), Vector3(xf + side_doors * 1.0, 2.95, 0.0), _m.bronze if style == "grand" else _m.canopy, "sheet_metal", 0.0, false)


## A sloped awning over every show window.
func _awnings(face: float) -> void:
	for p: Dictionary in _pieces:
		if p.band != 0 or p.side != "zmax" or p.room.kind != "dept":
			continue
		for o: Dictionary in p.ops:
			if o.kind == "window":
				var a := box(Vector3(o.w + 0.5, 0.04, 1.25), Vector3(o.c, 2.98, face + 0.55), _m.awning, "upholstery", 0.0, false)
				a.rotation.x = 0.45
				box(Vector3(o.w + 0.5, 0.22, 0.03), Vector3(o.c, 2.6, face + 1.11), _m.awning, "upholstery", 0.0, false)


# ================================================================== the site

func _ground() -> void:
	floor_y = 0.0
	var site := _bounds.merge(Rect2(_bounds.position.x, _bounds.end.y, _bounds.size.x, 48.0)).grow(30.0)
	box(Vector3(site.size.x, 2.0, site.size.y), Vector3(site.get_center().x, -1.0, site.get_center().y), _m.pavement if style == "grand" else _m.lawn, "concrete")


## The sidewalk, then the lot. Downtown there's the street first, cars parked along both
## kerbs, lamps, and the buildings next door.
func _lot() -> void:
	floor_y = 0.0
	var bx0 := _bounds.position.x
	var bx1 := _bounds.end.x
	var wide := bx1 - bx0
	var kerb := flat("curb", Color(0.62, 0.62, 0.6))
	var white := flat("stripe", Color(0.92, 0.92, 0.88))
	var pole := flat("pole", Color(0.35, 0.36, 0.37), 0.5, 0.5)
	box(Vector3(wide + 4.0, 0.02, front_line - Z1), Vector3((bx0 + bx1) / 2.0, 0.012, (Z1 + front_line) / 2.0), _m.concrete, "concrete", 0.0, false)
	# The service drive down the back to the dock.
	box(Vector3(wide + 4.0, 0.02, 7.0), Vector3((bx0 + bx1) / 2.0, 0.008, Z0 - 3.6), _m.asphalt, "concrete", 0.0, false)
	lot_z = front_line
	if style == "grand":
		var sw := 11.0
		box(Vector3(wide + 50.0, 0.02, sw), Vector3((bx0 + bx1) / 2.0, 0.006, front_line + sw / 2.0), _m.asphalt, "concrete", 0.0, false)
		for s in [0.0, 1.0]:
			box(Vector3(wide + 50.0, 0.12, 0.2), Vector3((bx0 + bx1) / 2.0, 0.06, front_line + sw * s), kerb, "concrete", 0.0, false)
		var yellow := flat("lane", Color(0.85, 0.68, 0.15))
		var x := bx0 - 20.0
		while x < bx1 + 20.0:
			box(Vector3(2.4, 0.005, 0.12), Vector3(x, 0.02, front_line + sw / 2.0), yellow, "concrete", 0.0, false)
			x += 5.5
		for s in [0.0, 1.0]:
			x = bx0 + 4.0
			while x < bx1 - 3.0:
				if _rng.randf() < 0.45 and absf(x - entry.x) > 5.0:
					_car(Vector3(x, 0.0, front_line + (1.3 if s == 0.0 else sw - 1.3)), 90.0 if s == 0.0 else 270.0)
				x += 6.2
		x = bx0 + 3.0
		while x < bx1:
			if absf(x - entry.x) > 4.5:
				cylinder(0.07, 4.2, Vector3(x, 2.1, front_line - 0.6), _m.bronze, "steel")
				box(Vector3(0.34, 0.45, 0.34), Vector3(x, 4.35, front_line - 0.6), _m.can_glow, "glass", 0.0, false)
			x += 9.0
		box(Vector3(wide + 4.0, 0.02, 2.5), Vector3((bx0 + bx1) / 2.0, 0.012, front_line + sw + 1.25), _m.concrete, "concrete", 0.0, false)
		_neighbours()
		lot_z = front_line + sw + 2.5
	var depth := 17.0 if style == "grand" else 30.0
	lot_rect = Rect2(bx0 - 2.0, lot_z, wide + 4.0, depth)
	box(Vector3(lot_rect.size.x, 0.02, depth), Vector3(lot_rect.get_center().x, 0.0, lot_rect.get_center().y), _m.asphalt, "concrete", 0.0, false)
	box(Vector3(lot_rect.size.x, 0.12, 0.2), Vector3(lot_rect.get_center().x, 0.06, lot_z), kerb, "concrete", 0.0, false)
	var rows: Array = [[0.6, 1.0], [11.5, -1.0]] if style == "grand" else [[6.5, 1.0], [11.9, -1.0], [18.8, 1.0], [24.2, -1.0]]
	var pw := 2.75
	var n := int((lot_rect.size.x - 6.0) / pw)
	var x0 := lot_rect.get_center().x - n * pw / 2.0
	for row: Array in rows:
		var z0: float = lot_z + row[0]
		for i in n + 1:
			box(Vector3(0.1, 0.005, 5.2), Vector3(x0 + i * pw, 0.013, z0 + 2.6), white, "concrete", 0.0, false)
		for i in n:
			var cx := x0 + (i + 0.5) * pw
			if _rng.randf() < 0.38 and absf(cx - entry.x) > 2.9:
				_car(Vector3(cx + _rng.randf_range(-0.15, 0.15), 0.0, z0 + 2.6), (0.0 if row[1] > 0.0 else 180.0) + _rng.randf_range(-3.0, 3.0))
	if style != "grand":
		var x := x0 + 6.0
		while x < x0 + n * pw - 4.0:
			cylinder(0.12, 8.0, Vector3(x, 4.0, lot_z + 11.8), pole, "steel")
			box(Vector3(0.9, 0.2, 0.5), Vector3(x, 8.0, lot_z + 11.8), pole, "steel", 0.0, false)
			x += 19.0


func _car(at: Vector3, yaw: float) -> void:
	var car := Node3D.new()
	car.position = at
	car.rotation_degrees.y = yaw
	add_child(car)
	_f.car(car, 0.0, 0.0)


## Downtown: a brick building each side of the store, an alley between, dark windows.
func _neighbours() -> void:
	for s in [-1.0, 1.0]:
		var w := 16.0
		var h := _rng.randf_range(2.2, 4.4) * SH
		var c := (X1 + 4.5 + w / 2.0) if s > 0.0 else (X0 - 4.5 - w / 2.0)
		var d := 18.0
		var m: Material = _m.next_door[0 if s < 0.0 else 1]
		box(Vector3(w, h, d), Vector3(c, h / 2.0, Z1 - d / 2.0), m, "brick")
		box(Vector3(w + 0.3, 0.4, 0.4), Vector3(c, h - 0.1, Z1 + 0.1), _m.trim, "concrete", 0.0, false)
		box(Vector3(w - 1.6, 2.4, 0.06), Vector3(c, 1.5, Z1 + 0.02), _m.dark_glass, "glass", 0.0, false)
		box(Vector3(w - 1.0, 0.7, 0.12), Vector3(c, 3.1, Z1 + 0.05), _m.awning, "sheet_metal", 0.0, false)
		for fl in range(1, int(h / SH)):
			for i in 5:
				box(Vector3(1.3, 1.9, 0.06), Vector3(c - w / 2.0 + w * (i + 0.5) / 5.0, fl * SH + 1.8, Z1 + 0.02), _m.dark_glass, "glass", 0.0, false)


func spawn_candidates() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var x := lot_rect.position.x + 1.5
	while x < lot_rect.end.x - 1.0:
		for dz in ([8.6, 16.0] if style == "grand" else [4.0, 17.8, 29.2]):
			out.append(Vector3(x, 0.0, lot_z + dz))
		x += 2.0
	return out


# ================================================================== materials

func _materials() -> void:
	super()
	var t := textures
	var look := RandomNumberGenerator.new()
	look.seed = layout_seed * 131 + 29
	_m.cosmetic_floor = t.pick_named("floors/marble", ["checker", "crema", "carrara", "diamond"], [_m.mall_floor], look)
	_m.mall_floor = t.pick_named("floors/marble", ["travertine", "crema", "granite", "carrara"], [_m.mall_floor], look) if style != "midcentury" else t.pick("floors/terrazzo", [_m.mall_floor], look)
	_m.bronze = flat("dept_bronze", Color(0.24, 0.18, 0.11), 0.4, 0.6)
	_m.pavement = flat("dept_pavement", Color(0.5, 0.5, 0.48), 0.95)
	_m.dark_glass = flat("dept_dark_glass", Color(0.07, 0.09, 0.11), 0.1, 0.4)
	_m.next_door = [t.pick_named("exterior/brick", ["dark_red", "old_red", "brown"], [_m.brick], look), t.pick_named("exterior/brick", ["buff", "tan", "blend"], [_m.brick], look)]
	_m.sign_panel = flat("dept_sign_%d" % (layout_seed % 3), [Color(0.1, 0.35, 0.4), Color(0.6, 0.16, 0.14), Color(0.13, 0.17, 0.35)][layout_seed % 3], 0.5)
	_m.back_ext = t.pick_named("exterior/brick", ["buff", "tan", "cream", "brown"], [_m.brick], look)
	match style:
		"grand":
			_m.ext_main = t.pick_named("exterior/stone", ["limestone_ashlar", "limestone_grey_ashlar", "marble_ashlar"], [_m.ext_main], look)
			_m.base_ext = t.pick_named("exterior/stone", ["granite_ashlar", "limestone_rusticated"], [_m.ext_main], look)
			_m.trim = flat("dept_trim_stone", Color(0.78, 0.74, 0.65), 0.85)
		"midcentury":
			_m.ext_main = t.pick_named("exterior/stucco", ["white", "cream", "buff"], [_m.ext_main], look) if look.randf() < 0.6 else t.pick_named("exterior/brick", ["painted_white", "roman_buff", "cream"], [_m.ext_main], look)
			_m.base_ext = t.pick_named("exterior/brick", ["roman", "ironspot", "buff"], [_m.ext_main], look)
			_m.trim = flat("dept_trim_white", Color(0.93, 0.93, 0.9), 0.7)
		_:
			_m.ext_main = t.pick_named("exterior/stone", ["sandstone_ashlar", "limestone_ashlar"], [_m.ext_main], look)
			_m.base_ext = _m.ext_main
			_m.trim = flat("dept_trim_dark", Color(0.3, 0.29, 0.28), 0.6)


# ================================================================== furniture

func _furnish_room(r: Dictionary) -> void:
	match r.kind:
		"dept": _dept(r)
		"aisle": _aisle(r)
		"well": _well(r)
		"fitting": _fitting(r)
		"stock": _stock(r)
		"receiving": _receiving(r)
		"security": _security(r)
		"break_room": _break_room(r)
		"restroom": _restroom(r)
		"office": _office(r)


func _rot_of(side: String) -> float:
	return ROT.get(side, 0.0)


func _dept(r: Dictionary) -> void:
	var def: Dictionary = DEPTS[r.dept]
	# The show windows first.
	if r.floor == 0:
		for o: Dictionary in r.openings:
			if o.kind == "window" and o.side == "zmax":
				_place(r, "window_display", o.w + 0.3, 1.15, {at = _against(r, "zmax", o.c - o.w / 2.0 - 0.15, o.c + o.w / 2.0 + 0.15, 1.15), rot = 180.0, tries = 1, args = [xmas]})
	if r.dept == "cafe":
		var side := ""
		for s: String in ["zmin", "zmax", "xmin", "xmax"]:
			if r.openings.filter(func(o): return o.side == s).is_empty():
				side = s
		if side != "":
			_place(r, "food_counter", 4.2, 3.0, {sides = [side], tries = 8})
	# What the department's known for, by the aisle.
	if r.dept == "toys" and xmas:
		_place(r, "santa_land", 2.8, 2.2, {center = true, rot = 0.0})
	# A till (two in a big one) out on the floor, mannequins at the front of the clothes.
	var area: float = (r.x1 - r.x0) * (r.z1 - r.z0)
	if r.dept not in ["cosmetics", "fragrance", "jewelry"]:      # (their counters have their own)
		for i in (2 if area > 190.0 else 1):
			_place(r, "cash_wrap", 2.4, 0.8, {center = true, rot = 0.0})
	if r.dept in WORN:
		_place(r, "mannequin_group", 2.2, 1.0, {center = true, rot = 0.0})
	# Along the walls.
	for side: String in ["xmin", "xmax", "zmin", "zmax"]:
		for run: Vector2 in _runs(r, side, 0.35, false, 0.15):
			var t := run.x
			while true:
				var it: Array = def.wall[_rng.randi() % def.wall.size()]
				if t + it[1] > run.y:
					break
				_place(r, it[0], it[1], it[2], {at = _against(r, side, t, t + it[1], it[2]), rot = _rot_of(side), side = side, tall = true, tries = 1, args = _args_for(it[0])})
				t += it[1] + (0.06 if _rng.randf() < 0.85 else 0.9)
	_racks(r, def)
	_fill(r, def)


## Then anything the rows left bare: pieces wherever one fits with a way round it.
func _fill(r: Dictionary, def: Dictionary) -> void:
	var inner := _inner(r)
	var gap := 0.95
	for t in 90:
		var it: Array = def.fix[_rng.randi() % def.fix.size()]
		var turned := _rng.randf() < 0.3
		var size := Vector2(it[2], it[1]) if turned else Vector2(it[1], it[2])
		if inner.size.x < size.x + 1.4 or inner.size.y < size.y + 1.4:
			continue
		var at := inner.position + Vector2(_rng.randf_range(0.7, inner.size.x - size.x - 0.7), _rng.randf_range(0.7, inner.size.y - size.y - 0.7))
		var rc := Rect2(at, size)
		if _overlaps(rc.grow(gap), r.items):
			continue
		_place(r, it[0], it[1], it[2], {at = rc, rot = (90.0 if turned else 0.0) + (180.0 if _rng.randf() < 0.5 else 0.0), tries = 1, args = _args_for(it[0])})


func _args_for(fn: String) -> Array:
	return [_rng.randi() % 3] if fn == "appliance_row" else []


## The floor: fixtures in rows, each a little off the line, one in twelve left out.
func _racks(r: Dictionary, def: Dictionary) -> void:
	var inner := _inner(r).grow(-1.35)
	if inner.size.x < 0.6 or inner.size.y < 0.6:
		inner = _inner(r).grow(-0.9)
	var turned := _rng.randf() < 0.4
	var px: float = def.pitch[1] if turned else def.pitch[0]
	var pz: float = def.pitch[0] if turned else def.pitch[1]
	var nx := maxi(1, int(inner.size.x / px) + 1)
	var nz := maxi(1, int(inner.size.y / pz) + 1)
	var bag: Array = []
	for it: Array in def.fix:
		for i in int(it[3]):
			bag.append(it)
	for j in nz:
		for i in nx:
			if _rng.randf() < 0.08:
				continue
			var it: Array = bag[_rng.randi() % bag.size()]
			var w: float = it[2] if turned else it[1]
			var d: float = it[1] if turned else it[2]
			var c := Vector2(inner.get_center().x + (i - (nx - 1) / 2.0) * px + _rng.randf_range(-0.12, 0.12),
				inner.get_center().y + (j - (nz - 1) / 2.0) * pz + _rng.randf_range(-0.12, 0.12))
			_place(r, it[0], it[1], it[2], {at = Rect2(c - Vector2(w, d) / 2.0, Vector2(w, d)), rot = (90.0 if turned else 0.0) + (180.0 if _rng.randf() < 0.5 else 0.0), tries = 1, args = _args_for(it[0])})


func _aisle(r: Dictionary) -> void:
	if r.get("lift", false):
		var c: float = (r.x0 + r.x1) / 2.0
		for s: float in [-0.85, 0.85]:
			# (Straight on the wall: _hang_on would keep them off the department's edge.)
			var n := Node3D.new()
			n.position = Vector3(c + s, r.floor * SH, r.z0 + INT_T / 2.0 + 0.005)
			add_child(n)
			(_f as DeptFurniture).elevator_doors(n, 1.1)
			lift_doors += 1
	elif r.name.begins_with("Back"):
		_place(r, "directory", 1.2, 0.3, {at = Rect2((r.x0 + r.x1) / 2.0 - 0.6, (r.z0 + r.z1) / 2.0 - 0.15, 1.2, 0.3), rot = 180.0, tries = 1})
	if r.get("main", false):
		_hang_on(r, "zmax", "exit_sign", 0.4, entry.x, [], true)
	if r.has("side"):
		_hang_on(r, "xmin" if r.side < 0 else "xmax", "exit_sign", 0.4, 0.0, [], true)


## The foot of the escalators; the light court: a tree at Christmas, else a fountain or
## planters round a display.
func _well(r: Dictionary) -> void:
	if not r.court:
		for e: Dictionary in escalators:
			if e.floor == 0:
				r.items.append(Rect2(e.x0 - 0.1, e.z - ESC_W / 2.0 - 0.1, e.x1 - e.x0 + 0.1, ESC_W + 0.2))
		_grid_setup(r)
		return
	var c := Vector2((r.x0 + r.x1) / 2.0, (r.z0 + r.z1) / 2.0)
	if xmas:
		_place(r, "christmas_tree", 3.2, floors * SH - 1.2, {at = Rect2(c - Vector2(2.1, 2.1), Vector2(4.2, 4.2)), rot = 0.0, tries = 1})
	elif _rng.randf() < 0.45:
		_place(r, "fountain", 3.4, 3.4, {at = Rect2(c - Vector2(1.7, 1.7), Vector2(3.4, 3.4)), rot = 0.0, tries = 1})
	else:
		_place(r, "mannequin_group", 3.0, 1.6, {at = Rect2(c - Vector2(1.5, 0.8), Vector2(3.0, 1.6)), rot = 0.0, tries = 1})
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_place(r, "planter", 1.0, 1.0, {at = Rect2(c.x + sx * ((r.x1 - r.x0) / 2.0 - 1.3) - 0.5, c.y + sz * ((r.z1 - r.z0) / 2.0 - 1.3) - 0.5, 1.0, 1.0), rot = 0.0, tries = 1})


## Stalls down both sides of a little corridor you can walk into, a mirror at the end.
func _fitting(r: Dictionary) -> void:
	var sw := 1.2
	var sd := 1.35
	for side: String in ["xmin", "xmax"]:
		var n := int((r.z1 - r.z0 - 0.3) / (sw + 0.02))
		for i in n:
			var z: float = r.z0 + 0.15 + i * (sw + 0.02)
			_place(r, "fit_stall", sw, sd, {at = _against(r, side, z, z + sw, sd), rot = _rot_of(side), side = side, tries = 1})
	_place(r, "shoe_seats", 1.3, 0.6, {sides = ["zmin"]})
	_place(r, "rolling_rack", 1.4, 0.55, {center = true, rot = 90.0})


func _stock(r: Dictionary) -> void:
	# Racking down both walls, more across the middle if it's wide enough, cartons about.
	for side: String in ["zmin", "xmin", "xmax"]:
		for run: Vector2 in _runs(r, side, 0.5, true, 0.1):
			var t := run.x
			while t + 2.4 <= run.y:
				_place(r, "stock_rack", 2.4, 0.7, {at = _against(r, side, t, t + 2.4, 0.7), rot = _rot_of(side), side = side, tall = true, tries = 1})
				t += 2.45
	if r.x1 - r.x0 > 6.0:
		_grid_of(r, "xmin", "stock_rack", 2.4, 0.7, 2.5, 2.3, 2.3, 2.0, 1.3)
	for i in 2:
		_place(r, "rolling_rack", 1.5, 0.55)
	for i in 3:
		_place(r, "boxes", 0.6, 0.5)
	_place(r, "pallet_stack", 1.2, 1.0, {center = true})
	_hang(r, "fire_extinguisher", 0.35)


func _receiving(r: Dictionary) -> void:
	# Clear floor behind the dock door, pallets either side.
	if dock != Vector3.ZERO:
		r.openings.append({side = "zmin", c = dock.x, w = 2.6, kind = "shut"})
	for i in 4:
		_place(r, "pallet_stack", 1.2, 1.0, {sides = ["zmin", "xmin", "xmax"]})
	_place(r, "pallet_stack", 1.2, 1.0, {center = true})
	_place(r, "stock_rack", 2.4, 0.7, {sides = ["xmin", "xmax"], tall = true})
	_place(r, "rolling_rack", 1.5, 0.55)
	_place(r, "rolling_rack", 1.5, 0.55)
	_place(r, "desk", 1.2, 0.6, {sides = ["zmax", "xmin", "xmax"]})
	_hang(r, "fire_extinguisher", 0.35)


func _security(r: Dictionary) -> void:
	_place(r, "cctv_desk", 2.2, 0.75, {sides = ["zmin", "xmin", "xmax"], tall = true})
	_place(r, "filing_cabinet", 0.45, 0.6)
	_place(r, "lockers", 1.5, 0.4, {tall = true})
	_place(r, "waiting_chairs", 1.1, 0.55)
	_hang(r, "bulletin_board", 1.2)


func _break_room(r: Dictionary) -> void:
	_place(r, "round_table", 1.2, 1.2, {center = true})
	_place(r, "vending_machine", 0.95, 0.8, {tall = true})
	_place(r, "lockers", 2.4, 0.4, {tall = true})
	_place(r, "counter", 1.8, 0.62, {tall = true, args = [true, true]})
	_place(r, "fridge", 0.8, 0.72, {tall = true})
	_hang(r, "bulletin_board", 1.2)


# ================================================================== occupants

func _how_many(rng: RandomNumberGenerator) -> int:
	return clampi(5 + floors * 3 + roundi(depts.size() * 0.08) + rng.randi_range(-2, 2), 9, 20)


func _first_kinds() -> Array:
	return ["security", "receiving"]
