extends Node
## Autoload "Profiles": the saved characters (one JSON file each in
## user://characters/) and the one being played (`current`).
## Saving writes a temporary file and renames it over the old one, so a crash or a
## dead battery mid-save can't leave a half-written character.

const DIR := "user://characters/"
## Where a character goes when you pick them (their home base).
const HOME_SCENE := "res://scenes/stash_house.tscn"
const HOME_NAME := "the stash house"
## The strip mall (shops), a drive from the cabin in the truck.
const STRIP_SCENE := "res://scenes/strip_mall.tscn"
const STRIP_NAME := "the strip mall"
## How you arrived at the next scene ("truck": you drove, so you start by the truck).
var arrival := ""

var current: Profile             ## Null outside a character (tests, test levels).
var dir := DIR                   ## Tests point this somewhere else.
## The mission being played ({type, seed, reward}), or empty at home.
var mission := {}
## A message for the next screen (how the last mission went): the stash house or
## the main menu shows it once.
var notice := ""
const MENU_SCENE := "res://scenes/main_menu.tscn"
## Cash for clearing a place and extracting, and per kill.
const REWARD := {suburban_house = 400, bank = 900, school = 700, theater = 800, mall = 1000, hospital = 1100, hotel = 1000, department_store = 1000}
const PER_KILL := 60
## XP (Perks). A kill by the hostile's rank, half again for a headshot; clearing the place
## is worth its tier; getting out alive, plus a tenth of the value you brought out over
## what you went in with. Dying still pays for the kills; missing in action pays nothing.
const RANK_XP := {thug = 10, regular = 20, veteran = 35, leader = 60}
const HEADSHOT_XP := 1.5
const TIER := {suburban_house = 1, school = 2, theater = 2, bank = 3, mall = 4, hospital = 3, hotel = 3, department_store = 3}
const CLEAR_XP := 200
const EXTRACT_XP := 100
const LOOT_XP := 0.1
const LEADER_BONUS := 300          ## Headhunter: cash for each leader down.
## How many hostiles each kind of place holds (Case the Joint).
const HOSTILES := {suburban_house = [4, 7], school = [6, 20], bank = [5, 14], theater = [6, 16], mall = [8, 18], hospital = [6, 20], hotel = [6, 20], department_store = [9, 20]}
## What dead Ironman characters leave behind: {plaques = [{name, level, missions, kills}], will = item}.
## Duels (the laptop's second tab): one opponent, one life each, winner takes the prize.
## The difficulty is the man: his rank (EnemyRank), so his aim, his reactions and his armour.
const DUEL := {
	easy = {name = "EASY", rank = "regular", prize = 400},
	hard = {name = "HARD", rank = "veteran", prize = 800},
	brutal = {name = "BRUTAL", rank = "leader", prize = 1500},
}
const DUEL_ORDER := ["easy", "hard", "brutal"]
## Team duels: how many a side, and what that does to the prize (Crew: who you bring).
const DUEL_SIZES := [1, 2, 3]
const DUEL_PRIZE := {1: 1.0, 2: 1.5, 3: 2.0}

## Zombies (the laptop's third tab): rounds of the dead on any of the maps. You go in with
## the Zombies kit (ZombieKit) and your own stays home, so there's nothing to lose: it
## pays by the round survived, with a bonus for every fifth, and half of that if you
## don't walk out (the exfil opens after every fifth round). XP for kills and rounds.
const ZOMBIE_ROUND_CASH := 100
const ZOMBIE_FIVE_BONUS := 250
const ZOMBIE_DEATH_SHARE := 0.5
const ZOMBIE_KILL_XP := 4
const ZOMBIE_ROUND_XP := 40

var zombie_seed := 0                ## Tests pin the next Zombies run's layout with this (0: a new one every run).

const ESTATE := "estate.dat"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(dir)


## Every saved character, last played first.
func list() -> Array[Profile]:
	var out: Array[Profile] = []
	var da := DirAccess.open(dir)
	if da == null:
		return out
	for f in da.get_files():
		if not f.ends_with(".json"):
			continue
		var p := _read(dir + f)
		if p:
			out.append(p)
	out.sort_custom(func(a: Profile, b: Profile): return a.last_played > b.last_played)
	return out


