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
	"cream": Color(0.85, 0.8, 0.68), "burgundy": Color(0.4, 0.08, 0.12), "camel": Color(0.62, 0.45, 0.26),
	"purple": Color(0.35, 0.2, 0.5), "light_grey": Color(0.72, 0.72, 0.72), "royal": Color(0.12, 0.25, 0.6),
	"surgical": Color(0.55, 0.72, 0.85),
	# the factions'
	"saddle": Color(0.45, 0.27, 0.14), "rust": Color(0.42, 0.25, 0.17), "iron": Color(0.36, 0.36, 0.38), "ink": Color(0.07, 0.075, 0.1),
	"lacquer_red": Color(0.42, 0.05, 0.05), "lacquer_black": Color(0.06, 0.055, 0.06), "dust": Color(0.6, 0.5, 0.36), "mustard": Color(0.7, 0.5, 0.12),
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
	"pin_charcoal": {name = "Charcoal pinstripe", kind = 6, base = Color(0.2, 0.2, 0.22), c = [Color(0.72, 0.72, 0.72), Color(0, 0, 0), Color(0, 0, 0)]},
	"pin_navy": {name = "Navy pinstripe", kind = 6, base = Color(0.12, 0.15, 0.26), c = [Color(0.7, 0.72, 0.78), Color(0, 0, 0), Color(0, 0, 0)]},
	"pin_black": {name = "Black pinstripe", kind = 6, base = Color(0.09, 0.09, 0.1), c = [Color(0.75, 0.75, 0.75), Color(0, 0, 0), Color(0, 0, 0)]},
	"pin_brown": {name = "Brown pinstripe", kind = 6, base = Color(0.27, 0.18, 0.12), c = [Color(0.75, 0.66, 0.5), Color(0, 0, 0), Color(0, 0, 0)]},
	"pin_white": {name = "White pinstripe", kind = 6, base = Color(0.82, 0.8, 0.74), c = [Color(0.4, 0.4, 0.42), Color(0, 0, 0), Color(0, 0, 0)]},
	"tweed": {name = "Brown tweed", kind = 5, base = Color(0.33, 0.25, 0.17), c = [Color(0.62, 0.52, 0.36), Color(0, 0, 0), Color(0, 0, 0)]},
	"tweed_grey": {name = "Grey tweed", kind = 5, base = Color(0.28, 0.28, 0.28), c = [Color(0.6, 0.6, 0.58), Color(0, 0, 0), Color(0, 0, 0)]},
	"serape_red": {name = "Red serape", kind = 7, base = Color(0.5, 0.1, 0.08), c = [Color(0.8, 0.72, 0.52), Color(0.12, 0.2, 0.3), Color(0.75, 0.5, 0.12)]},
	"serape_brown": {name = "Brown serape", kind = 7, base = Color(0.36, 0.25, 0.16), c = [Color(0.78, 0.7, 0.55), Color(0.2, 0.15, 0.1), Color(0.7, 0.62, 0.45)]},
	"serape_green": {name = "Green serape", kind = 7, base = Color(0.24, 0.29, 0.17), c = [Color(0.8, 0.75, 0.6), Color(0.14, 0.12, 0.1), Color(0.55, 0.5, 0.35)]},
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
	dress_shirt = [Vector2i(1, 1)],
	denim_jacket = [Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 1)],
	leather_jacket = [Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 1)],
	parka = [Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 2)],
	fleece = [Vector2i(1, 1), Vector2i(1, 1)],
	bomber = [Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 1)],
	rain_jacket = [Vector2i(1, 1), Vector2i(1, 1)],
	blazer = [Vector2i(1, 1)],
	chinos = [Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 1)],
	dress_pants = [Vector2i(1, 1), Vector2i(1, 1)],
	overalls = [Vector2i(2, 1), Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 1)],
	sling_bag = [Vector2i(2, 2), Vector2i(1, 1)],
	bookbag = [Vector2i(3, 4), Vector2i(2, 1)],
	assault_pack = [Vector2i(5, 5), Vector2i(2, 2), Vector2i(1, 2), Vector2i(1, 2)],
	hiking_pack = [Vector2i(5, 7), Vector2i(2, 2), Vector2i(1, 2), Vector2i(1, 2), Vector2i(1, 1)],
	hydration_pack = [Vector2i(2, 3)],
	rucksack = [Vector2i(5, 6), Vector2i(2, 2), Vector2i(2, 2), Vector2i(2, 2)],
	suit_jacket = [Vector2i(1, 2), Vector2i(1, 2), Vector2i(1, 1), Vector2i(1, 1)],
	suit_pants = [Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 1)],
	waistcoat = [Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 2)],
	overcoat = [Vector2i(1, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(1, 1)],
	shoulder_holster = [Vector2i(1, 2), Vector2i(1, 2), Vector2i(2, 1)],
	violin_case = [Vector2i(5, 2), Vector2i(2, 1)],
	bulletproof_vest = [Vector2i(2, 3), Vector2i(2, 3), Vector2i(1, 2), Vector2i(1, 2)],
	western_shirt = [Vector2i(1, 1), Vector2i(1, 1)],
	leather_vest = [Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 2)],
	duster = [Vector2i(1, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(1, 1)],
	chaps = [Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 1)],
	gun_belt = [Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 2)],
	bandolier = [Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 1)],
	saddlebags = [Vector2i(3, 3), Vector2i(3, 3), Vector2i(3, 1)],
	iron_breastplate = [Vector2i(2, 3), Vector2i(2, 3)],
	ninja_jacket = [Vector2i(1, 2), Vector2i(1, 1)],
	ninja_pants = [Vector2i(1, 1), Vector2i(1, 1)],
	utility_sash = [Vector2i(1, 2), Vector2i(1, 2), Vector2i(1, 2), Vector2i(1, 1)],
	ninja_sword = [Vector2i(3, 2)],
	lacquered_cuirass = [Vector2i(2, 3), Vector2i(2, 3)],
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
	dress_shirt = ["Chest"],
	denim_jacket = ["Chest L", "Chest R", "Hand L", "Hand R"],
	leather_jacket = ["Inside", "Hand L", "Hand R"],
	parka = ["Chest L", "Chest R", "Hand L", "Hand R"],
	fleece = ["Hand L", "Hand R"],
	bomber = ["Hand L", "Hand R", "Sleeve"],
	rain_jacket = ["Hand L", "Hand R"],
	blazer = ["Inside"],
	chinos = ["Front L", "Front R", "Back L", "Back R"],
	dress_pants = ["Front L", "Front R"],
	overalls = ["Bib", "Hip L", "Hip R", "Back"],
	sling_bag = ["Main", "Front"],
	bookbag = ["Main", "Front"],
	assault_pack = ["Main", "Front", "Side L", "Side R"],
	hiking_pack = ["Main", "Lid", "Bottle L", "Bottle R", "Hip belt"],
	hydration_pack = ["Main"],
	rucksack = ["Main", "Pocket L", "Pocket C", "Pocket R"],
	suit_jacket = ["Inside L", "Inside R", "Hand L", "Hand R"],
	suit_pants = ["Front L", "Front R", "Back"],
	waistcoat = ["Watch", "Hand", "Inside"],
	overcoat = ["Hand L", "Hand R", "Inside", "Chest"],
	shoulder_holster = ["Mag", "Mag", "Holster"],
	violin_case = ["Case", "Rosin box"],
	bulletproof_vest = ["Front plate", "Back plate", "Pocket L", "Pocket R"],
	western_shirt = ["Chest L", "Chest R"],
	leather_vest = ["Hand L", "Hand R", "Inside"],
	duster = ["Hand L", "Hand R", "Poacher's", "Chest"],
	chaps = ["Front L", "Front R", "Back L", "Back R"],
	gun_belt = ["Loops", "Loops", "Loops", "Loops", "Holster"],
	bandolier = ["Loops", "Loops", "Loops"],
	saddlebags = ["Bag L", "Bag R", "Bedroll"],
	iron_breastplate = ["Front plate", "Back plate"],
	ninja_jacket = ["Inside", "Sleeve"],
	ninja_pants = ["Hip L", "Hip R"],
	utility_sash = ["Pouch", "Pouch", "Pouch", "Fold"],
	ninja_sword = ["Bundle"],
	lacquered_cuirass = ["Front plate", "Back plate"],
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
	belt = Vector2i(1, 2), battle_belt = Vector2i(3, 2),
	polo = Vector2i(2, 2), sweater = Vector2i(2, 2), dress_shirt = Vector2i(2, 2), jersey = Vector2i(2, 2),
	denim_jacket = Vector2i(2, 3), leather_jacket = Vector2i(3, 3), parka = Vector2i(3, 4), fleece = Vector2i(2, 3),
	bomber = Vector2i(2, 3), rain_jacket = Vector2i(2, 2), blazer = Vector2i(3, 3), chinos = Vector2i(2, 3),
	dress_pants = Vector2i(2, 3), overalls = Vector2i(3, 3), hiking_boots = Vector2i(2, 2), dress_shoes = Vector2i(2, 2),
	cowboy_boots = Vector2i(2, 3), neck_gaiter = Vector2i(1, 1), med_mask = Vector2i(1, 1), work_gloves = Vector2i(1, 1),
	fingerless_gloves = Vector2i(1, 1), bucket_hat = Vector2i(2, 1), cowboy_hat = Vector2i(3, 2), gas_mask = Vector2i(2, 2),
	ear_pro = Vector2i(2, 2), sling_bag = Vector2i(2, 2), bookbag = Vector2i(3, 3), assault_pack = Vector2i(4, 4),
	hiking_pack = Vector2i(4, 5), hydration_pack = Vector2i(2, 3), rucksack = Vector2i(4, 5),
	fedora = Vector2i(2, 2), flat_cap = Vector2i(2, 1), suit_jacket = Vector2i(3, 3), suit_pants = Vector2i(2, 3), waistcoat = Vector2i(2, 2),
	overcoat = Vector2i(3, 4), necktie = Vector2i(1, 2), shoulder_holster = Vector2i(2, 2), spats = Vector2i(2, 2), violin_case = Vector2i(5, 2),
	bulletproof_vest = Vector2i(3, 3), outlaw_hat = Vector2i(3, 2), western_shirt = Vector2i(2, 2), leather_vest = Vector2i(2, 2),
	duster = Vector2i(3, 4), poncho = Vector2i(3, 3), chaps = Vector2i(2, 3), gun_belt = Vector2i(3, 2), bandolier = Vector2i(2, 2),
	neckerchief = Vector2i(1, 1), spurred_boots = Vector2i(2, 3), saddlebags = Vector2i(4, 3), iron_breastplate = Vector2i(3, 3),
	ninja_hood = Vector2i(2, 2), ninja_mask = Vector2i(1, 1), war_mask = Vector2i(2, 2), ninja_jacket = Vector2i(2, 3), ninja_pants = Vector2i(2, 3),
	tabi = Vector2i(2, 2), arm_wraps = Vector2i(1, 1), utility_sash = Vector2i(3, 1), ninja_sword = Vector2i(2, 5), lacquered_cuirass = Vector2i(3, 3)}
