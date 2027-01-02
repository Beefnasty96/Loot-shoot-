class_name Zombie
extends Enemy
## One of the dead (Zombies mode, ZombieRun). An Enemy underneath - the same body,
## hitboxes, wounds and navigation - with a different head on it:
##
##   - it always knows where you are and it only ever comes for you: no posts, no cover,
##     no running away, no guns. Up close it claws;
##   - a round through the brain drops it, whatever the round of the game. Anywhere else
##     it takes more and more as the rounds go up (`toughness`), it doesn't bleed out and
##     a stopped heart doesn't trouble it - but bones still break: take its legs and it
##     crawls after you;
##   - boards in its way (Barricade) it tears off one at a time, a window it's cleared
##     it climbs in through, a door it opens;
##   - it shambles, jogs or runs (`pace`), by the round.
##
## The director (ZombieRun) spawns them, pays points for hits and kills, and clears the
## bodies away.

const PACES := [1.15, 2.3, 3.7]       ## m/s: shamble, jog, run
const CRAWL := 0.75
const CLAW_DAMAGE := 22.0
const CLAW_REACH := 1.9
const TEAR_TIME := 1.6                ## s to pull one board off
const BODY_RADIUS := 0.13             ## What bumps into walls (hits use the hitboxes): see become().
const LOOSE := 0.45                   ## How near a corner of its route counts as there (the agent's path_desired_distance),
const TIGHT := 0.15                   ##   and when it's just walked into a wall.
const VAULT_TIME := 1.0               ## s to climb in through a window

var run: ZombieRun
var pace := 0
var toughness := 1.0                  ## Body hits are divided by this (not a hit to the head).
var tearing: Barricade               ## The boards it's pulling at.
var killed_by := ""                   ## "head", "body", "knife", "blast": what the kill pays.
var born_ms := 0
var progress_at := Vector3.INF        ## Where it was when ZombieRun last checked it was getting anywhere.
var progress_t := 0.0
var _tear_t := 0.0
var _vault := {}                      ## Climbing in: {a, b, t, top}.
var _want_vault := {}                 ## At a window's link, waiting for the boards to go: {barricade, exit}.
var _near: Barricade                 ## Boards within reach (checked with the thinking).
var _groan_t := 0.0
var _path_t := 0.0
var _tight_t := 0.0


## Dress and place one. Call after adding it to the tree. `rising`: it starts on the floor
## and gets up (one that comes up out of the ground inside).
func become(rng: RandomNumberGenerator, as_pace: int, as_toughness: float, rising := false) -> void:
	faction = Faction.MERCS
	weapon = "knife"
	role = "pusher"
	rank = "thug"
	outfit_style = "civilian"
	pace = clampi(as_pace, 0, PACES.size() - 1)
	toughness = maxf(1.0, as_toughness)
	born_ms = Time.get_ticks_msec()
	randomize_person(rng)
	# Nothing in their pockets: nobody searches these.
	for g: InvGrid in model.equipment.grids(true):
		g.entries.clear()
	# Grey-green and long dead.
	var a := model.appearance
	a.skin_tone = a.skin_tone.lerp(Color(0.5, 0.6, 0.46), 0.78)
	a.eye_color = Color(0.86, 0.84, 0.62)
	model.apply_appearance()
	_hostile_rids = hitbox_rids()
	skills = Skills.new()
	title = "Zombie"
	blade = BladeDef.new()
	blade.id = "claws"
	blade.name = "Claws"
	# Both hands up in front of them, reaching (the knife fighter's guard, with no knife).
	var holder := Node3D.new()
	model.add_child(holder)
	model.knife = holder
	model.grip_right = holder
	model.pose_mode = CharacterModel.PoseMode.KNIFE
	var path := "res://assets/audio/knife_swish.wav"
	if ResourceLoader.exists(path):
		_audio.stream = load(path)
	# No wider than the paths are drawn for (the level's navmesh keeps 15 cm off the
	# walls): a wider body catches on the end of a wall or a door frame its route
	# bends round. (_unstick has the rest.)
	for c in get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is CapsuleShape3D:
			var cap := ((c as CollisionShape3D).shape as CapsuleShape3D).duplicate() as CapsuleShape3D
			cap.radius = BODY_RADIUS
			(c as CollisionShape3D).shape = cap
	agent.radius = BODY_RADIUS
	agent.path_desired_distance = LOOSE
	awareness = 1.0
	state = State.COMBAT
	if rising:
		model.sit = 1.0
		knocked_t = 0.8
	_groan_t = rng.randf_range(2.0, 9.0)


