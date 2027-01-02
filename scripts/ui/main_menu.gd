extends Node3D
## Main menu: a slowly turning 1911 behind Play / Test levels / Settings / Quit.
## Play opens the character list (saved characters: play or delete, or make a new
## one); the creator shows the character turning on the right as you change them.
## Settings holds the options and the Credits page. Works with the Thor's
## controls, an Xbox pad (D-pad or left stick to move, A to press, B back, left /
## right to change an option) and the touchscreen.

const RANGE_SCENE := "res://scenes/shooting_range.tscn"
const HOUSE_SCENE := "res://scenes/shoot_house.tscn"
const CREDITS := [
	["LOOT SHOOT", ""],
	["Game design", "Beefnasty96"],
	["Human base model", "Beefnasty96"],
	["M4A1 model", "Beefnasty96"],
	["Steyr AUG A1 model", "GoldbergR on Sketchfab (CC BY 4.0), scaled and split into parts"],
	["Code, weapons, gear, textures, sounds", "Built with Claude (Anthropic)"],
	["Engine", "Godot Engine 4.7 (MIT license)"],
	["Ballistics references", "Published factory data and 10% gel tests"],
]

const FIRST_NAMES := ["Cole", "Reyes", "Hayes", "Mason", "Vega", "Brooks", "Quinn", "Ryder", "Shaw", "Diaz", "Nash", "Parker",
	"Grant", "Wade", "Holt", "Kane", "Blake", "Cruz", "Ellis", "Hunter"]
const HAIR_STYLES := [["Bald", 0.0], ["Buzzed", 0.55], ["Short", 1.0]]
const BEARDS := [["Clean-shaven", 0.0], ["Stubble", 0.35], ["Full beard", 0.95]]
const HEIGHTS := [["Short (5'7\")", 0.95], ["Average (5'10\")", 1.0], ["Tall (6'1\")", 1.05]]

var _gun: Node3D
var _pages := {}
var _ui: CanvasLayer
var _preview: CharacterModel          ## the character being made, on the right
## Creator state: index into each option list.
var _look := {skin = 2, hair_color = 1, hair = 2, beard = 0, eyes = 0, height = 1}
var _ironman := false
var _trust_fund := false
var _name_edit: LineEdit
var _rows := {}                       ## option key -> its button
var _test_who := "random"             ## Test levels: who's in them (a Faction, or "random")
var _delete_armed := ""               ## character id whose Delete was pressed once


func _ready() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_backdrop()
	_ui = CanvasLayer.new()
	add_child(_ui)
	_pages.main = _page_main()
	_pages.settings = _page_settings()
	_pages.credits = _page_credits()
	_pages.tests = _page_tests()
	_pages.characters = _panel().get_parent()
	_pages.create = _page_create()
	for k: String in _pages:
		PadFocus.wrap(PadFocus.focusables(_pages[k]))
	_show("main")


func _process(delta: float) -> void:
	if _gun:
		_gun.rotate_y(delta * 0.5)
	if _preview and _preview.visible:
		_preview.rotate_y(delta * 0.4)


func _input(event: InputEvent) -> void:
	# Nothing highlighted (e.g. after a tap): the first pad press picks the first button.
	for k: String in _pages:
		if _pages[k].visible:
			PadFocus.recover(event, get_viewport(), _first_focusable(_pages[k]))


func _unhandled_input(event: InputEvent) -> void:
	if _pages.create.visible and (event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")):
		var f := get_viewport().gui_get_focus_owner()
		for k: String in _rows:
			if _rows[k] == f:
				_cycle(k, -1 if event.is_action_pressed("ui_left") else 1)
				get_viewport().set_input_as_handled()
				return
	if event.is_action_pressed("ui_cancel"):
		if _pages.create.visible:
			_show("characters")
		elif _pages.characters.visible or _pages.tests.visible:
			_show("main")
		elif _pages.credits.visible:
			_show("settings")
		elif _pages.settings.visible:
			Settings.save_settings()
			_show("main")


# ------------------------------------------------------------------ backdrop

func _build_backdrop() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.07, 0.08, 0.07)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.4, 0.42, 0.4)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, 40, 0)
	light.light_energy = 1.4
	add_child(light)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-0.4, 0.2, -0.5)
	rim.light_color = Color(1.0, 0.8, 0.5)
	rim.light_energy = 1.5
	add_child(rim)
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, -0.02, 0.6)
	cam.fov = 40
	add_child(cam)
	_gun = Node3D.new()
	_gun.position = Vector3(0.1, 0.0, 0)
	add_child(_gun)
	var model: Node3D = load("res://assets/weapons/m1911/m1911.glb").instantiate()
	model.position = Vector3(0, 0, 0.03)
	_gun.add_child(model)
	# The character preview for the creator: in the starting clothes, on the right.
	_preview = CharacterModel.new()
	_preview.position = Vector3(0.85, -1.0, -2.8)
	_preview.visible = false
	add_child(_preview)
	var eq := Equipment.new()
	Profiles.start_kit(eq)
	for slot: String in eq.worn:
		_preview.equipment.equip(eq.worn[slot])


