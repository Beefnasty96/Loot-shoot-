class_name Vitals
extends Node
## The player's body: the same DamageModel, wounds and bleeding as everyone
## else, plus what that does to you. Hurt legs slow you and stop you sprinting,
## hurt arms and blood loss shake your aim, pain jolts the view (painkillers
## dull it), losing blood greys out your vision, and at 40% lost you're dead.
##
## Medicine (D-pad up uses the right thing out of your pockets, rig or pack; Y on one in
## the inventory uses that one; it takes a few seconds, no shooting meanwhile). MedDB has
## the times and the numbers:
##   gauze, car kit, medic's bag, IFAK, clotting gauze, tourniquet   bleeding you can reach
##   surgery kit (or an IFAK, for a Field Surgeon)                   bleeding inside
##   chest seal     a hit lung            splint       a broken limb
##   saline, your own blood               blood you've lost
##   ibuprofen, painkillers, morphine     pain
##   adrenaline, caffeine                 stamina

signal hurt(info: Dictionary)
signal died(cause: String)
signal treated(text: String)

const PINT_ML := 473.0
const DOWN_TIME := 3.5             ## Not Today: seconds flat on the floor (they think you're dead).

var player: Player
var damage := DamageModel.new()
var pain := 0.0
var painkiller_time := 0.0
var pain_drug := "painkillers"     ## What you took for it (MedDB.PAIN).
var caffeine_t := 0.0              ## Seconds of each left.
var epi_t := 0.0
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
	caffeine_t = maxf(0.0, caffeine_t - delta)
	epi_t = maxf(0.0, epi_t - delta)
	if painkiller_time <= 0.0:
		pain_drug = "painkillers"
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
	return pain * (float(MedDB.PAIN[pain_drug].left) if painkiller_time > 0.0 else 1.0)


## How fast your stamina comes back on what you've taken.
func regen_mult() -> float:
	return (MedDB.CAFFEINE_REGEN if caffeine_t > 0.0 else 1.0) * (MedDB.MORPHINE_REGEN if painkiller_time > 0.0 and pain_drug == "morphine" else 1.0)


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
		if not damage.lungs_hit.is_empty() and not _find("chest_seal").is_empty():
			return _start("chest_seal")
		if damage.internal_bleed_rate() > 0.05:
			if not _find("surgical_kit").is_empty():
				return _start("surgical_kit")
			if pk.has("field_surgeon"):
				var kit := _find("ifak")
				if kit.is_empty():
					return "You need an IFAK to operate"
				return _begin_use("surgery", kit, "Operating. Hold still...")
		if damage.blood_fraction() < 0.85:
			for id: String in ["blood_bag", "saline"]:
				if not _find(id).is_empty():
					return _start(id)
		if not damage.breaks().is_empty():
			if not _find("splint").is_empty():
				return _start("splint")
			if pk.has("field_splint"):
				return _begin_use("improvised_splint", {}, _splint_line())
	var want: Array = []
	var heavy := damage.is_bleeding_heavily(true)
	if heavy:
		if damage.worst_limb() != "" and damage.heavy_outside_limbs() == 0:
			want.append("tourniquet")
		want.append_array(["hemostatic", "ifak", "medic_bag"])
	elif damage.external_bleed_rate() > 0.05:
		want = ["medkit", "bandage", "medic_bag", "ifak", "tourniquet", "hemostatic"] if _hp_missing() > 10.0 else ["bandage", "medkit", "medic_bag", "ifak", "tourniquet", "hemostatic"]
		if damage.worst_limb() == "":
			want.erase("tourniquet")
	elif _hp_missing() > 10.0:
		want = ["medkit", "medic_bag"]
	if felt_pain() > 0.3 and painkiller_time <= 0.0 and not pk.has("adrenaline_junkie"):
		want.append_array(["morphine", "painkillers", "ibuprofen"] if felt_pain() > 0.75 else ["painkillers", "ibuprofen", "morphine"])
	if want.is_empty():
		return "Bleeding inside - a dressing won't stop it: that takes a surgery kit" if damage.internal_bleed_rate() > 0.05 else "Nothing to treat"
	for id: String in want:
		if not _find(id).is_empty():
			return _start(id)
	return "No %s on you" % ("IFAK (arterial bleed!)" if heavy else ItemDB.get_def(want[0]).short_name)


## Use this one (Y on it in the inventory), if there's any point. Returns what was started, or why not.
func use_item(it: InvItem, grid: InvGrid) -> String:
	if dead or down_t > 0.0:
		return ""
	if using != "":
		return "One thing at a time"
	var no := no_use_for(it.def.id)
	if no != "":
		return no
	_use_clock = damage.clock
	return _start(it.def.id, {item = it, grid = grid})


## Why it'd be wasted on you right now ("" = it'd do something).
func no_use_for(id: String) -> String:
	var bleeding_out := damage.external_bleed_rate() > 0.05
	match id:
		"bandage":
			if damage.is_bleeding_heavily(true) and not damage.bleeding_lightly():
				return "Gauze won't hold an artery"
			return "" if bleeding_out else "You're not bleeding"
		"tourniquet":
			return "" if damage.worst_limb() != "" else "No arm or leg bleeding"
		"hemostatic", "ifak":
			return "" if bleeding_out else "You're not bleeding"
		"medkit", "medic_bag":
			return "" if bleeding_out or _hp_missing() > 1.0 else "You're not hurt"
		"chest_seal":
			return "" if not damage.lungs_hit.is_empty() else "Your lungs are fine"
		"splint":
			return "" if not damage.breaks().is_empty() else "Nothing's broken"
		"surgical_kit":
			return "" if damage.internal_bleed_rate() > 0.05 else "Nothing's bleeding inside"
		"saline":
			return "" if damage.blood_fraction() < MedDB.SALINE_TO else "You've enough blood for now"
		"blood_bag":
			return "" if damage.blood_fraction() < 0.97 else "You've enough blood for now"
		"painkillers", "ibuprofen", "morphine":
			return "Painkillers don't work on you (Adrenaline Junkie)" if player.perks.has("adrenaline_junkie") else ""
		"epinephrine", "caffeine":
			return ""
	return "That's not medicine"


