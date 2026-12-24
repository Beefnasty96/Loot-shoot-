class_name LevelKit
extends Node3D
## Building blocks for code-built levels: procedural early-2000s-style textures,
## boxes with ballistic materials, walls with door/window openings (real wall
## build-ups so bullets go through drywall but not brick), hinged doors,
## breakable windows, gable roofs, room lights and simple furniture.
## Designed in feet like a floor plan (ft() converts), built in metres.

const FT := 0.3048
const IN := 0.0254
const CEILING := 8.0 * FT
const INT_WALL := 4.5 * IN          ## 2x4 studs + 1/2 in drywall both sides.
const EXT_WALL := 6.0 * IN          ## Siding, OSB, batts, drywall.
const DOOR_H := 80.0 * IN           ## 6 ft 8 in.

var _mats := {}
var _rng := RandomNumberGenerator.new()
## Height of the storey being built: box(), cylinder(), wall() and room() add it to their y, so a second
## floor is built with the same calls as the first. Parented boxes are local to their parent and don't.
var floor_y := 0.0
## Generated levels: uploaded textures (assets/textures/) mixed into the materials they pick.
var textures: TexturePool
## Ceiling finish for room(); null = popcorn.
var ceiling_material: Material
## Storey height batch_meshes() keeps apart (so a chunk is only lit by its own floor's lights).
var batch_band := 2.7


static func ft(v: float) -> float:
	return v * FT


# ------------------------------------------------------------------ textures & materials

## Cached material by name; `make` builds it the first time.
func mat(name: String, make: Callable) -> StandardMaterial3D:
	if not _mats.has(name):
		_mats[name] = make.call()
	return _mats[name]


