class_name SaveCodec
extends RefCounted
## Items, gear and what a character wears turned into plain dictionaries (for JSON
## save files) and back. Everything is stored by id (item, gear, ammo), so a save
## keeps working when the stats behind those ids are tuned.


# ------------------------------------------------------------------ items

static func item_to(it: InvItem) -> Dictionary:
	var d := {id = it.def.id}
	if it.count != 1:
		d.count = it.count
	if it.rotated:
		d.rot = true
	if it.gear:
		d.gear = gear_to(it.gear)
	if it.def.mag_tube or not it.shells.is_empty():      # a tube, or a side saddle's shells
		d.shells = it.shells.map(func(a: AmmoType): return a.id)
	if it.def.mag_tube:
		if it.fired > 0:
			d.fired = it.fired             # a revolver's empties, still in the cylinder
	elif it.def.is_mag():
		d.rounds = it.mag_count
		if it.mag_ammo:
			d.ammo = it.mag_ammo.id
	if it.wpn_chamber:
		d.chamber = it.wpn_chamber.id
	if it.def.is_plate() and it.condition < 1.0:
		d.cond = snappedf(it.condition, 0.001)
	if bool(it.get_meta("extended", false)):        # a folding stock, pulled out
		d.ext = true
	if int(it.get_meta("timer", 0)) != 0:             # a C4 charge's timer setting
		d.timer = int(it.get_meta("timer", 0))
	if it.finish() != "":                           # a gold-plated gun
		d.finish = it.finish()
	if bool(it.get_meta("held", false)):            # Under the Counter: kept back for you
		d.held = true
	if bool(it.get_meta("loaner", false)):          # from the Rainy Day Kit: no resale value
		d.loan = true
	if not it.mods.is_empty():
		var m := {}
		for slot: String in it.mods:
			m[slot] = item_to(it.mods[slot])
		d.mods = m
	return d


## Null if the item id no longer exists (an item removed from the game).
static func item_from(d: Dictionary) -> InvItem:
	var def := ItemDB.get_def(String(d.get("id", "")))
	if def == null:
		return null
	var it := InvItem.new()
	it.def = def
	it.count = clampi(int(d.get("count", 1)), 1, maxi(1, def.max_stack))
	it.rotated = bool(d.get("rot", false))
	if def.is_gear():
		it.gear = gear_from(d.get("gear", {}), def.gear_id)
	for a_id in d.get("shells", []):
		var a := AmmoDB.get_ammo(String(a_id))
		if a:
			it.shells.append(a)
	if def.mag_tube:
		it.fired = clampi(int(d.get("fired", 0)), 0, def.mag_capacity)
		it._tube_sync()
	elif def.is_mag():
		it.mag_ammo = AmmoDB.get_ammo(String(d.get("ammo", "")))
		it.mag_count = clampi(int(d.get("rounds", 0)), 0, def.mag_capacity) if it.mag_ammo else 0
	if d.has("chamber"):
		it.wpn_chamber = AmmoDB.get_ammo(String(d.chamber))
	if def.is_plate():
		it.condition = clampf(float(d.get("cond", 1.0)), 0.0, 1.0)
	if d.get("ext", false):
		it.set_meta("extended", true)
	if int(d.get("timer", 0)) != 0:
		it.set_meta("timer", int(d.timer))
	if WeaponDB.FINISHES.has(String(d.get("finish", ""))) and def.is_weapon():
		it.set_meta("finish", String(d.finish))
	if d.get("held", false):
		it.set_meta("held", true)
	if d.get("loan", false):
		it.set_meta("loaner", true)
	var mods: Dictionary = d.get("mods", {})
	for slot: String in mods:
		var m := item_from(mods[slot])
		if m:
			it.mods[slot] = m
	return it


# ------------------------------------------------------------------ gear and grids

static func gear_to(g: GearInstance) -> Dictionary:
	var d := {id = g.item.id, color = g.color_index}
	if g.condition < 1.0:
		d.cond = g.condition
	if g.number > 0:
		d.num = g.number
	if not g.grids.is_empty():
		d.grids = g.grids.map(func(gr: InvGrid): return grid_to(gr))
	return d


