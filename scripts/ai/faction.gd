class_name Faction
extends RefCounted
## Who's holding the building. A faction decides what its people wear (LOOKS), which guns
## they carry, the armour their plates go in, how good they are on the whole and what
## their ranks are called. Everyone in the themed factions carries a gun.
##
##   mercs      the hostiles there have always been: tactical gear, any gun in the game
##   gangsters  the 1920s mob: Thompsons, Government Models, revolvers and pump shotguns
##   cowboys    Pythons, lever-action Marlins and pump shotguns
##   ninjas     submachine guns and pistols, every one of them suppressed
##   football   shotguns and pistols (two formations), and long bombs: lots of grenades.
##              One team per building: everyone's in the same colours, with a number
##   pirates    pump shotguns, revolvers, old 1911s; beards, a parrot for the captain
##   cartel     AKMs, M4s, FALs, Glock 18s, in heavy plate carriers; the boss's gun is
##              gold-plated and his armour's under his shirt
##   nazis      WWII Germans in field grey (plain uniforms, no insignia): Kar98ks, MP40s,
##              StG44s; steel helmets and lame breastplates
##   us_army    WWII GIs in olive drab: Garands, Thompsons, trench guns and 1911s; M1
##              helmets and flak vests
##
## MissionLevel.faction picks one for a level: the job on the laptop says who's there, and
## Test levels has a "Hostiles" button. To add a faction: an entry in FACTIONS and one in
## LOOKS (its gear goes in GearDB).

const MERCS := "mercs"
const ALL := ["mercs", "gangsters", "cowboys", "ninjas", "football", "pirates", "cartel", "nazis", "us_army"]
## How many teams the football players could be (the colour choices of the team clothes).
const TEAMS := 6

