class_name InvItem
extends RefCounted
## One item sitting in a grid (or in the gun, or worn).
## Stackables keep a count; magazines keep their rounds; gear keeps a
## GearInstance (colour, condition and its own storage grids with contents).

var def: ItemDef
var count := 1
var rotated := false
var gear: GearInstance          ## Wearable items.
var mag_ammo: AmmoType          ## Magazines: what's loaded.
var mag_count := 0
var shells: Array[AmmoType] = []  ## Tube magazines: the shells in it, last loaded at the back (fed first).
var fired := 0                     ## A revolver's cylinder: fired cases still in their chambers (they take room).
var condition := 1.0               ## Armour plates: 1 new, worn down by every hit it takes (see Armor).
var wpn_chamber: AmmoType       ## Guns: round in the chamber (null = empty).
var mods: Dictionary = {}       ## Weapons/parts: slot name -> InvItem mounted there (the attachment tree).
var wpn_mag: InvItem:           ## Guns: the magazine in the magazine slot (null = none).
	get:
		return mods.get("magazine")
	set(v):
		if v:
			mods["magazine"] = v
		else:
			mods.erase("magazine")


static func create(id: String, amount := 1) -> InvItem:
	var it := InvItem.new()
	it.def = ItemDB.get_def(id)
	assert(it.def != null, "unknown item " + id)
	it.count = clampi(amount, 1, maxi(1, it.def.max_stack))
	if it.def.is_gear():
		it.gear = GearInstance.create(it.def.gear_id, randi() % maxi(1, GearDB.get_item(it.def.gear_id).colors.size()))
	if it.def.is_weapon() or it.def.is_part():
		WeaponDB.fill_defaults(it)     # comes with its standard parts
	return it


## A special finish on a gun (WeaponDB.FINISHES: "gold"), or "".
func finish() -> String:
	return String(get_meta("finish", ""))


## Its name, finish and all: "Gold-plated AKM".
func full_name() -> String:
	return (String(WeaponDB.FINISHES[finish()].name) + " " if WeaponDB.FINISHES.has(finish()) else "") + def.display_name


static func from_gear(g: GearInstance) -> InvItem:
	var it := InvItem.new()
	it.def = ItemDB.get_def(g.item.id)
	it.gear = g
	return it


static func magazine(ammo: AmmoType, rounds: int, mag_id := "mag_1911") -> InvItem:
	var it := create(mag_id)
	it.mag_ammo = ammo
	it.mag_count = clampi(rounds, 0, it.def.mag_capacity)
	return it


## A 1911 with a magazine of `rounds` and (optionally) one in the chamber: the stainless
## Government Model, or `id` "m1911_ww1" / "m1911_tac" (with `mag_id` "mag_1911_8", 8 rounds).
static func pistol(ammo: AmmoType, rounds_in_mag := 7, chamber := true, id := "m1911", mag_id := "mag_1911") -> InvItem:
	var it := create(id)
	it.wpn_mag = magazine(ammo, rounds_in_mag, mag_id)
	it.wpn_chamber = ammo if chamber else null
	return it


## A Glock 18 with a magazine in ("mag_g17" 17, "mag_g17_19" 19 or "mag_g17_33" 33).
static func glock18(ammo: AmmoType, rounds_in_mag := 19, chamber := true, mag_id := "mag_g17_19") -> InvItem:
	var it := create("glock18")
	it.wpn_mag = magazine(ammo, rounds_in_mag, mag_id)
	it.wpn_chamber = ammo if chamber else null
	return it


## A Glock 30 with a magazine in (its own 10-rounder, or "mag_g21": the 13-rounder).
static func glock30(ammo: AmmoType, rounds_in_mag := 10, chamber := true, mag_id := "mag_g30") -> InvItem:
	var it := create("glock30")
	it.wpn_mag = magazine(ammo, rounds_in_mag, mag_id)
	it.wpn_chamber = ammo if chamber else null
	return it


## A Colt Python with `rounds` in its cylinder (the rest of the chambers empty).
static func python(ammo: AmmoType, rounds := 6) -> InvItem:
	var it := create("python")
	for i in mini(rounds, it.wpn_mag.def.mag_capacity):
		it.wpn_mag.tube_push(ammo)
	return it


