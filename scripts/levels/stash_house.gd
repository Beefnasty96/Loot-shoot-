class_name StashHouse
extends LevelKit
## The stash house: your home base. A two-storey log cabin with a basement, in a
## clearing in the pines, a gravel drive out front and a small range cut into the
## trees out back.
##   Ground floor: a leather sofa and armchair round a river-stone fireplace (lit), a green
##     kitchen in the corner, an oak dining table, and the laptop on a walnut desk
##     under the map board (missions).
##   Upstairs: a loft with a TV, a couch and the gear locker, and a bedroom with a log bed
##     and a footlocker.
##   Basement: concrete, with the gun safe, storage shelves, a table in the middle, a corner
##     to train in, the washing machines and the workbench (the only place you can swap
##     barrels, handguards, stocks and the like).
## The furniture is modelled (tools/blender/cabin_furniture_build.py) and placed by CabinKit.
##   Out back: firing line with four lanes (7, 15, 25 and 50 yd) into a dirt berm.
## The four stash containers are the character's stash: filled from the save when
## you arrive, written back when you close the inventory and when you leave.
## Built once in code, the same every time (no random layout).

const LOG_T := 0.2                 ## Log walls.
const SH := 2.74                   ## Floor to floor.
const TRUNK_FRAC := 0.7             ## Pine trunks end this far up the tree, inside the top crown.
const SLAB := 0.3                  ## Floor structure between storeys.
const X0 := -4.875                 ## Cabin footprint: 32 x 24 ft.
const X1 := 4.875
const Z0 := -3.66
const Z1 := 3.66
const BASE_Y := -SH                ## Basement floor.
const RISE_N := 14                 ## Steps per flight.
const TREAD := 0.25
const STAIR_W := 0.95
## Stair up (along the west wall, rising north) and the basement stair (along the
## north wall, going down toward the east): {x0, x1, z0, z1} of their floor holes.
const UP_HOLE := Rect2(-4.775, -1.2, STAIR_W, 3.5)
const DOWN_HOLE := Rect2(0.6, -3.56, 3.5, STAIR_W)
const HEARTH_Z := 0.15              ## The fireplace's middle, on the east wall.
const FIRING_Z := -7.5             ## Firing line behind the cabin.
## Range lanes: [x, label, distance m, target kind].
const LANES := [
	[-5.6, "7 YD", 6.4, "dummy"],
	[-3.4, "15 YD", 13.716, "steel"],
	[-1.2, "25 YD", 22.86, "steel"],
	[1.0, "50 YD", 45.72, "plate"],
]
## The stash: [title, w, h]. Saved in this order (matched by title).
const STASH := [["Gun safe", 8, 10], ["Storage shelves", 14, 8], ["Gear locker", 8, 10], ["Footlocker", 10, 4]]
const SPAWN := Vector3(0.0, 0.05, 2.4)
const TRUCK_AT := Vector3(0.0, 0.0, Z1 + 8.5)

var player: Player
var containers: Array[LootContainer] = []
var laptop: Laptop
var pine_trunks: Array = []          ## Transforms of the trunk and crown instances (for tests:
var pine_crowns: Array = []          ## a headless MultiMesh doesn't keep them).
var workbench: Workbench
var laptop_screen: LaptopScreen
var cabin: CabinKit
var hearth: Hearth
var _hud: Node
var _inv_was_open := false

var logs: Material
var logs_in: Material
var planks: Material                 ## Floors.
var boards: Material                 ## Ceilings.
var timber: Material                 ## Beams, posts, window and door casings.
var pine: Material                   ## Rails and stairs.
var concrete: Material
var concrete_floor: Material
var stone: Material


var truck: Truck


func _ready() -> void:
	DisplayServer.screen_set_keep_on(true)
	Ballistics.debug_enabled = false
	_rng.seed = 1776
	_materials()
	cabin = CabinKit.new(self)
	_environment()
	_ground()
	_cabin()
	_stairs()
	_furnish()
	_stash()
	_range()
	_forest()
	floor_y = 0.0
	_plaques()
	_dress_doors()
	batch_meshes()
	cabin.batch()
	batch_fixtures()

	# The pickup on the drive, nose to the cabin: A on it to drive to the strip mall.
	truck = Truck.new("res://scenes/strip_mall.tscn", "the strip mall")
	truck.name = "Truck"
	truck.position = TRUCK_AT
	add_child(truck)

	player = Player.new()
	player.name = "Player"
	player.position = SPAWN
	var pr0 := get_node_or_null("/root/Profiles")
	if pr0 and pr0.arrival == "truck":       # just drove back: step out by the truck
		player.position = truck.exit_point()
		player.rotation.y = 0.0
		pr0.arrival = ""
	add_child(player)
	add_to_group("home")
	perks_changed()
	var hud: Node = load("res://scripts/hud.gd").new()
	hud.player = player
	add_child(hud)
	_hud = hud
	laptop_screen = LaptopScreen.new()
	add_child(laptop_screen)
	var pr := get_node_or_null("/root/Profiles")
	if pr and pr.notice != "":
		_show_notice(pr.notice)
		pr.notice = ""


## Things perks put in the cabin (on arriving, and when a perk's bought here).
func perks_changed() -> void:
	var pr := get_node_or_null("/root/Profiles")
	var prof: Profile = pr.current if pr else null
	if prof == null:
		return
	# Parcels: insurance payouts, somebody's legacy.
	var left: Array = []
	for d: Dictionary in prof.deliveries:
		var it := SaveCodec.item_from(d)
		if it and not containers.any(func(c: LootContainer): return c.add(it)):
			left.append(d)
	prof.deliveries = left
	# Blood Bank: a pint put by after each mission, if the last one's gone.
	if prof.perks.has("blood_bank") and prof.perks.pint != int(prof.stats.missions):
		var have: bool = containers.any(func(c: LootContainer): return c.grid.entries.any(func(e): return e.item.def.id == "blood_bag"))
		for g: InvGrid in player.character.equipment.grids(true):
			have = have or g.entries.any(func(e): return e.item.def.id == "blood_bag")
		if not have:
			containers[3].add(InvItem.create("blood_bag"))
		prof.perks.pint = int(prof.stats.missions)
	# Truck Bed.
	if prof.perks.has("truck_bed") and truck_bed == null:
		truck_bed = TruckBed.new()
		add_child(truck_bed)
		truck_bed.fill(prof)
		truck_bed.global_position = truck.global_transform * Vector3(0, 0, Truck.LENGTH / 2.0 + 0.5)


