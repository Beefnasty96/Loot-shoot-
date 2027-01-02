class_name Player
extends CharacterBody3D
## Player controller: movement, crouch, sprint, cover, vault, aim, and first/third person.
## One character, two cameras. R3 swaps views; aiming (L2) always uses first person.

signal view_changed(view_name: String)

enum View { FIRST, THIRD }

@export var walk_speed := 3.2
@export var sprint_speed := 5.8
@export var crouch_speed := 1.6
@export var acceleration := 14.0
@export var look_speed_deg := 170.0   ## Degrees per second at full right-stick deflection.
const ADS_ZOOM := 1.5                  ## Aiming down sights magnifies the view 1.5x.
const SCOPE_FILL := 0.85             ## Zoom scope mode: the scope picture's radius, fraction of half the screen height.
@export var mouse_sensitivity := 0.12 ## Degrees per pixel (PC testing).
@export var fov_normal := 75.0
@export var fov_aim := 50.0

const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.1
const EYE_STAND := 1.62
const EYE_CROUCH := 0.95
const RADIUS := 0.32
const LEAN_OFFSET := 0.35     ## Metres the head shifts sideways at full lean (peeking round cover).
const LEAN_ROLL_DEG := 14.0
const SHOULDER_OFFSET := 0.5
const SPRING_LENGTH := 2.3
const PLAYER_MODEL_LAYER := 2 ## Render layer 2 (bit value 2): hidden from the first-person camera.

var view: View = View.FIRST
var shoulder := 1.0          ## +1 = right shoulder, -1 = left.
var sprinting := false
var crouching := false
var ducked := false           ## Down behind low cover (lower than a crouch).
var aiming := false
var cover: Cover              ## Snap to cover (A at furniture, a wall, a door frame).
var cover_hint: Dictionary = {}   ## The cover A would snap you to (for the HUD prompt).
var vault: Vault              ## Over or up onto something low (A going forward).
var vault_hint: Dictionary = {}   ## What A going forward would vault (for the HUD prompt).
const JUMP_SPEED := 3.4       ## Up, m/s: a hop about 2 ft high (R1 with nothing to vault).
var _cover_probe_t := 0.0
var lean := 0.0
var pitch := 0.0

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _height := STAND_HEIGHT
var _bob_time := 0.0

var _shape: CapsuleShape3D
var _collision: CollisionShape3D
var _model: Node3D
var character: CharacterModel
var ui_locked := false        ## Gear menu open: no moving, shooting or view changes.
var preview := false          ## Camera turned around to look at yourself (gear menu).
var head: Node3D             ## Pitch + lean pivot at eye height.
var fp_camera: Camera3D
var _spring: SpringArm3D
var tp_camera: Camera3D
## The gun you're using: the primary when the rifle is drawn, otherwise the holster's.
var firearm: Firearm:
	get:
		return primary_fa if active_weapon == "rifle" and primary_fa else sidearm_fa
var sidearm_fa: Firearm               ## Holster.
var primary_fa: Firearm               ## Primary (long gun).
var firearms: Array[Firearm] = []
var optic_view: OpticView             ## reticles and scope pictures for the optic on the gun in your hands
## First-person arms + gun of the current firearm.
var viewmodel: Viewmodel:
	get:
		return firearm.viewmodel if firearm else null
var knife: Knife
var detonator: Detonator              ## The clacker, in your hands while C4 of yours waits on it.
var _clacker_grip: Node3D
var keyhole: Keyhole                  ## Peeking through a door's keyhole (crouched, L2 at the door).
var night_vision: NightVision         ## The view through a night vision helmet's goggles (hold D-pad up).
var grenade: GrenadeHand              ## An M67 in your hand (Y, when you carry one).
var _grenade_grip: Node3D
var dynamite: DynamiteHand            ## A stick of dynamite in your hand (Y, when you carry one).
var _dynamite_grip: Node3D
var vitals: Vitals
var skills: Skills = Skills.new()     ## Strength, stamina, agility, marksmanship (the character's, or a fresh set).
var stamina := Stamina.new()
var perks: Perks = Perks.new()        ## XP, level and the perks they own (the character's; in test levels, 50 points to try them with).
var run_perks := {}                   ## Zombies mode: what the machines have given you this run (ZombieKit.PERKS id -> true).
var moves: PerkMoves                  ## The perks you do: sliding, dashing, dragging, holding someone...
var senses: PerkSenses                ## The perks that show you things.
var spotted := false                  ## Someone has properly seen you here (Urban Legend).
var hitboxes: Array[Hitbox] = []
var model: CharacterModel:     ## Same as `character` (Melee and others look for `model`).
	get:
		return character
var med_notice := ""
var med_notice_time := 0.0
signal player_died(cause: String)
var active_weapon := "pistol"   ## "rifle", "pistol", "knife", "grenade", "dynamite", "detonator" or "none"; Y switches, hold Y = fire selector.
var _knife_grip: Node3D
var _y_hold := -1.0
var _recoil_recover := 0.0  ## Degrees of muzzle climb still to settle.
var ladder: Ladder = null       ## On a ladder (hands full: no shooting).
var _climb := {}


func _ready() -> void:
	add_to_group("player")
	moves = PerkMoves.new()
	moves.player = self
	add_child(moves)
	senses = PerkSenses.new()
	senses.player = self
	add_child(senses)
	cover = Cover.new(self)
	vault = Vault.new(self)
	_build()
	_apply_view()


# ---------------------------------------------------------------- construction

