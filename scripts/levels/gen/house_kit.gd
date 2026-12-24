class_name HouseKit
extends CabinKit
## The modelled furniture of the generated houses (assets/furniture/house/house_furniture.glb,
## built by tools/blender/house_furniture_build.py). Same materials and merging as the
## cabin's, with two differences: a piece hangs on a node the generator has already placed
## and may be stretched to fit it, and what it's made of ("wood1", "fab", "cab"...) is
## settled per house (HouseFurniture).

const HOUSE_SCENE := "res://assets/furniture/house/house_furniture.glb"

## [mesh, the generator's node, transform on that node, roles, detail_k]
var _hung: Array = []
## Rugs on the floor, to stand contact shadows on: [node, half size].
var _rugs: Array = []
static var _house := {}


func _init(level: LevelKit) -> void:
	kit = level
	load_house()


static func load_house() -> void:
	if not _house.is_empty():
		return
	var root := (load(HOUSE_SCENE) as PackedScene).instantiate()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi.mesh as ArrayMesh
		for s in m.get_surface_count():
			var src := m.surface_get_material(s)
			m.surface_set_material(s, part_material(src.resource_name if src else "paint"))
		_house[String(mi.name)] = m
	root.free()


## A piece's own materials. The ones a house chooses are only name tags until then.
static func part_material(name: String) -> Material:
	var key := "h|" + name
	if _mats.has(key):
		return _mats[key]
	var out: Material
	match name:
		"mirror2":
			var sm := ShaderMaterial.new()
			sm.shader = load("res://shaders/soft_mirror.gdshader")
			out = sm
		"metal":          # no shine in levels (LevelKit.matte), so a metal's metalness only made it dark
			var m := material("metal").duplicate() as StandardMaterial3D
			m.metallic = 0.1
			out = m
		"shade_off":
			var m := material("weave").duplicate() as StandardMaterial3D
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.uv1_scale = Vector3.ONE * 5.0
			m.normal_scale = 0.4
			out = m
		"wood1", "wood2", "cab", "fab", "fab2", "sheet", "col", "car", "appl", "curtain", "rug":
			out = StandardMaterial3D.new()
		_:
			return material(name)
	out.resource_name = name
	_mats[key] = out
	return out


## A material in another colour (times the vertex colours).
static func tinted(name: String, c: Color, both_sides := false) -> StandardMaterial3D:
	var key := "t|%s|%s|%s" % [name, c.to_html(), both_sides]
	if not _mats.has(key):
		var m := material(name).duplicate() as StandardMaterial3D
		m.albedo_color = c
		if both_sides:
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.resource_name = "%s_%s" % [name, c.to_html(false)]
		_mats[key] = m
	return _mats[key]


## One of the generator's own materials (laid out in the world) for a piece with real UVs.
## `tile`: how many metres one repeat of the piece's UVs covers.
static func uploaded(src: StandardMaterial3D, tile: float) -> StandardMaterial3D:
	var key := "u|%d|%s" % [src.get_instance_id(), tile]
	if not _mats.has(key):
		var m := src.duplicate() as StandardMaterial3D
		m.uv1_triplanar = false
		m.uv1_world_triplanar = false
		m.uv1_scale = src.uv1_scale * tile
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.resource_name = "uploaded"
		_mats[key] = m
	return _mats[key]


static func piece(name: String) -> ArrayMesh:
	return _house.get(name)


static func size_of(name: String) -> AABB:
	return HousePieces.PIECES[name]


## Hang piece `name` on `n` (its own space: back toward -Z, y 0 = where it stands).
## Returns the box it fills there.
func hang(n: Node3D, name: String, at := Vector3.ZERO, rot := 0.0, scale := Vector3.ONE, roles := {}, far := 1.0) -> AABB:
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(rot)) * Basis.from_scale(scale), at)
	_hung.append([piece(name), n, xf, roles, far])
	return xf * size_of(name)


func hung_count() -> int:
	return _hung.size()


## Move everything hung since `first` by xf (in its node's space).
func rework(first: int, xf: Transform3D) -> void:
	for i in range(first, _hung.size()):
		_hung[i][2] = xf * (_hung[i][2] as Transform3D)


func rug(n: Node3D, size: Vector2) -> void:
	_rugs.append([n, size / 2.0])


## The lit part of a lamp, which can be shot out. It lights itself, not the room: the
## rooms' own lights are as many as the Thor allows on one mesh.
func lit_shade(n: Node3D, name: String, at: Vector3) -> void:
	var part := name + LAMP
	var b := size_of(part)
	if not _house.has(part + "|c"):
		var src := piece(part)
		var out := ArrayMesh.new()
		for s in src.get_surface_count():
			var st := SurfaceTool.new()
			st.append_from(src, s, Transform3D(Basis(), -b.get_center()))
			st.commit(out)
			out.surface_set_material(s, src.surface_get_material(s))
		_house[part + "|c"] = out
	var f := LightFixture.make(n, _house[part + "|c"], null, b.size * Vector3(0.9, 1, 0.9), at + b.get_center(), [])
	f.lamp.visibility_range_end = 45.0


func batch(cell := 5.0) -> int:
	var inv := kit.global_transform.affine_inverse()
	var rugs: Array = []
	for e: Array in _rugs:
		if is_instance_valid(e[0]) and (e[0] as Node3D).is_inside_tree():
			rugs.append([inv * (e[0] as Node3D).global_transform, e[1]])
	var list: Array = []
	for e: Array in _hung:
		if not is_instance_valid(e[1]) or not (e[1] as Node3D).is_inside_tree():
			continue               # the generator took it out again (in a doorway)
		var xf := inv * (e[1] as Node3D).global_transform * (e[2] as Transform3D)
		var lift := 0.0035
		var foot := xf * (e[0] as ArrayMesh).get_aabb()
		for r: Array in rugs:       # its shadow falls on the rug it stands on
			var q := (r[0] as Transform3D).affine_inverse() * Vector3(foot.get_center().x, xf.origin.y, foot.get_center().z)
			var reach := foot.size / 2.0
			var turned := absf((r[0] as Transform3D).basis.x.x) < 0.5
			if absf(q.y) < 0.3 and absf(q.x) < r[1].x + (reach.z if turned else reach.x) and absf(q.z) < r[1].y + (reach.x if turned else reach.z):
				lift = 0.0155
		list.append([e[0], xf, lift, e[3], e[4]])
	_hung.clear()
	_rugs.clear()
	return merge(list, cell)
