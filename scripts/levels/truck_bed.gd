class_name TruckBed
extends LootContainer
## The back of the pickup (Truck Bed): what's in it is saved on its own, so it's there at
## the cabin whether you made it out of the last place or not. On a mission the truck's
## parked as near as it fits to where you came in.

var profile: Profile
var truck: Node3D


func _init() -> void:
	super("Truck bed", 10, 6)
	name = "TruckBed"


## Fill it from the character's save.
func fill(p: Profile) -> void:
	profile = p
	if p and not p.truck_bed.is_empty():
		SaveCodec.grid_fill(grid, p.truck_bed)


## The inventory closed on it: save it there and then.
func closed_up() -> void:
	if profile == null:
		return
	profile.truck_bed = SaveCodec.grid_to(grid)
	var pr := get_node_or_null("/root/Profiles")
	if pr and pr.current == profile:
		pr.store_player(get_tree().get_first_node_in_group("player"))


func prompt() -> String:
	return "A: truck bed (safe even if you die)"


func interact_point() -> Vector3:
	return global_position + Vector3(0, 0.9, 0)


## On a mission: the truck, somewhere level and clear within 14 m of where you start (or
## failing that, just its cargo box beside you).
func park_near(player: Node3D, pr: Node) -> void:
	fill(pr.current if pr else null)
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(Truck.WIDTH + 0.5, 1.5, Truck.LENGTH + 1.6)
	q.shape = box
	q.collision_mask = 1 | 2 | 32
	var base := player.global_position
	for r: float in [4.5, 6.5, 9.0, 11.5, 14.0]:
		for k in 16:
			var a := TAU * k / 16.0
			var at := base + Vector3(cos(a), 0, sin(a)) * r
			for yaw: float in [0.0, PI / 2.0]:
				q.transform = Transform3D(Basis(Vector3.UP, yaw), at + Vector3.UP * 1.0)
				if not space.intersect_shape(q, 1).is_empty():
					continue
				var level_ground := true
				for c: Vector3 in [Vector3(0.9, 0, 2.6), Vector3(-0.9, 0, 2.6), Vector3(0.9, 0, -2.6), Vector3(-0.9, 0, -2.6)]:
					var p := at + Basis(Vector3.UP, yaw) * c
					var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP, p + Vector3.DOWN, 1))
					if h.is_empty() or absf((h.position as Vector3).y - base.y) > 0.25:
						level_ground = false
				# Outside, under the sky.
				if not level_ground or not space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.2, at + Vector3.UP * 40.0, 1)).is_empty():
					continue
				truck = Truck.new("", "")
				get_parent().add_child(truck)
				truck.remove_from_group("interactable")
				truck.global_position = Vector3(at.x, base.y - 0.05, at.z)
				truck.rotation.y = yaw
				global_position = truck.global_transform * Vector3(0, 0, Truck.LENGTH / 2.0 + 0.15)
				return
	# Nowhere to park: a cargo box.
	global_position = base + Vector3(1.2, 0, 0)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.0, 0.45, 0.5)
	mi.mesh = bm
	mi.position.y = 0.22
	add_child(mi)