## A loaded speedloader for the Python.
static func speedloader(ammo: AmmoType, rounds := 6) -> InvItem:
	var it := create("speedloader_357")
	for i in mini(rounds, 6):
		it.tube_push(ammo)
	return it


## A Beretta M9 with a magazine in (its own 15-rounder, or "mag_m9_20": the 20-rounder).
static func m9(ammo: AmmoType, rounds_in_mag := 15, chamber := true, mag_id := "mag_m9") -> InvItem:
	var it := create("m9")
	it.wpn_mag = magazine(ammo, rounds_in_mag, mag_id)
	it.wpn_chamber = ammo if chamber else null
	return it


## A MAC-10 (wire stock folded) with a 30-round magazine in. It fires from an open bolt:
## `cocked` = the bolt is back, ready (the game keeps that round as "chambered").
static func machine_pistol(ammo: AmmoType, rounds_in_mag := 30, cocked := true) -> InvItem:
	var it := create("mac10")
	it.wpn_mag = magazine(ammo, rounds_in_mag, "mag_mac10")
	it.wpn_chamber = ammo if cocked else null
	return it


## An M4A1 with a 30-round STANAG magazine of `rounds` and (optionally) one chambered.
## An MP5 with a 30-round magazine in.
static func smg(ammo: AmmoType, rounds_in_mag := 30, chamber := true) -> InvItem:
	var it := create("mp5a4")
	it.wpn_mag = magazine(ammo, rounds_in_mag, "mag_mp5")
	it.wpn_chamber = ammo if chamber else null
	return it


static func rifle(ammo: AmmoType, rounds_in_mag := 30, chamber := true) -> InvItem:
	var it := create("m4a1")
	it.wpn_mag = magazine(ammo, rounds_in_mag, "mag_stanag")
	it.wpn_chamber = ammo if chamber else null
	return it


## An M16A2 with a 30-round STANAG in.
static func m16(ammo: AmmoType, rounds_in_mag := 30, chamber := true) -> InvItem:
	var it := create("m16a2")
	it.wpn_mag = magazine(ammo, rounds_in_mag, "mag_stanag")
	it.wpn_chamber = ammo if chamber else null
	return it


## A UMP45 with a 25-round magazine in, its stock out.
static func ump(ammo: AmmoType, rounds_in_mag := 25, chamber := true) -> InvItem:
	var it := create("ump45")
	it.wpn_mag = magazine(ammo, rounds_in_mag, "mag_ump45")
	it.wpn_chamber = ammo if chamber else null
	if it.mods.has("stock"):
		(it.mods.stock as InvItem).set_meta("extended", true)
	return it


## A Marlin 1894 with `rounds` in the tube (and one in the chamber if `chamber`).
static func marlin(ammo: AmmoType, rounds := 9, chamber := true) -> InvItem:
	var it := create("marlin1894")
	for i in rounds:
		it.wpn_mag.tube_push(ammo)
	it.wpn_chamber = ammo if chamber else null
	return it


## A Steyr AUG A1 with a 30-round magazine in (its scope comes with it).
static func aug(ammo: AmmoType, rounds_in_mag := 30, chamber := true) -> InvItem:
	var it := create("aug_a1")
	it.wpn_mag = magazine(ammo, rounds_in_mag, "mag_aug")
	it.wpn_chamber = ammo if chamber else null
	return it


## An FN FAL with a 20-round magazine of `rounds` in and (optionally) one chambered.
static func fal(ammo: AmmoType, rounds_in_mag := 20, chamber := true) -> InvItem:
	var it := create("fal")
	it.wpn_mag = magazine(ammo, rounds_in_mag, "mag_fal")
	it.wpn_chamber = ammo if chamber else null
	return it


## An M14 with a 20-round magazine in.
static func m14(ammo: AmmoType, rounds_in_mag := 20, chamber := true) -> InvItem:
	var it := create("m14")
	it.wpn_mag = magazine(ammo, rounds_in_mag, "mag_m14")
	it.wpn_chamber = ammo if chamber else null
	return it


