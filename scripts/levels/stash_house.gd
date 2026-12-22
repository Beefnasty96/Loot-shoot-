class_name StashHouse
extends LevelKit
## The stash house: your home base. A two-storey log cabin with a basement, in a
## clearing in the pines, a gravel drive out front and a small range cut into the
## trees out back.
##   Ground floor: open living room with a stone fireplace, a kitchen, and the
##     laptop on a desk (missions).
##   Upstairs: an open loft with the gear locker, and a bedroom with a footlocker.
##   Basement: concrete, with the gun safe, storage shelves and the workbench (the
##     only place you can swap barrels, handguards, stocks and the like).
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
var _f: Furniture
var _hud: Node
var _inv_was_open := false

var logs: Material
var logs_in: Material
var planks: Material
var concrete: Material
var stone: Material


var truck: Truck


func _ready() -> void:
	DisplayServer.screen_set_keep_on(true)
	Ballistics.debug_enabled = false
	_rng.seed = 1776
	_materials()
	_f = Furniture.new(self, _rng)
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
	batch_meshes()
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
	logs = textured("logs", img_boards(Color(0.42, 0.28, 0.16), Color(0.2, 0.12, 0.07), 8, false, 64, 0.06), 1.6)
	logs_in = textured("logs_in", img_boards(Color(0.62, 0.45, 0.27), Color(0.38, 0.25, 0.13), 8, false, 64, 0.05), 1.6)
	planks = textured("planks", img_boards(Color(0.5, 0.35, 0.2), Color(0.3, 0.2, 0.1), 6, true, 64, 0.05), 1.2)
	concrete = textured("concrete", img_noise(Color(0.55, 0.55, 0.53), 0.06, 32, 7), 1.0)
	stone = textured("stone", img_brick(Color(0.5, 0.48, 0.45), Color(0.32, 0.31, 0.29)), 0.8)
	_mats["siding"] = logs          # gable ends match the walls
	_mats["trim"] = textured("trim_wood", img_noise(Color(0.34, 0.22, 0.12), 0.05, 16, 3), 0.5)   # door and window casings
	ceiling_material = planks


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
	var grass := textured("grass", img_noise(Color(0.24, 0.31, 0.15), 0.14, 32, 11), 2.0, 1.0)
	var R := 75.0
	var t := 0.3
	for r: Rect2 in [Rect2(-R, -R, 2 * R, Z0 + R), Rect2(-R, Z1, 2 * R, R - Z1), Rect2(-R, Z0, X0 + R, Z1 - Z0), Rect2(X1, Z0, R - X1, Z1 - Z0)]:
		box(Vector3(r.size.x, t, r.size.y), Vector3(r.get_center().x, -t / 2.0, r.get_center().y), grass, "concrete")
	# Gravel drive out the front, a path round to the range.
	var gravel := textured("gravel", img_noise(Color(0.5, 0.48, 0.44), 0.18, 32, 12), 1.0)
	box(Vector3(3.6, 0.02, 60.0), Vector3(0.0, 0.01, Z1 + 3.0 + 30.0), gravel, "concrete", 0.0, false)
	box(Vector3(1.4, 0.02, 4.5), Vector3(X0 - 1.2, 0.01, 0.0), gravel, "concrete", 0.0, false)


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
	box(Vector3(W, 0.2, D), Vector3(0, -0.1, 0), concrete, "concrete")
	for s: Array in [[Vector2(X0, Z0), Vector2(X1, Z0)], [Vector2(X0, Z1), Vector2(X1, Z1)], [Vector2(X0, Z0), Vector2(X0, Z1)], [Vector2(X1, Z0), Vector2(X1, Z1)]]:
		wall(s[0], s[1], [[0.25, "concrete", concrete]], 1.0, [], SH - SLAB)
	for p: Vector3 in [Vector3(-2.4, 0, -0.6), Vector3(1.6, 0, 1.2)]:
		_bulb(p + Vector3(0, SH - SLAB - 0.15, 0))

	# ---- ground floor
	floor_y = 0.0
	_slab(0.0, DOWN_HOLE, planks, concrete)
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
	_lamp(Vector3(-1.2, CEILING - 0.25, 0.8), 1.6, Vector2(6.0, 5.0))
	_lamp(Vector3(3.2, CEILING - 0.25, 2.2), 1.0, Vector2(3.5, 3.0))
	# Stone fireplace on the east wall and its chimney up the outside.
	box(Vector3(0.6, 1.3, 1.8), Vector3(X1 - 0.4, 0.65, 0.3), stone, "brick")
	box(Vector3(0.5, 0.75, 1.0), Vector3(X1 - 0.38, 0.38, 0.3), _f.black, "brick", 0.0, false)
	box(Vector3(0.35, 1.0, 1.2), Vector3(X1 - 0.3, 1.8, 0.3), stone, "brick")
	box(Vector3(0.9, 0.12, 2.0), Vector3(X1 - 0.5, 1.33, 0.3), planks, "wood", 0.0, false)   # mantel
	box(Vector3(1.0, 8.4, 1.6), Vector3(X1 + 0.6, 4.2, 0.3), stone, "brick")
	var ember := OmniLight3D.new()
	ember.position = Vector3(X1 - 0.6, 0.35, 0.3)
	ember.light_color = Color(1.0, 0.55, 0.25)
	ember.light_energy = 0.9
	ember.omni_range = 3.0
	add_child(ember)
	# Front porch: a deck on posts under a shed roof.
	box(Vector3(W, 0.12, 2.4), Vector3(0, 0.0, Z1 + 1.2), planks, "wood")
	for x in [X0 + 0.15, -1.2, 1.2, X1 - 0.15]:
		box(Vector3(0.16, 2.5, 0.16), Vector3(x, 1.25, Z1 + 2.3), logs, "wood")
	var porch_roof := box(Vector3(W + 0.6, 0.1, 2.9), Vector3(0, 2.62, Z1 + 1.35), _roof_mat(), "exterior_sheathing")
	porch_roof.rotation_degrees.x = 10.0
	# Back step down to the range path.
	box(Vector3(2.2, 0.12, 1.6), Vector3(-1.6, 0.0, Z0 - 0.8), planks, "wood")

	# ---- upstairs
	floor_y = SH
	_slab(0.0, UP_HOLE, planks, planks)
	wall(Vector2(X0, Z1), Vector2(X1, Z1), _ext(), -1.0, [{at = 2.4, w = 0.9, kind = "window"}, {at = 7.6, w = 0.9, kind = "window"}])
	wall(Vector2(X0, Z0), Vector2(X1, Z0), _ext(), 1.0, [{at = 3.4, w = 0.9, kind = "window"}, {at = 7.6, w = 0.9, kind = "window"}])
	wall(Vector2(X0, Z0), Vector2(X0, Z1), _ext(), 1.0, [{at = 1.0, w = 0.8, kind = "window"}])
	wall(Vector2(X1, Z0), Vector2(X1, Z1), _ext(), -1.0, [{at = 5.4, w = 0.8, kind = "window"}])
	# Bedroom (east) off the loft through a door in a board partition.
	wall(Vector2(0.5, Z0), Vector2(0.5, Z1), [[INT_WALL, "plywood", logs_in]], 1.0, [
		{at = 1.15, w = 0.8, kind = "door", door = {color = Color(0.55, 0.38, 0.22), label = "bedroom door"}}])
	room(X0, Z0, 0.5, Z1, null, true, 1.1)
	room(0.5, Z0, X1, Z1, null, true, 0.9)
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


