extends SceneTree
## A duel's opponent really hunts: on layouts where he used to jam (a door's leaf in the
## way, a door frame, a supply cache across the way out) he keeps moving and gets through
## the rooms; and left to it he finds a player standing at the way in and opens fire.
## Run: godot --headless --fixed-fps 60 -s tools/tests/duel_hunt_test.gd   (ONLY=hunt or fight)

var fails := 0
var P


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_go.call_deferred()


func level(type: String, sd: int, tier: String):
	P.mission = {type = type, seed = sd, reward = 1000, duel = tier, faction = Faction.MERCS, leader_gun = "akm", bonus = "", night = false}
	var lv = load(MapTypes.get_type(type).scene).instantiate()
	root.add_child(lv)
	current_scene = lv
	var n := 0
	while (lv.duelist == null or lv.extract_point == null) and n < 1500:
		n += 1
		await physics_frame
	return lv


func _go() -> void:
	await process_frame
	P = root.get_node("/root/Profiles")
	P.dir = "user://test_characters_hunt/"
	DirAccess.make_dir_recursive_absolute(P.dir)
	P.current = P.create("Hunted", Appearance.new(), false)
	var only := OS.get_environment("ONLY")
	if only != "fight":
		for job in [["suburban_house", 13, "easy"], ["suburban_house", 55, "hard"], ["bank", 55, "easy"], ["hotel", 13, "hard"], ["department_store", 3, "hard"]]:
			var lv = await level(job[0], job[1], job[2])
			var e = lv.duelist
			var last: Vector3 = e.global_position
			var far := 0.0
			var still := 0
			var worst := 0
			for s in 30:
				for i in 60:
					await physics_frame
				var d: float = e.global_position.distance_to(last)
				far += d
				still = still + 1 if d < 0.15 else 0
				worst = maxi(worst, still)
				last = e.global_position
			check(far > 12.0 and worst <= 4, "%s %d: he walks %.0f ft in 30 s, never still for more than %d s" % [job[0], job[1], far * 3.28084, worst])
			lv.free()
			await physics_frame
	if only != "hunt":
		var lv = await level("suburban_house", 55, "brutal")
		var e = lv.duelist
		var shots := [0]
		root.get_node("/root/Ballistics").gunshot.connect(func(_o, shooter, _l): if shooter == e.get_rid(): shots[0] += 1)
		var t := 0
		while shots[0] == 0 and t < 60 * 120:
			t += 1
			await physics_frame
		check(shots[0] > 0, "a player who just stands at the way in is found and shot at (after %.0f s, from %.0f ft)" % [t / 60.0, e.global_position.distance_to(lv.player.global_position) * 3.28084])
		lv.free()
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)
