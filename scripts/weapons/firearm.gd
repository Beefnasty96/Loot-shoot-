class_name Firearm
extends Node
## Runs the gun in one weapon slot (one Firearm for the holster, one for the
## primary): an InvItem (WeaponDB weapon) carrying its own chambered round,
## magazine and attachment tree. Calibre, accuracy, recoil, muzzle velocity
## (barrel length x each load's fps-per-inch), loudness (suppressor), muzzle flash,
## gunshot sound and the weapon light come from WeaponDB.stats(); handling and
## animation (slide or bolt carrier, reload times, zero, poses) from WeaponDB.rig().
## bind() swaps guns (rebuilding the models if it's a different gun); refresh()
## re-reads stats and rebuilds the part models after modding. The Firearm builds
## its own first-person viewmodel and third-person model (attach()).
##
## - Semi: one shot per trigger press. Auto: fires at the gun's rpm while held.
##   Hold Y to flip the selector (guns with more than one mode).
##   Last shot locks the slide / bolt back.
## - Magazines hold one ammo type. D-pad left/right picks the load for your NEXT
##   magazine; the round already chambered stays what it was (like the real thing).
## - X: tap = reload (tactical keeps the chambered round; empty = slide release).
##   Hold = mag check (shows how many rounds are left).
## - Pump guns (rig.anim "pump", the Mossberg 500): after a shot the empty hull stays in
##   the chamber until you let go of the trigger, then it pumps (forend back: the hull
##   flies out; forward: the next shell from the tube). X loads shells one at a time from
##   loose shells in your rig and pockets, your chosen load first; tap fire to stop. The
##   tube is last-in, first-out, so you can top it up with a slug to fire next. A shotshell
##   fires every pellet as its own projectile, spread in the load's pattern.
## - Self-cycling shotguns (rig.autocycle, the Benelli M4): the same tube and loading, but
##   the gas works the bolt: right after each shot it runs back (the hull flies out) and
##   forward (the next shell) on its own, so every pull of the trigger is a shot. The bolt
##   moves, the forend doesn't.
## - Bolt guns (rig.anim "bolt", the Remington 700) work the same way with a bolt: let
##   go of the trigger and your hand goes to the knob, lifts it, pulls it back (out
##   flies the case), pushes it home (the next round off the internal box) and turns it
##   down. X opens the bolt and presses rounds into the box one at a time (any mix; the
##   last one in fires first), then closes it (on the top round, if the chamber's
##   empty: a live round already in there stays, so you can top up to 4 + 1).
##   rig.stripper (the Kar98k, 5): into an empty box with five of one load in a pile, the
##   five go in at once off a stripper clip (rig.stripper_time), then the bolt closes.
## - Lever guns (rig.anim "lever", the Marlin 1894): the same as the pump, but your
##   hand throws the lever down (the bolt runs back, out flies the case, the hammer is
##   cocked) and back up (the next round from the tube). X pushes rounds one at a time
##   through the loading gate on the right.
## - Revolvers (rig.anim "revolver", the Colt Python): every pull turns the cylinder a
##   chamber and fires what's under the hammer (double action); the fired cases stay in
##   their chambers. X swings the cylinder out: with a loaded speedloader in your rig or
##   pockets you punch everything out (live rounds back into your pockets) and drop the
##   six in at once; otherwise just the empties fall out and you thumb in loose rounds one
##   at a time (tap fire to stop). Then it swings shut. .38 Special fits a .357, .44
##   Special a .44 Magnum (the Model 29), and each takes its own speedloaders.
## - Break actions (rig.break_action, the sawed-off double barrel) run on the revolver's
##   code: the two chambers are its "cylinder", a pull fires the next one (mode "both":
##   the two together), and X hinges the barrels down to pull the hulls and drop shells in.
## - A gun with modes "semi" and "pump" (the SPAS-12) is a self-cycling shotgun until you
##   switch it to pump: then it's worked by hand, rig.pump_cycle a stroke.
## - rig.burst: rounds in a burst (3 unless it says: the Vector's is 2).
## - Variable scopes: while aiming, D-pad left/right turn the magnification down/up.
## - Sights are zeroed for the rig's zero load and distance (1911: 25 yd, 230gr ball;
##   M4: 50 yd, M193 - which crosses again near 200 yd). Aimed shots follow real
##   sight geometry; hip fire converges on whatever the crosshair is on.

signal changed
signal shot_fired(ammo: AmmoType)

const SPEED_OF_SOUND_FPS := 1125.0  ## Under this a bullet doesn't crack.
const MIN_SHOT_INTERVAL := 0.09     ## Fastest you can work a semi-auto trigger.
const MAG_CHECK_HOLD := 0.35
const FAN_AFTER := 0.2              ## Fan the Hammer: the trigger held this long after the first shot starts it,
const FAN_INTERVAL := 0.12          ## and then a round this often (about 8 a second),
const FAN_SPREAD := 3.5             ## this many degrees wilder.
const CHARGE_TIME := 0.4            ## Pulling the charging handle / racking.
const MAX_CASINGS := 30
static var FUMBLE := 0.05            ## Butterfingers: the chance of dropping the new magazine.

var player: Player
var slot := "sidearm"                ## Equipment weapon slot this runs.
var serves := "pistol"               ## Player.active_weapon value that draws it.
var rig: Dictionary = WeaponDB.RIG_DEFAULTS
var mode := "semi"                   ## Fire selector.
var viewmodel: Viewmodel             ## First-person arms + gun (built by attach()).
var tp_model: Node3D                 ## Third-person gun.
var tp_hold: GunHold                 ## How the body holds tp_model (CharacterModel.take_gun).
var dust_open := false               ## AR dust cover: opens on the first shot or charge.
var ammo_types: Array[AmmoType] = []
var selected := 0                    ## Preferred load: reloads pick a magazine of this type first.
var gun: InvItem                     ## The weapon item in your holster (null = none).
var stats := {}                      ## WeaponDB.stats(gun)
var sight := {}                      ## WeaponDB.sight(gun): irons or the mounted optic, and where your eye goes
var _filling_saddle := false         ## this load is topping up the side saddle (the tube's full)
var optic_node: Node3D               ## the mounted optic's model in the first-person view (reticle, scope eyepiece)
var light_on := false
var chambered: AmmoType:
	get: return gun.wpn_chamber if gun else null
	set(v):
		if gun:
			gun.wpn_chamber = v
## The magazine in the gun is a real inventory item: reloads swap it with one from
## your rig or pockets (never the backpack), and the old one goes back where the new one was.
var mag_item: InvItem:
	get: return gun.wpn_mag if gun else null
	set(v):
		if gun:
			gun.wpn_mag = v
var mag_ammo: AmmoType:
	get: return mag_item.mag_ammo if mag_item else null
	set(v):
		if mag_item:
			mag_item.mag_ammo = v
var mag_count: int:
	get: return mag_item.mag_count if mag_item else 0
	set(v):
		if mag_item:
			mag_item.mag_count = v
var has_mag: bool:
	get: return mag_item != null
var notice := ""
var notice_time := 0.0
var _incoming: Dictionary = {}       ## {item, grid, pos} chosen when the reload starts
var _outgoing: InvItem
var slide_locked := false
var hammer_down := false
var reloading := false
var reload_progress := 0.0
var mag_check_text := ""
var mag_check_time := 0.0
var bloom := 0.0

var _reload_len := 1.7
var _reload_empty := false
var _reload_stage := 0
var _reload_hold := -1.0
var _last_shot := -10.0
var _tap := 0                        ## 2 = the quick second shot of a pair (Double Tap).
var _mag_shots := 0                  ## Rounds fired since the last reload (Lucky Seven).
var _rv_hits := {}                   ## Bullets from this cylinder that hit someone (Six for Six).
var _rv_time := 1.0                  ## How long the revolver's reload takes, of the usual.
var _blind := Vector3.INF            ## Firing blind out of cover: where the gun is (INF: no).
var _rested := false                 ## This shot comes after 2+ s without one (First Shot Counts).
var _dumped := false                 ## Run dry in one long burst: the next reload is quicker (Mag Dump).
var _still_t := 0.0                  ## Seconds aiming without moving (Hold Your Breath).
var _press_t := -10.0                ## When the trigger last went down.
var fanning := false                 ## Slapping the Python's hammer with the trigger held (Fan the Hammer).
var _clock := 0.0  ## Game time (pauses with the game).
var _cycle := 1.0
var _flash_time := 0.0
var _streams := {}
var _audio: AudioStreamPlayer
var _casings: Array[Node] = []
var _parts: Array[Dictionary] = []   ## Per weapon instance (viewmodel + third person).
var _flash_tex: ImageTexture
var _scene_path := ""
var _fp_parent: Node3D
var _tp_parent: Node3D
var _next_shot := 0.0
var _charge := 1.0                   ## 0..1 through a charging-handle pull (1 = done).
var _shots_in_burst := 0
var pump_gun := false                ## rig.anim "pump" or "bolt": internal magazine, worked by hand.
var slam_fire := false               ## rig.slam_fire (the 1897): hold the trigger and it fires each time the slide closes.
var _slam_armed := false             ## the slide is going forward on a slam-fire stroke
var _slam_ok := false                ## the trigger's been held since a shot (a fresh press doesn't slam-fire)
var bolt_gun := false                ## rig.anim == "bolt": the action is a turn-bolt.
var _stripping := false              ## A bolt gun with rig.stripper: this load goes in as a whole stripper clip.
var lever_gun := false               ## rig.anim == "lever": a lever action (tube magazine, brass cases).
var autocycle := false               ## rig.autocycle: a pump gun whose bolt cycles itself after every shot (not in the SPAS-12's "pump" mode).
var break_action := false            ## rig.break_action: a double barrel, handled as a two-chamber "cylinder" that hinges open.
var spent := false                   ## Pump: a fired hull still in the chamber.
var _pump := 1.0                     ## 0..1 through a pump stroke (1 = done).
var _pump_stage := 0
var _stop_loading := false
var _shell_t := 0.0
var _load_k := 0.0                   ## Pose blend while loading shells.
var _last_hull := Color(0, 0, 0, 0)  ## Colour of the hull in the chamber (for the ejected empty).
var revolver := false                ## rig.anim == "revolver": fires from the cylinder (gun.wpn_mag, its chambers).
var _rv_stage := 0                   ## Revolver reload: 0 opening, 1 out (empties), 2 loading, 3 closing.
var _rv_t := 0.0
var _rv_speed := {}                  ## the speedloader being used ({item, grid}), or empty: loose rounds
var _crane := 0.0                    ## 0 shut .. 1 swung out
var _cyl_angle := 0.0                ## degrees the cylinder has turned (shown), and where it's going
var _cyl_target := 0.0
var _ping: AudioStreamPlayer
var clips_ejected := 0                ## rig.enbloc: empty clips thrown out (the M1 Garand's "ping")


