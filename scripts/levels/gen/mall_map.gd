class_name MallMap
extends SchoolMap
## A generated enclosed shopping mall, different every load: the classic
## "dumbbell" plan, a department store anchor at each end of a long concourse
## lined with stores, a center court in the middle (the main entrance off the
## parking lot in front of it, the food court behind it), service corridors
## behind both rows of stores. One or two levels: a two-level mall has open
## walkways along both sides of the concourse over a void with glass railings,
## a ring of walkway round the court, a pair of escalators and stairs up, and
## skylights over it all; a one-level mall has a tall concourse with clerestory
## windows and a skylight down the middle. Three kinds of building: a 1980s
## mall (white panels, an arched truss over the doors), a modern one (stone
## and a glass front) or a stucco one (tan with a brown cap and brick piers).
## A parking lot out front where you start. 8-18 occupants.
##
## Plan (x along the concourse, +z toward the parking lot):
##   anchors     x < X0 and x > X1, deeper than the mall, 1 or 2 floors
##   front row   z in [CW/2, ZF]        stores (the entrance at the court)
##   front svc   z in [ZF, Z1]          service corridor, exit doors outside
##   concourse   z in [-CW/2, CW/2]     wings either side of the court; court
##                                      z in [-CD/2, CD/2], wider than the wings
##   back row    z in [ZB, -CW/2]       stores, a service bay in each wing
##                                      (restrooms, the stair or the office),
##                                      the food court behind the court
##   back svc    z in [Z0, ZB]          service corridor
## Or a racetrack: two concourses round islands of stores back to back, cross concourses at
## the ends and the court through the middle, a service corridor down the inside of each
## island. Or a village: the same kind of plan out of doors, a street of shops under the sky
## with awnings, trees and lamp posts, and open passages through both rows out to the lot.
## Sizes from mall design guides and tenant criteria: concourse 30-40 ft,
## inline stores 20-40 ft wide and 40-60 ft deep, storefront glass 10 ft,
## anchors 100-150 ft, escalators at 30 degrees, food court seating at the
## court where the walks meet.

const MALL_ID := "mall"
const SCW := 2.4                 ## Service corridor, 8 ft.
const ESC_W := 1.2               ## Escalator, 40 in step plus balustrades.
const ESC_RUN := SH / 0.5774     ## Horizontal run at 30 degrees.
const STYLES := ["classic", "modern", "stucco"]
const NAMES := ["WILLOW CREEK", "LAKEVIEW", "FAIRVIEW", "CEDAR RIDGE", "MILLBROOK", "SUMMIT PLACE", "HARBOR POINTE", "MAPLE GROVE", "RIVER OAKS", "PINE HOLLOW"]
const ANCHORS := ["HARTWELL'S", "BRADLEY & CO", "MERIDIAN", "STERLING", "LAWSON'S", "PARKER & VANE", "WHITFIELD'S", "ROWAN",
	"CALLOWAY'S", "DUNMORE", "ASHBY & KING", "FENWICK'S", "HOLLIS", "MARCHETTI", "GRANGER BROS", "KESSLER'S"]
## Store names (all made up), by what the store sells.
const SHOPS := {
	apparel = ["THREADS", "URBAN LOOM", "NORTH & PINE", "STITCH", "BLUE DENIM CO", "MODA", "COTTON LANE", "HEMLINE", "WOVEN", "SEAMS", "OAK & IVY"],
	shoes = ["SOLE CITY", "STEP UP", "KICKS", "HEEL & TOE", "LACED", "STRIDE"],
	electronics = ["GADGET HUB", "CIRCUIT", "PIXEL", "VOLT", "OHM", "MEGAHERTZ"],
	jewelry = ["GOLD & CO", "FACETS", "LUSTRE", "KARAT", "SOLITAIRE"],
	books = ["PAGE TURNER", "BOOKWORM", "CHAPTERS & CO", "DOG-EARED", "THE READING NOOK"],
	toys = ["TOY BOX", "FUN FACTORY", "PLAYTIME", "WIND-UP", "MARBLES"],
	sporting = ["PRO SPORTS", "OUTFITTERS", "FIELD & STREAM CO", "TEAM LOCKER", "SUMMIT GEAR"],
	food = ["PRETZEL TWIST", "SWEET SPOT", "BEAN THERE", "CINNA-ROLL", "SCOOPS", "DAILY GRIND", "COOKIE JAR"],
	salon = ["CUT & STYLE", "SHEAR BLISS", "GLOSS", "MANE STREET", "NAIL IT"],
	games = ["GAME ZONE", "LEVEL UP", "ARCADIA", "EXTRA LIFE", "PLAYER ONE"],
	pharmacy = ["CORNER DRUG", "WELLWAY PHARMACY", "MEDI-MART", "APOTHECARY", "GREENLEAF DRUG"],
	music = ["VINYL VAULT", "B-SIDE", "RECORD ROOM", "SOUND WAVE", "THE GROOVE"],
	phones = ["CELL ZONE", "TALK MORE", "SIGNAL", "WAVELENGTH", "FIVE BARS"],
	pets = ["PET PALACE", "PAWS & CLAWS", "FIN & FEATHER", "WAGGING TAILS"],
	optical = ["CLEAR VIEW", "SPECTACLES", "EYE SPY", "20/20 OPTICAL", "FOCUS"],
	beauty = ["BLUSH & BLOOM", "VELVET", "PETAL", "LUXE BEAUTY", "SCENT & CO"],
	home = ["HEARTH & HOME", "WICK & CO", "NESTING", "HOMEWARD", "LINEN & LAMP"],
	kids = ["LITTLE ONES", "TINY THREADS", "KID CITY", "SPROUTS"],
	hats = ["TOP HAT", "CAP CITY", "SHADE SHACK", "HAT TRICK"],
	candy = ["CANDY CORNER", "GUMDROP", "TAFFY TOWN", "SUGAR SHACK", "LOLLIPOP"],
	formal = ["BLACK TIE", "VOWS BRIDAL", "DAPPER", "ALWAYS & FOREVER", "TUX & TAILS"],
	photo = ["PICTURE PERFECT", "SNAPSHOT", "SMILE STUDIO", "SAY CHEESE"],
	vacant = ["COMING SOON", "FOR LEASE"],
}
## Kinds that need a wider store (at least 5 m) for their fixtures.
const WIDE_SHOPS := ["sporting", "games", "books", "pets", "formal", "home", "photo"]
const FOODS := ["WOK EXPRESS", "PIZZA PLACE", "BURGER BARN", "TACO STOP", "CAJUN GRILL", "SUBS & MORE", "SMOOTHIE BAR", "TERIYAKI", "GYRO KING",
	"CURRY HOUSE", "NOODLE BOX", "HOT DOG HUT", "PHILLY STEAKS", "SUSHI ROLL", "FRO-YO", "CHICKEN COOP", "BAGEL BAR", "CREPE CAFE", "BBQ PIT"]
const OPEN := ["concourse", "court", "walk", "entrance"]

var style := "classic"
var mall_name := ""
var CWm := 10.0                  ## Concourse width.
var wk := 0.0                    ## Walkway width each side (two levels).
var cut := 5.0                   ## How far the court reaches into the rows.
var court := Rect2()             ## The court's footprint.
var court_wc := 3.4              ## Walkway round the court upstairs.
var ZF := 0.0                    ## Front stores' back wall (service corridor beyond).
var ZB := 0.0
var anchors: Array = []          ## Anchor rooms (both floors).
var stores: Array = []           ## Inline stores (both floors).
var food_court: Dictionary = {}
var escalators: Array = []       ## {x0, x1, z, up} each (two levels).
var village := false             ## Open air: the concourse is a street.
var front_line := 0.0
## The T: a third concourse back from the court, {hw, dw, length, depth} or {} (own dice).
var tee := {}
var xmas := false
var anchor3 := false        ## A third anchor behind the court.
var _shop_names := {}
var _rail_gaps: Array = []       ## {axis, c, lo, hi, band} spans the escalators come through.


func build() -> void:
	storey_h = SH
	batch_band = SH
	if batch_cell == 5.0:
		batch_cell = 10.0
	nav_cell = 0.15
	_rng.seed = layout_seed
	clear_text = "MALL CLEAR"
	if textures == null:
		textures = TexturePool.new(MALL_ID, TexturePool.DEFAULT_ROOT, ["school", "bank", "theater"])
	style = STYLES[_rng.randi() % STYLES.size()]
	floors = 2 if _rng.randf() < 0.55 else 1
	plan_type = roll_plan()
	village = plan_type == "village"
	if plan_type != "block":
		floors = 1
	ground_y = 0.0
	var deco := RandomNumberGenerator.new()
	deco.seed = layout_seed * 31 + 7
	# The Christmas tree in the court: 1 mall in 5 (the user's call), any time of year.
	xmas = deco.randf() < 0.2
	_f = MallFurniture.new(self, _rng)
	_environment()
	_materials()
	_f.set("flag_mat", _m.flag)
	await _step(0.02, "Planning the mall")
	_plan()
	_resolve_connections()
	_make_pieces()
	_exterior_openings()
	await _step(0.06, "Building walls")
	await _build_walls()
	await _step(0.32, "Floors, skylights and lights")
	_build_finishes()
	await _step(0.4, "Escalators, stairs and storefronts")
	_build_stairs()
	_build_specials()
	await _step(0.46, "Grounds and parking lot")
	_ground()
	_lot()
	await _step(0.5, "Stocking the stores")
	await _furnish_all()
	floor_y = 0.0
	var site := _bounds.merge(lot_rect)
	nav_aabb = AABB(Vector3(site.position.x - 6.0, -1.0, site.position.y - 6.0), Vector3(site.size.x + 12.0, floors * SH + 9.0, site.size.y + 8.0))
	player_start = Vector3(entry.x, 0.05, lot_rect.end.y - 3.0)
	player_yaw = 0.0
	look_target = entry + Vector3(0, 1.5, 0)
	summary = "%s, %d level%s, %d stores%s" % [style, floors, "s" if floors > 1 else "", room_total, ", T-shaped" if not tee.is_empty() else ""]
	summary += String({racetrack = ", a racetrack round islands of stores", village = ", an open-air street"}.get(plan_type, ""))
	label3d("MALL  #%d\n%s" % [layout_seed, summary], Vector3(entry.x, 3.8, front_line + 1.5), 40)


# ================================================================== plan

func _widths(total: float, wmin: float, wmax: float) -> Array:
	var out: Array = []
	var left := total
	while left > wmax:
		var w := _rng.randf_range(wmin, wmax)
		if left - w < wmin:
			w = left - wmin
		out.append(w)
		left -= w
	if left > 0.01:
		if left < wmin * 0.6 and not out.is_empty():
			out[out.size() - 1] += left
		else:
			out.append(left)
	_shuffle(out)
	return out


func _shop_kind() -> String:
	var bag := ["apparel", "apparel", "apparel", "apparel", "apparel", "shoes", "shoes", "electronics", "jewelry", "books", "toys",
		"sporting", "food", "food", "salon", "games", "vacant", "pharmacy", "music", "phones", "pets", "optical", "beauty", "beauty",
		"home", "kids", "hats", "candy", "formal", "photo"]
	return bag[_rng.randi() % bag.size()]


const MALL_PLANS := {block = 50, racetrack = 26, village = 24}
const PASSAGE := 5.0             ## An open-air passage through a row of shops, 16 ft.


func roll_plan() -> String:
	return _roll_plan(MALL_PLANS, "mall plan")