func _build() -> void:
	collision_layer = 2  # characters; the world stays on layer 1
	collision_mask = 1 | 2 | 32   # world, people, doors
	_shape = CapsuleShape3D.new()
	_shape.radius = RADIUS
	_shape.height = STAND_HEIGHT
	_collision = CollisionShape3D.new()
	_collision.shape = _shape
	_collision.position.y = STAND_HEIGHT / 2.0
	add_child(_collision)

	# Third-person body: the shared base body + gear, hidden from the first-person camera.
	_model = Node3D.new()
	add_child(_model)
	character = CharacterModel.new()
	_model.add_child(character)
	character.layers = PLAYER_MODEL_LAYER
	character.pose_mode = CharacterModel.PoseMode.PISTOL
	var profile: Profile = get_node("/root/Profiles").current if has_node("/root/Profiles") else null
	(profile.perks if profile else perks).apply_items()      # before their gear is loaded
	if profile:
		# Playing a saved character: their looks and everything they own on them.
		character.appearance = profile.appearance
		character.apply_appearance()
		if get_node("/root/Profiles").in_zombies():
			ZombieKit.start_kit(character.equipment)     # Zombies: your own kit stays at home
		else:
			SaveCodec.equipment_from(profile.equipment, character.equipment)
		skills = profile.skills      # trained here, saved with the character
		perks = profile.perks
	else:
		perks.sandbox = true
		perks.xp = Perks.xp_for(Perks.MAX_LEVEL)     # test levels: every point there is, to try perks out
		_test_kit()
	_perk_gear()
	hitboxes = Npc.build_hitboxes(character, self)
	character.set_scars(perks.scars)

	head = Node3D.new()
	head.position.y = EYE_STAND
	add_child(head)

	fp_camera = Camera3D.new()
	# Close enough that a shouldered stock under your cheek (the eye sits a couple of
	# centimetres behind the receiver) isn't sliced open by the near plane.
	fp_camera.near = 0.01
	fp_camera.fov = fov_normal
	fp_camera.cull_mask = 0xFFFFF & ~PLAYER_MODEL_LAYER
	head.add_child(fp_camera)
	optic_view = OpticView.new()
	optic_view.player = self
	add_child(optic_view)

	_spring = SpringArm3D.new()
	_spring.spring_length = SPRING_LENGTH
	_spring.margin = 0.15
	_spring.position = Vector3(SHOULDER_OFFSET * shoulder, 0.2, 0.0)
	_spring.add_excluded_object(get_rid())
	var probe := SphereShape3D.new()
	probe.radius = 0.2
	_spring.shape = probe
	head.add_child(_spring)

	tp_camera = Camera3D.new()
	tp_camera.near = 0.05
	tp_camera.fov = fov_normal
	tp_camera.cull_mask = 0xFFFFF & ~Viewmodel.LAYER
	_spring.add_child(tp_camera)

	# One Firearm per gun slot. Each builds its first-person viewmodel (on the
	# first-person camera) and a third-person gun held out in front, following your aim.
	sidearm_fa = Firearm.new()
	sidearm_fa.name = "Sidearm"
	sidearm_fa.attach(self, "sidearm", "pistol", fp_camera, head)
	add_child(sidearm_fa)
	primary_fa = Firearm.new()
	primary_fa.name = "Primary"
	primary_fa.attach(self, "primary", "rifle", fp_camera, head)
	add_child(primary_fa)
	firearms = [primary_fa, sidearm_fa]

	knife = Knife.new()
	knife.player = self
	add_child(knife)
	_knife_grip = knife.build(fp_camera, head, Viewmodel.LAYER, PLAYER_MODEL_LAYER)
	detonator = Detonator.new()
	detonator.player = self
	add_child(detonator)
	_clacker_grip = detonator.build(fp_camera, head, Viewmodel.LAYER, PLAYER_MODEL_LAYER)
	keyhole = Keyhole.new()
	keyhole.player = self
	add_child(keyhole)
	night_vision = NightVision.new()
	night_vision.player = self
	add_child(night_vision)
	grenade = GrenadeHand.new()
	grenade.player = self
	add_child(grenade)
	_grenade_grip = grenade.build(fp_camera, head, Viewmodel.LAYER, PLAYER_MODEL_LAYER)
	dynamite = DynamiteHand.new()
	dynamite.player = self
	add_child(dynamite)
	_dynamite_grip = dynamite.build(fp_camera, head, Viewmodel.LAYER, PLAYER_MODEL_LAYER)
	sidearm_fa.bind(character.equipment.get_weapon("sidearm"))
	primary_fa.bind(character.equipment.get_weapon("primary"))
	character.equipment.weapon_changed.connect(_on_weapon_changed)
	_set_weapon(active_weapon)

	vitals = Vitals.new()
	vitals.player = self
	add_child(vitals)
	vitals.died.connect(_on_died)
	vitals.treated.connect(func(t): _med_note(t))
	skills.leveled.connect(func(st: String, lv: int): _med_note("%s up: level %d" % [Skills.NAMES[st], lv]))
	stamina.max_value = skills.stamina_max()
	stamina.value = stamina.max_value
	Ballistics.impact.connect(_on_impact)


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s := look_scale()
		var inv := -1.0 if Settings.invert_look_y else 1.0
		_turn(-event.relative.x * mouse_sensitivity * s, -event.relative.y * mouse_sensitivity * s * inv)
	elif event is InputEventMouseButton and event.pressed and OS.has_feature("pc"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if ui_locked:
		return
	if event.is_action_pressed("toggle_view"):
		view = View.THIRD if view == View.FIRST else View.FIRST
		_apply_view()
	elif event.is_action_pressed("vault") and not vitals.dead and ladder == null and not vault.active:
		# R1: over / up onto what's in front (out of cover too), or a hop.
		if _try_vault():
			pass
		elif not cover.active and is_on_floor() and Encumbrance.can_sprint(felt_weight()) and stamina.spend(Stamina.JUMP_COST):
			velocity.y = JUMP_SPEED * clampf(vitals.speed_factor(), 0.6, 1.0)
			skills.train("stamina", 1.5)
			skills.train("agility", 1.0)
	elif event.is_action_pressed("cover") and moves.try_dash():
		pass            # Cover to Cover: straight to the next spot
	elif cover.active and (event.is_action_pressed("cover") or event.is_action_pressed("crouch") or event.is_action_pressed("sprint")):
		cover.leave()   # L1, B or sprint gets you out of cover
	elif event.is_action_pressed("cover") and not vitals.dead and ladder == null and not vault.active:
		var c := cover.probe()
		if not c.is_empty():
			cover.enter(c)
			cover_hint = {}
	elif event.is_action_pressed("sprint"):
		var moving := _move_input().length() > 0.2
		if view == View.THIRD and not moving:
			shoulder = -shoulder  # L3 while standing still in third person swaps shoulders
		elif not perks.has("basic_sprint"):
			sprinting = false           # not learned yet (Basics)
		else:
			sprinting = not sprinting
			if sprinting and crouching:
				_set_crouch(false)
	elif event.is_action_pressed("swap_shoulder"):
		shoulder = -shoulder
	elif event.is_action_pressed("crouch") and moves.start_slide():
		pass
	elif event.is_action_pressed("crouch") and Settings.toggle_crouch:
		_set_crouch(not crouching)
	elif event.is_action_pressed("use_meds"):
		# With a night vision helmet on: tap = meds (on release), hold = goggles up/down.
		if NightVision.helmet_of(character.equipment) != null:
			_meds_hold = 0.0
		else:
			_med_note(vitals.use_meds())
	elif event.is_action_pressed("toggle_light"):
		_light_hold = 0.0
	elif event.is_action_pressed("interact") and moves.let_go():
		pass            # out of your hands: the body, or the man in front of you
	elif event.is_action_pressed("interact") and ladder == null and not vault.active:
		var target := interact_target()
		if moves.press_on(target):
			return
		if target == null and perks.has("mouse_hole") and _wall_spot().size() > 0:
			_place_wall = _wall_spot()
			_place_hold = 0.0
			return
		if target is Door and (not _find_c4().is_empty() or own_charge_on(target as Door) != null):
			# With C4 on you (or yours on it) A at a door waits: a tap opens/closes it on
			# release, a hold places a charge (or takes yours back).
			_place_door = target as Door
			_place_hold = 0.0
		elif target and target.has_method("use"):
			target.use(self)


# ---------------------------------------------------------------- C4

const PLACE_TIME := 0.8          ## Seconds holding A to stick a charge on (or take it off).


## Your own time for that (Quick Stick: half).
func place_time() -> float:
	return perks.pick("quick_stick", PLACE_TIME * 0.5, PLACE_TIME)


var _place_door: Door = null     ## The door A went down on (waiting to see: tap or hold).
var _place_hold := 0.0
var _place_wall := {}            ## The bit of wall A went down on (Mouse Hole).
var _wall_hint := {}
var _wall_hint_t := 0.0


## A C4 charge in your gear: {item, grid}, or {} if none.
func _find_c4() -> Dictionary:
	for g: InvGrid in character.equipment.grids(true):
		for e: Dictionary in g.entries:
			if (e.item as InvItem).def.id == "c4_charge":
				return {item = e.item, grid = g}
	return {}


## Your charge on `door` (null if none).
func own_charge_on(door: Door) -> BreachCharge:
	if door == null or not is_instance_valid(door) or door.panel() == null:
		return null
	for c in door.panel().get_children():
		if c is BreachCharge and not (c as BreachCharge).gone and (c as BreachCharge).placed_by == self:
			return c
	return null


## The extra prompt at a door ("" if none): place / take back / the progress of the hold.
func charge_prompt(door: Door) -> String:
	if vitals == null or vitals.dead:
		return ""
	var peek := "     L2: peek through the keyhole" if keyhole and keyhole.can_peek(door) else ""
	return (_c4_prompt(door) + peek).strip_edges()


func _c4_prompt(door: Door) -> String:
	var mine := own_charge_on(door)
	if _place_door == door and _place_hold > 0.15:
		return "%s C4... %d%%" % ["Taking back" if mine else "Placing", roundi(clampf(_place_hold / place_time(), 0.0, 1.0) * 100.0)]
	if mine:
		return "hold A: take C4 back" if mine.fuse <= 0.0 else "hold A: take C4 back (%d s!)" % ceili(mine.left)
	var c4 := _find_c4()
	if not c4.is_empty():
		return "hold A: place C4 (%s)" % BreachCharge.mode_text(int((c4.item as InvItem).get_meta("timer", 0)))
	return ""


## Mouse Hole: the bit of inside wall in front of you a charge could go through, if you've
## C4 on you or a charge of yours on it ({} = no).
func _wall_spot() -> Dictionary:
	if not perks.has("mouse_hole") or vitals.dead or cover.active:
		return {}
	var mine := wall_charge()
	if mine:
		return {charge = mine}
	if _find_c4().is_empty():
		return {}
	return WallHole.find(self)


## Your charge on a wall, within reach.
func wall_charge() -> BreachCharge:
	for n in get_tree().get_nodes_in_group("breach_charge"):
		var c := n as BreachCharge
		if c and not c.gone and c.placed_by == self and not c.wall.is_empty() and c.global_position.distance_to(global_position + Vector3(0, 1.1, 0)) < 1.6:
			return c
	return null


## The prompt for that ("" = nothing).
func wall_prompt() -> String:
	if not perks.has("mouse_hole"):
		return ""
	if not _place_wall.is_empty() and _place_hold > 0.15:
		return "%s C4... %d%%" % ["Taking back" if _place_wall.has("charge") else "Placing", roundi(clampf(_place_hold / place_time(), 0.0, 1.0) * 100.0)]
	_wall_hint_t -= get_process_delta_time()
	if _wall_hint_t <= 0.0:
		_wall_hint_t = 0.25
		_wall_hint = _wall_spot()
	if _wall_hint.is_empty():
		return ""
	return "hold A: take C4 back" if _wall_hint.has("charge") else "hold A: C4 on the wall"


func _place_wall_tick(delta: float) -> void:
	if _place_wall.is_empty():
		return
	if not can_act() or not Input.is_action_pressed("interact"):
		_place_wall = {}
		return
	_place_hold += delta
	if _place_hold < place_time():
		return
	var w := _place_wall
	_place_wall = {}
	_wall_hint_t = 0.0
	if w.has("charge"):
		take_charge_back(w.charge)
		return
	place_wall_charge(w)


func place_wall_charge(w: Dictionary) -> BreachCharge:
	var found := _find_c4()
	if found.is_empty():
		return null
	var it: InvItem = found.item
	(found.grid as InvGrid).remove(it)
	var c := BreachCharge.place_on_wall(w, get_parent(), it, self)
	_med_note("C4 set: %s" % BreachCharge.mode_text(int(it.get_meta("timer", 0))))
	if c.fuse <= 0.0 and not c.trap:
		if active_weapon != "detonator":
			detonator.after = active_weapon
		_set_weapon("detonator")
	return c


func _place_tick(delta: float) -> void:
	_place_wall_tick(delta)
	if _place_door == null:
		return
	if not is_instance_valid(_place_door) or _place_door.broken or not can_act():
		_place_door = null
		return
	if Input.is_action_pressed("interact"):
		_place_hold += delta
		if _place_hold >= place_time():
			var d := _place_door
			_place_door = null
			var mine := own_charge_on(d)
			if mine:
				take_charge_back(mine)
			else:
				place_charge(d)
	else:
		var d := _place_door            # let go early: it was a tap
		_place_door = null
		d.use(self)


## Stick a charge from your gear on `door` (your side). A clacker charge puts the clacker
## in your hands. Returns the charge (null if you've none or the door's gone).
func place_charge(door: Door) -> BreachCharge:
	var found := _find_c4()
	if found.is_empty() or door == null or door.panel() == null:
		return null
	var it: InvItem = found.item
	(found.grid as InvGrid).remove(it)
	var c := BreachCharge.place(door, global_position, it, self)
	if c == null:
		character.equipment.store(it)
		return null
	_med_note("C4 set: %s" % BreachCharge.mode_text(int(it.get_meta("timer", 0))))
	if c.fuse <= 0.0 and not c.trap:
		if active_weapon != "detonator":
			detonator.after = active_weapon
		_set_weapon("detonator")
	return c


## A perk's just been bought or dropped: whatever shows on you straight away.
func perks_changed() -> void:
	_perk_gear()
	for fa in firearms:
		fa.slam_fire = fa.can_slam()        # Slam Fire


## The Secure Pouch.
func _perk_gear() -> void:
	if has_node("/root/Profiles") and get_node("/root/Profiles").in_zombies():
		return          # (nothing you carry in a Zombies run is yours to keep)
	if perks.has("secure_pouch") and character.equipment.pouch == null:
		character.equipment.pouch = InvGrid.new(1, 2, "Secure pouch")


## Take your charge back off its door (into your gear; not if you've no room).
func take_charge_back(c: BreachCharge) -> bool:
	if c == null or c.gone:
		return false
	if not character.equipment.store(c.item):
		_med_note("No room for the C4")
		return false
	c.take_back()
	_med_note("Took the C4 back")
	if active_weapon == "detonator" and not detonator.has_charges():
		put_away_clacker()
	return true


## Out of grenades (or dynamite): back to what you had out.
func put_away_grenade() -> void:
	var avail := available_weapons()
	var hand: GrenadeHand = dynamite if active_weapon == "dynamite" else grenade
	var to: String = hand.after if hand.after in avail else (avail[0] if not avail.is_empty() else "none")
	_set_weapon(to)


## The last clacker charge is gone: back to what you had out.
func put_away_clacker() -> void:
	var avail := available_weapons()
	var to: String = detonator.after if detonator.after in avail else (avail[0] if not avail.is_empty() else "none")
	_set_weapon(to)


## Vault over / climb onto what's in front, if there's something to. Too heavy to
## sprint, too heavy to vault; a heavy load or bad legs make it slower.
func _try_vault() -> bool:
	var kg := felt_weight()
	if not Encumbrance.can_sprint(kg) or not vitals.can_sprint() or vitals.using != "" or not stamina.can_exert():
		return false
	var v := vault.probe()
	if v.is_empty():
		return false
	if cover.active:
		cover.leave()
	if crouching:
		_set_crouch(false)
	sprinting = false
	stamina.spend(perks.pick("hurdler", 0.5, 1.0) * Stamina.VAULT_COST)
	skills.train("stamina", 2.0)
	skills.train("agility", 3.0)
	vault.start(v, Encumbrance.speed_factor(kg) * vitals.speed_factor() * skills.speed_mult())
	vault_hint = {}
	return true


## What your load feels like: the weight over your Strength bonus (the slow-down and
## overweight limits go by this).
func felt_weight() -> float:
	return skills.felt_kg(maxf(0.0, carried_weight() - free_kg())) * perks.pick("minimalist", 1.25, 1.0)


## Weight that doesn't count (Pack Mule: 10 lb).
func free_kg() -> float:
	var free := perks.pick("pack_mule", 10.0 * Perks.POUND, 0.0) + perks.pick("pack_rat", 20.0 * Perks.POUND, 0.0)
	if perks.has("iron_shoulders"):
		var plates := Armor.plates_of(character.equipment)
		for side: String in ["front", "back"]:
			if plates[side] != null:
				free += (plates[side] as InvItem).weight() * 0.5
	return free


## Everything you carry: worn gear, what's in it, the pistol and the knife.
func carried_weight() -> float:
	var kg := character.equipment.total_weight()
	return kg


var _light_hold := -1.0
var _meds_hold := -1.0                 ## Holding D-pad up with a night vision helmet on (s).
const NVG_HOLD := 0.5                  ## s to hold for the goggles


## Something went into or out of a weapon slot (inventory, pickup, swap).
func _on_weapon_changed(slot: String) -> void:
	var eq := character.equipment
	for fa in firearms:
		if fa.slot == slot and fa.gun != eq.get_weapon(slot):
			fa.bind(eq.get_weapon(slot))
	var avail := available_weapons()
	if active_weapon != "none" and not (active_weapon in avail):
		_set_weapon(avail[0] if not avail.is_empty() else "none")
	elif active_weapon == "none" and not avail.is_empty():
		_set_weapon(avail[0])


## Free to shoot/swing: not in a menu, not treating yourself, not dead.
func can_act() -> bool:
	if (keyhole and keyhole.active) or moves.busy() or (vitals and vitals.down_t > 0.0):
		return false
	return not ui_locked and vitals != null and vitals.using == "" and not vitals.dead and ladder == null and not (vault and vault.active)


func hitbox_rids() -> Array[RID]:
	var out: Array[RID] = []
	for hb in hitboxes:
		out.append(hb.get_rid())
	if moves and moves.shield and is_instance_valid(moves.shield):
		for hb: Hitbox in moves.shield._hitboxes:       # you don't shoot the man you're holding
			out.append(hb.get_rid())
	return out


## Hit by a bullet or a blade (hitboxes on your body report here).
func take_hit(info: Dictionary) -> void:
	var unstoppable := moves.unstoppable_t > 0.0
	if unstoppable:
		info.damage = float(info.damage) * 0.67
	info.damage = float(info.damage) * perks.toughness() * (0.7 if moves.last_man() else 1.0)      # Hard to Kill, Last Man Standing
	vitals.take_hit(info)
	moves.took_hit(info)
	if unstoppable or (info.get("result", "") == "plate" and perks.has("shake_it_off")):
		return
	# The hit jolts your view.
	var k := clampf(info.damage / 25.0, 0.3, 1.5)
	if cover.active and perks.has("dug_in"):
		k *= 0.5
	_turn(randf_range(-2.0, 2.0) * k, randf_range(1.0, 3.0) * k)


## Flat on the floor for a few seconds (Not Today).
func go_down() -> void:
	sprinting = false
	aiming = false
	moves.let_go()
	if cover.active:
		cover.leave()
	_set_crouch(true)
	velocity = Vector3.ZERO
	blast_shake = 1.2


## An enemy died (Enemy.die).
func on_kill(e: Node) -> void:
	# Adrenaline Junkie, Loud and Proud: what this one's worth.
	e.xp_mult = perks.pick("loud_and_proud", 1.25, 1.0) * (2.0 if perks.has("adrenaline_junkie") and vitals.badly_hurt() else 1.0) * moves.kill_xp(e)
	moves.on_kill(e)


## Someone's got a proper look at you.
func spotted_by(_e: Node) -> void:
	spotted = true
	if perks.has("hair_on_your_neck") and not vitals.dead:
		_med_note("You've been seen")
	moves.high_noon()


## A door just broke (Fatal Funnel).
func door_broke(d: Node3D) -> void:
	if perks.has("fatal_funnel") and d.global_position.distance_to(global_position) < 12.0:
		moves.funnel_t = 3.0


## Caught in a blast (Explosion): kpa = peak overpressure here, dir = away from it.
## Hurts like anyone (Vitals), shoves you, shakes the view, and leaves your ears
## ringing (sound muffled) for a while by how close it was.
func take_blast(kpa: float, dir: Vector3) -> void:
	vitals.take_blast(kpa)
	feel_blast(kpa)
	if kpa >= 60.0 and not vitals.dead:
		velocity += Vector3(dir.x, 0.0, dir.z).normalized() * clampf(kpa / 80.0, 0.0, 4.0) + Vector3.UP * clampf(kpa / 300.0, 0.0, 1.0)


## The shake and the ringing (also from blasts too far off to hurt: kpa can be small).
func feel_blast(kpa: float) -> void:
	blast_shake = maxf(blast_shake, clampf(kpa / 60.0, 0.15, 1.5))
	var ring := perks.pick("foam_earplugs", 0.5, 1.0) * perks.pick("boom_stick", 2.0, 1.0) * clampf((kpa - 3.0) / 4.0, 0.0, 15.0)        # seconds: 16 kPa (3.5 m off a door charge) ~3 s, 60+ the full 15
	if ring > ears_ringing:
		ears_ringing = ring
		ears_ringing_max = ring
		_start_ringing()


var blast_shake := 0.0            ## 0..1.5: how hard the view is shaking (decays fast).
var ears_ringing := 0.0           ## Seconds of ringing left.
var ears_ringing_max := 0.0
var _ring_player: AudioStreamPlayer
var _muffle: AudioEffectLowPassFilter
const RING_BUS := "Ringing"


## Ringing ears: a high tone fading out, and everything else muffled (a low-pass on the
## master bus that opens back up as it fades).
func _start_ringing() -> void:
	var master := AudioServer.get_bus_index("Master")
	if _muffle == null:
		_muffle = AudioEffectLowPassFilter.new()
		_muffle.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(master, _muffle)
	if _ring_player == null and ResourceLoader.exists("res://assets/audio/ear_ring.wav"):
		_ring_player = AudioStreamPlayer.new()
		_ring_player.stream = load("res://assets/audio/ear_ring.wav")
		add_child(_ring_player)
	if _ring_player:
		_ring_player.play()


func _blast_tick(delta: float) -> void:
	if blast_shake > 0.0:
		_turn(randf_range(-1.0, 1.0) * blast_shake * 1.6, randf_range(-1.0, 1.0) * blast_shake * 1.2)
		blast_shake = maxf(0.0, blast_shake - delta * 2.5)
	if ears_ringing > 0.0:
		ears_ringing = maxf(0.0, ears_ringing - delta)
		var f := ears_ringing / maxf(ears_ringing_max, 0.01)     # 1 just now .. 0 gone
		if _muffle:
			_muffle.cutoff_hz = lerpf(20000.0, 450.0, pow(f, 0.6))
		if _ring_player:
			_ring_player.volume_db = linear_to_db(maxf(0.001, 0.5 * f))
			if ears_ringing <= 0.0:
				_ring_player.stop()


func _med_note(text: String) -> void:
	if text == "":
		return
	med_notice = text
	med_notice_time = 2.5


## The kit for test levels (no character picked): clothes, two spare magazines,
## painkillers and an IFAK in the pockets, a 1911, a Ka-Bar and an M4.
func _test_kit() -> void:
	for id in ["tshirt", "pants", "boots", "gloves"]:
		var colour := {"tshirt": 3, "pants": 1, "boots": 0, "gloves": 0}[id] as int
		character.equipment.equip(GearInstance.create(id, colour))
	var pockets: Array = character.equipment.get_slot("legs").grids
	pockets[0].place(InvItem.magazine(AmmoDB.get_ammo("45_1_fmj230"), 7), Vector2i.ZERO)
	pockets[1].place(InvItem.magazine(AmmoDB.get_ammo("45_2_jhp230"), 7), Vector2i.ZERO)
	pockets[2].place(InvItem.create("painkillers"), Vector2i.ZERO)
	pockets[3].place(InvItem.create("ifak"), Vector2i.ZERO)
	character.equipment.arm(InvItem.pistol(AmmoDB.get_ammo("45_1_fmj230"), 7, true))
	character.equipment.arm(InvItem.create("kabar"))
	character.equipment.arm(InvItem.rifle(AmmoDB.get_ammo("556_1_m193"), 29, true))
	if MapTypes.test_nvg > 0:
		character.equipment.equip(GearInstance.create("nvg_helmet_%d" % MapTypes.test_nvg))


func _on_died(cause: String) -> void:
	ui_locked = true
	sprinting = false
	aiming = false
	for fa in firearms:
		fa.set_drawn(false)
	knife.view.visible = false
	detonator.set_active(false)
	grenade.drop_live()                 # pin out when you went down: it drops, live
	grenade.set_active(false)
	dynamite.drop_live()                # a lit stick drops, still burning
	dynamite.set_active(false)
	character.start_ragdoll(Vector3.ZERO, Vector3.ZERO, "")
	view = View.THIRD
	pitch = -55.0
	_apply_view()
	player_died.emit(cause)


## Rifle -> pistol -> Ka-Bar (Y). Not mid-reload or mid-swing.
## What you can draw: "rifle" (something in the primary slot), "pistol" (holster),
## "knife" (sheath).
func available_weapons() -> Array[String]:
	var out: Array[String] = []
	var eq := character.equipment
	if eq.get_weapon("primary"):
		out.append("rifle")
	if eq.get_weapon("sidearm"):
		out.append("pistol")
	if eq.get_weapon("melee"):
		out.append("knife")
	if grenade and grenade.count() > 0:
		out.append("grenade")
	if dynamite and dynamite.count() > 0:
		out.append("dynamite")
	if detonator and detonator.has_charges():
		out.append("detonator")
	return out


func switch_weapon(to := "") -> void:
	var avail := available_weapons()
	if to == "":
		if avail.is_empty():
			to = "none"
		else:
			var i := avail.find(active_weapon)
			to = avail[(i + 1) % avail.size()]
	elif to != "none" and not (to in avail):
		return
	# Quick Draw: the sidearm comes out even in the middle of the long gun's reload.
	if to == "pistol" and active_weapon == "rifle" and firearm and firearm.reloading and perks.has("quick_draw"):
		firearm.stop_reload()
	if to == active_weapon or (firearm and firearm.reloading) or (knife and knife.busy() and knife.phase != Knife.Phase.DRAW) or (detonator and detonator.busy()) or (grenade and grenade.busy()) or (dynamite and dynamite.busy()):
		return
	_set_weapon(to)


func _set_weapon(to: String) -> void:
	var prev := active_weapon
	active_weapon = to
	character.take_gun(null)       # (whatever it is, it's put away first)
	for fa in firearms:
		fa.set_drawn(fa.serves == to)
	if knife.active != (to == "knife"):
		knife.set_active(to == "knife")
	if detonator and detonator.active != (to == "detonator"):
		detonator.set_active(to == "detonator")
	if grenade and grenade.active != (to == "grenade"):
		if to == "grenade" and prev != "grenade":
			grenade.after = prev
		grenade.set_active(to == "grenade")
	if dynamite and dynamite.active != (to == "dynamite"):
		if to == "dynamite" and prev != "dynamite":
			dynamite.after = prev
		dynamite.set_active(to == "dynamite")
	var fa := firearm
	if to == "detonator" or to == "grenade" or to == "dynamite":
		character.pose_mode = CharacterModel.PoseMode.KNIFE      # one hand out in front, as with the knife
		character.grip_right = _clacker_grip if to == "detonator" else (_dynamite_grip if to == "dynamite" else _grenade_grip)
	elif to == "none":
		character.pose_mode = CharacterModel.PoseMode.IDLE
	elif (to == "pistol" or to == "rifle") and fa and fa.tp_hold:
		character.pose_mode = CharacterModel.PoseMode.RIFLE if to == "rifle" else CharacterModel.PoseMode.PISTOL
		character.take_gun(fa.tp_hold)
	elif to != "knife":
		character.pose_mode = CharacterModel.PoseMode.IDLE
	else:
		character.pose_mode = CharacterModel.PoseMode.KNIFE
		character.grip_right = _knife_grip
	_apply_view()


## Nearest thing you can use with A (container or mirror), within reach in front of you,
## on your floor.
func interact_target() -> Node3D:
	var special := moves.special_target()
	if special:
		return special
	return look_target()


const INTERACT_REACH := 2.5   ## m from your eyes


## Turn to look straight at a point (yaw and pitch), the camera updated at once.
func look_toward(at: Vector3) -> void:
	var d := at - fp_camera.global_position
	rotation.y = atan2(-d.x, -d.z)
	pitch = clampf(rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length())), -85.0, 85.0)
	_process(0.0)