func _ready() -> void:
	ammo_types = AmmoDB.all_for(".45 ACP")
	for key in ["shot_45", "shot_357", "shot_45_supp", "shot_556", "shot_556_supp", "shot_12ga", "shot_9mm", "shot_9mm_supp", "shot_9mm_supp_sub", "shot_762t", "shot_762", "shot_762_supp", "shot_762_supp_sub",
			"shot_44", "shot_50ae", "shot_57", "shot_46", "dry_fire", "mag_out", "mag_in", "slide_release", "casing",
			"charge", "selector", "mag_out_rifle", "mag_in_rifle", "bolt_release", "pump_back", "pump_fwd", "shell_in", "hull",
			"shot_308", "bolt_up", "bolt_back", "bolt_fwd", "bolt_down", "round_in", "scope_click", "garand_ping", "garand_clip_in"]:
		var path := "res://assets/audio/%s.wav" % key
		if ResourceLoader.exists(path):
			_streams[key] = load(path)
	_audio = AudioStreamPlayer.new()
	_audio.max_polyphony = 6
	add_child(_audio)
	_ping = AudioStreamPlayer.new()          # its own player: it rings over the last shot
	add_child(_ping)
	_flash_tex = _make_flash_texture()


## Hook this Firearm up to a weapon slot. Models are built for whatever gun is
## bound (and rebuilt when a different gun goes in).
func attach(p: Player, weapon_slot: String, draws_as: String, fp_parent: Node3D, tp_parent: Node3D) -> void:
	player = p
	slot = weapon_slot
	serves = draws_as
	_fp_parent = fp_parent
	_tp_parent = tp_parent


## The first-person arms for this build: the rig's, or a part's (the pistol-grip stock).
func _arms_path() -> String:
	if gun == null:
		return ""
	for e: Dictionary in WeaponDB.walk(gun):
		var p := WeaponDB.part((e.item as InvItem).def.part_id)
		if p.has("arms"):
			return String(p.arms)
	return String(rig.view.get("arms", "res://assets/viewmodels/arms/arms.glb"))


func _build_models() -> void:
	var path: String = String(gun.def.scene_path) if gun else ""
	var build_key := path + "|" + _arms_path()
	if build_key == _scene_path:
		return
	_scene_path = build_key
	for d in _parts:
		if is_instance_valid(d.flash):
			d.flash.queue_free()
	_parts.clear()
	if viewmodel:
		viewmodel.queue_free()
		viewmodel = null
	if tp_model:
		tp_model.queue_free()
		tp_model = null
	tp_hold = null
	if path == "" or _fp_parent == null:
		return
	var scene := load(path) as PackedScene
	viewmodel = Viewmodel.new()
	viewmodel.player = player
	viewmodel.firearm = self
	viewmodel.weapon_scene = scene
	viewmodel.arms_scene = load(_arms_path()) as PackedScene
	viewmodel.pose = (rig.view as Dictionary).duplicate()
	viewmodel.visible = player != null and player.active_weapon == serves
	_fp_parent.add_child(viewmodel)
	tp_model = scene.instantiate()
	tp_model.visible = viewmodel.visible
	_tp_parent.add_child(tp_model)
	_set_layers(tp_model, Player.PLAYER_MODEL_LAYER)
	register_weapon(viewmodel.weapon, Viewmodel.LAYER)
	register_weapon(tp_model, Player.PLAYER_MODEL_LAYER)


func _set_layers(node: Node, layer: int) -> void:
	for child in node.get_children():
		if child is VisualInstance3D:
			child.layers = layer
		_set_layers(child, layer)


## Work out how the body holds it, once its parts are on (a stock pulled out or swapped).
func _hold_tp() -> void:
	if tp_model == null or gun == null:
		return
	tp_hold = GunHold.make(tp_model, WeaponDB.weapon(gun.def.weapon_id), rig.tp)
	tp_hold.driven = true
	if player and player.character and player.firearm == self and player.character.hold:
		player.character.take_gun(tp_hold)


## How far through a reload the body should look: [0..1 or -1, rounds one at a time].
func body_reload() -> Array:
	if not reloading:
		return [-1.0, 0]
	if pump_gun or revolver:         # a round at a time: down to the pocket and back
		var each := maxf(_shell_step() if pump_gun else float(rig.reload) / _thumbs(), 0.2)
		return [0.1 + 0.8 * fposmod(reload_progress / each, 1.0), 1]
	return [clampf(reload_progress, 0.0, 1.0), 0]


## Show/hide this gun's models (drawn or put away).
func set_drawn(on: bool) -> void:
	if viewmodel:
		viewmodel.visible = on
	if tp_model:
		tp_model.visible = on
	if not on:
		_shots_in_burst = 0


## Called for each model of the gun (first-person and third-person).
func register_weapon(root: Node3D, layer: int) -> void:
	var d := {
		root = root,
		slide = _find(root, ["Slide", "Bolt"]),
		charging = root.find_child("ChargingHandle", true, false),
		dust = root.find_child("DustCover", true, false),
		selector = root.find_child("Selector", true, false),
		forend = root.find_child("Forend", true, false),
		hammer = root.find_child("Hammer", true, false),
		trigger = root.find_child("Trigger", true, false),
		magazine = root.find_child("Magazine", true, false),
		muzzle = root.find_child("Muzzle", true, false),
		port = root.find_child("EjectionPort", true, false),
		shroud = root.find_child("Shroud", true, false),
		crane = root.find_child("Crane", true, false),
		cylinder = root.find_child("Cylinder", true, false),
		lever = root.find_child("Lever", true, false),
	}
	d.lever_rest = d.lever.rotation if d.lever else Vector3.ZERO
	d.cases = []
	if d.cylinder:
		for i in 6:
			var c := (d.cylinder as Node).find_child("Case%d" % i, true, false)
			if c:
				d.cases.append(c)
	d.crane_rest = d.crane.rotation if d.crane else Vector3.ZERO
	d.cyl_rest = d.cylinder.rotation if d.cylinder else Vector3.ZERO
	d.slide_rot_rest = d.slide.rotation if d.slide else Vector3.ZERO
	d.shroud_rest = d.shroud.position if d.shroud else Vector3.ZERO
	d.slide_rest = d.slide.position if d.slide else Vector3.ZERO
	d.trigger_rest = d.trigger.position if d.trigger else Vector3.ZERO
	d.mag_rest = d.magazine.position if d.magazine else Vector3.ZERO
	# A gun whose magazines differ in length (the Glock's 10 and 13): one model piece each.
	d.mag_models = {}
	if d.magazine:
		for id: String in rig.get("mag_models", {}):
			var piece := d.magazine.find_child(String(rig.mag_models[id]), true, false) as Node3D
			if piece:
				d.mag_models[id] = piece
	d.hammer_rest = d.hammer.rotation if d.hammer else Vector3.ZERO
	d.charging_rest = d.charging.position if d.charging else Vector3.ZERO
	d.forend_rest = d.forend.position if d.forend else Vector3.ZERO
	d.dust_rest = d.dust.rotation if d.dust else Vector3.ZERO
	d.selector_rest = d.selector.rotation if d.selector else Vector3.ZERO
	# Muzzle flash: a star sprite + a brief light.
	var flash := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * float(rig.flash)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = _flash_tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad.material = m
	flash.mesh = quad
	flash.layers = layer
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flash.visible = false
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.75, 0.4)
	light.light_energy = 2.5
	light.omni_range = 5.0
	light.visible = false
	if d.muzzle:
		d.muzzle.add_child(flash)
		d.muzzle.add_child(light)
		flash.position = Vector3(0, 0, -0.03)
	d.flash = flash
	d.light = light
	d.layer = layer
	d.beam = null
	_parts.append(d)
	_assemble(d)
	if gun:
		sight = WeaponDB.sight(gun)
		_apply_sight()


func _find(root: Node, names: Array) -> Node3D:
	for n: String in names:
		var f := root.find_child(n, true, false) as Node3D
		if f:
			return f
	return null


func current_ammo_name() -> String:
	return chambered.display_name if chambered else "empty"


func next_ammo() -> AmmoType:
	return ammo_types[selected]


## Put a gun in your hand (or null). Stops any reload.
func bind(item: InvItem) -> void:
	gun = item
	rig = WeaponDB.rig(gun.def.weapon_id) if gun else WeaponDB.RIG_DEFAULTS
	var modes: Array = WeaponDB.weapon(gun.def.weapon_id).get("modes", ["semi"]) if gun else ["semi"]
	if not (mode in modes):
		mode = modes[0]
	pump_gun = String(rig.anim) in ["pump", "bolt", "lever"]
	bolt_gun = String(rig.anim) == "bolt"
	lever_gun = String(rig.anim) == "lever"
	autocycle = _gas_on()
	slam_fire = can_slam()
	revolver = String(rig.anim) == "revolver"
	break_action = revolver and bool(rig.get("break_action", false))
	_crane = 0.0
	_build_models()
	dust_open = false
	_charge = 1.0
	_pump = 1.0
	spent = false
	reloading = false
	_stripping = false
	slide_locked = not pump_gun and not revolver and gun != null and gun.wpn_chamber == null and (gun.wpn_mag == null or gun.wpn_mag.mag_count == 0)
	hammer_down = false
	refresh()


## Hold the trigger and it fires as the slide closes: the 1897 by its build, any other
## pump shotgun with the Slam Fire perk (not a bolt, a lever or a gas gun).
func can_slam() -> bool:
	if bool(rig.get("slam_fire", false)):
		return true
	return String(rig.anim) == "pump" and not autocycle and player != null and player.perks.has("slam_fire_all")


