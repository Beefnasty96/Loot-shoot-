class_name TheaterMap
extends SchoolMap
## A generated movie theater, different every load: 2-16 screens off a long
## corridor, the lobby in the middle of the front with the box office, the
## concession stand, the Pic'n'Mix and the arcade, and the projection booth
## upstairs over the corridor. Four kinds of building: a big multiplex (colour
## blocked panels, a glass lobby front and a sign tower), a brick multiplex with
## a domed rotunda at the doors, a downtown theater (brick, a lit marquee and a
## neon blade sign) or a strip-mall cinema (a low stucco box with red letters).
## A parking lot out front where you start. 6-16 occupants.
##
## Plan (x along the building, +z toward the parking lot), the school's
## double-loaded corridor:
##   front row  z in [CW/2, Z1]     the lobby (two storeys) with a service bay
##                                  beside it (restrooms off the corridor, a
##                                  party room or the manager's office behind),
##                                  auditoriums either side
##   corridor   z in [-CW/2, CW/2]  ground floor: the auditorium doors.
##                                  upstairs: the projection booth, a port into
##                                  every auditorium
##   back row   z in [Z0, -CW/2]    auditoriums, a staff bay at the end (or both
##                                  ends): the stair up to the booth, a break
##                                  room, stock rooms
## Auditoriums are two storeys tall, the screen on the outside wall, the seats
## rising toward the corridor: stadium seating (2-3 flat rows, a crossover
## aisle, then 15-18 in risers), recliners (bigger rows and risers) or an old
## house's shallow steps. You come in from the corridor down a passage along
## one side wall to the screen end (where the exit door is), like real
## multiplexes; the aisle stairs go up from the crossover.
## Or a loop: the back row's auditoriums sit between two corridors joined at both ends (the
## booth goes round over them too), with more screens along the far side of the second one.
## Or a movie palace: one grand house, three storeys tall, with a stage, a flat floor of old
## seats and a balcony over the back of it, a stair up at each end of the mezzanine, and a
## small screen or two either side of the lobby. See _plan_back_block and _plan_palace.
## Sizes from cinema design guides (UNIC, SMPTE EG18, THX): rows 44-48 in back
## to back (recliners 70 in), seats 21 in (recliners 35 in), first row at least
## half the picture width from the screen, the screen 3-4 ft off the wall, the
## projector port on the screen's axis high in the back wall; 14-16 seats
## between aisles, up to ~9 to a wall.

const THEATER_ID := "theater"
const PASS_W := 1.5              ## Entry passage along the side wall, 5 ft.
const GUARD_T := 0.15            ## The wall between the passage and the stadium.
const RD := 7.5                  ## Restrooms' depth off the corridor.
const SD := 7.4                  ## The booth stair's room, off the corridor.
const STAFF_B := 4.4             ## Width of the staff bay's second column.
const MAX_RISE := 3.3            ## Highest row, so the projector beam clears the heads.
const PORT_Y := SH + 1.35        ## Projector port centre, above the corridor floor.
const COUNTER_D := 0.75          ## Box office counter.
const STYLES := ["multiplex", "rotunda", "marquee", "strip"]
const NAMES := {
	multiplex = ["GALAXY", "STARPORT", "STARLITE PLAZA", "SILVER SCREEN", "NOVA", "PRAIRIE"],
	rotunda = ["ROTUNDA", "CROWN", "EMPIRE", "LANDMARK", "REGENT", "CAPITOL"],
	marquee = ["RIALTO", "ROXY", "LYRIC", "BIJOU", "PALACE", "STRAND", "MAJESTIC", "GRAND"],
	strip = ["CINEMA", "MOVIES", "FLICKS", "CINE", "PICTURE SHOW"],
}
## (What's playing comes from Films: one film per auditorium; see `films`.)
var films := {}                    ## Films.lineup: {now (one per screen, in order), soon}.

var style := "multiplex"
var screens := 0
var theater_name := ""
var seating := "stadium"         ## The house's usual seats (some auditoriums differ).
var foyer: Dictionary = {}
var cinemas: Array = []          ## Auditorium rooms, in screen order.
## More screens behind the back row, off a corridor of their own: {place ("middle",
## "west", "east"), widths [], depth, offset} or {} (own dice).
var back_block := {}
var main_booth: Dictionary = {}
var grand := {}                  ## A palace's grand house: {house, rear, balcony (rooms), zb (the balcony's front)} or {}.
var _staff_back := NAN           ## How far back the staff bays run (NAN: to the back of the back row).
var seat_total := 0
var concession_at := "back"      ## back: the stand across the back of the lobby; side: along a side wall.
var stand := Rect2()             ## Where the concession stand goes.
var drum := {}                   ## Rotunda: {c (Vector2), a (apothem), h}.
var front_line := 0.0            ## Furthest the building reaches toward the lot.
var _seat_meshes := {}
var _blocks: Array = []


func build() -> void:
	storey_h = SH
	batch_band = SH
	if batch_cell == 5.0:
		batch_cell = 10.0
	nav_cell = 0.15
	_rng.seed = layout_seed
	clear_text = "THEATER CLEAR"
	if textures == null:
		textures = TexturePool.new(THEATER_ID, TexturePool.DEFAULT_ROOT, ["school", "bank"])
	style = STYLES[_rng.randi() % STYLES.size()]
	plan_type = roll_plan()
	if plan_type == "palace":
		style = "marquee"                # they're all downtown
	floors = 2
	ground_y = 0.0
	_f = TheaterFurniture.new(self, _rng)
	(_f as BankFurniture).classic = style == "marquee"
	_environment()
	_materials()
	_f.set("flag_mat", _m.flag)
	await _step(0.02, "Planning the theater")
	_plan()
	_resolve_connections()
	_make_pieces()
	_exterior_openings()
	_plan_roof_access()
	await _step(0.06, "Building walls")
	await _build_walls()
	await _step(0.32, "Floors, ceilings and lights")
	_build_finishes()
	await _step(0.4, "Auditoriums and seats")
	_build_stairs()
	_build_specials()
	_build_roof_access()
	await _step(0.46, "Grounds and parking lot")
	_ground()
	_lot()
	await _step(0.5, "Furnishing rooms")
	await _furnish_all()
	floor_y = 0.0
	var top := floors * SH + 8.0
	var site := _bounds.merge(lot_rect)
	nav_aabb = AABB(Vector3(site.position.x - 6.0, -1.0, site.position.y - 6.0), Vector3(site.size.x + 12.0, top + 1.0, site.size.y + 8.0))
	player_start = Vector3(entry.x, 0.05, lot_rect.end.y - 3.0)
	player_yaw = 0.0
	look_target = entry + Vector3(0, 1.5, 0)
	summary = "%s, %d screens, %d seats%s" % [style, screens, seat_total, (", a back block (%s)" % shape) if not back_block.is_empty() and plan_type == "block" else ""]
	if plan_type != "block":
		summary += {loop = ", two corridors in a loop", palace = ", a movie palace with a balcony"}[plan_type]
	label3d("THEATER  #%d\n%s" % [layout_seed, summary], Vector3(entry.x, 3.6, front_line + 1.5), 40)


# ================================================================== plan

func _aud_width() -> float:
	match style:
		"strip": return _rng.randf_range(9.5, 12.5)
		"marquee": return _rng.randf_range(11.0, 16.0)
	# Multiplexes: mostly mid-size houses, a big one now and then.
	return _rng.randf_range(16.0, 20.0) if _rng.randf() < 0.2 else _rng.randf_range(11.5, 15.5)


const THEATER_PLANS := {block = 54, loop = 24, palace = 22}


func roll_plan() -> String:
	return _roll_plan(THEATER_PLANS, "theater plan")


func _plan() -> void:
	has = {gym = false, auditorium = false, cafeteria = false, pool = false, lockers = false}
	atrium = false
	_mirror = false
	if plan_type == "palace":
		_plan_palace()
		return
	var fw: float
	match style:
		"strip":
			screens = _rng.randi_range(4, 9)
			fw = _rng.randf_range(10.0, 13.0)
			Z1 = CW / 2.0 + _rng.randf_range(14.0, 16.5)
			Z0 = -CW / 2.0 - _rng.randf_range(14.0, 17.0)
			seating = "sloped" if _rng.randf() < 0.5 else ("stadium" if _rng.randf() < 0.7 else "recliner")
		"marquee":
			screens = _rng.randi_range(2, 6)
			fw = _rng.randf_range(11.0, 14.0)
			Z1 = CW / 2.0 + _rng.randf_range(16.0, 19.0)
			Z0 = -CW / 2.0 - _rng.randf_range(16.0, 21.0)
			seating = "sloped" if _rng.randf() < 0.65 else "recliner"
		_:
			screens = _rng.randi_range(8, 16) if style == "multiplex" else _rng.randi_range(8, 14)
			fw = _rng.randf_range(16.0, 24.0) if style == "multiplex" else _rng.randf_range(14.0, 20.0)
			Z1 = CW / 2.0 + _rng.randf_range(17.0, 21.0)
			Z0 = -CW / 2.0 - _rng.randf_range(18.0, 23.0)
			seating = "stadium" if _rng.randf() < 0.55 else "recliner"
	if plan_type == "loop":
		# Fewer along the two main rows: the far side of the loop has plenty more.
		screens = _rng.randi_range(5, 7) if style in ["strip", "marquee"] else _rng.randi_range(7, 9)
	var widths: Array = []
	for i in screens:
		widths.append(_aud_width())
	widths.sort_custom(func(a, b): return a > b)
	# The fixed pieces: the lobby and its service bays out front, the staff bays behind.
	var bays := 1 if screens < 10 else 2
	var bay_w: Array = []
	for i in bays:
		bay_w.append(_rng.randf_range(6.6, 8.4))
	var staff := 1 if screens < 10 else 2
	var front_len: float = fw
	for w: float in bay_w:
		front_len += w
	var back_len: float = staff * (STAIR_W + STAFF_B)
	# A back block of more screens behind the back row (own dice): the corridor through
	# to it takes a slot in the back row.
	_plan_back_block()
	if not back_block.is_empty():
		back_len += CW * (2.0 if back_block.place == "loop" else 1.0)
	var fa: Array = []
	var ba: Array = []
	for w: float in widths:
		if back_len <= front_len:
			ba.append(w)
			back_len += w
		else:
			fa.append(w)
			front_len += w
	var L := maxf(front_len, back_len)
	# Stretch the short row's auditoriums to fill (5 m each at most; past that, storerooms).
	var fill_f := _stretch(fa, L - front_len)
	var fill_b := _stretch(ba, L - back_len)
	# Front row: auditoriums either side of the lobby.
	var left: Array = []
	var right: Array = []
	for i in fa.size():
		(left if i % 2 == 0 else right).append(fa[i])
	var front: Array = []
	for f: float in fill_f:
		front.append({kind = "fill", w = f})
	for w: float in left:
		front.append({kind = "cinema", w = w})
	if bays == 2:
		front.append({kind = "bay", w = bay_w[0], back = "party_room"})
		front.append({kind = "foyer", w = fw})
		front.append({kind = "bay", w = bay_w[1], back = "office"})
	elif _rng.randf() < 0.5:
		front.append({kind = "bay", w = bay_w[0], back = "office"})
		front.append({kind = "foyer", w = fw})
	else:
		front.append({kind = "foyer", w = fw})
		front.append({kind = "bay", w = bay_w[0], back = "office"})
	for w: float in right:
		front.append({kind = "cinema", w = w})
	# Back row: the staff bay on an end (both ends in a big theater).
	var back: Array = []
	var staff_end := -1.0 if _rng.randf() < 0.5 else 1.0
	if staff == 2 or staff_end < 0.0:
		back.append({kind = "staff", w = STAIR_W + STAFF_B, end = -1.0})
	for w: float in ba:
		back.append({kind = "cinema", w = w})
	for f: float in fill_b:
		back.append({kind = "fill", w = f})
	if staff == 2 or staff_end > 0.0:
		back.append({kind = "staff", w = STAIR_W + STAFF_B, end = 1.0})
	if not back_block.is_empty():
		# The way through to the back block: in the middle of the back row's screens
		# (a T), or one in from an end (the block then runs off toward the other end).
		var cins: Array = []
		for i in back.size():
			if back[i].kind == "cinema":
				cins.append(i)
		var at: int
		if back_block.place == "loop":
			# At both ends of the back row's screens: the corridors make a loop round them.
			at = cins[0] if not cins.is_empty() else 0
			back.insert(cins[cins.size() - 1] + 1 if not cins.is_empty() else back.size(), {kind = "link", w = CW})
		elif cins.is_empty():
			at = back.size() / 2
		elif back_block.place == "middle":
			at = cins[cins.size() / 2]
		else:
			at = cins[0] + 1 if back_block.place == "west" else cins[cins.size() - 1]
		back.insert(clampi(at, 0, back.size()), {kind = "link", w = CW})
	X0 = -L / 2.0
	X1 = L / 2.0
	for row: Array in [front, back]:
		var x := X0
		for it: Dictionary in row:
			it.x0 = x
			it.x1 = x + it.w
			x += it.w
		row.back().x1 = X1
	# Rooms.
	var corr := _room_of("Corridor", "corridor", 0, X0, X1, -CW / 2.0, CW / 2.0)
	var booth := _room_of("Projection booth", "corridor", 1, X0, X1, -CW / 2.0, CW / 2.0)
	booth.booth = true
	main_booth = booth
	var num := 0
	var house: Array = []
	for it: Dictionary in front:
		match it.kind:
			"cinema":
				num += 1
				house.append(_cinema(num, it.x0, it.x1, CW / 2.0, Z1))
			"foyer":
				foyer = _room_of("Lobby", "foyer", 0, it.x0, it.x1, CW / 2.0, Z1, 2)
			"bay":
				it.rooms = _service_bay(it, corr)
			"fill":
				var st := _room_of("Storage", "storage", 0, it.x0, it.x1, CW / 2.0, Z1)
				_connect(st, corr, "door", 0.95, _door("steel"))
	var back_cin: Array = []
	var links: Array = []
	for it: Dictionary in back:
		match it.kind:
			"link":
				links.append(it)
			"cinema":
				back_cin.append(it)
			"staff":
				_staff_bay(it, corr, booth)
			"fill":
				var st := _room_of("Storage", "storage", 0, it.x0, it.x1, Z0, -CW / 2.0)
				_connect(st, corr, "door", 0.95, _door("steel"))
	# Back row screens numbered on round the loop (east to west).
	back_cin.reverse()
	for it: Dictionary in back_cin:
		num += 1
		house.append(_cinema(num, it.x0, it.x1, Z0, -CW / 2.0))
	if not links.is_empty():
		num = _build_back_block(links, corr, booth, house, num)
	cinemas = house
	_finish_theater(front, corr)