func _plan() -> void:
	has = {gym = false, auditorium = false, cafeteria = false, pool = false, lockers = false}
	atrium = false
	_mirror = false
	if plan_type == "racetrack":
		_plan_racetrack()
		return
	var two := floors == 2
	CWm = _rng.randf_range(10.5, 13.0) if two else _rng.randf_range(9.0, 11.5)
	if village:
		CWm += 2.5                   # a street's wider
	wk = _rng.randf_range(3.0, 3.5) if two else 0.0
	var DF := _rng.randf_range(12.5, 17.0)
	var DB := _rng.randf_range(12.5, 17.0)
	cut = _rng.randf_range(4.5, minf(6.0, minf(DF, DB) - 6.0))
	court_wc = 3.4
	var CRT := _rng.randf_range(18.0, 25.0)
	var EW := minf(_rng.randf_range(8.0, 12.0), CRT - 6.0)
	var WL := _rng.randf_range(22.0, 44.0)
	var WR := _rng.randf_range(22.0, 44.0)
	if village:
		WL += 10.0                   # room for the passages and a good row of shops
		WR += 10.0
	ZF = CWm / 2.0 + DF
	Z1 = ZF + SCW
	ZB = -CWm / 2.0 - DB
	Z0 = ZB - SCW
	var CD := CWm + 2.0 * cut
	X0 = -CRT / 2.0 - WL
	X1 = CRT / 2.0 + WR
	court = Rect2(-CRT / 2.0, -CD / 2.0, CRT, CD)
	var cx0 := court.position.x
	var cx1 := court.end.x
	var e0 := -EW / 2.0
	var e1 := EW / 2.0
	# The concourse: wings and the court on the ground floor.
	var wl := _room_of("West concourse", "concourse", 0, X0, cx0, -CWm / 2.0, CWm / 2.0, 1 if two else 2)
	var wr := _room_of("East concourse", "concourse", 0, cx1, X1, -CWm / 2.0, CWm / 2.0, 1 if two else 2)
	var ct := _room_of("Center court", "court", 0, cx0, cx1, court.position.y, court.end.y, 1 if two else 2)
	var ent := _room_of("Entrance", "entrance", 0, e0, e1, court.end.y, Z1, 2)
	var wings := [wl, wr]
	var walks := {}
	if two:
		var v := CWm / 2.0 - wk
		for w: Dictionary in wings:
			var tag := "West" if w == wl else "East"
			walks[tag + "f"] = _room_of("%s walkway (north)" % tag, "walk", 1, w.x0, w.x1, v, CWm / 2.0)
			walks[tag + "b"] = _room_of("%s walkway (south)" % tag, "walk", 1, w.x0, w.x1, -CWm / 2.0, -v)
			_room_of("%s void" % tag, "void", 1, w.x0, w.x1, -v, v)
		var wc := court_wc
		walks.cf = _room_of("Court walkway (north)", "walk", 1, cx0, cx1, court.end.y - wc, court.end.y)
		walks.cb = _room_of("Court walkway (south)", "walk", 1, cx0, cx1, court.position.y, court.position.y + wc)
		walks.cl = _room_of("Court walkway (west)", "walk", 1, cx0, cx0 + wc, court.position.y + wc, court.end.y - wc)
		walks.cr = _room_of("Court walkway (east)", "walk", 1, cx1 - wc, cx1, court.position.y + wc, court.end.y - wc)
		_room_of("Court void", "void", 1, cx0 + wc, cx1 - wc, court.position.y + wc, court.end.y - wc)
		_rail_gaps.append({axis = "x", c = cx1 - wc, lo = -(ESC_W + 0.3) - 0.2, hi = ESC_W + 0.3 + 0.2, band = 1})
	# Layout rolls: a third anchor behind the court (the food court moves into a
	# wing), side entrances off the lot partway down a wing, a closed anchor.
	anchor3 = WL + WR > 50.0 and _rng.randf() < 0.35
	# A T (own dice): a third concourse back from the court, stores down both sides,
	# the third anchor at its end (the food court moves into a wing, as with a third anchor).
	_plan_tee(CRT, maxf(WL, WR))
	if not tee.is_empty():
		anchor3 = true
	var food_wing := -1.0 if WL >= WR else 1.0
	# Front row: west wing, the court's two small units by the entrance, east wing;
	# each [x0, x1, z0, kind] where kind is "store" or "entry".
	var front_items: Array = []
	for wing in [[X0, cx0, WL], [cx1, X1, WR]]:
		var side_entry: bool = wing[2] > 30.0 and _rng.randf() < 0.5
		side_entry = side_entry or village          # every street of shops has ways in from the lot
		var ws := _widths(wing[2] - (5.0 if side_entry else 0.0), 6.5, 12.0)
		if side_entry:
			ws.insert(_rng.randi_range(1, maxi(1, ws.size() - 1)), -5.0)
		var x: float = wing[0]
		for w: float in ws:
			front_items.append([x, x + absf(w), CWm / 2.0, "entry" if w < 0.0 else "store"])
			x += absf(w)
		front_items.back()[1] = wing[1]
		if wing[0] == X0:
			for pair in [[cx0, e0], [e1, cx1]]:
				if pair[1] - pair[0] > 2.5:
					front_items.append([pair[0], pair[1], court.end.y, "store"])
	# Back row: a service bay in each wing (restrooms + the stair or the office),
	# the food court in a wing when there's a third anchor.
	var bay_w := (STAIR_W if two else 4.6) + 2.0 * 3.3
	var food_w := _rng.randf_range(16.0, 20.0)
	var back_items: Array = []
	for wing in [[X0, cx0, -1.0], [cx1, X1, 1.0]]:
		var span: float = wing[1] - wing[0]
		var specials: Array = [-bay_w]
		if village and wing[2] < 0.0:
			specials = []                 # one set of restrooms does a street
		if anchor3 and wing[2] == food_wing:
			specials.append(-food_w - 1000.0)
		var used := bay_w + (food_w if specials.size() > 1 else 0.0)
		if village:
			used = 0.0
			for sp: float in specials:
				used += food_w if sp < -999.0 else bay_w
		if village and span - used >= PASSAGE + 6.5:
			specials.append(-PASSAGE - 5000.0)       # and out the back
			used += PASSAGE
		var rest := span - used
		var ws: Array = _widths(rest, 6.5, 12.0) if rest >= 6.5 else ([rest] if rest >= 3.0 else [])
		for sp: float in specials:
			ws.insert(_rng.randi_range(0, maxi(0, ws.size() - 1)), sp)
		var x: float = wing[0]
		for w: float in ws:
			var kind := "store"
			var ww := absf(w)
			if w < -4999.0:
				kind = "passage"
				ww = -w - 5000.0
			elif w < -999.0:
				kind = "food"
				ww = -w - 1000.0
			elif w < 0.0:
				kind = "bay"
			back_items.append([x, x + ww, -CWm / 2.0, kind])
			x += ww
		back_items.back()[1] = wing[1]
	var numbers := 0
	var front_cuts: Array = [Vector2(e0, e1)]
	var back_cuts: Array = []
	for f in floors:
		for it: Array in front_items:
			if it[3] == "entry":
				if f == 0:
					var en := _room_of("Side entrance", "entrance", 0, it[0], it[1], CWm / 2.0, Z1, 1)
					en.side = true
					front_cuts.append(Vector2(it[0], it[1]))
				else:
					numbers += 1
					_store(it[0], it[1], CWm / 2.0, ZF, f, numbers)
				continue
			numbers += 1
			_store(it[0], it[1], it[2], ZF, f, numbers)
		for it: Array in back_items:
			match it[3]:
				"bay":
					_service_bay(it[0], it[1], f)
				"passage":
					var pa := _room_of("Back passage", "entrance", 0, it[0], it[1], Z0, -CWm / 2.0)
					pa.side = true
					back_cuts.append(Vector2(it[0], it[1]))
				"food":
					if f == floors - 1:
						food_court = _room_of("Food court", "food_court", f, it[0], it[1], ZB, -CWm / 2.0)
					else:
						numbers += 1
						_store(it[0], it[1], ZB, -CWm / 2.0, f, numbers, "big")
				_:
					numbers += 1
					_store(it[0], it[1], ZB, it[2], f, numbers)
	# Behind the court: the food court (upstairs in a two-level mall, a big store
	# under it), or the third anchor.
	if not anchor3:
		if two:
			numbers += 1
			_store(cx0, cx1, ZB, court.position.y, 0, numbers, "big")
		food_court = _room_of("Food court", "food_court", floors - 1, cx0, cx1, ZB, court.position.y)
	# Service corridors, split wherever an entrance (or the third anchor) cuts through.
	var svcs: Array = []
	front_cuts.sort_custom(func(p, q): return p.x < q.x)
	var sx := X0
	var seg := 0
	for c: Vector2 in front_cuts:
		if c.x - sx > 1.0:
			seg += 1
			svcs.append(_room_of("Service corridor (north %d)" % seg, "service", 0, sx, c.x, ZF, Z1))
		sx = c.y
	if X1 - sx > 1.0:
		svcs.append(_room_of("Service corridor (north %d)" % (seg + 1), "service", 0, sx, X1, ZF, Z1))
	if not back_cuts.is_empty():
		if anchor3:
			back_cuts.append(Vector2(cx0, cx1))
		back_cuts.sort_custom(func(p, q): return p.x < q.x)
		var bx := X0
		for c: Vector2 in back_cuts + [Vector2(X1, X1)]:
			if c.x - bx > 1.0:
				svcs.append(_room_of("Service corridor (south %d)" % (svcs.size() + 1), "service", 0, bx, c.x, Z0, ZB))
			bx = c.y
	elif anchor3:
		svcs.append(_room_of("Service corridor (south-west)", "service", 0, X0, cx0, Z0, ZB))
		svcs.append(_room_of("Service corridor (south-east)", "service", 0, cx1, X1, Z0, ZB))
	else:
		svcs.append(_room_of("Service corridor (south)", "service", 0, X0, X1, Z0, ZB))
	# Anchors, deeper than the mall, at both ends (and behind the court).
	var closed_one := _rng.randi_range(0, 2) if _rng.randf() < 0.2 else -1
	var ends: Array = [-1.0, 1.0] + ([0.0] if anchor3 and tee.is_empty() else [])
	for idx in ends.size():
		var s: float = ends[idx]
		var nm: String = ANCHORS[_rng.randi() % ANCHORS.size()]
		while anchors.any(func(q): return q.label == nm):
			nm = ANCHORS[_rng.randi() % ANCHORS.size()]
		var ext_f := _rng.randf_range(0.0, 8.0)
		var ext_b := _rng.randf_range(0.0, 8.0)
		var rc: Rect2
		if s == 0.0:
			rc = Rect2(cx0, Z0 - _rng.randf_range(8.0, 18.0), cx1 - cx0, 0.0)
			rc.size.y = court.position.y - rc.position.y
		else:
			var aw := _rng.randf_range(30.0, 42.0)
			rc = Rect2(X0 - aw if s < 0.0 else X1, Z0 - ext_b, aw, (Z1 + ext_f) - (Z0 - ext_b))
		for f in floors:
			var q := _room_of("%s%s" % [nm, " (upper level)" if f == 1 else ""], "anchor", f, rc.position.x, rc.end.x, rc.position.y, rc.end.y, 1 if two else 2)
			q.label = nm
			q.end = s
			q.mall_side = "zmax" if s == 0.0 else ("xmax" if s < 0.0 else "xmin")
			q.closed = idx == closed_one
			anchors.append(q)
	# Connections.
	var corr_of := func(z: float, f: int, x: float) -> Dictionary:
		for r: Dictionary in plan:
			if r.floor != f or r.kind not in ["concourse", "court", "walk"]:
				continue
			if x > r.x0 - 0.01 and x < r.x1 + 0.01 and (absf(r.z0 - z) < 0.01 or absf(r.z1 - z) < 0.01):
				return r
		return {}
	var svc_of := func(r: Dictionary) -> Dictionary:
		for sv: Dictionary in svcs:
			var e := _shared(r, sv)
			if not e.is_empty() and e.hi - e.lo > 1.4:
				return sv
		return {}
	for r: Dictionary in plan.duplicate():
		match r.kind:
			"store":
				var front: bool = r.z0 > 0.0
				var edge_z: float = r.z0 if front else r.z1
				var cx: float = (r.x0 + r.x1) / 2.0
				var hall: Dictionary = corr_of.call(edge_z, r.floor, cx)
				if not hall.is_empty():
					_storefront(r, hall)
				if r.floor == 0:
					var sv: Dictionary = svc_of.call(r)
					if not sv.is_empty():
						_connect(r, sv, "door", 0.95, _door("steel"))
			"restroom", "office", "stair":
				var hall: Dictionary = corr_of.call(r.z1, r.floor, (r.x0 + r.x1) / 2.0)
				if hall.is_empty():
					push_warning("mall: %s has no concourse (f%d x %.1f..%.1f z %.2f..%.2f)" % [r.name, r.floor, r.x0, r.x1, r.z0, r.z1])
					continue
				if r.kind == "stair":
					_connect(r, hall, "open", 1.8, {head = 2.4}, (r.x0 + r.x1) / 2.0)
				else:
					_connect(r, hall, "door", 0.95, _door("wood" if r.kind == "office" else "steel"))
				if r.floor == 0 and r.kind != "stair":
					var sv: Dictionary = svc_of.call(r)
					if not sv.is_empty():
						_connect(r, sv, "door", 0.95, _door("steel"))
			"food_court":
				var hall: Dictionary = corr_of.call(r.z1, r.floor, (r.x0 + r.x1) / 2.0)
				if hall.is_empty():
					push_warning("mall: %s has no concourse (f%d x %.1f..%.1f z %.2f..%.2f)" % [r.name, r.floor, r.x0, r.x1, r.z0, r.z1])
					continue
				_connect(r, hall, "open", (r.x1 - r.x0) - 2.0, {head = 2.9}, (r.x0 + r.x1) / 2.0)
				if r.floor == 0:
					var sv: Dictionary = svc_of.call(r)
					if not sv.is_empty():
						_connect(r, sv, "door", 0.95, _door("steel"), r.x1 - 0.9)
			"anchor":
				if r.end == 0.0:
					var hall: Dictionary = ct if r.floor == 0 else walks.cb
					_connect(r, hall, "open", minf(r.x1 - r.x0 - 4.0, 9.0), {head = 3.0}, (r.x0 + r.x1) / 2.0)
					if r.floor == 0:
						for sv: Dictionary in svcs:
							if not _shared(r, sv).is_empty():
								_connect(r, sv, "door", 0.95, _door("steel"), (sv.z0 + sv.z1) / 2.0)
				elif r.floor == 0:
					var wing: Dictionary = wl if r.end < 0.0 else wr
					_connect(r, wing, "open", minf(CWm - 1.6, 9.0), {head = 3.0}, 0.0)
					for sv: Dictionary in svcs:
						if not _shared(r, sv).is_empty():
							_connect(r, sv, "door", 0.95, _door("steel"), (sv.z0 + sv.z1) / 2.0)
				else:
					var tag := "West" if r.end < 0.0 else "East"
					for k: String in [tag + "f", tag + "b"]:
						var wkr: Dictionary = walks[k]
						_connect(r, wkr, "open", wk - 0.3, {head = 2.9}, (wkr.z0 + wkr.z1) / 2.0)
	if not tee.is_empty():
		_build_tee(ct, svcs)
	if village:
		for r: Dictionary in plan:
			if r.kind in OPEN:
				r.open_air = true
				r.nb = 1
	_finish_mall()


func _finish_mall() -> void:
	mall_name = NAMES[_rng.randi() % NAMES.size()]
	_count_rooms()
	_measure()
	front_line = _bounds.end.y + 2.5
	entry = Vector3(0.0, 0.0, Z1)


func _store(x0: float, x1: float, z0: float, z1: float, f: int, num: int, kind := "", front_side := "") -> Dictionary:
	var shop := kind if kind != "" else _shop_kind()
	if shop == "big":
		shop = ["sporting", "games", "books", "electronics"][_rng.randi() % 4]
	var face_w: float = (z1 - z0) if front_side in ["xmin", "xmax"] else (x1 - x0)
	if face_w < 5.0 and shop in WIDE_SHOPS:
		shop = ["food", "hats", "candy", "phones", "optical"][_rng.randi() % 5]
	var names: Array = SHOPS[shop]
	var nm: String = names[_rng.randi() % names.size()]
	var tries := 0
	while _shop_names.has(nm) and tries < 6 and shop != "vacant":
		nm = names[_rng.randi() % names.size()]
		tries += 1
	if _shop_names.has(nm) and shop != "vacant":
		# A big mall (a T) can run a kind's names out: any name of this kind not used yet,
		# else another kind that still has one.
		var free: Array = names.filter(func(n): return not _shop_names.has(n))
		if free.is_empty():
			for k: String in SHOPS:
				if k == "vacant" or (face_w < 5.0 and k in WIDE_SHOPS):
					continue
				free = (SHOPS[k] as Array).filter(func(n): return not _shop_names.has(n))
				if not free.is_empty():
					shop = k
					break
		if not free.is_empty():
			nm = free[_rng.randi() % free.size()]
	_shop_names[nm] = true
	var r := _room_of(nm.capitalize() if shop != "vacant" else "Vacant store", "store", f, x0, x1, z0, z1)
	r.shop = shop
	r.sign = nm
	r.num = num
	r.open_front = shop in ["food", "games", "toys", "sporting", "candy", "hats", "music"] or _rng.randf() < 0.3
	if front_side != "":
		r.front_side = front_side
	stores.append(r)
	return r


