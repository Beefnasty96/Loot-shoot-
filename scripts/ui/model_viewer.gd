extends Node3D
## Model viewer (main menu > Model viewer): look over every gun, part and magazine
## model in the game to spot things to fix, and the factions' people (at the end of the
## list: LB from the top). X on a person dresses them again.
##
## Pad: LB / RB or the list (D-pad + A) pick a model. Right stick turns it, left stick
## moves it about, LT / RT zoom. Y looks down the sights from where your eye sits when
## you aim (at the game's 1.5x). X works the action (bolt or slide back, lever down,
## cylinder out on its crane, the pump's forend back, the magazine out). A on the model: hands on / off. SELECT: wireframe. START:
## show / hide the labels of the model's parts. B: back to the menu.
## Mouse: drag to turn, right-drag to move, wheel to zoom. Keyboard: Q / E pick,
## V sights, F action, H hands, G wireframe, L labels, Esc back.
## The grid under the model is in inches (a heavier line every 6 in, a foot in red).

const MENU := "res://scenes/main_menu.tscn"

var entries: Array[Dictionary] = []   ## {label, kind ("gun"/"part"/"mag"/"person"), id, scene}
var person: CharacterModel            ## The person on show, for a "person" entry.
var index := 0
var holder: Node3D                    ## The model goes in here (as the game builds it).
var model: Node3D
var arms: Node3D
var cam: Camera3D
var yaw := deg_to_rad(-90.0)          ## Orbit: from the right side to start.
var pitch := deg_to_rad(8.0)
var dist := 1.2
var center := Vector3.ZERO
var pan := Vector3.ZERO
var _on_person := false
var sight_view := false
var action_open := 0.0                ## 0 closed .. 1 open (animated).
var _action_target := 0.0
var _rest := {}                       ## node -> [position, rotation] to work the action from
var _info: Label
var _list: ItemList
var _labels: Node3D
var _grid: MeshInstance3D
var _drag := 0
var _gun: InvItem


func _ready() -> void:
	RenderingServer.set_debug_generate_wireframes(true)     # so SELECT can show the wireframe
	_collect()
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.32, 0.34, 0.37)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.75, 0.78)
	env.environment.ambient_light_energy = 0.55
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 1.1
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 145, 0)
	fill.light_energy = 0.45
	add_child(fill)
	cam = Camera3D.new()
	cam.near = 0.005
	add_child(cam)
	cam.current = true
	holder = Node3D.new()
	add_child(holder)
	_grid = _make_grid()
	add_child(_grid)
	_build_ui()
	_show(0)


func _collect() -> void:
	var guns := WeaponDB.WEAPONS.keys()
	guns.sort_custom(func(a, b): return String(WeaponDB.WEAPONS[a].name) < String(WeaponDB.WEAPONS[b].name))
	for id: String in guns:
		var w: Dictionary = WeaponDB.WEAPONS[id]
		if String(w.get("scene", "")) != "" and ResourceLoader.exists(w.scene):
			entries.append({label = String(w.name), kind = "gun", id = id, scene = String(w.scene)})
	var parts := WeaponDB.PARTS.keys()
	parts.sort()
	for pid: String in parts:
		var p: Dictionary = WeaponDB.PARTS[pid]
		var sp := String(p.get("scene", ""))
		if sp != "" and ResourceLoader.exists(sp):
			entries.append({label = "Part: " + String(p.get("name", pid)), kind = "part", id = pid, scene = sp})
	for def: ItemDef in ItemDB.all():
		if def.is_mag() and def.scene_path != "" and ResourceLoader.exists(def.scene_path):
			entries.append({label = "Mag: " + def.display_name, kind = "mag", id = def.id, scene = def.scene_path})
	for fac: String in Faction.LOOKS:
		for leader in [false, true]:
			entries.append({label = "Person: " + Faction.title(fac, "leader" if leader else "regular"), kind = "person", id = fac + ("_leader" if leader else ""), scene = "", faction = fac, leader = leader})


