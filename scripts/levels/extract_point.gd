class_name ExtractPoint
extends Node3D
## Where you came in on a mission: a stake with a chem light. Once the place is
## clear a green smoke-and-light marker goes up and A here extracts you (you keep
## everything you carry). Before that, A tells you what's left.

var level: MissionLevel
var _beam: MeshInstance3D
var _light: OmniLight3D


func _ready() -> void:
	add_to_group("interactable")
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.4, 0.3, 0.2)
	var stake := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.05, 0.9, 0.05)
	stake.mesh = sm
	stake.material_override = wood
	stake.position = Vector3(0, 0.45, 0)
	add_child(stake)
	Interact.zone(self, Vector3(0.6, 2.2, 0.6), Vector3(0, 1.1, 0))   # the stake and the marker over it: look at it
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.3, 1.0, 0.4)
	glow.emission_enabled = true
	glow.emission = Color(0.3, 1.0, 0.4)
	glow.emission_energy_multiplier = 3.0
	var stick := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.012
	cm.bottom_radius = 0.012
	cm.height = 0.15
	cm.radial_segments = 6
	stick.mesh = cm
	stick.material_override = glow
	stick.position = Vector3(0, 0.95, 0)
	add_child(stick)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.4, 1.0, 0.5)
	_light.light_energy = 0.5
	_light.omni_range = 3.0
	_light.position = Vector3(0, 1.0, 0)
	add_child(_light)
	# The marker once you can leave: a tall faint green column you can find from afar.
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.35, 1.0, 0.45, 0.18)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Fades out as you walk up to it, so it doesn't fill the screen.
	bm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	bm.distance_fade_min_distance = 2.0
	bm.distance_fade_max_distance = 8.0
	_beam = MeshInstance3D.new()
	var col := CylinderMesh.new()
	col.top_radius = 0.6
	col.bottom_radius = 0.25
	col.height = 30.0
	col.radial_segments = 10
	_beam.mesh = col
	_beam.material_override = bm
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.position = Vector3(0, 15.0, 0)
	_beam.visible = false
	add_child(_beam)


func ready_to_go() -> bool:
	return level != null and level.cleared()


func _process(_d: float) -> void:
	var go := ready_to_go()
	_beam.visible = go
	_light.light_energy = 1.4 if go else 0.5
	if _asking and is_instance_valid(_asking):
		if Input.is_action_pressed("interact"):
			_hold += _d
			if _hold >= STAY_HOLD:
				var p := _asking
				_asking = null
				p._med_note("%d more on the way. Double pay." % level.reinforce())
		else:
			var p := _asking
			_asking = null
			_leave(p)


## Double Down: hold A to stay for reinforcements (a tap still extracts).
const STAY_HOLD := 0.8
var _asking: Player
var _hold := 0.0


func can_stay(p: Node) -> bool:
	if level and level.zombie_run:
		return false
	return ready_to_go() and p != null and p.perks.has("double_down") and not level.reinforced and String(level.get("duel")) == ""      # (a duel is one man: no second wave)


func prompt() -> String:
	if level and level.zombie_run:
		var zr := level.zombie_run
		if zr.exfil_open:
			return "A: exfil - leave with $%d" % zr.pay_now(true)
		var next := (zr.rounds_done / ZombieRun.EXFIL_EVERY + 1) * ZombieRun.EXFIL_EVERY
		return "Exfil: opens when you've survived round %d" % next
	if ready_to_go():
		var p := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
		if can_stay(p):
			return "A: extract     hold A: stay for reinforcements, double pay"
		return "A: extract (you keep everything you carry)"
	return "Extraction: clear the area first (%d left)" % level.hostiles_left()


func use(p: Player) -> void:
	if not ready_to_go():
		return
	if can_stay(p) and Input.is_action_pressed("interact"):
		_asking = p
		_hold = 0.0
		return
	_leave(p)


func _leave(p: Player) -> void:
	var pr := get_node_or_null("/root/Profiles")
	if pr:
		pr.extract(p)
