class_name PerkMoves
extends Node
## The perks that are something you do (a child of the Player): sliding, knocking people
## over, dashing between cover, firing blind, dragging bodies, holding someone in front of
## you, throwing a grenade back, tossing a coin; the ones a kill sets off (The Zone,
## Momentum, On a Roll, Unstoppable, Adrenaline Rush, Cut the Head Off) and what a kill or
## one of your hits is worth (kill_xp, hit_mult); and who can see you right now. Everything works off buttons the game already has. The player asks this node
## at the right moments; with no perks it does nothing.

const SLIDE_TIME := 0.85
const SLIDE_SPEED := 7.5
const SLIDE_COST := 10.0
const TACKLE_COST := 15.0
const DASH_RANGE := 8.0
const DASH_SPEED := 6.5
const GRAB_HOLD := 0.45          ## Seconds holding A on a body to take hold of it.
const SHIELD_TIME := 15.0        ## He works himself loose after this.
const ZONE_TIME := 1.0           ## Real seconds.
const ZONE_SCALE := 0.35
const ZONE_WAIT := 30.0
const MOMENTUM_TIME := 5.0
const ROLL_TIME := 3.0           ## On a Roll: seconds your next aimed shot stays dead on.
const UNSTOPPABLE_TIME := 5.0
const RUSH_TIME := 10.0          ## Adrenaline Rush: seconds without pain.
const NOON_WAIT := 45.0          ## High Noon: real seconds before it can happen again.
const DEAD_EYE := 100.0 * 0.3048 ## Dead Eye: a kill from further than this, m.
const POINT_BLANK := 10.0 * 0.3048

var player: Player
var slide_t := 0.0
var _slide_dir := Vector3.ZERO
var dash := {}                    ## The cover you're dashing to ({} = none).
var _dash_t := 0.0
var drag: Npc                     ## The body you're dragging.
var _grab: Npc                    ## A went down on this body: a tap searches, a hold drags.
var _grab_t := 0.0
var shield: Enemy                 ## Held in front of you.
var _shield_t := 0.0
var funnel_t := 0.0               ## Fatal Funnel: seconds left of the quick aim.
var zone_t := 0.0                 ## The Zone: real seconds left of slow time.
var zone_wait := 0.0
var momentum: Array[float] = []   ## Seconds left on each stack.
var second_wind_used := false
var _coin_t := -1.0
var _coin_wait := 0.0
var roll_t := 0.0                 ## On a Roll: seconds left.
var unstoppable_t := 0.0          ## Unstoppable: seconds left.
var noon_wait := 0.0              ## High Noon: real seconds until it's ready again.
var seen_by := 0                  ## Hostiles who can see you right now (looked at 5 times a second).
var engaged := 0                  ## Hostiles who know where you are.
var _watch_t := 0.0
var hot := {}                     ## Bullets of yours that hit harder (Last Round): instance id -> true.
var hit_from := Vector3.ZERO      ## Which way the last hit on you was travelling (Head on a Swivel),
var hit_t := 0.0                  ## and how long its mark has left to show.
const HIT_MARK := 1.6
const COMING_TIME := 5.0          ## Keep It Coming.
const HOT_TIME := 5.0             ## Hothead.
const ROOM_BROOM := 30.0 * 0.3048
const ROCK_ROUNDS := 10           ## Rock and Roll: this many in one burst,
const ROCK_REACH := 60.0 * 0.3048 ## and everyone this near ducks.
var coming_t := 0.0               ## Keep It Coming: seconds of quicker reloads left.
var hot_head_t := 0.0             ## Hothead: seconds of hitting harder left.
var rites_used := false           ## Last Rites (Zombies): that was the once.


func _exit_tree() -> void:
	_end_zone()


func has(id: String) -> bool:
	return player.perks.has(id)


## Hands or feet busy with one of these: no shooting.
func busy() -> bool:
	return drag != null or not dash.is_empty()