## The bays' doors, the lobby, the name, the footprint.
func _finish_theater(front: Array, corr: Dictionary) -> void:
	# Bay rooms open off the lobby.
	for it: Dictionary in front:
		if it.kind == "bay":
			var br: Dictionary = it.rooms.back
			_connect(br, foyer, "door", 0.95, _door("wood"), (br.z0 + br.z1) / 2.0)
	_plan_foyer(corr)
	_count_rooms()
	theater_name = NAMES[style][_rng.randi() % NAMES[style].size()]
	_measure()
	front_line = Z1 + 3.4
	if style == "rotunda":
		var a := clampf(foyer_w() * 0.32, 4.2, 6.0)
		drum = {c = Vector2((foyer.x0 + foyer.x1) / 2.0, Z1 + a), a = a, h = 2.0 * SH + 2.2}
		front_line = Z1 + 2.0 * a + 2.4


func foyer_w() -> float:
	return foyer.x1 - foyer.x0


## Widen each auditorium by an equal share of `slack` (5 m at most); what's
## left over comes back as storerooms (widths, each 9 m at most).
func _stretch(row: Array, slack: float) -> Array:
	var fill: Array = []
	if slack <= 0.01:
		return fill
	var n := row.size()
	var share := slack / n if n > 0 else INF
	if share > 5.0:
		var extra := slack - 5.0 * n
		while extra > 0.01:
			var w := minf(extra, 9.0)
			if w < 3.0 and not fill.is_empty():
				fill[fill.size() - 1] += w
			else:
				fill.append(w)
			extra -= w
		share = 5.0 if n > 0 else 0.0
	for i in n:
		row[i] += share
	return fill


func _cinema(num: int, x0: float, x1: float, z0: float, z1: float, hall: Dictionary = {}) -> Dictionary:
	var r := _room_of("Auditorium %d" % num, "cinema", 0, x0, x1, z0, z1, 2)
	r.num = num
	var other := {stadium = "recliner", recliner = "stadium", sloped = "recliner"}
	r.seating = seating if _rng.randf() < 0.75 else other[seating]
	if style != "marquee" and style != "strip" and r.seating == "sloped":
		r.seating = "stadium"
	r.pass_side = "xmin" if _rng.randf() < 0.5 else "xmax"
	r.pass_x = (x0 + 0.16 + PASS_W / 2.0) if r.pass_side == "xmin" else (x1 - 0.16 - PASS_W / 2.0)
	r.wall_mat = _m.drapes[_rng.randi() % _m.drapes.size()] if _rng.randf() < 0.6 else _m.acoustic[_rng.randi() % _m.acoustic.size()]
	var corr: Dictionary = plan[0] if hall.is_empty() else hall
	r.hall = corr
	_connect(r, corr, "door", 0.95, {ballistic = "solid_door", color = Color(0.16, 0.14, 0.14), label = "auditorium door"}, r.pass_x)
	return r


# ================================================================== the movie palace

const STAGE_D := 4.6             ## The stage, 15 ft deep,
const STAGE_H := 1.0             ## 3 ft 3 in high.


## A 1920s palace: the lobby and a small screen or two along the front (the old shopfronts),
## the corridor, and behind it one grand house with a stair bay at each end. The house is three
## storeys tall: a stage under the screen, a flat floor of seats, and over the back of them a
## balcony off the mezzanine corridor upstairs, which the projection booth shares.
func _plan_palace() -> void:
	back_block = {}
	shape = "none"
	seating = "sloped"
	var W := _rng.randf_range(21.0, 27.0)
	var GD := _rng.randf_range(27.0, 33.0)
	var BD := _rng.randf_range(7.6, 9.4)
	var fw := _rng.randf_range(12.0, 15.0)
	var bw := _rng.randf_range(6.6, 8.4)
	Z1 = CW / 2.0 + _rng.randf_range(15.5, 18.5)
	Z0 = -CW / 2.0 - GD
	_staff_back = -CW / 2.0 - _rng.randf_range(12.5, 14.5)
	var L := W + 2.0 * (STAIR_W + STAFF_B)
	X0 = -L / 2.0
	X1 = L / 2.0
	# The front row: the lobby about opposite the house, its bay beside it, the small screens.
	var rest := L - fw - bw
	var small: Array = [rest / 2.0, rest / 2.0] if rest >= 19.5 else [minf(rest, 15.0)]
	var front: Array = [{kind = "bay", w = bw, back = "office"}, {kind = "foyer", w = fw}]
	if _rng.randf() < 0.5:
		front.reverse()
	front.append({kind = "cinema", w = small[0]})
	if small.size() > 1:
		front.push_front({kind = "cinema", w = small[1]})
	elif rest - small[0] > 2.4:
		front.push_front({kind = "fill", w = rest - small[0]})
	else:
		front.back().w = rest
	if _rng.randf() < 0.5:
		front.reverse()
	var x := X0
	for it: Dictionary in front:
		it.x0 = x
		it.x1 = x + it.w
		x += it.w
	front.back().x1 = X1
	var corr := _room_of("Corridor", "corridor", 0, X0, X1, -CW / 2.0, CW / 2.0)
	var booth := _room_of("Mezzanine", "corridor", 1, X0, X1, -CW / 2.0, CW / 2.0)
	booth.booth = true
	main_booth = booth
	# The grand house is number one.
	var gx0 := X0 + STAIR_W + STAFF_B
	var gx1 := X1 - STAIR_W - STAFF_B
	var zb := -CW / 2.0 - BD
	var wall: Material = _m.drapes[_rng.randi() % _m.drapes.size()]
	var g := _room_of("Auditorium 1", "cinema", 0, gx0, gx1, Z0, zb, 3)
	var rear := _room_of("Auditorium 1 (under the balcony)", "house_rear", 0, gx0, gx1, zb, -CW / 2.0)
	var bal := _room_of("Balcony", "balcony", 1, gx0, gx1, zb, -CW / 2.0, 2)
	for r: Dictionary in [g, rear, bal]:
		r.wall_mat = wall
		r.num = 1
	g.grand = true
	g.seating = "palace"
	g.hall = corr
	var cx := (gx0 + gx1) / 2.0
	g.pass_x = cx
	grand = {house = g, rear = rear, balcony = bal, zb = zb}
	_connect(g, rear, "open", W - 0.4, {head = CEIL}, cx)
	var pad := {ballistic = "solid_door", color = Color(0.42, 0.1, 0.1), label = "auditorium door", double = true}
	for s: float in [-1.0, 1.0]:
		_conns.append({a = rear, b = corr, kind = "door", w = 1.8, door = pad, at = cx + s * W * 0.2})
		_conns.append({a = bal, b = booth, kind = "door", w = 0.95, door = _door("wood"), at = cx + s * (W / 2.0 - 1.2)})
	screens = 1
	var house: Array = [g]
	for it: Dictionary in front:
		match it.kind:
			"cinema":
				screens += 1
				house.append(_cinema(screens, it.x0, it.x1, CW / 2.0, Z1))
			"foyer":
				foyer = _room_of("Lobby", "foyer", 0, it.x0, it.x1, CW / 2.0, Z1, 2)
			"bay":
				it.rooms = _service_bay(it, corr)
			"fill":
				var st := _room_of("Storage", "storage", 0, it.x0, it.x1, CW / 2.0, Z1)
				_connect(st, corr, "door", 0.95, _door("steel"))
	cinemas = house
	for e: float in [-1.0, 1.0]:
		_staff_bay({x0 = X0 if e < 0.0 else gx1, x1 = gx0 if e < 0.0 else X1, end = e}, corr, booth)
	_finish_theater(front, corr)


## Two staff bays in a small theater want their own names (see _staff_bay).
func _two_bays() -> bool:
	return screens >= 10 or not grand.is_empty()


## Nothing between the grand house and the seats under its balcony; the balcony's front is
## a solid wall at leaning height, its face carried down over the edge of the floor.
func _open_edge(a: Dictionary, b: Dictionary, band: int, s: Dictionary) -> bool:
	if grand.is_empty() or not ((a == grand.house and b in [grand.rear, grand.balcony]) or (b == grand.house and a in [grand.rear, grand.balcony])):
		return false
	if band == 1:
		var L: float = s.hi - s.lo
		var m: float = (s.lo + s.hi) / 2.0
		var gilt := flat("palace_gilt", Color(0.72, 0.56, 0.26), 0.5, 0.35)
		var plaster := flat("palace_plaster", Color(0.82, 0.74, 0.58), 0.8)
		var low := CEIL - SH                 # from the ceiling under it
		box(Vector3(L - 0.2, 0.95 - low, 0.22), Vector3(m, (0.95 + low) / 2.0, s.c), plaster, "drywall_partition")
		box(Vector3(L - 0.2, 0.08, 0.3), Vector3(m, 0.97, s.c), gilt, "wood", 0.0, false)
		box(Vector3(L - 0.2, 0.1, 0.26), Vector3(m, -0.05, s.c), gilt, "wood", 0.0, false)
		var n := int(L / 2.6)
		for i in n:
			box(Vector3(0.5, 0.34, 0.04), Vector3(s.lo + L * (i + 0.5) / n, 0.44, s.c - 0.12), gilt, "wood", 0.0, false)
	return true


## A block of old theater seats in rows facing the screen (-z), from z_lo to z_hi.
func _seat_rows(r: Dictionary, blocks: Array, z_lo: float, z_hi: float, y: float, pitch: float, xfs: Array) -> void:
	var sw := 0.54
	var n := int((z_hi - z_lo) / pitch)
	for k in n:
		var z := z_lo + k * pitch
		for bl: Vector2 in blocks:
			var c := int((bl.y - bl.x) / sw)
			if c < 1:
				continue
			var start := (bl.x + bl.y) / 2.0 - c * sw / 2.0 + sw / 2.0
			var zc := z + pitch - 0.1 - 0.36
			for i in c:
				xfs.append(Transform3D(Basis(Vector3.UP, PI), Vector3(start + i * sw, y, zc)))
			_solid_body(Vector3(c * sw, 1.0, 0.65), Vector3((bl.x + bl.y) / 2.0, y + 0.5, zc), "upholstery")
	for bl: Vector2 in blocks:
		if n > 0:
			r.items.append(Rect2(bl.x, z_lo, bl.y - bl.x, n * pitch))


