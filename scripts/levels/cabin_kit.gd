class_name CabinKit
extends RefCounted
## Places the modelled furniture (assets/furniture/cabin/cabin_furniture.glb, built by
## tools/blender/cabin_furniture_build.py) in a code-built level, gives its materials
## their textures (assets/textures/cabin/) and merges everything into a few meshes.
##
## A piece stands with its back toward local -Z; its colliders come from CabinPieces.
## Its vertex colours are its tints and baked occlusion. "X__lamp" is the lit part of a
## lamp: it goes in as a LightFixture, so it can be shot out.

const SCENE := "res://assets/furniture/cabin/cabin_furniture.glb"
const TEX := "res://assets/textures/cabin/"
const HOUSE_TEX := "res://assets/textures/house/"       ## The houses' extra ones (HouseKit).
const LAMP := "__lamp"
## Material -> [texture, roughness, metallic]. No texture: the vertex colour alone.
const MATS := {
	"wood_walnut": ["wood_walnut", 0.5, 0.0], "wood_oak": ["wood_oak", 0.55, 0.0], "wood_pine": ["wood_pine", 0.65, 0.0],
	"leather": ["leather", 0.45, 0.0], "weave": ["weave", 0.95, 0.0], "plaid_red": ["plaid_red", 0.95, 0.0], "plaid_green": ["plaid_green", 0.95, 0.0],
	"cloth2_plaid_red": ["plaid_red", 0.95, 0.0], "cloth2_plaid_green": ["plaid_green", 0.95, 0.0],
	"butcher": ["butcher", 0.45, 0.0], "granite": ["granite", 0.3, 0.0], "stone": ["stone", 0.9, 0.0], "bark": ["bark", 0.95, 0.0], "pegboard": ["pegboard", 0.85, 0.0],
	"quilt": ["quilt", 0.95, 0.0], "rug_lodge": ["rug_lodge", 1.0, 0.0], "rug_braided": ["rug_braided", 1.0, 0.0], "print": ["print", 0.8, 0.0],
	"paint": ["", 0.9, 0.0], "satin": ["", 0.42, 0.0], "metal": ["", 0.36, 0.55], "leaf": ["", 0.6, 0.0], "screen": ["print", 0.3, 0.0],
	"glass": ["", 0.1, 0.1],
	"wood_cherry": ["wood_cherry", 0.5, 0.0], "wood_white": ["wood_white", 0.6, 0.0], "brick": ["brick", 0.95, 0.0], "hprint": ["hprint", 0.8, 0.0],
	"quilted": ["quilted", 0.95, 0.0], "sheet_stripe": ["sheet_stripe", 0.95, 0.0], "sheet_kid": ["sheet_kid", 0.95, 0.0],
	"rug_persian": ["rug_persian", 1.0, 0.0], "rug_navy": ["rug_navy", 1.0, 0.0], "rug_geo": ["rug_geo", 1.0, 0.0],
}

var kit: LevelKit
## How far the floor's finish stands above the storey's own height (boards on a slab).
var floor_skin := 0.0
## Placed, not yet merged: [mesh, node, how far to lift its contact patch onto the floor].
var _placed: Array = []
static var _meshes := {}
static var _mats := {}


func _init(level: LevelKit) -> void:
	kit = level
	load_meshes()


static func load_meshes() -> void:
	if _meshes.is_empty():
		var root := (load(SCENE) as PackedScene).instantiate()
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			var m := mi.mesh as ArrayMesh
			for s in m.get_surface_count():
				var src := m.surface_get_material(s)
				m.surface_set_material(s, material(src.resource_name if src else "paint"))
			_meshes[String(mi.name)] = m
		root.free()


static func texture(name: String) -> Texture2D:
	return load(_file(name)) as Texture2D


static func _file(name: String) -> String:
	var own := TEX + name + ".png"
	return own if ResourceLoader.exists(own) else HOUSE_TEX + name + ".png"


