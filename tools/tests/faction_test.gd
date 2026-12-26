extends SceneTree
## Factions (gangsters, cowboys, ninjas, football players, pirates, the cartel, the WWII
## Germans and US Army, and the old mercenaries): the gear exists, everyone
## in a themed faction wears its clothes and carries one of its guns (never just a knife)
## with ammunition for it, the ninjas are suppressed, plates go in the faction's own armour,
## leaders dress the part, and the mercenaries haven't changed. One team and a number each
## for the football players, a gold-plated gun for the kingpin (saved, and worth more), the
## odd bit of treasure. A whole house of each, the
## same layout whoever's in it; the mission board says who's where.
## Run: godot --headless --fixed-fps 60 -s tools/tests/faction_test.gd

const GEAR := {
	gangsters = ["fedora", "flat_cap", "suit_jacket", "suit_pants", "waistcoat", "overcoat", "necktie", "shoulder_holster", "spats", "violin_case", "bulletproof_vest"],
	cowboys = ["outlaw_hat", "western_shirt", "leather_vest", "duster", "poncho", "chaps", "gun_belt", "bandolier", "neckerchief", "spurred_boots", "saddlebags", "iron_breastplate"],
	ninjas = ["ninja_hood", "ninja_mask", "war_mask", "ninja_jacket", "ninja_pants", "tabi", "arm_wraps", "utility_sash", "ninja_sword", "lacquered_cuirass"],
	football = ["football_helmet", "football_jersey", "football_pants", "cleats", "receiver_gloves", "eye_black", "hand_warmer", "shoulder_pads", "varsity_jacket", "team_duffel"],
	pirates = ["tricorn", "captain_hat", "head_scarf", "eyepatch", "pirate_shirt", "sailor_vest", "sea_coat", "breeches", "bucket_boots", "buckle_shoes", "pirate_sash", "cutlass_baldric", "parrot", "treasure_chest", "boarding_cuirass"],
	cartel = ["skull_balaclava", "aviators", "silk_shirt", "gold_chain", "comms_headset", "assault_carrier", "concealed_vest", "thigh_rig", "trophy_belt", "ostrich_boots", "money_bag"],
	nazis = ["stahlhelm", "field_cap", "officer_cap", "field_tunic", "greatcoat", "field_trousers", "jackboots", "k98_belt", "mp40_belt", "tornister", "sappenpanzer", "binoculars"],
	us_army = ["m1_helmet", "garrison_cap", "m41_jacket", "field_trousers", "leggings", "cartridge_belt", "musette_bag", "flak_vest", "binoculars"],
}
const N := 60

var fails := 0
var f := 0
var world: Node3D
var houses: Array = []
var hi := 0
var spots := {}


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _person(fac: String, seed_: int, rank := "regular", with := "gun") -> Node:
	var e = load("res://scripts/ai/enemy.gd").new()
	world.add_child(e)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	e.setup(rng, with, "holder", rank, fac)
	e.set_meta("rng", rng.state)
	return e


## Rounds they have for the gun, besides what's in it.
func _spare_rounds(e: Node) -> int:
	var n := 0
	var cal := String(WeaponDB.weapon(e.gun_id).caliber)
	var fam: Array = WeaponDB.slots_of(e.weapon_item).magazine.accepts
	for g: InvGrid in e.model.equipment.grids(true):
		for en: Dictionary in g.entries:
			var it: InvItem = en.item
			if it.def.is_mag() and it.def.mag_family in fam:
				n += it.mag_count
			elif it.def.ammo_id != "" and AmmoDB.get_ammo(it.def.ammo_id).caliber == cal:
				n += it.count
	return n


