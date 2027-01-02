extends Node
## Autoload "Settings": player options, saved to user://settings.cfg.

signal changed

const PATH := "user://settings.cfg"

var look_sensitivity := 1.0     ## Multiplier on stick/mouse look speed.
var invert_look_y := false
var fov := 75.0                 ## Vertical field of view, degrees.
var show_bullet_paths := true   ## On the shooting range.
var hit_cam := true             ## The hit camera: an x-ray of each person your bullets hit.
var aim_sensitivity := 0.45     ## Look speed while aiming down sights, as a fraction of the normal speed.
var toggle_crouch := true       ## true: B toggles crouch; false: crouch while B is held.
## Magnified scopes: "zoom" (the whole view zooms in, with the scope's shadow and
## reticle drawn over it) or "pip" (picture-in-picture: the magnified view is drawn
## inside the scope's eyepiece and the rest of the view stays normal; costs more).
var scope_mode := "zoom"
## Performance. The frame rate is capped (0 = uncapped); 30 holds steady on the Thor in
## the biggest levels. Render scale draws the 3D view smaller and stretches it up (the HUD stays sharp).
## Lighting "high" keeps lights on out to ~25 m and small details drawn to ~40 m;
## "low" switches lights off past ~12 m and details past ~22 m.
var max_fps := 30
var render_scale := 1.0
var lighting := "high"

const LOD_GROUP := "lod_light"        ## Level lights that fade out with distance.
const DETAIL_GROUP := "lod_detail"    ## Small things that stop drawing far away.
const SUN_GROUP := "lod_sun"          ## The level's sun (its shadows).


func _ready() -> void:
	load_settings()
	apply_video()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	look_sensitivity = cfg.get_value("controls", "look_sensitivity", look_sensitivity)
	invert_look_y = cfg.get_value("controls", "invert_look_y", invert_look_y)
	fov = cfg.get_value("video", "fov", fov)
	show_bullet_paths = cfg.get_value("gameplay", "show_bullet_paths", show_bullet_paths)
	hit_cam = cfg.get_value("gameplay", "hit_cam", hit_cam)
	aim_sensitivity = cfg.get_value("controls", "aim_sensitivity", aim_sensitivity)
	toggle_crouch = cfg.get_value("controls", "toggle_crouch", toggle_crouch)
	scope_mode = cfg.get_value("video", "scope_mode", scope_mode)
	max_fps = cfg.get_value("video", "max_fps", max_fps)
	render_scale = cfg.get_value("video", "render_scale", render_scale)
	lighting = cfg.get_value("video", "lighting", lighting)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("controls", "look_sensitivity", look_sensitivity)
	cfg.set_value("controls", "invert_look_y", invert_look_y)
	cfg.set_value("video", "fov", fov)
	cfg.set_value("gameplay", "show_bullet_paths", show_bullet_paths)
	cfg.set_value("gameplay", "hit_cam", hit_cam)
	cfg.set_value("controls", "aim_sensitivity", aim_sensitivity)
	cfg.set_value("controls", "toggle_crouch", toggle_crouch)
	cfg.set_value("video", "scope_mode", scope_mode)
	cfg.set_value("video", "max_fps", max_fps)
	cfg.set_value("video", "render_scale", render_scale)
	cfg.set_value("video", "lighting", lighting)
	cfg.save(PATH)
	changed.emit()


## Frame cap, render scale, and the light / detail distances on everything in the tree.
func apply_video() -> void:
	Engine.max_fps = max_fps
	var tree := get_tree()
	if tree == null:
		return
	var vp := tree.root
	vp.scaling_3d_scale = render_scale
	# (FSR sharpening only exists on the Forward+ renderer; the Mobile one scales bilinear.)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	for l in tree.get_nodes_in_group(LOD_GROUP):
		fade_light(l)
	for g in tree.get_nodes_in_group(DETAIL_GROUP):
		detail_range(g)
	for l in tree.get_nodes_in_group(SUN_GROUP):
		sun_shadows(l)


## The sun's shadows: two cascades (four drew every caster four times), out to the level's
## own distance (high) or a shorter one (low, one cascade).
func sun_shadows(l: DirectionalLight3D) -> void:
	var far: float = l.get_meta("shadow_max", 60.0)
	if lighting == "low":
		l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		l.directional_shadow_max_distance = minf(far, 30.0)
	else:
		# Two cascades: the near one to a fifth of the way out (10 m), the far one the
		# rest, blended where they meet so there's no seam.
		l.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		l.directional_shadow_split_1 = 0.2
		l.directional_shadow_blend_splits = true
		l.directional_shadow_max_distance = minf(far, 50.0)


## A level light switches off (smoothly) past a distance that grows with its reach.
func fade_light(l: Light3D) -> void:
	var reach := 8.0
	if l is OmniLight3D:
		reach = (l as OmniLight3D).omni_range
	elif l is SpotLight3D:
		reach = (l as SpotLight3D).spot_range
	var low := lighting == "low"
	l.distance_fade_enabled = true
	var far: float = l.get_meta("far", 0.0)          # (a big open floor asks for more)
	l.distance_fade_begin = maxf(maxf(12.0, reach * 1.2), far * 0.5) if low else maxf(maxf(25.0, reach * 2.0), far)
	l.distance_fade_shadow = l.distance_fade_begin
	l.distance_fade_length = 4.0 if low else 6.0


## Small things (furniture, stock on shelves, door knobs, signs) stop drawing far away.
## `scale` stretches it for things a bit bigger than the rest.
func detail_range(g: GeometryInstance3D) -> void:
	var k: float = g.get_meta("detail_k", 1.0)
	g.visibility_range_end = (22.0 if lighting == "low" else 40.0) * k
	g.visibility_range_end_margin = 2.0