## Guard rail along a line at floor_y: posts, a top rail and a collider to lean on.
func _rail(a: Vector3, b: Vector3) -> void:
	var len := a.distance_to(b)
	var mid := (a + b) / 2.0
	var along_x := absf(b.z - a.z) < 0.01
	var size := Vector3(len, 0.06, 0.06) if along_x else Vector3(0.06, 0.06, len)
	box(size, mid + Vector3(0, 0.95, 0), planks, "wood")
	box(Vector3(size.x, 0.9, size.z) if along_x else Vector3(0.04, 0.9, len), mid + Vector3(0, 0.45, 0), planks, "wood", 0.0, true).visible = false
	var n := maxi(2, int(len / 0.12))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		box(Vector3(0.035, 0.92, 0.035), p + Vector3(0, 0.46, 0), planks, "wood", 0.0, false)


func _lamp(pos: Vector3, energy: float, span: Vector2) -> void:
	var l := OmniLight3D.new()
	l.position = pos + Vector3(0, floor_y, 0)
	l.light_color = Color(1.0, 0.88, 0.7)
	l.light_energy = energy
	l.omni_range = span.length() / 2.0 + 0.6
	add_child(l)


## Bare bulb on a cord (basement).
func _bulb(pos: Vector3) -> void:
	var lit := mat("bulb", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1, 0.95, 0.8)
		m.emission_enabled = true
		m.emission = Color(1, 0.9, 0.7)
		m.emission_energy_multiplier = 2.0
		return m)
	var l := OmniLight3D.new()
	l.position = pos + Vector3(0, floor_y - 0.1, 0)
	l.light_color = Color(1.0, 0.86, 0.66)
	l.light_energy = 1.3
	l.omni_range = 6.5
	add_child(l)
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	sm.radial_segments = 8
	sm.rings = 4
	LightFixture.make(self, sm, lit, Vector3(0.1, 0.12, 0.1), Vector3(pos.x, floor_y + pos.y, pos.z), [l])


