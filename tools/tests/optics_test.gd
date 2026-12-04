extends SceneTree
## Optics: the M4's flat-top rail (carry handle, or an optic + flip-up rear sight),
## where your eye goes for each sight, red dot / holographic reticles on the glass,
## and the two magnified-scope modes (zoom with an overlay, or picture-in-picture).
## Run: godot --headless --fixed-fps 60 -s tools/tests/optics_test.gd

var f := 0
var rs
var p
var gun
var fails := 0
var S


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	rs = load("res://scenes/shooting_range.tscn").instantiate()
	root.add_child(rs)


func _mount(slot: String, id: String) -> void:
	gun.mods.erase(slot)
	if id != "":
		gun.mods[slot] = InvItem.create(id)
	p.primary_fa.refresh()


func _lens_in_cam(name: String) -> Vector3:
	var n: MeshInstance3D = p.primary_fa.optic_node.find_child(name, true, false)
	return p.fp_camera.to_local(n.to_global(n.get_aabb().get_center()))


func _process(_d: float) -> bool:
	f += 1
	if f == 3:
		p = rs.player
		S = root.get_node("/root/Settings")
		S.scope_mode = "zoom"
		gun = p.character.equipment.get_weapon("primary")
		check(gun.mods.has("upper_rail") and gun.mods.upper_rail.def.id == "carry_m4" and not gun.mods.has("rear_sight"),
			"the M4 comes with its carry handle on the flat-top rail")
		var s: Dictionary = WeaponDB.sight(gun)
		check(s.kind == "irons" and s.eye.is_equal_approx(Vector3(0, 0.0649, 0.2128)), "carry handle: iron sights, eye on the 2.56 in sight line")
		check(not WeaponDB.accepts(gun, "rear_sight", InvItem.create("buis_rear")), "a flip-up rear sight won't fit under the carry handle")
		check(WeaponDB.accepts(gun, "upper_rail", InvItem.create("rds_micro")), "an optic fits the rail")
		gun.mods.erase("upper_rail")
		check(WeaponDB.sight(gun).kind == "none", "carry handle off, nothing on: front post only")
		check(WeaponDB.accepts(gun, "rear_sight", InvItem.create("buis_rear")), "with the handle off the flip-up rear sight fits")
		gun.mods.rear_sight = InvItem.create("buis_rear")
		check(not WeaponDB.accepts(gun, "upper_rail", InvItem.create("carry_m4")), "and the carry handle can't go back on over it")
		check(WeaponDB.sight(gun).kind == "irons", "flip-up rear + front post: iron sights again")
		_mount("upper_rail", "rds_micro")
		s = WeaponDB.sight(gun)
		check(s.kind == "optic" and s.magnification == 1.0 and absf(s.eye.y - 0.0704) < 0.0001 and absf(s.eye.z - 0.2128) < 0.0001,
			"micro red dot: eye 40 mm over the rail (lower 1/3 co-witness), same cheek weld")
		check(WeaponDB.stats(gun).working, "the gun works with an optic and no carry handle")
		var carry: Node3D = p.primary_fa.viewmodel.weapon.find_child("RearSight", true, false)
		check(carry != null and not carry.visible, "the carry handle is gone from the model")
		check(p.primary_fa.optic_node != null, "the red dot is on the first-person gun")
		p.switch_weapon("rifle")
		Input.action_press("aim")
	if f == 90:
		var c := _lens_in_cam("Lens")
		print("red dot lens centre in camera space: %s" % c)
		check(p.viewmodel.aim_amount() > 0.99, "on the sight")
		check(absf(c.x) < 0.001 and absf(c.y) < 0.001 and c.z < -0.1, "your eye is on the red dot's axis")
		var lens: MeshInstance3D = p.primary_fa.optic_node.find_child("Lens", true, false)
		check(lens.material_override is ShaderMaterial, "the reticle shader is on the glass")
		check(absf(p.fp_camera.fov - 55.0) < 1.5, "a red dot doesn't magnify: normal 1.5x aiming view")
		_mount("upper_rail", "holo")
	if f == 150:
		var c := _lens_in_cam("Lens")
		check(absf(c.x) < 0.001 and absf(c.y) < 0.001, "holographic: eye on its axis too")
		var m: ShaderMaterial = p.primary_fa.optic_node.find_child("Lens", true, false).material_override
		check(m != null and m.get_shader_parameter("kind") == 1 and is_equal_approx(m.get_shader_parameter("ring_moa"), 34.0), "holographic: 68 MOA ring round the dot")
		_mount("upper_rail", "prism_4x")
	if f == 240:
		var s: Dictionary = p.primary_fa.sight
		# The scope's 7 deg true field fills 85% of the screen height.
		var want := rad_to_deg(2.0 * atan(tan(deg_to_rad(7.0) / 2.0) / 0.85))
		check(s.magnification == 4.0, "4x prism mounted")
		check(absf(p.fp_camera.fov - want) < 0.5, "zoom mode: the view closes in until the scope's field fills the screen (%.1f deg)" % p.fp_camera.fov)
		check(p.optic_view._overlay.visible, "with the scope's shadow and reticle over it")
		var rad: float = (p.optic_view._overlay.material as ShaderMaterial).get_shader_parameter("radius")
		check(absf(rad - 0.85) < 0.03, "the scope picture is 85%% of the screen height (%.2f)" % rad)
		check(p.optic_view.scoped and (p.fp_camera.cull_mask & p.viewmodel.LAYER) == 0, "the gun model is hidden behind the scope picture")
		check(absf(p.look_scale() - S.look_sensitivity * S.aim_sensitivity * 1.5 / p.view_zoom()) < 0.001 and p.view_zoom() > 4.0, "looking around is slowed to match the zoom (%.1fx)" % p.view_zoom())
		var c := _lens_in_cam("Ocular")
		print("eyepiece centre in camera space: %s" % c)
		check(absf(c.x) < 0.001 and absf(c.y) < 0.001 and c.z < -0.06, "eye centred behind the eyepiece, clear of the near plane")
		S.scope_mode = "pip"
	if f == 330:
		check(absf(p.fp_camera.fov - 55.0) < 1.0, "picture-in-picture: the main view stays at the normal aiming zoom")
		check(not p.optic_view._overlay.visible and not p.optic_view.scoped, "no overlay, the gun stays on screen")
		check(p.optic_view._vp.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "the scope camera renders while aiming")
		check(p.optic_view._cam.fov == 7.0, "at the scope's 7 deg true field of view")
		var oc: MeshInstance3D = p.primary_fa.optic_node.find_child("Ocular", true, false)
		check(oc.material_override is ShaderMaterial, "its picture is on the eyepiece")
		Input.action_release("aim")
	if f == 400:
		check(p.optic_view._vp.render_target_update_mode == SubViewport.UPDATE_DISABLED, "and stops rendering when you lower the gun")
		S.scope_mode = "zoom"
		_mount("upper_rail", "carry_m4")
		gun.mods.erase("rear_sight")
		p.primary_fa.refresh()
		check(p.primary_fa.optic_node == null and WeaponDB.sight(gun).kind == "irons", "carry handle back on: iron sights")
		var carry: Node3D = p.primary_fa.viewmodel.weapon.find_child("RearSight", true, false)
		check(carry.visible, "and back on the model")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