var truck_bed: TruckBed


## Name on the Wall: the Ironman characters who didn't come back, over the basement stairs.
func _plaques() -> void:
	var pr := get_node_or_null("/root/Profiles")
	if pr == null:
		return
	var list: Array = pr.estate().plaques
	if list.is_empty():
		return
	var wood := flat("plaque_wood", Color(0.22, 0.13, 0.08), 0.5)
	var brass := flat("plaque_brass", Color(0.9, 0.74, 0.38), 0.5, 0.1)
	for i in mini(list.size(), 12):
		var d: Dictionary = list[list.size() - 1 - i]          # the latest twelve
		var at := Vector3(-0.35 + (i % 4) * 0.5, 1.85 - (i / 4) * 0.28, Z0 + LOG_T / 2.0 + 0.012)
		box(Vector3(0.44, 0.22, 0.02), at, wood, "wood", 0.0, false)
		box(Vector3(0.38, 0.16, 0.006), at + Vector3(0, 0, 0.012), brass, "wood", 0.0, false)
		for line: Array in [["Plaque%d" % i, String(d.name).left(16), 64, 0.044],
				["PlaqueInfo%d" % i, "Level %d\n%d mission%s, %d kill%s" % [int(d.level), int(d.missions), "" if int(d.missions) == 1 else "s", int(d.kills), "" if int(d.kills) == 1 else "s"], 40, -0.028]]:
			var l := Label3D.new()
			l.name = line[0]
			l.text = line[1]
			l.font_size = line[2]
			l.outline_size = 0
			l.pixel_size = 0.0007
			l.modulate = Color(0.1, 0.06, 0.02)
			l.position = at + Vector3(0, line[3], 0.017)
			add_child(l)


## How the last mission went, across the top of the screen for a while.
func _show_notice(text: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 15
	layer.add_to_group("notice")        # out of the way while a menu is up
	add_child(layer)
	var l := Label.new()
	l.name = "Notice"
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 30)
	l.add_theme_color_override("font_color", Color(1.0, 0.95, 0.8))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 8)
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.position.y = 120
	layer.add_child(l)
	var tw := create_tween()
	tw.tween_interval(9.0)
	tw.tween_property(l, "modulate:a", 0.0, 1.5)
	tw.tween_callback(layer.queue_free)


func _process(_d: float) -> void:
	# Closing the inventory saves (you've probably just put something in the stash).
	var open: bool = _hud != null and _hud.inventory != null and _hud.inventory.is_open()
	if _inv_was_open and not open:
		_save()
	_inv_was_open = open


func _save() -> void:
	var pr := get_node_or_null("/root/Profiles")
	if pr:
		pr.store_player(player)


## For Profiles.store_player: the stash, in save order.
func stash_grids() -> Array:
	return containers.map(func(c: LootContainer): return c.grid)


# ------------------------------------------------------------------ look

func _materials() -> void:
	logs = CabinKit.surface("log_wall", 1.1, 0.8, Color(0.90, 0.80, 0.70))
	logs_in = CabinKit.surface("ceiling_board", 1.15, 0.7, Color(0.92, 0.86, 0.78))
	planks = CabinKit.surface("floor_plank", 1.7, 0.55)
	boards = CabinKit.surface("ceiling_board", 1.15, 0.75, Color(0.86, 0.78, 0.68))
	timber = CabinKit.surface("wood_walnut", 1.1, 0.7, Color(0.86, 0.8, 0.74))
	pine = CabinKit.surface("wood_pine", 0.9, 0.6, Color(0.88, 0.78, 0.66))
	concrete = CabinKit.surface("concrete_wall", 2.4, 0.95)
	concrete_floor = CabinKit.surface("concrete_floor", 2.6, 0.8)
	stone = CabinKit.surface("stone_wall", 1.5, 0.95)
	_mats["siding"] = logs          # gable ends match the walls
	_mats["trim"] = timber          # door and window casings
	ceiling_material = boards


## Indoors: the cabin from the basement to the ceiling slab, and the porch under its roof.
func _indoor_rects() -> Array:
	return [
		[Rect2(X0, Z0, X1 - X0, Z1 - Z0), BASE_Y - 0.6, SH + CEILING + 0.2],
		[Rect2(X0 - 0.3, Z1, X1 - X0 + 0.6, 2.4), -0.5, 2.55],
	]


func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.7, 0.76)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.58)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.6, 0.68, 0.72)
	env.fog_density = 0.0065         # the far pines fade out; the 50 yd plate still shows
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)


## Grass all round, with the cabin's footprint left open (the basement is under it).
func _ground() -> void:
	var grass := _ground_mat("school/ground/lawn/school_lawn_worn", 6.0 * FT, Color(0.70, 0.76, 0.62))
	var R := 75.0
	var t := 0.3
	for r: Rect2 in [Rect2(-R, -R, 2 * R, Z0 + R), Rect2(-R, Z1, 2 * R, R - Z1), Rect2(-R, Z0, X0 + R, Z1 - Z0), Rect2(X1, Z0, R - X1, Z1 - Z0)]:
		box(Vector3(r.size.x, t, r.size.y), Vector3(r.get_center().x, -t / 2.0, r.get_center().y), grass, "concrete")
	# Gravel drive out the front, a path round to the range.
	var gravel := _ground_mat("school/ground/concrete/exposed_aggregate", 4.0 * FT, Color(0.86, 0.82, 0.74))
	box(Vector3(3.6, 0.02, 60.0), Vector3(0.0, 0.01, Z1 + 3.0 + 30.0), gravel, "concrete", 0.0, false)
	box(Vector3(1.4, 0.02, 4.5), Vector3(X0 - 1.2, 0.01, 0.0), gravel, "concrete", 0.0, false)


## One of the other maps' ground textures (made by tools/textures/), tinted.
func _ground_mat(path: String, metres: float, tint: Color) -> StandardMaterial3D:
	var tag := "@%dft.png" % roundi(metres / FT)
	return mat(path, func():
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/textures/" + path + tag)
		m.normal_enabled = true
		m.normal_texture = load("res://assets/textures/" + path + "_normal" + tag)
		m.albedo_color = tint
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE / metres
		m.roughness = 1.0
		m.metallic_specular = 0.1
		return m)


# ------------------------------------------------------------------ the cabin

