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
const REWARD := {suburban_house = 400, bank = 900, school = 700, theater = 800, mall = 1000}
const PER_KILL := 60
## XP (Perks). A kill by the hostile's rank, half again for a headshot; clearing the place
## is worth its tier; getting out alive, plus a tenth of the value you brought out over
## what you went in with. Dying still pays for the kills; missing in action pays nothing.
const RANK_XP := {thug = 10, regular = 20, veteran = 35, leader = 60}
const HEADSHOT_XP := 1.5
const TIER := {suburban_house = 1, school = 2, theater = 2, bank = 3, mall = 4}
const CLEAR_XP := 200
const EXTRACT_XP := 100
const LOOT_XP := 0.1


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
func create(name: String, appearance: Appearance, ironman: bool) -> Profile:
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
	save(p)
	return p


## What a new character owns: plain clothes, a 1911 with one spare magazine and
## a knife. Everything else comes from missions.
static func start_kit(eq: Equipment) -> void:
	eq.equip(GearInstance.create("tshirt", 3))
	eq.equip(GearInstance.create("pants", 1))
	eq.equip(GearInstance.create("boots", 0))
	var pockets: Array = eq.get_slot("legs").grids
	pockets[0].place(InvItem.magazine(AmmoDB.get_ammo("45_1_fmj230"), 7), Vector2i.ZERO)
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
	if not p.in_mission.is_empty():
		var where := _type_name(String(p.in_mission.get("type", "")))
		_lose_kit(p)
		p.in_mission = {}
		notice = "You never made it back from the %s (the game closed mid-mission).\nEverything you carried is lost." % where
	if p.offers.is_empty():
		roll_offers(p)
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
	var types := MapTypes.available()
	for i in 3:
		var t: Dictionary = types[rng.randi() % types.size()] if i >= types.size() else types[i]
		p.offers.append({type = t.id, seed = rng.randi_range(1, 999999), reward = int(REWARD.get(t.id, 500))})
	p.offers.shuffle()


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
	mission = offer.duplicate()
	mission.kit_value = kit_value(player.character.equipment)
	current.in_mission = {type = offer.type, seed = offer.seed}
	current.stats.missions += 1
	save(current)
	var t := MapTypes.get_type(String(offer.type))
	get_node("/root/Loader").go(t.scene, String(t.name).to_lower())


func on_mission() -> bool:
	return current != null and not mission.is_empty()


static func _kills(level: Node) -> int:
	var n := 0
	if level and "enemies" in level:
		for e in level.enemies:
			if is_instance_valid(e) and e.dead:
				n += 1
	return n


## What killing this hostile is worth.
static func kill_xp(e: Node) -> int:
	return roundi(float(RANK_XP.get(String(e.get("rank")), 20)) * (HEADSHOT_XP if e.get("killed_zone") == "head" else 1.0))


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
func _bank_xp(amount: int, how: String) -> String:
	if amount <= 0:
		return ""
	var ups := current.perks.gain(amount)
	var text := "\n+%d XP%s" % [amount, how]
	if ups > 0:
		var left := current.perks.points_left()
		text += "\nLEVEL %d!  %d perk point%s to spend (the laptop, or pause > Character)." % [current.perks.level(), left, "" if left == 1 else "s"]
	return text


## Made it out: keep everything you're carrying, get paid, go home.
func extract(player: Node) -> void:
	if not on_mission():
		return
	var level := player.get_parent()
	var kills := _kills(level)
	var pay := int(mission.get("reward", 500)) + kills * PER_KILL
	var xp := mission_xp(player)
	current.equipment = SaveCodec.equipment_to(player.character.equipment)
	current.stats.extracts += 1
	current.stats.kills += kills
	current.money += pay
	current.in_mission = {}
	notice = "Extracted from the %s.\n%d kill%s, paid $%d. Everything you brought out is yours." % [
		_type_name(String(mission.type)), kills, "" if kills == 1 else "s", pay]
	notice += _bank_xp(xp.total, ":  kills %d,  cleared %d,  got out %d,  loot %d" % [xp.kills, xp.clear, xp.out, xp.loot])
	mission = {}
	roll_offers(current)
	save(current)
	get_node("/root/Loader").go(HOME_SCENE, HOME_NAME)


## Killed on a mission (settled the moment you die, so closing the game can't undo
## it). Standard: everything you carried is gone; you wake up at the stash house in
## plain clothes. Ironman: the character is deleted.
func mission_death(player: Node) -> void:
	if not on_mission() or mission.get("settled", false):
		return
	mission.settled = true
	var level := player.get_parent()
	current.stats.kills += _kills(level)
	current.stats.deaths += 1
	current.in_mission = {}
	var where := _type_name(String(mission.type))
	if current.ironman:
		current.dead = true
		notice = "%s was killed in the %s.\nIronman: the character and everything they owned are gone." % [current.name, where]
		delete(current.id)
		mission.ironman_dead = true
		return
	_lose_kit(current)
	notice = "You were killed in the %s.\nEverything you carried is lost. Your stash is still here." % where
	if current.perks.has("rainy_day_kit"):
		current.equipment = SaveCodec.equipment_to(_rainy_day_kit())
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
	current.in_mission = {}
	_lose_kit(current)
	notice = "You left the %s without extracting.\nEverything you carried is lost." % _type_name(String(mission.type))
	mission = {}
	roll_offers(current)
	save(current)


## Everything worn and carried is gone; the character is left in plain clothes
## (empty pockets, no weapons). The stash is untouched.
static func _lose_kit(p: Profile) -> void:
	p.equipment = SaveCodec.equipment_to(_plain_clothes())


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


## Copy what the player is wearing and carrying into the current character and save.
func store_player(player: Node) -> void:
	if current == null or player == null or not is_instance_valid(player):
		return
	if player.vitals and player.vitals.dead:
		return          # deaths are settled by the mission, not saved as-is
	if on_mission():
		# Your kit isn't saved mid-mission (you keep it by extracting), but what you've
		# trained is: the save still has the kit you left with, and the stats move on.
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
