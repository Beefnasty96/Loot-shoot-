class_name PerkSenses
extends Node3D
## The perks that show you something (a child of the Player): what your round will do to
## the wall you're aiming at (Wall Reader), where it'll glance off (Bank Shot), somebody's
## armour (Size 'Em Up), who's moving behind a door (Ear to the Door), people you've seen
## through a keyhole (Cased It), and where they think you are (Last Seen); how far off it
## is (Range Finder), whether he's reloading (Count Their Rounds) or bleeding (Wound
## Tracker); people you've held your aim on (Spotter), behind a door you've opened (Read
## the Room) or all of them as you arrive (The Plan); and a live grenade (Fire in the Hole).
## `text` / `color` are the line the HUD puts by the crosshair, `alert` the warning above it.

const FIGURES := 12
const HEAR_BEHIND := 8.0
const LISTEN_TIME := 0.7
const AIM_PERKS := ["wall_reader", "bank_shot", "size_em_up", "range_finder", "count_their_rounds", "wound_tracker", "spotter"]
const SPOT_HOLD := 1.0             ## Spotter: seconds on him,
const SPOT_TIME := 8.0             ## and how long he stays marked.
const ROOM_REACH := 25.0 * 0.3048  ## Read the Room: this far from the door, m,
const ROOM_TIME := 3.0
const PLAN_TIME := 12.0            ## The Plan.
const SIXTH_REACH := 40.0 * 0.3048 ## Sixth Sense: an opponent nearer than this, m.
const GRENADE_REACH := 12.0        ## Fire in the Hole: a grenade nearer than this, m.

var player: Player
var text := ""
var color := Color(1, 1, 1)
var marks := {}                    ## Npc -> seconds left (Cased It, Spotter, Read the Room, The Plan).
var alert := ""                    ## A warning for the HUD (Fire in the Hole).
var _spot: Npc                     ## Who your aim's been resting on (Spotter),
var _spot_t := 0.0                 ## and for how long.
var _planned := false              ## The Plan's been shown.
var _age := 0.0
var _t := 0.0
var _listen := 0.0
var _figures: Array[Node3D] = []
var _ghost: Node3D
var _line: MeshInstance3D
var _line_mesh: ImmediateMesh


func _ready() -> void:
	top_level = true
	_line_mesh = ImmediateMesh.new()
	_line = MeshInstance3D.new()
	_line.mesh = _line_mesh
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_line.material_override = m
	add_child(_line)


func _process(delta: float) -> void:
	global_transform = Transform3D()
	for n in marks.keys():
		marks[n] -= delta
		if marks[n] <= 0.0 or not is_instance_valid(n) or n.dead:
			marks.erase(n)
	_age += delta
	_t -= delta
	if _t <= 0.0:
		_t = 0.08
		_read_aim()
		_case()
		_warn()
		_plan()
	_show_people(delta)
	_show_ghost()


# ------------------------------------------------------------------ what you're aiming at

