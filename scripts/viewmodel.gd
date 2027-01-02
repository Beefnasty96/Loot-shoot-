class_name Viewmodel
extends Node3D
## First-person arms + weapon, parented to the first-person camera. One per gun
## slot (the Firearm that runs it builds it); poses come from the gun's rig.view
## (WeaponDB): hip/aim/sprint, look sway, walk bob, recoil, reload tilt, and
## pulling the gun back when you stand close to a wall.

const LAYER := 4                      ## Render layer 3: seen only by the first-person camera.
const WALL_CHECK := 0.6               ## Metres ahead of the eye to look for walls.

var weapon_scene: PackedScene = preload("res://assets/weapons/m1911/m1911.glb")
var arms_scene: PackedScene = preload("res://assets/viewmodels/arms/arms.glb")
## Poses (WeaponDB.RIG_DEFAULTS.view): hip, hip_rot, aim (puts the sight line on the eye), sprint, sprint_rot, ...
var pose: Dictionary = WeaponDB.RIG_DEFAULTS.view

var player: Player
var firearm: Firearm
var weapon: Node3D
var arms: Node3D

var _aim := 0.0
var _sprint := 0.0
var _wall := 0.0
var _sway_rot := Vector2.ZERO
var _last_yaw := 0.0
var _last_pitch := 0.0
var _bob_t := 0.0
var _kick := 0.0         ## Recoil impulse, decays quickly.
var _kick_vel := 0.0
var _peeps: Array[Node] = []        ## Rear peep apertures (the SCAR's): you look straight through them on the sights.
var _skel: Skeleton3D             ## The arms' skeleton (the left arm rides the pump).
var _left_bone := -1
var _right_bone := -1                ## (the right arm works a bolt)


func _ready() -> void:
	weapon = weapon_scene.instantiate()
	arms = arms_scene.instantiate()
	add_child(weapon)
	add_child(arms)
	_prepare(self)
	_peeps = weapon.find_children("Peep", "", true, false)
	position = pose.hip
	var sk := arms.find_children("*", "Skeleton3D", true, false)
	if not sk.is_empty():
		_skel = sk[0]
		_left_bone = _skel.find_bone("Forearm.L")
		_right_bone = _skel.find_bone("Forearm.R")
	if player:
		_last_yaw = player.rotation.y
		_last_pitch = player.pitch


func _prepare(node: Node) -> void:
	for child in node.get_children():
		if child is GeometryInstance3D:
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			child.layers = LAYER
		_prepare(child)


