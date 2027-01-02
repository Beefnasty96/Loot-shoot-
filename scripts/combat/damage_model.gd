class_name DamageModel
extends RefCounted
## Per-zone health shared by the player, NPCs and test dummies.
## Damage comes from the energy a bullet deposits plus the tissue its
## (possibly expanded) diameter crushes. Head or thorax at zero = dead.
##
## Bleeding: every hole is a wound. Its bleed rate (ml/s) comes from the size of
## the wound channel (an expanded hollow point bleeds ~2-3x a ball round), how
## long the channel is, how vascular the area is, and whether it went through
## (two holes). Some hits open a major vessel: an arterial bleed that doesn't
## clot. Light bleeds slowly clot. Losing 40% of your blood kills.
##
## Blades (make_blade_wound): a STAB is a deep, narrow channel; damage and the
## chance of opening a vessel or organ grow with depth, clothing soaks up some
## of the thrust, ribs can deflect it and the skull stops it. A SLASH is a long,
## shallow incised wound: little damage, but it gapes and bleeds freely (slow
## to clot), worst across the throat, forearms and wrists. Clothing (a jacket
## especially) turns a slash into a scratch.
##
## Organs and bones (Anatomy): a wound path that crosses the brain or brainstem
## kills outright; the heart stops within seconds; a major vessel bleeds
## arterially; lungs fill and you can't get your breath; liver, spleen, kidneys
## and gut bleed inside where no bandage reaches; the spinal cord paralyses
## (neck: everything, and breathing stops); a broken bone takes the limb out.
## Only paths that miss every major vessel are spared an arterial bleed now -
## no more dice roll for gunshots.

const ZONES := {
	"head": {max = 35.0, lethal = true},
	"thorax": {max = 85.0, lethal = true},
	"stomach": {max = 70.0, lethal = false},
	"arm_l": {max = 60.0, lethal = false},
	"arm_r": {max = 60.0, lethal = false},
	"leg_l": {max = 65.0, lethal = false},
	"leg_r": {max = 65.0, lethal = false},
}

## Relative blood supply of each zone (light bleeds) and chance a hit opens a major vessel.
const VASCULAR := {head = 1.4, thorax = 1.8, stomach = 1.5, arm_l = 0.7, arm_r = 0.7, leg_l = 1.0, leg_r = 1.0}
const ARTERY_CHANCE := {head = 0.05, thorax = 0.20, stomach = 0.12, arm_l = 0.06, arm_r = 0.06, leg_l = 0.10, leg_r = 0.10}
const BLOOD_ML_PER_KG := 70.0
const CLOT_TIME := 120.0        ## s: light bleeds fall to 1/e of their rate in this long.
const LETHAL_LOSS := 0.4        ## Fraction of blood volume.
const DEAD_SEEP := 0.15         ## After death the heart stops: wounds only seep, and that tails off.

var hp: Dictionary = {}
var dead := false
var immortal := false                 ## Nothing kills (tests that need someone to soak up a fight).
var cause := ""                 ## "wound" or "blood loss"
var blood_max := 5000.0
var blood_ml := 5000.0
var wounds: Array[Dictionary] = []
var _dead_time := 0.0
## What the organs and bones have taken (apply_organs).
var injuries: Array[String] = []      ## Readable, in the order they happened.
var broken := {}                      ## limb ("arm_l", "leg_r", "pelvis", "foot_l") -> true
var joints := {}                      ## shattered joint id ("knee_l", "elbow_r", "ankle_l") -> true
var legs_paralysed := false
var arms_paralysed := false
var lungs_hit := {}                   ## "lung_l"/"lung_r" -> true
var cardiac_t := -1.0                 ## Seconds until the heart stops (-1 = it won't).
var breath_t := -1.0                  ## Seconds until breathing stops for good (neck cord).

