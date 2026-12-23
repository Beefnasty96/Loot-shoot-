class_name DynamiteHand
extends GrenadeHand
## A stick of dynamite in your hand (Y brings it up when you carry one). Hold R2: you
## strike a match and light the fuse (0.8 s). From then it's burning, in your hand or
## not: about 6 s of fuse (5.4 to 6.6, safety fuse is never quite the same twice), and
## you can see it burn down. Let go of R2 to throw it, overhand or underhand (hold L2),
## like the M67. Hold it too long and it goes off in your hand. Die with it lit and it
## drops at your feet, still burning.
##
## The blast: a 190 g stick of high-grade dynamite, about 0.25 kg of TNT - a C4-equivalent
## of 0.19 kg, as much as an M67 but no fragments (paper, not steel). Deadly within a
## metre or two, it stuns and deafens further out, and it breaks doors.

const DYN_MODEL := "res://assets/weapons/dynamite/dynamite.glb"
const FUSE_MIN := 5.4
const FUSE_MAX := 6.6

var _fuse_fp: DynamiteFuse
var _fuse_tp: DynamiteFuse
var _sizzle: AudioStreamPlayer


func _init() -> void:
	item_id = "dynamite"
	model_path = DYN_MODEL
	pin_time = 0.8
	pin_sound = "match_strike"


func build(camera: Node3D, head: Node3D, fp_layer: int, tp_layer: int) -> Node3D:
	var grip := super.build(camera, head, fp_layer, tp_layer)
	view.name = "DynamiteView"
	_fuse_fp = DynamiteFuse.attach(_nade)
	_fuse_fp.set_layer(fp_layer)
	_fuse_tp = DynamiteFuse.attach(_tp_nade)
	_fuse_tp.set_layer(tp_layer)
	_tp_nade.rotation_degrees = Vector3(0.0, 0.0, 0.0)
	_sizzle = AudioStreamPlayer.new()
	_sizzle.volume_db = -6.0
	if ResourceLoader.exists("res://assets/audio/fuse_sizzle.wav"):
		_sizzle.stream = load("res://assets/audio/fuse_sizzle.wav")
	_sizzle.finished.connect(func(): if _burning(): _sizzle.play())
	add_child(_sizzle)
	return grip


## Upright through the fist, the fuse at the top, leaning a little away.
func _hold(model: Node3D) -> void:
	model.position = Vector3(0.0, 0.045, 0.0)
	model.rotation_degrees = Vector3(-12.0, 0.0, -8.0)


func _fuse_time() -> float:
	return randf_range(FUSE_MIN, FUSE_MAX)


func _burns_in_hand() -> bool:
	return true


func _burning() -> bool:
	return active and phase in [Phase.READY, Phase.THROW]


## The stick that leaves your hand: lit, `fuse_left` s to go (the whole fuse when 0).
func _spawn(root: Node, at: Vector3, vel: Vector3, fuse_left: float) -> Node:
	return ThrownDynamite.toss(root, at, vel, player, fuse_left if fuse_left > 0.0 else cook_until, cook_until)


## Dead before the fuse caught (still striking the match): it just drops, unlit.
func drop_live() -> void:
	if phase == Phase.PIN:
		phase = Phase.IDLE
		_out()
		return
	super.drop_live()


func _out() -> void:
	if _sizzle:
		_sizzle.stop()
	if _fuse_fp:
		_fuse_fp.reset()
		_fuse_tp.reset()


func set_active(on: bool) -> void:
	super.set_active(on)
	_out()


func _process(delta: float) -> void:
	super._process(delta)
	if _burning():
		var left := cook_until - burnt
		_fuse_fp.show_left(left, cook_until)
		_fuse_tp.show_left(left, cook_until)
		if _sizzle.stream and not _sizzle.playing:
			_sizzle.play()


## Seconds of fuse to go while it's lit in your hand (-1 when it isn't).
func fuse_left() -> float:
	return cook_until - burnt if _burning() else -1.0
