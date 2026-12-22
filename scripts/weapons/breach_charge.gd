class_name BreachCharge
extends Node3D
## A C4 breaching charge stuck to a door (hold A at a door with one on you: Player).
## Set from your side, on the lock side at about chest height. Its timer setting comes
## from the item (Y on it in the inventory cycles: clacker / 5 / 10 / 20 s):
##  - clacker (0): it waits; the clacker in your hands (Detonator) fires it with R2.
##  - a timer: it counts down, beeping (faster near the end), then goes.
## The LED blinks either way. Hold A on it again (before it goes) to take it back.
## It rides on the door panel (it swings with the door).

const KG := 0.113                   ## 4 oz of C4: a strip charge for doors.
const TIMERS := [0, 5, 10, 20]      ## Seconds; 0 = clacker.
const MODEL := "res://assets/weapons/c4/c4_charge.glb"

var door: Door
var fuse := 0.0                     ## Seconds it was set to (0 = waits for the clacker).
var left := 0.0
var placed_by: Node                 ## Whose clacker fires it.
var item: InvItem                   ## What you get back if you take it off.
var gone := false
var trap := false                   ## Booby Trap: goes off when someone else opens the door.
var wall := {}                      ## On a wall instead of a door (WallHole.find()).
signal fired(charge: BreachCharge)

var _led_mat: StandardMaterial3D
var _blink := 0.0
var _beep := 0.0
var _audio: AudioStreamPlayer3D
var _streams := {}


## The item's timer setting, as text.
static func mode_text(seconds: int) -> String:
	if seconds < 0:
		return "trap"
	return "clacker" if seconds == 0 else "%d s timer" % seconds


## The settings Y steps through (Booby Trap adds one).
static func settings(perks: Perks) -> Array:
	return TIMERS + [-1] if perks and perks.has("booby_trap") else TIMERS


## Stick a charge (from `it`) on `on`, on the side facing `from`. Returns it (null if
## the door's already broken).
static func place(on: Door, from: Vector3, it: InvItem, by: Node) -> BreachCharge:
	var panel := on.panel()
	if panel == null:
		return null
	var c := BreachCharge.new()
	c.door = on
	c.item = it
	c.placed_by = by
	c._set_from(it)
	panel.add_child(c)
	var side := 1.0 if panel.to_local(from).z > 0.0 else -1.0
	# Lock side (the panel's +X edge is away from the hinge), a hand's width in from the edge,
	# about 1.1 m up; on your face of the door, facing you.
	c.position = Vector3(on.width / 2.0 - 0.14, 0.1, side * on.thickness / 2.0)
	c.rotation.y = 0.0 if side > 0.0 else PI
	return c


func _set_from(it: InvItem) -> void:
	var t := int(it.get_meta("timer", 0))
	trap = t < 0 and wall.is_empty()
	fuse = float(maxi(0, t))
	left = fuse


## Stick one on an inside wall (Mouse Hole): `spot` from WallHole.find().
static func place_on_wall(spot: Dictionary, level: Node, it: InvItem, by: Node) -> BreachCharge:
	var c := BreachCharge.new()
	c.wall = spot
	c.item = it
	c.placed_by = by
	c._set_from(it)
	level.add_child(c)
	c.global_position = spot.point + spot.normal * 0.002
	c.rotation.y = atan2(spot.normal.x, spot.normal.z)
	return c


func _ready() -> void:
	add_to_group("breach_charge")
	var model: Node3D = (load(MODEL) as PackedScene).instantiate()
	add_child(model)
	var led := model.find_child("Led", true, false) as MeshInstance3D
	if led:
		_led_mat = StandardMaterial3D.new()
		_led_mat.albedo_color = Color(0.25, 0.02, 0.02)
		_led_mat.emission_enabled = true
		_led_mat.emission = Color(1.0, 0.08, 0.05)
		_led_mat.emission_energy_multiplier = 0.0
		led.material_override = _led_mat
	for key in ["c4_beep", "c4_arm"]:
		var path := "res://assets/audio/%s.wav" % key
		if ResourceLoader.exists(path):
			_streams[key] = load(path)
	_audio = AudioStreamPlayer3D.new()
	_audio.unit_size = 2.0
	_audio.max_distance = 25.0
	add_child(_audio)
	_play("c4_arm")


## Outward face (world): the direction it was set from.
func face() -> Vector3:
	return global_basis.z.normalized()


## Seconds until it goes (-1 when it waits for the clacker).
func countdown() -> float:
	return left if fuse > 0.0 else -1.0


func _process(delta: float) -> void:
	if gone:
		return
	if wall.is_empty() and (door == null or not is_instance_valid(door) or door.broken):
		queue_free()            # its door was blown or shot apart under it: it falls off (a dud)
		gone = true
		return
	# A trap: someone who isn't you has the door open.
	if trap and door.is_open and absf(door._angle) > 0.12 and door.opened_by != placed_by:
		fire()
		return
	# The LED: a slow wink while it waits for the clacker; on a timer, quicker toward the end.
	var period := 1.0
	if fuse > 0.0:
		left -= delta
		period = 0.25 if left < 3.0 else 1.0
		_beep -= delta
		if _beep <= 0.0:
			_beep = period
			_play("c4_beep")
		if left <= 0.0:
			fire()
			return
	_blink = fmod(_blink + delta, period)
	if _led_mat:
		_led_mat.emission_energy_multiplier = 4.0 if _blink < 0.08 else 0.0


## Boom.
func fire() -> void:
	if gone:
		return
	gone = true
	var root := get_tree().current_scene if get_tree().current_scene else get_tree().root
	var at := global_position + face() * 0.02
	var f := face()
	var d := door
	fired.emit(self)
	if not wall.is_empty():
		WallHole.blow(wall, get_parent())
	Explosion.detonate(root, at, f, KG, d, 0, "c4_blast", placed_by)
	queue_free()


## Take it back off the door (hold A on it): the item, timer setting and all.
func take_back() -> InvItem:
	if gone:
		return null
	gone = true
	queue_free()
	return item


func _play(key: String) -> void:
	if _streams.has(key):
		_audio.stream = _streams[key]
		_audio.play()