func _build_grand(r: Dictionary) -> void:
	var rear: Dictionary = grand.rear
	var bal: Dictionary = grand.balcony
	var zb: float = grand.zb
	var xi0: float = r.x0 + 0.16
	var xi1: float = r.x1 - 0.16
	var W := xi1 - xi0
	var cx := (xi0 + xi1) / 2.0
	var H := 3.0 * SH
	var z0: float = r.z0 + EXT_T / 2.0
	var zsf: float = r.z0 + STAGE_D           # the stage's front edge
	var gilt := flat("palace_gilt", Color(0.72, 0.56, 0.26), 0.5, 0.35)
	var plaster := flat("palace_plaster", Color(0.82, 0.74, 0.58), 0.8)
	# The stage, with steps up at both ends.
	box(Vector3(W, STAGE_H, zsf - z0), Vector3(cx, STAGE_H / 2.0, (z0 + zsf) / 2.0), _m.stage, "wood")
	box(Vector3(W, 0.02, zsf - z0), Vector3(cx, STAGE_H + 0.01, (z0 + zsf) / 2.0), _m.stage, "wood", 0.0, false)
	box(Vector3(W, 0.12, 0.05), Vector3(cx, STAGE_H - 0.06, zsf + 0.02), gilt, "wood", 0.0, false)
	for s: float in [-1.0, 1.0]:
		var sx := cx + s * (W / 2.0 - 1.1)
		for i in 4:
			var top := STAGE_H * (4 - i) / 5.0
			box(Vector3(1.5, top, 0.3), Vector3(sx, top / 2.0, zsf + 0.15 + i * 0.3), _m.stage, "wood")
		_ramp(sx - 0.75, sx + 0.75, zsf + 1.5, 0.0, zsf, STAGE_H)
	r.items.append(Rect2(r.x0, r.z0, r.x1 - r.x0, STAGE_D + 1.5))
	# The screen, in a gilded proscenium with the curtains drawn back; room in the wings either side.
	var Ws := minf(W - 7.0, 13.4)
	var Hs := Ws / 2.0
	var y_sb := STAGE_H + 1.0
	var zs := z0 + 1.1
	var film := film_in(1)
	r.film = film
	var sm: Material = _film_screen(film) if not film.is_empty() else _m.screens[layout_seed % _m.screens.size()]
	box(Vector3(Ws + 0.7, Hs + 0.7, 0.04), Vector3(cx, y_sb + Hs / 2.0, zs - 0.05), _m.black, "drywall", 0.0, false)
	var scr := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(Ws, Hs)
	scr.mesh = qm
	scr.material_override = sm
	scr.position = Vector3(cx, y_sb + Hs / 2.0, zs)
	scr.name = "Screen 1"
	add_child(scr)
	r.screen = {c = scr.position, w = Ws, h = Hs}
	var zp := zsf - 0.9
	var ow := Ws + 1.0                        # the proscenium's opening
	var oh := y_sb + Hs + 0.5
	var pw := (W - ow) / 2.0
	for s: float in [-1.0, 1.0]:
		var px := cx + s * (ow / 2.0 + pw / 2.0)
		box(Vector3(pw, H - STAGE_H, 0.35), Vector3(px, (H + STAGE_H) / 2.0, zp), plaster, "drywall_partition")
		box(Vector3(0.35, oh - STAGE_H, 0.45), Vector3(cx + s * (ow / 2.0 + 0.1), (oh + STAGE_H) / 2.0, zp), gilt, "wood", 0.0, false)
		box(Vector3(1.1, oh - STAGE_H - 0.1, 0.18), Vector3(cx + s * (ow / 2.0 - 0.5), (oh + STAGE_H) / 2.0, zp - 0.3), r.wall_mat, "upholstery", 0.0, false)
		# Organ pipes either side.
		var n := int(pw / 0.34)
		for i in n:
			var t := absf((i + 0.5) / n - 0.5) * 2.0
			cylinder(0.11, 2.4 + 1.6 * (1.0 - t), Vector3(px - pw / 2.0 + pw * (i + 0.5) / n, 4.6 + 0.8 * (1.0 - t), zp + 0.28), gilt, "steel", false)
	box(Vector3(ow, H - oh, 0.35), Vector3(cx, (H + oh) / 2.0, zp), plaster, "drywall_partition")
	box(Vector3(ow + 0.5, 0.35, 0.45), Vector3(cx, oh + 0.1, zp), gilt, "wood", 0.0, false)
	# The floor: three blocks of seats between four aisles, a cross aisle under the balcony's edge.
	var AW := 1.35
	var side := (W - 4.0 * AW) * 0.26
	var b0 := xi0 + AW
	var b1 := b0 + side + AW
	var b2 := xi1 - AW - side
	var blocks: Array = [Vector2(b0, b0 + side), Vector2(b1, b2 - AW), Vector2(b2, xi1 - AW)]
	var xfs: Array = []
	var back := -CW / 2.0
	_seat_rows(r, blocks, zsf + 3.4, zb - 0.95, 0.0, 1.05, xfs)
	_seat_rows(rear, blocks, zb + 1.3, back - 1.9, 0.0, 1.05, xfs)
	_seat_rows(bal, [Vector2(xi0 + AW, cx - AW / 2.0), Vector2(cx + AW / 2.0, xi1 - AW)], zb + 1.1, back - 1.9, SH, 1.05, xfs)
	# Columns under the balcony's edge.
	for x: float in [b0 + side + AW / 2.0, b2 - AW / 2.0]:
		for s: float in [-1.0, 1.0]:
			var px := x + s * (AW / 2.0 + 0.25)
			cylinder(0.17, CEIL, Vector3(px, CEIL / 2.0, zb + 0.28), gilt, "concrete")
			rear.items.append(Rect2(px - 0.2, zb + 0.08, 0.4, 0.4))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _seat_mesh("rocker", _m.seat_fabrics[0], _m.seat_frame)
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.name = "Seats 1"
	add_child(mmi)
	r.seats = xfs.size()
	r.seat_xf = xfs
	seat_total += xfs.size()
	r.rows = int((back - zsf) / 1.05)
	r.top_h = 0.0
	r.aisles = []
	r.blocks = blocks
	# Light: the screen's glow, the chandelier and the cans round it, cans under and over the balcony.
	var glow := OmniLight3D.new()
	glow.position = Vector3(cx, y_sb + Hs * 0.45, zs + 3.0)
	glow.light_color = (sm as StandardMaterial3D).emission
	glow.light_energy = 0.9
	glow.omni_range = 18.0
	glow.omni_attenuation = 1.1
	add_child(glow)
	var can := CylinderMesh.new()
	can.top_radius = 0.16
	can.bottom_radius = 0.16
	can.height = 0.05
	can.radial_segments = 10
	var warm := Color(1.0, 0.84, 0.62)
	for e: Array in [[r, H - 2.6, H - 0.03, 1.5, 3], [rear, CEIL - 0.3, CEIL - 0.02, 0.9, 3], [bal, 3.0 * SH - 0.9, 3.0 * SH - 0.03, 0.9, 3]]:
		var q: Dictionary = e[0]
		var l := OmniLight3D.new()
		l.position = Vector3(cx, e[1], (q.z0 + q.z1) / 2.0)
		l.light_color = warm
		l.light_energy = e[3]
		l.omni_range = clampf(Vector3(W / 2.0, e[1] - q.floor * SH, (q.z1 - q.z0) / 2.0).length() + 1.0, 8.0, 20.0)
		l.omni_attenuation = 0.7
		l.add_to_group(LightFixture.GROUP)
		add_child(l)
		for i in int(e[4]):
			LightFixture.make(self, can, _m.can_glow, Vector3(0.34, 0.06, 0.34), Vector3(xi0 + W * (i + 0.5) / e[4], e[2], l.position.z), [l])
	var ch := Node3D.new()
	ch.position = Vector3(cx, H, (r.z0 + STAGE_D + zb) / 2.0)
	ch.scale = Vector3(2.0, 1.0, 2.0)
	add_child(ch)
	_f.call("chandelier", ch, 2.2)
	# Pilasters and sconces down the side walls.
	var z := zsf + 4.6
	while z < zb - 1.0:
		for s: float in [-1.0, 1.0]:
			box(Vector3(0.14, H - 0.4, 0.6), Vector3(cx + s * (W / 2.0 - 0.03), (H - 0.4) / 2.0, z), plaster, "drywall", 0.0, false)
			box(Vector3(0.18, 0.3, 0.7), Vector3(cx + s * (W / 2.0 - 0.03), H - 0.9, z), gilt, "wood", 0.0, false)
			box(Vector3(0.1, 0.4, 0.22), Vector3(cx + s * (W / 2.0 - 0.14), 3.1, z), _m.sconce, "sheet_metal", 0.0, false)
		z += 4.2
	# The projector's port, high over the balcony, and its beam.
	var py := SH + 2.45
	for off: float in [-0.105, 0.105]:
		box(Vector3(0.8, 0.45, 0.01), Vector3(cx, py, back + off), _m.port_glass, "glass", 0.0, false)
	r.port = Vector3(cx, py, back)
	_beam(Vector3(cx, py, back - 0.12), r.screen)


# ================================================================== back block

## Multiplexes sometimes have more screens in a block behind the back row: a corridor
## of its own along the back, reached through a corridor between two auditoriums,
## with its auditoriums beyond it (screens on the far wall). In the middle it makes a
## T; one in from an end, the block runs off toward the other end and past it (an L,
## or a Z). Upstairs the booth carries on over both corridors.
func _plan_back_block() -> void:
	back_block = {}
	shape = "none"
	_wrng = RandomNumberGenerator.new()
	_wrng.seed = hash([layout_seed, "theater back block"])
	var wr := _wrng
	# A downtown house or a strip-mall cinema sometimes has an added annex of a screen or two.
	var small: bool = style in ["marquee", "strip"]
	if plan_type == "loop":
		# (How many screens, and how wide, comes from how far apart the two ways through are.)
		back_block = {place = "loop", widths = [], depth = wr.randf_range(14.5, 17.0) if small else wr.randf_range(17.0, 21.0), each = wr.randf_range(11.0, 13.0) if small else wr.randf_range(13.0, 16.0)}
		shape = "loop"
		return
	if wr.randf() >= (0.35 if small else 0.6):
		return
	var n := wr.randi_range(1, 2) if small else wr.randi_range(2, 5)
	var widths: Array = []
	for i in n:
		match style:
			"strip": widths.append(wr.randf_range(9.5, 12.5))
			"marquee": widths.append(wr.randf_range(11.0, 16.0))
			_: widths.append(wr.randf_range(16.0, 20.0) if wr.randf() < 0.2 else wr.randf_range(11.5, 15.5))
	var roll := wr.randf()
	var place := "middle" if roll < 0.5 else ("west" if roll < 0.75 else "east")
	var depth: float = wr.randf_range(14.0, 17.0) if small else wr.randf_range(17.0, 22.0)
	back_block = {place = place, widths = widths, depth = depth, lead = wr.randf_range(1.5, 6.0), shift = wr.randf_range(-0.3, 0.3)}
	shape = "T" if place == "middle" else "L"


## The back block's rooms, once the main rows are laid: its corridor and booth, the
## corridor and booth bridge through to them, its auditoriums. Returns the last screen number.
func _build_back_block(links: Array, corr: Dictionary, booth: Dictionary, house: Array, num: int) -> int:
	var widths: Array = back_block.widths
	var span := 0.0
	for w: float in widths:
		span += w
	var lx0: float = links[0].x0
	var lx1: float = links[links.size() - 1].x1
	var bx0: float
	if back_block.place == "loop":
		var n := clampi(roundi((lx1 - lx0 + 2.0) / back_block.each), 2, 6)
		span = lx1 - lx0 + 2.0
		for i in n:
			widths.append(span / n)
	match back_block.place:
		"loop":
			bx0 = lx0 - 1.0
		"middle":
			bx0 = (lx0 + lx1) / 2.0 - span / 2.0 + back_block.shift * span * 0.5
		"west":
			bx0 = lx0 - back_block.lead          # runs off east
		_:
			bx0 = lx1 + back_block.lead - span   # runs off west
	bx0 = minf(bx0, lx0 - 1.0)
	var bx1: float = maxf(bx0 + span, lx1 + 1.0)
	var zc: float = Z0 - CW
	var G: float = back_block.depth
	var bc := _room_of("Back corridor", "corridor", 0, bx0, bx1, zc, Z0)
	bc.wing = 0
	var bb := _room_of("Projection booth (back)", "corridor", 1, bx0, bx1, zc, Z0)
	bb.wing = 0
	bb.booth = true
	# The way through (one, or one at each end of a loop), and the booth's bridge over it.
	for i in links.size():
		var tag := "" if links.size() == 1 else " (%s)" % ["west", "east"][i]
		var x0: float = links[i].x0
		var x1: float = links[i].x1
		var lk := _room_of("Corridor to the back" + tag, "corridor", 0, x0, x1, Z0, -CW / 2.0)
		lk.wing = 0
		lk.link = true
		var bridge := _room_of("Booth bridge" + tag, "corridor", 1, x0, x1, Z0, -CW / 2.0)
		bridge.wing = 0
		bridge.link = true
		bridge.booth = true
		_connect(lk, corr, "open", CW - 0.4, {head = 2.6, edge = true}, (x0 + x1) / 2.0)
		_connect(lk, bc, "open", CW - 0.4, {head = 2.6, edge = true}, (x0 + x1) / 2.0)
		_connect(bridge, booth, "open", CW - 0.4, {head = 2.4, edge = true}, (x0 + x1) / 2.0)
		_connect(bridge, bb, "open", CW - 0.4, {head = 2.4, edge = true}, (x0 + x1) / 2.0)
	# The back row's screens behind it: their exits open onto the back corridor now.
	for c: Dictionary in house:
		if c.z1 <= 0.01 and minf(c.x1, bx1) - maxf(c.x0, bx0) > 1.6:
			_connect(c, bc, "door", 0.95, _door("steel"), clampf(c.pass_x, maxf(c.x0, bx0) + 0.8, minf(c.x1, bx1) - 0.8))
	# Its auditoriums, numbered on round (west to east along the back).
	var x := bx0
	var k := 0
	for w: float in widths:
		var x1: float = x + w if k < widths.size() - 1 else bx1
		num += 1
		var c := _cinema(num, x, x1, zc - G, zc, bc)
		c.booth_room = bb
		c.wing = 0
		house.append(c)
		x = x1
		k += 1
	screens += widths.size()
	return num


## Restrooms off the corridor, a party room or the manager's office behind them (off the lobby).
func _service_bay(it: Dictionary, corr: Dictionary) -> Dictionary:
	var m: float = (it.x0 + it.x1) / 2.0
	var men := _room_of("Men's restroom", "restroom", 0, it.x0, m, CW / 2.0, CW / 2.0 + RD)
	var women := _room_of("Women's restroom", "restroom", 0, m, it.x1, CW / 2.0, CW / 2.0 + RD)
	_connect(men, corr, "door", 0.95, _door("steel"))
	_connect(women, corr, "door", 0.95, _door("steel"))
	var label := "Party room" if it.back == "party_room" else "Manager's office"
	var br := _room_of(label, it.back, 0, it.x0, it.x1, CW / 2.0 + RD, Z1)
	return {back = br}


## The staff bay at an end of the back row: the stair up to the booth off the
## corridor (a stock room behind it), the break room beside it (and the
## concession stock room behind that).
func _staff_bay(it: Dictionary, corr: Dictionary, booth: Dictionary) -> void:
	var outer: bool = it.end < 0.0
	var sx0: float = it.x0 if outer else it.x1 - STAIR_W
	var sx1: float = sx0 + STAIR_W
	var bx0: float = sx1 if outer else it.x0
	var bx1: float = bx0 + STAFF_B
	var zs := -CW / 2.0 - SD
	var z_back: float = Z0 if is_nan(_staff_back) else _staff_back
	var zb := -CW / 2.0 - _rng.randf_range(6.0, 7.5)
	var tag := "" if not _two_bays() else (" (west)" if outer else " (east)")
	var st0 := _room_of("Booth stair" + tag, "stair", 0, sx0, sx1, zs, -CW / 2.0)
	var st1 := _room_of("Booth stair" + tag + " (upstairs)", "stair", 1, sx0, sx1, zs, -CW / 2.0)
	st0.end = it.end
	st1.end = it.end
	var stock := _room_of("Stock room" + tag, "stock", 0, sx0, sx1, z_back, zs)
	var brk := _room_of("Break room" + tag, "break_room", 0, bx0, bx1, zb, -CW / 2.0)
	var cs := _room_of("Concession stock" + tag, "stock", 0, bx0, bx1, z_back, zb)
	_connect(st0, corr, "open", 1.8, {head = 2.4}, (sx0 + sx1) / 2.0)
	_connect(st1, booth, "open", 1.8, {head = 2.4}, (sx0 + sx1) / 2.0)
	_connect(brk, corr, "door", 0.95, _door("wood"))
	_connect(cs, brk, "door", 0.95, _door("steel"))
	_connect(stock, cs, "door", 0.95, _door("steel"), (z_back + zs) / 2.0)


## The lobby's openings onto the corridor, round the concession stand.
func _plan_foyer(corr: Dictionary) -> void:
	var fw := foyer_w()
	var cx: float = (foyer.x0 + foyer.x1) / 2.0
	concession_at = "back" if fw >= 14.0 and _rng.randf() < 0.65 else "side"
	if concession_at == "back":
		var sw := clampf(fw - 7.6, 5.0, 12.0)
		stand = Rect2(cx - sw / 2.0, CW / 2.0 + 0.1, sw, 2.7)
		for c: float in [(foyer.x0 + stand.position.x) / 2.0, (stand.end.x + foyer.x1) / 2.0]:
			var w := minf(3.4, (stand.position.x - foyer.x0) - 0.7)
			_conns.append({a = foyer, b = corr, kind = "open", w = w, door = {head = 2.6}, at = c})
	else:
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		var sd := minf(foyer.z1 - foyer.z0 - 6.0, 9.0)
		var x0: float = foyer.x1 - 0.1 - 2.7 if side > 0.0 else foyer.x0 + 0.1
		stand = Rect2(x0, CW / 2.0 + 2.2, 2.7, sd)
		_conns.append({a = foyer, b = corr, kind = "open", w = minf(4.5, fw - 6.4), door = {head = 2.6}, at = cx - side * 0.8})