## Which side of a store its front (onto the concourse) is on: a store in the front row
## faces -z, one in the back row +z, one down the T faces across it.
func _store_front(r: Dictionary) -> String:
	return r.get("front_side", "zmin" if r.z0 > 0.0 else "zmax")


# ================================================================== the racetrack

## Two concourses along x, stores down the outside of both, and between them two islands of
## stores back to back (a service corridor down the inside of each), the court through the
## middle and a cross concourse at each end in front of the anchors: the whole mall is one
## big loop with a short cut. One level, tall, under skylights.
func _plan_racetrack() -> void:
	tee = {}
	anchor3 = false
	shape = "none"
	CWm = _rng.randf_range(8.5, 10.5)
	wk = 0.0
	var DF := _rng.randf_range(12.0, 15.0)
	var DB := _rng.randf_range(12.0, 15.0)
	var DN := _rng.randf_range(8.5, 10.5)                 # the island's two rows
	var DS := _rng.randf_range(8.5, 10.5)
	var WC := _rng.randf_range(7.5, 9.5)                  # the cross concourses
	var CRT := _rng.randf_range(14.0, 19.0)
	var IW := [_rng.randf_range(15.0, 27.0), _rng.randf_range(15.0, 27.0)]
	var EW := minf(_rng.randf_range(8.0, 11.0), CRT - 2.0)
	cut = 0.0
	var L: float = 2.0 * WC + CRT + IW[0] + IW[1]
	X0 = -WC - IW[0] - CRT / 2.0
	X1 = X0 + L
	ZF = CWm / 2.0 + DF
	Z1 = ZF + SCW
	var zi1 := -CWm / 2.0                                 # the islands
	var zn := zi1 - DN
	var zs := zn - SCW
	var zi0 := zs - DS
	var zb1 := zi0                                        # the back concourse
	var zb0 := zb1 - CWm
	ZB = zb0 - DB
	Z0 = ZB - SCW
	court = Rect2(-CRT / 2.0, zi0, CRT, zi1 - zi0)
	var ca := _room_of("North concourse", "concourse", 0, X0, X1, zi1, CWm / 2.0, 2)
	var cb := _room_of("South concourse", "concourse", 0, X0, X1, zb0, zb1, 2)
	var cw := _room_of("West concourse", "concourse", 0, X0, X0 + WC, zi0, zi1, 2)
	var ce := _room_of("East concourse", "concourse", 0, X1 - WC, X1, zi0, zi1, 2)
	var ct := _room_of("Center court", "court", 0, court.position.x, court.end.x, zi0, zi1, 2)
	_room_of("Entrance", "entrance", 0, -EW / 2.0, EW / 2.0, CWm / 2.0, Z1, 2)
	var num := 0
	# The front row, either side of the entrance; a side door off the lot down the longer end.
	var front_cuts: Array = [Vector2(-EW / 2.0, EW / 2.0)]
	var made: Array = []                                  # [store, concourse]
	for run: Array in [[X0, -EW / 2.0], [EW / 2.0, X1]]:
		var span: float = run[1] - run[0]
		var side_entry := span > 28.0 and _rng.randf() < 0.5
		var ws := _widths(span - (5.0 if side_entry else 0.0), 6.5, 12.0)
		if side_entry:
			ws.insert(_rng.randi_range(1, maxi(1, ws.size() - 1)), -5.0)
		var x: float = run[0]
		for i in ws.size():
			var x1: float = x + absf(ws[i]) if i < ws.size() - 1 else run[1]
			if ws[i] < 0.0:
				var en := _room_of("Side entrance", "entrance", 0, x, x1, CWm / 2.0, Z1, 1)
				en.side = true
				front_cuts.append(Vector2(x, x1))
			else:
				num += 1
				made.append([_store(x, x1, CWm / 2.0, ZF, 0, num), ca])
			x = x1
	# The back row: the food court opposite the court, a service bay, a back door.
	var fw := _rng.randf_range(16.0, 21.0)
	var fx := _rng.randf_range(-2.0, 2.0)
	food_court = _room_of("Food court", "food_court", 0, fx - fw / 2.0, fx + fw / 2.0, ZB, zb0)
	var bay_w := 4.6 + 2.0 * 3.3
	var bay_side := 0 if _rng.randf() < 0.5 else 1
	var back_cuts: Array = []
	var bays: Array = []
	for k in 2:
		var run: Array = [[X0, fx - fw / 2.0], [fx + fw / 2.0, X1]][k]
		var specials: Array = [-bay_w] if k == bay_side else [-5.0]
		var ws: Array = _widths(run[1] - run[0] + specials[0], 6.5, 12.0)
		for sp: float in specials:
			ws.insert(_rng.randi_range(0, maxi(0, ws.size() - 1)), sp)
		var x: float = run[0]
		for i in ws.size():
			var x1: float = x + absf(ws[i]) if i < ws.size() - 1 else run[1]
			if ws[i] < 0.0 and k == bay_side:
				bays.append([x, x1])
				_service_bay(x, x1, 0, ZB, zb0)
			elif ws[i] < 0.0:
				var en := _room_of("Back entrance", "entrance", 0, x, x1, Z0, zb0, 1)
				en.side = true
				back_cuts.append(Vector2(x, x1))
			else:
				num += 1
				made.append([_store(x, x1, ZB, zb0, 0, num), cb])
			x = x1
	# The islands: a row facing each concourse, back to back across a service corridor.
	var svcs: Array = []
	for k in 2:
		var ix0: float = X0 + WC if k == 0 else CRT / 2.0
		var ix1: float = -CRT / 2.0 if k == 0 else X1 - WC
		var sv := _room_of("Service corridor (%s island)" % ["west", "east"][k], "service", 0, ix0, ix1, zs, zn)
		sv.inside = true
		svcs.append(sv)
		_connect(sv, cw if k == 0 else ce, "door", 0.95, _door("steel"))
		_connect(sv, ct, "door", 0.95, _door("steel"))
		for row: Array in [[zn, zi1, "zmax", ca], [zi0, zs, "zmin", cb]]:
			var ws := _widths(ix1 - ix0, 6.0, 10.5)
			var x := ix0
			for i in ws.size():
				var x1: float = x + ws[i] if i < ws.size() - 1 else ix1
				num += 1
				made.append([_store(x, x1, row[0], row[1], 0, num, "", row[2]), row[3]])
				x = x1
	# Service corridors behind the outside rows.
	for e: Array in [[front_cuts, ZF, Z1, "north"], [back_cuts, Z0, ZB, "south"]]:
		var cuts: Array = e[0]
		cuts.sort_custom(func(p, q): return p.x < q.x)
		var x := X0
		var n := 0
		for c: Vector2 in cuts + [Vector2(X1, X1)]:
			if c.x - x > 1.0:
				n += 1
				svcs.append(_room_of("Service corridor (%s %d)" % [e[3], n], "service", 0, x, c.x, e[1], e[2]))
			x = c.y
	# The anchors, in front of the cross concourses.
	var closed_one := _rng.randi_range(0, 1) if _rng.randf() < 0.2 else -1
	for k in 2:
		var s := -1.0 if k == 0 else 1.0
		var nm: String = ANCHORS[_rng.randi() % ANCHORS.size()]
		while anchors.any(func(q): return q.label == nm):
			nm = ANCHORS[_rng.randi() % ANCHORS.size()]
		var aw := _rng.randf_range(28.0, 38.0)
		var za := Z0 - _rng.randf_range(0.0, 6.0)
		var zb := Z1 + _rng.randf_range(0.0, 6.0)
		var q := _room_of(nm, "anchor", 0, X0 - aw if s < 0.0 else X1, X0 if s < 0.0 else X1 + aw, za, zb, 2)
		q.label = nm
		q.end = s
		q.mall_side = "xmax" if s < 0.0 else "xmin"
		q.closed = k == closed_one
		q.mouth = (zi0 + zi1) / 2.0
		anchors.append(q)
		_connect(q, cw if s < 0.0 else ce, "open", 9.0, {head = 3.0}, q.mouth)
		for sv: Dictionary in svcs:
			if not sv.get("inside", false) and not _shared(q, sv).is_empty():
				_connect(q, sv, "door", 0.95, _door("steel"), (sv.z0 + sv.z1) / 2.0)
	# Storefronts, back doors, the food court and the bay.
	var behind := func(r: Dictionary) -> Dictionary:
		for sv: Dictionary in svcs:
			var e := _shared(r, sv)
			if not e.is_empty() and e.hi - e.lo > 1.4:
				return sv
		return {}
	for m: Array in made:
		_storefront(m[0], m[1])
	for r: Dictionary in plan.duplicate():
		if r.kind not in ["store", "restroom", "office", "food_court"]:
			continue
		if r.kind == "food_court":
			_connect(r, cb, "open", (r.x1 - r.x0) - 2.0, {head = 2.9}, (r.x0 + r.x1) / 2.0)
		elif r.kind != "store":
			_connect(r, cb, "door", 0.95, _door("wood" if r.kind == "office" else "steel"))
		var sv: Dictionary = behind.call(r)
		if not sv.is_empty():
			_connect(r, sv, "door", 0.95, _door("steel"))
	_finish_mall()


# ================================================================== the village

## No walls or roof round a street: only what faces onto it.
func _make_pieces() -> void:
	super()
	if village:
		_pieces = _pieces.filter(func(p): return not p.room.get("open_air", false))


func _indoor_rects() -> Array:
	if not village:
		return super()
	var keep: Array = plan
	plan = plan.filter(func(r): return not r.get("open_air", false))
	var out := super()
	plan = keep
	return out


## The shops' fronts along the street: brick or stucco outside, paint inside, carried up as a parapet.
func _street_wall(a: Dictionary, c: Dictionary, s: Dictionary, band: int) -> void:
	var shop: Dictionary = c if a.get("open_air", false) else a
	var side: String = s.side_b if shop == c else s.side_a
	var inside := 1.0 if side in ["xmin", "zmin"] else -1.0           # from the wall into the shop
	var ops: Array = _ops_between(a, c)
	var tall: bool = shop.nb > 1
	var face: Material = _m.brick if absi(hash(shop.name)) % 3 == 0 and shop.kind == "store" else _ext_mat(shop)
	_wall_along(s.axis, s.c, s.lo, s.hi, [[INT_T / 2.0, "cmu", _paint(shop)], [INT_T / 2.0, "brick", face]], inside, ops, SH if tall else SH + ROOF_T + PARAPET)
	if tall or band > 0:
		return
	# A pier at each end of its front (they also close the corners), a cap along the top.
	var h := SH + ROOF_T + PARAPET + 0.12
	for t: float in [s.lo, s.hi]:
		var P := Vector2(t, s.c) if s.axis == "z" else Vector2(s.c, t)
		var key := "%.1f,%.1f" % [P.x, P.y]
		if _piers.has(key):
			continue
		_piers[key] = true
		box(Vector3(0.3, h, 0.44), Vector3(P.x, h / 2.0, P.y), _m.cap_band, "brick") if s.axis == "z" else box(Vector3(0.44, h, 0.3), Vector3(P.x, h / 2.0, P.y), _m.cap_band, "brick")
	var L: float = s.hi - s.lo
	var m: float = (s.lo + s.hi) / 2.0
	var y := SH + ROOF_T + PARAPET
	box(Vector3(L, 0.14, 0.34) if s.axis == "z" else Vector3(0.34, 0.14, L), Vector3(m, y, s.c) if s.axis == "z" else Vector3(s.c, y, m), _m.cap_band, "concrete", 0.0, false)


var _piers := {}


## Out of doors: an awning over every shop's front, lamp posts down both sides of the street,
## trees in planters, brick along the edges of the paving, and the name over the way in.
func _build_village() -> void:
	floor_y = 0.0
	var canvas := [Color(0.16, 0.34, 0.26), Color(0.52, 0.13, 0.12), Color(0.16, 0.22, 0.42), Color(0.72, 0.52, 0.18), Color(0.36, 0.36, 0.38)]
	for cn: Dictionary in _conns:
		if not cn.has("s") or cn.kind == "window":
			continue
		var shop: Dictionary = cn.a if cn.b.get("open_air", false) else cn.b
		if shop.kind not in ["store", "food_court"] or not (cn.a.get("open_air", false) or cn.b.get("open_air", false)):
			continue
		var side: String = cn.s.side_a if shop == cn.a else cn.s.side_b
		var out := 1.0 if side in ["xmax", "zmax"] else -1.0
		var span: float = cn.s.hi - cn.s.lo
		var w: float = minf(span - 1.0, 7.0) if shop.kind == "store" else span - 2.0
		var cc: float = (cn.s.lo + cn.s.hi) / 2.0
		var col: Color = canvas[absi(hash(shop.name)) % canvas.size()]
		var m := flat("canvas_%s" % col.to_html(), col, 0.9)
		var at := Vector3(cc, 2.66, cn.s.c + out * 0.72) if cn.s.axis == "z" else Vector3(cn.s.c + out * 0.72, 2.66, cc)
		var b := box(Vector3(w, 0.04, 1.3) if cn.s.axis == "z" else Vector3(1.3, 0.04, w), at, m, "upholstery", 0.0, false)
		if cn.s.axis == "z":
			b.rotation_degrees.x = out * 14.0
		else:
			b.rotation_degrees.z = -out * 14.0
		var lip := at + (Vector3(0, -0.26, out * 0.63) if cn.s.axis == "z" else Vector3(out * 0.63, -0.26, 0))
		box(Vector3(w, 0.24, 0.02) if cn.s.axis == "z" else Vector3(0.02, 0.24, w), lip, m, "upholstery", 0.0, false)
	for r: Dictionary in plan:
		if r.get("open_air", false):
			_street_lamps(r)
	# The name over the main way in, on two posts.
	var ent: Dictionary = plan.filter(func(r): return r.kind == "entrance" and not r.get("side", false))[0]
	var ew: float = ent.x1 - ent.x0
	for s: float in [-1.0, 1.0]:
		box(Vector3(0.7, 5.6, 0.7), Vector3(s * (ew / 2.0 + 0.1), 2.8, Z1 + 0.5), _m.brick, "brick")
		box(Vector3(0.85, 0.2, 0.85), Vector3(s * (ew / 2.0 + 0.1), 5.7, Z1 + 0.5), _m.cap_band, "concrete", 0.0, false)
	box(Vector3(ew + 0.8, 0.9, 0.3), Vector3(0, 4.9, Z1 + 0.5), _m.canopy, "sheet_metal")
	_label("THE SHOPS AT %s" % mall_name, Vector3(0, 4.9, Z1 + 0.67), 52, Color(1.0, 0.94, 0.8), 0.0, Color(0.2, 0.15, 0.1, 0.6))
	_pylon()


