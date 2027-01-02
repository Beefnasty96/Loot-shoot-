extends CanvasLayer
## Main-screen HUD: crosshair, view/stance readout, ammo, mag check,
## ballistics readout (D-pad down toggles it with the bullet-path lines) and pause panel.

var player: Player

var _status: Label
var _crosshair: Label
var _ammo_big: Label
var _ammo_info: Label
var _mag_check: Label
var _hits: Label
var _pause_panel: PanelContainer
var pause_buttons: Array[Button] = []
var settings_panel: SettingsPanel
var hit_log: HitLog                 ## Pause menu: every hit this round, x-rays replayed.
var character_page: CharacterPage   ## Pause menu: your level and stats.
var perk_page: PerkPage             ## From the Character page: the perk trees.
var _xp_note: Label                 ## "+30 XP" as hostiles go down.
var _xp_note_t := 0.0
var _sense: Label                   ## What a perk tells you about what you're aiming at.
var _alert: Label                   ## A perk's warning, above the crosshair (Fire in the Hole).
var _hit_mark: ColorRect            ## Which way a hit came from (Head on a Swivel).
const HIT_RING := 120.0             ## How far from the crosshair it sits, px.
var _ping: Label                    ## Nose for Loot: where a supply cache is.
var _ping_t := 0.0
var _ping_at: Node3D
var _ping_audio: AudioStreamPlayer
var _stamina_bg: ColorRect          ## Stamina meter, bottom left under the body diagram.
var _stamina_fill: ColorRect
var _hit_lines: Array[String] = []
var inventory: InventoryScreen
var _load: Label
var _prompt: Label
var _hurt_flash: ColorRect
var _shock: ColorRect
var _body: Dictionary = {}     ## zone -> ColorRect of the body diagram
var _body_text: Label
var _death: Label
var _objective: Label
var touch: TouchControls          ## On-screen controller (phones without a gamepad).
var hit_cam: HitCam               ## X-ray of each person the player's bullets hit.
var _hint: Label
var _body_root: Control
var _touch_layout := false
var _home := {}                   ## Control -> its normal position (before the touch layout moved it).
var objective_text := ""       ## Set by the level ("Hostiles: 3 left").


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# On-screen controller for phones (hides itself when a gamepad is connected).
	touch = TouchControls.new()
	add_child(touch)
	# Full-screen overlays first so the text draws over them.
	_shock = ColorRect.new()
	_shock.color = Color(0, 0, 0, 0)
	_shock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_shock)
	_hurt_flash = ColorRect.new()
	_hurt_flash.color = Color(0.6, 0, 0, 0)
	_hurt_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hurt_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_hurt_flash)
	_build_body_diagram()

	_crosshair = _label("+", 40)
	_crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	_status = _label("", 26)
	_status.position = Vector2(24, 18)

	var hint := _label("START: controls    SELECT: inventory", 22)
	_hint = hint
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	hint.position += Vector2(24, -48)

	_ammo_big = _label("", 64)
	_ammo_big.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_ammo_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ammo_big.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_ammo_big.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_ammo_big.position += Vector2(-32, -150)

	_ammo_info = _label("", 22)
	_ammo_info.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_ammo_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ammo_info.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_ammo_info.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_ammo_info.position += Vector2(-32, -40)

	_mag_check = _label("", 30)
	_mag_check.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_mag_check.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mag_check.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_mag_check.position += Vector2(0, -230)

	_hits = _label("", 20)
	_hits.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_hits.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hits.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hits.position += Vector2(-24, 18)

	_build_pause_panel()
	Ballistics.impact.connect(_on_impact)
	Ballistics.melee_impact.connect(_on_melee)
	hit_cam = HitCam.new()
	add_child(hit_cam)
	Ballistics.impact.connect(hit_cam.on_impact)
	_load = _label("", 22)
	_load.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_load.position += Vector2(24, -84)

	_prompt = _label("", 28)
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.position += Vector2(0, 90)
	_objective = _label("", 26)
	_objective.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_objective.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_objective.position += Vector2(0, 18)
	_xp_note = _label("", 28)
	_xp_note.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_xp_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_xp_note.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_xp_note.position += Vector2(0, 62)
	_xp_note.add_theme_color_override("font_color", Color(1.0, 0.82, 0.4))
	_sense = _label("", 24)
	_sense.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_sense.position += Vector2(70, 34)
	_alert = _label("", 34)
	_alert.add_theme_color_override("font_color", Color(1.0, 0.32, 0.25))
	_alert.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_alert.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_alert.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_alert.position += Vector2(0, -150)
	_hit_mark = ColorRect.new()
	_hit_mark.color = Color(1.0, 0.18, 0.12)
	_hit_mark.size = Vector2(64, 9)
	_hit_mark.pivot_offset = _hit_mark.size / 2.0
	_hit_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hit_mark.visible = false
	add_child(_hit_mark)
	_ping = _label("", 24)
	_ping.add_theme_color_override("font_color", Color(0.6, 0.95, 0.6))
	_ping_audio = AudioStreamPlayer.new()
	_ping_audio.volume_db = -8.0
	if ResourceLoader.exists("res://assets/audio/cache_ping.wav"):
		_ping_audio.stream = load("res://assets/audio/cache_ping.wav")
	add_child(_ping_audio)
	_death = _label("", 44)
	_death.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_death.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_death.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_death.grow_vertical = Control.GROW_DIRECTION_BOTH
	_death.add_theme_color_override("font_color", Color(0.9, 0.15, 0.12))
	add_to_group("hud")
	inventory = InventoryScreen.new()
	inventory.player = player
	add_child(inventory)


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", maxi(4, size / 5))
	add_child(l)
	return l


