class_name StripMall
extends LevelKit
## The strip mall: a safe stop between missions, a drive from the cabin in the truck
## (no hostiles). A one-storey row of five shops behind a covered sidewalk, a parking
## lot out front and the road beyond it.
##   Lucky Pawn (the end unit): sell what you've brought back, buy guns, parts,
##     optics, magazines, ammo and gear. The stock is on the counter (A at the
##     register); it changes after every mission. Glass cases, the gun wall behind
##     the counter, guitars, tools and electronics; a back room with the safe.
##   Pine Creek Drug (next door): everything medical (MedDB.STOCK), from gauze to a surgery
##     kit. It only buys medical things. Aisles of shelves, the pharmacist's counter at the
##     back with the drug shelves behind it.
##   The other three: storefronts with their windows papered over, "Coming soon".
## The pickup is parked in the lot: A on it to drive home.
## Built once in code, the same every time (no random layout); the pawn shop's stock
## is rolled per character and saved with them.

const UNIT_D := 18.3                  ## 60 ft deep.
const FRONT_Z := 0.0                  ## Storefront line.
const BACK_Z := -UNIT_D
const BLD_X0 := -20.5
const BLD_X1 := 20.5
const PAWN_X1 := -11.35               ## The pawn shop: 30 ft wide, the west end.
const DRUG_X1 := -3.39                ## The pharmacy: 26 ft wide, next door.
const ROOF_Y := 4.6
const PARAPET_Y := 5.8
const CANOPY_Z := 2.7                 ## The covered sidewalk.
const CANOPY_Y := 3.35
const CEIL_Y := 3.35                  ## The pawn shop's lay-in ceiling (11 ft).
const DIVIDE_Z := -12.2               ## Sales floor / back room.
const COUNTER_Z := -8.4               ## The back counter's customer face.
const WALL_T := 0.3
const UNITS := [  # x0, x1, sign
	[BLD_X0, PAWN_X1, "LUCKY PAWN"], [PAWN_X1, DRUG_X1, "PINE CREEK DRUG"], [DRUG_X1, 4.57, "COMING SOON"],
	[4.57, 12.53, "COMING SOON"], [12.53, BLD_X1, "COMING SOON"],
]
const TRUCK_AT := Vector3(6.0, 0.0, 18.4)
const STOCK_SIZE := Vector2i(12, 14)
const DRUG_STOCK_SIZE := Vector2i(8, 10)

var player: Player
var truck: Truck
var counter: ShopCounter
var pawnbroker: Npc
var drug_counter: ShopCounter
var pharmacist: Npc
var _f: Furniture
var _hud: Node
var _inv_was_open := false

var brick: Material
var cmu: Material
var asphalt: Material
var sidewalk: Material
var vct: Material
var act: Material
var dark_glass: Material
var steel: Material
var slat: Material


func _ready() -> void:
	DisplayServer.screen_set_keep_on(true)
	Ballistics.debug_enabled = false
	_rng.seed = 2001
	_materials()
	_f = MallFurniture.new(self, _rng)
	_environment()
	_ground()
	_lot()
	_building()
	for i in range(2, UNITS.size()):
		_closed_unit(UNITS[i])
	_pawn_shop()
	_pharmacy()
	_trees()
	floor_y = 0.0
	batch_meshes()
	batch_fixtures()

	truck = Truck.new(Profiles.HOME_SCENE if _profiles() else "res://scenes/stash_house.tscn", "the cabin")
	truck.name = "Truck"
	truck.position = TRUCK_AT
	add_child(truck)

	player = Player.new()
	player.name = "Player"
	player.position = truck.exit_point() if truck.is_inside_tree() else TRUCK_AT + Vector3(-1.8, 0.05, -0.6)
	player.rotation.y = 0.0               # facing the shops
	add_child(player)
	var hud: Node = load("res://scripts/hud.gd").new()
	hud.player = player
	add_child(hud)
	_hud = hud
	var pr := _profiles()
	if pr:
		pr.arrival = ""


func _profiles() -> Node:
	var pr := get_node_or_null("/root/Profiles")
	return pr if pr and pr.current else null


func _process(_d: float) -> void:
	# Closing the inventory (after trading) saves what you carry, your cash and the stock.
	var open: bool = _hud != null and _hud.inventory != null and _hud.inventory.is_open()
	if _inv_was_open and not open:
		var pr := _profiles()
		if pr:
			pr.store_player(player)
	_inv_was_open = open


## The shops' stock into the character's save (Profiles saves the file).
func save_shops() -> void:
	var pr := _profiles()
	if pr == null or counter == null:
		return
	pr.current.shops["pawn"] = {missions = int(pr.current.stats.missions), stock = SaveCodec.grid_to(counter.grid),
		closed = counter.is_closed(), held = _held_back}
	if drug_counter:
		pr.current.shops["pharmacy"] = {missions = int(pr.current.stats.missions), stock = SaveCodec.grid_to(drug_counter.grid), closed = drug_counter.is_closed()}


# ------------------------------------------------------------------ look

## Indoors: the shops (walls included, so the sun doesn't light their insides) and the
## covered sidewalk under the canopy.
func _indoor_rects() -> Array:
	var w := BLD_X1 - BLD_X0
	return [
		[Rect2(BLD_X0 - WALL_T, BACK_Z - WALL_T, w + 2.0 * WALL_T, UNIT_D + WALL_T), -1.0, ROOF_Y],
		[Rect2(BLD_X0 - 0.3, FRONT_Z, w + 0.6, CANOPY_Z), -1.0, CANOPY_Y],
	]


func _materials() -> void:
	brick = textured("sm_brick", img_brick(Color(0.66, 0.5, 0.36), Color(0.78, 0.74, 0.66)), 0.9)
	cmu = textured("sm_cmu", img_brick(Color(0.78, 0.77, 0.73), Color(0.62, 0.61, 0.58)), 1.6)
	asphalt = textured("sm_asphalt", img_noise(Color(0.2, 0.2, 0.21), 0.12, 32, 21), 2.5, 0.95)
	sidewalk = textured("sm_sidewalk", img_noise(Color(0.66, 0.65, 0.62), 0.06, 32, 22), 1.5)
	vct = textured("sm_vct", img_checker(Color(0.78, 0.77, 0.72), Color(0.55, 0.52, 0.46), 32, 2), 0.61)
	act = textured("sm_act", img_checker(Color(0.9, 0.9, 0.88), Color(0.86, 0.86, 0.84), 32, 2), 1.22, 1.0)
	slat = textured("sm_slat", img_boards(Color(0.88, 0.86, 0.8), Color(0.5, 0.5, 0.48), 16, false, 64, 0.0), 1.2)
	dark_glass = flat("sm_dark_glass", Color(0.06, 0.08, 0.1), 0.08, 0.6)
	steel = flat("sm_steel", Color(0.32, 0.33, 0.35), 0.45, 0.7)
	_mats["trim"] = flat("sm_alum", Color(0.55, 0.56, 0.57), 0.4, 0.6)


func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.64, 0.74, 0.84)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.62, 0.62)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.66, 0.74, 0.82)
	env.fog_density = 0.004
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 30, 0)
	sun.light_energy = 1.3
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 45.0
	add_child(sun)


func _ground() -> void:
	var grass := textured("grass", img_noise(Color(0.3, 0.36, 0.18), 0.14, 32, 11), 2.0, 1.0)
	box(Vector3(160.0, 0.3, 160.0), Vector3(0.0, -0.15, 0.0), grass, "concrete")