## Extra damage per organ kind on top of the energy dumped (the zone HP).
## (The heart and big vessels kill through the bleed and the heart stopping, not
## on impact: people shot through the heart can keep going for several seconds.)
const ORGAN_DAMAGE := {cns = 0.0, cord = 25.0, heart = 15.0, vessel = 5.0, lung = 12.0, organ = 10.0, bone = 8.0, joint = 14.0}
## Head hits that miss the brain and brainstem don't kill outright (jaw, face, scalp),
## but they leave someone a breath from it (the head holds 35).
const HEAD_MISS_CAP := 33.0
## A path this long through the cranium (inside the skull) has gone through the brain,
## even if it clipped the edge of the brain's outline.
const SKULL_THROUGH_MM := 30.0


func _init() -> void:
	reset()


func reset() -> void:
	dead = false
	cause = ""
	wounds.clear()
	injuries.clear()
	broken.clear()
	joints.clear()
	lungs_hit.clear()
	splinted.clear()
	legs_paralysed = false
	arms_paralysed = false
	cardiac_t = -1.0
	breath_t = -1.0
	blood_ml = blood_max
	for z: String in ZONES:
		hp[z] = ZONES[z].max


## deposited_j: energy left in this zone. wound_ratio: current diameter / caliber.
## (Raised a fifth on 2026-12-24: hits were too easy to shrug off.)
static func damage_for(deposited_j: float, wound_ratio: float) -> float:
	return 14.4 * wound_ratio + deposited_j * 0.102 * sqrt(wound_ratio)


func apply(zone: String, damage: float) -> void:
	if not hp.has(zone):
		return
	hp[zone] = maxf(0.0, hp[zone] - damage)
	if hp[zone] <= 0.0 and ZONES[zone].lethal:
		_kill("wound")
	# Total health pooled below 0 also kills (many limb hits).
	var total := 0.0
	for z: String in hp:
		total += hp[z]
	if total <= 0.0:
		_kill("wound")


func _kill(why: String) -> void:
	if immortal:
		return
	if not dead:
		dead = true
		cause = why


## Back from the edge (Not Today): barely alive, whatever killed you stopped.
func revive() -> void:
	dead = false
	cause = ""
	_dead_time = 0.0
	cardiac_t = -1.0
	breath_t = -1.0
	legs_paralysed = false
	arms_paralysed = false
	for z: String in ZONES:
		if ZONES[z].lethal:
			hp[z] = maxf(hp[z], ZONES[z].max * 0.12)
	for w: Dictionary in wounds:
		w.rate *= 0.0 if w.get("internal", false) else 0.4
	blood_ml = maxf(blood_ml, blood_max * 0.72)


## Limbs that need a splint.
func breaks() -> Array[String]:
	var out: Array[String] = []
	for z in ["leg_l", "leg_r", "arm_l", "arm_r"]:
		if broken.get(z, false) and not splinted.get(z, false):
			out.append(z)
	return out


func set_body_mass(kg: float) -> void:
	blood_max = kg * BLOOD_ML_PER_KG
	blood_ml = blood_max


## Open a wound from a ballistic hit (needs zone, result, wound_ratio, thickness_mm/depth_mm).
static func make_wound(info: Dictionary, rng := RandomNumberGenerator.new()) -> Dictionary:
	var zone: String = info.get("zone", "thorax")
	var ratio: float = info.get("wound_ratio", 1.0)
	var through: bool = info.get("result", "") == "penetrated"
	var path_cm: float = (info.get("thickness_mm", 0.0) if through else info.get("depth_mm", 0.0)) / 10.0
	var artery_p: float = ARTERY_CHANCE.get(zone, 0.1) * clampf(ratio, 1.0, 2.0) * clampf(path_cm / 20.0, 0.3, 1.0)
	if info.has("organs"):
		artery_p = 0.0      # the anatomy decides: vessels on the path bleed (apply_organs)
	var heavy := rng.randf() < artery_p
	var rate: float
	if heavy:
		rate = rng.randf_range(10.0, 25.0) * sqrt(ratio) * (1.4 if zone == "thorax" else 1.0)
	else:
		rate = 0.9 * VASCULAR.get(zone, 1.0) * ratio * ratio * clampf(path_cm / 10.0, 0.4, 2.0) * (1.5 if through else 1.0)
	return {zone = zone, bone = info.get("bone", ""), rate = rate, heavy = heavy, through = through, lost = 0.0}


