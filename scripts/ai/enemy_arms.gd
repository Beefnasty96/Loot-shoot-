class_name EnemyArms
extends RefCounted
## What a hostile carries and how they handle it. Any gun in WeaponDB works: this
## builds it loaded (with spare magazines or loose rounds in their pockets) and turns
## its data (kind, action, fire modes, rpm) into how they shoot it: how many rounds a
## squeeze, how long between them, how they reload and how well they aim.
##
## Enemy.setup(rng, with, role) takes with = "knife", "pistol" (a sidearm), "gun" (any
## gun, rolled by roll()) or a WeaponDB id for that exact gun. A gun added to WeaponDB
## later turns up without touching this file. (The themed factions have lists of their
## own: Faction.)

## Share of all hostiles that carry each kind of gun (split evenly among the guns of that kind).
const KIND_SHARE := {"pistol": 0.45, "smg": 0.20, "shotgun": 0.12, "rifle": 0.23}
## A gun's own share of its kind's: a sniper is rare.
const RARE := {"r700": 0.35, "m60": 0.3, "deagle": 0.5}
const OPTICS := ["rds_micro", "holo", "prism_4x"]


## Every gun a hostile can carry (sidearms and long guns, not knives).
static func carried() -> Array[String]:
	var out: Array[String] = []
	for id: String in WeaponDB.WEAPONS:
		if String(WeaponDB.WEAPONS[id].get("slot", "")) in ["primary", "sidearm"]:
			out.append(id)
	return out


## A random gun by KIND_SHARE. only_kind = "pistol": sidearms only.
static func roll(rng: RandomNumberGenerator, only_kind := "") -> String:
	var ids := carried()
	var per_kind := {}
	for id in ids:
		var k := String(WeaponDB.weapon(id).kind)
		per_kind[k] = int(per_kind.get(k, 0)) + 1
	var weights := {}
	var total := 0.0
	for id in ids:
		var k := String(WeaponDB.weapon(id).kind)
		if only_kind != "" and k != only_kind:
			continue
		var w := float(KIND_SHARE.get(k, 0.1)) / float(per_kind[k]) * float(RARE.get(id, 1.0))
		weights[id] = w
		total += w
	var pick := rng.randf() * total
	var last := ""
	for id: String in weights:
		last = id
		pick -= weights[id]
		if pick <= 0.0:
			return id
	return last


## The gun, loaded and chambered, with what they carry to reload it:
## {item: InvItem, spares: Array[InvItem], ammo: AmmoType}.
## faction: whether it may have an optic, and a suppressor (Faction).
static func build(id: String, rng: RandomNumberGenerator, faction := "") -> Dictionary:
	var w := WeaponDB.weapon(id)
	var loads := AmmoDB.all_for(String(w.caliber))
	var ammo: AmmoType = loads[rng.randi() % loads.size()]
	var gun := InvItem.create(id)
	var spares: Array[InvItem] = []
	var n_spare := rng.randi_range(1, 2)
	var revolver := String(w.action) == "revolver"
	var mag := gun.wpn_mag
	if mag and mag.def.mag_tube:
		# A tube, box or cylinder is loaded a round at a time: spare rounds come loose.
		while mag.tube_push(ammo):
			pass
		# (A double barrel's two would be gone in one reload: a pocketful instead.)
		var loose: int = mag.def.mag_capacity * n_spare if mag.def.mag_capacity >= 4 else 4 + 4 * n_spare
		spares.append(InvItem.create(ammo.id, loose))
	else:
		# enemy_mag: the magazine they load when it isn't the first of its family (the Vector's 25-rounder).
		var mag_id := String(w.get("enemy_mag", mag_for(gun)))
		gun.wpn_mag = InvItem.magazine(ammo, ItemDB.get_def(mag_id).mag_capacity, mag_id)
		# A gun can name a smaller magazine for the pockets (the PPSh's drum won't go in a
		# pouch: the spares are its 35-round boxes).
		var spare_id := String(w.get("enemy_spares", mag_id))
		for i in n_spare:
			spares.append(InvItem.magazine(ammo, ItemDB.get_def(spare_id).mag_capacity, spare_id))
	if not revolver:
		gun.wpn_chamber = ammo
	# A long gun that folds is carried with its stock out, where it can go in the shoulder.
	var stock := gun.mods.get("stock") as InvItem
	if stock and String(w.slot) == "primary" and WeaponDB.part(stock.def.part_id).has("fold"):
		stock.set_meta("extended", true)
	var who := Faction.info(faction)
	if who.optics:
		_dress(gun, rng)
	if float(who.suppressed) > 0.0 and rng.randf() < float(who.suppressed):
		Faction.suppress(gun)
	return {item = gun, spares = spares, ammo = ammo}


