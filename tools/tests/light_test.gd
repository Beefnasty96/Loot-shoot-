extends SceneTree
## Lights you can shoot out: a bullet through a troffer kills it, the room's
## light dims as its fixtures go, the last one puts it out, the spot goes dark
## for the AI's light probe, and an enemy then can't see as far. Also the
## house's ceiling domes, and the two-storey school lobby.
## Run: godot --headless --fixed-fps 60 -s tools/tests/light_test.gd

var f := 0
var fails := 0
var rs
var bal
var phase := "load"
var wait := 0
var _lobby_x := 0.0
var _lobby_path_done := false
var room: Dictionary
var fixtures: Array = []
var lights: Array = []
var lit_before := 0.0
var queue: Array = []


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	rs = load("res://scenes/school.tscn").instantiate()
	rs.layout_seed = 4
	rs.spawn_enemies = false
	root.add_child(rs)


func _in_room(n: Node3D, r: Dictionary) -> bool:
	var p := n.global_position
	return p.x > r.x0 and p.x < r.x1 and p.z > r.z0 and p.z < r.z1 and p.y > r.floor * 3.6 and p.y < (r.floor + 1) * 3.6


func _mid(r: Dictionary) -> Vector3:
	return Vector3((r.x0 + r.x1) / 2.0, r.floor * 3.6 + 1.0, (r.z0 + r.z1) / 2.0)


func _shoot(fx: Node3D) -> void:
	var from := fx.global_position + Vector3(0.05, -1.4, 0.05)
	bal.fire(from, (fx.global_position - from).normalized(), AmmoDB.get_ammo("45_1_fmj230"), RID())


