class_name ZombieKit
extends RefCounted
## What you carry in a Zombies run, and what the points buy. Your character's own kit
## stays at the stash house: every run starts with plain clothes, somewhere to put
## magazines, a 1911 and a knife, and the rest comes off the walls, out of the box and
## out of the machines.

const START_POINTS := 500
## What goes in the guns: hollow points where there's a choice, the first load otherwise.
const LOADS := {".45 ACP": "45_2_jhp230", "9x19mm": "9_2_jhp124p"}
## Guns on the walls: WeaponDB id -> [points, tier]. Tier 0 hangs near where you start,
## tier 2 furthest in. Ammunition for a gun you hold costs half.
const WALL := {
	m500 = [500, 0], garand = [600, 0], marlin1894 = [600, 0], m9 = [250, 0],
	mp40 = [1000, 1], mp5a4 = [1000, 1], thompson = [1200, 1], m1897 = [1200, 1], m16a2 = [1200, 1], python = [900, 1],
	akm = [1500, 2], ump45 = [1300, 2], m14 = [1600, 2], benelli_m4 = [2000, 2], glock18 = [1100, 2],
}
const BOX_COST := 950
const UPGRADE_COST := 5000
const UPGRADE_DAMAGE := 2.5
## The mystery box: WeaponDB id -> weight. (Anything not on a wall, and a few that are.)
const BOX := {
	m60 = 6, p90 = 8, vector = 8, mp7 = 8, deagle = 7, m29 = 6, spas12 = 8, scar_l = 8, aug_a1 = 8, fal = 7, famas = 8,
	uzi = 7, saiga12k = 8, stg44 = 7, ppsh41 = 7, m4a1 = 8, mac10 = 5, tec9 = 4, sawedoff = 4, k98k = 3, r700 = 3,
	akm = 4, m14 = 4, benelli_m4 = 4, thompson = 4,
}
## The machines: id -> {name, cost, what}.
const PERKS := {
	thick_hide = {name = "Thick Hide", cost = 2500, what = "zombie hits hurt half as much"},
	speed_reload = {name = "Speed Reload", cost = 3000, what = "reload much faster"},
	last_stand = {name = "Last Stand", cost = 1500, what = "get back up once when they take you down"},
	long_legs = {name = "Long Legs", cost = 2000, what = "sprint twice as long"},
	heavy_hitter = {name = "Heavy Hitter", cost = 2000, what = "your bullets hit a third harder"},
}
const PERK_ORDER := ["thick_hide", "last_stand", "speed_reload", "heavy_hitter", "long_legs"]
const LAST_STAND_MAX := 3            ## Times it can be bought in one run.
## Magazines (or magazines' worth of loose rounds) a gun comes with, and is topped up to.
const SPARES := 4
const GRENADES := 2                  ## M67s you start with, and are made up to at the start of every round (and by Max Ammo).


static func load_for(caliber: String) -> AmmoType:
	if LOADS.has(caliber):
		var a := AmmoDB.get_ammo(String(LOADS[caliber]))
		if a:
			return a
	var all := AmmoDB.all_for(caliber)
	return all[0] if not all.is_empty() else null


static func name_of(id: String) -> String:
	var d := ItemDB.get_def(id)
	return d.display_name if d else id


## Plain clothes, a chest rig, a belt and a pack for magazines, the 1911 with four spare
## magazines, a Ka-Bar, two M67s.
static func start_kit(eq: Equipment) -> void:
	for g: Array in [["tshirt", 3], ["pants", 1], ["boots", 0], ["vest", 0], ["battle_belt", 0], ["backpack", 0]]:
		var item := GearDB.get_item(String(g[0]))
		if item:
			eq.equip(GearInstance.create(String(g[0]), mini(int(g[1]), maxi(0, item.colors.size() - 1))))
	var built := make_gun("m1911")
	eq.arm(built.item)
	for s: InvItem in built.spares:
		eq.store(s)
	eq.arm(InvItem.create("kabar"))
	for i in GRENADES:
		eq.store(InvItem.create("m67"))