## name / one: the faction and one of its people. count: the HUD's word for them.
## ranks: what each EnemyRank is called. mix: weights for the level's rank and file.
## guns / leader_guns: WeaponDB id -> weight. suppressed: chance of a suppressor on a gun
## that takes one. optics: whether a gun can come with an optic. carrier: the GearDB item
## their plates go in; armour: how likely they are to have any, next to the usual for their
## rank (a leader always does). pockets: what they put on, the first there's room for, when
## nothing they wear holds a magazine. frags: how likely grenades are, next to the usual;
## throwable: what they throw (an "m67", or cowboys' "dynamite").
const FACTIONS := {
	mercs = {name = "Mercenaries", one = "Hostile", count = "Hostiles", ranks = {}, mix = EnemyRank.DEFAULT_MIX,
		guns = {}, leader_guns = {}, suppressed = 0.0, optics = true, carrier = "", armour = 1.0, pockets = ["battle_belt"], frags = 1.0},
	gangsters = {name = "Gangsters", one = "Gangster", count = "Gangsters",
		ranks = {thug = "Goon", regular = "Soldier", veteran = "Enforcer", leader = "Boss"},
		mix = {thug = 40, regular = 45, veteran = 15},
		guns = {thompson = 36, m1911 = 19, m1911_ww1 = 11, python = 12, m500 = 6, m1897_riot = 8, sawedoff = 8},
		leader_guns = {thompson = 70, m500 = 15, m1911 = 15},
		suppressed = 0.0, optics = false, carrier = "bulletproof_vest", armour = 0.6, pockets = ["shoulder_holster", "violin_case"], frags = 1.0},
	cowboys = {name = "Cowboys", one = "Cowboy", count = "Cowboys",
		ranks = {thug = "Ranch hand", regular = "Gunslinger", veteran = "Outlaw", leader = "Gang leader"},
		mix = {thug = 25, regular = 50, veteran = 25},
		guns = {python = 30, marlin1894 = 32, m29 = 14, sawedoff = 10, m500 = 5, m1897_riot = 9},
		leader_guns = {marlin1894 = 55, python = 45},
		suppressed = 0.0, optics = false, carrier = "iron_breastplate", armour = 0.6, pockets = ["gun_belt", "saddlebags"], frags = 1.3, throwable = "dynamite"},
	ninjas = {name = "Ninjas", one = "Ninja", count = "Ninjas",
		ranks = {thug = "Initiate", regular = "Shinobi", veteran = "Shadow", leader = "Master"},
		mix = {thug = 15, regular = 50, veteran = 35},
		guns = {mp5a4 = 30, ump45 = 24, mac10 = 18, m1911_tac = 14, glock30 = 14},
		leader_guns = {mp5a4 = 50, ump45 = 50},
		suppressed = 1.0, optics = true, carrier = "lacquered_cuirass", armour = 0.8, pockets = ["utility_sash", "ninja_sword"], frags = 0.6},
	# Some have more: leader_carrier (his own armour), finish (his gun's: WeaponDB.FINISHES),
	# beards (how many of them have a full one).
	football = {name = "Football players", one = "Football player", count = "Players",
		ranks = {thug = "Rookie", regular = "Starter", veteran = "All-star", leader = "Team captain"},
		mix = {thug = 30, regular = 50, veteran = 20},
		guns = {benelli_m4 = 19, m500 = 13, saiga12k = 12, spas12 = 10, m9 = 15, glock30 = 11, m1911_tac = 10, glock18 = 10},
		leader_guns = {benelli_m4 = 40, saiga12k = 40, m1911_tac = 20},
		suppressed = 0.0, optics = true, carrier = "shoulder_pads", armour = 0.6, pockets = ["hand_warmer", "team_duffel"], frags = 2.2},
	pirates = {name = "Pirates", one = "Pirate", count = "Pirates",
		ranks = {thug = "Deckhand", regular = "Buccaneer", veteran = "Corsair", leader = "Captain"},
		mix = {thug = 35, regular = 45, veteran = 20},
		guns = {m500 = 30, python = 24, m1911_ww1 = 18, marlin1894 = 16, sawedoff = 12},
		leader_guns = {python = 55, m500 = 45},
		suppressed = 0.0, optics = false, carrier = "boarding_cuirass", armour = 0.6, pockets = ["pirate_sash", "treasure_chest"], frags = 1.6,
		beards = 0.7, leader_carrier = "concealed_vest"},
	cartel = {name = "Cartel", one = "Cartel", count = "Cartel gunmen",
		ranks = {thug = "Lookout", regular = "Gunman", veteran = "Hitman", leader = "Kingpin"},
		mix = {thug = 30, regular = 45, veteran = 25},
		guns = {akm = 32, m4a1 = 13, glock18 = 13, uzi = 10, tec9 = 10, saiga12k = 9, fal = 6, m1911 = 4, deagle = 3},
		leader_guns = {akm = 40, deagle = 25, m1911 = 20, glock18 = 15},
		suppressed = 0.0, optics = true, carrier = "assault_carrier", armour = 1.3, pockets = ["thigh_rig", "money_bag"], frags = 1.2,
		leader_carrier = "concealed_vest", finish = "gold"},
	nazis = {name = "Nazis", one = "Nazi", count = "Nazis",
		ranks = {thug = "Grenadier", regular = "Gefreiter", veteran = "Feldwebel", leader = "Hauptmann"},
		mix = {thug = 25, regular = 50, veteran = 25},
		guns = {k98k = 45, mp40 = 30, stg44 = 25},
		leader_guns = {mp40 = 55, stg44 = 45},
		suppressed = 0.0, optics = false, carrier = "sappenpanzer", armour = 1.0, pockets = ["k98_belt", "tornister"], frags = 1.2},
	us_army = {name = "US Army", one = "GI", count = "GIs",
		ranks = {thug = "Private", regular = "Private first class", veteran = "Sergeant", leader = "Lieutenant"},
		mix = {thug = 25, regular = 50, veteran = 25},
		guns = {garand = 50, thompson = 25, m1897 = 12, m1911 = 13},
		leader_guns = {thompson = 60, garand = 40},
		suppressed = 0.0, optics = false, carrier = "flak_vest", armour = 1.0, pockets = ["cartridge_belt", "musette_bag"], frags = 1.3},
}

## What might be in these besides what they put there: item -> chance, one entry a roll.
const TREASURE := {
	treasure_chest = [["cash", 0.7], ["cash", 0.35], ["gold", 0.05]],
	money_bag = [["cash", 1.0], ["cash", 0.6], ["cash", 0.3]],
}

