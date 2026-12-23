extends SceneTree
## The stash house: a character arrives with their stash filled from the save,
## what you put in the stash is saved, the laptop opens the missions screen, the
## stairs go up to the loft and down to the basement, and the range is out back. The
## furniture: every piece is merged, nothing stands in a doorway or in another piece, and
## you can walk to every door, container, the laptop and the workbench.
## Run: godot --headless --fixed-fps 60 -s tools/tests/stash_house_test.gd

var f := 0
var fails := 0
var P
var p: Profile
var lv
var pl
var t0 := 0
var phase := ""


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _walk(at: Vector3, yaw: float) -> void:
	pl.global_position = at
	pl.velocity = Vector3.ZERO
	pl.rotation.y = yaw
	Input.action_press("move_forward")


func _process(_d: float) -> bool:
	f += 1
	if f == 2:
		P = root.get_node("/root/Profiles")
		P.dir = "user://test_characters_stash/"
		DirAccess.make_dir_recursive_absolute(P.dir)
		for fn in DirAccess.get_files_at(P.dir):
			DirAccess.remove_absolute(P.dir + fn)
		check(P.HOME_SCENE == "res://scenes/stash_house.tscn", "picking a character goes to the stash house")
		p = P.create("Stash Tester", Appearance.new(), false)
		var safe := InvGrid.new(8, 10, "Gun safe")
		safe.place(InvItem.rifle(AmmoDB.get_ammo("556_1_m193"), 30, false), Vector2i(0, 0))
		p.stash = [SaveCodec.grid_to(safe)]
		P.save(p)
		P.current = p
		lv = load("res://scenes/stash_house.tscn").instantiate()
		root.add_child(lv)
	if f == 8:
		pl = lv.player
		var names: Array = lv.containers.map(func(c): return c.title)
		check(names == ["Gun safe", "Storage shelves", "Gear locker", "Footlocker"], "four stash containers: %s" % ", ".join(names))
		var rifle: InvItem = lv.containers[0].grid.item_at(Vector2i(0, 0))
		check(rifle != null and rifle.def.id == "m4a1" and rifle.wpn_mag.mag_count == 30, "the gun safe has the M4 from the save")
		check(pl.character.equipment.get_weapon("sidearm") != null and pl.character.equipment.get_weapon("primary") == null, "you arrive with your own kit")
		lv.containers[3].grid.place(InvItem.create("water"), Vector2i(0, 0))
		lv._save()
		var back: Profile = P.load_profile(p.id)
		var saved := {}
		for d: Dictionary in back.stash:
			saved[d.label] = d
		check(saved.size() == 4 and saved["Footlocker"].items.size() == 1 and saved["Gun safe"].items.size() == 1, "stash saved: the water in the footlocker, the M4 still in the safe")
		# Only things on your own floor: stand right next to each interactable on its floor
		# (in reach), then directly over it one floor up and under it one floor down.
		var same_ok := 0
		var leaks := []
		var missed := []
		var total := 0
		for n in root.get_tree().get_nodes_in_group("interactable"):
			if n == pl or not (n is Node3D) or not n.is_inside_tree():
				continue
			var at: Vector3 = n.interact_point() if n.has_method("interact_point") else n.global_position
			var floor_y := at.y - (1.0 if n.has_method("interact_point") or n.get_class() == "Node3D" else 0.0)
			total += 1
			# On its floor: from whichever side is open (things stand against walls), looking at it.
			var got: Node = null
			for off in [Vector3(0, 0, 0.9), Vector3(0, 0, -0.9), Vector3(0.9, 0, 0), Vector3(-0.9, 0, 0)]:
				pl.global_position = Vector3(at.x, floor_y, at.z) + off
				pl.look_toward(at)
				got = pl.interact_target()
				if got == n:
					break
			if got == n:
				same_ok += 1
			else:
				missed.append("%s (got %s)" % [n.name, got.name if got else "nothing"])
			# One floor up and one down, looking straight at it through the floor: never.
			for dy in [lv.SH, -lv.SH]:
				pl.global_position = Vector3(at.x, floor_y + dy, at.z + 0.9)
				pl.look_toward(at)
				if pl.interact_target() == n:
					leaks.append("%s from %s" % [n.name, "above" if dy > 0.0 else "below"])
		check(leaks.is_empty(), "nothing on another floor is usable: %d interactables, leaks %s" % [total, leaks])
		check(same_ok >= total - 2, "but they are on their own floor (%d of %d; missed %s)" % [same_ok, total, missed])
		# Pines: every trunk ends inside its top cone, with needles round it.
		var poking := 0
		for tx: Transform3D in lv.pine_trunks:
			var top_y := tx.origin.y + tx.basis.y.length() * 0.5
			var trunk_r := tx.basis.x.length() * 0.45
			var best := -1.0
			for cx: Transform3D in lv.pine_crowns:
				if Vector2(cx.origin.x - tx.origin.x, cx.origin.z - tx.origin.z).length() > 0.01:
					continue
				var h := cx.basis.y.length()
				var apex := cx.origin.y + h * 0.5
				if top_y < cx.origin.y - h * 0.5 or top_y > apex:
					continue
				best = maxf(best, cx.basis.x.length() * (apex - top_y) / h * cos(PI / 8.0))
			if best < trunk_r + 0.1:
				poking += 1
		check(lv.pine_trunks.size() > 100 and poking == 0, "no trunk pokes out of the top of its pine (%d of %d do)" % [poking, lv.pine_trunks.size()])
		_furniture_checks()
		# No black squares where a light behind a floor or wall lines up with your eye: no
		# world material has a specular highlight (its half-vector is what went NaN on the
		# Thor), and diffuse is Lambert everywhere.
		var shiny := []
		for gi in lv.find_children("*", "GeometryInstance3D", true, false):
			var under_person := false
			var up: Node = gi
			while up:
				if up.is_in_group("npc") or up.is_in_group("player") or up.is_in_group("world_item"):
					under_person = true
				up = up.get_parent()
			if under_person:
				continue
			var mats := [gi.material_override]
			if gi is MeshInstance3D and gi.mesh:
				for i in gi.mesh.get_surface_count():
					mats.append(gi.mesh.surface_get_material(i))
			for m in mats:
				if m is BaseMaterial3D and m.specular_mode != BaseMaterial3D.SPECULAR_DISABLED and not shiny.has(m.resource_name):
					shiny.append(m.resource_name)
		check(shiny.is_empty() and ProjectSettings.get_setting("rendering/shading/overrides/force_lambert_over_burley.mobile", false),
			"no specular on the cabin's surfaces, Lambert diffuse (shiny: %s)" % [shiny])
		# The laptop.
		pl.global_position = Vector3(-2.55, 0.05, 2.45)
		pl.rotation.y = PI          # facing south, at the desk
	if f == 12:
		check(pl.is_on_floor() and absf(pl.global_position.y) < 0.1, "standing on the ground floor (y %.2f)" % pl.global_position.y)
		pl.rotation.y = PI
		pl.pitch = 0.0
		pl._process(0.0)
		check(pl.interact_target() == null or pl.interact_target().name != "Laptop", "looking over the desk at the wall: not the laptop")
		pl.look_toward(lv.laptop.global_position + Vector3(0, 0.08, 0))
		var t = pl.interact_target()
		check(t != null and t.name == "Laptop", "at the desk, A uses the laptop (%s)" % [t])
		t.use(pl)
		check(lv.laptop_screen.is_open() and pl.ui_locked, "the missions screen opens and holds the player")
		check(lv.laptop_screen.find_children("*", "Button", true, false).size() >= 4, "it lists the map types")
		lv.laptop_screen.close()
		check(not pl.ui_locked, "Close lets you move again")
		# Up the stairs.
		_walk(Vector3(-4.3, 0.05, 2.75), 0.0)
		t0 = f
	if f == t0 + 330 and t0 > 0 and phase == "":
		Input.action_release("move_forward")
		print("after the stairs up: %s" % pl.global_position)
		check(pl.global_position.y > SH_Y() - 0.15 and pl.global_position.z < -1.0, "walked up the stairs to the loft")
		var t = pl.interact_target()
		check(t == null or t.get("title") != "Storage shelves", "the basement's containers aren't in reach from upstairs")
		phase = "down"
		_walk(Vector3(0.2, 0.05, -3.1), -PI / 2.0)
		t0 = f
	if phase == "down" and f == t0 + 330:
		Input.action_release("move_forward")
		print("after the stairs down: %s" % pl.global_position)
		check(pl.global_position.y < -2.6 and pl.global_position.x > 3.5, "walked down to the basement")
		var steel := 0
		for n in lv.find_children("*", "StaticBody3D", true, false):
			if n.get_meta("material", "") == "steel" and n.global_position.z < -15.0:
				steel += 1
		check(steel >= 3, "steel targets out on the range (%d)" % steel)
		check(lv.get_node_or_null("Trunks") != null and lv.get_node("Trunks").multimesh.instance_count > 100, "pines round the clearing (%d)" % lv.get_node("Trunks").multimesh.instance_count)
		P.current = null
		for fn in DirAccess.get_files_at(P.dir):
			DirAccess.remove_absolute(P.dir + fn)
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false


