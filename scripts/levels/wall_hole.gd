class_name WallHole
extends RefCounted
## Mouse Hole: a C4 charge on an inside wall blows a hole you can walk through. find()
## looks at the wall in front of the player and says whether one could go here (thin
## enough, a floor and room to stand on the other side, no lockers or shelves in the way);
## blow() cuts it: the wall's colliders are split round the opening, the merged level
## meshes are clipped to it, the broken edge gets a ragged lining, rubble lies about, and
## the AI gets a way through.

const W := 1.0
const H := 2.0
const MAX_WALL := 0.27            ## Inside partitions only: block or stud, not the outside wall.
const REACH := 1.5
const KINDS := ["drywall", "drywall_partition", "plywood", "cmu", "concrete"]


## {point (on your face of the wall, chest high), normal (toward you), centre (of the hole,
## on the wall's middle, at floor level), along (unit, along the wall), thick, floor} or {}.
static func find(p: Player) -> Dictionary:
	var space := p.get_world_3d().direct_space_state
	var eye := p.fp_camera.global_position
	var fwd := -p.fp_camera.global_transform.basis.z
	var skip := p.hitbox_rids()
	skip.append(p.get_rid())
	var q := PhysicsRayQueryParameters3D.create(eye, eye + fwd * 2.2, 1 | Door.LAYER, skip)
	var hit := space.intersect_ray(q)
	if hit.is_empty() or not hit.collider is StaticBody3D or absf((hit.normal as Vector3).y) > 0.1 or not _wall(hit.collider):
		return {}
	var n := Vector3(hit.normal.x, 0.0, hit.normal.z).normalized()
	if minf(absf(n.x), absf(n.z)) > 0.02:
		return {}                        # only walls square to the building
	var floor_y := p.global_position.y
	var at := Vector3(hit.position.x, floor_y, hit.position.z)
	if Vector2(at.x - p.global_position.x, at.z - p.global_position.z).length() > REACH:
		return {}
	# How thick, every layer of it: from the far side back.
	var thick := -1.0
	for d: float in [0.12, 0.16, 0.2, 0.24, MAX_WALL, MAX_WALL + 0.04]:
		var o := at - n * d + Vector3.UP * 1.1
		if _free(space, o, 0.02):
			thick = d
			break
	if thick < 0.0 or thick > MAX_WALL + 0.05:
		return {}
	var back := space.intersect_ray(PhysicsRayQueryParameters3D.create(at - n * thick + Vector3.UP * 1.1, at + n * 0.1 + Vector3.UP * 1.1, 1))
	if not back.is_empty():
		thick = absf((at - (back.position as Vector3)).dot(n))
	# A floor to step onto, and room to stand, on the other side.
	var there := at - n * (thick + 0.45)
	var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(there + Vector3.UP * 0.6, there + Vector3.DOWN * 0.3, 1))
	if down.is_empty() or absf((down.position as Vector3).y - floor_y) > 0.05:
		return {}
	var body := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 1.5, 0.5)
	body.shape = box
	body.collision_mask = 1 | Door.LAYER
	body.transform = Transform3D(Basis(), there + Vector3.UP * 0.95)
	if not space.intersect_shape(body, 1).is_empty():
		return {}
	var along := n.cross(Vector3.UP).normalized()
	# The wall has to run the width of the hole on both sides of it (no doorway or corner).
	for s: float in [-1.0, 1.0]:
		for h: float in [0.4, 1.5]:
			var o := at + along * s * (W / 2.0 + 0.06) + Vector3.UP * h
			var side := space.intersect_ray(PhysicsRayQueryParameters3D.create(o + n * 0.12, o - n * 0.05, 1))
			if side.is_empty() or not _wall(side.collider):
				return {}
	var w := {point = at + Vector3.UP * 1.1, normal = n, centre = at - n * thick / 2.0, along = along, thick = thick, floor = floor_y}
	# Nothing but wall in the way: not an outside wall's sheathing, a window, a cupboard on it.
	var hole := hole_box(w)
	var all := PhysicsShapeQueryParameters3D.new()
	var whole := BoxShape3D.new()
	whole.size = hole.size * 0.96
	all.shape = whole
	all.collision_mask = 1 | Door.LAYER
	all.transform = Transform3D(Basis(), hole.get_center())
	for h in space.intersect_shape(all, 32):
		if not _wall(h.collider):
			return {}
	return w


static func _wall(c: Object) -> bool:
	return c is StaticBody3D and String(c.get_meta("material", "")) in KINDS and _box_of(c) != null


static func _box_of(c: Object) -> CollisionShape3D:
	for k in (c as Node).get_children():
		if k is CollisionShape3D and (k as CollisionShape3D).shape is BoxShape3D:
			return k
	return null


