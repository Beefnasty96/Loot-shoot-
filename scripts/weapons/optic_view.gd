class_name OpticView
extends Node
## What you see through the optic on the gun in your hands.
##  - Red dot / holographic: the reticle shader goes on the sight's glass ("Lens").
##  - Magnified scope, Settings.scope_mode "zoom" (default): the camera zooms to the
##    scope's magnification (Player.ads_fov) and this draws the scope's shadow and
##    reticle over the screen; once the scope is fully up the gun model is hidden so
##    it can't block the picture.
##  - Magnified scope, "pip": a second camera renders the scope's true field of view
##    into a small texture shown on the eyepiece ("Ocular"); the main view stays at
##    the normal aiming zoom. Only renders while you're aiming.
##  - Peep iron sights (rig.view.peep: the MP5's drum): aimed in first person, the drum
##    is drawn as the big curved shape it is that close to your eye, with the
##    hole round the rear sight's spot on screen, sized so the front ring nearly fills
##    it ("ring in ring"). The sharp 3D drum is hidden while it's up.

const PIP_PX := 384
const KINDS := {dot = 0, holo = 1, chevron = 2}

var player: Player
var scoped := false                   ## zoom mode: scope picture fully up, gun model hidden

var _optic: Node3D
var _lens: MeshInstance3D
var _ocular: MeshInstance3D
var _lens_mat: ShaderMaterial
var _ocular_mat: ShaderMaterial
var _overlay: ColorRect
var _peep: ColorRect
var _peep_hidden: Node3D              ## the drum we hid while the peep picture is up
var _vp: SubViewport
var _cam: Camera3D


func _ready() -> void:
	_lens_mat = ShaderMaterial.new()
	_lens_mat.shader = load("res://shaders/reticle_lens.gdshader")
	_ocular_mat = ShaderMaterial.new()
	_ocular_mat.shader = load("res://shaders/scope_ocular.gdshader")

	var layer := CanvasLayer.new()
	layer.layer = -1                  # over the 3D view, under the HUD
	add_child(layer)
	_overlay = ColorRect.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/scope_overlay.gdshader")
	_overlay.material = m
	_overlay.visible = false
	layer.add_child(_overlay)
	_peep = ColorRect.new()
	_peep.set_anchors_preset(Control.PRESET_FULL_RECT)
	_peep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pm := ShaderMaterial.new()
	pm.shader = load("res://shaders/peep_overlay.gdshader")
	_peep.material = pm
	_peep.visible = false
	layer.add_child(_peep)

	_vp = SubViewport.new()
	_vp.size = Vector2i(PIP_PX, PIP_PX)
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	add_child(_vp)
	_cam = Camera3D.new()
	_cam.cull_mask = 0xFFFFF & ~Viewmodel.LAYER & ~Player.PLAYER_MODEL_LAYER
	_cam.near = 0.1
	_vp.add_child(_cam)
	_ocular_mat.set_shader_parameter("view", _vp.get_texture())
	_ocular_mat.set_shader_parameter("view_px", float(PIP_PX))


