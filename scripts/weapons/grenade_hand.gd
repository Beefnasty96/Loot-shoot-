class_name GrenadeHand
extends Node
## An M67 in your hand (Y brings it up when you carry one). Hold R2: you pull the pin
## (you keep the spoon held: nothing burns yet). Let go of R2: you throw it - overhand
## along your aim (17 m/s, a little lofted: ~12 m aimed level, ~29 m aimed 30° up), or underhand when you're
## holding L2 as you let go (7 m/s, a roll round a corner). The spoon flies off and the
## fuze burns 4-5 s from then. Die with the pin out and it drops at your feet, live.
## No grenades left: back to what you had out.
##
## First person: the shared FP arms (left arm away, as the knife) with the grenade in
## the right fist; the throw swings the arm. Third person: in the body's right hand.

const GRIP := Vector3(0.0, -0.063, 0.0565)     ## FP arms space -> grip centre (as Knife.GRIP)
const MODEL := "res://assets/weapons/m67/m67.glb"
const OVERHAND := 17.0
const UNDERHAND := 7.0
const PIN_TIME := 0.35
const THROW_TIME := 0.28
enum Phase { IDLE, PIN, READY, THROW }

## What it is (DynamiteHand changes these): the item, its model, how long the PIN phase
## (pin out / fuse lit) takes and its sound.
var item_id := "m67"
var model_path := MODEL
var pin_time := PIN_TIME
var pin_sound := "grenade_pin"

var player: Player
var view: Node3D
var active := false
var phase := Phase.IDLE
var after := "pistol"
var burnt := 0.0                               ## Cook-Off: seconds of fuse gone while you hold it.
var cook_until := 4.5

var _pivot: Node3D
var _tp_pivot: Node3D
var _nade: Node3D
var _pin: Node3D
var _tp_nade: Node3D
var _t := 0.0
var _release := false                          ## R2 let go while the pin was still coming out
var _under := false
var _draw := 0.0
var _audio: AudioStreamPlayer
var _streams := {}


func _ready() -> void:
	for key in [pin_sound, "knife_swish"]:
		var path := "res://assets/audio/%s.wav" % key
		if ResourceLoader.exists(path):
			_streams[key] = load(path)
	_audio = AudioStreamPlayer.new()
	add_child(_audio)


func build(camera: Node3D, head: Node3D, fp_layer: int, tp_layer: int) -> Node3D:
	view = Node3D.new()
	view.name = "GrenadeView"
	camera.add_child(view)
	_pivot = Node3D.new()
	view.add_child(_pivot)
	var holder := Node3D.new()
	holder.position = -GRIP
	_pivot.add_child(holder)
	var arms: Node3D = (load("res://assets/viewmodels/arms/arms.glb") as PackedScene).instantiate()
	holder.add_child(arms)
	_pose_arms(arms)
	_nade = (load(model_path) as PackedScene).instantiate()
	_pivot.add_child(_nade)
	_hold(_nade)
	_pin = _nade.find_child("Pin", true, false) as Node3D
	_set_layers(view, fp_layer)
	view.visible = false
	_tp_pivot = Node3D.new()
	head.add_child(_tp_pivot)
	_tp_nade = (load(model_path) as PackedScene).instantiate()
	_tp_pivot.add_child(_tp_nade)
	_set_layers(_tp_pivot, tp_layer)
	_tp_pivot.visible = false
	var grip := Node3D.new()
	_tp_pivot.add_child(grip)
	return grip


## How it sits in the fist (first person).
func _hold(model: Node3D) -> void:
	# Body in the palm, fuze up and out of the top, spoon under the fingers.
	model.position = Vector3(0.0, 0.012, 0.004)
	model.rotation_degrees = Vector3(-18.0, 90.0, 0.0)


func _pose_arms(arms: Node3D) -> void:
	var found := arms.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return
	var sk: Skeleton3D = found[0]
	var fl := sk.find_bone("Forearm.L")
	if fl >= 0:
		sk.set_bone_pose_position(fl, sk.get_bone_rest(fl).origin + Vector3(0.0, -2.0, 1.0))


func _set_layers(node: Node, layer: int) -> void:
	if node is GeometryInstance3D:
		node.layers = layer
	for c in node.get_children():
		_set_layers(c, layer)


## One in your gear: {item, grid}, or {}.
func find() -> Dictionary:
	if player == null:
		return {}
	for g: InvGrid in player.character.equipment.grids(true):
		for e: Dictionary in g.entries:
			if (e.item as InvItem).def.id == item_id:
				return {item = e.item, grid = g}
	return {}


func count() -> int:
	var n := 0
	if player == null:
		return 0
	for g: InvGrid in player.character.equipment.grids(true):
		for e: Dictionary in g.entries:
			if (e.item as InvItem).def.id == item_id:
				n += (e.item as InvItem).count
	return n


## Take one out of a find() result (they stack two to a square with Grenade Pockets).
static func take_one(found: Dictionary) -> void:
	var it: InvItem = found.item
	if it.count > 1:
		it.count -= 1
	else:
		(found.grid as InvGrid).remove(it)


func set_active(on: bool) -> void:
	active = on
	view.visible = on
	_tp_pivot.visible = on
	phase = Phase.IDLE
	_t = 0.0
	_release = false
	_draw = 0.0
	if _pin:
		_pin.visible = true


func busy() -> bool:
	return phase != Phase.IDLE


## Pin out (R2 down).
func pull_pin() -> void:
	if phase != Phase.IDLE or find().is_empty():
		return
	phase = Phase.PIN
	_t = 0.0
	burnt = 0.0
	cook_until = _fuse_time()
	_release = false
	_play(pin_sound)
	_lit()


