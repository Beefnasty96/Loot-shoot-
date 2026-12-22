class_name Explosion
extends Node3D
## A blast, set off where it stands (Explosion.detonate). What it does:
##  - Overpressure on everyone near: the Kinney-Graham free-air curve for the charge's
##    TNT equivalent (C4 = 1.34 x TNT) at their distance, cut to a third when a wall or
##    a closed door is in between (it still gets round). DamageModel.apply_blast turns
##    that into ears, lungs, a concussion; Npc/Player.take_blast shove and stun.
##  - The door it's stuck to comes apart (steel too: Door.blast with 4); other doors
##    close by are blown in or weakened, windows within a few metres shatter, lights go
##    out, loose things (door pieces, bodies) are thrown.
##  - Splinters: a breached wood door sprays pieces into the room beyond (and a few
##    back), and the cap and wrapper throw small bits every way - real projectiles
##    through Ballistics, so they wound by the same rules as bullets.
##  - A cased charge (a grenade: `frags` > 0) bursts its steel body into fragments.
##    Thousands fly; simulating them all is too much for the Thor, so each person in
##    sight gets the share that would statistically reach them (frags x their ~0.6 m2
##    over the sphere at their distance, Poisson-drawn: an M67's ~2000 give ~4 hits at
##    5 m, ~1 at 10 m) fired at them as real projectiles, plus 40 at random for the
##    walls and windows.
##  - A flash, a fireball, smoke, a scorch mark, the bang (heard far off: the AI too).

const RE_C4 := 1.34                ## C4's TNT equivalence.
const BEHIND_WALL := 0.33          ## Overpressure fraction when the way is blocked.
const FADE := 8.0                  ## Seconds the smoke and dust hang about.

var kg := 0.113                    ## Explosive mass (C4): a 4 oz breaching strip.
var face := Vector3.UP             ## The surface it's on, pointing out (toward whoever set it).
var on_door: Door                  ## The door it's stuck to (null: loose).
var frags := 0                     ## Steel fragments its case bursts into (0: a bare charge).
var sound := "c4_blast"
var by: Node                       ## Whose it was (their perks shape it), or null.
var effects: Array[Dictionary] = []  ## What it did to people (for tests): {who, kpa, blocked, dist}.

var _t := 0.0
var _light: OmniLight3D
var _fire: Array[MeshInstance3D] = []
var _smoke: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

static var _splinter: AmmoType
static var _cap_bit: AmmoType
static var _steel_frag: AmmoType


## Set off a charge of `charge_kg` of C4 at `at` (world), on a surface facing `face_dir`.
static func detonate(parent: Node, at: Vector3, face_dir: Vector3, charge_kg: float, door: Door = null, frag_count := 0, bang := "c4_blast", owner_node: Node = null) -> Explosion:
	var e := Explosion.new()
	e.frags = frag_count
	e.sound = bang
	e.kg = charge_kg
	e.face = face_dir.normalized() if face_dir.length() > 0.01 else Vector3.UP
	e.on_door = door
	e.by = owner_node
	if e._perk("boom_stick"):          # a quarter more bang, a quarter more steel
		e.kg *= 1.25
		e.frags = roundi(e.frags * 1.25)
	parent.add_child(e)
	e.global_position = at
	e._go()
	return e


## Peak free-air overpressure (kPa) at `dist_m` from `tnt_kg` of TNT (Kinney & Graham).
static func overpressure_kpa(dist_m: float, tnt_kg: float) -> float:
	var z := maxf(dist_m, 0.05) / pow(maxf(tnt_kg, 0.001), 1.0 / 3.0)
	var r := 808.0 * (1.0 + pow(z / 4.5, 2.0)) / sqrt((1.0 + pow(z / 0.048, 2.0)) * (1.0 + pow(z / 0.32, 2.0)) * (1.0 + pow(z / 1.35, 2.0)))
	return r * 101.325


