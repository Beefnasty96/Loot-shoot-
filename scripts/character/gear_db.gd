class_name GearDB
extends RefCounted
## Catalogue of wearable gear. Models come from tools/blender/gear_build.py.

static var _items: Dictionary = {}

const COLOR_NAMES := {
	"white": Color(0.85, 0.85, 0.82), "grey": Color(0.45, 0.46, 0.47), "black": Color(0.12, 0.12, 0.13),
	"olive": Color(0.33, 0.36, 0.22), "tan": Color(0.62, 0.53, 0.38), "navy": Color(0.16, 0.2, 0.33),
	"red": Color(0.55, 0.12, 0.1), "denim": Color(0.3, 0.38, 0.55), "khaki": Color(0.55, 0.5, 0.36),
	"brown": Color(0.36, 0.24, 0.15), "orange": Color(0.85, 0.42, 0.1), "coyote": Color(0.5, 0.4, 0.27),
	"forest": Color(0.2, 0.3, 0.2), "maroon": Color(0.35, 0.1, 0.12),
	"charcoal": Color(0.22, 0.22, 0.24), "sand": Color(0.75, 0.68, 0.52), "light_blue": Color(0.55, 0.65, 0.8),
	"dark_denim": Color(0.15, 0.2, 0.32), "light_denim": Color(0.45, 0.55, 0.7), "yellow": Color(0.9, 0.75, 0.1),
	"green": Color(0.2, 0.45, 0.25), "blue": Color(0.15, 0.3, 0.65), "hivis_yellow": Color(0.8, 0.95, 0.15),
	"hivis_orange": Color(1.0, 0.45, 0.05), "pink": Color(0.85, 0.5, 0.6), "teal": Color(0.1, 0.45, 0.45),
	"smoke": Color(0.08, 0.08, 0.09), "clear": Color(0.75, 0.8, 0.82), "amber": Color(0.85, 0.6, 0.1),
}

## Patterns, drawn by the cloth shader (shaders/cloth.gdshader): a palette entry can
## name one of these instead of a plain colour. base = the main colour, c = the
## pattern's other colours, kind = the shader's pattern number.
const PATTERNS := {
	"woodland": {name = "Woodland camo", kind = 1, base = Color(0.36, 0.38, 0.24), c = [Color(0.17, 0.24, 0.14), Color(0.36, 0.27, 0.17), Color(0.07, 0.07, 0.06)]},
	"desert": {name = "Desert camo", kind = 1, base = Color(0.7, 0.62, 0.47), c = [Color(0.56, 0.48, 0.34), Color(0.44, 0.34, 0.24), Color(0.3, 0.25, 0.18)]},
	"multicam": {name = "Multi-terrain camo", kind = 2, base = Color(0.6, 0.52, 0.38), c = [Color(0.44, 0.46, 0.3), Color(0.42, 0.32, 0.22), Color(0.26, 0.21, 0.14)]},
	"plaid_red": {name = "Red plaid", kind = 3, base = Color(0.55, 0.1, 0.1), c = [Color(0.08, 0.08, 0.09), Color(0.85, 0.8, 0.7), Color(0, 0, 0)]},
	"plaid_blue": {name = "Blue plaid", kind = 3, base = Color(0.2, 0.27, 0.45), c = [Color(0.06, 0.08, 0.12), Color(0.65, 0.68, 0.72), Color(0, 0, 0)]},
	"plaid_green": {name = "Green plaid", kind = 3, base = Color(0.2, 0.32, 0.2), c = [Color(0.08, 0.1, 0.08), Color(0.75, 0.62, 0.25), Color(0, 0, 0)]},
	"stripe_navy": {name = "Navy stripe", kind = 4, base = Color(0.85, 0.85, 0.82), c = [Color(0.16, 0.2, 0.33), Color(0, 0, 0), Color(0, 0, 0)]},
	"stripe_red": {name = "Red stripe", kind = 4, base = Color(0.85, 0.85, 0.82), c = [Color(0.55, 0.12, 0.1), Color(0, 0, 0), Color(0, 0, 0)]},
	"heather": {name = "Heather grey", kind = 5, base = Color(0.45, 0.46, 0.47), c = [Color(0.72, 0.72, 0.72), Color(0, 0, 0), Color(0, 0, 0)]},
	"heather_navy": {name = "Heather navy", kind = 5, base = Color(0.16, 0.2, 0.33), c = [Color(0.45, 0.5, 0.6), Color(0, 0, 0), Color(0, 0, 0)]},
}


