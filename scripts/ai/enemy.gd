class_name Enemy
extends Npc
## A hostile occupant: an Npc with eyes, ears, a weapon and a plan.
##
## Senses: a vision cone with line-of-sight checks (through glass, not walls or
## closed doors); awareness builds faster the closer and the more exposed you
## are. Gunshots are heard through walls (louder = closer); running footsteps
## carry a few metres. Bullets cracking close by make them take cover.
##
## States: IDLE / PATROL (relaxed, gun at ease) -> SUSPICIOUS (turns toward
## the noise or glimpse) -> INVESTIGATE (walks to it) -> COMBAT (engages) ->
## COVER (breaks line of sight after being hit, pinned or reloading) -> SEARCH
## (goes to where they last saw you, then checks nearby rooms) -> back to IDLE.
## "Holders" stay put and cover a doorway; "pushers" come and find you.
##
## Shooting: a reaction delay when they first see you, then aimed shots whose
## error grows with distance, your movement, their own movement, and their
## wounds (hurt arms, blood loss, pain). They carry real magazines and reload.
## Knife enemies close the distance and stab/slash with the same blade model as
## yours. Wounded enemies limp and go down like anyone else; down on the floor
## they still shoot if their arms work. Doors on their path get opened.

enum State { IDLE, PATROL, SUSPICIOUS, INVESTIGATE, COMBAT, COVER, SEARCH }

const EYE := 1.6
const VIEW_RANGE := 30.0
const VIEW_COS_RELAXED := 0.45     ## ~127 deg cone
const VIEW_COS_ALERT := -0.1       ## nearly all round once alert
const WALK := 1.3
const MOVE := 2.2
const RUN := 4.0
const SNEAK := 1.1                  ## Crouch-walking pace (m/s)
const CROUCH_DROP := 0.6            ## How much lower their eyes (and gun) sit when crouched

var weapon := "gun"                ## "gun" (anything but a blade: see gun_id) or "knife"
var gun_id := ""                   ## Which gun (a WeaponDB id) when they carry one.
var role := "holder"               ## "holder" holds a spot; "pusher" hunts
var faction := Faction.MERCS       ## Whose side they're on (Faction): their clothes, guns, armour and rank names.
var rank := "regular"              ## How good they are (EnemyRank): thug, regular, veteran or leader.
var skills := Skills.new()         ## Their stats, rolled for the rank: aim, speed, melee, stamina.
var stamina := Stamina.new()       ## Running wears them out too.
var post: Vector3                  ## Where they start / return to.
var post_facing := 0.0
var patrol: Array[Vector3] = []    ## Patrol points (empty = stand at post)
var state := State.IDLE
var awareness := 0.0               ## 0 unaware .. 1 engaged
var target: Node3D                 ## The player.
var last_known := Vector3.INF
var can_see_target := false

var weapon_item: InvItem           ## The gun/knife item in their holster/sheath (dropped when they die).
var ammo: AmmoType:                ## What's chambered (or in the mag) right now.
	get:
		if weapon_item and weapon_item.wpn_chamber:
			return weapon_item.wpn_chamber
		return weapon_item.wpn_mag.mag_ammo if weapon_item and weapon_item.wpn_mag else null
var mag: int:
	get: return weapon_item.wpn_mag.mag_count if weapon_item and weapon_item.wpn_mag else 0
var chambered: bool:
	get: return weapon_item != null and weapon_item.wpn_chamber != null
var _stats := {}
var reloading := 0.0
var blade := BladeDef.kabar()

var agent: NavigationAgent3D
var aim: Node3D                    ## Pitch pivot at eye height; the gun hangs off it.
var gun: Node3D
var _aim_pitch := 0.0
var _yaw_target := 0.0
var _yaw_v := 0.0                  ## How fast they're turning (rad/s).
var _react := 0.0                  ## Seconds before the first shot after spotting.
var _shot_t := 0.0
var _burst := 0
var _squeeze := 0                  ## Rounds fired in this trigger squeeze.
var _squeeze_len := 2              ## How many this squeeze will be.
var _prof := {}                    ## How they handle the gun (EnemyArms.profile).
var _flinch := 0.0
var stunned := 0.0                 ## Seconds still dazed by a blast: no shooting or swinging.

# Things perks (and what they lead to) do to them.
var held := false                  ## Someone's got them by the collar (PerkMoves).
var knocked_t := 0.0               ## Seconds left flat on their back.
var frozen_t := 0.0                ## Seconds left rooted to the spot (Dynamic Entry).
var fleeing_t := 0.0               ## Seconds left of running for it.
var _flee_to := Vector3.INF
var panicked := false              ## Spooked: they aim worse (Urban Legend).
var _lured := false                ## Off to see what that noise was (Penny Toss).
var _found := {}                   ## Bodies they've come across.
## A duel's opponent (MissionLevel.make_duel): one life each, and he knows it. He doesn't
## stand a post or run away: he hunts for you room by room, fights from cover and gets
## back behind it after a few shots, holds an angle on where he lost you before he pushes,
## and patches himself up when he gets the chance. `duel_tier` (0 easy, 1 hard, 2 brutal)
## is how patient and how careful he is about all of it.
var duelist := false
var duel_tier := 0
var patched := 0                   ## Times he's stopped to dress his wounds.
var _peek := 2.5                   ## Seconds he'll stand and trade shots before he moves back to cover.
var _hold := 2.0                   ## Seconds he waits on an angle once he's lost sight of you.
var _body_t := 0.0
# Team duels (2v2, 3v3: MissionLevel.make_teams). `foes` is everyone on the other side and
# `mates` everyone on his own (the player is one or the other); both are empty in every
# other fight, and then the player is the only target there is.
var side := 0                      ## 0 hostile, 1 hired by you.
var foes: Array = []
var mates: Array = []
var boss: Node3D                   ## Who he takes his orders from (the player), when he's yours.
var following := true              ## Yours: staying with you, or off hunting by himself (use him to change it).
var crew_id := ""                  ## Which of your crew he is (Crew).
var hunt_i := 0                    ## Which of his side he is: they don't all sweep the same way.
var duel_kills := 0
var _last_hit: Node3D              ## Who hit him last, in a team duel.
var _foe_t := 0.0

# Grenades. They run from any live one they see land near (or hear clunk close by), to a
# spot out of its line of sight, and they throw their own - sparingly: only at someone
# who's gone to ground (unseen 3+ s at 7-22 m), with no friend near the spot, a clear
# arc, nobody else's grenade still live, at least 25 s since their own last throw and
# 15 s since anyone's, and then only a 25% chance a second.
const FRAG_CHANCE := {thug = 0.05, regular = 0.15, veteran = 0.35, leader = 0.0}
const THROW_MIN := 7.0
const THROW_MAX := 22.0
const OWN_COOLDOWN := 25.0
const SQUAD_COOLDOWN := 15.0
const THROW_WINDUP := 0.9            ## stop, face, arm back... (released at 0.55)
static var _squad_last_throw := -1000.0 ## Seconds (engine clock) of the last enemy throw.
var throws := 0                      ## How many they've thrown (tests).
var _throw_cd := 0.0                 ## Seconds before they'd think of another.
var _throwing := -1.0                ## Seconds into a throw (-1: not throwing).
var _throw_vel := Vector3.ZERO
var _unseen := 0.0                   ## Seconds since they last saw the target.
var dodging: Node3D = null           ## The live grenade they're running from.
var _dodge_to := Vector3.INF
var _dodge_react := 0.0
var _think := randf() * 0.1     ## Spread everyone's thinking over different frames.
var _state_t := 0.0
var _patrol_i := 0
var _cover_point := Vector3.INF
var _ladder: Ladder = null          ## Climbing a ladder on the way somewhere.
var _ladder_dir := 1.0
var _climb := {}
var _search_points: Array[Vector3] = []
var _melee_t := 0.0
var _melee_windup := -1.0
const CALM_MS := 400
var _suppressed := 0.0
var _pinned := false               ## ... and it was you, with Curtain of Lead: he aims worse still.
var _rattled := false              ## Rattled: you've hit him once.
var _calm := 1.0                   ## How aware he was just before your last shot went off: the bang gets to him before the bullet does.
var _calm_ms := -9999
var patch_more := 0                ## First Aid Class: how many more times he dresses his own wounds.
var _audio: AudioStreamPlayer3D
var _flash: OmniLight3D
var _rng := RandomNumberGenerator.new()
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _hostile_rids: Array[RID] = []


func _ready() -> void:
	super._ready()
	add_to_group("enemy")
	title = "Hostile"
	_rng.randomize()
	agent = NavigationAgent3D.new()
	agent.path_desired_distance = 0.5
	agent.target_desired_distance = 0.6
	agent.radius = RADIUS
	agent.height = HEIGHT
	agent.max_speed = RUN
	# A path search gives up after 4096 navmesh polygons by default and hands back a
	# part-way path; the biggest buildings (a four-storey hospital with wings) have
	# 10,000+, so across one of them nobody would find the way.
	if "path_search_max_polygons" in agent:
		agent.set("path_search_max_polygons", 16384)
	agent.link_reached.connect(_on_link)
	add_child(agent)
	aim = Node3D.new()
	aim.position.y = EYE
	add_child(aim)
	_audio = AudioStreamPlayer3D.new()
	_audio.unit_size = 12.0
	_audio.max_distance = 90.0
	add_child(_audio)
	Ballistics.gunshot.connect(_on_gunshot)
	Ballistics.impact.connect(_on_impact)
	post = global_position
	post_facing = rotation.y
	_yaw_target = rotation.y