func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	_list = ItemList.new()
	_list.position = Vector2(12, 12)
	_list.size = Vector2(330, 560)
	_list.add_theme_font_size_override("font_size", 18)
	for e in entries:
		_list.add_item(e.label)
	_list.item_selected.connect(func(i): _show(i))
	_list.item_activated.connect(func(i): _show(i))
	ui.add_child(_list)
	_info = Label.new()
	_info.position = Vector2(360, 12)
	_info.size = Vector2(900, 0)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_theme_font_size_override("font_size", 18)
	_info.add_theme_color_override("font_outline_color", Color.BLACK)
	_info.add_theme_constant_override("outline_size", 4)
	ui.add_child(_info)
	var help := Label.new()
	help.text = "LB/RB or list: pick   R stick: turn   L stick: move   LT/RT: zoom   Y: sights   X: action   A: hands   SELECT: wireframe   START: labels   B: back"
	help.add_theme_font_size_override("font_size", 16)
	help.add_theme_color_override("font_outline_color", Color.BLACK)
	help.add_theme_constant_override("outline_size", 4)
	help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	help.position += Vector2(12, -30)
	ui.add_child(help)
	_list.grab_focus.call_deferred()


## Build entry `i` the way the game builds it (a gun with its default parts).
func _show(i: int) -> void:
	index = wrapi(i, 0, entries.size())
	_list.select(index)
	_list.ensure_current_is_visible()
	for c in holder.get_children():
		holder.remove_child(c)
		c.queue_free()
	model = null
	arms = null
	_gun = null
	_rest.clear()
	action_open = 0.0
	_action_target = 0.0
	sight_view = false
	pan = Vector3.ZERO
	person = null
	var e: Dictionary = entries[index]
	if (e.kind == "person") != _on_person:      # people from the front, guns from the right side
		_on_person = e.kind == "person"
		yaw = deg_to_rad(200.0 if _on_person else -90.0)
	if e.kind == "person":
		_show_person(e)
		return
	var inst := (load(e.scene) as PackedScene).instantiate() as Node3D
	holder.add_child(inst)
	model = inst
	if e.kind == "gun":
		_gun = InvItem.create(e.id)
		WeaponDB.assemble(_gun, holder)
		var rig := WeaponDB.rig(e.id)
		var arms_path := String(rig.get("view", {}).get("arms", ""))
		if arms_path != "" and ResourceLoader.exists(arms_path):
			arms = (load(arms_path) as PackedScene).instantiate() as Node3D
			arms.visible = false
			holder.add_child(arms)
		for n in ["Slide", "Bolt", "Lever", "Crane", "Forend", "ChargingHandle", "Magazine"]:
			var nd := holder.find_child(n, true, false) as Node3D
			if nd:
				_rest[nd] = [nd.position, nd.rotation]
	var box := _bounds(holder)
	center = box.get_center()
	dist = clampf(box.get_longest_axis_size() * 1.4, 0.15, 3.0)
	_grid.position.y = box.position.y - 0.003
	_make_labels()
	_update_info(box)


## Someone from a faction, in one of its looks (another one each time), with armour half the time.
func _show_person(e: Dictionary) -> void:
	person = CharacterModel.new()
	holder.add_child(person)
	model = person
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	person.appearance.randomize(rng)
	person.apply_appearance()
	Faction.dress(person.equipment, e.faction, rng, e.leader)
	if rng.randf() < 0.5:
		Faction.armour(person.equipment, e.faction, rng, EnemyRank.plate("leader" if e.leader else "veteran", rng))
	center = Vector3(0, 0.93 * person.appearance.height, 0)
	dist = 2.6
	_grid.position.y = -0.003
	_make_labels()
	_labels.visible = false
	var worn := PackedStringArray()
	for slot: String in Equipment.SLOTS:
		var g := person.equipment.get_slot(slot)
		if g:
			worn.append("%s (%s)" % [g.item.display_name, g.color_name()])
	_info.text = "%s   (%d of %d)\nWearing: %s\nX: dress them again" % [e.label, index + 1, entries.size(), ", ".join(worn)]