# ------------------------------------------------------------------ stairs

func _stairs() -> void:
	floor_y = 0.0
	# Up: bottom tread at the south end of the west-wall run, rising north.
	_flight(Vector3(UP_HOLE.position.x + STAIR_W / 2.0, 0.0, UP_HOLE.end.y), 0.0, SH)
	# Down: from the ground floor at the hole's west end, to the basement at its east end.
	_flight(Vector3(DOWN_HOLE.end.x, BASE_Y, DOWN_HOLE.position.y + STAIR_W / 2.0), PI / 2.0, SH)


## One straight flight: `foot` is the front edge of the bottom tread (centre of the
## stair, on the lower floor), it rises toward local -Z, turned by `yaw`. Solid step
## blocks, plus a ramp through the nosings so you walk up it smoothly.
func _flight(foot: Vector3, yaw: float, height: float) -> void:
	var n := Node3D.new()
	n.position = foot
	n.rotation.y = yaw
	add_child(n)
	var rise := height / RISE_N
	var tread := textured("stair_tread", img_boards(Color(0.52, 0.36, 0.2), Color(0.32, 0.21, 0.11), 2, false, 32, 0.04), 0.5)
	for i in RISE_N:
		var top := (i + 1) * rise
		box(Vector3(STAIR_W, top, TREAD), Vector3(0, top / 2.0, -i * TREAD - TREAD / 2.0), tread, "wood", 0.0, true, n)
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

## A furniture piece at floor_y: origin at the centre of its footprint, back toward
## local -Z, turned `rot` degrees (0 = back to the north wall, facing south).
func _piece(fn: String, w: float, d: float, at: Vector2, rot: float) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(at.x, floor_y, at.y)
	n.rotation_degrees.y = rot
	add_child(n)
	_f.call(fn, n, w, d)
	return n


