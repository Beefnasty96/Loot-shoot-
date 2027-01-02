extends SceneTree
## Performance report: for each level, how long it takes to build, how big it is
## (nodes, meshes, colliders, lights), what it costs to draw from a few viewpoints,
## and what the AI and the procedural animation cost per frame.
## Run with a renderer for the draw-call numbers, e.g.:
##   xvfb-run godot --rendering-method mobile --fixed-fps 60 -s tools/tests/perf_report.gd
## Headless still gives build times, sizes and CPU costs (draw calls read 0).

var LEVELS := [
	["range", "res://scenes/shooting_range.tscn", 0],
	["shoot house", "res://scenes/shoot_house.tscn", 0],
	["house #1", "res://scenes/suburban_house.tscn", 1],
	["house #4", "res://scenes/suburban_house.tscn", 4],
	["school #11 (1 st)", "res://scenes/school.tscn", 11],
	["school #4 (2 st)", "res://scenes/school.tscn", 4],
	["school #8 (3 st)", "res://scenes/school.tscn", 8],
	["school #30 (big)", "res://scenes/school.tscn", 30],
	["bank #1 (classic 1 st)", "res://scenes/bank.tscn", 1],
	["bank #3 (modern 2 st)", "res://scenes/bank.tscn", 3],
	["bank #4 (classic 3 st)", "res://scenes/bank.tscn", 4],
	["theater #3 (multiplex 15)", "res://scenes/theater.tscn", 3],
	["theater #7 (strip 5)", "res://scenes/theater.tscn", 7],
	["mall #1 (2 levels)", "res://scenes/mall.tscn", 1],
	["mall #3 (1 level)", "res://scenes/mall.tscn", 3],
	["dept store #4 (4 floors)", "res://scenes/department_store.tscn", 4],
	["dept store #5 (2 floors)", "res://scenes/department_store.tscn", 5],
	["hotel #13 (2 st, L)", "res://scenes/hotel.tscn", 13],
	["hotel #5 (4 st, U, pool court)", "res://scenes/hotel.tscn", 5],
	["hotel #9 (5 st, straight)", "res://scenes/hotel.tscn", 9],
]
var li := -1
var lv: Node
var t0 := 0
var f := 0
var phase := "next"
var cam: Camera3D
var views: Array = []
var vi := 0
var samples := {}
var rows: Array = []
var row := {}
var _last_us := 0


func _initialize() -> void:
	var only := OS.get_environment("PERF_ONLY")
	if only != "":
		LEVELS = LEVELS.filter(func(l): return only in l[0])


func _process(_d: float) -> bool:
	f += 1
	var now := Time.get_ticks_usec()
	var frame_ms := (now - _last_us) / 1000.0
	_last_us = now
	match phase:
		"next":
			li += 1
			if li >= LEVELS.size():
				_print_table()
				quit()
				return true
			var L: Array = LEVELS[li]
			var ps: PackedScene = load(L[1])
			t0 = Time.get_ticks_usec()
			lv = ps.instantiate()
			if L[2] != 0 and "layout_seed" in lv:
				lv.layout_seed = L[2]
			root.add_child(lv)
			row = {name = L[0], build_ms = (Time.get_ticks_usec() - t0) / 1000.0}
			f = 0
			phase = "settle"
		"settle":
			if f == 90:
				_measure_size()
				_setup_views()
				vi = 0
				f = 0
				phase = "view"
		"view":
			# Each view: move the camera, let it draw a few frames, read the counters.
			if vi >= views.size():
				f = 0
				samples = {all = [], no_ai = [], no_pose = []}
				phase = "cpu"
				return false
			if f == 1:
				cam.global_transform = views[vi][1]
			if f == 6:
				var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
				var ob := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
				var pr := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
				row["view_" + views[vi][0]] = [dc, ob, pr]
				var vp := root.get_viewport()
				print("PERFVIEW %s %s: visible %d draws, shadow %d draws, %d lights in view" % [LEVELS[li][0], views[vi][0],
					vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
					vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME), _lights_in_view()])
				vi += 1
				f = 0
		"cpu":
			# 120 frames normal, 120 with the AI off, 120 with posing off.
			var k := "all" if f <= 120 else ("no_ai" if f <= 240 else "no_pose")
			if f == 121:
				_set_ai(false)
			if f == 241:
				_set_ai(true)
				_set_pose(false)
			if OS.get_environment("PERF_NO_CPU") != "" and f == 1:
				f = 400
			if f > 361:
				_set_pose(true)
				row.proc_ms = _med(samples.all)
				row.phys_ms = _p95(samples.all)
				row.ai_ms = maxf(0.0, _med(samples.all) - _med(samples.no_ai))
				row.pose_ms = maxf(0.0, _med(samples.all) - _med(samples.no_pose))
				rows.append(row)
				_print_row(row)
				lv.queue_free()
				lv = null
				phase = "next"
				return false
			if f % 120 > 10:      # skip the frames right after a switch
				samples[k].append([frame_ms, frame_ms])
	return false


func _med(a: Array) -> float:
	if a.is_empty():
		return 0.0
	var v: Array = a.map(func(x): return x[0])
	v.sort()
	return v[v.size() / 2]


