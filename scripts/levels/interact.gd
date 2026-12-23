class_name Interact
extends RefCounted
## A is for what you're looking right at: the crosshair's ray picks the thing (a door, a
## body, a container...), and a wall in the way blocks it. Things with no solid body of
## their own (an item on the floor, the laptop, a ladder's end, the extraction stake) get
## an invisible "zone" here that only that ray sees: an Area3D on its own physics layer,
## so nothing walks into it, shoots it or sees it.

const LAYER := 64          ## Physics layer 7: interaction zones (only Player.interact_target's ray looks for it).
const MIN_SIZE := 0.3      ## so a magazine on the floor isn't a pixel to hit


## A box zone on `owner` (in its space): `size` across, centred at `center`. `stands_for`:
## the interactable it means, when it hangs on something else (the bench's piece).
static func zone(owner: Node3D, size: Vector3, center := Vector3.ZERO, stands_for: Node = null) -> Area3D:
	var a := Area3D.new()
	a.name = "InteractZone"
	a.collision_layer = LAYER
	a.collision_mask = 0
	a.monitoring = false
	a.monitorable = true
	a.input_ray_pickable = false
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(maxf(size.x, MIN_SIZE), maxf(size.y, MIN_SIZE), maxf(size.z, MIN_SIZE))
	cs.shape = bs
	cs.position = center
	a.add_child(cs)
	if stands_for:
		a.set_meta("interact_as", stands_for)
	owner.add_child(a)
	return a


## A zone on `owner` over what `piece`'s meshes cover (a bit bigger by `grow`): for an
## interactable whose model is a separate piece (the workbench's bench).
static func zone_over(owner: Node3D, piece: Node3D, grow := 0.03) -> Area3D:
	var box := AABB()
	var first := true
	var to_owner := owner.global_transform.affine_inverse()
	for mi: MeshInstance3D in ([piece] if piece is MeshInstance3D else []) + piece.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var b: AABB = (to_owner * mi.global_transform) * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first:
		return zone(owner, Vector3.ONE * MIN_SIZE)
	box = box.grow(grow)
	return zone(owner, box.size, box.get_center())


## What the zone (or any collider) belongs to: the nearest "interactable" up its parents.
static func owner_of(c: Node) -> Node:
	if c and c.has_meta("interact_as"):
		return c.get_meta("interact_as")
	while c and not c.is_in_group("interactable"):
		c = c.get_parent()
	return c
