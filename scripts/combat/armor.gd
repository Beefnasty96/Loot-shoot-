class_name Armor
extends RefCounted
## Body armour: 10 x 12 in plates in a carrier's front and back plate pockets.
##
## A bullet that hits someone's chest or upper belly inside the plate's outline (front
## or back) meets the plate before the body. What happens depends on the round's threat
## class, its speed, and how worn the plate is:
##   threat 0  handgun and shotgun (any pistol load, buckshot, slugs)
##   threat 1  rifle ball (M193, M856, PS, M67, M80, match, soft points)
##   threat 2  steel penetrator (M855)
##   threat 3  armour piercing (7N23, M61)
## A plate rated for the threat stops it: the person takes blunt trauma behind it
## (bruising, cracked ribs: some HP and pain, no wound) and the plate wears. Steel
## stops cheaply and lasts, but throws spall (fragments of the bullet) out round the
## edge into the arms and neck, and fast rounds (M193 above ~2,950 fps, M855 above
## ~2,600) punch through it. A plate that isn't rated for the round slows it and lets
## it through (hard plates leave it tumbling). Every hit wears a plate (ceramic and
## polyethylene most, steel least); a worn plate can fail even against what it's
## rated for, more likely the more worn it is.

const RIFLE_CALIBERS := ["5.56 NATO", "7.62x39", ".308 Win", ".30-06", "7.92x33 Kurz", "7.92x57 Mauser"]
const ZONES := ["thorax", "stomach"]
## The plate's outline on the body (rig rest space, metres; +X their left, +Y up, +Z front):
## 9.5 x 12.5 in (SAPI medium), its top at the base of the throat.
const HALF_W := 0.121
const TOP := 1.47
const BOTTOM := 1.152

## Material behaviour.
##  wear: condition lost per hit, for an M855-sized hit (~1,700 J); scales with energy^0.7.
##  fail_below: under this condition a hit it's rated for can get through (more likely the lower).
##  through: speed kept going through when it's not rated for the round; worn_through: when it failed worn.
##  blunt: HP of blunt trauma per joule stopped.
##  fx: the ballistic material its hit looks and sounds like.
const MATERIALS := {
	aramid = {wear = 0.18, fail_below = 0.3, through = 0.92, worn_through = 0.85, blunt = 0.011, hard = false, fx = "upholstery"},
	steel = {wear = 0.025, fail_below = 0.15, through = 0.8, worn_through = 0.7, blunt = 0.005, hard = true, fx = "steel"},
	pe = {wear = 0.1, fail_below = 0.4, through = 0.75, worn_through = 0.6, blunt = 0.0065, hard = true, fx = "upholstery"},
	ceramic = {wear = 0.16, fail_below = 0.55, through = 0.6, worn_through = 0.5, blunt = 0.0045, hard = true, fx = "concrete"},
}

const PLATES := {
	"plate_iiia": {level = "IIIA", material = "aramid", stops = 0, name = "Level IIIA soft armour panel", short = "IIIA", kg = 0.7, value = 180,
		desc = "Layers of aramid in a 10 x 12 in panel. Stops handgun rounds, buckshot and slugs; rifle rounds go straight through. Light and flexible, but you feel every hit."},
	"plate_iii": {level = "III", material = "steel", stops = 1, max_fps = {1: 2950.0, 2: 2600.0}, name = "Level III steel plate (AR500)", short = "III", kg = 3.6, value = 160,
		desc = "A 10 x 12 in AR500 steel plate. Stops handguns and rifle ball, takes hit after hit, but it's heavy, it throws spall into your arms and neck, and fast M193 and M855 up close punch through."},
	"plate_iiip": {level = "III+", material = "pe", stops = 2, name = "Level III+ polyethylene plate", short = "III+", kg = 1.6, value = 450,
		desc = "Pressed UHMWPE, 10 x 12 in. Stops rifle ball and M855 green tip at full speed, and it's light. AP rounds get through. Wears with each rifle hit."},
	"plate_iv": {level = "IV", material = "ceramic", stops = 3, name = "Level IV ceramic plate", short = "IV", kg = 3.3, value = 700,
		desc = "Silicon carbide over a fibre backing, 10 x 12 in. Stops everything, AP included. The ceramic cracks a little with every rifle hit; after a few it can't be trusted."},
}

const THREAT_NAMES := ["handgun", "rifle", "steel-core rifle", "armour-piercing"]

