class_name ThrownKnife
extends Node3D
## The Ka-Bar in the air (Knife Thrower): point first by the time it gets there, it hits
## like a hard stab, then lies where it dropped until you pick it up.

const SPEED := 17.0

var item: InvItem
var player: Player
var velocity := Vector3.ZERO
var done := false
var hit_info := {}
var _t := 0.0
var _model: Node3D


static func launch(p: Player, it: InvItem) -> ThrownKnife:
	var k := ThrownKnife.new()
	k.player = p
	k.item = it
	p.get_parent().add_child(k)
	var fwd := -p.fp_camera.global_transform.basis.z
	k.global_position = p.fp_camera.global_position + fwd * 0.3
	k.velocity = (fwd + Vector3.UP * 0.05).normalized() * SPEED
	return k


func _ready() -> void:
	_model = (load(BladeDef.kabar().scene_path) as PackedScene).instantiate()
	add_child(_model)
	if ResourceLoader.exists("res://assets/audio/knife_swish.wav"):
		var ap := AudioStreamPlayer3D.new()
		ap.stream = load("res://assets/audio/knife_swish.wav")
		add_child(ap)
		ap.play()


func _physics_process(delta: float) -> void:
	if done:
		return
	_t += delta
	var from := global_position
	velocity += Vector3.DOWN * 9.8 * delta
	var to := from + velocity * delta
	var ex := player.hitbox_rids() if is_instance_valid(player) else ([] as Array[RID])
	if is_instance_valid(player):
		ex.append(player.get_rid())
	var hit := Melee.sweep(get_world_3d().direct_space_state, [[from, to]], ex)
	if hit.is_empty() and _t < 4.0:
		global_position = to
		_model.rotation.x -= delta * 26.0
		return
	done = true
	var at := to
	if not hit.is_empty():
		at = (hit.position as Vector3) + (hit.normal as Vector3) * 0.15
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		hit_info = Melee.strike(hit, "stab", BladeDef.kabar(), 1.3 * player.skills.melee_mult(), velocity.normalized(), Vector3.UP, rng)
	WorldItem.spawn(item, at, get_parent())
	queue_free()