## The lot: two rows of spaces with a drive aisle between, the sidewalk and its curb,
## light poles, the road beyond.
func _lot() -> void:
	var white := flat("sm_paint", Color(0.92, 0.92, 0.88), 0.8)
	var yellow := flat("sm_yellow", Color(0.9, 0.75, 0.15), 0.8)
	box(Vector3(64.0, 0.04, 23.5), Vector3(0.0, 0.02, CANOPY_Z + 23.5 / 2.0), asphalt, "concrete")
	# Sidewalk along the front (6 in up), its curb.
	box(Vector3(BLD_X1 - BLD_X0 + 1.0, 0.15, CANOPY_Z + 0.3), Vector3(0.0, 0.075, CANOPY_Z / 2.0 - 0.15), sidewalk, "concrete")
	box(Vector3(BLD_X1 - BLD_X0 + 1.0, 0.16, 0.15), Vector3(0.0, 0.08, CANOPY_Z + 0.07), flat("sm_curb", Color(0.75, 0.74, 0.7)), "concrete")
	for x in [BLD_X0 - 0.2, BLD_X1 + 0.2]:          # ramps at the ends
		box(Vector3(1.2, 0.08, CANOPY_Z), Vector3(x + (-0.6 if x < 0 else 0.6), 0.04, CANOPY_Z / 2.0), sidewalk, "concrete")
	# Spaces: 9 ft wide, 18 ft deep, against the curb and on the far side of a 24 ft aisle.
	var row1 := Vector2(CANOPY_Z + 0.15, CANOPY_Z + 0.15 + 5.5)
	var row2 := Vector2(row1.y + 7.3, row1.y + 7.3 + 5.5)
	for row: Vector2 in [row1, row2]:
		var x := -27.4
		while x <= 27.5:
			box(Vector3(0.1, 0.005, 5.3), Vector3(x, 0.042, (row.x + row.y) / 2.0), white, "concrete", 0.0, false)
			x += 2.74
		for k in range(-9, 10):        # wheel stops
			if row == row1:
				box(Vector3(1.8, 0.12, 0.15), Vector3(-26.0 + k * 2.74 + 26.0, 0.1, row.x + 0.6), flat("sm_stop", Color(0.7, 0.69, 0.65)), "concrete")
	label3d_flat("FIRE LANE", Vector3(-24.0, 0.05, CANOPY_Z + 0.6), 64, Color(0.9, 0.2, 0.15), true)
	# Light poles down the aisle.
	for x in [-18.0, -2.0, 14.0]:
		cylinder(0.09, 7.5, Vector3(x, 3.75, row1.y + 3.65), steel, "steel")
		box(Vector3(0.9, 0.18, 0.45), Vector3(x, 7.45, row1.y + 3.65), steel, "steel", 0.0, false)
		box(Vector3(0.8, 0.02, 0.38), Vector3(x, 7.35, row1.y + 3.65), flat("sm_lens", Color(0.95, 0.95, 0.9)), "glass", 0.0, false)
	# The road: two lanes, a double yellow line, white edges.
	var road := textured("sm_road", img_noise(Color(0.16, 0.16, 0.17), 0.1, 32, 23), 2.5, 0.95)
	var rz := CANOPY_Z + 23.5 + 2.5
	box(Vector3(160.0, 0.04, 7.4), Vector3(0.0, 0.02, rz + 3.7), road, "concrete")
	for dz in [3.6, 3.8]:
		box(Vector3(160.0, 0.005, 0.1), Vector3(0.0, 0.042, rz + dz), yellow, "concrete", 0.0, false)
	for dz in [0.3, 7.1]:
		box(Vector3(160.0, 0.005, 0.12), Vector3(0.0, 0.042, rz + dz), white, "concrete", 0.0, false)
	# The driveway from the road into the lot.
	box(Vector3(9.0, 0.04, 2.5), Vector3(-6.0, 0.021, rz - 1.25), asphalt, "concrete")
	# A dumpster round the back and the shops' sign on a pylon by the road.
	var dump := flat("sm_dumpster", Color(0.15, 0.3, 0.2), 0.7, 0.3)
	box(Vector3(1.9, 1.2, 1.2), Vector3(BLD_X1 - 3.0, 0.6, BACK_Z - 2.0), dump, "steel")
	box(Vector3(1.95, 0.06, 1.25), Vector3(BLD_X1 - 3.0, 1.23, BACK_Z - 2.0), flat("sm_lid", Color(0.08, 0.08, 0.08)), "plastic", 0.0, false)
	cylinder(0.15, 6.0, Vector3(-14.0, 3.0, rz - 3.5), steel, "steel")
	cylinder(0.15, 6.0, Vector3(-10.0, 3.0, rz - 3.5), steel, "steel")
	box(Vector3(5.0, 2.4, 0.4), Vector3(-12.0, 6.6, rz - 3.5), flat("sm_pylon", Color(0.2, 0.2, 0.22)), "steel")
	box(Vector3(4.6, 2.0, 0.42), Vector3(-12.0, 6.6, rz - 3.5), _glow("sm_pylon_face", Color(0.95, 0.93, 0.85), 0.6), "plastic", 0.0, false)
	label3d_flat("PINE CREEK PLAZA\nLUCKY PAWN\nPINE CREEK DRUG", Vector3(-12.0, 6.6, rz - 3.5 + 0.22), 84, Color(0.12, 0.12, 0.14))
	label3d_flat("PINE CREEK PLAZA\nLUCKY PAWN\nPINE CREEK DRUG", Vector3(-12.0, 6.6, rz - 3.5 - 0.22), 84, Color(0.12, 0.12, 0.14), false, 180.0)