## Arm and dress them. Call after adding to the tree. In a themed faction everyone has a
## gun: "knife" gets them one of its guns instead.
func setup(rng: RandomNumberGenerator, with: String, as_role: String, as_rank := "regular", as_faction := Faction.MERCS) -> void:
	faction = as_faction if Faction.FACTIONS.has(as_faction) else Faction.MERCS
	var knife_man := with == "knife"
	if knife_man and Faction.themed(faction):
		with = "gun"
	weapon = "knife" if with == "knife" else "gun"
	role = as_role
	outfit_style = faction if Faction.themed(faction) else "hostile"
	randomize_person(rng)
	Faction.groom(model, faction, rng)
	_hostile_rids = hitbox_rids()
	# Their stats and armour come from generators of their own, seeded from the level's
	# without drawing from it, so generated layouts don't change.
	var srng := RandomNumberGenerator.new()
	srng.seed = hash(str(rng.state) + "skills")
	_take_rank(as_rank, srng)
	# Some wear a plate carrier: about a third of regulars, most veterans, every leader.
	var arng := RandomNumberGenerator.new()
	arng.seed = hash(str(rng.state) + "armour")
	if arng.randf() < float(EnemyRank.info(rank).armor) * (1.0 if rank == "leader" else float(Faction.info(faction).armour)):
		Faction.armour(model.equipment, faction, arng, EnemyRank.plate(rank, arng))
	# A few wear a night vision helmet (own dice, so nothing else they draw changes).
	var nrng := RandomNumberGenerator.new()
	nrng.seed = hash(str(rng.state) + "nvg")
	var nvg := roll_nvg(rank, faction, nrng)
	if nvg != "":
		model.equipment.equip(GearInstance.create(nvg, nrng.randi() % GearDB.get_item(nvg).colors.size()))
	if with != "knife":
		if knife_man:
			# (He'd have drawn nothing from the level's generator: leave it where it was.)
			var krng := RandomNumberGenerator.new()
			krng.seed = hash(str(rng.state) + "gun after all")
			_arm_gun(krng, with)
		else:
			_arm_gun(rng, with)
	else:
		weapon_item = InvItem.create("kabar")
		model.equipment.arm(weapon_item)
		gun = (load(blade.scene_path) as PackedScene).instantiate()
		var holder := Node3D.new()
		# Held up in front in a fighting stance, blade forward and up, so you can see it
		# coming (low at the hip the black blade hid against the leg): CharacterModel.knife.
		model.add_child(holder)
		model.knife = holder
		gun.position = -Knife.GRIP
		holder.add_child(gun)
		# A worn, bright blade: the black Ka-Bar finish vanished against their clothes.
		var steel := StandardMaterial3D.new()
		steel.albedo_color = Color(0.74, 0.75, 0.77)
		steel.metallic = 0.25      # (fully metallic reads black indoors: nothing to reflect)
		steel.roughness = 0.3
		for mi: MeshInstance3D in gun.find_children("Blade*", "MeshInstance3D", true, false):
			mi.material_override = steel
		model.grip_right = holder
		model.pose_mode = CharacterModel.PoseMode.KNIFE
		var path := "res://assets/audio/knife_swish.wav"
		if ResourceLoader.exists(path):
			_audio.stream = load(path)
	# Some carry a frag: a few thugs, more regulars, a third of veterans (leaders: promote).
	var grng := RandomNumberGenerator.new()
	grng.seed = hash(str(rng.state) + "frag")
	if grng.randf() < float(FRAG_CHANCE.get(rank, 0.0)) * float(Faction.info(faction).frags):
		model.equipment.store(InvItem.create(Faction.throwable(faction)))
	if patrol.size() > 0:
		state = State.PATROL


## Night vision helmets on hostiles: none on thugs or in costume (cowboys, pirates...),
## more on better men, better goggles too. NVG_MULT scales it (night missions).
const NVG_CHANCE := {thug = 0.0, regular = 0.05, veteran = 0.14, leader = 0.3}
const NVG_GENS := {thug = [60, 35, 5], regular = [60, 35, 5], veteran = [35, 45, 20], leader = [15, 40, 45]}
static var nvg_mult := 1.0


static func roll_nvg(r: String, f: String, nrng: RandomNumberGenerator) -> String:
	if Faction.themed(f) or nrng.randf() >= float(NVG_CHANCE.get(r, 0.0)) * nvg_mult:
		return ""
	var w: Array = NVG_GENS.get(r, NVG_GENS.regular)
	var roll := nrng.randi() % (int(w[0]) + int(w[1]) + int(w[2]))
	return "nvg_helmet_1" if roll < int(w[0]) else ("nvg_helmet_2" if roll < int(w[0]) + int(w[1]) else "nvg_helmet_3")


func _take_rank(r: String, srng: RandomNumberGenerator) -> void:
	rank = r if EnemyRank.RANKS.has(r) else "regular"
	skills = EnemyRank.roll_skills(rank, srng)
	title = Faction.title(faction, rank)      # what a search of the body tells you
	stamina.max_value = skills.stamina_max()
	stamina.value = stamina.max_value


## Make them a leader (or any rank) after they've spawned: new stats, and leaders get a
## plate carrier with good plates (any old plates go in their pockets).
func promote(r: String, rng: RandomNumberGenerator) -> void:
	_take_rank(r, rng)
	var info := EnemyRank.info(rank)
	if rank == "leader" and Faction.themed(faction):
		Faction.dress(model.equipment, faction, rng, true, outfit_team)       # dressed for the part
	if rng.randf() < float(info.armor):
		var plate := EnemyRank.plate(rank, rng)
		Faction.armour(model.equipment, faction, rng, plate, plate if rng.randf() < 0.8 else "random", rank == "leader")
	if rank == "leader":
		# Leaders sometimes carry a C4 charge or two (lootable; they don't use them).
		var crng := RandomNumberGenerator.new()
		crng.seed = hash(str(rng.state) + "c4")
		if crng.randf() < 0.5:
			for i in crng.randi_range(1, 2):
				if not model.equipment.store(InvItem.create("c4_charge")):
					break
		if crng.randf() < 0.5 * float(Faction.info(faction).frags):
			for i in crng.randi_range(1, 2):
				if not model.equipment.store(InvItem.create(Faction.throwable(faction))):
					break


## Give them a gun. `with`: "pistol" (a sidearm), "gun" (anything: EnemyArms.roll) or a
## WeaponDB id for that exact gun. (The level's own rng takes the same four draws whatever
## they carry, so the rest of a generated layout doesn't change; the gun comes from a
## generator of its own, seeded from the level's.)
func _arm_gun(rng: RandomNumberGenerator, with: String) -> void:
	rng.randi()
	rng.randf()
	rng.randf()
	rng.randi_range(1, 2)
	var grng := RandomNumberGenerator.new()
	grng.seed = hash(rng.state)
	gun_id = with if not WeaponDB.weapon(with).is_empty() else Faction.roll_gun(faction, grng, rank == "leader", "pistol" if with == "pistol" else "")
	var load_out := EnemyArms.build(gun_id, grng, faction)
	weapon_item = load_out.item
	if rank == "leader" and String(Faction.info(faction).get("finish", "")) != "":
		weapon_item.set_meta("finish", String(Faction.info(faction).finish))     # gold-plated
	_prof = EnemyArms.profile(weapon_item)
	_stats = WeaponDB.stats(weapon_item)
	model.equipment.arm(weapon_item)
	for spare: InvItem in load_out.spares:     # in their pockets (lootable)
		if Faction.themed(faction):
			Faction.stow(model.equipment, faction, spare)
		elif not model.equipment.store(spare):
			# No pocket takes a magazine (thin clothes, no pack): a battle belt's
			# magazine pouches do, so they can still reload.
			var belt: GearInstance = model.equipment.worn.get("belt")
			if belt == null or belt.item.id != "battle_belt":
				model.equipment.equip(GearInstance.create("battle_belt"))
				model.equipment.store(spare)
	var rig := WeaponDB.rig(gun_id)
	gun = (load(weapon_item.def.scene_path) as PackedScene).instantiate()
	model.add_child(gun)
	var parts := WeaponDB.assemble(weapon_item, gun)
	model.take_gun(GunHold.make(gun, WeaponDB.weapon(gun_id), rig.tp))
	model.pose_mode = CharacterModel.PoseMode.PISTOL if _prof.pose == "pistol" else CharacterModel.PoseMode.RIFLE
	var snd := String(_stats.get("sound", ""))
	var path := "res://assets/audio/%s.wav" % (snd if snd != "" else "shot_45")
	if ResourceLoader.exists(path):
		_audio.stream = load(path)
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.8, 0.45)
	_flash.light_energy = 0.0
	_flash.omni_range = 4.0 + 2.0 * float(rig.get("flash", 0.2))
	gun.add_child(_flash)
	var muzzle := parts.get("muzzle") as Node3D
	_flash.position = gun.to_local(muzzle.global_position) if muzzle else Vector3(0, 0.0, -0.25)
	_squeeze_len = _rng.randi_range(_prof.squeeze.x, _prof.squeeze.y)


# ------------------------------------------------------------------ per frame

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if dead:
		return
	knocked_t = maxf(0.0, knocked_t - delta)
	frozen_t = maxf(0.0, frozen_t - delta)
	fleeing_t = maxf(0.0, fleeing_t - delta)
	if held:
		return                           # where they go isn't up to them
	if side == 1 or not foes.is_empty():
		_foe_t -= delta
		if _foe_t <= 0.0:
			_foe_t = 0.25
			_pick_foe()
	elif target == null or not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player") as Node3D
	_state_t += delta
	_flinch = maxf(0.0, _flinch - delta)
	stunned = maxf(0.0, stunned - delta)
	_suppressed = maxf(0.0, _suppressed - delta)
	_melee_t = maxf(0.0, _melee_t - delta)
	_throw_cd = maxf(0.0, _throw_cd - delta)
	_dodge_react = maxf(0.0, _dodge_react - delta)
	_unseen = 0.0 if can_see_target else _unseen + delta
	_think -= delta
	if _think <= 0.0:
		_think = 0.1
		# Body state changes only when they're hurt: refresh it with the thinking, not every frame.
		_mobility = damage.mobility()
		_cant_move = downed() or incapacitated()
		_perceive(0.1)
		_watch_grenades()
		_decide()
	_act(delta)
	_move(delta)
	_turn(delta)