func _read(path: String) -> Profile:
	var txt := FileAccess.get_file_as_string(path)
	if txt == "":
		return null
	var d = JSON.parse_string(txt)
	if not d is Dictionary:
		push_warning("Profiles: can't read " + path)
		return null
	var p := Profile.from_dict(d)
	p.id = path.get_file().get_basename()
	return p


func load_profile(id: String) -> Profile:
	return _read(dir + id + ".json")


## A new character with the starting kit. Saved straight away.
func create(name: String, appearance: Appearance, ironman: bool, trust_fund := false) -> Profile:
	DirAccess.make_dir_recursive_absolute(dir)
	var p := Profile.new()
	p.name = name.strip_edges().left(24)
	if p.name == "":
		p.name = "Unnamed"
	p.ironman = ironman
	p.appearance = appearance
	p.created = int(Time.get_unix_time_from_system())
	p.last_played = p.created
	var stem := p.name.to_lower().validate_filename().replace(" ", "_")
	p.id = "%s_%d" % [stem, p.created]
	var n := 2
	while FileAccess.file_exists(dir + p.id + ".json"):
		p.id = "%s_%d_%d" % [stem, p.created, n]
		n += 1
	var eq := Equipment.new()
	start_kit(eq)
	p.equipment = SaveCodec.equipment_to(eq)
	p.perks.ironman = ironman
	p.perks.fresh = true          # a new character learns the basics (sprint, crosshair...) with points
	if trust_fund:
		p.perks.owned.append("trust_fund")
		p.money += 5000
	# What those before them left: $100 for each name on the wall, and somebody's legacy.
	var e := estate()
	p.money += 100 * (e.plaques as Array).size()
	if not (e.will as Dictionary).is_empty():
		p.deliveries.append(e.will)
		e.will = {}
		_save_estate(e)
	save(p)
	return p


func estate() -> Dictionary:
	var out := {plaques = [], will = {}}
	var d = JSON.parse_string(FileAccess.get_file_as_string(dir + ESTATE)) if FileAccess.file_exists(dir + ESTATE) else null
	if d is Dictionary:
		out.merge(d, true)
	return out


func _save_estate(e: Dictionary) -> void:
	var f := FileAccess.open(dir + ESTATE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(e))


## An Ironman's gone: what their perks leave behind.
func _leave_estate(p: Profile) -> void:
	var e := estate()
	if p.perks.has("name_on_the_wall"):
		(e.plaques as Array).append({name = p.name, level = p.perks.level(), missions = p.stats.missions, kills = p.stats.kills})
	if p.perks.has("last_will"):
		# The most valuable thing in the stash goes to whoever comes next.
		var best := -1.0
		for g: Dictionary in p.stash:
			for it: Dictionary in g.get("items", []):
				var item := SaveCodec.item_from(it.get("item", {}))
				if item and ShopCounter.value_of(item) > best:
					best = ShopCounter.value_of(item)
					e.will = it.item
	_save_estate(e)


## What a new character owns: plain clothes, a 1911 with one spare magazine and
## a knife. Everything else comes from missions.
static func start_kit(eq: Equipment) -> void:
	eq.equip(GearInstance.create("tshirt", 3))
	eq.equip(GearInstance.create("pants", 1))
	eq.equip(GearInstance.create("boots", 0))
	var pockets: Array = eq.get_slot("legs").grids
	# Two spare magazines in the front pockets, a car first aid kit (bandages: stops
	# ordinary bleeding and heals) on its side in a cargo pocket.
	pockets[0].place(InvItem.magazine(AmmoDB.get_ammo("45_1_fmj230"), 7), Vector2i.ZERO)
	pockets[1].place(InvItem.magazine(AmmoDB.get_ammo("45_1_fmj230"), 7), Vector2i.ZERO)
	pockets[4].auto_place(InvItem.create("medkit"))
	eq.arm(InvItem.pistol(AmmoDB.get_ammo("45_1_fmj230"), 7, true))
	eq.arm(InvItem.create("kabar"))


func save(p: Profile) -> bool:
	if p == null or p.id == "":
		return false
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + p.id + ".json"
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Profiles: can't write " + tmp)
		return false
	f.store_string(JSON.stringify(p.to_dict(), "\t"))
	f.close()
	return DirAccess.rename_absolute(tmp, path) == OK


