extends SceneTree
## Loading screen: Loader.go() shows the card at once, the bar climbs over many
## frames while the school builds (the game isn't frozen in one long frame), the
## status text follows the build steps, and the card goes when the level is
## ready with everyone placed. Restart reloads through it. Levels loaded
## directly (tests, the editor) still build all in one frame.
## Run: godot --headless --fixed-fps 60 -s tools/tests/loading_test.gd

var f := 0
var fails := 0
var ld
var phase := "direct"
var wait := 0
var frames := 0
var statuses := {}
var values: Array = []
var worst_ms := 0
var last_ms := 0
var first_scene


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	pass


func _start(path: String, title: String) -> void:
	frames = 0
	statuses.clear()
	values.clear()
	worst_ms = 0
	last_ms = Time.get_ticks_msec()
	ld.go(path, title)


func _watch() -> void:
	frames += 1
	var now := Time.get_ticks_msec()
	worst_ms = maxi(worst_ms, now - last_ms)
	last_ms = now
	statuses[ld._status.text] = true
	values.append(ld._target)


func _process(_d: float) -> bool:
	f += 1
	wait += 1
	match phase:
		"direct":
			if wait == 1:
				ld = root.get_node("/root/Loader")
				var s = load("res://scenes/school.tscn").instantiate()
				s.layout_seed = 3
				root.add_child(s)
				check(s.plan.size() > 0 and s.player != null and s.enemies.size() >= 6, "loaded directly, a school still builds in one frame, everyone placed (no loading screen)")
				check(not ld.active and not ld._root.visible, "and the loading screen stays away")
				s.queue_free()
				phase = "freed"
				wait = 0
		"freed":
			if wait == 10:
				_start("res://scenes/school.tscn", "school")
				phase = "school"
				wait = 0
		"school":
			if ld.active:
				_watch()
			if wait == 2:
				check(ld._root.visible and ld._title.text == "Loading school", "the loading card is up straight away (%s)" % ld._title.text)
			if not ld.active and wait > 5:
				var s = current_scene
				check(s != null and s.scene_file_path == "res://scenes/school.tscn" and s.is_loaded, "then the school is running and finished")
				check(s.player != null and s.enemies.size() >= 6, "with you and %d occupants placed" % s.enemies.size())
				check(not ld._root.visible, "and the card is gone")
				check(frames >= 15, "the screen kept updating while it built (%d frames)" % frames)
				var climbing := true
				for i in range(1, values.size()):
					if values[i] < values[i - 1] - 0.0001:
						climbing = false
				check(climbing and values[-1] >= 0.999, "the bar only goes forward, to full")
				check(statuses.size() >= 6, "the status line follows the build (%d steps: %s)" % [statuses.size(), ", ".join(statuses.keys().slice(0, 6))])
				print("  longest single frame while loading: %d ms (navmesh bake %d ms)" % [worst_ms, s.nav_bake_ms])
				first_scene = s
				# Restart from the pause menu: a fresh school through the loading card.
				s._hud._reload()
				phase = "reload"
				wait = 0
				frames = 0
		"reload":
			if wait == 2:
				check(ld.active and ld._root.visible, "restart puts the loading card up too")
			if not ld.active and wait > 5:
				var s = current_scene
				check(s != null and s != first_scene and s.is_loaded and s.scene_file_path == "res://scenes/school.tscn", "and brings up a new school")
				_start("res://scenes/suburban_house.tscn", "suburban house")
				phase = "house"
				wait = 0
		"house":
			if ld.active:
				_watch()
			if not ld.active and wait > 5:
				var s = current_scene
				check(s != null and s.scene_file_path == "res://scenes/suburban_house.tscn" and s.is_loaded and s.player != null, "the suburban house loads the same way")
				check(frames >= 8 and statuses.size() >= 4, "with its own steps (%d frames, %d steps)" % [frames, statuses.size()])
				_start("res://scenes/main_menu.tscn", "main menu")
				phase = "menu"
				wait = 0
		"menu":
			if not ld.active and wait > 5:
				var s = current_scene
				check(s != null and s.scene_file_path == "res://scenes/main_menu.tscn" and not ld._root.visible, "back to the main menu (a scene with no build steps) works and clears the card")
				print("%d failure(s)" % fails)
				quit(1 if fails else 0)
	if f > 60 * 120:
		check(false, "finished in time (stuck in %s)" % phase)
		quit(1)
	return false