## A round stopped by armour: blunt trauma to the zone behind the plate (no wound), and
## steel spall (info.armor.spall: a small bleeding cut in an arm or the neck).
func plate_effects(info: Dictionary) -> void:
	apply(info.zone, info.damage)
	var sp: Dictionary = info.get("armor", {}).get("spall", {})
	if not sp.is_empty():
		add_wound({zone = sp.zone, bone = "", rate = sp.rate, heavy = false, through = false, lost = 0.0, spall = true})
		apply(sp.zone, sp.damage)


## A blast wave: peak overpressure in kPa (Explosion). No holes - the pressure itself:
## ~35 kPa bursts eardrums, from ~70 the lungs bruise (blast lung: from ~140 one
## lung, ~200 both, so breathing suffers), a concussion past ~180, the limbs thrown
## about past ~120. Around 300 kPa it's usually fatal (the short pulse of a small
## breaching charge; long pulses from big bombs kill at less).
func apply_blast(kpa: float) -> void:
	if kpa < 20.0:
		return
	if kpa >= 35.0 and not ("ruptured eardrums" in injuries):
		injuries.append("ruptured eardrums")
	if kpa >= 140.0:
		lungs_hit["lung_l"] = true
		if kpa >= 200.0:
			lungs_hit["lung_r"] = true
		if not ("blast lung" in injuries):
			injuries.append("blast lung")
	if kpa >= 180.0 and not ("concussion" in injuries):
		injuries.append("concussion")
	var was_dead := dead
	if kpa >= 70.0:
		apply("thorax", (kpa - 70.0) * 0.38)
	if kpa >= 100.0:
		apply("stomach", (kpa - 100.0) * 0.2)
	if kpa >= 120.0:
		for z in ["arm_l", "arm_r", "leg_l", "leg_r"]:
			apply(z, (kpa - 120.0) * 0.15)
	if kpa >= 180.0:
		apply("head", (kpa - 180.0) * 0.12)
	if dead and not was_dead:
		cause = "blast"


## Skin-surface blood supply for cuts (slashes bleed from skin and muscle, not deep organs).
const SKIN_VASCULAR := {head = 1.7, thorax = 0.8, stomach = 0.8, arm_l = 1.0, arm_r = 1.0, leg_l = 0.9, leg_r = 0.9}
## Chance per cm of cut depth (slash, at 2 cm) that a slash opens a vessel: throat, wrists, inner thigh.
const SLASH_ARTERY := {head = 0.35, thorax = 0.02, stomach = 0.03, arm_l = 0.15, arm_r = 0.15, leg_l = 0.06, leg_r = 0.06}
## Stabs: how much worse a zone is than the gunshot table (heart/lungs/liver are easy to reach with a blade).
const STAB_ZONE_DAMAGE := {head = 1.0, thorax = 1.0, stomach = 0.9, arm_l = 0.6, arm_r = 0.6, leg_l = 0.7, leg_r = 0.7}