## How much faster or slower these make you.
func speed_mult() -> float:
	var k := 1.0 + 0.1 * momentum.size()
	if seen_by == 0 and has("flank_speed"):
		k *= 1.1
	if drag:
		k *= 0.5
	if shield:
		k *= 0.6
	if has("minimalist") and player.carried_weight() < 20.0 * Perks.POUND:
		k *= 1.1
	return k


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.01)
	if zone_t > 0.0:
		zone_t -= real
		if zone_t <= 0.0:
			_end_zone()
	zone_wait = maxf(0.0, zone_wait - real)
	noon_wait = maxf(0.0, noon_wait - real)
	funnel_t = maxf(0.0, funnel_t - delta)
	roll_t = maxf(0.0, roll_t - delta)
	unstoppable_t = maxf(0.0, unstoppable_t - delta)
	hit_t = maxf(0.0, hit_t - delta)
	coming_t = maxf(0.0, coming_t - delta)
	hot_head_t = maxf(0.0, hot_head_t - delta)
	_watch_t -= delta
	if _watch_t <= 0.0:
		_watch_t = 0.2
		_watch()
	# How that looks from outside: down on the ground in a slide, or when it wasn't today.
	var down := slide_t > 0.0 or player.vitals.down_t > 0.0
	if down or player.character.sit > 0.0:
		player.character.sit = move_toward(player.character.sit, 1.0 if down else 0.0, delta * (8.0 if down else 3.0))
	for i in range(momentum.size() - 1, -1, -1):
		momentum[i] -= delta
		if momentum[i] <= 0.0:
			momentum.remove_at(i)
	_coin_tick(delta)
	# A on a body: tap = search, hold = take hold of it.
	if _grab:
		if not is_instance_valid(_grab) or not player.can_act():
			_grab = null
		elif Input.is_action_pressed("interact"):
			_grab_t += delta
			if _grab_t >= GRAB_HOLD:
				drag = _grab
				_grab = null
				player.sprinting = false
				player._med_note("Dragging the body. A: let go")
		else:
			var b := _grab
			_grab = null
			b.use(player)


## Who can see you, and who knows where you are (Flank Speed, Showdown).
func _watch() -> void:
	seen_by = 0
	engaged = 0
	if not is_inside_tree():
		return
	for n in get_tree().get_nodes_in_group("enemy"):
		var e := n as Enemy
		if e == null or e.dead:
			continue
		if e.can_see_target:
			seen_by += 1
		if e.awareness >= 1.0:
			engaged += 1


# ------------------------------------------------------------------ kills and hits

## What this kill's XP is multiplied by: Dead Eye, Old Iron, the Show-Off.
func kill_xp(e: Node) -> float:
	var k := 1.0
	if has("dead_eye") and e is Node3D and player.global_position.distance_to((e as Node3D).global_position) > DEAD_EYE:
		k *= 1.5
	var fa := player.firearm
	if has("old_iron") and player.active_weapon in ["rifle", "pistol"] and fa and fa.gun and fa.gun.def.weapon_id in MissionBonus.PERIOD_GUNS:
		k *= 1.25
	if has("showoff"):
		k *= 1.5 if String(e.get("killed_zone")) == "head" else 0.75
	return k


## What one of your rounds' damage to a hostile is multiplied by (Enemy.take_hit asks):
## Ambush, Point Blank, Last Round.
func hit_mult(info: Dictionary, e: Enemy) -> float:
	var k := 1.0
	if has("ambush") and e.unaware():
		k *= 1.5
	if has("point_blank") and float(info.get("distance", 99.0)) < POINT_BLANK:
		k *= 1.25
	if hot.has(info.get("bullet", 0)):
		k *= 1.3
	var fa := player.firearm
	if has("room_broom") and fa and fa.gun and float(info.get("distance", 99.0)) < ROOM_BROOM \
			and String(WeaponDB.weapon(fa.gun.def.weapon_id).get("kind", "")) == "smg":
		k *= 1.2
	if has("big_bore") and info.get("ammo") is AmmoType and (info.ammo as AmmoType).caliber in PerkDB.BIG_BORES:
		k *= 1.15
	if hot_head_t > 0.0:
		k *= 1.3
	if has("grudge_match") and crew_lost():
		k *= 1.25
	return k