func _process(delta: float) -> void:
	if player == null or not visible:
		return

	# Smoothly blend between poses.
	# Aim speed from the gun's ergonomics (grips, sights, a heavy can on the front).
	var st: Dictionary = firearm.stats if firearm else {}
	var aim_rate := 6.0 * (0.6 + float(st.get("ergo", 60.0)) / 100.0 * 0.7) * float(st.get("ads", 1.0)) * (1.25 if player.moves.funnel_t > 0.0 else 1.0) \
		* (player.perks.pick("quick_shoulder", 1.2, 1.0) if player.active_weapon == "rifle" else 1.0)
	_aim = move_toward(_aim, 1.0 if player.aiming else 0.0, delta * aim_rate)
	_sprint = move_toward(_sprint, 1.0 if (player.sprinting and not player.aiming and not _run_gun()) else 0.0, delta * 5.0)
	var aim_k := smoothstep(0.0, 1.0, _aim)
	var sprint_k := smoothstep(0.0, 1.0, _sprint)
	# A peep a few inches from your eye is out of focus: on the sights you see straight
	# through it to the front sight (as in the user's SCAR sight picture).
	for pp in _peeps:
		(pp as Node3D).visible = aim_k < 0.85

	# Look sway: the gun lags behind camera turns, then settles.
	var yaw := player.rotation.y
	var dyaw := wrapf(yaw - _last_yaw, -PI, PI)
	var dpitch := deg_to_rad(player.pitch - _last_pitch)
	_last_yaw = yaw
	_last_pitch = player.pitch
	var sway_gain := lerpf(1.0, 0.25, aim_k)
	_sway_rot += Vector2(dyaw, dpitch) * 0.9 * sway_gain
	_sway_rot = _sway_rot.limit_length(0.12)
	_sway_rot = _sway_rot.lerp(Vector2.ZERO, minf(1.0, delta * 9.0))

	# Walk bob (much smaller while aiming).
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	var bob := Vector3.ZERO
	if player.is_on_floor() and speed > 0.3:
		_bob_t += delta * speed * 2.4
		var amount := lerpf(1.0, 0.2, aim_k) * clampf(speed / 3.2, 0.0, 1.6)
		bob = Vector3(sin(_bob_t * 0.5) * 0.006, -absf(cos(_bob_t * 0.5)) * 0.005, 0.0) * amount

	# Pull back when a wall is closer than the muzzle.
	var target_wall := 0.0
	var space := get_world_3d().direct_space_state
	var cam := get_parent() as Node3D
	var from := cam.global_position
	var to := from - cam.global_transform.basis.z * WALL_CHECK
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)  # level geometry only (not casings or dummies)
	query.exclude = [player.get_rid()]
	var hit := space.intersect_ray(query)
	if not hit.is_empty():
		target_wall = clampf((WALL_CHECK - from.distance_to(hit.position)) / 0.3, 0.0, 1.0)
	_wall = move_toward(_wall, target_wall, delta * 6.0)
	var wall_k := smoothstep(0.0, 1.0, _wall)

	var pos: Vector3 = (pose.hip as Vector3).lerp(pose.aim, aim_k)
	pos = pos.lerp(pose.sprint, sprint_k)
	pos += bob
	pos += Vector3(_sway_rot.x * 0.05, -_sway_rot.y * 0.04, 0.0)  # lag behind the turn
	pos += Vector3(0.0, -0.06, 0.12) * wall_k

	# Recoil: a damped spring so the gun snaps up and settles.
	_kick_vel += (-_kick * 260.0 - _kick_vel * 22.0) * delta
	_kick += _kick_vel * delta
	var kick_k := _kick * lerpf(1.0, 0.6, aim_k)
	pos += (pose.kick_pos as Vector3) * kick_k

	# Reload pose: tilt the gun to show the magazine well.
	var reload_k := 0.0
	if firearm:
		reload_k = smoothstep(0.0, 1.0, firearm.reload_pose())
	pos += (pose.reload_pos as Vector3) * reload_k
	position = pos

	var rot: Vector3 = ((pose.hip_rot as Vector3) * (1.0 - aim_k)).lerp(pose.sprint_rot, sprint_k)
	rot += Vector3(float(pose.kick_rot), 0.0, 0.0) * kick_k
	rot += (pose.reload_rot as Vector3) * reload_k
	rot += Vector3(-rad_to_deg(_sway_rot.y) * 0.6, -rad_to_deg(_sway_rot.x) * 0.8, rad_to_deg(_sway_rot.x) * 0.5)
	rot += Vector3(-45.0, 15.0, 0.0) * wall_k
	rotation_degrees = rot
	# Pump guns: the left arm goes back and forth with the forend.
	if _skel and _left_bone >= 0 and firearm and firearm.pump_gun:
		var back := weapon.global_basis * Vector3(0, 0, firearm.forend_offset())
		_skel.set_bone_pose_position(_left_bone, _skel.get_bone_rest(_left_bone).origin + _skel.global_basis.inverse() * back)
	# Bolt guns: the right hand leaves the grip for the bolt knob and back.
	if _skel and _right_bone >= 0 and firearm and (firearm.bolt_gun or firearm.lever_gun):
		var off := weapon.global_basis * firearm.bolt_hand_offset()
		_skel.set_bone_pose_position(_right_bone, _skel.get_bone_rest(_right_bone).origin + _skel.global_basis.inverse() * off)


## Run and Gun: the gun comes up while you're firing on the run.
func _run_gun() -> bool:
	return player.perks.has("run_and_gun") and firearm != null and (Input.is_action_pressed("fire") or firearm._clock - firearm._last_shot < 0.5)


## Fire impulse; 1.0 is a 230gr ball round.
func kick(strength: float) -> void:
	_kick_vel += 7.0 * strength


## True when the gun is clear to shoot (not sprinting, not jammed against a wall).
func can_fire() -> bool:
	return (_sprint < 0.3 or player.perks.has("run_and_gun")) and _wall < 0.5 and not (firearm and firearm.reloading)


## How far into the aimed pose the gun is (0 = hip, 1 = on the sights).
func aim_amount() -> float:
	return smoothstep(0.0, 1.0, _aim)