# ------------------------------------------------------------------ the head on it

## It knows where you are.
func _perceive(_dt: float) -> void:
	if _target_dead():
		can_see_target = false
		return
	can_see_target = true
	awareness = 1.0
	last_known = target.global_position
	_near = run.boards_near(self) if run else null


func _watch_grenades() -> void:
	pass


func _decide() -> void:
	state = State.IDLE if _target_dead() else State.COMBAT


func incapacitated() -> bool:
	return false


func panic() -> void:
	pass


func run_away() -> void:
	pass


func lure(_where: Vector3, _reach: float) -> void:
	pass


func hear_noise(_where: Vector3, _reach: float) -> void:
	pass


func _on_gunshot(_origin: Vector3, _shooter: RID, _loudness := 1.0) -> void:
	pass


func _on_impact(_info: Dictionary) -> void:
	pass


func prompt() -> String:
	return ""


func use(_p: Player) -> void:
	pass


## Getting up off the floor (it came up inside, or it's been knocked flat), not crawling.
func rising() -> bool:
	return knocked_t > 0.0 or (model.sit > 0.3 and _sit_target <= 0.0)


## Its legs are gone: it drags itself along.
func crawling() -> bool:
	return _sit_target >= 1.0 or damage.legs_paralysed


func _readiness(_alert: bool) -> float:
	return 0.0 if state != State.COMBAT or rising() else 1.0


func _wants_crouch() -> bool:
	# Ducking through a window frame.
	return not _vault.is_empty() and float(_vault.t) > 0.15 and float(_vault.t) < 0.85


# ------------------------------------------------------------------ what it does

func _act(delta: float) -> void:
	if state != State.COMBAT or _ladder or not _vault.is_empty() or rising() or tearing:
		return
	if target == null or _target_dead():
		return
	_groan(delta)
	var reach := 1.0 if crawling() else 1.3
	var d := global_position.distance_to(target.global_position)
	if d < 2.5:
		_face(target.global_position)
	if _melee_windup >= 0.0:
		_melee_windup -= delta
		if _melee_windup < 0.0:
			_claw()
		return
	if d < reach and _melee_t <= 0.0 and _flinch <= 0.0 and stunned <= 0.0:
		_melee_windup = 0.32
		model.stab(0.6)
		_audio.pitch_scale = _rng.randf_range(0.7, 0.9)
		_audio.play()


func _groan(delta: float) -> void:
	_groan_t -= delta
	if _groan_t > 0.0:
		return
	_groan_t = _rng.randf_range(5.0, 12.0)
	if run:
		run.groan(self)