## Re-read stats and rebuild part models (after modding the gun).
func refresh() -> void:
	if gun and _fp_parent and _scene_path != String(gun.def.scene_path) + "|" + _arms_path():
		_build_models()          # a part that changes the hands (rebuilds the models; parts go on below)
	stats = WeaponDB.stats(gun) if gun else {}
	if gun and stats.caliber != "":
		ammo_types = AmmoDB.all_fitting(stats.caliber)
		selected = clampi(selected, 0, ammo_types.size() - 1)
	sight = WeaponDB.sight(gun) if gun else {}
	optic_node = null
	for d in _parts:
		_assemble(d)
	_hold_tp()
	_apply_sight()
	_update_saddle()
	changed.emit()


## The aimed pose puts your eye where the sight wants it: behind the irons, on a red
## dot's axis, or at a scope's eye relief.
func _apply_sight() -> void:
	if viewmodel == null or sight.is_empty():
		return
	# The poses can change with the parts (a folding stock pulled out to the shoulder).
	var vp := WeaponDB.view_pose(gun)
	for k: String in vp:
		if k != "arms":
			viewmodel.pose[k] = vp[k]
	viewmodel.pose.aim = -(sight.eye as Vector3)


func _assemble(d: Dictionary) -> void:
	if gun == null:
		return
	var built := WeaponDB.assemble(gun, d.root, d.layer)
	var muzzle: Node3D = built.muzzle
	if muzzle and muzzle != d.muzzle:
		d.flash.reparent(muzzle, false)
		d.light.reparent(muzzle, false)
		d.muzzle = muzzle
	d.beam = built.light
	if d.layer == Viewmodel.LAYER and built.optic:
		optic_node = built.optic


func velocity_factor(ammo: AmmoType) -> float:
	return ammo.velocity_factor(stats.get("barrel_in", ammo.reference_barrel_in))


func has_light() -> bool:
	return not stats.get("light", {}).is_empty()


func toggle_light() -> void:
	if has_light():
		light_on = not light_on
		_play("dry_fire")


## The gun's weight is counted with your equipment now (Equipment.weapons).
func carried_weight() -> float:
	return 0.0


## Loaded magazines you can reach for (rig and pockets).
func spare_mags() -> Array:
	var out: Array = []
	for grid: InvGrid in player.character.equipment.grids(false):
		for e in grid.entries:
			var it: InvItem = e.item
			if it.def.is_mag() and gun and WeaponDB.accepts(gun, "magazine", it) and it.mag_count > 0:
				out.append({item = it, grid = grid, pos = e.pos})
	return out


func spare_count(ammo: AmmoType) -> int:
	var n := 0
	for m in spare_mags():
		if (m.item as InvItem).mag_ammo == ammo:
			n += 1
	return n


func _best_mag() -> Dictionary:
	var best := {}
	var best_score := -1
	for m in spare_mags():
		var it: InvItem = m.item
		var score := it.mag_count + (100 if it.mag_ammo == next_ammo() else 0)
		if score > best_score:
			best_score = score
			best = m
	return best


func _notify(text: String) -> void:
	notice = text
	notice_time = 2.5


func _process(delta: float) -> void:
	if player == null:
		return
	_clock += delta
	var now := _clock
	bloom = maxf(0.0, bloom - delta * 2.5 * player.perks.pick("settle_down", 1.5, 1.0))
	if mag_check_time > 0.0:
		mag_check_time -= delta

	if not player.can_act() or player.active_weapon != serves:
		_shots_in_burst = 0
		_still_t = 0.0
		fanning = false
		_animate(delta)
		return
	_still_t = _still_t + delta if player.aiming and Vector2(player.velocity.x, player.velocity.z).length() < 0.2 else 0.0
	if Input.is_action_just_pressed("fire"):
		_press_t = now
	# Fan the Hammer: a revolver at the hip, trigger held past the first shot.
	fanning = revolver and not break_action and not player.aiming and not reloading and Input.is_action_pressed("fire") and now - _press_t > FAN_AFTER \
		and player.perks.has("fan_the_hammer")
	if fanning:
		_try_fire(now, true)
	if mode == "auto" or mode == "burst":
		if Input.is_action_pressed("fire"):
			if Input.is_action_just_pressed("fire"):
				_next_shot = maxf(_next_shot, now)
			# Catch up within the frame so the rate is the gun's, not the frame rate's.
			# (3-round burst: up to three per pull; let go early and it stops.)
			while now >= _next_shot and Input.is_action_pressed("fire") and (mode == "auto" or _shots_in_burst < int(rig.get("burst", 3))):
				if not _try_fire(now, true):
					break
				_next_shot += shot_interval()
				if now - _next_shot > 0.2:
					_next_shot = now
		else:
			_shots_in_burst = 0
	elif Input.is_action_just_pressed("fire"):
		_shots_in_burst = 0
		if (pump_gun or revolver) and reloading:
			_stop_loading = true          # tap fire to stop loading shells
		else:
			_try_fire(now)
	# New York Reload: run a long gun dry with the trigger still held and the sidearm's out.
	if serves == "rifle" and player.perks.has("new_york_reload") and not reloading and not has_rounds() and now - _last_shot > 0.12 \
			and now - _last_shot < 0.6 and Input.is_action_pressed("fire") and player.sidearm_fa.has_rounds():
		player.switch_weapon("pistol")
		return
	# Pump guns work the action when you let go of the trigger. A slam-fire gun (the 1897)
	# works it with the trigger still held, and fires as the slide closes.
	var held := Input.is_action_pressed("fire")
	if pump_gun and spent and _pump >= 1.0 and not reloading and (not held or (slam_fire and _slam_ok and now - _last_shot > 0.12)):
		pump()
	if slam_fire and _slam_armed and _pump >= 1.0:
		_slam_armed = false
		if held and not reloading and _slam_ok and chambered != null:
			_try_fire(now, true)
	if not held:
		_slam_ok = false
	if notice_time > 0.0:
		notice_time -= delta
	if Input.is_action_just_pressed("ammo_next"):
		if not zoom_scope(1):
			_cycle_preferred(1)
	if Input.is_action_just_pressed("ammo_prev"):
		if not zoom_scope(-1):
			_cycle_preferred(-1)

	# Tap X to reload, hold to check the magazine.
	if Input.is_action_just_pressed("reload"):
		_reload_hold = 0.0
	if _reload_hold >= 0.0:
		if Input.is_action_pressed("reload"):
			_reload_hold += delta
			if _reload_hold >= MAG_CHECK_HOLD:
				_mag_check()
				_reload_hold = -1.0
		else:
			_reload_hold = -1.0
			_start_reload()

	if reloading:
		if pump_gun:
			_update_shells(delta)
		elif revolver:
			_update_revolver(delta)
		else:
			_update_reload(delta)
	_animate(delta)


# ------------------------------------------------------------------ firing

## Seconds between rounds while the trigger's held (Greased Bolt: 15% quicker).
func shot_interval() -> float:
	return 60.0 / maxf(1.0, float(WeaponDB.weapon(gun.def.weapon_id).get("rpm", 600)) * player.perks.pick("greased_bolt", 1.15, 1.0))


## Returns true if a round went off.
func _try_fire(now: float, auto := false) -> bool:
	if reloading or _charge < 1.0 or _pump < 1.0 or (not auto and now - _last_shot < MIN_SHOT_INTERVAL):
		return false
	_blind = player.moves.blind_from()
	if viewmodel and not viewmodel.can_fire() and player.effective_view() == Player.View.FIRST and _blind == Vector3.INF:
		return false
	if player.sprinting and not player.perks.has("run_and_gun"):
		return false
	if gun == null:
		return false
	var no := quirk_refuses()
	if no != "":
		if not auto or _shots_in_burst == 0:
			_play("dry_fire")
		_notify(no)
		return false
	if not stats.working:
		if not auto or _shots_in_burst == 0:
			_play("dry_fire")
		_notify("It won't fire: no %s." % ", ".join(stats.missing))
		return false
	if revolver:
		return _fire_revolver(now)
	if chambered == null or slide_locked or hammer_down or spent:
		if not hammer_down:
			_play("dry_fire")
		hammer_down = true
		return false
	_count_shot(now, auto)
	_shots_in_burst += 1
	dust_open = true
	if auto and _shots_in_burst % PerkMoves.ROCK_ROUNDS == 0 and float(stats.get("loudness", 1.0)) >= 1.0:
		player.moves.rock_and_roll()
	var ammo := chambered
	_last_hull = ammo.hull_color
	_shoot(ammo)
	if pump_gun:
		chambered = null
		spent = true                     # the hull stays in until you pump (or the gas does it)
	elif has_mag and mag_count > 0:
		chambered = mag_ammo
		mag_count -= 1
	else:
		chambered = null
		slide_locked = true
		_dumped = auto and _shots_in_burst >= 8
		if rig.get("enbloc", false) and has_mag:
			_eject_clip()
	_cycle = 0.0
	_flash_time = 0.06 if pump_gun else 0.045
	if not pump_gun:
		_eject_casing()
	shot_fired.emit(ammo)
	changed.emit()
	if autocycle:
		pump(true)
	return true


func _count_shot(now: float, auto: bool) -> void:
	_rested = now - _last_shot >= 2.0
	_tap = 2 if not auto and _tap == 1 and now - _last_shot <= 0.45 else 1
	_last_shot = now
	if player and player.character:
		player.character.kick(float(stats.get("recoil", 1.0)))
	_mag_shots += 1
	if slam_fire:
		_slam_ok = true          # trigger still held from here: the next stroke slam-fires


## Why a quirk won't let you use this gun ("" = it's fine).
func quirk_refuses() -> String:
	if player.perks.has("cowboy") and String(sight.get("kind", "irons")) == "optic":
		return "A cowboy doesn't need an optic. Take it off."
	if player.perks.has("loud_and_proud") and float(stats.get("loudness", 1.0)) < 1.0:
		return "Loud and proud: take the suppressor off."
	return ""


## What perks do to the kick of this shot.
func _perk_kick() -> float:
	var pk := player.perks
	var k := 1.0
	if pk.has("braced") and (player.cover.active or (player.crouching and Vector2(player.velocity.x, player.velocity.z).length() < 0.3)):
		k *= 0.85
	if pk.has("double_tap") and _tap == 2:
		k *= 0.6
	if pk.has("burst_discipline") and mode != "semi" and _shots_in_burst <= 5:
		k *= 0.7
	if pk.has("glass_cannon"):
		k *= 0.75
	if pk.has("wood_and_steel") and gun and gun.def.weapon_id in PerkDB.WOOD_GUNS:
		k *= 0.9
	if pk.has("bullet_hose") and gun and String(WeaponDB.weapon(gun.def.weapon_id).get("kind", "")) == "smg":
		k *= 0.85
	if pk.has("lean_into_it") and mode == "auto" and _shots_in_burst > 5:
		k *= 0.6
	return k


