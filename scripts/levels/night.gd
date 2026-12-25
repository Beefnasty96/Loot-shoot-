class_name Night
extends RefCounted
## Night missions. After a map's built: the sun becomes a dim moon, the sky goes dark
## with stars, and most rooms' lights are off (the crew holding the place keeps a few
## on). Open ground under the moon counts as dark for the AI (LightFixture.sky_light),
## and more of them wear night vision (Enemy.nvg_mult).

const CHANCE := 0.3            ## Share of laptop jobs that are at night.
const PAY := 1.25              ## Night jobs pay this much more.
const KEEP_ON := 0.25          ## Share of indoor rooms (or 16 ft patches of a big hall) left lit.
const KEEP_OUTSIDE := 0.6      ## Porch and parking lights.
const SKY_LIGHT := 0.12        ## How lit open ground is by moonlight (LightFixture.level_at; day = 1).
const SPILL := 0.04            ## Indoor ambient spill at night (day 0.08).
const AI_NVG := 3.0            ## Hostiles' night vision odds, times this.
const MOON := Color(0.62, 0.7, 0.95)
const MOON_ENERGY := 0.1
const AMBIENT := 0.35          ## Ambient light, times this.


## Back to daytime rules (every mission level sets one or the other).
static func reset() -> void:
	LightFixture.sky_light = 1.0
	LightFixture.spill = 0.08
	Enemy.nvg_mult = 1.0


static func apply(level: LevelKit, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(seed_value) + "night")
	LightFixture.sky_light = SKY_LIGHT
	LightFixture.spill = SPILL
	Enemy.nvg_mult = AI_NVG
	for we: WorldEnvironment in level.find_children("*", "WorldEnvironment", true, false):
		if we.environment:
			we.environment = _night_env(we.environment, rng)
	for sun: DirectionalLight3D in level.find_children("*", "DirectionalLight3D", true, false):
		sun.light_color = MOON
		sun.light_energy = MOON_ENERGY
		sun.rotation_degrees.x = rng.randf_range(-60.0, -35.0)
	return _lights_out(level, rng)


static func _night_env(day: Environment, rng: RandomNumberGenerator) -> Environment:
	var env: Environment = day.duplicate()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/night_sky.gdshader")
	mat.set_shader_parameter("star_seed", rng.randf_range(0.0, 100.0))
	var sky := Sky.new()
	sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_QUALITY      # drawn once: the stars don't move
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.52, 0.72)
	env.ambient_light_energy = day.ambient_light_energy * AMBIENT
	env.fog_light_color = Color(0.025, 0.03, 0.055)
	env.fog_sky_affect = 0.0      # (fog on the sky hid every star and the moon)
	return env


## Rooms go dark together: every light in a room (by the map's indoor zones), or in a
## 16 ft patch of a big one, is on or off as one. Fixtures whose lights are all off
## show dark. Returns {on, off} counts.
static func _lights_out(level: LevelKit, rng: RandomNumberGenerator) -> Dictionary:
	var zones: Array = level.indoor_zones()
	var keep := {}
	var on := 0
	var off := 0
	var dark := {}
	for l: Light3D in level.find_children("*", "Light3D", true, false):
		if l is DirectionalLight3D or not l.visible or l.has_meta("night_keep"):
			continue
		var key := _patch(l.global_position, zones)
		if not keep.has(key):
			keep[key] = rng.randf() < (KEEP_OUTSIDE if key.begins_with("out") else KEEP_ON)
		if keep[key]:
			on += 1
			continue
		off += 1
		l.visible = false
		l.set_meta("alive", 0)
		dark[l] = true
	for f: LightFixture in level.find_children("*", "LightFixture", true, false):
		if f.dead or f.lights.is_empty():
			continue
		if f.lights.all(func(l): return not is_instance_valid(l) or dark.has(l)):
			f.power_off()
	return {on = on, off = off}


static func _patch(p: Vector3, zones: Array) -> String:
	var c := Vector2(p.x, p.z)
	var cell := "%d|%d|%d" % [floori(p.x / 5.0), floori(p.z / 5.0), floori(p.y / 3.0)]
	for i in zones.size():
		var e: Array = zones[i]
		if p.y >= float(e[1]) and p.y < float(e[2]) and (e[0] as Rect2).grow(0.05).has_point(c):
			return "in%d|%s" % [i, cell]
	return "out|" + cell


## The laptop board's line for a night job ("" by day).
static func board_line(o: Dictionary) -> String:
	if not o.get("night", false):
		return ""
	return "NIGHT: dark outside, most lights off inside, more of them in night vision. Pays %d%% more." % roundi((PAY - 1.0) * 100.0)
