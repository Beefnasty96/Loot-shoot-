extends SceneTree
## Graphics settings: the frame rate is capped at 30 by default (60 / uncapped in
## Settings); render scale draws the 3D view smaller; lighting High / Low sets
## how far away the level's lights switch off, how far small details draw and the sun's
## shadow cascades. Checked on a generated house (lights, details, a sun).
## Run: godot --headless --fixed-fps 60 -s tools/tests/perf_settings_test.gd

var f := 0
var fails := 0
var lv
var S


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	lv = load("res://scenes/suburban_house.tscn").instantiate()
	lv.set("layout_seed", 3)
	root.add_child(lv)


func _process(_d: float) -> bool:
	f += 1
	if f == 2:
		S = root.get_node("/root/Settings")
		S.max_fps = 30
		S.render_scale = 1.0
		S.lighting = "high"
		S.apply_video()
		check(Engine.max_fps == 30, "frame rate capped at 30 by default")
	if f > 3 and lv.get("is_loaded") and not has_meta("done"):
		set_meta("done", true)
		var lights: Array = get_nodes_in_group(S.LOD_GROUP)
		var all := 0
		for l in lv.find_children("*", "Light3D", true, false):
			if not (l is DirectionalLight3D) and not lv._is_actor(l):
				all += 1
		check(lights.size() > 5 and lights.size() == all, "every level light fades with distance (%d of %d)" % [lights.size(), all])
		var l0: Light3D = lights[0]
		var far_high: float = l0.distance_fade_begin
		check(l0.distance_fade_enabled and far_high >= 25.0, "High: lights stay on to 25 m or more (%.0f m)" % far_high)
		var details: Array = get_nodes_in_group(S.DETAIL_GROUP)
		check(details.size() > 20, "small details batched apart (%d chunks)" % details.size())
		var d0: GeometryInstance3D = null
		for d in details:
			if not d.has_meta("detail_k"):
				d0 = d
				break
		check(d0.visibility_range_end >= 40.0, "High: details draw to 40 m (%.0f)" % d0.visibility_range_end)
		var walls := 0
		for c in get_nodes_in_group("batched"):
			if (c as GeometryInstance3D).visibility_range_end == 0.0:
				walls += 1
		check(walls > 20, "walls, floors and ceilings always draw (%d chunks)" % walls)
		var suns: Array = get_nodes_in_group(S.SUN_GROUP)
		check(suns.size() == 1 and (suns[0] as DirectionalLight3D).directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
			"the sun's shadows in two cascades")
		var knobs := 0
		for d in lv.find_children("*", "Door", true, false):
			for k in d.find_children("*", "MeshInstance3D", true, false):
				if (k as MeshInstance3D).mesh is SphereMesh and (k as MeshInstance3D).visibility_range_end > 0.0:
					knobs += 1
		check(knobs > 4, "door knobs stop drawing far away (%d)" % knobs)
		# Low.
		S.lighting = "low"
		S.max_fps = 60
		S.render_scale = 0.7
		S.apply_video()
		check(l0.distance_fade_begin < far_high and l0.distance_fade_begin >= 12.0, "Low: lights switch off nearer (%.0f m)" % l0.distance_fade_begin)
		check(d0.visibility_range_end < 30.0, "Low: details stop nearer (%.0f m)" % d0.visibility_range_end)
		check((suns[0] as DirectionalLight3D).directional_shadow_max_distance <= 30.0, "Low: shorter sun shadows")
		check(Engine.max_fps == 60, "frame rate 60")
		var vp := root.get_viewport()
		check(absf(vp.scaling_3d_scale - 0.7) < 0.001 and vp.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR, "render scale 70%")
		S.lighting = "high"
		S.max_fps = 30
		S.render_scale = 1.0
		S.apply_video()
		check(absf(l0.distance_fade_begin - far_high) < 0.01 and root.get_viewport().scaling_3d_scale == 1.0, "back to High, 100%")
		print("FAILS: %d" % fails)
		quit(1 if fails else 0)
	return false