## What's right under the crosshair, within reach: a door, a container, a body, an item.
## Only what you look straight at, and nothing through a wall. Things with no solid body
## of their own have an Interact zone the same ray finds.
func look_target() -> Node3D:
	var eye := fp_camera.global_position
	var to := eye - fp_camera.global_transform.basis.z * INTERACT_REACH
	var space := get_world_3d().direct_space_state
	var skip := hitbox_rids()
	skip.append(get_rid())
	var q := PhysicsRayQueryParameters3D.create(eye, to, 1 | Hitbox.LAYER | Door.LAYER, skip)
	var hit := space.intersect_ray(q)
	var qa := PhysicsRayQueryParameters3D.create(eye, to, Interact.LAYER)
	qa.collide_with_bodies = false
	qa.collide_with_areas = true
	var zone := space.intersect_ray(qa)
	var wall := INF if hit.is_empty() else eye.distance_to(hit.position)
	if not zone.is_empty() and eye.distance_to(zone.position) <= wall + 0.05:
		var o := Interact.owner_of(zone.collider) as Node3D
		if o and _same_floor(o):
			return o
	if hit.is_empty():
		return null
	var c: Node = hit.collider
	if c is Hitbox:
		# A body is searched by looking at it; a living person isn't an A target here.
		var r: Node = (c as Hitbox).receiver
		if r is Npc and (r as Npc).dead and r.is_in_group("interactable"):
			# Unless he's lying across a crate: the crate under the crosshair comes first
			# (the rest of him can still be searched).
			var under := _container_behind(eye, to)
			return under if under else r as Node3D
		if r and r.has_meta("interact_as") and not (r is Npc and (r as Npc).dead):
			return r.get_meta("interact_as") as Node3D      # the pawnbroker: you trade at his counter
		return null
	var o2 := Interact.owner_of(c) as Node3D
	if o2 and not o2 is Npc and _same_floor(o2):
		return o2
	return null


