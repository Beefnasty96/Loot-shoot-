extends SceneTree
## The strip mall: five storefronts (Lucky Pawn and the pharmacy open, three coming soon), the truck in
## the lot to drive home and the truck at the cabin to drive here, and trading at the
## pawn counter: buying something out of the stock costs its price, selling something
## into it pays a fraction of its worth, and you can't buy what you can't afford.
## The stock is rolled per character and mission (the same one until the next
## mission), sold unloaded, and the shop shuts if the pawnbroker is killed.
## Run: godot --headless --fixed-fps 60 -s tools/tests/strip_mall_test.gd

var f := 0
var fails := 0
var sm
var hud
var inv


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	sm = load("res://scenes/strip_mall.tscn").instantiate()
	root.add_child(sm)


func _target(grid: InvGrid, cell: Vector2i) -> int:
	for i in inv._targets.size():
		var t: Dictionary = inv._targets[i]
		if t.kind == "cell" and t.grid == grid and t.cell == cell:
			return i
	return -1


## An empty cell in one of the player's grids with room for an item of this size.
func _free_player_target(it: InvItem) -> int:
	for i in inv._targets.size():
		var t: Dictionary = inv._targets[i]
		if t.kind == "cell" and t.grid != sm.counter.grid and inv._is_player_grid(t.grid) and t.grid.fits(it, t.cell):
			return i
	return -1


func _process(_d: float) -> bool:
	f += 1
	if f == 10:
		_static_checks()
	elif f == 12:
		_trade_checks()
	elif f == 13:
		_pharmacy_checks()
	elif f == 14:
		_stock_checks()
		_cabin_checks()
	elif f == 20:
		print("strip mall: %d failures" % fails)
		quit(1 if fails else 0)
	return false


func _static_checks() -> void:
	check(sm.UNITS.size() >= 5, "five storefronts (%d)" % sm.UNITS.size())
	check(sm.UNITS[0][2] == "LUCKY PAWN", "the first is the pawn shop")
	check(sm.truck != null and sm.truck.destination == "res://scenes/stash_house.tscn", "the truck drives back to the cabin")
	check(sm.truck.prompt() == "A: drive to the cabin", "truck prompt: " + sm.truck.prompt())
	var p = sm.player
	check(p.global_position.distance_to(sm.truck.global_position) < 3.5, "you start beside the truck")
	# The truck is reachable with A from where you stand, turned to it.
	p.look_at(Vector3(sm.truck.global_position.x, p.global_position.y, sm.truck.global_position.z))
	check(p.interact_target() == sm.truck, "A at the truck reaches it")
	check(get_nodes_in_group("enemies").is_empty(), "no hostiles")
	# The pawn shop's doorway: nothing to step over from the sidewalk (doors aside).
	var cx: float = (sm.BLD_X0 + sm.PAWN_X1 - 0.1) / 2.0
	for h in [0.2, 0.45]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(cx, h, 1.5), Vector3(cx, h, -1.5), 1)
		check(sm.get_world_3d().direct_space_state.intersect_ray(q).is_empty(), "pawn shop doorway clear at %.2f m" % h)
	check(sm.counter != null and sm.counter.prompt() == "A: trade with the pawnbroker", "the counter: " + sm.counter.prompt())
	check(sm.pawnbroker != null and not sm.pawnbroker.dead, "the pawnbroker is behind it")
	check(sm.counter.grid.entries.size() >= 12, "stock on the counter (%d things)" % sm.counter.grid.entries.size())
	# A at the counter from the customer side.
	p.global_position = Vector3(sm.counter.global_position.x, 0.2, sm.COUNTER_Z + 0.5)
	p.look_at(Vector3(sm.counter.global_position.x, p.global_position.y, sm.COUNTER_Z - 2.0))
	p.look_toward(Vector3(sm.counter.global_position.x, 0.9, sm.COUNTER_Z))      # the counter top
	check(p.interact_target() == sm.counter, "A at the register reaches the counter (%s)" % [p.interact_target()])
	hud = sm._hud
	inv = hud.inventory
	sm.counter.use(p)


