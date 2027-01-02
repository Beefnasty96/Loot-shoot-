class_name LaptopScreen
extends CanvasLayer
## What's on the stash house laptop: your character's record and the mission
## board: three jobs (a map type and a layout each). Pick one and you're sent in
## with what you're wearing. Clear the place, get back to where you came in and
## extract to keep what you carry; die and it's gone. B or Close shuts it.
## Three more tabs: the duels, the crew you bring to them, and Zombies (pick a map:
## rounds of the dead, with your own kit left at home).

signal closed

var player: Player
var _panel: PanelContainer
var _body: VBoxContainer
var perk_page: PerkPage           ## The perk trees, over the laptop.
var tab := "jobs"                 ## Which tab is showing: "jobs" (the mission board), "duels", "crew" or "zombies".
var duel_size := 1                ## Which duels are listed: 1v1, 2v2 or 3v3.
var crew_open := ""               ## Whose upgrades are showing on the crew tab (Crew id).
const TABS := {jobs = "MISSION BOARD", duels = "DUELS", crew = "CREW", zombies = "ZOMBIES"}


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
	# Four tabs: the ordinary jobs, the duels, who you bring to them, and Zombies.
	var tabs := HBoxContainer.new()
	tabs.name = "Tabs"
	tabs.add_theme_constant_override("separation", 12)
	_body.add_child(tabs)
	for id: String in TABS:
		var tb := Button.new()
		tb.name = "Tab_" + id
		tb.text = TABS[id]
		tb.toggle_mode = true
		tb.button_pressed = tab == id
		tb.custom_minimum_size = Vector2(300, 54)
		tb.add_theme_font_size_override("font_size", 26)
		tb.add_theme_color_override("font_color", Color(0.55, 0.9, 1.0) if tab == id else Color(0.6, 0.7, 0.72))
		tb.pressed.connect(func():
			tab = id
			crew_open = ""
			_fill()
			(_body.find_child("Tab_" + id, true, false) as Button).grab_focus.call_deferred())
		tabs.add_child(tb)
	if tab == "crew":
		_fill_crew(pr, prof)
	elif tab == "duels":
		var sizes := HBoxContainer.new()
		sizes.name = "Sizes"
		sizes.add_theme_constant_override("separation", 12)
		_body.add_child(sizes)
		for n: int in pr.DUEL_SIZES if pr else [1, 2, 3]:
			var sb := Button.new()
			sb.name = "Size_%d" % n
			sb.text = "%d v %d" % [n, n]
			sb.toggle_mode = true
			sb.button_pressed = duel_size == n
			sb.custom_minimum_size = Vector2(160, 50)
			sb.add_theme_font_size_override("font_size", 26)
			sb.add_theme_color_override("font_color", Color(0.55, 0.9, 1.0) if duel_size == n else Color(0.6, 0.7, 0.72))
			sb.pressed.connect(func():
				duel_size = n
				_fill()
				(_body.find_child("Size_%d" % n, true, false) as Button).grab_focus.call_deferred())
			sizes.add_child(sb)
		if duel_size == 1:
			_label("One opponent, one life each. Kill him, get back to where you came in, and the prize is yours.\nHe knows the rules too: he hunts you, fights from cover and doesn't run. Each duel has a bonus as well.", 22, Color(0.65, 0.78, 0.8))
		else:
			_label("%d against %d, one life each. If you die it's over, whoever's left. Your people who live get upgrade points." % [duel_size, duel_size], 22, Color(0.65, 0.78, 0.8))
			var with_you: Array = Crew.going(prof, duel_size).map(func(m): return m.name) if prof else []
			var short: int = duel_size - 1 - with_you.size()
			var who := _label("With you: %s%s" % [", ".join(with_you) if not with_you.is_empty() else "nobody",
				"   -   %d short: hire or pick people on the CREW tab, or go in outnumbered" % short if short > 0 else ""], 22, Color(0.95, 0.7, 0.4) if short > 0 else Color(0.6, 0.95, 0.6))
			who.name = "WithYou"
	elif tab == "zombies":
		_label("Rounds of the dead, on any of the maps. You go in with a 1911, a knife, two grenades and 500 points: your own kit stays here.\nPoints buy guns off the walls, the mystery box and the machines. Every 5th round you can leave: $%d a round, $%d more for each fifth." % [pr.ZOMBIE_ROUND_CASH, pr.ZOMBIE_FIVE_BONUS] if pr else "Zombies", 22, Color(0.65, 0.78, 0.8))
	else:
		_label("Clear the place, get back to where you came in, extract. You go in with what you're wearing.\nEach job has a bonus: kit up for it if you want the extra pay. Skip it and you just don't get the bonus.", 22, Color(0.65, 0.78, 0.8))
	if prof and tab != "crew":
		if prof.offers.is_empty():
			pr.roll_offers(prof)
		if prof.duels.size() != pr.DUEL_ORDER.size() * pr.DUEL_SIZES.size():
			pr.roll_duels(prof)
			pr.save(prof)
		var added := false
		for o: Dictionary in prof.offers:
			if not o.has("bonus"):
				MissionBonus.ensure(o)
				added = true
		if added:
			pr.save(prof)
		if tab == "zombies":
			_label("Runs %d    Best round %d    Zombies killed %d" % [int(prof.zombies.get("runs", 0)), pr.zombies_best(prof), int(prof.zombies.get("kills", 0))], 22, Color(0.75, 0.9, 0.7))
			# Two to a row: every map there is, and the list only gets longer.
			var maps := GridContainer.new()
			maps.name = "ZombieMaps"
			maps.columns = 2
			maps.add_theme_constant_override("h_separation", 12)
			maps.add_theme_constant_override("v_separation", 10)
			_body.add_child(maps)
			for t: Dictionary in MapTypes.available():
				var zb := Button.new()
				zb.name = "Zombies_" + String(t.id)
				var best: int = pr.zombies_best(prof, String(t.id))
				zb.text = "%s   -   %s" % [t.name, ("best: round %d" % best) if best > 0 else "not tried yet"]
				zb.alignment = HORIZONTAL_ALIGNMENT_LEFT
				zb.custom_minimum_size = Vector2(612, 56)
				zb.add_theme_font_size_override("font_size", 24)
				zb.add_theme_color_override("font_color", Color(0.8, 0.95, 0.75))
				zb.pressed.connect(func():
					close()
					pr.start_zombies(String(t.id), player))
				maps.add_child(zb)
		for o: Dictionary in ([] if tab == "zombies" else (prof.duels.filter(func(d): return int(d.get("size", 1)) == duel_size) if tab == "duels" else prof.offers)):
			var t := MapTypes.get_type(String(o.type))
			var duel := String(o.get("duel", ""))
			var b := Button.new()
			if duel != "":
				b.name = "Duel_" + duel
				b.text = "%s   -   %s%s   -   against %s   -   layout %06d   -   prize $%d" % [pr.DUEL[duel].name, t.get("name", "?"),
					"  (NIGHT)" if o.get("night", false) else "", _opponents(o, String(pr.DUEL[duel].rank)), int(o.seed), int(o.reward)]
				var gun := ItemDB.get_def(String(o.get("leader_gun", "")))
				if gun and player and player.perks.has("case_the_joint"):
					b.text += "\n      %s carries: %s" % ["he" if duel_size == 1 else "one of them", gun.display_name]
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
		if tab == "zombies":
			warn = "Nothing you own is at risk in there%s. Go down and the run pays half." % (", Ironman or not" if prof.ironman else "")
		_label(warn, 20, Color(0.95, 0.7, 0.4))
	elif prof == null:
		_label("Pick a character from the main menu to take missions.", 22)
	if prof and player and tab != "crew" and tab != "zombies" and prof.perks.has("insurance") and not prof.ironman:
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


