class_name Vehicles
extends RefCounted
## Parked cars, on every map: seven 1990s bodies (assets/vehicles/cars/cars.glb, built by
## tools/blender/vehicles_build.py) in the same angular style as the pickup you drive.
##
##   Vehicles.park(node)            give a placed node a car's colliders and remember it
##   Vehicles.draw(level)           draw them all (LevelKit.batch_meshes() does it)
##
## The node's origin is on the ground in the middle of the car, nose toward +Z.
## A car is one mesh with one material, so each kind is one draw call per CELL metres
## however many are parked there; past FAR metres a light version takes over.

const SCENE := "res://assets/vehicles/cars/cars.glb"
const CELL := 24.0
const FAR := 34.0
const GROUP := "parked_car"
## How often each turns up.
const ODDS := {sedan = 32, hatch = 17, minivan = 15, suv = 14, pickup = 11, wagon = 7, woody = 4}
## Faded '90s colours: maroon, navy, forest, champagne, white, silver, black, teal, red, slate, brown.
const PAINTS := [Color("#6e2b2b"), Color("#2c3c60"), Color("#30503c"), Color("#b5a78c"), Color("#d6d4ca"), Color("#9b9ea2"),
	Color("#26272a"), Color("#2f6b6b"), Color("#93302a"), Color("#6c8094"), Color("#5e4938")]

static var _meshes := {}
static var _material: ShaderMaterial


static func load_meshes() -> void:
	if not _meshes.is_empty():
		return
	_material = ShaderMaterial.new()
	_material.resource_name = "vehicle"
	_material.shader = load("res://shaders/vehicle.gdshader")
	var root := (load(SCENE) as PackedScene).instantiate()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi.mesh as ArrayMesh
		m.surface_set_material(0, _material)
		_meshes[String(mi.name)] = m
	root.free()
	_meshes["shadow"] = _shadow()


## A soft dark patch, 1 x 1 m, to lay under a car.
static func _shadow() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 8
	var dark := func(i: int, j: int) -> Color:
		var x := absf(i * 2.0 / n - 1.0)
		var z := absf(j * 2.0 / n - 1.0)
		var v := (1.0 - smoothstep(0.62, 1.0, x)) * (1.0 - smoothstep(0.80, 1.0, z))
		return Color(v, v, v)
	for i in n:
		for j in n:
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				st.set_color(dark.call(i + q.x, j + q.y))
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(float(i + q.x) / n - 0.5, 0, float(j + q.y) / n - 0.5))
	var sm := ShaderMaterial.new()
	sm.resource_name = "contact"
	sm.shader = load("res://shaders/contact.gdshader")
	st.set_material(sm)
	return st.commit()


## Which car, and in what colour, for a spot: settled by where it is, so the generators'
## own dice aren't touched. longest: skip kinds that don't fit.
static func pick(at: Vector3, seed_v := 0, longest := INF) -> Array:
	var h := hash([seed_v, snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01)])
	var kinds: Array = ODDS.keys().filter(func(k: String) -> bool: return VehicleShapes.CARS[k].size.z <= longest)
	var total := 0
	for k: String in kinds:
		total += ODDS[k]
	var roll := absi(h) % total
	var kind: String = kinds[0]
	for k: String in kinds:
		roll -= ODDS[k]
		if roll < 0:
			kind = k
			break
	return [kind, PAINTS[absi(h / 7919) % PAINTS.size()]]


## Park a car on `n` (already in the level, turned the way it should face).
static func park(n: Node3D, kind := "", paint := Color.TRANSPARENT, seed_v := 0) -> void:
	if kind == "" or paint.a == 0.0:
		var p := pick(n.global_position, seed_v)
		kind = p[0] if kind == "" else kind
		paint = p[1] if paint.a == 0.0 else paint
	var spec: Dictionary = VehicleShapes.CARS[kind]
	for pts: Array in spec.hulls:
		var body := StaticBody3D.new()
		body.set_meta("material", "car")
		var cs := CollisionShape3D.new()
		var shape := ConvexPolygonShape3D.new()
		shape.points = PackedVector3Array(pts)
		cs.shape = shape
		body.add_child(cs)
		n.add_child(body)
	n.set_meta("car", {kind = kind, paint = paint})
	n.add_to_group(GROUP)
	var s: Vector3 = spec.size
	n.set_meta("look_box", n.global_transform * AABB(Vector3(-s.x / 2.0, 0, -s.z / 2.0), s))