func delete(id: String) -> void:
	DirAccess.remove_absolute(dir + id + ".json")
	if current and current.id == id:
		current = null


## Start playing a character: they go to their home base. If the game was closed
## in the middle of a mission, that mission counts as missing in action first.
func play(p: Profile) -> void:
	current = p
	p.perks.apply_items()       # before anything they own is loaded
	mission = {}
	p.last_played = int(Time.get_unix_time_from_system())
	if bool(p.in_mission.get("zombies", false)):
		# A Zombies run the game closed on: your kit was never there, and the run's just void.
		p.in_mission = {}
		notice = "The game closed in the middle of a Zombies run.\nNothing of yours was in there: nothing lost, nothing paid."
	if not p.in_mission.is_empty():
		var where := _type_name(String(p.in_mission.get("type", "")))
		_lose_kit(p)
		p.in_mission = {}
		p.insured = false
		p.perks.streak = 0
		_pay_claims()
		notice = "You never made it back from the %s (the game closed mid-mission).\nEverything you carried is lost." % where
	if p.offers.is_empty():
		roll_offers(p)
	if p.duels.size() != DUEL_ORDER.size() * DUEL_SIZES.size():
		roll_duels(p)
	for o: Dictionary in p.duels:
		o.reward = duel_prize(o)           # (duels saved before the prizes changed)
	save(p)
	get_node("/root/Loader").go(HOME_SCENE, HOME_NAME)


static func _type_name(id: String) -> String:
	var t := MapTypes.get_type(id)
	return String(t.get("name", "mission")).to_lower()


# ------------------------------------------------------------------ missions

## Three jobs for the laptop's mission board: a map type and a layout each.
func roll_offers(p: Profile) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	p.offers = []
	# Every kind of place can come up: a random draw from them all, no place twice
	# on one board while there are enough to go round. (It used to take the list's
	# first three in order, so the theater and the mall only came up as a fourth job.)
	var types := MapTypes.available()
	var deck: Array = []
	# A different crowd at each one, as far as there are enough to go round.
	var who := Faction.ALL.duplicate()
	who.shuffle()
	for i in (4 if p.perks.has("fourth_option") else 3):
		if deck.is_empty():
			deck = types.duplicate()
			for k in range(deck.size() - 1, 0, -1):          # shuffled with this rng
				var j := rng.randi_range(0, k)
				var tmp = deck[k]
				deck[k] = deck[j]
				deck[j] = tmp
		var t: Dictionary = deck.pop_back()
		p.offers.append(_offer(t.id, rng, who[i % who.size()]))
	p.offers.shuffle()
	roll_duels(p)


## What winning a duel pays: by difficulty and how many a side, a quarter more at night.
static func duel_prize(o: Dictionary) -> int:
	var prize: float = DUEL.get(String(o.get("duel", "easy")), DUEL.easy).prize * DUEL_PRIZE.get(int(o.get("size", 1)), 1.0)
	return roundi(prize * (Night.PAY if o.get("night", false) else 1.0) / 10.0) * 10


## The duels: one for each size and difficulty, each somewhere different against someone different.
## The job is an ordinary one (a place, a layout, maybe at night, a bonus) with `duel` set.
func roll_duels(p: Profile) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	p.duels = []
	p.hires = []
	var taken: Array = p.crew.map(func(m): return m.name)
	for i in Crew.FOR_HIRE:
		p.hires.append(Crew.roll(rng, i, taken))
		if i == Crew.FOR_HIRE - 1 and p.perks.has("talent_scout"):
			Crew.make_pro(p.hires[-1])
		taken.append(p.hires[-1].name)
	var types := MapTypes.available()
	var who := Faction.ALL.duplicate()
	for list: Array in [types, who]:
		for k in range(list.size() - 1, 0, -1):
			var j := rng.randi_range(0, k)
			var tmp = list[k]
			list[k] = list[j]
			list[j] = tmp
	for i in DUEL_ORDER.size() * DUEL_SIZES.size():
		var tier: String = DUEL_ORDER[i % DUEL_ORDER.size()]
		var size: int = DUEL_SIZES[i / DUEL_ORDER.size()]
		var faction: String = who[i % who.size()]
		var o := _offer(String(types[i % types.size()].id), rng, faction)
		o.duel = tier
		o.size = size
		o.reward = duel_prize(o)
		o.leader_gun = Faction.roll_gun(faction, rng, tier == "brutal")      # what he carries (the board says)
		o.bonus = MissionBonus.roll_duel(rng)
		p.duels.append(o)