## An M1 Garand. `rounds_in_clip` left in the en-bloc clip and one in the chamber if
## `chamber`; shot dry (0 left, nothing chambered) the clip is gone and the bolt is open.
static func garand(ammo: AmmoType, rounds_in_clip := 7, chamber := true) -> InvItem:
	var it := create("garand")
	if rounds_in_clip > 0 or chamber:
		it.wpn_mag = magazine(ammo, rounds_in_clip, "clip_garand")
	it.wpn_chamber = ammo if chamber else null
	return it


## An StG 44 with a 30-round magazine in.
static func stg44(ammo: AmmoType, rounds_in_mag := 30, chamber := true) -> InvItem:
	var it := create("stg44")
	it.wpn_mag = magazine(ammo, rounds_in_mag, "mag_stg44")
	it.wpn_chamber = ammo if chamber else null
	return it


## An MP40 with a 32-round stick in, its stock out. Open bolt: `cocked` = bolt back, ready to fire.
static func mp40(ammo: AmmoType, rounds_in_mag := 32, cocked := true) -> InvItem:
	var it := create("mp40")
	it.wpn_mag = magazine(ammo, rounds_in_mag, "mag_mp40")
	it.wpn_chamber = ammo if cocked else null
	if it.mods.has("stock"):
		(it.mods.stock as InvItem).set_meta("extended", true)
	return it


## A PPSh-41 with a magazine in: the 71-round drum, or `mag_id` "mag_ppsh_35" (the box).
## Open bolt: `cocked` = bolt back, ready to fire.
static func ppsh(ammo: AmmoType, rounds_in_mag := 71, cocked := true, mag_id := "mag_ppsh_71") -> InvItem:
	var it := create("ppsh41")
	it.wpn_mag = magazine(ammo, rounds_in_mag, mag_id)
	it.wpn_chamber = ammo if cocked else null
	return it


## A Thompson M1A1 with a 30-round stick in. Open bolt: `cocked` = bolt back, ready to fire.
static func thompson(ammo: AmmoType, rounds_in_mag := 30, cocked := true) -> InvItem:
	var it := create("thompson")
	it.wpn_mag = magazine(ammo, rounds_in_mag, "mag_thompson")
	it.wpn_chamber = ammo if cocked else null
	return it


## An AKM with a 30-round steel magazine in.
static func ak(ammo: AmmoType, rounds_in_mag := 30, chamber := true) -> InvItem:
	var it := create("akm")
	it.wpn_mag = magazine(ammo, rounds_in_mag, "mag_akm")
	it.wpn_chamber = ammo if chamber else null
	return it


## A Mossberg 500 with `shells` in the tube and (optionally) one chambered.
static func shotgun(ammo: AmmoType, shells_in_tube := 5, chamber := true) -> InvItem:
	var it := create("m500")
	for i in mini(shells_in_tube, it.wpn_mag.def.mag_capacity):
		it.wpn_mag.tube_push(ammo)
	it.wpn_chamber = ammo if chamber else null
	return it


## A Winchester 1897 (the trench gun, or the riot gun when `trench` is false) with
## `shells_in_tube` in the tube (up to 5) and (optionally) one chambered.
static func m1897(ammo: AmmoType, shells_in_tube := 5, chamber := true, trench := true) -> InvItem:
	var it := create("m1897" if trench else "m1897_riot")
	for i in mini(shells_in_tube, it.wpn_mag.def.mag_capacity):
		it.wpn_mag.tube_push(ammo)
	it.wpn_chamber = ammo if chamber else null
	return it


## A Benelli M4 with `shells` in the tube (up to 7) and (optionally) one chambered.
static func benelli(ammo: AmmoType, shells_in_tube := 7, chamber := true) -> InvItem:
	var it := create("benelli_m4")
	for i in mini(shells_in_tube, it.wpn_mag.def.mag_capacity):
		it.wpn_mag.tube_push(ammo)
	it.wpn_chamber = ammo if chamber else null
	return it


## An FN SCAR-L with a STANAG of `rounds` in, the stock out unless `extended` is false.
static func scar(ammo: AmmoType, rounds_in_mag := 30, chamber := true, extended := true) -> InvItem:
	var it := create("scar_l")
	it.wpn_mag = magazine(ammo, rounds_in_mag, "mag_stanag")
	it.wpn_chamber = ammo if chamber else null
	if it.mods.has("stock"):
		(it.mods.stock as InvItem).set_meta("extended", extended)
	return it