func _count_rooms() -> void:
	room_total = 0
	for r: Dictionary in plan:
		if r.kind not in ["corridor", "stair"]:
			room_total += 1


# ================================================================== walls and openings

func _exterior_openings() -> void:
	var cx: float = (foyer.x0 + foyer.x1) / 2.0
	for r: Dictionary in plan:
		match r.kind:
			"foyer":
				for p: Dictionary in _pieces_of(r, "zmax"):
					match style:
						"rotunda":
							_add_op(p, cx, drum.a * 0.828 - 0.5, "open", {head = 3.2})
							entry = Vector3(cx, 0, drum.c.y + drum.a)
						"marquee", "strip":
							var pairs := 2 if foyer_w() >= 12.0 else 1
							for i in pairs:
								var c := cx + (i - (pairs - 1) / 2.0) * 2.3
								_add_op(p, c, 1.9, "door", {door = _door("glass", true), head = DOOR_HEAD})
							entry = Vector3(cx, 0, Z1)
						_:
							for i in 2:
								_add_op(p, cx + (i - 0.5) * 4.4, 1.9, "door", {door = _door("glass", true), head = DOOR_HEAD})
							entry = Vector3(cx, 0, Z1)
			"corridor":
				if r.floor == 0 and r.has("wing"):
					# The back block's corridor: out at both ends.
					if not r.has("link"):
						for side in ["xmin", "xmax"]:
							for p: Dictionary in _pieces_of(r, side):
								_add_op(p, (p.lo + p.hi) / 2.0, 1.8, "door", {door = _door("steel", true), head = DOOR_HEAD})
				elif r.floor == 0:
					for side in ["xmin", "xmax"]:
						for p: Dictionary in _pieces_of(r, side):
							_add_op(p, 0.0, 1.8, "door", {door = _door("steel", true), head = DOOR_HEAD})
			"cinema":
				if r.has("grand"):
					# The grand house: an exit in each side wall, down by the stage.
					for side: String in ["xmin", "xmax"]:
						for p: Dictionary in _pieces_of(r, side):
							_add_op(p, r.z0 + STAGE_D + 2.6, 1.8, "door", {door = _door("steel", true), head = DOOR_HEAD})
					continue
				# The exit at the screen end, where the passage comes out.
				var side := "zmax" if r.z0 > 0.0 else "zmin"
				for p: Dictionary in _pieces_of(r, side):
					_add_op(p, r.pass_x, 0.95, "door", {door = _door("steel"), head = DOOR_HEAD})
	_reserve_outside_ladder()
	for p: Dictionary in _pieces:
		var r: Dictionary = p.room
		var rel: int = p.band - r.floor
		match r.kind:
			"foyer":
				if p.side == "zmax":
					match style:
						"multiplex":
							_bank(p, 1.5, 0.12 if rel == 0 else 0.1, 3.3, 1.6, 14)
						"rotunda":
							if rel == 1:
								_bank(p, 1.3, 0.8, 2.9, 2.4, 6)
						"marquee":
							if rel == 1:
								_bank(p, 1.1, 0.7, 3.0, 2.2, 5)
						_:
							if rel == 0:
								_bank(p, 1.6, 0.3, 2.6, 1.8, 10)
				elif rel == 0:
					_bank(p, 1.4, 0.8, 2.4, 2.8, 3)
			"party_room", "office", "break_room":
				if rel == 0:
					_bank(p, 1.5, 0.85, 2.3, 2.6, 3)
			"stair":
				_add_op(p, (p.lo + p.hi) / 2.0, 1.0, "window", {sill = 2.3, head = 3.2})
			"corridor":
				if r.floor == 1 and p.side in ["xmin", "xmax"]:
					_add_op(p, 0.0, 1.0, "window", {sill = 1.2, head = 2.2})


func _paint(r: Dictionary) -> Material:
	match r.kind:
		"cinema", "house_rear", "balcony":
			return r.wall_mat
		"foyer":
			return _m.foyer_wall
		"corridor":
			return _m.booth_wall if r.floor == 1 else _m.corridor_wall
		"restroom":
			return _m.wall_tile
		"stair", "stock", "storage":
			return _m.booth_wall
	return _paints[absi(hash(r.name + str(layout_seed))) % _paints.size()]


func _ext_mat(r: Dictionary) -> Material:
	match style:
		"multiplex":
			if r.kind == "cinema":
				return _m.blocks[(int(r.num) + layout_seed) % _m.blocks.size()]
			return _m.ext_main
		"strip":
			return _m.ext_main
	return _m.brick


func _floor_mat(r: Dictionary) -> Material:
	match r.kind:
		"foyer":
			return _m.lobby_carpet
		"corridor":
			return _m.lobby_carpet if r.floor == 0 else _m.booth_floor
		"cinema", "house_rear", "balcony":
			return _m.aud_carpet
		"restroom":
			return _m.restroom_floor
		"stair":
			return _m.stair_floor
		"stock", "storage":
			return _m.sealed
		"party_room", "office":
			return _m.carpet
	return _m.vct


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
		box(Vector3(rc.size.x, 0.02, rc.size.y), Vector3(rc.get_center().x, 0.01, rc.get_center().y), _floor_mat(r), "concrete", 0.0, false)
		if r.floor > 0:
			box(Vector3(rc.size.x, SLAB, rc.size.y), Vector3(rc.get_center().x, -SLAB / 2.0, rc.get_center().y), _m.slab, "concrete")
		var h: float = r.nb * SH
		if roofed:
			var full := Rect2(r.x0, r.z0, r.x1 - r.x0, r.z1 - r.z0)
			for q: Rect2 in (_minus(full, roof_access.hatch) if _is_hatch_room(r) else [full]):
				box(Vector3(q.size.x, ROOF_T, q.size.y), Vector3(q.get_center().x, h + ROOF_T / 2.0, q.get_center().y), _m.roof, "concrete")
		match r.kind:
			"cinema", "balcony":
				box(Vector3(r.x1 - r.x0, 0.02, r.z1 - r.z0), Vector3((r.x0 + r.x1) / 2.0, h - 0.012, (r.z0 + r.z1) / 2.0), _m.aud_ceiling, "concrete", 0.0, false)
			"house_rear":
				box(Vector3(r.x1 - r.x0, 0.02, r.z1 - r.z0), Vector3((r.x0 + r.x1) / 2.0, CEIL + 0.01, (r.z0 + r.z1) / 2.0), _m.aud_ceiling, "drywall", 0.0, false)
			"foyer":
				box(Vector3(r.x1 - r.x0, 0.02, r.z1 - r.z0), Vector3((r.x0 + r.x1) / 2.0, h - 0.012, (r.z0 + r.z1) / 2.0), _m.foyer_ceiling, "concrete", 0.0, false)
				_foyer_lights(r, h)
			"stair":
				if r.floor == floors - 1:
					_ceiling(r, CEIL)
				var l := OmniLight3D.new()
				l.position = Vector3((r.x0 + r.x1) / 2.0, floor_y + 2.6, r.z1 - 0.8)
				l.light_color = Color(0.95, 0.97, 1.0)
				l.light_energy = 1.1
				l.omni_range = 4.5
				add_child(l)
				var wp := BoxMesh.new()
				wp.size = Vector3(0.5, 0.14, 0.12)
				LightFixture.make(self, wp, _m.troffer, Vector3(0.5, 0.14, 0.12), Vector3(l.position.x, floor_y + 2.75, r.z1 - INT_T / 2.0 - 0.07), [l])
			_:
				_ceiling(r, CEIL)
	floor_y = 0.0


## The lobby: a grid of pendant lamps on one or two real lights (each lamp you can shoot out), a neon cove
## along the top of the walls.
func _foyer_lights(r: Dictionary, h: float) -> void:
	var w: float = r.x1 - r.x0
	var d: float = r.z1 - r.z0
	var nx := clampi(int(w / 7.0) + 1, 2, 4)
	var nz := clampi(int(d / 7.0) + 1, 2, 3)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.18
	cm.bottom_radius = 0.32
	cm.height = 0.35
	cm.radial_segments = 10
	var lights := _room_omnis(r, floor_y + h - 2.2, Color(1.0, 0.93, 0.82), 1.7)
	for i in nx:
		for j in nz:
			var p := Vector3(r.x0 + w * (i + 0.5) / nx, h - 2.2, r.z0 + d * (j + 0.5) / nz)
			LightFixture.make(self, cm, _m.can_glow, Vector3(0.64, 0.35, 0.64), p + Vector3(0, 0.25, 0), [_nearest(lights, p)])
			cylinder(0.012, 1.7, Vector3(p.x, h - 0.95, p.z), _m.rail_black, "steel", false)
	var cove: Material = _m.cove
	for side in ["xmin", "xmax", "zmin"]:
		var y := 4.6
		match side:
			"xmin": box(Vector3(0.05, 0.06, d - 0.4), Vector3(r.x0 + 0.13, y, (r.z0 + r.z1) / 2.0), cove, "sheet_metal", 0.0, false)
			"xmax": box(Vector3(0.05, 0.06, d - 0.4), Vector3(r.x1 - 0.13, y, (r.z0 + r.z1) / 2.0), cove, "sheet_metal", 0.0, false)
			_: box(Vector3(w - 0.4, 0.06, 0.05), Vector3((r.x0 + r.x1) / 2.0, y, r.z0 + 0.13), cove, "sheet_metal", 0.0, false)


# ================================================================== auditoriums

func _build_specials() -> void:
	floor_y = 0.0
	for r: Dictionary in cinemas:
		if r.has("grand"):
			_build_grand(r)
		else:
			_build_cinema(r)
	_facade()


## A rect in world x/z from x and u (distance from the screen wall) ranges.
func _urect(r: Dictionary, xa: float, xb: float, ua: float, ub: float) -> Rect2:
	var za: float = r.zs - r.s * ua
	var zb: float = r.zs - r.s * ub
	return Rect2(minf(xa, xb), minf(za, zb), absf(xb - xa), absf(zb - za))


## A solid box from the floor up to `y` over x a..b, u ua..ub.
func _riser(r: Dictionary, xa: float, xb: float, ua: float, ub: float, y: float, m: Material) -> void:
	if y <= 0.005 or xb - xa < 0.02 or ub - ua < 0.02:
		return
	var rc := _urect(r, xa, xb, ua, ub)
	box(Vector3(rc.size.x, y, rc.size.y), Vector3(rc.get_center().x, y / 2.0, rc.get_center().y), m, "concrete")


func _seat_mesh(kind: String, fabric_m: Material, frame_m: Material) -> ArrayMesh:
	var key := "%s|%d|%d" % [kind, fabric_m.get_instance_id(), frame_m.get_instance_id()]
	if not _seat_meshes.has(key):
		_seat_meshes[key] = (_f as TheaterFurniture).seat_mesh(kind, fabric_m, frame_m)
	return _seat_meshes[key]