## A ballistic helmet (the night vision helmets): Level IIIA aramid over the top, high
## over the ears and down the back of the head. The face is open.
const HELMET := {level = "IIIA", material = "aramid", stops = 0, name = "Level IIIA helmet"}
const HELMET_CENTRE_Z := 0.036            ## The shell's centre, front-back (rig space, +Z front).


## Height of the helmet's rim (rig space) at `ang` degrees round from the front
## (tools/blender/nvg_build.py's _cut).
static func helmet_rim(ang: float) -> float:
	if ang < 55.0:
		return 1.752
	if ang < 105.0:
		return 1.745
	if ang < 125.0:
		return 1.715
	return 1.668


## The helmet a bullet into the head at `p` meets, if any: {item: GearInstance, side, spec, what}.
static func helmet_hit(hb: Hitbox, p: Vector3) -> Dictionary:
	if hb == null or hb.zone != "head":
		return {}
	var eq := equipment_of(hb.receiver)
	if eq == null:
		return {}
	var g: GearInstance = eq.get_slot("head")
	if g == null or g.item.armor_class <= 0 or not ("head" in g.item.armor_zones):
		return {}
	var local: Vector3 = hb.to_rig * (hb.global_transform.affine_inverse() * p)
	var ang := rad_to_deg(atan2(absf(local.x), local.z - HELMET_CENTRE_Z))
	if local.y < helmet_rim(ang):
		return {}
	return {item = g, side = "head", spec = HELMET, what = "helmet", wear = 1.0}


## The round's threat class (see the top).
static func threat(a: AmmoType) -> int:
	if a.caliber == "7.62x25 Tokarev":
		# A handgun round, but the steel core (Pst) goes through soft armour; plates stop it.
		return 1 if a.construction == AmmoType.Construction.PENETRATOR else 0
	if not a.caliber in RIFLE_CALIBERS:
		return 0
	if a.construction == AmmoType.Construction.PENETRATOR:
		return 3 if a.hard_barrier_factor <= 0.55 else 2
	return 1


## The worn kit of whoever a hitbox belongs to (a person or the player), or null.
static func equipment_of(receiver: Object) -> Equipment:
	if receiver == null:
		return null
	for key in ["model", "character"]:
		var cm = receiver.get(key)
		if cm is CharacterModel:
			return (cm as CharacterModel).equipment
	return null


## The plates someone's wearing: {front: InvItem or null, back: InvItem or null, carrier: GearInstance or null}.
static func plates_of(eq: Equipment) -> Dictionary:
	var out := {front = null, back = null, carrier = null}
	if eq == null:
		return out
	var vest := eq.get_slot("vest")
	if vest == null:
		return out
	for gr: InvGrid in vest.grids:
		if gr.accepts != "plate" or gr.entries.is_empty():
			continue
		var side := "front" if gr.label.begins_with("Front") else "back"
		out[side] = gr.entries[0].item
		out.carrier = vest
	return out


## The plate a bullet entering hitbox `hb` at `p` going `dir` meets first, if any:
## {item: InvItem, side: "front"/"back"}; empty if it misses the plates.
static func plate_hit(hb: Hitbox, p: Vector3, dir: Vector3) -> Dictionary:
	if hb != null and hb.zone == "head":
		return helmet_hit(hb, p)
	if hb == null or not hb.has_anatomy or not hb.zone in ZONES:
		return {}
	var eq := equipment_of(hb.receiver)
	if eq == null:
		return {}
	var plates := plates_of(eq)
	if plates.front == null and plates.back == null:
		return {}
	var local: Vector3 = hb.to_rig * (hb.global_transform.affine_inverse() * p)
	if absf(local.x) > HALF_W or local.y < BOTTOM or local.y > TOP:
		return {}
	var side := "front" if local.z > 0.0 else "back"
	var it: InvItem = plates[side]
	if it == null:
		return {}
	# Good Posture: your plates wear slower.
	var pk = hb.receiver.get("perks")
	return {item = it, side = side, wear = 0.8 if pk is Perks and pk.has("good_posture") else 1.0}


