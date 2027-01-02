class_name ShopCounter
extends LootContainer
## A shop's counter (the pawn shop's register): A opens the inventory with the
## shop's stock on the right. Taking something out of the stock buys it; putting
## something of yours into the stock sells it. The inventory screen does the
## trading (InventoryScreen._shop_*), this holds the stock and the prices.
##
## Prices come from what things are worth (an item's value, plus what's fitted to
## it or loaded in it): the shop sells at a markup and buys at a fraction. Cash is
## cash: a roll of it is taken at face value.

const BUY_MARKUP := 1.25
const SELL_RATE := 0.4

## Who's behind the counter. If they're dead the shop is closed.
var keeper: Node
## Money when nobody's being played (test levels).
var test_money := 3000
var keeper_title := "the pawnbroker"
## Closed for now with nobody behind it (the keeper was killed: until the next mission).
var shut := false
## The only kind of thing it buys (an ItemDef.Category; -1 = anything): the pharmacy.
var only := -1


func _init(name_text := "Shop", w := 12, h := 14) -> void:
	super(name_text, w, h)
	add_to_group("shop_counter")


func is_closed() -> bool:
	return shut or (keeper != null and is_instance_valid(keeper) and keeper.get("dead") == true)


func prompt() -> String:
	if is_closed():
		return "Closed" if shut else "Closed: %s is dead" % keeper_title
	return "A: trade with " + keeper_title


func use(p: Player) -> void:
	if is_closed():
		return
	super.use(p)


# ------------------------------------------------------------------ money

func money() -> int:
	var pr: Node = Engine.get_main_loop().root.get_node_or_null("/root/Profiles") if Engine.get_main_loop() else null
	if pr and pr.current:
		return int(pr.current.money)
	return test_money


## Add (or take, if negative) money.
func pay(amount: int) -> void:
	var pr: Node = Engine.get_main_loop().root.get_node_or_null("/root/Profiles") if Engine.get_main_loop() else null
	if pr and pr.current:
		pr.current.money += amount
	else:
		test_money += amount


# ------------------------------------------------------------------ prices

## The perks of whoever's trading (null outside the game).
static func _perks() -> Perks:
	var tree := Engine.get_main_loop() as SceneTree
	var p := tree.get_first_node_in_group("player") if tree else null
	return p.perks if p else null


## What the shop asks over what a thing's worth (Haggler: less).
static func markup() -> float:
	var pk := _perks()
	return 1.15 if pk and pk.has("haggler") else BUY_MARKUP


## The share of its worth the shop pays you (Silver Tongue: more).
static func sell_rate() -> float:
	var pk := _perks()
	return 0.5 if pk and pk.has("silver_tongue") else SELL_RATE


## What a round of this load is worth.
static func round_value(ammo_id: String) -> float:
	var d := ItemDB.get_def(ammo_id)
	return float(d.value) if d else 1.0


## What an item is worth: itself (each one of a stack), what's fitted to it, the
## magazine in it and the rounds in that, the round in the chamber, a shotgun's
## shells, and whatever's packed in it (a backpack's contents).
static func value_of(it: InvItem) -> float:
	if it == null or bool(it.get_meta("loaner", false)):
		return 0.0
	var v := float(it.def.value) * (it.count if it.def.max_stack > 1 else 1)
	if WeaponDB.FINISHES.has(it.finish()):
		v += float(WeaponDB.FINISHES[it.finish()].value)
	for m: InvItem in it.mods.values():
		v += value_of(m)
	if it.wpn_mag:
		v += value_of(it.wpn_mag)
	if it.wpn_chamber:
		v += round_value(it.wpn_chamber.id)
	if it.def.is_mag():
		if it.def.mag_tube:
			for a in it.shells:
				v += round_value((a as AmmoType).id)
		elif it.mag_ammo and it.mag_count > 0:
			v += round_value(it.mag_ammo.id) * it.mag_count
	if it.gear:
		for g: InvGrid in it.gear.grids:
			for e in g.entries:
				v += value_of(e.item)
	return v


## What the shop asks for an item (n of a stack: -1 = all of it).
func buy_price(it: InvItem, n := -1) -> int:
	return ceili(_value_n(it, n) * markup())


## Will they take it off you? (A pharmacy isn't buying rifles.)
func wants(it: InvItem) -> bool:
	return only < 0 or int(it.def.category) == only


## What the shop pays for an item (n of a stack: -1 = all of it).
func sell_price(it: InvItem, n := -1) -> int:
	var rate := 1.0 if it.def.id == "cash" else sell_rate()
	return floori(_value_n(it, n) * rate)


func _value_n(it: InvItem, n: int) -> float:
	if n >= 0 and it.def.max_stack > 1:
		return float(it.def.value) * n
	return value_of(it)