## With the on-screen controller up, the bottom corners belong to the stick and
## the face buttons: move the ammo readout to the top right and the body diagram
## and load to the top left (clear of the bumpers).
func _apply_touch_layout(on: bool) -> void:
	_touch_layout = on
	var h := get_viewport().get_visible_rect().size.y
	var moves := {_ammo_big: Vector2(-170, -(h - 360)), _ammo_info: Vector2(-170, -(h - 360)),
		_body_root: Vector2(300, -(h - 560)), _load: Vector2(300, 590 - (h - 84))}
	for c: Control in moves:
		if c == null:
			continue
		if not _home.has(c):
			_home[c] = c.position
		c.position = (_home[c] as Vector2) + (moves[c] as Vector2 if on else Vector2.ZERO)
	if _hint:
		_hint.visible = not on


## Little body outline, bottom left: each zone goes from grey-green to red as it's hurt, black when gone.
func _build_body_diagram() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	root.position += Vector2(30, -250)
	add_child(root)
	_body_root = root
	var parts := {
		head = Rect2(22, 0, 20, 22), thorax = Rect2(14, 24, 36, 30), stomach = Rect2(16, 56, 32, 22),
		arm_l = Rect2(52, 26, 11, 50), arm_r = Rect2(1, 26, 11, 50), leg_l = Rect2(34, 80, 14, 56), leg_r = Rect2(16, 80, 14, 56),
	}
	for z: String in parts:
		var r := ColorRect.new()
		r.position = parts[z].position
		r.size = parts[z].size
		r.color = Color(0.55, 0.7, 0.5, 0.8)
		root.add_child(r)
		_body[z] = r
	# Stamina meter: an upright bar beside the body, emptying from the top.
	_stamina_bg = ColorRect.new()
	_stamina_bg.color = Color(0, 0, 0, 0.5)
	_stamina_bg.position = Vector2(-14, 0)
	_stamina_bg.size = Vector2(7, 136)
	root.add_child(_stamina_bg)
	_stamina_fill = ColorRect.new()
	_stamina_fill.size = Vector2(7, 136)
	_stamina_bg.add_child(_stamina_fill)
	_body_text = Label.new()
	_body_text.position = Vector2(72, 30)
	_body_text.add_theme_font_size_override("font_size", 20)
	_body_text.add_theme_color_override("font_outline_color", Color.BLACK)
	_body_text.add_theme_constant_override("outline_size", 5)
	root.add_child(_body_text)


