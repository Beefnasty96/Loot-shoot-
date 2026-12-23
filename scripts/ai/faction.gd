class_name Faction
extends RefCounted
## Who's holding the building. A faction decides what its people wear (LOOKS), which guns
## they carry, the armour their plates go in, how good they are on the whole and what
## their ranks are called. Everyone in the three themed factions carries a gun.
##
##   mercs      the hostiles there have always been: tactical gear, any gun in the game
##   gangsters  the 1920s mob: Thompsons, Government Models, revolvers and pump shotguns
##   cowboys    Pythons, lever-action Marlins and pump shotguns
##   ninjas     submachine guns and pistols, every one of them suppressed
##
## MissionLevel.faction picks one for a level: the job on the laptop says who's there, and
## Test levels has a "Hostiles" button. To add a faction: an entry in FACTIONS and one in
## LOOKS (its gear goes in GearDB).

const MERCS := "mercs"
const ALL := ["mercs", "gangsters", "cowboys", "ninjas"]

## name / one: the faction and one of its people. count: the HUD's word for them.
## ranks: what each EnemyRank is called. mix: weights for the level's rank and file.
## guns / leader_guns: WeaponDB id -> weight. suppressed: chance of a suppressor on a gun
## that takes one. optics: whether a gun can come with an optic. carrier: the GearDB item
## their plates go in; armour: how likely they are to have any, next to the usual for their
## rank (a leader always does). pockets: what they put on, the first there's room for, when
## nothing they wear holds a magazine. frags: how likely grenades are, next to the usual;
## throwable: what they throw (an "m67", or cowboys' "dynamite").
const FACTIONS := {
	mercs = {name = "Mercenaries", one = "Hostile", count = "Hostiles", ranks = {}, mix = EnemyRank.DEFAULT_MIX,
		guns = {}, leader_guns = {}, suppressed = 0.0, optics = true, carrier = "", armour = 1.0, pockets = ["battle_belt"], frags = 1.0},
	gangsters = {name = "Gangsters", one = "Gangster", count = "Gangsters",
		ranks = {thug = "Goon", regular = "Soldier", veteran = "Enforcer", leader = "Boss"},
		mix = {thug = 40, regular = 45, veteran = 15},
		guns = {thompson = 38, m1911 = 20, m1911_ww1 = 12, python = 13, m500 = 17},
		leader_guns = {thompson = 70, m500 = 15, m1911 = 15},
		suppressed = 0.0, optics = false, carrier = "bulletproof_vest", armour = 0.6, pockets = ["shoulder_holster", "violin_case"], frags = 1.0},
	cowboys = {name = "Cowboys", one = "Cowboy", count = "Cowboys",
		ranks = {thug = "Ranch hand", regular = "Gunslinger", veteran = "Outlaw", leader = "Gang leader"},
		mix = {thug = 25, regular = 50, veteran = 25},
		guns = {python = 40, marlin1894 = 38, m500 = 22},
		leader_guns = {marlin1894 = 55, python = 45},
		suppressed = 0.0, optics = false, carrier = "iron_breastplate", armour = 0.6, pockets = ["gun_belt", "saddlebags"], frags = 1.3, throwable = "dynamite"},
	ninjas = {name = "Ninjas", one = "Ninja", count = "Ninjas",
		ranks = {thug = "Initiate", regular = "Shinobi", veteran = "Shadow", leader = "Master"},
		mix = {thug = 15, regular = 50, veteran = 35},
		guns = {mp5a4 = 30, ump45 = 24, mac10 = 18, m1911_tac = 14, glock30 = 14},
		leader_guns = {mp5a4 = 50, ump45 = 50},
		suppressed = 1.0, optics = true, carrier = "lacquered_cuirass", armour = 0.8, pockets = ["utility_sash", "ninja_sword"], frags = 0.6},
}