## A swipe. It only lands if there's nothing between its hands and you.
func _claw() -> void:
	_melee_t = _rng.randf_range(0.9, 1.3)
	if target == null or _target_dead():
		return
	var eye := _eye_pos() - Vector3(0, 0.25, 0)
	var low: bool = "crouching" in target and target.crouching
	var to: Vector3 = target.global_position + Vector3(0, _rng.randf_range(0.95, 1.3) * (0.6 if low else 1.0), 0) - eye
	if to.length() > CLAW_REACH:
		return
	var dir := to.normalized()
	var rays: Array = []
	for off in [-0.1, 0.0, 0.1]:
		var side: Vector3 = dir.cross(Vector3.UP).normalized() * float(off)
		rays.append([eye + side, eye + side + dir * CLAW_REACH])
	var ex: Array[RID] = [get_rid()]
	ex.append_array(_hostile_rids)
	var hit := Melee.sweep(get_world_3d().direct_space_state, rays, ex)
	if hit.is_empty() or not (hit.collider is Hitbox) or (hit.collider as Hitbox).receiver != target:
		return
	var hb := hit.collider as Hitbox
	var zone := hb.zone
	var bone := hb.bone_name
	if zone == "head":            # they go for the body: a swipe isn't a death blow
		zone = "thorax"
		bone = "UpperChest"
	var dmg := CLAW_DAMAGE * (run.claw_mult() if run else 1.0)
	var wound := {zone = zone, bone = bone, kind = "slash", through = false, lost = 0.0, depth_mm = 4.0, length_mm = 80.0,
		heavy = false, rate = 0.8, clot = 20.0}
	var info := {
		weapon = "blade", kind = "slash", result = "slash", blade = blade, zombie = true,
		position = hit.position, normal = hit.normal, direction = dir, cut_dir = dir.cross(Vector3.UP).normalized(),
		collider = hb, zone = zone, bone = bone, material = "",
		damage = dmg, deposited = 0.0, momentum = 8.0, energy_out = 0.0,
		exit_pos = null, wound_ratio = 1.0, depth_mm = 4.0, length_mm = 80.0, neck = false, cloth_j = 0.0,
		wound = wound, bleed = "bleed 0.8 ml/s",
	}
	target.take_hit(info)
	Ballistics.melee_impact.emit(info)
	if run:
		run.player_clawed()


# ------------------------------------------------------------------ getting hit

func take_hit(info: Dictionary) -> void:
	var dir: Vector3 = info.get("direction", -global_transform.basis.z)
	var push := hit_impulse(info)
	var wound: Dictionary = info.wound if info.has("wound") else DamageModel.make_wound(info)
	wound.rate = float(wound.get("rate", 0.0)) * 0.2        # the dead don't have much left to bleed
	wound.heavy = false
	damage.add_wound(wound)
	Ballistics.blood.hit(info, wound)
	if dead:
		model.apply_ragdoll_impulse(dir * push, info.position, info.bone)
		return
	var zone := String(info.get("zone", "thorax"))
	var yours: bool = _by_target(info) or info.get("weapon", "") == "blade"
	# What still matters to them: the brain, and bones. Not hearts, lungs or arteries.
	if zone != "head" and info.has("organs"):
		info.organs = (info.organs as Array).filter(func(h): return h.kind in ["bone", "joint", "cord"])
	damage.apply_organs(info)
	var k := run.damage_mult(info, self) if run and yours else 1.0
	if zone != "head":
		k /= toughness
	info.damage = float(info.get("damage", 0.0)) * k
	info.bleed = DamageModel.bleed_text(info, wound)
	if run and run.insta_kill() and yours:
		damage._kill("wound")
	else:
		damage.apply(zone, info.damage)
	if damage.dead:
		killed_zone = zone
		killed_by = "knife" if info.get("weapon", "") == "blade" else ("head" if zone == "head" else "body")
		die(dir * push, info.position, info.bone)
		return
	if run and yours:
		run.zombie_hit(self)
	# A stagger, and on they come.
	model.react(zone, dir, clampf(push / model.segment_mass_kg(info.bone) * 1.5, 0.05, 1.5))
	var flat := Vector3(dir.x, 0.0, dir.z)
	_stagger += global_transform.basis.inverse() * flat * (push / model.total_mass_kg()) * 8.0
	_flinch = 0.2
	_mobility = damage.mobility()


func take_blast(kpa: float, dir: Vector3) -> void:
	var push := clampf(kpa * 0.5, 0.0, 260.0)
	if dead:
		model.apply_ragdoll_impulse(dir * push, global_position + Vector3(0, 1.1, 0), "")
		return
	# Overpressure that would only wind a living man does little to these; close in it
	# takes them apart.
	if kpa >= 90.0 / sqrt(toughness) or (run and run.insta_kill()):
		killed_by = "blast"
		damage._kill("blast")
		die(dir * push + Vector3.UP * push * 0.3, global_position + Vector3(0, 1.1, 0), "")
		return
	damage.apply("thorax", kpa * 0.35 / toughness)
	if damage.dead:
		killed_by = "blast"
		die(dir * push, global_position + Vector3(0, 1.1, 0), "")
		return
	stunned = maxf(stunned, clampf(kpa / 40.0, 0.3, 3.0))
	knock_down(Vector3(dir.x, 0.0, dir.z).normalized())


