extends "res://tools/tests/perk_case.gd"
## The medicine cabinet: what each thing fixes and what it doesn't, D-pad up picking the
## right one, Y in the inventory using a particular one, stacks and the medic's bag's uses,
## the drugs, what turns up as loot, and the pharmacy's stock and what it'll buy.
## Run: godot --headless --fixed-fps 60 -s tools/tests/medicine_test.gd

const NEW := ["bandage", "tourniquet", "hemostatic", "chest_seal", "splint", "surgical_kit", "saline", "medic_bag", "ibuprofen", "morphine", "epinephrine", "caffeine"]

var v
var dm
var eq


func run() -> void:
	await yard()
	v = p.vitals
	dm = v.damage
	eq = p.character.equipment
	eq.equip(GearInstance.create("backpack"))
	p.perks.owned.clear()
	_items()
	await _bleeding()
	await _inside()
	await _breaks_blood()
	await _drugs()
	await _by_hand()
	_loot()
	_stock()


func _items() -> void:
	var ok := true
	for id: String in NEW:
		var d := ItemDB.get_def(id)
		ok = ok and d != null and MedDB.is_med(id) and d.category == ItemDef.Category.MEDICAL and ResourceLoader.exists(d.icon_path) and d.value > 0 and d.description.length() > 20
	check(ok, "12 new medical things, each with a price, a picture and what it does")
	check(MedDB.STOCK.keys().all(func(id): return ItemDB.get_def(id) != null), "the pharmacy's list is all real")
	check(not MedDB.is_med("surgery") and not MedDB.is_med("akm"), "an operation isn't an item, and nor's a rifle medicine")


## Empty pockets, no wounds, then these things.
func _fresh(ids: Array) -> void:
	heal()
	v.epi_t = 0.0
	v.caffeine_t = 0.0
	v.pain = 0.0
	v.cheated = false
	for g in eq.grids(true):
		for e in g.entries.duplicate():
			if e.item.def.category == ItemDef.Category.MEDICAL:
				g.remove(e.item)
	for id: String in ids:
		give(MedDB.make(id))


func _wound(zone: String, rate: float, heavy := false, internal := false) -> void:
	dm.add_wound({zone = zone, bone = "", rate = rate, heavy = heavy, through = false, lost = 0.0, internal = internal})


## Start on it and let the time pass. Returns what it said at the start.
func _treat() -> String:
	var said: String = v.use_meds()
	_finish()
	return said


func _finish() -> void:
	if v.using != "":
		v._finish_use()


func _bleeding() -> void:
	_fresh(["bandage", "ifak"])
	_wound("leg_l", 2.0)
	check(v.use_meds() == "Using Gauze..." and absf(v.use_left - 2.5) < 0.01, "an ordinary bleed: gauze, and it saves the IFAK")
	_finish()
	check(dm.external_bleed_rate() < 0.01 and count_of("ifak") == 1 and count_of("bandage") == 0, "stopped, gauze gone")
	_wound("leg_l", 15.0, true)
	check(_treat() == "Using IFAK..." and dm.external_bleed_rate() < 0.01, "an artery: the IFAK")
	_fresh(["bandage"])
	_wound("leg_l", 15.0, true)
	check(_treat() == "No IFAK (arterial bleed!) on you" and dm.external_bleed_rate() > 10.0, "gauze won't do for an artery")
	_fresh(["tourniquet", "ifak"])
	_wound("leg_l", 15.0, true)
	_wound("leg_l", 2.0)
	_wound("arm_r", 1.0)
	check(_treat() == "Tourniquet on the leg..." and absf(dm.external_bleed_rate() - 1.0) < 0.2, "a tourniquet stops everything in the leg, and only the leg (%.1f ml/s left)" % dm.external_bleed_rate())
	_fresh(["tourniquet"])
	_wound("thorax", 15.0, true)
	check(_treat().begins_with("No IFAK") and count_of("tourniquet") == 1, "no good on your chest")
	give(MedDB.make("hemostatic"))
	check(_treat() == "Using Clot..." and dm.external_bleed_rate() < 0.01, "clotting gauze is")
	# A stack, and the medic's bag.
	_fresh([])
	give(MedDB.make("bandage", 3))
	_wound("arm_l", 1.0)
	_treat()
	check(count_of("bandage") == 2, "gauze comes off the stack one at a time")
	_fresh(["medic_bag"])
	check(count_of("medic_bag") == 5, "a medic's bag has five uses")
	_wound("thorax", 15.0, true)
	dm.hp.stomach -= 30.0
	_treat()
	check(count_of("medic_bag") == 4 and dm.external_bleed_rate() < 0.01 and absf(dm.hp.stomach - (DamageModel.ZONES.stomach.max - 5.0)) < 0.1, "one of them stops an artery and mends 25 HP")
	for i in 4:
		dm.hp.stomach -= 30.0
		_treat()
	check(count_of("medic_bag") == 0, "five, and it's empty")
	await ticks(1)