func _build_cinema(r: Dictionary) -> void:
	var front: bool = r.z0 > 0.0
	r.s = 1.0 if front else -1.0
	r.zs = r.z1 if front else r.z0
	var s: float = r.s
	var D: float = r.z1 - r.z0
	var xi0: float = r.x0 + 0.16
	var xi1: float = r.x1 - 0.16
	var u_end: float = D - 0.11
	var kind: String = r.seating
	var P: float
	var seat_w: float
	var seat_d: float
	var hr: float
	var nflat: int
	var cross: float
	var max_block: int
	var max_wall: int
	var AW: float
	match kind:
		"recliner":
			P = _rng.randf_range(1.75, 1.85)
			seat_w = 0.9
			seat_d = 1.0
			hr = _rng.randf_range(0.45, 0.55)
			nflat = 1
			cross = 1.5
			max_block = 10
			max_wall = 6
			AW = 1.2
		"stadium":
			P = _rng.randf_range(1.1, 1.2)
			seat_w = 0.56
			seat_d = 0.72
			hr = _rng.randf_range(0.38, 0.46)
			nflat = _rng.randi_range(2, 3)
			cross = 1.4
			max_block = 16
			max_wall = 9
			AW = 1.1
		_:
			P = _rng.randf_range(0.95, 1.05)
			seat_w = 0.53
			seat_d = 0.72
			hr = _rng.randf_range(0.12, 0.16)
			nflat = 0
			cross = 0.0
			max_block = 14
			max_wall = 8
			AW = 1.05
	var pass_min: bool = r.pass_side == "xmin"
	var sx0: float = xi0 + PASS_W + GUARD_T if pass_min else xi0
	var sx1: float = xi1 if pass_min else xi1 - PASS_W - GUARD_T
	# The screen: across most of the front wall, 3-4 ft off it, its bottom 3 ft 7 in up.
	var cx: float = (xi0 + xi1) / 2.0
	var Ws := maxf(5.0, (xi1 - xi0) - 3.6)
	var Hs := minf(Ws / (2.39 if _rng.randf() < 0.5 else 1.85), 2.0 * SH - 2.0)
	var y_sb := 1.1
	var screen_u := 1.0
	var Uf := clampf(0.55 * Ws, 4.5, D * 0.36)
	# Rows: the flat ones, the crossover, then the stadium.
	var bands: Array = []
	var u := Uf
	for i in nflat:
		bands.append({ua = u, lvl = 0})
		u += P
	u += cross
	var u_t0 := u
	var n_t := maxi(1, int((u_end - 0.25 - u) / P))
	if n_t * hr > MAX_RISE:
		hr = MAX_RISE / n_t
	for k in range(1, n_t + 1):
		bands.append({ua = u, lvl = k})
		u += P
	var top_h := n_t * hr
	r.top_h = top_h
	r.rows = bands.size()
	# Aisles: by the passage, at the far wall when a row would be too long to it, and down the middle.
	var aisles: Array = []
	var b0 := sx0
	var b1 := sx1
	if pass_min:
		aisles.append(Vector2(sx0, sx0 + AW))
		b0 += AW
	else:
		aisles.append(Vector2(sx1 - AW, sx1))
		b1 -= AW
	if int((b1 - b0) / seat_w) > max_wall:
		if pass_min:
			aisles.append(Vector2(sx1 - AW, sx1))
			b1 -= AW
		else:
			aisles.append(Vector2(sx0, sx0 + AW))
			b0 += AW
	var blocks: Array = [Vector2(b0, b1)]
	for _i in 4:
		var big := 0
		for j in blocks.size():
			if blocks[j].y - blocks[j].x > blocks[big].y - blocks[big].x:
				big = j
		var bl: Vector2 = blocks[big]
		if int((bl.y - bl.x) / seat_w) <= max_block:
			break
		var mid := (bl.x + bl.y) / 2.0
		blocks[big] = Vector2(bl.x, mid - AW / 2.0)
		blocks.insert(big + 1, Vector2(mid + AW / 2.0, bl.y))
		aisles.append(Vector2(mid - AW / 2.0, mid + AW / 2.0))
	r.aisles = aisles
	r.blocks = blocks
	# The stadium: each tier a solid block from the floor to the back wall, stacked
	# (only each tier's front shows); the aisles step up twice a tier.
	var riser_m: Material = _m.aud_carpet
	var step_glow: Material = _m.step_glow
	for k in range(1, n_t + 1):
		var ua: float = bands[nflat + k - 1].ua
		var y := k * hr
		for bl: Vector2 in blocks:
			_riser(r, bl.x, bl.y, ua, u_end, y, riser_m)
		for ai: Vector2 in aisles:
			if hr > 0.25:
				_riser(r, ai.x, ai.y, ua, u_end, y - hr / 2.0, riser_m)
				_riser(r, ai.x, ai.y, ua + P / 2.0, u_end, y, riser_m)
				for su: float in [ua, ua + P / 2.0]:
					var lr := _urect(r, ai.x + 0.05, ai.y - 0.05, su, su + 0.03)
					box(Vector3(lr.size.x, 0.012, lr.size.y), Vector3(lr.get_center().x, (y - hr / 2.0 if su == ua else y) + 0.006, lr.get_center().y), step_glow, "concrete", 0.0, false)
			else:
				_riser(r, ai.x, ai.y, ua, u_end, y, riser_m)
		# The wall between the passage and the stadium, stepping up with it.
		var gx0: float = sx0 - GUARD_T if pass_min else sx1
		var ub: float = u_end if k == n_t else ua + P
		var gr := _urect(r, gx0, gx0 + GUARD_T, ua, ub)
		box(Vector3(GUARD_T, y + 1.0, gr.size.y), Vector3(gr.get_center().x, (y + 1.0) / 2.0, gr.get_center().y), r.wall_mat, "drywall")
		box(Vector3(GUARD_T + 0.04, 0.05, gr.size.y), Vector3(gr.get_center().x, y + 1.02, gr.get_center().y), _m.rail_black, "steel", 0.0, false)
	# Aisle stairs: an invisible ramp along the nosings, a handrail down the middle.
	for ai: Vector2 in aisles:
		var ua1: float = bands[nflat].ua
		var uaN: float = bands[nflat + n_t - 1].ua
		var lo := ua1 - P / 2.0 if hr > 0.25 else ua1 - P
		var hi := uaN + P / 2.0 if hr > 0.25 else uaN
		_ramp(ai.x, ai.y, r.zs - s * lo, 0.0, r.zs - s * hi, top_h)
		if hr > 0.25 and ai.y - ai.x > 1.0:
			_handrail(r, (ai.x + ai.y) / 2.0, lo, hi, top_h)
	# Seats: one MultiMesh for the house, a collider per row in each block.
	var fab: Material = _m.leathers[_rng.randi() % _m.leathers.size()] if kind == "recliner" else _m.seat_fabrics[_rng.randi() % _m.seat_fabrics.size()]
	var frame: Material = _m.seat_frame
	var mesh := _seat_mesh("recliner" if kind == "recliner" else "rocker", fab, frame)
	var xfs: Array = []
	var basis := Basis() if s > 0.0 else Basis(Vector3.UP, PI)
	for bd: Dictionary in bands:
		var y: float = bd.lvl * hr
		var uc: float = bd.ua + P - 0.1 - seat_d / 2.0
		var zc: float = r.zs - s * uc
		for bl: Vector2 in blocks:
			var n := int((bl.y - bl.x) / seat_w)
			if n < 1:
				continue
			var start := (bl.x + bl.y) / 2.0 - n * seat_w / 2.0 + seat_w / 2.0
			for i in n:
				xfs.append(Transform3D(basis, Vector3(start + i * seat_w, y, zc)))
			_solid_body(Vector3(n * seat_w, 1.0 if kind != "recliner" else 1.1, seat_d * 0.9), Vector3((bl.x + bl.y) / 2.0, y + 0.5, zc), "upholstery")
			if bd.lvl == 0:
				r.items.append(_urect(r, bl.x, bl.y, bd.ua, bd.ua + P))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.name = "Seats %d" % r.num
	add_child(mmi)
	r.seats = xfs.size()
	r.seat_xf = xfs
	seat_total += xfs.size()
	# Keep furniture and the AI's spots off the stadium.
	var st_x0: float = (sx0 - GUARD_T) if pass_min else sx0
	var st_x1: float = sx1 if pass_min else sx1 + GUARD_T
	r.items.append(_urect(r, st_x0, st_x1, u_t0 - 0.05, u_end))
	# The screen, its black masking, a low stage under it.
	var film := film_in(int(r.num))
	r.film = film
	var sm: Material = _film_screen(film) if not film.is_empty() else _m.screens[(int(r.num) + layout_seed) % _m.screens.size()]
	var mask := _urect(r, cx - Ws / 2.0 - 0.35, cx + Ws / 2.0 + 0.35, screen_u - 0.06, screen_u - 0.02)
	box(Vector3(mask.size.x, Hs + 0.7, mask.size.y), Vector3(cx, y_sb + Hs / 2.0, mask.get_center().y), _m.black, "drywall", 0.0, false)
	var scr := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(Ws, Hs)
	scr.mesh = qm
	scr.material_override = sm
	scr.position = Vector3(cx, y_sb + Hs / 2.0, r.zs - s * screen_u)
	scr.rotation.y = PI if s > 0.0 else 0.0
	scr.name = "Screen %d" % r.num
	add_child(scr)
	var stg := _urect(r, cx - Ws / 2.0 - 0.15, cx + Ws / 2.0 + 0.15, 0.15, screen_u + 0.35)
	box(Vector3(stg.size.x, 0.4, stg.size.y), Vector3(cx, 0.2, stg.get_center().y), _m.black, "wood")
	r.items.append(stg)
	r.screen = {c = Vector3(cx, y_sb + Hs / 2.0, r.zs - s * screen_u), w = Ws, h = Hs}
	# Light: the screen's glow, and one dimmed house light fed by a pair of cans you can shoot out.
	var glow := OmniLight3D.new()
	glow.position = Vector3(cx, y_sb + Hs * 0.45, r.zs - s * (screen_u + 2.5))
	glow.light_color = (sm as StandardMaterial3D).emission
	glow.light_energy = 0.9
	glow.omni_range = minf(D * 0.95, 18.0)
	glow.omni_attenuation = 1.1
	add_child(glow)
	var can := CylinderMesh.new()
	can.top_radius = 0.14
	can.bottom_radius = 0.14
	can.height = 0.04
	can.radial_segments = 10
	var house := OmniLight3D.new()
	house.position = Vector3(cx, 2.0 * SH - 0.8, r.zs - s * D * 0.55)
	house.light_color = Color(1.0, 0.85, 0.65)
	house.light_energy = 1.0
	house.omni_range = clampf(D * 0.6 + 2.0, 10.0, 18.0)
	house.omni_attenuation = 0.8
	house.add_to_group(LightFixture.GROUP)
	add_child(house)
	for t: float in [0.3, 0.72]:
		var lu := D * t
		LightFixture.make(self, can, _m.can_glow, Vector3(0.3, 0.05, 0.3), Vector3(cx, 2.0 * SH - 0.03, r.zs - s * lu), [house])
	# Sconces down both side walls, over the floor or the stadium beside them.
	for side_x: float in [xi0 + 0.04, xi1 - 0.04]:
		var su := 3.0
		while su < u_end - 1.5:
			var lvl := 0.0
			if su > u_t0:
				lvl = minf(n_t, floorf((su - u_t0) / P) + 1.0) * hr
			var on_pass: bool = (pass_min and side_x < cx) or (not pass_min and side_x > cx)
			var y := (0.0 if on_pass else lvl) + 2.5
			box(Vector3(0.08, 0.35, 0.2), Vector3(side_x, y, r.zs - s * su), _m.sconce, "sheet_metal", 0.0, false)
			# Surround speakers higher up.
			box(Vector3(0.25, 0.4, 0.35), Vector3(side_x + (0.1 if side_x < cx else -0.1), maxf(y + 1.6, 4.6), r.zs - s * (su + 1.5)), _m.black, "sheet_metal", 0.0, false)
			su += 4.0
	# The projector port high in the back wall, the beam through the dark to the screen.
	var zb: float = r.zs - s * D
	for off: float in [-0.105, 0.105]:
		box(Vector3(0.8, 0.45, 0.01), Vector3(cx, PORT_Y, zb - s * off), _m.port_glass, "glass", 0.0, false)
	box(Vector3(0.14, 0.14, 0.01), Vector3(cx, PORT_Y, zb + s * 0.112), _m.lens, "glass", 0.0, false)
	r.port = Vector3(cx, PORT_Y, zb)
	_beam(Vector3(cx, PORT_Y, zb + s * 0.12), r.screen)


## A handrail down an aisle (posts at each tier).
func _handrail(r: Dictionary, x: float, lo: float, hi: float, top: float) -> void:
	var a := Vector3(x, 0.9, r.zs - r.s * lo)
	var b := Vector3(x, top + 0.9, r.zs - r.s * hi)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var L := a.distance_to(b)
	bm.size = Vector3(0.04, 0.04, L)
	mi.mesh = bm
	mi.material_override = _m.rail_black
	mi.transform = Transform3D(Basis.looking_at(b - a, Vector3.UP), (a + b) / 2.0)
	add_child(mi)
	var n := maxi(2, int(L / 2.0))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		box(Vector3(0.04, 0.9, 0.04), Vector3(p.x, p.y - 0.45, p.z), _m.rail_black, "steel", 0.0, false)