func die(impulse := Vector3.ZERO, at := Vector3.ZERO, bone := "") -> void:
	if dead:
		return
	tearing = null
	if not _vault.is_empty():
		collision_mask = 1 | 2 | 32
		_vault = {}
	super.die(impulse, at, bone)
	remove_from_group("interactable")
	if run:
		run.zombie_died(self)


# ------------------------------------------------------------------ moving

## Their path goes in through a window (a Barricade's link): climb in once it's clear.
func _on_link(details: Dictionary) -> void:
	var owner_node: Object = details.get("owner")
	if owner_node != null and owner_node.has_meta("barricade"):
		if _vault.is_empty():
			_want_vault = {barricade = owner_node.get_meta("barricade"), exit = details.get("link_exit_position", global_position)}
		return
	super._on_link(details)


func _start_vault(b: Barricade, exit: Vector3) -> void:
	_want_vault = {}
	tearing = null
	if run:
		run.vaults += 1
	_vault = {a = global_position, b = exit, t = 0.0, top = b.sill_y() + 0.12}
	collision_mask = 0           # through the frame: nothing to catch on
	velocity = Vector3.ZERO


func _vault_step(delta: float) -> void:
	_vault.t = float(_vault.t) + delta / VAULT_TIME
	var t := clampf(float(_vault.t), 0.0, 1.0)
	var a: Vector3 = _vault.a
	var b: Vector3 = _vault.b
	var p := a.lerp(b, smoothstep(0.0, 1.0, t))
	var lift := maxf(0.0, float(_vault.top) - maxf(a.y, b.y))
	p.y = lerpf(a.y, b.y, t) + sin(t * PI) * (lift + 0.05)
	global_position = p
	_face(b + (b - a))
	if t >= 1.0:
		_vault = {}
		collision_mask = 1 | 2 | 32
		_goal = Vector3.INF          # a fresh path from inside


func _move(delta: float) -> void:
	if _ladder:
		_climb_move(delta)
		return
	if not _vault.is_empty():
		_vault_step(delta)
		return
	var want := Vector3.ZERO
	var moving := state == State.COMBAT and target != null and not rising() and _throwing < 0.0 and frozen_t <= 0.0 and stunned <= 0.0
	var speed: float = CRAWL if crawling() else float(PACES[pace]) * maxf(_mobility, 0.3)
	tearing = null
	# A window it has reached: boards first, then in.
	if moving and not _want_vault.is_empty():
		var wb: Barricade = _want_vault.barricade
		if not is_instance_valid(wb):
			_want_vault = {}
		elif wb.boards > 0:
			tearing = wb
		elif not crawling():
			_start_vault(wb, _want_vault.exit)
			return
		else:
			_want_vault = {}         # no legs to climb with: round by a door
	if moving and tearing == null:
		# A fresh route a few times a second (more often close in), not every step you take.
		_path_t -= delta
		if _path_t <= 0.0 or _goal == Vector3.INF:
			_path_t = 0.2 if global_position.distance_squared_to(target.global_position) < 36.0 else 0.5
			_go(target.global_position, 0.6)
		var next := agent.get_next_path_position()
		# Where the map it walks by runs out short of you (the yard next door), it just
		# comes straight at you.
		if agent.is_navigation_finished() and global_position.distance_to(target.global_position) > 1.2:
			next = target.global_position
		want = next - global_position
		want.y = 0.0
		# Boards across the way it's going: stop and pull them off.
		if _near and is_instance_valid(_near) and _near.boards > 0:
			var to_b := _near.toward(global_position)
			if want.length() < 0.05 or to_b.dot(want.normalized()) > 0.25:
				tearing = _near
	if tearing:
		want = Vector3.ZERO
		_face(global_position + tearing.toward(global_position) * 2.0)
		_tear_t -= delta
		if _tear_t <= 0.0:
			_tear_t = TEAR_TIME
			model.stab(0.5)
			tearing.tear(self)
	elif moving and want.length() > 0.05:
		want = want.normalized() * speed
		want = _unstick(want, speed, delta)        # (Enemy: step round a door frame, shoulder past an open door)
		_yaw_target = atan2(-want.x, -want.z)
		_door_t -= delta
		if _door_t <= 0.0:
			_door_t = 0.15
			_open_doors(want)
	else:
		want = Vector3.ZERO
	velocity.x = move_toward(velocity.x, want.x, delta * 10.0)
	velocity.z = move_toward(velocity.z, want.z, delta * 10.0)
	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0
		if velocity.x == 0.0 and velocity.z == 0.0 and want == Vector3.ZERO:
			_still += 1
			if _still > 2 and _still % 8 != 0:
				return
	if velocity.x != 0.0 or velocity.z != 0.0:
		_still = 0
	move_and_slide()


