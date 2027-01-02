class_name Vitals
extends Node
## The player's body: the same DamageModel, wounds and bleeding as everyone
## else, plus what that does to you. Hurt legs slow you and stop you sprinting,
## hurt arms and blood loss shake your aim, pain jolts the view (painkillers
## dull it), losing blood greys out your vision, and at 40% lost you're dead.
##
## Medicine (D-pad up, uses what's in your pockets/rig/pack, takes a few seconds,
## no shooting meanwhile):
##   IFAK         tourniquet / chest seal / gauze: stops every bleed, arterial too
##   car kit      bandages: stops light bleeds, patches up 15 HP
##   painkillers  pain mostly gone for 2 minutes

signal hurt(info: Dictionary)
signal died(cause: String)
signal treated(text: String)

const MED_TIME := {ifak = 5.0, medkit = 4.0, painkillers = 1.5, surgery = 15.0, splint = 6.0, blood_bag = 8.0}
const PINT_ML := 473.0
const DOWN_TIME := 3.5             ## Not Today: seconds flat on the floor (they think you're dead).

var player: Player
var damage := DamageModel.new()
var pain := 0.0
var painkiller_time := 0.0
var dead := false
var cause := ""
var flash := 0.0                  ## Red hit flash 0..1 for the HUD.
var using := ""                   ## Item being used right now ("" = none).
var use_left := 0.0
var _use_item: InvItem
var _use_grid: InvGrid
var _use_clock := 0.0             ## How long you'd been bleeding when you started treating it.
var cheated := false              ## Not Today, spent.
var down_t := 0.0
var close_call := false           ## Nearly died since you got here (Scar Tissue).
var rush_t := 0.0                 ## Adrenaline Rush: seconds left without pain.
var arcade := false               ## Zombies mode: nothing here costs the character anything (Lucky Charm isn't spent).
var last_stand := false           ## Zombies mode: the Last Stand machine's paid for. The next thing that would kill you doesn't.


func _ready() -> void:
	damage.set_body_mass(player.character.body_mass_kg())


func take_hit(info: Dictionary) -> void:
	if dead:
		return
	# Thick Skin: splinters, shrapnel and a grenade's fragments do a quarter less.
	var skin := player.perks.pick("thick_skin", 0.75, 1.0)
	var is_frag: bool = info.get("ammo") is AmmoType and (info.ammo as AmmoType).caliber == "fragment"
	if is_frag:
		info.damage = float(info.damage) * skin
	if info.get("result", "") == "plate":
		var sp: Dictionary = info.get("armor", {}).get("spall", {})
		if not sp.is_empty():
			sp.damage = float(sp.damage) * skin
			sp.rate = float(sp.rate) * skin
		if player.perks.has("spall_guard") and info.has("armor"):
			info.armor.spall = {}
		# Your plate stopped it: the blow (and maybe steel spall), no hole.
		damage.plate_effects(info)
		pain = clampf(pain + 0.2 + info.damage / 25.0, 0.0, 1.0)
		flash = 0.6
		_interrupt()
		hurt.emit(info)
		if damage.dead and not _not_today(String(info.zone)):
			_die("killed: %s" % damage.cause if damage.cause != "wound" else "killed (blunt trauma)")
		return
	var wound: Dictionary = info.wound if info.has("wound") else DamageModel.make_wound(info)
	if is_frag:
		wound.rate = float(wound.rate) * skin
	damage.add_wound(wound)
	Ballistics.blood.hit(info, wound)
	damage.apply_organs(info)
	info.bleed = DamageModel.bleed_text(info, wound)
	damage.apply(info.zone, info.damage)
	pain = clampf(pain + info.damage / 35.0, 0.0, 1.0)
	flash = 1.0
	_interrupt()
	hurt.emit(info)
	if damage.dead and not _not_today(String(info.zone)):
		_die(("killed: %s" % damage.cause) if damage.cause != "wound" else "killed (%s)" % String(info.zone).replace("_", " "))


## Caught in a blast (Explosion via Player.take_blast): overpressure in kPa.
func take_blast(kpa: float) -> void:
	if dead:
		return
	kpa *= player.perks.pick("brace_for_it", 0.75, 1.0)
	damage.apply_blast(kpa)
	if kpa >= 20.0:
		pain = clampf(pain + kpa / 200.0, 0.0, 1.0)
		flash = clampf(kpa / 120.0, 0.3, 1.0)
		_cancel_use()
	if damage.dead and not _not_today("thorax"):
		_die("killed: blast")