## Can this gun fire right now (Drawn dry, it's worth a pistol: New York Reload)?
func has_rounds() -> bool:
	return gun != null and (chambered != null or (has_mag and mag_count > 0))


## While aiming through a variable scope: one step of magnification up (+1) or down
## (-1). Returns false (and does nothing) otherwise, so the D-pad picks loads as usual.
func zoom_scope(step: int) -> bool:
	if gun == null or player == null or not player.aiming or not sight.has("zoom"):
		return false
	var opt: InvItem = sight.get("item")
	var z: Vector2 = sight.zoom
	var powers := WeaponDB.zoom_steps(z)
	var now := float(sight.magnification)
	var i := 0
	for k in powers.size():
		if absf(powers[k] - now) < absf(powers[i] - now):
			i = k
	var j := clampi(i + step, 0, powers.size() - 1)
	if j != i and opt:
		opt.set_meta("power", powers[j])
		sight = WeaponDB.sight(gun)
		_play("scope_click")
		changed.emit()
	_notify("Scope: %.1fx" % float(sight.magnification))
	return true


## Does the gas work the action? A self-loader (rig.autocycle), unless it's switched to
## "pump" (the SPAS-12).
func _gas_on() -> bool:
	return pump_gun and bool(rig.get("autocycle", false)) and mode != "pump"


## One stroke of the action, seconds: rig.cycle, or rig.pump_cycle when a gun that can
## do both is being pumped by hand.
func _cycle_time() -> float:
	if pump_gun and mode == "pump" and rig.has("pump_cycle"):
		return float(rig.pump_cycle)
	return float(rig.cycle)


## Flip the fire selector (hold Y). Returns the new mode, or "" if the gun has one mode.
func toggle_mode() -> String:
	if gun == null:
		return ""
	var modes: Array = WeaponDB.weapon(gun.def.weapon_id).get("modes", ["semi"])
	if modes.size() < 2:
		return ""
	mode = modes[(modes.find(mode) + 1) % modes.size()]
	autocycle = _gas_on()
	slam_fire = can_slam()
	_play("selector")
	_notify("Selector: %s" % mode.to_upper())
	changed.emit()
	return mode


func _shoot(ammo: AmmoType) -> void:
	var fp := player.effective_view() == Player.View.FIRST
	var cam: Camera3D = player.fp_camera if fp else player.tp_camera
	var muzzle := _active_part().get("muzzle") as Node3D
	var origin := muzzle.global_position if muzzle else cam.global_position
	var cam_pos := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var dir: Vector3
	if fp and player.aiming:
		# Real sight geometry: aim at the sight line at the zero distance, then add
		# the barrel's upward angle that makes the zero load cross there.
		var zero_m := float(rig.zero_m)
		var zero_ammo := AmmoDB.get_ammo(String(rig.zero_ammo))
		var target := cam_pos + fwd * zero_m
		dir = (target - origin).normalized()
		var zero_v := zero_ammo.muzzle_ms() * velocity_factor(zero_ammo)
		var zero_angle := 0.5 * Ballistics.GRAVITY * zero_m / (zero_v * zero_v)
		dir = dir.rotated(cam.global_transform.basis.x, zero_angle)
	else:
		var space := player.get_world_3d().direct_space_state
		var own := player.hitbox_rids()
		own.append(player.get_rid())
		var q := PhysicsRayQueryParameters3D.create(cam_pos, cam_pos + fwd * 300.0, 1 | 4, own)
		var hit := space.intersect_ray(q)
		var target: Vector3 = hit.position if not hit.is_empty() else cam_pos + fwd * 300.0
		dir = (target - origin).normalized()
	if _blind != Vector3.INF:
		origin = _blind                  # held out of cover, pointed roughly where you're looking
		dir = fwd
	dir = _apply_spread(dir)
	if player.aiming:
		player.moves.roll_t = 0.0         # On a Roll: that was the shot
	# Last Round: the last one out of a pistol hits harder (PerkMoves.hit_mult).
	var last := serves == "pistol" and player.perks.has("last_round") \
		and (mag_item.shells.is_empty() if revolver else (not has_mag or mag_count == 0))
	# Through a suppressor a subsonic load has no crack: it's quieter still (the can's
	# loudness_sub, and its "_sub" sound if there is one).
	var subsonic_can := float(stats.loudness) < 1.0 and ammo.muzzle_fps * velocity_factor(ammo) < SPEED_OF_SOUND_FPS
	var loudness := float(stats.get("loudness_sub", stats.loudness)) if subsonic_can else float(stats.loudness)
	if loudness < 1.0:
		loudness *= player.perks.pick("whisper_quiet", 0.75, 1.0)
	# Bad Bulb: a light going out to a suppressed shot is just a bulb dying.
	if player.perks.has("bad_bulb") and float(stats.loudness) < 1.0 and _aimed_at_light(origin, dir):
		loudness = 0.02
	# Every pellet of a shotshell flies on its own, spread round the aim point in the
	# load's pattern. Shot-to-shot velocity spread opens groups vertically at range.
	for i in ammo.pellets:
		var vf := velocity_factor(ammo)
		if ammo.vel_sd_fps > 0.0:
			vf *= 1.0 + randfn(0.0, ammo.vel_sd_fps) / ammo.muzzle_fps
		var pd := pellet_dir(dir, ammo.pattern_moa * player.perks.pick("choked_up", 0.75, 1.0)) if ammo.pellets > 1 else dir
		var b := Ballistics.fire(origin, pd, ammo, player.get_rid(), vf, player.hitbox_rids(), loudness, i == 0)
		# Last Call: the last three out of a magazine burn.
		b.tracer = player.perks.has("last_call") and not pump_gun and not revolver and mag_count <= 2
		if last:
			player.moves.mark_hot(b)

	# Recoil from the momentum of the bullet (or the whole shot charge) (+P loads kick
	# harder). A rifle's stock and weight keep each kick small, but in auto it adds up
	# (and drifts right-handed: up and right).
	var momentum := ammo.payload_kg() * ammo.muzzle_ms() * velocity_factor(ammo)
	var kick := momentum * float(rig.recoil_k) * (1.12 if ammo.plus_p else 1.0) * float(stats.recoil) / _handling()
	kick *= _perk_kick()
	var yaw := randf_range(-0.3, 0.3) * kick
	if _shots_in_burst > 1:
		kick *= float(rig.auto_climb)
		yaw += kick * 0.18
	player.add_recoil(kick, -yaw)
	if viewmodel:
		viewmodel.kick(momentum * float(rig.view_kick) * float(stats.recoil))
	bloom = minf(bloom + float(rig.bloom) * float(stats.recoil) / _handling(), 2.5)
	if player.get("skills"):
		player.skills.train("marksmanship", 0.15)
	var snd := String(stats.sound) if stats.sound != "" else "shot_45"
	if subsonic_can and _streams.has(snd + "_sub"):
		snd += "_sub"
	_play(snd)


## Will this shot hit a light first?
func _aimed_at_light(origin: Vector3, dir: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * 60.0, 1 | Hitbox.LAYER | Door.LAYER, [player.get_rid()])
	var ex := player.hitbox_rids()
	ex.append(player.get_rid())
	q.exclude = ex
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and (hit.collider as Object).has_meta("light_fixture")


## One pellet's direction: round `dir` in a pattern `pattern_moa` across (that circle
## holds about 90% of the pellets; denser in the middle, like a real pattern).
static func pellet_dir(dir: Vector3, pattern_moa: float) -> Vector3:
	var R := deg_to_rad(pattern_moa / 60.0) / 2.0
	var sd := R / 2.146                   # Rayleigh: 90% inside R
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
	var up := side.cross(dir).normalized()
	var off := Vector2(randfn(0.0, sd), randfn(0.0, sd)).limit_length(R * 1.6)
	return (dir + side * tan(off.x) + up * tan(off.y)).normalized()


func spread_degrees() -> float:
	# Mechanical accuracy of the gun combined with the load's own dispersion.
	var ammo_moa := chambered.dispersion_moa if chambered else 0.0
	var moa := sqrt(pow(float(stats.get("moa", 3.0)), 2.0) + ammo_moa * ammo_moa)
	var s := moa / 60.0 * 0.5
	if player.perks.has("lucky_seven") and _mag_shots == 7:
		return 0.0
	var pk := player.perks
	if player.aiming and ((_rested and pk.has("first_shot")) or player.moves.roll_t > 0.0):
		return s + (player.vitals.shake() * 2.5 if player.vitals else 0.0)      # only the gun's own accuracy (and your wounds)
	if player.aiming:
		var hold := float(rig.sight_hold) / _handling()
		if String(sight.get("kind", "irons")) == "irons":
			hold *= pk.pick("peep_sight", 0.7, 1.0)
		s += hold
		if sight.get("kind", "irons") == "none":
			s += 0.8      # no rear sight or optic: only the front post to point with
		if player.get("stamina") and not pk.has("steady_lungs"):
			s += player.stamina.breathless() * 0.3      # out of breath: the sights won't settle
	else:
		s += float(rig.get("hip_spread", 1.6)) / _handling() * pk.pick("hip_shooter", 0.65, 1.0) * pk.pick("tunnel_vision", 2.0, 1.0)
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	var moving := clampf(speed / 3.2, 0.0, 1.5) * (0.5 if player.aiming else 1.0) * pk.pick("walking_fire", 0.5, 1.0)
	if serves == "pistol" and pk.has("pistolero"):
		moving = 0.0
	s += moving
	if player.crouching:
		s *= 0.8
	if player.aiming:
		s *= pk.pick("tunnel_vision", 0.8, 1.0)
		if _still_t >= 1.5 and pk.has("hold_your_breath"):
			s *= 0.5
		if player.moves.engaged == 1 and pk.has("showdown"):
			s *= 0.7
		if player.moves.last_man():
			s *= 0.8
	s *= pk.pick("hothead", 1.1, 1.0)
	if player.vitals:
		s += player.vitals.shake() * 2.5     # hurt arms, pain, blood loss
		if player.perks.has("nerves_of_steel"):
			s *= 1.0 - 0.5 * player.vitals.battered()
	if player.sprinting:
		s += 2.0                             # Run and Gun: on the move, from the hip
	if _blind != Vector3.INF:
		s += 4.0
	if player.perks.has("lucky_seven") and _mag_shots == 13:
		s += 6.0
	if fanning:
		s += FAN_SPREAD
	return s + bloom