func _street_lamps(r: Dictionary) -> void:
	var along_z: bool = (r.z1 - r.z0) > (r.x1 - r.x0)
	var L: float = (r.z1 - r.z0) if along_z else (r.x1 - r.x0)
	var W: float = (r.x1 - r.x0) if along_z else (r.z1 - r.z0)
	var lo: float = r.z0 if along_z else r.x0
	var c: float = (r.x0 + r.x1) / 2.0 if along_z else (r.z0 + r.z1) / 2.0
	var lights := _room_omnis(r, 3.7, Color(1.0, 0.86, 0.62), 1.3)
	var head := SphereMesh.new()
	head.radius = 0.2
	head.height = 0.4
	head.radial_segments = 10
	head.rings = 6
	if W < 7.0:
		# A passage: one lantern hung across the middle of it.
		var p := Vector3(c, 3.1, lo + L / 2.0) if along_z else Vector3(lo + L / 2.0, 3.1, c)
		LightFixture.make(self, head, _m.can_glow, Vector3(0.4, 0.4, 0.4), p, [_nearest(lights, p)])
		box(Vector3(W, 0.04, 0.04) if along_z else Vector3(0.04, 0.04, W), p + Vector3(0, 0.24, 0), _m.canopy, "steel", 0.0, false)
		return
	var n := maxi(2, int(L / 9.0))
	var off := W / 2.0 - 2.3
	for i in n:
		for s: float in [-1.0, 1.0]:
			if (i % 2 == 0) != (s > 0.0):
				continue
			var t := lo + L * (i + 0.5) / n
			var p := Vector3(c + s * off, 0.0, t) if along_z else Vector3(t, 0.0, c + s * off)
			cylinder(0.06, 3.5, p + Vector3(0, 1.75, 0), _m.canopy, "steel")
			cylinder(0.14, 0.3, p + Vector3(0, 0.15, 0), _m.canopy, "steel", false)
			LightFixture.make(self, head, _m.can_glow, Vector3(0.4, 0.4, 0.4), p + Vector3(0, 3.68, 0), [_nearest(lights, p)])
			r.items.append(Rect2(p.x - 0.15, p.z - 0.15, 0.3, 0.3))


# ================================================================== the T

## About 4 malls in 10 with a long enough wing for the food court (it moves into one)
## get a third concourse back from the court: stores down both sides facing across it,
## two small units by the court, service corridors behind, the third anchor at its end.
## One storey (tall, with a skylight, in a one-level mall).
func _plan_tee(court_w: float, long_wing: float) -> void:
	tee = {}
	shape = "none"
	_wrng = RandomNumberGenerator.new()
	_wrng.seed = hash([layout_seed, "mall tee"])
	var wr := _wrng
	if long_wing < 36.0 or wr.randf() >= 0.4:
		return
	var cw := wr.randf_range(8.0, minf(11.0, court_w - 8.0))
	tee = {hw = cw / 2.0, dw = wr.randf_range(12.0, 16.0), length = wr.randf_range(20.0, 40.0), depth = wr.randf_range(24.0, 34.0)}
	shape = "T"


func _build_tee(ct: Dictionary, svcs: Array) -> void:
	var hw: float = tee.hw
	var DW: float = tee.dw
	var zc: float = court.position.y
	var zend: float = Z0 - tee.length
	var two := floors == 2
	var cc := _room_of("South concourse", "concourse", 0, -hw, hw, zend, zc, 1 if two else 2)
	cc.tee = true
	_connect(cc, ct, "open", 2.0 * hw - 0.4, {head = 3.0, edge = true}, 0.0)
	var made: Array = []
	var num := stores.size()
	# By the court: a small unit either side, from the back row's service corridor to the court.
	if -hw - court.position.x >= 3.5:
		num += 1
		made.append(_store(court.position.x, -hw, Z0, zc, 0, num, "", "xmax"))
	if court.end.x - hw >= 3.5:
		num += 1
		made.append(_store(hw, court.end.x, Z0, zc, 0, num, "", "xmin"))
	# Down both sides.
	for sx: float in [-1.0, 1.0]:
		var ws: Array = _widths(tee.length, 6.5, 12.0)
		var z: float = Z0
		for i in ws.size():
			var z_lo: float = z - ws[i] if i < ws.size() - 1 else zend
			num += 1
			if sx < 0.0:
				made.append(_store(-hw - DW, -hw, z_lo, z, 0, num, "", "xmax"))
			else:
				made.append(_store(hw, hw + DW, z_lo, z, 0, num, "", "xmin"))
			z = z_lo
	# Service corridors behind them, joining the back row's.
	var svw := _room_of("Service corridor (south wing, west)", "service", 0, -hw - DW - SCW, -hw - DW, zend, Z0)
	svw.out_side = "xmin"
	var sve := _room_of("Service corridor (south wing, east)", "service", 0, hw + DW, hw + DW + SCW, zend, Z0)
	sve.out_side = "xmax"
	var all_svc: Array = svcs + [svw, sve]
	for sv: Dictionary in [svw, sve]:
		for other: Dictionary in svcs:
			if not _shared(sv, other).is_empty():
				_connect(sv, other, "open", SCW - 0.3, {head = 2.4, edge = true}, (sv.x0 + sv.x1) / 2.0)
	for r: Dictionary in made:
		_storefront(r, cc)
		for sv: Dictionary in all_svc:
			var e := _shared(r, sv)
			if not e.is_empty() and e.hi - e.lo > 1.4:
				_connect(r, sv, "door", 0.95, _door("steel"))
				break
	# The third anchor across the end.
	var nm: String = ANCHORS[_wrng.randi() % ANCHORS.size()]
	while anchors.any(func(q): return q.label == nm):
		nm = ANCHORS[_wrng.randi() % ANCHORS.size()]
	var ax0: float = -hw - DW - SCW
	var ax1: float = hw + DW + SCW
	var q := _room_of(nm, "anchor", 0, ax0, ax1, zend - tee.depth, zend, 2)
	q.label = nm
	q.end = 0.0
	q.mall_side = "zmax"
	q.closed = false
	q.tee = true
	anchors.append(q)
	_connect(q, cc, "open", minf(2.0 * hw - 1.0, 9.0), {head = 3.0}, 0.0)
	for sv: Dictionary in [svw, sve]:
		_connect(q, sv, "door", 0.95, _door("steel"), (sv.x0 + sv.x1) / 2.0)


## Restrooms (men's and women's), and the stair (two levels) or the mall office.
func _service_bay(x0: float, x1: float, f: int, z_lo := NAN, z_hi := NAN) -> void:
	if is_nan(z_lo):
		z_lo = ZB
		z_hi = -CWm / 2.0
	var two := floors == 2
	var first := STAIR_W if two else 4.6
	var a := x0 + first
	var m := a + 3.3
	if two:
		var st := _room_of("Stair", "stair", f, x0, a, z_lo, z_hi)
		st.end = -1.0 if x0 < 0.0 else 1.0
	else:
		_room_of("Mall office", "office", f, x0, a, z_lo, z_hi)
	# (A bay last in its wing gets clamped to the wing's end: share what's left, or one
	# restroom if there's only room for one, rather than a sliver too narrow for a door.)
	if x1 - a < 4.4:
		_room_of("Restroom", "restroom", f, a, x1, z_lo, z_hi)
		return
	if x1 - m < 2.2:
		m = (a + x1) / 2.0
	_room_of("Men's restroom", "restroom", f, a, m, z_lo, z_hi)
	_room_of("Women's restroom", "restroom", f, m, x1, z_lo, z_hi)


## A storefront onto the concourse: an open front under a rolling grille, or
## glass (a pair of glass doors, display windows either side).
func _storefront(r: Dictionary, hall: Dictionary) -> void:
	var across_x: bool = _store_front(r) in ["zmin", "zmax"]
	var w: float = (r.x1 - r.x0) if across_x else (r.z1 - r.z0)
	var cx: float = (r.x0 + r.x1) / 2.0 if across_x else (r.z0 + r.z1) / 2.0
	if r.open_front or w < 5.0:
		_conns.append({a = r, b = hall, kind = "open", w = minf(w - 0.8, maxf(2.0, w * 0.75)), door = {head = 2.7}, at = cx})
		r.grille = true
		return
	var dw := 1.9
	_conns.append({a = r, b = hall, kind = "door", w = dw, door = {ballistic = "solid_door", color = Color(0.25, 0.22, 0.2), label = "glass door", double = true, head = 2.5}, at = cx})
	var side := (w - dw) / 2.0 - 0.55
	if side > 1.0:
		for s in [-1.0, 1.0]:
			_conns.append({a = r, b = hall, kind = "window", w = side - 0.2, door = {head = 2.7, sill = 0.45}, at = cx + s * (dw / 2.0 + 0.3 + side / 2.0)})


func _count_rooms() -> void:
	room_total = stores.size()


func _ops_between(a: Dictionary, b: Dictionary) -> Array:
	var ops: Array = []
	for cn: Dictionary in _conns:
		if cn.has("c") and ((cn.a == a and cn.b == b) or (cn.a == b and cn.b == a)):
			ops.append_array(_expand({c = cn.c, w = cn.w, kind = cn.kind, door = cn.door, head = cn.door.get("head", DOOR_HEAD), sill = cn.door.get("sill", 0.91 if cn.kind == "window" else 0.0)}))
	return ops


# ================================================================== walls and openings

func _exterior_openings() -> void:
	for r: Dictionary in plan:
		match r.kind:
			"entrance":
				for p: Dictionary in _pieces_of(r, "zmax" if r.z0 > 0.0 else "zmin"):
					var n := 1 if (r.x1 - r.x0) < 6.0 else (2 if (r.x1 - r.x0) < 10.0 else 3)
					for i in n:
						_add_op(p, (r.x0 + r.x1) / 2.0 + (i - (n - 1) / 2.0) * 2.6, 1.9, "door", {door = _door("glass", true), head = DOOR_HEAD})
			"anchor":
				if r.floor == 0:
					for p: Dictionary in _pieces_of(r, "zmax"):
						_add_op(p, (p.lo + p.hi) / 2.0, 1.9, "door", {door = _door("glass", true), head = DOOR_HEAD})
					var side := "zmin" if r.end == 0.0 else ("xmin" if r.end < 0.0 else "xmax")
					for p: Dictionary in _pieces_of(r, side):
						_add_op(p, (p.lo + p.hi) / 2.0, 1.9, "door", {door = _door("glass", true), head = DOOR_HEAD})
			"service":
				var side: String = r.get("out_side", "zmax" if r.z0 > 0.0 else "zmin")
				for p: Dictionary in _pieces_of(r, side):
					var n := maxi(1, int((p.hi - p.lo) / 30.0))
					for i in n:
						_add_op(p, p.lo + (p.hi - p.lo) * (i + 0.5) / n, 0.95, "door", {door = _door("steel"), head = DOOR_HEAD})
	for p: Dictionary in _pieces:
		var r: Dictionary = p.room
		var rel: int = p.band - r.floor
		match r.kind:
			"entrance":
				if p.side in ["zmin", "zmax"]:
					if rel == 0:
						_bank(p, 1.2, 0.3, 2.6, 1.4, 8)
					else:
						_bank(p, 1.4, 0.2, 3.2, 1.6, 8)
			"concourse", "court":
				if rel == 1:
					_bank(p, 1.8, 0.5, 3.1, 2.4, 30)          # clerestory over the store roofs
			"anchor":
				if rel == 0 and r.floor == 0 and p.side == "zmax":
					_bank(p, 2.2, 0.5, 2.6, 4.5, 6)           # display windows by the doors
			"stair":
				_add_op(p, (p.lo + p.hi) / 2.0, 1.0, "window", {sill = 2.3, head = 3.2})


func _paint(r: Dictionary) -> Material:
	match r.kind:
		"concourse", "court", "walk", "entrance", "void":
			return _m.mall_wall
		"anchor":
			return _m.anchor_wall
		"service", "stair", "office":
			return _m.service_wall
		"restroom":
			return _m.wall_tile
		"food_court":
			return _m.food_wall
		"store":
			return r.get("wall", _m.mall_wall)
	return _paints[absi(hash(r.name + str(layout_seed))) % _paints.size()]


func _ext_mat(r: Dictionary) -> Material:
	if r.kind == "anchor":
		return _m.anchor_ext
	if r.kind == "entrance":
		return _m.entry_ext
	return _m.ext_main


func _floor_mat(r: Dictionary) -> Material:
	match r.kind:
		"concourse", "court", "walk", "entrance":
			return _m.mall_floor
		"anchor":
			return _m.anchor_floor
		"service", "stair":
			return _m.sealed if r.kind == "service" else _m.stair_floor
		"restroom":
			return _m.restroom_floor
		"food_court":
			return _m.food_floor
		"office":
			return _m.carpet
		"store":
			return r.get("floor_m", _m.vct)
	return _m.vct


## Walls band by band like the school's, but the concourse is open: no wall
## between the concourse, the court, the walkways and the entrance; a glass
## railing where a walkway (or the entrance seen from upstairs) meets the void.
func _build_walls() -> void:
	var by := _bands()
	var nb := by.size()
	var k := 0
	for b: int in by:
		await _step(0.06 + 0.2 * k / nb, "Building walls (level %d)" % (b + 1))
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
				var ka: String = a.kind
				var kc: String = c.kind
				if village and ka in OPEN and kc in OPEN:
					continue
				if village and (a.get("open_air", false) or c.get("open_air", false)):
					_street_wall(a, c, s, b)
					continue
				if ka in OPEN and kc in OPEN:
					if (ka == "entrance" and b > a.floor) or (kc == "entrance" and b > c.floor):
						_glass_railing(s, b)
					continue
				if (ka == "void" and kc in OPEN) or (kc == "void" and ka in OPEN):
					_glass_railing(s, b)
					continue
				if ka == "void" and kc == "void":
					continue
				var ops: Array = _ops_between(a, c) if (a.floor == b and c.floor == b) else []
				var plus: Dictionary = c if s.side_a in ["xmax", "zmax"] else a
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