func _ext() -> Array:
	return [[LOG_T, "wood", logs]]


func _cabin() -> void:
	var W := X1 - X0
	var D := Z1 - Z0
	var front_door := {ballistic = "solid_door", color = Color(0.36, 0.22, 0.12), label = "front door", thickness = 0.045}
	var back_door := {ballistic = "solid_door", color = Color(0.36, 0.22, 0.12), label = "back door", thickness = 0.045}

	# ---- basement: poured concrete walls, slab floor
	floor_y = BASE_Y
	box(Vector3(W, 0.2, D), Vector3(0, -0.1, 0), concrete_floor, "concrete")
	for s: Array in [[Vector2(X0, Z0), Vector2(X1, Z0)], [Vector2(X0, Z1), Vector2(X1, Z1)], [Vector2(X0, Z0), Vector2(X0, Z1)], [Vector2(X1, Z0), Vector2(X1, Z1)]]:
		wall(s[0], s[1], [[0.25, "concrete", concrete]], 1.0, [], SH - SLAB)
	# The floor above's joists, and the steel beam and posts that carry them.
	for i in 15:
		var x := X0 + 0.45 + i * 0.64
		var z0 := DOWN_HOLE.end.y if x > DOWN_HOLE.position.x - 0.1 and x < DOWN_HOLE.end.x + 0.1 else Z0 + 0.13
		box(Vector3(0.05, 0.13, Z1 - 0.13 - z0), Vector3(x, SH - SLAB - 0.065, (z0 + Z1 - 0.13) / 2.0), timber, "wood", 0.0, false)

	# ---- ground floor
	floor_y = 0.0
	_slab(0.0, DOWN_HOLE, planks, boards)
	wall(Vector2(X0, Z1), Vector2(X1, Z1), _ext(), -1.0, [
		{at = 1.9, w = 1.0, kind = "window"},
		{at = W / 2.0, w = 0.95, kind = "door", door = front_door},
		{at = 7.85, w = 1.0, kind = "window"}], SH)
	wall(Vector2(X0, Z0), Vector2(X1, Z0), _ext(), 1.0, [
		{at = 3.275, w = 0.95, kind = "door", door = back_door},
		{at = 7.675, w = 1.0, kind = "window"}], SH)
	wall(Vector2(X0, Z0), Vector2(X0, Z1), _ext(), 1.0, [
		{at = 1.26, w = 0.9, kind = "window"},
		{at = 6.56, w = 0.9, kind = "window"}], SH)
	wall(Vector2(X1, Z0), Vector2(X1, Z1), _ext(), -1.0, [
		{at = 1.36, w = 0.9, kind = "window"}], SH)
	_beams([-3.0, -1.5, 0.0, 1.5, 3.0], SH - SLAB)
	# The chimney up the outside of the east wall (the fireplace itself is a piece of furniture).
	box(Vector3(1.0, 8.4, 1.6), Vector3(X1 + 0.6, 4.2, HEARTH_Z), stone, "brick")
	box(Vector3(1.16, 0.14, 1.76), Vector3(X1 + 0.6, 8.4, HEARTH_Z), stone, "brick")
	# Front porch: a deck on posts under a shed roof.
	box(Vector3(W, 0.12, 2.4), Vector3(0, 0.0, Z1 + 1.2), planks, "wood")
	for x in [X0 + 0.15, -1.2, 1.2, X1 - 0.15]:
		box(Vector3(0.16, 2.5, 0.16), Vector3(x, 1.25, Z1 + 2.3), timber, "wood")
	var porch_roof := box(Vector3(W + 0.6, 0.1, 2.9), Vector3(0, 2.62, Z1 + 1.35), _roof_mat(), "exterior_sheathing")
	porch_roof.rotation_degrees.x = 10.0
	# Back step down to the range path.
	box(Vector3(2.2, 0.12, 1.6), Vector3(-1.6, 0.0, Z0 - 0.8), planks, "wood")

	# ---- upstairs
	floor_y = SH
	_slab(0.0, UP_HOLE, planks, boards)
	wall(Vector2(X0, Z1), Vector2(X1, Z1), _ext(), -1.0, [{at = 2.4, w = 0.9, kind = "window"}, {at = 7.6, w = 0.9, kind = "window"}])
	wall(Vector2(X0, Z0), Vector2(X1, Z0), _ext(), 1.0, [{at = 3.4, w = 0.9, kind = "window"}, {at = 7.6, w = 0.9, kind = "window"}])
	wall(Vector2(X0, Z0), Vector2(X0, Z1), _ext(), 1.0, [{at = 1.0, w = 0.8, kind = "window"}])
	wall(Vector2(X1, Z0), Vector2(X1, Z1), _ext(), -1.0, [{at = 5.4, w = 0.8, kind = "window"}])
	# Bedroom (east) off the loft through a door in a board partition.
	wall(Vector2(0.5, Z0), Vector2(0.5, Z1), [[INT_WALL, "plywood", logs_in]], 1.0, [
		{at = 1.15, w = 0.8, kind = "door", door = {color = Color(0.55, 0.38, 0.22), label = "bedroom door"}}])
	room(X0, Z0, 0.5, Z1, null, true, 0.0)
	room(0.5, Z0, X1, Z1, null, true, 0.0)
	_beams([-3.4, -1.3, 1.7, 3.6], CEILING - 0.016)
	# Rails round the stairwell.
	_rail(Vector3(UP_HOLE.end.x, 0, UP_HOLE.position.y), Vector3(UP_HOLE.end.x, 0, UP_HOLE.end.y))
	_rail(Vector3(UP_HOLE.position.x, 0, UP_HOLE.end.y), Vector3(UP_HOLE.end.x, 0, UP_HOLE.end.y))
	# Ceiling slab, then the roof: green standing-seam metal, ridge east-west.
	floor_y = 0.0
	box(Vector3(W, 0.15, D), Vector3(0, SH + CEILING + 0.075, 0), planks, "wood")
	gable_roof(X0, Z0, X1, Z1, SH + CEILING, 34.0, _roof_mat(), 0.55)

	# Rail round the basement stair's hole on the ground floor (the west end is the way down).
	floor_y = 0.0
	_rail(Vector3(DOWN_HOLE.position.x + 0.3, 0, DOWN_HOLE.end.y), Vector3(DOWN_HOLE.end.x, 0, DOWN_HOLE.end.y))
	_rail(Vector3(DOWN_HOLE.end.x, 0, DOWN_HOLE.position.y), Vector3(DOWN_HOLE.end.x, 0, DOWN_HOLE.end.y))