## A job: the kind of place, its layout, who's holding it (Faction) and the gun their leader carries.
func _offer(type: String, rng: RandomNumberGenerator, faction := Faction.MERCS) -> Dictionary:
	var o := {type = type, seed = rng.randi_range(1, 999999), reward = int(REWARD.get(type, 500)), faction = faction,
		leader_gun = Faction.roll_gun(faction, rng, true),
		bonus = MissionBonus.roll(rng, type)}
	o.night = rng.randf() < Night.CHANCE
	if o.night:
		o.reward = roundi(o.reward * Night.PAY / 10.0) * 10
	return o


## A perk's just been bought at home: anything that shows straight away.
func perks_changed() -> void:
	if current and current.perks.has("fourth_option") and current.offers.size() == 3:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var types := MapTypes.available()
		var there := current.offers.map(func(o): return String(o.get("faction", Faction.MERCS)))
		var others := Faction.ALL.filter(func(x): return not x in there)
		var on := current.offers.map(func(o): return String(o.get("type", "")))
		var fresh := types.filter(func(t): return not String(t.id) in on)
		var pool: Array = fresh if not fresh.is_empty() else types
		current.offers.append(_offer(pool[rng.randi() % pool.size()].id, rng, Faction.pick(rng) if others.is_empty() else others[rng.randi() % others.size()]))


## What insuring what you're wearing and carrying costs.
func premium(player: Node) -> int:
	return maxi(25, roundi(kit_value(player.character.equipment) * 0.1))


## Pay for it as you leave, for what you're taking with you (if you can).
func _pay_premium(player: Node) -> void:
	current.insured = false
	if not current.insure or not current.perks.has("insurance") or current.money < premium(player):
		return
	current.money -= premium(player)
	current.insured = true


## Every separate thing someone's wearing and carrying, as saved items (not what's in the
## secure pouch: that's never lost).
static func _loose_items(eq: Equipment) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for w: InvItem in eq.weapons.values():
		out.append(SaveCodec.item_to(w))
	for g: GearInstance in eq.worn.values():
		var d := SaveCodec.item_to(InvItem.from_gear(g))
		(d.gear as Dictionary).erase("grids")
		out.append(d)
		for gr: InvGrid in g.grids:
			for e: Dictionary in gr.entries:
				out.append(SaveCodec.item_to(e.item))
	return out


## The last claim's paid once the next mission's over, however it went.
func _pay_claims() -> void:
	current.deliveries.append_array(current.claims)
	current.claims = []


## Drive somewhere in the truck (the cabin <-> the strip mall): what you wear and carry
## (and the stash or a shop, if you're leaving one) is saved first.
func travel(scene: String, title: String, player: Node) -> void:
	if current:
		store_player(player)
	arrival = "truck"
	get_node("/root/Loader").go(scene, title)


## Leave home on a mission: what you're wearing and the stash are saved first,
## and the save remembers you're out (closing the game now means MIA).
func start_mission(offer: Dictionary, player: Node) -> void:
	if current == null:
		return
	store_player(player)
	MissionBonus.ensure(offer)
	mission = offer.duplicate()
	mission.kit_value = kit_value(player.character.equipment)
	if int(mission.get("size", 1)) > 1:
		mission.crew = Crew.going(current, int(mission.size)).duplicate(true)
	_pay_premium(player)
	current.in_mission = {type = offer.type, seed = offer.seed}
	current.stats.missions += 1
	save(current)
	var t := MapTypes.get_type(String(offer.type))
	get_node("/root/Loader").go(t.scene, ("a duel at the " if offer.get("duel", "") != "" else "") + String(t.name).to_lower() + (" at night" if offer.get("night", false) else ""))


func on_mission() -> bool:
	return current != null and not mission.is_empty()


# ------------------------------------------------------------------ zombies

## In a Zombies run (a kind of mission: `mission.zombies`).
func in_zombies() -> bool:
	return current != null and bool(mission.get("zombies", false))


