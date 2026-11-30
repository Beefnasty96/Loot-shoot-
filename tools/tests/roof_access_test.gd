extends SceneTree
## Every school has a ladder up the outside and a roof access room with a hatch
## and a ladder down into the top hall. You can climb up, walk to the room and
## climb down inside; the AI can path over the roof and climb too.
## Run: godot --headless --fixed-fps 60 -s tools/tests/roof_access_test.gd

const SEEDS := [3, 8, 11, 21, 30, 4]     # the last one stays loaded for the climbing checks
var f := 0
var fails := 0
var si := -1
var rs
var wait := 0
var phase := "next"
var player
var enemy
var hatch_ladder: Ladder
var outside: Ladder
var t0 := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _down(from: Vector3, len := 6.0) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -len, 0))
	q.collide_with_areas = false
	if player:
		q.exclude = [player.get_rid()]
	return rs.get_world_3d().direct_space_state.intersect_ray(q)


func _load(seed_v: int) -> void:
	rs = load("res://scenes/school.tscn").instantiate()
	rs.layout_seed = seed_v
	rs.spawn_enemies = false
	root.add_child(rs)
	wait = 0
	phase = "settle"


func _process(_d: float) -> bool:
	f += 1
	wait += 1
	match phase:
		"next":
			si += 1
			if si >= SEEDS.size():
				print("%d failure(s)" % fails)
				quit(1 if fails else 0)
				return true
			_load(SEEDS[si])
		"settle":
			if wait >= 30 and (_nav_ready() or wait > 400):      # a navmesh this big takes a while to sync
				_layout_checks()
				if si < SEEDS.size() - 1:
					rs.queue_free()
					rs = null
					player = null
					phase = "next"
				else:
					_start_climb_up()
		"climb_up":
			if player.ladder == null and wait > 10:
				Input.action_release("move_forward")
				var deck: float = rs.floors * 3.6 + 0.3
				check(absf(player.global_position.y - deck) < 0.15, "off the top of the outside ladder, standing on the roof (y %.2f, roof %.2f)" % [player.global_position.y, deck])
				check(player.is_on_floor() or _down(player.global_position + Vector3(0, 0.5, 0), 1.0).size() > 0, "on solid roof")
				_start_climb_down()
			elif wait > 60 * 30:
				check(false, "climbing the outside ladder finishes (stuck at y %.2f)" % player.global_position.y)
				_start_climb_down()
			elif wait == 120:
				check(player.ladder != null and player.global_position.y > 0.8, "pushing forward climbs (y %.2f after 2 s)" % player.global_position.y)
				check(not player.can_act(), "no shooting with both hands on a ladder")
		"climb_down":
			if player.ladder == null and wait > 10:
				Input.action_release("move_back")
				var hall_y: float = (rs.floors - 1) * 3.6
				check(absf(player.global_position.y - hall_y) < 0.15, "down the hatch ladder into the top hall (y %.2f, hall floor %.2f)" % [player.global_position.y, hall_y])
				check(player.can_act(), "hands free again once off")
				_start_enemy()
			elif wait > 60 * 20:
				check(false, "climbing down the hatch finishes (stuck at y %.2f)" % player.global_position.y)
				_start_enemy()
		"enemy":
			var deck: float = rs.floors * 3.6 + 0.3
			if enemy.climbing():
				enemy.set_meta("climbed", true)
			if enemy.global_position.y > deck - 0.2 and enemy.has_meta("climbed") and not enemy.climbing():
				check(true, "an enemy pathing to the roof climbs the outside ladder and gets there (%.1f s)" % (wait / 60.0))
				phase = "next"
			elif wait > 60 * 60:
				check(false, "enemy reaches the roof by the ladder (at %s, climbed: %s)" % [enemy.global_position, enemy.has_meta("climbed")])
				phase = "next"
	return false


func _nav_ready() -> bool:
	var map: RID = rs.get_world_3d().navigation_map
	var lot: Vector3 = rs.spawn_candidates()[0]
	return NavigationServer3D.map_get_path(map, lot, lot + Vector3(3, 0, 0), true).size() > 1