func _catalogue() -> void:
	for fac: String in GEAR:
		var ok := true
		for id: String in GEAR[fac]:
			var g := GearDB.get_item(id)
			var d := ItemDB.get_def(id)
			if g == null or not ResourceLoader.exists(g.scene_path) or not ResourceLoader.exists(g.texture_path) or d == null \
					or not ResourceLoader.exists(d.icon_path) or not GearDB.STORED.has(id) or not GearDB.SHORTS.has(id) or not g.slot in Equipment.SLOTS:
				ok = false
				print("  missing something: " + id)
				continue
			if GearDB.GRIDS.has(id) and (GearDB.GRIDS[id] as Array).size() != (GearDB.GRID_NAMES[id] as Array).size():
				ok = false
				print("  a pocket without a name: " + id)
		check(ok, "%s: %d pieces, each with a model, texture, icon, slot and size" % [fac, GEAR[fac].size()])
	var bad := []
	for fac: String in Faction.LOOKS:
		for look: Dictionary in Faction.LOOKS[fac]:
			for slot: String in look.wear:
				for opt: Array in look.wear[slot]:
					var g := GearDB.get_item(opt[0])
					if g == null or g.slot != slot:
						bad.append("%s in %s" % [opt[0], slot])
						continue
					if opt.size() > 2 and opt[2] is String:
						if opt[2] != "team" or (g.colors.size() != Faction.TEAMS):
							bad.append("%s in the team's colours" % opt[0])
					elif opt.size() > 2:
						for c: String in opt[2]:
							if Faction.colour_index(g, c) < 0:
								bad.append("%s in %s" % [opt[0], c])
		for g: String in Faction.info(fac).guns.keys() + Faction.info(fac).leader_guns.keys():
			if WeaponDB.weapon(g).is_empty():
				bad.append("gun " + g)
	check(bad.is_empty(), "every look and gun list names real things %s" % ("" if bad.is_empty() else str(bad)))
	for id in ["bulletproof_vest", "iron_breastplate", "lacquered_cuirass", "shoulder_pads", "boarding_cuirass", "assault_carrier", "concealed_vest"]:
		var eq := Equipment.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		Armor.dress(eq, rng, "plate_iii", "plate_iii", id)
		var pl := Armor.plates_of(eq)
		check(pl.front != null and pl.back != null, "%s takes plates, front and back" % id)


func _people() -> void:
	for fac: String in GEAR:
		var guns := {}
		var armed := true
		var fed := true
		var themed := true
		var quiet := true
		var carriers := {}
		var titles := {}
		var dressed := {}
		var pants := true
		var pieces := 0
		for i in N:
			var rank: String = ["thug", "regular", "veteran"][i % 3]
			var e := _person(fac, 100 + i, rank, "knife" if i % 7 == 0 else "gun")
			armed = armed and e.weapon == "gun" and e.gun != null and e.loaded()
			guns[e.gun_id] = int(guns.get(e.gun_id, 0)) + 1
			if _spare_rounds(e) <= 0:
				fed = false
				print("  nothing to reload with: %s, %s" % [e.gun_id, e.model.equipment.worn.values().map(func(g): return g.item.id)])
			quiet = quiet and float(e._stats.get("loudness", 1.0)) <= 0.5
			titles[e.title] = true
			var eq: Equipment = e.model.equipment
			var own := 0
			for g: GearInstance in eq.worn.values():
				dressed[g.item.id] = true
				own += 1 if g.item.id in GEAR[fac] else 0
			pieces += own
			if own < (1 if fac == "cartel" else 2):          # (they mix it with everyday clothes)
				themed = false
				print("  not much of a uniform: ", eq.worn.values().map(func(g): return g.item.id))
			pants = pants and eq.get_slot("legs") != null and eq.get_slot("feet") != null and (eq.get_slot("torso_inner") != null or eq.get_slot("torso_outer") != null)
			var v := eq.get_slot("vest")
			if v and GearDB.GRID_ACCEPTS.has(v.item.id):
				carriers[v.item.id] = int(carriers.get(v.item.id, 0)) + 1
			e.free()
		var listed: Array = Faction.info(fac).guns.keys()
		check(armed, "%s: all %d have a loaded gun, the ones sent with a knife too" % [fac, N])
		check(guns.keys().all(func(g): return g in listed) and guns.size() >= 3, "%s: only their own guns %s" % [fac, guns])
		check(fed, "%s: and something in their pockets to reload it" % fac)
		check(themed and pants and pieces >= N * 3, "%s: dressed for it, head to foot (%.1f of their own pieces each, %d different ones seen)" % [fac, float(pieces) / N, dressed.size()])
		check(carriers.keys() == [Faction.info(fac).carrier], "%s: plates only in their own armour %s" % [fac, carriers])
		check(titles.size() == 3 and titles.keys().all(func(t): return String(t).begins_with(Faction.info(fac).one)), "%s: ranks by their own names %s" % [fac, titles.keys()])
		if fac == "ninjas":
			check(quiet, "every one of their guns is suppressed")
	# A suit's a suit.
	var matched := true
	for i in 40:
		var eq := Equipment.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = i
		Faction.dress(eq, "gangsters", rng)
		var j := eq.get_slot("torso_outer")
		if j and j.item.id == "suit_jacket":
			matched = matched and j.color_name() == eq.get_slot("legs").color_name()
	check(matched, "a suit's trousers match its jacket")
	# Leaders.
	for fac: String in GEAR:
		var boss := _person(fac, 7)
		var before := _spare_rounds(boss)
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		boss.promote("leader", rng)
		var eq: Equipment = boss.model.equipment
		var pl := Armor.plates_of(eq)
		check(boss.title == Faction.title(fac, "leader") and pl.front != null and pl.carrier.item.id == Faction.info(fac).get("leader_carrier", Faction.info(fac).carrier), "%s: %s, in plates" % [fac, boss.title])
		check(before > 0 and _spare_rounds(boss) == before, "%s: what was in the pockets is still there after changing (%d rounds)" % [fac, before])
		boss.rearm(Faction.roll_gun(fac, rng, true), rng)
		check((boss.weapon_item.finish() == "gold") == (fac == "cartel"), "%s: his gun is %s" % [fac, boss.weapon_item.full_name()])
		check(boss.gun_id in Faction.info(fac).leader_guns and _spare_rounds(boss) > 0, "%s: with a leader's gun (%s)" % [fac, boss.gun_id])
		boss.free()


