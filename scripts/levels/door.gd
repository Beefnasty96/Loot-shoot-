class_name Door
extends Node3D
## A hinged door: A opens/closes it, it swings away from whoever opens it, and
## people (the AI later) can open it on the way through. The panel is a moving
## body, so it blocks you and bullets go through it by its ballistic material
## (hollow-core interior door or solid exterior door).
##
## Breaking: wood doors give way after a lot of gunfire (each hit takes the square
## root of its energy off HP: a hollow-core door takes ~30 pistol rounds, ~16 rifle,
## ~5 buckshot shells; a solid one ~2.5x that). Steel doors shrug bullets off. A blast
## (Explosion) breaks a wood door close by; only a charge on it takes a steel door down.
## Broken, the panel comes apart into falling pieces (steel: comes off whole) and the
## doorway's open for good.

const SWING_SPEED := 2.6        ## rad/s
const LAYER := 32               ## Physics layer 6: doors. Bullets, people and melee include it.
const OPEN_ANGLE := deg_to_rad(95.0)

var width := 0.76
var height := 2.03
var thickness := 0.035
var ballistic := "hollow_door"
var color := Color(0.93, 0.91, 0.86)
var is_open := false
var label := "door"
var health := -1.0             ## HP left against gunfire (set from the ballistic material).
var broken := false
var opened_by: Node               ## Whoever opened it last (Booby Trap: not you).
signal broke(door: Door)

## HP against gunfire (sqrt(J) per hit) and the weight of the panel, by material.
const HP := {hollow_door = 700.0, solid_door = 1800.0, steel_door = INF}
const MASS_KG := {hollow_door = 11.0, solid_door = 30.0, steel_door = 42.0}
const DEBRIS_LAYER := 8        ## loose debris: the world and other debris, not people or bullets

var _angle := 0.0
var _target := 0.0
var _hinge: Node3D
var _panel: AnimatableBody3D


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("door")
	_hinge = Node3D.new()
	_hinge.position = Vector3(-width / 2.0, 0.0, 0.0)   # hinge on the local -X edge
	add_child(_hinge)
	_panel = AnimatableBody3D.new()
	_panel.sync_to_physics = false
	_panel.set_meta("material", ballistic)
	_panel.set_meta("door", self)        # ImpactFX tells the door about bullet hits
	_panel.collision_layer = LAYER     # its own layer so the navmesh bake ignores doors (AI opens them)
	_panel.collision_mask = 0
	_panel.position = Vector3(width / 2.0, height / 2.0, 0.0)
	_hinge.add_child(_panel)
	var shape := BoxShape3D.new()
	shape.size = Vector3(width - 0.01, height - 0.01, thickness)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	_panel.add_child(cs)
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = shape.size
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.6
	mi.material_override = m
	_panel.add_child(mi)
	# Brass knob, both sides.
	var knob_m := StandardMaterial3D.new()
	knob_m.albedo_color = Color(0.78, 0.62, 0.25)
	knob_m.metallic = 0.8
	knob_m.roughness = 0.35
	for side in [-1.0, 1.0]:
		var k := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.028
		sm.height = 0.05
		sm.radial_segments = 10      # the default 64 x 32 is ~4,000 triangles per knob
		sm.rings = 5
		k.mesh = sm
		k.material_override = knob_m
		k.position = Vector3(width / 2.0 - 0.07, -height / 2.0 + 0.92, side * (thickness / 2.0 + 0.03))
		# A knob's a speck past 12 m: stop drawing it there (two draw calls a door).
		k.visibility_range_end = 12.0
		k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		k.visibility_range_end_margin = 1.0
		_panel.add_child(k)
	_angle = OPEN_ANGLE * (1.0 if is_open else 0.0)
	_target = _angle
	_hinge.rotation.y = _angle
	if health < 0.0:
		health = float(HP.get(ballistic, HP.hollow_door))
	_panel_material = m


var _panel_material: StandardMaterial3D
var _pieces: Array[RigidBody3D] = []
var _settle := -1.0


func _physics_process(delta: float) -> void:
	if _settle >= 0.0:
		_settle -= delta
		if _settle < 0.0:
			for p in _pieces:          # they've landed: stop simulating them, they stay where they lie
				if is_instance_valid(p):
					p.freeze = true
	if broken or is_equal_approx(_angle, _target):
		return
	_angle = move_toward(_angle, _target, SWING_SPEED * delta)
	_hinge.rotation.y = _angle


