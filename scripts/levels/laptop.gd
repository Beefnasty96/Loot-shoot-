class_name Laptop
extends Node3D
## The laptop on the stash house desk: walk up and press A to open it (the
## missions screen, LaptopScreen). Modelled open, screen toward local -Z, so the
## keyboard faces whoever sits at +Z.

func _ready() -> void:
	add_to_group("interactable")
	var shell := StandardMaterial3D.new()
	shell.albedo_color = Color(0.13, 0.14, 0.15)
	shell.roughness = 0.5
	shell.metallic = 0.3
	var keys := StandardMaterial3D.new()
	keys.albedo_color = Color(0.05, 0.05, 0.06)
	var screen := StandardMaterial3D.new()
	screen.albedo_color = Color(0.1, 0.2, 0.25)
	screen.emission_enabled = true
	screen.emission = Color(0.25, 0.55, 0.65)
	screen.emission_energy_multiplier = 0.9
	_part(Vector3(0.34, 0.018, 0.24), Vector3(0, 0.009, 0), shell)
	_part(Vector3(0.3, 0.002, 0.12), Vector3(0, 0.019, -0.03), keys)
	var lid := Node3D.new()
	lid.position = Vector3(0, 0.018, -0.12)
	lid.rotation.x = deg_to_rad(-15.0)        # leaning back a little
	add_child(lid)
	_part(Vector3(0.34, 0.23, 0.01), Vector3(0, 0.115, 0), shell, lid)
	_part(Vector3(0.3, 0.19, 0.002), Vector3(0, 0.12, 0.006), screen, lid)
	var glow := OmniLight3D.new()
	glow.position = Vector3(0, 0.15, 0.1)
	glow.light_color = Color(0.5, 0.75, 0.85)
	glow.light_energy = 0.25
	glow.omni_range = 0.9
	add_child(glow)


func _part(size: Vector3, pos: Vector3, m: Material, parent: Node3D = null) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	(parent if parent else self).add_child(mi)


func prompt() -> String:
	return "A: use laptop"


func use(p: Player) -> void:
	var screens := p.get_tree().get_nodes_in_group("laptop_screen")
	if not screens.is_empty():
		screens[0].open(p)