func flat(name: String, c: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	return mat(name, func():
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		m.metallic = metal
		return m)


## Textured material, world-space triplanar so any box size tiles evenly. `metres` = one texture repeat.
func textured(name: String, img: Image, metres: float, rough := 0.85) -> StandardMaterial3D:
	return mat(name, func():
		img.generate_mipmaps()
		var m := StandardMaterial3D.new()
		m.albedo_texture = ImageTexture.create_from_image(img)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE / metres
		m.roughness = rough
		return m)


func img_noise(c: Color, amount: float, size := 32, seed_v := 1) -> Image:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var k := r.randf_range(-amount, amount)
			img.set_pixel(x, y, Color(c.r + k, c.g + k, c.b + k))
	return img


## Horizontal boards (vinyl siding, wood paneling has vertical grooves: set vertical).
func img_boards(c: Color, groove: Color, boards: int, vertical := false, size := 64, grain := 0.03) -> Image:
	var r := RandomNumberGenerator.new()
	r.seed = boards * 7 + (1 if vertical else 0)
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var bh := size / boards
	for y in size:
		for x in size:
			var a := x if vertical else y
			var b := y if vertical else x
			var col := c
			var shade := r.randf_range(-grain, grain) + sin(b * 0.35 + a * 0.05) * grain * 0.5
			col = Color(col.r + shade, col.g + shade, col.b + shade)
			if a % bh == 0:
				col = groove
			elif a % bh == bh - 1 and not vertical:
				col = c.darkened(0.12)        # shadow under each siding lap
			img.set_pixel(x, y, col)
	return img


func img_checker(a: Color, b: Color, size := 32, cells := 4) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var cs := size / cells
	for y in size:
		for x in size:
			var c := a if ((x / cs) + (y / cs)) % 2 == 0 else b
			if x % cs == 0 or y % cs == 0:
				c = c.darkened(0.15)
			img.set_pixel(x, y, c)
	return img


func img_brick(brick: Color, mortar: Color, size := 64) -> Image:
	var r := RandomNumberGenerator.new()
	r.seed = 99
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var rows := 8
	var rh := size / rows
	for y in size:
		var row := y / rh
		var off := (rh * 2) if row % 2 == 0 else 0
		for x in size:
			var bx := (x + off) % (size / 2)
			var c := brick
			if y % rh == 0 or bx == 0:
				c = mortar
			else:
				var k := r.randf_range(-0.05, 0.05)
				c = Color(c.r + k, c.g + k * 0.6, c.b + k * 0.5)
			img.set_pixel(x, y, c)
	return img


## Small repeating flower print on a ground colour (1995 sofas and wallpaper).
func img_floral(ground: Color, petal: Color, leaf: Color, size := 32) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	img.fill(ground)
	var centres := [Vector2(8, 8), Vector2(24, 24), Vector2(24, 6), Vector2(8, 26)]
	for c: Vector2 in centres:
		for y in size:
			for x in size:
				var d := Vector2(x, y).distance_to(c)
				if d < 2.0:
					img.set_pixel(x, y, petal.darkened(0.3))
				elif d < 4.2 and fmod(atan2(y - c.y, x - c.x) * 5.0 / TAU + 10.0, 1.0) < 0.6:
					img.set_pixel(x, y, petal)
				elif d < 5.5 and absf(x - c.x - 3.0) < 1.0:
					img.set_pixel(x, y, leaf)
	return img


# ------------------------------------------------------------------ geometry

## Box with collision and a ballistic material. collide=false -> just the mesh (trim, paint, rugs).
func box(size: Vector3, pos: Vector3, m: Material, ballistic := "concrete", rot_y_deg := 0.0, collide := true, parent: Node = null) -> Node3D:
	var host: Node = parent if parent else self
	if parent == null:
		pos.y += floor_y
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	if not collide:
		mi.position = pos
		mi.rotation_degrees.y = rot_y_deg
		host.add_child(mi)
		return mi
	var body := StaticBody3D.new()
	body.set_meta("material", ballistic)
	body.position = pos
	body.rotation_degrees.y = rot_y_deg
	body.add_child(mi)
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	host.add_child(body)
	return body


func cylinder(radius: float, height: float, pos: Vector3, m: Material, ballistic := "wood", collide := true) -> Node3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	pos.y += floor_y
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	if not collide:
		mi.position = pos
		add_child(mi)
		return mi
	var body := StaticBody3D.new()
	body.set_meta("material", ballistic)
	body.position = pos
	body.add_child(mi)
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	return body


## A wall between two points on the floor plan (axis-aligned), with openings.
## layers: [[thickness, ballistic, material], ...] from the `inside` face outward. inside = +1/-1 along the
## wall's normal (+Z for walls along X, +X for walls along Z). Openings (distances from `a` along the wall):
##   {at, w, kind = "door"|"window"|"open", sill, head, door = {...Door properties}}
func wall(a: Vector2, b: Vector2, layers: Array, inside := 1.0, openings: Array = [], height := CEILING) -> void:
	var along_x := absf(b.y - a.y) < 0.001
	var length := absf((b.x - a.x) if along_x else (b.y - a.y))
	var start := minf(a.x, b.x) if along_x else minf(a.y, b.y)
	var total_t := 0.0
	for l: Array in layers:
		total_t += l[0]
	# Spans of solid wall between openings, plus the bits above/below each opening.
	var ops := openings.duplicate()
	ops.sort_custom(func(p, q): return p.at < q.at)
	var cursor := 0.0
	var pieces: Array = []   # [from, to, y0, y1]
	for o: Dictionary in ops:
		var o0: float = o.at - o.w / 2.0
		var o1: float = o.at + o.w / 2.0
		if o0 > cursor + 0.002:     # not a sliver from rounding (between double-door leaves: solid and invisible)
			pieces.append([cursor, o0, 0.0, height])
		var head: float = o.get("head", DOOR_H if o.kind != "window" else 82.0 * IN)
		var sill: float = o.get("sill", 0.0 if o.kind != "window" else 36.0 * IN)
		if head < height:
			pieces.append([o0, o1, head, height])
		if sill > 0.0:
			pieces.append([o0, o1, 0.0, sill])
		cursor = o1
		var mid := start + float(o.at)
		var centre := Vector3(mid, 0.0, a.y) if along_x else Vector3(a.x, 0.0, mid)
		match o.kind:
			"window":
				_window(centre, o.w, sill, head, along_x, total_t)
			"door":
				var d := Door.new()
				d.width = o.w - 0.02
				d.height = head - 0.01
				for k in o.get("door", {}):
					d.set(k, o.door[k])
				d.position = centre + Vector3(0, floor_y, 0)
				d.rotation.y = 0.0 if along_x else PI / 2.0
				add_child(d)
				_trim_frame(centre, o.w, head, along_x, total_t)
			"open":
				_trim_frame(centre, o.w, head, along_x, total_t)
	if cursor < length - 0.002:
		pieces.append([cursor, length, 0.0, height])
	for p: Array in pieces:
		var acc := 0.0
		for l: Array in layers:
			var t: float = l[0]
			var normal_off: float = (total_t / 2.0 - acc - t / 2.0) * inside
			acc += t
			var size: Vector3 = Vector3(p[1] - p[0], p[3] - p[2], t) if along_x else Vector3(t, p[3] - p[2], p[1] - p[0])
			var c: float = start + (p[0] + p[1]) / 2.0
			var pos: Vector3 = Vector3(c, (p[2] + p[3]) / 2.0, a.y + normal_off) if along_x else Vector3(a.x + normal_off, (p[2] + p[3]) / 2.0, c)
			box(size, pos, l[2], l[1])


## Glass pane (breaks and stays broken) with a white frame and a sill.
func _window(centre: Vector3, w: float, sill: float, head: float, along_x: bool, wall_t: float) -> void:
	var glass := mat("glass", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.7, 0.82, 0.9, 0.28)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.05
		m.metallic = 0.3
		return m)
	var h := head - sill
	# Takes 2-4 holes, then breaks into 6-12 pieces; some stay in the frame (stays broken).
	var pane := GlassPane.new()
	pane.size = Vector2(w - 0.06, h - 0.06)
	pane.thickness = 0.006
	pane.material = glass
	pane.seed_value = _rng.randi() | 1
	pane.position = centre + Vector3(0, floor_y + sill + h / 2.0, 0)
	pane.rotation.y = 0.0 if along_x else PI / 2.0
	add_child(pane)
	var trim := flat("trim", Color(0.95, 0.94, 0.9), 0.5)
	# Muntin cross (a 1995 builder-grade colonial grid).
	box(Vector3(w, 0.025, 0.02) if along_x else Vector3(0.02, 0.025, w), centre + Vector3(0, sill + h / 2.0, 0), trim, "wood", 0.0, false)
	box(Vector3(0.025, h, 0.024) if along_x else Vector3(0.024, h, 0.025), centre + Vector3(0, sill + h / 2.0, 0), trim, "wood", 0.0, false)   # a bit deeper than the bar across, so their faces don't share a plane
	_trim_frame(centre, w, head, along_x, wall_t, sill)
	box(Vector3(w + 0.1, 0.03, wall_t + 0.06) if along_x else Vector3(wall_t + 0.06, 0.03, w + 0.1), centre + Vector3(0, sill, 0), trim, "wood", 0.0, false)