## Storage grids per item (width x height squares) and their labels.
const GRIDS := {
	pants = [Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 2)],
	jacket = [Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 2)],
	vest = [Vector2i(1, 2), Vector2i(1, 2), Vector2i(1, 2), Vector2i(1, 2), Vector2i(1, 1), Vector2i(1, 1), Vector2i(2, 2)],
	backpack = [Vector2i(4, 5)],
	plate_carrier = [Vector2i(2, 3), Vector2i(2, 3), Vector2i(1, 2), Vector2i(1, 2), Vector2i(1, 2), Vector2i(2, 1)],
	plate_carrier_lp = [Vector2i(2, 3), Vector2i(2, 3), Vector2i(1, 1)],
	flannel = [Vector2i(1, 1), Vector2i(1, 1)],
	buttonup = [Vector2i(1, 1)],
	combat_shirt = [Vector2i(1, 1), Vector2i(1, 1)],
	hoodie = [Vector2i(2, 1)],
	windbreaker = [Vector2i(1, 1), Vector2i(1, 1)],
	puffer = [Vector2i(1, 2), Vector2i(1, 2)],
	softshell = [Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 2)],
	work_jacket = [Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 2)],
	coveralls = [Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 2), Vector2i(1, 2)],
	hivis = [Vector2i(1, 1), Vector2i(1, 1)],
	jeans = [Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 1)],
	shorts = [Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 2)],
	sweatpants = [Vector2i(1, 1), Vector2i(1, 1)],
	combat_pants = [Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 2)],
	battle_belt = [Vector2i(1, 2), Vector2i(1, 2), Vector2i(1, 1), Vector2i(2, 1)],
}
const GRID_NAMES := {
	pants = ["Front L", "Front R", "Back L", "Back R", "Cargo L", "Cargo R"],
	jacket = ["Chest L", "Chest R", "Hand L", "Hand R"],
	vest = ["Mag", "Mag", "Mag", "Mag", "Utility", "Utility", "Admin"],
	backpack = ["Main"],
	plate_carrier = ["Front plate", "Back plate", "Mag", "Mag", "Mag", "Admin"],
	plate_carrier_lp = ["Front plate", "Back plate", "Admin"],
	flannel = ["Chest L", "Chest R"],
	buttonup = ["Chest"],
	combat_shirt = ["Sleeve L", "Sleeve R"],
	hoodie = ["Pocket"],
	windbreaker = ["Hand L", "Hand R"],
	puffer = ["Hand L", "Hand R"],
	softshell = ["Chest L", "Chest R", "Hand L", "Hand R"],
	work_jacket = ["Chest", "Hand L", "Hand R"],
	coveralls = ["Chest L", "Chest R", "Hip L", "Hip R", "Leg"],
	hivis = ["Pocket L", "Pocket R"],
	jeans = ["Front L", "Front R", "Back L", "Back R"],
	shorts = ["Front L", "Front R", "Cargo L", "Cargo R"],
	sweatpants = ["Pocket L", "Pocket R"],
	combat_pants = ["Front L", "Front R", "Back L", "Back R", "Cargo L", "Cargo R"],
	battle_belt = ["Mag", "Mag", "IFAK", "Dump"],
}
## Footprint when stored (folded / packed), and the short name on its tile.
const STORED := {tshirt = Vector2i(2, 2), jacket = Vector2i(3, 3), pants = Vector2i(2, 3), boots = Vector2i(2, 2),
	gloves = Vector2i(1, 1), beanie = Vector2i(1, 1), vest = Vector2i(3, 3), cap = Vector2i(2, 1), backpack = Vector2i(4, 4),
	plate_carrier = Vector2i(3, 3), plate_carrier_lp = Vector2i(3, 3),
	longsleeve = Vector2i(2, 2), tank_top = Vector2i(1, 2), flannel = Vector2i(2, 2), buttonup = Vector2i(2, 2), combat_shirt = Vector2i(2, 2),
	hoodie = Vector2i(2, 3), windbreaker = Vector2i(2, 2), puffer = Vector2i(3, 3), softshell = Vector2i(2, 3), work_jacket = Vector2i(3, 3),
	coveralls = Vector2i(3, 3), hivis = Vector2i(2, 2), jeans = Vector2i(2, 3), shorts = Vector2i(2, 2), sweatpants = Vector2i(2, 3),
	combat_pants = Vector2i(2, 3), sneakers = Vector2i(2, 2), tac_boots = Vector2i(2, 2), boonie = Vector2i(2, 1), hardhat = Vector2i(2, 2),
	sunglasses = Vector2i(1, 1), shooting_glasses = Vector2i(1, 1), balaclava = Vector2i(1, 1), bandana = Vector2i(1, 1),
	belt = Vector2i(1, 2), battle_belt = Vector2i(3, 2)}
