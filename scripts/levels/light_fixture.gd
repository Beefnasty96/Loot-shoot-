class_name LightFixture
extends StaticBody3D
## A light you can shoot out. The fixture is a small collider with its lit
## mesh; it feeds one or more real lights (a room's few OmniLights are shared
## by all its troffers). Shooting it sparks, goes dark, and dims every light it
## feeds in proportion to how many of that light's fixtures are still working;
## the last one makes the light flicker and die. Darkness is real for the AI too:
## LightFixture.level_at() is what enemies use to judge how well they can see.

const GROUP := "level_lights"            ## Every light the level probe counts.
const BALLISTIC := "light_fixture"

var lights: Array[Light3D] = []
var lamp: MeshInstance3D
var dead := false
## When grouped (LevelKit.batch_fixtures), the lamp is drawn as instance `mm_index`
## of this MultiMesh and its own MeshInstance stays hidden until it's shot out.
var mm: MultiMesh
var mm_index := -1

static var _dark: StandardMaterial3D
## How lit open sky overhead counts (1 by day; Night sets moonlight), and the indoor
## ambient spill. Every mission level sets both (Night.apply or Night.reset).
static var sky_light := 1.0
static var spill := 0.08


## Builds a fixture under `parent` (local position `pos`) from `mesh` drawn with
## `lit`, with a box collider of `size`, feeding `feeds`.
static func make(parent: Node, mesh: Mesh, lit: Material, size: Vector3, pos: Vector3, feeds: Array) -> LightFixture:
	var f := LightFixture.new()
	f.position = pos
	f.set_meta("material", BALLISTIC)
	f.set_meta("light_fixture", f)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	f.add_child(cs)
	f.lamp = MeshInstance3D.new()
	f.lamp.mesh = mesh
	f.lamp.material_override = lit
	f.lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.add_child(f.lamp)
	for l in feeds:
		f.feed(l)
	parent.add_child(f)
	return f


## Hook this fixture up to a light (counted on the light, so several fixtures share it).
func feed(l: Light3D) -> void:
	if l == null:
		return
	lights.append(l)
	if not l.has_meta("fixtures"):
		l.set_meta("fixtures", 0)
		l.set_meta("alive", 0)
		l.set_meta("base_energy", l.light_energy)
	l.set_meta("fixtures", int(l.get_meta("fixtures")) + 1)
	l.set_meta("alive", int(l.get_meta("alive")) + 1)
	if not l.is_in_group(GROUP):
		l.add_to_group(GROUP)


## Called by ImpactFX when a bullet hits it.
func hit(_collider: Object = null, _info: Dictionary = {}) -> void:
	shoot_out()


func shoot_out() -> void:
	if dead:
		return
	dead = true
	if _dark == null:
		_dark = StandardMaterial3D.new()
		_dark.albedo_color = Color(0.22, 0.23, 0.24)
		_dark.roughness = 0.4
	lamp.material_override = _dark
	if mm and mm_index >= 0:
		# Shrink it to nothing where it is (a zero basis is stored as identity; moving it
		# away would stretch the group's bounds).
		var xf := mm.get_instance_transform(mm_index)
		mm.set_instance_transform(mm_index, Transform3D(Basis().scaled(Vector3.ONE * 0.0001), xf.origin))
		lamp.visible = true
	_sparks()
	for l in lights:
		if not is_instance_valid(l):
			continue
		var alive := maxi(0, int(l.get_meta("alive", 1)) - 1)
		l.set_meta("alive", alive)
		var total := maxi(1, int(l.get_meta("fixtures", 1)))
		var base: float = l.get_meta("base_energy", l.light_energy)
		var target := base * float(alive) / total
		_flicker(l, target, alive == 0)


## The power's gone (the breaker): dark, without the sparks.
func power_off() -> void:
	if dead:
		return
	dead = true
	if _dark == null:
		_dark = StandardMaterial3D.new()
		_dark.albedo_color = Color(0.22, 0.23, 0.24)
		_dark.roughness = 0.4
	lamp.material_override = _dark
	if mm and mm_index >= 0:
		var xf := mm.get_instance_transform(mm_index)
		mm.set_instance_transform(mm_index, Transform3D(Basis().scaled(Vector3.ONE * 0.0001), xf.origin))
		lamp.visible = true
	for l in lights:
		if is_instance_valid(l):
			l.set_meta("alive", 0)
			l.visible = false


## A couple of stutters, then settle at the new level (or out).
func _flicker(l: Light3D, target: float, off: bool) -> void:
	if not is_inside_tree():
		l.light_energy = target
		l.visible = not off
		return
	var tw := create_tween()
	var e := l.light_energy
	for i in 3:
		tw.tween_property(l, "light_energy", e * randf_range(0.05, 0.4), 0.04)
		tw.tween_property(l, "light_energy", e * randf_range(0.6, 1.0), 0.05)
	tw.tween_property(l, "light_energy", target, 0.06)
	if off:
		tw.tween_callback(func(): l.visible = false)


func _sparks() -> void:
	if not is_inside_tree():
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 18
	p.lifetime = 0.7
	p.direction = Vector3.DOWN
	p.spread = 70.0
	p.gravity = Vector3(0, -9.8, 0)
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 4.0
	var quad := QuadMesh.new()
	quad.size = Vector2(0.015, 0.015)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = Color(1.0, 0.85, 0.5)
	quad.material = m
	p.mesh = quad
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


## How lit a spot is, about 0 (dark) to 1+ (daylight): open sky overhead counts as
## daylight (moonlight on a night job); indoors it's the working lights in range that can see the spot.
static func level_at(world_node: Node3D, pos: Vector3) -> float:
	if not world_node.is_inside_tree():
		return 1.0
	var space := world_node.get_world_3d().direct_space_state
	var up := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.3, 0), pos + Vector3(0, 60.0, 0), 1)
	if space.intersect_ray(up).is_empty():
		return sky_light
	var lit := spill                    # ambient spill
	for n in world_node.get_tree().get_nodes_in_group(GROUP):
		var l := n as OmniLight3D
		if l == null or not l.visible or l.light_energy <= 0.01:
			continue
		var d := l.global_position.distance_to(pos)
		if d >= l.omni_range:
			continue
		var q := PhysicsRayQueryParameters3D.create(l.global_position, pos, 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and hit.position.distance_to(pos) > 0.3 and BallisticMaterials.of(hit.collider) not in ["glass", BALLISTIC]:
			continue
		var k := 1.0 - d / l.omni_range
		lit += l.light_energy * k * k * 1.5
		if lit >= 1.5:
			break
	return minf(lit, 1.5)
