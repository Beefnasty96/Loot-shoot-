extends SceneTree
## The theaters' films: 48 made-up films, each with a poster and a screen frame; every
## auditorium in a theater shows a different one, its title is over the door, the
## screen shows its frame, and the marquee, road sign and poster cases come from the
## same lineup (what's playing first, then a few coming soon).
## Run: godot --headless --fixed-fps 60 -s tools/tests/films_test.gd

const SCENE := "res://scenes/theater.tscn"
const SEEDS := [1, 2, 3, 4, 5, 6, 7, 8]

var fails := 0
var rs
var idx := -1
var wait := 0
var FI
var seen := {}


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	FI = load("res://scripts/levels/gen/films.gd")
	var all: Array = FI.all()
	var titles := {}
	var files_ok := true
	for f: Dictionary in all:
		titles[f.title] = true
		files_ok = files_ok and ResourceLoader.exists(f.poster) and ResourceLoader.exists(f.screen)
	check(all.size() == 48, "48 films (%d)" % all.size())
	check(titles.size() == all.size(), "every title different")
	check(files_ok, "every film has a poster and a screen frame")
	var l: Dictionary = FI.lineup(5, 12)
	var l2: Dictionary = FI.lineup(5, 12)
	check(l.now.size() == 12 and l.now.size() + l.soon.size() == 48 and l.now.map(func(f): return f.title) == l2.now.map(func(f): return f.title), "a lineup: one film a screen, the rest coming soon, the same for the same layout")
	_next()


func _next() -> void:
	idx += 1
	if rs:
		rs.free()
		rs = null
	if idx >= SEEDS.size():
		check(seen.size() > 30, "different theaters show different films (%d of 48 seen)" % seen.size())
		print("FAILS: %d" % fails)
		quit(1 if fails else 0)
		return
	rs = load(SCENE).instantiate()
	rs.layout_seed = SEEDS[idx]
	rs.want_plan = "block"          # (the other plans: layouts_test)
	rs.spawn_enemies = false
	root.add_child(rs)
	wait = 0


func _process(_d: float) -> bool:
	if rs == null:
		return true
	wait += 1
	if wait < 3:
		return false
	var tag := "seed %d (%s, %d screens)" % [rs.layout_seed, rs.style, rs.screens]
	# Textures in use (the screens are merged into batches, so look by material).
	var used := {}
	for mi: MeshInstance3D in rs.find_children("*", "MeshInstance3D", true, false):
		var mats := [mi.material_override]
		if mi.mesh:
			for i in mi.mesh.get_surface_count():
				mats.append(mi.get_surface_override_material(i))
				mats.append(mi.mesh.surface_get_material(i))
		for m in mats:
			if m is StandardMaterial3D and m.albedo_texture:
				used[m.albedo_texture.resource_path] = true
	var now := {}
	var screens_ok := true
	for c in rs.cinemas:
		var f: Dictionary = c.get("film", {})
		now[f.get("title", "")] = true
		seen[f.get("title", "")] = true
		screens_ok = screens_ok and used.has(f.get("screen", "?"))
	check(now.size() == rs.cinemas.size() and not now.has(""), "%s: a different film in every auditorium" % tag)
	check(screens_ok, "%s: each screen shows its film" % tag)
	# The titles over the doors, and everything else with a title on it.
	var labels := []
	for lb: Label3D in rs.find_children("*", "Label3D", true, false):
		labels.append(lb.text)
	var doors := 0
	for lb: Label3D in rs.find_children("Title", "Label3D", true, false):
		doors += int(now.has(lb.text))
	check(doors == rs.cinemas.size(), "%s: the title of what's playing over each door (%d)" % [tag, doors])
	var playing: Array = rs.films.now.map(func(f): return f.title)
	var boards_ok := true
	var boards := 0
	for t: String in labels:
		for line: String in t.split("\n"):
			for f: Dictionary in FI.all():
				if line == f.title:
					boards += 1
	var soon: Array = rs.films.soon.slice(0, 6).map(func(f): return f.title)
	for t: String in labels:
		for line: String in t.split("\n"):
			if line.length() > 3 and line == line.to_upper() and FI.all().any(func(f): return f.title == line):
				boards_ok = boards_ok and (line in playing or line in soon)
	check(boards_ok, "%s: every title on a sign is playing or coming soon" % tag)
	var posters_ok := true
	var posters := 0
	var allowed := {}
	for f: Dictionary in rs.films.now + rs.films.soon.slice(0, 6):
		allowed["poster_" + String(f.poster).get_file().get_basename()] = true
	for mi: MeshInstance3D in rs.find_children("*", "MeshInstance3D", true, false):
		var m = mi.material_override
		if m and String(m.resource_name).begins_with("poster_") and m.resource_name != "poster_plain":
			posters += 1
			posters_ok = posters_ok and allowed.has(m.resource_name)
	check(posters > 0 and posters_ok, "%s: the %d posters are what's playing or coming soon" % [tag, posters])
	_next()
	return false