func _update_body() -> void:
	var v := player.vitals
	if v == null:
		return
	for z: String in _body:
		var f: float = v.damage.hp[z] / DamageModel.ZONES[z].max
		var c := Color(0.55, 0.7, 0.5, 0.8).lerp(Color(0.85, 0.12, 0.08, 0.9), 1.0 - f)
		if f <= 0.0:
			c = Color(0.05, 0.05, 0.05, 0.9)
		(_body[z] as ColorRect).color = c
	var lines := []
	var b := v.bleeding()
	if b != "":
		lines.append(b)
	var dm: DamageModel = v.damage
	if dm.internal_bleed_rate() > 0.05:
		lines.append("BLEEDING INSIDE")
	if dm.breath_t >= 0.0:
		lines.append("Can't breathe")
	elif dm.breathing() < 0.9:
		lines.append("Short of breath" if dm.breathing() > 0.3 else "Struggling to breathe")
	if dm.legs_paralysed:
		lines.append("Can't feel your legs")
	for inj: String in dm.injuries.slice(maxi(0, dm.injuries.size() - 4)):
		lines.append(inj.substr(0, 1).to_upper() + inj.substr(1))
	if v.epi_t > 0.0:
		lines.append("Adrenaline %ds" % ceili(v.epi_t))
	if v.caffeine_t > 0.0:
		lines.append("Caffeine %ds" % ceili(v.caffeine_t))
	var blood := v.damage.blood_fraction()
	if blood < 0.995:
		lines.append("Blood %d%%" % roundi(blood * 100.0))
	if v.painkiller_time > 0.0:
		lines.append("%s %ds" % [MedDB.PAIN[v.pain_drug].name, ceili(v.painkiller_time)])
	elif v.felt_pain() > 0.25:
		lines.append("In pain")
	if v.using != "":
		lines.append("Treating... %.1fs" % v.use_left)
	_body_text.text = "\n".join(lines)
	_body_text.add_theme_color_override("font_color", Color(1, 0.3, 0.25) if b != "" else Color(0.95, 0.92, 0.85))
	_hurt_flash.color.a = v.flash * 0.35
	_shock.color.a = clampf(v.shock() * 0.55 + (0.15 if v.bleeding() == "ARTERIAL BLEED" else 0.0), 0.0, 0.7)
	if v.dead:
		var pr := get_node_or_null("/root/Profiles")
		if pr and pr.mission.get("zombies", false):
			_death.text = "THE DEAD GOT YOU\nSurvived %d round%s  -  paid $%d\n\nNothing of yours was in here.\nA: back to the stash house" % [
				int(pr.mission.get("zombie_rounds", 0)), "" if int(pr.mission.get("zombie_rounds", 0)) == 1 else "s", int(pr.mission.get("zombie_pay", 0))]
		elif pr and not pr.mission.is_empty():
			if pr.mission.get("ironman_dead", false):
				_death.text = "KILLED IN ACTION\n%s\n\nIronman: this character is gone.\nA: main menu" % v.cause
			else:
				_death.text = "KILLED IN ACTION\n%s\n\nEverything you carried is lost.\nA: back to the stash house" % v.cause
		else:
			_death.text = "YOU DIED\n%s\n\nA: try again      Y: main menu" % v.cause
	_objective.text = objective_text