func _inside() -> void:
	_fresh(["ifak"])
	_wound("stomach", 3.0, false, true)
	check(_treat().contains("surgery kit") and dm.internal_bleed_rate() > 2.0, "bleeding inside: an IFAK's no use, and it says what is")
	give(MedDB.make("surgical_kit"))
	check(v.use_meds() == "Operating. Hold still..." and absf(v.use_left - 20.0) < 0.01, "the surgery kit: 20 seconds")
	p._unhandled_input(InputEventAction.new())
	_finish()
	check(dm.internal_bleed_rate() == 0.0 and count_of("surgical_kit") == 0 and count_of("ifak") == 1, "and it's stopped")
	_fresh(["surgical_kit"])
	_wound("stomach", 3.0, false, true)
	own("field_surgeon")
	v.use_meds()
	check(absf(v.use_left - 10.0) < 0.01, "a Field Surgeon does it in 10")
	v.using = ""
	own("field_surgeon", false)
	_fresh(["chest_seal"])
	dm.lungs_hit["lung_l"] = true
	_wound("thorax", 2.0, false, true)
	check(dm.breathing() < 0.7 and not v.can_sprint(), "a hit lung: short of breath, no sprinting")
	check(_treat() == "Sealing your chest..." and dm.breathing() == 1.0 and dm.internal_bleed_rate() > 1.0, "a chest seal: you can breathe, though you're still bleeding inside")
	await ticks(1)


func _breaks_blood() -> void:
	_fresh([])
	dm.broken["leg_l"] = true
	var lame: float = dm.mobility()
	check(_treat() == "Nothing to treat", "a broken leg and no splint: nothing for it")
	give(MedDB.make("splint"))
	check(_treat() == "Splinting the leg..." and dm.mobility() > lame + 0.2, "a splint: %.0f%% speed, from %.0f%%" % [dm.mobility() * 100.0, lame * 100.0])
	_fresh(["saline"])
	dm.blood_ml = dm.blood_max * 0.75
	check(_treat() == "Running a line..." and dm.blood_ml > dm.blood_max * 0.75 + 450.0, "saline puts half a liter back")
	dm.blood_ml = dm.blood_max * 0.84
	give(MedDB.make("saline"))
	_treat()
	check(absf(dm.blood_fraction() - 0.9) < 0.001, "but only to 90%%")
	_fresh(["saline", "blood_bag"])
	dm.blood_ml = dm.blood_max * 0.7
	check(_treat() == "Hanging the blood...", "your own blood first, if you have it")
	await ticks(1)


