class_name Detonator
extends Node
## The clacker: an M57-style firing device for your C4 charges set to "clacker". Stick
## one on a door and it's in your hands (Player.place_charge switches to it); R2
## squeezes it and every charge of yours waiting on it goes. Y swaps to your guns and
## back while any are still out there. When none are left it's put away.
##
## First person: the shared FP arms (left arm tucked away, as with the knife) holding
## the clacker on the 1911 grip line; the lever closes when you squeeze. Third person:
## the clacker in the body's right hand.

const GRIP := Vector3(0.0, -0.063, 0.0565)   ## FP arms space -> grip centre (as Knife.GRIP)
const MODEL := "res://assets/weapons/c4/clacker.glb"
const LEVER_OPEN := 14.0                     ## degrees the lever stands off before you squeeze
const SQUEEZE_TIME := 0.18

var player: Player
var view: Node3D
var tp: Node3D
var active := false
var after := "pistol"                        ## What to draw again once the last charge is gone.

var _pivot: Node3D
var _lever: Node3D
var _tp_pivot: Node3D
var _squeeze := 0.0                          ## 0..1 lever closed
var _fired_t := -1.0
var _draw := 0.0
var _audio: AudioStreamPlayer
var _streams := {}
var _bob := 0.0


func _ready() -> void:
	for key in ["clacker_click"]:
		var path := "res://assets/audio/%s.wav" % key
		if ResourceLoader.exists(path):
			_streams[key] = load(path)
	_audio = AudioStreamPlayer.new()
	add_child(_audio)


## Build the FP rig under `camera` and the TP clacker under `head`; returns the TP grip marker.
func build(camera: Node3D, head: Node3D, fp_layer: int, tp_layer: int) -> Node3D:
	view = Node3D.new()
	view.name = "ClackerView"
	camera.add_child(view)
	_pivot = Node3D.new()
	view.add_child(_pivot)
	var holder := Node3D.new()
	holder.position = -GRIP
	_pivot.add_child(holder)
	var arms: Node3D = (load("res://assets/viewmodels/arms/arms.glb") as PackedScene).instantiate()
	holder.add_child(arms)
	var clacker: Node3D = (load(MODEL) as PackedScene).instantiate()
	holder.add_child(clacker)
	_lever = clacker.find_child("Lever", true, false) as Node3D
	_pose_arms(arms)
	_set_layers(view, fp_layer)
	view.visible = false

	_tp_pivot = Node3D.new()
	head.add_child(_tp_pivot)
	var tp_holder := Node3D.new()
	tp_holder.position = -GRIP
	_tp_pivot.add_child(tp_holder)
	tp = (load(MODEL) as PackedScene).instantiate()
	tp_holder.add_child(tp)
	_set_layers(_tp_pivot, tp_layer)
	_tp_pivot.visible = false
	var grip := Node3D.new()
	_tp_pivot.add_child(grip)
	return grip


## Left arm out of view, the right fingers closed round the body and lever.
func _pose_arms(arms: Node3D) -> void:
	var found := arms.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return
	var sk: Skeleton3D = found[0]
	var fl := sk.find_bone("Forearm.L")
	if fl >= 0:
		sk.set_bone_pose_position(fl, sk.get_bone_rest(fl).origin + Vector3(0.0, -2.0, 1.0))
	for n in ["Index1.R", "Index2.R", "Index3.R"]:
		var b := sk.find_bone(n)
		if b >= 0:
			sk.set_bone_pose_rotation(b, sk.get_bone_rest(b).basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, deg_to_rad(-28.0)))


func _set_layers(node: Node, layer: int) -> void:
	if node is GeometryInstance3D:
		node.layers = layer
	for c in node.get_children():
		_set_layers(c, layer)


## Your charges still waiting on the clacker.
func charges() -> Array[BreachCharge]:
	var out: Array[BreachCharge] = []
	if player == null or not player.is_inside_tree():
		return out
	for n in player.get_tree().get_nodes_in_group("breach_charge"):
		var c := n as BreachCharge
		if c and not c.gone and c.fuse <= 0.0 and not c.trap and c.placed_by == player:
			out.append(c)
	return out


func has_charges() -> bool:
	return not charges().is_empty()


func set_active(on: bool) -> void:
	active = on
	if view:
		view.visible = on
	if _tp_pivot:
		_tp_pivot.visible = on
	_squeeze = 0.0
	_fired_t = -1.0
	_draw = 0.0 if on else 1.0


func busy() -> bool:
	return _fired_t >= 0.0


## Squeeze: every charge of yours on the clacker goes.
func squeeze() -> int:
	var cs := charges()
	_squeeze = 1.0
	_play("clacker_click")
	if player.perks.has("ripple_fire") and cs.size() > 1:
		# One after the other, half a second apart, in the order you set them.
		_ripple.assign(cs)
		_ripple_t = 0.0
	else:
		for c in cs:
			c.fire()
	_fired_t = 0.0
	return cs.size()


const RIPPLE := 0.5
var _ripple: Array[BreachCharge] = []
var _ripple_t := 0.0


func _ripple_step(delta: float) -> void:
	if _ripple.is_empty():
		return
	_ripple_t -= delta
	if _ripple_t <= 0.0:
		_ripple_t = RIPPLE
		var c: BreachCharge = _ripple.pop_front()
		if is_instance_valid(c):
			c.fire()


func _process(delta: float) -> void:
	_ripple_step(delta)
	if not active:
		return
	if player.can_act() and Input.is_action_just_pressed("fire") and _fired_t < 0.0 and _draw >= 1.0:
		squeeze()
	_draw = minf(1.0, _draw + delta / 0.35)
	if _fired_t >= 0.0:
		_fired_t += delta
		if _fired_t > 0.7 and _ripple.is_empty():
			_fired_t = -1.0
			if not has_charges() and _ripple.is_empty():
				player.put_away_clacker()
	if _fired_t >= 0.0 and _fired_t < SQUEEZE_TIME:
		_squeeze = 1.0
	else:
		_squeeze = maxf(0.0, _squeeze - delta / 0.3)
	if _lever:
		_lever.rotation.x = deg_to_rad(LEVER_OPEN * (1.0 - _squeeze))
	# Held out in front, low and to the right; raised in as it's drawn, a little bob when walking.
	var moving := player.velocity.length() > 0.5
	_bob += delta * (8.0 if moving else 2.0)
	var bob := Vector3(sin(_bob) * 0.004, absf(cos(_bob)) * 0.004, 0.0) * (1.0 if moving else 0.3)
	var lower := (1.0 - _draw) * 0.25
	_pivot.position = Vector3(0.14, -0.17 - lower, -0.32) + bob
	_pivot.rotation_degrees = Vector3(8.0 - _squeeze * 3.0, 12.0, -6.0)
	# Third person: in the body's right hand, held out in front (as the knife at rest).
	_tp_pivot.transform = Knife._arm_transform(Vector3(0.22, -0.42, -0.36), Vector3(-10.0, 15.0, -8.0), Knife.REST, Vector3(0.2, -0.25, 0.0))


func _play(key: String) -> void:
	if _streams.has(key):
		_audio.stream = _streams[key]
		_audio.play()