## Wound from a blade. Needs kind ("stab"/"slash"), zone, depth_mm, length_mm; fills info.damage too.
static func make_blade_wound(info: Dictionary, rng := RandomNumberGenerator.new()) -> Dictionary:
	var zone: String = info.get("zone", "thorax")
	var kind: String = info.get("kind", "stab")
	var depth: float = info.get("depth_mm", 0.0)
	var length: float = info.get("length_mm", 0.0)
	var w := {zone = zone, bone = info.get("bone", ""), kind = kind, through = false, lost = 0.0, depth_mm = depth, length_mm = length}
	if kind == "stab":
		var heavy_p: float = ARTERY_CHANCE.get(zone, 0.1) * 1.4 * clampf(depth / 100.0, 0.0, 1.6)
		if zone == "head" and info.get("neck", false):
			heavy_p = 0.5 * clampf(depth / 60.0, 0.0, 1.0)
		if info.has("organs"):
			heavy_p = 0.0     # the anatomy decides which vessels the blade reaches
		w.heavy = rng.randf() < heavy_p
		w.rate = rng.randf_range(12.0, 30.0) if w.heavy else 0.03 * depth * VASCULAR.get(zone, 1.0)
		var dmg: float = (8.0 + depth * 0.17) * STAB_ZONE_DAMAGE.get(zone, 1.0)
		if zone == "head":
			dmg = minf(dmg, 30.0)     # throat/face: deadly through bleeding, not an instant kill
		info.damage = dmg
	else:
		var k := depth / 20.0
		w.heavy = rng.randf() < SLASH_ARTERY.get(zone, 0.05) * clampf(k, 0.0, 1.5)
		w.rate = rng.randf_range(10.0, 22.0) if w.heavy else 0.035 * length * clampf(k, 0.15, 1.5) * SKIN_VASCULAR.get(zone, 1.0)
		w.clot = 220.0             # an open cut keeps bleeding
		info.damage = 4.0 + depth * 0.3 + length * 0.02
	return w


## What the organs and bones on a wound path do (info.organs from Anatomy.trace).
## Call before apply(): it adds the organ damage to info.damage (and caps head hits
## that miss the brain), opens the internal bleeds and sets the lasting effects.
func apply_organs(info: Dictionary, rng := RandomNumberGenerator.new()) -> void:
	var organs: Array = info.get("organs", [])
	var cns := false
	var extra := 0.0
	var names: Array[String] = []
	for h: Dictionary in organs:
		extra += ORGAN_DAMAGE.get(h.kind, 0.0)
		var bleed: float = float(h.extra.get("bleed", 0.0)) * rng.randf_range(0.8, 1.2)
		match h.kind:
			"cns":
				cns = true
				_kill(h.name)
			"cord":
				legs_paralysed = true
				if h.extra.get("limb", "") == "all":
					arms_paralysed = true
					breath_t = 20.0 if breath_t < 0.0 else breath_t
			"heart":
				_internal(h, bleed, true)
				var t := rng.randf_range(8.0, 14.0)
				cardiac_t = t if cardiac_t < 0.0 else minf(cardiac_t, t)
			"vessel":
				# Limb and neck vessels can be packed or tourniqueted; chest and belly ones can't.
				var w := _internal(h, bleed, true)
				w.internal = h.zone in ["thorax", "stomach"]
			"lung":
				lungs_hit[h.id] = true
				_internal(h, bleed, false)
			"organ":
				_internal(h, bleed, false)
			"bone", "joint":
				var limb: String = h.extra.get("limb", "")
				if limb != "":
					broken[limb] = true
				if h.kind == "joint":
					joints[h.id] = true
		var label: String = h.name
		if h.id == "skull":
			label = "fractured skull"
		elif h.kind == "bone":
			label = "broken " + h.name
		elif h.kind == "joint":
			label = "shattered " + h.name
		if not (label in names):
			names.append(label)
		if not (label in injuries):
			injuries.append(label)
	# Right through the skull is through the brain.
	if not cns and info.get("zone", "") == "head":
		for h: Dictionary in organs:
			if h.id == "skull" and float(h.chord_mm) >= SKULL_THROUGH_MM:
				cns = true
				_kill("brain")
				if not ("brain" in names):
					names.append("brain")
	info.organ_names = names
	info.damage = float(info.get("damage", 0.0)) + extra
	if info.get("zone", "") == "head" and not cns and info.has("organs"):
		info.damage = minf(info.damage, HEAD_MISS_CAP)


## The bleed readout for a hit: the wound plus whatever the organs opened.
static func bleed_text(info: Dictionary, wound: Dictionary) -> String:
	var t := ("ARTERIAL BLEED " if wound.heavy else "bleed ") + "%.1f ml/s" % wound.rate
	var names: Array = info.get("organ_names", [])
	if not names.is_empty():
		t += "; " + ", ".join(names).to_upper()
	return t