func _process(delta: float) -> void:
	super._process(delta)
	if dead:
		return
	if _flash and _flash.light_energy > 0.0:
		_flash.light_energy = maxf(0.0, _flash.light_energy - delta * 40.0)
	# Knocked flat, then back up (unless they're hurt too badly to).
	if knocked_t > 0.0:
		model.sit = move_toward(model.sit, 1.0, delta * 6.0)
	elif model.sit > 0.0 and _sit_target <= 0.0:
		model.sit = move_toward(model.sit, 0.0, delta * 1.4)
	# In the shoulder when there's someone to shoot at, ready when they're looking for them,
	# at ease the rest of the time.
	var alert := state in [State.COMBAT, State.COVER, State.SEARCH, State.INVESTIGATE]
	aim.rotation.x = lerp_angle(aim.rotation.x, _aim_pitch if alert else 0.0, minf(1.0, delta * 8.0))
	model.aim_pitch = aim.rotation.x
	model.readiness = _readiness(alert)
	model.move_speed = Vector2(velocity.x, velocity.z).length()
	model.move_velocity = Vector3(velocity.x, 0.0, velocity.z)
	# Duck behind cover once there; sneak crouched while hunting for someone they've lost.
	model.crouch = move_toward(model.crouch, 1.0 if _wants_crouch() and not _ladder else 0.0, delta * 4.0)
	model.climb = move_toward(model.climb, 1.0 if _ladder else 0.0, delta * 5.0)
	if _ladder:
		model.move_velocity = Vector3.ZERO
		model.move_speed = 0.0
	aim.position.y = EYE - model.crouch * CROUCH_DROP


## How up their gun is (CharacterModel.readiness).
func _readiness(alert: bool) -> float:
	if _ladder or downed() and not alert:
		return 0.0
	if state in [State.COMBAT, State.COVER] and fleeing_t <= 0.0 and not _dodge_active():
		return 1.0 if can_see_target or (state == State.COMBAT and _unseen < 2.5) else 0.6
	return 0.5 if alert or state == State.SUSPICIOUS else 0.0


## Are they unable to fight back (both arms out, or blacked out)?
func incapacitated() -> bool:
	return damage.hurt("arm_l") >= 0.95 and damage.hurt("arm_r") >= 0.95 or damage.shock() > 0.92


func downed() -> bool:
	return model.sit > 0.4 or model.kneel > 0.6


# ------------------------------------------------------------------ senses

func _eye_pos() -> Vector3:
	return global_position + Vector3(0, EYE - model.crouch * CROUCH_DROP - model.sit * 1.0 - model.kneel * 0.45, 0)


## Line of sight from `from` to `to` through glass (but not walls or closed doors).
var _lit_t := 0.0
var _target_lit := 1.0


func _clear(from: Vector3, to: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = [get_rid()]
	ex.append_array(_hostile_rids)
	for _i in 4:
		var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 32, ex)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return true
		if BallisticMaterials.of(hit.collider) in ["glass", "light_fixture"]:
			ex.append((hit.collider as CollisionObject3D).get_rid())
			continue
		return false
	return false


func _target_points() -> Array[Vector3]:
	var p := target.global_position
	if target.has_method("target_heights"):
		var out: Array[Vector3] = []
		for h: float in target.target_heights():
			out.append(p + Vector3(0, h, 0))
		return out
	var crouch := 0.6 if ("crouching" in target and target.crouching) else 1.0
	return [p + Vector3(0, 1.55 * crouch, 0), p + Vector3(0, 1.15 * crouch, 0), p + Vector3(0, 0.6, 0)]


## Where to aim at him (_target_points): head, chest, hips, wherever they are right now.
func target_heights() -> Array:
	var h := _eye_pos().y - global_position.y
	return [h, maxf(h - 0.4, 0.2), maxf(h * 0.45, 0.15)]


## Out of the fight for good.
static func out_of_it(n: Node3D) -> bool:
	if n == null or not is_instance_valid(n):
		return true
	if n is Enemy:
		return (n as Enemy).dead or (n as Enemy).incapacitated()
	return "vitals" in n and n.vitals and (n.vitals.dead or n.vitals.down_t > 0.0)


## Whoever of the other side is nearest and in view (the one he's on counts as 3 m
## nearer, so he doesn't swap at every step). Nobody in view: stay on the one he had, or
## the nearest still standing.
func _pick_foe() -> void:
	var eye := _eye_pos()
	var fwd := -global_transform.basis.z
	var cone := VIEW_COS_ALERT if awareness > 0.5 else VIEW_COS_RELAXED
	var seen: Node3D = null
	var seen_d := INF
	var near: Node3D = null
	var near_d := INF
	for f: Variant in foes:
		if not is_instance_valid(f) or out_of_it(f as Node3D):
			continue
		var n := f as Node3D
		var to := n.global_position + Vector3(0, 1.2, 0) - eye
		var d := to.length() - (3.0 if n == target else 0.0)
		if d < near_d:
			near_d = d
			near = n
		if d < seen_d and d < VIEW_RANGE and fwd.dot(to.normalized()) > cone and _clear(eye, n.global_position + Vector3(0, 1.2, 0)):
			seen_d = d
			seen = n
	var was := target
	if seen != null:
		target = seen
	elif target == null or not is_instance_valid(target) or out_of_it(target):
		target = near
	if target != was:
		can_see_target = false
		_burst = 0
		if was != null:
			_react = maxf(_react, _rng.randf_range(0.2, 0.45))      # a moment to swing onto the next man


## One of his own between the muzzle and where he's aiming: hold it.
func _mate_in_line(aim_at: Vector3) -> bool:
	var from := aim.global_position
	var line := aim_at - from
	for m: Variant in mates:
		if not is_instance_valid(m) or m == self or out_of_it(m as Node3D):
			continue
		var at := (m as Node3D).global_position + Vector3(0, 1.1, 0)
		var t := clampf((at - from).dot(line) / maxf(line.length_squared(), 0.01), 0.0, 1.0)
		if t > 0.0 and t < 1.0:
			var gap := from + line * t - at
			if Vector2(gap.x, gap.z).length() < 0.5 and absf(gap.y) < 1.1:
				return true
	return false


static func _whose(list: Array, shooter: Variant) -> Node3D:
	if shooter is RID:
		for n: Variant in list:
			if is_instance_valid(n) and (n as CollisionObject3D).get_rid() == shooter:
				return n as Node3D
	return null


func _target_dead() -> bool:
	if target is Enemy:
		return out_of_it(target)
	return target == null or ("vitals" in target and target.vitals and (target.vitals.dead or target.vitals.down_t > 0.0))


func _perceive(dt: float) -> void:
	can_see_target = false
	if _target_dead():
		awareness = move_toward(awareness, 0.0, dt * 0.2)
		return
	var eye := _eye_pos()
	var to_t: Vector3 = target.global_position + Vector3(0, 1.2, 0) - eye
	var dist := to_t.length()
	var fwd := -global_transform.basis.z
	var cone := VIEW_COS_ALERT if awareness > 0.5 else VIEW_COS_RELAXED
	# In the dark they see less far and take longer to make you out.
	_lit_t -= dt
	if _lit_t <= 0.0:
		_lit_t = 0.25
		_target_lit = LightFixture.level_at(self, target.global_position + Vector3(0, 1.0, 0))
		if "firearm" in target and target.firearm and "light_on" in target.firearm and target.firearm.light_on:
			_target_lit += 0.8           # your weapon light gives you away
		# Night vision: goggles down when it's dark where they're looking, up in the light.
		var nv := NightVision.helmet_of(model.equipment)
		if nv and nv.nvg_on != (_target_lit < 0.35 if not nv.nvg_on else _target_lit < 0.8):
			nv.nvg_on = not nv.nvg_on
			model.refresh_slot("head")
	var seen := clampf(_target_lit, 0.0, 1.0)
	var ngen := NightVision.active_gen(model.equipment)
	if ngen > 0:
		seen = maxf(seen, float(NightVision.GENS[ngen].ai_sight))
	var hide: float = target.hidden_mult(_target_lit) if target.has_method("hidden_mult") and ngen == 0 else 1.0     # dark clothes in the dark (not through night vision)
	var reach := VIEW_RANGE * lerpf(0.25, 1.0, seen) * hide
	if dist < maxf(reach, 2.5) and (fwd.dot(to_t.normalized()) > cone or dist < 1.2):
		for pt in _target_points():
			if _clear(eye, pt):
				can_see_target = true
				break
	if can_see_target:
		var rate := clampf(7.0 / maxf(dist, 0.5), 0.35, 4.0) * lerpf(0.4, 1.0, seen) * hide * float(EnemyRank.info(rank).notice) * (1.6 if duelist else 1.0)      # (a duelist is looking for exactly one thing)
		if "crouching" in target and target.crouching:
			rate *= 0.35 if "perks" in target and target.perks.has("low_profile") else 0.6
		if awareness > 0.3:
			rate *= 2.0
		var was := awareness
		awareness = minf(1.0, awareness + rate * dt)
		last_known = target.global_position
		if awareness >= 1.0 and was < 1.0:
			if target.has_method("spotted_by"):
				target.spotted_by(self)
			if rank == "thug" and "perks" in target and target.perks.reputation() and _rng.randf() < 0.4:
				run_away()                  # they've heard about you
			_react = _rng.randf_range(0.25, 0.6) * (1.6 - damage.steadiness() * 0.6) * float(EnemyRank.info(rank).react)
			if "perks" in target and target.perks.has("stare_down") and target.active_weapon == "pistol" and target.aiming:
				_react *= 1.5               # looking down a pistol's barrel
	else:
		# Footsteps.
		var speed := Vector2(target.velocity.x, target.velocity.z).length() if "velocity" in target else 0.0
		var hear := 0.0
		if speed > 4.0:
			hear = 8.0
		elif speed > 1.0:
			hear = 3.5 if not ("crouching" in target and target.crouching) else 1.2
		if "perks" in target and target.perks.has("soft_soles"):
			hear *= 0.5
		if dist < hear:
			_notice(target.global_position, 0.45)
		awareness = move_toward(awareness, 0.0, dt * (0.05 if state == State.SEARCH else 0.12) * (2.0 if _forgetful() else 1.0))
		_look_for_bodies(dt)