func _roof_mat() -> Material:
	return textured("roof_metal", img_boards(Color(0.2, 0.3, 0.22), Color(0.12, 0.18, 0.13), 6, true, 64, 0.02), 2.4, 0.5)


## A floor slab (with its collision) at floor_y, the full footprint less one hole,
## and its finish on top and the ceiling face underneath.
func _slab(y: float, hole: Rect2, top: Material, under: Material) -> void:
	var foot := Rect2(X0, Z0, X1 - X0, Z1 - Z0)
	for r: Rect2 in _minus(foot, hole):
		var c := r.get_center()
		box(Vector3(r.size.x, SLAB - 0.01, r.size.y), Vector3(c.x, y - SLAB / 2.0 - 0.005, c.y), under, "wood")
		box(Vector3(r.size.x, 0.012, r.size.y), Vector3(c.x, y + 0.001, c.y), top, "wood", 0.0, false)


## A rectangle less a hole inside it, as up to four rectangles.
static func _minus(r: Rect2, h: Rect2) -> Array:
	var out := []
	if h.position.y > r.position.y:
		out.append(Rect2(r.position.x, r.position.y, r.size.x, h.position.y - r.position.y))
	if h.end.y < r.end.y:
		out.append(Rect2(r.position.x, h.end.y, r.size.x, r.end.y - h.end.y))
	if h.position.x > r.position.x:
		out.append(Rect2(r.position.x, h.position.y, h.position.x - r.position.x, h.size.y))
	if h.end.x < r.end.x:
		out.append(Rect2(h.end.x, h.position.y, r.end.x - h.end.x, h.size.y))
	return out


## Beams under a ceiling at `y`, across the cabin at each x.
func _beams(xs: Array, y: float) -> void:
	for x: float in xs:
		box(Vector3(0.15, 0.16, Z1 - Z0 - 0.2), Vector3(x, y - 0.08, 0), timber, "wood", 0.0, false)


## Guard rail along a line at floor_y: turned posts, two rails and spindles, and a
## collider to lean on.
func _rail(a: Vector3, b: Vector3) -> void:
	var len := a.distance_to(b)
	var mid := (a + b) / 2.0
	var along_x := absf(b.z - a.z) < 0.01
	_solid(Vector3(len, 0.98, 0.06) if along_x else Vector3(0.06, 0.98, len), mid + Vector3(0, 0.49, 0))
	for p: Vector3 in [a, b]:
		_newel(p)
	_bar(a + Vector3(0, 0.95, 0), b + Vector3(0, 0.95, 0), 0.034, pine, self)
	_bar(a + Vector3(0, 0.12, 0), b + Vector3(0, 0.12, 0), 0.022, pine, self)
	var n := maxi(2, int(len / 0.14))
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n)
		_bar(p + Vector3(0, 0.12, 0), p + Vector3(0, 0.94, 0), 0.014, pine, self, 6)


func _newel(p: Vector3, parent: Node3D = null) -> void:
	box(Vector3(0.085, 1.0, 0.085), p + Vector3(0, 0.5, 0), pine, "wood", 0.0, false, parent)
	box(Vector3(0.115, 0.03, 0.115), p + Vector3(0, 1.015, 0), timber, "wood", 0.0, false, parent)
	box(Vector3(0.075, 0.05, 0.075), p + Vector3(0, 1.055, 0), pine, "wood", 0.0, false, parent)


## A round bar from a to b. Under the level itself, at floor_y.
func _bar(a: Vector3, b: Vector3, r: float, m: Material, parent: Node3D, sides := 10) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = a.distance_to(b)
	cm.radial_segments = sides
	cm.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = m
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.UP).normalized()
	mi.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) / 2.0 + (Vector3(0, floor_y, 0) if parent == self else Vector3.ZERO))
	parent.add_child(mi)


## Collision only, at floor_y (or on `parent`).
func _solid(size: Vector3, at: Vector3, ballistic := "wood", parent: Node3D = null) -> void:
	var body := StaticBody3D.new()
	body.set_meta("material", ballistic)
	body.position = at if parent else at + Vector3(0, floor_y, 0)
	var sh := BoxShape3D.new()
	sh.size = size
	var cs := CollisionShape3D.new()
	cs.shape = sh
	body.add_child(cs)
	(parent if parent else self).add_child(body)


# ------------------------------------------------------------------ stairs

func _stairs() -> void:
	floor_y = 0.0
	# Up: bottom tread at the south end of the west-wall run, rising north.
	_flight(Vector3(UP_HOLE.position.x + STAIR_W / 2.0, 0.0, UP_HOLE.end.y), 0.0, SH, 1.0)
	# Down: from the ground floor at the hole's west end, to the basement at its east end.
	_flight(Vector3(DOWN_HOLE.end.x, BASE_Y, DOWN_HOLE.position.y + STAIR_W / 2.0), PI / 2.0, SH, -1.0)


## One straight flight: `foot` is the front edge of the bottom tread (centre of the
## stair, on the lower floor), it rises toward local -Z, turned by `yaw`. Solid step
## blocks, plus a ramp through the nosings so you walk up it smoothly. Oak treads over
## boarded risers, a handrail on the `open` side (-1 / +1 on local X).
func _flight(foot: Vector3, yaw: float, height: float, open: float) -> void:
	var n := Node3D.new()
	n.position = foot
	n.rotation.y = yaw
	add_child(n)
	var rise := height / RISE_N
	var tread := CabinKit.surface("wood_oak", 0.9, 0.5, Color(0.80, 0.68, 0.56))
	var riser := CabinKit.surface("ceiling_board", 1.15, 0.75, Color(0.82, 0.74, 0.64))
	var rx := open * (STAIR_W / 2.0 - 0.05)
	for i in RISE_N:
		var top := (i + 1) * rise
		var z := -i * TREAD - TREAD / 2.0
		# What you see is a riser and a tread with a nosing; what you stand on is the plain
		# step (the nosings would stick up through the ramp and stop you).
		box(Vector3(STAIR_W - 0.02, top - 0.036, TREAD), Vector3(0, (top - 0.036) / 2.0, z), riser, "wood", 0.0, false, n)
		box(Vector3(STAIR_W + 0.02, 0.036, TREAD + 0.028), Vector3(0, top - 0.018, z + 0.014), tread, "wood", 0.0, false, n)
		_solid(Vector3(STAIR_W, top, TREAD), Vector3(0, top / 2.0, z), "wood", n)
		if i > 0:
			_bar(Vector3(rx, top, z), Vector3(rx, top + 0.86, z), 0.014, pine, n, 6)
	_newel(Vector3(rx, rise, -TREAD / 2.0), n)
	_bar(Vector3(rx, rise + 0.90, -TREAD / 2.0), Vector3(rx, height + 0.86, -(RISE_N - 0.5) * TREAD), 0.030, pine, n)
	# The ramp runs from a tread in front of the bottom step up to the top step's
	# front edge, touching every nosing on the way.
	var run := RISE_N * TREAD
	var L := Vector2(run, height).length()
	var ang := atan2(height, run)
	var ramp := StaticBody3D.new()
	ramp.set_meta("material", "wood")
	ramp.position = Vector3(0, height / 2.0 + 0.01, TREAD - run / 2.0) - Vector3(0, cos(ang), sin(ang)) * 0.02
	ramp.rotation.x = ang
	var sh := BoxShape3D.new()
	sh.size = Vector3(STAIR_W, 0.04, L)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	ramp.add_child(cs)
	n.add_child(ramp)