# ------------------------------------------------------------------ pages

func _panel() -> VBoxContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.05, 0.04, 0.8)
	style.set_content_margin_all(28)
	style.border_color = Color(0.5, 0.55, 0.4)
	style.set_border_width_all(2)
	panel.add_theme_stylebox_override("panel", style)
	panel.position = Vector2(80, 120)
	_ui.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	return box


func _title(box: VBoxContainer, text: String, size := 56) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(0.9, 0.85, 0.6))
	box.add_child(l)


func _button(box: Container, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(360, 64)
	b.add_theme_font_size_override("font_size", 30)
	b.pressed.connect(action)
	box.add_child(b)
	return b


func _page_main() -> Control:
	var box := _panel()
	_title(box, "LOOT SHOOT")
	var sub := Label.new()
	sub.text = "Tactical roguelike - test build"
	sub.add_theme_font_size_override("font_size", 22)
	box.add_child(sub)
	var pr := get_node_or_null("/root/Profiles")
	if pr and pr.notice != "":
		var n := Label.new()
		n.name = "Notice"
		n.text = pr.notice
		n.add_theme_font_size_override("font_size", 24)
		n.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45))
		n.autowrap_mode = TextServer.AUTOWRAP_WORD
		n.custom_minimum_size = Vector2(620, 0)
		box.add_child(n)
		pr.notice = ""
	_button(box, "Play", func(): _show("characters"))
	_button(box, "Test levels", func(): _show("tests"))
	_button(box, "Model viewer", func(): get_tree().change_scene_to_file("res://scenes/model_viewer.tscn"))
	_button(box, "Settings", func(): _show("settings"))
	_button(box, "Quit", func(): get_tree().quit())
	return box.get_parent()


## The old quick-play list: levels with the test kit, nothing saved.
func _page_tests() -> Control:
	var box := _panel()
	_title(box, "TEST LEVELS", 44)
	var sub := Label.new()
	sub.text = "Test kit (1911, M4, Ka-Bar). Nothing is saved."
	sub.add_theme_font_size_override("font_size", 22)
	box.add_child(sub)
	var go := func(path: String, title: String):
		Profiles.current = null
		Faction.test_pick = _test_who
		Loader.go(path, title)
	# Who's in them. Press to go round: random, then each faction.
	var who := _button(box, "", func(): pass)
	who.name = "Who"
	var show_who := func(): who.text = "Hostiles: %s" % ("Random" if _test_who == "random" else String(Faction.info(_test_who).name))
	who.pressed.connect(func():
		var order: Array = ["random"] + Faction.ALL
		_test_who = order[(order.find(_test_who) + 1) % order.size()]
		show_who.call())
	show_who.call()
	# Day or night, and which night vision helmet the test kit has. Press to go round.
	var when := _button(box, "", func(): pass)
	when.name = "When"
	var show_when := func(): when.text = "Time: " + ("Day" if not MapTypes.test_night else ("Night, no night vision" if MapTypes.test_nvg == 0 else "Night, Gen %d night vision" % MapTypes.test_nvg))
	when.pressed.connect(func():
		if not MapTypes.test_night:
			MapTypes.test_night = true
			MapTypes.test_nvg = 0
		elif MapTypes.test_nvg < 3:
			MapTypes.test_nvg += 1
		else:
			MapTypes.test_night = false
			MapTypes.test_nvg = 0
		show_when.call())
	show_when.call()
	# Two to a row: one long column ran off the bottom of the screen.
	var maps := GridContainer.new()
	maps.name = "Maps"
	maps.columns = 2
	maps.add_theme_constant_override("h_separation", 14)
	maps.add_theme_constant_override("v_separation", 14)
	box.add_child(maps)
	_button(maps, "Range", func(): go.call(RANGE_SCENE, "the range"))
	_button(maps, "Random mission", func():
		var t: Dictionary = MapTypes.pick()
		go.call(t.scene, t.name.to_lower()))
	_button(maps, "Suburban house", func(): go.call(MapTypes.get_type("suburban_house").scene, "suburban house"))
	_button(maps, "School", func(): go.call(MapTypes.get_type("school").scene, "school"))
	_button(maps, "Bank", func(): go.call(MapTypes.get_type("bank").scene, "bank"))
	_button(maps, "Movie theater", func(): go.call(MapTypes.get_type("theater").scene, "movie theater"))
	_button(maps, "Mall", func(): go.call(MapTypes.get_type("mall").scene, "mall"))
	_button(maps, "Hospital", func(): go.call(MapTypes.get_type("hospital").scene, "hospital"))
	_button(maps, "Hotel", func(): go.call(MapTypes.get_type("hotel").scene, "hotel"))
	_button(maps, "Department store", func(): go.call(MapTypes.get_type("department_store").scene, "department store"))
	_button(maps, "1995 shoot house", func(): go.call(HOUSE_SCENE, "1995 shoot house"))
	_button(box, "Back", func(): _show("main"))
	return box.get_parent()