## Smoke Break: they give up on you twice as fast.
func _forgetful() -> bool:
	return target != null and "perks" in target and target.perks.has("smoke_break")


## A dead friend in view: they go and look, and then they hunt for whoever did it. If it's
## the work of someone nobody's seen (Urban Legend), everyone near loses their nerve.
func _look_for_bodies(dt: float) -> void:
	_body_t -= dt
	if _body_t > 0.0 or state in [State.COMBAT, State.COVER]:
		return
	_body_t = 0.5
	var eye := _eye_pos()
	var fwd := -global_transform.basis.z
	for n in get_tree().get_nodes_in_group("npc"):
		var b := n as Npc
		if b == null or not b.dead or _found.has(b):
			continue
		var at := b.model.centre_world() + Vector3(0, 0.15, 0)
		var to := at - eye
		if to.length() > 12.0 or fwd.dot(to.normalized()) < VIEW_COS_RELAXED or not _clear(eye, at):
			continue
		_found[b] = true
		last_known = b.global_position
		awareness = maxf(awareness, 0.6)
		_lured = false
		_set_state(State.INVESTIGATE)
		if target != null and "perks" in target and target.perks.has("urban_legend") and not target.spotted:
			for m in get_tree().get_nodes_in_group("enemy"):
				if m is Enemy and not m.dead and m.global_position.distance_to(global_position) < 15.0:
					m.panic()
		return


## Lost their nerve: they shoot worse from now on, and one in three makes a run for it.
func panic() -> void:
	if panicked or rank == "leader" or duelist:
		return
	panicked = true
	if _rng.randf() < 0.35:
		run_away()


## Drop everything and get as far from the player as the place allows.
func run_away() -> void:
	if dead or weapon == "" or fleeing_t > 0.0 or duelist:      # (a duel is to the end: there's nowhere to run to)
		return
	fleeing_t = 14.0
	_flee_to = Vector3.INF
	var from: Vector3 = target.global_position if target else global_position
	var level := get_parent()
	if level and "rooms" in level:
		var best := 0.0
		for r: Vector3 in level.rooms.values():
			var d := r.distance_to(from) - r.distance_to(global_position) * 0.4
			if d > best:
				best = d
				_flee_to = r
	if _flee_to == Vector3.INF:
		_flee_to = _flee_point(from)


## Something clinked over there (Penny Toss): go and see.
func lure(where: Vector3, reach: float) -> void:
	if dead or held or can_see_target or state in [State.COMBAT, State.COVER] or global_position.distance_to(where) > reach:
		return
	last_known = where
	awareness = maxf(awareness, 0.5)
	_lured = true
	_face(where)
	if state == State.INVESTIGATE:
		_go(where)
	else:
		_set_state(State.INVESTIGATE)


## Flat on their back for a couple of seconds, no use to anyone.
func knock_down(dir: Vector3) -> void:
	if dead:
		return
	knocked_t = 2.5
	stunned = maxf(stunned, 3.2)
	awareness = 1.0
	_flinch = 0.6
	_stagger += global_transform.basis.inverse() * dir * 1.6
	model.react("thorax", dir, 1.2)


## Rooted to the spot (Dynamic Entry).
func freeze_up(seconds: float) -> void:
	frozen_t = maxf(frozen_t, seconds)
	stunned = maxf(stunned, seconds)


func prompt() -> String:
	if side == 1 and not dead:
		return "A: tell %s to %s" % [title, "go and hunt" if following else "stay with you"]
	return "A: grab him" if not dead else super.prompt()


func use(p: Player) -> void:
	if dead:
		super.use(p)
	elif side == 1:
		following = not following
		if state == State.SEARCH:
			_plan_hunt()
	else:
		p.moves.grab(self)


## A new gun in their hands (the one the mission board said the leader carries).
func rearm(id: String, rng: RandomNumberGenerator) -> void:
	if WeaponDB.weapon(id).is_empty():
		return
	if gun and is_instance_valid(gun):
		gun.queue_free()
	if weapon_item:
		model.equipment.disarm(weapon_item.def.weapon_slot)
	weapon = "gun"
	_arm_gun(rng, id)


func _notice(where: Vector3, amount: float) -> void:
	awareness = maxf(awareness, minf(0.95, awareness + amount))
	last_known = where
	if state in [State.IDLE, State.PATROL]:
		_set_state(State.SUSPICIOUS)
	_face(where)


## A small noise (a door): only close by, and only enough to turn round and wonder.
func hear_noise(where: Vector3, reach: float) -> void:
	if dead or can_see_target or state == State.COMBAT or global_position.distance_to(where) > reach:
		return
	_notice(where, 0.3)


func _on_gunshot(origin: Vector3, shooter: RID, loudness := 1.0) -> void:
	if dead or shooter == get_rid() or _whose(mates, shooter) != null:
		return
	# A suppressed shot carries a fraction as far (and through fewer walls).
	var d := origin.distance_to(global_position) / maxf(loudness, 0.05)
	if d > 45.0:
		return
	var player_shot := target != null and is_instance_valid(target) and shooter == (target as CollisionObject3D).get_rid()
	var where := origin if player_shot else origin
	if player_shot and Time.get_ticks_msec() - _calm_ms > CALM_MS:
		_calm = awareness
		_calm_ms = Time.get_ticks_msec()
	# Close shots: they know roughly where; far/through walls: just which way.
	_notice(where, 0.9 if d < 12.0 else 0.6)
	if player_shot and d < 12.0:
		awareness = 1.0 if can_see_target else maxf(awareness, 0.95)


func _on_impact(info: Dictionary) -> void:
	if dead or info.collider is Hitbox and (info.collider as Hitbox).receiver == self or _whose(mates, info.get("shooter")) != null:
		return
	# A round cracking past or smacking the wall next to them: get down.
	if (info.position as Vector3).distance_to(global_position + Vector3(0, 1.0, 0)) < 1.6:
		_suppressed = 5.0 if _by_target(info) and target.perks.has("pin_down") else 2.5
		_pinned = _by_target(info) and target.perks.has("curtain_of_lead")
		if state == State.COMBAT and weapon != "knife" and _rng.randf() < 0.5:
			_set_state(State.COVER)


## He hadn't noticed you when you pulled the trigger (or put the knife in).
func unaware() -> bool:
	return awareness < 0.5 or (_calm < 0.5 and Time.get_ticks_msec() - _calm_ms <= CALM_MS)


## Rock and Roll: somebody's hosing the place down. Head down, and into cover.
func pin() -> void:
	_suppressed = maxf(_suppressed, 3.0)
	if state == State.COMBAT and weapon != "knife":
		_set_state(State.COVER)


## One of the player's own rounds (not a blade, not somebody else's)?
func _by_target(info: Dictionary) -> bool:
	return target != null and is_instance_valid(target) and "perks" in target and info.get("shooter") is RID \
		and info.get("shooter") == (target as CollisionObject3D).get_rid()


func take_hit(info: Dictionary) -> void:
	if not foes.is_empty():
		var who := _whose(foes, info.get("shooter"))
		if who:
			target = who                       # that's the one to worry about
			_last_hit = who
			if who is Enemy and has_meta("bonus_by"):
				remove_meta("bonus_by")        # (MissionBonus: the last hit wasn't yours)
	var yours := _by_target(info)
	if (yours or info.get("weapon", "") == "blade") and not has_meta("cold"):
		set_meta("cold", unaware())      # (MissionBonus: he hadn't noticed you when you first hit him)
	if yours and not dead and info.has("damage"):
		info.damage = float(info.damage) * float(target.moves.hit_mult(info, self))      # Ambush, Point Blank, Last Round
	super.take_hit(info)
	if dead:
		return
	_mobility = damage.mobility()
	_cant_move = downed() or incapacitated()
	_flinch = (0.35 + info.damage / 60.0) * (2.0 if yours and target.perks.has("stopping_power") else 1.0)
	if yours and String(info.get("zone", "")).begins_with("leg") and info.get("result", "") != "plate" and target.perks.has("kneecapper"):
		var away: Vector3 = info.get("direction", Vector3.FORWARD)
		knock_down(Vector3(away.x, 0.0, away.z).normalized())
	if yours:
		_perk_hits(info)
	var from: Vector3 = global_position - (info.get("direction", Vector3.FORWARD) as Vector3) * 5.0
	last_known = target.global_position if target and is_instance_valid(target) else from
	awareness = 1.0
	_face(last_known)
	if weapon != "knife" and not downed() and (duelist or _rng.randf() < 0.65):
		_set_state(State.COVER)
	elif state != State.COMBAT:
		_set_state(State.COMBAT)


