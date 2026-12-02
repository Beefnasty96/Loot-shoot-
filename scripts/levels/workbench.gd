class_name Workbench
extends Node3D
## A workbench: walk up and press A to work on your guns. Here any part can be
## swapped (barrels, handguards, stocks, forends, muzzle devices...); away from one
## only rail parts, suppressors and magazines can (InventoryScreen.at_bench).

func _ready() -> void:
	add_to_group("interactable")


func prompt() -> String:
	return "A: workbench (swap any gun part)"


func use(p: Player) -> void:
	var inv := p.get_tree().get_first_node_in_group("inventory_screen")
	if inv and not inv.is_open():
		inv.open(null, true)