## A glass railing (42 in) along a walkway's edge, a white fascia under it, gaps
## where an escalator comes up.
func _glass_railing(s: Dictionary, band: int) -> void:
	var gaps: Array = []
	for g: Dictionary in _rail_gaps:
		if g.axis == s.axis and absf(g.c - s.c) < 0.05 and g.band == band:
			gaps.append(Vector2(g.lo, g.hi))
	gaps.sort_custom(func(p, q): return p.x < q.x)
	var pieces: Array = []
	var cur: float = s.lo
	for g: Vector2 in gaps:
		if g.x > cur:
			pieces.append(Vector2(cur, g.x))
		cur = maxf(cur, g.y)
	if cur < s.hi:
		pieces.append(Vector2(cur, s.hi))
	var h := 1.07
	var along_z: bool = s.axis == "z"
	for p: Vector2 in pieces:
		var L := p.y - p.x
		if L < 0.05:
			continue
		var mid := (p.x + p.y) / 2.0
		var pos := Vector3(mid, 0.0, s.c) if along_z else Vector3(s.c, 0.0, mid)
		box(Vector3(L, h - 0.1, 0.02) if along_z else Vector3(0.02, h - 0.1, L), pos + Vector3(0, 0.08 + (h - 0.1) / 2.0, 0), _m.rail_glass, "glass", 0.0, false)
		box(Vector3(L, 0.06, 0.08) if along_z else Vector3(0.08, 0.06, L), pos + Vector3(0, h, 0), _m.chrome, "steel", 0.0, false)
		box(Vector3(L, 0.08, 0.1) if along_z else Vector3(0.1, 0.08, L), pos + Vector3(0, 0.04, 0), _m.chrome, "steel", 0.0, false)
		_solid_body(Vector3(L, h, 0.05) if along_z else Vector3(0.05, h, L), pos + Vector3(0, h / 2.0, 0), "glass")
		if band > 0:
			box(Vector3(L, 0.75, 0.12) if along_z else Vector3(0.12, 0.75, L), pos + Vector3(0, -0.375, 0), _m.fascia, "concrete", 0.0, false)
		var posts := int(L / 1.5)
		for i in posts + 1:
			var t := p.x + L * float(i) / maxi(1, posts)
			var pp := Vector3(t, h / 2.0, s.c) if along_z else Vector3(s.c, h / 2.0, t)
			box(Vector3(0.04, h, 0.04), pp, _m.chrome, "steel", 0.0, false)


# ================================================================== floors, ceilings, skylights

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
		var h: float = r.nb * SH
		if r.get("open_air", false):
			box(Vector3(rc.size.x, 0.02, rc.size.y), Vector3(rc.get_center().x, 0.01, rc.get_center().y), _m.concrete if r.kind != "court" else _m.brick, "concrete", 0.0, false)
			continue
		if r.kind == "void":
			if roofed:
				_skylight(rc, h + r.floor * SH)
				floor_y = r.floor * SH
			continue
		if r.kind == "stair":
			var g := _stair_geo(r)
			rc = Rect2(r.x0, g.zf, r.x1 - r.x0, r.z1 - g.zf)
		box(Vector3(rc.size.x, 0.02, rc.size.y), Vector3(rc.get_center().x, 0.01, rc.get_center().y), _floor_mat(r), "concrete", 0.0, false)
		if r.floor > 0:
			box(Vector3(rc.size.x, SLAB, rc.size.y), Vector3(rc.get_center().x, -SLAB / 2.0, rc.get_center().y), _m.slab_white, "concrete")
		var full := Rect2(r.x0, r.z0, r.x1 - r.x0, r.z1 - r.z0)
		if roofed:
			if r.kind in ["concourse", "court"]:
				# A skylight down the middle, solid roof either side.
				var sk := full.grow(-3.0)
				if r.kind == "concourse":
					sk = Rect2(full.get_center().x - 2.2, full.position.y, 4.4, full.size.y) if full.size.y > full.size.x else Rect2(full.position.x, full.get_center().y - 2.2, full.size.x, 4.4)
				for q: Rect2 in _minus(full, sk):
					box(Vector3(q.size.x, ROOF_T, q.size.y), Vector3(q.get_center().x, h + ROOF_T / 2.0, q.get_center().y), _m.roof, "concrete")
				_skylight(sk, h)
			else:
				box(Vector3(full.size.x, ROOF_T, full.size.y), Vector3(full.get_center().x, h + ROOF_T / 2.0, full.get_center().y), _m.roof, "concrete")
		match r.kind:
			"concourse", "court":
				if r.nb > 1:
					box(Vector3(full.size.x, 0.02, full.size.y), Vector3(full.get_center().x, h - 0.012, full.get_center().y), _m.mall_ceiling, "concrete", 0.0, false)
				_concourse_lights(r)
			"entrance":
				box(Vector3(full.size.x, 0.02, full.size.y), Vector3(full.get_center().x, h - 0.012, full.get_center().y), _m.mall_ceiling, "concrete", 0.0, false)
				_lights(r, h - 1.4, false)
			"anchor":
				if r.nb > 1:
					box(Vector3(full.size.x, 0.02, full.size.y), Vector3(full.get_center().x, h - 0.012, full.get_center().y), _m.mall_ceiling, "concrete", 0.0, false)
					_grid_lights(r, h - 1.2, 9.0)
				else:
					_ceiling(r, CEIL)
			"stair":
				if r.floor == floors - 1:
					_ceiling(r, CEIL)
				var l := OmniLight3D.new()
				l.position = Vector3((r.x0 + r.x1) / 2.0, floor_y + 2.6, r.z1 - 0.8)
				l.light_color = Color(0.95, 0.97, 1.0)
				l.light_energy = 1.1
				l.omni_range = 4.5
				add_child(l)
			"walk":
				_ceiling(r, CEIL)
			_:
				_ceiling(r, CEIL)
	floor_y = 0.0


## Glass over a rect at height h: panes on a white frame.
func _skylight(rc: Rect2, h: float) -> void:
	floor_y = 0.0
	var top := h + ROOF_T
	var g := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(rc.size.x, 0.03, rc.size.y)
	g.mesh = bm
	g.material_override = _m.skylight
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.position = Vector3(rc.get_center().x, top - 0.02, rc.get_center().y)
	add_child(g)
	_solid_body(Vector3(rc.size.x, 0.05, rc.size.y), Vector3(rc.get_center().x, top - 0.02, rc.get_center().y), "glass")
	var nx := maxi(1, int(rc.size.x / 1.5))
	for i in nx + 1:
		box(Vector3(0.08, 0.12, rc.size.y), Vector3(rc.position.x + rc.size.x * i / nx, top - 0.06, rc.get_center().y), _m.fascia, "steel", 0.0, false)
	for s in [0.0, 1.0]:
		box(Vector3(rc.size.x, 0.12, 0.08), Vector3(rc.get_center().x, top - 0.06, rc.position.y + rc.size.y * s), _m.fascia, "steel", 0.0, false)


## The concourse: lamps along both sides (under the walkways on two levels), hung globes
## down the middle, on one or two real lights.
func _concourse_lights(r: Dictionary) -> void:
	var two := floors == 2
	var y := (SH - SLAB - 0.15) if two else 5.2
	var along_z: bool = r.kind == "concourse" and (r.z1 - r.z0) > (r.x1 - r.x0)
	var w: float = (r.z1 - r.z0) if along_z else (r.x1 - r.x0)
	var n := clampi(int(w / 9.0) + 1, 1, 7)
	var zs: Array = [r.x0 + 1.6, r.x1 - 1.6] if along_z else [r.z0 + 1.6, r.z1 - 1.6]
	if r.kind == "court":
		zs = [r.z0 + 1.7, r.z1 - 1.7]
	var disc := CylinderMesh.new()
	disc.top_radius = 0.2
	disc.bottom_radius = 0.2
	disc.height = 0.03
	disc.radial_segments = 10
	var globe := SphereMesh.new()
	globe.radius = 0.3
	globe.height = 0.6
	globe.radial_segments = 12
	globe.rings = 6
	# One or two real lights for the whole stretch; the lamps feed the nearest.
	var lights := _room_omnis(r, y - 0.2, Color(1.0, 0.95, 0.88), 1.5)
	for z: float in zs:
		for i in n:
			var t: float = (r.z0 if along_z else r.x0) + w * (i + 0.5) / n
			var p := Vector3(z, y - 0.2, t) if along_z else Vector3(t, y - 0.2, z)
			var l := _nearest(lights, p)
			if two:
				LightFixture.make(self, disc, _m.can_glow, Vector3(0.4, 0.04, 0.4), Vector3(p.x, y + 0.13, p.z), [l])
			else:
				LightFixture.make(self, globe, _m.can_glow, Vector3(0.6, 0.6, 0.6), p + Vector3(0, 0.3, 0), [l])
				cylinder(0.012, 2.0 * SH - y - 0.6, Vector3(p.x, (2.0 * SH + y) / 2.0 + 0.1, p.z), _m.chrome, "steel", false)


## A grid of hung lamps (big rooms: anchors, the food court) on one or two real lights.
func _grid_lights(r: Dictionary, h: float, pitch: float) -> void:
	var w: float = r.x1 - r.x0
	var d: float = r.z1 - r.z0
	var nx := clampi(int(w / pitch) + 1, 2, 5)
	var nz := clampi(int(d / pitch) + 1, 2, 6)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.2
	cm.bottom_radius = 0.35
	cm.height = 0.3
	cm.radial_segments = 10
	var lights := _room_omnis(r, floor_y + h, Color(0.98, 0.97, 0.94), 1.6)
	for i in nx:
		for j in nz:
			var p := Vector3(r.x0 + w * (i + 0.5) / nx, floor_y + h, r.z0 + d * (j + 0.5) / nz)
			LightFixture.make(self, cm, _m.can_glow, Vector3(0.7, 0.3, 0.7), p + Vector3(0, 0.2, 0), [_nearest(lights, p)])


# ================================================================== escalators, signs, facade

func _build_specials() -> void:
	floor_y = 0.0
	if floors == 2:
		_escalators()
	for r: Dictionary in stores:
		_store_sign(r)
	for a: Dictionary in anchors:
		if a.floor == 0:
			_anchor_signs(a)
	if village:
		_build_village()
		return
	_court_dome()
	_facade()


## A pair of escalators in the court void, up toward the east walkway.
func _escalators() -> void:
	var xt := court.end.x - court_wc
	var xb := xt - ESC_RUN
	for i in 2:
		var z := (i - 0.5) * (ESC_W + 0.3)
		escalators.append({x0 = xb, x1 = xt, z = z, up = i == 0})
		_escalator(xb, xt, z)


## One escalator from (xb, y0) up a storey to (xt, y0 + SH).
func _escalator(xb: float, xt: float, z: float, y0 := 0.0) -> void:
	var ang := atan2(SH, xt - xb)
	var L := Vector2(xt - xb, SH).length()
	var ext := 0.6
	var dir := Vector3(cos(ang), sin(ang), 0)
	var a := Vector3(xb, y0, z) - dir * ext
	var b := Vector3(xt, y0 + SH, z)
	var mid := (a + b) / 2.0
	var len := a.distance_to(b)
	var normal := Vector3(-sin(ang), cos(ang), 0)
	# Truss under the steps (collision on its top: the walking surface).
	var body := StaticBody3D.new()
	body.set_meta("material", "steel")
	body.position = mid - normal * 0.45
	body.rotation.z = ang
	var sh := BoxShape3D.new()
	sh.size = Vector3(len, 0.9, ESC_W)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(len, 0.9, ESC_W + 0.06)
	mi.mesh = bm
	mi.material_override = _m.esc_truss
	body.add_child(mi)
	var steps := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(len, 0.02, ESC_W - 0.25)
	steps.mesh = sm
	steps.material_override = _m.esc_steps
	steps.position = Vector3(0, 0.455, 0)
	body.add_child(steps)
	add_child(body)
	# Balustrades: glass panels, black handrails.
	for s in [-1.0, 1.0]:
		var g := MeshInstance3D.new()
		var gm := BoxMesh.new()
		gm.size = Vector3(len, 0.85, 0.02)
		g.mesh = gm
		g.material_override = _m.rail_glass
		g.position = mid + normal * 0.45 + Vector3(0, 0, s * (ESC_W / 2.0 - 0.06))
		g.rotation.z = ang
		add_child(g)
		var hr := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(len + 0.4, 0.05, 0.09)
		hr.mesh = hm
		hr.material_override = _m.rail_black
		hr.position = mid + normal * 0.9 + Vector3(0, 0, s * (ESC_W / 2.0 - 0.06))
		hr.rotation.z = ang
		add_child(hr)
		var side := MeshInstance3D.new()
		var sdm := BoxMesh.new()
		sdm.size = Vector3(len, 0.3, 0.04)
		side.mesh = sdm
		side.material_override = _m.chrome
		side.position = mid + normal * 0.1 + Vector3(0, 0, s * (ESC_W / 2.0 + 0.0))
		side.rotation.z = ang
		add_child(side)
	# Comb plates at both ends, and a link for the AI.
	box(Vector3(1.2, 0.03, ESC_W), Vector3(xb - 0.6 - ext, y0 + 0.015, z), _m.chrome, "steel", 0.0, false)
	var link := NavigationLink3D.new()
	link.bidirectional = true
	link.start_position = Vector3(xb - ext - 0.5, y0, z)
	link.end_position = Vector3(xt + 0.6, y0 + SH, z)
	add_child(link)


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


## The store's name over its front, on a lit sign band (a rolling grille rolled
## up in its housing over an open front).
func _store_sign(r: Dictionary) -> void:
	var fs := _store_front(r)
	if fs in ["xmin", "xmax"]:
		_store_sign_x(r, fs)
		return
	var front: bool = fs == "zmin"
	var zf: float = r.z0 if front else r.z1
	var out := -1.0 if front else 1.0          # from the wall into the concourse
	var y0: float = r.floor * SH
	var cx: float = (r.x0 + r.x1) / 2.0
	var w: float = r.x1 - r.x0
	var face := zf + out * (INT_T / 2.0 + 0.01)
	var col: Color = (_f as TheaterFurniture).neon_cols[absi(hash(r.sign)) % 6]
	if r.shop == "vacant":
		col = Color(0.85, 0.85, 0.85)
	var bw := minf(w - 1.0, 6.0)
	box(Vector3(bw, 0.42, 0.06), Vector3(cx, y0 + 3.1, face + out * 0.03), _m.sign_back, "sheet_metal", 0.0, false)
	_label(r.sign, Vector3(cx, y0 + 3.1, face + out * 0.07), int(clampf(bw * 9.0, 28.0, 40.0)), col, 0.0 if out > 0.0 else PI, Color(1, 1, 1, 0.25))
	if r.get("grille", false):
		var ow := minf(w - 0.8, maxf(2.0, w * 0.75))
		box(Vector3(ow + 0.2, 0.18, 0.2), Vector3(cx, y0 + 2.79, face + out * 0.1), _m.chrome, "steel", 0.0, false)