## The level you're in, if it's a duel (null: it isn't).
func duel_level() -> Node:
	var lv := player.get_parent()
	return lv if lv and String(lv.get("duel") if "duel" in lv else "") != "" else null


## One of the people you brought has gone down (Grudge Match).
func crew_lost() -> bool:
	var lv := duel_level()
	return lv != null and (lv.get("crew") as Array).any(func(c): return is_instance_valid(c) and c.dead)


## Last Man Standing: a duel, and nobody on your side but you.
func last_man() -> bool:
	if not has("last_man"):
		return false
	var lv := duel_level()
	return lv != null and not (lv.get("crew") as Array).any(func(c): return is_instance_valid(c) and not c.dead)


## Rock and Roll: that many in one burst, and everyone near gets down.
func rock_and_roll() -> void:
	if not has("rock_and_roll") or not is_inside_tree():
		return
	for n in get_tree().get_nodes_in_group("enemy"):
		var e := n as Enemy
		if e and not e.dead and e.global_position.distance_to(player.global_position) <= ROCK_REACH:
			e.pin()


## One for the Road: a spare magazine for the long gun you've come with (loose rounds for
## one without), of what's in it. Returns what you got (null: nothing to feed, or no room).
func spare_mag() -> InvItem:
	var eq := player.character.equipment
	var gun: InvItem = eq.weapons.get("primary")
	if not has("one_for_the_road") or gun == null:
		return null
	var mag := gun.wpn_mag
	var ammo: AmmoType = gun.wpn_chamber if gun.wpn_chamber else (mag.mag_ammo if mag else null)
	if ammo == null or mag == null:
		return null
	var it: InvItem
	if mag.def.mag_tube:
		it = InvItem.create(ammo.id, mini(maxi(mag.def.mag_capacity, 5), maxi(1, ItemDB.get_def(ammo.id).max_stack)))
	else:
		var id := String(WeaponDB.weapon(gun.def.weapon_id).get("enemy_spares", mag.def.id))
		it = InvItem.magazine(ammo, ItemDB.get_def(id).mag_capacity, id)
	return it if eq.store(it) else null


## Last Round: this bullet's the last out of the pistol.
func mark_hot(b: Object) -> void:
	if hot.size() > 48:
		hot.clear()
	hot[b.get_instance_id()] = true


## You've been hit: which way it came from (Head on a Swivel).
func took_hit(info: Dictionary) -> void:
	var d: Vector3 = info.get("direction", Vector3.ZERO)
	if has("hothead"):
		hot_head_t = HOT_TIME
	if d.length() > 0.01 and has("head_on_a_swivel"):
		hit_from = d
		hit_t = HIT_MARK


## Where the hit came from, as an angle round the crosshair: 0 ahead, a quarter turn
## (PI / 2) to your right, PI behind.
func hit_angle() -> float:
	var back := player.global_transform.basis.inverse() * -hit_from
	return atan2(back.x, -back.z)


## High Noon: someone's just spotted you with a pistol in your hand.
func high_noon() -> void:
	if not has("high_noon") or noon_wait > 0.0 or zone_t > 0.0 or player.active_weapon != "pistol" or player.vitals.dead:
		return
	noon_wait = NOON_WAIT
	zone_t = ZONE_TIME
	Engine.time_scale = ZONE_SCALE
	AudioServer.playback_speed_scale = 0.6


