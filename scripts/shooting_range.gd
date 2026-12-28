extends Node3D
## Grey-box shooting range, built in code: open yard with cover, a range running out
## of the yard's north-west corner (five close lanes: 25 ft, 25 / 50 / 75 / 100 yd,
## then hanging steel at 200 / 300 / 500 / 800 / 1,000 yd across an open field to a
## berm), a two-room building with a roof, and stairs to a platform.
## Everything sits on a 1 m checker grid so distances are easy to judge.

const WALL_T := 0.3

var steel_targets: Array = []        ## the long-range SteelTargets (200-1,000 yd)

var _mat_floor: StandardMaterial3D
var _mat_wall: StandardMaterial3D
var _mat_cover: StandardMaterial3D
var _mat_accent: StandardMaterial3D
var player: Player
var _wall_ballistic := "concrete"  ## Ballistic material used by _wall_x / _wall_z.


func _ready() -> void:
	DisplayServer.screen_set_keep_on(true)
	Ballistics.debug_enabled = Settings.show_bullet_paths  # bullet paths + readout (Settings, default on)
	_mat_floor = _checker_material(Color(0.42, 0.42, 0.40), Color(0.36, 0.36, 0.34), 1.0)
	_mat_wall = _checker_material(Color(0.62, 0.60, 0.55), Color(0.56, 0.54, 0.50), 1.0)
	_mat_cover = _checker_material(Color(0.55, 0.42, 0.26), Color(0.48, 0.36, 0.22), 0.5)
	_mat_accent = _checker_material(Color(0.70, 0.55, 0.20), Color(0.62, 0.48, 0.16), 0.5)

	_build_environment()
	_build_yard()
	_build_lane()
	_build_house()
	_build_platform()
	_build_barriers()
	_build_dummies()
	_build_civilians()
	_build_supply()
	_build_armor()
	_build_new_guns()

	player = Player.new()
	player.name = "Player"
	player.position = Vector3(0, 0.05, 18)
	add_child(player)

	var hud: Node = load("res://scripts/hud.gd").new()
	hud.player = player
	add_child(hud)


# ---------------------------------------------------------------- helpers

func _checker_material(a: Color, b: Color, metres_per_tile: float) -> StandardMaterial3D:
	# One texture holds 2x2 tiles, drawn at the texture rule's size (36 px a foot).
	var metres := metres_per_tile * 2.0
	var px := LevelKit.rule_px(metres)
	var img := LevelKit.hi_checker(px, a, b, 16, 2, 0.12)
	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.resource_name = "range_checker"
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE / metres
	mat.roughness = 0.9
	return mat


## The field beyond the bays: mown grass in two greens (its old 16 ft checker would
## need a texture over 2,000 px across at the rule's detail).
func _field_material(a: Color, b: Color) -> StandardMaterial3D:
	var metres := 8.0 * LevelKit.FT
	var img := LevelKit.hi_noise(LevelKit.rule_px(metres), a.lerp(b, 0.5), 0.05, 24, 12)
	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.resource_name = "range_field"
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE / metres
	mat.roughness = 1.0
	return mat


func _box(size: Vector3, pos: Vector3, mat: Material, rot_deg := Vector3.ZERO, ballistic := "concrete") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.set_meta("material", ballistic)
	body.position = pos
	body.rotation_degrees = rot_deg
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	body.add_child(mi)
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	return body


## Wall running along X at depth z, from x0 to x1.
func _wall_x(z: float, x0: float, x1: float, h: float, y0 := 0.0) -> void:
	_box(Vector3(x1 - x0, h, WALL_T), Vector3((x0 + x1) / 2.0, y0 + h / 2.0, z), _mat_wall, Vector3.ZERO, _wall_ballistic)


## Wall running along Z at x, from z0 to z1.
func _wall_z(x: float, z0: float, z1: float, h: float, y0 := 0.0) -> void:
	_box(Vector3(WALL_T, h, z1 - z0), Vector3(x, y0 + h / 2.0, (z0 + z1) / 2.0), _mat_wall, Vector3.ZERO, _wall_ballistic)


## A floating label (billboard: turns to face you; otherwise it faces the firing line).
func _label(text: String, pos: Vector3, size := 96, billboard := true) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 12
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED if billboard else BaseMaterial3D.BILLBOARD_DISABLED
	l.position = pos
	add_child(l)


# ---------------------------------------------------------------- layout

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.62, 0.70)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.57, 0.62)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_light_color = Color(0.55, 0.62, 0.70)
	env.fog_density = 0.0006   # thin enough to see the 1,000 yd steel (~58% through)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)