## An internal (or arterial) bleed from an organ on the path.
func _internal(h: Dictionary, rate: float, heavy: bool) -> Dictionary:
	var w := {zone = h.zone, bone = "", rate = rate, heavy = heavy, through = false, lost = 0.0,
		internal = true, organ = h.id, clot = 900.0}
	add_wound(w)
	return w


## How well they can breathe: 1 normal, one lung hit ~0.6, both ~0.15, 0 when it's stopped.
func breathing() -> float:
	if breath_t >= 0.0:
		return 0.0
	return [1.0, 0.6, 0.15][mini(lungs_hit.size(), 2)]


func add_wound(w: Dictionary) -> void:
	if dead:
		w.rate *= DEAD_SEEP
	w.born = clock
	wounds.append(w)


var clock := 0.0                   ## Seconds this body has been bleeding, for how fresh a wound is.
var arm_k := 1.0                   ## How much hurt arms count against your aim (One-Handed: half).
var splinted := {}                 ## Limbs with a splint on (Field Splint).
var bleed_k := 1.0                 ## How fast this body bleeds (the Pressure Dressing perk: 0.8).


## Advance bleeding by `delta` seconds. Returns ml lost this step.
func tick(delta: float) -> float:
	var lost := 0.0
	var seep := 1.0
	clock += delta
	if dead:
		_dead_time += delta
		seep = exp(-_dead_time / 25.0)
	if not dead and cardiac_t >= 0.0:
		cardiac_t -= delta
		if cardiac_t <= 0.0:
			_kill("heart stopped")
	if not dead and breath_t >= 0.0:
		breath_t -= delta
		if breath_t <= 0.0:
			_kill("stopped breathing")
	for w: Dictionary in wounds:
		if w.rate <= 0.001:
			continue
		var r: float = w.rate * seep * bleed_k
		var ml := minf(r * delta, blood_ml)
		w.lost += ml
		lost += ml
		blood_ml -= ml
		if not w.heavy:
			w.rate *= exp(-delta / w.get("clot", CLOT_TIME))
	if not dead and blood_fraction() <= 1.0 - LETHAL_LOSS:
		_kill("blood loss")
	return lost


## 0..1 of a zone's health lost. A broken or paralysed limb counts as gone.
func hurt(zone: String) -> float:
	if broken.get(zone, false):
		return 0.5 if splinted.get(zone, false) and hp.get(zone, 0.0) > 0.0 else 1.0
	var base: float = 1.0 - hp.get(zone, 1.0) / ZONES[zone].max if ZONES.has(zone) else 0.0
	if zone.begins_with("leg") and broken.get("foot" + zone.substr(3), false):
		base = maxf(base, 0.6)    # a broken foot: a bad limp, no running
	if (legs_paralysed and zone.begins_with("leg")) or (arms_paralysed and zone.begins_with("arm")):
		return 1.0
	return base


## Pain that won't settle below this: shattered joints are agony, breaks hurt.
func pain_floor() -> float:
	var breaks := 0
	for k: String in broken:
		breaks += 1
	return clampf(joints.size() * 0.3 + (breaks - joints.size()) * 0.12, 0.0, 0.85)


## Blood loss as 0 (fine) .. 1 (about to pass out): starts at 10% lost, full at 35%.
func shock() -> float:
	var s := clampf((1.0 - blood_fraction() - 0.1) / 0.25, 0.0, 1.0)
	if cardiac_t >= 0.0:
		s = maxf(s, 1.0 - cardiac_t / 14.0)   # the heart failing: fading fast
	return clampf(s + (1.0 - breathing()) * 0.35, 0.0, 1.0)


