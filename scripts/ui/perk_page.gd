class_name PerkPage
extends PanelContainer
## The perk screen: a tab per tree (L1 / R1), its perks in columns by tier, and what the
## highlighted one does along the bottom. A picks a perk, A again buys it. Opened from the
## Character page (pause menu) and from the laptop; perks can't be bought on a mission.

signal closed

const COL_W := 396.0
const GREEN := Color(0.45, 0.85, 0.5)
const AMBER := Color(1.0, 0.8, 0.35)
const GREY := Color(0.6, 0.62, 0.66)

var player: Node
var perks: Perks
var tree_id := "marksman"
var buttons := {}                 ## perk id -> Button, for the tree that's showing
var _armed := ""                  ## Pressed once: the next press buys it.
var _current := ""                ## The highlighted perk.
var _title: Label
var _points: Label
var _bar: ProgressBar
var _xp: Label
var _tabs := {}
var _body: HBoxContainer
var _name: Label
var _text: Label
var _status: Label
var _audio: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.035, 0.04, 0.97)
	style.border_color = Color(0.3, 0.34, 0.36)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(26)
	add_theme_stylebox_override("panel", style)
	custom_minimum_size = Vector2(1700, 960)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	add_child(box)

	var head := HBoxContainer.new()
	box.add_child(head)
	_title = _label(head, "", 34)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_points = _label(head, "", 30, AMBER)
	var prog := HBoxContainer.new()
	prog.add_theme_constant_override("separation", 18)
	box.add_child(prog)
	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.step = 0.001
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(1000, 18)
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prog.add_child(_bar)
	_xp = _label(prog, "", 22, GREY)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 5)
	box.add_child(tabs)
	_label(tabs, "L1 ", 22, GREY)
	for t: String in PerkDB.TREES:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE        # the D-pad stays on the perks; L1 / R1 or a tap changes tree
		b.custom_minimum_size = Vector2(100, 60)             # fifteen of them across: the name, and how many you own under it
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(show_tree.bind(t))
		tabs.add_child(b)
		_tabs[t] = b
	_label(tabs, " R1", 22, GREY)

	_body = HBoxContainer.new()
	_body.add_theme_constant_override("separation", 18)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_body)

	var foot := VBoxContainer.new()
	foot.custom_minimum_size = Vector2(0, 156)
	foot.add_theme_constant_override("separation", 6)
	box.add_child(foot)
	_name = _label(foot, "", 30)
	_text = _label(foot, "", 26, Color(0.85, 0.88, 0.85))
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(1640, 0)
	_status = _label(foot, "", 24, AMBER)
	var last := HBoxContainer.new()
	box.add_child(last)
	var hint := _label(last, "A: buy     L1 / R1: tree     B: back", 20, GREY)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var back := Button.new()                         # to tap on a phone; a pad has B
	back.text = "Back"
	back.focus_mode = Control.FOCUS_NONE
	back.custom_minimum_size = Vector2(170, 50)
	back.add_theme_font_size_override("font_size", 24)
	back.pressed.connect(close)
	last.add_child(back)

	_audio = AudioStreamPlayer.new()
	if ResourceLoader.exists("res://assets/audio/perk_buy.wav"):
		_audio.stream = load("res://assets/audio/perk_buy.wav")
	add_child(_audio)


func _label(into: Control, text: String, size_px: int, color := Color(0.94, 0.94, 0.9)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	into.add_child(l)
	return l


func open(p: Node) -> void:
	player = p
	perks = p.perks
	visible = true
	# A new character with basics still to learn starts on the Basics tab.
	if tree_id == "marksman" and perks != null:
		for b: String in Perks.BASICS:
			if not perks.has(b):
				tree_id = "basics"
				break
	show_tree(tree_id)


func close() -> void:
	if not visible:
		return
	visible = false
	_armed = ""
	var f := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if f and is_ancestor_of(f):
		f.release_focus()
	closed.emit()


## The perk the highlight starts on (for PadFocus).
func first_control() -> Control:
	return buttons.values()[0] if not buttons.is_empty() else null


func show_tree(t: String) -> void:
	tree_id = t
	_armed = ""
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	buttons.clear()
	# Tiers side by side; quirks and Ironman perks have none, so they fill columns of five.
	var columns: Array = []
	if PerkDB.in_tree(t, 1).is_empty():
		var all := PerkDB.in_tree(t)
		for i in range(0, all.size(), 5):
			columns.append([PerkDB.TREE_NOTES[t] if i == 0 else " ", all.slice(i, i + 5)])
		if t == "ironman":
			columns[0][0] += "\n%d points each" % Perks.IRON_COST
			columns[1][0] = " \n "
	else:
		for tier in [1, 2, 3, 4]:
			var cost: int = Perks.COST[tier]
			var head := "TIER %d" % tier if tier < 4 else "CAPSTONE"
			var need: int = Perks.NEEDS[tier]
			head += "  -  %d point%s" % [cost, "" if cost == 1 else "s"]
			if need > 0:
				head += "\nneeds %d %s perks" % [need, PerkDB.TREE_NAMES[t]]
			else:
				head += "\nopen from the start"
			columns.append([head, PerkDB.in_tree(t, tier)])
	for col: Array in columns:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 10)
		v.custom_minimum_size = Vector2(COL_W, 0)
		_body.add_child(v)
		if col[0] != "":
			_label(v, col[0], 20, GREY)
		for id: String in col[1]:
			var b := Button.new()
			b.name = "Perk_" + id
			b.custom_minimum_size = Vector2(COL_W, 72)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_font_size_override("font_size", 25)
			b.pressed.connect(_press.bind(id))
			b.focus_entered.connect(_highlight.bind(id))
			v.add_child(b)
			buttons[id] = b
	_refresh()
	var first := first_control()
	if first:
		_highlight(buttons.keys()[0])
		first.grab_focus.call_deferred()