## The same for a store down the T, facing across it (x).
func _store_sign_x(r: Dictionary, fs: String) -> void:
	var xf: float = r.x0 if fs == "xmin" else r.x1
	var out := -1.0 if fs == "xmin" else 1.0
	var y0: float = r.floor * SH
	var cz: float = (r.z0 + r.z1) / 2.0
	var w: float = r.z1 - r.z0
	var face := xf + out * (INT_T / 2.0 + 0.01)
	var col: Color = (_f as TheaterFurniture).neon_cols[absi(hash(r.sign)) % 6]
	if r.shop == "vacant":
		col = Color(0.85, 0.85, 0.85)
	var bw := minf(w - 1.0, 6.0)
	box(Vector3(0.06, 0.42, bw), Vector3(face + out * 0.03, y0 + 3.1, cz), _m.sign_back, "sheet_metal", 0.0, false)
	_label(r.sign, Vector3(face + out * 0.07, y0 + 3.1, cz), int(clampf(bw * 9.0, 28.0, 40.0)), col, out * PI / 2.0, Color(1, 1, 1, 0.25))
	if r.get("grille", false):
		var ow := minf(w - 0.8, maxf(2.0, w * 0.75))
		box(Vector3(0.2, 0.18, ow + 0.2), Vector3(face + out * 0.1, y0 + 2.79, cz), _m.chrome, "steel", 0.0, false)


func _anchor_signs(a: Dictionary) -> void:
	var cx: float = (a.x0 + a.x1) / 2.0
	var top: float = floors * SH if floors == 2 else 2.0 * SH
	var nm: String = "FOR LEASE" if a.closed else a.label
	if a.end == 0.0:
		_label(nm, Vector3(cx, top - 1.6, a.z0 - EXT_T / 2.0 - 0.05), 150, Color(1, 1, 1), PI, Color(0.1, 0.1, 0.1, 0.6))
		_label(nm, Vector3(cx, 3.3, a.z1 + INT_T / 2.0 + 0.05), 110, Color(1, 1, 1), 0.0, Color(0.1, 0.1, 0.1, 0.6))
		return
	_label(nm, Vector3(cx, top - 1.6, a.z1 + EXT_T / 2.0 + 0.05), 190, Color(1, 1, 1), 0.0, Color(0.1, 0.1, 0.1, 0.6))
	# Over its mall entrance, inside.
	var xe: float = a.x1 if a.end < 0.0 else a.x0
	var out := 1.0 if a.end < 0.0 else -1.0
	_label(nm, Vector3(xe + out * (INT_T / 2.0 + 0.05), 3.3, a.get("mouth", 0.0)), 120, Color(1, 1, 1), out * PI / 2.0, Color(0.1, 0.1, 0.1, 0.6))


## A glass dome over the court on a short drum.
func _court_dome() -> void:
	var c := court.get_center()
	var top := floors * SH if floors == 2 else 2.0 * SH
	var rad := minf(court.size.x, court.size.y) / 2.0 - (court_wc if floors == 2 else 3.0) + 0.2
	if rad < 2.0:
		return
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = rad
	sm.height = rad * 1.0
	sm.is_hemisphere = true
	sm.radial_segments = 24
	sm.rings = 8
	dome.mesh = sm
	dome.material_override = _m.skylight
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome.position = Vector3(c.x, top + ROOF_T + 0.6, c.y)
	add_child(dome)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = rad - 0.15
	tm.outer_radius = rad + 0.15
	tm.rings = 32
	tm.ring_segments = 6
	ring.mesh = tm
	ring.material_override = _m.fascia
	ring.position = Vector3(c.x, top + ROOF_T + 0.6, c.y)
	add_child(ring)
	var drum := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = rad + 0.1
	dm.bottom_radius = rad + 0.1
	dm.height = 0.6
	dm.radial_segments = 24
	dm.cap_top = false
	dm.cap_bottom = false
	drum.mesh = dm
	drum.material_override = _m.fascia
	drum.position = Vector3(c.x, top + ROOF_T + 0.3, c.y)
	add_child(drum)


func _facade() -> void:
	floor_y = 0.0
	var ent: Dictionary = plan.filter(func(r): return r.kind == "entrance" and not r.get("side", false))[0]
	var cx: float = (ent.x0 + ent.x1) / 2.0
	var ew: float = ent.x1 - ent.x0
	var top := 2.0 * SH
	match style:
		"classic":
			# The arched truss over the doors, the name over it, two flag poles.
			var ar := ew / 2.0 - 0.4
			var segs := 14
			for i in segs:
				var a0 := PI * i / segs
				var a1 := PI * (i + 1) / segs
				var p0 := Vector2(cos(a0), sin(a0)) * ar
				var p1 := Vector2(cos(a1), sin(a1)) * ar
				var m := (p0 + p1) / 2.0
				var seg := box(Vector3(p0.distance_to(p1) + 0.04, 0.16, 0.16), Vector3(cx + m.x, 3.1 + m.y * 0.55, Z1 + 1.6), _m.fascia, "steel", 0.0, false)
				seg.rotation.z = atan2((p1.y - p0.y) * 0.55, p1.x - p0.x)
			for s in [-1.0, 1.0]:
				cylinder(0.12, 3.1, Vector3(cx + s * ar, 1.55, Z1 + 1.6), _m.fascia, "steel")
			for i in 5:
				var t := -ar + 2.0 * ar * (i + 0.5) / 5.0
				box(Vector3(0.06, 0.06, 1.6), Vector3(cx + t, 3.1 + sqrt(maxf(0.0, ar * ar - t * t)) * 0.55, Z1 + 0.8), _m.fascia, "steel", 0.0, false)
			_label("%s MALL" % mall_name, Vector3(cx, top - 0.9, Z1 + EXT_T / 2.0 + 0.05), 120, Color(0.12, 0.12, 0.14))
			for s in [-1.0, 1.0]:
				cylinder(0.08, 11.0, Vector3(cx + s * (ew / 2.0 - 0.8), 5.5, Z1 + 3.5), _m.chrome, "steel")
		"modern":
			# A cantilevered canopy, the name in light, palms along the front.
			box(Vector3(ew + 3.0, 0.4, 3.2), Vector3(cx, 3.3, Z1 + 1.6), _m.canopy, "sheet_metal")
			box(Vector3(ew + 3.0, 0.03, 3.2), Vector3(cx, 3.09, Z1 + 1.6), _m.can_glow, "sheet_metal", 0.0, false)
			_label("%s" % mall_name, Vector3(cx, top - 1.0, Z1 + EXT_T / 2.0 + 0.05), 130, Color(1.0, 0.95, 0.85), 0.0, Color(0.3, 0.2, 0.1, 0.6))
			var x := _bounds.position.x + 6.0
			while x < _bounds.end.x - 6.0:
				if absf(x - cx) > ew / 2.0 + 3.0:
					var n := Node3D.new()
					n.position = Vector3(x, 0.0, Z1 + 1.6)
					add_child(n)
					(_f as MallFurniture).planter(n, 1.6, 1.6)
				x += _rng.randf_range(9.0, 14.0)
		_:
			# Brick piers either side of the doors, a cap band along the top, an awning.
			for s in [-1.0, 1.0]:
				box(Vector3(1.2, top + 1.6, 1.2), Vector3(cx + s * (ew / 2.0 + 0.3), (top + 1.6) / 2.0, Z1 + 0.5), _m.brick, "brick")
			box(Vector3(ew + 1.2, 1.0, 0.5), Vector3(cx, top + 1.1, Z1 + 0.4), _m.cap_band, "concrete")
			box(Vector3(ew, 0.12, 2.4), Vector3(cx, 3.2, Z1 + 1.2), _m.awning, "sheet_metal")
			_label("%s MALL" % mall_name, Vector3(cx, top - 0.6, Z1 + EXT_T / 2.0 + 0.05), 110, Color(0.35, 0.18, 0.08))
	# A cap band along the whole front in every style.
	box(Vector3(_bounds.size.x, 0.45, 0.4), Vector3(_bounds.get_center().x, (2.0 * SH if floors == 2 else SH) + ROOF_T + 0.25, Z1 + 0.2), _m.cap_band, "concrete", 0.0, false)
	_pylon()


## The road sign: the mall's name and its anchors.
func _pylon() -> void:
	var px: float = _bounds.end.x - 4.0 if _rng.randf() < 0.5 else _bounds.position.x + 4.0
	var pz := front_line + 51.0
	for s in [-1.0, 1.0]:
		cylinder(0.25, 8.0, Vector3(px + s * 2.2, 4.0, pz), _m.canopy, "steel")
	box(Vector3(5.6, 1.6, 0.6), Vector3(px, 8.6, pz), _m.canopy, "sheet_metal")
	var names: Array = []
	for a: Dictionary in anchors:
		if a.floor == 0:
			names.append(a.label)
	for s in [-1.0, 1.0]:
		_label(mall_name, Vector3(px, 8.65, pz + s * 0.31), 80, Color(1, 1, 1), 0.0 if s > 0.0 else PI, Color(0, 0, 0, 0.6))
		_label("\n".join(names), Vector3(px, 6.6, pz + s * 0.26), 50, Color(0.1, 0.1, 0.12), 0.0 if s > 0.0 else PI)
	box(Vector3(5.2, 1.8, 0.5), Vector3(px, 6.6, pz), _m.sign_light, "sheet_metal")


# ================================================================== site

func _ground() -> void:
	floor_y = 0.0
	var site := _bounds.merge(Rect2(_bounds.position.x, _bounds.end.y, _bounds.size.x, 62.0)).grow(30.0)
	box(Vector3(site.size.x, 2.0, site.size.y), Vector3(site.get_center().x, -1.0, site.get_center().y), _m.lawn, "concrete")


func _lot() -> void:
	floor_y = 0.0
	var bx0 := _bounds.position.x
	var bx1 := _bounds.end.x
	box(Vector3(bx1 - bx0 + 4.0, 0.02, front_line - Z1 + 4.0), Vector3((bx0 + bx1) / 2.0, 0.012, (Z1 + front_line + 4.0) / 2.0), _m.concrete, "concrete", 0.0, false)
	lot_z = front_line + 4.0
	var depth := 44.0
	lot_rect = Rect2(bx0 - 2.0, lot_z, bx1 - bx0 + 4.0, depth)
	box(Vector3(lot_rect.size.x, 0.02, depth), Vector3(lot_rect.get_center().x, 0.0, lot_rect.get_center().y), _m.asphalt, "concrete", 0.0, false)
	box(Vector3(lot_rect.size.x, 0.12, 0.2), Vector3(lot_rect.get_center().x, 0.06, lot_z), flat("curb", Color(0.62, 0.62, 0.6)), "concrete", 0.0, false)
	var white := flat("stripe", Color(0.92, 0.92, 0.88))
	var rows := [[lot_z + 7.0, 1.0], [lot_z + 12.4, -1.0], [lot_z + 19.6, 1.0], [lot_z + 25.0, -1.0], [lot_z + 32.2, 1.0]]
	var sw := 2.75
	var n := int((lot_rect.size.x - 6.0) / sw)
	var x0 := lot_rect.get_center().x - n * sw / 2.0
	for row: Array in rows:
		var z0: float = row[0]
		for i in n + 1:
			box(Vector3(0.1, 0.005, 5.3), Vector3(x0 + i * sw, 0.013, z0 + 2.65), white, "concrete", 0.0, false)
		for i in n:
			if _rng.randf() < 0.35:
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
			x += 22.0


# ================================================================== materials

func _glow_mat(c: Color, energy: float) -> Material:
	return mat("mall_glow_%s_%.1f" % [c.to_html(), energy], func():
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = energy
		return m)