func _build_yard() -> void:
	# Ground and perimeter.
	_box(Vector3(48, 1, 48), Vector3(0, -0.5, 0), _mat_floor)
	_wall_x(-24, LANE_X1, 24, 4)     # north wall, open where the range runs out
	_wall_x(24, -24, 24, 4)
	_wall_z(-24, -24, 24, 4)
	_wall_z(24, -24, 24, 4)
	_build_range_extension()

	# Cover near spawn: low walls (crouch behind) and crates (stand behind).
	_box(Vector3(3, 1.0, 0.4), Vector3(-4, 0.5, 13), _mat_cover)
	_box(Vector3(3, 1.0, 0.4), Vector3(3, 0.5, 11), _mat_cover)
	_box(Vector3(1.2, 1.2, 1.2), Vector3(-7, 0.6, 9), _mat_cover, Vector3(0, 20, 0), "wood_crate")
	_box(Vector3(1.2, 1.2, 1.2), Vector3(-7.2, 1.8, 9.1), _mat_cover, Vector3(0, 5, 0), "wood_crate")
	_box(Vector3(1.0, 1.0, 1.0), Vector3(5, 0.5, 5), _mat_cover, Vector3.ZERO, "wood_crate")
	_box(Vector3(0.6, 2.8, 0.6), Vector3(-2, 1.4, 4), _mat_wall)  # pillar for leaning practice
	_box(Vector3(0.6, 2.8, 0.6), Vector3(3, 1.4, 7), _mat_wall)

	_label("SPAWN", Vector3(0, 2.5, 21), 72)


## The range: a strip x LANE_X0..LANE_X1 from the yard (walled to 100 yd), then an open
## field out to a berm past 1,000 yd.
const LANE_X0 := -24.0
const LANE_X1 := -13.0
const FIRING_LINE_Z := 18.0
const WALLED_END_Z := -84.0
const RANGE_END_Z := FIRING_LINE_Z - 914.4 - 25.0
## Long-range steel, each in the clear gap between a close lane's post and the next
## lane's dummy (stand on its mark on the line and the line of fire is clear):
## [x, label, metres from the line, silhouette scale].
const FAR_LANES := [
	[-14.7, "200 yd", 182.88, 1.0], [-16.7, "300 yd", 274.32, 1.0], [-18.7, "500 yd", 457.2, 1.0],
	[-20.7, "800 yd", 731.52, 1.33], [-23.1, "1000 yd", 914.4, 1.33],
]
## Lanes from the yard side out: [x, distance label, metres from the line].
const LANES := [
	[-14.0, "25 ft", 7.62], [-16.0, "25 yd", 22.86], [-18.0, "50 yd", 45.72], [-20.0, "75 yd", 68.58], [-22.0, "100 yd", 91.44],
]


func _build_range_extension() -> void:
	# The close range: 1 m grid ground between walls out to just past 100 yd.
	var length_m := -24.0 - WALLED_END_Z
	var mid := (-24.0 + WALLED_END_Z) / 2.0
	_box(Vector3(LANE_X1 - LANE_X0, 1, length_m), Vector3((LANE_X0 + LANE_X1) / 2.0, -0.5, mid), _mat_floor)
	_wall_z(LANE_X0, WALLED_END_Z, -24, 4)
	_wall_z(LANE_X1, WALLED_END_Z, -24, 4)
	# Beyond: an open field (5 m grid, greener) out past 1,000 yd.
	var field := _field_material(Color(0.44, 0.48, 0.38), Color(0.41, 0.45, 0.35))
	var fx0 := -160.0
	var fx1 := 110.0
	var fz0 := WALLED_END_Z
	var fz1 := RANGE_END_Z - 40.0
	_box(Vector3(fx1 - fx0, 1, fz0 - fz1), Vector3((fx0 + fx1) / 2.0, -0.5, (fz0 + fz1) / 2.0), field)
	# The rest of the field's near edge (beside the walled range) up to the yard wall.
	_box(Vector3(LANE_X0 - fx0, 1, -24.0 - WALLED_END_Z), Vector3((fx0 + LANE_X0) / 2.0, -0.5, mid), field)
	_box(Vector3(fx1 - LANE_X1, 1, -24.0 - WALLED_END_Z), Vector3((LANE_X1 + fx1) / 2.0, -0.5, mid), field)
	# Backstop berm: wide and tall, so misses and high shots stop.
	_box(Vector3(70.0, 14.0, 8.0), Vector3((LANE_X0 + LANE_X1) / 2.0, 7.0, RANGE_END_Z - 4.0), _mat_cover, Vector3.ZERO, "concrete")
	# Distance boards every 100 yd beside the line of fire (left side), and a painted line across.
	for yd in range(200, 1001, 100):
		var z := FIRING_LINE_Z - yd * 0.9144
		_box(Vector3(0.15, 1.6, 0.15), Vector3(LANE_X1 + 1.5, 0.8, z), _mat_accent)
		_box(Vector3(1.6, 0.9, 0.06), Vector3(LANE_X1 + 1.5, 1.9, z), _mat_accent)
		_label("%d YD" % yd, Vector3(LANE_X1 + 1.5, 1.9, z + 0.05), 110, false)
		_box(Vector3(LANE_X1 - LANE_X0, 0.02, 0.25), Vector3((LANE_X0 + LANE_X1) / 2.0, 0.01, z), _mat_accent)