func on_kill(e: Node) -> void:
	if player.vitals.dead:
		return
	if has("on_a_roll"):
		roll_t = ROLL_TIME
	if has("keep_it_coming"):
		coming_t = COMING_TIME
	if has("unstoppable"):
		unstoppable_t = UNSTOPPABLE_TIME
	if has("adrenaline_rush"):
		player.vitals.rush_t = RUSH_TIME
	if has("confirmed_kill"):
		player._med_note("%s down" % ("Their leader's" if String(e.get("rank")) == "leader" else "One"))
	if has("cut_the_head_off") and String(e.get("rank")) == "leader" and is_inside_tree():
		for n in get_tree().get_nodes_in_group("enemy"):
			if n != e and n is Enemy and not (n as Enemy).dead:
				(n as Enemy).panic()
	if has("momentum"):
		player.stamina.value = player.stamina.max_value
		player.stamina.winded = false
		momentum.append(MOMENTUM_TIME)
		if momentum.size() > 3:
			momentum.remove_at(0)
	if has("the_zone") and String(e.get("killed_zone")) == "head" and zone_wait <= 0.0:
		zone_t = ZONE_TIME
		zone_wait = ZONE_WAIT
		Engine.time_scale = ZONE_SCALE
		AudioServer.playback_speed_scale = 0.6
	if shield == e:
		let_go()


func _end_zone() -> void:
	if zone_t != 0.0 or Engine.time_scale != 1.0:
		zone_t = 0.0
		Engine.time_scale = 1.0
		AudioServer.playback_speed_scale = 1.0


## Second Wind: the first time in a mission you run dry, you don't.
func second_wind() -> void:
	if player.stamina.winded and not second_wind_used and has("second_wind"):
		second_wind_used = true
		player.stamina.value = player.stamina.max_value
		player.stamina.winded = false
		player._med_note("Second wind!")


# ------------------------------------------------------------------ slide, tackle, dash

## Crouch at a sprint: down and sliding. True if you did.
func start_slide() -> bool:
	if not has("baseball_slide") or not player.sprinting or not player.is_on_floor():
		return false
	var v := Vector3(player.velocity.x, 0.0, player.velocity.z)
	if v.length() < player.walk_speed or not player.stamina.spend(SLIDE_COST):
		return false
	_slide_dir = v.normalized()
	slide_t = SLIDE_TIME
	player.sprinting = false
	player._set_crouch(true)
	return true


func _slide_step(delta: float) -> void:
	slide_t -= delta
	var k := clampf(slide_t / SLIDE_TIME, 0.0, 1.0)
	var v := _slide_dir * lerpf(player.crouch_speed, SLIDE_SPEED * player.skills.speed_mult(), k)
	player.velocity.x = v.x
	player.velocity.z = v.z
	if not player.is_on_floor():
		player.velocity.y -= player._gravity * delta
	player.move_and_slide()
	if player.is_on_wall() and Vector2(player.velocity.x, player.velocity.z).length() < 1.5:
		slide_t = 0.0


## Linebacker: you ran into somebody.
func tackle(vel: Vector3) -> void:
	var flat := Vector3(vel.x, 0.0, vel.z)
	if not has("linebacker") or flat.length() < player.walk_speed * 1.2:
		return
	for i in player.get_slide_collision_count():
		var e := player.get_slide_collision(i).get_collider() as Enemy
		if e == null or e.dead or e.knocked_t > 0.0:
			continue
		player.stamina.spend(TACKLE_COST)
		e.knock_down(flat.normalized())
		player.velocity = Vector3(vel.x * 0.5, player.velocity.y, vel.z * 0.5)
		player.blast_shake = maxf(player.blast_shake, 0.25)
		return


## Cover to Cover: L1 in cover, pushing (or looking) toward other cover within reach.
func try_dash() -> bool:
	if not has("cover_to_cover") or not player.cover.active or not player.stamina.can_exert():
		return false
	var c := player.cover
	var stick := player._move_input()
	var d := player.transform.basis * Vector3(stick.x, 0.0, stick.y) if stick.length() > 0.4 else -player.global_transform.basis.z
	d.y = 0.0
	d = d.normalized()
	if d.dot(-c.n) > 0.35:
		return false                     # that's through what you're behind
	var from := c.home + Vector3.UP * 0.5
	for a: float in [0.0, -0.12, 0.12, -0.26, 0.26]:
		var dir := d.rotated(Vector3.UP, a)
		var hit := c._cast(from, from + dir * DASH_RANGE)
		if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.35 or from.distance_to(hit.position) < 1.5:
			continue
		var n := Vector3(hit.normal.x, 0.0, hit.normal.z).normalized()
		var t := c._top(hit.position, n)
		if t < Cover.LOW_MIN:
			continue
		c.leave()
		dash = {point = hit.position, n = n, top = t, low = t <= Cover.LOW_MAX}
		_dash_t = from.distance_to(hit.position) / DASH_SPEED + 0.6
		player.stamina.spend(8.0)
		return true
	return false