func _materials() -> void:
	super()
	var t := textures
	_m.mall_floor = t.pick_named("floors/marble", ["checker", "carrara", "crema", "nero", "granite", "travertine", "diamond"], [_m.hall_floor], _rng) if _rng.randf() < 0.55 else t.pick_named("floors/tile", ["porcelain"], [_m.hall_floor], _rng)
	if style == "classic" and _rng.randf() < 0.5:
		_m.mall_floor = t.pick("floors/terrazzo", [_m.hall_floor], _rng)
	_m.anchor_floor = t.pick_named("floors/tile", ["porcelain"], [_m.vct], _rng)
	_m.food_floor = t.pick_named("floors/tile", ["porcelain", "ceramic", "quarry"], [_m.vct], _rng)
	_m.sealed = flat("sealed_concrete", Color(0.55, 0.55, 0.53), 0.5)
	var wallc: Color = [Color(0.95, 0.94, 0.9), Color(0.9, 0.88, 0.82), Color(0.93, 0.93, 0.93)][_rng.randi() % 3]
	_m.mall_wall = flat("mall_wall_%s" % wallc.to_html(), wallc, 0.8)
	_m.anchor_wall = flat("anchor_wall", Color(0.9, 0.89, 0.86), 0.85)
	_m.food_wall = flat("food_wall_%d" % (_rng.randi() % 3), [Color(0.95, 0.85, 0.6), Color(0.85, 0.92, 0.88), Color(0.95, 0.9, 0.82)][_rng.randi() % 3], 0.8)
	_m.service_wall = t.pick_named("walls", ["cmu_white", "cmu_grey", "cmu_ivory"], [_paints[0]], _rng)
	_m.mall_ceiling = flat("mall_ceiling", Color(0.93, 0.93, 0.92), 0.9)
	# The mall's own texture pack (make_mall_textures.py), on its own dice so the layout
	# rolls stay the same: concourse walls in plaster, stone, slats or board-formed
	# concrete; tiled food court walls; anchor walls; ceilings.
	var look := RandomNumberGenerator.new()
	look.seed = layout_seed * 131 + 17
	if look.randf() < 0.75:
		_m.mall_wall = t.pick_named("walls", ["mall_plaster", "mall_stone", "mall_slat", "mall_concrete", "travertine"], [_m.mall_wall], look)
	if look.randf() < 0.6:
		_m.anchor_wall = t.pick_named("walls", ["mall_plaster", "mall_brick_painted", "mall_concrete"], [_m.anchor_wall], look)
	if look.randf() < 0.65:
		_m.food_wall = t.pick_named("walls/tile", ["mall_mosaic", "subway", "glazed_4in_white"], [_m.food_wall], look)
	if look.randf() < 0.7:
		_m.mall_ceiling = t.pick_named("ceilings", ["mall_gypsum", "mall_act", "mall_metal", "plaster_smooth"], [_m.mall_ceiling], look)
	_m.slab_white = flat("slab_white", Color(0.9, 0.9, 0.88), 0.85)
	_m.fascia = flat("mall_fascia", Color(0.96, 0.96, 0.95), 0.6)
	_m.chrome = flat("mall_rail_chrome", Color(0.82, 0.83, 0.85), 0.2, 0.85)
	_m.rail_black = flat("rail_black", Color(0.08, 0.08, 0.09), 0.4, 0.5)
	_m.rail_glass = mat("rail_glass", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.75, 0.88, 0.9, 0.2)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.05
		m.metallic = 0.2
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m)
	_m.skylight = mat("skylight", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.8, 0.92, 1.0, 0.18)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.05
		m.metallic = 0.1
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m)
	_m.esc_truss = flat("esc_truss", Color(0.75, 0.76, 0.78), 0.3, 0.7)
	_m.esc_steps = textured("esc_steps", img_boards(Color(0.25, 0.25, 0.27), Color(0.1, 0.1, 0.11), 16, true, 64, 0.0), 0.4, 0.4)
	_m.can_glow = _glow_mat(Color(1.0, 0.95, 0.85), 1.4)
	_m.sign_back = flat("sign_back", Color(0.12, 0.12, 0.13), 0.5)
	_m.sign_light = _glow_mat(Color(0.95, 0.95, 0.92), 0.9)
	_m.canopy = flat("mall_canopy", Color(0.22, 0.22, 0.24), 0.4, 0.5)
	_m.awning = flat("mall_awning", [Color(0.15, 0.35, 0.25), Color(0.5, 0.1, 0.1), Color(0.15, 0.2, 0.4)][_rng.randi() % 3], 0.8)
	_m.cap_band = flat("cap_band_%s" % style, Color(0.42, 0.3, 0.2) if style == "stucco" else Color(0.92, 0.91, 0.88), 0.8)
	match style:
		"classic":
			_m.ext_main = t.pick_named("exterior/stucco", ["white", "cream"], [flat("eifs_white", Color(0.92, 0.91, 0.88), 0.9)], _rng)
			_m.entry_ext = _m.ext_main
			_m.anchor_ext = _m.brick if _rng.randf() < 0.5 else _m.ext_main
		"modern":
			_m.ext_main = t.pick_named("exterior/stone", ["ashlar", "sandstone", "limestone"], [flat("stone_panel", Color(0.82, 0.76, 0.66), 0.8)], _rng)
			_m.entry_ext = _m.ext_main
			_m.anchor_ext = _m.ext_main
		_:
			_m.ext_main = t.pick_named("exterior/stucco", ["tan", "cream"], [flat("eifs_tan", Color(0.82, 0.74, 0.6), 0.9)], _rng)
			_m.entry_ext = _m.ext_main
			_m.anchor_ext = _m.ext_main
	_paints = []
	for c: Color in [Color(0.95, 0.95, 0.93), Color(0.85, 0.85, 0.83), Color(0.9, 0.86, 0.8), Color(0.82, 0.86, 0.9), Color(0.2, 0.2, 0.22), Color(0.88, 0.82, 0.86)]:
		_paints.append(flat("store_paint_%s" % c.to_html(), c, 0.85))
	_m.hall_paint = _paints[0]
	_m.store_floors = [_m.vct, t.pick_named("floors/wood", ["lvp"], [_m.vct], _rng), t.pick_named("floors/tile", ["porcelain"], [_m.vct], _rng), _m.carpet,
		t.pick_named("floors/wood", ["lvp", "oak"], [_m.vct], _rng)]
	# Stores: wallpapers, painted brick and slat walls among the paints; parquet,
	# herringbone, carpet tile and granite among the floors.
	for w: String in ["mall_wallpaper_stripe", "mall_wallpaper_damask", "mall_brick_painted", "mall_slat", "mall_plaster_warm", "mall_wallpaper_grasscloth", "mall_plaster_s", "mall_plaster_blush"]:
		_paints.append(t.pick_named("walls", [w], [_paints[look.randi() % 4]], look))
	for w: Array in [["floors/wood", ["herringbone", "parquet"]], ["floors/carpet", ["mall_carpet_tile"]], ["floors/marble", ["granite"]]]:
		_m.store_floors.append(t.pick_named(w[0], w[1], [_m.vct], look))


# ================================================================== furniture

func _furnish_all() -> void:
	# Store finishes first (their walls are drawn already, so just floors here).
	await super()


func _furnish_room(r: Dictionary) -> void:
	match r.kind:
		"concourse": _concourse(r)
		"court": _court(r)
		"walk": _walk(r)
		"entrance": _entrance(r)
		"store": _shop(r)
		"anchor": _anchor(r)
		"food_court": _food_court(r)
		"restroom": _restroom(r)
		"office": _office(r)
		"service": _service(r)


func _mf() -> MallFurniture:
	return _f as MallFurniture


## Down the middle of a wing: planters, benches either side of them, a kiosk now and then, the directory.
func _concourse(r: Dictionary) -> void:
	# The wings run along x down z = 0; the T along z down its middle.
	var along_z: bool = (r.z1 - r.z0) > (r.x1 - r.x0)
	var lo: float = r.z0 if along_z else r.x0
	var hi: float = r.z1 if along_z else r.x1
	var mid: float = (r.x0 + r.x1) / 2.0 if along_z else (r.z0 + r.z1) / 2.0
	var R := func(t: float, c: float, a: float, b: float) -> Rect2:
		# A rect a long (down the concourse) by b across, centred at t along, c across.
		return Rect2(mid + c - b / 2.0, t - a / 2.0, b, a) if along_z else Rect2(t - a / 2.0, mid + c - b / 2.0, a, b)
	var turn := 90.0 if along_z else 0.0
	var x: float = lo + _rng.randf_range(5.0, 8.0)
	var k := 0
	while x < hi - 4.0:
		match k % 3:
			0:
				_place(r, "street_tree" if village else "planter", 1.8, 1.8, {at = R.call(x, 0.0, 1.8, 1.8), rot = 0.0, tries = 1})
				for s in [-1.0, 1.0]:
					_place(r, "mall_bench", 1.8, 0.5, {at = R.call(x, s * 1.6, 1.8, 0.5), rot = turn + (0.0 if s > 0.0 else 180.0), tries = 1})
			1:
				if _rng.randf() < 0.75:
					if _rng.randf() < 0.15:
						# A massage chair kiosk: two chairs back to back.
						for s in [-1.0, 1.0]:
							_place(r, "massage_chair", 0.9, 1.2, {at = R.call(x + s * 0.6, 0.0, 0.9, 1.2), rot = turn + 90.0 * s, tries = 1})
					else:
						_place(r, "kiosk_cart", 2.4, 1.2, {at = R.call(x, 0.0, 2.4, 1.2), rot = turn, tries = 1, args = [_rng.randi() % MallFurniture.KIOSK_GOODS]})
			2:
				if _rng.randf() < 0.4:
					_place(r, "directory", 1.2, 0.3, {at = R.call(x, 0.0, 1.2, 0.3), rot = turn + 90.0, tries = 1})
		x += _rng.randf_range(7.0, 10.0)
		k += 1
	_place(r, "trash_cabinet", 0.6, 0.45, {sides = ["xmin", "xmax"] if along_z else ["zmin", "zmax"]})


func _court(r: Dictionary) -> void:
	var c := court.get_center()
	var esc_x0 := INF
	for e: Dictionary in escalators:
		esc_x0 = minf(esc_x0, e.x0 - 1.5)
		r.items.append(Rect2(e.x0 - 1.4, e.z - ESC_W / 2.0 - 0.1, e.x1 - e.x0 + 1.4, ESC_W + 0.2))
	var feat_x := c.x - court.size.x * 0.18 if floors == 2 else c.x
	if xmas:
		var h := (floors * SH if floors == 2 else 2.0 * SH) - 0.8
		_place(r, "christmas_tree", 3.6, h, {at = Rect2(feat_x - 2.4, c.y - 2.4, 4.8, 4.8), rot = 0.0, tries = 1})
	else:
		_place(r, "fountain", 4.0, 4.0, {at = Rect2(feat_x - 2.0, c.y - 2.0, 4.0, 4.0), rot = 0.0, tries = 1})
	for s in [-1.0, 1.0]:
		_place(r, "planter", 1.6, 1.6, {at = Rect2(r.x0 + 1.5, c.y + s * 3.5 - 0.8, 1.6, 1.6), rot = 0.0, tries = 1})
		_place(r, "mall_bench", 1.8, 0.5, {at = Rect2(feat_x - 0.9, c.y + s * 3.6 - 0.25, 1.8, 0.5), rot = 0.0 if s > 0.0 else 180.0, tries = 1})
	_place(r, "directory", 1.2, 0.3, {sides = ["xmin"]})
	_place(r, "kiosk_cart", 2.4, 1.2, {center = true})


func _walk(r: Dictionary) -> void:
	if r.x1 - r.x0 > 12.0 and _rng.randf() < 0.6:
		var x: float = r.x0 + (r.x1 - r.x0) * _rng.randf_range(0.3, 0.7)
		var store_side := "zmax" if r.z0 > 0.0 else "zmin"
		_place(r, "mall_bench", 1.8, 0.5, {sides = [store_side]})
	_place(r, "trash_cabinet", 0.6, 0.45, {sides = ["zmin", "zmax"]})


func _entrance(r: Dictionary) -> void:
	for s in [-1.0, 1.0]:
		_place(r, "hedge_planter" if plan_type != "block" else "planter", 1.4, 1.4, {sides = ["xmin" if s < 0.0 else "xmax"]})
	_place(r, "directory", 1.2, 0.3, {sides = ["xmin", "xmax"]})
	if not village:
		_hang_on(r, "zmax" if r.z0 > 0.0 else "zmin", "exit_sign", 0.4, (r.x0 + r.x1) / 2.0, [], true)