const SHORTS := {tshirt = "T-shirt", jacket = "Jacket", pants = "Cargo", boots = "Boots", gloves = "Gloves",
	beanie = "Beanie", vest = "Chest rig", cap = "Cap", backpack = "Daypack", plate_carrier = "Carrier", plate_carrier_lp = "LP carrier",
	longsleeve = "Long tee", tank_top = "Tank", flannel = "Flannel", buttonup = "Shirt", combat_shirt = "Combat shirt",
	hoodie = "Hoodie", windbreaker = "Windbreaker", puffer = "Puffer", softshell = "Softshell", work_jacket = "Work jacket",
	coveralls = "Coveralls", hivis = "Hi-vis", jeans = "Jeans", shorts = "Shorts", sweatpants = "Sweats", combat_pants = "Combat pants",
	sneakers = "Sneakers", tac_boots = "Tac boots", boonie = "Boonie", hardhat = "Hard hat", sunglasses = "Shades",
	shooting_glasses = "Glasses", balaclava = "Balaclava", bandana = "Bandana", belt = "Belt", battle_belt = "Battle belt",
	polo = "Polo", sweater = "Sweater", dress_shirt = "Dress shirt", jersey = "Jersey", denim_jacket = "Denim jkt",
	leather_jacket = "Leather jkt", parka = "Parka", fleece = "Fleece", bomber = "Bomber", rain_jacket = "Rain jkt",
	blazer = "Blazer", chinos = "Chinos", dress_pants = "Slacks", overalls = "Overalls", hiking_boots = "Hikers",
	dress_shoes = "Dress shoes", cowboy_boots = "Cowboy boots", neck_gaiter = "Gaiter", med_mask = "Mask",
	work_gloves = "Work gloves", fingerless_gloves = "Fingerless", bucket_hat = "Bucket hat", cowboy_hat = "Stetson",
	gas_mask = "Gas mask", ear_pro = "Ear pro", sling_bag = "Sling bag", bookbag = "Bookbag", assault_pack = "Assault pack",
	hiking_pack = "Hiking pack", hydration_pack = "Hydration", rucksack = "Rucksack",
	fedora = "Fedora", flat_cap = "Newsboy", suit_jacket = "Suit jacket", suit_pants = "Suit pants", waistcoat = "Waistcoat",
	overcoat = "Overcoat", necktie = "Tie", shoulder_holster = "Shoulder rig", spats = "Spats", violin_case = "Violin case",
	bulletproof_vest = "Steel vest", outlaw_hat = "Black hat", western_shirt = "Western shirt", leather_vest = "Leather vest",
	duster = "Duster", poncho = "Poncho", chaps = "Chaps", gun_belt = "Gun belt", bandolier = "Bandolier",
	neckerchief = "Neckerchief", spurred_boots = "Spurs", saddlebags = "Saddlebags", iron_breastplate = "Boiler plate",
	ninja_hood = "Hood", ninja_mask = "Cloth mask", war_mask = "War mask", ninja_jacket = "Ninja jacket", ninja_pants = "Ninja pants",
	tabi = "Tabi", arm_wraps = "Arm wraps", utility_sash = "Sash", ninja_sword = "Sword", lacquered_cuirass = "Cuirass"}
