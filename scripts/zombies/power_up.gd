class_name PowerUp
extends Area3D
## Something one of the dead dropped (Zombies mode): walk over it. It turns slowly,
## blinks for its last few seconds and then it's gone.
##   max_ammo       every gun and magazine you carry, full
##   insta_kill     for 30 s anything that hits them kills them
##   double_points  for 30 s points come in twice as fast
##   nuke           every one of them that's up goes down, +400
##   carpenter      every board back on every barricade, +200

const KINDS := {
	max_ammo = {name = "MAX AMMO", colour = Color(0.35, 0.9, 0.4)},
	insta_kill = {name = "INSTA-KILL", colour = Color(1.0, 0.3, 0.25)},
	double_points = {name = "DOUBLE POINTS", colour = Color(1.0, 0.85, 0.3)},
	nuke = {name = "NUKE", colour = Color(1.0, 0.55, 0.15)},
	carpenter = {name = "CARPENTER", colour = Color(0.45, 0.7, 1.0)},
}
const LIFE := 26.0

var kind := "max_ammo"
var run: ZombieRun
var left := LIFE
var _mesh: MeshInstance3D


func _ready() -> void:
	add_to_group("power_up")
	collision_layer = 0
	collision_mask = 2            # people: the player's capsule
	monitoring = true
	var cs := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.75
	cs.shape = shape
	cs.position = Vector3(0, 0.9, 0)
	add_child(cs)
	var c: Color = KINDS[kind].colour
	var glow := StandardMaterial3D.new()
	glow.albedo_color = c
	glow.emission_enabled = true
	glow.emission = c
	glow.emission_energy_multiplier = 2.5
	_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.26, 0.26, 0.26)
	_mesh.mesh = bm
	_mesh.material_override = glow
	_mesh.position = Vector3(0, 1.0, 0)
	_mesh.rotation = Vector3(0.6, 0.0, 0.6)
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	var l := Label3D.new()
	l.text = KINDS[kind].name
	l.font_size = 36
	l.outline_size = 10
	l.pixel_size = 0.0022
	l.modulate = c.lightened(0.3)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = Vector3(0, 1.4, 0)
	add_child(l)
	body_entered.connect(_on_body)


func _on_body(b: Node) -> void:
	if b.is_in_group("player"):
		take(b)


func take(_p: Node = null) -> void:
	if left <= 0.0:
		return
	left = 0.0
	if run:
		run.collect(kind)
	queue_free()


func _process(delta: float) -> void:
	left -= delta
	_mesh.rotation.y += delta * 2.2
	visible = left > 6.0 or fmod(left, 0.5) > 0.2
	if left <= 0.0:
		queue_free()