## Casing around an opening, both faces of the wall.
func _trim_frame(centre: Vector3, w: float, head: float, along_x: bool, wall_t: float, sill := 0.0) -> void:
	var trim := flat("trim", Color(0.95, 0.94, 0.9), 0.5)
	var depth := wall_t + 0.02
	var h := head - sill
	# The casing laps 6 mm into the opening, so the cut ends of the wall sit inside it
	# (face to face with the wall's end they flickered).
	var lap := 0.006
	for side in [-1.0, 1.0]:
		var cx: float = side * (w / 2.0 + 0.03 - lap / 2.0)
		var off := Vector3(cx, sill + h / 2.0, 0.0) if along_x else Vector3(0.0, sill + h / 2.0, cx)
		box(Vector3(0.06 + lap, h, depth) if along_x else Vector3(depth, h, 0.06 + lap), centre + off, trim, "wood", 0.0, false)
	box(Vector3(w + 0.12, 0.07 + lap, depth) if along_x else Vector3(depth, 0.07 + lap, w + 0.12), centre + Vector3(0, head + 0.035 - lap / 2.0, 0), trim, "wood", 0.0, false)


## Floor finish (no collision; the slab underneath has it) and ceiling for a rectangular room.
func room(x0: float, z0: float, x1: float, z1: float, floor_m: Material, ceiling := true, light := 1.0) -> void:
	if floor_m != null:
		box(Vector3(x1 - x0, 0.02, z1 - z0), Vector3((x0 + x1) / 2.0, 0.01, (z0 + z1) / 2.0), floor_m, "concrete", 0.0, false)
	if ceiling:
		var popcorn: Material = ceiling_material if ceiling_material else textured("popcorn", img_noise(Color(0.9, 0.89, 0.86), 0.05, 32, 4), 0.5, 1.0)
		# Its underside sits 16 mm below the ceiling line: anything else up there (the floor
		# above, a ceiling slab) has its own face at CEILING, and two faces in one plane flicker.
		box(Vector3(x1 - x0, 0.02, z1 - z0), Vector3((x0 + x1) / 2.0, CEILING - 0.006, (z0 + z1) / 2.0), popcorn, "drywall", 0.0, false)
	if light > 0.0:
		var l := OmniLight3D.new()
		l.position = Vector3((x0 + x1) / 2.0, floor_y + CEILING - 0.25, (z0 + z1) / 2.0)
		l.light_color = Color(1.0, 0.9, 0.75)      # incandescent bulbs
		# Out to the corners and not much further (no shadows: a longer reach lights the
		# rooms next door through the walls, and shooting this one out wouldn't darken it).
		l.light_energy = light * 1.25
		l.omni_range = Vector2(x1 - x0, z1 - z0).length() / 2.0 + 0.4
		l.omni_attenuation = 1.0
		add_child(l)
		# The fixture: a frosted dome you can shoot out.
		if _dome == null:      # one mesh for every dome, so they can share a MultiMesh
			_dome = SphereMesh.new()
			_dome.radius = 0.16
			_dome.height = 0.12
			_dome.radial_segments = 16
			_dome.rings = 6
		var sm := _dome
		var lit := mat("fixture", func():
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(1, 0.97, 0.9)
			m.emission_enabled = true
			m.emission = Color(1, 0.92, 0.8)
			m.emission_energy_multiplier = 0.8
			return m)
		LightFixture.make(self, sm, lit, Vector3(0.32, 0.1, 0.32), Vector3(l.position.x, floor_y + CEILING - 0.03, l.position.z), [l])