func _build_lane() -> void:
	# Five lanes from one firing line: a post and a sign beside each target.
	_box(Vector3(LANE_X1 - LANE_X0 - 1.0, 0.05, 0.2), Vector3((LANE_X0 + LANE_X1) / 2.0, 0.03, FIRING_LINE_Z), _mat_accent)
	_label("FIRING LINE - 1000 YD RANGE", Vector3((LANE_X0 + LANE_X1) / 2.0, 3.4, FIRING_LINE_Z - 1.5), 48)
	for lane: Array in LANES:
		var x: float = lane[0]
		var z: float = FIRING_LINE_Z - float(lane[2])
		_box(Vector3(0.08, 0.05, 0.4), Vector3(x, 0.03, FIRING_LINE_Z - 0.3), _mat_accent)   # lane mark on the line
		_label(lane[1], Vector3(x, 0.35, FIRING_LINE_Z - 1.2), 24)
		_box(Vector3(0.2, 2.0, 0.2), Vector3(x + 0.75, 1.0, z), _mat_accent)
		_label(lane[1], Vector3(x + 0.75, 2.6, z), int(clampf(48.0 + float(lane[2]) * 2.2, 48.0, 160.0)))
		# A backstop behind each close target (1 m wide: the long lanes pass 0.2 m clear).
		_box(Vector3(1.0, 2.4, 0.6), Vector3(x, 1.2, z - 3.0), _mat_cover, Vector3.ZERO, "concrete")
	# Long-range steel: hanging silhouettes that swing and ring when hit.
	steel_targets.clear()
	for lane: Array in FAR_LANES:
		var x: float = lane[0]
		var d: float = lane[2]
		var st := SteelTarget.new()
		st.shape = "ipsc"
		st.size_k = lane[3]
		st.label = lane[1]
		st.position = Vector3(x, 0.0, FIRING_LINE_Z - d)
		add_child(st)
		steel_targets.append(st)
		_box(Vector3(0.08, 0.05, 0.4), Vector3(x, 0.03, FIRING_LINE_Z - 0.3), _mat_accent)
		_label(lane[1], Vector3(x, 0.35, FIRING_LINE_Z - 1.2), 24)
		# Its distance on a board beside it (readable through the scope, not over the plate).
		_label(lane[1].to_upper(), Vector3(x + 1.6, 0.6, FIRING_LINE_Z - d), 100, false)


func _build_house() -> void:
	# Two-room building: x 8..20, z -8..8, 3 m tall, roof on top.
	var h := 3.0
	_wall_ballistic = "brick"
	_wall_x(8, 8, 13.3, h)        # south wall with front door gap 13.3..14.7
	_wall_x(8, 14.7, 20, h)
	_wall_x(8, 13.3, 14.7, 0.8, 2.2)  # lintel over the door
	_wall_x(-8, 8, 20, h)         # north wall
	_wall_z(8, -8, 3, h)          # west wall with side door gap 3..4.4
	_wall_z(8, 4.4, 8, h)
	_wall_z(8, 3, 4.4, 0.8, 2.2)
	# East wall with a window (gap from 1.0 to 2.0 m high, z -3..-1).
	_wall_z(20, -8, -3, h)
	_wall_z(20, -1, 8, h)
	_wall_z(20, -3, -1, 1.0)
	_wall_z(20, -3, -1, 1.0, 2.0)
	# Interior wall (hollow drywall partition) with doorway 16.8..18.2.
	_wall_ballistic = "drywall_partition"
	_wall_x(0, 8, 16.8, h)
	_wall_x(0, 18.2, 20, h)
	_wall_x(0, 16.8, 18.2, 0.8, 2.2)
	_wall_ballistic = "concrete"
	# Roof.
	_box(Vector3(12.3, 0.2, 16.3), Vector3(14, h + 0.1, 0), _mat_wall)
	# Furniture as indoor cover.
	_box(Vector3(2.0, 0.8, 1.0), Vector3(11, 0.4, 4), _mat_cover, Vector3.ZERO, "wood")
	_box(Vector3(0.5, 1.8, 2.0), Vector3(19.5, 0.9, 5), _mat_cover, Vector3.ZERO, "wood")
	_box(Vector3(1.6, 0.9, 0.8), Vector3(12, 0.45, -5), _mat_cover, Vector3.ZERO, "wood")
	_label("TEST HOUSE", Vector3(14, 4.0, 8.5), 72)


func _build_platform() -> void:
	# Raised platform (top at 2 m) north of spawn, reached by stairs from the south.
	_box(Vector3(6, 2, 6), Vector3(0, 1, -18), _mat_wall)
	var x := 0.0
	var z0 := -10.0  # bottom of the stairs; top meets the platform edge at z = -15
	var steps := 10
	var rise := 0.2
	var run := 0.5
	for i in steps:
		var sh := (i + 1) * rise
		var mi := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = Vector3(2, sh, run)
		mi.mesh = m
		mi.material_override = _mat_accent
		mi.position = Vector3(x, sh / 2.0, z0 - run / 2.0 - i * run)
		add_child(mi)
	# Smooth wedge collider under the steps so the capsule walks up them.
	var top_z := z0 - steps * run
	var wedge := ConvexPolygonShape3D.new()
	wedge.points = PackedVector3Array([
		Vector3(-1, 0, z0), Vector3(1, 0, z0),
		Vector3(-1, 0, top_z), Vector3(1, 0, top_z),
		Vector3(-1, steps * rise, top_z), Vector3(1, steps * rise, top_z),
	])
	var body := StaticBody3D.new()
	body.position = Vector3(x, 0, 0)
	var cs := CollisionShape3D.new()
	cs.shape = wedge
	body.add_child(cs)
	add_child(body)
	# Low railing on the far edge.
	_box(Vector3(6, 0.9, 0.15), Vector3(0, 2.45, -20.9), _mat_cover, Vector3.ZERO, "wood")
	_label("PLATFORM", Vector3(0, 3.6, -18), 64)