## Outfits, whole looks at a time so the pieces go together. weight: how often;
## wear: slot -> [[GearDB id, weight, colours (names; any if left out)], ...];
## chance: slot -> how often (always, if left out); match: slots that share the first
## one's colour (a suit's jacket and trousers). leader: only for leaders.
const LOOKS := {
	gangsters = [
		{weight = 42, match = [["torso_outer", "legs"]],
			wear = {head = [["fedora", 100, ["charcoal", "black", "brown", "grey", "navy"]]], torso_inner = [["dress_shirt", 100, ["white", "light_blue", "light_grey", "stripe_navy"]]],
				torso_outer = [["suit_jacket", 100, ["pin_charcoal", "pin_navy", "pin_black", "pin_brown", "charcoal"]]], legs = [["suit_pants", 100]],
				accessory = [["necktie", 100]], feet = [["spats", 55], ["dress_shoes", 45]], back = [["violin_case", 100]], face = [["sunglasses", 100]]},
			chance = {back = 0.15, face = 0.08}},
		{weight = 33, match = [],
			wear = {head = [["flat_cap", 75], ["fedora", 25, ["charcoal", "brown", "grey"]]], torso_inner = [["dress_shirt", 100]],
				torso_outer = [["waistcoat", 100]], legs = [["suit_pants", 100, ["pin_charcoal", "pin_navy", "pin_brown", "charcoal"]]],
				accessory = [["necktie", 100]], vest = [["shoulder_holster", 100]], feet = [["dress_shoes", 80], ["spats", 20]]},
			chance = {accessory = 0.65, vest = 0.85, head = 0.9}},
		{weight = 25, match = [],
			wear = {head = [["fedora", 85, ["charcoal", "black", "brown", "grey", "navy"]], ["flat_cap", 15]], torso_inner = [["dress_shirt", 100, ["white", "light_blue", "light_grey"]]],
				torso_outer = [["overcoat", 100]], legs = [["suit_pants", 100, ["pin_charcoal", "pin_black", "pin_navy", "charcoal"]]],
				accessory = [["necktie", 100]], feet = [["spats", 45], ["dress_shoes", 55]], back = [["violin_case", 100]]},
			chance = {back = 0.4}},
		{weight = 100, leader = true, match = [["torso_outer", "legs"]],
			wear = {head = [["fedora", 100, ["cream", "black"]]], torso_inner = [["dress_shirt", 100, ["white"]]],
				torso_outer = [["suit_jacket", 100, ["pin_white", "pin_black"]]], legs = [["suit_pants", 100]],
				accessory = [["necktie", 100, ["red", "mustard", "burgundy"]]], feet = [["spats", 100, ["black", "burgundy"]]]},
			chance = {}},
	],
	cowboys = [
		{weight = 30, match = [],
			wear = {head = [["cowboy_hat", 65], ["outlaw_hat", 35]], torso_inner = [["western_shirt", 85], ["flannel", 15]], torso_outer = [["duster", 100]],
				legs = [["jeans", 50, ["denim", "dark_denim", "black"]], ["chaps", 50]], belt = [["gun_belt", 100]], feet = [["spurred_boots", 65], ["cowboy_boots", 35]],
				face = [["bandana", 100, ["red", "black", "navy"]]], accessory = [["neckerchief", 100]], hands = [["work_gloves", 100, ["tan", "brown"]]]},
			chance = {face = 0.45, accessory = 0.3, hands = 0.3}},
		{weight = 38, match = [],
			wear = {head = [["cowboy_hat", 75], ["outlaw_hat", 25]], torso_inner = [["western_shirt", 80], ["flannel", 20]], torso_outer = [["leather_vest", 85], ["denim_jacket", 15]],
				legs = [["jeans", 60, ["denim", "dark_denim", "light_denim"]], ["chaps", 40]], belt = [["gun_belt", 100]], feet = [["spurred_boots", 50], ["cowboy_boots", 50]],
				face = [["bandana", 100, ["red", "black", "navy"]]], accessory = [["neckerchief", 60], ["bandolier", 40]], hands = [["work_gloves", 100, ["tan", "brown"]]],
				back = [["saddlebags", 100]]},
			chance = {face = 0.2, accessory = 0.6, hands = 0.25, back = 0.12}},
		{weight = 20, match = [],
			wear = {head = [["cowboy_hat", 60], ["outlaw_hat", 40]], torso_inner = [["western_shirt", 100]], torso_outer = [["poncho", 100]],
				legs = [["jeans", 60, ["denim", "dark_denim", "black"]], ["chaps", 40]], belt = [["gun_belt", 100]], feet = [["spurred_boots", 60], ["cowboy_boots", 40]],
				back = [["saddlebags", 100]]},
			chance = {back = 0.25}},
		{weight = 12, match = [],
			wear = {head = [["cowboy_hat", 100]], torso_inner = [["western_shirt", 60], ["flannel", 40]], legs = [["chaps", 60], ["jeans", 40, ["denim", "dark_denim"]]],
				belt = [["gun_belt", 100]], feet = [["cowboy_boots", 60], ["spurred_boots", 40]], accessory = [["bandolier", 70], ["neckerchief", 30]], face = [["bandana", 100, ["red", "navy"]]]},
			chance = {accessory = 0.9, face = 0.3}},
		{weight = 100, leader = true, match = [],
			wear = {head = [["outlaw_hat", 100, ["black"]]], torso_inner = [["western_shirt", 100, ["red", "black", "cream"]]], torso_outer = [["duster", 100, ["black", "charcoal"]]],
				legs = [["jeans", 100, ["black", "dark_denim"]]], belt = [["gun_belt", 100, ["black"]]], feet = [["spurred_boots", 100, ["black"]]],
				accessory = [["neckerchief", 100, ["red", "black"]]], hands = [["gloves", 100, ["black"]]]},
			chance = {hands = 0.6}},
	],
	ninjas = [
		{weight = 100, match = [["head", "face", "torso_inner", "legs"]],
			wear = {head = [["ninja_hood", 100, ["ink", "charcoal", "navy"]]], face = [["ninja_mask", 100]], torso_inner = [["ninja_jacket", 100]], legs = [["ninja_pants", 100]],
				feet = [["tabi", 100]], hands = [["arm_wraps", 100, ["charcoal", "ink", "maroon"]]], belt = [["utility_sash", 100]], back = [["ninja_sword", 100, ["lacquer_black", "lacquer_red"]]]},
			chance = {back = 0.55, hands = 0.9}},
		{weight = 100, leader = true, match = [["head", "torso_inner", "legs"]],
			wear = {head = [["ninja_hood", 100, ["maroon", "ink"]]], face = [["war_mask", 100]], torso_inner = [["ninja_jacket", 100]], legs = [["ninja_pants", 100]],
				feet = [["tabi", 100, ["ink"]]], hands = [["arm_wraps", 100, ["ink"]]], belt = [["utility_sash", 100, ["ink", "maroon"]]], back = [["ninja_sword", 100, ["lacquer_red", "lacquer_black"]]]},
			chance = {}},
	],
}