func _furnish() -> void:
	floor_y = 0.0
	# Living room round the fireplace.
	_piece("rug", 2.6, 1.9, Vector2(2.0, 0.3), 90.0)
	_piece("sofa", 2.1, 0.9, Vector2(0.9, 0.3), 90.0)
	_piece("coffee_table", 1.1, 0.6, Vector2(2.2, 0.3), 90.0)
	_piece("recliner", 0.9, 0.9, Vector2(2.6, 2.0), 160.0)
	# Kitchen in the south-east corner.
	_piece("fridge", 0.8, 0.75, Vector2(X1 - 0.5, 1.65), -90.0)
	_piece("counter", 1.4, 0.62, Vector2(X1 - 0.41, 2.75), -90.0)
	var sink := Node3D.new()
	sink.position = Vector3(3.32, 0.0, Z1 - 0.41)
	sink.rotation_degrees.y = 180.0
	add_child(sink)
	_f.counter(sink, 1.85, 0.62, false, true)      # no wall cabinets: the window's above the sink
	_piece("dining_set", 1.2, 1.2, Vector2(-1.7, -1.6), 0.0)
	_piece("coat_rack", 0.4, 0.4, Vector2(-0.9, Z1 - 0.3), 180.0)
	# The laptop desk under the south-west window.
	var desk := Node3D.new()
	desk.position = Vector3(-2.55, 0.0, Z1 - 0.45)
	desk.rotation_degrees.y = 180.0
	add_child(desk)
	box(Vector3(1.4, 0.05, 0.7), Vector3(0, 0.74, 0), _f.wood, "wood", 0.0, true, desk)
	for lx in [-0.65, 0.65]:
		for lz in [-0.3, 0.3]:
			box(Vector3(0.05, 0.72, 0.05), Vector3(lx, 0.36, lz), _f.wood, "wood", 0.0, false, desk)
	_f.chair(desk, _f.black, Vector3(0, 0, 0.6), 180.0)
	laptop = Laptop.new()
	laptop.name = "Laptop"
	laptop.position = Vector3(-2.55, 0.765, Z1 - 0.5)
	laptop.rotation_degrees.y = 180.0
	add_child(laptop)

	floor_y = SH
	# Loft: a couch looking out the front, a bookshelf.
	_piece("sofa", 1.8, 0.85, Vector2(-1.8, 2.9), 180.0)
	_piece("bookshelf", 0.9, 0.35, Vector2(-0.3, Z0 + 0.2), 0.0)
	# Bedroom.
	_piece("bed", 1.5, 2.1, Vector2(X1 - 0.1 - 1.05, -1.9), -90.0)
	_piece("nightstand", 0.5, 0.4, Vector2(X1 - 0.3, -0.85), -90.0)
	_piece("dresser", 1.2, 0.5, Vector2(1.3, Z1 - 0.35), 180.0)

	floor_y = BASE_Y
	_piece("workbench", 2.0, 0.7, Vector2(X0 + 0.45, 0.6), 90.0)
	workbench = Workbench.new()
	workbench.name = "Workbench"
	workbench.position = Vector3(X0 + 0.45, floor_y, 0.6)
	add_child(workbench)
	_piece("tool_chest", 0.7, 0.5, Vector2(X0 + 0.4, 2.4), 90.0)
	_piece("water_heater", 0.6, 0.6, Vector2(X1 - 0.45, 3.1), -90.0)
	floor_y = 0.0


## The four stash containers, filled from the character's save.
func _stash() -> void:
	var saved := {}
	var pr := get_node_or_null("/root/Profiles")
	if pr and pr.current:
		for d: Dictionary in pr.current.stash:
			saved[String(d.get("label", ""))] = d
	# [title, floor, centre, rotation, furniture, w, d]
	var spots := [
		[STASH[0], BASE_Y, Vector2(X1 - 0.45, 0.4), -90.0, "gun_safe", 1.0, 0.65],
		[STASH[1], BASE_Y, Vector2(-0.8, Z1 - 0.4), 180.0, "shelving", 2.4, 0.5],
		[STASH[2], SH, Vector2(-3.2, Z0 + 0.32), 0.0, "armoire", 1.1, 0.55],
		[STASH[3], SH, Vector2(2.35, -1.9), -90.0, "toy_chest", 1.0, 0.5],
	]
	for s: Array in spots:
		var spec: Array = s[0]
		var c := LootContainer.new(spec[0], spec[1], spec[2])
		c.name = String(spec[0]).replace(" ", "")
		c.position = Vector3(s[2].x, s[1], s[2].y)
		c.rotation_degrees.y = s[3]
		add_child(c)
		floor_y = 0.0
		_f.call(s[4], c, s[5], s[6])
		if saved.has(spec[0]):
			SaveCodec.grid_fill(c.grid, saved[spec[0]])
		containers.append(c)
	floor_y = 0.0


# ------------------------------------------------------------------ the range out back

func _range() -> void:
	floor_y = 0.0
	var dirt := textured("dirt", img_noise(Color(0.36, 0.27, 0.18), 0.12, 32, 13), 1.5)
	var paint := flat("range_paint", Color(0.85, 0.75, 0.25))
	var steel := flat("target_steel", Color(0.75, 0.73, 0.68), 0.45, 0.6)
	var post := flat("post_wood", Color(0.4, 0.3, 0.2))
	# Firing line: a painted board and a shooting bench.
	box(Vector3(9.0, 0.03, 0.15), Vector3(-2.3, 0.015, FIRING_Z), paint, "wood", 0.0, false)
	var bench := Node3D.new()
	bench.position = Vector3(-2.3, 0, FIRING_Z + 0.9)
	add_child(bench)
	box(Vector3(2.4, 0.05, 0.7), Vector3(0, 0.85, 0), planks, "wood", 0.0, true, bench)
	for lx in [-1.1, 1.1]:
		box(Vector3(0.1, 0.85, 0.6), Vector3(lx, 0.42, 0), planks, "wood", 0.0, true, bench)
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
