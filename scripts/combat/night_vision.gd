class_name NightVision
extends CanvasLayer
## The view through night vision goggles (the night vision helmets, GearItem.nvg_gen).
## While they're down and on, the world is brightened (more ambient light and exposure,
## like Night Eyes but far stronger) and drawn through the tube: one colour, grain,
## halos round lights, the tube's round edge (shaders/night_vision.gdshader). Bright
## light washes Gen 1 and 2 out; Gen 3 gates itself down.
## Held by the Player; it reads the helmet worn on the head each frame.

## Per generation:
##  ambient / exposure: added ambient light and exposure multiplier in the dark;
##  bright_exposure: the multiplier when it's bright where you stand (autogating);
##  gain, noise, soft, halo, mask, radius: the shader's look;
##  ai_sight: how well someone wearing them sees you in the dark (0-1, Enemy).
const GENS := {
	1: {name = "Gen 1", tint = Color(0.36, 1.0, 0.42), ambient = 0.45, exposure = 1.8, bright_exposure = 1.5,
		gain = 1.6, noise = 0.15, soft = 1.3, halo = 0.8, mask = 0, radius = 0.36, ai_sight = 0.55},
	2: {name = "Gen 2", tint = Color(0.42, 1.0, 0.55), ambient = 0.65, exposure = 2.2, bright_exposure = 1.35,
		gain = 1.5, noise = 0.075, soft = 0.6, halo = 0.4, mask = 1, radius = 0.45, ai_sight = 0.75},
	3: {name = "Gen 3 white phosphor", tint = Color(0.82, 0.9, 0.96), ambient = 0.85, exposure = 2.6, bright_exposure = 1.0,
		gain = 1.4, noise = 0.03, soft = 0.15, halo = 0.15, mask = 2, radius = 0.42, ai_sight = 0.9},
}
const FADE_TIME := 0.35            ## s for the tube to come up (and go out)

var player: Player
var gen := 0                       ## The generation that's on (0 = off).
var fade := 0.0                    ## 0 off .. 1 fully on
var _rect: ColorRect
var _mat: ShaderMaterial


func _ready() -> void:
	layer = -1                     # over the 3D world, under the HUD
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/night_vision.gdshader")
	_rect.material = _mat
	add_child(_rect)
	_rect.visible = false


## The goggles worn on someone's head and whether they're on: the GearInstance, or null.
static func helmet_of(eq: Equipment) -> GearInstance:
	if eq == null:
		return null
	var g: GearInstance = eq.get_slot("head")
	return g if g != null and g.item.nvg_gen > 0 else null


## Gen of goggles that are down and on for this kit (0 none).
static func active_gen(eq: Equipment) -> int:
	var g := helmet_of(eq)
	return g.item.nvg_gen if g != null and g.nvg_on else 0


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var want := active_gen(player.character.equipment) if player.character else 0
	if want > 0:
		gen = want
	fade = move_toward(fade, 1.0 if want > 0 else 0.0, delta / FADE_TIME)
	if fade <= 0.0:
		gen = 0
	_rect.visible = fade > 0.0 and gen > 0
	if not _rect.visible:
		return
	var s: Dictionary = GENS[gen]
	var vp := get_viewport().get_visible_rect().size
	_mat.set_shader_parameter("tint", Vector3(s.tint.r, s.tint.g, s.tint.b))
	_mat.set_shader_parameter("gain", s.gain)
	_mat.set_shader_parameter("noise_amt", s.noise)
	_mat.set_shader_parameter("soft", s.soft)
	_mat.set_shader_parameter("halo", s.halo)
	_mat.set_shader_parameter("mask_mode", s.mask)
	_mat.set_shader_parameter("radius", s.radius)
	_mat.set_shader_parameter("aspect", vp.x / maxf(vp.y, 1.0))
	_mat.set_shader_parameter("fade", fade)


## How much brighter the world is through the goggles where you stand: added ambient
## light and an exposure multiplier ({ambient, exposure}), eased by `fade`.
func boost(lit: float) -> Dictionary:
	if gen == 0 or fade <= 0.0:
		return {ambient = 0.0, exposure = 1.0}
	var s: Dictionary = GENS[gen]
	var bright := smoothstep(0.25, 0.9, lit)
	var ex: float = lerpf(float(s.exposure), float(s.bright_exposure), bright)
	return {ambient = float(s.ambient) * (1.0 - bright * 0.6) * fade, exposure = lerpf(1.0, ex, fade)}