## What the plate does to the round: {stopped, worn_out (failed from wear), speed_factor,
## blunt (HP), spall ({} or {zone, damage, rate}), level, material, name, side,
## cond_before, cond_after, threat}. Wears the plate.
static func resolve(hit: Dictionary, a: AmmoType, speed_ms: float, energy_j: float, rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var it = hit.item                       # an InvItem plate, or a GearInstance helmet
	var pl: Dictionary = hit.spec if hit.has("spec") else PLATES[it.def.id]
	var m: Dictionary = MATERIALS[pl.material]
	var th := threat(a)
	var fps := AmmoType.ms_to_fps(speed_ms)
	var rated: bool = th <= int(pl.stops)
	var limits: Dictionary = pl.get("max_fps", {})
	if limits.has(th) and fps > float(limits[th]):
		rated = false                       # steel: fast enough to punch through
	elif th == 2 and int(pl.stops) == 1 and limits.has(2):
		rated = true                        # steel vs M855 slowed below the limit: stopped
	var before: float = it.condition
	var worn_out := false
	if rated and before < float(m.fail_below):
		worn_out = rng.randf() < (float(m.fail_below) - before) / float(m.fail_below)
	var stopped := rated and not worn_out
	it.condition = maxf(0.0, before - float(m.wear) * float(hit.get("wear", 1.0)) * pow(maxf(energy_j, 1.0) / 1700.0, 0.7))
	var out := {
		stopped = stopped, worn_out = worn_out, level = pl.level, material = pl.material, name = pl.name,
		side = hit.side, what = hit.get("what", "plate"), cond_before = before, cond_after = it.condition, threat = th, hard = m.hard, fx = m.fx,
		speed_factor = 0.0 if stopped else float(m.worn_through if worn_out else m.through),
		blunt = energy_j * float(m.blunt) if stopped else 0.0, spall = {},
	}
	if stopped and pl.material == "steel" and rng.randf() < (0.5 if th > 0 else 0.15):
		out.spall = {zone = ["arm_l", "arm_r", "head"][rng.randi() % 3], damage = rng.randf_range(3.0, 8.0), rate = rng.randf_range(0.6, 1.6)}
	return out


## One line for the item's tooltip.
static func plate_info(it: InvItem) -> String:
	var pl: Dictionary = PLATES.get(it.def.id, {})
	if pl.is_empty():
		return ""
	var stops := []
	for i in int(pl.stops) + 1:
		stops.append(THREAT_NAMES[i])
	var state := "new" if it.condition >= 0.999 else ("worn" if it.condition > float(MATERIALS[pl.material].fail_below) else "worn out: may fail")
	return "Level %s, %d%% (%s). Stops %s rounds" % [pl.level, roundi(it.condition * 100.0), state, ", ".join(stops)]


## How often each level turns up on people (weights).
const LEVEL_WEIGHTS := {"plate_iiia": 30, "plate_iii": 35, "plate_iiip": 20, "plate_iv": 15}


## A plate of this kind at `condition`.
static func plate(id: String, condition := 1.0) -> InvItem:
	var it := InvItem.create(id)
	it.condition = clampf(condition, 0.0, 1.0)
	return it


## Put a plate carrier on `eq` (anything in their old vest goes to their pockets).
## front/back: plate ids, "" for none, "random" to roll (back: 60% the same level,
## else none). Plates from the roll are a bit used (60-100%).
static func dress(eq: Equipment, rng: RandomNumberGenerator, front := "random", back := "random", carrier := "") -> GearInstance:
	if carrier == "":
		carrier = "plate_carrier" if rng.randf() < 0.7 else "plate_carrier_lp"
	var item := GearDB.get_item(carrier)
	var g := GearInstance.create(carrier, rng.randi() % maxi(1, item.colors.size()))
	var used := front == "random"
	if front == "random":
		var total := 0
		for k: String in LEVEL_WEIGHTS:
			total += LEVEL_WEIGHTS[k]
		var roll := rng.randi() % total
		for k: String in LEVEL_WEIGHTS:
			roll -= LEVEL_WEIGHTS[k]
			if roll < 0:
				front = k
				break
	if back == "random":
		back = front if rng.randf() < 0.6 else ""
	for side in [[0, front], [1, back]]:
		if side[1] != "":
			g.grids[side[0]].place(plate(side[1], rng.randf_range(0.6, 1.0) if used else 1.0), Vector2i.ZERO)
	var old := eq.equip(g)
	if old:
		for gr: InvGrid in old.grids:
			for e: Dictionary in gr.entries.duplicate():
				eq.store(e.item)
	return g
