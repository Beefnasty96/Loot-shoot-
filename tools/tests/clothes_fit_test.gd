extends SceneTree
## Clothes fit like clothes (tools/blender/drape.py): they hang off the body instead of
## hugging it, and the layers stay in order round the waist: a tucked shirt-tail under the
## pants, the pants under a belt, a belt under a jacket, a battle belt over the jacket.
## Measured on the models' rest-pose vertices: the farthest any piece reaches from the
## body's axis in each 30-degree wedge of a thin slice.
## Run: godot --headless --fixed-fps 60 -s tools/tests/clothes_fit_test.gd

var fails := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _verts(id: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	var sc: Node = (load(GearDB.get_item(id).scene_path) as PackedScene).instantiate()
	for mi: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			out.append_array(mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
	sc.free()
	return out


## Triangles of a piece (rest pose, Godot metres), cached.
var _tri_cache := {}


func _tris(id: String) -> PackedVector3Array:
	if _tri_cache.has(id):
		return _tri_cache[id]
	var out := PackedVector3Array()
	var sc: Node = (load(GearDB.get_item(id).scene_path) as PackedScene).instantiate()
	for mi: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(i)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			if ix.is_empty():
				out.append_array(vs)
			else:
				for k in ix:
					out.append(vs[k])
	sc.free()
	_tri_cache[id] = out
	return out


## How far the piece reaches from the axis (x 0, z cz) at height y, along each of 36
## directions: the outermost crossing of the ray with the piece's outline in that
## slice (exact, faces and all). -1 where the ray misses (an open side, or arms).
func _reach(id: String, y: float, cz: float) -> Array[float]:
	var segs: Array[PackedVector2Array] = []
	var t := _tris(id)
	for i in range(0, t.size(), 3):
		var pts := PackedVector2Array()
		for e in [[0, 1], [1, 2], [2, 0]]:
			var a: Vector3 = t[i + e[0]]
			var b: Vector3 = t[i + e[1]]
			if (a.y - y) * (b.y - y) < 0.0:
				var u := (y - a.y) / (b.y - a.y)
				var p := a.lerp(b, u)
				pts.append(Vector2(p.x, p.z - cz))
		if pts.size() == 2:
			segs.append(pts)
	var r: Array[float] = []
	for k in 36:
		var d := Vector2.from_angle(TAU * k / 36.0)
		var best := -1.0
		for sg in segs:
			var e := sg[1] - sg[0]
			var den := d.cross(e)
			if absf(den) < 1e-9:
				continue
			var tt := sg[0].cross(e) / den
			var ss := sg[0].cross(d) / den
			if ss >= 0.0 and ss <= 1.0 and tt > 0.0 and tt < 0.35:
				best = maxf(best, tt)
		r.append(best)
	return r


## At each height, along every ray both pieces reach: inner stays `gap` inside outer.
func _inside(inner: String, outer: String, heights: Array, cz: float, gap := 0.001) -> bool:
	var ok := true
	var n := 0
	for y: float in heights:
		var a := _reach(inner, y, cz)
		var b := _reach(outer, y, cz)
		for k in 36:
			if a[k] < 0.0 or b[k] < 0.0:
				continue
			n += 1
			if a[k] > b[k] - gap:
				ok = false
				print("    y %.3f ray %d: %s %.3f vs %s %.3f" % [y, k, inner, a[k], outer, b[k]])
	return ok and n >= 30


## Front-to-back depth of the left leg (x > 0) in a slice.
func _width(id: String, y0: float, y1: float) -> float:
	var lo := INF
	var hi := -INF
	for v in _verts(id):
		if v.y > y0 and v.y < y1 and v.x > 0.02:
			lo = minf(lo, v.z)
			hi = maxf(hi, v.z)
	return hi - lo


func _initialize() -> void:
	# The waist's centre depth: the middle of the jeans' waistband.
	var zs := PackedFloat32Array()
	for v in _verts("jeans"):
		if v.y > 0.99 and v.y < 1.02:
			zs.append(v.z)
	var cz := 0.0
	for z in zs:
		cz += z
	cz /= maxf(1.0, zs.size())

	for shirt: String in ["tshirt", "buttonup", "flannel", "sweater", "dress_shirt", "polo"]:
		for pants: String in ["jeans", "chinos", "dress_pants", "sweatpants", "combat_pants"]:
			check(_inside(shirt, pants, [0.955, 0.97, 0.985, 1.0], cz), "a tucked %s stays inside the %s" % [shirt, pants])
	for pants: String in ["jeans", "chinos", "sweatpants", "combat_pants"]:
		check(_inside(pants, "belt", [0.985, 1.0, 1.015], cz), "the belt goes round the %s" % pants)
	for coat: String in ["hoodie", "jacket", "windbreaker", "work_jacket", "softshell", "puffer", "parka", "blazer", "leather_jacket"]:
		check(_inside("belt", coat, [0.985, 1.0, 1.015], cz), "a %s hangs over the belt" % coat)
		check(_inside(coat, "battle_belt", [0.96, 0.98, 1.0, 1.02, 1.04], cz), "a battle belt cinches over the %s" % coat)

	# Hanging, not hugging: below the chest a jacket's slice is no smaller than a slice
	# higher up (cloth falls from the widest point above) where the body tapers in.
	var chest := _reach("jacket", 1.29, cz)
	var waist := _reach("jacket", 1.1, cz)
	var hangs := true
	for k in 36:
		if chest[k] > 0.0 and waist[k] > 0.0 and waist[k] < chest[k] - 0.03:
			hangs = false
	check(hangs, "a jacket hangs straight down from the chest")
	# Pant legs are tubes: round the shin the leg is nearly as wide as round the knee.
	var knee := _width("jeans", 0.44, 0.52)
	var shin := _width("jeans", 0.22, 0.32)
	check(shin > knee * 0.8, "jeans fall straight from the knee (shin %.3f, knee %.3f wide)" % [shin, knee])
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)