## Get one out and start: the one given, or the first you have.
func _start(id: String, found := {}) -> String:
	if found.is_empty():
		found = _find(id)
	var line := "Using %s..." % ItemDB.get_def(id).short_name
	match id:
		"surgical_kit":
			line = "Operating. Hold still..."
		"blood_bag":
			line = "Hanging the blood..."
		"saline":
			line = "Running a line..."
		"splint":
			line = _splint_line()
		"chest_seal":
			line = "Sealing your chest..."
		"tourniquet":
			line = "Tourniquet on the %s..." % _limb_word(damage.worst_limb())
	return _begin_use(id, found, line)


func _splint_line() -> String:
	return "Splinting the %s..." % _limb_word(damage.breaks()[0])


static func _limb_word(zone: String) -> String:
	return zone.replace("_l", "").replace("_r", "")


func _begin_use(what: String, found: Dictionary, line: String) -> String:
	_use_item = found.get("item")
	_use_grid = found.get("grid")
	using = what
	use_left = float(MedDB.TIME[what]) * player.perks.pick("pocket_medic", 0.75, 1.0) \
		* (0.5 if what == "surgical_kit" and player.perks.has("field_surgeon") else 1.0)
	return line


## Take one off the stack. False: it isn't where it was.
func _use_up() -> bool:
	if _use_grid == null or _use_item == null:
		return false
	if _use_item.def.max_stack > 1 and _use_item.count > 1:
		if not _use_grid.entries.any(func(e): return e.item == _use_item):
			return false
		_use_item.count -= 1
		return true
	return _use_grid.remove(_use_item)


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
	if id == "improvised_splint":
		_splint_all()
		return
	if not _use_up():
		return
	var started := _use_clock if player.perks.has("stitch_in_time") else -1.0
	match id:
		"surgery", "surgical_kit":
			for w: Dictionary in damage.wounds:
				if w.get("internal", false):
					w.rate = 0.0
			treated.emit("The bleeding inside has stopped")
		"blood_bag":
			damage.blood_ml = minf(damage.blood_max, damage.blood_ml + PINT_ML)
			treated.emit("A pint of your own back")
		"saline":
			damage.blood_ml = maxf(damage.blood_ml, minf(damage.blood_max * MedDB.SALINE_TO, damage.blood_ml + MedDB.SALINE_ML))
			treated.emit("Half a liter of saline in")
		"ifak", "hemostatic":
			var n := damage.treat(true, started)
			treated.emit("%s: %d bleed%s stopped" % ["IFAK" if id == "ifak" else "Clotting gauze", n, "" if n == 1 else "s"])
		"bandage":
			var n := damage.treat(false, started)
			treated.emit("Bandaged %d bleed%s" % [n, "" if n == 1 else "s"])
		"tourniquet":
			var limb := damage.worst_limb()
			if limb != "":
				damage.treat(true, started, limb)
				treated.emit("Tourniquet: the %s's stopped bleeding" % _limb_word(limb))
		"medkit":
			var n := damage.treat(false, started)
			_heal(MedDB.MEDKIT_HP)
			treated.emit("Bandaged %d bleed%s, +15 HP" % [n, "" if n == 1 else "s"])
		"medic_bag":
			var n := damage.treat(true, started)
			_heal(MedDB.BAG_HP)
			treated.emit("Medic's bag: %d bleed%s stopped, +25 HP" % [n, "" if n == 1 else "s"])
		"chest_seal":
			damage.lungs_hit.clear()
			treated.emit("Sealed: you can breathe" + (". You're still bleeding inside" if damage.internal_bleed_rate() > 0.05 else ""))
		"splint":
			_splint_all()
		"painkillers", "ibuprofen", "morphine":
			# The stronger one wins while both are in you.
			var p: Dictionary = MedDB.PAIN[id]
			if painkiller_time <= 0.0 or float(p.left) <= float(MedDB.PAIN[pain_drug].left):
				pain_drug = id
				painkiller_time = float(p.time) * (player.perks.pick("dry_swallow", 1.5, 1.0) if id != "morphine" else 1.0)
			treated.emit("%s: pain %s for %d min" % [p.name, "gone" if float(p.left) <= 0.0 else "dulled", roundi(painkiller_time / 60.0)])
		"epinephrine":
			epi_t = MedDB.EPI_TIME
			player.stamina.value = player.stamina.max_value
			player.stamina.winded = false
			treated.emit("Adrenaline: you could run through a wall")
		"caffeine":
			caffeine_t = MedDB.CAFFEINE_TIME
			treated.emit("Caffeine: your breath comes back faster")


func _splint_all() -> void:
	for z in damage.breaks():
		damage.splinted[z] = true
	treated.emit("Splinted. It'll hold.")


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