## Flat text on a face (not turned to the camera): signs, windows, paint on the lot.
func label3d_flat(text: String, pos: Vector3, size := 48, col := Color.WHITE, on_ground := false, yaw := 0.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 0
	l.modulate = col
	l.pixel_size = 0.004
	l.double_sided = false
	l.position = pos
	l.rotation_degrees = Vector3(-90.0 if on_ground else 0.0, yaw, 0.0)
	add_child(l)
	return l


func _glow(n: String, c: Color, e: float) -> StandardMaterial3D:
	return mat(n, func():
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = e
		return m)


## Pines behind the building and across the road, a strip of grass between.
func _trees() -> void:
	var bark := flat("sm_bark", Color(0.3, 0.22, 0.15), 0.95)
	var needles := flat("sm_needles", Color(0.15, 0.27, 0.15), 0.95)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var placed: Array[Vector2] = []
	var tries := 0
	while placed.size() < 70 and tries < 3000:
		tries += 1
		var p := Vector2(rng.randf_range(-70.0, 70.0), rng.randf_range(-60.0, 70.0))
		var behind := p.y < BACK_Z - 5.0
		var across := p.y > CANOPY_Z + 23.5 + 13.0
		var sides := absf(p.x) > 36.0 and p.y < CANOPY_Z + 22.0
		if not (behind or across or sides):
			continue
		var ok := true
		for q in placed:
			if q.distance_to(p) < 3.5:
				ok = false
				break
		if not ok:
			continue
		placed.append(p)
		var h := rng.randf_range(9.0, 15.0)
		cylinder(rng.randf_range(0.16, 0.26), h * 0.35, Vector3(p.x, h * 0.175, p.y), bark, "wood")
		for k in 3:
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = h * (0.22 - k * 0.05)
			cone.height = h * 0.4
			cone.radial_segments = 7
			cone.rings = 1
			var mi := MeshInstance3D.new()
			mi.mesh = cone
			mi.material_override = needles
			mi.position = Vector3(p.x, h * (0.4 + k * 0.2), p.y)
			add_child(mi)


# ------------------------------------------------------------------ the building

func _building() -> void:
	var w := BLD_X1 - BLD_X0
	var eifs := textured("sm_eifs", img_noise(Color(0.86, 0.8, 0.68), 0.04, 32, 24), 1.0)
	var cap := flat("sm_cap", Color(0.42, 0.24, 0.16), 0.6)
	# Back and end walls, brick, up to the parapet.
	box(Vector3(w, PARAPET_Y - 0.6, WALL_T), Vector3(0.0, (PARAPET_Y - 0.6) / 2.0, BACK_Z - WALL_T / 2.0), brick, "brick")
	for x in [BLD_X0 - WALL_T / 2.0, BLD_X1 + WALL_T / 2.0]:
		box(Vector3(WALL_T, PARAPET_Y - 0.6, UNIT_D + WALL_T), Vector3(x, (PARAPET_Y - 0.6) / 2.0, -UNIT_D / 2.0 - WALL_T / 2.0), brick, "brick")
	# Party walls between the units (block, to the roof).
	for i in range(1, UNITS.size()):
		var x: float = UNITS[i][0]
		box(Vector3(0.2, ROOF_Y, UNIT_D), Vector3(x, ROOF_Y / 2.0, -UNIT_D / 2.0), cmu, "brick")
	# The roof and, over the storefronts, the facade up to its parapet with a cap.
	box(Vector3(w + 0.6, 0.3, UNIT_D + 0.6), Vector3(0.0, ROOF_Y + 0.15, -UNIT_D / 2.0), flat("sm_roof", Color(0.35, 0.35, 0.36)), "concrete")
	box(Vector3(w + 0.6, PARAPET_Y - 3.0, 0.35), Vector3(0.0, 3.0 + (PARAPET_Y - 3.0) / 2.0, FRONT_Z + 0.17), eifs, "brick")
	box(Vector3(w + 0.8, 0.14, 0.5), Vector3(0.0, PARAPET_Y + 0.07, FRONT_Z + 0.17), cap, "concrete")
	# The canopy over the sidewalk on brick piers, its fascia.
	box(Vector3(w + 0.6, 0.25, CANOPY_Z - 0.3), Vector3(0.0, CANOPY_Y + 0.12, 0.35 + (CANOPY_Z - 0.3) / 2.0), eifs, "concrete")
	box(Vector3(w + 0.6, 0.5, 0.14), Vector3(0.0, CANOPY_Y + 0.15, CANOPY_Z - 0.05), cap, "concrete")
	var soffit := flat("sm_soffit", Color(0.9, 0.88, 0.82), 0.8)
	box(Vector3(w + 0.5, 0.02, CANOPY_Z - 0.3), Vector3(0.0, CANOPY_Y - 0.01, 0.35 + (CANOPY_Z - 0.3) / 2.0), soffit, "drywall", 0.0, false)
	var piers := [BLD_X0]
	for u: Array in UNITS:
		piers.append(u[1])
	for x: float in piers:
		box(Vector3(0.45, CANOPY_Y, 0.45), Vector3(x, CANOPY_Y / 2.0 + 0.15, CANOPY_Z - 0.3), brick, "brick")
	# Can lights in the soffit (lit look only: it's daytime).
	for u: Array in UNITS:
		box(Vector3(0.22, 0.01, 0.22), Vector3((u[0] + u[1]) / 2.0, CANOPY_Y - 0.025, 1.5), _glow("sm_can", Color(1.0, 0.95, 0.85), 0.5), "glass", 0.0, false)
	# The units' signs: light boxes on the facade above the canopy.
	var faces := [Color(0.95, 0.82, 0.25), Color(0.9, 0.96, 0.92), Color(0.92, 0.92, 0.9), Color(0.92, 0.92, 0.9), Color(0.92, 0.92, 0.9)]
	for i in UNITS.size():
		var u: Array = UNITS[i]
		var cx: float = (u[0] + u[1]) / 2.0
		var sw: float = (u[1] - u[0]) * 0.72
		box(Vector3(sw, 1.0, 0.22), Vector3(cx, 4.35, FRONT_Z + 0.46), flat("sm_signcan", Color(0.15, 0.15, 0.16), 0.5), "plastic", 0.0, false)
		box(Vector3(sw - 0.12, 0.88, 0.02), Vector3(cx, 4.35, FRONT_Z + 0.58), _glow("sm_signface_%d" % i, faces[i], 0.55), "plastic", 0.0, false)
		var txt: String = u[2]
		label3d_flat(txt, Vector3(cx, 4.35, FRONT_Z + 0.6), [150, 125, 110, 110, 110][i],
			[Color(0.6, 0.08, 0.06), Color(0.05, 0.42, 0.28), Color(0.35, 0.35, 0.37)][mini(i, 2)])
		# The unit number on the pier.
		label3d_flat(str(101 + i), Vector3(u[0] + 0.5, 2.85, FRONT_Z + 0.02), 40, Color(0.9, 0.9, 0.9))
	# Service doors round the back.
	for u: Array in UNITS:
		box(Vector3(0.95, 2.1, 0.06), Vector3(u[0] + 1.5, 1.05, BACK_Z - WALL_T - 0.02), steel, "steel")


## A shop not open yet: a storefront with its glass papered over and "Coming soon".
func _closed_unit(u: Array) -> void:
	var x0: float = u[0] + 0.1
	var x1: float = u[1] - 0.1
	var cx := (x0 + x1) / 2.0
	var alum: Material = _mats["trim"]
	# Knee wall, the glass, the head, mullions.
	box(Vector3(x1 - x0, 0.45, 0.25), Vector3(cx, 0.15 + 0.225, FRONT_Z), brick, "brick")
	box(Vector3(x1 - x0, 3.0 - 2.85, 0.25), Vector3(cx, 2.85 + 0.075 + 0.1, FRONT_Z), alum, "steel")
	box(Vector3(x1 - x0, 2.85 - 0.6, 0.04), Vector3(cx, 0.6 + (2.85 - 0.6) / 2.0, FRONT_Z), dark_glass, "glass")
	var paper := flat("sm_paper", Color(0.85, 0.8, 0.66), 0.95)
	var n := 5
	for k in n + 1:
		var x := x0 + (x1 - x0) * k / n
		box(Vector3(0.06, 2.5, 0.12), Vector3(x, 0.6 + 1.25, FRONT_Z + 0.04), alum, "steel", 0.0, false)
	for k in n:
		if k == n / 2:
			continue       # the door
		var x := x0 + (x1 - x0) * (k + 0.5) / n
		box(Vector3((x1 - x0) / n - 0.16, 1.9, 0.01), Vector3(x, 1.65, FRONT_Z - 0.03), paper, "wood", 0.0, false)
	var dx := x0 + (x1 - x0) * (n / 2 + 0.5) / n
	box(Vector3(0.9, 0.04, 0.03), Vector3(dx, 1.05, FRONT_Z + 0.07), alum, "steel", 0.0, false)          # push bar
	box(Vector3(0.95, 0.42, 0.01), Vector3(dx, 0.37, FRONT_Z + 0.025), dark_glass, "glass", 0.0, false)   # the door's bottom rail look
	label3d_flat("COMING SOON", Vector3(cx - (x1 - x0) / n, 1.8, FRONT_Z + 0.03), 90, Color(0.75, 0.12, 0.1))
	label3d_flat("SPACE AVAILABLE", Vector3(cx + (x1 - x0) / n, 1.8, FRONT_Z + 0.03), 54, Color(0.2, 0.2, 0.22))


# ------------------------------------------------------------------ Lucky Pawn

func _pawn_shop() -> void:
	var x0 := BLD_X0
	var x1 := PAWN_X1 - 0.1
	var cx := (x0 + x1) / 2.0
	_shopfront(x0, x1, true)
	# Neon in the windows.
	var red_neon := _glow("sm_neon_red", Color(1.0, 0.2, 0.15), 3.0)
	var blue_neon := _glow("sm_neon_blue", Color(0.3, 0.6, 1.0), 3.0)
	label3d_neon("PAWN", Vector3(x0 + 2.2, 2.1, FRONT_Z - 0.1), 160, Color(1.0, 0.25, 0.2))
	label3d_neon("OPEN", Vector3(x1 - 2.2, 2.2, FRONT_Z - 0.1), 110, Color(0.35, 0.7, 1.0))
	box(Vector3(1.3, 0.03, 0.03), Vector3(x0 + 2.2, 1.65, FRONT_Z - 0.1), red_neon, "glass", 0.0, false)
	box(Vector3(0.9, 0.03, 0.03), Vector3(x1 - 2.2, 1.9, FRONT_Z - 0.1), blue_neon, "glass", 0.0, false)
	label3d_flat("WE BUY GOLD\nGUNS - TOOLS - ELECTRONICS", Vector3(x0 + 2.2, 1.2, FRONT_Z - 0.03), 40, Color(1.0, 0.9, 0.3), false, 0.0).double_sided = true
	label3d_flat("HOURS\nMON-SAT 9-7", Vector3(cx + 0.33, 1.55, FRONT_Z + 0.03), 28, Color(0.95, 0.95, 0.95))

	var door_x := x1 - 1.4
	_shell(x0, x1, door_x, slat, vct)

	floor_y = 0.15
	_counters(x0, x1)
	_gun_wall(x0, x1)
	_floor_stock(x0, x1)
	_back_room(x0, x1, door_x)
	floor_y = 0.0


## An open shop's front: a knee wall, two breakable windows either side of the glass door,
## and (the pawn shop) a steel grille over each window.
func _shopfront(x0: float, x1: float, barred: bool) -> void:
	var cx := (x0 + x1) / 2.0
	var alum: Material = _mats["trim"]
	var door_w := 1.0
	# The knee wall stops either side of the door (nothing to step over).
	for side in [-1.0, 1.0]:
		var kx0: float = cx + side * (door_w / 2.0 + 0.05)
		var kx1: float = x0 if side < 0 else x1
		box(Vector3(absf(kx1 - kx0), 0.45, 0.25), Vector3((kx0 + kx1) / 2.0, 0.15 + 0.225, FRONT_Z), brick, "brick")
	box(Vector3(door_w + 0.1, 0.012, 0.3), Vector3(cx, 0.156, FRONT_Z), _mats["trim"], "steel", 0.0, false)   # flush threshold
	box(Vector3(x1 - x0, 0.6, 0.25), Vector3(cx, 2.85 + 0.3, FRONT_Z), alum, "steel")
	for side in [-1.0, 1.0]:
		var wx0: float = cx + side * (door_w / 2.0 + 0.05)
		var wx1: float = x0 + 0.05 if side < 0 else x1 - 0.05
		var ww: float = absf(wx1 - wx0)
		var wc: float = (wx0 + wx1) / 2.0
		for k in 2:
			var pw := ww / 2.0
			var px := minf(wx0, wx1) + pw * (k + 0.5)
			var pane := GlassPane.new()
			pane.size = Vector2(pw - 0.06, 2.85 - 0.6 - 0.06)
			pane.thickness = 0.008
			pane.material = mat("sm_storeglass", func():
				var m := StandardMaterial3D.new()
				m.albedo_color = Color(0.7, 0.8, 0.85, 0.22)
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.roughness = 0.05
				m.metallic = 0.3
				return m)
			pane.seed_value = _rng.randi() | 1
			pane.position = Vector3(px, 0.6 + (2.85 - 0.6) / 2.0, FRONT_Z)
			add_child(pane)
			box(Vector3(0.06, 2.25, 0.12), Vector3(minf(wx0, wx1) + pw * k, 1.725, FRONT_Z), alum, "steel", 0.0, false)
		box(Vector3(0.06, 2.25, 0.12), Vector3(maxf(wx0, wx1), 1.725, FRONT_Z), alum, "steel", 0.0, false)
		# Security bars outside the glass.
		var bars := int(ww / 0.13) if barred else 0
		for b in bars:
			box(Vector3(0.016, 2.2, 0.016), Vector3(minf(wx0, wx1) + (b + 0.5) * ww / bars, 1.75, FRONT_Z + 0.12), steel, "steel", 0.0, false)
		for y in ([0.75, 2.75] if barred else []):
			box(Vector3(ww, 0.04, 0.02), Vector3(wc, y, FRONT_Z + 0.12), steel, "steel", 0.0, false)
	var door := Door.new()
	door.width = door_w - 0.02
	door.height = 2.1
	door.thickness = 0.045
	door.ballistic = "glass"
	door.color = Color(0.55, 0.56, 0.57)
	door.label = "shop door"
	door.position = Vector3(cx, 0.15, FRONT_Z)
	add_child(door)
	box(Vector3(door_w + 0.1, 2.85 - 2.25, 0.2), Vector3(cx, 2.25 + 0.3, FRONT_Z), alum, "steel")      # transom over the door


## An open shop's inside: the floor, the walls in `finish`, the lay-in ceiling with its
## lights, and the wall across the back with a door at `door_x` to the back room.
func _shell(x0: float, x1: float, door_x: float, finish: Material, tile: Material) -> void:
	var cx := (x0 + x1) / 2.0
	# ---- inside: floor, the wall finish, the lay-in ceiling with troffers.
	box(Vector3(x1 - x0, 0.15, UNIT_D), Vector3(cx, 0.075, -UNIT_D / 2.0), flat("sm_slab", Color(0.6, 0.6, 0.58)), "concrete")
	floor_y = 0.15
	box(Vector3(x1 - x0, 0.01, -DIVIDE_Z), Vector3(cx, 0.005, DIVIDE_Z / 2.0), tile, "concrete", 0.0, false)
	box(Vector3(x1 - x0, 0.01, UNIT_D + DIVIDE_Z), Vector3(cx, 0.005, (DIVIDE_Z + BACK_Z) / 2.0), flat("sm_sealed", Color(0.55, 0.55, 0.53)), "concrete", 0.0, false)
	for x in [x0 + 0.01, x1 - 0.01]:
		box(Vector3(0.02, CEIL_Y - 0.15, -DIVIDE_Z), Vector3(x, (CEIL_Y - 0.15) / 2.0, DIVIDE_Z / 2.0), finish, "drywall", 0.0, false)
	floor_y = 0.0
	var room := {x0 = x0, z0 = DIVIDE_Z, x1 = x1, z1 = FRONT_Z, nb = 1, kind = "sales"}
	box(Vector3(x1 - x0, 0.02, -DIVIDE_Z), Vector3(cx, CEIL_Y + 0.01, DIVIDE_Z / 2.0), act, "drywall", 0.0, false)
	_shop_lights(room)
	# The wall between the sales floor and the back room, a door behind the counter.
	floor_y = 0.15
	wall(Vector2(x0, DIVIDE_Z), Vector2(x1, DIVIDE_Z), [[0.12, "drywall", finish]], 1.0,
		[{at = door_x - x0, w = 0.92, kind = "door", door = {label = "back room door", color = Color(0.5, 0.36, 0.22), ballistic = "solid_door"}}], CEIL_Y - 0.15)
	floor_y = 0.0
	box(Vector3(x1 - x0, 0.02, UNIT_D + DIVIDE_Z), Vector3(cx, CEIL_Y + 0.01, (DIVIDE_Z + BACK_Z) / 2.0), act, "drywall", 0.0, false)
	_shop_lights({x0 = x0, z0 = BACK_Z, x1 = x1, z1 = DIVIDE_Z, nb = 1, kind = "back"})


func label3d_neon(text: String, pos: Vector3, size: int, col: Color) -> void:
	var l := label3d_flat(text, pos, size, col, false, 0.0)
	l.double_sided = true
	l.outline_size = 8
	l.outline_modulate = Color(col.r * 0.5, col.g * 0.5, col.b * 0.5, 0.6)
	l.shaded = false
	var glow := OmniLight3D.new()
	glow.position = pos + Vector3(0, 0, -0.3)
	glow.light_color = col
	glow.light_energy = 0.6
	glow.omni_range = 2.2
	add_child(glow)


func _shop_lights(r: Dictionary) -> void:
	var w: float = r.x1 - r.x0
	var d: float = r.z1 - r.z0
	var lights: Array[OmniLight3D] = []
	var n := clampi(int(d / 5.0), 1, 3)
	for i in n:
		var l := OmniLight3D.new()
		l.position = Vector3((r.x0 + r.x1) / 2.0, CEIL_Y - 0.35, r.z0 + d * (i + 0.5) / n)
		l.light_color = Color(0.95, 0.97, 1.0)
		l.light_energy = 1.4
		l.omni_range = clampf(Vector2(w, d / n).length() / 2.0 + 0.6, 3.0, 9.0)
		l.omni_attenuation = 0.9
		l.add_to_group(LightFixture.GROUP)
		add_child(l)
		lights.append(l)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.6, 0.012, 1.2)
	var lit := _glow("sm_troffer", Color(0.95, 0.97, 1.0), 1.2)
	var nx := maxi(1, roundi(w / 3.0))
	var nz := maxi(1, roundi(d / 3.0))
	for i in nx:
		for j in nz:
			var p := Vector3(r.x0 + w * (i + 0.5) / nx, CEIL_Y - 0.008, r.z0 + d * (j + 0.5) / nz)
			var near: OmniLight3D = lights[0]
			for l in lights:
				if absf(l.position.z - p.z) < absf(near.position.z - p.z):
					near = l
			LightFixture.make(self, bm, lit, Vector3(0.6, 0.05, 1.2), p, [near])