## The magazine a gun comes with: the first one of its family.
static func mag_for(gun: InvItem) -> String:
	var fam: Array = WeaponDB.slots_of(gun).magazine.accepts
	for d: ItemDef in ItemDB.all():
		if d.is_mag() and d.mag_family in fam:
			return d.id
	return ""


## Now and then an optic on a gun that takes one.
static func _dress(gun: InvItem, rng: RandomNumberGenerator) -> void:
	var slots := WeaponDB.slots_of(gun)
	var optic := InvItem.create(OPTICS[rng.randi() % OPTICS.size()])
	var scoped := gun.def.weapon_id == "r700"
	if scoped:
		optic = InvItem.create("scope_mildot")
	if rng.randf() >= (0.6 if scoped else 0.25):
		return
	if slots.has("optic") and WeaponDB.accepts(gun, "optic", optic):
		gun.mods.optic = optic
	elif slots.has("upper_rail") and WeaponDB.accepts(gun, "upper_rail", optic):
		gun.mods.upper_rail = optic


## How they handle this gun (all of it from the weapon's own data):
##   pose "pistol" / "rifle": how the hands hold it
##   squeeze: rounds per trigger squeeze (min, max); gap: seconds between rounds in one;
##   rest: pause between squeezes
##   reload: seconds to swap a magazine; per_round > 0: a tube or cylinder, loaded a round
##   at a time from loose rounds, per_round seconds each
##   err / err_dist: aim error in degrees at point blank / added per metre
##   climb: how much worse each round of a squeeze is (times the gun's recoil)
##   revolver: the cylinder is the magazine, nothing is chambered
static func profile(gun: InvItem) -> Dictionary:
	var w := WeaponDB.weapon(gun.def.weapon_id)
	var kind := String(w.kind)
	var action := String(w.action)
	var modes: Array = w.get("modes", [])
	var rpm := float(w.get("rpm", 0.0))
	var p := {
		pose = "pistol" if String(w.slot) == "sidearm" else "rifle",
		squeeze = Vector2i(2, 2), gap = Vector2(0.18, 0.3), rest = Vector2(0.45, 0.9),
		reload = 2.3 if kind == "pistol" else 2.7, per_round = 0.0,
		err = 1.5, err_dist = 0.08, climb = 0.0, revolver = action == "revolver",
	}
	var tube: bool = gun.wpn_mag != null and gun.wpn_mag.def.mag_tube
	if tube:
		p.per_round = 0.45 if action == "revolver" else (0.7 if action == "bolt" else (0.5 if action == "lever" else 0.55))
	if action == "revolver":
		p.squeeze = Vector2i(1, 1)
		p.rest = Vector2(0.55, 1.0)
		p.err = 1.6
	elif action == "bolt":
		p.squeeze = Vector2i(1, 1)
		p.rest = Vector2(1.7, 2.7)         # works the bolt
		p.err = 0.5
		p.err_dist = 0.012
	elif action == "lever":
		p.squeeze = Vector2i(1, 1)
		p.rest = Vector2(0.7, 1.2)         # works the lever
		p.err = 0.9
		p.err_dist = 0.03
	elif action == "pump":
		p.squeeze = Vector2i(1, 1)
		p.rest = Vector2(0.9, 1.45)        # pumps it
		p.err = 1.2
		p.err_dist = 0.04
	elif "auto" in modes and rpm > 0.0:
		var g := 60.0 / rpm
		p.gap = Vector2(g, g * 1.1)
		p.rest = Vector2(0.6, 1.2)
		p.climb = 0.1
		if kind == "pistol":                # a machine pistol: spray and pray
			p.squeeze = Vector2i(4, 8)
			p.err = 2.4
			p.err_dist = 0.12
			p.reload = 2.1
		elif kind == "smg":
			p.squeeze = Vector2i(3, 6)
			p.err = 1.3
			p.err_dist = 0.05
		else:
			p.squeeze = Vector2i(3, 5)
			p.err = 1.0
			p.err_dist = 0.035
	elif "burst" in modes and rpm > 0.0:
		var g := 60.0 / rpm
		p.squeeze = Vector2i(3, 3)
		p.gap = Vector2(g, g * 1.1)
		p.rest = Vector2(0.55, 1.0)
		p.err = 0.9
		p.err_dist = 0.03
		p.climb = 0.08
	elif kind != "pistol":
		# A semi-auto long gun (the Benelli, say): steady pairs and triples.
		p.squeeze = Vector2i(2, 3)
		p.gap = Vector2(0.3, 0.5)
		p.rest = Vector2(0.7, 1.2)
		p.err = 1.2 if kind == "shotgun" else 1.0
		p.err_dist = 0.04 if kind == "shotgun" else 0.035
	return p