const SHORTS := {tshirt = "T-shirt", jacket = "Jacket", pants = "Cargo", boots = "Boots", gloves = "Gloves",
	beanie = "Beanie", vest = "Chest rig", cap = "Cap", backpack = "Daypack", plate_carrier = "Carrier", plate_carrier_lp = "LP carrier",
	longsleeve = "Long tee", tank_top = "Tank", flannel = "Flannel", buttonup = "Shirt", combat_shirt = "Combat shirt",
	hoodie = "Hoodie", windbreaker = "Windbreaker", puffer = "Puffer", softshell = "Softshell", work_jacket = "Work jacket",
	coveralls = "Coveralls", hivis = "Hi-vis", jeans = "Jeans", shorts = "Shorts", sweatpants = "Sweats", combat_pants = "Combat pants",
	sneakers = "Sneakers", tac_boots = "Tac boots", boonie = "Boonie", hardhat = "Hard hat", sunglasses = "Shades",
	shooting_glasses = "Glasses", balaclava = "Balaclava", bandana = "Bandana", belt = "Belt", battle_belt = "Battle belt"}
## Pockets that take only one kind of thing (by grid index).
const GRID_ACCEPTS := {
	plate_carrier = {0: "plate", 1: "plate"},
	plate_carrier_lp = {0: "plate", 1: "plate"},
}


static func grid_names(id: String) -> Array:
	return GRID_NAMES.get(id, [])


static func get_item(id: String) -> GearItem:
	_ensure()
	return _items.get(id)


static func all() -> Array[GearItem]:
	_ensure()
	var out: Array[GearItem] = []
	for it: GearItem in _items.values():
		out.append(it)
	return out


static func for_slot(slot: String) -> Array[GearItem]:
	var out: Array[GearItem] = []
	for it in all():
		if it.slot == slot:
			out.append(it)
	return out


static func color_name(c: Color) -> String:
	var best := ""
	var bd := 1e9
	for n: String in COLOR_NAMES:
		var k: Color = COLOR_NAMES[n]
		var d := Vector3(c.r - k.r, c.g - k.g, c.b - k.b).length()
		if d < bd:
			bd = d
			best = n
	return best.capitalize()


## A palette: colour names (COLOR_NAMES) and pattern names (PATTERNS).
static func _c(names: Array) -> Array:
	return names


