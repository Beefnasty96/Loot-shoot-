class_name Films
extends RefCounted
## The made-up films the theaters show (48 of them: tools/textures/make_posters.py writes
## the posters, a wide frame of each for the auditorium screen, and films.json). None
## is a real film.
##
## A theater takes its lineup from `lineup(seed, screens)`: one film per auditorium
## (now showing), the rest coming soon. The marquee, the road sign, the poster cases,
## each auditorium's screen and the title over its door all come from it.

const DIR := "res://assets/textures/theater/posters"

static var _all: Array = []


## Every film: {title, genre, rating, poster (path), screen (path), glow (Color)}.
static func all() -> Array:
	if not _all.is_empty():
		return _all
	var f := FileAccess.open(DIR.path_join("films.json"), FileAccess.READ)
	if f == null:
		return _all
	var data = JSON.parse_string(f.get_as_text())
	if not (data is Array):
		return _all
	for d: Dictionary in data:
		var g: Array = d.get("glow", [0.6, 0.6, 0.7])
		_all.append({title = String(d.title), genre = String(d.get("genre", "")), rating = String(d.get("rating", "PG-13")),
			poster = DIR.path_join(String(d.poster) + ".png"), screen = DIR.path_join("screens").path_join(String(d.poster) + ".png"),
			glow = Color(g[0], g[1], g[2])})
	return _all


## This theater's films: {now = one per screen (repeats only past 48 screens), soon = the rest}.
static func lineup(seed_value: int, screens: int) -> Dictionary:
	var pool := all().duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(seed_value) + "films")
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = pool[i]
		pool[i] = pool[j]
		pool[j] = t
	var now := []
	for i in maxi(screens, 1):
		if not pool.is_empty():
			now.append(pool[i % pool.size()])
	var soon := pool.slice(mini(now.size(), pool.size()))
	return {now = now, soon = soon}