## The panel (null once it's broken).
func panel() -> AnimatableBody3D:
	return _panel if is_instance_valid(_panel) and not broken else null


## A bullet hit the panel (ImpactFX). Steel doors don't care.
func bullet_hit(info: Dictionary) -> void:
	if broken or ballistic == "steel_door":
		return
	health -= sqrt(maxf(float(info.get("energy_in", 0.0)), 0.0))
	# Master Key: a shotgun right up against a wood door has it down in two shells.
	var a := info.get("ammo") as AmmoType
	var p := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	if a and a.caliber == "12 gauge" and float(info.get("distance", 99.0)) < 3.0 and p and p.perks.has("master_key") and info.get("shooter") == p.get_rid():
		health -= float(HP.get(ballistic, HP.hollow_door)) * 0.52 / maxf(1.0, a.pellets * 0.75)
	if health <= 0.0:
		break_apart(info.get("direction", Vector3.ZERO), 0.5)


## A blast at `from`. strength 1 = enough to blow a wood door apart; less weakens it.
## A steel door only goes to a charge stuck on it (`on_it`).
func blast(from: Vector3, strength: float, on_it := false) -> void:
	if broken:
		return
	var steel := ballistic == "steel_door"
	if steel and not on_it:
		return
	var dir := global_position + Vector3(0.0, height / 2.0, 0.0) - from
	if strength >= 1.0 or on_it:
		break_apart(dir, clampf(strength, 1.0, 4.0))
	elif not steel and strength > 0.05:
		health -= float(HP.get(ballistic, HP.hollow_door)) * strength * 0.6
		if health <= 0.0:
			break_apart(dir, 1.0)


## It's done for: the panel comes apart (wood) or off its hinges (steel), flung along
## `dir` (force ~0.5 shot apart .. 4 a charge on it). The doorway stays open.
func break_apart(dir: Vector3, force: float) -> void:
	if broken or not is_instance_valid(_panel):
		return
	broken = true
	is_open = true
	remove_from_group("interactable")
	remove_from_group("door")
	var xf := _panel.global_transform
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length() < 0.01:
		flat = xf.basis.z
	flat = flat.normalized()
	var size := Vector3(width - 0.01, height - 0.01, thickness)
	var kg := float(MASS_KG.get(ballistic, MASS_KG.hollow_door)) * width * height / (0.76 * 2.03)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(global_position)
	if ballistic == "steel_door":
		# A hollow metal door doesn't splinter: it comes off whole, bent a little.
		_add_piece(xf, size, kg, flat * force * 1.4 + Vector3.UP * force * 0.4, rng, 2.0)
	else:
		# Wood: ragged pieces (two across, four or five up, cut at random) and a few splinters.
		var rows := 4 + rng.randi() % 2
		var cuts_y: Array[float] = [-size.y / 2.0]
		for i in range(1, rows):
			cuts_y.append(-size.y / 2.0 + size.y * (float(i) + rng.randf_range(-0.3, 0.3)) / rows)
		cuts_y.append(size.y / 2.0)
		for r in rows:
			var cut_x := rng.randf_range(-0.15, 0.15) * size.x
			for c in 2:
				var x0 := -size.x / 2.0 if c == 0 else cut_x
				var x1 := cut_x if c == 0 else size.x / 2.0
				var ps := Vector3(x1 - x0, cuts_y[r + 1] - cuts_y[r], size.z)
				var local := Vector3((x0 + x1) / 2.0, (cuts_y[r] + cuts_y[r + 1]) / 2.0, 0.0)
				var pxf := Transform3D(xf.basis, xf * local)
				var share := (ps.x * ps.y) / (size.x * size.y)
				var v := flat * force * rng.randf_range(1.2, 3.0) + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0.0, 1.2) * force, rng.randf_range(-0.6, 0.6))
				_add_piece(pxf, ps, kg * share, v, rng, 5.0 * force)
		for i in 6:
			var ss := Vector3(rng.randf_range(0.02, 0.05), rng.randf_range(0.15, 0.4), size.z * 0.6)
			var local := Vector3(rng.randf_range(-0.4, 0.4) * size.x, rng.randf_range(-0.4, 0.4) * size.y, 0.0)
			_add_piece(Transform3D(xf.basis.rotated(xf.basis.z.normalized(), rng.randf_range(-1.0, 1.0)), xf * local), ss, 0.08,
				flat * force * rng.randf_range(2.0, 5.0) + Vector3.UP * rng.randf_range(0.5, 2.0), rng, 12.0)
	_play_break(xf.origin)
	_panel.queue_free()
	_settle = 8.0
	broke.emit(self)
	if is_inside_tree():
		get_tree().call_group("player", "door_broke", self)