func _build_pause_panel() -> void:
	_pause_panel = PanelContainer.new()
	_pause_panel.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.82)
	style.set_content_margin_all(28)
	_pause_panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	_pause_panel.add_child(box)
	var text := Label.new()
	text.add_theme_font_size_override("font_size", 24)
	text.text = "\n".join([
		"PAUSED  -  Loot Shoot v0.5",
		"",
		"Left stick ........ move            Right stick ....... look",
		"R2 ................ fire            L2 ................ aim down sights",
		"X ................. reload (hold: check magazine)",
		"Y ................. switch 1911 / Ka-Bar (knife: R2 slash, L2+R2 stab)",
		"D-pad left/right .. load for your NEXT magazine (aiming a variable scope: power)",
		"D-pad down ........ weapon light (hold: bullet paths + ballistics readout)",
		"R3 ................ first / third person",
		"L3 ................ sprint (3rd person, standing: swap shoulder)",
		"A ................. use / pick up / search      B ......... crouch",
		"L1 ................ take / leave cover (L2 peeks over / round it, stick slides along)",
		"R1 ................ vault over / climb up (nothing in front: jump)",
		"SELECT ............ inventory",
		"D-pad up .......... treat yourself with the right thing you have on you",
		"",
		"Sights are zeroed at 25 yd (75 ft) for 230gr ball.",
		"Bullet paths: white = flying, orange = after penetrating, yellow = ricochet.",
		"D-pad / stick: choose    A: select    B / START: resume",
	])
	box.add_child(text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	pause_buttons.clear()
	var pr := get_node_or_null("/root/Profiles")
	var specs := [["Resume", func(): _set_paused(false)], ["Settings", func(): _open_settings()], ["Hit log", func(): _open_hit_log()],
		["Character", func(): _open_character()]]
	if pr == null or pr.current == null:
		specs.append(["Restart", func():
			_set_paused(false)
			_reload()])
	if pr and pr.on_mission():
		# Leaving without extracting is missing in action: ask twice.
		var sure := "Sure? No pay for this run" if pr.mission.get("zombies", false) else "Sure? You lose your kit"
		specs.append(["Abandon mission", func():
			var b: Button = pause_buttons[pause_buttons.size() - 1]
			if b.text != sure:
				b.text = sure
				return
			_set_paused(false)
			pr.abandon_mission()
			get_node("/root/Loader").go(pr.HOME_SCENE, pr.HOME_NAME)])
	else:
		specs.append(["Main menu", func():
			_set_paused(false)
			_to_menu()])
	for spec in specs:
		var b := Button.new()
		b.text = spec[0]
		b.custom_minimum_size = Vector2(240, 60)
		b.add_theme_font_size_override("font_size", 26)
		b.pressed.connect(spec[1])
		row.add_child(b)
		pause_buttons.append(b)
	# Left/right between the buttons, wrapping.
	var first: Button = pause_buttons[0]
	var last: Button = pause_buttons[pause_buttons.size() - 1]
	last.focus_neighbor_right = last.get_path_to(first)
	first.focus_neighbor_left = first.get_path_to(last)
	add_child(_pause_panel)
	_pause_panel.resized.connect(func():
		_pause_panel.position = (get_viewport().get_visible_rect().size - _pause_panel.size) / 2.0)
	settings_panel = SettingsPanel.new()
	settings_panel.visible = false
	settings_panel.closed.connect(func():
		settings_panel.visible = false
		_pause_panel.visible = true
		pause_buttons[1].grab_focus.call_deferred())
	add_child(settings_panel)
	settings_panel.resized.connect(func():
		settings_panel.position = (get_viewport().get_visible_rect().size - settings_panel.size) / 2.0)
	hit_log = HitLog.new()
	hit_log.visible = false
	hit_log.closed.connect(func():
		hit_log.visible = false
		_pause_panel.visible = true
		pause_buttons[2].grab_focus.call_deferred())
	add_child(hit_log)
	hit_log.resized.connect(func():
		hit_log.position = (get_viewport().get_visible_rect().size - hit_log.size) / 2.0)
	character_page = CharacterPage.new()
	character_page.visible = false
	character_page.closed.connect(func():
		character_page.visible = false
		_pause_panel.visible = true
		pause_buttons[3].grab_focus.call_deferred())
	add_child(character_page)
	character_page.resized.connect(func():
		character_page.position = (get_viewport().get_visible_rect().size - character_page.size) / 2.0)
	perk_page = PerkPage.new()
	perk_page.visible = false
	perk_page.closed.connect(func():
		if get_tree().paused:
			character_page.visible = true
			character_page.open())
	add_child(perk_page)
	perk_page.resized.connect(func():
		perk_page.position = (get_viewport().get_visible_rect().size - perk_page.size) / 2.0)
	character_page.perks_pressed.connect(func():
		character_page.visible = false
		perk_page.open(player))
	for page: Control in [_pause_panel, settings_panel, hit_log, character_page, perk_page]:
		page.z_index = 10        # over the prompts and readouts


func _open_character() -> void:
	character_page.player = player
	_pause_panel.visible = false
	character_page.visible = true
	character_page.open()


func _open_hit_log() -> void:
	hit_log.source = hit_cam
	hit_cam.visible = false      # the live box would sit beside the log
	_pause_panel.visible = false
	hit_log.visible = true
	hit_log.open()
	if hit_log.first_control() == null:
		pause_buttons[2].release_focus()


func _open_settings() -> void:
	_pause_panel.visible = false
	settings_panel.visible = true
	settings_panel.focus_first()


func _set_paused(paused: bool) -> void:
	if not paused and settings_panel and settings_panel.visible:
		Settings.save_settings()
		settings_panel.visible = false
	if not paused and hit_log:
		hit_log.visible = false
	if not paused and character_page:
		character_page.visible = false
		perk_page.visible = false
	get_tree().paused = paused
	get_tree().set_group("notice", "visible", not paused)
	_pause_panel.visible = paused
	if paused:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		pause_buttons[0].grab_focus.call_deferred()
	else:
		var f := get_viewport().gui_get_focus_owner()
		if f:
			f.release_focus()     # so A in the game doesn't press a hidden button


## Open the inventory with something to search: a LootContainer, a dead Npc, or null for the ground.
func open_inventory(target: Node = null) -> void:
	if not inventory.is_open():
		inventory.open(target)


func _unhandled_input(event: InputEvent) -> void:
	if inventory and inventory.is_open():
		return
	if player and player.vitals and player.vitals.dead:
		var pr := get_node_or_null("/root/Profiles")
		if pr and not pr.mission.is_empty():
			if event.is_action_pressed("interact"):
				pr.after_death()
			return
		if event.is_action_pressed("interact"):
			_reload()
		elif event.is_action_pressed("switch_weapon"):
			_to_menu()
		return
	if event.is_action_pressed("inventory") and not get_tree().paused:
		var t := player.interact_target()
		var searchable: Node = t if (t is LootContainer or (t is Npc and (t as Npc).dead)) else null
		open_inventory(searchable)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):
		_set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()
	elif get_tree().paused and settings_panel.visible:
		if PadFocus.recover(event, get_viewport(), settings_panel.first_control()):
			return
		if event.is_action_pressed("ui_cancel"):
			settings_panel.close()
			get_viewport().set_input_as_handled()
	elif get_tree().paused and hit_log.visible:
		if PadFocus.recover(event, get_viewport(), hit_log.first_control()):
			return
		if event.is_action_pressed("ui_cancel"):
			hit_log.close()
			get_viewport().set_input_as_handled()
	elif get_tree().paused and character_page.visible:
		if PadFocus.recover(event, get_viewport(), character_page.perks_button):
			return
		if event.is_action_pressed("ui_cancel"):
			character_page.close()
			get_viewport().set_input_as_handled()
	elif get_tree().paused and _pause_panel.visible:
		if PadFocus.recover(event, get_viewport(), pause_buttons[0]):
			return
		if event.is_action_pressed("ui_cancel"):
			_set_paused(false)
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_debug"):
		Ballistics.debug_enabled = not Ballistics.debug_enabled