func _process(_delta: float) -> void:
	var fa: Firearm = player.firearm if player else null
	var drawn: bool = player != null and (player.active_weapon == "pistol" or player.active_weapon == "rifle")
	var s: Dictionary = fa.sight if fa and drawn else {}
	var optic: Node3D = fa.optic_node if fa and drawn and is_instance_valid(fa.optic_node) else null
	if optic != _optic:
		_bind(optic, s)
	var k: float = fa.viewmodel.aim_amount() if fa and drawn and fa.viewmodel else 0.0
	var first: bool = player != null and player.fp_camera.current
	var magnified: bool = optic != null and float(s.get("magnification", 1.0)) > 1.01 and first
	var pip: bool = magnified and Settings.scope_mode == "pip"
	var zoom: bool = magnified and not pip

	if _lens and is_instance_valid(_lens):
		var h := _overlay.get_viewport_rect().size.y
		_lens_mat.set_shader_parameter("px_moa", 2.0 * tan(deg_to_rad(player.fp_camera.fov) * 0.5) / h * 3437.75)

	# Zoom mode overlay.
	var fade := smoothstep(0.75, 0.97, k) if zoom else 0.0
	_overlay.visible = fade > 0.0
	if _overlay.visible:
		var size := _overlay.get_viewport_rect().size
		var half_tan := tan(deg_to_rad(player.fp_camera.fov) * 0.5)
		var mat := _overlay.material as ShaderMaterial
		mat.set_shader_parameter("size", size)
		mat.set_shader_parameter("moa_per_px", 2.0 * half_tan / size.y * 3437.75)
		mat.set_shader_parameter("radius", tan(deg_to_rad(float(s.fov)) * 0.5) / half_tan)
		mat.set_shader_parameter("fade", fade)
	var hide := zoom and k > 0.95
	if hide != scoped:
		scoped = hide
		if scoped:
			player.fp_camera.cull_mask &= ~Viewmodel.LAYER
		else:
			player.fp_camera.cull_mask |= Viewmodel.LAYER

	_update_peep(fa, s, k, first and drawn)

	# Picture-in-picture.
	if _ocular:
		_ocular.material_override = _ocular_mat if pip else null
	if pip and k > 0.05:
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_cam.global_transform = player.fp_camera.global_transform
		_cam.far = player.fp_camera.far
		_cam.fov = float(s.fov)
	else:
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _update_peep(fa: Firearm, s: Dictionary, k: float, active: bool) -> void:
	var on: bool = active and fa != null and fa.viewmodel != null and s.get("kind", "") == "irons" \
		and bool(fa.rig.get("view", {}).get("peep", false))
	var front: Node3D = null
	var rear: Node3D = null
	if on and is_instance_valid(fa.viewmodel.weapon):
		front = fa.viewmodel.weapon.find_child("SightFront", true, false) as Node3D
		rear = fa.viewmodel.weapon.find_child("SightRear", true, false) as Node3D
	var fade := smoothstep(0.7, 0.95, k) if front and rear else 0.0
	_peep.visible = fade > 0.0
	var drum: Node3D = null
	if _peep.visible:
		var cam := player.fp_camera
		var c := cam.unproject_position(rear.global_position)
		var f := cam.unproject_position(front.global_position)
		var top := cam.unproject_position(front.global_position + front.global_transform.basis.y * float(fa.rig.view.get("hood_r", 0.01)))
		var mat := _peep.material as ShaderMaterial
		mat.set_shader_parameter("size", _peep.get_viewport_rect().size)
		mat.set_shader_parameter("center", c)
		mat.set_shader_parameter("ra", maxf(4.0, f.distance_to(top) / 0.85))   # the ring fills 85% of the hole
		mat.set_shader_parameter("fade", fade)
		if fade > 0.6:
			drum = fa.viewmodel.weapon.find_child("RearSight", true, false) as Node3D
	if drum != _peep_hidden:
		if is_instance_valid(_peep_hidden):
			_peep_hidden.visible = true
		_peep_hidden = drum
		if drum:
			drum.visible = false


func _bind(optic: Node3D, s: Dictionary) -> void:
	if _lens and is_instance_valid(_lens):
		_lens.material_override = null
	if _ocular and is_instance_valid(_ocular):
		_ocular.material_override = null
	_optic = optic
	_lens = null
	_ocular = null
	if optic == null:
		return
	var ret: Dictionary = s.get("reticle", {})
	var kind: int = KINDS.get(ret.get("kind", "dot"), 0)
	var col: Color = ret.get("color", Color(1.0, 0.12, 0.08))
	_ocular = optic.find_child("Ocular", true, false) as MeshInstance3D
	if float(s.get("magnification", 1.0)) <= 1.01:
		_lens = optic.find_child("Lens", true, false) as MeshInstance3D
		if _lens:
			_lens_mat.set_shader_parameter("kind", kind)
			_lens_mat.set_shader_parameter("color", col)
			_lens_mat.set_shader_parameter("dot_moa", float(ret.get("moa", 2.0)))
			_lens_mat.set_shader_parameter("ring_moa", float(ret.get("ring", 34.0)))
			_lens.material_override = _lens_mat
	var om := _overlay.material as ShaderMaterial
	om.set_shader_parameter("kind", kind)
	om.set_shader_parameter("color", col)
	om.set_shader_parameter("dot_moa", float(ret.get("moa", 2.0)))
	if _ocular:
		var box := _ocular.get_aabb()
		_ocular_mat.set_shader_parameter("center", box.get_center())
		_ocular_mat.set_shader_parameter("radius", maxf(box.size.x, box.size.y) * 0.5)
		_ocular_mat.set_shader_parameter("fov_moa", float(s.get("fov", 7.0)) * 60.0)
		_ocular_mat.set_shader_parameter("kind", kind)
		_ocular_mat.set_shader_parameter("color", col)
		_ocular_mat.set_shader_parameter("dot_moa", float(ret.get("moa", 2.0)))
