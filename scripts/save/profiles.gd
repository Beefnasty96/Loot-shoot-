extends Node
## Autoload "Profiles": the saved characters (one JSON file each in
## user://characters/) and the one being played (`current`).
## Saving writes a temporary file and renames it over the old one, so a crash or a
## dead battery mid-save can't leave a half-written character.

const DIR := "user://characters/"
## Where a character goes when you pick them (their home base).
const HOME_SCENE := "res://scenes/stash_house.tscn"
const HOME_NAME := "the stash house"

var current: Profile             ## Null outside a character (tests, test levels).
var dir := DIR                   ## Tests point this somewhere else.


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


## Start playing a character: they go to their home base.
func play(p: Profile) -> void:
	current = p
	p.last_played = int(Time.get_unix_time_from_system())
	save(p)
	get_node("/root/Loader").go(HOME_SCENE, HOME_NAME)


## Copy what the player is wearing and carrying into the current character and save.
func store_player(player: Node) -> void:
	if current == null or player == null or not is_instance_valid(player):
		return
	if player.vitals and player.vitals.dead:
		return          # deaths are settled by the mission, not saved as-is
	current.equipment = SaveCodec.equipment_to(player.character.equipment)
	# At home: the stash goes in too.
	var level := player.get_parent()
	if level and level.has_method("stash_grids"):
		current.stash = level.stash_grids().map(func(g: InvGrid): return SaveCodec.grid_to(g))
	save(current)


## Save on the way out: the app closing, or Android sending it to the background.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		var player := get_tree().get_first_node_in_group("player") if get_tree() else null
		if player:
			store_player(player)