## A Saiga-12K with `shells_in_mag` in its 8-round magazine, the stock out unless `extended` is false.
static func saiga(ammo: AmmoType, shells_in_mag := 8, chamber := true, extended := true) -> InvItem:
	var it := create("saiga12k")
	it.wpn_mag = magazine(ammo, shells_in_mag, "mag_saiga")
	it.wpn_chamber = ammo if chamber else null
	if it.mods.has("stock"):
		(it.mods.stock as InvItem).set_meta("extended", extended)
	return it


## A Remington 700 with `rounds` in its internal box and (optionally) one chambered.
static func bolt_rifle(ammo: AmmoType, rounds := 4, chamber := true) -> InvItem:
	var it := create("r700")
	for i in mini(rounds, it.wpn_mag.def.mag_capacity):
		it.wpn_mag.tube_push(ammo)
	it.wpn_chamber = ammo if chamber else null
	return it


## A Kar98k with `rounds` in its internal box and (optionally) one chambered.
static func k98k(ammo: AmmoType, rounds := 5, chamber := true) -> InvItem:
	var it := create("k98k")
	for i in mini(rounds, it.wpn_mag.def.mag_capacity):
		it.wpn_mag.tube_push(ammo)
	it.wpn_chamber = ammo if chamber else null
	return it


## Any gun, loaded: `rounds` in its magazine (the gun's first, or mag_id), tube, cylinder or
## chambers, and one in the chamber if `chamber` (a revolver and a double barrel have
## none of their own). stock_out: a folding stock swung out.
static func loaded(id: String, ammo: AmmoType, rounds := -1, chamber := true, mag_id := "", stock_out := false) -> InvItem:
	var it := create(id)
	var w := WeaponDB.weapon(id)
	if it.wpn_mag and it.wpn_mag.def.mag_tube:
		var n: int = it.wpn_mag.def.mag_capacity if rounds < 0 else mini(rounds, it.wpn_mag.def.mag_capacity)
		for i in n:
			it.wpn_mag.tube_push(ammo)
	else:
		if mag_id == "":
			mag_id = WeaponDB.default_mag(id)
		var cap: int = ItemDB.get_def(mag_id).mag_capacity
		it.wpn_mag = magazine(ammo, cap if rounds < 0 else mini(rounds, cap), mag_id)
	if chamber and String(w.get("action", "")) != "revolver":
		it.wpn_chamber = ammo
	if stock_out and it.mods.has("stock"):
		(it.mods.stock as InvItem).set_meta("extended", true)
	return it


## A loaded speedloader for the Model 29.
static func speedloader_44(ammo: AmmoType, rounds := 6) -> InvItem:
	var it := create("speedloader_44")
	for i in mini(rounds, 6):
		it.tube_push(ammo)
	return it


## Tube magazines: load one shell (it goes to the back, so it feeds first). False if full.
func tube_push(ammo: AmmoType) -> bool:
	if shells.size() + fired >= def.mag_capacity:
		return false
	shells.append(ammo)
	_tube_sync()
	return true


## Tube magazines: the next shell out (null if empty).
func tube_pop() -> AmmoType:
	if shells.is_empty():
		return null
	var a: AmmoType = shells.pop_back()
	_tube_sync()
	return a


## Keep mag_count / mag_ammo (what the HUD and the rest read) in step with the tube.
func _tube_sync() -> void:
	mag_count = shells.size()
	mag_ammo = shells.back() if not shells.is_empty() else null


func tube_full() -> bool:
	return def.mag_tube and shells.size() + fired >= def.mag_capacity


static func rounds(ammo_id: String, amount: int) -> InvItem:
	return create(ammo_id, amount)


func footprint() -> Vector2i:
	var s := def.size
	if def.is_weapon():
		s = WeaponDB.stats(self).size     # a suppressor makes the gun longer
	return Vector2i(s.y, s.x) if rotated else s