static func gear_from(d: Dictionary, fallback_id := "") -> GearInstance:
	var id := String(d.get("id", fallback_id))
	if GearDB.get_item(id) == null:
		return null
	var g := GearInstance.create(id, int(d.get("color", 0)))
	g.condition = float(d.get("cond", 1.0))
	if d.has("num") and g.item.numbered:
		g.number = clampi(int(d.num), 1, 99)
	var grids: Array = d.get("grids", [])
	for i in mini(grids.size(), g.grids.size()):
		grid_fill(g.grids[i], grids[i])
	return g


static func grid_to(gr: InvGrid) -> Dictionary:
	var items := []
	for e: Dictionary in gr.entries:
		var pos: Vector2i = e.pos
		items.append({at = [pos.x, pos.y], item = item_to(e.item)})
	return {w = gr.size.x, h = gr.size.y, label = gr.label, items = items}


static func grid_from(d: Dictionary) -> InvGrid:
	var gr := InvGrid.new(int(d.get("w", 1)), int(d.get("h", 1)), String(d.get("label", "")))
	grid_fill(gr, d)
	return gr


## Put a saved grid's items back. Anything that no longer fits where it was (a grid
## that got smaller in an update) goes wherever there's room, or is lost.
static func grid_fill(gr: InvGrid, d: Dictionary) -> void:
	for e: Dictionary in d.get("items", []):
		var it := item_from(e.get("item", {}))
		if it == null:
			continue
		var at: Array = e.get("at", [0, 0])
		if not gr.place(it, Vector2i(int(at[0]), int(at[1]))):
			gr.auto_place(it)


# ------------------------------------------------------------------ a character's kit

static func equipment_to(eq: Equipment) -> Dictionary:
	var worn := {}
	for slot: String in eq.worn:
		worn[slot] = gear_to(eq.worn[slot])
	var weapons := {}
	for slot: String in eq.weapons:
		weapons[slot] = item_to(eq.weapons[slot])
	var d := {worn = worn, weapons = weapons}
	if eq.pouch:
		d.pouch = grid_to(eq.pouch)
	return d


## Dress and arm `eq` from saved data (it should start empty).
static func equipment_from(d: Dictionary, eq: Equipment) -> void:
	var worn: Dictionary = d.get("worn", {})
	for slot: String in worn:
		var g := gear_from(worn[slot])
		if g:
			eq.equip(g)
	var weapons: Dictionary = d.get("weapons", {})
	for slot: String in weapons:
		var it := item_from(weapons[slot])
		if it:
			eq.arm(it)
	if d.has("pouch"):
		eq.pouch = grid_from(d.pouch)


# ------------------------------------------------------------------ looks

static func appearance_to(a: Appearance) -> Dictionary:
	return {skin = _col(a.skin_tone), hair = _col(a.hair_color), eyes = _col(a.eye_color), underwear = _col(a.underwear_color),
		scalp_hair = a.scalp_hair, beard = a.beard, brows = a.brows, height = a.height}


static func appearance_from(d: Dictionary) -> Appearance:
	var a := Appearance.new()
	a.skin_tone = _col_from(d.get("skin"), a.skin_tone)
	a.hair_color = _col_from(d.get("hair"), a.hair_color)
	a.eye_color = _col_from(d.get("eyes"), a.eye_color)
	a.underwear_color = _col_from(d.get("underwear"), a.underwear_color)
	a.scalp_hair = float(d.get("scalp_hair", 1.0))
	a.beard = float(d.get("beard", 0.0))
	a.brows = float(d.get("brows", 1.0))
	a.height = clampf(float(d.get("height", 1.0)), 0.9, 1.1)
	return a


static func _col(c: Color) -> Array:
	return [c.r, c.g, c.b]


static func _col_from(v, fallback: Color) -> Color:
	if v is Array and v.size() >= 3:
		return Color(float(v[0]), float(v[1]), float(v[2]))
	return fallback