func _process(delta: float) -> void:
	flash = maxf(0.0, flash - delta * 2.5)
	if dead:
		return
	painkiller_time = maxf(0.0, painkiller_time - delta)
	rush_t = maxf(0.0, rush_t - delta)
	damage.bleed_k = player.perks.pick("pressure_dressing", 0.8, 1.0) * player.perks.pick("glass_cannon", 1.25, 1.0)
	damage.arm_k = player.perks.pick("one_handed", 0.5, 1.0)
	down_t = maxf(0.0, down_t - delta)
	if damage.blood_fraction() < 0.68 or damage.hp.thorax < DamageModel.ZONES.thorax.max * 0.2:
		close_call = true
	if not damage.wounds.is_empty():
		var before := damage.blood_ml
		damage.tick(delta)
		_drips(delta, before - damage.blood_ml)
		if damage.dead and damage.cause != "blood loss" and _not_today("thorax"):
			return
		if damage.dead:
			_die("bled out" if damage.cause == "blood loss" else damage.cause)
			return
	var base := clampf((maxf(damage.hurt("thorax"), damage.hurt("stomach")) + damage.hurt("head") + maxf(damage.hurt("leg_l"), damage.hurt("leg_r")) + maxf(damage.hurt("arm_l"), damage.hurt("arm_r"))) * 0.5, 0.0, 0.8)
	base = maxf(base, damage.pain_floor())
	pain = move_toward(pain, base, delta * 0.12)
	if using != "":
		use_left -= delta
		if use_left <= 0.0:
			_finish_use()


var _drip_acc := 0.0


func _drips(_delta: float, ml: float) -> void:
	_drip_acc += ml
	if _drip_acc >= 2.0:
		var p := player.global_position + Vector3(randf_range(-0.15, 0.15), 1.0, randf_range(-0.15, 0.15))
		Ballistics.blood.drip(p, _drip_acc)
		_drip_acc = 0.0


## Pain you actually feel (painkillers take most of it away).
func felt_pain() -> float:
	if rush_t > 0.0:
		return 0.0
	return pain * (0.25 if painkiller_time > 0.0 else 1.0)


## 0..1: how much blood loss is greying out your vision.
func shock() -> float:
	return damage.shock()


func speed_factor() -> float:
	return damage.mobility()


func can_sprint() -> bool:
	return maxf(damage.hurt("leg_l"), damage.hurt("leg_r")) < 0.5 and damage.shock() < 0.5 and damage.breathing() > 0.8 \
		and not damage.broken.get("pelvis", false) and using == ""


## Extra spread/sway from arm wounds, pain and blood loss (0 = steady).
func shake() -> float:
	if player.perks.has("nerves_of_steel"):
		return 0.0
	return clampf(1.0 - damage.steadiness() + felt_pain() * 0.3, 0.0, 1.0)


## 0 (fine) .. 1 (at death's door): how beaten up you are.
func battered() -> float:
	var worst := 0.0
	for z: String in DamageModel.ZONES:
		worst = maxf(worst, damage.hurt(z))
	return clampf(maxf(worst, (1.0 - damage.blood_fraction()) / 0.35), 0.0, 1.0)


## Badly hurt, for the Adrenaline Junkie.
func badly_hurt() -> bool:
	return battered() >= 0.6


## Not Today: once a mission, a hit that would have killed you leaves you on the floor
## instead (not one to the head). They think you're dead for a few seconds.
func _not_today(zone: String) -> bool:
	var pk := player.perks
	var line := "NOT TODAY."
	if last_stand:
		last_stand = false           # (Zombies: bought at the machine, and that's it used)
		line = "LAST STAND."
	elif arcade and pk.has("last_rites") and not player.moves.rites_used:
		player.moves.rites_used = true      # (ZombieRun hears the line, and they all drop)
		line = "LAST RITES."
	elif cheated or zone == "head" or not pk.has("not_today"):
		# Lucky Charm: once in a (one) lifetime, and the head counts.
		if arcade or pk.charm_used or not pk.has("lucky_charm"):
			return false
		pk.charm_used = true
	else:
		cheated = true
	close_call = true
	damage.revive()
	down_t = DOWN_TIME
	_cancel_use()
	player.go_down()
	treated.emit(line)
	return true


func bleeding() -> String:
	if damage.is_bleeding_heavily():
		return "ARTERIAL BLEED"
	return "BLEEDING" if damage.bleed_rate() > 0.05 else ""


# ------------------------------------------------------------------ medicine

