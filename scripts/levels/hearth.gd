class_name Hearth
extends Node3D
## The fire in the cabin's fireplace: a few crossed cards of flame (shaders/fire.gdshader)
## and a light that flickers. Origin in the middle of the logs, facing local +Z.

var light: OmniLight3D
var base := 1.5
var _t := 0.0


func _ready() -> void:
	var sh: Shader = load("res://shaders/fire.gdshader")
	for c: Array in [[Vector2(0.62, 0.52), Vector3(0, 0.23, 0.0), 0.0], [Vector2(0.50, 0.40), Vector3(0.05, 0.18, 0.10), 14.0], [Vector2(0.50, 0.44), Vector3(-0.05, 0.20, -0.08), -16.0]]:
		var q := QuadMesh.new()
		q.size = c[0]
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("seed", c[2] * 0.37 + 1.0)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = m
		mi.position = c[1]
		mi.rotation_degrees.y = c[2]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 30.0
		add_child(mi)
	light = OmniLight3D.new()
	light.position = Vector3(0, 0.35, 0.62)
	light.light_color = Color(1.0, 0.56, 0.24)
	light.light_energy = base
	light.omni_range = 4.2
	light.omni_attenuation = 1.2
	add_child(light)


func _process(d: float) -> void:
	_t += d
	light.light_energy = base * (0.88 + 0.10 * sin(_t * 9.1) * sin(_t * 3.7) + 0.07 * sin(_t * 17.3 + 1.0))