## Your Marksmanship: recoil, aim spread and reload times are divided by this (1 .. 1.3).
func _handling() -> float:
	return float(player.skills.handling_mult()) if player and player.get("skills") else 1.0


## Reload times are divided by this: your Marksmanship, and a quirk or two.
func _reload_k() -> float:
	var k := _handling()
	if player and player.run_perks.has("speed_reload"):
		k *= 1.6                 # Zombies: the Speed Reload machine
	if player and player.moves.coming_t > 0.0:
		k *= 1.4                 # Keep It Coming
	if player and player.perks.has("pack_rat"):
		k *= 0.9
	if player and player.perks.has("butterfingers"):
		k *= 1.3
	if player and player.perks.has("cowboy") and gun and gun.def.weapon_id in ["python", "marlin1894"]:
		var hat: GearInstance = player.character.equipment.get_slot("head")
		if hat and hat.item.id in ["cowboy_hat", "outlaw_hat"]:
			k *= 1.4
	return k


## The same for thumbing in loose rounds (Nimble Thumbs: 30% faster again).
func _thumbs() -> float:
	return _reload_k() * (player.perks.pick("nimble_thumbs", 1.3, 1.0) if player else 1.0)


func _apply_spread(dir: Vector3) -> Vector3:
	var max_deg := spread_degrees()
	var axis := dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
	axis = axis.rotated(dir, randf() * TAU)
	# sqrt for an even spread across the cone's area.
	return dir.rotated(axis, deg_to_rad(sqrt(randf()) * max_deg)).normalized()


# ------------------------------------------------------------------ reloading

## D-pad left/right: step through the loads you're actually carrying in magazines.
func _cycle_preferred(step: int) -> void:
	for i in ammo_types.size():
		selected = (selected + step + ammo_types.size()) % ammo_types.size()
		if (shell_count(ammo_types[selected]) if pump_gun else spare_count(ammo_types[selected])) > 0:
			break
	changed.emit()


## Pump guns: loose shells of this load in your rig and pockets.
func shell_count(ammo: AmmoType) -> int:
	var n := 0
	for e in _shell_stacks():
		if (e.item as InvItem).def.ammo_id == ammo.id:
			n += (e.item as InvItem).count
	return n


func _shell_stacks() -> Array:
	var out: Array = []
	if player == null or gun == null:
		return out
	for grid: InvGrid in player.character.equipment.grids(false):
		for e in grid.entries:
			var it: InvItem = e.item
			if it.def.is_ammo() and AmmoDB.fits(String(stats.get("caliber", "")), it.def.caliber):
				out.append({item = it, grid = grid})
	return out


## The stack the next shell comes from: your chosen load if you have it, else whatever you have most of.
func _next_shell_stack() -> Dictionary:
	var best := {}
	var best_score := -1
	for e in _shell_stacks():
		var it: InvItem = e.item
		var score: int = it.count + (1000 if it.def.ammo_id == next_ammo().id else 0)
		if score > best_score:
			best_score = score
			best = e
	return best


## Work the pump: back (out goes the hull, or a live shell), forward (the next shell from the tube).
func pump(by_gas := false) -> void:
	if not pump_gun or _pump < 1.0 or gun == null:
		return
	_pump = 0.0
	_pump_stage = 0
	_slam_armed = slam_fire and _slam_ok and Input.is_action_pressed("fire")
	if player:
		player.sprinting = false
	if lever_gun:
		_play("bolt_back")
	elif not bolt_gun and not by_gas:
		_play("pump_back")


## Bolt cycle timeline (fractions of rig.cycle): hand to the knob, lift, back (the
## case flies out at the end of the stroke), forward (picks up the next round), down,
## hand back to the grip.
const BOLT_T := {reach = 0.12, lift = 0.24, back = 0.46, fwd = 0.72, down = 0.86}


func _advance_pump(delta: float) -> void:
	if _pump >= 1.0:
		return
	var was := _pump
	var quick := player.perks.pick("mad_minute", 1.25, 1.0) if player and (bolt_gun or lever_gun) else 1.0
	_pump = minf(1.0, _pump + delta * quick / _cycle_time())
	var eject_at := BOLT_T.back if bolt_gun else 0.4
	var feed_at := (BOLT_T.back + BOLT_T.fwd) / 2.0 if bolt_gun else 0.55
	if bolt_gun:
		if was < BOLT_T.reach and _pump >= BOLT_T.reach:
			_play("bolt_up")
		if was < BOLT_T.lift and _pump >= BOLT_T.lift:
			_play("bolt_back")
		if was < BOLT_T.fwd and _pump >= BOLT_T.fwd:
			_play("bolt_down")
	if _pump_stage == 0 and _pump >= eject_at:
		_pump_stage = 1
		if spent:
			spent = false
			_eject_casing(_hulls())
		elif chambered != null:
			# Worked with a live round in: it flies out with the empties.
			chambered = null
			_eject_casing(_hulls())
		changed.emit()
	if _pump_stage == 1 and _pump >= feed_at:
		_pump_stage = 2
		if has_mag and mag_count > 0 and chambered == null:
			chambered = mag_item.tube_pop()
		hammer_down = false
		if not autocycle or reloading:
			_play("bolt_fwd" if bolt_gun or lever_gun else "pump_fwd")
		changed.emit()


## Bolt guns: how far the bolt is turned up (0..1) and run back (m) now.
func bolt_pose() -> Vector2:
	if not bolt_gun:
		return Vector2.ZERO
	if reloading:
		var open := clampf(_load_k * 1.6, 0.0, 1.0)
		return Vector2(minf(1.0, open * 2.0), float(rig.travel) * smoothstep(0.4, 1.0, open))
	var k := _pump
	var T := BOLT_T
	if k >= 1.0 or k < T.reach:
		return Vector2.ZERO
	if k < T.lift:
		return Vector2(smoothstep(T.reach, T.lift, k), 0.0)
	if k < T.back:
		return Vector2(1.0, float(rig.travel) * smoothstep(T.lift, T.back, k))
	if k < T.fwd:
		return Vector2(1.0, float(rig.travel) * (1.0 - smoothstep(T.back, T.fwd, k)))
	if k < T.down:
		return Vector2(1.0 - smoothstep(T.fwd, T.down, k), 0.0)
	return Vector2.ZERO


## Bolt guns: where the right hand should be, as an offset (gun space, m) from where
## it rests on the grip; zero when it's on the grip. It goes to the knob, follows it
## through the cycle (or sits on it with the bolt open while loading), and comes back.
func bolt_hand_offset() -> Vector3:
	if lever_gun and rig.has("lever_pin") and rig.has("grip_hand"):
		# The fingers ride the lever loop down and back up.
		var pin: Vector3 = rig.lever_pin
		var r: Vector3 = (rig.grip_hand as Vector3) - pin
		var ang := deg_to_rad(float(rig.get("lever_deg", 48.0)) * _pump_k())
		return (r.rotated(Vector3(1, 0, 0), ang) - r) * 0.8
	if not bolt_gun or not rig.has("knob"):
		return Vector3.ZERO
	var k := 1.0
	if reloading:
		k = smoothstep(0.0, 0.5, _load_k)
	elif _pump >= 1.0:
		k = 0.0
	elif _pump < BOLT_T.reach:
		k = smoothstep(0.0, BOLT_T.reach, _pump)
	elif _pump > BOLT_T.down:
		k = 1.0 - smoothstep(BOLT_T.down, 1.0, _pump)
	if k <= 0.0:
		return Vector3.ZERO
	var bp := bolt_pose()
	var knob: Vector3 = (rig.knob as Vector3).rotated(Vector3(0, 0, 1), deg_to_rad(float(rig.get("bolt_lift", 60.0)) * bp.x))
	knob.z += bp.y
	return (knob - (rig.grip_hand as Vector3)) * k


## How far the forend (and the left hand on it) is back, m.
func forend_offset() -> float:
	return float(rig.travel) * _pump_k() if pump_gun and not autocycle and not lever_gun else 0.0


## Shotguns throw out plastic hulls; rifles (bolt, lever) brass cases.
func _hulls() -> bool:
	return not bolt_gun and not lever_gun


func _pump_k() -> float:
	if _pump >= 1.0:
		return 0.0
	if _pump < 0.4:
		return smoothstep(0.0, 0.4, _pump)
	if _pump < 0.55:
		return 1.0
	return 1.0 - smoothstep(0.55, 1.0, _pump)


## X on a pump gun: load shells into the tube one at a time (or pump, if the tube is
## full and the chamber empty).
## The side saddle on the receiver, if there is one (it carries shells on the gun).
func saddle() -> InvItem:
	return gun.mods.get("side_saddle") if gun and gun.mods.has("side_saddle") else null


func saddle_room() -> int:
	var sd := saddle()
	return int(WeaponDB.part(sd.def.part_id).get("capacity", 0)) - sd.shells.size() if sd else 0


## Shells to load the tube from: the side saddle's, or loose ones in your rig and pockets.
func _have_shells() -> bool:
	return (saddle() != null and not saddle().shells.is_empty()) or not _next_shell_stack().is_empty()