# ---------------------------------------------------------------- shooting tests

func _flat_material(c: Color, transparent := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.6
	if transparent:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## A row of real-world barriers with a dummy behind each. Stand at the yellow line (z = 1).
func _build_barriers() -> void:
	var white := _flat_material(Color(0.9, 0.9, 0.88))
	var ply := _checker_material(Color(0.78, 0.62, 0.38), Color(0.72, 0.56, 0.33), 0.25)
	var glass := _flat_material(Color(0.6, 0.8, 0.95, 0.3), true)
	var car := _flat_material(Color(0.55, 0.08, 0.08))
	var steel := _flat_material(Color(0.42, 0.44, 0.47))
	var brick := _checker_material(Color(0.62, 0.32, 0.22), Color(0.55, 0.27, 0.19), 0.25)
	var conc := _mat_wall
	# name, ballistic material, sheet thickness (m), sheets, gap between sheets (m), look
	var rows := [
		["DRYWALL\n2 x 1/2 in stud wall", "drywall", 0.5 * Units.IN_TO_M, 2, 3.5 * Units.IN_TO_M, white],
		["PLYWOOD\n3/4 in", "plywood", 0.75 * Units.IN_TO_M, 1, 0.0, ply],
		["GLASS\n1/4 in", "glass", 0.25 * Units.IN_TO_M, 1, 0.0, glass],
		["CAR DOOR\n2 x 22 gauge", "sheet_metal", 0.03 * Units.IN_TO_M, 2, 4.0 * Units.IN_TO_M, car],
		["STEEL\n1/8 in", "steel", 0.125 * Units.IN_TO_M, 1, 0.0, steel],
		["STEEL\n1/4 in", "steel", 0.25 * Units.IN_TO_M, 1, 0.0, steel],
		["BRICK\n4 in", "brick", 4.0 * Units.IN_TO_M, 1, 0.0, brick],
		["CONCRETE\n6 in", "concrete", 6.0 * Units.IN_TO_M, 1, 0.0, conc],
	]
	var z := -4.0
	for i in rows.size():
		var r: Array = rows[i]
		var x := -11.0 + i * 2.3
		for k in int(r[3]):
			if r[1] == "glass":
				# Real pane: 2-4 holes, then it breaks into pieces; whole again after 5 s.
				var pane := GlassPane.new()
				pane.size = Vector2(1.5, 2.0)
				pane.thickness = r[2]
				pane.material = r[5]
				pane.respawn = 5.0
				pane.position = Vector3(x, 1.0, z)
				add_child(pane)
				continue
			_box(Vector3(1.5, 2.0, r[2]), Vector3(x, 1.0, z - k * (r[4] + r[2])), r[5], Vector3.ZERO, r[1])
		# Steel frame posts so the panel reads as mounted.
		_box(Vector3(0.06, 2.1, 0.06), Vector3(x - 0.78, 1.05, z), steel, Vector3.ZERO, "steel")
		_box(Vector3(0.06, 2.1, 0.06), Vector3(x + 0.78, 1.05, z), steel, Vector3.ZERO, "steel")
		_label(r[0], Vector3(x, 2.6, z), 44)
		var d := TargetDummy.new()
		d.position = Vector3(x, 0.0, z - 2.2)
		add_child(d)
	_box(Vector3(19.0, 0.05, 0.2), Vector3(-2.95, 0.03, 1.0), _mat_accent)
	_label("BARRIER TEST - shoot from here", Vector3(-2.95, 1.0, 1.4), 48)


func _build_dummies() -> void:
	# One target per lane: 25 ft, 25 / 50 / 75 / 100 yd.
	for lane: Array in LANES:
		var dummy := TargetDummy.new()
		dummy.position = Vector3(lane[0], 0.0, FIRING_LINE_Z - float(lane[2]))
		add_child(dummy)
	# Inside the house, behind the drywall partition: shoot it from the front room.
	var hidden := TargetDummy.new()
	hidden.position = Vector3(12.5, 0.0, -2.5)
	add_child(hidden)


## A row of randomly generated people: same base body, different skin, hair,
## beard, height, clothes and pocket contents every time the range loads.
## They can be shot (same body-part damage as the dummies) and searched.
func _build_civilians() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in 5:
		var n := Npc.new()
		n.position = Vector3(9.5 + i * 2.2, 0.0, 11.5)
		n.rotation.y = PI  # face the spawn
		add_child(n)
		n.randomize_person(rng)
	_label("LOOT TEST - shoot them, then search the bodies (A)", Vector3(13.9, 2.4, 11.5), 44)


## A crate of the movie classics and the modern oddballs, each loaded, with two more
## magazines (or speedloaders, or loose rounds) and a box of every load it takes.
func _build_new_guns() -> void:
	var crate := LootContainer.new("New guns", 14, 26)
	crate.position = Vector3(-8.6, 0.45, 17.2)
	crate.set_meta("material", "wood_crate")
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.4, 0.9, 0.8)
	mesh.mesh = box
	mesh.material_override = _checker_material(Color(0.34, 0.27, 0.16), Color(0.3, 0.23, 0.13), 0.25)
	crate.add_child(mesh)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size
	cs.shape = shape
	crate.add_child(cs)
	add_child(crate)
	_label("NEW GUNS", Vector3(-8.6, 1.3, 17.2), 40)
	var calibers := {}
	for id: String in WeaponDB.FUN_GUNS:
		var w := WeaponDB.weapon(id)
		var ammo: AmmoType = AmmoDB.get_ammo(String(w.rig.zero_ammo))
		crate.add(InvItem.loaded(id, ammo, -1, false))
		var mag_id := WeaponDB.default_mag(id)
		if mag_id != "":
			for i in (1 if id == "m60" else 2):
				crate.add(InvItem.magazine(ammo, ItemDB.get_def(mag_id).mag_capacity, mag_id))
		calibers[String(w.caliber)] = true
	for i in 2:
		crate.add(InvItem.speedloader_44(AmmoDB.get_ammo("44_1_jhp240")))
	crate.add(InvItem.magazine(AmmoDB.get_ammo("45_1_fmj230"), 13, "mag_g21"))
	# The calibres the supply crate hasn't got.
	for cal: String in [".50 AE", ".44 Magnum", ".44 Special", "5.7x28mm", "4.6x30mm"]:
		for a in AmmoDB.all_for(cal):
			crate.add(InvItem.rounds(a.id, 50))