## The furniture's materials: UV-mapped, tinted by the vertex colour.
static func material(name: String) -> Material:
	if _mats.has(name):
		return _mats[name]
	var out: Material
	if name in ["contact", "glow", "shade", "mirror"]:
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/%s.gdshader" % ("lampshade" if name == "shade" else name))
		if name == "shade":
			sm.set_shader_parameter("weave", texture("weave"))
		if name == "mirror" and ResourceLoader.exists(TEX + "mirror_bedroom.png"):
			sm.set_shader_parameter("view", texture("mirror_bedroom"))
		out = sm
	else:
		var d: Array = MATS.get(name, [name, 0.95, 0.0] if name.begins_with("fab_") else MATS.paint)
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = d[1]
		m.metallic = d[2]
		# Bare wood and cloth glared where a lamp grazed them (its light comes through the table).
		m.metallic_specular = 0.5 if name in ["satin", "metal", "leather", "glass", "screen"] else 0.1
		if d[1] >= 0.85:
			m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		if d[0] != "":
			m.albedo_texture = texture(d[0])
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			if ResourceLoader.exists(_file(d[0] + "_normal")):
				m.normal_enabled = true
				m.normal_texture = texture(d[0] + "_normal")
		if name == "leaf" or name.begins_with("cloth2_"):
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if name == "glass":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(1, 1, 1, 0.3)
		if name == "screen":
			m.emission_enabled = true
			m.emission_texture = texture("print")
			m.emission = Color.BLACK
			m.emission_energy_multiplier = 0.9
		out = m
	out.resource_name = name
	_mats[name] = out
	return out


## The same textures for walls, floors and beams: laid out in the world, so any box tiles evenly.
static func surface(name: String, metres: float, rough := 0.85, tint := Color.WHITE, world := true) -> StandardMaterial3D:
	# One repeat covers what the file's size says under the texture rule (36 px a foot),
	# whatever the caller asked for, so the same texture has the same detail everywhere.
	metres = texture(name).get_width() / LevelKit.PX_PER_FT * LevelKit.FT
	var key := "s|%s|%s|%s|%s" % [name, metres, tint.to_html(), world]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.resource_name = name
		m.albedo_texture = texture(name)
		m.albedo_color = tint
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.uv1_triplanar = true
		m.uv1_world_triplanar = world
		m.uv1_triplanar_sharpness = 8.0
		m.uv1_scale = Vector3.ONE / metres
		m.roughness = rough
		# The joints in the normal maps glittered; only the floors keep a little sheen.
		m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX if name.begins_with("floor") else BaseMaterial3D.SPECULAR_DISABLED
		m.metallic_specular = 0.1
		if ResourceLoader.exists(_file(name + "_normal")):
			m.normal_enabled = true
			m.normal_texture = texture(name + "_normal")
		_mats[key] = m
	return _mats[key]


static func mesh(name: String) -> ArrayMesh:
	return _meshes.get(name)


static func bounds(name: String) -> AABB:
	return CabinPieces.PIECES[name].aabb


# ------------------------------------------------------------------ placing