func _on_mission() -> bool:
	var pr := get_node_or_null("/root/Profiles")
	return pr != null and pr.on_mission()


func _refresh() -> void:
	var pr := get_node_or_null("/root/Profiles")
	_title.text = "PERKS  -  %s" % (pr.current.name if pr and pr.current else "Test character (nothing here is saved)")
	var left := perks.points_left()
	_points.text = "%d point%s to spend" % [left, "" if left == 1 else "s"]
	_points.add_theme_color_override("font_color", AMBER if left > 0 else GREY)
	var lv := perks.level()
	_bar.value = perks.progress()
	_xp.text = "LEVEL %d" % lv
	if lv < Perks.MAX_LEVEL:
		_xp.text += "     %d / %d XP to level %d" % [perks.xp, Perks.xp_for(lv + 1), lv + 1]
	for t: String in _tabs:
		var b: Button = _tabs[t]
		var n := perks.count_in(t)
		b.text = PerkDB.TREE_NAMES[t] + ("\n%d" % n if n > 0 else "")
		var here := t == tree_id
		b.add_theme_color_override("font_color", Color(1, 1, 1) if here else GREY)
		b.add_theme_stylebox_override("normal", _box(Color(0.2, 0.25, 0.27) if here else Color(0.08, 0.09, 0.1), Color(0.5, 0.6, 0.6) if here else Color(0.18, 0.2, 0.2), 2))
	for id: String in buttons:
		var b: Button = buttons[id]
		var info := PerkDB.info(id)
		var state := ""
		var fg := GREY
		var bg := Color(0.07, 0.08, 0.09)
		var edge := Color(0.16, 0.18, 0.19)
		if perks.has(id):
			state = "OWNED"
			fg = Color(0.85, 1.0, 0.87)
			bg = Color(0.1, 0.24, 0.13)
			edge = Color(0.3, 0.6, 0.36)
		elif not info.ready:
			state = "coming soon"
			fg = Color(0.46, 0.48, 0.5)
		elif perks.why_not(id) == "":
			fg = Color(1, 1, 1)
			bg = Color(0.16, 0.17, 0.12)
			edge = Color(0.6, 0.5, 0.22)
		b.text = "  %s%s" % [info.name, ("\n  " + state) if state != "" else ""]
		b.add_theme_color_override("font_color", fg)
		b.add_theme_color_override("font_focus_color", fg.lightened(0.3))
		b.add_theme_color_override("font_hover_color", fg.lightened(0.3))
		b.add_theme_color_override("font_pressed_color", fg)
		b.add_theme_font_size_override("font_size", 25 if state == "" else 21)
		b.add_theme_stylebox_override("normal", _box(bg, edge, 2))
		b.add_theme_stylebox_override("hover", _box(bg.lightened(0.06), edge.lightened(0.2), 2))
		b.add_theme_stylebox_override("pressed", _box(bg.lightened(0.12), edge, 2))
		b.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), Color(1, 1, 1), 4))
	if _current != "":
		_describe()


static func _box(bg: Color, edge: Color, width: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.draw_center = bg.a > 0.0
	s.border_color = edge
	s.set_border_width_all(width)
	s.set_corner_radius_all(4)
	return s


func _highlight(id: String) -> void:
	if id != _armed:
		_armed = ""
	_current = id
	_describe()


func _describe() -> void:
	var info := PerkDB.info(_current)
	_name.text = info.name
	_text.text = info.text
	var why := perks.why_not(_current)
	var color := GREY
	if perks.has(_current):
		why = "Yours."
		color = GREEN
		if _droppable(_current):
			why = "Yours. A drops it." if _armed != _current else "Press A again to drop it."
	elif why == "":
		var cost := Perks.cost(_current)
		color = AMBER
		if _on_mission():
			why = "You can buy perks back at the cabin, not on a mission."
		elif _armed == _current:
			why = "Press A again to take it. You can drop it later." if cost == 0 else "Press A again to buy it for %d point%s. There's no taking it back." % [cost, "" if cost == 1 else "s"]
		else:
			why = "Free" if cost == 0 else "%d point%s" % [cost, "" if cost == 1 else "s"]
	else:
		why += "."
	_status.text = why
	_status.add_theme_color_override("font_color", color)


## A quirk can be dropped again, at home.
func _droppable(id: String) -> bool:
	return perks.has(id) and PerkDB.info(id).tree == "quirks" and id != "trust_fund" and not _on_mission()


## A on a perk: the first press asks, the second buys.
func _press(id: String) -> void:
	_current = id
	var drop := _droppable(id)
	if not drop and (perks.why_not(id) != "" or _on_mission()):
		_armed = ""
		_describe()
		return
	if _armed != id:
		_armed = id
		_describe()
		return
	_armed = ""
	if perks.drop(id) if drop else perks.buy(id):
		if _audio.stream and not drop:
			_audio.play()
		player.perks_changed()
		var pr := get_node_or_null("/root/Profiles")
		if pr and pr.current:
			pr.perks_changed()
			get_tree().call_group("home", "perks_changed")
			pr.store_player(player)
		_refresh()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("cover") or event.is_action_pressed("vault"):
		var i := PerkDB.TREES.find(tree_id) + (1 if event.is_action_pressed("vault") else -1)
		show_tree(PerkDB.TREES[posmod(i, PerkDB.TREES.size())])
		get_viewport().set_input_as_handled()
	elif PadFocus.recover(event, get_viewport(), first_control()):
		return