## Door splinters: light, draggy, slow; they still cut.
static func splinter() -> AmmoType:
	if _splinter == null:
		var a := AmmoType.new()
		a.id = "frag_splinter"
		a.display_name = "splinter"
		a.caliber = "fragment"
		a.mass_grains = 45.0
		a.muzzle_fps = 650.0
		a.bc_g1 = 0.02
		a.diameter_in = 0.3
		a.expanded_in = 0.3
		a.gel_unexpanded_in = 4.0
		a.disintegrates_on_hard = true
		_splinter = a
	return _splinter


## A grenade's case fragments: small, very fast at first, slowed hard by drag.
static func steel_frag() -> AmmoType:
	if _steel_frag == null:
		var a := AmmoType.new()
		a.id = "frag_steel"
		a.display_name = "fragment"
		a.caliber = "fragment"
		a.mass_grains = 4.0
		a.muzzle_fps = 4400.0
		a.bc_g1 = 0.012
		a.diameter_in = 0.14
		a.expanded_in = 0.14
		a.gel_unexpanded_in = 5.0
		a.disintegrates_on_hard = true
		_steel_frag = a
	return _steel_frag


## Bits of the blasting cap and the charge's wrapper: tiny and fast.
static func cap_bit() -> AmmoType:
	if _cap_bit == null:
		var a := AmmoType.new()
		a.id = "frag_cap"
		a.display_name = "fragment"
		a.caliber = "fragment"
		a.mass_grains = 6.0
		a.muzzle_fps = 2400.0
		a.bc_g1 = 0.015
		a.diameter_in = 0.12
		a.expanded_in = 0.12
		a.gel_unexpanded_in = 3.0
		a.disintegrates_on_hard = true
		_cap_bit = a
	return _cap_bit


func _perk(id: String) -> bool:
	return by != null and is_instance_valid(by) and by.get("perks") is Perks and by.perks.has(id)