func _add_piece(xf: Transform3D, size: Vector3, kg: float, vel: Vector3, rng: RandomNumberGenerator, spin: float) -> void:
	var b := RigidBody3D.new()
	b.collision_layer = DEBRIS_LAYER
	b.collision_mask = 1 | DEBRIS_LAYER
	b.mass = maxf(kg, 0.05)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(maxf(size.x, 0.02), maxf(size.y, 0.02), maxf(size.z, 0.01))
	cs.shape = bs
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = bs.size
	mi.mesh = bm
	mi.material_override = _panel_material
	b.add_child(mi)
	b.set_meta("material", ballistic)
	get_parent().add_child(b)
	b.global_transform = xf
	b.linear_velocity = vel
	b.angular_velocity = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * spin
	_pieces.append(b)


func _play_break(at: Vector3) -> void:
	var key := "door_break_steel" if ballistic == "steel_door" else "door_break"
	var path := "res://assets/audio/%s.wav" % key
	if not ResourceLoader.exists(path):
		return
	var ap := AudioStreamPlayer3D.new()
	ap.stream = load(path)
	ap.unit_size = 6.0
	ap.max_distance = 60.0
	get_parent().add_child(ap)
	ap.global_position = at
	ap.finished.connect(ap.queue_free)
	ap.play()


## How far off a hostile hears you open or close a door: standing, and crouched (easing
## it). With the Slow Hands perk a crouched one makes no sound at all.
const HEARD := 7.0
const HEARD_CROUCHED := 3.0
static var _swing_sounds := {}
var _audio: AudioStreamPlayer3D


## The latch and hinges, louder or softer (dB).
func _play_swing(opening: bool, db: float) -> void:
	var key := "door_open" if opening else "door_close"
	if not _swing_sounds.has(key):
		var path := "res://assets/audio/%s.wav" % key
		_swing_sounds[key] = load(path) if ResourceLoader.exists(path) else null
	if _swing_sounds[key] == null or not is_inside_tree():
		return
	if _audio == null:
		_audio = AudioStreamPlayer3D.new()
		_audio.unit_size = 4.0
		_audio.max_distance = 25.0
		_audio.position = Vector3(0, 1.0, 0)
		add_child(_audio)
	_audio.stream = _swing_sounds[key]
	_audio.volume_db = db
	_audio.pitch_scale = randf_range(0.94, 1.06)
	_audio.play()


## Open away from `from` (world position), or close.
func toggle(from: Vector3) -> void:
	if broken:
		return
	if is_open:
		close()
	else:
		open_from(from)


func open_from(from: Vector3) -> void:
	var local := to_local(from)
	# Swing away from the person: they stand on +Z -> door swings to -Z.
	_target = OPEN_ANGLE if local.z > 0.0 else -OPEN_ANGLE   # +angle swings the panel toward -Z
	is_open = true


func close() -> void:
	_target = 0.0
	is_open = false


## Middle of the doorway (for AI paths and interaction distance).
func interact_point() -> Vector3:
	return global_transform * Vector3(0.0, 1.0, 0.0)


func prompt() -> String:
	var base := "A: %s %s" % ["close" if is_open else "open", label]
	var p := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	if p and p.has_method("charge_prompt"):
		var extra: String = p.charge_prompt(self)
		if extra != "":
			return base + "     " + extra
	return base


func use(user: Node3D) -> void:
	if broken:
		return
	var easy: bool = "crouching" in user and user.crouching
	var pk = user.get("perks")
	toggle(user.global_position)
	opened_by = user
	if is_open and pk is Perks and pk.has("read_the_room") and user.get("senses"):
		user.senses.door_opened(interact_point())        # Read the Room
	if easy and pk is Perks and pk.has("slow_hands"):
		return
	_play_swing(is_open, -10.0 if easy else 0.0)
	get_tree().call_group("enemy", "hear_noise", interact_point(), HEARD_CROUCHED if easy else HEARD)