## Armour: a locker with both carriers and two plates of each level, and a row of
## people in plate carriers (front and back plates), one per level, to shoot at.
func _build_armor() -> void:
	var locker := LootContainer.new("Armour locker", 12, 12)
	locker.position = Vector3(-6.6, 0.45, 17.2)
	locker.set_meta("material", "sheet_metal")
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.4, 0.9, 0.8)
	mesh.mesh = box
	mesh.material_override = _checker_material(Color(0.25, 0.27, 0.3), Color(0.22, 0.24, 0.27), 0.25)
	locker.add_child(mesh)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size
	cs.shape = shape
	locker.add_child(cs)
	add_child(locker)
	_label("ARMOUR", Vector3(-6.6, 1.3, 17.2), 40)
	locker.add(InvItem.create("plate_carrier"))
	locker.add(InvItem.create("plate_carrier_lp"))
	for pid: String in Armor.PLATES:
		for i in 2:
			locker.add(InvItem.create(pid))
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var i := 0
	for pid: String in Armor.PLATES:
		var n := Npc.new()
		n.position = Vector3(1.0 + i * 2.0, 0.0, 11.5)
		n.rotation.y = PI  # face the spawn
		add_child(n)
		n.randomize_person(rng)
		Armor.dress(n.model.equipment, rng, pid, pid)
		n.set_meta("plate_test", pid)
		_label("PLATE TEST\nLevel %s" % Armor.PLATES[pid].level, Vector3(1.0 + i * 2.0, 2.3, 11.5), 40)
		i += 1


func _mag8() -> InvItem:
	var m := InvItem.create("mag_1911_8")
	m.mag_ammo = AmmoDB.get_ammo("45_2_jhp230")
	m.mag_count = 8
	return m