func _bounds(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		var b := mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func _update_info(box: AABB) -> void:
	var e: Dictionary = entries[index]
	var tris := 0
	for m in holder.find_children("*", "MeshInstance3D", true, false):
		var mesh := (m as MeshInstance3D).mesh
		if mesh:
			for s in mesh.get_surface_count():
				var arr := mesh.surface_get_arrays(s)
				var idx = arr[Mesh.ARRAY_INDEX]
				tris += (idx.size() if idx != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	var sz := box.size
	var t := "%s   (%d of %d)\n" % [e.label, index + 1, entries.size()]
	t += "Length %.2f in (%d mm)   height %.2f in   width %.2f in   %d tris\n" % [sz.z / 0.0254, roundi(sz.z * 1000.0), sz.y / 0.0254, sz.x / 0.0254, tris]
	if e.kind == "gun":
		var w := WeaponDB.weapon(e.id)
		t += "%s, %s, %.2f in barrel   id: %s   %s\n" % [w.get("caliber", ""), w.get("action", ""), float(w.get("barrel_in", 0.0)), e.id, e.scene.get_file()]
		var sg := WeaponDB.sight(_gun)
		t += "Sights: %s%s\n" % [sg.get("kind", "?"), "  (%s, %.1fx)" % [sg.get("part", ""), float(sg.get("magnification", 1.0))] if sg.get("kind", "") == "optic" else ""]
	else:
		t += "id: %s   %s\n" % [e.id, e.scene.get_file()]
	t += "Parts: " + ", ".join(_part_names())
	if sight_view:
		t += "\nSIGHT VIEW (as when you aim, 1.5x)"
	if action_open > 0.5:
		t += "\nACTION OPEN"
	_info.text = t


func _part_names() -> PackedStringArray:
	var out := PackedStringArray()
	var root := model.get_child(0) if model and model.get_child_count() == 1 and model.get_child(0).get_child_count() > 0 else model
	if root == null:
		return out
	for c in root.get_children():
		out.append(String(c.name))
	return out


## Little name tags on the model's parts and markers (START / L).
func _make_labels() -> void:
	if _labels:
		_labels.queue_free()
	_labels = Node3D.new()
	_labels.visible = false
	add_child(_labels)
	if model == null:
		return
	for n in model.find_children("*", "Node3D", true, false):
		var nd := n as Node3D
		if nd.get_parent() != model and nd.get_parent() != (model.get_child(0) if model.get_child_count() > 0 else null):
			continue
		var l := Label3D.new()
		l.text = String(nd.name)
		l.font_size = 28
		l.pixel_size = 0.0004
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.modulate = Color(1, 0.9, 0.4) if nd is MeshInstance3D else Color(0.5, 0.9, 1.0)
		l.outline_size = 6
		_labels.add_child(l)
		var at := nd.global_position
		if nd is MeshInstance3D and (nd as MeshInstance3D).mesh:
			at = ((nd as MeshInstance3D).global_transform * (nd as MeshInstance3D).get_aabb()).get_center()
		l.global_position = at


func _make_grid() -> MeshInstance3D:
	var im := ImmediateMesh.new()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var inch := 0.0254
	var n := 30            # 30 in each way: 5 ft square
	for i in range(-n, n + 1):
		var c := Color(1, 1, 1, 0.12)
		if i % 6 == 0:
			c = Color(1, 1, 1, 0.3)
		if i % 12 == 0:
			c = Color(1, 0.4, 0.35, 0.55)
		for k in 2:
			im.surface_set_color(c)
			var a := Vector3(i * inch, 0, -n * inch) if k == 0 else Vector3(-n * inch, 0, i * inch)
			var b := Vector3(i * inch, 0, n * inch) if k == 0 else Vector3(n * inch, 0, i * inch)
			im.surface_add_vertex(a)
			im.surface_set_color(c)
			im.surface_add_vertex(b)
	im.surface_end()
	return mi


func _process(delta: float) -> void:
	if not _list.has_focus() or Input.get_vector("look_left", "look_right", "look_up", "look_down").length() > 0.2:
		var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		yaw -= look.x * 2.2 * delta
		pitch = clampf(pitch + look.y * 1.6 * delta, -1.45, 1.45)
	var mv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if not _list.has_focus() and mv.length() > 0.2:
		var right := cam.global_transform.basis.x
		var up := cam.global_transform.basis.y
		pan += (right * mv.x - up * mv.y) * dist * 0.6 * delta
	var zoom := Input.get_action_strength("fire") - Input.get_action_strength("aim")
	dist = clampf(dist * (1.0 - zoom * 1.2 * delta), 0.03, 4.0)
	# Work the action.
	action_open = move_toward(action_open, _action_target, delta * 2.5)
	_pose_action()
	if sight_view and _gun:
		var eye: Vector3 = WeaponDB.sight(_gun).get("eye", Vector3.ZERO)
		cam.global_transform = Transform3D(Basis(), holder.global_transform * eye)
		var base_fov: float = float(Settings.fov)
		cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(base_fov) / 2.0) / 1.5))
	else:
		cam.fov = 50.0
		var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
		var target := center + pan
		cam.global_position = target + dir * dist
		cam.look_at(target, Vector3.UP)