# ------------------------------------------------------------------ furniture

## Inside faces of the log walls (and the basement's concrete).
const WI := X0 + LOG_T / 2.0
const EI := X1 - LOG_T / 2.0
const NI := Z0 + LOG_T / 2.0
const SI := Z1 - LOG_T / 2.0
const PART := 0.5                   ## The bedroom's partition (its middle).
const MIRROR_AT := Vector3(1.42, SH + 1.32, 3.05)    ## Where the mirror's picture was taken from,
const MIRROR_TAN := 1.6             ## and how wide (tangent of half its angle).


func _furnish() -> void:
	cabin.floor_skin = 0.007         # the floorboards lie on the slab
	_living_room()
	_kitchen()
	_dining()
	_office()
	_loft()
	_bedroom()
	cabin.floor_skin = 0.0
	_basement()
	_porch()
	floor_y = 0.0


## Round the fire.
func _living_room() -> void:
	floor_y = 0.0
	var fire := cabin.against("fireplace", "e", EI, HEARTH_Z)
	hearth = Hearth.new()
	hearth.name = "Hearth"
	hearth.position = Vector3(0, 0.24, -0.18)
	fire.add_child(hearth)
	cabin.put("mantel_decor", fire.position + Vector3(-0.02, 1.46, 0), -90.0)
	cabin.put("antlers", Vector3(EI - 0.45, 1.86, HEARTH_Z), -90.0, null, 0.78)
	cabin.put("fire_tools", Vector3(fire.position.x - 0.28, 0.163, HEARTH_Z - 0.88), -90.0)
	cabin.against("log_holder", "e", EI, HEARTH_Z - 1.42, 0.0, 0.05)
	cabin.put("rug_lodge", Vector3(2.2, 0.007, HEARTH_Z), 0.0)
	var on := 0.012                 # on the rug
	cabin.put("sofa_leather", Vector3(1.05, on, HEARTH_Z), 90.0)
	cabin.put("coffee_table", Vector3(2.3, on, HEARTH_Z), 90.0)
	var arm := Vector2(3.0, -1.72)
	cabin.put("armchair_leather", Vector3(arm.x, on, arm.y), CabinKit.toward(arm, Vector2(2.75, 0.3)))
	cabin.put("side_table", Vector3(1.95, 0.007, -1.62), 0.0)
	cabin.lamp("lamp_table", Vector3(1.90, 0.587, -1.66), 0.0, 0.75, 2.9, 0.42)
	cabin.put("ottoman", Vector3(2.45, 0.007, 1.95), 78.0)
	cabin.put("plant", Vector3(4.40, 0.0, -2.12), 0.0)
	cabin.lamp("ceiling_globe", Vector3(2.25, SH - SLAB, HEARTH_Z), 0.0, 0.95, 4.4, -0.30)
	cabin.against("picture_pines", "e", EI, -1.34, 1.62)
	cabin.against("curtains_red", "e", EI, Z0 + 1.36, 2.08)
	# By the front door.
	cabin.lamp("ceiling_globe", Vector3(-0.75, SH - SLAB, 2.05), 0.0, 0.85, 3.7, -0.30)
	cabin.put("door_mat", Vector3(0.0, 0.007, 3.18), 180.0)
	cabin.against("entry_bench", "s", SI, 1.18)
	cabin.against("coat_hooks", "s", SI, 1.16, 1.74)
	# Round the room: darker toward the walls.
	cabin.edges(Rect2(WI, NI, EI - WI, SI - NI), 0.0088, true, 0.42, 0.5, {
		n = [[-2.1, -1.1], [DOWN_HOLE.position.x, DOWN_HOLE.end.x]], s = [[-0.48, 0.48]], w = [[UP_HOLE.position.y, UP_HOLE.end.y]]})
	cabin.edges(Rect2(WI, NI, EI - WI, SI - NI), SH - SLAB - 0.004, false, 0.5, 0.45, {w = [[UP_HOLE.position.y, UP_HOLE.end.y]]})


## An L in the south-east corner: fridge, stove, corner, then the sink under the window.
func _kitchen() -> void:
	floor_y = 0.0
	cabin.against("fridge", "e", EI, 1.655)
	cabin.against("stove", "e", EI, 2.42)
	cabin.against("kitchen_corner", "e", EI, 3.182)
	cabin.against("kitchen_sink", "s", SI, 3.07)
	cabin.against("stove_hood", "e", EI, 2.42, 1.56)
	cabin.against("kitchen_upper", "e", EI, 3.182, 1.40)
	cabin.against("kitchen_shelves", "s", SI, 3.97, 1.44)
	cabin.against("pan_rack", "s", SI, 2.08, 1.92)
	cabin.lamp("ceiling_globe", Vector3(3.55, SH - SLAB, 2.15), 0.0, 0.8, 3.2, -0.30)