func _read_aim() -> void:
	text = ""
	_line_mesh.clear_surfaces()
	var pk := player.perks
	var fa := player.firearm
	var any := false
	for id: String in AIM_PERKS:
		any = any or pk.has(id)
	if not any or not player.aiming or fa == null or fa.gun == null \
			or not player.active_weapon in ["rifle", "pistol"] or player.vitals.dead:
		_spot = null
		return
	var cam := player.fp_camera
	var from := cam.global_position
	var dir := -cam.global_transform.basis.z
	var skip := player.hitbox_rids()
	skip.append(player.get_rid())
	# What the sights are on: somebody, or something.
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 300.0, 1 | Hitbox.LAYER | Door.LAYER, skip)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var feet := "%d ft" % roundi(from.distance_to(hit.position) / 0.3048) if pk.has("range_finder") and not hit.is_empty() else ""
	var who: Object = (hit.collider as Hitbox).receiver if not hit.is_empty() and hit.collider is Hitbox else null
	_spotter(who as Npc)
	if who != null:
		var bits: Array[String] = []
		color = Color(0.9, 0.92, 0.88)
		var near := from.distance_to(hit.position) <= 60.0
		var plates := Armor.plates_of(Armor.equipment_of(who))
		if pk.has("size_em_up") and near and who is Node3D and plates.carrier != null:
			var facing := (who as Node3D).global_transform.basis.z.dot(dir) > 0.0     # they face -Z
			var it: InvItem = plates.front if facing else plates.back
			var side := "front" if facing else "back"
			bits.append("%s plate: %s  %d%%" % [side, Armor.PLATES[it.def.id].level, roundi(it.condition * 100.0)] if it else "no %s plate" % side)
			color = Color(1.0, 0.7, 0.35) if it else Color(0.55, 0.95, 0.55)
		var e := who as Enemy
		if e != null and not e.dead:
			if pk.has("count_their_rounds") and e.weapon != "knife":
				if e.reloading > 0.0:
					bits.append("reloading")
				elif not e.loaded():
					bits.append("empty")
			if pk.has("wound_tracker"):
				var w := wound_words(e)
				if w != "":
					bits.append(w)
		if feet != "":
			bits.append(feet)
		text = "   ".join(bits)
		if not bits.is_empty():
			return
	if not (pk.has("wall_reader") or pk.has("bank_shot")):
		text = feet
		color = Color(0.9, 0.92, 0.88)
		return
	text = feet
	color = Color(0.9, 0.92, 0.88)
	var ammo: AmmoType = fa.chambered if fa.chambered else fa.mag_ammo
	if fa.revolver:
		ammo = fa.mag_item.shells.back() if fa.has_mag and not fa.mag_item.shells.is_empty() else null
	if ammo == null:
		return
	var r := Ballistics.predict(from, dir, ammo, fa.velocity_factor(ammo), skip)
	if not r.hit or r.person:
		return
	var tail := ("   " + feet) if feet != "" else ""
	if pk.has("bank_shot") and float(r.bounce) >= 0.35:
		_draw_bounce(r)
		text = "ricochet %d%%" % roundi(minf(1.0, r.bounce) * 100.0) + tail
		color = Color(1.0, 0.9, 0.35)
	elif pk.has("wall_reader") and float(r.dist) < 40.0:
		text = ("goes through" if r.through else "stops") + tail
		color = Color(0.55, 0.95, 0.55) if r.through else Color(1.0, 0.5, 0.42)


## Wound Tracker: how he's doing, in a word or two ("" = not a scratch on him).
static func wound_words(e: Npc) -> String:
	if e.damage.is_bleeding_heavily():
		return "bleeding out"
	if e.damage.bleed_rate() > 0.05:
		return "bleeding"
	for z: String in DamageModel.ZONES:
		if e.damage.hurt(z) > 0.02:
			return "hurt"
	return ""


## Spotter: your aim's rested on him long enough and he's marked.
func _spotter(who: Npc) -> void:
	if who == null or who.dead or not player.perks.has("spotter") or not who.is_in_group("enemy"):
		_spot = null
		_spot_t = 0.0
		return
	if who != _spot:
		_spot = who
		_spot_t = 0.0
	_spot_t += 0.08
	if _spot_t >= SPOT_HOLD:
		marks[who] = maxf(float(marks.get(who, 0.0)), SPOT_TIME)


## Read the Room: you've opened a door.
func door_opened(at: Vector3) -> void:
	mark_near(at, ROOM_REACH, ROOM_TIME)


## Everyone near `at` shows for a moment.
func mark_near(at: Vector3, reach: float, seconds: float) -> void:
	for n in get_tree().get_nodes_in_group("enemy"):
		var who := n as Npc
		if who != null and not who.dead and who.global_position.distance_to(at) <= reach and absf(who.global_position.y - at.y) < 2.5:
			marks[who] = maxf(float(marks.get(who, 0.0)), seconds)