## The projector's light: a faint additive pyramid from the port to the screen's corners.
func _beam(apex: Vector3, scr: Dictionary) -> void:
	var c: Vector3 = scr.c
	var hw: float = scr.w / 2.0
	var hh: float = scr.h / 2.0
	var corners := [c + Vector3(-hw, -hh, 0), c + Vector3(hw, -hh, 0), c + Vector3(hw, hh, 0), c + Vector3(-hw, hh, 0)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var p: Vector3 = corners[i]
		var q: Vector3 = corners[(i + 1) % 4]
		st.set_color(Color(1, 1, 1, 0.25))
		st.add_vertex(p)
		st.set_color(Color(1, 1, 1, 0.25))
		st.add_vertex(q)
		st.set_color(Color(1, 1, 1, 1.0))
		st.add_vertex(apex)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _m.beam
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Beam"
	add_child(mi)


# ================================================================== facade

func _label(text: String, pos: Vector3, size: int, col: Color, rot_y := 0.0, outline := Color(0, 0, 0, 0)) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.01
	l.modulate = col
	l.outline_size = 12 if outline.a > 0.0 else 0
	l.outline_modulate = outline
	l.double_sided = false
	l.position = pos
	l.rotation.y = rot_y
	add_child(l)
	return l


func _facade() -> void:
	floor_y = 0.0
	var cx: float = (foyer.x0 + foyer.x1) / 2.0
	var fw := foyer_w()
	var neon: Color = (_f as TheaterFurniture).neon_cols[_rng.randi() % 6]
	match style:
		"multiplex":
			# A sign tower beside the doors, the name across the glass, a canopy over the doors.
			var tx: float = foyer.x0 + 1.4 if _rng.randf() < 0.5 else foyer.x1 - 1.4
			var th := 2.0 * SH + 5.0
			box(Vector3(2.6, th, 2.0), Vector3(tx, th / 2.0, Z1 + 1.0), _m.tower, "brick")
			box(Vector3(2.8, 0.3, 2.2), Vector3(tx, th + 0.15, Z1 + 1.0), _m.black, "concrete")
			_label(str(screens), Vector3(tx, th - 2.0, Z1 + 2.02), 260, neon, 0.0, Color(1, 1, 1, 0.8))
			for s in [-1.0, 1.0]:
				_label(str(screens), Vector3(tx + s * 1.32, th - 2.0, Z1 + 1.0), 200, neon, s * PI / 2.0)
			_label(theater_name, Vector3(cx, 2.0 * SH - 1.0, Z1 + 0.22), 150, Color(1, 1, 1), 0.0, neon)
			_canopy(cx, minf(fw * 0.6, 12.0), 3.0, 3.4, _m.black)
		"rotunda":
			_rotunda()
		"marquee":
			_marquee(cx, fw, neon)
		_:
			# A canopy along the front on posts, red letters over it.
			var cw := fw + 4.0
			_canopy(cx, cw, 2.4, 3.2, _m.ext_trim)
			_label("%s %d" % [theater_name, screens], Vector3(cx, 4.6, Z1 + 0.25), 170, Color(0.95, 0.1, 0.08), 0.0, Color(1.0, 0.9, 0.85, 0.9))
			for s in [-1.0, 1.0]:
				var n := Node3D.new()
				n.position = Vector3(cx + s * (fw / 2.0 - 1.0), 0.0, Z1 + 0.2)
				add_child(n)
				(_f as TheaterFurniture).poster_case(n, 0.7)
	_pylon(neon)


## A flat canopy over the doors on two posts.
func _canopy(cx: float, w: float, d: float, h: float, m: Material) -> void:
	box(Vector3(w, 0.35, d), Vector3(cx, h + 0.175, Z1 + d / 2.0), m, "sheet_metal")
	for s in [-1.0, 1.0]:
		cylinder(0.12, h, Vector3(cx + s * (w / 2.0 - 0.3), h / 2.0, Z1 + d - 0.3), _m.black, "steel")
	var lights := maxi(2, int(w / 1.5))
	for i in lights:
		box(Vector3(0.25, 0.02, 0.25), Vector3(cx - w / 2.0 + w * (i + 0.5) / lights, h - 0.01, Z1 + d / 2.0), _m.can_glow, "sheet_metal", 0.0, false)


## The downtown theater: a marquee over the doors (letter boards on three sides,
## chaser lights round the edges, a lit soffit), the neon blade sign above it,
## a ticket booth out front, a cornice along the top.
func _marquee(cx: float, fw: float, neon: Color) -> void:
	var mw := minf(fw - 1.0, 10.0)
	var md := 2.8
	var y0 := 3.3
	var mh := 1.3
	box(Vector3(mw, mh, md), Vector3(cx, y0 + mh / 2.0, Z1 + md / 2.0), _m.black, "sheet_metal")
	var bulbs: Material = _m.bulbs
	for e: float in [y0 + 0.06, y0 + mh - 0.06]:
		box(Vector3(mw + 0.04, 0.06, 0.06), Vector3(cx, e, Z1 + md + 0.02), bulbs, "sheet_metal", 0.0, false)
		for s in [-1.0, 1.0]:
			box(Vector3(0.06, 0.06, md), Vector3(cx + s * (mw / 2.0 + 0.02), e, Z1 + md / 2.0), bulbs, "sheet_metal", 0.0, false)
	var board: Material = _m.letter_board
	box(Vector3(mw - 0.4, mh - 0.3, 0.02), Vector3(cx, y0 + mh / 2.0, Z1 + md + 0.011), board, "sheet_metal", 0.0, false)
	var picks := _billboard()
	_label("%s\n%s" % [picks[0], picks[1]], Vector3(cx, y0 + mh / 2.0, Z1 + md + 0.03), 52, Color(0.05, 0.05, 0.06))
	for s in [-1.0, 1.0]:
		box(Vector3(0.02, mh - 0.3, md - 0.4), Vector3(cx + s * (mw / 2.0 + 0.011), y0 + mh / 2.0, Z1 + md / 2.0), board, "sheet_metal", 0.0, false)
		_label(picks[2 + int(s > 0.0)], Vector3(cx + s * (mw / 2.0 + 0.03), y0 + mh / 2.0, Z1 + md / 2.0), 40, Color(0.05, 0.05, 0.06), s * PI / 2.0)
	# Lit soffit: a grid of bulbs under the marquee.
	for i in int(mw / 0.6):
		for j in int(md / 0.6):
			box(Vector3(0.12, 0.02, 0.12), Vector3(cx - mw / 2.0 + 0.3 + i * 0.6, y0 - 0.01, Z1 + 0.3 + j * 0.6), bulbs, "sheet_metal", 0.0, false)
	var under := OmniLight3D.new()
	under.position = Vector3(cx, y0 - 0.6, Z1 + md / 2.0)
	under.light_color = Color(1.0, 0.85, 0.6)
	under.light_energy = 1.2
	under.omni_range = 6.0
	add_child(under)
	# The blade: a tall double-faced sign standing off the wall over the marquee.
	var bh := 2.0 * SH + 2.5 - (y0 + mh) - 0.3
	var by := y0 + mh + 0.3
	var bd := 1.5
	box(Vector3(0.45, bh, bd), Vector3(cx, by + bh / 2.0, Z1 + bd / 2.0 + 0.1), _m.blade, "sheet_metal")
	var nm := _glow_mat(neon, 2.5)
	for s in [-1.0, 1.0]:
		box(Vector3(0.02, bh - 0.1, 0.05), Vector3(cx + s * 0.24, by + bh / 2.0, Z1 + bd + 0.08), nm, "sheet_metal", 0.0, false)
		var letters := theater_name.length()
		var step := minf(0.95, (bh - 0.4) / letters)
		for i in letters:
			var ch := theater_name.substr(i, 1)
			_label(ch, Vector3(cx + s * 0.235, by + bh - 0.3 - step * (i + 0.5), Z1 + bd / 2.0 + 0.1), int(step * 85.0), neon, s * PI / 2.0, Color(1, 1, 1, 0.6))
	# Ticket booth to one side, poster cases by the doors, a cornice.
	var kx := cx + (fw / 2.0 - 1.6) * (-1.0 if _rng.randf() < 0.5 else 1.0)
	box(Vector3(1.4, 1.0, 1.4), Vector3(kx, 0.5, Z1 + 1.2), _m.blade, "sheet_metal")
	box(Vector3(1.4, 1.3, 1.4), Vector3(kx, 1.65, Z1 + 1.2), _m.kiosk_glass, "glass", 0.0, false)
	_solid_body(Vector3(1.4, 2.3, 1.4), Vector3(kx, 1.15, Z1 + 1.2), "glass")
	box(Vector3(1.6, 0.25, 1.6), Vector3(kx, 2.42, Z1 + 1.2), _m.blade, "sheet_metal")
	for s in [-1.0, 1.0]:
		var n := Node3D.new()
		n.position = Vector3(cx + s * (fw / 2.0 - 0.6) * 0.62, 0.0, Z1 + 0.2)
		add_child(n)
		(_f as TheaterFurniture).poster_case(n, 0.7)
	box(Vector3(fw + 0.6, 0.45, 0.5), Vector3(cx, 2.0 * SH + 0.9, Z1 + 0.25), _m.ext_trim, "concrete")


## This theater's films (made the first time they're asked for, once the screens are counted).
func _lineup() -> Dictionary:
	if films.is_empty():
		films = Films.lineup(layout_seed, screens)
		if _f is TheaterFurniture:
			var order := []
			for f: Dictionary in films.now:
				order.append(f.poster)
			for f: Dictionary in films.soon.slice(0, 6):
				order.append(f.poster)
			(_f as TheaterFurniture).lineup = order
	return films


## The film in auditorium `num` (1 up), or {} with no catalogue.
func film_in(num: int) -> Dictionary:
	var now: Array = _lineup().get("now", [])
	return now[(num - 1) % now.size()] if not now.is_empty() else {}


## Four titles for a letter board: what's playing first, padded with what's coming.
func _billboard() -> Array:
	var keep := range(16)
	_shuffle(keep)              # (the draws the old fixed title list took, so layouts stay the same)
	var out := []
	var l := _lineup()
	for f: Dictionary in l.get("now", []) + l.get("soon", []):
		if not f.title in out:
			out.append(f.title)
		if out.size() >= 4:
			break
	while out.size() < 4:
		out.append("NOW SHOWING")
	return out


## A film's frame on the screen: unshaded, its average colour lights the room.
func _film_screen(f: Dictionary) -> Material:
	return mat("film_screen_" + String(f.poster).get_file().get_basename(), func():
		var m := StandardMaterial3D.new()
		var tex: Texture2D = load(f.screen) if ResourceLoader.exists(f.screen) else null
		m.albedo_texture = tex
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.emission_enabled = true
		m.emission = (f.glow as Color).lightened(0.3)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		return m)


## What's playing: a wide frame of a made-up film (a sky, a sun or moon, hills
## or a skyline), lit (unshaded). Its average colour lights the room.
func _screen_picture(i: int) -> Material:
	return mat("screen_%d" % i, func():
		var pal := [[Color(0.98, 0.55, 0.25), Color(0.3, 0.15, 0.35), Color(1.0, 0.9, 0.6)], [Color(0.45, 0.7, 1.0), Color(0.85, 0.95, 1.0), Color(1.0, 1.0, 0.95)],
			[Color(0.05, 0.08, 0.2), Color(0.2, 0.35, 0.6), Color(0.9, 0.92, 1.0)], [Color(0.6, 0.85, 0.75), Color(0.95, 0.95, 0.8), Color(1.0, 0.95, 0.7)]]
		var p: Array = pal[i % pal.size()]
		var w := 128
		var h := 54
		var img := Image.create(w, h, false, Image.FORMAT_RGB8)
		var r := RandomNumberGenerator.new()
		r.seed = layout_seed * 13 + i
		var sx := r.randf_range(0.2, 0.8) * w
		var sy := r.randf_range(0.2, 0.45) * h
		var city := i % 2 == 0
		var sum := Color(0, 0, 0)
		for x in w:
			var top := h * (0.62 + 0.06 * sin(x * 0.07 + i)) if not city else h * (0.55 + 0.15 * float((x / 7 * 37 + i) % 5) / 5.0)
			for y in h:
				var c: Color = (p[0] as Color).lerp(p[1], float(y) / h)
				if Vector2(x - sx, (y - sy) * 1.0).length() < 6.0:
					c = p[2]
				if y > top:
					c = (p[0] as Color).darkened(0.75)
					if city and (x + y * 3) % 11 == 0:
						c = Color(1.0, 0.85, 0.5)
				img.set_pixel(x, y, c)
				sum += c
		var avg := sum / float(w * h)
		var m := StandardMaterial3D.new()
		var tex := ImageTexture.create_from_image(img)
		m.albedo_texture = tex
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.emission_enabled = true
		m.emission = avg.lightened(0.3)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		return m)


func _glow_mat(c: Color, energy: float) -> Material:
	return mat("facade_glow_%s_%.1f" % [c.to_html(), energy], func():
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = energy
		return m)


## The rotunda: an eight-sided brick drum in front of the lobby, glass doors in
## its front face, windows round the top, a dome with a lantern on it, a
## chandelier inside. Its back face is the lobby's front wall (the opening in it).
func _rotunda() -> void:
	var c: Vector2 = drum.c
	var a: float = drum.a
	var H: float = drum.h
	var fw8 := 2.0 * a * tan(PI / 8.0)
	var layers := [[0.1, "drywall", _m.foyer_wall], [0.2, "brick", _m.brick]]
	var win := {sill = 2.0 * SH - 2.4, head = 2.0 * SH - 0.6}
	floor_y = 0.0
	# Front face: the doors, windows up high.
	var front_ops: Array = [{at = fw8 / 2.0, w = 1.9, kind = "door", door = {ballistic = "solid_door", color = Color(0.25, 0.22, 0.2), label = "front door", double = true}, head = DOOR_HEAD}]
	var ops_f: Array = []
	for o: Dictionary in front_ops:
		var d: Dictionary = o.door.duplicate()
		d.erase("double")
		ops_f.append({at = o.at - o.w / 4.0, w = o.w / 2.0, kind = "door", door = d, head = o.head})
		ops_f.append({at = o.at + o.w / 4.0, w = o.w / 2.0, kind = "door", door = d.duplicate(), head = o.head})
	wall(Vector2(c.x - fw8 / 2.0, c.y + a), Vector2(c.x + fw8 / 2.0, c.y + a), layers, -1.0, ops_f, H)
	box(Vector3(fw8 - 0.6, win.head - win.sill, 0.04), Vector3(c.x, (win.sill + win.head) / 2.0, c.y + a + 0.16), _m.kiosk_glass, "glass", 0.0, false)
	# The sides (along z), with tall windows.
	for s in [-1.0, 1.0]:
		wall(Vector2(c.x + s * a, c.y - fw8 / 2.0), Vector2(c.x + s * a, c.y + fw8 / 2.0), layers, -s, [{at = fw8 / 2.0, w = 1.2, kind = "window", sill = 1.0, head = 2.0 * SH - 0.6}], H)
	# The four diagonal faces.
	for i in [1, 3, 5, 7]:
		var th: float = PI / 4.0 * i
		var p := c + Vector2(sin(th), cos(th)) * (a - 0.15)
		box(Vector3(fw8 + 0.14, H, 0.3), Vector3(p.x, H / 2.0, p.y), _m.brick, "brick", rad_to_deg(th))
		var pi_ := c + Vector2(sin(th), cos(th)) * (a - 0.31)
		box(Vector3(fw8 - 0.1, H, 0.02), Vector3(pi_.x, H / 2.0, pi_.y), _m.foyer_wall, "drywall", rad_to_deg(th), false)
	# Over the lobby's roof, the back face carries on up.
	box(Vector3(fw8 + 0.14, H - 2.0 * SH - ROOF_T, 0.3), Vector3(c.x, 2.0 * SH + ROOF_T + (H - 2.0 * SH - ROOF_T) / 2.0, c.y - a + 0.15), _m.brick, "brick")
	# Floor, a band of stone at the top, the dome and its lantern.
	var fl := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = a / cos(PI / 8.0)
	cm.bottom_radius = cm.top_radius
	cm.height = 0.02
	cm.radial_segments = 8
	fl.mesh = cm
	fl.material_override = _m.lobby_carpet
	fl.position = Vector3(c.x, 0.012, c.y)
	fl.rotation.y = PI / 8.0
	add_child(fl)
	var band := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = a / cos(PI / 8.0) + 0.25
	bm.bottom_radius = bm.top_radius
	bm.height = 0.6
	bm.radial_segments = 8
	band.mesh = bm
	band.material_override = _m.ext_trim
	band.position = Vector3(c.x, H + 0.3, c.y)
	band.rotation.y = PI / 8.0
	add_child(band)
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = a / cos(PI / 8.0) + 0.1
	sm.height = sm.radius * 1.5
	sm.is_hemisphere = true
	sm.radial_segments = 24
	sm.rings = 8
	dome.mesh = sm
	dome.material_override = _m.dome
	dome.position = Vector3(c.x, H + 0.6, c.y)
	add_child(dome)
	var top := H + 0.6 + sm.height / 2.0
	cylinder(0.6, 1.4, Vector3(c.x, top + 0.6, c.y), _m.ext_trim, "concrete", false)
	var cap := MeshInstance3D.new()
	var capm := SphereMesh.new()
	capm.radius = 0.7
	capm.height = 0.7
	capm.is_hemisphere = true
	cap.mesh = capm
	cap.material_override = _m.dome
	cap.position = Vector3(c.x, top + 1.3, c.y)
	add_child(cap)
	# Inside: the dome's underside lit by a chandelier.
	var ceil_m := MeshInstance3D.new()
	var cmi := CylinderMesh.new()
	cmi.top_radius = a / cos(PI / 8.0)
	cmi.bottom_radius = cmi.top_radius
	cmi.height = 0.02
	cmi.radial_segments = 8
	ceil_m.mesh = cmi
	ceil_m.material_override = _m.foyer_ceiling
	ceil_m.position = Vector3(c.x, H - 0.02, c.y)
	ceil_m.rotation.y = PI / 8.0
	add_child(ceil_m)
	var l := OmniLight3D.new()
	l.position = Vector3(c.x, H - 2.6, c.y)
	l.light_color = Color(1.0, 0.9, 0.75)
	l.light_energy = 1.6
	l.omni_range = a * 2.2
	l.add_to_group(LightFixture.GROUP)
	add_child(l)
	var ch := Node3D.new()
	ch.position = Vector3(c.x, H - 0.02, c.y)
	add_child(ch)
	(_f as BankFurniture).chandelier(ch, 2.2)
	_label(theater_name, Vector3(c.x, H - 1.6, c.y + a + 0.25), 120, Color(1.0, 0.92, 0.75), 0.0, Color(0.6, 0.2, 0.1, 0.8))
	var cw := fw8 + 2.0
	box(Vector3(cw, 0.3, 2.2), Vector3(c.x, 3.2, c.y + a + 1.1), _m.black, "sheet_metal")


## The road sign by the lot: the name lit up over a letter board.
func _pylon(neon: Color) -> void:
	var px: float = _bounds.end.x - 3.0 if _rng.randf() < 0.5 else _bounds.position.x + 3.0
	var pz := front_line + 51.0
	var h := 7.5 if style != "marquee" else 5.0
	for s in [-1.0, 1.0]:
		cylinder(0.2, h, Vector3(px + s * 1.6, h / 2.0, pz), _m.black, "steel")
	box(Vector3(4.2, 1.6, 0.6), Vector3(px, h + 0.4, pz), _m.blade, "sheet_metal")
	for s in [-1.0, 1.0]:
		_label(theater_name if style == "marquee" else "%s %d" % [theater_name, screens], Vector3(px, h + 0.45, pz + s * 0.31), 90, neon, 0.0 if s > 0.0 else PI, Color(1, 1, 1, 0.7))
	box(Vector3(4.0, 1.4, 0.5), Vector3(px, h - 1.25, pz), _m.letter_board, "sheet_metal")
	var picks := _billboard()
	for s in [-1.0, 1.0]:
		_label("%s\n%s" % [picks[0], picks[1]], Vector3(px, h - 1.25, pz + s * 0.26), 44, Color(0.05, 0.05, 0.06), 0.0 if s > 0.0 else PI)


# ================================================================== site

func _ground() -> void:
	floor_y = 0.0
	var site := _bounds.merge(Rect2(_bounds.position.x, Z1, _bounds.size.x, (front_line - Z1) + 60.0)).grow(30.0)
	box(Vector3(site.size.x, 2.0, site.size.y), Vector3(site.get_center().x, -1.0, site.get_center().y), _m.lawn, "concrete")


func _lot() -> void:
	floor_y = 0.0
	var bx0 := _bounds.position.x
	var bx1 := _bounds.end.x
	box(Vector3(bx1 - bx0 + 4.0, 0.02, front_line - Z1 + 4.0), Vector3((bx0 + bx1) / 2.0, 0.01, (Z1 + front_line + 4.0) / 2.0), _m.concrete, "concrete", 0.0, false)
	lot_z = front_line + 4.0
	var depth := 44.0
	lot_rect = Rect2(bx0 - 2.0, lot_z, bx1 - bx0 + 4.0, depth)
	box(Vector3(lot_rect.size.x, 0.02, depth), Vector3(lot_rect.get_center().x, 0.0, lot_rect.get_center().y), _m.asphalt, "concrete", 0.0, false)
	box(Vector3(lot_rect.size.x, 0.12, 0.2), Vector3(lot_rect.get_center().x, 0.06, lot_z), flat("curb", Color(0.62, 0.62, 0.6)), "concrete", 0.0, false)
	var white := flat("stripe", Color(0.92, 0.92, 0.88))
	var yellow := flat("lane", Color(0.85, 0.7, 0.2))
	box(Vector3(lot_rect.size.x - 4.0, 0.005, 0.12), Vector3(lot_rect.get_center().x, 0.013, lot_z + 3.5), yellow, "concrete", 0.0, false)
	# Double rows of stalls with drive aisles between (the far aisle left open where you start).
	var rows := [[lot_z + 7.0, 1.0], [lot_z + 12.4, -1.0], [lot_z + 19.6, 1.0], [lot_z + 25.0, -1.0], [lot_z + 32.2, 1.0]]
	var sw := 2.75
	var n := int((lot_rect.size.x - 6.0) / sw)
	var x0 := lot_rect.get_center().x - n * sw / 2.0
	for row: Array in rows:
		var z0: float = row[0]
		for i in n + 1:
			box(Vector3(0.1, 0.005, 5.3), Vector3(x0 + i * sw, 0.013, z0 + 2.65), white, "concrete", 0.0, false)
		for i in n:
			if _rng.randf() < 0.4:
				var car := Node3D.new()
				car.position = Vector3(x0 + (i + 0.5) * sw + _rng.randf_range(-0.15, 0.15), 0.0, z0 + 2.65)
				car.rotation_degrees.y = (0.0 if row[1] > 0.0 else 180.0) + _rng.randf_range(-3.0, 3.0)
				add_child(car)
				_f.car(car, 0.0, 0.0)
	var pole := flat("pole", Color(0.35, 0.36, 0.37), 0.5, 0.5)
	for pz: float in [lot_z + 12.4, lot_z + 25.0]:
		var x := x0 + 8.0
		while x < x0 + n * sw - 4.0:
			cylinder(0.12, 9.0, Vector3(x, 4.5, pz), pole, "steel")
			box(Vector3(0.9, 0.2, 0.5), Vector3(x, 9.0, pz), pole, "steel", 0.0, false)
			x += 20.0


# ================================================================== materials

func _materials() -> void:
	super()
	var t := textures
	_m.lobby_carpet = t.pick_named("floors/carpet", ["lattice", "confetti", "diamond", "starburst"] if style == "marquee" else ["confetti", "arcade", "starburst"], [textured("lobby_carpet", img_noise(Color(0.15, 0.12, 0.3), 0.08, 32, 31), 1.8, 1.0)], _rng)
	_m.aud_carpet = t.pick_named("floors/carpet", ["cinema_plain"], [flat("aud_carpet", Color(0.16, 0.15, 0.17), 1.0)], _rng)
	_m.drapes = []
	_m.acoustic = []
	for f: String in t.files("walls"):
		var nm := f.get_file().to_lower()
		if nm.begins_with("drape_"):
			_m.drapes.append(t.material_for(f, "walls"))
		elif nm.begins_with("acoustic_"):
			_m.acoustic.append(t.material_for(f, "walls"))
	if _m.drapes.is_empty():
		_m.drapes = [flat("drape_red_flat", Color(0.5, 0.06, 0.08), 0.95)]
	if _m.acoustic.is_empty():
		_m.acoustic = [flat("acoustic_flat", Color(0.18, 0.18, 0.2), 0.95)]
	_m.aud_ceiling = flat("aud_ceiling", Color(0.03, 0.03, 0.035), 1.0)
	_m.foyer_ceiling = flat("foyer_ceiling", Color(0.12, 0.12, 0.14), 0.9)
	_m.cove = _glow_mat((_f as TheaterFurniture).neon_cols[_rng.randi() % 6], 2.2)
	var feature := [Color(0.36, 0.16, 0.5), Color(0.16, 0.22, 0.48), Color(0.55, 0.1, 0.12), Color(0.3, 0.3, 0.33), Color(0.08, 0.36, 0.4)]
	var fc: Color = feature[_rng.randi() % feature.size()]
	_m.foyer_wall = flat("foyer_wall_%s" % fc.to_html(), fc, 0.8)
	_m.corridor_wall = _m.foyer_wall if _rng.randf() < 0.5 else flat("corridor_wall_%s" % fc.darkened(0.3).to_html(), fc.darkened(0.3), 0.8)
	# The theater's lobby finishes (make_theater_textures.py), on their own dice so the
	# layout rolls stay the same: deco panels, deco wallpaper, velvet, dark slats or
	# glossy black on the lobby walls; terrazzo or polished concrete under foot in a
	# multiplex now and then; a coffered or acoustic lobby ceiling; stars over the seats.
	var look := RandomNumberGenerator.new()
	look.seed = layout_seed * 137 + 29
	if look.randf() < 0.65:
		_m.foyer_wall = t.pick_named("walls", ["deco_", "velvet_", "lobby_"], [_m.foyer_wall], look)
		if look.randf() < 0.5:
			_m.corridor_wall = _m.foyer_wall
	if look.randf() < 0.35:
		_m.lobby_carpet = t.pick_named("floors/terrazzo", ["theater_terrazzo"], [_m.lobby_carpet], look) if look.randf() < 0.7 \
			else t.pick_named("floors/tile", ["polished_concrete", "theater_checker", "theater_penny"], [_m.lobby_carpet], look)
	if look.randf() < 0.5:
		_m.foyer_ceiling = t.pick_named("ceilings", ["coffer", "acoustic_black"], [_m.foyer_ceiling], look)
	if look.randf() < 0.3:
		_m.aud_ceiling = t.pick_named("ceilings", ["starfield"], [_m.aud_ceiling], look)
	_m.booth_wall = t.pick_named("walls", ["cmu_white", "cmu_grey", "cmu_ivory"], [_paints[0]], _rng)
	_m.booth_floor = _m.vct
	_m.sealed = flat("sealed_concrete", Color(0.55, 0.55, 0.53), 0.5)
	_m.black = flat("theater_black", Color(0.03, 0.03, 0.035), 0.8)
	_m.rail_black = flat("rail_black", Color(0.08, 0.08, 0.09), 0.4, 0.5)
	_m.seat_frame = flat("seat_frame", Color(0.06, 0.06, 0.07), 0.5, 0.2)
	_m.seat_fabrics = []
	for c: Color in [Color(0.5, 0.05, 0.08), Color(0.12, 0.16, 0.38), Color(0.22, 0.22, 0.25), Color(0.38, 0.08, 0.16)]:
		_m.seat_fabrics.append(flat("seat_fabric_%s" % c.to_html(), c, 0.95))
	_m.leathers = []
	for c: Color in [Color(0.55, 0.06, 0.06), Color(0.07, 0.07, 0.08), Color(0.3, 0.16, 0.1)]:
		_m.leathers.append(flat("leather_%s" % c.to_html(), c, 0.45))
	_m.screens = []
	for i in 4:
		_m.screens.append(_screen_picture(i))
	_m.beam = mat("projector_beam", func():
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		m.albedo_color = Color(0.55, 0.6, 0.75, 0.022)
		m.no_depth_test = false
		return m)
	_m.port_glass = flat("port_glass", Color(0.05, 0.06, 0.08), 0.05, 0.4)
	_m.lens = _glow_mat(Color(0.9, 0.95, 1.0), 4.0)
	_m.step_glow = _glow_mat(Color(1.0, 0.8, 0.45), 1.6)
	_m.can_glow = _glow_mat(Color(1.0, 0.9, 0.75), 1.4)
	_m.sconce = _glow_mat(Color(1.0, 0.75, 0.45), 1.2)
	_m.bulbs = _glow_mat(Color(1.0, 0.9, 0.6), 3.0)
	_m.letter_board = _glow_mat(Color(0.95, 0.95, 0.9), 0.9)
	_m.blade = flat("blade_red", [Color(0.5, 0.05, 0.05), Color(0.1, 0.1, 0.12), Color(0.12, 0.2, 0.35)][_rng.randi() % 3], 0.5, 0.3)
	_m.kiosk_glass = mat("kiosk_glass", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.6, 0.75, 0.85, 0.3)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.05
		return m)
	_m.dome = flat("dome_copper", [Color(0.35, 0.6, 0.52), Color(0.85, 0.85, 0.82), Color(0.6, 0.35, 0.2)][_rng.randi() % 3], 0.5, 0.3)
	_m.ext_trim = flat("ext_trim", Color(0.88, 0.86, 0.8), 0.7)
	match style:
		"multiplex":
			_m.ext_main = t.pick("exterior/stucco", [flat("eifs_grey", Color(0.8, 0.8, 0.78), 0.9)], _rng)
			_m.blocks = []
			for c: Color in [Color(0.42, 0.16, 0.55), Color(0.95, 0.72, 0.12), Color(0.78, 0.12, 0.12), Color(0.08, 0.48, 0.55), Color(0.92, 0.42, 0.1)]:
				_m.blocks.append(flat("eifs_%s" % c.to_html(), c, 0.85))
			_m.tower = _m.blocks[_rng.randi() % _m.blocks.size()]
		"strip":
			_m.ext_main = t.pick_named("exterior/stucco", ["tan", "cream"], [flat("eifs_tan", Color(0.78, 0.68, 0.52), 0.9)], _rng)
	_paints = []
	for c: Color in [Color(0.88, 0.86, 0.8), Color(0.82, 0.83, 0.82), Color(0.86, 0.82, 0.74), Color(0.78, 0.82, 0.86)]:
		_paints.append(flat("theater_paint_%s" % c.to_html(), c, 0.85))
	_m.hall_paint = _paints[0]