func _go() -> void:
	_rng.randomize()
	var tnt := kg * RE_C4
	var pos := global_position
	var space := get_world_3d().direct_space_state
	var skip: Array[RID] = []
	var door_panel: AnimatableBody3D = on_door.panel() if on_door else null
	if door_panel:
		skip.append(door_panel.get_rid())
	var wood_door := door_panel != null and on_door.ballistic != "steel_door"
	var door_dims := Vector3(on_door.width, on_door.height, on_door.thickness) if on_door else Vector3.ZERO
	var door_xf := door_panel.global_transform if door_panel else Transform3D()

	# People first (before the door's pieces exist to get in the way).
	var people: Array[Node] = []
	people.append_array(get_tree().get_nodes_in_group("player"))
	people.append_array(get_tree().get_nodes_in_group("npc"))      # enemies, bystanders, the range's dummies
	for n in people:
		var body := n as Node3D
		if body == null or not body.has_method("take_blast"):
			continue
		var chest := body.global_position + Vector3(0.0, 1.15, 0.0)
		var dist := pos.distance_to(chest)
		if dist > 40.0:
			continue
		var blocked := _blocked(space, pos + face * 0.03, chest, skip, body)
		var kpa := overpressure_kpa(dist, tnt) * (BEHIND_WALL if blocked else 1.0) * (1.25 if _perk("boom_stick") else 1.0)
		# Shaped Charge: most of it goes the other way.
		if on_door and _perk("shaped_charge") and (chest - pos).dot(face) > 0.0:
			kpa *= 0.35
		var away := (chest - pos).normalized()
		effects.append({who = body, kpa = kpa, blocked = blocked, dist = dist})
		if kpa >= 2.0 or body.is_in_group("player"):
			if body.is_in_group("player") and kpa < 20.0:
				body.feel_blast(kpa)          # not hurt, but the bang and the ringing
			else:
				body.take_blast(kpa, away)
				if _perk("shock_and_awe") and "stunned" in body:
					body.stunned *= 1.5

	# The door it's on, then other doors near enough.
	if on_door:
		on_door.blast(pos - face * 0.5, 4.0, true)
		if _perk("dynamic_entry"):
			_dynamic_entry(people)
	for d in get_tree().get_nodes_in_group("door").duplicate():
		var door := d as Door
		if door == null or door == on_door or door.broken:
			continue
		var mid := door.global_position + Vector3(0.0, door.height / 2.0, 0.0)
		var dist := pos.distance_to(mid)
		if dist > 6.0:
			continue
		var kpa := overpressure_kpa(dist, tnt) * (BEHIND_WALL if _blocked(space, pos + face * 0.03, mid, skip, door) else 1.0)
		door.blast(pos, kpa / 150.0)

	# Windows, lights and loose things.
	var q := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 7.0
	q.shape = sphere
	q.transform = Transform3D(Basis(), pos)
	q.collision_mask = 1 | 8 | 16 | 32
	var panes := {}
	for hit in space.intersect_shape(q, 128):
		var c: Object = hit.collider
		if not is_instance_valid(c):
			continue
		var cp: Vector3 = (c as Node3D).global_position if c is Node3D else pos
		var dist := pos.distance_to(cp)
		var kpa := overpressure_kpa(dist, tnt)
		if c.has_meta("glass_pane"):
			var pane: Object = c.get_meta("glass_pane")
			if is_instance_valid(pane) and not panes.has(pane) and kpa >= 8.0:
				panes[pane] = true
				pane.blast(pos)
		elif c.has_meta("light_fixture") and kpa >= 40.0:
			var fx: Object = c.get_meta("light_fixture")
			if is_instance_valid(fx):
				fx.hit(c, {})
		elif c is RigidBody3D and not (c as RigidBody3D).freeze:
			var rb := c as RigidBody3D
			var dv := clampf(kpa / 40.0, 0.0, 7.0)
			rb.apply_central_impulse((cp - pos).normalized() * dv * rb.mass)
		elif c is PhysicalBone3D:
			var pb := c as PhysicalBone3D
			pb.apply_central_impulse((cp - pos).normalized() * clampf(kpa / 40.0, 0.0, 7.0) * pb.mass)

	# Splinters into the room beyond the door (and a few back), bits of the cap every way.
	if wood_door:
		var shaped := _perk("shaped_charge")
		for i in (44 if shaped else 26):
			var p := door_xf * Vector3(_rng.randf_range(-0.4, 0.4) * door_dims.x, _rng.randf_range(-0.15, 0.25) * door_dims.y, 0.0)
			var dir := _cone(-face, deg_to_rad(42.0 if shaped else 55.0))
			Ballistics.fire(p - face * 0.04, dir, splinter(), RID(), _rng.randf_range(0.45, 1.25), skip, 0.0, false)
		for i in (0 if shaped else 5):
			var dir := _cone(face, deg_to_rad(60.0))
			Ballistics.fire(pos + face * 0.05, dir, splinter(), RID(), _rng.randf_range(0.3, 0.7), skip, 0.0, false)
	for i in 8:
		var dir := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.4, 1), _rng.randf_range(-1, 1)).normalized()
		if dir.dot(face) < 0.0 and door_panel:
			dir = dir - face * 2.0 * dir.dot(face)       # the door's in the way on that side (until it isn't)
		Ballistics.fire(pos + face * 0.05, dir, cap_bit(), RID(), _rng.randf_range(0.5, 1.0), skip, 0.0, false)

	if frags > 0:
		_burst(pos, space, skip, people)
	Ballistics.gunshot.emit(pos, RID(), 6.0)          # heard a long way off
	_effects(pos, space, skip)