## The fuse it gets (s): an M67's burns 4-5 s.
func _fuse_time() -> float:
	return randf_range(4.0, 5.0)


## Whether it burns while you hold it: an M67's spoon stays held (unless Cook-Off).
func _burns_in_hand() -> bool:
	return player.perks.has("cook_off")


func _lit() -> void:
	pass


## Off it goes: the thing in flight (fuse `fuse_left` s, or the usual when <= 0).
func _spawn(root: Node, at: Vector3, vel: Vector3, fuse_left: float) -> Node:
	var g := ThrownGrenade.throw_from(root, at, vel, player)
	if fuse_left > 0.0:
		g.fuse = fuse_left
	return g


## Let it go (R2 up); `under` = an underhand roll.
func release(under: bool) -> void:
	_under = under
	if phase == Phase.PIN:
		_release = true             # throw as soon as the pin's out
	elif phase == Phase.READY:
		_start_throw()


func _start_throw() -> void:
	phase = Phase.THROW
	_t = 0.0
	_play("knife_swish")


## Out of your hand: spend the item, launch it.
func _let_go(cooked := 0.0) -> Node:
	var found := find()
	if found.is_empty():
		return null
	take_one(found)
	var cam: Camera3D = player.fp_camera
	var fwd := -cam.global_basis.z
	var right := cam.global_basis.x
	var at := cam.global_position + fwd * 0.35 + right * 0.15 - cam.global_basis.y * 0.05
	var vel: Vector3
	if _under:
		var flat := Vector3(fwd.x, 0.0, fwd.z).normalized()
		vel = flat * UNDERHAND + Vector3.UP * 1.2
		at = player.global_position + flat * 0.4 + Vector3.UP * 0.5
	else:
		vel = (fwd + Vector3.UP * 0.2).normalized() * OVERHAND
	vel += player.velocity
	var root := player.get_tree().current_scene if player.get_tree().current_scene else player.get_parent()
	return _spawn(root, at, vel, maxf(0.05, cook_until - cooked) if cooked > 0.0 else 0.0)


## Dead (or knocked out of it) with the pin out: it drops at your feet, live.
func drop_live() -> void:
	if phase == Phase.PIN or phase == Phase.READY or phase == Phase.THROW:
		var found := find()
		if not found.is_empty():
			take_one(found)
			var root := player.get_tree().current_scene if player.get_tree().current_scene else player.get_parent()
			_spawn(root, player.global_position + Vector3(0.2, 0.9, 0.0), Vector3(0.3, 0.0, 0.2), maxf(0.05, cook_until - burnt) if burnt > 0.0 else 0.0)
	phase = Phase.IDLE
	_out()


## Put out / gone from your hand (DynamiteHand: the sparks and the sizzle).
func _out() -> void:
	pass


func _process(delta: float) -> void:
	if not active:
		return
	_draw = minf(1.0, _draw + delta / 0.3)
	if player.can_act() and _draw >= 1.0:
		if Input.is_action_just_pressed("fire"):
			pull_pin()
		elif phase != Phase.IDLE and not Input.is_action_pressed("fire") and not _release and phase != Phase.THROW:
			release(Input.is_action_pressed("aim"))
	_t += delta
	# Cook-Off: the spoon goes with the pin, so it burns in your hand. (A lit fuse always does.)
	if phase in [Phase.READY, Phase.THROW] and _burns_in_hand():
		burnt += delta
		if burnt >= cook_until:
			drop_live()
			for n in player.get_tree().get_nodes_in_group("grenade"):
				if n.get("thrower") == player and n.global_position.distance_to(player.global_position) < 1.5:
					n.fuse = 0.0
			player.put_away_grenade()
			return
	match phase:
		Phase.PIN:
			if _t >= pin_time:
				phase = Phase.READY
				if _pin:
					_pin.visible = false
				if _release:
					_start_throw()
		Phase.THROW:
			if _t >= THROW_TIME:
				_let_go(burnt)
				phase = Phase.IDLE
				_out()
				if _pin:
					_pin.visible = true
				if count() == 0:
					player.put_away_grenade()
	_pose(delta)


func _pose(_delta: float) -> void:
	var lower := (1.0 - _draw) * 0.25
	var pos := Vector3(0.15, -0.16 - lower, -0.3)
	var rot := Vector3(10.0, 10.0, -5.0)
	match phase:
		Phase.PIN:
			var k := clampf(_t / pin_time, 0.0, 1.0)
			pos += Vector3(-0.05, 0.03, 0.0) * sin(k * PI)
			rot += Vector3(0.0, 0.0, 20.0) * sin(k * PI)
		Phase.READY:
			pos += Vector3(0.03, 0.04, 0.03)          # drawn back, ready
			rot += Vector3(-25.0, 0.0, 0.0)
		Phase.THROW:
			var k := clampf(_t / THROW_TIME, 0.0, 1.0)
			if _under:
				pos += Vector3(0.0, -0.15 + 0.2 * k, -0.15 * k)
				rot += Vector3(40.0 - 70.0 * k, 0.0, 0.0)
			else:
				pos += Vector3(0.03 - 0.1 * k, 0.04 + 0.05 * sin(k * PI), 0.03 - 0.3 * k)
				rot += Vector3(-25.0 + 70.0 * k, 0.0, 0.0)
	_pivot.position = pos
	_pivot.rotation_degrees = rot
	_nade.visible = not (phase == Phase.THROW and _t > THROW_TIME * 0.8)
	_tp_pivot.transform = Knife._arm_transform(Vector3(0.22, -0.42, -0.36), Vector3(-10.0, 15.0, -8.0), Knife.REST, Vector3(0.2, -0.25, 0.0))


func _play(key: String) -> void:
	if _streams.has(key):
		_audio.stream = _streams[key]
		_audio.play()