## Pockets that take only one kind of thing (by grid index).
const GRID_ACCEPTS := {
	plate_carrier = {0: "plate", 1: "plate"},
	plate_carrier_lp = {0: "plate", 1: "plate"},
	bulletproof_vest = {0: "plate", 1: "plate"},
	iron_breastplate = {0: "plate", 1: "plate"},
	lacquered_cuirass = {0: "plate", 1: "plate"},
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
	# --- Round two (2026-12-17).
	for spec in [
			["polo", "Polo shirt", "torso_inner", ["torso"], 0.25, 0.0, ["white", "navy", "black", "green", "red", "light_blue", "yellow", "stripe_navy"], Color(0.85, 0.85, 0.82), "Pique knit, three-button collar."],
			["sweater", "Sweater", "torso_inner", ["torso", "upper_arms", "forearms"], 0.6, 0.0, ["cream", "navy", "burgundy", "grey", "heather", "forest", "camel", "plaid_green"], Color(0.1, 0.1, 0.1), "Crewneck wool knit."],
			["dress_shirt", "Dress shirt", "torso_inner", ["torso", "upper_arms", "forearms"], 0.3, 0.2, ["white", "light_blue", "pink", "stripe_navy", "light_grey"], Color(0.9, 0.9, 0.88), "Long sleeves, buttoned cuffs."],
			["jersey", "Sports jersey", "torso_inner", ["torso"], 0.3, 0.0, ["royal", "red", "green", "black", "white", "purple", "orange"], Color(0.9, 0.9, 0.88), "Mesh jersey with striped sleeves and a number on the back."],
			["denim_jacket", "Denim jacket", "torso_outer", ["torso", "upper_arms", "forearms"], 1.0, 1.5, ["denim", "light_denim", "dark_denim", "black"], Color(0.78, 0.55, 0.25), "Trucker jacket: flap chest pockets, contrast stitching."],
			["leather_jacket", "Leather jacket", "torso_outer", ["torso", "upper_arms", "forearms"], 1.6, 1.0, ["black", "brown", "burgundy"], Color(0.65, 0.65, 0.68), "Asymmetric-zip motorcycle jacket."],
			["parka", "Parka", "torso_outer", ["torso", "upper_arms", "forearms"], 1.8, 3.0, ["olive", "black", "navy", "tan", "woodland", "charcoal"], Color(0.55, 0.47, 0.36), "Hip-length insulated coat with a fur-trimmed hood."],
			["fleece", "Fleece jacket", "torso_outer", ["torso", "upper_arms", "forearms"], 0.6, 1.0, ["grey", "black", "navy", "olive", "coyote", "teal"], Color(0.15, 0.15, 0.15), "Full-zip polar fleece with nylon shoulder panels."],
			["bomber", "Bomber jacket", "torso_outer", ["torso", "upper_arms", "forearms"], 1.0, 1.5, ["olive", "black", "navy", "burgundy", "sand"], Color(0.1, 0.1, 0.1), "Flight jacket: rib-knit cuffs and hem, sleeve pocket."],
			["rain_jacket", "Rain jacket", "torso_outer", ["torso", "upper_arms", "forearms"], 0.5, 1.0, ["yellow", "red", "blue", "olive", "black", "orange"], Color(0.1, 0.1, 0.1), "Waterproof shell with taped seams and a hood."],
			["blazer", "Blazer", "torso_outer", ["torso", "upper_arms", "forearms"], 1.0, 0.5, ["charcoal", "navy", "black", "camel", "grey"], Color(0.1, 0.1, 0.1), "Two-button suit jacket."],
			["chinos", "Chinos", "legs", ["hips", "thighs", "shins"], 0.6, 1.0, ["khaki", "navy", "olive", "camel", "grey", "black", "sand"], Color(0.1, 0.1, 0.1), "Cotton twill trousers."],
			["dress_pants", "Dress pants", "legs", ["hips", "thighs", "shins"], 0.5, 0.5, ["charcoal", "navy", "black", "grey"], Color(0.1, 0.1, 0.1), "Pressed wool slacks."],
			["overalls", "Bib overalls", "legs", ["hips", "thighs", "shins"], 1.4, 2.0, ["denim", "khaki", "brown", "navy", "stripe_navy"], Color(0.72, 0.6, 0.35), "Work overalls with a bib pocket."],
			["hiking_boots", "Hiking boots", "feet", ["feet"], 1.2, 0.0, ["brown", "tan", "grey", "olive"], Color(0.08, 0.08, 0.08), "Leather and mesh, lugged soles."],
			["dress_shoes", "Dress shoes", "feet", ["feet"], 0.9, 0.0, ["black", "brown", "burgundy"], Color(0.06, 0.06, 0.06), "Polished leather oxfords."],
			["cowboy_boots", "Cowboy boots", "feet", ["feet"], 1.5, 0.0, ["brown", "black", "tan", "camel"], Color(0.2, 0.12, 0.07), "Stitched shafts, stacked heels."],
			["neck_gaiter", "Neck gaiter", "face", [], 0.05, 0.0, ["black", "multicam", "woodland", "olive", "grey", "desert"], Color(0.1, 0.1, 0.1), "Stretch tube pulled up over the nose."],
			["med_mask", "Medical mask", "face", [], 0.01, 0.0, ["surgical", "white", "black"], Color(0.9, 0.9, 0.9), "Pleated surgical mask."],
			["work_gloves", "Work gloves", "hands", ["hands"], 0.2, 0.0, ["tan", "brown", "yellow", "grey"], Color(0.4, 0.3, 0.2), "Leather palms, canvas backs."],
			["fingerless_gloves", "Fingerless gloves", "hands", [], 0.08, 0.0, ["black", "olive", "coyote", "grey"], Color(0.1, 0.1, 0.1), "Knit or leather, the fingers bare."]]:
		_add(spec[0], spec[1], spec[2], S, spec[3], spec[4], spec[5], _c(spec[6]), spec[7], spec[8])
	for spec in [["bucket_hat", "Bucket hat", "head", ["khaki", "black", "olive", "white", "woodland", "desert"], 0.1, 0.0, ""],
			["cowboy_hat", "Cowboy hat", "head", ["tan", "brown", "black", "cream"], 0.2, 0.0, ""],
			["gas_mask", "Gas mask", "face", ["black", "olive", "grey"], 0.7, 0.0, "rough"],
			["ear_pro", "Hearing protection", "accessory", ["black", "olive", "coyote", "hivis_orange"], 0.3, 0.0, "shiny"],
			["sling_bag", "Sling bag", "back", ["black", "grey", "coyote", "navy", "olive"], 0.4, 5.0, ""],
			["bookbag", "School backpack", "back", ["navy", "black", "red", "green", "purple", "grey", "royal"], 0.5, 20.0, ""],
			["assault_pack", "Assault pack", "back", ["coyote", "multicam", "black", "olive", "woodland"], 1.6, 33.0, ""],
			["hiking_pack", "Hiking pack", "back", ["green", "orange", "royal", "grey", "red", "olive"], 2.0, 60.0, ""],
			["hydration_pack", "Hydration pack", "back", ["black", "coyote", "olive", "multicam", "blue"], 0.5, 6.0, ""],
			["rucksack", "Military rucksack", "back", ["olive", "woodland", "coyote", "black"], 2.4, 50.0, ""]]:
		var descs := {bucket_hat = "Soft cotton hat with a short sloping brim.", cowboy_hat = "Pinched crown, brim curled up at the sides.",
			gas_mask = "Rubber facepiece, two eye lenses, a filter on the left cheek.", ear_pro = "Earmuffs. Gunfire doesn't ring your ears so much.",
			sling_bag = "One strap across the chest; a small bag on the back.", bookbag = "Two straps, a main pocket and a front pocket.",
			assault_pack = "33 L, MOLLE webbing, front and side pouches.", hiking_pack = "60 L frame pack with a lid, bottle pockets, a hip belt and a sleeping pad.",
			hydration_pack = "Slim pack with a drinking tube down the strap.", rucksack = "ALICE-style rucksack on a frame: three outside pockets and a flap."}
		var h := _add(spec[0], spec[1], spec[2], R, [], spec[4], spec[5], _c(spec[3]), Color(0.1, 0.1, 0.1), descs[spec[0]])
		h.attach_bone = "UpperChest" if spec[2] == "back" else "Head"
		if spec[6] == "shiny":
			h.roughness = 0.4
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
	_add_faction_gear()
	# Storage. Pockets come only from what you wear.
	for id: String in GRIDS:
		var layout: Array[Vector2i] = []
		for s: Vector2i in GRIDS[id]:
			layout.append(s)
		_items[id].grid_layout = layout


## What the factions wear (Faction): gangsters, cowboys and ninjas. Models come from
## tools/blender/faction_gear_build.py. Each has its own armour, which takes the same
## plates as a plate carrier (the leaves, iron and lacquer are for show: the plates do
## the stopping).
static func _add_faction_gear() -> void:
	const BRASS := Color(0.8, 0.6, 0.25)
	const STEEL := Color(0.62, 0.63, 0.66)
	const GOLD := Color(0.85, 0.65, 0.22)
	const PEARL := Color(0.88, 0.86, 0.8)
	const HORN := Color(0.1, 0.08, 0.07)
	var body3 := ["torso", "upper_arms", "forearms"]
	var legs3 := ["hips", "thighs", "shins"]
	# id, name, slot, attach bone ("" = skinned), hides, kg, litres, palette, accent, trim, trim metal, roughness, description
	for g: Array in [
		# --- gangsters
		["fedora", "Fedora", "head", "Head", [], 0.15, 0.0, ["charcoal", "black", "brown", "grey", "cream", "navy"], Color(0.05, 0.05, 0.06), Color(0, 0, 0, 0), 0.0, 0.95,
			"Felt, pinched at the front, brim snapped down over the eyes. A black ribbon and a bow."],
		["flat_cap", "Newsboy cap", "head", "Head", [], 0.12, 0.0, ["tweed", "tweed_grey", "charcoal", "brown", "plaid_green"], Color(0.1, 0.1, 0.1), Color(0, 0, 0, 0), 0.0, 0.95,
			"Eight panels of tweed and a button on top."],
		["suit_jacket", "Double-breasted suit jacket", "torso_outer", "", body3, 1.1, 1.0, ["pin_charcoal", "pin_navy", "pin_black", "pin_brown", "pin_white", "charcoal"], Color(0.88, 0.87, 0.84), HORN, 0.0, 0.85,
			"Wide peak lapels, six buttons, a pocket square. Roomy enough inside for a magazine or two."],
		["suit_pants", "Suit trousers", "legs", "", legs3, 0.6, 0.5, ["pin_charcoal", "pin_navy", "pin_black", "pin_brown", "pin_white", "charcoal"], Color(0.1, 0.1, 0.1), Color(0, 0, 0, 0), 0.0, 0.85,
			"High-waisted, wide in the leg, turned up at the bottom."],
		["waistcoat", "Waistcoat", "torso_outer", "", [], 0.35, 0.5, ["pin_charcoal", "black", "burgundy", "pin_navy", "grey", "tweed"], Color(0.16, 0.16, 0.18), GOLD, 0.7, 0.85,
			"Five buttons, a satin back, and a gold watch chain."],
		["overcoat", "Wool overcoat", "torso_outer", "", body3, 2.4, 3.0, ["camel", "black", "charcoal", "navy", "tweed_grey"], Color(0.1, 0.1, 0.1), HORN, 0.0, 0.95,
			"Knee-length and heavy, with broad lapels. Hides a lot."],
		["necktie", "Silk tie", "accessory", "", [], 0.05, 0.0, ["red", "black", "mustard", "burgundy", "navy", "forest"], Color(0.82, 0.8, 0.74), Color(0, 0, 0, 0), 0.0, 0.5,
			"Striped silk in a tight knot. Goes under a jacket."],
		["shoulder_holster", "Shoulder holster", "vest", "", [], 0.5, 1.0, ["brown", "black", "saddle"], Color(0.13, 0.08, 0.05), BRASS, 0.8, 0.75,
			"Leather harness: a holster under one arm, two magazine pouches under the other."],
		["spats", "Oxfords with spats", "feet", "", ["feet"], 1.0, 0.0, ["black", "brown", "burgundy"], Color(0.87, 0.85, 0.8), Color(0.12, 0.1, 0.09), 0.0, 0.5,
			"Polished toe caps under white buttoned spats."],
		["violin_case", "Violin case", "back", "UpperChest", [], 1.6, 14.0, ["black", "brown", "burgundy"], Color(0.1, 0.07, 0.05), BRASS, 0.8, 0.6,
			"Hard shell, brass catches, green velvet inside. A Thompson fits like it was made for it."],
		["bulletproof_vest", "Steel-leaf vest", "vest", "", [], 2.2, 1.5, ["tan", "charcoal", "khaki", "tweed"], Color(0.3, 0.19, 0.11), STEEL, 0.8, 0.9,
			"What the bank robbers wore: canvas with overlapping steel leaves, buckled at the shoulders and sides. Pockets behind them take 10 x 12 in plates, front and back, and it only protects with plates in."],
		# --- cowboys
		["outlaw_hat", "Outlaw hat", "head", "Head", [], 0.2, 0.0, ["black", "brown", "charcoal", "dust", "cream"], Color(0.12, 0.08, 0.06), STEEL, 0.8, 0.95,
			"Flat crown, wide flat brim, a band of silver conchos."],
		["western_shirt", "Western shirt", "torso_inner", "", body3, 0.35, 0.5, ["red", "dark_denim", "cream", "plaid_blue", "black", "plaid_red", "brown"], Color(0.13, 0.13, 0.15), PEARL, 0.0, 0.9,
			"Pointed yokes, pearl snaps, a stand-up collar."],
		["leather_vest", "Leather vest", "torso_outer", "", [], 0.9, 0.5, ["saddle", "black", "brown", "tan"], Color(0.72, 0.6, 0.4), STEEL, 0.8, 0.75,
			"Open-fronted cowhide, stitched edges, a pair of silver conchos."],
		["duster", "Duster", "torso_outer", "", body3, 2.2, 3.0, ["dust", "brown", "black", "olive", "charcoal"], Color(0.27, 0.18, 0.12), HORN, 0.0, 0.92,
			"Oiled canvas down to the shins, caped over the shoulders, split up the back for the saddle."],
		["poncho", "Serape", "torso_outer", "", ["torso", "upper_arms"], 1.3, 0.0, ["serape_brown", "serape_red", "serape_green"], Color(0.74, 0.66, 0.5), Color(0, 0, 0, 0), 0.0, 1.0,
			"Heavy striped wool with a hole for your head. Nobody can see what you're holding under it."],
		["chaps", "Jeans and chaps", "legs", "", legs3, 1.9, 1.0, ["saddle", "brown", "black", "tan"], Color(0.24, 0.31, 0.46), STEEL, 0.8, 0.8,
			"Fringed leather chaps buckled over blue jeans."],
		["gun_belt", "Gun belt", "belt", "", [], 1.1, 1.5, ["saddle", "black", "brown"], Color(0.5, 0.33, 0.2), BRASS, 0.8, 0.75,
			"Two holsters slung low, loops of cartridges round the back, a big brass buckle."],
		["bandolier", "Shell bandolier", "accessory", "", [], 0.5, 1.0, ["saddle", "black", "brown"], Color(0.5, 0.08, 0.07), BRASS, 0.8, 0.75,
			"Leather across the chest, full of red 12 gauge shells (dummies: the loops behind hold the real ones)."],
		["neckerchief", "Neckerchief", "accessory", "", [], 0.05, 0.0, ["red", "navy", "black", "mustard"], Color(0.85, 0.83, 0.78), Color(0, 0, 0, 0), 0.0, 0.95,
			"A square of spotted cotton, knotted at the back."],
		["spurred_boots", "Riding boots and spurs", "feet", "", ["feet"], 1.8, 0.0, ["saddle", "black", "brown", "rust"], Color(0.72, 0.58, 0.38), STEEL, 0.85, 0.7,
			"Tall, stitched, pointed at the toe, with steel spurs at the heel."],
		["saddlebags", "Saddlebags", "back", "UpperChest", [], 1.8, 24.0, ["saddle", "brown", "black"], Color(0.42, 0.34, 0.26), BRASS, 0.8, 0.8,
			"Two buckled leather bags and a bedroll, on straps for when there's no horse."],
		["iron_breastplate", "Boiler-iron breastplate", "vest", "", [], 3.0, 0.0, ["iron", "rust", "charcoal"], Color(0.3, 0.18, 0.1), STEEL, 0.8, 0.68,
			"Hammered out of a boiler: rivets, dents and leather straps. It takes 10 x 12 in plates behind the iron, front and back, and it only protects with plates in."],
		# --- ninjas
		["ninja_hood", "Shinobi hood", "head", "", [], 0.15, 0.0, ["ink", "charcoal", "navy", "maroon", "forest"], Color(0.3, 0.05, 0.05), Color(0, 0, 0, 0), 0.0, 1.0,
			"A cowl down on to the shoulders and a cloth band knotted behind the head."],
		["ninja_mask", "Shinobi mask", "face", "", [], 0.05, 0.0, ["ink", "charcoal", "navy", "maroon", "forest"], Color(0.1, 0.1, 0.1), Color(0, 0, 0, 0), 0.0, 1.0,
			"Dark cloth wound over the nose, mouth and throat."],
		["war_mask", "Lacquered war mask", "face", "", [], 0.6, 0.0, ["lacquer_red", "lacquer_black", "iron"], Color(0.09, 0.08, 0.08), Color(0.9, 0.82, 0.6), 0.2, 0.42,
			"A snarling half mask with tusks, a horsehair moustache and lames over the throat."],
		["ninja_jacket", "Shinobi jacket", "torso_inner", "", body3, 0.6, 0.5, ["ink", "charcoal", "navy", "maroon", "forest"], Color(0.05, 0.05, 0.055), Color(0.3, 0.3, 0.33), 0.0, 1.0,
			"Wrapped left over right, loose in the sleeve, a pocket sewn inside."],
		["ninja_pants", "Shinobi trousers", "legs", "", legs3, 0.6, 0.5, ["ink", "charcoal", "navy", "maroon", "forest"], Color(0.13, 0.13, 0.14), Color(0, 0, 0, 0), 0.0, 1.0,
			"Loose to the knee, bound tight from there to the ankle."],
		["tabi", "Tabi boots", "feet", "", ["feet"], 0.5, 0.0, ["ink", "charcoal", "navy"], Color(0.05, 0.05, 0.05), Color(0, 0, 0, 0), 0.0, 1.0,
			"Split-toed cloth boots with a thin rubber sole."],
		["arm_wraps", "Arm wraps", "hands", "", [], 0.35, 0.0, ["charcoal", "ink", "maroon", "tan"], Color(0.09, 0.09, 0.1), STEEL, 0.8, 0.95,
			"Cloth from elbow to knuckles, steel splints down the forearm, fingers free."],
		["utility_sash", "Shinobi sash", "belt", "", [], 0.6, 2.0, ["maroon", "ink", "charcoal", "navy"], Color(0.11, 0.1, 0.1), STEEL, 0.85, 0.95,
			"A wide knotted sash with three pouches and a row of throwing spikes (tucked in for show)."],
		["ninja_sword", "Straight sword", "back", "UpperChest", [], 1.4, 6.0, ["lacquer_black", "lacquer_red", "navy"], Color(0.11, 0.1, 0.12), Color(0.35, 0.34, 0.33), 0.8, 0.6,
			"A straight blade in a lacquered scabbard, worn across the back with a bundle tied under it. The bundle opens; the sword's rusted in."],
		["lacquered_cuirass", "Lacquered cuirass", "vest", "", [], 3.2, 0.0, ["lacquer_black", "lacquer_red", "navy"], Color(0.5, 0.09, 0.08), GOLD, 0.8, 0.5,
			"Bands of lacquered steel laced with silk cord, a gilt crest on the chest. It takes 10 x 12 in plates behind the steel, front and back, and it only protects with plates in."],
	]:
		var it := _add(g[0], g[1], g[2], GearItem.Kind.SKINNED if g[3] == "" else GearItem.Kind.RIGID, g[4], g[5], g[6], g[7], g[8], g[12])
		it.attach_bone = g[3]
		it.trim = g[9]
		it.trim_metal = g[10]
		it.roughness = g[11]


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