## Same colours, their own numbers, and pads with the same number as the jersey.
func _team() -> void:
	var numbers := {}
	var one := true
	var pads := 0
	var match_ := true
	for i in 40:
		var e = load("res://scripts/ai/enemy.gd").new()
		e.outfit_team = 3
		world.add_child(e)
		var rng := RandomNumberGenerator.new()
		rng.seed = 900 + i
		e.setup(rng, "gun", "holder", "veteran" if i % 2 else "regular", "football")
		var eq: Equipment = e.model.equipment
		for g: GearInstance in eq.worn.values():
			if not g.item.accents.is_empty():
				one = one and g.color_index == 3
		var j := eq.get_slot("torso_outer")
		if j and j.item.numbered:
			numbers[j.number] = true
			one = one and j.number >= 1 and j.number <= 99
			var v := eq.get_slot("vest")
			if v and v.item.numbered:
				pads += 1
				match_ = match_ and v.number == j.number
		e.free()
	check(one, "football: everyone's in the team's colours")
	check(numbers.size() > 15, "with their own numbers (%d different ones)" % numbers.size())
	check(pads > 0 and match_, "and pads with the number that's on the jersey (%d of them)" % pads)
	var SC = load("res://scripts/save/save_codec.gd")
	var jersey := GearInstance.create("football_jersey", 2)
	jersey.number = 42
	check(SC.gear_from(JSON.parse_string(JSON.stringify(SC.gear_to(jersey)))).number == 42, "the number's saved")
	check(jersey.accent() != GearInstance.create("football_jersey", 0).accent(), "each team has its own second colour")
	check(GearInstance.create("tshirt", 0).number == 0, "and a T-shirt has no number")


func _gold() -> void:
	var SC = load("res://scripts/save/save_codec.gd")
	for id: String in Faction.info("cartel").leader_guns:
		var gun := InvItem.create(id)
		var plain := InvItem.create(id)
		gun.set_meta("finish", "gold")
		var painted := func(it: InvItem) -> int:
			var m: Node3D = (load(it.def.scene_path) as PackedScene).instantiate()
			world.add_child(m)
			WeaponDB.assemble(it, m)
			var n := 0
			for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
				for s in mi.mesh.get_surface_count():
					n += 1 if mi.get_surface_override_material(s) != null else 0
			m.free()
			return n
		var a: int = painted.call(gun)
		var b: int = painted.call(plain)
		check(a > 0 and b == 0 and gun.full_name().begins_with("Gold-plated"), "%s: gold where it was steel (%d surfaces), and a plain one stays plain" % [gun.full_name(), a])
		var back = SC.item_from(JSON.parse_string(JSON.stringify(SC.item_to(gun))))
		check(back.finish() == "gold" and SC.item_from(JSON.parse_string(JSON.stringify(SC.item_to(plain)))).finish() == "", "saved that way")
		var S = load("res://scripts/levels/shop_counter.gd")
		check(S.value_of(gun) > S.value_of(plain), "and worth more ($%d, plain $%d)" % [S.value_of(gun), S.value_of(plain)])