## A container on the same line of sight once bodies are ignored (walls still count).
func _container_behind(eye: Vector3, to: Vector3) -> Node3D:
	var q := PhysicsRayQueryParameters3D.create(eye, to, 1 | Door.LAYER, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return null
	var o := Interact.owner_of(hit.collider) as Node3D
	return o if o is LootContainer and _same_floor(o) else null


## Same floor only: use points sit 0-1 m above their floor (a door 1.0, a ladder end
## 0.9), so anything on the floor below is at least 1.7 m under your feet.
func _same_floor(node: Node3D) -> bool:
	var at: Vector3 = node.interact_point() if node.has_method("interact_point") else node.global_position
	var dy := at.y - global_position.y
	return dy >= -0.6 and dy <= 2.0


func _move_input() -> Vector2:
	if ui_locked or (keyhole and keyhole.active) or (vitals and (vitals.down_t > 0.0 or vitals.using in ["surgery", "surgical_kit"])):
		return Vector2.ZERO
	return Input.get_vector("move_left", "move_right", "move_forward", "move_back")


## Muzzle climb from a shot; about half settles back on its own.
func add_recoil(pitch_deg: float, yaw_deg: float) -> void:
	_turn(yaw_deg, pitch_deg)
	_recoil_recover += pitch_deg * 0.5


func _turn(yaw_deg: float, pitch_deg: float) -> void:
	if keyhole and keyhole.active:
		keyhole.look(yaw_deg, pitch_deg)     # your eye moves about the keyhole instead
		return
	rotate_y(deg_to_rad(yaw_deg))
	pitch = clampf(pitch + pitch_deg, -85.0, 85.0)


## Touch-screen look (TouchControls): drag in degrees, scaled like the stick.
func touch_look(drag_deg: Vector2) -> void:
	if ui_locked:
		return
	var s := look_scale()
	var inv := -1.0 if Settings.invert_look_y else 1.0
	_turn(-drag_deg.x * s, -drag_deg.y * s * inv)


# ---------------------------------------------------------------- per frame

func _process(delta: float) -> void:
	_night_eyes(delta)
	# Right-stick look with a squared response curve for fine aiming.
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if look.length() > 0.0:
		look = look.normalized() * pow(look.length(), 2.0)
		var speed := look_speed_deg * look_scale() / Engine.time_scale      # (The Zone slows them, not your eye)
		var inv := -1.0 if Settings.invert_look_y else 1.0
		_turn(-look.x * speed * delta, -look.y * speed * delta * inv)

	# Pain makes it hard to hold your aim still.
	if vitals and vitals.felt_pain() > 0.2 and not vitals.dead:
		var p := vitals.felt_pain()
		_turn(sin(Time.get_ticks_msec() * 0.011) * p * 3.0 * delta, cos(Time.get_ticks_msec() * 0.007) * p * 2.0 * delta)
	med_notice_time = maxf(0.0, med_notice_time - delta)
	# D-pad down: tap = weapon light, hold = bullet paths + ballistics readout.
	if _light_hold >= 0.0:
		if Input.is_action_pressed("toggle_light"):
			_light_hold += delta
			if _light_hold >= 0.6:
				Ballistics.debug_enabled = not Ballistics.debug_enabled
				_light_hold = -1.0
		else:
			if (active_weapon == "pistol" or active_weapon == "rifle") and not ui_locked:
				if firearm.has_light():
					firearm.toggle_light()
				else:
					_med_note("No light on this gun")
			_light_hold = -1.0

	# D-pad up with a night vision helmet: tap = meds, hold = flip the goggles down / up.
	if _meds_hold >= 0.0:
		if Input.is_action_pressed("use_meds"):
			_meds_hold += delta
			if _meds_hold >= NVG_HOLD:
				toggle_nvg()
				_meds_hold = -1.0
		else:
			if not ui_locked:
				_med_note(vitals.use_meds())
			_meds_hold = -1.0

	# Y: tap = next weapon (on release), hold = fire selector.
	if Input.is_action_just_pressed("switch_weapon") and not ui_locked:
		_y_hold = 0.0
	if _y_hold >= 0.0:
		if Input.is_action_pressed("switch_weapon"):
			_y_hold += delta
			if _y_hold >= 0.4:
				_y_hold = -1.0
				if (active_weapon == "rifle" or active_weapon == "pistol") and not ui_locked and firearm.toggle_mode() == "":
					switch_weapon()   # one-mode gun: holding Y just switches
		else:
			_y_hold = -1.0
			if not ui_locked:
				switch_weapon()

	if _recoil_recover > 0.0:
		var settle := minf(_recoil_recover, delta * 14.0)
		pitch -= settle
		_recoil_recover -= settle

	var was_aiming := aiming
	# Crouched at a closed door you're looking at, L2 puts your eye to its keyhole instead.
	if Input.is_action_just_pressed("aim") and not ui_locked and keyhole.can_peek(interact_target()):
		keyhole.start(interact_target() as Door)
	aiming = Input.is_action_pressed("aim") and not ui_locked and not keyhole.active
	if aiming != was_aiming:
		if aiming:
			sprinting = false
		_apply_view()

	# Leaning only happens peeking round the edge of cover.
	var lean_target := 0.0
	if cover.active:
		cover.face(delta)
		if cover.side != 0:
			lean_target = cover.lean_for()
	else:
		# What A would snap you to (a few times a second, for the prompt).
		_cover_probe_t -= delta
		if _cover_probe_t <= 0.0:
			_cover_probe_t = 0.15
			var free := ladder == null and not ui_locked and not vault.active
			cover_hint = cover.probe() if free else {}
			vault_hint = vault.probe() if free and Encumbrance.can_sprint(felt_weight()) and vitals.can_sprint() and stamina.can_exert() else {}
	# Crouch: tap B to toggle, or hold it (Settings.toggle_crouch).
	if not Settings.toggle_crouch and not cover.active and moves.slide_t <= 0.0 and vitals.down_t <= 0.0:
		var want := Input.is_action_pressed("crouch") and not ui_locked and not sprinting
		if want != crouching:
			_set_crouch(want)
	lean = move_toward(lean, lean_target, delta * 5.0)

	# Smooth crouch height and eye height.
	var target_eye := EYE_CROUCH if crouching else EYE_STAND
	if ducked:
		target_eye = cover.duck_eye()
	# The body can only crouch so low: behind low cover, sink it the rest of the way
	# (it and its hitboxes stay under the cover's top).
	var sink := -clampf(1.4 - cover.top, 0.0, 0.5) if ducked else 0.0
	_model.position.y = move_toward(_model.position.y, sink, delta * 2.0)
	var eye := lerpf(head.position.y, target_eye, minf(1.0, delta * 10.0))

	# Small head bob in first person while moving on the ground.
	var flat_speed := Vector2(velocity.x, velocity.z).length()
	var bob := Vector3.ZERO
	if is_on_floor() and flat_speed > 0.5:
		_bob_time += delta * flat_speed * 2.2
		bob = Vector3(cos(_bob_time * 0.5) * 0.025, absf(sin(_bob_time * 0.5)) * 0.035, 0.0)
	fp_camera.position = bob

	head.position = Vector3(lean * LEAN_OFFSET, eye, 0.0)
	head.rotation = Vector3(deg_to_rad(pitch), 0.0, deg_to_rad(-lean * LEAN_ROLL_DEG))
	# Preview (gear menu): swing the camera round to face the character.
	var spring_x := 0.0 if preview else SHOULDER_OFFSET * shoulder
	_spring.position.x = lerpf(_spring.position.x, spring_x, minf(1.0, delta * 8.0))
	_spring.rotation.y = lerp_angle(_spring.rotation.y, PI if preview else 0.0, minf(1.0, delta * 8.0))
	_spring.spring_length = lerpf(_spring.spring_length, 1.7 if preview else SPRING_LENGTH, minf(1.0, delta * 8.0))
	if preview:
		_spring.rotation.x = lerpf(_spring.rotation.x, deg_to_rad(pitch) + 0.12, minf(1.0, delta * 8.0))  # cancel head pitch: a level look at yourself
	else:
		_spring.rotation.x = lerpf(_spring.rotation.x, 0.0, minf(1.0, delta * 8.0))

	# Drive the third-person body.
	character.aim_pitch = deg_to_rad(pitch)
	character.move_speed = Vector2(velocity.x, velocity.z).length()
	character.move_velocity = Vector3(velocity.x, 0.0, velocity.z)
	character.crouch = move_toward(character.crouch, 1.0 if crouching else 0.0, delta * 5.0)
	character.climb = move_toward(character.climb, 1.0 if ladder else 0.0, delta * 5.0)
	if vault.active:     # tucked over the top
		character.crouch = move_toward(character.crouch, 0.7, delta * 8.0)
	if ladder:
		character.move_velocity = Vector3.ZERO
		character.move_speed = 0.0

	var gun_drawn := active_weapon == "pistol" or active_weapon == "rifle"
	# Their body holds the gun the way they do: up to aim or fire, a little off the shoulder
	# otherwise, and down at their side in the gear menu.
	if gun_drawn and firearm:
		var firing := firearm._clock - firearm._last_shot < 1.0
		character.readiness = 0.0 if preview else (1.0 if aiming or firing else (0.5 if sprinting else 0.85))
		var rp := firearm.body_reload()
		character.reload_at(rp[0], rp[1])
	else:
		character.readiness = 0.0 if preview else 1.0
	var target_fov := ads_fov() if aiming and gun_drawn and firearm else Settings.fov
	fp_camera.fov = lerpf(fp_camera.fov, target_fov, minf(1.0, delta * 12.0))
	tp_camera.fov = Settings.fov


func _physics_process(delta: float) -> void:
	_exert(delta)
	_blast_tick(delta)
	_place_tick(delta)
	if vault.active:
		vault.step(delta)
		return
	if moves.step(delta):
		return
	var input := _move_input()
	if ladder:
		if cover.active:
			cover.leave()
		_climb_step(input, delta)
		return
	if cover.active:
		if vitals.dead:
			cover.leave()
		elif cover.step(input, aiming, delta):
			sprinting = false
			if not is_on_floor():
				velocity.y -= _gravity * delta
			move_and_slide()
			return
	if input.length() < 0.1:
		sprinting = false

	var kg := felt_weight()
	if sprinting and (not Encumbrance.can_sprint(kg) or not vitals.can_sprint() or not stamina.can_exert()):
		sprinting = false
	var speed := walk_speed
	if crouching:
		speed = crouch_speed * perks.pick("duck_walk", 1.3, 1.0)
	elif sprinting and input.y < 0.0:  # sprint only while moving forward
		speed = sprint_speed * perks.pick("sprinter", 1.15, 1.0)
	elif aiming:
		speed = walk_speed * 0.6
	speed *= Encumbrance.speed_factor(kg) * vitals.speed_factor() * skills.speed_mult() * moves.speed_mult()
	if vitals.using != "":
		speed *= 0.5
	if vitals.dead:
		speed = 0.0

	var dir := (transform.basis * Vector3(input.x, 0.0, input.y))
	var target := dir * speed
	velocity.x = move_toward(velocity.x, target.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target.z, acceleration * delta)
	if not is_on_floor():
		velocity.y -= _gravity * delta
	var before := velocity
	move_and_slide()
	if sprinting:
		moves.tackle(before)
		if perks.has("shoulder_check"):
			_shoulder_check(before)


const SHOULDER_COST := 20.0       ## Stamina to go through a door shoulder first.


## Shoulder Check: sprint into a shut wood door and you go through it. Loud (heard about
## 60 ft off), tiring, and it stings. Not at home or at the shops.
func _shoulder_check(vel: Vector3) -> void:
	var flat := Vector3(vel.x, 0.0, vel.z)
	if flat.length() < walk_speed * 1.2:
		return
	var level := get_parent()
	if level and (level.has_method("stash_grids") or level.has_method("save_shops")):
		return
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var c: Object = hit.get_collider()
		if c == null or not c.has_meta("door"):
			continue
		var door := c.get_meta("door") as Door
		if door == null or door.broken or door.is_open or door.ballistic == "steel_door" or flat.normalized().dot(-hit.get_normal()) < 0.6:
			continue
		stamina.spend(SHOULDER_COST)
		door.break_apart(flat, 1.6)
		velocity = Vector3(vel.x * 0.6, velocity.y, vel.z * 0.6)
		blast_shake = maxf(blast_shake, 0.35)
		vitals.pain = clampf(vitals.pain + 0.12, 0.0, 1.0)
		Ballistics.gunshot.emit(global_position + Vector3(0, 1.2, 0), get_rid(), 0.4)
		return


var _dark_t := 0.0
var _dark := 0.0                  ## 0 lit .. 1 in the dark (Night Eyes, smoothed).
var _dark_goal := 0.0
var _env: Environment
var _lit_here := 1.0                   ## The light where you stand (LightFixture.level_at), every 0.25 s.
var _env_base := 0.0
var _env_exposure := 1.0
var _glare := 0.0
var _glare_goal := 0.0


## Flip the night vision goggles down (on) or up (off), if a night vision helmet is on.
func toggle_nvg() -> bool:
	var g := NightVision.helmet_of(character.equipment)
	if g == null:
		return false
	g.nvg_on = not g.nvg_on
	character.refresh_slot("head")
	_med_note("%s %s" % [NightVision.GENS[g.item.nvg_gen].name, "night vision on" if g.nvg_on else "night vision off"])
	return true


## Night Eyes: when you're standing somewhere dark, the ambient light comes up (your eyes
## getting used to it), and goes back down in the light.
func _night_eyes(delta: float) -> void:
	var owl := perks.has("night_owl")
	var nvg := night_vision != null and night_vision.gen > 0
	if not owl and not perks.has("night_eyes") and not nvg:
		if _env:                         # (a quirk just dropped: eyes back to normal)
			_env.ambient_light_energy = _env_base
			_env.tonemap_exposure = _env_exposure
			_env = null
		return
	_dark_t -= delta
	if _dark_t <= 0.0:
		_dark_t = 0.25
		if _env == null:
			_env = get_world_3d().environment
			_env_base = _env.ambient_light_energy if _env else 0.0
			_env_exposure = _env.tonemap_exposure if _env else 1.0
		var lit := LightFixture.level_at(self, global_position + Vector3(0, 1.4, 0))
		_lit_here = lit
		_dark_goal = 1.0 - smoothstep(0.15, 0.55, lit) if (owl or perks.has("night_eyes")) else 0.0
		_glare_goal = smoothstep(0.6, 1.0, lit) if owl else 0.0
	_dark = move_toward(_dark, _dark_goal, delta * 0.8)
	if _env:
		var nb: Dictionary = night_vision.boost(_lit_here) if night_vision else {ambient = 0.0, exposure = 1.0}
		_env.ambient_light_energy = _env_base + (0.7 if owl else 0.45) * _dark + float(nb.ambient)
		if owl:                          # Night Owl: anywhere bright is washed out
			_glare = move_toward(_glare, _glare_goal, delta * 0.6)
		_env.tonemap_exposure = _env_exposure * (1.0 + 1.6 * _glare) * float(nb.exposure)



## Dressed for It: how far off enemies can make you out, by the light on you (1 = as usual).
func hidden_mult(lit: float) -> float:
	return 0.7 if lit < 0.5 and perks.has("dressed_for_it") and dark_clothes() else 1.0


## Dark on top (the jacket, or the shirt without one) and dark trousers.
func dark_clothes() -> bool:
	var eq := character.equipment
	var top: GearInstance = eq.get_slot("torso_outer") if eq.get_slot("torso_outer") else eq.get_slot("torso_inner")
	var legs: GearInstance = eq.get_slot("legs")
	if top == null or legs == null:
		return false
	return top.color().get_luminance() < 0.28 and legs.color().get_luminance() < 0.28


## Your bullets hitting someone (or a target) train Marksmanship; a shotgun's
## pellets share one hit's worth.
func _on_impact(info: Dictionary) -> void:
	if info.get("shooter") == get_rid() and String(info.get("zone", "")) != "" and not vitals.dead:
		skills.train("marksmanship", 2.0 / maxf(1.0, float((info.ammo as AmmoType).pellets)))
		if firearm and firearm.revolver:
			firearm._rv_hits[info.get("bullet", 0)] = true          # Six for Six


## Stamina and training from moving about.
func _exert(delta: float) -> void:
	var flat := Vector2(velocity.x, velocity.z).length()
	var running := sprinting and flat > walk_speed * 1.05
	stamina.max_value = skills.stamina_max() * (1.0 + 0.01 * perks.scars)
	stamina.winded_until = perks.pick("catch_your_breath", 0.5, 1.0) * Stamina.WINDED_UNTIL
	stamina.drain_k = perks.pick("sprinter", 1.4, 1.0) * (0.5 if run_perks.has("long_legs") else 1.0) * (0.5 if vitals.epi_t > 0.0 else 1.0)
	stamina.update(delta, running, flat > 0.5, skills.stamina_regen_mult() * vitals.regen_mult() * (2.0 if cover.active and perks.has("dug_in") else 1.0))
	moves.second_wind()
	if vitals.dead or flat < 0.5:
		return
	skills.train("agility", (1.0 if running else 0.35) * delta)
	if running:
		skills.train("stamina", delta)
	# A load builds strength: nothing under 10 kg, full rate from 40 kg (real weight).
	skills.train("strength", clampf((carried_weight() - 10.0) / 30.0, 0.0, 1.0) * delta * (1.5 if running else 1.0))


## Get on a ladder (from its foot, or from the top).
func start_climb(l: Ladder, from_top: bool) -> void:
	if ladder or vitals.dead:
		return
	if crouching:
		_set_crouch(false)
	sprinting = false
	ladder = l
	_climb = l.begin(self, from_top)


## Forward climbs, back goes down; off at the top (still pushing forward) or the bottom.
func _climb_step(input: Vector2, delta: float) -> void:
	var dir := 0.0
	if absf(input.y) > 0.3:
		dir = -signf(input.y)
	# Fireman: half as fast again going up, and sliding down.
	var pace := (1.5 if dir > 0.0 else 3.0) if perks.has("fireman") else 1.0
	if vitals.dead or not ladder.step(self, _climb, dir, delta, pace):
		ladder = null
		_climb = {}
		velocity = Vector3.ZERO
	character.climb_rate = dir * Ladder.CLIMB_SPEED * pace if _climb.get("phase", "") == "rungs" else 0.0


# ---------------------------------------------------------------- state

## Look speed multiplier: the look sensitivity, times the aim sensitivity while aiming down sights.
func look_scale() -> float:
	var s := Settings.look_sensitivity * (Settings.aim_sensitivity if aiming else 1.0)
	# Through a magnified scope the same stick throw turns you less, so the picture
	# moves at about the speed it does on the irons.
	if aiming and firearm:
		var mag := view_zoom()
		if mag > ADS_ZOOM:
			s *= ADS_ZOOM / mag
	return s


## How many times bigger things look aimed than with the plain view: ADS_ZOOM on
## irons and red dots; through a magnified scope, its magnification (picture-in-
## picture) or however far the zoom view closes in to fill the screen with its field.
func view_zoom() -> float:
	if firearm == null:
		return ADS_ZOOM
	var mag := float(firearm.sight.get("magnification", 1.0))
	if mag > 1.01 and Settings.scope_mode != "pip":
		return tan(deg_to_rad(Settings.fov) / 2.0) / tan(deg_to_rad(ads_fov()) / 2.0)
	return maxf(ADS_ZOOM, mag)


## Field of view aimed down sights: the normal view magnified ADS_ZOOM times
## (tan of the half-angle divided by 1.5, so things look 1.5x bigger), or by the
## scope's magnification in the "zoom" scope mode, where its field of view fills
## SCOPE_FILL of the screen height (a scope's eyepiece only shows ~20-28 degrees, a
## small circle at true size on a handheld screen).
func ads_fov() -> float:
	var zoom := ADS_ZOOM
	if firearm and Settings.scope_mode != "pip":
		var s: Dictionary = firearm.sight
		# (A low-power scope - the AUG's 1.5x - just zooms like the irons: filling the
		# screen with its field would make it look like a 7x.)
		if float(s.get("magnification", 1.0)) >= 2.0 and float(s.get("fov", 0.0)) > 0.0:
			# The scope's true field of view fills SCOPE_FILL of the screen height: you
			# see exactly what it shows, as big as the Thor's screen allows.
			return rad_to_deg(2.0 * atan(tan(deg_to_rad(float(s.fov)) / 2.0) / SCOPE_FILL))
		zoom = maxf(zoom, float(s.get("magnification", 1.0)))
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(Settings.fov) / 2.0) / zoom))