## A piece of furniture at a spot on the floor (local +Z faces the room).
func _piece(fn: String, w: float, d: float, at: Vector2, rot: float) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(at.x, floor_y, at.y)
	n.rotation_degrees.y = rot
	add_child(n)
	_f.call(fn, n, w, d)
	return n


## Glass cases: across the back with the register (where you trade), and down the
## west wall. Jewelry, watches and handguns in them.
func _counters(x0: float, x1: float) -> void:
	var case_d := 0.6
	# The back counter, a gap at the east end for staff.
	var cw := (x1 - 1.1) - (x0 + 0.1)
	var ccx := x0 + 0.1 + cw / 2.0
	var segs := 4
	for k in segs:
		var sx := x0 + 0.1 + cw * (k + 0.5) / segs
		_piece("jewelry_case", cw / segs - 0.02, case_d, Vector2(sx, COUNTER_Z - case_d / 2.0), 180.0)
	# Handguns in the cases: the real models, lying on the velvet.
	var pistols := ["m1911", "glock30", "m9", "m1911_ww1", "mac10", "python", "m1911_tac", "deagle", "m29"]
	for i in pistols.size():
		# On its side on the velvet, muzzle along the case, alternating ways.
		var yaw := Basis(Vector3.UP, PI / 2.0 if i % 2 == 0 else -PI / 2.0)
		_display_gun(pistols[i], yaw * Basis(Vector3.FORWARD, PI / 2.0),
			Vector3(x0 + 0.5 + i * (cw - 0.9) / (pistols.size() - 1), floor_y + 0.755, COUNTER_Z - 0.3))
	# The register on the counter top: A here to trade.
	counter = ShopCounter.new("Lucky Pawn", STOCK_SIZE.x, STOCK_SIZE.y)
	counter.name = "PawnCounter"
	counter.keeper_title = "the pawnbroker"
	counter.position = Vector3(ccx + cw * 0.12, floor_y + 0.98, COUNTER_Z - 0.3)
	add_child(counter)
	# Look anywhere along the counter top (or at the pawnbroker) to trade.
	Interact.zone(counter, Vector3(cw, 0.5, case_d + 0.1), Vector3(-cw * 0.12, -0.05, 0.0))
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.45, 0.3, 0.4)
	cs.shape = sh
	cs.position.y = 0.15
	counter.add_child(cs)
	var reg := flat("sm_register", Color(0.18, 0.18, 0.2), 0.5)
	box(Vector3(0.42, 0.12, 0.36), Vector3(0, 0.06, 0), reg, "plastic", 0.0, false, counter)
	box(Vector3(0.3, 0.2, 0.04), Vector3(0, 0.25, -0.1), _glow("sm_regscreen", Color(0.3, 0.7, 0.4), 0.6), "glass", 0.0, false, counter)
	box(Vector3(0.24, 0.02, 0.12), Vector3(0, 0.13, 0.08), flat("sm_keys", Color(0.1, 0.1, 0.1)), "plastic", 0.0, false, counter)
	counter.shut = _stock_counter()      # still closed after what happened here: nobody's in
	if not counter.shut:
		_spawn_pawnbroker(Vector3(counter.position.x, floor_y, COUNTER_Z - case_d - 0.75))
	# Down the west wall: more cases, and a glass tower of watches by the door.
	for k in 3:
		_piece("jewelry_case", 1.6, case_d, Vector2(x0 + case_d / 2.0 + 0.05, -2.2 - k * 1.65), 90.0)
	_piece("jewelry_case", 0.6, 0.6, Vector2(x0 + 0.5, -0.9), 90.0)
	# A camera dome and a "smile" sign over the counter.
	_ball_fixture(Vector3(ccx, CEIL_Y - 0.08, COUNTER_Z + 0.5))
	label3d_flat("SMILE! YOU'RE ON CAMERA", Vector3(ccx, 2.75, DIVIDE_Z + 0.08), 36, Color(0.15, 0.15, 0.15))
	label3d_flat("ALL SALES FINAL - NO REFUNDS", Vector3(ccx, 2.5, DIVIDE_Z + 0.08), 30, Color(0.6, 0.1, 0.08))