## Stand a piece at `at` (y above the storey being built), turned `rot` degrees (0 = its
## back to the north wall, facing south). parent: hang it (and its colliders) on that node.
func put(name: String, at: Vector3, rot := 0.0, parent: Node3D = null, scale := 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.rotation_degrees.y = rot
	n.scale = Vector3.ONE * scale
	if parent:
		n.position = at
		parent.add_child(n)
	else:
		n.position = at + Vector3(0, kit.floor_y, 0)
		kit.add_child(n)
	for s: Array in CabinPieces.PIECES[name].solids:
		var body := StaticBody3D.new()
		body.set_meta("material", s[2])
		body.position = s[1]
		var sh := BoxShape3D.new()
		sh.size = s[0]
		var cs := CollisionShape3D.new()
		cs.shape = sh
		body.add_child(cs)
		n.add_child(body)
	_placed.append([mesh(name), n, maxf(0.0, floor_skin - at.y) + 0.0035])
	return n


## Against a wall: `side` n/s/e/w, `line` where that wall's face is, `along` the place on it.
func against(name: String, side: String, line: float, along: float, y := 0.0, off := 0.0, parent: Node3D = null) -> Node3D:
	var b := -bounds(name).position.z + 0.002 + off      # its back is this far behind its origin
	match side:
		"n": return put(name, Vector3(along, y, line + b), 0.0, parent)
		"s": return put(name, Vector3(along, y, line - b), 180.0, parent)
		"w": return put(name, Vector3(line + b, y, along), 90.0, parent)
	return put(name, Vector3(line - b, y, along), -90.0, parent)


## Which way to turn something at `from` so it faces `to` (floor plan, degrees).
static func toward(from: Vector2, to: Vector2) -> float:
	return rad_to_deg(atan2(to.x - from.x, to.y - from.y))


## A lamp: its body, its lit part as a fixture you can shoot out, and the light it gives.
## `up`: the light's height in the piece.
func lamp(name: String, at: Vector3, rot: float, energy: float, reach: float, up: float, color := Color(1.0, 0.86, 0.66)) -> OmniLight3D:
	var n := put(name, at, rot)
	var l := OmniLight3D.new()
	l.position = n.position + Vector3(0, up, 0)
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.1
	kit.add_child(l)
	var part := name + LAMP
	var b := bounds(part)
	var f := LightFixture.make(n, _centred(part), null, b.size, b.get_center(), [l])
	f.lamp.visibility_range_end = 60.0
	return l


## A lit part moved so its middle is the origin (a fixture's lamp sits on its collider).
static func _centred(part: String) -> ArrayMesh:
	var key := part + "|c"
	if not _meshes.has(key):
		var src := mesh(part)
		var out := ArrayMesh.new()
		var xf := Transform3D(Basis(), -bounds(part).get_center())
		for s in src.get_surface_count():
			var st := SurfaceTool.new()
			st.append_from(src, s, xf)
			st.commit(out)
			out.surface_set_material(s, src.surface_get_material(s))
		_meshes[key] = out
	return _meshes[key]


## Darken the floor along a room's walls (`gaps`: [from, to] along x or z to leave out, per
## side n/s/w/e), and the same for its ceiling: corners get less light, and nothing here casts shadows.
func edges(r: Rect2, y: float, up: bool, w := 0.42, dark := 0.5, gaps := {}) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var yy := kit.floor_y + y
	var n := Vector3.UP if up else Vector3.DOWN
	for side: String in ["n", "s", "w", "e"]:
		var ew := side in ["w", "e"]
		var a: float = r.position.y if ew else r.position.x
		var b: float = r.end.y if ew else r.end.x
		var spans := [[a, b]]
		for g: Array in gaps.get(side, []):
			var next := []
			for s: Array in spans:
				if g[0] > s[0]:
					next.append([s[0], minf(g[0], s[1])])
				if g[1] < s[1]:
					next.append([maxf(g[1], s[0]), s[1]])
			spans = next
		for s: Array in spans:
			if s[1] - s[0] < 0.05:
				continue
			var line: float = {n = r.position.y, s = r.end.y, w = r.position.x, e = r.end.x}[side]
			var into: float = w if side in ["n", "w"] else -w
			var q: Array = []
			for c: Array in [[s[0], 0.0, dark], [s[1], 0.0, dark], [s[1], into * 0.35, dark * 0.42], [s[0], into * 0.35, dark * 0.42], [s[1], into, 0.0], [s[0], into, 0.0]]:
				q.append([Vector3(line + c[1], yy, c[0]) if ew else Vector3(c[0], yy, line + c[1]), c[2]])
			for i in [0, 1, 2, 0, 2, 3, 3, 2, 4, 3, 4, 5]:
				st.set_normal(n)
				st.set_color(Color(q[i][1], q[i][1], q[i][1]))
				st.add_vertex(q[i][0])
	var mi := MeshInstance3D.new()
	mi.name = "EdgeShade"
	mi.mesh = st.commit()
	var m := material("contact").duplicate() as ShaderMaterial
	m.shader = load("res://shaders/contact.gdshader")
	mi.material_override = _double(m)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kit.add_child(mi)


## The contact material without back-face culling (for the ceiling).
static func _double(_m: Material) -> Material:
	if not _mats.has("contact2"):
		var sh := Shader.new()
		sh.code = (load("res://shaders/contact.gdshader") as Shader).code.replace("render_mode unshaded", "render_mode cull_disabled, unshaded")
		var m := ShaderMaterial.new()
		m.shader = sh
		_mats["contact2"] = m
	return _mats["contact2"]


# ------------------------------------------------------------------ merging

## Merge what's been placed: one mesh per material per `cell` metres per storey. Call it
## once everything's in, before LevelKit.batch_fixtures().
func batch(cell := 5.0) -> int:
	var inv := kit.global_transform.affine_inverse()
	var n := merge(_placed.map(func(e: Array) -> Array: return [e[0], inv * (e[1] as Node3D).global_transform, e[2]]), cell)
	_placed.clear()
	return n


## list: [mesh, transform in the level, how far to lift its contact patch,
## {material name in the mesh: material to use instead}, how far off it's drawn (detail_k)].
func merge(list: Array, cell := 5.0) -> int:
	var groups := {}
	for e: Array in list:
		var m: ArrayMesh = e[0]
		var xf: Transform3D = e[1]
		var roles: Dictionary = e[3] if e.size() > 3 else {}
		var far: float = e[4] if e.size() > 4 else 1.0
		if xf.basis.determinant() < 0.0:
			m = _mirrored(m)
		var c := xf * m.get_aabb().get_center()
		var indoor := kit.is_indoor_point(c)
		for s in m.get_surface_count():
			var mt := m.surface_get_material(s)
			mt = roles.get(mt.resource_name, mt)
			var key := "%d|%d|%d|%d|%d|%.2f" % [mt.get_instance_id(), floori(c.x / cell), floori(c.z / cell), floori((xf.origin.y + 0.2) / kit.batch_band), int(indoor), far]
			if not groups.has(key):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				groups[key] = [mt, st, indoor, far]
			var at := xf
			if mt.resource_name == "contact":
				at.origin.y += e[2]
			(groups[key][1] as SurfaceTool).append_from(m, s, at)
	for key: String in groups:
		var g: Array = groups[key]
		var out := MeshInstance3D.new()
		out.name = "Furniture_" + (g[0] as Material).resource_name.validate_node_name()
		out.mesh = (g[1] as SurfaceTool).commit()
		out.material_override = g[0]
		out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if g[2]:
			out.layers = LevelKit.INDOOR_LAYER
		if g[3] != 1.0:
			out.set_meta("detail_k", g[3])
		out.add_to_group("batched")
		out.add_to_group("furniture")
		out.add_to_group(Settings.DETAIL_GROUP)
		Settings.detail_range(out)
		kit.add_child(out)
	return groups.size()


## The same mesh with its triangles turned round, for a transform that mirrors it.
static func _mirrored(src: ArrayMesh) -> ArrayMesh:
	var key := "%d|m" % src.get_instance_id()
	if not _meshes.has(key):
		var out := ArrayMesh.new()
		for s in src.get_surface_count():
			var a := src.surface_get_arrays(s)
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for i in range(0, ix.size(), 3):
				var t := ix[i + 1]
				ix[i + 1] = ix[i + 2]
				ix[i + 2] = t
			a[Mesh.ARRAY_INDEX] = ix
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			out.surface_set_material(s, src.surface_get_material(s))
		_meshes[key] = out
	return _meshes[key]