## Dynamic Entry: everyone who can see the doorway from the room beyond it freezes.
func _dynamic_entry(people: Array[Node]) -> void:
	var space := get_world_3d().direct_space_state
	var mid := on_door.global_position + Vector3(0.0, 1.3, 0.0) - face * 0.4
	for n in people:
		var e := n as Enemy
		if e == null or e.dead or (e.global_position - on_door.global_position).dot(face) > 0.0:
			continue
		var eye := e.global_position + Vector3(0.0, 1.5, 0.0)
		if eye.distance_to(mid) > 11.0:
			continue
		if not e.has_meta("froze") and space.intersect_ray(PhysicsRayQueryParameters3D.create(mid, eye, 1)).is_empty():
			e.set_meta("froze", true)        # once: the next door doesn't surprise them
			e.freeze_up(2.0)


## The case's fragments: each person in sight gets their statistical share, as real
## projectiles aimed at their body; 40 more fly at random.
func _burst(pos: Vector3, space: PhysicsDirectSpaceState3D, skip: Array[RID], people: Array[Node]) -> void:
	var src := pos + face * 0.04
	for n in people:
		var body := n as Node3D
		if body == null:
			continue
		var chest := body.global_position + Vector3(0.0, 1.0, 0.0)
		var dist := src.distance_to(chest)
		if dist > 30.0 or _blocked(space, src, chest, skip, body):
			continue
		var expect := minf(float(frags) * 0.6 / (4.0 * PI * maxf(dist, 0.5) * maxf(dist, 0.5)), 14.0)
		var count := _poisson(expect)
		for i in count:
			var aim := body.global_position + Vector3(_rng.randf_range(-0.22, 0.22), _rng.randf_range(0.1, 1.75), _rng.randf_range(-0.15, 0.15))
			var dir := (aim - src).normalized()
			Ballistics.fire(src, dir, steel_frag(), RID(), _rng.randf_range(0.8, 1.1), skip, 0.0, false)
	for i in 40:
		var dir := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.2, 1), _rng.randf_range(-1, 1)).normalized()
		Ballistics.fire(src, dir, steel_frag(), RID(), _rng.randf_range(0.8, 1.1), skip, 0.0, false)


func _poisson(mean: float) -> int:
	var l := exp(-mean)
	var k := 0
	var p := 1.0
	while true:
		p *= _rng.randf()
		if p <= l or k > 30:
			break
		k += 1
	return k


## Something solid (a wall or a closed door) between the blast and `to`?
func _blocked(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, skip: Array[RID], target: Object) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 32)
	var ex := skip.duplicate()
	if target is CollisionObject3D:
		ex.append((target as CollisionObject3D).get_rid())
	if target is Door and (target as Door).panel():
		ex.append((target as Door).panel().get_rid())
	q.exclude = ex
	return not space.intersect_ray(q).is_empty()


func _cone(axis: Vector3, half: float) -> Vector3:
	var a := axis.normalized()
	var perp := a.cross(Vector3.UP)
	if perp.length() < 0.1:
		perp = a.cross(Vector3.RIGHT)
	perp = perp.normalized()
	var ang := sqrt(_rng.randf()) * half
	var rot := _rng.randf() * TAU
	return a.rotated(perp, ang).rotated(a, rot).normalized()


# ------------------------------------------------------------------ looks and sound