func _start_shells() -> void:
	if reloading or gun == null or not has_mag:
		return
	_filling_saddle = false
	if mag_item.tube_full() and saddle_room() > 0 and not _next_shell_stack().is_empty():
		_filling_saddle = true          # tube's full: top up the side saddle from your pockets
	elif mag_item.tube_full() or not _have_shells():
		if (chambered == null or spent) and mag_count > 0:
			pump()
		elif mag_item.tube_full():
			var extra := ""
			if saddle():
				extra = " So is the side saddle." if saddle_room() <= 0 else " No loose shells for the side saddle."
			_notify(("The magazine is full." if bolt_gun else "The tube is full.") + extra)
		else:
			_notify("No %s %s in your rig or pockets." % [stats.caliber, "rounds" if not _hulls() else "shells"])
		return
	if bolt_gun:
		# Open the bolt: a fired case flies out. A live round stays put (you press the
		# rounds in past it), so you can top up to 4 + 1.
		if spent:
			spent = false
			_eject_casing(false)
		_pump = 1.0
		_play("bolt_up")
	# rig.stripper (the Kar98k): into an empty box, five of one load go in at once off a
	# stripper clip, thumbed down from the clip guide; otherwise a round at a time.
	var clip_n := int(rig.get("stripper", 0))
	var stack := _next_shell_stack()
	_stripping = bolt_gun and clip_n > 0 and mag_item.shells.is_empty() and not stack.is_empty() \
			and (stack.item as InvItem).count >= clip_n
	reloading = true
	_stop_loading = false
	reload_progress = 0.0
	_shell_t = -float(rig.reload_empty) / _reload_k()      # turn the gun over, first shell to the port
	if player:
		player.sprinting = false


## Seconds per shell: off the side saddle (right by the loading port) is quicker.
func _shell_step() -> float:
	if not _filling_saddle and saddle() and not saddle().shells.is_empty():
		return float(rig.reload) * 0.7 / _thumbs()
	return float(rig.reload) / _thumbs()


## One loose shell out of your rig or pockets.
func _take_loose() -> AmmoType:
	var e := _next_shell_stack()
	if e.is_empty():
		return null
	var it: InvItem = e.item
	it.count -= 1
	if it.count <= 0:
		(e.grid as InvGrid).remove(it)
	return AmmoDB.get_ammo(it.def.ammo_id)


func _update_shells(delta: float) -> void:
	_shell_t += delta
	reload_progress += delta
	var step := _shell_step() if not _stripping else float(rig.get("stripper_time", 1.4)) / _thumbs() * player.perks.pick("clip_fed", 0.65, 1.0)
	if _shell_t < step:
		return
	_shell_t -= step
	if _stripping:
		# A whole clip: thumb the five down into the box, the clip comes away.
		_stripping = false
		for i in int(rig.stripper):
			if mag_item.tube_full():
				break
			var r := _take_loose()
			if r == null:
				break
			mag_item.tube_push(r)
		_play("round_in")
		changed.emit()
		reloading = false
		_mag_shots = 0
		_pump = BOLT_T.back
		_pump_stage = 1
		changed.emit()
		return
	if _filling_saddle:
		if saddle_room() > 0:
			var a := _take_loose()
			if a:
				saddle().shells.append(a)
				_play("shell_in")
				_update_saddle()
				changed.emit()
		if _stop_loading or saddle_room() <= 0 or _next_shell_stack().is_empty():
			reloading = false
			_filling_saddle = false
			changed.emit()
		return
	if not mag_item.tube_full():
		var sd := saddle()
		var a: AmmoType = sd.shells.pop_back() if sd and not sd.shells.is_empty() else _take_loose()
		if a:
			mag_item.tube_push(a)
			_play("round_in" if not _hulls() else "shell_in")
			_update_saddle()
			changed.emit()
	if _stop_loading or mag_item.tube_full() or not _have_shells():
		reloading = false
		_mag_shots = 0
		if bolt_gun:
			# Close the bolt from fully back: it picks up the top round on the way home.
			_pump = BOLT_T.back
			_pump_stage = 1
		elif (chambered == null or spent) and mag_count > 0:
			pump()
		changed.emit()


## Show the shells in the side saddle (in their hull colours), on every model of the gun.
func _update_saddle() -> void:
	var sd := saddle()
	for d in _parts:
		var root: Node = d.root
		if root == null or not is_instance_valid(root):
			continue
		var model := root.find_child("Part_saddle_m500", true, false)
		if model == null:
			continue
		for i in 6:
			var sh := model.find_child("Shell%d" % i, true, false) as Node3D
			if sh == null:
				continue
			sh.visible = sd != null and i < sd.shells.size()
			if sh.visible:
				var hull := sh.find_child("Hull%d" % i, true, false) as MeshInstance3D
				if hull:
					var m := StandardMaterial3D.new()
					m.albedo_color = sd.shells[i].hull_color
					m.roughness = 0.6
					hull.material_override = m


func _start_reload() -> void:
	if pump_gun:
		_start_shells()
		return
	if revolver:
		_start_revolver()
		return
	if reloading or gun == null:
		return
	var best := _best_mag()
	if best.is_empty():
		_notify("No loaded magazines in your rig or pockets.")
		return
	var incoming: InvItem = best.item
	var enbloc: bool = rig.get("enbloc", false)
	var have := mag_count + (1 if enbloc and chambered != null else 0)
	if has_mag and have >= incoming.mag_count and mag_ammo == incoming.mag_ammo and chambered != null:
		return  # nothing better to swap to
	_incoming = best
	reloading = true
	reload_progress = 0.0
	_reload_stage = 0
	_reload_empty = chambered == null
	_reload_len = (float(rig.reload_empty) if _reload_empty and not player.perks.has("mag_juggler") else float(rig.reload)) / _reload_k()
	if not _reload_empty:
		_reload_len *= player.perks.pick("topped_off", 0.75, 1.0)
	if _dumped:
		_reload_len *= player.perks.pick("mag_dump", 0.7, 1.0)
	_dumped = false
	if incoming.def.mag_capacity >= 30:
		_reload_len *= player.perks.pick("big_mags", 0.8, 1.0)
	if serves == "pistol":
		_reload_len *= player.perks.pick("quick_hands", 0.75, 1.0)
	if enbloc:
		# An en-bloc clip: pull the op rod back (the round in the chamber flies out: you
		# catch it), press the clip latch (a part-used clip pops out), thumb a full one in
		# and the bolt slams home on its first round. Quicker into an empty, locked-open gun.
		_reload_len = (float(rig.reload) if has_mag else float(rig.reload_empty)) / _reload_k() * player.perks.pick("clip_fed", 0.65, 1.0)
		if chambered != null:
			_pocket_rounds([chambered])
			chambered = null
		_reload_empty = true
		slide_locked = true
	player.sprinting = false
	if player.get("skills"):
		player.skills.train("marksmanship", 0.8)


## Drop what you're doing mid-reload (Quick Draw). The old magazine goes back in if the
## new one isn't seated yet; if it is, the gun's ready to go. A tube keeps what's in it.
func stop_reload() -> void:
	if not reloading:
		return
	reloading = false
	reload_progress = 0.0
	if pump_gun:
		_filling_saddle = false
		if bolt_gun:
			_pump = BOLT_T.back
			_pump_stage = 1
		elif (chambered == null or spent) and mag_count > 0:
			pump()
	elif revolver:
		_rv_stage = 3
	else:
		if _reload_stage == 2:
			mag_item = _outgoing
		elif _reload_stage == 3 and chambered == null and mag_count > 0:
			chambered = mag_ammo
			mag_count -= 1
			slide_locked = false
			hammer_down = false
		_outgoing = null
		_incoming = {}
	changed.emit()


func _update_reload(delta: float) -> void:
	reload_progress += delta / _reload_len
	var p := reload_progress
	if _reload_stage == 0 and p >= 0.15:
		_reload_stage = 1
		if not (rig.get("enbloc", false) and not has_mag):      # (an empty Garand has nothing to take out)
			_play("mag_out_rifle" if rig.anim == "rifle" and _streams.has("mag_out_rifle") else "mag_out")
	if _reload_stage == 1 and p >= 0.32:
		_reload_stage = 2
		_outgoing = mag_item
		mag_item = null
		changed.emit()
	if _reload_stage == 2 and p >= 0.62:
		_reload_stage = 3
		var grid: InvGrid = _incoming.grid
		var incoming: InvItem = _incoming.item
		grid.remove(incoming)
		if player.perks.has("butterfingers") and randf() < FUMBLE:
			# It slips through your fingers: on the floor, and you start again.
			WorldItem.spawn(incoming, player.global_position - player.global_transform.basis.z * 0.4 + Vector3.UP, player.get_parent())
			if _outgoing:
				grid.place(_outgoing, _incoming.pos)
			_outgoing = null
			_incoming = {}
			reloading = false
			reload_progress = 0.0
			_notify("Butterfingers! The magazine's on the floor.")
			changed.emit()
			return
		mag_item = incoming
		_mag_shots = 0
		# The old magazine goes back where the new one came from (or anywhere it fits).
		if _outgoing:
			if not grid.place(_outgoing, _incoming.pos):
				var stored := false
				for g: InvGrid in player.character.equipment.grids():
					if g.auto_place(_outgoing):
						stored = true
						break
				if not stored:
					_notify("No room for the empty magazine: dropped it.")
		_outgoing = null
		_incoming = {}
		if rig.get("enbloc", false) and _streams.has("garand_clip_in"):
			_play("garand_clip_in")
		else:
			_play("mag_in_rifle" if rig.anim == "rifle" and _streams.has("mag_in_rifle") else "mag_in")
		changed.emit()
	if _reload_stage == 3 and _reload_empty and p >= 0.78:
		_reload_stage = 4
		chambered = mag_ammo
		mag_count -= 1
		slide_locked = false
		hammer_down = false
		_cycle = 0.6
		_play("bolt_release" if rig.anim == "rifle" and _streams.has("bolt_release") else "slide_release")
		changed.emit()
	if p >= 1.0:
		reloading = false
		if chambered == null and mag_count > 0:  # dry-fired with a full mag: rack it
			charge()
		hammer_down = false
		changed.emit()


## Pull the charging handle (rifle) / rack the slide: chambers a round from the magazine.
func charge() -> void:
	_charge = 0.0
	dust_open = true
	_play("charge" if _streams.has("charge") else "slide_release")
	if chambered == null and has_mag and mag_count > 0:
		chambered = mag_ammo
		mag_count -= 1
		slide_locked = false
	changed.emit()


