class_name Truck
extends StaticBody3D
## The pickup parked at the cabin and at the strip mall: walk up and press A to drive
## to the other one (a loading screen, and you're stood by the truck there). What
## you're wearing and carrying goes with you and is saved first.
## The model faces -Z; its origin is on the ground under the middle of the wheelbase.

const MODEL := preload("res://assets/vehicles/truck/truck.glb")
const LENGTH := 5.6
const WIDTH := 2.0
const HEIGHT := 1.85

## Where it goes: a scene and a name for the loading screen ("the strip mall").
var destination := ""
var destination_name := ""


func _init(to_scene := "", to_name := "") -> void:
	destination = to_scene
	destination_name = to_name
	add_to_group("interactable")
	add_to_group("truck")
	set_meta("material", "car")


func _ready() -> void:
	add_child(MODEL.instantiate())
	# Body and cab as two boxes (you can stand on the bed, not walk through it).
	for b: Array in [[Vector3(WIDTH, 0.6, LENGTH - 0.3), Vector3(0, 0.85, 0)], [Vector3(WIDTH - 0.14, 0.72, 2.0), Vector3(0, 1.5, -0.2)]]:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = b[0]
		cs.shape = sh
		cs.position = b[1]
		add_child(cs)


## Where A reaches it: the nearest point along its middle (waist high) to whoever's
## looking, so it works from either side, the tailgate or the hood.
func interact_point() -> Vector3:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var local := Vector3.ZERO
	if cam:
		local = global_transform.affine_inverse() * cam.global_position
	var z := clampf(local.z, -LENGTH / 2.0 + 0.3, LENGTH / 2.0 - 0.3)
	var x := clampf(local.x, -WIDTH / 2.0 + 0.2, WIDTH / 2.0 - 0.2)
	return global_transform * Vector3(x, 0.9, z)


func prompt() -> String:
	return "A: drive to " + destination_name


func use(p: Player) -> void:
	var pr := p.get_node_or_null("/root/Profiles")
	if pr:
		pr.travel(destination, destination_name, p)
	else:
		p.get_node("/root/Loader").go(destination, destination_name)


## Where someone getting out stands: beside the driver's door (the truck's left).
func exit_point() -> Vector3:
	return global_transform * Vector3(-WIDTH / 2.0 - 0.8, 0.05, -0.6)