## A gun, loaded and chambered, with what it takes to keep it fed: {item, spares}.
static func make_gun(id: String) -> Dictionary:
	var w := WeaponDB.weapon(id)
	var ammo := load_for(String(w.caliber))
	var gun := InvItem.create(id)
	var spares: Array[InvItem] = []
	var mag := gun.wpn_mag
	if mag and mag.def.mag_tube:
		while mag.tube_push(ammo):
			pass
		_loose(spares, ammo, maxi(mag.def.mag_capacity, 4) * SPARES)
	else:
		var mag_id := String(w.get("enemy_mag", EnemyArms.mag_for(gun)))
		gun.wpn_mag = InvItem.magazine(ammo, ItemDB.get_def(mag_id).mag_capacity, mag_id)
		var spare_id := String(w.get("enemy_spares", mag_id))
		var cap: int = ItemDB.get_def(spare_id).mag_capacity
		for i in (2 if cap >= 50 else SPARES):
			spares.append(InvItem.magazine(ammo, cap, spare_id))
	if String(w.get("action", "")) != "revolver":
		gun.wpn_chamber = ammo
	var stock := gun.mods.get("stock") as InvItem
	if stock and String(w.slot) == "primary" and WeaponDB.part(stock.def.part_id).has("fold"):
		stock.set_meta("extended", true)
	return {item = gun, spares = spares}


static func _loose(into: Array[InvItem], ammo: AmmoType, n: int) -> void:
	var stack: int = maxi(1, ItemDB.get_def(ammo.id).max_stack)
	while n > 0:
		into.append(InvItem.create(ammo.id, mini(n, stack)))
		n -= stack


## Does the player hold this gun (by WeaponDB id)?
static func held(player: Node, id: String) -> InvItem:
	for w: InvItem in player.character.equipment.weapons.values():
		if w and w.def.weapon_id == id:
			return w
	return null


## Hand the player a gun: it goes in its slot (the one it replaces is left on the floor,
## and what only that one could fire goes with it), its magazines go in their pockets.
static func give_gun(player: Node, id: String) -> InvItem:
	var eq: Equipment = player.character.equipment
	var built := make_gun(id)
	var old: InvItem = eq.arm(built.item)
	var at: Vector3 = player.global_position - player.global_transform.basis.z * 0.7
	if old:
		_purge(eq)
		if player.is_inside_tree():
			WorldItem.spawn(old, at, player.get_parent())
	for s: InvItem in built.spares:
		if not eq.store(s) and player.is_inside_tree():
			WorldItem.spawn(s, at + Vector3(randf_range(-0.3, 0.3), 0.0, randf_range(-0.3, 0.3)), player.get_parent())
	if player.has_method("switch_weapon"):
		player.switch_weapon("rifle" if String(built.item.def.weapon_slot) == "primary" else "pistol")
	return built.item


## Magazine families and calibres the guns being carried can use.
static func _in_use(eq: Equipment) -> Dictionary:
	var fams := {}
	var cals := {}
	for w: InvItem in eq.weapons.values():
		if w == null or not w.def.is_firearm():
			continue
		cals[String(WeaponDB.weapon(w.def.weapon_id).caliber)] = true
		var slots := WeaponDB.slots_of(w)
		if slots.has("magazine"):
			for f in slots.magazine.accepts:
				fams[String(f)] = true
	return {families = fams, calibers = cals}


## Throw out magazines and loose rounds nothing you carry can use any more.
static func _purge(eq: Equipment) -> void:
	var use := _in_use(eq)
	for g: InvGrid in eq.grids(true):
		for e: Dictionary in g.entries.duplicate():
			var it: InvItem = e.item
			if it.def.is_mag() and not it.def.mag_tube and not use.families.has(it.def.mag_family):
				g.remove(it)
			elif it.def.is_ammo():
				var a := AmmoDB.get_ammo(it.def.ammo_id)
				if a and not use.calibers.has(a.caliber):
					g.remove(it)


