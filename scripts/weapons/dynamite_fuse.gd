class_name DynamiteFuse
extends Node3D
## A stick's fuse burning down: the eight pieces of fuse in the model go out one by one
## from the tip, and sparks spit at the burn point (and, on a thrown stick, a little
## flickering orange light). Whoever holds the stick says how much fuse is left
## (show_left); put it out with reset().

var model: Node3D
var _pieces: Array[Node3D] = []      ## Fuse0 (at the stick) .. Fuse7 (the tip)
var _burns: Array[Node3D] = []       ## Burn0 (the tip) .. Burn8 (the stick's end)
var _sparks: CPUParticles3D
var _light: OmniLight3D
var _t := 0.0


## Hang the fuse effects on a dynamite model.
static func attach(on: Node3D, with_light := false) -> DynamiteFuse:
	var f := DynamiteFuse.new()
	f.name = "FuseFX"
	f.model = on
	for k in 8:
		var p := on.find_child("Fuse%d" % k, true, false) as Node3D
		if p:
			f._pieces.append(p)
	for k in 9:
		var b := on.find_child("Burn%d" % k, true, false) as Node3D
		if b:
			f._burns.append(b)
	on.add_child(f)
	f._make_sparks(with_light)
	f.reset()
	return f


func _make_sparks(with_light: bool) -> void:
	_sparks = CPUParticles3D.new()
	_sparks.amount = 22
	_sparks.lifetime = 0.35
	_sparks.local_coords = false
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_sparks.emission_sphere_radius = 0.002
	_sparks.direction = Vector3.UP
	_sparks.spread = 180.0
	_sparks.initial_velocity_min = 0.35
	_sparks.initial_velocity_max = 1.1
	_sparks.gravity = Vector3(0, -5.0, 0)
	_sparks.scale_amount_min = 0.5
	_sparks.scale_amount_max = 1.0
	var q := QuadMesh.new()
	q.size = Vector2(0.007, 0.007)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = Color(1.0, 0.78, 0.35)
	m.vertex_color_use_as_albedo = true
	q.material = m
	_sparks.mesh = q
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.95, 0.7))
	ramp.set_color(1, Color(1.0, 0.35, 0.05))
	_sparks.color_ramp = ramp
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sparks)
	if with_light:
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.6, 0.25)
		_light.omni_range = 1.6
		_light.light_energy = 0.0
		_light.shadow_enabled = false
		add_child(_light)


## Set every visual and the given render layer (first or third person).
func set_layer(layer: int) -> void:
	_sparks.layers = layer


## Unlit: all the fuse there, no sparks.
func reset() -> void:
	for p in _pieces:
		p.visible = true
	_sparks.emitting = false
	if _light:
		_light.light_energy = 0.0


## `left` of `total` seconds of fuse to go: hide what's burnt, sparks at the burn point.
func show_left(left: float, total: float) -> void:
	var gone := clampf(1.0 - left / maxf(total, 0.01), 0.0, 1.0) * _pieces.size()
	var whole := int(floor(gone))
	for i in _pieces.size():
		_pieces[i].visible = i < _pieces.size() - whole        # the tip goes first
	if _burns.size() >= 2:
		var a := clampi(whole, 0, _burns.size() - 1)
		var b := clampi(whole + 1, 0, _burns.size() - 1)
		_sparks.global_position = _burns[a].global_position.lerp(_burns[b].global_position, gone - whole)
		if _light:
			_light.global_position = _sparks.global_position
	_sparks.emitting = true
	if _light:
		_t += get_process_delta_time()
		_light.light_energy = 0.55 + 0.25 * sin(_t * 47.0) * sin(_t * 13.0)