func _dash_step(delta: float) -> void:
	_dash_t -= delta
	var goal: Vector3 = dash.point + dash.n * (Player.RADIUS + Cover.GAP)
	var to := goal - player.global_position
	to.y = 0.0
	if to.length() < 0.3 or _dash_t <= 0.0:
		var c := dash
		dash = {}
		player.velocity = Vector3(0.0, player.velocity.y, 0.0)
		if to.length() < 0.8:
			player.cover.enter(c)
		return
	var v := to.normalized() * DASH_SPEED
	player.velocity.x = v.x
	player.velocity.z = v.z
	if not player.is_on_floor():
		player.velocity.y -= player._gravity * delta
	player.move_and_slide()


## One physics step. True if one of these moved you (the usual walking is skipped).
func step(delta: float) -> bool:
	_drag_step()
	_shield_step(delta)
	if player.vitals.dead:
		dash = {}
		slide_t = 0.0
		return false
	if slide_t > 0.0:
		_slide_step(delta)
		return true
	if not dash.is_empty():
		_dash_step(delta)
		return true
	return false


# ------------------------------------------------------------------ blind fire

## Blind Fire: where the gun is when you stick it out of cover without looking (INF: you
## can't from here, or you're aiming, or don't have the perk).
func blind_from() -> Vector3:
	var c := player.cover
	if not has("blind_fire") or not c.active or player.aiming or c.peek > 0.01:
		return Vector3.INF
	if c.low:
		return Vector3(c.home.x, player.global_position.y + c.top + 0.16, c.home.z) - c.n * 0.45
	var best := Vector3.INF
	var near := Cover.PEEK_REACH
	for s in [-1, 1]:
		var e := c.edge(s)
		if e <= near:
			near = e
			best = c.home + c.tangent() * s * (e + 0.22) + Vector3.UP * 1.35 - c.n * 0.3
	return best


# ------------------------------------------------------------------ bodies

## A pressed on a body: wait to see if it's a tap or a hold. True if that's being handled.
func press_on(target: Node3D) -> bool:
	if not has("housekeeping") or not (target is Npc) or not (target as Npc).dead:
		return false
	_grab = target as Npc
	_grab_t = 0.0
	return true


func _drag_step() -> void:
	if drag == null:
		return
	if not is_instance_valid(drag) or player.vitals.dead or player.ladder:
		drag = null
		return
	var pb: PhysicalBone3D = drag.model._pbones.get("UpperChest")
	if pb == null:
		drag = null
		return
	var fwd := -player.global_transform.basis.z
	var to := player.global_position + fwd * 0.75 + Vector3.UP * 0.55 - pb.global_position
	if to.length() > 2.6:
		drag = null                      # caught on something
		player._med_note("Lost your grip")
		return
	pb.linear_velocity = (to * 9.0).limit_length(5.0)


## Let go of whatever you're holding. True if you were holding something.
func let_go() -> bool:
	if drag:
		drag = null
		return true
	if shield:
		var e := shield
		shield = null
		if is_instance_valid(e):
			e.held = false
			if not e.dead:
				e.collision_layer = 2
				e.collision_mask = 1 | 2 | 32
				e.global_position = player.global_position - player.global_transform.basis.z * 0.8
				e.knock_down(-player.global_transform.basis.z)
		return true
	return false


# ------------------------------------------------------------------ human shield

## Can you grab this one? Dazed or knocked down, alive, within arm's reach.
func can_grab(e: Enemy) -> bool:
	return has("human_shield") and shield == null and drag == null and e and not e.dead and not e.held \
		and (e.stunned > 0.0 or e.knocked_t > 0.0 or e.frozen_t > 0.0) and e.global_position.distance_to(player.global_position) < 1.8