## The pawnbroker, behind the counter facing the customers. The same person every
## visit.
func _spawn_pawnbroker(at: Vector3) -> void:
	var prng := RandomNumberGenerator.new()
	prng.seed = 777
	pawnbroker = Npc.new()
	pawnbroker.name = "Pawnbroker"
	pawnbroker.title = "Pawnbroker"
	pawnbroker.position = at
	pawnbroker.rotation.y = PI
	add_child(pawnbroker)
	pawnbroker.randomize_person(prng)
	counter.keeper = pawnbroker
	pawnbroker.set_meta("interact_as", counter)      # look at him to trade


func _ball_fixture(pos: Vector3) -> void:
	var m := SphereMesh.new()
	m.radius = 0.09
	m.height = 0.09
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = flat("sm_dome", Color(0.08, 0.08, 0.1), 0.15, 0.4)
	mi.position = pos
	add_child(mi)


## A gun put on display (no collision, not a pickup): the real model with its
## standard parts, turned by `basis`, then moved so the bottom of it sits at `rest`
## (its middle over rest.x/z).
func _display_gun(id: String, basis: Basis, rest: Vector3) -> Node3D:
	var d := ItemDB.get_def(id)
	if d == null or d.scene_path == "" or not ResourceLoader.exists(d.scene_path):
		return null
	var holder := Node3D.new()
	add_child(holder)
	var m: Node3D = (load(d.scene_path) as PackedScene).instantiate()
	holder.add_child(m)
	WeaponDB.assemble(InvItem.create(id), m)
	m.basis = basis
	var bb := AABB()
	var first := true
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree():
			continue
		var b := mi.global_transform * mi.get_aabb()
		bb = b if first else bb.merge(b)
		first = false
	holder.position = rest - Vector3(bb.get_center().x, bb.position.y, bb.get_center().z)
	return holder


