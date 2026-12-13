class_name HitLog
extends PanelContainer
## The hit log on the pause menu: every hit you've made this round, newest first, on
## the left; the x-ray of the one highlighted on the right, replayed from the hit camera's
## history (the same box, held up instead of fading). D-pad / stick: move through the
## hits. B: back to the pause menu.

signal closed

var source: HitCam            ## The HUD's hit camera (its history).
var _list: VBoxContainer
var _scroll: ScrollContainer
var _view: HitCam
var _empty: Label
var _count: Label
var buttons: Array[Button] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.88)
	style.set_content_margin_all(24)
	add_theme_stylebox_override("panel", style)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	add_child(outer)
	var head := HBoxContainer.new()
	outer.add_child(head)
	var title := Label.new()
	title.text = "HIT LOG"
	title.add_theme_font_size_override("font_size", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_count = Label.new()
	_count.add_theme_font_size_override("font_size", 20)
	_count.add_theme_color_override("font_color", Color(0.67, 0.67, 0.73))
	head.add_child(_count)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	outer.add_child(row)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(560, 470)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	_empty = Label.new()
	_empty.text = "No hits yet this round."
	_empty.add_theme_font_size_override("font_size", 22)
	_empty.add_theme_color_override("font_color", Color(0.67, 0.67, 0.73))
	_list.add_child(_empty)
	_view = HitCam.new()
	_view.docked = false
	_view.hold = true
	_view.custom_minimum_size = Vector2(440, 470)
	row.add_child(_view)
	var hint := Label.new()
	hint.text = "D-pad / stick: choose a hit    B: back"
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color(0.67, 0.67, 0.73))
	outer.add_child(hint)


## Fill the list from the hit camera's history and show the newest hit.
func open() -> void:
	for b in buttons:
		b.queue_free()
	buttons.clear()
	var hist: Array = source.history if source else []
	_empty.visible = hist.is_empty()
	_count.text = "%d hit%s this round" % [hist.size(), "" if hist.size() == 1 else "s"]
	_view.visible = false
	for i in range(hist.size() - 1, -1, -1):
		var rec: Dictionary = hist[i]
		var b := Button.new()
		b.text = "#%d   %s" % [rec.n, rec.line]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(540, 52)
		b.add_theme_font_size_override("font_size", 19)
		b.add_theme_color_override("font_color", rec.color)
		b.add_theme_color_override("font_focus_color", rec.color.lightened(0.3))
		b.focus_entered.connect(func():
			_view.replay(rec)
			_scroll.ensure_control_visible(b))
		b.pressed.connect(func(): _view.replay(rec))   # A replays the draw-in
		_list.add_child(b)
		buttons.append(b)
	PadFocus.wrap(buttons)
	if not buttons.is_empty():
		buttons[0].grab_focus.call_deferred()


func first_control() -> Control:
	return buttons[0] if not buttons.is_empty() else null


func close() -> void:
	_view.visible = false
	closed.emit()
