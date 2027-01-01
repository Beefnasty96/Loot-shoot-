class_name LaptopScreen
extends CanvasLayer
## What's on the stash house laptop: your character's record and the mission
## board: three jobs (a map type and a layout each). Pick one and you're sent in
## with what you're wearing. Clear the place, get back to where you came in and
## extract to keep what you carry; die and it's gone. B or Close shuts it.

signal closed

var player: Player
var _panel: PanelContainer
var _body: VBoxContainer
var perk_page: PerkPage           ## The perk trees, over the laptop.
var tab := "jobs"                 ## Which tab is showing: "jobs" (the mission board) or "duels".


func _ready() -> void:
	layer = 20
	add_to_group("laptop_screen")
	_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.1, 0.12, 0.97)
	style.border_color = Color(0.3, 0.55, 0.62)
	style.set_border_width_all(3)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(28)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.custom_minimum_size = Vector2(1000, 640)
	add_child(_panel)
	_panel.resized.connect(func():          # (how tall it is depends on the jobs and what perks add)
		_panel.position = (get_viewport().get_visible_rect().size - _panel.size) / 2.0)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 12)
	_panel.add_child(_body)
	perk_page = PerkPage.new()
	perk_page.visible = false
	add_child(perk_page)
	perk_page.resized.connect(func():
		perk_page.position = (get_viewport().get_visible_rect().size - perk_page.size) / 2.0)
	perk_page.closed.connect(func():
		_panel.visible = true
		_fill()
		var b := _body.find_child("Perks", false, false) as Button
		if b:
			b.grab_focus.call_deferred())
	visible = false


func is_open() -> bool:
	return visible


func open(p: Player) -> void:
	player = p
	_fill()
	visible = true
	get_tree().set_group("notice", "visible", false)
	p.ui_locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var first := _first_button()
	if first:
		first.grab_focus.call_deferred()


func close() -> void:
	if not visible:
		return
	visible = false
	perk_page.visible = false
	_panel.visible = true
	get_tree().set_group("notice", "visible", true)
	if player:
		player.ui_locked = false
	var f := get_viewport().gui_get_focus_owner()
	if f:
		f.release_focus()
	closed.emit()


func _input(event: InputEvent) -> void:
	if not visible or perk_page.visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()
		return
	PadFocus.recover(event, get_viewport(), _first_button())