func _on_melee(info: Dictionary) -> void:
	var what: String = info.zone.to_upper() if info.zone != "" else (String(info.material).replace("_", " ") if info.material != "" else "wall")
	var line := "KA-BAR %s %s" % [info.kind.to_upper(), what]
	if info.zone != "":
		if info.kind == "stab":
			line += ": %s deep" % Units.inches(info.depth_mm)
		else:
			line += ": %s long, %s deep" % [Units.inches(info.length_mm), Units.inches(info.depth_mm)]
		if info.get("cloth_j", 0.0) > 0.0:
			line += " (through clothing)"
		line += " -%d HP, %s" % [roundi(info.damage), info.bleed]
	else:
		line += ": blade glances off"
	_hit_lines.push_front(line)
	if _hit_lines.size() > 6:
		_hit_lines.resize(6)


func _on_impact(info: Dictionary) -> void:
	var a: AmmoType = info.ammo
	var what: String = info.zone.to_upper() if info.zone != "" else String(info.material).replace("_", " ")
	var line := "%s %s: %d fps, %d ft-lb in" % [a.short_name, what, roundi(AmmoType.ms_to_fps(info.speed_in)), roundi(AmmoType.j_to_ftlb(info.energy_in))]
	match info.result:
		"penetrated":
			line += " -> through %s, %d fps out" % [Units.inches(info.thickness_mm), roundi(AmmoType.ms_to_fps(info.speed_out))]
		"stopped":
			line += " -> stopped at %s" % Units.inches(info.depth_mm)
		"ricochet":
			line += " -> RICOCHET"
		"disintegrated":
			line += " -> turned to dust"
		"plate":
			line += " -> STOPPED by the %s %s (blunt)" % [info.armor.level, info.armor.get("what", "plate")]
	if info.has("armor") and not info.armor.stopped:
		line += " [through the %s %s]" % [info.armor.level, info.armor.get("what", "plate")]
	if info.expanded:
		line += " [expanded]"
	elif info.clogged:
		line += " [plugged]"
	elif info.deformed:
		line += " [deformed]"
	if info.zone != "":
		line += " -%d HP" % roundi(info.damage)
		if info.has("bleed"):
			line += ", " + info.bleed
	line += "  (%s)" % Units.feet(info.distance)
	_hit_lines.push_front(line)
	if _hit_lines.size() > 6:
		_hit_lines.resize(6)


## XP for a hostile, as they go down.
func show_xp(text: String) -> void:
	_xp_note.text = text if _xp_note_t <= 0.0 else _xp_note.text + "\n" + text
	_xp_note_t = 2.5


const PING_RANGE := 12.0          ## Nose for Loot: how near a cache has to be (m).