## Pick the right thing for what's wrong and start using it. Returns what was started, or why not.
func use_meds() -> String:
	if dead or using != "" or down_t > 0.0:
		return ""
	var pk := player.perks
	_use_clock = damage.clock
	if damage.external_bleed_rate() <= 0.05:
		if damage.internal_bleed_rate() > 0.05 and pk.has("field_surgeon"):
			var kit := _find("ifak")
			if kit.is_empty():
				return "You need an IFAK to operate"
			return _begin_use("surgery", kit, "Operating. Hold still...")
		if damage.blood_fraction() < 0.85:
			var pint := _find("blood_bag")
			if not pint.is_empty():
				return _begin_use("blood_bag", pint, "Hanging the blood...")
		if pk.has("field_splint") and not damage.breaks().is_empty():
			return _begin_use("splint", {}, "Splinting the %s..." % damage.breaks()[0].replace("_l", "").replace("_r", ""))
	var want: Array = []
	if damage.is_bleeding_heavily(true):
		want = ["ifak"]
	elif damage.external_bleed_rate() > 0.05:
		want = ["medkit", "ifak"]
	elif _hp_missing() > 10.0:
		want = ["medkit"]
	if felt_pain() > 0.3 and painkiller_time <= 0.0 and not pk.has("adrenaline_junkie"):
		want.append("painkillers")
	if want.is_empty():
		return "Bleeding inside - a dressing won't stop it" if damage.internal_bleed_rate() > 0.05 else "Nothing to treat"
	for id: String in want:
		var found := _find(id)
		if not found.is_empty():
			_use_item = found.item
			_use_grid = found.grid
			using = id
			use_left = float(MED_TIME[id]) * player.perks.pick("pocket_medic", 0.75, 1.0)
			return "Using %s..." % _use_item.def.short_name
	return "No %s on you" % ("IFAK (arterial bleed!)" if want[0] == "ifak" else ItemDB.get_def(want[0]).short_name)


func _begin_use(what: String, found: Dictionary, line: String) -> String:
	_use_item = found.get("item")
	_use_grid = found.get("grid")
	using = what
	use_left = float(MED_TIME[what]) * player.perks.pick("pocket_medic", 0.75, 1.0)
	return line


func _find(id: String) -> Dictionary:
	for g: InvGrid in player.character.equipment.grids(true):
		for e: Dictionary in g.entries:
			if (e.item as InvItem).def.id == id:
				return {item = e.item, grid = g}
	return {}


func _hp_missing() -> float:
	var m := 0.0
	for z: String in DamageModel.ZONES:
		m += DamageModel.ZONES[z].max - damage.hp[z]
	return m


func _finish_use() -> void:
	var id := using
	using = ""
	if id == "splint":
		for z in damage.breaks():
			damage.splinted[z] = true
		treated.emit("Splinted. It'll hold.")
		return
	if _use_grid == null or not _use_grid.remove(_use_item):
		return
	var started := _use_clock if player.perks.has("stitch_in_time") else -1.0
	match id:
		"surgery":
			for w: Dictionary in damage.wounds:
				if w.get("internal", false):
					w.rate = 0.0
			treated.emit("The bleeding inside has stopped")
		"blood_bag":
			damage.blood_ml = minf(damage.blood_max, damage.blood_ml + PINT_ML)
			treated.emit("A pint of your own back")
		"ifak":
			var n := damage.treat(true, started)
			treated.emit("IFAK: %d bleed%s stopped" % [n, "" if n == 1 else "s"])
		"medkit":
			var n := damage.treat(false, started)
			_heal(15.0)
			treated.emit("Bandaged %d bleed%s, +15 HP" % [n, "" if n == 1 else "s"])
		"painkillers":
			painkiller_time = player.perks.pick("dry_swallow", 180.0, 120.0)
			treated.emit("Painkillers: pain dulled for %d min" % roundi(painkiller_time / 60.0))


func _heal(amount: float) -> void:
	# Worst zones first.
	var zones: Array = DamageModel.ZONES.keys()
	zones.sort_custom(func(a, b): return damage.hp[a] / DamageModel.ZONES[a].max < damage.hp[b] / DamageModel.ZONES[b].max)
	for z: String in zones:
		var need: float = DamageModel.ZONES[z].max - damage.hp[z]
		var give := minf(need, amount)
		damage.hp[z] += give
		amount -= give
		if amount <= 0.0:
			break


func _cancel_use() -> void:
	using = ""
	use_left = 0.0


## A hit breaks off what you were doing with your hands, unless you Stand Your Ground
## (or nothing can stop you just now).
func _interrupt() -> void:
	if player.perks.has("stand_your_ground") or player.moves.unstoppable_t > 0.0:
		return
	_cancel_use()


func _die(why: String) -> void:
	if dead:
		return
	dead = true
	cause = why
	_cancel_use()
	died.emit(why)