static func _free(space: PhysicsDirectSpaceState3D, at: Vector3, r: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = r
	q.shape = s
	q.collision_mask = 1
	q.transform = Transform3D(Basis(), at)
	return space.intersect_shape(q, 1).is_empty()


## The opening, as a box in the world.
static func hole_box(w: Dictionary) -> AABB:
	var a: Vector3 = w.along
	var n: Vector3 = w.normal
	var half := (a.abs() * W + n.abs() * (float(w.thick) + 0.1)) / 2.0
	var c: Vector3 = w.centre
	return AABB(Vector3(c.x - half.x, float(w.floor) + 0.012, c.z - half.z), Vector3(half.x * 2.0, H, half.z * 2.0))


## Cut it.
static func blow(w: Dictionary, level: Node) -> void:
	var hole := hole_box(w)
	var look: Material = null
	# Colliders.
	var space := (level as Node3D).get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var s := BoxShape3D.new()
	s.size = hole.size * 0.96
	q.shape = s
	q.collision_mask = 1
	q.transform = Transform3D(Basis(), hole.get_center())
	for hit in space.intersect_shape(q, 32):
		if _wall(hit.collider):
			_split(hit.collider, hole)
	# What you see: every mesh the hole goes through.
	for mi: MeshInstance3D in level.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.skin != null:
			continue
		if not (mi.global_transform * mi.get_aabb()).intersects(hole) or not (mi.is_in_group("batched") or mi.get_parent() is StaticBody3D):
			continue
		_clip(mi, hole)
	_lining(w, level, hole)
	# A way through for the AI.
	var link := NavigationLink3D.new()
	link.bidirectional = true
	link.start_position = w.centre + w.normal * 0.55 + Vector3.UP * 0.05
	link.end_position = w.centre - w.normal * 0.55 + Vector3.UP * 0.05
	level.add_child(link)


## Replace a wall piece with what's left of it round the hole.
static func _split(b: StaticBody3D, hole: AABB) -> void:
	var cs := _box_of(b)
	var size: Vector3 = (cs.shape as BoxShape3D).size
	var box := b.global_transform * cs.transform * AABB(-size / 2.0, size)
	if not box.intersects(hole):
		return
	var mat := String(b.get_meta("material"))
	var parent := b.get_parent()
	for piece: AABB in _minus(box, hole):
		if piece.size[piece.size.min_axis_index()] < 0.005:
			continue
		var nb := StaticBody3D.new()
		nb.set_meta("material", mat)
		var c := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = piece.size
		c.shape = sh
		nb.add_child(c)
		parent.add_child(nb)
		nb.global_position = piece.get_center()
	b.queue_free()
	b.collision_layer = 0


## A box less a box: up to six boxes.
static func _minus(a: AABB, h: AABB) -> Array[AABB]:
	var out: Array[AABB] = []
	var lo := a.position
	var hi := a.end
	for ax in 3:
		if h.position[ax] > lo[ax]:
			var e := hi
			e[ax] = h.position[ax]
			out.append(AABB(lo, e - lo))
			lo[ax] = h.position[ax]
		if h.end[ax] < hi[ax]:
			var s := lo
			s[ax] = h.end[ax]
			out.append(AABB(s, hi - s))
			hi[ax] = h.end[ax]
	return out


## Cut the part of a mesh that's inside the box out of it. (Everything that isn't near the
## box is kept as it is: these can be whole rooms merged into one mesh.)
static func _clip(mi: MeshInstance3D, hole: AABB) -> void:
	var local := mi.global_transform.affine_inverse() * hole
	var lo := local.position - Vector3.ONE * 0.0005
	var hi := local.end + Vector3.ONE * 0.0005
	var out := ArrayMesh.new()
	var changed := false
	for si in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(si)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var has_n: bool = arr[Mesh.ARRAY_NORMAL] != null
		var has_t: bool = arr[Mesh.ARRAY_TANGENT] != null
		var has_uv: bool = arr[Mesh.ARRAY_TEX_UV] != null
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if has_n else PackedVector3Array()
		var ts: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT] if has_t else PackedFloat32Array()
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if has_uv else PackedVector2Array()
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx.resize(vs.size())
			for i in vs.size():
				idx[i] = i
		var keep := PackedInt32Array()
		var cut: Array = []                 # first index of each triangle near the box
		var run := 0
		for t in range(0, idx.size(), 3):
			var a := vs[idx[t]]
			var b := vs[idx[t + 1]]
			var c := vs[idx[t + 2]]
			if (a.x < lo.x and b.x < lo.x and c.x < lo.x) or (a.x > hi.x and b.x > hi.x and c.x > hi.x) \
					or (a.z < lo.z and b.z < lo.z and c.z < lo.z) or (a.z > hi.z and b.z > hi.z and c.z > hi.z) \
					or (a.y < lo.y and b.y < lo.y and c.y < lo.y) or (a.y > hi.y and b.y > hi.y and c.y > hi.y):
				continue
			keep.append_array(idx.slice(run, t))
			run = t + 3
			cut.append(t)
		keep.append_array(idx.slice(run))
		if not cut.is_empty():
			changed = true
			for t: int in cut:
				var poly: Array = []
				for k in 3:
					var i := idx[t + k]
					poly.append([vs[i], ns[i] if has_n else Vector3.UP, uvs[i] if has_uv else Vector2.ZERO])
				var tan := ts.slice(idx[t] * 4, idx[t] * 4 + 4) if has_t else PackedFloat32Array()
				for p: Array in _outside(poly, local):
					var first := vs.size()
					for v: Array in p:
						vs.append(v[0])
						if has_n:
							ns.append(v[1])
						if has_t:
							ts.append_array(tan)
						if has_uv:
							uvs.append(v[2])
					for k in range(1, p.size() - 1):
						keep.append_array([first, first + k, first + k + 1])
		if keep.is_empty():
			continue
		var made := []
		made.resize(Mesh.ARRAY_MAX)
		made[Mesh.ARRAY_VERTEX] = vs
		if has_n:
			made[Mesh.ARRAY_NORMAL] = ns
		if has_t:
			made[Mesh.ARRAY_TANGENT] = ts
		if has_uv:
			made[Mesh.ARRAY_TEX_UV] = uvs
		made[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made)
		out.surface_set_material(out.get_surface_count() - 1, mi.mesh.surface_get_material(si))
	if changed:
		mi.mesh = out