# ------------------------------------------------------------------ characters

## Saved characters, newest played first: press one to play it. Delete asks twice.
func _fill_characters() -> void:
	var box: VBoxContainer = _pages.characters.get_child(0)
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	_title(box, "CHARACTERS", 44)
	var list := Profiles.list()
	if list.is_empty():
		var l := Label.new()
		l.text = "No characters yet."
		l.add_theme_font_size_override("font_size", 24)
		box.add_child(l)
	for p: Profile in list:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		box.add_child(row)
		var b := Button.new()
		b.name = "Play_" + p.id
		b.text = "%s\n%s" % [p.name, p.summary()]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(640, 84)
		b.add_theme_font_size_override("font_size", 24)
		b.pressed.connect(func(): Profiles.play(p))
		row.add_child(b)
		var d := Button.new()
		d.name = "Delete_" + p.id
		d.text = "Sure?" if _delete_armed == p.id else "Delete"
		d.custom_minimum_size = Vector2(150, 84)
		d.add_theme_font_size_override("font_size", 24)
		d.pressed.connect(func():
			if _delete_armed == p.id:
				Profiles.delete(p.id)
				_delete_armed = ""
			else:
				_delete_armed = p.id
			_show("characters"))
		row.add_child(d)
	_button(box, "New character", func(): _new_character())
	_button(box, "Back", func(): _show("main"))
	PadFocus.wrap(PadFocus.focusables(box))


func _new_character() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_look = {skin = rng.randi() % Appearance.SKIN_TONES.size(), hair_color = rng.randi() % 6, hair = rng.randi_range(1, 2),
		beard = rng.randi() % BEARDS.size(), eyes = rng.randi() % Appearance.EYES.size(), height = 1}
	_ironman = false
	_trust_fund = false
	_name_edit.text = FIRST_NAMES[rng.randi() % FIRST_NAMES.size()]
	_show("create")


func _page_create() -> Control:
	var box := _panel()
	_title(box, "NEW CHARACTER", 44)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	box.add_child(name_row)
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Name"
	_name_edit.max_length = 24
	_name_edit.custom_minimum_size = Vector2(380, 64)
	_name_edit.add_theme_font_size_override("font_size", 30)
	name_row.add_child(_name_edit)
	var rnd := Button.new()
	rnd.text = "Random"
	rnd.custom_minimum_size = Vector2(160, 64)
	rnd.add_theme_font_size_override("font_size", 26)
	rnd.pressed.connect(func(): _name_edit.text = FIRST_NAMES[randi() % FIRST_NAMES.size()])
	name_row.add_child(rnd)
	for k: String in ["skin", "hair_color", "hair", "beard", "eyes", "height"]:
		var b := Button.new()
		b.name = "Row_" + k
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(560, 56)
		b.add_theme_font_size_override("font_size", 26)
		b.pressed.connect(func(): _cycle(k, 1))
		box.add_child(b)
		_rows[k] = b
	var iron := CheckButton.new()
	iron.name = "Ironman"
	iron.text = "Ironman (permadeath)"
	iron.add_theme_font_size_override("font_size", 26)
	iron.toggled.connect(func(on: bool):
		_ironman = on
		_update_create())
	box.add_child(iron)
	var fund := CheckButton.new()
	fund.name = "TrustFund"
	fund.text = "Trust Fund (quirk)"
	fund.add_theme_font_size_override("font_size", 26)
	fund.toggled.connect(func(on: bool):
		_trust_fund = on
		_update_create())
	box.add_child(fund)
	var note := Label.new()
	note.name = "Note"
	note.add_theme_font_size_override("font_size", 20)
	note.add_theme_color_override("font_color", Color(0.75, 0.75, 0.68))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.custom_minimum_size = Vector2(560, 0)
	box.add_child(note)
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 14)
	box.add_child(last)
	_button(last, "Create and play", func(): _create())
	_button(last, "Back", func(): _show("characters")).custom_minimum_size.x = 186
	return box.get_parent()