func _treasure() -> void:
	var cash := 0
	var gold := 0
	for i in 300:
		var eq := Equipment.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = i
		Faction.dress(eq, "cartel" if i % 2 else "pirates", rng)
		var b := eq.get_slot("back")
		if b:
			for e: Dictionary in (b.grids[0] as InvGrid).entries:
				cash += 1 if e.item.def.id == "cash" else 0
				gold += 1 if e.item.def.id == "gold" else 0
	check(cash > 10 and gold < cash / 4, "some money in the money bags and treasure chests (%d rolls of cash, %d gold bars in 300 people)" % [cash, gold])


func _mercs() -> void:
	var a := _person("mercs", 11)
	var b = load("res://scripts/ai/enemy.gd").new()
	world.add_child(b)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	b.setup(rng, "gun", "holder")
	check(a.title == "Hostile - Regular" and b.title == a.title and b.gun_id == a.gun_id, "the mercenaries are who they were (%s, %s)" % [a.title, a.gun_id])
	var k := _person("mercs", 12, "regular", "knife")
	check(k.weapon == "knife", "and some of them still bring a knife")
	var same := true
	for fac: String in GEAR:
		for with in ["gun", "knife"]:
			var m := _person("mercs", 40, "regular", with)
			var t := _person(fac, 40, "regular", with)
			same = same and m.get_meta("rng") == t.get_meta("rng")
			m.free()
			t.free()
	check(same, "the level's generator makes the same draws whoever they are")
	for e in [a, b, k]:
		e.free()


func _board() -> void:
	var P = root.get_node("/root/Profiles")
	P.dir = "user://test_faction_characters/"
	var p: Profile = Profile.new()
	var ok := true
	var guns := true
	var seen := {}
	for i in 60:
		P.roll_offers(p)
		var who := {}
		for o: Dictionary in p.offers:
			who[o.faction] = true
			seen[o.faction] = true
			var g: Dictionary = Faction.info(o.faction).leader_guns
			guns = guns and (g.is_empty() or g.has(o.leader_gun))
		ok = ok and who.size() == 3
	check(ok and seen.size() == Faction.ALL.size(), "the board has a different crowd on each job, and every one of them comes up")
	check(guns, "with a gun their leader would carry")
	var back: Dictionary = JSON.parse_string(JSON.stringify(p.to_dict()))
	check(String(back.offers[0].faction) == String(p.offers[0].faction), "it's saved with the job")
	check(load("res://scripts/ui/laptop_screen.gd").intel({type = "bank", faction = "ninjas", leader_gun = "mp5a4"}).contains("ninjas"), "Case the Joint counts ninjas")


func _process(_d: float) -> bool:
	f += 1
	if f == 2:
		world = Node3D.new()
		root.add_child(world)
		_catalogue()
		_people()
		_team()
		_gold()
		_treasure()
		_mercs()
		_board()
	if f >= 3 and hi < Faction.ALL.size() and f % 4 == 0:
		# The same house, each crowd in turn.
		var fac: String = Faction.ALL[hi]
		if houses.size() <= hi:
			var h = load("res://scenes/suburban_house.tscn").instantiate()
			h.layout_seed = 4242
			h.faction = fac
			root.add_child(h)
			houses.append(h)
			return false
		var lv = houses[hi]
		if not lv.is_loaded:
			return false
		var who: Array = lv.enemies
		spots[fac] = who.map(func(e): return e.post.snapped(Vector3.ONE * 0.01))
		var lead: Array = who.filter(func(e): return e.rank == "leader")
		check(who.size() >= 4 and who.all(func(e): return e.faction == fac) and lead.size() == 1, "a house of %s: %d of them, one %s" % [Faction.info(fac).name.to_lower(), who.size(), Faction.rank_name(fac, "leader")])
		if fac != "mercs":
			check(who.all(func(e): return e.weapon == "gun") and lead[0].gun_id in Faction.info(fac).leader_guns, "and everyone's got a gun, the %s a good one (%s)" % [Faction.rank_name(fac, "leader"), lead[0].gun_id])
			check(lv.rank_mix == Faction.info(fac).mix, "in their own mix of ranks")
		lv._process(0.1)
		check(String(lv._hud.objective_text).begins_with(Faction.info(fac).count + ":"), "the counter says %s" % lv._hud.objective_text)
		lv.queue_free()
		hi += 1
	if hi == Faction.ALL.size() and f % 4 == 3:
		check(spots.values().all(func(s): return s == spots.mercs), "in the same places, whoever they are")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
		return true
	return false