## Nose for Loot: every few seconds, the nearest supply cache you haven't opened pings and
## shows where it is, through walls, for a moment.
func _loot_ping(delta: float) -> void:
	_ping_t -= delta
	if _ping_t <= 0.0:
		_ping_t = 4.0
		_ping_at = null
		var level := player.get_parent()
		if player.perks.has("nose_for_loot") and level and "caches" in level and not player.vitals.dead:
			var best := PING_RANGE
			for c in level.caches:
				if is_instance_valid(c) and not c.searched:
					var d: float = player.global_position.distance_to(c.global_position)
					if d < best:
						best = d
						_ping_at = c
			if _ping_at and _ping_audio.stream and not get_tree().paused:
				_ping_audio.play()
	_ping.visible = _ping_at != null and is_instance_valid(_ping_at) and _ping_t > 2.4 and not (inventory and inventory.is_open())
	if not _ping.visible:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_ping.text = "SUPPLY CACHE  %d ft" % roundi(player.global_position.distance_to(_ping_at.global_position) * 3.28084)
	_ping.modulate.a = clampf((_ping_t - 2.4) / 0.6, 0.0, 1.0)
	var screen := get_viewport().get_visible_rect().size
	var at := _ping_at.global_position + Vector3(0, 0.3, 0)
	var spot := cam.unproject_position(at)
	if cam.is_position_behind(at):
		_ping.text += "  (behind you)"
		spot = Vector2(screen.x / 2.0, screen.y - 330.0)
	var half := _ping.size / 2.0
	_ping.position = Vector2(clampf(spot.x - half.x, 40.0, screen.x - _ping.size.x - 40.0), clampf(spot.y - half.y, 120.0, screen.y - 200.0))


