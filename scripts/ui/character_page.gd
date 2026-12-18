class_name CharacterPage
extends PanelContainer
## The Character page on the pause menu: your four stats, each with its level, how far
## you are to the next one, what it does for you now, and how it's trained. B: back.

signal closed

var player: Node
var _title: Label
var _rows := {}               ## stat -> {level: Label, bar: ProgressBar, effect: Label}
var _stamina: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.88)
	style.set_content_margin_all(26)
	add_theme_stylebox_override("panel", style)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 14)
	add_child(outer)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 30)
	outer.add_child(_title)
	var how := {
		strength = "Trained by moving under a load (from 22 lb up) and by knife hits.",
		stamina = "Trained by sprinting, jumping and vaulting.",
		agility = "Trained by moving about: more for sprinting and vaulting.",
		marksmanship = "Trained by hitting people and targets; a little by every shot and reload.",
	}
	for st: String in Skills.STATS:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		outer.add_child(box)
		var head := HBoxContainer.new()
		box.add_child(head)
		var name := Label.new()
		name.text = String(Skills.NAMES[st]).to_upper()
		name.custom_minimum_size = Vector2(230, 0)
		name.add_theme_font_size_override("font_size", 24)
		head.add_child(name)
		var lv := Label.new()
		lv.custom_minimum_size = Vector2(170, 0)
		lv.add_theme_font_size_override("font_size", 24)
		head.add_child(lv)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(340, 22)
		bar.max_value = 1.0
		bar.step = 0.001
		bar.show_percentage = false
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(bar)
		var eff := Label.new()
		eff.add_theme_font_size_override("font_size", 20)
		eff.add_theme_color_override("font_color", Color(0.75, 0.9, 0.75))
		box.add_child(eff)
		var note := Label.new()
		note.text = how[st]
		note.add_theme_font_size_override("font_size", 18)
		note.add_theme_color_override("font_color", Color(0.67, 0.67, 0.73))
		box.add_child(note)
		_rows[st] = {level = lv, bar = bar, effect = eff}
	_stamina = Label.new()
	_stamina.add_theme_font_size_override("font_size", 20)
	outer.add_child(_stamina)
	var hint := Label.new()
	hint.text = "Stats are kept when a standard character dies.    B: back"
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color(0.67, 0.67, 0.73))
	outer.add_child(hint)


func open() -> void:
	if player == null:
		return
	var sk: Skills = player.skills
	var pr := get_node_or_null("/root/Profiles")
	var who: String = pr.current.name if pr and pr.current else "Test character"
	_title.text = "CHARACTER  -  %s" % who
	for st: String in Skills.STATS:
		var r: Dictionary = _rows[st]
		var lv := sk.lvl(st)
		(r.level as Label).text = "Level %d / %d" % [lv, Skills.MAX_LEVEL]
		(r.bar as ProgressBar).value = sk.progress(st)
		(r.effect as Label).text = effect_text(sk, st)
	_stamina.text = "Stamina now: %d / %d%s" % [roundi(player.stamina.value), roundi(player.stamina.max_value), "  (winded)" if player.stamina.winded else ""]


## What the stat does for you at its level, in words and numbers.
static func effect_text(sk: Skills, st: String) -> String:
	var pct := roundi((sk.bonus(st) - 1.0) * 100.0)
	match st:
		"strength":
			return "+%d%%: slowed from %s (not %s), can't sprint from %s; knife hits +%d%%" % [pct,
				Units.pounds(Encumbrance.COMFORT_KG * sk.bonus(st)), Units.pounds(Encumbrance.COMFORT_KG),
				Units.pounds(Encumbrance.OVERWEIGHT_KG * sk.bonus(st)), pct]
		"stamina":
			return "+%d%%: a %d-point meter (about %d s of sprinting), refills %d%% faster" % [pct,
				roundi(sk.stamina_max()), roundi(sk.stamina_max() / Stamina.SPRINT_DRAIN), pct]
		"agility":
			return "+%d%%: walking, sprinting, crouching and vaulting speed" % pct
		"marksmanship":
			return "+%d%%: recoil, aim spread and reload times cut to %d%%" % [pct, roundi(100.0 / sk.handling_mult())]
	return ""


func close() -> void:
	closed.emit()