## What `rounds` survived pays: walking out (the exfil), or not.
static func zombies_pay(rounds: int, exfil: bool) -> int:
	var pay := rounds * ZOMBIE_ROUND_CASH + (rounds / 5) * ZOMBIE_FIVE_BONUS
	return pay if exfil else roundi(pay * ZOMBIE_DEATH_SHARE)


## The best round on a map (0: never played there), and on any.
static func zombies_best(p: Profile, type := "") -> int:
	var best: Dictionary = p.zombies.get("best", {})
	if type != "":
		return int(best.get(type, 0))
	var top := 0
	for k: String in best:
		top = maxi(top, int(best[k]))
	return top


## Leave home for a Zombies run on a map type. What you're wearing is saved and stays
## behind: you arrive with the Zombies kit (Player, ZombieKit.start_kit).
func start_zombies(type: String, player: Node) -> void:
	var t := MapTypes.get_type(type)
	if current == null or t.is_empty() or String(t.get("scene", "")) == "":
		return
	store_player(player)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	mission = {type = type, seed = zombie_seed if zombie_seed > 0 else rng.randi_range(1, 999999), zombies = true, reward = 0, faction = Faction.MERCS, night = false}
	current.insured = false
	current.in_mission = {type = type, seed = mission.seed, zombies = true}
	current.zombies.runs = int(current.zombies.get("runs", 0)) + 1
	save(current)
	get_node("/root/Loader").go(t.scene, "zombies at the " + String(t.name).to_lower())


## The run's over: you walked out at the exfil, or they got you. Either way you're paid
## for the rounds you survived (half if you didn't walk out), nothing you own was at
## risk, and an Ironman lives. Settled the moment it happens.
func zombies_end(player: Node, exfil: bool) -> void:
	if not in_zombies() or mission.get("settled", false):
		return
	mission.settled = true
	var level := player.get_parent() if player else null
	var zr = level.get("zombie_run") if level else null
	var res: Dictionary = zr.result() if zr else {rounds = 0, kills = 0, headshots = 0, points = 0}
	if zr:
		zr.over = true
	var rounds := int(res.rounds)
	var full := exfil or current.perks.has("paid_in_full")
	var pay := zombies_pay(rounds, full)
	var type := String(mission.type)
	var where := _type_name(type)
	var record := rounds > zombies_best(current, type)
	if record:
		current.zombies.best[type] = rounds
	current.zombies.kills = int(current.zombies.get("kills", 0)) + int(res.kills)
	current.money += pay
	current.in_mission = {}
	mission.zombie_rounds = rounds
	mission.zombie_pay = pay
	if exfil:
		notice = "You got out of the %s after round %d." % [where, rounds]
	else:
		notice = "The dead got you at the %s in round %d." % [where, rounds + 1]
	notice += "\n%d kill%s (%d to the head), paid $%d%s. Your own kit never left the house." % [
		int(res.kills), "" if int(res.kills) == 1 else "s", int(res.headshots), pay, "" if full or pay == 0 else " (half: you didn't walk out)"]
	if record:
		notice += "\nYour best at the %s: round %d." % [where, rounds]
	notice += _bank_xp(int(res.kills) * ZOMBIE_KILL_XP + rounds * ZOMBIE_ROUND_XP, ":  kills %d,  rounds %d" % [int(res.kills) * ZOMBIE_KILL_XP, rounds * ZOMBIE_ROUND_XP])
	save(current)
	if exfil:
		mission = {}
		get_node("/root/Loader").go(HOME_SCENE, HOME_NAME)


static func _kills(level: Node) -> int:
	var n := 0
	if level and "enemies" in level:
		for e in level.enemies:
			if is_instance_valid(e) and e.dead:
				n += 1
	return n


## What killing this hostile is worth.
static func kill_xp(e: Node) -> int:
	return roundi(float(RANK_XP.get(String(e.get("rank")), 20)) * (HEADSHOT_XP if e.get("killed_zone") == "head" else 1.0) * float(e.get("xp_mult")))


static func _kills_xp(level: Node) -> int:
	var n := 0
	if level and "enemies" in level:
		for e in level.enemies:
			if is_instance_valid(e) and e.dead:
				n += kill_xp(e)
	return n


