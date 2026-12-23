class_name ThrownDynamite
extends ThrownGrenade
## A lit stick of dynamite in flight or lying where it landed, the fuse spitting sparks
## and burning down (you can see how long it has, and hear it), tumbling end over end.
## Then: 0.19 kg C4-equivalent, no fragments, the deep bang of dynamite. Like a grenade
## it's in the "grenade" group: the AI runs from it, and with Return to Sender you can
## throw it back.

const DYN_MODEL := "res://assets/weapons/dynamite/dynamite.glb"
const KG_DYN := 0.19                  ## C4-equivalent (a 190 g stick, ~0.25 kg TNT)

var total := 6.0                       ## the whole fuse (for how much of it is drawn)
var _fx: DynamiteFuse
var _sizzle: AudioStreamPlayer3D


## Throw one: from `at` with `vel`, `fuse_left` s of a `fuse_total` s fuse to go.
static func toss(parent: Node, at: Vector3, vel: Vector3, by: Node, fuse_left: float, fuse_total := 6.0) -> ThrownDynamite:
	var g := ThrownDynamite.new()
	g.thrower = by
	g.fuse = fuse_left
	g.total = maxf(fuse_total, fuse_left)
	if by is PhysicsBody3D:
		g.add_collision_exception_with(by)
	parent.add_child(g)
	g.global_position = at
	g.linear_velocity = vel
	# End over end, about the stick's middle.
	var side := vel.cross(Vector3.UP).normalized() if Vector2(vel.x, vel.z).length() > 0.1 else Vector3.RIGHT
	g.angular_velocity = side * randf_range(-9.0, -5.0) + Vector3(0, randf_range(-2, 2), 0)
	return g


func _init() -> void:
	model_path = DYN_MODEL
	kg = KG_DYN
	fragments = 0
	bang = "dynamite_blast"


func _ready() -> void:
	super._ready()
	mass = 0.19
	(physics_material_override as PhysicsMaterial).bounce = 0.15      # paper and sawdust: it doesn't bounce much


func _shape() -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.016
	sh.height = 0.2
	cs.shape = sh
	return cs


func _dress(model: Node3D) -> void:
	_fx = DynamiteFuse.attach(model, true)
	_sizzle = AudioStreamPlayer3D.new()
	_sizzle.unit_size = 2.0
	_sizzle.max_distance = 18.0
	if ResourceLoader.exists("res://assets/audio/fuse_sizzle.wav"):
		_sizzle.stream = load("res://assets/audio/fuse_sizzle.wav")
		_sizzle.finished.connect(func(): if not gone: _sizzle.play())
		_sizzle.autoplay = true
	add_child(_sizzle)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not gone and _fx:
		_fx.show_left(fuse, total)