func _option_count(k: String) -> int:
	match k:
		"skin": return Appearance.SKIN_TONES.size()
		"hair_color": return Appearance.HAIR.size()
		"hair": return HAIR_STYLES.size()
		"beard": return BEARDS.size()
		"eyes": return Appearance.EYES.size()
		_: return HEIGHTS.size()


func _cycle(k: String, step: int) -> void:
	_look[k] = posmod(int(_look[k]) + step, _option_count(k))
	_update_create()


func _appearance() -> Appearance:
	var a := Appearance.new()
	a.skin_tone = Appearance.SKIN_TONES[_look.skin]
	a.hair_color = Appearance.HAIR[_look.hair_color]
	a.eye_color = Appearance.EYES[_look.eyes]
	a.scalp_hair = HAIR_STYLES[_look.hair][1]
	a.beard = BEARDS[_look.beard][1]
	a.height = HEIGHTS[_look.height][1]
	a.brows = 1.0
	a.underwear_color = Appearance.UNDERWEAR[0]
	return a


func _update_create() -> void:
	var names := {skin = "Skin tone", hair_color = "Hair colour", hair = "Hair", beard = "Beard", eyes = "Eye colour", height = "Height"}
	for k: String in _rows:
		var v: String
		match k:
			"hair": v = HAIR_STYLES[_look.hair][0]
			"beard": v = BEARDS[_look.beard][0]
			"height": v = HEIGHTS[_look.height][0]
			_: v = "%d of %d" % [int(_look[k]) + 1, _option_count(k)]
		_rows[k].text = "<  %s:  %s  >" % [names[k], v]
	var note: Label = _pages.create.find_child("Note", true, false) if _pages.has("create") else null
	if note:
		note.text = ("Ironman: one life. If this character dies on a mission, the character and everything they own are deleted." if _ironman
			else "Standard: if you die on a mission you lose what you were carrying. Your stash house is kept.")
	if note and _trust_fund:
		note.text += "\nTrust Fund: starts with $5,000 extra, earns 25% less XP forever."
	var fund: CheckButton = _pages.create.find_child("TrustFund", true, false) if _pages.has("create") else null
	if fund and fund.button_pressed != _trust_fund:
		fund.set_pressed_no_signal(_trust_fund)
	var iron: CheckButton = _pages.create.find_child("Ironman", true, false) if _pages.has("create") else null
	if iron and iron.button_pressed != _ironman:
		iron.set_pressed_no_signal(_ironman)
	if _preview:
		_preview.appearance = _appearance()
		_preview.apply_appearance()


func _create() -> void:
	var p := Profiles.create(_name_edit.text, _appearance(), _ironman, _trust_fund)
	Profiles.play(p)


func _page_settings() -> Control:
	var panel := SettingsPanel.new([["Credits", func(): _show("credits")]])
	panel.position = Vector2(80, 120)
	panel.closed.connect(func(): _show("main"))
	_ui.add_child(panel)
	return panel


func _page_credits() -> Control:
	var box := _panel()
	_title(box, "CREDITS", 44)
	for row: Array in CREDITS:
		if row[1] == "":
			continue
		var head := Label.new()
		head.text = row[0]
		head.add_theme_font_size_override("font_size", 20)
		head.add_theme_color_override("font_color", Color(0.65, 0.68, 0.6))
		box.add_child(head)
		var who := Label.new()
		who.text = row[1]
		who.add_theme_font_size_override("font_size", 28)
		box.add_child(who)
	_button(box, "Back", func(): _show("settings"))
	return box.get_parent()


func _show(page: String) -> void:
	if page == "characters":
		_fill_characters()
	if page == "create":
		_update_create()
	if page != "characters":
		_delete_armed = ""
	for k: String in _pages:
		_pages[k].visible = k == page
	# The character turns on the right while you make one; the 1911 otherwise.
	if _preview:
		_preview.visible = page == "create"
	if _gun:
		_gun.visible = page != "create"
	# Focus the first button so the D-pad works straight away.
	var first: Control = _first_focusable(_pages[page])
	if first:
		first.grab_focus.call_deferred()


func _first_focusable(node: Node) -> Control:
	for c in node.get_children():
		if c is Button or c is HSlider:
			return c
		var f := _first_focusable(c)
		if f:
			return f
	return null