## What everything worn and carried is worth.
static func kit_value(eq: Equipment) -> float:
	var v := 0.0
	for g: GearInstance in eq.worn.values():
		v += ShopCounter.value_of(InvItem.from_gear(g))
	for w: InvItem in eq.weapons.values():
		v += ShopCounter.value_of(w)
	return v


## The XP for extracting right now: {kills, clear, out, loot, total}.
func mission_xp(player: Node) -> Dictionary:
	var out := {kills = _kills_xp(player.get_parent()), clear = CLEAR_XP * int(TIER.get(String(mission.get("type", "")), 1)), out = EXTRACT_XP}
	var gained := kit_value(player.character.equipment) - float(mission.get("kit_value", 0.0))
	out.loot = roundi(maxf(0.0, gained) * LOOT_XP)
	out.total = int(out.kills) + int(out.clear) + int(out.out) + int(out.loot)
	return out


## Bank the XP; returns the line for the notice (with the new level, if there is one).
func _bank_xp(earned: int, how: String) -> String:
	var amount := roundi(earned * current.perks.xp_mult())
	if amount != earned:
		how += "  (x%.2f)" % current.perks.xp_mult()
	if amount <= 0:
		return ""
	var ups := current.perks.gain(amount)
	var text := "\n+%d XP%s" % [amount, how]
	if ups > 0:
		var left := current.perks.points_left()
		text += "\nLEVEL %d!  %d perk point%s to spend (the laptop, or pause > Character)." % [current.perks.level(), left, "" if left == 1 else "s"]
	return text


## What perks and quirks make of a job's pay: Sunday Best, Graveyard Shift, Hazard Pay,
## Showman (duels), Mercenary, Bookworm.
static func perk_pay(pay: int, pk: Perks, job: Dictionary, eq: Equipment) -> int:
	if pk.has("sunday_best") and in_sunday_best(eq):
		pay = roundi(pay * 1.15)
	if pk.has("graveyard_shift"):
		pay = roundi(pay * (1.3 if job.get("night", false) else 0.9))
	if pk.has("hazard_pay"):
		pay = roundi(pay * 1.2)
	if pk.has("showman") and String(job.get("duel", "")) != "":
		pay = roundi(pay * 1.15)
	if pk.has("mercenary"):
		pay = roundi(pay * 1.25)
	if pk.has("bookworm"):
		pay = roundi(pay * 0.8)
	return pay


## Made it out: keep everything you're carrying, get paid, go home.
func extract(player: Node) -> void:
	if not on_mission():
		return
	if in_zombies():
		zombies_end(player, true)
		return
	var level := player.get_parent()
	var kills := _kills(level)
	var pk := current.perks
	var eq0: Equipment = player.character.equipment
	var duel := String(mission.get("duel", ""))
	var pay := int(mission.get("reward", 500)) + (0 if duel != "" else kills * PER_KILL)       # a duel pays its prize, not by the head
	if pk.has("headhunter") and duel == "":
		for e in level.enemies:
			if is_instance_valid(e) and e.dead and e.rank == "leader":
				pay += LEADER_BONUS
	if mission.get("double", false):
		pay *= 2
	pay = perk_pay(pay, pk, mission, eq0)
	var paid_out := not current.claims.is_empty()
	_pay_claims()
	current.insured = false
	if pk.has("scar_tissue") and player.vitals.close_call:
		pk.scars += 1
	var xp := mission_xp(player)
	var bonus_line := ""
	var bonus_xp := 0
	var tracker: MissionBonus = level.get_node_or_null("MissionBonus") as MissionBonus
	if tracker:
		var r := tracker.result()
		var bp := MissionBonus.pay(tracker.id, String(mission.type))
		var bk := pk.bonus_mult(duel != "")
		bp = {cash = roundi(int(bp.cash) * bk), xp = roundi(int(bp.xp) * bk)}
		bonus_xp = int(bp.xp)
		var bname := String(MissionBonus.info(tracker.id).name)
		if r.done:
			pay += int(bp.cash)
			xp.total += int(bp.xp)
			current.stats.bonuses = int(current.stats.get("bonuses", 0)) + 1
			bonus_line = "\nBONUS: %s done!  +$%d (in the pay), +%d XP" % [bname, bp.cash, bp.xp]
		else:
			bonus_line = "\nBonus missed: %s (%s)." % [bname, r.why]
	current.equipment = SaveCodec.equipment_to(player.character.equipment)
	current.stats.extracts += 1
	pk.extracts = current.stats.extracts
	current.stats.kills += kills
	current.money += pay
	current.in_mission = {}
	notice = "Extracted from the %s.\n%d kill%s, paid $%d. Everything you brought out is yours." % [
		_type_name(String(mission.type)), kills, "" if kills == 1 else "s", pay]
	if duel != "":
		current.stats.duels = int(current.stats.get("duels", 0)) + 1
		notice = "You won the %s duel at the %s.\nPrize $%d. Everything you brought out is yours, his kit included." % [
			String(DUEL.get(duel, DUEL.easy).name).to_lower() + (" %dv%d" % [mission.size, mission.size] if int(mission.get("size", 1)) > 1 else ""), _type_name(String(mission.type)), pay]
		if int(mission.get("size", 1)) > 1:
			notice = notice.replace("his kit", "their kit")
		notice += Crew.settle(current, level, true, duel)
	notice += bonus_line
	notice += _bank_xp(xp.total, ":  kills %d,  cleared %d,  got out %d,  loot %d%s" % [xp.kills, xp.clear, xp.out, xp.loot,
		("  bonus %d" % bonus_xp) if tracker and bonus_line.begins_with("\nBONUS") else ""])
	pk.streak += 1
	if paid_out:
		notice += "\nThe insurance paid out: look in your stash."
	mission = {}
	roll_offers(current)
	save(current)
	get_node("/root/Loader").go(HOME_SCENE, HOME_NAME)


