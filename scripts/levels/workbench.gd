class_name Workbench
extends Node3D
## A workbench: walk up and press A to work on your guns. Here any part can be
## swapped (barrels, handguards, stocks, forends, muzzle devices...); away from one
## only rail parts, suppressors and magazines can (InventoryScreen.at_bench).

## The bench it belongs to (its model is a separate piece): the A zone covers it.
var bench: Node3D


func _ready() -> void:
	add_to_group("interactable")
	if bench:
		var b := CabinKit.bounds(String(bench.name)).grow(0.03)
		Interact.zone(bench, b.size, b.get_center(), self)
	else:
		Interact.zone(self, Vector3(1.2, 1.0, 0.7), Vector3(0, 0.5, 0))


func interact_point() -> Vector3:
	return global_position + Vector3(0, 0.9, 0)     # the bench top


func prompt() -> String:
	return "A: workbench (swap any gun part)"


func use(p: Player) -> void:
	var inv := p.get_tree().get_first_node_in_group("inventory_screen")
	if inv and not inv.is_open():
		inv.open(null, true)