func _dining() -> void:
	floor_y = 0.0
	var t := Vector2(-2.62, -0.12)
	cabin.put("dining_table", Vector3(t.x, 0, t.y), 90.0)
	cabin.put("bench_dining", Vector3(-3.50, 0, t.y), 90.0)
	for c: Array in [[Vector2(-1.93, -0.56), -86.0], [Vector2(-1.90, 0.34), -97.0], [Vector2(-2.66, -1.30), 4.0]]:
		cabin.put("chair_ladder", Vector3(c[0].x, 0, c[0].y), c[1])
	cabin.lamp("pendant", Vector3(t.x, SH - SLAB, t.y), 0.0, 1.15, 4.0, -0.72, Color(1.0, 0.88, 0.70))
	cabin.against("bookcase", "n", NI, -3.55)
	cabin.against("curtains_red", "w", WI, Z0 + 1.26, 2.08)
	cabin.against("curtains_red", "w", WI, Z0 + 6.56, 2.08)
	cabin.put("snowshoes", Vector3(UP_HOLE.end.x - 0.008, 1.22, -0.62), 90.0)
	cabin.put("plant", Vector3(-4.38, 0.0, -1.55), 60.0)


## The laptop's desk, the board over it, and what belongs to them.
func _office() -> void:
	floor_y = 0.0
	cabin.against("desk", "s", SI, -2.40)
	cabin.lamp("lamp_bank", Vector3(-2.14, 0.765, SI - 0.20), 180.0, 0.55, 1.9, 0.24, Color(0.95, 0.95, 0.72))
	cabin.put("chair_desk", Vector3(-1.83, 0, 2.45), 150.0)
	cabin.against("mission_board", "s", SI, -1.30, 1.56)
	cabin.against("curtains_red", "s", SI, X0 + 1.9, 2.08)
	laptop = Laptop.new()
	laptop.name = "Laptop"
	laptop.position = Vector3(-2.55, 0.770, Z1 - 0.5)
	laptop.rotation_degrees.y = 180.0
	add_child(laptop)


func _loft() -> void:
	floor_y = SH
	var east := PART - INT_WALL / 2.0
	cabin.put("rug_round", Vector3(-1.72, 0.007, 1.0), 0.0)
	cabin.put("sofa_plaid", Vector3(-3.0, 0.007, 1.0), 90.0)
	cabin.put("trunk", Vector3(-1.85, 0.014, 1.0), 90.0)
	cabin.against("media_console", "e", east, 1.0)
	cabin.against("picture_lake", "e", east, -0.55, 1.62)
	var arm := Vector2(-1.35, 2.86)
	cabin.put("armchair_plaid", Vector3(arm.x, 0.007, arm.y), CabinKit.toward(arm, Vector2(-0.7, 0.6)))
	cabin.lamp("floor_lamp", Vector3(-3.05, 0.007, 2.75), 20.0, 0.8, 2.9, 1.46)
	cabin.put("plant", Vector3(0.05, 0.007, 2.95), 200.0)
	cabin.against("gear_bench", "n", NI, -1.42)
	cabin.against("curtains_green", "n", NI, X0 + 3.4, 2.08)
	cabin.against("curtains_green", "s", SI, X0 + 2.4, 2.08)
	cabin.lamp("ceiling_globe", Vector3(-2.2, CEILING - 0.016, -0.4), 0.0, 1.15, 4.9, -0.30)
	cabin.edges(Rect2(WI, NI, east - WI, SI - NI), 0.0088, true, 0.42, 0.5, {w = [[UP_HOLE.position.y, UP_HOLE.end.y]], e = [[-2.95, -2.1]]})
	cabin.edges(Rect2(WI, NI, east - WI, SI - NI), CEILING - 0.020, false, 0.5, 0.45)


func _bedroom() -> void:
	floor_y = SH
	var west := PART + INT_WALL / 2.0
	cabin.put("rug_round", Vector3(2.72, 0.007, 0.35), 0.0)
	cabin.against("bed_log", "e", EI, -1.75, 0.007, 0.02)
	for z: float in [-0.52, -2.98]:
		cabin.against("nightstand", "e", EI, z, 0.007)
	cabin.lamp("lamp_table", Vector3(EI - 0.24, 0.607, -0.60), 0.0, 0.7, 2.5, 0.42)
	cabin.lamp("lamp_table", Vector3(EI - 0.24, 0.607, -3.06), 0.0, 0.55, 2.2, 0.42)
	cabin.against("picture_dusk", "e", EI, -1.75, 1.78)
	cabin.against("dresser", "s", SI, 1.42, 0.007)
	var seat := Vector2(3.95, 2.62)
	cabin.put("rocking_chair", Vector3(seat.x, 0.007, seat.y), CabinKit.toward(seat, Vector2(2.2, 0.4)))
	cabin.put("plant", Vector3(4.38, 0.007, 0.62), 130.0)
	cabin.against("picture_pines", "w", west, 0.9, 1.62)
	cabin.against("curtains_green", "n", NI, X0 + 7.6, 2.08)
	cabin.against("curtains_green", "s", SI, X0 + 7.6, 2.08)
	cabin.against("curtains_green", "e", EI, Z0 + 5.4, 2.08)
	cabin.lamp("ceiling_globe", Vector3(2.65, CEILING - 0.016, 0.3), 0.0, 1.0, 4.6, -0.30)
	# What the dresser's mirror shows.
	var glass := CabinKit.material("mirror") as ShaderMaterial
	glass.set_shader_parameter("from_point", MIRROR_AT)
	glass.set_shader_parameter("half_fov_tan", MIRROR_TAN)
	glass.set_shader_parameter("room_min", Vector3(west, SH, NI))
	glass.set_shader_parameter("room_max", Vector3(EI, SH + CEILING, SI))
	cabin.edges(Rect2(west, NI, EI - west, SI - NI), 0.0088, true, 0.42, 0.5, {w = [[-2.95, -2.1]]})
	cabin.edges(Rect2(west, NI, EI - west, SI - NI), CEILING - 0.020, false, 0.5, 0.45)


