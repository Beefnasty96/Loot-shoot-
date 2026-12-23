class_name BreakerPanel
extends Node3D
## The building's breaker panel (Fuse Box): a grey steel door in a wall somewhere inside.
## A throws the main: every light in the place goes out, and stays out.

var level: Node
var thrown := false


func _ready() -> void:
	add_to_group("interactable")
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.42, 0.45, 0.46)
	steel.metallic = 0.4
	steel.roughness = 0.5
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.12, 0.13, 0.14)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.8, 0.65, 0.1)
	for p: Array in [[Vector3(0.4, 0.62, 0.05), Vector3(0, 0, 0.025), steel], [Vector3(0.35, 0.57, 0.012), Vector3(0, 0, 0.055), steel],
			[Vector3(0.02, 0.07, 0.012), Vector3(0.14, 0, 0.066), dark], [Vector3(0.12, 0.09, 0.003), Vector3(-0.05, 0.16, 0.063), red]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = p[0]
		mi.mesh = bm
		mi.position = p[1]
		mi.material_override = p[2]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	Interact.zone(self, Vector3(0.44, 0.66, 0.1), Vector3(0, 0, 0.04))


func interact_point() -> Vector3:
	return global_position - Vector3(0, 0.4, 0)


func prompt() -> String:
	return "The breakers are off" if thrown else "A: throw the main breaker"


func use(p: Player) -> void:
	if thrown:
		return
	thrown = true
	if ResourceLoader.exists("res://assets/audio/bolt_release.wav"):
		var ap := AudioStreamPlayer3D.new()
		ap.stream = load("res://assets/audio/bolt_release.wav")
		ap.pitch_scale = 0.6
		ap.unit_size = 5.0
		add_child(ap)
		ap.play()
	if level and level.has_method("kill_lights"):
		level.kill_lights()
	p._med_note("Lights out")