## Movement speed multiplier from leg wounds and blood loss (for AI and the player).
func mobility() -> float:
	var legs := maxf(hurt("leg_l"), hurt("leg_r"))
	var m := 1.0 - legs * 0.6 - minf(hurt("leg_l"), hurt("leg_r")) * 0.3
	if legs_paralysed:
		return 0.0
	if broken.get("pelvis", false):
		m *= 0.25
	var leg_bad: bool = (broken.get("leg_l", false) and not splinted.get("leg_l", false)) or (broken.get("leg_r", false) and not splinted.get("leg_r", false))
	if leg_bad:
		m *= 0.35      # hopping or crawling on a broken leg (femur, tibia, shattered knee or ankle)
	elif broken.get("foot_l", false) and broken.get("foot_r", false):
		m *= 0.5       # both feet broken: shuffling
	m *= 0.5 + 0.5 * breathing()
	return clampf(m * (1.0 - shock() * 0.5), 0.0, 1.0)


## Aim steadiness 0..1 from arm wounds, pain and blood loss.
func steadiness() -> float:
	var arms := maxf(hurt("arm_l"), hurt("arm_r"))
	var s := 1.0 - arms * 0.5 * arm_k - shock() * 0.4 - hurt("head") * 0.3
	if arms_paralysed:
		s = 0.0
	return clampf(s * (0.6 + 0.4 * breathing()), 0.1, 1.0)


## Bleeding inside the body (ml/s) that no field dressing stops.
func internal_bleed_rate() -> float:
	var r := 0.0
	for w: Dictionary in wounds:
		if w.get("internal", false):
			r += w.rate
	return r


func bleed_rate() -> float:
	var r := 0.0
	for w: Dictionary in wounds:
		r += w.rate
	return r


func blood_fraction() -> float:
	return blood_ml / blood_max if blood_max > 0.0 else 1.0


## Any arterial bleed; outside_only = only ones a tourniquet / packing can reach.
func is_bleeding_heavily(outside_only := false) -> bool:
	for w: Dictionary in wounds:
		if w.heavy and w.rate > 0.0 and not (outside_only and w.get("internal", false)):
			return true
	return false


## The arm or leg that's bleeding worst where a tourniquet can stop it ("" = none of them).
func worst_limb() -> String:
	var by := {}
	for w: Dictionary in wounds:
		var z := String(w.zone)
		if w.rate > 0.02 and not w.get("internal", false) and (z.begins_with("arm") or z.begins_with("leg")):
			by[z] = float(by.get(z, 0.0)) + float(w.rate)
	var worst := ""
	for z: String in by:
		if worst == "" or by[z] > by[worst]:
			worst = z
	return worst


## Arterial bleeds on the outside of the body or the neck, where a tourniquet's no use.
func heavy_outside_limbs() -> int:
	var n := 0
	for w: Dictionary in wounds:
		var limb: bool = String(w.zone).begins_with("arm") or String(w.zone).begins_with("leg")
		if w.heavy and w.rate > 0.0 and not limb and not w.get("internal", false):
			n += 1
	return n


## Any ordinary bleed a bandage would stop.
func bleeding_lightly() -> bool:
	return wounds.any(func(w): return not w.heavy and w.rate > 0.02 and not w.get("internal", false))


## Bleed rate (ml/s) from wounds a dressing can reach.
func external_bleed_rate() -> float:
	return bleed_rate() - internal_bleed_rate()


## Medical treatment: stop light bleeds; `heavy_too` (tourniquet/chest seal) also stops arterial ones.
## `limb`: only there (a tourniquet).
func treat(heavy_too: bool, started := -1.0, limb := "") -> int:
	var n := 0
	for w: Dictionary in wounds:
		if w.get("internal", false):
			continue   # bleeding inside the chest or belly: needs a surgeon
		if limb != "" and String(w.zone) != limb:
			continue
		if w.rate > 0.0 and (heavy_too or not w.heavy):
			w.rate = 0.0
			n += 1
			if started >= 0.0 and started - float(w.get("born", -99.0)) <= 5.0:
				blood_ml = minf(blood_max, blood_ml + float(w.lost) * 0.5)     # Stitch in Time
	return n