## Behind the counter: a pegboard wall of long guns, stood up in a rack.
func _gun_wall(x0: float, x1: float) -> void:
	var z := DIVIDE_Z + 0.08
	var peg := textured("sm_pegboard", img_noise(Color(0.62, 0.5, 0.36), 0.05, 32, 25), 0.6)
	box(Vector3(x1 - x0 - 2.4, 2.3, 0.02), Vector3((x0 + x1) / 2.0 - 0.6, 1.5, z), peg, "wood", 0.0, false)
	var rack := flat("sm_rack", Color(0.25, 0.17, 0.1), 0.7)
	box(Vector3(x1 - x0 - 2.6, 0.12, 0.25), Vector3((x0 + x1) / 2.0 - 0.6, 0.45, z + 0.13), rack, "wood")
	box(Vector3(x1 - x0 - 2.6, 0.06, 0.12), Vector3((x0 + x1) / 2.0 - 0.6, 1.95, z + 0.07), rack, "wood", 0.0, false)
	var longs := ["akm", "m4a1", "m500", "r700", "mp5", "m16a2", "m1897_riot", "benelli_m4", "m4a1", "marlin1894"].filter(
		func(id): return ItemDB.get_def(id) != null)
	var n := longs.size()
	# Muzzle up (model -Z to +Y), the right side out to the room (+X to +Z).
	var upright := Basis(Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, -1, 0))
	for i in n:
		var x := x0 + 0.8 + i * (x1 - x0 - 3.4) / (n - 1)
		_display_gun(longs[i], upright, Vector3(x, floor_y + 0.51, z + 0.16))
		box(Vector3(0.12, 0.06, 0.03), Vector3(x, floor_y + 0.95, z + 0.05), flat("sm_tag", Color(0.95, 0.9, 0.5)), "wood", 0.0, false)


## The customers' side: guitars and power tools on the east slatwall, a TV wall,
## gondolas of electronics and video games, a bike.
func _floor_stock(x0: float, x1: float) -> void:
	var z0 := COUNTER_Z + 1.0
	# Guitars hung on the slatwall.
	var bodies := [Color(0.75, 0.35, 0.1), Color(0.1, 0.1, 0.12), Color(0.85, 0.82, 0.75), Color(0.55, 0.08, 0.06), Color(0.15, 0.3, 0.6)]
	for i in 5:
		var gz := z0 + 0.2 + i * 0.45
		var g := Node3D.new()
		g.position = Vector3(x1 - 0.06, floor_y + 1.5, gz)
		g.rotation_degrees.y = -90.0
		add_child(g)
		var bm := flat("sm_guitar_%d" % i, bodies[i], 0.35)
		box(Vector3(0.36, 0.45, 0.06), Vector3(0, -0.15, 0.04), bm, "wood", 0.0, false, g)
		box(Vector3(0.3, 0.2, 0.06), Vector3(0, 0.12, 0.04), bm, "wood", 0.0, false, g)
		box(Vector3(0.05, 0.62, 0.03), Vector3(0, 0.5, 0.05), flat("sm_neck", Color(0.3, 0.18, 0.08)), "wood", 0.0, false, g)
		box(Vector3(0.08, 0.14, 0.03), Vector3(0, 0.86, 0.05), flat("sm_headstock", Color(0.08, 0.08, 0.08)), "wood", 0.0, false, g)
	# Power tools on shelves past them.
	_piece("wall_shelves", 1.2, 0.45, Vector2(x1 - 0.25, -4.6), -90.0)
	# TVs on a wall unit at the front of the east wall.
	var tvs := Node3D.new()
	tvs.position = Vector3(x1 - 0.3, floor_y, -1.3)
	tvs.rotation_degrees.y = -90.0
	add_child(tvs)
	box(Vector3(2.0, 0.8, 0.5), Vector3(0, 0.4, 0), _f.wood, "wood", 0.0, true, tvs)
	for k in 3:
		_f.crt(tvs, 0.52, Vector3(-0.65 + k * 0.65, 0.8, 0.0))
	# Two gondolas down the middle (back to back shelves).
	for k in 2:
		var gx := (x0 + x1) / 2.0 + 0.6 + (k - 0.5) * 0.9
		_piece("wall_shelves", 3.0, 0.45, Vector2(gx, -4.0), -90.0 if k == 0 else 90.0)
	# A display table of video game consoles and phones.
	_piece("device_table", 1.6, 0.9, Vector2((x0 + x1) / 2.0 + 0.6, -6.6), 0.0)
	# A mountain bike against the front window.
	var bike := Node3D.new()
	bike.position = Vector3(x1 - 0.35, floor_y, -3.1)    # against the east wall between the tools and the TVs
	add_child(bike)
	var tyre := flat("sm_tyre", Color(0.05, 0.05, 0.05), 0.9)
	for wz in [-0.52, 0.52]:
		var wm := TorusMesh.new()
		wm.inner_radius = 0.3
		wm.outer_radius = 0.34
		var wmi := MeshInstance3D.new()
		wmi.mesh = wm
		wmi.material_override = tyre
		wmi.position = Vector3(0, 0.34, wz)
		wmi.rotation_degrees.z = 90.0
		bike.add_child(wmi)
	box(Vector3(0.04, 0.04, 1.0), Vector3(0, 0.6, 0), flat("sm_bikeframe", Color(0.1, 0.45, 0.2), 0.4, 0.3), "steel", 0.0, false, bike)
	box(Vector3(0.04, 0.5, 0.04), Vector3(0, 0.55, -0.25), flat("sm_bikeframe", Color(0.1, 0.45, 0.2), 0.4, 0.3), "steel", 0.0, false, bike)
	box(Vector3(0.5, 0.03, 0.03), Vector3(0, 0.95, 0.45), steel, "steel", 0.0, false, bike)
	# Posters: buy / sell / loan.
	label3d_flat("CASH LOANS\nON ANYTHING OF VALUE", Vector3(x0 + 0.03, 2.6, -4.0), 34, Color(0.1, 0.35, 0.15), false, 90.0)


## The back room: steel shelving of pawned goods with tags, the safe, a desk.
func _back_room(x0: float, x1: float, _door_x: float) -> void:
	_piece("shelving", 3.0, 0.6, Vector2(x0 + 2.0, BACK_Z + 0.4), 0.0)
	_piece("shelving", 3.0, 0.6, Vector2(x0 + 5.3, BACK_Z + 0.4), 0.0)
	_piece("gun_safe", 1.0, 0.7, Vector2(x0 + 0.45, DIVIDE_Z - 1.2), 90.0)
	_piece("desk", 1.5, 0.75, Vector2(x1 - 1.2, BACK_Z + 1.4), 180.0)
	_piece("boxes", 1.2, 1.0, Vector2(x1 - 0.8, DIVIDE_Z - 1.0), 0.0)
	_piece("filing_cabinet", 0.5, 0.6, Vector2(x0 + 0.35, BACK_Z + 2.4), 90.0)


# ------------------------------------------------------------------ Pine Creek Drug

