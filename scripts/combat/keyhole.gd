class_name Keyhole
extends Node
## Peeking through a keyhole (as in Hitman: Blood Money). Crouched at a closed door,
## looking at it, hold L2: instead of aiming, your view goes through the keyhole under
## the knob - a camera on the far side looking into the room, framed by a keyhole
## cut-out. The right stick looks about a little (35° either way, 20° up and down: a
## keyhole doesn't let you see much more). You can't move or shoot while you're at it.
## Let go of L2, stand up, or the door opening (or blowing) ends it.

const YAW_LIMIT := 35.0
const PITCH_LIMIT := 20.0
const FOV := 62.0
const MASK_SHADER := """
shader_type canvas_item;
uniform vec2 size = vec2(1280.0, 720.0);
void fragment() {
	// Centre-out, in screen heights (x scaled by the aspect).
	vec2 p = (UV - 0.5) * vec2(size.x / size.y, 1.0);
	float circle = length(p - vec2(0.0, -0.1)) - 0.2;
	float t = clamp((p.y + 0.02) / 0.36, 0.0, 1.0);
	float hw = mix(0.07, 0.13, t);
	float slot = max(abs(p.x) - hw, max(-0.02 - p.y, p.y - 0.34));
	float d = min(circle, slot);
	float outside = smoothstep(-0.004, 0.004, d);
	// The inside darkens toward the brass edge; the outside is the door.
	float rim = smoothstep(-0.06, 0.0, d) * 0.55;
	COLOR = mix(vec4(0.0, 0.0, 0.0, rim), vec4(0.05, 0.035, 0.02, 1.0), outside);
}
"""

var player: Node
var door: Door
var active := false
var cam: Camera3D
var _yaw := 0.0
var _pitch := 0.0
var _layer: CanvasLayer
var _mask: ColorRect
var _hint: Label


func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 4
	add_child(_layer)
	_mask = ColorRect.new()
	_mask.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = MASK_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_mask.material = mat
	_layer.add_child(_mask)
	_hint = Label.new()
	_hint.text = "Let go of L2: stop peeking"
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.position.y -= 60.0
	_hint.add_theme_font_size_override("font_size", 22)
	_hint.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	_layer.add_child(_hint)
	_layer.visible = false


## Can you put your eye to this one? A closed, whole door, you crouched at it.
func can_peek(d: Variant) -> bool:
	return d is Door and not (d as Door).broken and not (d as Door).is_open and (d as Door).panel() != null \
		and player.crouching and absf((d as Door).get("_angle")) < 0.02


## Eye to the keyhole of `d`, from the side you're on.
func start(d: Door) -> bool:
	if active or not can_peek(d):
		return false
	door = d
	var panel := d.panel()
	var side := 1.0 if panel.to_local(player.global_position).z > 0.0 else -1.0
	cam = Camera3D.new()
	cam.fov = FOV
	cam.near = 0.02
	panel.add_child(cam)
	# Just under the knob, through to the far face; looking away from you.
	cam.position = Vector3(d.width / 2.0 - 0.07, -d.height / 2.0 + 0.84, -side * (d.thickness / 2.0 + 0.012))
	cam.rotation = Vector3(0.0, 0.0 if side < 0.0 else PI, 0.0)
	_yaw = 0.0
	_pitch = 0.0
	cam.current = true
	_layer.visible = true
	_set_hud(false)                  # just the keyhole: no crosshair or readouts through it
	(_mask.material as ShaderMaterial).set_shader_parameter("size", Vector2(player.get_viewport().get_visible_rect().size))
	active = true
	return true


func stop() -> void:
	if not active:
		return
	active = false
	_layer.visible = false
	_set_hud(true)
	if is_instance_valid(cam):
		cam.current = false
		cam.queue_free()
	cam = null
	door = null
	player._apply_view()


func _set_hud(on: bool) -> void:
	for h in player.get_tree().get_nodes_in_group("hud"):
		(h as CanvasLayer).visible = on


## The right stick (or mouse) moves your eye about the keyhole, within its limits.
func look(yaw_deg: float, pitch_deg: float) -> void:
	var yl: float = player.perks.pick("peephole_pro", 65.0, YAW_LIMIT)
	var pl: float = player.perks.pick("peephole_pro", 32.0, PITCH_LIMIT)
	_yaw = clampf(_yaw + yaw_deg, -yl, yl)
	_pitch = clampf(_pitch + pitch_deg, -pl, pl)


func _process(_delta: float) -> void:
	if not active:
		return
	if not is_instance_valid(door) or door.broken or door.is_open or not player.crouching \
			or not Input.is_action_pressed("aim") or player.ui_locked or player.vitals.dead:
		stop()
		return
	var base := 0.0 if cam.position.z < 0.0 else PI
	cam.rotation = Vector3(deg_to_rad(_pitch), base + deg_to_rad(_yaw), 0.0)