func _effects(pos: Vector3, space: PhysicsDirectSpaceState3D, skip: Array[RID]) -> void:
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.72, 0.4)
	_light.light_energy = 14.0
	_light.omni_range = 9.0
	_light.shadow_enabled = false
	add_child(_light)
	_light.position = face * 0.3
	var fire_mat := StandardMaterial3D.new()
	fire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fire_mat.albedo_color = Color(1.0, 0.75, 0.35, 1.0)
	fire_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 4:
		var m := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		sm.radial_segments = 8
		sm.rings = 4
		m.mesh = sm
		m.material_override = fire_mat.duplicate()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		m.position = face * _rng.randf_range(0.05, 0.35) + Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf_range(-0.2, 0.3), _rng.randf_range(-0.2, 0.2))
		m.scale = Vector3.ONE * 0.1
		_fire.append(m)
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smoke_mat.albedo_color = Color(0.58, 0.56, 0.52, 0.0)
	smoke_mat.albedo_texture = _puff_texture()
	for i in 16:
		var m := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.0, 1.0)
		m.mesh = qm
		m.material_override = smoke_mat.duplicate()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		var side := 1.0 if i % 3 != 0 else -1.0          # most of it on the near side
		m.position = face * side * _rng.randf_range(0.1, 0.8) + Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.3, 0.6), _rng.randf_range(-0.5, 0.5))
		m.scale = Vector3.ONE * 0.3
		_smoke.append({m = m, grow = _rng.randf_range(2.0, 3.4), rise = _rng.randf_range(0.05, 0.22), drift = Vector3(_rng.randf_range(-0.15, 0.15), 0.0, _rng.randf_range(-0.15, 0.15))})
	# A scorch on the floor under it.
	var down := PhysicsRayQueryParameters3D.create(pos + face * 0.05, pos + face * 0.05 + Vector3.DOWN * 3.0, 1)
	down.exclude = skip
	var hit := space.intersect_ray(down)
	if not hit.is_empty():
		var mark := SurfaceMark.new()
		mark.texture_albedo = _puff_texture()
		mark.modulate = Color(0.04, 0.035, 0.03, 0.75)
		mark.size = Vector3(1.1, 0.05, 1.1)
		get_parent().add_child(mark)
		var y: Vector3 = (hit.normal as Vector3).normalized()
		var ref := Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT
		var x := ref.cross(y).normalized()
		mark.global_transform = Transform3D(Basis(x, y, x.cross(y).normalized()).rotated(y, _rng.randf() * TAU), hit.position)
	var sp := "res://assets/audio/%s.wav" % sound
	if ResourceLoader.exists(sp):
		var ap := AudioStreamPlayer3D.new()
		ap.stream = load(sp)
		ap.unit_size = 25.0
		ap.max_distance = 400.0
		ap.max_db = 6.0
		add_child(ap)
		ap.play()


static var _puff_tex: Texture2D


## A soft round puff (alpha falls off from the middle), made once.
static func _puff_texture() -> Texture2D:
	if _puff_tex == null:
		var img := Image.create(64, 64, true, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var d := Vector2(x - 31.5, y - 31.5).length() / 31.5
				var a := clampf(1.0 - d, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a * a * (0.8 + 0.2 * sin(x * 0.7) * cos(y * 0.6))))
		img.generate_mipmaps()
		_puff_tex = ImageTexture.create_from_image(img)
	return _puff_tex


func _process(delta: float) -> void:
	_t += delta
	if _light:
		_light.light_energy = 14.0 * clampf(1.0 - _t / 0.14, 0.0, 1.0)
		if _t > 0.14:
			_light.queue_free()
			_light = null
	for m in _fire:
		if not is_instance_valid(m):
			continue
		var k := clampf(_t / 0.22, 0.0, 1.0)
		m.scale = Vector3.ONE * lerpf(0.1, 1.1, sqrt(k))
		var mat := m.material_override as StandardMaterial3D
		mat.albedo_color = Color(1.0, lerpf(0.8, 0.35, k), lerpf(0.4, 0.1, k), 1.0 - k)
		if k >= 1.0:
			m.queue_free()
	for s in _smoke:
		var m: MeshInstance3D = s.m
		if not is_instance_valid(m):
			continue
		var k := clampf(_t / FADE, 0.0, 1.0)
		m.scale = Vector3.ONE * lerpf(0.3, float(s.grow), sqrt(k))
		m.position += (Vector3.UP * float(s.rise) + (s.drift as Vector3)) * delta
		var mat := m.material_override as StandardMaterial3D
		var a := clampf(_t / 0.2, 0.0, 1.0) * pow(1.0 - k, 1.5) * 0.95
		mat.albedo_color = Color(0.58, 0.56, 0.52, a)
	if _t > FADE + 0.2:
		queue_free()