## What the player's hits do besides the damage: Plate Ringer, Rattled, Knock 'Em Back.
func _perk_hits(info: Dictionary) -> void:
	var pk: Perks = target.perks
	if pk.has("plate_ringer") and info.get("result", "") == "plate":
		stunned = maxf(stunned, 1.0)
	if duelist and not _rattled and pk.has("rattled"):
		_rattled = true
		stunned = maxf(stunned, 1.5)
	var a := info.get("ammo") as AmmoType
	if pk.has("knock_em_back") and a and a.pellets > 1 and float(info.get("distance", 99.0)) < 15.0 * 0.3048 \
			and String(info.get("zone", "")) in ["thorax", "stomach"] and knocked_t <= 0.0:
		var away: Vector3 = info.get("direction", Vector3.FORWARD)
		knock_down(Vector3(away.x, 0.0, away.z).normalized())


## Caught in a blast: hurt as anyone (Npc), then stunned - deafened and dazed for a few
## seconds by how close it was (no shooting back), and they know where it came from.
func take_blast(kpa: float, dir: Vector3) -> void:
	set_meta("bonus_by", {kind = "explosive", id = "explosive", optic = false, quiet = false})     # (MissionBonus: a blast got them)
	super.take_blast(kpa, dir)
	if dead:
		return
	_mobility = damage.mobility()
	_cant_move = downed() or incapacitated()
	stunned = maxf(stunned, clampf(kpa / 25.0, 0.5, 6.0))
	_flinch = 0.6
	last_known = global_position - dir * 3.0
	awareness = 1.0
	if state != State.COMBAT and state != State.COVER:
		_set_state(State.COMBAT)


# ------------------------------------------------------------------ decisions

func _set_state(s: State) -> void:
	if s == state:
		return
	state = s
	_state_t = 0.0
	match s:
		State.COVER:
			_cover_point = _find_cover()
			if _cover_point != Vector3.INF:
				_go(_cover_point)
		State.SEARCH:
			if duelist:
				_plan_hunt()
				return
			_search_points.clear()
			if last_known != Vector3.INF:
				_search_points.append(last_known)
			var level := get_parent()
			if level and "rooms" in level:
				var rs: Array = level.rooms.values()
				rs.sort_custom(func(a, b): return (a as Vector3).distance_to(last_known) < (b as Vector3).distance_to(last_known))
				for i in mini(3, rs.size()):
					_search_points.append(rs[i])
		State.INVESTIGATE:
			_go(last_known)


## A duelist's sweep: where he last had you if he's had you at all, then the rooms, nearest
## to nearest. Where he starts depends on how good he is: the easy one works outward from
## where he stands, the hard one from the middle, the brutal one from where you came in.
func _plan_hunt() -> void:
	_search_points.clear()
	if side == 1 and following:
		return                                 # he goes where you go
	var from := last_known
	if from != Vector3.INF:
		_search_points.append(from)
	var level := get_parent()
	if level == null or not "rooms" in level:
		return
	if from == Vector3.INF:
		var door: Vector3 = level.player_start if "player_start" in level else global_position
		from = [global_position, (global_position + door) / 2.0, door][(clampi(duel_tier, 0, 2) + hunt_i) % 3]
	# One room after another, always the nearest he hasn't been to (stairs count for a
	# lot, so he finishes a floor before he leaves it).
	var left: Array = level.rooms.values()
	var at := from
	while not left.is_empty():
		var best := 0
		var best_d := INF
		for i in left.size():
			var r: Vector3 = left[i]
			var d := Vector2(r.x - at.x, r.z - at.z).length() + absf(r.y - at.y) * 6.0
			if d < best_d:
				best_d = d
				best = i
		at = left[best]
		_search_points.append(at)
		left.remove_at(best)


## What a duelist does differently, before the ordinary decisions. True: that's decided.
func _decide_duel() -> bool:
	awareness = maxf(awareness, 0.55)          # he knows you're in here somewhere: always on edge
	match state:
		State.IDLE, State.PATROL:
			if awareness < 1.0:
				_set_state(State.SEARCH)       # no post to stand: go and find you
				return true
		State.COMBAT:
			# A few shots, then back behind something: he doesn't stand in the open to trade.
			if weapon != "knife" and can_see_target and _state_t > _peek:
				_peek = _rng.randf_range(1.4, 3.2) * (0.7 if _mobility < 0.85 else 1.0)
				_set_state(State.COVER)
				return true
		State.COVER:
			# Out of your sight and bleeding: dress it, while there's the chance.
			if _unseen > ([6.0, 4.0, 3.0][clampi(duel_tier, 0, 2)] if patch_more == 0 else 2.0) and patched <= duel_tier + patch_more and damage.external_bleed_rate() > 0.0:
				if damage.treat(duel_tier >= 1) > 0:
					patched += 1
					_state_t = 0.0
				return true
			# Hurt, he stays put longer and lets you come to him.
			if _mobility < 0.85 and not can_see_target and _state_t < 7.0:
				return true
		State.SEARCH:
			if awareness < 1.0:
				if can_see_target or side == 1 and following:
					return true                # was that him? (_move: stop and look) / staying with you
				if awareness > 0.6 and _unseen < 6.0 and last_known != Vector3.INF and not _arrived(last_known, 2.0):
					if _search_points.is_empty() or _search_points[0].distance_to(last_known) > 1.0:
						_search_points.push_front(last_known)      # caught a glimpse: that way first
					return true
				if _search_points.is_empty():
					_plan_hunt()               # been everywhere: go round again
					_state_t = 0.0
				return true                    # (and he doesn't give up after half a minute like the others)
	return false


func _decide() -> void:
	if _target_dead():
		if state in [State.COMBAT, State.COVER]:
			_set_state(State.SEARCH)
		return
	if duelist and _decide_duel():
		return
	match state:
		State.IDLE, State.PATROL:
			if awareness >= 1.0:
				_set_state(State.COMBAT)
		State.SUSPICIOUS:
			if awareness >= 1.0:
				_set_state(State.COMBAT)
			elif _state_t > 2.0:
				if awareness > 0.4 and (role == "pusher" or awareness > 0.75):
					_set_state(State.INVESTIGATE)
				elif awareness < 0.15:
					_set_state(State.PATROL if patrol.size() > 0 else State.IDLE)
		State.INVESTIGATE:
			if awareness >= 1.0:
				_set_state(State.COMBAT)
			elif _arrived(last_known, 1.2) or _state_t > 15.0:
				_set_state(State.SEARCH)
				if _lured:
					_search_points.clear()      # nothing there: a look round, and back to it
		State.COMBAT:
			if not can_see_target and _state_t > 0.5:
				if awareness < 0.6:
					_set_state(State.SEARCH)
				elif duelist and weapon != "knife" and _unseen < _hold:
					pass                       # holding the angle on where you went
				elif weapon == "knife" or role == "pusher":
					_go(last_known)
		State.COVER:
			if _state_t > _rng.randf_range(2.5, 4.5) and reloading <= 0.0:
				_set_state(State.COMBAT)
		State.SEARCH:
			if awareness >= 1.0:
				_set_state(State.COMBAT)
			elif (_search_points.is_empty() and (not _lured or _state_t > 3.0)) or _state_t > (15.0 if _forgetful() else 30.0):
				_lured = false
				awareness = 0.3
				_go(post)
				_set_state(State.PATROL if patrol.size() > 0 else State.IDLE)


func _act(delta: float) -> void:
	if reloading > 0.0:
		reloading -= delta
		if reloading <= 0.0:
			_finish_reload()
	if _ladder:
		return
	if _throwing >= 0.0:
		_throw_step(delta)
		return
	if _dodge_active() or frozen_t > 0.0:
		return                           # running, not shooting
	if fleeing_t > 0.0 and target and global_position.distance_to(target.global_position) > 3.0:
		return                           # running for it: they only shoot if cornered
	if state == State.COMBAT or state == State.COVER:
		_maybe_throw()
	if state != State.COMBAT and state != State.COVER:
		return
	if incapacitated() or _target_dead():
		return
	if weapon != "knife":
		_shoot_logic(delta)
	else:
		_melee_logic(delta)


func _shoot_logic(delta: float) -> void:
	if not can_see_target:
		return
	_face(target.global_position)
	var aim_at: Vector3 = _target_points()[1 if _rng.randf() < 0.75 else 0]
	var to := aim_at - aim.global_position
	_aim_pitch = atan2(to.y, Vector2(to.x, to.z).length())
	if _react > 0.0:
		_react -= delta
		return
	if _flinch > 0.0 or stunned > 0.0 or reloading > 0.0 or absf(wrapf(rotation.y - _yaw_target, -PI, PI)) > 0.25:
		return
	_shot_t -= delta
	if _shot_t > 0.0:
		return
	if not loaded():
		_start_reload()
		return
	if not mates.is_empty() and _mate_in_line(aim_at):
		_shot_t = 0.15
		return
	_fire(aim_at)
	_burst += 1
	_squeeze += 1
	if _squeeze >= _squeeze_len:        # off the trigger: breathe, re-aim
		_squeeze = 0
		_squeeze_len = _rng.randi_range(_prof.squeeze.x, _prof.squeeze.y)
		_shot_t = _rng.randf_range(_prof.rest.x, _prof.rest.y)
	else:
		_shot_t = _rng.randf_range(_prof.gap.x, _prof.gap.y)


## A round ready to fire: chambered, or in the cylinder of a revolver.
func loaded() -> bool:
	return chambered or (bool(_prof.get("revolver", false)) and mag > 0)