## Killed on a mission (settled the moment you die, so closing the game can't undo
## it). Standard: everything you carried is gone; you wake up at the stash house in
## plain clothes. Ironman: the character is deleted.
func mission_death(player: Node) -> void:
	if in_zombies():
		zombies_end(player, false)
		return
	if not on_mission() or mission.get("settled", false):
		return
	mission.settled = true
	var level := player.get_parent()
	current.stats.kills += _kills(level)
	current.stats.deaths += 1
	current.perks.streak = 0
	current.in_mission = {}
	_pay_claims()
	var where := _type_name(String(mission.type))
	if current.ironman:
		current.dead = true
		_leave_estate(current)
		notice = "%s was killed in the %s.\nIronman: the character and everything they owned are gone." % [current.name, where]
		delete(current.id)
		mission.ironman_dead = true
		return
	var eq0: Equipment = player.character.equipment
	if current.insured:
		# Half of what you had on you, whichever half they can find.
		current.insured = false
		var lost := _loose_items(eq0)
		lost.shuffle()
		for i in ceili(lost.size() / 2.0):
			current.claims.append(lost[i])
	current.equipment = SaveCodec.equipment_to(eq0)       # (for the pouch, as it was when you died)
	_lose_kit(current)
	notice = "You were killed in the %s.\nEverything you carried is lost. Your stash is still here." % where
	if mission.get("duel", "") != "":
		notice = "You lost the duel at the %s: one life, and %s took it.\nEverything you carried is lost. Your stash is still here." % [where, "they" if int(mission.get("size", 1)) > 1 else "he"]
		notice += Crew.settle(current, level, false, String(mission.duel))
	if not current.claims.is_empty():
		notice += "\nYou were insured: half of it comes back after your next mission."
	if current.perks.has("rainy_day_kit"):
		var kit := SaveCodec.equipment_to(_rainy_day_kit())
		if current.equipment.has("pouch"):
			kit.pouch = current.equipment.pouch
		current.equipment = kit
		notice += "\nThe 1911 you keep for a rainy day is on your hip."
	notice += _bank_xp(_kills_xp(level), " for your kills")
	roll_offers(current)
	save(current)


## After the death screen: home, or the main menu if that was an Ironman's only life.
func after_death() -> void:
	var gone: bool = mission.get("ironman_dead", false)
	mission = {}
	if gone or current == null:
		current = null
		get_node("/root/Loader").go(MENU_SCENE, "main menu")
	else:
		get_node("/root/Loader").go(HOME_SCENE, HOME_NAME)