## Walking and getting nowhere (Enemy's, for something with no second thoughts). An open
## door's leaf it shoulders past, a shut door it opens. Behind others of its kind it just
## keeps pushing. Anything else is a corner it cut - its route bends round the end of a
## wall and it's gone for the far side too soon - so for a couple of seconds it follows a
## fresh route corner by corner (TIGHT), and only if that keeps failing steps aside.
func _unstick(want: Vector3, speed: float, delta: float) -> Vector3:
	if not _leaf_by.is_empty():
		_leaf_t -= delta
		if _leaf_t <= 0.0:
			for l in _leaf_by:
				if is_instance_valid(l):
					remove_collision_exception_with(l)
			_leaf_by.clear()
	if _tight_t > 0.0:
		_tight_t -= delta
		if _tight_t <= 0.0:
			agent.path_desired_distance = LOOSE
	if _nudge_t > 0.0:
		_nudge_t -= delta
		return _nudge * speed
	if target and is_instance_valid(target) and global_position.distance_to(target.global_position) < 2.0:
		_prog_t = 0.0
		_prog_at = global_position
		return want
	_prog_t += delta
	if _prog_t < 0.4:
		return want
	var got := Vector2(global_position.x - _prog_at.x, global_position.z - _prog_at.z).length()
	var fine := got > speed * _prog_t * 0.25
	_prog_t = 0.0
	_prog_at = global_position
	if fine:
		if global_position.distance_to(_stuck_at) > 1.5:
			_stuck_n = 0
		return want
	var crowd := false
	var world := false
	var off := Vector3.ZERO
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var body := c.get_collider() as PhysicsBody3D
		if body == null:
			continue
		if body.collision_layer & Door.LAYER and body.has_meta("door"):
			var d := body.get_meta("door") as Door
			if d and d.is_open:
				add_collision_exception_with(body)
				_leaf_by.append(body)
				_leaf_t = 1.5
			elif d:
				d.open_from(global_position)
				d.opened_by = self
				d._play_swing(true, -3.0)
			return want
		if body.collision_layer & 2:
			crowd = true
		else:
			world = true
			off += Vector3(c.get_normal().x, 0.0, c.get_normal().z)
	if crowd and not world:
		return want                       # in the queue: keep pushing
	if _stuck_n == 0:
		_stuck_at = global_position
	_stuck_n += 1
	agent.path_desired_distance = TIGHT
	_tight_t = 2.5
	_goal = Vector3.INF                   # (a fresh route next step)
	_path_t = 0.0
	if _stuck_n >= 3:
		# Still there: a step back and to one side (the other side next time).
		var ahead := want.normalized()
		var side := Vector3(-ahead.z, 0.0, ahead.x) * (1.0 if _stuck_n % 2 == 1 else -1.0)
		_nudge = ((off.normalized() if off.length() > 0.05 else -ahead) * 0.7 + side).normalized()
		_nudge_t = 0.35
		return _nudge * speed
	return want


func _turn(delta: float) -> void:
	if not _vault.is_empty():
		rotation.y = lerp_angle(rotation.y, _yaw_target, minf(1.0, delta * 8.0))
		return
	super._turn(delta)