## While the AI's walking map is baked (MissionLevel), each car stands in as one plain box.
## Its real shape cuts the ground round it into many small pieces, and a path search gives
## up after 4,096 of them: enough cars and a far room can't be reached. Call it with true
## before the level's colliders are read and with false after.
static func plain_for_nav(level: LevelKit, on: bool) -> void:
	for n: Node3D in level.get_tree().get_nodes_in_group(GROUP):
		if n.is_queued_for_deletion() or not level.is_ancestor_of(n):
			continue
		var stand_in := n.get_node_or_null("NavBox")
		if stand_in:
			n.remove_child(stand_in)
			stand_in.free()
		for b: Node in n.get_children():
			if b is StaticBody3D:
				(b as StaticBody3D).collision_layer = 0 if on else 1
		if on:
			var body := StaticBody3D.new()
			body.name = "NavBox"
			var box := BoxShape3D.new()
			var cs := CollisionShape3D.new()
			cs.shape = box
			body.add_child(cs)
			n.add_child(body)
			var size: Vector3 = VehicleShapes.CARS[n.get_meta("car").kind].size
			var skew := absf(wrapf(n.global_rotation_degrees.y, -45.0, 45.0))
			if skew < 6.0:           # all but square in its bay: square it up, for a clean edge
				var b: AABB = n.get_meta("look_box")
				box.size = b.size
				body.global_transform = Transform3D(Basis(), b.get_center())
			else:
				box.size = size
				body.position.y = size.y / 2.0


## Draw every car parked in the level that hasn't been drawn yet. Returns how many.
static func draw(level: LevelKit) -> int:
	if not level.is_inside_tree():
		return 0
	var groups := {}         # "kind|cell|storey|indoors" -> [[transform, paint], ...]
	var count := 0
	var inv := level.global_transform.affine_inverse()
	for n: Node3D in level.get_tree().get_nodes_in_group(GROUP):
		if n.is_queued_for_deletion() or not level.is_ancestor_of(n) or n.get_meta("car").get("drawn", false):
			continue
		var car: Dictionary = n.get_meta("car")
		car.drawn = true
		count += 1
		var xf := inv * n.global_transform
		var c := xf.origin
		var indoor := level.is_indoor_point(c + Vector3.UP)
		var where := "%d|%d|%d" % [floori(c.x / CELL), floori(c.z / CELL), int(indoor)]
		for kind: String in [car.kind, "shadow"]:
			var key := kind + "|" + where
			if not groups.has(key):
				groups[key] = [kind, indoor, []]
			var at := xf
			if kind == "shadow":
				var s: Vector3 = VehicleShapes.CARS[car.kind].size
				at = xf * Transform3D(Basis.from_scale(Vector3(s.x + 0.55, 1, s.z + 0.5)), Vector3(0, 0.026, 0))
			groups[key][2].append([at, car.paint])
	if count == 0:
		return 0
	load_meshes()
	for key: String in groups:
		var g: Array = groups[key]
		if g[0] == "shadow":
			_add(level, _meshes.shadow, g[2], g[1], 0.0, FAR * 2.0)
		else:
			_add(level, _meshes[g[0]], g[2], g[1], 0.0, FAR)
			_add(level, _meshes[g[0] + "_far"], g[2], g[1], FAR, 0.0)
	return count


static func _add(level: LevelKit, mesh: ArrayMesh, list: Array, indoor: bool, from: float, to: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i][0])
		mm.set_instance_custom_data(i, list[i][1])
	var out := MultiMeshInstance3D.new()
	out.name = "Cars"
	out.multimesh = mm
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.visibility_range_begin = from
	out.visibility_range_end = to
	if indoor:
		out.layers = LevelKit.INDOOR_LAYER
	out.add_to_group("car_draws")
	level.add_child(out)
