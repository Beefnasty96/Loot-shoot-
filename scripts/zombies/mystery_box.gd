class_name MysteryBox
extends Node3D
## The mystery box (Zombies mode): pay, it rolls through the guns for a couple of
## seconds and stops on one you don't hold. A again takes it; leave it and the lid
## shuts after a while. The node is on the floor against a wall, +Z into the room.

const ROLL_TIME := 2.6
const TAKE_TIME := 10.0

var run: ZombieRun
var state := "shut"               ## "shut", "rolling", "ready"
var offer := ""                   ## The gun it stopped on (a WeaponDB id).
var rolls := 0
var _t := 0.0
var _flip := 0.0
var _label: Label3D
var _lid: MeshInstance3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("mystery_box")
	_rng.randomize()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.3, 0.2, 0.12)
	wood.roughness = 0.8
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.45, 0.8, 1.0)
	glow.emission_enabled = true
	glow.emission = Color(0.35, 0.7, 1.0)
	glow.emission_energy_multiplier = 2.0
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.25, 0.42, 0.5)
	body.mesh = bm
	body.material_override = wood
	body.position = Vector3(0, 0.21, 0.3)
	add_child(body)
	_lid = MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(1.27, 0.05, 0.52)
	_lid.mesh = lm
	_lid.material_override = wood
	_lid.position = Vector3(0, 0.445, 0.3)
	add_child(_lid)
	var band := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(1.28, 0.04, 0.53)
	band.mesh = gm
	band.material_override = glow
	band.position = Vector3(0, 0.3, 0.3)
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(band)
	_label = Label3D.new()
	_label.font_size = 44
	_label.outline_size = 10
	_label.pixel_size = 0.0024
	_label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_label.modulate = Color(0.6, 0.9, 1.0)
	_label.position = Vector3(0, 0.85, 0.3)
	add_child(_label)
	_show_label()
	# Solid to you (ZombieRun.MACHINE_LAYER), not to the dead: they were never mapped round it.
	var sb := StaticBody3D.new()
	sb.collision_layer = ZombieRun.MACHINE_LAYER
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.25, 0.46, 0.5)
	cs.shape = shape
	cs.position = Vector3(0, 0.23, 0.3)
	sb.add_child(cs)
	add_child(sb)
	Interact.zone(self, Vector3(1.3, 1.1, 0.6), Vector3(0, 0.55, 0.3))


func _cost() -> int:
	return run.box_cost() if run else ZombieKit.BOX_COST


func interact_point() -> Vector3:
	return global_position + Vector3(0, 0.5, 0)


func _show_label() -> void:
	match state:
		"shut":
			_label.text = "?   MYSTERY BOX   %d" % _cost()
		"ready":
			_label.text = ZombieKit.name_of(offer)


func prompt() -> String:
	match state:
		"rolling":
			return "..."
		"ready":
			return "A: take the %s" % ZombieKit.name_of(offer)
	var text := "A: mystery box - %d points" % _cost()
	if run and run.points < _cost():
		text += "   (you have %d)" % run.points
	return text


func use(p: Player) -> void:
	if run == null:
		return
	if state == "shut":
		run.buy_box(self, p)
	elif state == "ready":
		run.take_box(self, p)


## Paid: start rolling. `pick`: what it will stop on.
func roll(pick: String) -> void:
	offer = pick
	state = "rolling"
	rolls += 1
	_t = ROLL_TIME
	_lid.rotation.x = deg_to_rad(-70.0)
	_lid.position = Vector3(0, 0.62, 0.1)


func shut() -> void:
	state = "shut"
	offer = ""
	_lid.rotation.x = 0.0
	_lid.position = Vector3(0, 0.445, 0.3)
	_show_label()


func _process(delta: float) -> void:
	if state == "rolling":
		_t -= delta
		_flip -= delta
		if _flip <= 0.0:
			_flip = 0.09
			var ids: Array = ZombieKit.BOX.keys()
			_label.text = ZombieKit.name_of(String(ids[_rng.randi() % ids.size()]))
		if _t <= 0.0:
			state = "ready"
			_t = TAKE_TIME
			_show_label()
	elif state == "ready":
		_t -= delta
		if _t <= 0.0:
			shut()