func _process(_delta: float) -> void:
	if touch and touch.visible != _touch_layout:
		_apply_touch_layout(touch.visible)
	if player == null:
		return
	var open := inventory != null and inventory.is_open()
	for c in get_children():
		if c != inventory and c != _pause_panel and c != settings_panel and c != hit_log and c != character_page and c != perk_page and c != hit_cam and c is CanvasItem:
			(c as CanvasItem).visible = not open
	if hit_cam and (open or (hit_log and hit_log.visible)):
		hit_cam.visible = false     # it shows itself on the next hit
	if _hint and _touch_layout:
		_hint.visible = false   # the on-screen buttons are labelled
	var stance := "Crouched" if player.crouching else ("Sprinting" if player.sprinting else "Standing")
	if player.aiming:
		stance += " - Aiming"
	var view := player.view_name()
	if player.effective_view() == Player.View.THIRD:
		view += " (%s shoulder)" % ("R" if player.shoulder > 0.0 else "L")
	_status.text = "%s\n%s\nFPS %d" % [view, stance, Engine.get_frames_per_second()]
	var dead: bool = player.vitals != null and player.vitals.dead
	var pk: Perks = player.perks
	_crosshair.visible = not get_tree().paused and not player.aiming and not player.preview and not inventory.is_open() and not dead \
		and pk.has("basic_crosshair")
	# The ammo counter is a Basics perk; holding X to check the magazine always works.
	_ammo_big.visible = not dead and not open and pk.has("basic_ammo")
	_ammo_info.visible = not dead and not open and pk.has("basic_ammo")
	for r: ColorRect in _body.values():
		r.visible = pk.has("basic_body")
	_body_text.visible = pk.has("basic_body")
	_stamina_bg.visible = pk.has("basic_stamina")

	var f := player.firearm
	if player.active_weapon == "none":
		_ammo_big.text = "UNARMED"
		_ammo_info.text = "Put a weapon in your holster or sheath (inventory)."
		_mag_check.text = ""
	elif player.active_weapon == "grenade":
		var n: int = player.grenade.count()
		_ammo_big.text = "M67 x%d" % n
		_ammo_info.text = "Hold R2: pull pin\nLet go: throw (hold L2: underhand)"
		_mag_check.text = "PIN OUT" if player.grenade.phase == GrenadeHand.Phase.READY else ""
		if _mag_check.text != "" and player.perks.has("cook_off"):
			_mag_check.text = "PIN OUT   %.1f s gone (they go at 4 to 5)" % player.grenade.burnt
	elif player.active_weapon == "dynamite":
		var n: int = player.dynamite.count()
		_ammo_big.text = "DYNAMITE x%d" % n
		var left: float = player.dynamite.fuse_left()
		if left >= 0.0:
			_ammo_info.text = "FUSE LIT - let go of R2 to throw\n(hold L2: underhand)"
			_mag_check.text = "%.1f s" % maxf(0.0, left)
		elif player.dynamite.phase == GrenadeHand.Phase.PIN:
			_ammo_info.text = "Lighting the fuse..."
			_mag_check.text = ""
		else:
			_ammo_info.text = "Hold R2: light the fuse\nLet go: throw (hold L2: underhand)"
			_mag_check.text = ""
	elif player.active_weapon == "detonator":
		_ammo_big.text = "CLACKER"
		var n: int = player.detonator.charges().size()
		_ammo_info.text = "R2: fire %d C4 charge%s\nY: next weapon" % [n, "" if n == 1 else "s"]
		_mag_check.text = ""
	elif player.active_weapon == "knife":
		_ammo_big.text = "KA-BAR"
		var lines := ["R2: slash     L2 + R2: stab", "Y: next weapon"]
		if player.knife.blood > 0.05:
			lines.push_front("Blade %s" % ("bloody" if player.knife.blood > 0.5 else "stained"))
		_ammo_info.text = "\n".join(lines)
		_mag_check.text = ""
	elif f:
		var mag := str(f.mag_count) if f.has_mag else "-"
		var chamber := " + 1" if f.chambered else " + 0"
		_ammo_big.text = mag + chamber
		var lines := []
		if f.revolver and f.has_mag:
			var cyl: InvItem = f.mag_item
			_ammo_big.text = "%d / %d" % [cyl.shells.size(), cyl.def.mag_capacity]
			lines.append("%s: %s" % ["Barrels" if f.break_action else "Cylinder", ("next " + cyl.shells.back().display_name) if not cyl.shells.is_empty() else "empty"])
			if cyl.fired > 0:
				lines.append(("%d fired hull%s in it" if f.break_action else "%d fired case%s in it") % [cyl.fired, "" if cyl.fired == 1 else "s"])
			if f.break_action:
				lines.append("Load:  <  %s  >  (%d loose)" % [f.next_ammo().display_name, f.shell_count(f.next_ammo())])
			else:
				lines.append("Load:  <  %s  >  (%d loose, %d speedloader%s)" % [f.next_ammo().display_name, f.shell_count(f.next_ammo()),
					f.speedloaders().size(), "" if f.speedloaders().size() == 1 else "s"])
		elif f.pump_gun:
			lines.append("Chamber: %s" % (("empty hull" if f._hulls() else "empty case") if f.spent else f.current_ammo_name()))
			lines.append("%s: %s" % ["Magazine" if f.bolt_gun else "Tube", ("next " + f.mag_ammo.short_name) if f.has_mag and f.mag_count > 0 else "empty"])
			lines.append("Load:  <  %s  >  (%d loose)" % [f.next_ammo().display_name, f.shell_count(f.next_ammo())])
			if f.sight.has("zoom"):
				lines.append("Scope: %.1fx  (aim + D-pad left / right)" % float(f.sight.magnification))
			if f.saddle():
				lines.append("Side saddle: %d / %d" % [f.saddle().shells.size(), f.saddle().shells.size() + f.saddle_room()])
		else:
			lines.append("Chamber: %s" % f.current_ammo_name())
			lines.append("Mag: %s" % (f.mag_ammo.display_name if f.has_mag else "none"))
			lines.append("Next mag:  <  %s  >  (%d spare)" % [f.next_ammo().display_name, f.spare_count(f.next_ammo())])
			if f.sight.has("zoom"):
				lines.append("Scope: %.1fx  (aim + D-pad left / right)" % float(f.sight.magnification))
		if f.gun:
			var modes: Array = WeaponDB.weapon(f.gun.def.weapon_id).get("modes", ["semi"])
			var sel := ("   [%s]" % f.mode.to_upper()) if modes.size() > 1 else ""
			lines.push_front(f.gun.full_name() + sel + ("   [LIGHT ON]" if f.light_on else ""))
		if f.reloading:
			lines.push_front("LOADING" if (f.pump_gun or f.revolver) else "RELOADING")
		elif f.slide_locked:
			lines.push_front(("BOLT" if f.rig.anim == "rifle" else "SLIDE") + " LOCKED - reload")
		_ammo_info.text = "\n".join(lines)
		_mag_check.text = f.notice if f.notice_time > 0.0 else (f.mag_check_text if f.mag_check_time > 0.0 else "")
	_xp_note_t = maxf(0.0, _xp_note_t - _delta)
	_xp_note.modulate.a = clampf(_xp_note_t / 0.5, 0.0, 1.0)
	_loot_ping(_delta)
	_update_body()
	if player.med_notice_time > 0.0:
		_mag_check.text = player.med_notice
	var kg := player.carried_weight()
	var stm: Stamina = player.stamina
	var fill := 136.0 * clampf(stm.fraction(), 0.0, 1.0)
	_stamina_fill.size.y = fill
	_stamina_fill.position.y = 136.0 - fill
	_stamina_fill.color = Color(0.55, 0.55, 0.55) if stm.winded else (Color(0.5, 0.85, 0.45) if stm.fraction() > 0.4 else Color(1.0, 0.75, 0.25))
	var st := Encumbrance.status(player.felt_weight())
	_load.text = "Load %s%s" % [Units.pounds(kg), ("  " + st) if st != "" else ""]
	_load.add_theme_color_override("font_color", Color(0.9, 0.9, 0.86) if st == "" else (Color(1, 0.8, 0.3) if st == "HEAVY" else Color(1, 0.35, 0.3)))
	var target := player.interact_target() if not inventory.is_open() and not dead else null
	_prompt.text = target.prompt() if target and target.has_method("prompt") else ""
	if not dead and not inventory.is_open():
		if player.moves.drag:
			_prompt.text = "A: let go of the body"
		elif player.moves.shield:
			_prompt.text = "A: shove him away"
		elif target is Npc and (target as Npc).dead and player.perks.has("housekeeping"):
			_prompt.text += "     hold A: drag"
		elif _prompt.text == "":
			_prompt.text = player.wall_prompt()
	if _prompt.text == "" and not dead and not inventory.is_open():
		if player.cover.active:
			var peekable: bool = player.cover.low or player.cover.edge(-1) <= Cover.PEEK_REACH or player.cover.edge(1) <= Cover.PEEK_REACH
			_prompt.text = ("L2  peek     " if peekable else "") + "L1  leave cover" + ("     L1 + stick  dash" if player.perks.has("cover_to_cover") else "") + ("     R2  blind fire" if player.moves.blind_from() != Vector3.INF else "") + ("     R1  vault over" if not player.vault_hint.is_empty() and player.vault_hint.kind == "over" else "")
		else:
			var parts: Array[String] = []
			if not player.cover_hint.is_empty():
				parts.append("L1  take cover")
			if not player.vault_hint.is_empty():
				parts.append("R1  " + ("vault over" if player.vault_hint.kind == "over" else "climb up"))
			_prompt.text = "     ".join(parts)
	_hits.text = "\n".join(_hit_lines) if Ballistics.debug_enabled else ""
	_sense.visible = not open and not dead
	_sense.text = player.senses.text
	_sense.add_theme_color_override("font_color", player.senses.color)
	_alert.visible = not open and not dead
	_alert.text = player.senses.alert
	# Head on a Swivel: a red bar on a ring round the crosshair, on the side the hit came from.
	_hit_mark.visible = player.moves.hit_t > 0.0 and not open and not dead
	if _hit_mark.visible:
		var a: float = player.moves.hit_angle()
		_hit_mark.position = get_viewport().get_visible_rect().size / 2.0 + Vector2(sin(a), -cos(a)) * HIT_RING - _hit_mark.size / 2.0
		_hit_mark.rotation = a
		_hit_mark.modulate.a = clampf(player.moves.hit_t / 0.6, 0.0, 1.0)
	if player.perks.has("old_school"):
		# No HUD: only what you find out by doing something (a magazine check, no room...).
		for c: Control in [_crosshair, _status, _hint, _ammo_big, _ammo_info, _hits, _load, _prompt, _objective, _xp_note, _ping, _sense, _alert, _hit_mark, _body_root]:
			c.visible = false
		hit_cam.visible = false


## Restart (a fresh layout) and back to the menu go through the loading screen.
func _reload() -> void:
	var ld := get_node_or_null("/root/Loader")
	if ld:
		ld.reload(_level_title())
	else:
		get_tree().reload_current_scene()


func _to_menu() -> void:
	var pr := get_node_or_null("/root/Profiles")
	if pr:
		pr.store_player(player)
	var ld := get_node_or_null("/root/Loader")
	if ld:
		ld.go("res://scenes/main_menu.tscn", "main menu")
	else:
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _level_title() -> String:
	var s := get_tree().current_scene
	if s == null:
		return ""
	for t: Dictionary in MapTypes.TYPES:
		if t.scene == s.scene_file_path:
			return String(t.name).to_lower()
	return {"res://scenes/shoot_house.tscn": "1995 shoot house", "res://scenes/shooting_range.tscn": "the range"}.get(s.scene_file_path, "")