## The parts of a polygon outside the box (cut by each face in turn; what's left at the end
## was inside).
static func _outside(poly: Array, box: AABB) -> Array:
	var keep: Array = []
	var rest := poly
	for ax in 3:
		for side in 2:
			if rest.size() < 3:
				return keep
			var lim: float = box.position[ax] if side == 0 else box.end[ax]
			var out: Array = []
			var inn: Array = []
			for i in rest.size():
				var a: Array = rest[i]
				var b: Array = rest[(i + 1) % rest.size()]
				var da: float = (lim - a[0][ax]) if side == 0 else (a[0][ax] - lim)     # > 0: outside this face
				var db: float = (lim - b[0][ax]) if side == 0 else (b[0][ax] - lim)
				if da >= 0.0:
					out.append(a)
				if da <= 0.0:
					inn.append(a)
				if da * db < 0.0:
					var k := da / (da - db)
					var m := [(a[0] as Vector3).lerp(b[0], k), (a[1] as Vector3).lerp(b[1], k), (a[2] as Vector2).lerp(b[2], k)]
					out.append(m)
					inn.append(m)
			if out.size() >= 3:
				keep.append(out)
			rest = inn
	return keep


## Broken block or studs round the edge, and bits on the floor both sides.
static func _lining(w: Dictionary, level: Node, hole: AABB) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(w.centre)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.5, 0.48, 0.45)
	m.roughness = 0.95
	var n: Vector3 = w.normal
	var a: Vector3 = w.along
	var t := float(w.thick)
	var c: Vector3 = w.centre
	var bits: Array = []               # [where, size]
	for s: float in [-1.0, 1.0]:
		var y := 0.05
		while y < H:
			var h := rng.randf_range(0.12, 0.24)
			var bite := rng.randf_range(0.02, 0.09)
			bits.append([c + a * s * (W / 2.0 - bite / 2.0 + 0.01) + Vector3.UP * (y + h / 2.0), a.abs() * bite + n.abs() * (t - 0.012) + Vector3.UP * h])
			y += h
	var x := -W / 2.0
	while x < W / 2.0:
		var l := rng.randf_range(0.12, 0.26)
		var bite := rng.randf_range(0.02, 0.1)
		bits.append([c + a * minf(x + l / 2.0, W / 2.0 - 0.03) + Vector3.UP * (H - bite / 2.0 + 0.02), a.abs() * l + n.abs() * (t - 0.012) + Vector3.UP * bite])
		x += l
	for b: Array in bits:
		_bit(level, b[0], b[1], m)
	for i in 14:
		var side := 1.0 if i < 5 else -1.0      # most of it went the other way
		var size := Vector3(rng.randf_range(0.05, 0.2), rng.randf_range(0.04, 0.1), rng.randf_range(0.05, 0.16))
		var at := c + n * side * rng.randf_range(0.3, 1.5) + a * rng.randf_range(-0.8, 0.8) + Vector3.UP * size.y / 2.0
		_bit(level, at, size, m).rotation.y = rng.randf() * TAU


static func _bit(level: Node, at: Vector3, size: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level.add_child(mi)
	mi.global_position = at
	return mi
