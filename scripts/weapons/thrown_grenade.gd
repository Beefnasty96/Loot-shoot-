class_name ThrownGrenade
extends RigidBody3D
## A live M67 in flight or rolling about: thrown from your hand (GrenadeHand), spoon
## flung off as it leaves, the fuze burning 4-5 s (the M213's 4-5.5 s), bouncing off
## walls, doors and people (clunk), then it goes: Explosion with 6.5 oz of Comp B
## (~C4-equivalent 0.18 kg) and ~2000 fragments, the bang of a frag.

const MODEL := "res://assets/weapons/m67/m67.glb"
const RADIUS := 0.032
const KG_EXPLOSIVE := 0.18
const FRAGMENTS := 2000

## What it is (ThrownDynamite changes these).
var model_path := MODEL
var kg := KG_EXPLOSIVE
var fragments := FRAGMENTS
var bang := "frag_blast"

var fuse := 4.5
var thrower: Node
var gone := false
var _audio: AudioStreamPlayer3D
var _bounce: AudioStream
var _last_bounce := 0.0
var _t := 0.0


## Throw one: from `at` with `vel` (m/s), fuse already burning `burnt` seconds.
static func throw_from(parent: Node, at: Vector3, vel: Vector3, by: Node, burnt := 0.0) -> ThrownGrenade:
	var g := ThrownGrenade.new()
	g.thrower = by
	g.fuse = randf_range(4.0, 5.0) - burnt
	if by is PhysicsBody3D:
		g.add_collision_exception_with(by)      # not off your own body as it leaves your hand
	parent.add_child(g)
	g.global_position = at
	g.linear_velocity = vel
	g.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-4, 4), randf_range(-8, 8))
	g._fling_spoon(vel)
	return g


func _ready() -> void:
	add_to_group("grenade")
	mass = 0.4
	collision_layer = 8                 # debris: the world, not bullets
	collision_mask = 1 | 2 | 8 | 32     # world, people, debris, doors
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 2
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.3
	pm.friction = 0.7
	physics_material_override = pm
	linear_damp = 0.05
	angular_damp = 1.2
	add_child(_shape())
	var model: Node3D = (load(model_path) as PackedScene).instantiate()
	add_child(model)
	for n in ["Pin", "Spoon"]:
		var c := model.find_child(n, true, false) as Node3D
		if c:
			c.visible = false
	_dress(model)
	_audio = AudioStreamPlayer3D.new()
	_audio.unit_size = 3.0
	_audio.max_distance = 40.0
	add_child(_audio)
	if ResourceLoader.exists("res://assets/audio/grenade_bounce.wav"):
		_bounce = load("res://assets/audio/grenade_bounce.wav")
	body_entered.connect(_on_hit)


func _shape() -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = RADIUS
	cs.shape = sh
	return cs


## The model's in (ThrownDynamite: its fuse and sparks).
func _dress(_model: Node3D) -> void:
	pass


## The spoon flies off as it leaves the hand (ping).
func _fling_spoon(vel: Vector3) -> void:
	var model: Node3D = (load(MODEL) as PackedScene).instantiate()
	var spoon := model.find_child("Spoon", true, false) as Node3D
	if spoon == null:
		model.free()
		return
	var b := RigidBody3D.new()
	b.mass = 0.02
	b.collision_layer = 8
	b.collision_mask = 1 | 8
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.012, 0.08, 0.013)
	cs.shape = bs
	b.add_child(cs)
	spoon.owner = null
	spoon.get_parent().remove_child(spoon)
	b.add_child(spoon)
	model.free()
	get_parent().add_child(b)
	b.global_position = global_position + Vector3(-0.03, 0.02, 0.0)
	b.linear_velocity = vel * 0.5 + Vector3(randf_range(-1.5, 1.5), 2.0, randf_range(-1.5, 1.5))
	b.angular_velocity = Vector3(randf_range(-20, 20), randf_range(-20, 20), randf_range(-20, 20))
	if ResourceLoader.exists("res://assets/audio/grenade_spoon.wav"):
		var ap := AudioStreamPlayer3D.new()
		ap.stream = load("res://assets/audio/grenade_spoon.wav")
		ap.unit_size = 2.0
		b.add_child(ap)
		ap.play()
	var tm := b.get_tree().create_timer(20.0)
	tm.timeout.connect(func(): if is_instance_valid(b): b.queue_free())


func _on_hit(_body: Node) -> void:
	if _bounce and _t - _last_bounce > 0.12 and linear_velocity.length() > 0.8:
		_last_bounce = _t
		_audio.stream = _bounce
		_audio.volume_db = linear_to_db(clampf(linear_velocity.length() / 8.0, 0.15, 1.0))
		_audio.play()


func _physics_process(delta: float) -> void:
	if gone:
		return
	_t += delta
	fuse -= delta
	if fuse <= 0.0:
		explode()


## Return to Sender: grabbed off the floor and slung straight back where you're looking.
func prompt() -> String:
	return "A: THROW IT BACK"


func use(p: Player) -> void:
	if gone:
		return
	var cam := p.fp_camera
	var fwd := -cam.global_transform.basis.z
	if thrower is PhysicsBody3D and is_instance_valid(thrower):
		remove_collision_exception_with(thrower)
	thrower = p
	add_collision_exception_with(p)
	global_position = cam.global_position + fwd * 0.4
	linear_velocity = (fwd + Vector3.UP * 0.2).normalized() * GrenadeHand.OVERHAND
	angular_velocity = Vector3(randf_range(-8, 8), randf_range(-4, 4), randf_range(-8, 8))
	fuse = maxf(fuse, 1.1)              # enough to get there
	p._med_note("Return to sender!")


func explode() -> void:
	if gone:
		return
	gone = true
	var root := get_tree().current_scene if get_tree().current_scene else get_parent()
	Explosion.detonate(root, global_position + Vector3(0.0, RADIUS, 0.0), Vector3.UP, kg, null, fragments, bang, thrower if is_instance_valid(thrower) else null)
	queue_free()