## A store, stocked by what it sells.
func _shop(r: Dictionary) -> void:
	var front: String = _store_front(r)
	var back := _opposite(front)
	# The walls either side of the front, the width across it and the depth back from it.
	var along_x: bool = front in ["zmin", "zmax"]
	var s0: String = "xmin" if along_x else "zmin"
	var s1: String = "xmax" if along_x else "zmax"
	var w: float = (r.x1 - r.x0) if along_x else (r.z1 - r.z0)
	var dep: float = (r.z1 - r.z0) if along_x else (r.x1 - r.x0)
	var mf := _mf()
	var pal := absi(hash(r.sign)) % 8
	match r.shop:
		"apparel":
			_place(r, "wall_shelves", maxf(0.8, minf(4.0, w - 1.5)), 0.45, {sides = [back], tall = true, args = [pal]})
			_place(r, "fitting_rooms", maxf(0.8, minf(3.4, w - 2.0)), 1.3, {sides = [s0, s1], tall = true})
			for side in [s0, s1]:
				_place(r, "clothing_rail", 2.4, 0.6, {sides = [side]})
				_place(r, "clothing_rail", 2.4, 0.6, {sides = [side]})
			for i in int(w * dep / 25.0):
				_place(r, "round_rack" if _rng.randf() < 0.5 else "display_table", 1.0 if _rng.randf() < 0.5 else 1.4, 1.0, {center = true})
			_place(r, "mannequin", 0.5, 0.5, {sides = [front]})
			_place(r, "mannequin", 0.5, 0.5, {sides = [front]})
			_place(r, "cash_wrap", 2.0, 0.7, {sides = [back, s0, s1]})
		"shoes":
			for side in [s0, s1, back]:
				_place(r, "shoe_wall", maxf(0.8, minf(3.6, _across_len(r, side) - 1.4)), 0.4, {sides = [side], tall = true})
			for i in 3:
				_place(r, "try_bench", 1.6, 0.5, {center = true})
			_place(r, "display_table", 1.2, 0.8, {sides = [front]})
			_place(r, "cash_wrap", 1.8, 0.7, {sides = [back]})
		"electronics":
			for side in [s0, s1]:
				_place(r, "wall_shelves", maxf(0.8, minf(3.6, _across_len(r, side) - 1.6)), 0.45, {sides = [side], tall = true, args = [pal]})
			for i in maxi(1, int(dep / 4.5)):
				_place(r, "device_table", 2.4, 0.9, {center = true})
			_place(r, "cash_wrap", 2.2, 0.7, {sides = [back]})
		"jewelry":
			for side in [s0, s1]:
				_place(r, "jewelry_case", 2.0, 0.6, {sides = [side]})
				_place(r, "jewelry_case", 2.0, 0.6, {sides = [side]})
			_place(r, "jewelry_case", maxf(0.8, minf(2.4, w - 2.0)), 0.6, {sides = [back]})
			_place(r, "office_safe", 0.7, 0.65, {sides = [back], corner = true})
		"books":
			_grid_of(r, front, "shelving", 1.2, 0.45, 1.6, 1.8, 2.5, 1.4, 0.9)
			_place(r, "display_table", 1.4, 0.9, {sides = [front]})
			_place(r, "cash_wrap", 1.8, 0.7, {sides = [s0, s1]})
		"toys", "sporting":
			for side in [s0, s1, back]:
				_place(r, "wall_shelves", maxf(0.8, minf(3.6, _across_len(r, side) - 1.4)), 0.45, {sides = [side], tall = true, args = [pal]})
			for i in int(w * dep / 30.0):
				_place(r, "display_table" if r.shop == "toys" else "clothing_rail", 1.6, 0.9, {center = true})
			_place(r, "cash_wrap", 1.8, 0.7, {sides = [front, s0, s1]})
		"food":
			var fc: Color = mf.neon_cols[pal % 6]
			_place(r, "food_counter", minf(w - 0.8, 4.5), 3.0, {sides = [back], args = [fc]})
			for i in 2:
				_place(r, "high_top", 0.8, 0.8, {center = true})
		"salon":
			for side in [s0, s1]:
				for i in 2:
					_place(r, "salon_station", 1.2, 1.2, {sides = [side]})
			_place(r, "waiting_chairs", 1.6, 0.55, {sides = [front]})
			_place(r, "cash_wrap", 1.4, 0.6, {sides = [front, back]})
		"games":
			for side in [s0, s1]:
				for i in 3:
					_place(r, "arcade_cabinet", 0.7, 0.85, {sides = [side], tall = true})
			_place(r, "claw_machine", 0.95, 0.95, {sides = [back], tall = true})
			_place(r, "wall_shelves", maxf(0.8, minf(3.0, w - 2.0)), 0.45, {sides = [back], tall = true, args = [pal]})
			_place(r, "cash_wrap", 1.8, 0.7, {sides = [front, back]})
		"pharmacy":
			# The pharmacy counter across the back, aisles of shelving, the register by the door.
			_place(r, "pharmacy_counter", maxf(1.6, minf(5.0, w - 1.6)), 1.4, {sides = [back], tall = true})
			_grid_of(r, front, "gondola", 1.8, 0.9, 2.8, 2.2, 2.2, 3.2, 0.9, [pal])
			_place(r, "cash_wrap", 1.6, 0.7, {sides = [s0, s1]})
		"music":
			# Record bins down the middle, CDs and posters on the walls, a listening counter.
			for side in [s0, s1]:
				_place(r, "wall_shelves", maxf(0.8, minf(3.6, _across_len(r, side) - 1.6)), 0.45, {sides = [side], tall = true, args = [pal]})
			for i in maxi(2, int(w * dep / 14.0)):
				_place(r, "record_bin", 1.4, 0.75, {center = true})
			_place(r, "cash_wrap", 1.8, 0.7, {sides = [back]})
		"phones":
			_place(r, "phone_wall", maxf(0.8, minf(4.0, w - 1.2)), 0.45, {sides = [back], tall = true})
			for side in [s0, s1]:
				_place(r, "phone_wall", maxf(0.8, minf(3.0, _across_len(r, side) - 2.0)), 0.45, {sides = [side], tall = true})
			_place(r, "device_table", 2.0, 0.9, {center = true})
			_place(r, "cash_wrap", 1.4, 0.6, {sides = [s0, s1, front]})
		"pets":
			# Fish tanks down one wall, puppy pens down the other, food on the back wall.
			for i in 2:
				_place(r, "aquarium", 1.6, 0.6, {sides = [s0]})
			_place(r, "pet_pens", maxf(1.8, minf(4.5, _across_len(r, s1) - 2.0)), 0.9, {sides = [s1]})
			_place(r, "wall_shelves", maxf(0.8, minf(4.0, w - 2.0)), 0.45, {sides = [back], tall = true, args = [pal]})
			_place(r, "gondola", 1.8, 0.9, {center = true, args = [pal]})
			_place(r, "cash_wrap", 1.8, 0.7, {sides = [front]})
		"optical":
			for side in [s0, s1]:
				_place(r, "frame_wall", maxf(0.8, minf(3.6, _across_len(r, side) - 1.6)), 0.4, {sides = [side], tall = true})
			_place(r, "frame_wall", maxf(0.8, minf(2.4, w - 2.0)), 0.4, {sides = [back], tall = true})
			_place(r, "display_table", 1.2, 0.7, {center = true})
			_place(r, "waiting_chairs", 1.6, 0.55, {sides = [front]})
			_place(r, "cash_wrap", 1.4, 0.6, {sides = [back, s0, s1]})
		"beauty":
			for side in [s0, s1, back]:
				_place(r, "cosmetics_wall", maxf(0.8, minf(3.6, _across_len(r, side) - 1.4)), 0.45, {sides = [side], tall = true})
			for i in maxi(1, int(w * dep / 30.0)):
				_place(r, "jewelry_case", 1.6, 0.6, {center = true})
			_place(r, "salon_station", 1.2, 1.2, {sides = [s0, s1]})
			_place(r, "cash_wrap", 1.6, 0.7, {sides = [back, front]})
		"home":
			for side in [s0, s1]:
				_place(r, "wall_shelves", maxf(0.8, minf(3.6, _across_len(r, side) - 1.6)), 0.45, {sides = [side], tall = true, args = [pal]})
			for i in maxi(2, int(w * dep / 16.0)):
				_place(r, "home_display", 1.6, 0.9, {center = true})
			_place(r, "recliner", 0.9, 0.9, {sides = [back]})
			_place(r, "cash_wrap", 1.8, 0.7, {sides = [back, front]})
		"kids":
			_place(r, "wall_shelves", maxf(0.8, minf(4.0, w - 1.5)), 0.45, {sides = [back], tall = true, args = [pal]})
			for side in [s0, s1]:
				_place(r, "clothing_rail", 1.6, 0.5, {sides = [side]})
				_place(r, "clothing_rail", 1.6, 0.5, {sides = [side]})
			for i in int(w * dep / 22.0):
				_place(r, "round_rack" if _rng.randf() < 0.6 else "display_table", 0.9, 0.9, {center = true})
			_place(r, "display_table", 1.2, 0.8, {sides = [front]})
			_place(r, "cash_wrap", 1.6, 0.7, {sides = [back, s0, s1]})
		"hats":
			for side in [s0, s1, back]:
				_place(r, "hat_wall", maxf(0.8, minf(3.6, _across_len(r, side) - 1.4)), 0.4, {sides = [side], tall = true})
			_place(r, "sunglass_spinner", 0.6, 0.6, {center = true})
			_place(r, "sunglass_spinner", 0.6, 0.6, {center = true})
			_place(r, "cash_wrap", 1.4, 0.6, {sides = [front, back]})
		"candy":
			_place(r, "pick_n_mix", maxf(1.2, minf(3.6, w - 1.6)), 0.6, {sides = [back], tall = true})
			for side in [s0, s1]:
				_place(r, "pick_n_mix", maxf(1.2, minf(3.0, _across_len(r, side) - 1.8)), 0.6, {sides = [side], tall = true})
			_place(r, "display_table", 1.2, 0.8, {center = true})
			_place(r, "cash_wrap", 1.4, 0.6, {sides = [front]})
		"formal":
			# Gowns or suits on forms by the window, rails round the walls, the
			# fitting rooms and the mirror platform at the back.
			var bridal := _rng.randf() < 0.5
			for i in 2:
				_place(r, "gown_form" if bridal else "mannequin", 0.9 if bridal else 0.5, 0.9 if bridal else 0.5, {sides = [front]})
			for side in [s0, s1]:
				_place(r, "clothing_rail", 2.4, 0.6, {sides = [side]})
			_place(r, "fitting_rooms", maxf(0.8, minf(3.4, w - 3.4)), 1.3, {sides = [back], tall = true})
			_place(r, "mirror_platform", 2.0, 2.0, {sides = [back, s0, s1]})
			_place(r, "waiting_chairs", 1.6, 0.55, {sides = [s0, s1]})
			_place(r, "cash_wrap", 1.6, 0.7, {sides = [front, s0, s1]})
		"photo":
			# The shooting area at the back (backdrop, two softboxes), a counter and
			# chairs up front.
			_place(r, "photo_backdrop", minf(3.0, w - 1.4), 2.4, {sides = [back], tall = true})
			_place(r, "softbox", 0.6, 0.6, {center = true})
			_place(r, "softbox", 0.6, 0.6, {center = true})
			_place(r, "waiting_chairs", 1.6, 0.55, {sides = [s0, s1]})
			_place(r, "cash_wrap", 1.4, 0.6, {sides = [front]})
		_:
			for i in _rng.randi_range(2, 5):
				_place(r, "boxes", 0.6, 0.5)
			_place(r, "shelving", 1.2, 0.45, {tall = true})


## A department store: cosmetics and jewelry by the mall entrance, racks and
## tables in departments, fitting rooms and shoe walls round the walls, registers.
func _anchor(r: Dictionary) -> void:
	var w: float = r.x1 - r.x0
	var d: float = r.z1 - r.z0
	var mall_side: String = r.mall_side
	var far := _opposite(mall_side)
	if r.closed:
		# Closed down: empty floor, a few boxes and bare shelving left behind.
		for i in _rng.randi_range(4, 8):
			_place(r, "boxes", 0.6, 0.5)
		for i in 3:
			_place(r, "shelving", 1.2, 0.45, {tall = true})
		_place(r, "cash_wrap", 3.0, 0.8, {center = true})
		return
	# Cosmetics island: a square of cases near the mall doors.
	if r.end != 0.0:
		var ix: float = (r.x1 - 8.0) if r.end < 0.0 else (r.x0 + 8.0)
		for s in [-1.0, 1.0]:
			_place(r, "jewelry_case", 2.4, 0.6, {at = Rect2(ix - 1.2, r.get("mouth", 0.0) + s * 4.0 - 0.3, 2.4, 0.6), rot = 0.0, tries = 1})
			_place(r, "jewelry_case", 2.4, 0.6, {at = Rect2(ix - 1.2, r.get("mouth", 0.0) + s * 7.0 - 0.3, 2.4, 0.6), rot = 0.0, tries = 1})
	else:
		for s in [-1.0, 1.0]:
			var cx: float = (r.x0 + r.x1) / 2.0 + s * 4.0
			_place(r, "jewelry_case", 2.4, 0.6, {at = Rect2(cx - 1.2, r.z1 - 6.0, 2.4, 0.6), rot = 0.0, tries = 1})
	# Departments: racks, tables and mannequins in a loose grid.
	var n := int(w * d / 22.0)
	for i in n:
		var pick := _rng.randi() % 5
		match pick:
			0, 1: _place(r, "round_rack", 1.0, 1.0, {center = true})
			2: _place(r, "clothing_rail", 2.4, 0.6, {center = true})
			3: _place(r, "display_table", 1.6, 1.0, {center = true})
			_: _place(r, "mannequin", 0.5, 0.5, {center = true})
	for side: String in ["zmin", "zmax", far]:
		_place(r, "shoe_wall" if _rng.randf() < 0.4 else "wall_shelves", 4.0, 0.45, {sides = [side], tall = true})
		_place(r, "wall_shelves", 4.0, 0.45, {sides = [side], tall = true})
	_place(r, "fitting_rooms", 4.4, 1.3, {sides = ["zmin", "zmax"], tall = true})
	for i in 2:
		_place(r, "cash_wrap", 3.0, 0.8, {center = true})
	_hang_on(r, mall_side, "exit_sign", 0.4, r.get("mouth", 0.0) if r.end != 0.0 else (r.x0 + r.x1) / 2.0, [], true)


func _food_court(r: Dictionary) -> void:
	var w: float = r.x1 - r.x0 - 1.8
	var n := clampi(int(w / 4.2), 3, 6)
	var cw := (w - 0.2) / n
	var foods: Array = FOODS.duplicate()
	_shuffle(foods)
	var mf := _mf()
	for i in n:
		var x0: float = r.x0 + 0.2 + i * cw
		var col: Color = mf.neon_cols[i % 6]
		var res := _place(r, "food_counter", cw - 0.2, 3.0, {at = Rect2(x0 + 0.1, r.z0 + 0.1, cw - 0.2, 3.0), rot = 0.0, tries = 1, args = [col]})
		if not res.is_empty():
			_label(foods[i], Vector3(x0 + cw / 2.0, r.floor * SH + 2.75, r.z0 + 3.1 + 0.09), 48, Color(1, 1, 1), 0.0, col.darkened(0.5))
	_grid_of(r, "zmin", "food_table", 1.8, 1.8, 2.6, 2.6, 4.6, 1.6, 0.8)
	_place(r, "trash_cabinet", 0.6, 0.45, {sides = ["xmin", "xmax"]})
	_place(r, "trash_cabinet", 0.6, 0.45, {sides = ["xmin", "xmax"]})
	_place(r, "planter", 1.4, 1.4, {sides = ["zmax"], corner = true})


func _service(r: Dictionary) -> void:
	# The block's run along x (the stores' side toward the concourse); the T's along z.
	var along_z: bool = (r.z1 - r.z0) > (r.x1 - r.x0)
	var side: String
	if along_z:
		side = "xmax" if r.get("out_side", "xmin") == "xmin" else "xmin"
	else:
		side = "zmin" if r.z0 > 0.0 else "zmax"
	var lo: float = r.z0 if along_z else r.x0
	var hi: float = r.z1 if along_z else r.x1
	var x: float = lo + _rng.randf_range(4.0, 9.0)
	while x < hi - 3.0:
		var pick := _rng.randi() % 3
		match pick:
			0: _place(r, "boxes", 0.6, 0.5, {at = _against(r, side, x - 0.3, x + 0.3, 0.5), rot = ROT[side], tries = 1})
			1: _place(r, "trash_can", 0.6, 0.6, {at = _against(r, side, x - 0.3, x + 0.3, 0.6), rot = ROT[side], tries = 1})
			_: _hang_on(r, side, "fire_extinguisher", 0.35, x)
		x += _rng.randf_range(8.0, 14.0)
	var ends: Array = ["zmin", "zmax"] if along_z else ["xmin", "xmax"]
	var sides: Array = ["xmin", "xmax"] if along_z else ["zmin", "zmax"]
	for e in ends:
		if not _doors_on(r, e).is_empty():
			_hang_on(r, e, "exit_sign", 0.4, (r.x0 + r.x1) / 2.0 if along_z else (r.z0 + r.z1) / 2.0, [], true)
	for o: Dictionary in r.openings:
		if o.kind == "door" and o.side in sides and _pieces_of(r, o.side).size() > 0:
			_hang_on(r, o.side, "exit_sign", 0.4, o.c, [], true)


# ================================================================== occupants

func _how_many(rng: RandomNumberGenerator) -> int:
	return clampi(7 + roundi(stores.size() * 0.22) + rng.randi_range(-1, 1), 8, 18)


## Kinds of room someone is always in (the last first).
func _first_kinds() -> Array:
	return ["food_court", "court"]


func _spawn_enemies() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed * 7 + 11
	var n := _how_many(rng)
	var cands: Array = plan.filter(func(r): return r.kind not in ["stair", "void", "service", "elevator"] and r.spots.size() > 4)
	_shuffle(cands, rng)
	for k: String in _first_kinds():
		for r: Dictionary in cands:
			if r.kind == k:
				cands.erase(r)
				cands.insert(0, r)
				break
	var knives := 1 if n >= 10 else 0
	for i in n:
		var r: Dictionary = cands[i % cands.size()]
		var spots: Array = r.spots
		var at: Vector3 = spots[rng.randi() % spots.size()] + Vector3(0, 0.05, 0)
		var look := Vector3((r.x0 + r.x1) / 2.0, at.y, (r.z0 + r.z1) / 2.0)
		var doors: Array = r.openings.filter(func(o): return o.kind != "window")
		if not doors.is_empty():
			look = _opening_point(r, doors[rng.randi() % doors.size()]) + Vector3(0, at.y, 0)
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