## Own weight plus everything inside it (rounds in a mag, contents of a bag).
func weight() -> float:
	var kg := def.weight_kg * count
	if def.mag_tube:
		for a: AmmoType in shells:
			kg += ItemDB.round_weight(a)
	elif def.is_mag() and mag_ammo:
		kg += mag_count * ItemDB.round_weight(mag_ammo)
	for m: InvItem in mods.values():
		kg += m.weight()
	if wpn_chamber:
		kg += ItemDB.round_weight(wpn_chamber)
	if gear:
		for g: InvGrid in gear.grids:
			kg += g.content_weight()
	return kg


func contains_grid(grid: InvGrid) -> bool:
	## True if `grid` is somewhere inside this item (stops putting a bag inside itself).
	if gear == null:
		return false
	for g: InvGrid in gear.grids:
		if g == grid:
			return true
		for e in g.entries:
			if (e.item as InvItem).contains_grid(grid):
				return true
	return false


func label() -> String:
	if def.is_plate():
		return "%d%%" % roundi(condition * 100.0)
	if def.is_mag():
		return "%d/%d" % [mag_count, def.mag_capacity]
	if def.is_firearm():
		return "%s+%d" % [str(wpn_mag.mag_count) if wpn_mag else "-", 1 if wpn_chamber else 0]
	if def.id == "c4_charge":
		var t := int(get_meta("timer", 0))
		return "%ds" % t if t > 0 else "clk"
	if def.max_stack > 1:
		return str(count)
	return ""


func info() -> String:
	var lines := [full_name()]
	if def.is_plate():
		lines.append(Armor.plate_info(self))
	if def.is_mag():
		lines.append("%d / %d  %s" % [mag_count, def.mag_capacity, mag_ammo.display_name if mag_ammo and mag_count > 0 else "empty"])
	elif def.is_firearm():
		var m := ("%d in the %s" % [wpn_mag.mag_count, "tube" if wpn_mag.def.mag_tube else "magazine"]) if wpn_mag else "no magazine"
		var c := (wpn_chamber.display_name + " chambered") if wpn_chamber else "chamber empty"
		lines.append("%s, %s" % [m, c])
		if wpn_mag and wpn_mag.def.mag_tube and wpn_mag.mag_count > 0:
			var names: Array[String] = []
			for i in range(wpn_mag.shells.size() - 1, -1, -1):
				names.append(wpn_mag.shells[i].short_name)
			lines.append("Tube (next first): " + ", ".join(names))
		elif wpn_mag and wpn_mag.mag_count > 0:
			lines.append("Loaded with " + wpn_mag.mag_ammo.display_name)
		var st := WeaponDB.stats(self)
		var extras := []
		for e: Dictionary in WeaponDB.walk(self):
			var d: ItemDef = (e.item as InvItem).def
			if d.is_part() and WeaponDB.part(d.part_id).get("scene", "") != "":
				extras.append(d.short_name.to_lower())
		lines.append("Ergo %d  Recoil %d%%  %.1f in barrel%s%s" % [roundi(st.ergo), roundi(st.recoil * 100.0), st.barrel_in,
			("  +" + ", ".join(extras)) if not extras.is_empty() else "", "" if st.working else "  MISSING " + ", ".join(st.missing).to_upper()])
	elif def.is_ammo():
		var a := AmmoDB.get_ammo(def.ammo_id)
		if a.is_shot():
			lines.append("%d shells. %d x %.2f in pellets, %d fps, %d ft-lb" % [count, a.pellets, a.diameter_in, roundi(a.muzzle_fps), roundi(a.muzzle_energy_ftlb())])
		else:
			lines.append("%d %s. %d fps, %d ft-lb" % [count, "shells" if a.caliber == "12 gauge" else "rounds", roundi(a.muzzle_fps), roundi(a.muzzle_energy_ftlb())])
	elif gear:
		var cells := 0
		for g: InvGrid in gear.grids:
			cells += g.size.x * g.size.y
		lines.append("%s%s%s" % [gear.color_name(), ("  |  No. %d" % gear.number) if gear.number > 0 else "", ("  |  %d squares of storage" % cells) if cells > 0 else ""])
	lines.append("%s   %d x %d" % [Units.pounds(weight()), footprint().x, footprint().y])
	if def.description != "":
		lines.append(def.description)
	return "\n".join(lines)
