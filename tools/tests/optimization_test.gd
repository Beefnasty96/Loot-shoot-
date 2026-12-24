extends SceneTree

const INDOOR := 1 << 10   ## LevelKit.INDOOR_LAYER (LevelKit needs autoloads to compile)
## The performance fixes stay in: light fixtures drawn in groups (and shooting one still
## works), only people cast sun shadows, round meshes aren't over-detailed,
## and people far off screen are posed less often.
## Run: godot --headless --fixed-fps 60 -s tools/tests/optimization_test.gd

var f := 0
var fails := 0
var rs
var stage := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _tris(m: Mesh) -> int:
	var t := 0
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var idx = arr[Mesh.ARRAY_INDEX]
		t += (idx.size() if idx != null and idx.size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return t


func _process(_d: float) -> bool:
	f += 1
	if stage == 0:
		rs = load("res://scenes/school.tscn").instantiate()
		rs.layout_seed = 4
		root.add_child(rs)
		stage = 1
		f = 0
	elif stage == 1 and f == 10:
		_school_checks()
		for e in get_nodes_in_group("npc"):
			_replans_before[e] = e.replans
		stage = 2
	elif stage == 2 and f == 130:
		_after_shot()
		# Enemies going about their business don't re-plan their path every frame
		# (that was two-thirds of the AI's cost).
		var most := 0
		for e in get_nodes_in_group("npc"):
			most = maxi(most, e.replans - int(_replans_before.get(e, 0)))
		check(most <= 12, "enemies re-plan their paths only when the goal changes (most in 2 s: %d, was 120)" % most)
		rs.queue_free()
		rs = null
		stage = 3
	elif stage == 3:
		rs = load("res://scenes/suburban_house.tscn").instantiate()
		rs.layout_seed = 2
		rs.spawn_enemies = false
		root.add_child(rs)
		stage = 4
		f = 0
	elif stage == 4 and f == 10:
		var domes := {}
		var lamps := {}          # table and floor lamps (HouseKit.lit_shade)
		var worst := 0
		for fx: LightFixture in rs.find_children("*", "LightFixture", true, false):
			(domes if fx.lamp.mesh is SphereMesh else lamps)[fx.lamp.mesh.get_instance_id()] = true
			worst = maxi(worst, _tris(fx.lamp.mesh))
		check(domes.size() <= 2, "house ceiling domes share one mesh (%d meshes)" % domes.size())
		check(lamps.size() <= 3, "lamps of a kind share one mesh (%d meshes)" % lamps.size())
		check(worst <= 400, "a dome or a lampshade is at most 400 triangles (%d)" % worst)
		print("%d failure(s)" % fails)
		quit(1 if fails else 0)
		return true
	return false


var _shot: LightFixture
var _replans_before := {}


func _school_checks() -> void:
	# Doors: knobs no longer ~4,000 triangles each.
	var worst := 0
	for d in rs.find_children("*", "Door", true, false):
		for mi: MeshInstance3D in d.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh is SphereMesh:
				worst = maxi(worst, _tris(mi.mesh))
	check(worst > 0 and worst <= 200, "door knobs are low-poly (%d triangles)" % worst)
	# Fixtures grouped into MultiMeshes.
	var fixtures: Array = rs.find_children("*", "LightFixture", true, false)
	var grouped: Array = fixtures.filter(func(x): return x.mm != null)
	var groups := {}
	for x: LightFixture in grouped:
		groups[x.mm] = true
	check(grouped.size() >= fixtures.size() * 0.8, "most light fixtures are drawn in groups (%d of %d)" % [grouped.size(), fixtures.size()])
	check(groups.size() * 3 < fixtures.size(), "far fewer fixture draws than fixtures (%d groups for %d)" % [groups.size(), fixtures.size()])
	# Parked cars: a draw a kind a stretch of lot (near and far models, and their shadows).
	var cars: Array = get_nodes_in_group("parked_car").filter(func(n): return rs.is_ancestor_of(n))
	var car_draws: int = get_nodes_in_group("car_draws").size()
	check(cars.size() > 0 and car_draws <= cars.size() * 1.5, "parked cars are drawn in groups (%d for %d cars)" % [car_draws, cars.size()])
	_shot = grouped[0]
	_shot.shoot_out()
	# Sun: only people cast shadows; indoor chunks are off the sun's layer, the outside on it.
	var casters := 0
	var indoor := 0
	var sunlit_inside := 0
	var chunks: Array = get_nodes_in_group("batched")
	for c: MeshInstance3D in chunks:
		if c.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			casters += 1
		var box := c.global_transform * c.get_aabb()
		var a := Vector2(box.position.x, box.position.z)
		var b := Vector2(box.end.x, box.end.z)
		if c.layers & INDOOR:
			indoor += 1
			continue
		for r: Dictionary in rs.plan:
			var top: float = (r.floor + r.nb) * rs.storey_h
			var inner := Rect2(r.x0, r.z0, r.x1 - r.x0, r.z1 - r.z0).grow(-0.3)
			if inner.has_point(a) and inner.has_point(b) and box.end.y <= top - 0.05:
				sunlit_inside += 1
				break
	check(casters == 0, "no level geometry casts shadows (%d chunks do)" % casters)
	check(indoor * 2 > chunks.size(), "most chunks are indoors, off the sun's layer (%d of %d)" % [indoor, chunks.size()])
	check(sunlit_inside == 0, "nothing indoors is on the sun's layer (%d)" % sunlit_inside)
	var sun: DirectionalLight3D = null
	for l in get_nodes_in_group("lod_sun"):
		sun = l
	check(sun != null and not (sun.light_cull_mask & INDOOR) and not (sun.shadow_caster_mask & INDOOR), "the sun skips the indoor layer")
	var r0: Dictionary = rs.plan[0]
	check(rs.is_indoor_point(Vector3((r0.x0 + r0.x1) / 2.0, r0.floor * rs.storey_h + 1.0, (r0.z0 + r0.z1) / 2.0)), "a room's middle counts as indoors")
	check(not rs.is_indoor_point(Vector3(-500, 1, -500)), "far outside isn't indoors")
	# Pose level of detail: someone far behind the camera is posed every 4th frame.
	var cam := Camera3D.new()
	rs.add_child(cam)
	var pl: Node3D = get_first_node_in_group("player")
	cam.global_position = pl.global_position + Vector3(0, 1.6, 0)
	cam.look_at(cam.global_position + Vector3(0, 0, 10))      # away from the school (it's toward -z)
	cam.current = true
	var far_one = null
	var near_lod := 0
	for m: CharacterModel in rs.find_children("*", "CharacterModel", true, false):
		var at := m.global_position + Vector3(0, 1, 0)
		if cam.global_position.distance_to(at) > 12.0 and not cam.is_position_in_frustum(at) and not cam.is_position_in_frustum(m.global_position):
			far_one = m
	check(far_one != null and far_one._lod_interval() == 4, "people far off screen are posed every 4th frame")
	var player_model: CharacterModel = pl.character
	check(player_model._lod_interval() == 1, "the player's own body is posed every frame (close to the camera)")


func _after_shot() -> void:
	var xf := _shot.mm.get_instance_transform(_shot.mm_index)
	if DisplayServer.get_name() == "headless":
		print("      (headless has no MultiMesh data to read back: the drop-out is checked with a renderer)")
	else:
		check(xf.basis.get_scale().length() < 0.01, "a shot-out fixture drops out of its group")
	check(_shot.lamp.visible and _shot.dead, "and shows its own dark lamp instead")