# ================================================================== furniture

func _furnish_room(r: Dictionary) -> void:
	match r.kind:
		"corridor":
			if r.get("booth", false):
				_booth(r)
			else:
				_theater_corridor(r)
		"foyer": _lobby_room(r)
		"cinema": _cinema_room(r)
		"house_rear":
			_place(r, "trash_cabinet", 0.6, 0.45, {sides = ["zmax"]})
			_place(r, "standee", 0.9, 0.5, {sides = ["zmax"]})
			_hang_on(r, "zmax", "exit_sign", 0.4, (r.x0 + r.x1) / 2.0, [], true)
		"balcony":
			_hang_on(r, "zmax", "exit_sign", 0.4, r.x0 + 2.0, [], true)
			_hang_on(r, "zmax", "exit_sign", 0.4, r.x1 - 2.0, [], true)
		"restroom": _restroom(r)
		"party_room": _party_room(r)
		"office": _manager_office(r)
		"break_room": _lounge(r)
		"stock": _stock(r)
		"storage": _closet(r)


func _tf() -> TheaterFurniture:
	return _f as TheaterFurniture


func _theater_corridor(r: Dictionary) -> void:
	if r.has("link"):
		return          # the way through to the back block: bare
	# Each auditorium's number over its door, poster cases between the doors.
	for c: Dictionary in cinemas:
		if c.get("hall", plan[0]) != r:
			continue
		var side := "zmax" if c.z0 > 0.0 else "zmin"
		_hang_on(r, side, "screen_number", 1.0, c.pass_x, [c.num, Color(1, 1, 1), String(film_in(int(c.num)).get("title", ""))], true)
	for side in ["xmin", "xmax"]:
		if not _doors_on(r, side).is_empty():
			_hang_on(r, side, "exit_sign", 0.4, 0.0, [], true)
	for side: String in ["zmin", "zmax"]:
		for run: Vector2 in _runs(r, side, 0.6):
			var x := run.x + 1.0
			while x < run.y - 0.6:
				_hang_on(r, side, "poster_case", 0.7, x)
				x += _rng.randf_range(3.5, 6.0)
	var x2: float = r.x0 + _rng.randf_range(4.0, 8.0)
	while x2 < r.x1 - 3.0:
		_place(r, "trash_cabinet", 0.6, 0.45, {at = Rect2(x2 - 0.3, r.z0 + 0.1, 0.6, 0.45), rot = 0.0, tries = 1})
		x2 += _rng.randf_range(14.0, 22.0)
	for _t in 3:
		if _hang_on(r, "zmin" if _rng.randf() < 0.5 else "zmax", "fire_extinguisher", 0.35, _rng.randf_range(r.x0 + 2.0, r.x1 - 2.0)):
			break