func _trade_checks() -> void:
	var shop = sm.counter
	check(inv.is_open() and inv._shop() == shop, "the counter opens the trade screen")
	# Buy the first gun in the stock.
	var gun: InvItem = null
	for e in shop.grid.entries:
		if e.item.def.is_weapon():
			check(true, "a gun for sale: " + e.item.def.display_name)
			break
	# Something that fits in your pockets/pack (the test kit's are small): a handgun if
	# one does, anything otherwise.
	for want_gun in [true, false]:
		for e in shop.grid.entries:
			if gun == null and e.item.def.is_weapon() == want_gun and e.item.def.max_stack <= 1 and _free_player_target(e.item) >= 0:
				gun = e.item
	check(gun != null, "something to buy that fits on you")
	var price: int = shop.buy_price(gun)
	var worth: float = shop.value_of(gun)
	check(price > worth and shop.sell_price(gun) < worth, "sold above its worth ($%d > $%d), bought below ($%d)" % [price, int(worth), shop.sell_price(gun)])
	shop.test_money = price + 5
	inv._cursor = _target(shop.grid, shop.grid.pos_of(gun))
	inv._pick()
	check(inv._held == gun, "picked the gun up off the counter")
	var dst := _free_player_target(gun)
	check(dst >= 0, "room for it on you")
	inv._cursor = dst
	inv._drop()
	check(inv._held == null and not inv._in_shop(gun), "it's yours now")
	check(shop.test_money == 5, "paid $%d (left $%d)" % [price, shop.test_money])
	# Sell it back: into an empty spot in the stock.
	var mine = inv._grid_holding(gun)
	inv._cursor = _target(mine, mine.pos_of(gun))
	inv._pick()
	var back: int = shop.sell_price(gun)
	var spot := Vector2i(-1, -1)
	for y in shop.grid.size.y:
		for x in shop.grid.size.x:
			if spot.x < 0 and shop.grid.fits(gun, Vector2i(x, y)):
				spot = Vector2i(x, y)
	check(spot.x >= 0, "room in the stock to sell into")
	inv._cursor = _target(shop.grid, spot)
	inv._drop()
	check(inv._in_shop(gun) and inv._held == null, "sold it back")
	check(shop.test_money == 5 + back, "got $%d for it" % back)
	# Too dear: it stays in the shop.
	shop.test_money = 1
	inv._cursor = _target(shop.grid, shop.grid.pos_of(gun))
	inv._pick()
	inv._cursor = _free_player_target(gun)
	inv._drop()
	check(inv._held == gun and shop.test_money == 1, "can't buy what you can't afford")
	inv._return_held()
	check(inv._in_shop(gun), "it goes back on the counter")
	# A stack of rounds: buy only what you can afford.
	var stack: InvItem = null
	for e in shop.grid.entries:
		if e.item.def.is_ammo() and e.item.count >= 10:
			stack = e.item
			break
	if stack:
		var each: int = shop.buy_price(stack, 1)
		var n := stack.count
		shop.test_money = each * 3
		inv._cursor = _target(shop.grid, shop.grid.pos_of(stack))
		inv._pick()
		inv._cursor = _free_player_target(stack)
		inv._drop()
		var bought := 0
		for g in [inv._grid_holding(stack)]:
			if g and inv._is_player_grid(g):
				bought = stack.count
		check(bought == 3 and shop.test_money <= each * 3 - shop.buy_price(stack, 3) + 1, "bought 3 of %d rounds for $%d" % [n, each * 3 - shop.test_money])
	inv.close()