## Angular error (degrees, 1 sigma) of an aimed shot right now.
func aim_error_deg() -> float:
	var dist := aim.global_position.distance_to(target.global_position)
	var e: float = float(_prof.err) + float(_prof.err_dist) * dist     # a street criminal, not a marksman
	e *= float(EnemyRank.info(rank).aim) / skills.handling_mult()      # how good a shot they are
	e *= 1.0 + float(_prof.climb) * _squeeze * float(_stats.get("recoil", 1.0)) / skills.handling_mult()     # the muzzle climbs through a long squeeze
	e *= 1.0 + (1.0 - damage.steadiness()) * 2.5
	var t_speed := Vector2(target.velocity.x, target.velocity.z).length() if "velocity" in target else 0.0
	e *= 1.0 + clampf(t_speed / 3.0, 0.0, 1.0) * 0.8
	e *= 1.0 + clampf(Vector2(velocity.x, velocity.z).length() / 2.0, 0.0, 1.0) * 0.8
	if _burst == 0:
		e *= 1.4
	if _suppressed > 0.0:
		e *= 2.4 if _pinned else 1.6
	if panicked:
		e *= 1.6
	if "perks" in target and target.perks.has("hard_target") and (target.sprinting or target.moves.slide_t > 0.0):
		e *= 1.25
	return e


func _fire(aim_at: Vector3) -> void:
	var origin := aim.global_position + (aim_at - aim.global_position).normalized() * 0.55 + Vector3(0, -0.15, 0)
	var dir := (aim_at - origin).normalized()
	var err := deg_to_rad(aim_error_deg())
	var axis := dir.cross(Vector3.UP).normalized().rotated(dir, _rng.randf() * TAU)
	dir = dir.rotated(axis, absf(_rng.randfn(0.0, err)))
	var shot_ammo := ammo
	var vf := shot_ammo.velocity_factor(_stats.get("barrel_in", shot_ammo.reference_barrel_in))
	for i in shot_ammo.pellets:          # a shotshell throws its whole pattern
		var pd := Firearm.pellet_dir(dir, shot_ammo.pattern_moa) if shot_ammo.pellets > 1 else dir
		Ballistics.fire(origin, pd, shot_ammo, get_rid(), vf, _hostile_rids, _stats.get("loudness", 1.0), i == 0)
	if _audio.stream:
		_audio.pitch_scale = _rng.randf_range(0.96, 1.04)
		_audio.play()
	if _flash:
		_flash.light_energy = 3.0
	model.kick(float(_stats.get("recoil", 1.0)) * (1.6 if shot_ammo.pellets > 1 else 1.0))
	# Cycle: the next round up (from the magazine, the tube or the cylinder), or it runs dry.
	var m: InvItem = weapon_item.wpn_mag
	if _prof.revolver:
		m.tube_pop()
	elif m and m.def.mag_tube:
		weapon_item.wpn_chamber = m.tube_pop()
	elif m and m.mag_count > 0:
		weapon_item.wpn_chamber = m.mag_ammo
		m.mag_count -= 1
	else:
		weapon_item.wpn_chamber = null


func _start_reload() -> void:
	if reloading > 0.0:
		return
	var m: InvItem = weapon_item.wpn_mag
	var tube: bool = float(_prof.per_round) > 0.0
	# Find a magazine with rounds in it (or, for a tube or cylinder, loose rounds of the
	# gun's calibre) in their own gear.
	for g: InvGrid in model.equipment.grids(true):
		for e: Dictionary in g.entries:
			var it: InvItem = e.item
			var usable: bool
			if tube:
				usable = it.def.is_ammo() and AmmoDB.get_ammo(it.def.ammo_id).caliber == _stats.get("caliber", "")
			else:
				usable = it.def.is_mag() and WeaponDB.accepts(weapon_item, "magazine", it) and it.mag_count > 0
			if usable:
				reloading = (clampf(float(_prof.per_round) * (m.def.mag_capacity - m.mag_count), 0.8, 4.0) if tube else float(_prof.reload)) / skills.handling_mult()
				model.reload(reloading, clampi(m.def.mag_capacity - m.mag_count, 1, 8) if tube else 0)
				set_meta("next_mag", it)
				set_meta("next_grid", g)
				if role == "holder" or _rng.randf() < 0.6:
					_set_state(State.COVER)
				return
	# Out of ammo: nothing to reload with; they just hold (could flee later).


func _finish_reload() -> void:
	var it: InvItem = get_meta("next_mag", null)
	var g: InvGrid = get_meta("next_grid", null)
	if it == null or g == null:
		return
	var m: InvItem = weapon_item.wpn_mag
	if float(_prof.per_round) > 0.0:
		# Thumb rounds into the tube (or cylinder) from the loose stack.
		var ammo_type := AmmoDB.get_ammo(it.def.ammo_id)
		while it.count > 0 and m.tube_push(ammo_type):
			it.count -= 1
		if it.count <= 0:
			g.remove(it)
		if weapon_item.wpn_chamber == null and not _prof.revolver:
			weapon_item.wpn_chamber = m.tube_pop()
		_burst = 0
		_squeeze = 0
		return
	var pos := g.pos_of(it)
	g.remove(it)
	var old: InvItem = weapon_item.wpn_mag
	weapon_item.wpn_mag = it
	if old and not g.place(old, pos):      # the empty goes back in the pocket
		g.auto_place(old)
	if weapon_item.wpn_chamber == null and it.mag_count > 0:
		weapon_item.wpn_chamber = it.mag_ammo
		it.mag_count -= 1
	_burst = 0
	_squeeze = 0


func _melee_logic(delta: float) -> void:
	if target == null:
		return
	var d := global_position.distance_to(target.global_position)
	if can_see_target or d < 2.0:
		_go(target.global_position, 0.75)
	_face(target.global_position)
	if _melee_windup >= 0.0:
		_melee_windup -= delta
		if _melee_windup < 0.0:
			_strike()
		return
	if d < 1.25 and _melee_t <= 0.0 and _flinch <= 0.0 and stunned <= 0.0:
		_melee_windup = 0.22
		model.stab(0.5)
		_audio.play()


func _strike() -> void:
	_melee_t = _rng.randf_range(0.8, 1.2)
	var eye := _eye_pos()
	var to: Vector3 = target.global_position + Vector3(0, _rng.randf_range(0.9, 1.45), 0) - eye
	var dir := to.normalized()
	var rays: Array = []
	for off in [-0.08, 0.0, 0.08]:
		var side: Vector3 = dir.cross(Vector3.UP).normalized() * float(off)
		rays.append([eye + side, eye + side + dir * 1.35])
	var ex: Array[RID] = [get_rid()]
	ex.append_array(_hostile_rids)
	var hit := Melee.sweep(get_world_3d().direct_space_state, rays, ex)
	if hit.is_empty():
		return
	var kind := "stab" if _rng.randf() < 0.55 else "slash"
	var strength := 0.85 * (1.0 - 0.5 * maxf(damage.hurt("arm_r"), 0.0)) * skills.melee_mult()
	var cut := Vector3.UP if kind == "stab" else dir.cross(Vector3.UP).normalized()
	Melee.strike(hit, kind, blade, strength, dir, cut, _rng)


# ------------------------------------------------------------------ moving

## Their path goes up or down a ladder: climb it.
func _on_link(details: Dictionary) -> void:
	var owner_node: Object = details.get("owner")
	if owner_node == null or not owner_node.has_meta("ladder") or _ladder:
		return
	var l: Ladder = owner_node.get_meta("ladder")
	var entry: Vector3 = details.get("link_entry_position", global_position)
	var exit: Vector3 = details.get("link_exit_position", global_position)
	_ladder = l
	_ladder_dir = 1.0 if exit.y > entry.y else -1.0
	_climb = l.begin(self, _ladder_dir < 0.0)


func _climb_move(delta: float) -> void:
	_yaw_target = _ladder.yaw_to_wall()
	if downed() or incapacitated() or not _ladder.step(self, _climb, _ladder_dir, delta):
		_ladder = null
		_climb = {}
		velocity = Vector3.ZERO
	model.climb_rate = _ladder_dir * Ladder.CLIMB_SPEED if _climb.get("phase", "") == "rungs" else 0.0


func climbing() -> bool:
	return _ladder != null


