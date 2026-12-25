extends SceneTree
## Night missions: about 3 in 10 laptop jobs are at night and pay more; a night level has
## a moon, a dark starry sky and most rooms' lights off (their fixtures dark too), open
## ground reads as dark for the AI and more hostiles wear night vision. A day level, and
## anywhere after a night one, is back to daytime rules.
## Run: godot --headless --fixed-fps 60 -s tools/tests/night_test.gd

var fails := 0
var step := 0
var rs
var wait := 0
var day_ambient := 0.0
var LF
var EN
var NI
var MT


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	LF = load("res://scripts/levels/light_fixture.gd")
	EN = load("res://scripts/ai/enemy.gd")
	NI = load("res://scripts/levels/night.gd")
	MT = load("res://scripts/levels/map_types.gd")
	_load(false)


func _offers() -> void:
	var pr = root.get_node("/root/Profiles")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var n := 0
	var pay_ok := true
	var lines_ok := true
	for i in 400:
		var o: Dictionary = pr._offer("school", rng)
		if o.night:
			n += 1
			pay_ok = pay_ok and int(o.reward) == roundi(pr.REWARD.school * NI.PAY / 10.0) * 10
			lines_ok = lines_ok and NI.board_line(o) != ""
		else:
			pay_ok = pay_ok and int(o.reward) == pr.REWARD.school
			lines_ok = lines_ok and NI.board_line(o) == ""
	print("      %d of 400 jobs at night" % n)
	check(n > 90 and n < 150, "about 3 in 10 jobs are at night")
	check(pay_ok, "night jobs pay 25%% more ($%d for a school), day jobs the usual" % (roundi(pr.REWARD.school * NI.PAY / 10.0) * 10))
	check(lines_ok, "the board says NIGHT on night jobs only")
	check(NI.board_line({type = "school"}) == "", "an old saved job (no night key) is a day job")


func _load(at_night: bool) -> void:
	if rs:
		rs.free()
		rs = null
	MT.test_night = at_night
	rs = load("res://scenes/school.tscn").instantiate()
	rs.layout_seed = 11
	root.add_child(rs)
	wait = 0


func _env() -> Environment:
	for we in rs.find_children("*", "WorldEnvironment", true, false):
		return we.environment
	return null


func _sun() -> DirectionalLight3D:
	for s in rs.find_children("*", "DirectionalLight3D", true, false):
		return s
	return null


func _outside() -> Vector3:
	return rs.player_start + Vector3(0, 0.2, 0)


func _process(_d: float) -> bool:
	if rs == null:
		return true
	wait += 1
	if wait < 4:
		return false
	if step == 0:
		_offers()
		check(not rs.night, "day: a day level")
		day_ambient = _env().ambient_light_energy
		check(_sun().light_energy > 1.0, "day: the sun's up")
		check(is_equal_approx(LF.level_at(rs.player, _outside()), 1.0), "day: open ground reads as daylight to the AI")
		check(is_equal_approx(EN.nvg_mult, 1.0), "day: the usual night vision odds")
		step = 1
		_load(true)
	elif step == 1:
		check(rs.night, "night: Test levels' night setting makes a night level")
		var env := _env()
		check(env.background_mode == Environment.BG_SKY and env.sky != null and env.sky.sky_material is ShaderMaterial, "night: a night sky (stars and moon)")
		check(env.ambient_light_energy < day_ambient * 0.5, "night: ambient light down (%.3f from %.3f)" % [env.ambient_light_energy, day_ambient])
		check(_sun().light_energy < 0.2 and _sun().light_color.b > _sun().light_color.r, "night: a dim, blue moon for a sun")
		var on: int = rs.night_lights.on
		var off: int = rs.night_lights.off
		var share := float(on) / maxf(1.0, on + off)
		print("      %d lights left on, %d off" % [on, off])
		check(off > 0 and share > 0.08 and share < 0.5, "night: most rooms' lights are off (%d%% on)" % roundi(share * 100.0))
		var dark_ok := true
		var lit_dark := 0
		for f in rs.find_children("*", "LightFixture", true, false):
			var any_on: bool = f.lights.any(func(l): return is_instance_valid(l) and l.visible)
			if not any_on and not f.lights.is_empty() and not f.dead:
				dark_ok = false
			if f.dead:
				lit_dark += 1
		check(dark_ok and lit_dark > 0, "night: fixtures over dark rooms show dark (%d)" % lit_dark)
		var lit_out: float = LF.level_at(rs.player, _outside())
		check(lit_out < 0.2, "night: open ground reads as moonlight to the AI (%.2f)" % lit_out)
		check(EN.nvg_mult > 2.0, "night: more hostiles wear night vision")
		var nvgs := 0
		for e in rs.enemies:
			var h = e.model.equipment.get_slot("head")
			nvgs += int(h != null and h.item.nvg_gen > 0)
		print("      %d of %d hostiles in night vision" % [nvgs, rs.enemies.size()])
		step = 2
		_load(false)
	elif step == 2:
		MT.test_night = false
		check(not rs.night and is_equal_approx(LF.level_at(rs.player, _outside()), 1.0) and is_equal_approx(EN.nvg_mult, 1.0), "after a night level, the next one is back to daytime rules")
		rs.free()
		rs = null
		check(is_equal_approx(LF.sky_light, 1.0) and is_equal_approx(LF.spill, 0.08), "leaving a level leaves daylight rules behind")
		print("FAILS: %d" % fails)
		quit(1 if fails else 0)
	return false