func _basement() -> void:
	floor_y = BASE_Y
	var w := X0 + 0.125
	var e := X1 - 0.125
	var n := Z0 + 0.125
	var s := Z1 - 0.125
	var top := SH - SLAB
	var b := cabin.against("workbench", "w", w, 0.55)
	workbench = Workbench.new()
	workbench.name = "Workbench"
	workbench.position = Vector3(b.position.x, floor_y, 0.6)
	workbench.bench = b
	add_child(workbench)
	cabin.lamp("lamp_clamp", Vector3(w + 0.10, 0.92, 0.10), 78.0, 0.7, 2.4, 0.42)
	cabin.against("tool_chest", "w", w, 2.12)
	cabin.against("washer_dryer", "s", s, 2.25)
	cabin.put("water_heater", Vector3(e - 0.36, 0, 3.12), -90.0)
	cabin.against("ammo_stack", "e", e, -1.0)
	cabin.put("gear_table", Vector3(0.35, 0, 0.35), 0.0)
	# The training corner.
	cabin.put("rubber_mat", Vector3(-3.05, 0, -2.25), 0.0)
	cabin.put("weight_bench", Vector3(-3.35, 0.012, -2.28), 0.0)
	cabin.put("punching_bag", Vector3(-1.15, 0, -2.2), 20.0)
	for l: Array in [[Vector2(-3.25, 0.75), 90.0], [Vector2(0.35, 0.35), 0.0], [Vector2(-2.2, -2.2), 0.0], [Vector2(3.0, 1.6), 90.0]]:
		cabin.lamp("shop_light", Vector3(l[0].x, top, l[0].y), l[1], 0.95, 3.9, -0.42, Color(1.0, 0.95, 0.84))
	cabin.edges(Rect2(w, n, e - w, s - n), 0.0025, true, 0.5, 0.55, {n = [[DOWN_HOLE.position.x, DOWN_HOLE.end.x]]})


func _porch() -> void:
	floor_y = 0.06
	cabin.put("adirondack", Vector3(1.75, 0, 4.62), 8.0)
	cabin.put("adirondack", Vector3(3.35, 0, 4.62), -10.0)
	cabin.put("stump_table", Vector3(2.55, 0, 4.50), 0.0)
	cabin.against("firewood", "n", Z1 + LOG_T / 2.0, -3.82)
	cabin.put("door_mat", Vector3(0.0, 0, 4.12), 0.0)
	for x: float in [-0.86, 0.86]:
		cabin.lamp("lantern_wall", Vector3(x, 1.92, Z1 + LOG_T / 2.0), 0.0, 0.7, 3.0, -0.10, Color(1.0, 0.78, 0.5))
	floor_y = 0.0


## The cabin's doors: boards and battens in place of the plain slab (they swing with the door).
func _dress_doors() -> void:
	for d: Door in find_children("*", "Door", true, false):
		var front := d.ballistic == "solid_door"
		var face := CabinKit.surface("wood_walnut" if front else "wood_pine", 0.9, 0.55, Color(0.95, 0.80, 0.70) if front else Color(0.86, 0.74, 0.60), false)
		var trim := CabinKit.surface("wood_walnut" if front else "wood_pine", 0.7, 0.55, Color(0.74, 0.62, 0.54) if front else Color(0.74, 0.62, 0.48), false)
		for mi in d._panel.get_children():
			if mi is MeshInstance3D and (mi as MeshInstance3D).mesh is BoxMesh:
				(mi as MeshInstance3D).material_override = face
		var w := d.width - 0.01
		var h := d.height - 0.01
		var t := d.thickness / 2.0 + 0.006
		for side in [-1.0, 1.0]:
			for x in [-1.0, 1.0]:
				_batten(d._panel, Vector3(0.10, h - 0.01, 0.012), Vector3(x * (w / 2.0 - 0.055), 0, side * t), trim)
			for y in [-h / 2.0 + 0.13, -0.10, h / 2.0 - 0.09]:
				_batten(d._panel, Vector3(w - 0.21, 0.22 if y < -0.5 else 0.14, 0.0115), Vector3(0, y, side * t), trim)
			for x in [-0.11, 0.11]:
				_batten(d._panel, Vector3(0.006, h - 0.36, 0.002), Vector3(x, 0, side * (d.thickness / 2.0 + 0.001)), timber)


func _batten(to: Node3D, size: Vector3, at: Vector3, m: Material) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = m
	mi.position = at
	mi.visibility_range_end = 25.0
	to.add_child(mi)


## The four stash containers, filled from the character's save.
func _stash() -> void:
	var saved := {}
	var pr := get_node_or_null("/root/Profiles")
	if pr and pr.current:
		for d: Dictionary in pr.current.stash:
			saved[String(d.get("label", ""))] = d
	# [title, floor, piece, against, that wall's face, place along it]
	var spots := [
		[STASH[0], BASE_Y, "gun_safe", "e", X1 - 0.125, 0.55],
		[STASH[1], BASE_Y, "shelving", "s", Z1 - 0.125, -0.95],
		[STASH[2], SH, "gear_locker", "n", NI, -3.2],
		[STASH[3], SH, "footlocker", "e", 2.50, -1.75],
	]
	for s: Array in spots:
		var spec: Array = s[0]
		var c := LootContainer.new(spec[0], spec[1], spec[2])
		c.name = String(spec[0]).replace(" ", "")
		add_child(c)
		floor_y = 0.0
		# The container stands where its piece does; the piece (and its colliders) hang on it.
		var back: float = -CabinKit.bounds(s[2]).position.z + 0.002
		match s[3]:
			"n": c.position = Vector3(s[5], s[1], s[4] + back)
			"s": c.position = Vector3(s[5], s[1], s[4] - back)
			"e": c.position = Vector3(s[4] - back, s[1], s[5])
		c.rotation_degrees.y = {n = 0.0, s = 180.0, e = -90.0}[s[3]]
		cabin.put(s[2], Vector3(0, 0.008 if s[1] == SH else 0.0, 0), 0.0, c)
		if saved.has(spec[0]):
			SaveCodec.grid_fill(c.grid, saved[spec[0]])
		containers.append(c)
	floor_y = 0.0
	if pr and pr.current:         # whose footlocker it is, stencilled on the lid
		var l := Label3D.new()
		l.name = "FootlockerName"
		l.text = String(pr.current.name).left(18).to_upper()
		l.font_size = 72
		l.outline_size = 0
		l.pixel_size = 0.0011
		l.modulate = Color(0.80, 0.77, 0.64)
		l.position = Vector3(0, 0.4495, 0.02)
		l.rotation_degrees.x = -90.0
		containers[3].add_child(l)


# ------------------------------------------------------------------ the range out back