func _move(delta: float) -> void:
	if _ladder:
		_climb_move(delta)
		return
	var want := Vector3.ZERO
	var speed := 0.0
	var moving := true
	var st: int = state
	if _dodge_active() and _dodge_react > 0.0:
		st = -1                          # that split second of "is that a...": frozen
		moving = false
	elif _dodge_active():
		st = -1                          # running from a grenade overrides the rest
		_go(_dodge_to, 0.4)
		speed = RUN
		if _arrived(_dodge_to, 0.6):
			moving = false
	elif _throwing >= 0.0 or frozen_t > 0.0:
		st = -1
		moving = false
	elif fleeing_t > 0.0 and _flee_to != Vector3.INF:
		st = -1
		_go(_flee_to, 0.6)
		speed = RUN
		moving = not _arrived(_flee_to, 1.0)
	match st:
		State.IDLE, State.SUSPICIOUS:
			moving = false
			if state == State.IDLE and global_position.distance_to(post) > 0.8:
				_go(post)
				moving = true
				speed = WALK
			elif state == State.IDLE:
				_yaw_target = post_facing
		State.PATROL:
			if patrol.is_empty():
				moving = false
			else:
				if _arrived(patrol[_patrol_i], 0.9):
					_patrol_i = (_patrol_i + 1) % patrol.size()
				_go(patrol[_patrol_i])
				speed = WALK
		State.INVESTIGATE:
			speed = SNEAK if _sneaking() else MOVE
		State.COMBAT:
			if weapon == "knife":
				speed = RUN
			elif can_see_target or role == "holder":
				moving = false
			elif duelist and _unseen < _hold:
				moving = false               # waiting for you to show yourself first
			else:
				speed = SNEAK if duelist and duel_tier >= 1 else MOVE
		State.COVER:
			if _cover_point == Vector3.INF:
				moving = false
			else:
				speed = RUN
		State.SEARCH:
			speed = SNEAK if _sneaking() else MOVE
			var busy := true
			if duelist and can_see_target:
				moving = false
				_face(target.global_position)
			elif side == 1 and following and is_instance_valid(boss):
				# With you: a few steps behind, at your pace, looking the way you're looking.
				var gap := global_position.distance_to(boss.global_position)
				moving = gap > (2.6 if _trailing else 4.0)
				_trailing = moving
				if moving:
					_go(boss.global_position, 0.8)
					speed = RUN if gap > 8.0 else (MOVE if gap > 4.5 or not _sneaking() else SNEAK)
				else:
					_yaw_target = boss.rotation.y + (0.6 if hunt_i % 2 == 0 else -0.6)
			else:
				busy = false
			if busy:
				pass
			elif not _search_points.is_empty() and _arrived(_search_points[0], 1.0) and (not duelist or absf(_search_points[0].y - global_position.y) < 1.8):
				_search_points.pop_front()
			elif duelist and not _search_points.is_empty() and _search_points[0].distance_to(_goal) < 0.3 and agent.is_navigation_finished() and Time.get_ticks_msec() - _goal_ms > 1500 and _state_t > 2.0:
				_search_points.pop_front()          # as near as the way goes: on to the next
			if busy:
				pass
			elif not _search_points.is_empty():
				_go(_search_points[0])
			else:
				moving = false
	if _cant_move:
		moving = false
	# Running wears them out: winded, they drop to a jog until they've got their breath back.
	var running := moving and speed >= RUN
	if running and not stamina.can_exert():
		speed = MOVE
		running = false
	stamina.update(delta, running, moving)
	speed *= _mobility * skills.speed_mult()
	if moving:
		var next := agent.get_next_path_position()
		want = next - global_position
		want.y = 0.0
		if want.length() > 0.05:
			want = want.normalized() * speed
			want = _unstick(want, speed, delta)
			if state != State.COMBAT or not can_see_target:
				_yaw_target = atan2(-want.x, -want.z)
			_door_t -= delta
			if _door_t <= 0.0:       # a door 1.1 m ahead: checking ~7 times a second is plenty
				_door_t = 0.15
				_open_doors(want)
	else:
		_prog_t = 0.0
		_prog_at = global_position
		_nudge_t = 0.0
	velocity.x = move_toward(velocity.x, want.x, delta * 12.0)
	velocity.z = move_toward(velocity.z, want.z, delta * 12.0)
	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0
		if velocity.x == 0.0 and velocity.z == 0.0 and not moving:
			# Standing still on solid ground: nothing to slide (a body that gets
			# pushed or loses its floor picks this up again next frame).
			_still += 1
			if _still > 2 and _still % 8 != 0:
				return
	if velocity.x != 0.0 or velocity.z != 0.0:
		_still = 0
	move_and_slide()


## Walking and getting nowhere. The route keeps 15 cm off the walls and a body is wider than
## that, so people slide past door frames; square on to one, in the way of an open door's
## leaf or up against a supply cache (neither is on the navmesh), they'd push at it for
## ever. Every 0.4 s, see how far they've got: barely moved, they step back and to one side
## for a moment (the other side next time, and a bit longer), then plan again from there.
## An open door's leaf they just shoulder past.
func _unstick(want: Vector3, speed: float, delta: float) -> Vector3:
	if not _leaf_by.is_empty():
		_leaf_t -= delta
		if _leaf_t <= 0.0:
			for l in _leaf_by:
				if is_instance_valid(l):
					remove_collision_exception_with(l)
			_leaf_by.clear()
	if _nudge_t > 0.0:
		_nudge_t -= delta
		if _nudge_t <= 0.0:
			agent.target_position = _goal           # a fresh route from where they've stepped to
			_prog_t = 0.0
			_prog_at = global_position
		return _nudge * maxf(speed, WALK)
	if state == State.COMBAT and target and is_instance_valid(target) and global_position.distance_to(target.global_position) < 2.0:
		_prog_t = 0.0                      # up against the man himself: that's where he wants to be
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
	if _stuck_n == 0:
		_stuck_at = global_position
	_stuck_n += 1
	var off := Vector3.ZERO
	var leaf := false
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var n := c.get_normal()
		if absf(n.y) < 0.8:
			off += Vector3(n.x, 0.0, n.z)
		var body := c.get_collider() as PhysicsBody3D
		if body and body.collision_layer & Door.LAYER and body.has_meta("door"):
			var d := body.get_meta("door") as Door
			if d and d.is_open:
				add_collision_exception_with(body)
				_leaf_by.append(body)
				_leaf_t = 1.5
				leaf = true
			elif d:
				d.open_from(global_position)
				d.opened_by = self
				d._play_swing(true, -3.0)
				leaf = true
		elif body and _stuck_n >= 2 and String(body.name).begins_with("SupplyCache"):
			add_collision_exception_with(body)         # a low case on the floor, in the only way through: step over it
			_leaf_by.append(body)
			_leaf_t = 1.5
			leaf = true
	if leaf and _stuck_n < 4:
		return want
	var ahead := want.normalized()
	off = off.normalized() if off.length() > 0.05 else -ahead
	var side := Vector3(-ahead.z, 0.0, ahead.x) * (1.0 if _stuck_n % 2 == 1 else -1.0)
	_nudge = (off * 0.7 + side).normalized()
	_nudge_t = minf(0.3 + 0.12 * _stuck_n, 1.1)
	if duelist and state == State.SEARCH and _stuck_n >= 8 and _search_points.size() > 1:
		_search_points.pop_front()                  # no getting there: try the next room
		_stuck_n = 0
	return _nudge * maxf(speed, WALK)


## Creeping up on a lost contact: close to where it was last seen, or searching in the dark.
func _sneaking() -> bool:
	if side == 1 and following and is_instance_valid(boss):
		return "crouching" in boss and boss.crouching
	if state != State.INVESTIGATE and state != State.SEARCH:
		return false
	if last_known == Vector3.INF:
		return state == State.SEARCH
	return global_position.distance_to(last_known) < 12.0


func _wants_crouch() -> bool:
	if downed() or dead:
		return false
	if fleeing_t > 0.0:
		return _flee_to != Vector3.INF and _arrived(_flee_to, 1.0)      # cowering in the far corner
	if state == State.COVER:
		return _cover_point != Vector3.INF and _arrived(_cover_point, 0.8)
	return _sneaking()


## Head for `p`. Setting a NavigationAgent3D's target always re-plans the whole path
## (Godot doesn't skip an unchanged target), and that was most of the AI's cost when
## done every frame (~110 µs each in a big school). Only re-plan when the goal really
## moves (more than `tol` metres), or the agent lost its path.
var _goal := Vector3.INF
var replans := 0                ## Path re-plans asked for (tests watch it stays low).
var _mobility := 1.0
var _cant_move := false
var _door_t := 0.0
var _goal_ms := 0
var _still := 0
var _trailing := false
var _prog_t := 0.0              ## _unstick: time since the last look at how far they've got,
var _prog_at := Vector3.ZERO    ##   and where that was.
var _stuck_n := 0               ## Times in a row they've been found going nowhere,
var _stuck_at := Vector3.ZERO   ##   and where it started.
var _nudge := Vector3.ZERO
var _nudge_t := 0.0
var _leaf_by: Array = []        ## Door leaves they're shouldering past.
var _leaf_t := 0.0


func _go(p: Vector3, tol := 0.2) -> void:
	var now := Time.get_ticks_msec()
	if _goal != Vector3.INF and p.distance_to(_goal) <= tol:
		# Same goal. Ask again (once a second at most) only if the path ran out short
		# of it: e.g. it was asked for before the navmesh was ready.
		if not agent.is_navigation_finished() or _arrived(p, 1.0) or now - _goal_ms < 1000:
			return
	_goal = p
	_goal_ms = now
	replans += 1
	agent.target_position = p


## Close enough to a point on the floor plan (ignores height).
func _arrived(p: Vector3, within: float) -> bool:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length() < within