## Simple gable roof over a rectangle, ridge along X.
func gable_roof(x0: float, z0: float, x1: float, z1: float, base_y: float, pitch_deg: float, m: Material, overhang := 0.45) -> void:
	var depth := (z1 - z0) / 2.0 + overhang
	var rise := tan(deg_to_rad(pitch_deg)) * ((z1 - z0) / 2.0)
	var slope_len := depth / cos(deg_to_rad(pitch_deg))
	var mid_z := (z0 + z1) / 2.0
	for side in [-1.0, 1.0]:
		var body := box(Vector3(x1 - x0 + overhang * 2.0, 0.12, slope_len), Vector3((x0 + x1) / 2.0, base_y + rise / 2.0, mid_z + side * depth / 2.0), m, "exterior_sheathing")
		body.rotation_degrees.x = side * pitch_deg
	# Gable ends: one solid triangle of siding under each end of the roof, its sloped
	# edges just under the roof boards (stacked boxes used to poke their corners through).
	var siding: Material = _mats["siding"] if _mats.has("siding") else flat("siding_flat", Color(0.85, 0.83, 0.75))
	var p := deg_to_rad(pitch_deg)
	var lift := tan(p) * overhang / 2.0 - 0.06 / cos(p) - 0.01    # roof underside above base_y at the wall line
	var half := (z1 - z0) / 2.0
	var poly := PackedVector2Array([Vector2(-half, -0.07), Vector2(half, -0.07), Vector2(half, lift), Vector2(0.0, rise + lift), Vector2(-half, lift)])
	for x in [x0, x1]:
		_gable_end(poly, Vector3(x, floor_y + base_y, mid_z), 0.15, siding)