func _pose_action() -> void:
	if _gun == null:
		return
	var rig := WeaponDB.rig(entries[index].id)
	var k := action_open
	for nd: Node3D in _rest:
		var r: Array = _rest[nd]
		nd.position = r[0]
		nd.rotation = r[1]
		match String(nd.name):
			"Slide", "Bolt", "ChargingHandle":
				nd.position = r[0] + Vector3(0, 0, float(rig.get("travel", 0.05)) * k)
			"Lever":
				nd.rotation = r[1] + Vector3(deg_to_rad(float(rig.get("lever_deg", 48.0)) * k), 0, 0)
			"Forend":
				if String(rig.get("anim", "")) == "pump":
					nd.position = r[0] + Vector3(0, 0, float(rig.get("travel", 0.09)) * k)
			"Crane":      # a revolver's cylinder swings out on its crane
				nd.rotation = r[1] + Vector3(0, 0, deg_to_rad(float(rig.get("crane_deg", 78.0)) * k))
			"Magazine":
				var ax: Vector3 = rig.get("mag_axis", Vector3(0, -1, 0))
				nd.position = r[0] + ax * 0.12 * k


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_LEFT_SHOULDER:
				_show(index - 1)
			JOY_BUTTON_RIGHT_SHOULDER:
				_show(index + 1)
			JOY_BUTTON_Y:
				_toggle_sights()
			JOY_BUTTON_X:
				_toggle_action()
			JOY_BUTTON_A:
				if not _list.has_focus():
					_toggle_arms()
			JOY_BUTTON_BACK:
				_toggle_wire()
			JOY_BUTTON_START:
				_labels.visible = not _labels.visible
			JOY_BUTTON_B:
				_back()
			JOY_BUTTON_DPAD_RIGHT:
				_list.release_focus()      # off the list: A toggles the hands, sticks move the view
			JOY_BUTTON_DPAD_LEFT:
				_list.grab_focus()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_Q:
				_show(index - 1)
			KEY_E:
				_show(index + 1)
			KEY_V:
				_toggle_sights()
			KEY_F:
				_toggle_action()
			KEY_H:
				_toggle_arms()
			KEY_G:
				_toggle_wire()
			KEY_L:
				_labels.visible = not _labels.visible
			KEY_ESCAPE:
				_back()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist = maxf(0.03, dist * 0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist = minf(4.0, dist * 1.1)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_drag = 1 if event.pressed else 0
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_drag = 2 if event.pressed else 0
	elif event is InputEventMouseMotion and _drag != 0:
		if _drag == 1:
			yaw -= event.relative.x * 0.01
			pitch = clampf(pitch + event.relative.y * 0.01, -1.45, 1.45)
		else:
			pan += (-cam.global_transform.basis.x * event.relative.x + cam.global_transform.basis.y * event.relative.y) * dist * 0.0015
	elif event is InputEventScreenDrag:
		yaw -= event.relative.x * 0.01
		pitch = clampf(pitch + event.relative.y * 0.01, -1.45, 1.45)


func _toggle_sights() -> void:
	if _gun == null:
		return
	sight_view = not sight_view
	_update_info(_bounds(holder))


func _toggle_action() -> void:
	if person:
		_show(index)
		return
	_action_target = 0.0 if _action_target > 0.5 else 1.0
	_update_info(_bounds(holder))


func _toggle_arms() -> void:
	if arms:
		arms.visible = not arms.visible


func _toggle_wire() -> void:
	var vp := get_viewport()
	vp.debug_draw = Viewport.DEBUG_DRAW_DISABLED if vp.debug_draw == Viewport.DEBUG_DRAW_WIREFRAME else Viewport.DEBUG_DRAW_WIREFRAME


func _back() -> void:
	get_viewport().debug_draw = Viewport.DEBUG_DRAW_DISABLED
	get_tree().change_scene_to_file(MENU)