func _pharmacy() -> void:
	var x0 := PAWN_X1 + 0.1
	var x1 := DRUG_X1 - 0.1
	var cx := (x0 + x1) / 2.0
	_shopfront(x0, x1, false)
	var green := Color(0.1, 0.85, 0.5)
	label3d_neon("Rx", Vector3(x0 + 1.9, 2.05, FRONT_Z - 0.1), 190, green)
	label3d_neon("OPEN", Vector3(x1 - 1.9, 2.2, FRONT_Z - 0.1), 110, Color(0.35, 0.7, 1.0))
	label3d_flat("FIRST AID - COLD & FLU\nPRESCRIPTIONS FILLED", Vector3(x0 + 1.9, 1.1, FRONT_Z + 0.03), 38, Color(0.95, 1.0, 0.97))
	label3d_flat("HOURS\nMON-SUN 8-10", Vector3(cx + 0.33, 1.55, FRONT_Z + 0.03), 28, Color(0.95, 0.95, 0.95))
	var paint := textured("sm_drug_wall", img_noise(Color(0.88, 0.92, 0.89), 0.02, 32, 26), 1.2)
	var tile := textured("sm_drug_vct", img_checker(Color(0.86, 0.87, 0.85), Color(0.74, 0.8, 0.77), 32, 2), 0.61)
	var door_x := x1 - 0.65
	_shell(x0, x1, door_x, paint, tile)
	# A green band round the walls at picture height.
	var band := flat("sm_drug_band", Color(0.08, 0.45, 0.32), 0.6)
	for x in [x0 + 0.03, x1 - 0.03]:
		box(Vector3(0.02, 0.22, -DIVIDE_Z), Vector3(x, 2.75, DIVIDE_Z / 2.0), band, "drywall", 0.0, false)

	floor_y = 0.15
	# The pharmacist's counter: across the back but for a gap at the east end, which leads
	# behind it and to the back room. The drug shelves stand against the wall behind.
	var deep := COUNTER_Z - DIVIDE_Z - 0.1
	var cw := (x1 - 1.35) - (x0 + 0.05)
	var ccx := x0 + 0.05 + cw / 2.0
	_piece("pharmacy_counter", cw, deep, Vector2(ccx, COUNTER_Z - deep / 2.0), 0.0)
	label3d_flat("PHARMACY", Vector3(ccx, 2.72, DIVIDE_Z + 0.14), 170, Color(0.08, 0.45, 0.32))
	# Three aisles of shelves, what's in them on a sign over each.
	var names := ["FIRST AID", "COLD & FLU", "VITAMINS"]
	for i in 3:
		var gx := x0 + 1.95 + i * 1.93
		for k in 2:
			_piece("gondola", 2.2, 0.75, Vector2(gx, -2.9 - k * 2.24), 90.0)
		var sign := Vector3(gx, 2.55, -1.75)
		box(Vector3(1.15, 0.3, 0.03), sign, band, "plastic", 0.0, false)
		label3d_flat(names[i], sign + Vector3(0, 0, 0.02), 46, Color(0.97, 0.98, 0.97))
		for s in [-0.45, 0.45]:
			box(Vector3(0.01, CEIL_Y - 2.7, 0.01), Vector3(sign.x + s, (CEIL_Y + 2.7) / 2.0, sign.z), steel, "steel", 0.0, false)
	# Shelves down both walls, the cooler, somewhere to sit while you wait.
	for k in 2:
		_piece("wall_shelves", 2.3, 0.36, Vector2(x0 + 0.22, -3.0 - k * 2.4), 90.0)
		_piece("wall_shelves", 2.3, 0.36, Vector2(x1 - 0.22, -3.0 - k * 2.4), -90.0)
	_piece("waiting_chairs", 1.7, 0.55, Vector2(x0 + 0.95, -0.75), 180.0)
	_piece("magazine_rack", 0.7, 0.35, Vector2(x1 - 0.6, -0.6), 180.0)
	_ball_fixture(Vector3(ccx, CEIL_Y - 0.08, COUNTER_Z + 0.6))

	# Where you trade: the counter top, or the pharmacist.
	drug_counter = ShopCounter.new("Pine Creek Drug", DRUG_STOCK_SIZE.x, DRUG_STOCK_SIZE.y)
	drug_counter.name = "DrugCounter"
	drug_counter.keeper_title = "the pharmacist"
	drug_counter.only = ItemDef.Category.MEDICAL
	drug_counter.position = Vector3(ccx, floor_y + 1.09, COUNTER_Z - 0.3)
	add_child(drug_counter)
	Interact.zone(drug_counter, Vector3(cw, 0.5, 0.7), Vector3(0, -0.05, 0.0))
	drug_counter.shut = _stock_pharmacy()
	if not drug_counter.shut:
		_spawn_pharmacist(Vector3(ccx, floor_y, COUNTER_Z - 1.35))
	# The back room: cartons, a desk, the fridge the vaccines are in.
	_piece("shelving", 3.0, 0.6, Vector2(x0 + 1.7, BACK_Z + 0.4), 0.0)
	_piece("desk", 1.5, 0.75, Vector2(x1 - 1.2, BACK_Z + 1.4), 180.0)
	_piece("boxes", 1.2, 1.0, Vector2(x0 + 0.9, DIVIDE_Z - 1.0), 0.0)
	_piece("filing_cabinet", 0.5, 0.6, Vector2(x0 + 0.35, BACK_Z + 2.4), 90.0)
	floor_y = 0.0


## The pharmacist, in a white coat: the same person every visit.
func _spawn_pharmacist(at: Vector3) -> void:
	var prng := RandomNumberGenerator.new()
	prng.seed = 4120
	pharmacist = Npc.new()
	pharmacist.name = "Pharmacist"
	pharmacist.title = "Pharmacist"
	pharmacist.position = at
	pharmacist.rotation.y = PI
	add_child(pharmacist)
	pharmacist.randomize_person(prng)
	var eq: Equipment = pharmacist.model.equipment
	for slot: String in ["head", "face", "vest", "back", "belt", "torso_outer"]:
		if eq.get_slot(slot):
			eq.unequip(slot)
	eq.equip(GearInstance.create("blazer", 0))
	var white := flat("sm_white_coat", Color(0.93, 0.94, 0.95), 0.9)
	for mi: MeshInstance3D in pharmacist.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).to_lower().contains("blazer") or String(mi.get_parent().name).to_lower().contains("blazer"):
			mi.material_override = white
	drug_counter.keeper = pharmacist
	pharmacist.set_meta("interact_as", drug_counter)


## The pharmacy's shelves: what was left last time, or a new delivery after a mission.
## True if it's still closed (the pharmacist was killed since the last mission).
func _stock_pharmacy() -> bool:
	var pr := _profiles()
	var saved: Dictionary = pr.current.shops.get("pharmacy", {}) if pr else {}
	var missions: int = int(pr.current.stats.missions) if pr else 0
	if not saved.is_empty() and int(saved.get("missions", -1)) == missions:
		SaveCodec.grid_fill(drug_counter.grid, saved.get("stock", {}))
		return bool(saved.get("closed", false))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s/%d/pharmacy" % [pr.current.id if pr else "test", missions])
	MedDB.roll_stock(drug_counter.grid, rng)
	return false


# ------------------------------------------------------------------ the stock