## "one Gang - Enforcer", "two ...", or the mix a brutal side is.
static func _opponents(o: Dictionary, rank: String) -> String:
	var f := String(o.get("faction", ""))
	var n := int(o.get("size", 1))
	if n > 1 and rank == "leader":
		return "one %s and %d %s" % [Faction.title(f, "leader"), n - 1, Faction.rank_name(f, "veteran")]
	return "%s %s" % [["one", "two", "three"][clampi(n, 1, 3) - 1], Faction.title(f, rank)]


func _row_button(row: Node, id: String, text: String, width: float, color := Color(0.85, 0.92, 0.95)) -> Button:
	var b := Button.new()
	b.name = id
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(width, 54)
	b.add_theme_font_size_override("font_size", 23)
	b.add_theme_color_override("font_color", color)
	row.add_child(b)
	return b


func _refill(focus: String) -> void:
	_fill()
	var b := _body.find_child(focus, true, false) as Button
	if b == null or b.disabled:
		b = _first_button()
	if b:
		b.grab_focus.call_deferred()


## The crew tab: your people (press one to bring him or leave him, Upgrade to spend his
## points), and who's looking for work.
func _fill_crew(pr: Node, prof: Profile) -> void:
	if prof == null:
		return
	if prof.hires.is_empty() and prof.duels.size() != pr.DUEL_ORDER.size() * pr.DUEL_SIZES.size():
		pr.roll_duels(prof)
		pr.save(prof)
	_label("People to bring to a 2v2 (one) or a 3v3 (two). They have one life too: whoever dies is gone for good.\nWin and live, and he gets upgrade points. Look at him on the job and press A: stay with you, or go and hunt.", 22, Color(0.65, 0.78, 0.8))
	_label("YOUR CREW   %d of %d" % [prof.crew.size(), Crew.room(prof)], 26, Color(0.55, 0.9, 1.0))
	if prof.crew.is_empty():
		_label("Nobody yet.", 22)
	if not prof.crew.any(func(m): return String(m.id) == crew_open):
		crew_open = ""
	for c: Dictionary in prof.crew:
		if crew_open != "" and String(c.id) != crew_open:
			continue                               # one man's upgrades at a time: they fill the screen
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_body.add_child(row)
		var on := bool(c.get("going", false))
		var m := _row_button(row, "Crew_" + String(c.id), "%s  %s   -   %d won, %d kill%s" % ["[GOING]" if on else "[home]", Crew.line(c), int(c.wins), int(c.kills), "" if int(c.kills) == 1 else "s"],
			1050, Color(0.6, 0.95, 0.6) if on else Color(0.8, 0.85, 0.85))
		m.pressed.connect(func():
			if not on:                         # two at most: the first one picked makes room
				var picked: Array = prof.crew.filter(func(x): return bool(x.get("going", false)))
				if picked.size() >= 2:
					picked[0].going = false
			c.going = not on
			pr.save(prof)
			_refill("Crew_" + String(c.id)))
		var pts := int(c.get("points", 0))
		var u := _row_button(row, "Upgrades_" + String(c.id), "Back" if crew_open == String(c.id) else "Upgrade (%d)" % pts, 190, Color(1.0, 0.8, 0.35) if pts > 0 else Color(0.7, 0.75, 0.75))
		u.pressed.connect(func():
			crew_open = "" if crew_open == String(c.id) else String(c.id)
			_refill("Upgrades_" + String(c.id)))
		if crew_open != String(c.id):
			continue
		for k: String in Crew.UPGRADES:
			var price := Crew.upgrade_price(prof, c, k)
			var what := String(Crew.INFO[k].text)
			if k == "gun":
				what = "%s -> %s" % [Crew.gun_name(c), Crew.gun_name(c, 1)]
			elif k == "armour":
				what = "%s -> %s" % [Crew.PLATE_NAMES[int(c.armour)], Crew.PLATE_NAMES[mini(int(c.armour) + 1, Crew.PLATES.size() - 1)]]
			var text := "        %s %d of %d   -   " % [Crew.INFO[k].name, int(c[k]), int(Crew.INFO[k].max)]
			text += "as good as it gets" if price < 0 else "%s   -   1 point and $%d" % [what, price]
			var ub := _row_button(_body, "Up_" + k, text, 900, Color(1.0, 0.85, 0.5))
			ub.disabled = price < 0 or pts < 1 or prof.money < price
			ub.pressed.connect(func():
				if Crew.upgrade(prof, c, k):
					pr.save(prof)
				_refill("Up_" + k))
	if crew_open != "":
		return
	_label("LOOKING FOR WORK", 26, Color(0.55, 0.9, 1.0))
	if prof.crew.size() >= Crew.room(prof):
		_label("Your crew's full: %d people waiting if you make room." % prof.hires.size() if not prof.hires.is_empty() else "Your crew's full.", 22)
		return                                     # (and there's no room on the screen either)
	if prof.hires.is_empty():
		_label("Nobody else right now. New faces after your next job.", 22)
	for c: Dictionary in prof.hires:
		var hb := _row_button(_body, "Hire_" + String(c.id), "Hire %s   -   $%d" % [Crew.line(c), Crew.price(prof, c)], 900)
		hb.disabled = prof.crew.size() >= Crew.room(prof) or prof.money < Crew.price(prof, c)
		if prof.crew.size() >= Crew.room(prof):
			hb.text += "   (crew's full)"
		elif prof.money < Crew.price(prof, c):
			hb.text += "   (you can't afford him)"
		hb.pressed.connect(func():
			if Crew.hire(prof, c):
				pr.save(prof)
			_refill("Crew_" + String(c.id)))


## Case the Joint: what the board says about a job.
static func intel(o: Dictionary) -> String:
	var range_of: Array = load("res://scripts/save/profiles.gd").HOSTILES.get(String(o.type), [4, 16])
	var text := "      %d to %d %s" % [range_of[0], range_of[1], String(Faction.info(String(o.get("faction", ""))).count).to_lower()]
	var gun := ItemDB.get_def(String(o.get("leader_gun", "")))
	return text + ("   -   their leader carries: %s" % gun.display_name if gun else "")


func _first_button() -> Button:
	for c in _body.get_children():
		if c is Button and not c.disabled:
			return c
		if c is HBoxContainer and not String(c.name) in ["Tabs", "Sizes"]:
			return c.get_child(0) as Button      # your crew's rows (the first job: the tabs are a row above it, one press up)
	return null