func _p95(a: Array) -> float:
	if a.is_empty():
		return 0.0
	var v: Array = a.map(func(x): return x[0])
	v.sort()
	return v[int(v.size() * 0.95)]


func _avg(a: Array, i: int) -> float:
	if a.is_empty():
		return 0.0
	var s := 0.0
	for v in a:
		s += v[i]
	return s / a.size()


func _set_ai(on: bool) -> void:
	for e in get_nodes_in_group("npc"):
		e.set_physics_process(on)


func _set_pose(on: bool) -> void:
	for m in lv.find_children("*", "CharacterModel", true, false):
		m.set_process(on)


func _measure_size() -> void:
	var all := lv.find_children("*", "", true, false)
	var meshes := 0
	var tris := 0
	var bodies := 0
	var omni := 0
	var shadows := 0
	var mats := {}
	for n in all:
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			meshes += 1
			var m: Mesh = (n as MeshInstance3D).mesh
			if (n as MeshInstance3D).material_override:
				mats[(n as MeshInstance3D).material_override.get_instance_id()] = true
			for s in m.get_surface_count():
				var arr := m.surface_get_arrays(s)
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				tris += (idx.size() if idx.size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
		elif n is CollisionObject3D:
			bodies += 1
		if n is OmniLight3D or n is SpotLight3D:
			omni += 1
		if n is Light3D and (n as Light3D).shadow_enabled:
			shadows += 1
	row.nodes = all.size()
	row.meshes = meshes
	row.tris = tris
	row.materials = mats.size()
	row.bodies = bodies
	row.lights = omni
	row.shadow_lights = shadows
	row.npcs = get_nodes_in_group("npc").size()
	row.nav_ms = lv.get("nav_bake_ms") if "nav_bake_ms" in lv else 0
	row.fixtures = lv.find_children("*", "LightFixture", true, false).size()


func _setup_views() -> void:
	views.clear()
	if DisplayServer.get_name() == "headless" or OS.get_environment("PERF_NO_VIEWS") != "":
		return
	cam = Camera3D.new()
	cam.fov = 75
	cam.far = 200
	lv.add_child(cam)
	cam.current = true
	var p = get_first_node_in_group("player")
	if p:
		views.append(["start", p.fp_camera.global_transform])
	var plan: Array = lv.get("plan") if "plan" in lv else []
	if plan.is_empty():
		return
	var best := {}
	var hall := {}
	for r: Dictionary in plan:
		if r.kind == "corridor" and r.floor == 0:
			hall = r
		if best.is_empty() or (r.x1 - r.x0) * (r.z1 - r.z0) > (best.x1 - best.x0) * (best.z1 - best.z0):
			best = r
	if not hall.is_empty():
		var y: float = hall.floor * 3.6 + 1.6
		views.append(["hall", Transform3D(Basis(), Vector3(hall.x0 + 1.0, y, 0.0)).looking_at(Vector3(hall.x1, y, 0.0))])
	if not best.is_empty():
		var sh: float = lv.get("storey_h") if "storey_h" in lv else 2.7
		var y2: float = best.floor * sh + 1.6
		views.append(["big room", Transform3D(Basis(), Vector3(best.x0 + 0.8, y2, best.z0 + 0.8)).looking_at(Vector3(best.x1, y2 - 0.5, best.z1))])
	# Overview from above the lot, the worst case for what's on screen.
	var c := Vector3((plan[0].x0 + plan[0].x1) / 2.0, 0.0, 0.0)
	views.append(["aerial", Transform3D(Basis(), c + Vector3(0, 25, 55)).looking_at(c)])


func _print_row(r: Dictionary) -> void:
	var v := ""
	for k: String in r:
		if k.begins_with("view_"):
			v += "  %s: %d draws / %d objs / %dk tris" % [k.substr(5), r[k][0], r[k][1], r[k][2] / 1000]
	print("PERF %-18s build %6.0f ms (nav %4d ms) | %5d nodes, %4d meshes, %4dk tris, %3d mats, %4d colliders, %3d lights (%d shadowed), %3d fixtures, %2d npcs | frame median %.2f ms (animation %.2f), 95th pct %.2f ms (AI %.2f)%s" % [
		r.name, r.build_ms, r.nav_ms, r.nodes, r.meshes, r.tris / 1000, r.materials, r.bodies, r.lights, r.shadow_lights, r.fixtures, r.npcs, r.proc_ms, r.pose_ms, r.phys_ms, r.ai_ms, v])


func _print_table() -> void:
	print("PERF done: %d levels" % rows.size())


## Level lights whose light reaches into the camera's view and aren't faded out.
func _lights_in_view() -> int:
	var n := 0
	for l: Light3D in lv.find_children("*", "Light3D", true, false):
		if not l.visible or l is DirectionalLight3D:
			continue
		var r := (l as OmniLight3D).omni_range if l is OmniLight3D else ((l as SpotLight3D).spot_range if l is SpotLight3D else 0.0)
		var d := cam.global_position.distance_to(l.global_position)
		if l.distance_fade_enabled and d > l.distance_fade_begin + l.distance_fade_length:
			continue
		if d < r or cam.is_position_in_frustum(l.global_position) or d < r * 1.5:
			n += 1
	return n