## Fill the counter: the character's saved stock, or a new one after a mission.
## True if the shop is still closed (its keeper was killed since the last mission).
func _stock_counter() -> bool:
	var pr := _profiles()
	var saved: Dictionary = pr.current.shops.get("pawn", {}) if pr else {}
	var missions: int = int(pr.current.stats.missions) if pr else 0
	if not saved.is_empty() and int(saved.get("missions", -1)) == missions:
		SaveCodec.grid_fill(counter.grid, saved.get("stock", {}))
		if not bool(saved.get("held", false)):
			_hold_back(pr, missions)
		_held_back = _held_back or bool(saved.get("held", false))
		return bool(saved.get("closed", false))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s/%d" % [pr.current.id if pr else "test", missions])
	_hold_back(pr, missions)               # first, so there's room for it
	roll_pawn_stock(counter.grid, rng)
	return false


var _held_back := false


## Under the Counter: something good, kept for you (a new one after each mission).
func _hold_back(pr: Node, missions: int) -> void:
	if pr == null or not pr.current.perks.has("under_the_counter"):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s/%d/held" % [pr.current.id, missions])
	var it := rare_item(rng)
	it.set_meta("held", true)
	_held_back = counter.grid.auto_place(it)


## A gun or part the shop doesn't usually have.
static func rare_item(rng: RandomNumberGenerator) -> InvItem:
	var ids := _existing(["m14", "aug", "r700", "benelli_m4", "m14", "aug", "k98k", "supp_762", "supp_556", "supp_45", "prism_4x", "scope_mildot"])
	var it := InvItem.create(ids[rng.randi() % ids.size()])
	if it.def.is_firearm():
		_unload(it)
	return it


## A pawn shop's stock: a few handguns and long guns (unloaded, an empty magazine in),
## spare magazines, boxes of loose rounds, gun parts, an optic or two, some gear.
## Big things go in first so they all fit.
static func roll_pawn_stock(grid: InvGrid, rng: RandomNumberGenerator) -> void:
	var items: Array[InvItem] = []
	var fmj := AmmoDB.get_ammo("45_1_fmj230")
	for i in rng.randi_range(2, 3):
		var roll := rng.randf()
		if roll < 0.35:
			var which := rng.randf()
			items.append(InvItem.pistol(fmj, 0, false, "m1911" if which < 0.6 else ("m1911_tac" if which < 0.85 else "m1911_ww1")))
		elif roll < 0.6:
			items.append(InvItem.glock30(fmj, 0, false))
		elif roll < 0.8:
			items.append(InvItem.m9(AmmoDB.get_ammo("9_1_fmj124"), 0, false))
		elif roll < 0.9:
			items.append(InvItem.python(AmmoDB.get_ammo("357_2_jsp158"), 0))
		elif roll < 0.95:
			items.append(InvItem.machine_pistol(fmj, 0, false))
		else:
			items.append(InvItem.glock18(AmmoDB.get_ammo("9_1_fmj124"), 0, false))
	for i in rng.randi_range(2, 3):
		var g := WeaponDB.loot_long_gun(rng)
		_unload(g)
		items.append(g)
	var mags := _existing(["mag_1911", "mag_1911_8", "mag_stanag", "mag_mp5", "mag_akm", "mag_g30", "mag_g21", "mag_g17", "mag_g17_19", "mag_g17_33", "mag_m9", "mag_m9_20", "mag_mac10", "mag_ump45", "mag_thompson", "mag_thompson_20", "mag_mp40", "mag_m14", "mag_m14_10", "mag_fal", "mag_aug", "mag_aug_42", "clip_garand", "mag_stg44", "mag_saiga", "mag_ppsh_71", "mag_ppsh_35"])
	for i in rng.randi_range(3, 5):
		items.append(InvItem.magazine(null, 0, mags[rng.randi() % mags.size()]))
	items.append(InvItem.create("speedloader_357"))
	var cals: Array = [".45 ACP", "5.56 NATO", "9x19mm", "12 gauge", ".308 Win", ".30-06", "7.62x39", "7.92x33 Kurz", "7.92x57 Mauser", "7.62x25 Tokarev", ".357 Magnum", ".38 Special"].filter(
		func(c): return not AmmoDB.all_for(c).is_empty())
	for i in rng.randi_range(4, 6):
		var loads := AmmoDB.all_for(cals[rng.randi() % cals.size()])
		var a: AmmoType = loads[rng.randi() % loads.size()]
		items.append(InvItem.rounds(a.id, rng.randi_range(20, 50) if a.caliber != "12 gauge" else 20))
	for i in rng.randi_range(3, 5):
		items.append(WeaponDB.loot_part(rng))
	var optics := _existing(["rds_micro", "holo", "prism_4x", "scope_mildot", "rds_pistol"])
	for i in rng.randi_range(1, 2):
		items.append(InvItem.create(optics[rng.randi() % optics.size()]))
	var gear := ["backpack", "vest", "jacket", "boots", "gloves", "cap", "beanie", "pants"]
	for i in rng.randi_range(1, 3):
		items.append(InvItem.create(gear[rng.randi() % gear.size()]))
	# Now and then a C4 charge or two under the counter (its own dice: the rest of the stock doesn't change).
	var crng := RandomNumberGenerator.new()
	crng.seed = hash(str(rng.state) + "c4")
	if crng.randf() < 0.35:
		for i in crng.randi_range(1, 2):
			items.append(InvItem.create("c4_charge"))
	if crng.randf() < 0.3:
		for i in crng.randi_range(1, 3):
			items.append(InvItem.create("m67"))
	# A night vision helmet about half the time; Gen 3 rarely (dice of its own).
	var nrng := RandomNumberGenerator.new()
	nrng.seed = hash(str(rng.state) + "nvg")
	if nrng.randf() < 0.5:
		var roll := nrng.randf()
		var nid := "nvg_helmet_1" if roll < 0.6 else ("nvg_helmet_2" if roll < 0.9 else "nvg_helmet_3")
		items.append(InvItem.from_gear(GearInstance.create(nid, nrng.randi() % GearDB.get_item(nid).colors.size())))
	var drng := RandomNumberGenerator.new()        # dynamite: dice of its own, the rest of the stock as it was
	drng.seed = hash(str(rng.state) + "dynamite")
	if drng.randf() < 0.3:
		for i in drng.randi_range(2, 4):
			items.append(InvItem.create("dynamite"))
	# One or two of the movie guns and oddballs, sold empty, a magazine for each and a box of
	# what they take (dice of their own: the rest of the stock as it was).
	var frng := RandomNumberGenerator.new()
	frng.seed = hash(str(rng.state) + "fun")
	for i in frng.randi_range(1, 2):
		var lot := WeaponDB.loot_fun_gun(frng)
		var fgun: InvItem = lot[0]
		_unload(fgun)
		items.append(fgun)
		var fmag := WeaponDB.default_mag(fgun.def.weapon_id)
		if fmag != "":
			items.append(InvItem.magazine(null, 0, fmag))
		elif fgun.def.weapon_id == "m29":
			items.append(InvItem.create("speedloader_44"))
		var floads := AmmoDB.all_for(String(WeaponDB.weapon(fgun.def.weapon_id).caliber))
		var fa: AmmoType = floads[frng.randi() % floads.size()]
		items.append(InvItem.rounds(fa.id, 20 if fa.caliber == "12 gauge" else frng.randi_range(20, 50)))
	items.sort_custom(func(a: InvItem, b: InvItem): return a.footprint().x * a.footprint().y > b.footprint().x * b.footprint().y)
	for it in items:
		if grid.merge_stacks(it) > 0:
			grid.auto_place(it)         # no room: it's left out


static func _existing(ids: Array) -> Array:
	return ids.filter(func(id): return ItemDB.get_def(id) != null)


## Guns for sale are sold empty: no rounds in the magazine, nothing chambered.
static func _unload(g: InvItem) -> void:
	g.wpn_chamber = null
	var m := g.wpn_mag
	if m:
		m.shells.clear()
		m.mag_count = 0
		m.mag_ammo = null