## A closed door just ahead on the way: open it.
func _open_doors(dir: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3(0, 1.0, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir.normalized() * 1.1, Door.LAYER)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return
	var n: Node = hit.collider
	while n and not (n is Door):
		n = n.get_parent()
	if n and not (n as Door).is_open:
		(n as Door).open_from(global_position)
		(n as Door).opened_by = self
		(n as Door)._play_swing(true, -3.0)


func _face(p: Vector3) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.1:
		_yaw_target = atan2(-d.x, -d.z)


func _turn(delta: float) -> void:
	var rate := 7.0 if state == State.COMBAT else 3.5
	# Eased into as well as out of: nobody snaps round at full speed from the first instant.
	var off := wrapf(_yaw_target - rotation.y, -PI, PI)
	_yaw_v = move_toward(_yaw_v, off * rate, delta * 90.0)
	if absf(_yaw_v * delta) >= absf(off) or absf(off) < 0.001:
		rotation.y = _yaw_target
		_yaw_v = 0.0
	else:
		rotation.y += _yaw_v * delta


## A nearby spot on the navmesh the target can't see.
func _find_cover() -> Vector3:
	if target == null:
		return Vector3.INF
	var map := get_world_3d().navigation_map
	var best := Vector3.INF
	var best_d := INF
	var head: Vector3 = target.global_position + Vector3(0, 1.55, 0)
	for i in 16:
		var ang := TAU * i / 16.0 + _rng.randf() * 0.3
		var r := _rng.randf_range(1.5, 6.0)
		var cand := NavigationServer3D.map_get_closest_point(map, global_position + Vector3(cos(ang) * r, 0, sin(ang) * r))
		if cand.distance_to(global_position) < 1.0:
			continue
		if _clear(cand + Vector3(0, 1.2, 0), head):
			continue
		var d := cand.distance_to(global_position) + cand.distance_to(target.global_position) * -0.15
		if d < best_d:
			best_d = d
			best = cand
	return best


# ------------------------------------------------------------------ grenades

## A live grenade they can see within 9 m (or hear clunk within 5): run.
func _watch_grenades() -> void:
	if dodging != null and (not is_instance_valid(dodging) or dodging.get("gone")):
		dodging = null
		_dodge_to = Vector3.INF
	if dodging != null or _cant_move:
		return
	var eye := _eye_pos()
	var fwd := -global_transform.basis.z
	for n in get_tree().get_nodes_in_group("grenade"):
		var g := n as Node3D
		if g == null or g.get("gone"):
			continue
		var to := g.global_position - eye
		var d := to.length()
		if d > 9.0:
			continue
		var heard := d < 5.0 and (g as RigidBody3D).linear_velocity.length() > 0.5
		var seen := (fwd.dot(to.normalized()) > VIEW_COS_ALERT or d < 2.0) and _clear(eye, g.global_position + Vector3(0, 0.05, 0))
		if not (seen or heard):
			continue
		dodging = g
		# A beat to take it in (quicker for the good ones), then away.
		_dodge_react = _rng.randf_range(0.2, 0.5) * float(EnemyRank.info(rank).react)
		_dodge_to = _flee_point(g.global_position)
		var thrower: Variant = g.get("thrower")
		if thrower is Node3D and thrower == target:
			_notice(target.global_position, 0.6)
		if state in [State.IDLE, State.PATROL, State.SUSPICIOUS]:
			_set_state(State.COMBAT if awareness >= 1.0 else State.SUSPICIOUS)
		return


func _dodge_active() -> bool:
	if dodging == null:
		return false
	if not is_instance_valid(dodging) or dodging.get("gone"):
		dodging = null
		return false
	if _dodge_react > 0.0:
		return true                      # frozen a moment (no shooting either)
	return _dodge_to != Vector3.INF


## Somewhere to run: on the navmesh, 7+ m from the grenade in the open or 3+ behind a
## wall (best), the farther from it the better, the nearer to them the better; failing
## that, straight away from it.
func _flee_point(from: Vector3) -> Vector3:
	var map := get_world_3d().navigation_map
	var best := Vector3.INF
	var best_s := INF
	var away := global_position - from
	away.y = 0.0
	away = away.normalized() if away.length() > 0.05 else -global_transform.basis.z
	for i in 24:
		var ang := TAU * i / 24.0 + _rng.randf() * 0.3
		var r := _rng.randf_range(3.0, 12.0)
		var cand := NavigationServer3D.map_get_closest_point(map, global_position + Vector3(cos(ang) * r, 0, sin(ang) * r))
		var gd := cand.distance_to(from)
		var hidden := not _clear(cand + Vector3(0, 0.6, 0), from + Vector3(0, 0.1, 0))
		if gd < (3.0 if hidden else 7.0):
			continue                     # in the open it has to be well clear; behind a wall, nearer will do
		var s := cand.distance_to(global_position) * 0.6 - minf(gd, 15.0) - (6.0 if hidden else 0.0)
		if Vector3(cand.x - global_position.x, 0, cand.z - global_position.z).normalized().dot(away) < -0.2:
			s += 6.0                     # not past the thing
		if s < best_s:
			best_s = s
			best = cand
	if best == Vector3.INF:
		best = NavigationServer3D.map_get_closest_point(map, global_position + away * 8.0)
	return best


## Lob one? Only when it makes sense and not often (see the consts).
func _maybe_throw() -> void:
	if _throw_cd > 0.0 or stunned > 0.0 or _flinch > 0.0 or reloading > 0.0 or incapacitated() or weapon == "knife":
		return
	if _unseen < 3.0 or last_known == Vector3.INF or awareness < 0.6:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _squad_last_throw < SQUAD_COOLDOWN:
		return
	var d := global_position.distance_to(last_known)
	if d < THROW_MIN or d > THROW_MAX:
		return
	if _rng.randf() > 0.025:             # checked 10x a second: ~25% a second once it's all true
		return
	_throw_cd = 4.0                      # (looked; don't keep re-checking the expensive bits)
	if _find_grenade().is_empty():
		_throw_cd = INF
		return
	for n in get_tree().get_nodes_in_group("grenade"):
		if n.get("thrower") is Node and n.get("thrower") != target and not n.get("gone"):
			return                       # someone's is still live: wait
	for n in get_tree().get_nodes_in_group("enemy"):
		var e := n as Node3D
		if e != self and not e.get("dead") and e.global_position.distance_to(last_known) < 6.0:
			return                       # a friend's too close to where it'd land
	var v := _solve_throw(last_known)
	if v == Vector3.ZERO:
		return
	_throw_vel = v
	_throwing = 0.0
	model.throw(THROW_WINDUP)
	if model.in_hand == null:            # what's in the fist until it's let go
		var id := String((_find_grenade().item as InvItem).def.id)
		var path := "res://assets/weapons/%s/%s.glb" % [id, id]
		model.in_hand = (load(path if ResourceLoader.exists(path) else GrenadeHand.MODEL) as PackedScene).instantiate()
		model.add_child(model.in_hand)
		model.in_hand.visible = false
	_squad_last_throw = now
	_face(last_known)


func _find_grenade() -> Dictionary:
	for g: InvGrid in model.equipment.grids(true):
		for e: Dictionary in g.entries:
			if (e.item as InvItem).def.id in ["m67", "dynamite"]:
				return {item = e.item, grid = g}
	return {}


## Launch velocity to land at `at` (a little off, by how good they are), lofted 35° or
## 55° (over cover), within 17 m/s and with the arc clear of walls. ZERO if there's none.
func _solve_throw(at: Vector3) -> Vector3:
	var miss := global_position.distance_to(at) * 0.07 * float(EnemyRank.info(rank).aim)
	var aim_at := at + Vector3(_rng.randf_range(-miss, miss), 0.0, _rng.randf_range(-miss, miss))
	var from := _hand_pos()
	var d := aim_at - from
	var flat := Vector3(d.x, 0.0, d.z)
	var r := flat.length()
	var h := d.y
	var g := _gravity
	for deg in [35.0, 55.0]:
		var th := deg_to_rad(deg)
		var denom := 2.0 * cos(th) * cos(th) * (r * tan(th) - h)
		if denom <= 0.0:
			continue
		var v2 := g * r * r / denom
		if v2 <= 0.0 or v2 > 17.0 * 17.0:
			continue
		var v := sqrt(v2)
		var vel := flat.normalized() * v * cos(th) + Vector3.UP * v * sin(th)
		if _arc_clear(from, vel, r / (v * cos(th))):
			return vel
	return Vector3.ZERO


func _arc_clear(from: Vector3, vel: Vector3, t_end: float) -> bool:
	var space := get_world_3d().direct_space_state
	var prev := from
	var ex: Array[RID] = [get_rid()]
	ex.append_array(_hostile_rids)
	for i in range(1, 11):
		var t := t_end * float(i) / 10.0 * 0.92          # stop short of the landing itself
		var pt := from + vel * t + Vector3.DOWN * 0.5 * _gravity * t * t
		var q := PhysicsRayQueryParameters3D.create(prev, pt, 1 | 32, ex)
		if not space.intersect_ray(q).is_empty():
			return false
		prev = pt
	return true


func _hand_pos() -> Vector3:
	return global_position + Vector3(0, EYE + 0.15, 0) - global_transform.basis.z * 0.3 + global_transform.basis.x * 0.2


## The throw: stop, face, arm back, let go at 0.55 s (spoon off, the item spent), then
## off to cover.
func _throw_step(delta: float) -> void:
	var was := _throwing
	_throwing += delta
	_aim_pitch = 0.2
	if was < 0.55 and _throwing >= 0.55:
		var found := _find_grenade()
		if not found.is_empty():
			var dyn := (found.item as InvItem).def.id == "dynamite"
			GrenadeHand.take_one(found)
			var root := get_tree().current_scene if get_tree().current_scene else get_parent()
			if dyn:
				# Lit as the arm went back: most of a 6 s fuse left as it flies.
				var total := _rng.randf_range(DynamiteHand.FUSE_MIN, DynamiteHand.FUSE_MAX)
				ThrownDynamite.toss(root, _hand_pos(), _throw_vel, self, total - 0.9, total)
			else:
				ThrownGrenade.throw_from(root, _hand_pos(), _throw_vel, self)
			throws += 1
			_play_swish()
	if _throwing >= THROW_WINDUP:
		_throwing = -1.0
		_throw_cd = OWN_COOLDOWN
		_set_state(State.COVER)


func _play_swish() -> void:
	var path := "res://assets/audio/knife_swish.wav"
	if ResourceLoader.exists(path):
		var ap := AudioStreamPlayer3D.new()
		ap.stream = load(path)
		add_child(ap)
		ap.finished.connect(ap.queue_free)
		ap.play()


# ------------------------------------------------------------------ death

func die(impulse := Vector3.ZERO, at := Vector3.ZERO, bone := "") -> void:
	super.die(impulse, at, bone)
	held = false
	_drop_weapon()
	if _last_hit is Enemy and is_instance_valid(_last_hit) and not has_meta("bonus_by"):
		(_last_hit as Enemy).duel_kills += 1       # one for your man, not you
	elif is_inside_tree() and side == 0:
		get_tree().call_group("player", "on_kill", self)


## The weapon falls out of their hand and lands on the floor nearby, where it can be picked up
## (the actual gun item: its magazine, chambered round and parts).
func _drop_weapon() -> void:
	if gun == null or not is_instance_valid(gun):
		return
	var at := gun.global_position + Vector3(_rng.randf_range(-0.3, 0.3), 0.0, _rng.randf_range(-0.3, 0.3))
	gun.queue_free()
	if weapon_item:
		model.equipment.disarm(weapon_item.def.weapon_slot)
		WorldItem.spawn(weapon_item, at, get_parent())
	model.take_gun(null)
	model.grip_right = null
	model.grip_left = null
	gun = null