func _pharmacy_checks() -> void:
	var p = sm.player
	var shop = sm.drug_counter
	check(sm.UNITS[1][2] == "PINE CREEK DRUG" and shop != null and shop.prompt() == "A: trade with the pharmacist", "the pharmacy's open next door: " + shop.prompt())
	check(sm.pharmacist != null and not sm.pharmacist.dead and sm.pharmacist.model.equipment.get_slot("torso_outer") != null, "the pharmacist's in, in a white coat")
	var cx: float = (sm.PAWN_X1 + sm.DRUG_X1) / 2.0
	var space: PhysicsDirectSpaceState3D = sm.get_world_3d().direct_space_state
	for h in [0.2, 0.45]:
		check(space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(cx, h, 1.5), Vector3(cx, h, -1.3), 1)).is_empty(), "its doorway's clear at %.2f m" % h)
	# Every aisle is wide enough to walk down, door to counter.
	var body := CapsuleShape3D.new()
	body.radius = 0.3
	body.height = 1.7
	var lanes := 0
	var x: float = sm.PAWN_X1 + 0.5
	var was := false
	while x < sm.DRUG_X1 - 0.3:
		var clear := true
		for k in 16:
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = body
			q.collision_mask = 1
			q.transform = Transform3D(Basis(), Vector3(x, 1.06, -1.4 - k * 0.42))
			clear = clear and space.intersect_shape(q, 1).is_empty()
		if clear and not was:
			lanes += 1
		was = clear
		x += 0.05
	check(lanes == 4, "four aisles you can walk down (%d)" % lanes)
	p.global_position = Vector3(shop.global_position.x, 0.2, sm.COUNTER_Z + 0.5)
	p.look_toward(Vector3(shop.global_position.x, 1.05, sm.COUNTER_Z - 0.3))
	check(p.interact_target() == shop, "A at its counter reaches it (%s)" % [p.interact_target()])
	shop.use(p)
	check(inv.is_open() and inv._shop() == shop and shop.grid.entries.size() >= 14, "%d things on the shelves" % shop.grid.entries.size())
	# Buy a tourniquet.
	var tq: InvItem = null
	for e in shop.grid.entries:
		if e.item.def.id == "tourniquet":
			tq = e.item
	shop.test_money = 1000
	inv._cursor = _target(shop.grid, shop.grid.pos_of(tq))
	inv._quick_move()
	check(not inv._in_shop(tq) and shop.test_money == 950, "a tourniquet for $%d" % (1000 - shop.test_money))
	# It buys medicine, and only medicine.
	check(shop.wants(tq) and not shop.wants(InvItem.create("akm")) and sm.counter.wants(InvItem.create("akm")), "they don't want rifles; the pawn shop does")
	var gun_slot := -1
	for i in inv._targets.size():
		var t: Dictionary = inv._targets[i]
		if t.kind == "wslot" and p.character.equipment.get_weapon(t.slot) != null:
			gun_slot = i
	var n: int = p.character.equipment.weapons.size()
	inv._cursor = gun_slot
	inv._quick_move()
	check(p.character.equipment.weapons.size() == n and shop.test_money == 950, "X on your gun in there doesn't sell it")
	inv._cursor = -1
	for i in inv._targets.size():
		var t: Dictionary = inv._targets[i]
		if t.kind == "cell" and inv._is_player_grid(t.grid) and t.grid.item_at(t.cell) == tq:
			inv._cursor = i
	inv._quick_move()
	check(inv._in_shop(tq) and shop.test_money == 950 + shop.sell_price(tq), "the tourniquet they'll take back, for $%d" % shop.sell_price(tq))
	inv.close()
	sm.pharmacist.die()
	check(shop.is_closed() and not sm.counter.is_closed(), "kill the pharmacist and the pharmacy's closed; the pawn shop isn't")


func _stock_checks() -> void:
	var g1 := InvGrid.new(12, 14)
	var g2 := InvGrid.new(12, 14)
	var r1 := RandomNumberGenerator.new()
	r1.seed = 99
	var r2 := RandomNumberGenerator.new()
	r2.seed = 99
	load("res://scripts/levels/strip_mall.gd").roll_pawn_stock(g1, r1)
	load("res://scripts/levels/strip_mall.gd").roll_pawn_stock(g2, r2)
	check(g1.entries.size() == g2.entries.size() and g1.entries.size() >= 12, "the same seed, the same stock (%d)" % g1.entries.size())
	var loaded := 0
	var guns := 0
	for e in g1.entries:
		var it: InvItem = e.item
		if it.def.is_weapon():
			guns += 1
			if it.wpn_chamber or (it.wpn_mag and it.wpn_mag.mag_count > 0) or (it.shells.size() > 0):
				loaded += 1
	check(guns >= 4, "%d guns in the stock" % guns)
	check(loaded == 0, "guns are sold unloaded")
	# Saved and loaded back the same.
	var d := SaveCodec.grid_to(g1)
	var g3 := InvGrid.new(12, 14)
	SaveCodec.grid_fill(g3, d)
	check(g3.entries.size() == g1.entries.size(), "the stock saves and loads")
	# The pawnbroker killed: the shop's closed.
	sm.pawnbroker.die()
	check(sm.counter.is_closed() and sm.counter.prompt().begins_with("Closed"), "closed with the pawnbroker dead")


func _cabin_checks() -> void:
	var src: String = FileAccess.get_file_as_string("res://scripts/levels/stash_house.gd")
	check(src.contains("Truck.new(\"res://scenes/strip_mall.tscn\""), "a truck at the cabin goes to the strip mall")
	check(ResourceLoader.exists("res://assets/vehicles/truck/truck.glb"), "the truck model")