## Outfits, whole looks at a time so the pieces go together. weight: how often;
## wear: slot -> [[GearDB id, weight, colours (names; any if left out; "team": the team's)], ...];
## chance: slot -> how often (always, if left out); match: slots that share the first
## one's colour (a suit's jacket and trousers). leader: only for leaders.
const LOOKS := {
	gangsters = [
		{weight = 42, match = [["torso_outer", "legs"]],
			wear = {head = [["fedora", 100, ["charcoal", "black", "brown", "grey", "navy"]]], torso_inner = [["dress_shirt", 100, ["white", "light_blue", "light_grey", "stripe_navy"]]],
				torso_outer = [["suit_jacket", 100, ["pin_charcoal", "pin_navy", "pin_black", "pin_brown", "charcoal"]]], legs = [["suit_pants", 100]],
				accessory = [["necktie", 100]], feet = [["spats", 55], ["dress_shoes", 45]], back = [["violin_case", 100]], face = [["sunglasses", 100]]},
			chance = {back = 0.15, face = 0.08}},
		{weight = 33, match = [],
			wear = {head = [["flat_cap", 75], ["fedora", 25, ["charcoal", "brown", "grey"]]], torso_inner = [["dress_shirt", 100]],
				torso_outer = [["waistcoat", 100]], legs = [["suit_pants", 100, ["pin_charcoal", "pin_navy", "pin_brown", "charcoal"]]],
				accessory = [["necktie", 100]], vest = [["shoulder_holster", 100]], feet = [["dress_shoes", 80], ["spats", 20]]},
			chance = {accessory = 0.65, vest = 0.85, head = 0.9}},
		{weight = 25, match = [],
			wear = {head = [["fedora", 85, ["charcoal", "black", "brown", "grey", "navy"]], ["flat_cap", 15]], torso_inner = [["dress_shirt", 100, ["white", "light_blue", "light_grey"]]],
				torso_outer = [["overcoat", 100]], legs = [["suit_pants", 100, ["pin_charcoal", "pin_black", "pin_navy", "charcoal"]]],
				accessory = [["necktie", 100]], feet = [["spats", 45], ["dress_shoes", 55]], back = [["violin_case", 100]]},
			chance = {back = 0.4}},
		{weight = 100, leader = true, match = [["torso_outer", "legs"]],
			wear = {head = [["fedora", 100, ["cream", "black"]]], torso_inner = [["dress_shirt", 100, ["white"]]],
				torso_outer = [["suit_jacket", 100, ["pin_white", "pin_black"]]], legs = [["suit_pants", 100]],
				accessory = [["necktie", 100, ["red", "mustard", "burgundy"]]], feet = [["spats", 100, ["black", "burgundy"]]]},
			chance = {}},
	],
	cowboys = [
		{weight = 30, match = [],
			wear = {head = [["cowboy_hat", 65], ["outlaw_hat", 35]], torso_inner = [["western_shirt", 85], ["flannel", 15]], torso_outer = [["duster", 100]],
				legs = [["jeans", 50, ["denim", "dark_denim", "black"]], ["chaps", 50]], belt = [["gun_belt", 100]], feet = [["spurred_boots", 65], ["cowboy_boots", 35]],
				face = [["bandana", 100, ["red", "black", "navy"]]], accessory = [["neckerchief", 100]], hands = [["work_gloves", 100, ["tan", "brown"]]]},
			chance = {face = 0.45, accessory = 0.3, hands = 0.3}},
		{weight = 38, match = [],
			wear = {head = [["cowboy_hat", 75], ["outlaw_hat", 25]], torso_inner = [["western_shirt", 80], ["flannel", 20]], torso_outer = [["leather_vest", 85], ["denim_jacket", 15]],
				legs = [["jeans", 60, ["denim", "dark_denim", "light_denim"]], ["chaps", 40]], belt = [["gun_belt", 100]], feet = [["spurred_boots", 50], ["cowboy_boots", 50]],
				face = [["bandana", 100, ["red", "black", "navy"]]], accessory = [["neckerchief", 60], ["bandolier", 40]], hands = [["work_gloves", 100, ["tan", "brown"]]],
				back = [["saddlebags", 100]]},
			chance = {face = 0.2, accessory = 0.6, hands = 0.25, back = 0.12}},
		{weight = 20, match = [],
			wear = {head = [["cowboy_hat", 60], ["outlaw_hat", 40]], torso_inner = [["western_shirt", 100]], torso_outer = [["poncho", 100]],
				legs = [["jeans", 60, ["denim", "dark_denim", "black"]], ["chaps", 40]], belt = [["gun_belt", 100]], feet = [["spurred_boots", 60], ["cowboy_boots", 40]],
				back = [["saddlebags", 100]]},
			chance = {back = 0.25}},
		{weight = 12, match = [],
			wear = {head = [["cowboy_hat", 100]], torso_inner = [["western_shirt", 60], ["flannel", 40]], legs = [["chaps", 60], ["jeans", 40, ["denim", "dark_denim"]]],
				belt = [["gun_belt", 100]], feet = [["cowboy_boots", 60], ["spurred_boots", 40]], accessory = [["bandolier", 70], ["neckerchief", 30]], face = [["bandana", 100, ["red", "navy"]]]},
			chance = {accessory = 0.9, face = 0.3}},
		{weight = 100, leader = true, match = [],
			wear = {head = [["outlaw_hat", 100, ["black"]]], torso_inner = [["western_shirt", 100, ["red", "black", "cream"]]], torso_outer = [["duster", 100, ["black", "charcoal"]]],
				legs = [["jeans", 100, ["black", "dark_denim"]]], belt = [["gun_belt", 100, ["black"]]], feet = [["spurred_boots", 100, ["black"]]],
				accessory = [["neckerchief", 100, ["red", "black"]]], hands = [["gloves", 100, ["black"]]]},
			chance = {hands = 0.6}},
	],
	ninjas = [
		{weight = 100, match = [["head", "face", "torso_inner", "legs"]],
			wear = {head = [["ninja_hood", 100, ["ink", "charcoal", "navy"]]], face = [["ninja_mask", 100]], torso_inner = [["ninja_jacket", 100]], legs = [["ninja_pants", 100]],
				feet = [["tabi", 100]], hands = [["arm_wraps", 100, ["charcoal", "ink", "maroon"]]], belt = [["utility_sash", 100]], back = [["ninja_sword", 100, ["lacquer_black", "lacquer_red"]]]},
			chance = {back = 0.55, hands = 0.9}},
		{weight = 100, leader = true, match = [["head", "torso_inner", "legs"]],
			wear = {head = [["ninja_hood", 100, ["maroon", "ink"]]], face = [["war_mask", 100]], torso_inner = [["ninja_jacket", 100]], legs = [["ninja_pants", 100]],
				feet = [["tabi", 100, ["ink"]]], hands = [["arm_wraps", 100, ["ink"]]], belt = [["utility_sash", 100, ["ink", "maroon"]]], back = [["ninja_sword", 100, ["lacquer_red", "lacquer_black"]]]},
			chance = {}},
	],
	football = [
		{weight = 78, match = [],
			wear = {head = [["football_helmet", 100, "team"]], face = [["eye_black", 100]], torso_inner = [["longsleeve", 60, ["white", "black", "grey"]], ["tshirt", 40, ["white", "black", "grey"]]],
				torso_outer = [["football_jersey", 100, "team"]], legs = [["football_pants", 100, "team"]], feet = [["cleats", 100, "team"]], hands = [["receiver_gloves", 100, "team"]],
				belt = [["hand_warmer", 100, "team"]], back = [["team_duffel", 100, "team"]]},
			chance = {face = 0.55, torso_inner = 0.5, hands = 0.7, belt = 0.7, back = 0.1}},
		{weight = 22, match = [],                     # off the bench
			wear = {head = [["cap", 60, ["black", "white", "navy"]], ["beanie", 40, ["black", "grey"]]], torso_inner = [["tshirt", 100, ["white", "grey", "black"]]],
				torso_outer = [["varsity_jacket", 100, "team"]], legs = [["football_pants", 45, "team"], ["sweatpants", 55, ["grey", "black", "heather"]]],
				feet = [["sneakers", 60, ["white", "black"]], ["cleats", 40, "team"]], face = [["eye_black", 100]], back = [["team_duffel", 100, "team"]]},
			chance = {head = 0.7, face = 0.3, back = 0.35}},
		{weight = 100, leader = true, match = [],
			wear = {head = [["football_helmet", 100, "team"]], face = [["eye_black", 100]], torso_inner = [["longsleeve", 100, ["black"]]], torso_outer = [["football_jersey", 100, "team"]],
				legs = [["football_pants", 100, "team"]], feet = [["cleats", 100, "team"]], hands = [["receiver_gloves", 100, "team"]], belt = [["hand_warmer", 100, "team"]]},
			chance = {torso_inner = 0.5}},
	],
	pirates = [
		{weight = 42, match = [],
			wear = {head = [["head_scarf", 60], ["tricorn", 40]], torso_inner = [["pirate_shirt", 100]], torso_outer = [["sailor_vest", 100]], legs = [["breeches", 100]],
				belt = [["pirate_sash", 100]], feet = [["bucket_boots", 45], ["buckle_shoes", 55]], face = [["eyepatch", 100]], accessory = [["cutlass_baldric", 100]], back = [["treasure_chest", 100]]},
			chance = {torso_outer = 0.65, face = 0.3, accessory = 0.5, back = 0.08}},
		{weight = 33, match = [],
			wear = {head = [["head_scarf", 100]], torso_inner = [["longsleeve", 100, ["stripe_navy"]]], torso_outer = [["sailor_vest", 100]], legs = [["breeches", 100]],
				belt = [["pirate_sash", 100]], feet = [["buckle_shoes", 60], ["bucket_boots", 40]], face = [["eyepatch", 100]], accessory = [["cutlass_baldric", 100]]},
			chance = {head = 0.9, torso_outer = 0.4, face = 0.3, accessory = 0.35}},
		{weight = 25, match = [],
			wear = {head = [["tricorn", 100]], torso_inner = [["pirate_shirt", 100, ["cream", "white"]]], torso_outer = [["sea_coat", 100, ["navy", "brown", "forest", "charcoal"]]],
				legs = [["breeches", 100]], belt = [["pirate_sash", 100]], feet = [["bucket_boots", 80], ["buckle_shoes", 20]], face = [["eyepatch", 100]],
				accessory = [["cutlass_baldric", 100]], back = [["treasure_chest", 100]]},
			chance = {face = 0.25, accessory = 0.5, back = 0.25}},
		{weight = 100, leader = true, match = [],
			wear = {head = [["captain_hat", 100, ["black"]]], torso_inner = [["pirate_shirt", 100, ["white"]]], torso_outer = [["sea_coat", 100, ["burgundy", "black"]]],
				legs = [["breeches", 100, ["black", "charcoal"]]], belt = [["pirate_sash", 100, ["lacquer_red", "mustard"]]], feet = [["bucket_boots", 100, ["black"]]],
				face = [["eyepatch", 100]], accessory = [["parrot", 100]]},
			chance = {face = 0.6}},
	],
	cartel = [
		{weight = 48, match = [],
			wear = {head = [["cap", 100, ["black", "tan", "multicam"]]], face = [["skull_balaclava", 88], ["balaclava", 12, ["black"]]], accessory = [["comms_headset", 100]],
				torso_inner = [["combat_shirt", 55, ["black", "multicam", "coyote", "olive"]], ["tshirt", 45, ["black", "olive", "grey"]]],
				legs = [["combat_pants", 60, ["black", "multicam", "coyote", "olive"]], ["jeans", 40, ["denim", "dark_denim", "black"]]], feet = [["tac_boots", 100]],
				hands = [["gloves", 100]], belt = [["thigh_rig", 100]]},
			chance = {head = 0.5, accessory = 0.55, hands = 0.7}},
		{weight = 52, match = [],
			wear = {head = [["cap", 100, ["black", "white", "red"]]], face = [["skull_balaclava", 45], ["aviators", 35], ["bandana", 20, ["black", "red"]]], accessory = [["gold_chain", 100]],
				torso_inner = [["polo", 30, ["white", "black", "navy"]], ["tshirt", 25, ["white", "black", "grey"]], ["silk_shirt", 45]], torso_outer = [["bomber", 60, ["black", "olive"]], ["leather_jacket", 40, ["black"]]],
				legs = [["jeans", 75, ["denim", "dark_denim", "light_denim", "black"]], ["chinos", 25, ["khaki", "black"]]], feet = [["ostrich_boots", 50], ["sneakers", 35, ["white", "black"]], ["tac_boots", 15]],
				belt = [["trophy_belt", 60], ["thigh_rig", 40]], back = [["money_bag", 100]]},
			chance = {head = 0.45, face = 0.7, accessory = 0.55, torso_outer = 0.2, back = 0.14}},
		{weight = 100, leader = true, match = [],
			wear = {face = [["aviators", 100, ["smoke"]]], torso_inner = [["silk_shirt", 100, ["silk_gold", "silk_red", "silk_white"]]], accessory = [["gold_chain", 100]],
				legs = [["dress_pants", 50, ["black"]], ["jeans", 50, ["black", "dark_denim"]]], belt = [["trophy_belt", 100]], feet = [["ostrich_boots", 100]], back = [["money_bag", 100]]},
			chance = {back = 0.35}},
	],
	nazis = [
		{weight = 55, match = [["torso_outer", "legs"]],
			wear = {head = [["stahlhelm", 85, ["feldgrau", "steingrau", "feldgrau"]], ["field_cap", 15, ["feldgrau", "steingrau"]]],
				torso_outer = [["field_tunic", 100, ["feldgrau", "feldgrau", "steingrau"]]], legs = [["field_trousers", 100]], feet = [["jackboots", 100, ["black"]]],
				belt = [["k98_belt", 70], ["mp40_belt", 30]], back = [["tornister", 100]]},
			chance = {back = 0.3}},
		{weight = 30, match = [],
			wear = {head = [["stahlhelm", 90, ["feldgrau", "steingrau"]], ["field_cap", 10, ["feldgrau"]]],
				torso_outer = [["greatcoat", 100, ["feldgrau", "steingrau"]]], legs = [["field_trousers", 100, ["feldgrau", "steingrau"]]], feet = [["jackboots", 100, ["black"]]],
				belt = [["k98_belt", 75], ["mp40_belt", 25]]},
			chance = {belt = 0.9}},
		{weight = 15, match = [["torso_outer", "legs"]],              # a whitewashed helmet
			wear = {head = [["stahlhelm", 100, ["white"]]], torso_outer = [["field_tunic", 100, ["feldgrau", "steingrau"]]], legs = [["field_trousers", 100]],
				feet = [["jackboots", 100]], belt = [["k98_belt", 60], ["mp40_belt", 40]], back = [["tornister", 100]]},
			chance = {back = 0.5}},
		{weight = 100, leader = true, match = [],
			wear = {head = [["officer_cap", 70, ["feldgrau", "steingrau"]], ["stahlhelm", 30, ["feldgrau"]]],
				torso_outer = [["field_tunic", 65, ["feldgrau", "steingrau"]], ["greatcoat", 35, ["feldgrau", "steingrau"]]], legs = [["field_trousers", 100, ["feldgrau", "charcoal"]]],
				feet = [["jackboots", 100, ["black"]]], belt = [["mp40_belt", 100, ["olive", "feldgrau"]]], accessory = [["binoculars", 100]]},
			chance = {accessory = 0.8}},
	],
	us_army = [
		{weight = 60, match = [],
			wear = {head = [["m1_helmet", 90, ["od7", "olive"]], ["garrison_cap", 10, ["od_wool", "khaki"]]], torso_outer = [["m41_jacket", 100]],
				legs = [["field_trousers", 100, ["od_wool"]]], feet = [["leggings", 100, ["brown", "saddle"]]], belt = [["cartridge_belt", 100]], back = [["musette_bag", 100]]},
			chance = {back = 0.4}},
		{weight = 40, match = [],                                    # in shirt sleeves
			wear = {head = [["m1_helmet", 100, ["od7", "olive"]]], torso_inner = [["flannel", 100, ["olive"]]],
				legs = [["field_trousers", 100, ["od_wool"]]], feet = [["leggings", 100, ["brown", "saddle"]]], belt = [["cartridge_belt", 100]], back = [["musette_bag", 100]]},
			chance = {back = 0.5}},
		{weight = 100, leader = true, match = [],
			wear = {head = [["m1_helmet", 80, ["od7"]], ["garrison_cap", 20, ["od_wool"]]], torso_outer = [["m41_jacket", 100, ["od3", "khaki"]]],
				legs = [["field_trousers", 100, ["od_wool"]]], feet = [["leggings", 100, ["brown"]]], belt = [["cartridge_belt", 100]], accessory = [["binoculars", 100, ["black"]]]},
			chance = {accessory = 0.85}},
	],
}