## The projection booth: a projector at each port, server racks, the old film platters.
func _booth(r: Dictionary) -> void:
	if r.has("link"):
		return
	for c: Dictionary in cinemas:
		if not c.has("port") or c.get("booth_room", main_booth) != r:
			continue
		var side := "zmax" if c.z0 > 0.0 else "zmin"
		var px: float = c.port.x
		var rect := _against(r, side, px - 0.4, px + 0.4, 0.95)
		_place(r, "projector", 0.8, 0.95, {at = rect, rot = fmod(ROT[side] + 180.0, 360.0), tries = 1})
		_place(r, "server_rack", 0.6, 0.8, {at = _against(r, side, px + 0.7, px + 1.3, 0.8), rot = ROT[side], tries = 1})
	if style == "marquee" or style == "strip" or _rng.randf() < 0.4:
		for i in 2:
			_place(r, "film_platter", 1.3, 1.3, {sides = ["zmin", "zmax"]})
		_place(r, "film_cans", 0.8, 0.5, {sides = ["zmin", "zmax"]})
	_place(r, "workbench", 1.8, 0.7, {sides = ["zmin", "zmax"]})
	_place(r, "shelving", 1.2, 0.45, {sides = ["zmin", "zmax"], tall = true})
	_place(r, "boxes", 0.6, 0.5)
	for side in ["xmin", "xmax"]:
		_hang_on(r, side, "fire_extinguisher", 0.35, 0.8)


func _cinema_room(r: Dictionary) -> void:
	if r.has("grand"):
		for side: String in ["xmin", "xmax"]:
			_hang_on(r, side, "exit_sign", 0.4, r.z0 + STAGE_D + 2.6, [], true)
		return
	var back := "zmin" if r.z0 > 0.0 else "zmax"
	var screen_side := _opposite(back)
	_hang_on(r, back, "exit_sign", 0.4, r.pass_x, [], true)
	_hang_on(r, screen_side, "exit_sign", 0.4, r.pass_x, [], true)


func _lobby_room(r: Dictionary) -> void:
	var tf := _tf()
	var cx: float = (r.x0 + r.x1) / 2.0
	# The concession stand: the back counter against the wall, the front counter
	# with the candy case 2 m out, the ends closed off. Menu boards over the back.
	if concession_at == "back":
		var sx0 := stand.position.x
		var sx1 := stand.end.x
		var bz: float = r.z0 + 0.1
		_place(r, "concession_back", sx1 - sx0, 0.7, {at = Rect2(sx0, bz, sx1 - sx0, 0.7), rot = 0.0, tries = 1})
		_place(r, "concession_front", sx1 - sx0 - 0.2, 0.75, {at = Rect2(sx0 + 0.1, bz + 1.95, sx1 - sx0 - 0.2, 0.75), rot = 0.0, tries = 1})
		for ex: float in [sx0, sx1 - 0.15]:
			_place(r, "counter_end", 1.25, 0.15, {at = Rect2(ex, bz + 0.7, 0.15, 1.25), rot = 90.0, tries = 1})
		_hang_on(r, "zmin", "menu_board", sx1 - sx0 - 0.4, (sx0 + sx1) / 2.0, [], true)
		r.items.append(Rect2(sx0, bz, sx1 - sx0, 2.7))
		# The ticket taker at the opening by the stand, stanchions to it.
		var opens: Array = r.openings.filter(func(o): return o.side == "zmin" and o.kind == "open")
		if not opens.is_empty():
			var o: Dictionary = opens[_rng.randi() % opens.size()]
			_place(r, "ticket_podium", 0.6, 0.5, {at = Rect2(o.c - o.w / 2.0 - 0.1, r.z0 + 1.6, 0.6, 0.5), rot = 180.0, tries = 1})
	else:
		var side := "xmax" if stand.position.x > cx else "xmin"
		var sz0 := stand.position.y
		var sz1 := stand.end.y
		var wx: float = r.x1 - 0.1 - 0.7 if side == "xmax" else r.x0 + 0.1
		_place(r, "concession_back", sz1 - sz0, 0.7, {at = Rect2(wx, sz0, 0.7, sz1 - sz0), rot = ROT[side], tries = 1})
		var fx: float = wx - 1.25 - 0.75 if side == "xmax" else wx + 0.7 + 1.25
		_place(r, "concession_front", sz1 - sz0 - 0.2, 0.75, {at = Rect2(fx, sz0 + 0.1, 0.75, sz1 - sz0 - 0.2), rot = ROT[side], tries = 1})
		for ez: float in [sz0, sz1 - 0.15]:
			var ex0: float = minf(wx, fx) + (0.7 if side == "xmin" else 0.75)
			_place(r, "counter_end", 1.25, 0.15, {at = Rect2(ex0, ez, 1.25, 0.15), rot = 0.0, tries = 1})
		_hang_on(r, side, "menu_board", sz1 - sz0 - 0.4, (sz0 + sz1) / 2.0, [], true)
		r.items.append(Rect2(minf(wx, fx), sz0, 2.7, sz1 - sz0))
		var opens: Array = r.openings.filter(func(o): return o.side == "zmin" and o.kind == "open")
		if not opens.is_empty():
			var o: Dictionary = opens[0]
			_place(r, "ticket_podium", 0.6, 0.5, {at = Rect2(o.c + o.w / 2.0 - 0.3, r.z0 + 1.5, 0.6, 0.5), rot = 180.0, tries = 1})
			_place(r, "stanchions", minf(4.0, o.w + 1.0), 0.15, {at = Rect2(o.c - minf(4.0, o.w + 1.0) / 2.0, r.z0 + 3.2, minf(4.0, o.w + 1.0), 0.15), rot = 0.0, tries = 1})
	# The box office by the doors: a counter out from a side wall (kiosks in a multiplex).
	var free_side := "xmin" if (concession_at == "side" and stand.position.x > cx) or (concession_at == "back" and _rng.randf() < 0.5) else "xmax"
	var bw := minf(4.2, (r.z1 - r.z0) * 0.3)
	var bz0: float = r.z1 - 2.5 - bw
	var bx: float = r.x0 + 0.1 + 1.6 if free_side == "xmin" else r.x1 - 0.1 - 1.6 - COUNTER_D
	if style == "marquee" or style == "strip" or _rng.randf() < 0.5:
		_place(r, "teller_counter", bw, COUNTER_D, {at = Rect2(bx, bz0, COUNTER_D, bw), rot = ROT[free_side], tries = 1, args = [false, false]})
		var gap: float = 1.6
		for ez: float in [bz0 - 0.15, bz0 + bw]:
			var ex0: float = r.x0 + 0.1 if free_side == "xmin" else bx + COUNTER_D
			_place(r, "counter_end", gap, 0.15, {at = Rect2(ex0, ez, gap, 0.15), rot = 0.0, tries = 1})
		r.items.append(Rect2(minf(bx, r.x0 + 0.1) if free_side == "xmin" else bx, bz0 - 0.15, 1.6 + COUNTER_D, bw + 0.3))
		_place(r, "stanchions", minf(3.0, bw), 0.15, {at = Rect2(bx + (1.6 if free_side == "xmin" else -1.6), bz0, 0.15, minf(3.0, bw)), rot = 90.0, tries = 1})
	else:
		for i in _rng.randi_range(2, 4):
			_place(r, "ticket_kiosk", 0.7, 0.55, {sides = [free_side, "zmax"]})
	# Pic'n'Mix, the arcade, poster cases and standees, seats and tables, the neon.
	var walls_left: Array = ["xmin", "xmax"]
	if concession_at == "side":
		walls_left.erase("xmax" if stand.position.x > cx else "xmin")
	_place(r, "pick_n_mix", minf(3.0, (r.z1 - r.z0) * 0.25), 0.65, {sides = walls_left, tall = true})
	if style != "marquee":
		for i in _rng.randi_range(2, 4):
			_place(r, "arcade_cabinet", 0.7, 0.85, {sides = walls_left, tall = true})
		_place(r, "claw_machine", 0.95, 0.95, {sides = walls_left, tall = true})
	for i in _rng.randi_range(2, 3):
		_place(r, "standee", 0.9, 0.5)
	for i in _rng.randi_range(1, 2):
		_place(r, "lobby_seats", 2.3, 0.8, {sides = walls_left + ["zmax"]})
	for i in _rng.randi_range(1, 3):
		_place(r, "high_top", 0.8, 0.8, {center = true})
	_place(r, "trash_cabinet", 0.6, 0.45, {sides = ["zmax", "xmin", "xmax"]})
	_place(r, "trash_cabinet", 0.6, 0.45, {sides = ["zmin", "xmin", "xmax"]})
	for side: String in walls_left:
		var sp := _side_span(r, side)
		var t := sp.x + 1.5
		while t < sp.y - 1.0:
			_hang_on(r, side, "poster_case", 0.7, t)
			t += _rng.randf_range(2.5, 4.0)
		_hang_on(r, side, "neon_art", 3.0, (sp.x + sp.y) / 2.0, [], true)
	if concession_at == "back":
		var fsp := _side_span(r, "zmin")
		_hang_on(r, "zmin", "neon_art", 2.5, (fsp.x + stand.position.x) / 2.0, [], true)
	_place(r, "plant", 0.5, 0.5, {sides = ["zmax"], corner = true})
	_place(r, "plant", 0.5, 0.5, {sides = ["zmax"], corner = true})
	var zsp := _side_span(r, "zmax")
	for t: float in [zsp.x + 0.6, zsp.y - 0.6]:
		_hang_on(r, "zmax", "security_camera", 0.3, t)
	_hang_on(r, "zmin", "exit_sign", 0.4, cx, [], true)


func _party_room(r: Dictionary) -> void:
	var tables := maxi(1, int((r.x1 - r.x0) / 2.6))
	for i in tables:
		_place(r, "round_table", 1.6, 1.6, {center = true})
	_place(r, "counter", 2.4, 0.65, {args = [true, true]})
	_place(r, "fridge", 0.8, 0.75, {tall = true})
	_hang(r, "wall_tv", 0.6)
	for i in 2:
		_hang(r, "poster_case", 0.7)
	_place(r, "trash_cabinet", 0.6, 0.45, {corner = true})


func _manager_office(r: Dictionary) -> void:
	var board: String = _board_side(r, ["xmin", "xmax", "zmin", "zmax"])
	_place(r, "executive_desk", minf(1.6, _across_len(r, board) - 1.4), 2.4, {sides = [board]})
	_place(r, "office_safe", 0.7, 0.65, {corner = true})
	_place(r, "filing_cabinet", 0.5, 0.65, {tall = true})
	_place(r, "filing_cabinet", 0.5, 0.65, {tall = true})
	_place(r, "cash_cart", 0.9, 0.6)
	_place(r, "server_rack", 0.6, 0.8, {tall = true})
	_place(r, "boxes", 0.6, 0.5)
	_hang(r, "poster_case", 0.7)
	_hang(r, "bulletin_board", 1.2)


func _stock(r: Dictionary) -> void:
	var board: String = _board_side(r, ["xmin", "xmax", "zmin", "zmax"])
	_grid_of(r, board, "shelving", 1.2, 0.45, 1.3, 1.8, 1.2, 1.4, 0.8)
	for i in 4:
		_place(r, "boxes", 0.6, 0.5)
	if r.name.begins_with("Concession"):
		_place(r, "chest_freezer", 1.2, 0.7)
		_place(r, "popcorn_cart", 0.8, 0.6)


# ================================================================== occupants

func _spawn_enemies() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed * 7 + 9
	var n := clampi(5 + roundi(screens * 0.6) + rng.randi_range(-1, 1) + (3 if not grand.is_empty() else 0), 6, 16)
	var cands: Array = plan.filter(func(r): return r.kind not in ["stair", "storage"] and r.spots.size() > 4)
	_shuffle(cands, rng)
	# Someone watches the doors from the lobby, someone's up in the booth.
	for k: String in (["booth", "balcony", "foyer"] if not grand.is_empty() else ["booth", "foyer"]):
		for r: Dictionary in cands:
			if (k == "booth" and r.get("booth", false)) or r.kind == k:
				cands.erase(r)
				cands.insert(0, r)
				break
	var knives := 1 if n >= 9 else 0
	for i in n:
		var r: Dictionary = cands[i % cands.size()]
		var spots: Array = r.spots
		var at: Vector3 = spots[rng.randi() % spots.size()] + Vector3(0, 0.05, 0)
		var look := Vector3((r.x0 + r.x1) / 2.0, at.y, (r.z0 + r.z1) / 2.0)
		var doors: Array = r.openings.filter(func(o): return o.kind != "window")
		if not doors.is_empty():
			look = _opening_point(r, doors[rng.randi() % doors.size()]) + Vector3(0, at.y, 0)
		if r.kind == "foyer":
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