static func _ensure() -> void:
	if not _items.is_empty():
		return
	var S := GearItem.Kind.SKINNED
	var R := GearItem.Kind.RIGID
	_add("tshirt", "T-shirt", "torso_inner", S, ["torso", "upper_arms"], 0.2, 0.0,
		_c(["white", "grey", "black", "olive", "navy", "red", "maroon", "heather", "stripe_navy", "teal", "sand"]), Color(0.1, 0.1, 0.1), "Plain cotton tee.")
	_add("jacket", "Field jacket", "torso_outer", S, ["torso", "upper_arms", "forearms"], 1.4, 2.0,
		_c(["olive", "black", "tan", "navy", "brown", "forest", "woodland", "desert"]), Color(0.1, 0.1, 0.1), "Canvas jacket. Two chest pockets.")
	_add("pants", "Cargo pants", "legs", S, ["hips", "thighs", "shins"], 0.8, 3.0,
		_c(["denim", "khaki", "black", "olive", "grey", "coyote", "woodland", "multicam"]), Color(0.12, 0.12, 0.12), "Thigh cargo pockets.")
	_add("boots", "Work boots", "feet", S, ["feet"], 1.6, 0.0,
		_c(["brown", "black", "tan", "coyote"]), Color(0.06, 0.06, 0.06), "Lace-up leather boots.")
	_add("gloves", "Shooting gloves", "hands", S, ["hands"], 0.15, 0.0,
		_c(["black", "tan", "olive", "coyote"]), Color(0.2, 0.2, 0.21), "Thin gloves with knuckle pads.")
	_add("beanie", "Beanie", "head", S, [], 0.1, 0.0,
		_c(["black", "olive", "grey", "orange", "navy", "maroon", "heather", "coyote"]), Color(0.1, 0.1, 0.1), "Knit watch cap.")
	_add("vest", "Chest rig", "vest", S, [], 1.2, 6.0,
		_c(["olive", "tan", "black", "coyote"]), Color(0.1, 0.1, 0.1), "Webbing and magazine pouches.")
	_add("plate_carrier", "Plate carrier", "vest", S, [], 1.4, 7.0,
		_c(["coyote", "olive", "black", "tan"]), Color(0.1, 0.1, 0.1),
		"Front and back pockets for 10 x 12 in armour plates, three rifle magazine pouches and an admin pouch. Protects only with plates in.")
	_add("plate_carrier_lp", "Low-profile plate carrier", "vest", S, [], 0.6, 1.0,
		_c(["black", "coyote", "olive", "navy"]), Color(0.1, 0.1, 0.1),
		"A slick carrier: front and back plate pockets and a small admin pouch, nothing else. Protects only with plates in.")
	# --- More tops (worn next to the skin).
	_add("longsleeve", "Long-sleeve tee", "torso_inner", S, ["torso", "upper_arms", "forearms"], 0.25, 0.0,
		_c(["white", "black", "grey", "navy", "olive", "heather", "heather_navy", "stripe_navy", "maroon"]), Color(0.1, 0.1, 0.1), "Cotton, long sleeves, ribbed cuffs.")
	_add("tank_top", "Tank top", "torso_inner", S, [], 0.12, 0.0,
		_c(["white", "black", "grey", "red", "navy", "heather", "olive"]), Color(0.1, 0.1, 0.1), "Sleeveless cotton vest.")
	_add("flannel", "Flannel shirt", "torso_inner", S, ["torso", "upper_arms", "forearms"], 0.4, 0.5,
		_c(["plaid_red", "plaid_blue", "plaid_green", "plaid_red", "brown", "olive"]), Color(0.1, 0.1, 0.1), "Brushed cotton, button front, two chest pockets.")
	_add("buttonup", "Button-up shirt", "torso_inner", S, ["torso"], 0.25, 0.2,
		_c(["white", "light_blue", "stripe_navy", "stripe_red", "khaki", "pink", "grey"]), Color(0.85, 0.85, 0.82), "Short-sleeved, collared, one chest pocket.")
	_add("combat_shirt", "Combat shirt", "torso_inner", S, ["torso", "upper_arms", "forearms"], 0.35, 0.2,
		_c(["multicam", "woodland", "desert", "olive", "coyote", "black"]), Color(0.5, 0.43, 0.32),
		"Wicking body under the vest, ripstop sleeves in a pattern, zip sleeve pockets.")
	# --- More jackets (over the top).
	_add("hoodie", "Hoodie", "torso_outer", S, ["torso", "upper_arms", "forearms"], 0.7, 1.0,
		_c(["grey", "black", "navy", "maroon", "olive", "heather", "heather_navy", "green", "sand"]), Color(0.1, 0.1, 0.1), "Pullover fleece with a kangaroo pocket.")
	_add("windbreaker", "Windbreaker", "torso_outer", S, ["torso", "upper_arms", "forearms"], 0.35, 1.0,
		_c(["navy", "black", "red", "teal", "yellow", "green", "blue"]), Color(0.85, 0.85, 0.82), "Thin nylon shell with a colour-block chest band.")
	_add("puffer", "Puffer jacket", "torso_outer", S, ["torso", "upper_arms", "forearms"], 0.9, 2.0,
		_c(["black", "navy", "olive", "red", "orange", "charcoal", "sand"]), Color(0.1, 0.1, 0.1), "Quilted down jacket. Warm, bulky.")
	_add("softshell", "Softshell jacket", "torso_outer", S, ["torso", "upper_arms", "forearms"], 0.8, 2.0,
		_c(["black", "coyote", "olive", "charcoal", "multicam", "navy"]), Color(0.15, 0.15, 0.15), "Stretch shell: chest zips, sleeve pockets.")
	_add("work_jacket", "Work jacket", "torso_outer", S, ["torso", "upper_arms", "forearms"], 1.5, 2.5,
		_c(["brown", "tan", "black", "olive", "navy"]), Color(0.3, 0.2, 0.12), "Duck canvas with a corduroy collar.")
	_add("coveralls", "Coveralls", "torso_outer", S, ["torso", "upper_arms", "forearms", "hips", "thighs", "shins"], 1.6, 3.0,
		_c(["navy", "orange", "khaki", "grey", "olive", "blue"]), Color(0.12, 0.12, 0.12), "One-piece work suit over your clothes.")
	_add("hivis", "Hi-vis vest", "vest", S, [], 0.2, 0.5,
		_c(["hivis_yellow", "hivis_orange", "hivis_yellow"]), Color(0.75, 0.77, 0.78), "Fluorescent mesh with reflective tape. Easy to see.")
	# --- More legs and feet.
	_add("jeans", "Jeans", "legs", S, ["hips", "thighs", "shins"], 0.7, 1.0,
		_c(["denim", "dark_denim", "light_denim", "black", "grey", "denim"]), Color(0.78, 0.55, 0.25), "Five-pocket denim.")
	_add("shorts", "Cargo shorts", "legs", S, ["hips", "thighs"], 0.35, 1.5,
		_c(["khaki", "olive", "denim", "black", "sand", "navy", "multicam"]), Color(0.12, 0.12, 0.12), "Knee-length, cargo pockets.")
	_add("sweatpants", "Sweatpants", "legs", S, ["hips", "thighs", "shins"], 0.5, 0.5,
		_c(["grey", "heather", "black", "navy", "heather_navy", "maroon"]), Color(0.1, 0.1, 0.1), "Fleece joggers, cuffed ankles.")
	_add("combat_pants", "Combat pants", "legs", S, ["hips", "thighs", "shins"], 0.8, 3.0,
		_c(["multicam", "woodland", "desert", "olive", "coyote", "black"]), Color(0.12, 0.12, 0.12), "Ripstop with knee pads and thigh pockets.")
	_add("sneakers", "Sneakers", "feet", S, ["feet"], 0.8, 0.0,
		_c(["white", "black", "grey", "red", "navy", "blue"]), Color(0.9, 0.9, 0.88), "Canvas trainers, rubber soles.")
	_add("tac_boots", "Tactical boots", "feet", S, ["feet"], 1.4, 0.0,
		_c(["coyote", "black", "tan", "sand"]), Color(0.06, 0.06, 0.06), "High-top boots, side zip, reinforced toe.")
	# --- Face and belt.
	_add("balaclava", "Balaclava", "face", S, [], 0.1, 0.0,
		_c(["black", "olive", "coyote", "woodland", "multicam"]), Color(0.1, 0.1, 0.1), "Knit face mask with an eye opening.")
	_add("bandana", "Bandana mask", "face", S, [], 0.05, 0.0,
		_c(["red", "black", "navy", "olive", "woodland", "multicam"]), Color(0.85, 0.85, 0.82), "Cotton bandana over the nose and mouth.")
	_add("belt", "Leather belt", "belt", S, [], 0.25, 0.0,
		_c(["brown", "black", "tan"]), Color(0.65, 0.62, 0.55), "Plain belt with a steel buckle.")
	_add("battle_belt", "Battle belt", "belt", S, [], 0.9, 3.0,
		_c(["coyote", "black", "olive", "multicam"]), Color(0.1, 0.1, 0.1), "Padded belt: two magazine pouches, an IFAK and a dump pouch.")
	var cap := _add("cap", "Baseball cap", "head", R, [], 0.1, 0.0,
		_c(["navy", "black", "red", "tan", "olive", "multicam", "woodland", "white", "blue"]), Color(0.1, 0.1, 0.1), "Brim keeps the sun out.")
	cap.attach_bone = "Head"
	var pack := _add("backpack", "Daypack (25 L)", "back", R, [], 1.8, 25.0,
		_c(["tan", "olive", "black", "grey", "coyote"]), Color(0.1, 0.1, 0.1), "Main compartment plus front and side pockets.")
	pack.attach_bone = "UpperChest"
	for spec in [["boonie", "Boonie hat", "head", ["olive", "tan", "woodland", "multicam", "desert", "khaki"], Color(0.1, 0.1, 0.1), "Wide floppy brim all round.", 0.12],
			["hardhat", "Hard hat", "head", ["white", "yellow", "hivis_orange", "blue", "red"], Color(0.1, 0.1, 0.1), "Plastic site helmet. Stops falling bolts, not bullets.", 0.35],
			["sunglasses", "Sunglasses", "face", ["black", "brown", "tan", "black"], Color(0.04, 0.04, 0.05), "Dark lenses.", 0.03],
			["shooting_glasses", "Shooting glasses", "face", ["black", "tan", "grey"], Color(0.6, 0.45, 0.1), "Wraparound safety lenses.", 0.04]]:
		var h := _add(spec[0], spec[1], spec[2], R, [], spec[6], 0.0, _c(spec[3]), spec[4], spec[5])
		h.attach_bone = "Head"
		if spec[0] in ["hardhat", "sunglasses", "shooting_glasses"]:
			h.roughness = 0.35
	# Storage. Pockets come only from what you wear.
	for id: String in GRIDS:
		var layout: Array[Vector2i] = []
		for s: Vector2i in GRIDS[id]:
			layout.append(s)
		_items[id].grid_layout = layout


static func _add(id: String, name: String, slot: String, kind: GearItem.Kind, hides: Array, kg: float, litres: float,
		palette: Array, accent: Color, desc: String) -> GearItem:
	var it := GearItem.new()
	it.id = id
	it.display_name = name
	it.slot = slot
	it.kind = kind
	it.scene_path = "res://assets/gear/%s/%s.glb" % [id, id]
	it.texture_path = "res://assets/gear/%s/%s_detail.png" % [id, id]
	it.hides_regions = PackedStringArray(hides)
	it.weight_kg = kg
	it.capacity_l = litres
	var colors: Array[Color] = []
	var pats := PackedStringArray()
	for n: String in palette:
		if PATTERNS.has(n):
			colors.append(PATTERNS[n].base)
			pats.append(n)
		else:
			colors.append(COLOR_NAMES[n])
			pats.append("")
	it.colors = colors
	it.patterns = pats
	it.accent = accent
	it.description = desc
	_items[id] = it
	return it
