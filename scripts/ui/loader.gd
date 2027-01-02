extends CanvasLayer
## Loading screen (autoload "Loader"). Loader.go(path, title) puts up a full-screen
## card with a progress bar, loads the scene file on a background thread, swaps to
## it, then follows the level as it builds: generated levels report each step with
## MissionLevel._step(), which hands a frame back so the bar redraws, and the AI
## navmesh bakes on a thread. The card fades out once the level says it's loaded.
## Nothing here runs unless go() was called, so tests and direct scene loads build
## exactly as before, all in one go.

const FILE_SHARE := 0.15           ## Bar fraction for reading the scene file.

var active := false                ## A load is in progress (levels check this).
var _target := 0.0
var _shown := 0.0
var _root: Control
var _bar: ProgressBar
var _title: Label
var _status: Label
var _tip: Label

const TIPS := [
	"Shoot out the lights: in the dark they can't see you as far.",
	"Your weapon light gives you away in a dark room.",
	"Glass takes two to four hits before it breaks.",
	"Every school, bank, theater, mall and house is new each time it loads.",
	"Restart from the pause menu for a fresh layout.",
	"Enemies hear gunshots and come to look.",
	"Enemies hear doors too. Crouch to open one quietly.",
	"Every level gives you a perk point. Spend them at the laptop or on the Character page.",
	"L1 at a wall or a counter takes cover; L2 peeks round or over it.",
	"A hotel's room walls are studs and drywall: bullets go through them.",
	"A department store's stockrooms join up: there's a way round behind the sales floor.",
]


func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.065, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(900, 0)
	box.position = Vector2(-450, -90)
	box.add_theme_constant_override("separation", 18)
	_root.add_child(box)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 54)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(900, 26)
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.show_percentage = false
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.16, 0.17, 0.18)
	back.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.85, 0.62, 0.2)
	fill.set_corner_radius_all(4)
	_bar.add_theme_stylebox_override("background", back)
	_bar.add_theme_stylebox_override("fill", fill)
	box.add_child(_bar)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 28)
	_status.add_theme_color_override("font_color", Color(0.75, 0.76, 0.78))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_status)
	_tip = Label.new()
	_tip.add_theme_font_size_override("font_size", 24)
	_tip.add_theme_color_override("font_color", Color(0.55, 0.56, 0.58))
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_tip)
	_root.visible = false


func _process(delta: float) -> void:
	if not _root.visible:
		return
	# Ease the bar toward where the load is, so short steps still read as motion.
	_shown = move_toward(_shown, _target, maxf(delta * 1.5, (_target - _shown) * delta * 8.0))
	_bar.value = _shown


## Load a scene behind the loading card. `title` is what's loading ("School").
func go(path: String, title := "") -> void:
	if active:
		return
	active = true
	_target = 0.0
	_shown = 0.0
	_bar.value = 0.0
	_title.text = "Loading" if title == "" else "Loading %s" % title
	_tip.text = TIPS[randi() % TIPS.size()]
	_set_status("Reading files")
	_root.modulate.a = 1.0
	_root.visible = true
	# Let the card draw before anything heavy happens.
	await get_tree().process_frame
	await get_tree().process_frame
	if ResourceLoader.load_threaded_request(path) != OK:
		_finish_now(path)
		return
	var prog := []
	while true:
		var st := ResourceLoader.load_threaded_get_status(path, prog)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			break
		if st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_finish_now(path)
			return
		_target = FILE_SHARE * float(prog[0] if not prog.is_empty() else 0.0)
		await get_tree().process_frame
	var ps: PackedScene = ResourceLoader.load_threaded_get(path)
	_target = FILE_SHARE
	_set_status("Building")
	await get_tree().process_frame
	var old := get_tree().current_scene
	get_tree().change_scene_to_packed(ps)
	# Wait for the new scene, then for it to finish building (generated levels).
	while get_tree().current_scene == old or get_tree().current_scene == null:
		await get_tree().process_frame
	var scene := get_tree().current_scene
	if scene.has_signal("loaded") and not scene.get("is_loaded"):
		await scene.loaded
	_target = 1.0
	_set_status("Ready")
	while _shown < 0.999:
		await get_tree().process_frame
	await get_tree().process_frame
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.25)
	await tw.finished
	_root.visible = false
	active = false


## Reload whatever is running (pause-menu restart: a fresh layout).
func reload(title := "") -> void:
	var s := get_tree().current_scene
	if s == null or s.scene_file_path == "":
		get_tree().reload_current_scene()
		return
	go(s.scene_file_path, title)


## A level reporting how far its build has got (0..1 of its own work).
func level_progress(fraction: float, text: String) -> void:
	_target = maxf(_target, FILE_SHARE + (1.0 - FILE_SHARE) * clampf(fraction, 0.0, 1.0))
	_set_status(text)


func _set_status(text: String) -> void:
	_status.text = text


func _finish_now(path: String) -> void:
	get_tree().change_scene_to_file(path)
	_root.visible = false
	active = false