func _furniture_checks() -> void:
	var pieces: Array = lv.find_children("*", "Node3D", true, false).filter(func(n): return CabinPieces.PIECES.has(String(n.name).rstrip("0123456789")) or CabinPieces.PIECES.has(String(n.name)))
	check(pieces.size() > 60, "furnished: %d pieces placed" % pieces.size())
	var merged: Array = root.get_tree().get_nodes_in_group("furniture")
	var tris := 0
	for m in merged:
		for s in m.mesh.get_surface_count():
			tris += m.mesh.surface_get_array_index_len(s) / 3
	check(merged.size() > 20 and merged.size() < 260 and tris < 280000, "merged into %d meshes, %d triangles" % [merged.size(), tris])
	check(lv.cabin._placed.is_empty(), "nothing left out of the merge")
	# Solid boxes of different pieces don't run into each other (more than 2 cm).
	var boxes := []
	for b in lv.find_children("*", "StaticBody3D", true, false):
		var owner_piece: Node = b.get_parent()
		if not (owner_piece in pieces):
			continue
		var cs: CollisionShape3D = b.get_child(0)
		boxes.append([owner_piece, b.global_transform, (cs.shape as BoxShape3D).size])
	var hits := []
	for i in boxes.size():
		for j in range(i + 1, boxes.size()):
			if boxes[i][0] == boxes[j][0]:
				continue
			if _overlap(boxes[i], boxes[j]) and not ("%s/%s" % [boxes[i][0].name, boxes[j][0].name]) in hits:
				hits.append("%s/%s" % [boxes[i][0].name, boxes[j][0].name])
	check(hits.is_empty(), "no piece stands in another %s" % [hits])
	# Walk it: a grid of places a standing player fits, joined up, on each floor.
	var space: PhysicsDirectSpaceState3D = lv.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.27
	cap.height = 1.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = 1
	var near := {}
	for fl: Array in [[0.0, Vector2(0.0, 2.4)], [lv.SH, Vector2(-4.3, -1.6)], [lv.BASE_Y, Vector2(4.4, -3.05)]]:
		var c := 0.1
		var seen := {}
		var todo := [Vector2i(roundi(fl[1].x / c), roundi(fl[1].y / c))]
		seen[todo[0]] = true
		while not todo.is_empty():
			var at: Vector2i = todo.pop_back()
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: Vector2i = at + d
				if seen.has(nx) or absf(nx.x * c) > 4.8 or absf(nx.y * c) > 3.6:
					continue
				q.transform = Transform3D(Basis(), Vector3(nx.x * c, fl[0] + 0.32 + 0.75, nx.y * c))
				if space.intersect_shape(q, 1).is_empty():
					seen[nx] = true
					todo.append(nx)
		near[fl[0]] = seen
		print("  floor %.1f: %d m2 to walk in" % [fl[0], seen.size() * c * c])
	var unreachable := []
	var wants := []
	for n in root.get_tree().get_nodes_in_group("interactable"):
		if n is Node3D and n != pl and n.is_inside_tree() and absf(n.global_position.x) < 5.0 and absf(n.global_position.z) < 3.8:
			wants.append([String(n.name) if n.get("title") == null else n.title, n.global_position])
	wants.append(["top of the basement stairs", Vector3(0.35, 0, -3.1)])
	wants.append(["foot of the stairs up", Vector3(-4.3, 0, 2.75)])
	for w: Array in wants:
		var fl: float = lv.SH if w[1].y > 1.5 else (lv.BASE_Y if w[1].y < -1.0 else 0.0)
		var best := 99.0
		for cell: Vector2i in near[fl]:
			best = minf(best, Vector2(cell.x * 0.1 - w[1].x, cell.y * 0.1 - w[1].z).length())
		if best > 1.05:
			unreachable.append("%s (%.1f m)" % [w[0], best])
	check(wants.size() >= 9 and unreachable.is_empty(), "you can walk up to all %d doors, stairs and things to use %s" % [wants.size(), unreachable])


## Two boxes [_, transform, size], upright: do they overlap by more than 2 cm? (separating axes)
func _overlap(a: Array, b: Array) -> bool:
	var ta: Transform3D = a[1]
	var tb: Transform3D = b[1]
	var ha: Vector3 = a[2] * ta.basis.get_scale() / 2.0
	var hb: Vector3 = b[2] * tb.basis.get_scale() / 2.0
	if absf(ta.origin.y - tb.origin.y) > ha.y + hb.y - 0.02:
		return false
	var d := tb.origin - ta.origin
	for ax: Vector3 in [ta.basis.x.normalized(), ta.basis.z.normalized(), tb.basis.x.normalized(), tb.basis.z.normalized()]:
		var ra := absf(ta.basis.x.normalized().dot(ax)) * ha.x + absf(ta.basis.z.normalized().dot(ax)) * ha.z
		var rb := absf(tb.basis.x.normalized().dot(ax)) * hb.x + absf(tb.basis.z.normalized().dot(ax)) * hb.z
		if absf(d.dot(ax)) > ra + rb - 0.02:
			return false
	return true


func SH_Y() -> float:
	return 2.74