## Supply crate (A to search) and a mirror (A for a new look) next to spawn.
func _build_supply() -> void:
	var crate := LootContainer.new("Supply crate", 14, 32)
	crate.position = Vector3(-2.6, 0.45, 17.2)
	crate.set_meta("material", "wood_crate")
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.4, 0.9, 0.8)
	mesh.mesh = box
	mesh.material_override = _checker_material(Color(0.42, 0.45, 0.28), Color(0.38, 0.41, 0.25), 0.25)
	crate.add_child(mesh)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size
	cs.shape = shape
	crate.add_child(cs)
	add_child(crate)
	_label("SUPPLY CRATE", Vector3(-2.6, 1.3, 17.2), 40)
	for id in ["backpack", "vest", "jacket", "cap", "beanie", "tshirt", "laptop"]:
		crate.add(InvItem.create(id))
	for a in AmmoDB.all_for(".45 ACP"):
		crate.add(InvItem.magazine(a, 7))
	for i in 4:
		crate.add(InvItem.magazine(null, 0))
	for a in AmmoDB.all_for(".45 ACP"):
		crate.add(InvItem.rounds(a.id, 50))
		crate.add(InvItem.rounds(a.id, 50))
	# 5.56 for the M4: two loaded 30-rounders of each load, empties, and loose rounds.
	for a in AmmoDB.all_for("5.56 NATO"):
		for i in 2:
			crate.add(InvItem.magazine(a, 30, "mag_stanag"))
	for i in 2:
		crate.add(InvItem.magazine(null, 0, "mag_stanag"))
	for a in AmmoDB.all_for("5.56 NATO"):
		crate.add(InvItem.rounds(a.id, 50))
	# 9mm for the MP5: two loaded 30-rounders of each load, empties, and loose rounds.
	for a in AmmoDB.all_for("9x19mm"):
		for i in 2:
			crate.add(InvItem.magazine(a, 30, "mag_mp5"))
		crate.add(InvItem.rounds(a.id, 50))
	for i in 2:
		crate.add(InvItem.magazine(null, 0, "mag_mp5"))
	# .308 for the Remington 700: a box (20) of each load, two of the match loads.
	for a in AmmoDB.all_for(".308 Win"):
		crate.add(InvItem.rounds(a.id, 20))
	crate.add(InvItem.rounds("308_2_m118lr", 20))
	crate.add(InvItem.rounds("308_3_168smk", 20))
	# 7.62x39 for the AKM: two loaded mags and 50 loose rounds of each load, two empties.
	for a in AmmoDB.all_for("7.62x39"):
		for i in 2:
			crate.add(InvItem.magazine(a, 30, "mag_akm"))
		crate.add(InvItem.rounds(a.id, 50))
	for i in 2:
		crate.add(InvItem.magazine(null, 0, "mag_akm"))
	# UMP45: two loaded 25-rounders of ball and two empties (the .45 comes from the pistols' boxes).
	for i in 2:
		crate.add(InvItem.magazine(AmmoDB.get_ammo("45_1_fmj230"), 25, "mag_ump45"))
		crate.add(InvItem.magazine(null, 0, "mag_ump45"))
	# MP40: two loaded 32-round sticks and an empty.
	for i in 2:
		crate.add(InvItem.magazine(AmmoDB.get_ammo("9_1_fmj124"), 32, "mag_mp40"))
	crate.add(InvItem.magazine(null, 0, "mag_mp40"))
	# Thompson: two loaded 30-round sticks, a loaded 20 and two empties.
	for i in 2:
		crate.add(InvItem.magazine(AmmoDB.get_ammo("45_1_fmj230"), 30, "mag_thompson"))
	crate.add(InvItem.magazine(AmmoDB.get_ammo("45_1_fmj230"), 20, "mag_thompson_20"))
	for i in 2:
		crate.add(InvItem.magazine(null, 0, "mag_thompson"))
	# AUG: two loaded 30s, a loaded 42 and an empty 30.
	for i in 2:
		crate.add(InvItem.magazine(AmmoDB.get_ammo("556_1_m193"), 30, "mag_aug"))
	crate.add(InvItem.magazine(AmmoDB.get_ammo("556_1_m193"), 42, "mag_aug_42"))
	crate.add(InvItem.magazine(null, 0, "mag_aug"))
	# M14: two loaded 20-round magazines of ball, a loaded 10 and two empties.
	for i in 2:
		crate.add(InvItem.magazine(AmmoDB.get_ammo("308_1_m80"), 20, "mag_m14"))
	crate.add(InvItem.magazine(AmmoDB.get_ammo("308_1_m80"), 10, "mag_m14_10"))
	for i in 2:
		crate.add(InvItem.magazine(null, 0, "mag_m14"))
	# FAL: two loaded 20-round magazines of ball and an empty.
	for i in 2:
		crate.add(InvItem.magazine(AmmoDB.get_ammo("308_1_m80"), 20, "mag_fal"))
	crate.add(InvItem.magazine(null, 0, "mag_fal"))
	# Saiga-12K magazines: two of 00 buck, one of slugs, an empty.
	for i in 2:
		crate.add(InvItem.magazine(AmmoDB.get_ammo("12_1_00buck"), 8, "mag_saiga"))
	crate.add(InvItem.magazine(AmmoDB.get_ammo("12_5_slug"), 8, "mag_saiga"))
	crate.add(InvItem.magazine(null, 0, "mag_saiga"))
	# 7.92 Kurz for the StG 44: two loaded magazines of wartime ball, one of each modern
	# load, an empty, and loose rounds of each load.
	for i in 2:
		crate.add(InvItem.magazine(AmmoDB.get_ammo("792k_1_pp43"), 30, "mag_stg44"))
	crate.add(InvItem.magazine(AmmoDB.get_ammo("792k_2_fmj124"), 30, "mag_stg44"))
	crate.add(InvItem.magazine(AmmoDB.get_ammo("792k_3_sp125"), 30, "mag_stg44"))
	crate.add(InvItem.magazine(null, 0, "mag_stg44"))
	for a in AmmoDB.all_for("7.92x33 Kurz"):
		crate.add(InvItem.rounds(a.id, 40))
	# 7.92x57 Mauser for the Kar98k: loose rounds of each load (five of a load are a clip).
	for a in AmmoDB.all_for("7.92x57 Mauser"):
		crate.add(InvItem.rounds(a.id, 40))
	# 7.62x25 Tokarev for the PPSh: a full drum of ball, two loaded boxes (ball and steel
	# core), an empty box, and loose rounds of each load.
	crate.add(InvItem.magazine(AmmoDB.get_ammo("762t_2_fmj86"), 71, "mag_ppsh_71"))
	crate.add(InvItem.magazine(AmmoDB.get_ammo("762t_2_fmj86"), 35, "mag_ppsh_35"))
	crate.add(InvItem.magazine(AmmoDB.get_ammo("762t_1_pst"), 35, "mag_ppsh_35"))
	crate.add(InvItem.magazine(null, 0, "mag_ppsh_35"))
	for a in AmmoDB.all_for("7.62x25 Tokarev"):
		crate.add(InvItem.rounds(a.id, 50))
	# .30-06 for the Garand: loaded clips (four of M2 ball, one each of M72 match and M2 AP),
	# two empty clips to fill, and loose rounds of each load.
	for i in 4:
		crate.add(InvItem.magazine(AmmoDB.get_ammo("3006_1_m2ball"), 8, "clip_garand"))
	crate.add(InvItem.magazine(AmmoDB.get_ammo("3006_3_m72"), 8, "clip_garand"))
	crate.add(InvItem.magazine(AmmoDB.get_ammo("3006_2_m2ap"), 8, "clip_garand"))
	for i in 2:
		crate.add(InvItem.magazine(null, 0, "clip_garand"))
	for a in AmmoDB.all_for(".30-06"):
		crate.add(InvItem.rounds(a.id, 24))
	# .357 Magnum and .38 Special for the Python: 50 loose of each load, and three
	# speedloaders (two loaded with magnum JHP, one empty to fill).
	for a in AmmoDB.all_for(".357 Magnum") + AmmoDB.all_for(".38 Special"):
		crate.add(InvItem.rounds(a.id, 50))
	for i in 2:
		crate.add(InvItem.speedloader(AmmoDB.get_ammo("357_1_jhp125")))
	crate.add(InvItem.create("speedloader_357"))
	# C4 breaching charges: four on the clacker, two on a 10 s timer.
	for i in 6:
		var c4 := InvItem.create("c4_charge")
		if i >= 4:
			c4.set_meta("timer", 10)
		crate.add(c4)
	for i in 6:
		crate.add(InvItem.create("m67"))
	for i in 6:
		crate.add(InvItem.create("dynamite"))
	# 12 gauge for the Mossberg: two boxes' worth (20 shells) of each load.
	for a in AmmoDB.all_for("12 gauge"):
		crate.add(InvItem.rounds(a.id, 20))
		crate.add(InvItem.rounds(a.id, 20))
	# Gun parts bench: attachments for the 1911, 8-round mags and a spare pistol.
	var bench := LootContainer.new("Gun parts", 12, 30)
	bench.position = Vector3(-4.6, 0.45, 17.2)
	bench.set_meta("material", "wood_crate")
	var bm := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(1.4, 0.9, 0.8)
	bm.mesh = bb
	bm.material_override = _checker_material(Color(0.3, 0.3, 0.32), Color(0.26, 0.26, 0.28), 0.25)
	bench.add_child(bm)
	var bcs := CollisionShape3D.new()
	var bshape := BoxShape3D.new()
	bshape.size = bb.size
	bcs.shape = bshape
	bench.add_child(bcs)
	add_child(bench)
	_label("GUN PARTS", Vector3(-4.6, 1.3, 17.2), 40)
	for id in ["barrel_1911_threaded", "supp_45", "rail_1911", "light_m3", "grips_1911_rubber", "sights_1911_night", "rds_micro", "holo", "prism_4x", "buis_rear",
			"handguard_m4_std", "handguard_m4_mlok", "fh_3prong", "brake_556", "supp_556",
			"barrel_m500_20", "heat_shield_m500", "stock_m500_pg", "forend_m500_light", "saddle_m500",
			"supp_mp5", "stock_mp5_a3", "claw_mp5", "handguard_mp5_light", "scope_mildot",
			"supp_mac10", "strap_mac10", "rail_mac10", "barrel_g30_threaded", "plate_g30_rmr", "rds_pistol", "supp_762", "mount_ak",
			"supp_ump45", "vfg"]:
		bench.add(InvItem.create(id))
	for i in 3:
		bench.add(_mag8())
	bench.add(InvItem.pistol(AmmoDB.get_ammo("45_1_fmj230"), 7, true))
	# The WWI M1911 and the railed 1911 Tactical (an 8-rounder in it), and the 1911 grips and sights to swap.
	bench.add(InvItem.pistol(AmmoDB.get_ammo("45_1_fmj230"), 7, true, "m1911_ww1"))
	bench.add(InvItem.pistol(AmmoDB.get_ammo("45_1_fmj230"), 8, true, "m1911_tac", "mag_1911_8"))
	for id in ["grips_1911_ww1", "grips_1911_g10", "sights_1911_novak"]:
		bench.add(InvItem.create(id))
	bench.add(InvItem.rifle(AmmoDB.get_ammo("556_2_m855"), 30, false))
	# An M16A2 with M855 in (chamber empty: charge it).
	bench.add(InvItem.m16(AmmoDB.get_ammo("556_2_m855"), 30, false))
	# A Mossberg 500 in "cruiser ready" (tube full, chamber empty: pump to make it ready).
	bench.add(InvItem.shotgun(AmmoDB.get_ammo("12_1_00buck"), 5, false))
	# A Benelli M4 with a full tube (7 00 buck), chamber empty: rack it to make it ready.
	bench.add(InvItem.benelli(AmmoDB.get_ammo("12_1_00buck"), 7, false))
	# A Winchester 1897 trench gun, five of 00 buck in the tube, the chamber empty.
	bench.add(InvItem.m1897(AmmoDB.get_ammo("12_1_00buck"), 5, false, true))
	# A Saiga-12K, stock folded, 00 buck in the magazine (chamber empty: charge it).
	bench.add(InvItem.saiga(AmmoDB.get_ammo("12_1_00buck"), 8, false, false))
	bench.add(InvItem.smg(AmmoDB.get_ammo("9_1_fmj124"), 30, false))
	# An StG 44 with wartime ball in it (chamber empty: charge it).
	bench.add(InvItem.stg44(AmmoDB.get_ammo("792k_1_pp43"), 30, false))
	# An AKM with PS in it (chamber empty: charge it).
	bench.add(InvItem.ak(AmmoDB.get_ammo("762_1_ps"), 30, false))
	# A UMP45 with ball in it, stock out (chamber empty: charge it).
	bench.add(InvItem.ump(AmmoDB.get_ammo("45_1_fmj230"), 25, false))
	# A Kar98k with five of s.S. ball in the box, chamber empty (work the bolt).
	bench.add(InvItem.k98k(AmmoDB.get_ammo("792_1_ss"), 5, false))
	# A Marlin 1894, nine .357 in the tube, chamber empty (work the lever).
	bench.add(InvItem.marlin(AmmoDB.get_ammo("357_2_jsp158"), 9, false))
	# A Steyr AUG A1, loaded and chambered.
	bench.add(InvItem.aug(AmmoDB.get_ammo("556_1_m193"), 30, true))
	# An FN FAL, a magazine of ball in and one chambered.
	bench.add(InvItem.fal(AmmoDB.get_ammo("308_1_m80"), 20, true))
	# An M14 with ball in it (chamber empty: charge it).
	bench.add(InvItem.m14(AmmoDB.get_ammo("308_1_m80"), 20, false))
	# An FN SCAR-L, stock out, a STANAG in and one chambered.
	bench.add(InvItem.scar(AmmoDB.get_ammo("556_1_m193"), 30, true))
	# An M1 Garand, a clip in (seven left) and one chambered.
	bench.add(InvItem.garand(AmmoDB.get_ammo("3006_1_m2ball"), 7, true))
	# An MP40, bolt back (cocked), stock out, a 32-round stick in.
	bench.add(InvItem.mp40(AmmoDB.get_ammo("9_1_fmj124"), 32, true))
	# A PPSh-41, bolt back (cocked), a full drum in.
	bench.add(InvItem.ppsh(AmmoDB.get_ammo("762t_2_fmj86"), 71, true))
	# A Thompson M1A1, bolt back (cocked), a 30-round stick in.
	bench.add(InvItem.thompson(AmmoDB.get_ammo("45_1_fmj230"), 30, true))
	# A Glock 30, loaded, with a spare 10 and a 13-rounder.
	bench.add(InvItem.glock30(AmmoDB.get_ammo("45_1_fmj230"), 10, true))
	# A Glock 18 with the 19-round magazine, a 17 and a 33-round stick.
	bench.add(InvItem.glock18(AmmoDB.get_ammo("9_1_fmj124"), 19, true))
	bench.add(InvItem.magazine(AmmoDB.get_ammo("9_1_fmj124"), 17, "mag_g17"))
	bench.add(InvItem.magazine(AmmoDB.get_ammo("9_1_fmj124"), 33, "mag_g17_33"))
	bench.add(InvItem.magazine(AmmoDB.get_ammo("45_1_fmj230"), 10, "mag_g30"))
	bench.add(InvItem.magazine(AmmoDB.get_ammo("45_1_fmj230"), 13, "mag_g21"))
	# A Colt Python, six .357 in the cylinder.
	bench.add(InvItem.python(AmmoDB.get_ammo("357_1_jhp125"), 6))
	# A Beretta M9, loaded, with a spare 15 and a 20-rounder.
	bench.add(InvItem.m9(AmmoDB.get_ammo("9_1_fmj124"), 15, true))
	bench.add(InvItem.magazine(AmmoDB.get_ammo("9_1_fmj124"), 15, "mag_m9"))
	bench.add(InvItem.magazine(AmmoDB.get_ammo("9_1_fmj124"), 20, "mag_m9_20"))
	# A MAC-10, cocked, and two more full magazines.
	bench.add(InvItem.machine_pistol(AmmoDB.get_ammo("45_1_fmj230"), 30, true))
	for i in 2:
		bench.add(InvItem.magazine(AmmoDB.get_ammo("45_1_fmj230"), 30, "mag_mac10"))
	# A Remington 700 with the 3.5-10x scope on, four of M118LR in the box, chamber empty.
	var r700 := InvItem.bolt_rifle(AmmoDB.get_ammo("308_2_m118lr"), 4, false)
	r700.mods.optic = InvItem.create("scope_mildot")
	bench.add(r700)
	for id in ["gpu", "medkit", "water", "ifak", "painkillers", "painkillers", "beans", "cash", "cash", "cash", "gold", "gold", "docs"]:
		crate.add(InvItem.create(id))

	var mirror := Mirror.new()
	mirror.position = Vector3(2.6, 1.0, 19.6)
	var glass := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(1.0, 1.9, 0.05)
	glass.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.75, 0.8, 0.85)
	gm.metallic = 0.9
	gm.roughness = 0.1
	glass.material_override = gm
	mirror.add_child(glass)
	var ms := CollisionShape3D.new()
	var mshape := BoxShape3D.new()
	mshape.size = pm.size
	ms.shape = mshape
	mirror.add_child(ms)
	mirror.set_meta("material", "glass")
	add_child(mirror)
	_label("MIRROR", Vector3(2.6, 2.2, 19.6), 40)
