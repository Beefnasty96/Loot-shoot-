class_name MedDB
extends RefCounted
## What's in a medicine cabinet: how long each thing takes to use, what it does (Vitals
## does it), and how the drugs work. The items themselves are in ItemDB, category MEDICAL.
##   D-pad up picks the right one for what's wrong with you (Vitals.use_meds).
##   Y on one in the inventory uses that one (Vitals.use_item): the only way to take
##   adrenaline and caffeine, which don't treat anything.

## Seconds to use, before Pocket Medic.
const TIME := {ifak = 5.0, medkit = 4.0, painkillers = 1.5, blood_bag = 8.0,
	bandage = 2.5, tourniquet = 2.0, hemostatic = 3.5, chest_seal = 4.0, splint = 5.0, surgical_kit = 20.0, saline = 8.0, medic_bag = 4.0,
	ibuprofen = 1.5, morphine = 1.0, epinephrine = 1.0, caffeine = 1.5,
	surgery = 15.0, improvised_splint = 6.0}        # (the last two: Field Surgeon with an IFAK, Field Splint with nothing)
## Against pain: how long, and what's left of it (0 = none).
const PAIN := {
	painkillers = {time = 120.0, left = 0.25, name = "Painkillers"},
	ibuprofen = {time = 300.0, left = 0.55, name = "Ibuprofen"},
	morphine = {time = 300.0, left = 0.0, name = "Morphine"},
}
const MORPHINE_REGEN := 0.7        ## Stamina comes back this much as fast on morphine,
const CAFFEINE_REGEN := 1.35       ## and this much on caffeine,
const CAFFEINE_TIME := 360.0       ## for this long.
const EPI_TIME := 45.0             ## Adrenaline: sprinting costs half for this long.
const SALINE_ML := 500.0           ## A bag of saline, which only gets you back to
const SALINE_TO := 0.9             ## this much of your volume (it isn't blood).
const MEDKIT_HP := 15.0
const BAG_HP := 25.0
const BAG_USES := 5                ## Medic's bag: uses in a full one (its count).

## The pharmacy's shelves: id -> [chance it's in, fewest, most].
const STOCK := {
	bandage = [1.0, 6, 10], ibuprofen = [1.0, 2, 4], painkillers = [1.0, 2, 4], medkit = [1.0, 2, 3], tourniquet = [1.0, 2, 4], caffeine = [1.0, 2, 3],
	splint = [1.0, 1, 3], ifak = [1.0, 2, 3], hemostatic = [1.0, 1, 3], chest_seal = [0.9, 1, 2], saline = [0.9, 1, 2],
	epinephrine = [0.7, 1, 2], morphine = [0.45, 1, 2], medic_bag = [0.5, 1, 1], surgical_kit = [0.5, 1, 1],
}
## What turns up where a box of pills or a trauma kit would have: [id, weight].
const PILLS := [["painkillers", 50], ["ibuprofen", 27], ["caffeine", 13], ["morphine", 5], ["epinephrine", 5]]
const DRESSINGS := [["ifak", 42], ["bandage", 26], ["tourniquet", 13], ["hemostatic", 9], ["chest_seal", 5], ["splint", 5]]


static func is_med(id: String) -> bool:
	return TIME.has(id) and ItemDB.get_def(id) != null


static func make(id: String, n := 1) -> InvItem:
	return InvItem.create(id, BAG_USES if id == "medic_bag" else n)


## Something medical in place of "painkillers" or "ifak" in somebody's pockets or a cache
## (anything else comes back as it is). Dice of its own, from `rng`'s state, so the rest
## of the loot is what it was.
static func vary(id: String, rng: RandomNumberGenerator) -> InvItem:
	var list: Array = PILLS if id == "painkillers" else (DRESSINGS if id == "ifak" else [])
	if list.is_empty():
		return InvItem.create(id)
	var own := RandomNumberGenerator.new()
	own.seed = hash(str(rng.state) + "med")
	var total := 0
	for l: Array in list:
		total += int(l[1])
	var r := own.randi() % total
	for l: Array in list:
		r -= int(l[1])
		if r < 0:
			return make(String(l[0]), own.randi_range(1, 3) if l[0] == "bandage" else 1)
	return InvItem.create(id)


## A pharmacy's stock for the day.
static func roll_stock(grid: InvGrid, rng: RandomNumberGenerator) -> void:
	var items: Array[InvItem] = []
	for id: String in STOCK:
		var s: Array = STOCK[id]
		if rng.randf() >= float(s[0]):
			continue
		var n := rng.randi_range(int(s[1]), int(s[2]))
		var stack: int = ItemDB.get_def(id).max_stack
		if id == "medic_bag" or stack <= 1:
			for i in n:
				items.append(make(id))
		else:
			while n > 0:
				items.append(make(id, mini(n, stack)))
				n -= stack
	items.sort_custom(func(a: InvItem, b: InvItem): return a.footprint().x * a.footprint().y > b.footprint().x * b.footprint().y)
	for it in items:
		grid.auto_place(it)
