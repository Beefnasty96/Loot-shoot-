extends SceneTree
## The generated houses' modelled furniture: every kind of piece gets a model, nothing of
## the plain one is left showing, and a seed's rooms are laid out just as they'd be without it.
## Run: godot --headless --fixed-fps 60 -s tools/tests/house_furniture_test.gd

const SCENE := "res://scenes/suburban_house.tscn"
## With the look switched off.
const PLAIN := "extends \"res://scripts/levels/gen/suburban_house.gd\"\nfunc _dress(_r, _n, _fn, _a): pass\n"
const MAX_TRIS := 800000          ## All three houses' furniture together.

var fails := 0
var f := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _build(seed_v: int, plain: bool) -> Node3D:
	var lv: Node3D = load(SCENE).instantiate()
	if plain:
		var gd := GDScript.new()
		gd.source_code = PLAIN
		gd.reload()
		lv.set_script(gd)
	lv.layout_seed = seed_v
	lv.want_plan = "block"          # (the other plans: layouts_test)
	lv.spawn_enemies = false
	root.add_child(lv)
	return lv


func _layout(lv: Node) -> Array:
	var out: Array = []
	for r: Dictionary in lv._all_rooms():
		for it: Rect2 in r.items:
			out.append("%s %d %s" % [r.name, r.floor, it])
	for e: Dictionary in lv.furniture_log:
		out.append("%s in %s" % [e.fn, e.room.name])
	return out


func _process(_d: float) -> bool:
	f += 1
	if f < 2:
		return false
	var names: Dictionary = load("res://scripts/levels/gen/house_pieces.gd").PIECES
	var kit: GDScript = load("res://scripts/levels/gen/house_kit.gd")
	kit.load_house()
	var missing: Array = names.keys().filter(func(n: String) -> bool: return kit.piece(n) == null)
	check(missing.is_empty() and names.size() > 100, "%d models in the set, all of them load %s" % [names.size(), missing])
	var look: GDScript = load("res://scripts/levels/gen/house_furniture.gd")
	var has: Array = look.get_script_method_list().map(func(m: Dictionary) -> String: return m.name)
	var kinds := {}
	for s in [1, 2, 4, 6, 9, 14, 23, 31]:
		var plain := _build(s, true)
		var before := _layout(plain)
		plain.free()
		var t := Time.get_ticks_msec()
		var lv := _build(s, false)
		var ms := Time.get_ticks_msec() - t
		check(before == _layout(lv), "house %d: %d pieces, laid out as before" % [s, lv.furniture_log.size()])
		for e: Dictionary in lv.furniture_log:
			kinds[e.fn] = true
		var tris := 0
		var meshes := 0
		for mi: MeshInstance3D in get_nodes_in_group("furniture"):
			meshes += 1
			for i in mi.mesh.get_surface_count():
				tris += mi.mesh.surface_get_array_index_len(i) / 3
		check(meshes > 50 and tris < MAX_TRIS, "house %d: %d meshes, %d triangles of furniture, built in %d ms" % [s, meshes, tris, ms])
		lv.free()
	# Cars are Vehicles; the extras (HouseExtras: home gym, game room...) are built detailed in the catalogue itself.
	var extras := (load("res://scripts/levels/gen/house_extras.gd") as Script).get_script_method_list().map(func(m): return m.name)
	var bare: Array = kinds.keys().filter(func(k: String) -> bool: return k != "car" and not k in extras and not ("_" + k) in has)
	check(bare.is_empty(), "every kind of piece seen (%d) has a look %s" % [kinds.size(), bare])
	print("%d failure(s)" % fails)
	quit(1 if fails else 0)
	return true
