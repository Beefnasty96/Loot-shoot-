class_name SteelTarget
extends Node3D
## A hanging steel target for long range: a plate (round, or an IPSC-style silhouette)
## on chains from a crossbar between two posts. A hit swings it back on its chains
## and it rings: the ring reaches you at the speed of sound (about 2.7 s at 1,000 yd),
## so far off you see it swing before you hear it. Bullets hit it as steel (the plate
## is AR500: rounds splash, they don't go through).
##   shape: "plate" (round, diameter_m) or "ipsc" (18 x 30 in silhouette, scaled by size_k)

const SPEED_OF_SOUND := 343.0

@export var shape := "plate"
@export var diameter_m := 0.3048          ## round plate: 12 in by default
@export var size_k := 1.0                  ## silhouette scale
@export var hang_h := 1.5                  ## crossbar height, m
@export var label := ""

var hits := 0
var _swing := 0.0                          ## radians, positive = swung back (away)
var _swing_v := 0.0
var _plate: Node3D                         ## pivots at the chains' top
var _audio: AudioStreamPlayer3D
var _mat: StandardMaterial3D
var _flash := 0.0


func _ready() -> void:
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.95, 0.95, 0.92)    # painted white, so it shows a long way off
	_mat.metallic = 0.0
	_mat.roughness = 0.7
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.22, 0.2, 0.18)
	dark.roughness = 0.8
	var w := (diameter_m if shape == "plate" else 0.457 * size_k) + 0.5
	# Posts and crossbar.
	for sx in [-w / 2.0, w / 2.0]:
		_box(Vector3(0.08, hang_h + 0.1, 0.08), Vector3(sx, (hang_h + 0.1) / 2.0, 0.0), dark, "wood")
	_box(Vector3(w + 0.1, 0.06, 0.06), Vector3(0.0, hang_h, 0.0), dark, "steel")
	# The plate on its pivot (at the crossbar).
	_plate = Node3D.new()
	_plate.position = Vector3(0.0, hang_h, 0.0)
	add_child(_plate)
	var ph: float = diameter_m if shape == "plate" else 0.762 * size_k
	var drop := 0.22                          # chain length
	for cx in [-0.08, 0.08]:
		var chain := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(0.012, drop, 0.012)
		chain.mesh = cm
		chain.material_override = dark
		chain.position = Vector3(cx * (ph / 0.3), -drop / 2.0, 0.0)
		_plate.add_child(chain)
	var body := StaticBody3D.new()
	body.set_meta("material", "steel")
	body.set_meta("shot_target", self)
	body.position = Vector3(0.0, -drop - ph / 2.0, 0.0)
	_plate.add_child(body)
	var mi := MeshInstance3D.new()
	var cs := CollisionShape3D.new()
	if shape == "plate":
		var cyl := CylinderMesh.new()
		cyl.top_radius = diameter_m / 2.0
		cyl.bottom_radius = diameter_m / 2.0
		cyl.height = 0.0127
		cyl.radial_segments = 20
		cyl.rings = 1
		mi.mesh = cyl
		mi.rotation.x = PI / 2.0
		var sh := CylinderShape3D.new()
		sh.radius = diameter_m / 2.0
		sh.height = 0.0127
		cs.shape = sh
		cs.rotation.x = PI / 2.0
	else:
		# IPSC-style: an 18 x 30 in body with a 6 in square head on top.
		var bm := BoxMesh.new()
		bm.size = Vector3(0.457 * size_k, 0.584 * size_k, 0.0127)
		mi.mesh = bm
		mi.position.y = -0.089 * size_k
		var head := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(0.152 * size_k, 0.178 * size_k, 0.0127)
		head.mesh = hm
		head.position.y = 0.292 * size_k
		head.material_override = _mat
		body.add_child(head)
		var sh := BoxShape3D.new()
		sh.size = Vector3(0.457 * size_k, 0.762 * size_k, 0.0127)
		cs.shape = sh
	mi.material_override = _mat
	body.add_child(mi)
	body.add_child(cs)
	_audio = AudioStreamPlayer3D.new()
	_audio.stream = load("res://assets/audio/steel_ring.wav") if ResourceLoader.exists("res://assets/audio/steel_ring.wav") else null
	_audio.unit_size = 80.0                 # a ringing plate carries a long way
	_audio.max_distance = 1500.0
	_audio.position = body.position
	_plate.add_child(_audio)


func _box(size: Vector3, pos: Vector3, m: Material, ballistic: String) -> void:
	var b := StaticBody3D.new()
	b.set_meta("material", ballistic)
	b.position = pos
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	b.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	add_child(b)


## A bullet struck the plate (ImpactFX calls this for colliders with meta "shot_target").
func hit(info: Dictionary) -> void:
	hits += 1
	# Swing back: harder for a heavier, faster bullet (energy-ish), capped.
	var e: float = float(info.get("deposited", 1500.0))
	_swing_v += clampf(e / 900.0, 0.4, 4.0)
	_flash = 0.12
	_mat.emission_enabled = true
	_mat.emission = Color(1.0, 0.95, 0.8)
	_mat.emission_energy_multiplier = 0.6
	# The ring arrives at the speed of sound.
	var cam := get_viewport().get_camera_3d() if get_viewport() else null
	var d := cam.global_position.distance_to(global_position) if cam else 0.0
	var delay := d / SPEED_OF_SOUND
	if _audio.stream:
		if delay < 0.02:
			_audio.play()
		else:
			get_tree().create_timer(delay).timeout.connect(func():
				if is_instance_valid(_audio):
					_audio.pitch_scale = randf_range(0.95, 1.05)
					_audio.play())


func swing() -> float:
	return _swing


func _physics_process(delta: float) -> void:
	# A pendulum on the chains, damped.
	_swing_v += (-_swing * 9.0 - _swing_v * 1.4) * delta
	_swing += _swing_v * delta
	_swing = clampf(_swing, -0.9, 1.2)
	_plate.rotation.x = -_swing
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			_mat.emission_enabled = false