## Max ammo: every gun you carry full, every magazine for it full, and the spares made
## up to what the gun came with. `only`: just that gun.
static func refill(player: Node, only: InvItem = null) -> void:
	var eq: Equipment = player.character.equipment
	for w: InvItem in eq.weapons.values():
		if w == null or not w.def.is_firearm() or (only != null and w != only):
			continue
		var info := WeaponDB.weapon(w.def.weapon_id)
		var ammo := load_for(String(info.caliber))
		if ammo == null:
			continue
		var mag := w.wpn_mag
		if mag and mag.def.mag_tube:
			mag.fired = 0
			while mag.tube_push(ammo):
				pass
			var want: int = maxi(mag.def.mag_capacity, 4) * SPARES
			var have := 0
			for g: InvGrid in eq.grids(true):
				for e: Dictionary in g.entries:
					var it: InvItem = e.item
					if it.def.is_ammo() and AmmoDB.get_ammo(it.def.ammo_id) and AmmoDB.get_ammo(it.def.ammo_id).caliber == ammo.caliber:
						have += it.count
			var extra: Array[InvItem] = []
			if want > have:
				_loose(extra, ammo, want - have)
			for it: InvItem in extra:
				eq.store(it)
		else:
			var fams: Array = WeaponDB.slots_of(w).magazine.accepts if WeaponDB.slots_of(w).has("magazine") else []
			if mag:
				mag.mag_ammo = ammo
				mag.mag_count = mag.def.mag_capacity
			var n := 0
			for g: InvGrid in eq.grids(true):
				for e: Dictionary in g.entries:
					var it: InvItem = e.item
					if it.def.is_mag() and not it.def.mag_tube and it.def.mag_family in fams:
						it.mag_ammo = ammo
						it.mag_count = it.def.mag_capacity
						n += 1
			var spare_id := String(info.get("enemy_spares", info.get("enemy_mag", EnemyArms.mag_for(w))))
			var cap: int = ItemDB.get_def(spare_id).mag_capacity if ItemDB.get_def(spare_id) else 0
			while cap > 0 and n < (2 if cap >= 50 else SPARES):
				if not eq.store(InvItem.magazine(ammo, cap, spare_id)):
					break
				n += 1
		if String(info.get("action", "")) != "revolver":
			w.wpn_chamber = ammo
	# The guns in your hands pick the change up (an empty one's slide goes forward).
	if "firearms" in player:
		for fa in player.firearms:
			if fa.gun and (only == null or fa.gun == only):
				fa.bind(fa.gun)
		if player.has_method("_set_weapon"):
			player._set_weapon(player.active_weapon)


## Grenades on you.
static func grenades(player: Node) -> int:
	var n := 0
	for g: InvGrid in player.character.equipment.grids(true):
		for e: Dictionary in g.entries:
			if (e.item as InvItem).def.id == "m67":
				n += (e.item as InvItem).count
	return n


## Make your grenades up to GRENADES (a new round, Max Ammo). Returns how many it gave.
static func top_up_grenades(player: Node) -> int:
	var given := 0
	while grenades(player) < GRENADES and player.character.equipment.store(InvItem.create("m67")):
		given += 1
	return given


## Upgrade a gun at the machine: it hits a lot harder, it's full, and it looks the part.
static func upgrade(player: Node, gun: InvItem) -> void:
	gun.set_meta("zombie_upgraded", true)
	if WeaponDB.FINISHES.has("gold"):
		gun.set_meta("finish", "gold")
	refill(player, gun)


static func upgraded(gun: InvItem) -> bool:
	return gun != null and bool(gun.get_meta("zombie_upgraded", false))