## Test levels: who's in them ("" = as the level says, "random" = roll one each time).
static var test_pick := ""


## What a faction's people throw: "m67" or "dynamite".
static func throwable(id: String) -> String:
	return String(info(id).get("throwable", "m67"))


static func info(id: String) -> Dictionary:
	return FACTIONS.get(id, FACTIONS.mercs)


static func themed(id: String) -> bool:
	return LOOKS.has(id)


static func pick(rng: RandomNumberGenerator) -> String:
	return ALL[rng.randi() % ALL.size()]


## "Goon", "Shinobi"... (the plain rank for the mercenaries).
static func rank_name(id: String, rank: String) -> String:
	return String(info(id).ranks.get(rank, EnemyRank.info(rank).name))


static func title(id: String, rank: String) -> String:
	return "%s - %s" % [info(id).one, rank_name(id, rank)]


static func _weighted(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for k: String in weights:
		total += float(weights[k])
	var roll := rng.randf() * total
	var last := ""
	for k: String in weights:
		last = k
		roll -= float(weights[k])
		if roll <= 0.0:
			break
	return last


## A gun they'd carry. kind "pistol": a sidearm.
static func roll_gun(id: String, rng: RandomNumberGenerator, leader := false, kind := "") -> String:
	if not themed(id):
		return EnemyArms.roll(rng, kind)
	var guns: Dictionary = info(id).leader_guns if leader else info(id).guns
	if kind != "":
		var of_kind := {}
		for g: String in guns:
			if String(WeaponDB.weapon(g).slot) == "sidearm":
				of_kind[g] = guns[g]
		if not of_kind.is_empty():
			guns = of_kind
	return _weighted(guns, rng)


## Screw a suppressor on (with the threaded barrel it needs, for a pistol). True if it took one.
static func suppress(gun: InvItem) -> bool:
	const THREADED := {glock30 = "barrel_g30_threaded", m1911 = "barrel_1911_threaded", m1911_ww1 = "barrel_1911_threaded", m1911_tac = "barrel_1911_threaded"}
	const CANS := ["supp_45", "supp_mp5", "supp_mac10", "supp_ump45", "supp_556", "supp_762"]
	var on := gun
	if THREADED.has(gun.def.weapon_id):
		on = InvItem.create(THREADED[gun.def.weapon_id])
		gun.mods.barrel = on
	for c: String in CANS:
		var can := InvItem.create(c)
		if WeaponDB.accepts(on, "muzzle", can):
			on.mods.muzzle = can
			return true
	return false


# ------------------------------------------------------------------ clothes

## A colour of `item` by name (GearDB.COLOR_NAMES or PATTERNS); -1 if it doesn't come in it.
static func colour_index(item: GearItem, name: String) -> int:
	if GearDB.PATTERNS.has(name):
		return item.patterns.find(name)
	for i in item.colors.size():
		if item.patterns[i] == "" and item.colors[i] == GearDB.COLOR_NAMES.get(name, Color(0, 0, 0, 0)):
			return i
	return -1


## Dress someone in one of the faction's looks. Whatever was in the pockets of what they
## had on goes into the new clothes.
static func dress(eq: Equipment, id: String, rng: RandomNumberGenerator, leader := false) -> void:
	var looks: Array = (LOOKS[id] as Array).filter(func(l): return bool(l.get("leader", false)) == leader)
	var weights := {}
	for i in looks.size():
		weights[str(i)] = looks[i].weight
	var look: Dictionary = looks[int(_weighted(weights, rng))]
	var had: Array[InvItem] = []
	for slot: String in eq.worn.keys():
		var old := eq.unequip(slot)
		for g: InvGrid in old.grids:
			for e: Dictionary in g.entries:
				had.append(e.item)
	var colour := {}          # slot -> colour index
	var on := {}              # slot -> gear id
	for slot: String in look.wear:
		var roll := rng.randf()
		var options: Dictionary = {}
		for i in (look.wear[slot] as Array).size():
			options[str(i)] = look.wear[slot][i][1]
		var opt: Array = look.wear[slot][int(_weighted(options, rng))]
		var item := GearDB.get_item(opt[0])
		var c := rng.randi() % maxi(1, item.colors.size())
		if opt.size() > 2:
			c = maxi(0, colour_index(item, opt[2][c % (opt[2] as Array).size()]))
		if roll >= float(look.chance.get(slot, 1.0)):
			continue
		on[slot] = opt[0]
		colour[slot] = c
	for group: Array in look.match:
		for slot: String in group.slice(1):
			if on.has(slot) and on.has(group[0]):
				colour[slot] = mini(colour[group[0]], GearDB.get_item(on[slot]).colors.size() - 1)
	for slot: String in on:
		eq.equip(GearInstance.create(on[slot], colour[slot]))
	for it in had:
		stow(eq, id, it)


## Into a pocket; if nothing they have on holds it, the faction's own answer (a gun belt,
## a sash, a shoulder rig) goes on first, if there's room for it.
static func stow(eq: Equipment, id: String, it: InvItem) -> bool:
	if eq.store(it):
		return true
	for extra: String in info(id).pockets:
		var slot := GearDB.get_item(extra).slot
		if eq.get_slot(slot) == null:
			eq.equip(GearInstance.create(extra))
			if eq.store(it):
				return true
	return false


## Plates, in the faction's own armour.
static func armour(eq: Equipment, id: String, rng: RandomNumberGenerator, front: String, back := "random") -> void:
	var extra := eq.get_slot("accessory")
	if extra and extra.item.id == "bandolier" and themed(id):
		# It doesn't go over a breastplate.
		eq.unequip("accessory")
		for g: InvGrid in extra.grids:
			for e: Dictionary in g.entries:
				eq.store(e.item)
	Armor.dress(eq, rng, front, back, String(info(id).carrier))
