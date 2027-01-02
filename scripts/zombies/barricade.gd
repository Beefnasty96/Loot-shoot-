class_name Barricade
extends Node3D
## Boards nailed across a way in (Zombies mode): an outside doorway, or a ground-floor
## window with the glass long gone. The dead pull them off one at a time and come
## through; A puts one back for a few points. Each board is a solid plank (it stops
## people, and a bullet has to get through the wood), with gaps between to shoot through.
##
## The node sits on the floor in the middle of the opening, its +Z pointing outside.

const REPAIR_GAP_MS := 550
const REPAIR_POINTS := 10

var width := 0.9
var top := 2.0                    ## Top of the opening above the floor.
var sill := 0.0                   ## Bottom of the opening above the floor (a window's).
var is_window := false
var out_dir := Vector3.BACK       ## World: from the opening to the outside.
var max_boards := 6
var boards := 6
var link: NavigationLink3D        ## A window's way in for the dead (ZombieRun makes it).
var run: ZombieRun
var torn := 0                     ## Boards pulled off so far (tests).
var _planks: Array[StaticBody3D] = []
var _repair_ms := 0


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("barricade")
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.46, 0.33, 0.2)
	wood.roughness = 0.9
	var span := top - sill
	max_boards = clampi(roundi(span / 0.34), 3, 6)
	boards = max_boards
	var r := RandomNumberGenerator.new()
	r.seed = hash(global_position)
	for i in max_boards:
		var body := StaticBody3D.new()
		body.set_meta("material", "wood")
		var size := Vector3(width + 0.28, 0.15, 0.03)
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		body.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = wood
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(mi)
		# On the inside face of the wall, each a little crooked.
		body.position = Vector3(r.randf_range(-0.03, 0.03), sill + span * (float(i) + 0.5) / float(max_boards), -0.13 - 0.012 * float(i % 2))
		body.rotation.z = deg_to_rad(r.randf_range(-7.0, 7.0))
		add_child(body)
		_planks.append(body)
	Interact.zone(self, Vector3(width + 0.2, span, 0.7), Vector3(0, sill + span / 2.0, -0.1))


func sill_y() -> float:
	return global_position.y + sill


## Which way the boards are from `from` (level, a unit vector): straight at their face.
func toward(from: Vector3) -> Vector3:
	return -out_dir if (from - global_position).dot(out_dir) > 0.0 else out_dir


func interact_point() -> Vector3:
	return global_position + Vector3(0, 0.9, 0)


func prompt() -> String:
	if boards >= max_boards:
		return ""
	return "A: put a board back (+%d points)   %d of %d" % [run.repair_points() if run else REPAIR_POINTS, boards, max_boards]


func use(p: Player) -> void:
	var now := Time.get_ticks_msec()
	if boards >= max_boards or now - _repair_ms < REPAIR_GAP_MS * (0.5 if p and p.perks.has("good_carpenter") else 1.0):
		return
	_repair_ms = now
	_show(boards, true)
	boards += 1
	_knock(-4.0, 1.25)
	if run:
		run.repaired(self)


## One of the dead pulls a board off.
func tear(_by: Node = null) -> void:
	if boards <= 0:
		return
	boards -= 1
	torn += 1
	_show(boards, false)
	_knock(0.0, 0.85)


## Every board back (Carpenter).
func fill() -> void:
	for i in max_boards:
		_show(i, true)
	boards = max_boards


func _show(i: int, on: bool) -> void:
	if i < 0 or i >= _planks.size():
		return
	var p := _planks[i]
	p.visible = on
	p.collision_layer = 1 if on else 0


func _knock(db: float, pitch: float) -> void:
	var path := "res://assets/audio/impact_wood.wav"
	if not is_inside_tree() or not ResourceLoader.exists(path):
		return
	var ap := AudioStreamPlayer3D.new()
	ap.stream = load(path)
	ap.unit_size = 7.0
	ap.max_distance = 50.0
	ap.volume_db = db
	ap.pitch_scale = pitch
	add_child(ap)
	ap.position = Vector3(0, sill + (top - sill) / 2.0, 0)
	ap.finished.connect(ap.queue_free)
	ap.play()