## The Plan: as you arrive, everyone in the place shows for a while.
func _plan() -> void:
	if _planned or _age < 0.5:
		return
	var all := get_tree().get_nodes_in_group("enemy")
	if all.is_empty() and _age < 6.0:
		return                               # (they may not be in yet)
	_planned = true
	if not player.perks.has("the_plan"):
		return
	for n in all:
		var who := n as Npc
		if who != null and not who.dead:
			marks[who] = maxf(float(marks.get(who, 0.0)), PLAN_TIME)


## Fire in the Hole: the nearest live grenade, and how far.
func _warn() -> void:
	alert = ""
	_duel_senses()
	if not player.perks.has("fire_in_the_hole") or player.vitals.dead:
		return
	var best := GRENADE_REACH
	for n in get_tree().get_nodes_in_group("grenade"):
		var g := n as Node3D
		if g == null or g.get("gone"):
			continue
		best = minf(best, g.global_position.distance_to(player.global_position))
	if best < GRENADE_REACH:
		alert = "GRENADE  %d ft" % roundi(best / 0.3048)


## In a duel. Sixth Sense: someone's near. Overwatch: whoever your crew can see is marked.
func _duel_senses() -> void:
	var lv := player.moves.duel_level()
	if lv == null or player.vitals.dead:
		return
	if player.perks.has("sixth_sense"):
		var best := SIXTH_REACH
		for e in lv.enemies:
			if is_instance_valid(e) and not e.dead:
				best = minf(best, e.global_position.distance_to(player.global_position))
		if best < SIXTH_REACH:
			alert = "SOMEONE'S CLOSE  %d ft" % roundi(best / 0.3048)
	if player.perks.has("overwatch"):
		for c in lv.crew:
			if is_instance_valid(c) and not c.dead and c.can_see_target and is_instance_valid(c.target) and not c.target.dead:
				marks[c.target] = maxf(float(marks.get(c.target, 0.0)), 1.5)


