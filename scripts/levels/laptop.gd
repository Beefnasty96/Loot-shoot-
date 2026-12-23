class_name Laptop
extends Node3D
## The laptop on the stash house desk: walk up and press A to open it (the
## missions screen, LaptopScreen). Open, its screen toward local -Z, so the
## keyboard faces whoever sits at +Z. The model is one of the cabin's pieces.

func _ready() -> void:
	add_to_group("interactable")
	CabinKit.load_meshes()
	var mi := MeshInstance3D.new()
	mi.mesh = CabinKit.mesh("laptop")
	add_child(mi)
	Interact.zone_over(self, mi, 0.04)
	var glow := OmniLight3D.new()
	glow.position = Vector3(0, 0.15, 0.1)
	glow.light_color = Color(0.5, 0.75, 0.85)
	glow.light_energy = 0.25
	glow.omni_range = 0.9
	add_child(glow)


func interact_point() -> Vector3:
	return global_position + Vector3(0, 0.06, 0)


func prompt() -> String:
	return "A: use laptop"


func use(p: Player) -> void:
	var screens := p.get_tree().get_nodes_in_group("laptop_screen")
	if not screens.is_empty():
		screens[0].open(p)
