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

const MED_TIME := {ifak = 5.0, medkit = 4.0, painkillers = 1.5}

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
		# Your plate stopped it: the blow (and maybe steel spall), no hole.
		damage.plate_effects(info)
		pain = clampf(pain + 0.2 + info.damage / 25.0, 0.0, 1.0)
		flash = 0.6
		_cancel_use()
		hurt.emit(info)
		if damage.dead:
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
	_cancel_use()
	hurt.emit(info)
	if damage.dead:
		_die(("killed: %s" % damage.cause) if damage.cause != "wound" else "killed (%s)" % String(info.zone).replace("_", " "))


## Caught in a blast (Explosion via Player.take_blast): overpressure in kPa.
func take_blast(kpa: float) -> void:
	if dead:
		return
	damage.apply_blast(kpa)
	if kpa >= 20.0:
		pain = clampf(pain + kpa / 200.0, 0.0, 1.0)
		flash = clampf(kpa / 120.0, 0.3, 1.0)
		_cancel_use()
	if damage.dead:
		_die("killed: blast")


func _process(delta: float) -> void:
	flash = maxf(0.0, flash - delta * 2.5)
	if dead:
		return
	painkiller_time = maxf(0.0, painkiller_time - delta)
	damage.bleed_k = player.perks.pick("pressure_dressing", 0.8, 1.0)
	if not damage.wounds.is_empty():
		var before := damage.blood_ml
		damage.tick(delta)
		_drips(delta, before - damage.blood_ml)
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
	return clampf(1.0 - damage.steadiness() + felt_pain() * 0.3, 0.0, 1.0)


func bleeding() -> String:
	if damage.is_bleeding_heavily():
		return "ARTERIAL BLEED"
	return "BLEEDING" if damage.bleed_rate() > 0.05 else ""


# ------------------------------------------------------------------ medicine

## Pick the right thing for what's wrong and start using it. Returns what was started, or why not.
func use_meds() -> String:
	if dead or using != "":
		return ""
	var want: Array = []
	if damage.is_bleeding_heavily(true):
		want = ["ifak"]
	elif damage.external_bleed_rate() > 0.05:
		want = ["medkit", "ifak"]
	elif _hp_missing() > 10.0:
		want = ["medkit"]
	if felt_pain() > 0.3 and painkiller_time <= 0.0:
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
	if _use_grid == null or not _use_grid.remove(_use_item):
		return
	match id:
		"ifak":
			var n := damage.treat(true)
			treated.emit("IFAK: %d bleed%s stopped" % [n, "" if n == 1 else "s"])
		"medkit":
			var n := damage.treat(false)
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


func _die(why: String) -> void:
	if dead:
		return
	dead = true
	cause = why
	_cancel_use()
	died.emit(why)