## Walk away from a mission without extracting: missing in action. You lose what
## you carried (an Ironman character survives, but loses it too).
func abandon_mission() -> void:
	if not on_mission():
		return
	if in_zombies():
		# Walking out on a Zombies run: nothing lost, nothing paid.
		current.in_mission = {}
		notice = "You left the Zombies run at the %s.\nNothing lost, nothing paid." % _type_name(String(mission.type))
		mission = {}
		save(current)
		return
	current.in_mission = {}
	current.insured = false
	current.perks.streak = 0
	_pay_claims()
	var pl := get_tree().get_first_node_in_group("player")
	if pl:
		_keep_pouch(pl)
	_lose_kit(current)
	notice = "You left the %s without extracting.\nEverything you carried is lost." % _type_name(String(mission.type))
	if pl:
		notice += Crew.settle(current, pl.get_parent(), false, "")
	mission = {}
	roll_offers(current)
	save(current)


## Everything worn and carried is gone; the character is left in plain clothes
## (empty pockets, no weapons). The stash is untouched.
static func _lose_kit(p: Profile) -> void:
	var pouch: Dictionary = p.equipment.get("pouch", {})       # nobody finds the secure pouch
	p.equipment = SaveCodec.equipment_to(_plain_clothes())
	if not pouch.is_empty():
		p.equipment.pouch = pouch


## Sunday Best: blazer, dress trousers, dress shoes, and no plate carrier.
static func in_sunday_best(eq: Equipment) -> bool:
	for want: Array in [["torso_outer", "blazer"], ["legs", "dress_pants"], ["feet", "dress_shoes"]]:
		var g := eq.get_slot(want[0])
		if g == null or g.item.id != want[1]:
			return false
	return not is_carrier(eq.get_slot("vest"))


## Anything that holds armour plates (a plate carrier, or one of the factions' vests).
static func is_carrier(g: GearInstance) -> bool:
	return g != null and GearDB.GRID_ACCEPTS.get(g.item.id, {}).values().has("plate")


static func _plain_clothes() -> Equipment:
	var eq := Equipment.new()
	eq.equip(GearInstance.create("tshirt", 3))
	eq.equip(GearInstance.create("pants", 1))
	eq.equip(GearInstance.create("boots", 0))
	return eq


## The Rainy Day Kit perk: plain clothes, a loaded 1911 and a spare magazine. They're
## marked as loaners, so dying isn't a way to make money at the pawn shop.
static func _rainy_day_kit() -> Equipment:
	var eq := _plain_clothes()
	var gun := InvItem.pistol(AmmoDB.get_ammo("45_1_fmj230"), 7, true)
	var spare := InvItem.magazine(AmmoDB.get_ammo("45_1_fmj230"), 7)
	for it: InvItem in [gun, gun.wpn_mag, spare]:
		it.set_meta("loaner", true)
	eq.arm(gun)
	(eq.get_slot("legs").grids[0] as InvGrid).place(spare, Vector2i.ZERO)
	return eq


## What's in the secure pouch, into the save as it is now (it's safe whatever happens, so
## it can't be left out of date and turn up twice).
func _keep_pouch(player: Node) -> void:
	var pouch: InvGrid = player.character.equipment.pouch
	if pouch:
		current.equipment.pouch = SaveCodec.grid_to(pouch)


## Copy what the player is wearing and carrying into the current character and save.
func store_player(player: Node) -> void:
	if current == null or player == null or not is_instance_valid(player):
		return
	if player.vitals and player.vitals.dead:
		return          # deaths are settled by the mission, not saved as-is
	if in_zombies():
		save(current)       # (what you carry in there isn't yours: the save keeps the kit you left at home)
		return
	if on_mission():
		# Your kit isn't saved mid-mission (you keep it by extracting), but what you've
		# trained is: the save still has the kit you left with, and the stats move on.
		_keep_pouch(player)
		save(current)
		return
	current.equipment = SaveCodec.equipment_to(player.character.equipment)
	# At home: the stash goes in too.
	var level := player.get_parent()
	if level and level.has_method("stash_grids"):
		current.stash = level.stash_grids().map(func(g: InvGrid): return SaveCodec.grid_to(g))
	# At the strip mall: the shops' stock.
	if level and level.has_method("save_shops"):
		level.save_shops()
	save(current)


## Save on the way out: the app closing, or Android sending it to the background.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		var player := get_tree().get_first_node_in_group("player") if get_tree() else null
		if player:
			store_player(player)