func grab(e: Enemy) -> void:
	if not can_grab(e):
		return
	shield = e
	_shield_t = SHIELD_TIME
	e.held = true
	e.knocked_t = 0.0
	e.collision_layer = 0
	e.collision_mask = 0
	player.sprinting = false
	if player.active_weapon == "rifle":
		player._set_weapon("pistol" if "pistol" in player.available_weapons() else "none")
	player._med_note("Got him. A: shove him away")


func _shield_step(delta: float) -> void:
	if shield == null:
		return
	if not is_instance_valid(shield) or shield.dead:
		shield = null
		return
	_shield_t -= delta
	if player.vitals.dead or _shield_t <= 0.0:
		let_go()
		return
	# In front of you and a little to the left, his back to you.
	var b := player.global_transform.basis
	shield.global_position = player.global_position - b.z * 0.42 - b.x * 0.3
	shield.rotation.y = player.rotation.y
	shield._yaw_target = player.rotation.y
	shield.velocity = Vector3.ZERO
	shield.stunned = maxf(shield.stunned, 0.5)


# ------------------------------------------------------------------ what A can reach

## Something these perks let you use: a live grenade at your feet, somebody to grab.
func special_target() -> Node3D:
	if has("return_to_sender"):
		for g in player.get_tree().get_nodes_in_group("grenade"):
			if not g.get("gone") and (g as Node3D).global_position.distance_to(player.global_position) < 2.2:
				return g
	if has("human_shield"):
		var fwd := -player.global_transform.basis.z
		for n in player.get_tree().get_nodes_in_group("enemy"):
			var e := n as Enemy
			if e and can_grab(e) and (e.global_position - player.global_position).normalized().dot(fwd) > 0.3:
				return e
	return null


# ------------------------------------------------------------------ a coin

## Penny Toss: a tap of L2 with the knife out. (Holding it is still your guard.)
func _coin_tick(delta: float) -> void:
	_coin_wait = maxf(0.0, _coin_wait - delta)
	if player.active_weapon != "knife" or not has("penny_toss") or not player.can_act():
		_coin_t = -1.0
		return
	if Input.is_action_just_pressed("aim"):
		_coin_t = 0.0
	if _coin_t < 0.0:
		return
	if Input.is_action_pressed("aim"):
		_coin_t += delta
		if Input.is_action_pressed("fire"):
			_coin_t = -1.0               # a stab
	else:
		if _coin_t < 0.25 and _coin_wait <= 0.0:
			toss_coin()
		_coin_t = -1.0


func toss_coin() -> RigidBody3D:
	_coin_wait = 1.5
	var c := RigidBody3D.new()
	c.mass = 0.02
	c.collision_layer = 8
	c.collision_mask = 1 | 32
	c.continuous_cd = true
	c.contact_monitor = true
	c.max_contacts_reported = 1
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.012
	cs.shape = sh
	c.add_child(cs)
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.012
	cyl.bottom_radius = 0.012
	cyl.height = 0.002
	cyl.radial_segments = 10
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.42, 0.22)
	m.metallic = 0.8
	m.roughness = 0.35
	cyl.material = m
	mi.mesh = cyl
	c.add_child(mi)
	player.get_parent().add_child(c)
	var cam := player.fp_camera
	var fwd := -cam.global_transform.basis.z
	c.global_position = cam.global_position + fwd * 0.4
	c.linear_velocity = fwd * 9.0 + Vector3.UP * 2.0
	c.angular_velocity = Vector3(20, 5, 11)
	var rang := [false]
	c.body_entered.connect(func(_b):
		if rang[0]:
			return
		rang[0] = true
		var ap := AudioStreamPlayer3D.new()
		ap.stream = load("res://assets/audio/casing.wav")
		ap.unit_size = 5.0
		ap.pitch_scale = 1.3
		c.add_child(ap)
		ap.play()
		c.get_tree().call_group("enemy", "lure", c.global_position, 11.0))
	c.get_tree().create_timer(10.0).timeout.connect(func(): if is_instance_valid(c): c.queue_free())
	return c