func _process(_d: float) -> bool:
	f += 1
	wait += 1
	match phase:
		"load":
			if wait == 4:
				bal = root.get_node("/root/Ballistics")
				for r in rs.plan:
					if r.kind == "classroom":
						room = r
						break
				for n in rs.find_children("*", "LightFixture", true, false):
					if _in_room(n, room):
						fixtures.append(n)
				for l in rs.get_tree().get_nodes_in_group(LightFixture.GROUP):
					if _in_room(l, room):
						lights.append(l)
				check(fixtures.size() >= 4 and lights.size() >= 1, "%s has %d troffers feeding %d lights" % [room.name, fixtures.size(), lights.size()])
				var total := 0
				for l in lights:
					total += int(l.get_meta("fixtures", 0))
				check(total == fixtures.size(), "every troffer feeds one of the room's lights (%d of %d)" % [total, fixtures.size()])
				lit_before = LightFixture.level_at(rs, _mid(room))
				check(lit_before > 0.6, "the room is lit to start with (%.2f)" % lit_before)
				_shoot(fixtures[0])
				phase = "one"
				wait = 0
		"one":
			if wait == 30:
				check(fixtures[0].dead, "a bullet through a troffer puts it out")
				var l: Light3D = fixtures[0].lights[0]
				var base: float = l.get_meta("base_energy")
				check(l.visible and l.light_energy < base - 0.01, "its light dims (%.2f of %.2f) but stays on while it has other troffers" % [l.light_energy, base] if int(l.get_meta("fixtures")) > 1 else "its only troffer gone, the light is out")
				queue = fixtures.slice(1)
				phase = "all"
				wait = 0
		"all":
			if not queue.is_empty() and wait % 3 == 0:
				_shoot(queue.pop_front())
			if queue.is_empty() and wait > 3 * fixtures.size() + 30:
				var dead := fixtures.filter(func(x): return x.dead).size()
				check(dead == fixtures.size(), "every troffer shot out (%d of %d)" % [dead, fixtures.size()])
				var on := lights.filter(func(l): return l.visible).size()
				check(on == 0, "with the last one gone, all the room's lights are out (%d still on)" % on)
				var lit := LightFixture.level_at(rs, _mid(room))
				check(lit < 0.3, "the room is dark now (%.2f, was %.2f)" % [lit, lit_before])
				check(LightFixture.level_at(rs, Vector3(rs.entry.x, 1.0, rs.lot_z + 10.0)) >= 1.0, "outside in the lot it's still daylight")
				# An enemy in the dark room can't see someone at the far side as soon.
				var at := Vector3(room.x0 + 1.0, room.floor * 3.6, (room.z0 + room.z1) / 2.0)
				var none: Array[Vector3] = []
				rs.add_enemy(at, at + Vector3(5, 0, 0), "pistol", "holder", none, RandomNumberGenerator.new())
				phase = "enemy"
				wait = 0
		"enemy":
			if wait == 10:
				var e = rs.enemies[-1]
				e.target = rs.player
				rs.player.global_position = Vector3(room.x1 - 1.0, room.floor * 3.6 + 0.05, (room.z0 + room.z1) / 2.0)
				rs.player.velocity = Vector3.ZERO
				e._lit_t = 0.0
			if wait == 40:
				var e = rs.enemies[-1]
				check(e._target_lit < 0.3, "the enemy's probe finds you in the dark (%.2f)" % e._target_lit)
				phase = "house"
				rs.free()
				rs = load("res://scenes/suburban_house.tscn").instantiate()
				rs.layout_seed = 3
				rs.spawn_enemies = false
				root.add_child(rs)
				wait = 0
		"house":
			if wait == 4:
				var domes: Array = rs.find_children("*", "LightFixture", true, false)
				check(domes.size() >= 5, "the house's ceiling lights are fixtures too (%d)" % domes.size())
				var dome: Node3D = domes[0]
				_shoot(dome)
				fixtures = [dome]
			if wait == 34:
				var dome = fixtures[0]
				check(dome.dead and not dome.lights[0].visible, "shooting a house ceiling dome puts that room's light out")
				phase = "lobby"
				rs.free()
				var found := false
				for sd in range(1, 30):
					var s = load("res://scenes/school.tscn").instantiate()
					s.layout_seed = sd
					s.spawn_enemies = false
					root.add_child(s)
					if s.atrium:
						rs = s
						found = true
						break
					s.free()
				check(found, "some schools get a two-storey lobby")
				wait = 0
		"lobby":
			if wait > 30 and not _lobby_path_done:
				# Up the stairs to the overlook (wait for the navmesh to finish syncing first).
				var map: RID = rs.get_world_3d().navigation_map
				var goal := Vector3(_lobby_x, 3.6, -0.5)
				var path := NavigationServer3D.map_get_path(map, Vector3(rs.entry.x, 0, rs.lot_z + 1.0), goal, true)
				var ok := path.size() > 0 and path[path.size() - 1].distance_to(goal) < 0.8
				if ok or wait > 400:
					_lobby_path_done = true
					check(ok, "and you can get up there by the stairs")
					print("%d failure(s)" % fails)
					quit(1 if fails else 0)
					return true
				return false
			if wait == 30:
				var lobby = rs.plan.filter(func(r): return r.kind == "lobby")[0]
				check(lobby.nb == 2, "the lobby is two storeys tall")
				var over: Array = rs.plan.filter(func(r): return r.floor == 1 and minf(r.x1, lobby.x1) - maxf(r.x0, lobby.x0) > 0.1 and minf(r.z1, lobby.z1) - maxf(r.z0, lobby.z0) > 0.1)
				check(over.is_empty(), "nothing is built over it upstairs %s" % str(over.map(func(r): return r.name)))
				# From the upstairs hall you can see down into it, but can't walk off the edge.
				var space = rs.get_world_3d().direct_space_state
				var cx: float = (lobby.x0 + lobby.x1) / 2.0
				var eye := Vector3(cx, 3.6 + 1.6, 1.5 - 0.35)     # standing at the rail
				var q := PhysicsRayQueryParameters3D.create(eye, Vector3(cx, 0.5, lobby.z1 - 1.5), 1)
				var hit = space.intersect_ray(q)
				check(hit.is_empty() or hit.position.y < 1.0, "from the upstairs hall you can see down into the lobby")
				var q2 := PhysicsRayQueryParameters3D.create(Vector3(cx, 3.6 + 0.5, -0.5), Vector3(cx, 3.6 + 0.5, 3.0), 1)
				check(not space.intersect_ray(q2).is_empty(), "a railing stops you walking off the edge")
				_lobby_x = cx
	return false