func _mag_check() -> void:
	if revolver and has_mag:
		var empty := mag_item.def.mag_capacity - mag_item.shells.size() - mag_item.fired
		var names: Array[String] = []
		for i in range(mag_item.shells.size() - 1, -1, -1):
			names.append(mag_item.shells[i].short_name)
		mag_check_text = "Cylinder: %d live, %d fired, %d empty\n%s" % [mag_item.shells.size(), mag_item.fired, empty,
			("Next: " + ", ".join(names)) if not names.is_empty() else "Nothing to fire"]
		mag_check_time = 2.5
		changed.emit()
		return
	if pump_gun and has_mag:
		var names: Array[String] = []
		for i in range(mag_item.shells.size() - 1, -1, -1):
			names.append(mag_item.shells[i].short_name)
		mag_check_text = "%s: %d/%d  %s\nChamber: %s" % ["Magazine" if bolt_gun else "Tube", mag_count, mag_item.def.mag_capacity,
			("(next: " + ", ".join(names) + ")") if not names.is_empty() else "empty",
			("empty hull" if _hulls() else "empty case") if spent else current_ammo_name()]
		mag_check_time = 2.5
		changed.emit()
		return
	var ammo_name := mag_ammo.display_name if has_mag else ""
	var desc := "empty"
	if has_mag:
		var cap := float(mag_item.def.mag_capacity)
		if mag_count >= mag_item.def.mag_capacity:
			desc = "full (%d)" % mag_count
		elif mag_count >= cap * 0.65:
			desc = "most of it (%d)" % mag_count
		elif mag_count >= cap * 0.35:
			desc = "about half (%d)" % mag_count
		elif mag_count >= 1:
			desc = "nearly empty (%d)" % mag_count
	mag_check_text = "Mag: %s  %s\nChamber: %s" % [desc, ammo_name, current_ammo_name()]
	mag_check_time = 2.5
	changed.emit()


# ------------------------------------------------------------------ revolver

## One pull of a double-action revolver: the cylinder turns a chamber and the hammer falls
## on whatever is under it - a live round fires, an empty or a fired case just clicks.
func _fire_revolver(now: float) -> bool:
	if now - _last_shot < (FAN_INTERVAL if fanning else float(rig.get("da_interval", 0.3))):
		return false
	_count_shot(now, false)
	_cyl_target += float(rig.get("cyl_step", -60.0))
	if not has_mag or mag_item.shells.is_empty():
		_play("dry_fire")
		_cycle = 0.0
		return false
	var ammo := mag_item.tube_pop()
	mag_item.fired += 1
	_shots_in_burst += 1
	_shoot(ammo)
	if mode == "both" and not mag_item.shells.is_empty():
		# Both triggers at once: the other barrel goes with it.
		var other := mag_item.tube_pop()
		mag_item.fired += 1
		_shoot(other)
	_cycle = 0.0
	_flash_time = 0.07
	shot_fired.emit(ammo)
	changed.emit()
	return true


## Speedloaders in your rig and pockets with rounds in them that fit this gun.
func speedloaders() -> Array:
	var out: Array = []
	if player == null or gun == null:
		return out
	for grid: InvGrid in player.character.equipment.grids(false):
		for e in grid.entries:
			var it: InvItem = e.item
			if it.def.mag_family.begins_with("speedloader") and not it.shells.is_empty() and AmmoDB.fits(String(stats.caliber), it.def.caliber) \
					and not break_action:
				out.append({item = it, grid = grid})
	return out


func _best_speedloader() -> Dictionary:
	var best := {}
	var score := -1
	for e in speedloaders():
		var it: InvItem = e.item
		var sc := it.shells.size() * 10 + (5 if it.shells.back() == next_ammo() else 0)
		if sc > score:
			score = sc
			best = e
	return best


func _start_revolver() -> void:
	if reloading or gun == null or not has_mag:
		return
	var cyl := mag_item
	var sl := _best_speedloader()
	# A speedloader only helps if it brings more than the live rounds you'd dump.
	if not sl.is_empty() and (sl.item as InvItem).shells.size() <= cyl.shells.size():
		sl = {}
	if sl.is_empty() and cyl.fired == 0 and (cyl.tube_full() or _next_shell_stack().is_empty()):
		if cyl.tube_full():
			_notify("Both barrels are loaded." if break_action else "The cylinder's full.")
		elif break_action:
			_notify("No %s shells in your rig or pockets." % stats.caliber)
		else:
			_notify("No %s rounds or speedloaders in your rig or pockets." % stats.caliber)
		return
	_rv_speed = sl
	_rv_time = 0.5 if player and player.perks.has("six_for_six") and _rv_hits.size() >= 6 else 1.0
	_rv_hits.clear()
	_rv_stage = 0
	_rv_t = 0.0
	_shell_t = 0.0
	_stop_loading = false
	reloading = true
	reload_progress = 0.0
	if player:
		player.sprinting = false
	_play("mag_out")


func _update_revolver(delta: float) -> void:
	_rv_t += delta
	reload_progress += delta
	var cyl := mag_item
	match _rv_stage:
		0:   # swinging out
			if _rv_t >= 0.35 * _rv_time:
				_rv_stage = 1
				_rv_t = 0.0
		1:   # thumb on the ejector rod: out they come
			if _rv_t >= float(rig.reload_empty) * 0.5 / _reload_k() * _rv_time:
				var dump := not _rv_speed.is_empty()
				for i in cyl.fired:
					_drop_case()
				cyl.fired = 0
				if dump and not cyl.shells.is_empty():
					_pocket_rounds(cyl.shells.duplicate())
					for i in cyl.shells.size():
						_drop_case()
					cyl.shells.clear()
				cyl._tube_sync()
				_rv_stage = 2
				_rv_t = 0.0
				_shell_t = 0.0
				changed.emit()
		2:   # loading
			if not _rv_speed.is_empty():
				if _rv_t >= float(rig.get("speed_time", 0.7)) * _rv_time:
					var sl: InvItem = _rv_speed.item
					while not sl.shells.is_empty() and not cyl.tube_full():
						cyl.tube_push(sl.shells.pop_front())
					sl._tube_sync()
					_play("mag_in")
					_rv_stage = 3
					_rv_t = 0.0
					changed.emit()
			else:
				_shell_t += delta
				if _shell_t >= float(rig.reload) / _thumbs() * _rv_time:
					_shell_t -= float(rig.reload) / _thumbs() * _rv_time
					if not cyl.tube_full():
						var a := _take_loose()
						if a:
							cyl.tube_push(a)
							_play("round_in")
							changed.emit()
				if _stop_loading or cyl.tube_full() or _next_shell_stack().is_empty():
					_rv_stage = 3
					_rv_t = 0.0
		3:   # swing it shut
			if _rv_t >= 0.3 * _rv_time:
				reloading = false
				_mag_shots = 0
				_play("slide_release")
				changed.emit()


## Live rounds punched out with the empties go back into your rig or pockets (a stack per load).
func _pocket_rounds(list: Array) -> void:
	var counts := {}
	for a: AmmoType in list:
		counts[a.id] = int(counts.get(a.id, 0)) + 1
	var lost := 0
	for id: String in counts:
		var it := InvItem.rounds(id, counts[id])
		var placed := false
		for g: InvGrid in player.character.equipment.grids():
			if g.auto_place(it):
				placed = true
				break
		if not placed:
			lost += int(counts[id])
	if lost > 0:
		_notify("No room for %d live rounds: they fell on the floor." % lost)


## An empty case falling out of the swung-out cylinder.
func _drop_case() -> void:
	_eject_casing(break_action, true)


# ------------------------------------------------------------------ animation + effects

func _active_part() -> Dictionary:
	if _parts.is_empty():
		return {}
	var fp := player.effective_view() == Player.View.FIRST
	return _parts[0] if fp or _parts.size() < 2 else _parts[1]


func reload_pose() -> float:
	if pump_gun or revolver:
		return _load_k
	if not reloading:
		return 0.0
	var p := reload_progress
	if p < 0.15:
		return smoothstep(0.0, 0.15, p)
	if p > 0.85:
		return 1.0 - smoothstep(0.85, 1.0, p)
	return 1.0


