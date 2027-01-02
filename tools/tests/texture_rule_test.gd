extends SceneTree
## The texture rule: every tiled texture on a building has 36 pixels per foot.
## - Files: every texture in assets/textures/ whose name carries its repeat (@2ft,
##   @32in) is that many feet x 36 px across (to the nearest 4 px).
## - In the game: every map is built and every world-tiled (triplanar) textured material
##   on it is measured: texture width x how often it repeats per foot. That covers the
##   files as each map uses them and the textures drawn in code (LevelKit.textured, the
##   range's checker, the cabin's surfaces).
## Run: godot --headless --fixed-fps 60 -s tools/tests/texture_rule_test.gd

const PX_PER_FT := 36.0
const TOLERANCE := 2.5          ## px per ft (sizes round to 4 px)
const SCENES := ["bank", "department_store", "hospital", "hotel", "mall", "school", "shoot_house", "shooting_range", "stash_house", "strip_mall", "suburban_house", "theater"]

var fails := 0
var si := -1
var rs
var wait := 0
var measured := 0
var off := {}


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_files()
	_next()


func _tile_ft(n: String) -> float:
	var re := RegEx.create_from_string("@(\\d+(?:\\.\\d+)?)(ft|in)\\.png$")
	var m := re.search(n)
	if m == null:
		return 0.0
	var v := m.get_string(1).to_float()
	return v if m.get_string(2) == "ft" else v / 12.0


func _files() -> void:
	var bad: Array = []
	var n := 0
	var todo: Array = ["res://assets/textures"]
	while not todo.is_empty():
		var d: String = todo.pop_back()
		for sub in DirAccess.get_directories_at(d):
			todo.append(d.path_join(sub))
		for f in DirAccess.get_files_at(d):
			var feet := _tile_ft(f)
			if feet <= 0.0:
				continue
			n += 1
			var img := Image.load_from_file(ProjectSettings.globalize_path(d.path_join(f)))
			var want := maxi(32, roundi(feet * PX_PER_FT / 4.0) * 4)
			# (Within 4 px: a size half way between two multiples of 4 may round either way.)
			if img == null or absi(img.get_width() - want) > 4 or img.get_height() != img.get_width():
				bad.append("%s is %d px, should be %d" % [f, img.get_width() if img else 0, want])
	check(n > 500 and bad.is_empty(), "%d texture files are 36 px per foot %s" % [n, str(bad.slice(0, 5)) if not bad.is_empty() else ""])


func _next() -> void:
	if rs:
		rs.free()
		rs = null
	si += 1
	if si >= SCENES.size():
		print("FAILS: %d" % fails)
		quit(1 if fails else 0)
		return
	rs = load("res://scenes/%s.tscn" % SCENES[si]).instantiate()
	rs.set("layout_seed", 1444)
	rs.set("spawn_enemies", false)
	root.add_child(rs)
	wait = 0
	measured = 0
	off = {}


func _process(_d: float) -> bool:
	if rs == null:
		return true
	wait += 1
	if wait == 40:
		_walk(rs)
		check(measured >= 4 and off.is_empty(), "%s: %d tiled textures at 36 px per foot %s" % [SCENES[si], measured, str(off.values().slice(0, 5)) if not off.is_empty() else ""])
		_next()
	return false


var _seen := {}


func _mat(m: Material) -> void:
	if not (m is BaseMaterial3D) or _seen.get(m, -1) == si:
		return
	_seen[m] = si
	var b := m as BaseMaterial3D
	var t := b.albedo_texture
	if t == null or not b.uv1_triplanar or b.uv1_scale.x <= 0.0:
		return
	measured += 1
	var per_ft: float = t.get_width() * b.uv1_scale.x * 0.3048
	if absf(per_ft - PX_PER_FT) > TOLERANCE:
		var nm := t.resource_path.get_file() if t.resource_path != "" else b.resource_name
		off[nm] = "%s: %d px every %.2f m = %.0f px per ft" % [nm, t.get_width(), 1.0 / b.uv1_scale.x, per_ft]


func _walk(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.material_override:
			_mat(mi.material_override)
		elif mi.mesh:
			for s in mi.mesh.get_surface_count():
				_mat(mi.get_active_material(s))
	elif n is MultiMeshInstance3D:
		var mm := n as MultiMeshInstance3D
		if mm.material_override:
			_mat(mm.material_override)
		elif mm.multimesh and mm.multimesh.mesh:
			for s in mm.multimesh.mesh.get_surface_count():
				_mat(mm.multimesh.mesh.surface_get_material(s))
	for c in n.get_children():
		_walk(c)