## Down behind low cover (body `h` tall, lower than a crouch), or back up to a crouch.
func set_duck(on: bool, h := CROUCH_HEIGHT) -> void:
	if on:
		ducked = true
		crouching = true
		_height = h
	else:
		ducked = false
		crouching = false
		_height = STAND_HEIGHT
		if _blocked_above():
			crouching = true
			_height = CROUCH_HEIGHT
	_shape.height = _height
	_collision.position.y = _height / 2.0


## The heights above your feet the AI looks for and aims at.
func target_heights() -> Array:
	var h := cover.target_heights() if cover else []
	if not h.is_empty():
		return h
	var c := 0.6 if crouching else 1.0
	return [1.55 * c, 1.15 * c, 0.6]


func _set_crouch(on: bool) -> void:
	if on and ladder:
		return
	if not on and _blocked_above():
		return  # stay crouched under low ceilings
	crouching = on
	if on:
		sprinting = false
	_height = CROUCH_HEIGHT if on else STAND_HEIGHT
	_shape.height = _height
	_collision.position.y = _height / 2.0


func _blocked_above() -> bool:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * CROUCH_HEIGHT
	var to := global_position + Vector3.UP * (STAND_HEIGHT + 0.05)
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.exclude = [get_rid()]
	return not space.intersect_ray(query).is_empty()


func _marker(parent: Node3D, pos: Vector3) -> Node3D:
	var m := Node3D.new()
	m.position = pos
	parent.add_child(m)
	return m


func _set_layers(node: Node, layer: int) -> void:
	for child in node.get_children():
		if child is VisualInstance3D:
			child.layers = layer
		_set_layers(child, layer)


func effective_view() -> View:
	if preview:
		return View.THIRD
	return View.FIRST if aiming else view


## Gear menu open/close: lock controls and turn the camera to face you.
func set_preview(on: bool) -> void:
	preview = on
	ui_locked = on
	if on:
		sprinting = false
		aiming = false
	_apply_view()


func view_name() -> String:
	return "First person" if effective_view() == View.FIRST else "Third person"


func _apply_view() -> void:
	var first := effective_view() == View.FIRST
	fp_camera.current = first
	tp_camera.current = not first
	view_changed.emit(view_name())