func _range() -> void:
	floor_y = 0.0
	var dirt := textured("dirt", img_noise(Color(0.36, 0.27, 0.18), 0.12, 32, 13), 1.5)
	var paint := flat("range_paint", Color(0.85, 0.75, 0.25))
	var steel := flat("target_steel", Color(0.75, 0.73, 0.68), 0.45, 0.6)
	var post := flat("post_wood", Color(0.4, 0.3, 0.2))
	# Firing line: a painted board and a shooting bench.
	box(Vector3(9.0, 0.03, 0.15), Vector3(-2.3, 0.015, FIRING_Z), paint, "wood", 0.0, false)
	cabin.put("shooting_bench", Vector3(-2.3, 0, FIRING_Z + 0.9), 0.0)
	cabin.put("shooting_stool", Vector3(-3.05, 0, FIRING_Z + 1.65), 0.0)
	label3d("RANGE", Vector3(-2.3, 3.0, FIRING_Z - 1.0), 64)
	for lane: Array in LANES:
		var x: float = lane[0]
		var z: float = FIRING_Z - float(lane[2])
		label3d(lane[1], Vector3(x, 0.4, FIRING_Z - 0.8), 28)
		box(Vector3(0.06, 0.03, 0.5), Vector3(x, 0.015, FIRING_Z - 0.3), paint, "wood", 0.0, false)
		match lane[3]:
			"dummy":
				var dm := TargetDummy.new()
				dm.position = Vector3(x, 0.0, z)
				add_child(dm)
			"steel":       # IPSC-size steel silhouette on a post
				box(Vector3(0.1, 1.0, 0.1), Vector3(x, 0.5, z + 0.06), post, "wood")
				box(Vector3(0.46, 0.58, 0.012), Vector3(x, 1.3, z), steel, "steel")
				box(Vector3(0.15, 0.15, 0.012), Vector3(x, 1.67, z), steel, "steel")
			"plate":       # 12 in plate
				box(Vector3(0.1, 1.2, 0.1), Vector3(x, 0.6, z + 0.06), post, "wood")
				var plate := cylinder(0.1524, 0.012, Vector3(x, 1.35, z), steel, "steel")
				plate.rotation.x = PI / 2.0
		label3d(lane[1], Vector3(x, 2.3, z), int(clampf(40.0 + float(lane[2]) * 2.5, 40.0, 160.0)))
	# The berm: an earth bank behind the 50 yd line, and low side banks.
	var bz := FIRING_Z - 50.0
	box(Vector3(14.0, 4.0, 4.0), Vector3(-2.3, 2.0, bz), dirt, "concrete")
	for side in [-1.0, 1.0]:
		box(Vector3(1.5, 1.5, 44.0), Vector3(-2.3 + side * 6.5, 0.75, FIRING_Z - 28.0), dirt, "concrete")


# ------------------------------------------------------------------ the woods

## Pines (and some brush) all round, kept off the cabin, the drive and the range.
func _forest() -> void:
	var keep := [Rect2(X0 - 4.0, Z0 - 3.5, X1 - X0 + 8.0, Z1 - Z0 + 9.0),    # cabin, porch, yard
		Rect2(-2.6, Z1, 5.2, 80.0),                                           # drive
		Rect2(-10.0, FIRING_Z - 54.0, 15.4, 54.0 - FIRING_Z + Z0)]            # range and the path to it
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var trunks := []
	var crowns := []
	var brush := []
	var tries := 0
	while trunks.size() < 170 and tries < 4000:
		tries += 1
		var p := Vector2(rng.randf_range(-62.0, 62.0), rng.randf_range(-70.0, 62.0))
		var ok := true
		for r: Rect2 in keep:
			if r.grow(1.0).has_point(p):
				ok = false
				break
		if not ok:
			continue
		for t: Array in trunks:
			if (t[0] as Vector2).distance_to(p) < 3.2:
				ok = false
				break
		if not ok:
			continue
		var h := rng.randf_range(9.0, 16.0)
		var r := rng.randf_range(0.16, 0.3)
		trunks.append([p, h, r])
		var tiers := 3
		for k in tiers:
			var f := float(k) / tiers
			var cr := lerpf(2.4, 1.0, f) * h / 13.0
			var ch := lerpf(4.6, 3.4, f) * h / 13.0
			crowns.append(Transform3D(Basis().scaled(Vector3(cr, ch, cr)).rotated(Vector3.UP, rng.randf() * TAU), Vector3(p.x, h * lerpf(0.32, 0.78, f) + ch * 0.35, p.y)))
	for i in 140:
		var p := Vector2(rng.randf_range(-60.0, 60.0), rng.randf_range(-66.0, 60.0))
		var ok := true
		for r: Rect2 in keep:
			if r.has_point(p):
				ok = false
				break
		if ok:
			var s := rng.randf_range(0.5, 1.1)
			brush.append(Transform3D(Basis().scaled(Vector3(s, s * 0.7, s)), Vector3(p.x, s * 0.25, p.y)))
	var bark := flat("bark", Color(0.27, 0.19, 0.13), 0.95)
	var needles := flat("needles", Color(0.12, 0.22, 0.12), 0.9)
	var leaf := flat("brush", Color(0.2, 0.3, 0.14), 0.9)
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.45
	trunk_mesh.bottom_radius = 1.0
	trunk_mesh.height = 1.0
	trunk_mesh.radial_segments = 6
	trunk_mesh.rings = 1
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 1.0
	cone.height = 1.0
	cone.radial_segments = 8
	cone.rings = 1
	var bush := SphereMesh.new()
	bush.radius = 0.6
	bush.height = 1.0
	bush.radial_segments = 7
	bush.rings = 4
	var tt: Array = []
	for t: Array in trunks:
		# The trunk stops inside the top cone (its tip is at 87% of the tree's height; at
		# 70% it's still over a metre across); full height, it poked out as a stick.
		var th: float = t[1] * TRUNK_FRAC
		tt.append(Transform3D(Basis().scaled(Vector3(t[2], th, t[2])), Vector3(t[0].x, th / 2.0, t[0].y)))
		# Collider: just the trunk.
		var body := StaticBody3D.new()
		body.set_meta("material", "wood")
		body.position = Vector3(t[0].x, 3.0, t[0].y)
		var sh := CylinderShape3D.new()
		sh.radius = t[2]
		sh.height = 6.0
		var cs := CollisionShape3D.new()
		cs.shape = sh
		body.add_child(cs)
		add_child(body)
	_multimesh("Trunks", trunk_mesh, bark, tt)
	pine_trunks = tt
	pine_crowns = crowns
	_multimesh("Crowns", cone, needles, crowns)
	_multimesh("Brush", bush, leaf, brush, false)


func _multimesh(n: String, mesh: Mesh, m: Material, xforms: Array, shadows := true) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mi := MultiMeshInstance3D.new()
	mi.name = n
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