func _layout_checks() -> void:
	var ra: Dictionary = rs.roof_access
	var tag := "seed %d (%d storeys)" % [SEEDS[si], rs.floors]
	check(not ra.is_empty(), tag + ": has a roof hatch and access room")
	if ra.is_empty():
		return
	check(not (ra.ext as Dictionary).is_empty(), tag + ": has a ladder up the outside")
	check(rs.ladders.size() == 2, tag + ": two ladders (outside, hatch)")
	var deck: float = rs.floors * 3.6 + 0.3
	var hatch: Rect2 = ra.hatch
	# Straight down through the hatch to the hall floor.
	var c := Vector3(hatch.get_center().x, deck + 1.0, hatch.get_center().y)
	var hit := _down(c, 10.0)
	check(not hit.is_empty() and absf(hit.position.y - (rs.floors - 1) * 3.6) < 0.1, tag + ": the hatch is open down to the hall floor (hit y %.2f)" % (hit.position.y if not hit.is_empty() else -99.0))
	# The room has a roof and a door.
	var rm: Rect2 = ra.room
	var up: Dictionary = rs.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(rm.get_center().x, deck + 1.0, rm.get_center().y), Vector3(rm.get_center().x, deck + 5.0, rm.get_center().y)))
	check(not up.is_empty() and up.position.y < deck + 2.8, tag + ": the access room has a roof")
	var door_found := false
	for d in rs.get_tree().get_nodes_in_group("door"):
		if absf(d.global_position.y - deck) < 0.2 and absf(d.global_position.x - float(ra.door_x)) < 0.3:
			door_found = true
	check(door_found, tag + ": and a door out onto the roof")
	for l: Ladder in rs.ladders:
		var foot := l.climb_point(l.bottom_y)
		var g := _down(foot + Vector3(0, 0.5, 0), 1.0)
		check(not g.is_empty() and absf(g.position.y - l.bottom_y) < 0.1, tag + ": ground at the foot of the ladder (y %.2f)" % l.bottom_y)
		var e := _down(l.top_exit + Vector3(0, 0.5, 0), 1.0)
		check(not e.is_empty() and absf(e.position.y - l.top_exit.y) < 0.1, tag + ": floor where you step off at the top")
	# Pathfinding: from the parking lot to the roof, and from the roof down into the hall.
	var map: RID = rs.get_world_3d().navigation_map
	var lot: Vector3 = rs.spawn_candidates()[0]
	var path := NavigationServer3D.map_get_path(map, lot, outside_exit(), true)
	if path.size() > 0:
		print("      path to roof ends at %s (exit %s), %d points" % [path[path.size() - 1], outside_exit(), path.size()])
	check(path.size() > 1 and path[path.size() - 1].distance_to(outside_exit()) < 1.0 and path[path.size() - 1].y > deck - 0.3, tag + ": the AI can path from the lot up onto the roof")
	var hall_pt: Vector3 = (rs.ladders[0] as Ladder).climb_point((rs.floors - 1) * 3.6) + Vector3(0, 0, float(ra.out_z) * 0.8)
	var down := NavigationServer3D.map_get_path(map, outside_exit(), hall_pt, true)
	check(down.size() > 1 and down[down.size() - 1].distance_to(hall_pt) < 1.0, tag + ": and from the roof down into the top hall")


func outside_exit() -> Vector3:
	return (rs.ladders[1] as Ladder).top_exit


func _start_climb_up() -> void:
	player = rs.get_tree().get_first_node_in_group("player")
	hatch_ladder = rs.ladders[0]
	outside = rs.ladders[1]
	player.global_position = outside.climb_point(0.0) + outside.face * 0.4 + Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	player.start_climb(outside, false)
	Input.action_press("move_forward")
	phase = "climb_up"
	wait = 0


func _start_climb_down() -> void:
	player.global_position = hatch_ladder.top_exit + Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	player.start_climb(hatch_ladder, true)
	Input.action_press("move_back")
	phase = "climb_down"
	wait = 0


func _start_enemy() -> void:
	# Out of sight round the back, with somewhere to be on the roof.
	player.global_position = Vector3(rs.lot_rect.end.x, 0.05, rs.lot_rect.end.y)
	var foot: Vector3 = outside.climb_point(0.0) + outside.face * 3.0
	var on_roof := outside.top_exit - outside.face * 2.0
	var patrol: Array[Vector3] = [on_roof, on_roof + Vector3(0.5, 0, 0)]
	enemy = rs.add_enemy(foot + Vector3(0, 0.05, 0), on_roof, "pistol", "holder", patrol)
	var decoy := Node3D.new()
	rs.add_child(decoy)
	decoy.global_position = Vector3(0, -200, 0)
	enemy.target = decoy
	phase = "enemy"
	wait = 0