func _drugs() -> void:
	_fresh(["ibuprofen", "painkillers", "morphine"])
	v.pain = 0.5
	check(_treat() == "Using Pills..." and absf(v.felt_pain() - 0.125) < 0.01, "painkillers first: three quarters of the pain gone")
	_fresh(["ibuprofen"])
	v.pain = 0.5
	_treat()
	check(absf(v.felt_pain() - 0.275) < 0.01 and v.painkiller_time == 300.0, "ibuprofen: a bit under half, for five minutes")
	give(MedDB.make("morphine"))
	var mo: Array = _find("morphine")
	v.use_item(mo[0], mo[1])
	_finish()
	check(v.felt_pain() == 0.0 and v.pain_drug == "morphine" and absf(v.regen_mult() - 0.7) < 0.001, "morphine on top: none at all, and your breath comes back slower")
	_fresh(["painkillers", "morphine"])
	v.pain = 0.9
	check(_treat() == "Using Morph...", "in agony, D-pad up goes for the morphine")
	v.painkiller_time = 0.01
	await ticks(5)
	check(v.painkiller_time == 0.0 and v.pain_drug == "painkillers" and v.regen_mult() == 1.0, "it wears off")
	_fresh(["epinephrine", "caffeine"])
	check(v.use_meds() == "Nothing to treat", "D-pad up never spends adrenaline or caffeine")
	p.stamina.value = 5.0
	p.stamina.winded = true
	var ep: Array = _find("epinephrine")
	v.use_item(ep[0], ep[1])
	_finish()
	check(p.stamina.value == p.stamina.max_value and not p.stamina.winded, "adrenaline: all your stamina back")
	p._exert(0.0)
	check(absf(p.stamina.drain_k - 0.5) < 0.001, "and sprinting costs half")
	var ca: Array = _find("caffeine")
	v.use_item(ca[0], ca[1])
	_finish()
	check(absf(v.regen_mult() - 1.35) < 0.001, "caffeine: your breath comes back a third faster")
	own("adrenaline_junkie")
	check(v.no_use_for("morphine") != "" and v.no_use_for("ibuprofen") != "", "none of it kills pain for an Adrenaline Junkie")
	own("adrenaline_junkie", false)


## Where a thing is: [item, grid].
func _find(id: String) -> Array:
	var f: Dictionary = v._find(id)
	return [f.item, f.grid]


func _by_hand() -> void:
	# Y in the inventory.
	_fresh(["tourniquet", "caffeine", "epinephrine"])
	var hud = load("res://scripts/hud.gd").new()
	hud.player = p
	world.add_child(hud)
	await ticks(3)
	var inv = hud.inventory
	var at := func(id: String) -> void:
		var f: Array = _find(id)
		for i in inv._targets.size():
			var t: Dictionary = inv._targets[i]
			if t.kind == "cell" and t.grid == f[1] and t.grid.item_at(t.cell) == f[0]:
				inv._cursor = i
				return
	var y := InputEventAction.new()
	y.action = "switch_weapon"
	y.pressed = true
	inv.open()
	await ticks(2)
	at.call("tourniquet")
	inv._input(y)
	check(inv.is_open() and v.using == "" and count_of("tourniquet") == 1, "Y on a tourniquet with nothing bleeding: it isn't wasted")
	at.call("epinephrine")
	inv._input(y)
	check(not inv.is_open() and v.using == "epinephrine", "Y on adrenaline: the inventory closes and you're using it")
	await seconds(1.2)
	check(v.epi_t > 40.0 and count_of("epinephrine") == 0, "a second later it's in you")
	hud.queue_free()
	await ticks(2)


func _loot() -> void:
	var rng := RandomNumberGenerator.new()
	var got := {}
	for i in 3000:
		rng.seed = i
		var before := rng.state
		for id in ["painkillers", "ifak"]:
			var it := MedDB.vary(id, rng)
			got[it.def.id] = int(got.get(it.def.id, 0)) + 1
		if rng.state != before:
			check(false, "its dice are its own")
			break
	check(got.size() == 11 and not got.has("surgical_kit") and not got.has("medic_bag"), "bodies and caches have eleven kinds of medicine; surgery kits and medic's bags you buy")
	check(int(got.painkillers) > int(got.morphine) * 5 and MedDB.vary("cash", rng).def.id == "cash", "the good stuff's rare, and cash is still cash")


func _stock() -> void:
	var left_out := 0
	var has := {}
	for i in 60:
		var g := InvGrid.new(8, 10)
		var rng := RandomNumberGenerator.new()
		rng.seed = i
		MedDB.roll_stock(g, rng)
		var ids := {}
		for e in g.entries:
			ids[e.item.def.id] = true
		for id: String in MedDB.STOCK:
			if float(MedDB.STOCK[id][0]) >= 1.0 and not ids.has(id):
				left_out += 1
			if ids.has(id):
				has[id] = int(has.get(id, 0)) + 1
	check(left_out == 0, "the everyday things are always in")
	check(has.size() == MedDB.STOCK.size() and int(has.surgical_kit) < 45 and int(has.morphine) < 45, "the rest comes and goes (surgery kits %d days of 60, morphine %d)" % [has.surgical_kit, has.morphine])