## Test levels: who's in them ("" = as the level says, "random" = roll one each time).
static var test_pick := ""


## What a faction's people throw: "m67" or "dynamite".
static func throwable(id: String) -> String:
	return String(info(id).get("throwable", "m67"))


static func info(id: String) -> Dictionary:
	return FACTIONS.get(id, FACTIONS.mercs)


static func themed(id: String) -> bool:
	return LOOKS.has(id)


static func pick(rng: RandomNumberGenerator) -> String:
	return ALL[rng.randi() % ALL.size()]


## "Goon", "Shinobi"... (the plain rank for the mercenaries).
static func rank_name(id: String, rank: String) -> String:
	return String(info(id).ranks.get(rank, EnemyRank.info(rank).name))


static func title(id: String, rank: String) -> String:
	return "%s - %s" % [info(id).one, rank_name(id, rank)]


static func _weighted(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for k: String in weights:
		total += float(weights[k])
	var roll := rng.randf() * total
	var last := ""
	for k: String in weights:
		last = k
		roll -= float(weights[k])
		if roll <= 0.0:
			break
	return last


## A gun they'd carry. kind "pistol": a sidearm.
static func roll_gun(id: String, rng: RandomNumberGenerator, leader := false, kind := "") -> String:
	if not themed(id):
		return EnemyArms.roll(rng, kind)
	var guns: Dictionary = info(id).leader_guns if leader else info(id).guns
	if kind != "":
		var of_kind := {}
		for g: String in guns:
			if String(WeaponDB.weapon(g).slot) == "sidearm":
				of_kind[g] = guns[g]
		if not of_kind.is_empty():
			guns = of_kind
	return _weighted(guns, rng)


## Screw a suppressor on (with the threaded barrel it needs, for a pistol). True if it took one.
static func suppress(gun: InvItem) -> bool:
	const THREADED := {glock30 = "barrel_g30_threaded", m1911 = "barrel_1911_threaded", m1911_ww1 = "barrel_1911_threaded", m1911_tac = "barrel_1911_threaded"}
	const CANS := ["supp_45", "supp_mp5", "supp_mac10", "supp_ump45", "supp_556", "supp_762"]
	var on := gun
	if THREADED.has(gun.def.weapon_id):
		on = InvItem.create(THREADED[gun.def.weapon_id])
		gun.mods.barrel = on
	for c: String in CANS:
		var can := InvItem.create(c)
		if WeaponDB.accepts(on, "muzzle", can):
			on.mods.muzzle = can
			return true
	return false


# ------------------------------------------------------------------ clothes

## A colour of `item` by name (GearDB.COLOR_NAMES or PATTERNS); -1 if it doesn't come in it.
static func colour_index(item: GearItem, name: String) -> int:
	if GearDB.PATTERNS.has(name):
		return item.patterns.find(name)
	for i in item.colors.size():
		if item.patterns[i] == "" and item.colors[i] == GearDB.COLOR_NAMES.get(name, Color(0, 0, 0, 0)):
			return i
	return -1


## Dress someone in one of the faction's looks. Whatever was in the pockets of what they
## had on goes into the new clothes.
## team: which team's colours, for those who play for one.
static func dress(eq: Equipment, id: String, rng: RandomNumberGenerator, leader := false, team := 0) -> void:
	var looks: Array = (LOOKS[id] as Array).filter(func(l): return bool(l.get("leader", false)) == leader)
	var weights := {}
	for i in looks.size():
		weights[str(i)] = looks[i].weight
	var look: Dictionary = looks[int(_weighted(weights, rng))]
	var had: Array[InvItem] = []
	for slot: String in eq.worn.keys():
		var old := eq.unequip(slot)
		for g: InvGrid in old.grids:
			for e: Dictionary in g.entries:
				had.append(e.item)
	var colour := {}          # slot -> colour index
	var on := {}              # slot -> gear id
	for slot: String in look.wear:
		var roll := rng.randf()
		var options: Dictionary = {}
		for i in (look.wear[slot] as Array).size():
			options[str(i)] = look.wear[slot][i][1]
		var opt: Array = look.wear[slot][int(_weighted(options, rng))]
		var item := GearDB.get_item(opt[0])
		var c := rng.randi() % maxi(1, item.colors.size())
		if opt.size() > 2 and opt[2] is String:
			c = team % item.colors.size()
		elif opt.size() > 2:
			c = maxi(0, colour_index(item, opt[2][c % (opt[2] as Array).size()]))
		if roll >= float(look.chance.get(slot, 1.0)):
			continue
		on[slot] = opt[0]
		colour[slot] = c
	for group: Array in look.match:
		for slot: String in group.slice(1):
			if on.has(slot) and on.has(group[0]):
				colour[slot] = mini(colour[group[0]], GearDB.get_item(on[slot]).colors.size() - 1)
	for slot: String in on:
		var g := GearInstance.create(on[slot], colour[slot])
		if g.item.numbered:
			g.number = 1 + rng.randi() % 99
		eq.equip(g)
	for it in had:
		stow(eq, id, it)
	for slot: String in on:
		for t: Array in TREASURE.get(on[slot], []):
			if rng.randf() < float(t[1]):
				(eq.get_slot(slot).grids[0] as InvGrid).auto_place(InvItem.create(t[0]))


## The team someone's dressed for (-1: none): team clothes have a second colour for each.
static func team_of(eq: Equipment) -> int:
	for g: GearInstance in eq.worn.values():
		if not g.item.accents.is_empty():
			return g.color_index
	return -1


## What they look like under it: some factions don't shave.
static func groom(model: CharacterModel, id: String, rng: RandomNumberGenerator) -> void:
	var beards := float(info(id).get("beards", 0.0))
	if beards <= 0.0:
		return
	var brng := RandomNumberGenerator.new()          # (the level's generator isn't touched)
	brng.seed = hash(str(rng.state) + "beard")
	if brng.randf() < beards:
		model.appearance.beard = brng.randf_range(0.85, 1.0)
		model.apply_appearance()


## Into a pocket; if nothing they have on holds it, the faction's own answer (a gun belt,
## a sash, a shoulder rig) goes on first, if there's room for it.
static func stow(eq: Equipment, id: String, it: InvItem) -> bool:
	if eq.store(it):
		return true
	for extra: String in info(id).pockets:
		var slot := GearDB.get_item(extra).slot
		if eq.get_slot(slot) == null:
			eq.equip(GearInstance.create(extra, maxi(0, team_of(eq))))
			if eq.store(it):
				return true
	return false


## Plates, in the faction's own armour.
static func armour(eq: Equipment, id: String, rng: RandomNumberGenerator, front: String, back := "random", leader := false) -> void:
	var extra := eq.get_slot("accessory")
	if extra and extra.item.id in ["bandolier", "cutlass_baldric"] and themed(id):
		# It doesn't go over a breastplate.
		eq.unequip("accessory")
		for g: InvGrid in extra.grids:
			for e: Dictionary in g.entries:
				eq.store(e.item)
	var carrier := String(info(id).carrier)
	if leader and info(id).has("leader_carrier"):
		carrier = String(info(id).leader_carrier)
	var team := team_of(eq)
	var g := Armor.dress(eq, rng, front, back, carrier)
	if not g.item.accents.is_empty() and team >= 0:          # pads in the team's colours, with his number
		g.color_index = team
		var jersey := eq.get_slot("torso_outer")
		if g.number > 0 and jersey and jersey.number > 0:
			g.number = jersey.number
		eq.changed.emit("vest")