func _draw_bounce(r: Dictionary) -> void:
	var from: Vector3 = r.point
	var to: Vector3 = from + (r.out as Vector3) * 14.0
	var q := PhysicsRayQueryParameters3D.create(from + (r.normal as Vector3) * 0.02, to, 1 | Hitbox.LAYER | Door.LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		to = hit.position
	var cam := player.fp_camera.global_position
	var side := (to - from).cross(cam - (from + to) * 0.5).normalized()
	var near := side * from.distance_to(cam) * 0.002          # (as thick at the far end as at the near one)
	var far := side * to.distance_to(cam) * 0.002
	var up := (cam - to).cross(side).normalized() * to.distance_to(cam) * 0.006
	var a := Color(1.0, 0.9, 0.3, 0.9)
	var b := Color(1.0, 0.9, 0.3, 0.55)
	_line_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	# The path, and a diamond where it ends up.
	for v: Array in [[from - near, a], [from + near, a], [to + far, b], [from - near, a], [to + far, b], [to - far, b],
			[to - far * 3.0, a], [to + up, a], [to + far * 3.0, a], [to - far * 3.0, a], [to + far * 3.0, a], [to - up, a]]:
		_line_mesh.surface_set_color(v[1])
		_line_mesh.surface_add_vertex(v[0])
	_line_mesh.surface_end()


# ------------------------------------------------------------------ people through walls

## Cased It: whoever's in view through the keyhole gets marked.
func _case() -> void:
	var kh := player.keyhole
	if not player.perks.has("cased_it") or not kh.active or not is_instance_valid(kh.cam):
		return
	var from := kh.cam.global_position
	for n in get_tree().get_nodes_in_group("npc"):
		var who := n as Npc
		if who == null or who.dead:
			continue
		var at := who.global_position + Vector3(0, 1.2, 0)
		if from.distance_to(at) > 25.0 or not kh.cam.is_position_in_frustum(at):
			continue
		var q := PhysicsRayQueryParameters3D.create(from, at, 1 | Door.LAYER)
		if kh.door and kh.door.panel():
			q.exclude = [kh.door.panel().get_rid()]
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			marks[who] = 10.0


func _show_people(delta: float) -> void:
	var show: Array = []               # [where, yaw, how clear]
	for n in marks:
		show.append([n.global_position, n.rotation.y, clampf(marks[n] / 2.0, 0.0, 1.0) * 0.5])
	# Ear to the Door: crouched and still at a shut door for a moment.
	var d: Door = null
	if player.perks.has("ear_to_the_door") and player.crouching and Vector2(player.velocity.x, player.velocity.z).length() < 0.2 and not player.ui_locked:
		for n in get_tree().get_nodes_in_group("door"):
			var door := n as Door
			if door and not door.is_open and not door.broken and door.interact_point().distance_to(player.global_position + Vector3(0, 1, 0)) < 1.6:
				d = door
				break
	_listen = _listen + delta if d else 0.0
	if d and _listen > LISTEN_TIME:
		var near := d.to_local(player.global_position).z
		for n in get_tree().get_nodes_in_group("npc"):
			var who := n as Npc
			if who == null or who.dead or marks.has(who) or who.global_position.distance_to(d.global_position) > HEAR_BEHIND:
				continue
			if signf(d.to_local(who.global_position).z) == signf(near) or absf(who.global_position.y - player.global_position.y) > 1.5:
				continue
			var v := who.velocity
			if Vector2(v.x, v.z).length() > 0.3:
				show.append([who.global_position, who.rotation.y, 0.28])
	for i in mini(show.size(), FIGURES):
		if i >= _figures.size():
			var f := figure(Color(1.0, 0.65, 0.3))
			add_child(f)
			_figures.append(f)
		var g := _figures[i]
		g.visible = true
		g.global_position = show[i][0]
		g.rotation.y = show[i][1]
		((g.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = show[i][2]
	for i in range(show.size(), _figures.size()):
		_figures[i].visible = false


var _ghost_at := Vector3.INF


## Last Seen: a ghost of you where whoever lost you last thinks you are.
func _show_ghost() -> void:
	var at := Vector3.INF
	if player.perks.has("last_seen") and not player.vitals.dead:
		var fresh := INF
		for n in get_tree().get_nodes_in_group("enemy"):
			var e := n as Enemy
			if e == null or e.dead or e.can_see_target or e.last_known == Vector3.INF \
					or not e.state in [Enemy.State.COMBAT, Enemy.State.COVER, Enemy.State.SEARCH, Enemy.State.INVESTIGATE]:
				continue
			if e._unseen < fresh:
				fresh = e._unseen
				at = e.last_known
	if at == Vector3.INF or at.distance_to(player.global_position) < 1.2:
		if _ghost:
			_ghost.visible = false
		return
	if _ghost == null:
		_ghost = figure(Color(0.75, 0.85, 1.0, 0.3))
		add_child(_ghost)
	_ghost.visible = true
	if at != _ghost_at:                    # (a noise can be heard from chest height: stand it on the floor)
		_ghost_at = at
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at + Vector3.DOWN * 3.0, 1))
		_ghost.global_position = hit.position if not hit.is_empty() else at


## A plain standing figure you can see through walls.
static func figure(c: Color) -> Node3D:
	var root := Node3D.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.no_depth_test = true
	for p: Array in [[0.105, 0.24, Vector3(0, 1.66, 0)], [0.19, 0.66, Vector3(0, 1.17, 0)], [0.085, 0.86, Vector3(0.1, 0.43, 0)], [0.085, 0.86, Vector3(-0.1, 0.43, 0)],
			[0.055, 0.62, Vector3(0.25, 1.14, 0)], [0.055, 0.62, Vector3(-0.25, 1.14, 0)]]:
		var mi := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = p[0]
		cap.height = p[1]
		cap.radial_segments = 8
		cap.rings = 3
		mi.mesh = cap
		mi.position = p[2]
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root