func _label(text: String, size: int, color := Color(0.8, 0.92, 0.95)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	_body.add_child(l)
	return l


func _fill() -> void:
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_panel.reset_size.call_deferred()
	var pr := get_node_or_null("/root/Profiles")
	var prof: Profile = pr.current if pr else null
	_label("FIELD OPS", 46, Color(0.55, 0.9, 1.0))
	if prof:
		_label("%s   -   LEVEL %d%s" % [prof.name, prof.perks.level(), "   -   IRONMAN" if prof.ironman else ""], 30)
		_label("Missions %d    Extracted %d    Bonuses %d    Duels won %d    Deaths %d    Kills %d    Cash $%d" % [prof.stats.missions, prof.stats.extracts,
			int(prof.stats.get("bonuses", 0)), int(prof.stats.get("duels", 0)), prof.stats.deaths, prof.stats.kills, prof.money], 22, Color(0.65, 0.78, 0.8))
	else:
		_label("No character (test level)", 26)
	# Two tabs: the ordinary jobs, and the duels.
	var tabs := HBoxContainer.new()
	tabs.name = "Tabs"
	tabs.add_theme_constant_override("separation", 12)
	_body.add_child(tabs)
	for id: String in ["jobs", "duels"]:
		var tb := Button.new()
		tb.name = "Tab_" + id
		tb.text = "MISSION BOARD" if id == "jobs" else "DUELS"
		tb.toggle_mode = true
		tb.button_pressed = tab == id
		tb.custom_minimum_size = Vector2(300, 54)
		tb.add_theme_font_size_override("font_size", 26)
		tb.add_theme_color_override("font_color", Color(0.55, 0.9, 1.0) if tab == id else Color(0.6, 0.7, 0.72))
		tb.pressed.connect(func():
			tab = id
			_fill()
			(_body.find_child("Tab_" + id, true, false) as Button).grab_focus.call_deferred())
		tabs.add_child(tb)
	if tab == "duels":
		_label("One opponent, one life each. Kill him, get back to where you came in, and the prize is yours.\nHe knows the rules too: he hunts you, fights from cover and doesn't run. Each duel has a bonus as well.", 22, Color(0.65, 0.78, 0.8))
	else:
		_label("Clear the place, get back to where you came in, extract. You go in with what you're wearing.\nEach job has a bonus: kit up for it if you want the extra pay. Skip it and you just don't get the bonus.", 22, Color(0.65, 0.78, 0.8))
	if prof:
		if prof.offers.is_empty():
			pr.roll_offers(prof)
		if prof.duels.size() != pr.DUEL_ORDER.size():
			pr.roll_duels(prof)
			pr.save(prof)
		var added := false
		for o: Dictionary in prof.offers:
			if not o.has("bonus"):
				MissionBonus.ensure(o)
				added = true
		if added:
			pr.save(prof)
		for o: Dictionary in (prof.duels if tab == "duels" else prof.offers):
			var t := MapTypes.get_type(String(o.type))
			var duel := String(o.get("duel", ""))
			var b := Button.new()
			if duel != "":
				b.name = "Duel_" + duel
				b.text = "%s   -   %s%s   -   against one %s   -   layout %06d   -   prize $%d" % [pr.DUEL[duel].name, t.get("name", "?"),
					"  (NIGHT)" if o.get("night", false) else "", Faction.title(String(o.get("faction", "")), String(pr.DUEL[duel].rank)), int(o.seed), int(o.reward)]
				var gun := ItemDB.get_def(String(o.get("leader_gun", "")))
				if gun and player and player.perks.has("case_the_joint"):
					b.text += "\n      he carries: %s" % gun.display_name
			else:
				b.name = "Mission_%s_%d" % [o.type, int(o.seed)]
				b.text = "%s%s   -   %s   -   layout %06d   -   pays $%d + $%d a kill" % [t.get("name", "?"), "  (NIGHT)" if o.get("night", false) else "",
					Faction.info(String(o.get("faction", ""))).name, int(o.seed), int(o.reward), pr.PER_KILL]
				if player and player.perks.has("case_the_joint"):
					b.text += "\n%s" % intel(o)
			var bl := MissionBonus.board_line(o)
			if bl != "":
				b.text += "\n      " + bl
				b.add_theme_color_override("font_color", Color(0.85, 0.92, 0.95))
			var nl := Night.board_line(o)
			if nl != "":
				b.text += "\n      " + nl
				b.add_theme_color_override("font_color", Color(0.72, 0.8, 1.0))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.custom_minimum_size = Vector2(900, 56)
			b.add_theme_font_size_override("font_size", 24)
			b.pressed.connect(func():
				close()
				pr.start_mission(o, player))
			_body.add_child(b)
		var warn := "Ironman: if you die, this character is gone." if prof.ironman else "If you die, you lose everything you carry in. Your stash stays here."
		_label(warn, 20, Color(0.95, 0.7, 0.4))
	else:
		_label("Pick a character from the main menu to take missions.", 22)
	if prof and player and prof.perks.has("insurance") and not prof.ironman:
		var cost: int = pr.premium(player)
		var ins := Button.new()
		ins.name = "Insurance"
		ins.text = "Insurance: %s   -   $%d a mission for what you have on you now" % ["ON" if prof.insure else "OFF", cost]
		if prof.insure and prof.money < cost:
			ins.text += "   (you can't afford it)"
		ins.custom_minimum_size = Vector2(900, 52)
		ins.alignment = HORIZONTAL_ALIGNMENT_LEFT
		ins.add_theme_font_size_override("font_size", 24)
		ins.add_theme_color_override("font_color", Color(0.6, 0.95, 0.6) if prof.insure else Color(0.8, 0.85, 0.85))
		ins.pressed.connect(func():
			prof.insure = not prof.insure
			pr.save(prof)
			_fill()
			(_body.find_child("Insurance", false, false) as Button).grab_focus.call_deferred())
		_body.add_child(ins)
	if player:
		var pk: Perks = player.perks
		var left := pk.points_left()
		var perks_b := Button.new()
		perks_b.name = "Perks"
		perks_b.text = "Perks" if left == 0 else "Perks   -   %d point%s to spend" % [left, "" if left == 1 else "s"]
		perks_b.custom_minimum_size = Vector2(240, 60)
		perks_b.add_theme_font_size_override("font_size", 26)
		if left > 0:
			perks_b.add_theme_color_override("font_color", Color(1.0, 0.8, 0.35))
		perks_b.pressed.connect(func():
			_panel.visible = false
			perk_page.open(player))
		_body.add_child(perks_b)
	var close_b := Button.new()
	close_b.name = "Close"
	close_b.text = "Close"
	close_b.custom_minimum_size = Vector2(240, 60)
	close_b.add_theme_font_size_override("font_size", 26)
	close_b.pressed.connect(close)
	_body.add_child(close_b)


## Case the Joint: what the board says about a job.
static func intel(o: Dictionary) -> String:
	var range_of: Array = load("res://scripts/save/profiles.gd").HOSTILES.get(String(o.type), [4, 16])
	var text := "      %d to %d %s" % [range_of[0], range_of[1], String(Faction.info(String(o.get("faction", ""))).count).to_lower()]
	var gun := ItemDB.get_def(String(o.get("leader_gun", "")))
	return text + ("   -   their leader carries: %s" % gun.display_name if gun else "")


func _first_button() -> Button:
	for c in _body.get_children():
		if c is Button and not c.disabled:
			return c                      # (the first job: the tabs are a row above it, one press up)
	return null