## A pentagon (z, y offsets) extruded `t` along x, with a matching collider.
func _gable_end(poly: PackedVector2Array, at: Vector3, t: float, m: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := PackedVector3Array()
	for v in poly:
		pts.append(Vector3(-t / 2.0, v.y, v.x))
		pts.append(Vector3(t / 2.0, v.y, v.x))
	var n := poly.size()
	for side in [-1.0, 1.0]:
		var xx: float = side * t / 2.0
		for i in range(1, n - 1):
			var tri := [poly[0], poly[i], poly[i + 1]] if side > 0 else [poly[0], poly[i + 1], poly[i]]
			for v: Vector2 in tri:
				st.set_normal(Vector3(side, 0, 0))
				st.add_vertex(Vector3(xx, v.y, v.x))
	for i in n:
		var a := poly[i]
		var b := poly[(i + 1) % n]
		var e := b - a
		var nn := Vector3(0, -e.x, e.y).normalized()
		for v in [Vector3(-t / 2.0, a.y, a.x), Vector3(t / 2.0, b.y, b.x), Vector3(t / 2.0, a.y, a.x), Vector3(-t / 2.0, a.y, a.x), Vector3(-t / 2.0, b.y, b.x), Vector3(t / 2.0, b.y, b.x)]:
			st.set_normal(nn)
			st.add_vertex(v)
	var body := StaticBody3D.new()
	body.set_meta("material", "exterior_sheathing")
	body.position = at
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	body.add_child(mi)
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


func label3d(text: String, pos: Vector3, size := 48) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 10
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = pos
	add_child(l)


## Merge every static mesh (not doors, glass that can break, or anything that moves) into one mesh per
## material per `cell` metres of floor plan. Hundreds of boxes become a few dozen draw calls, while each
## chunk stays small enough to only be lit by the nearby room lights (mobile: 8 lights per mesh).
## Merge cell (m) for batch_meshes: bigger cells, fewer draw calls. Levels whose lights are
## small and close together keep it modest, as a chunk takes at most 8 omni lights on mobile.
const DETAIL_SIZE := 1.2          ## Pieces shorter than this (longest side, m) batch as details.
var batch_cell := 5.0
var _dome: SphereMesh


## No specular on the world's surfaces. Godot shades a highlight with the half-vector
## normalize(V + L); where a light sits behind a wall or floor exactly in line with your
## eye, V + L is zero, and the Thor's GPU turns that into NaN, drawn as a black square
## (the "black squares through walls and floors, where the lights are"). Lambert diffuse
## is forced in the project settings (Burley uses the half-vector too); this drops the
## specular from every standard material in the level except people's and loose items',
## so nothing left computes it. Run at the end of batch_meshes().
static func matte(root: Node) -> void:
	var done := {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.is_in_group("npc") or n.is_in_group("player") or n.is_in_group("world_item"):
			continue
		stack.append_array(n.get_children())
		var mats: Array = []
		if n is GeometryInstance3D:
			mats.append((n as GeometryInstance3D).material_override)
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			var mi := n as MeshInstance3D
			for i in mi.mesh.get_surface_count():
				mats.append(mi.get_surface_override_material(i))
				mats.append(mi.mesh.surface_get_material(i))
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh and (n as MultiMeshInstance3D).multimesh.mesh:
			var mm := (n as MultiMeshInstance3D).multimesh.mesh
			for i in mm.get_surface_count():
				mats.append(mm.surface_get_material(i))
		for m in mats:
			if m is BaseMaterial3D and not done.has(m):
				done[m] = true
				(m as BaseMaterial3D).specular_mode = BaseMaterial3D.SPECULAR_DISABLED
				(m as BaseMaterial3D).diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT


func batch_meshes(cell := -1.0) -> int:
	if cell <= 0.0:
		cell = batch_cell
	var groups := {}   # key -> [material, SurfaceTool, indoors, detail]
	var merged := 0
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if not _batchable(mi):
			continue
		var m := mi.material_override
		var p := mi.global_position
		# Indoors the sun doesn't reach (the sun skips INDOOR_LAYER), so nothing needs a
		# roof to shade it; indoor and outdoor pieces batch apart.
		var box := mi.global_transform * mi.get_aabb()
		var indoor := is_indoor_box(box)
		# Big pieces (a room's ceiling, floor, long walls) keep 5 m cells: merged with the
		# next room's they'd reach more than 8 lights and some would drop out (mobile).
		var c := cell if box.get_longest_axis_size() < 3.0 else minf(cell, 5.0)
		# Small things (furniture parts, shelf stock, fittings) batch apart so they can
		# stop drawing far away (Settings.detail_range); walls, floors and ceilings don't.
		# 0: structure; 1: small (< DETAIL_SIZE); 2: medium (shelving, counters, racks: < 3 m),
		# which draws a bit further.
		var size := box.get_longest_axis_size()
		var detail := 0 if not indoor else (1 if size < DETAIL_SIZE else (2 if size < 3.0 else 0))
		# Storeys batch apart, so a chunk is only lit by the lights of its own floor (mobile: 8 per mesh).
		var key := "%d|%d|%d|%d|%d|%d|%d" % [m.get_instance_id(), floori(p.x / c), floori(p.z / c), floori((p.y + 0.2) / batch_band), int(indoor), int(c), int(detail)]
		if not groups.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[key] = [m, st, indoor, detail]
		var xf := global_transform.affine_inverse() * mi.global_transform
		for s in mi.mesh.get_surface_count():
			(groups[key][1] as SurfaceTool).append_from(mi.mesh, s, xf)
		mi.queue_free()
		merged += 1
	for key: String in groups:
		var g: Array = groups[key]
		var out := MeshInstance3D.new()
		out.mesh = (g[1] as SurfaceTool).commit()
		out.material_override = g[0]
		out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # only people cast shadows
		if g[2]:
			out.layers = INDOOR_LAYER
		out.add_to_group("batched")
		if g[3] > 0:
			if g[3] == 2:
				out.set_meta("detail_k", 1.6)
			out.add_to_group(Settings.DETAIL_GROUP)
			Settings.detail_range(out)
		add_child(out)
	Vehicles.draw(self)
	matte(self)
	if is_inside_tree():     # and again once the level has finished building (furniture, the truck...)
		get_tree().process_frame.connect(func(): matte(self), CONNECT_ONE_SHOT)
	return merged


## Light fixtures can't be merged into static chunks (each can be shot out), but drawing
## them one by one costs a draw call each (~290 in a big school). Group lamps that share
## a mesh and material into one MultiMesh per cell and storey; a fixture that's shot out
## drops out of its MultiMesh and shows its own (dark) lamp.
func batch_fixtures(cell := 12.0) -> int:
	var groups := {}
	for f: LightFixture in find_children("*", "LightFixture", true, false):
		if f.dead or f.lamp == null or f.lamp.mesh == null or not f.lamp.visible:
			continue
		var p := f.lamp.global_position
		var key := "%d|%d|%d|%d|%d" % [f.lamp.mesh.get_instance_id(), f.lamp.material_override.get_instance_id() if f.lamp.material_override else 0, floori(p.x / cell), floori(p.z / cell), floori((p.y + 0.2) / batch_band)]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(f)
	var n := 0
	for key: String in groups:
		var list: Array = groups[key]
		if list.size() < 2:
			continue
		var first: LightFixture = list[0]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = first.lamp.mesh
		mm.instance_count = list.size()
		var inv := global_transform.affine_inverse()
		for i in list.size():
			var f: LightFixture = list[i]
			mm.set_instance_transform(i, inv * f.lamp.global_transform)
			f.mm = mm
			f.mm_index = i
			f.lamp.visible = false
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = first.lamp.material_override
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.name = "Fixtures"
		add_child(mmi)
		n += list.size()
	lod_lights()
	return n


## Level lights fade out with distance (Settings.fade_light); signs and labels stop
## drawing far away. Runs once the level's built (after batch_fixtures); the player's
## own lights (weapon light, muzzle flash) aren't part of the level and stay as they are.
func lod_lights() -> void:
	for l: Light3D in find_children("*", "Light3D", true, false):
		if l is DirectionalLight3D and l.shadow_enabled and not l.is_in_group(Settings.SUN_GROUP):
			l.set_meta("shadow_max", l.directional_shadow_max_distance)
			l.add_to_group(Settings.SUN_GROUP)
			Settings.sun_shadows(l)
			l.light_cull_mask = SUN_MASK
			l.shadow_caster_mask = SUN_MASK
			continue
		if l is DirectionalLight3D or l.is_in_group(Settings.LOD_GROUP) or _is_actor(l):
			continue
		l.add_to_group(Settings.LOD_GROUP)
		Settings.fade_light(l)
		# Dimmer highlights off polished floors (the default 0.5 made bright ovals under every light).
		l.light_specular = minf(l.light_specular, 0.15)
	for t: Label3D in find_children("*", "Label3D", true, false):
		if not t.is_in_group(Settings.DETAIL_GROUP) and not _is_actor(t):
			t.set_meta("detail_k", 1.5)
			t.add_to_group(Settings.DETAIL_GROUP)
			Settings.detail_range(t)
	_sun_pass()


func _is_actor(n: Node) -> bool:
	var p := n.get_parent()
	while p and p != self:
		if p is CharacterBody3D:
			return true
		p = p.get_parent()
	return false


## ------------------------------------------------------------------ sun
## Only people cast shadows. Indoors (inside a level's indoor zones, under its roofs) the sun
## doesn't light anything at all: indoor geometry sits on INDOOR_LAYER, which the sun skips,
## so rooms don't need roofs and walls in the shadow pass to stay dark. People, dropped
## items and the player's own body and gun swap in and out as they go in and out.
const INDOOR_LAYER := 1 << 10
const SUN_MASK := 0xFFFFF & ~INDOOR_LAYER & ~(1 << 11)   ## nor CharacterModel.CHAR_LAYER: people are lit through layer 1 when outdoors
const PLAYER_LAYERS := 2 | 4      ## Player.PLAYER_MODEL_LAYER, Viewmodel.LAYER
const SUN_TRACK := "world_item"   ## Group: dropped things to keep in or out of the sun.

var _in_rects: Array = []
var _in_rects_done := false
var _sun_tick := 0


## Indoor zones: [Rect2 on the floor plan, bottom y, top y]. Something whose centre is
## inside one (between bottom and top) is indoors. Levels with buildings say where.
func _indoor_rects() -> Array:
	return []


func indoor_zones() -> Array:
	if not _in_rects_done:
		_in_rects = _indoor_rects()
		_in_rects_done = true
	return _in_rects


func is_indoor_point(p: Vector3) -> bool:
	var c := Vector2(p.x, p.z)
	for e: Array in indoor_zones():
		if p.y >= float(e[1]) and p.y < float(e[2]) and (e[0] as Rect2).grow(-0.01).has_point(c):
			return true
	return false


## Its centre, and its corners on the floor plan (pulled in a little), are all indoors: a
## ground plane or a road that merely passes under a building isn't.
func is_indoor_box(box: AABB) -> bool:
	var c := box.get_center()
	if not is_indoor_point(c):
		return false
	var hx := maxf(box.size.x / 2.0 - 0.3, 0.0)
	var hz := maxf(box.size.z / 2.0 - 0.3, 0.0)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			if not is_indoor_point(Vector3(c.x + sx * hx, c.y, c.z + sz * hz)):
				return false
	return true


## Everything the level built that isn't merged: no shadow, indoors off the sun's layer.
func _sun_pass() -> void:
	for g: Node in find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if gi.is_in_group("batched") or _is_actor(gi):
			continue
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if gi.layers & 1 and is_indoor_box(gi.get_aabb() if not gi.is_inside_tree() else gi.global_transform * gi.get_aabb()):
			gi.layers = (gi.layers & ~1) | INDOOR_LAYER
	if not has_node("SunTrack"):
		var t := Timer.new()
		t.name = "SunTrack"
		t.wait_time = 0.25
		t.autostart = true
		t.timeout.connect(_track_sun)
		add_child(t)


## Four times a second: people (and dropped things) indoors drop off the sun's layer, so
## they're lit by the room and their shadows don't land outside through the walls.
func _track_sun() -> void:
	_sun_tick += 1
	var tree := get_tree()
	var full := _sun_tick % 6 == 0     # now and then redo everyone (new gear, a drawn gun)
	for grp: String in ["enemy", "npc", SUN_TRACK]:
		for node: Node in tree.get_nodes_in_group(grp):
			var n3 := node as Node3D
			if n3 == null or not n3.is_inside_tree():
				continue
			var inside := is_indoor_point(n3.global_position + Vector3(0, 0.9, 0))
			if full or n3.get_meta("sun_in", -1) != int(inside):
				n3.set_meta("sun_in", int(inside))
				set_sunlit(n3, not inside, grp != SUN_TRACK)
	var pl := tree.get_first_node_in_group("player") as Node3D
	var mask := SUN_MASK
	if pl and is_indoor_point(pl.global_position + Vector3(0, 0.9, 0)):
		mask &= ~PLAYER_LAYERS
	for l in tree.get_nodes_in_group(Settings.SUN_GROUP):
		if is_ancestor_of(l):
			(l as Light3D).light_cull_mask = mask
			(l as Light3D).shadow_caster_mask = mask


## Put a thing's meshes on the sun's layer (outdoors) or off it (indoors). Only people cast.
static func set_sunlit(n: Node, lit: bool, casts := true) -> void:
	var list: Array = n.find_children("*", "VisualInstance3D", true, false)
	if n is VisualInstance3D:
		list.append(n)
	for v: VisualInstance3D in list:
		if lit and v.layers & INDOOR_LAYER:
			v.layers = (v.layers & ~INDOOR_LAYER) | 1
		elif not lit and v.layers & 1:
			v.layers = (v.layers & ~1) | INDOOR_LAYER
		if not casts and v is GeometryInstance3D:
			(v as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _batchable(mi: MeshInstance3D) -> bool:
	if mi.material_override == null or mi.mesh == null or not (mi.mesh is PrimitiveMesh):
		return false
	var n: Node = mi.get_parent()
	while n and n != self:
		if n is Door or n is GlassPane or n is LightFixture or n is AnimatableBody3D or n is RigidBody3D or n.has_meta("stay_broken") or n is CharacterBody3D:
			return false
		n = n.get_parent()
	return true