func _animate(delta: float) -> void:
	_advance_pump(delta)
	_load_k = move_toward(_load_k, 1.0 if ((pump_gun or revolver) and reloading) else 0.0, delta * 5.0)
	if revolver:
		_crane = move_toward(_crane, 1.0 if (reloading and _rv_stage < 3) else 0.0, delta / 0.3)
		_cyl_angle = move_toward(_cyl_angle, _cyl_target, delta * 900.0)
	_cycle = minf(1.0, _cycle + delta / _cycle_time())
	_charge = minf(1.0, _charge + delta / CHARGE_TIME)
	# Charging handle: pulled back over the first 45%, rides home with the bolt.
	var charge_k := 0.0
	if _charge < 1.0:
		charge_k = smoothstep(0.0, 0.45, _charge) if _charge < 0.45 else 1.0 - smoothstep(0.6, 0.8, _charge)
	# Slide: snaps back in the first third of the cycle, returns in the rest; locks back when empty.
	var slide_k := 0.0
	if slide_locked:
		slide_k = 1.0 if _cycle >= 0.33 else _cycle / 0.33
	elif _cycle < 0.33:
		slide_k = _cycle / 0.33
	elif _cycle < 1.0:
		slide_k = 1.0 - (_cycle - 0.33) / 0.67
	# Open bolt (the MAC-10): it rests back, cocked, and runs forward to fire - the
	# cycle the other way round - and stays forward when empty until it's charged.
	var open_k := 1.0 - slide_k
	if _charge < 1.0:
		open_k = smoothstep(0.0, 0.45, _charge)
	slide_k = maxf(slide_k, charge_k)
	if rig.get("open_bolt", false):
		slide_k = open_k
	var mag_off := 0.0
	var mag_visible := true
	if reloading:
		var p := reload_progress
		if p >= 0.15 and p < 0.32:
			mag_off = smoothstep(0.15, 0.32, p) * float(rig.mag_drop)
		elif p >= 0.32 and p < 0.45:
			mag_visible = false
		elif p >= 0.45 and p < 0.62:
			mag_off = (1.0 - smoothstep(0.45, 0.62, p)) * float(rig.mag_drop)
	_flash_time -= delta
	var trigger_back := Input.is_action_pressed("fire") and not reloading
	var active := _active_part()
	var bp := bolt_pose()
	for d in _parts:
		if bolt_gun:
			if d.slide:
				d.slide.position = d.slide_rest + Vector3(0, 0, bp.y)
				d.slide.rotation = d.slide_rot_rest + Vector3(0, 0, deg_to_rad(float(rig.get("bolt_lift", 60.0)) * bp.x))
			if d.get("shroud"):
				(d.shroud as Node3D).position = d.shroud_rest + Vector3(0, 0, bp.y)
		elif lever_gun:
			# Lever down: the bolt runs back with it (and cocks the hammer); up: home.
			var lk := _pump_k()
			if d.slide:
				d.slide.position = d.slide_rest + Vector3(0, 0, float(rig.travel) * lk)
			if d.lever:
				d.lever.rotation = d.lever_rest + Vector3(deg_to_rad(float(rig.get("lever_deg", 48.0)) * lk), 0, 0)
		elif pump_gun:
			var back := Vector3(0, 0, forend_offset())
			if d.slide:
				# A self-cycling gun: only the bolt moves (the forend stays).
				d.slide.position = d.slide_rest + (Vector3(0, 0, float(rig.travel) * _pump_k()) if autocycle else back)
			if d.forend:
				d.forend.position = d.forend_rest + back
		elif d.slide:
			d.slide.position = d.slide_rest + Vector3(0, 0, float(rig.travel) * slide_k)
		if d.charging:
			d.charging.position = d.charging_rest + Vector3(0, 0, float(rig.travel) * 0.85 * charge_k)
		if d.dust:
			var target := deg_to_rad(-105.0) if dust_open else 0.0
			d.dust.rotation.z = move_toward(d.dust.rotation.z, d.dust_rest.z + target, delta * 30.0)
		if d.selector:
			var angles: Dictionary = rig.get("selector_angles", {"safe": 0.0, "semi": 90.0, "burst": 135.0, "auto": 180.0})
			var ang := float(angles.get(mode, 90.0))
			d.selector.rotation = d.selector_rest + Vector3(deg_to_rad(ang), 0, 0)
		if revolver:
			# Double action: the hammer rides back as the trigger's pulled and snaps down on the shot.
			var cock := 0.0
			if _cycle < 0.15:
				cock = 1.0 - _cycle / 0.15
			elif trigger_back and not reloading:
				cock = 0.35
			if d.hammer:
				d.hammer.rotation = d.hammer_rest + Vector3(deg_to_rad(float(rig.get("hammer_cock", 40.0)) * cock), 0, 0)
			if d.get("crane"):
				var ck := smoothstep(0.0, 1.0, _crane)
				var open := deg_to_rad(float(rig.get("crane_deg", 78.0)) * ck)
				# A revolver's crane swings out about the bore; a break action's barrels hinge down.
				d.crane.rotation = d.crane_rest + (Vector3(open, 0, 0) if break_action else Vector3(0, 0, open))
			if d.get("cylinder"):
				d.cylinder.rotation = d.cyl_rest + Vector3(0, 0, deg_to_rad(_cyl_angle))
			var held := 0
			if mag_item:
				held = mag_item.shells.size() + mag_item.fired
			for i in (d.cases as Array).size():
				(d.cases[i] as Node3D).visible = i < held
		elif d.hammer and (lever_gun or slam_fire):
			# Down from the shot until the bolt pushes it back as the lever goes down.
			var fell := spent and _pump >= 1.0
			d.hammer.rotation = d.hammer_rest + Vector3(deg_to_rad(-38.0) if fell or hammer_down else 0.0, 0, 0)
		elif d.hammer:
			var down := hammer_down or (_cycle < 0.15 and not slide_locked)
			d.hammer.rotation = d.hammer_rest + Vector3(deg_to_rad(-38.0) if down else 0.0, 0, 0)
		if d.trigger:
			d.trigger.position = d.trigger_rest + Vector3(0, 0, 0.003 if trigger_back else 0.0)
		if d.magazine:
			d.magazine.position = d.mag_rest + (rig.mag_axis as Vector3) * mag_off
			d.magazine.visible = mag_visible and (has_mag or mag_off > 0.0)
			if not (d.mag_models as Dictionary).is_empty():
				var mi: InvItem = mag_item if mag_item else _outgoing      # (the one dropping out, mid-reload)
				var cur: String = mi.def.id if mi else ""
				if not d.mag_models.has(cur):
					cur = (d.mag_models.keys() as Array)[0]
				for id: String in d.mag_models:
					(d.mag_models[id] as Node3D).visible = id == cur
		var flashing: bool = _flash_time > 0.0 and d == active and stats.get("flash", true)
		d.flash.visible = flashing
		d.light.visible = flashing
		if d.get("beam"):
			(d.beam as Node3D).visible = light_on and d == active
		if d.flash.visible:
			d.flash.rotation.z = randf() * TAU
			d.flash.scale = Vector3.ONE * randf_range(0.8, 1.3) * sqrt(float(stats.get("flash_scale", 1.0)))
			(d.light as OmniLight3D).light_energy = 2.5 * float(stats.get("flash_scale", 1.0))


func _play(key: String) -> void:
	if not _streams.has(key):
		return
	_audio.stream = _streams[key]
	_audio.pitch_scale = randf_range(0.96, 1.04)
	_audio.play()


func _eject_casing(hull := false, drop := false) -> void:
	var port := _active_part().get("port") as Node3D
	if port == null:
		return
	var body := RigidBody3D.new()
	body.collision_layer = 8
	body.collision_mask = 1
	body.mass = 0.012
	body.continuous_cd = true
	body.contact_monitor = true
	body.max_contacts_reported = 1
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	var csize: Vector2 = rig.casing
	shape.radius = csize.x
	shape.height = csize.y
	cs.shape = shape
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = csize.x
	mesh.bottom_radius = csize.x
	mesh.height = csize.y
	mesh.radial_segments = 6
	mesh.rings = 1
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.85, 0.65, 0.25)
	brass.metallic = 0.6
	brass.roughness = 0.35
	if hull:
		# A plastic shotshell hull (the load's colour) with its brass head.
		var hc: Color = _last_hull
		brass.albedo_color = hc if hc.a > 0.0 else Color(0.7, 0.1, 0.1)
		brass.metallic = 0.0
		brass.roughness = 0.6
		var head := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = csize.x * 1.04
		hm.bottom_radius = csize.x * 1.08
		hm.height = csize.y * 0.25
		hm.radial_segments = 6
		hm.rings = 1
		var hmat := StandardMaterial3D.new()
		hmat.albedo_color = Color(0.85, 0.65, 0.25)
		hmat.metallic = 0.6
		hmat.roughness = 0.35
		hm.material = hmat
		head.mesh = hm
		head.position.y = -csize.y * 0.375
		head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(head)
	mesh.material = brass
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mi)
	var host: Node = get_tree().current_scene if get_tree().current_scene else get_tree().root
	host.add_child(body)
	var cam_basis := player.fp_camera.global_transform.basis
	body.global_transform = Transform3D(Basis(cam_basis.z, PI / 2.0) * cam_basis, port.global_position)
	body.linear_velocity = cam_basis.x * randf_range(1.8, 2.6) + cam_basis.y * randf_range(1.4, 2.0) \
		+ cam_basis.z * 0.4 + player.velocity
	if drop:          # out of a revolver's cylinder: they fall, with a little scatter
		body.linear_velocity = Vector3(randf_range(-0.4, 0.4), randf_range(-1.5, -0.5), randf_range(-0.4, 0.4)) + player.velocity
	body.angular_velocity = Vector3(randf_range(-20, 20), randf_range(-20, 20), randf_range(-20, 20))
	var tinkled := [false]
	body.body_entered.connect(func(_b):
		var key := "hull" if hull and _streams.has("hull") else "casing"
		if not tinkled[0] and _streams.has(key):
			tinkled[0] = true
			var s := AudioStreamPlayer3D.new()
			s.stream = _streams[key]
			s.unit_size = 3.0
			s.pitch_scale = randf_range(0.9, 1.15)
			body.add_child(s)
			s.play())
	_casings.append(body)
	if _casings.size() > MAX_CASINGS:
		var old: Node = _casings.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	# (A weak reference: at 1,100 rpm the oldest casings are gone before their timers run.)
	var ref: WeakRef = weakref(body)
	get_tree().create_timer(8.0).timeout.connect(func():
		var b: Node = ref.get_ref()
		if b:
			_casings.erase(b)
			b.queue_free())


## M1 Garand (rig.enbloc): after the last round the follower throws the empty en-bloc
## clip up out of the action with its "ping"; the bolt stays open for the next clip.
func _eject_clip() -> void:
	mag_item = null
	clips_ejected += 1
	if _streams.has("garand_ping"):
		_ping.stream = _streams["garand_ping"]
		_ping.pitch_scale = randf_range(0.97, 1.03)
		_ping.play()
	var port := _active_part().get("port") as Node3D
	var scene_path := String(rig.get("clip_scene", ""))
	if port == null or scene_path == "" or not ResourceLoader.exists(scene_path):
		return
	var body := RigidBody3D.new()
	body.collision_layer = 8
	body.collision_mask = 1
	body.mass = 0.02
	body.continuous_cd = true
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.024, 0.057, 0.059)
	cs.shape = shape
	body.add_child(cs)
	var model: Node3D = (load(scene_path) as PackedScene).instantiate()
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(model)
	var host: Node = get_tree().current_scene if get_tree().current_scene else get_tree().root
	host.add_child(body)
	var cam_basis := player.fp_camera.global_transform.basis
	body.global_transform = Transform3D(cam_basis, port.global_position + cam_basis.y * 0.02)
	body.linear_velocity = cam_basis.y * randf_range(3.0, 3.8) + cam_basis.x * randf_range(0.5, 1.1) + cam_basis.z * 0.3 + player.velocity
	body.angular_velocity = Vector3(randf_range(-14, 14), randf_range(-14, 14), randf_range(-14, 14))
	var ref: WeakRef = weakref(body)
	get_tree().create_timer(20.0).timeout.connect(func():
		var b: Node = ref.get_ref()
		if b:
			b.queue_free())


func _make_flash_texture() -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var v := Vector2(x - s / 2.0 + 0.5, y - s / 2.0 + 0.5) / (s / 2.0)
			var r := v.length()
			var ang := atan2(v.y, v.x)
			var spikes := pow(absf(cos(ang * 3.0)), 6.0)  # six-point star
			var a := clampf((1.0 - r) * 1.6, 0.0, 1.0) * (0.35 + 0.65 * spikes) + clampf(1.0 - r * 3.0, 0.0, 1.0)
			a = clampf(a, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 0.8 + 0.2 * (1.0 - r), 0.45 + 0.4 * (1.0 - r), a))
	return ImageTexture.create_from_image(img)
