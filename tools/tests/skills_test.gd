extends SceneTree
## Stats and stamina: the four stats (levels 0-50, +30% at the top, trained by use,
## saved with the character), the stamina meter (sprint, jump, vault, knife; winded;
## refills), and what each stat changes in play. Plus the pause menu's Character page.
## Run: godot --headless --fixed-fps 60 -s tools/tests/skills_test.gd

var f := 0
var fails := 0
var rs
var p
var hud
var speed0 := 0.0
var sp_val := 0.0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	rs = load("res://scenes/shooting_range.tscn").instantiate()
	root.add_child(rs)


func _process(_d: float) -> bool:
	f += 1
	if f == 3:
		# ---- the numbers
		var sk := Skills.new()
		check(sk.lvl("strength") == 0 and is_equal_approx(sk.bonus("agility"), 1.0), "a fresh character: level 0, no bonus")
		sk.train("stamina", 59.0)
		check(sk.lvl("stamina") == 0 and sk.progress("stamina") > 0.95, "59 s of sprinting: almost level 1 (%.2f)" % sk.progress("stamina"))
		var ups := []
		sk.leveled.connect(func(st, lv): ups.append([st, lv]))
		sk.train("stamina", 2.0)
		check(sk.lvl("stamina") == 1 and ups == [["stamina", 1]], "a minute: level 1, and it says so")
		sk.train("stamina", 66.0)
		check(sk.lvl("stamina") == 2, "the next level takes 10% more (66 s)")
		sk.train("agility", 1.0e7)
		check(sk.lvl("agility") == Skills.MAX_LEVEL and absf(sk.bonus("agility") - 1.3) < 0.001, "capped at level 50: +30%")
		var total := 0.0
		for i in Skills.MAX_LEVEL:
			total += float(Skills.BASE.stamina) * (1.0 + 0.1 * i)
		check(total / 3600.0 > 2.0, "the top of Stamina takes hours of sprinting (%.1f h)" % (total / 3600.0))
		var back := Skills.from_dict(JSON.parse_string(JSON.stringify(sk.to_dict())))
		check(back.lvl("agility") == 50 and back.lvl("stamina") == 2 and absf(back.level.stamina - sk.level.stamina) < 1e-6, "saved and loaded")
		var pr := Profile.new()
		pr.skills = sk
		var pr2 := Profile.from_dict(JSON.parse_string(JSON.stringify(pr.to_dict())))
		check(pr2.skills.lvl("agility") == 50, "with the character")
		check(Profile.from_dict({}).skills.lvl("strength") == 0, "an old save without stats: a fresh set")
		check(absf(sk.felt_kg(39.0) - 39.0) < 0.01, "no Strength yet: a load is its weight")
		var strong := Skills.new()
		strong.level.strength = 50.0
		check(absf(strong.felt_kg(32.5) - 25.0) < 0.01 and Encumbrance.status(strong.felt_kg(32.5)) == "", "top Strength: 72 lb feels like 55 (no slow-down)")
		# ---- the stamina meter
		var s := Stamina.new()
		for i in 600:
			s.update(1.0 / 60.0, true, true)
		check(s.value < 12.0 and s.value > 0.0, "10 s of sprinting: nearly empty (%.0f)" % s.value)
		for i in 120:
			s.update(1.0 / 60.0, true, true)
		check(s.winded and not s.can_exert(), "run it dry: winded, no more sprinting")
		check(not s.spend(Stamina.JUMP_COST), "and no jumping")
		for i in 60:
			s.update(1.0 / 60.0, false, false)
		check(s.value == 0.0, "nothing back for the first second")
		for i in 180:
			s.update(1.0 / 60.0, false, false)
		check(not s.winded and s.value > 30.0, "then it comes back; over 30%%: not winded (%.0f)" % s.value)
		check(s.breathless() == 0.0 or s.fraction() < 0.4, "breathless only when low")
		# ---- in play
		p = rs.player
		check(p.skills != null and p.skills.lvl("strength") == 0 and p.stamina.value == p.stamina.max_value, "the player: fresh stats, a full meter")
	if f == 10:
		p.sprinting = true
		Input.action_press("move_forward")
	if f > 10 and f < 70:
		p.sprinting = true
	if f == 70:
		speed0 = Vector2(p.velocity.x, p.velocity.z).length()
		check(p.stamina.value < p.stamina.max_value - 5.0, "sprinting drains the meter (%.0f)" % p.stamina.value)
		check(p.skills.progress("stamina") > 0.0 and p.skills.progress("agility") > 0.0, "and trains Stamina and Agility")
		p.skills.level.agility = 50.0
	if f > 70 and f < 100:
		p.sprinting = true
	if f == 100:
		var v := Vector2(p.velocity.x, p.velocity.z).length()
		check(v > speed0 * 1.2, "top Agility: about 30%% faster (%.2f -> %.2f m/s)" % [speed0, v])
		p.stamina.value = 0.0
		p.stamina.winded = true
	if f == 102:
		check(not p.sprinting, "winded: the sprint stops")
		Input.action_release("move_forward")
		p.velocity = Vector3.ZERO
		# Marksmanship: recoil, spread and reloads.
		var fa = p.primary_fa if p.primary_fa.gun else p.sidearm_fa
		p.switch_weapon("rifle" if p.primary_fa.gun else "pistol")
		var hip0: float = fa.spread_degrees()
		p.skills.level.marksmanship = 50.0
		var hip1: float = fa.spread_degrees()
		check(hip1 < hip0 * 0.85, "top Marksmanship: tighter spread (%.2f -> %.2f deg)" % [hip0, hip1])
		check(absf(fa._handling() - 1.3) < 0.001, "and recoil and reload times divided by 1.3")
		# A hit trains it.
		p.skills.level.marksmanship = 0.0
		p._on_impact({shooter = p.get_rid(), zone = "thorax", ammo = AmmoDB.get_ammo("556_1_m193")})
		check(p.skills.level.marksmanship > 0.04, "a hit trains Marksmanship (%.3f)" % p.skills.level.marksmanship)
		p._on_impact({shooter = RID(), zone = "thorax", ammo = AmmoDB.get_ammo("556_1_m193")})
		check(p.skills.level.marksmanship < 0.06, "someone else's doesn't")
		p.skills.train("strength", Skills.BASE.strength + 1.0)
		check(p.med_notice.begins_with("Strength up: level 1"), "a level-up shows up on screen (%s)" % p.med_notice)
	if f == 110:
		if hud == null:
			for n in root.find_children("*", "", true, false):
				if n.get("character_page") != null:
					hud = n
					break
		check(hud != null, "found the HUD")
		if hud:
			hud._set_paused(true)
			var names: Array = hud.pause_buttons.map(func(b): return b.text)
			check("Character" in names, "the pause menu has a Character button (%s)" % [names])
			hud.pause_buttons[names.find("Character")].pressed.emit()
	if f == 115 and hud:
		var page: CharacterPage = hud.character_page
		check(page.visible and page._rows.size() == 4, "it opens the Character page: four stats")
		var t: String = (page._rows.agility.level as Label).text
		check(t == "Level 50 / 50", "Agility shows level 50 (%s)" % t)
		var e: String = (page._rows.strength.effect as Label).text
		check(e.contains("+"), "with what each one does: %s" % e)
		page.close()
	if f == 118 and hud:
		check(not hud.character_page.visible and hud._pause_panel.visible, "B: back to the pause menu")
		hud._set_paused(false)
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
