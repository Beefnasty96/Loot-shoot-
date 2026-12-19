class_name EnemyRank
extends RefCounted
## How good a hostile is. Each rank rolls the same four stats the player has (Skills:
## strength, stamina, agility, marksmanship) somewhere in its level range, and adds what
## only the AI needs: how well they aim beyond their Marksmanship, how fast they react
## when they spot you, how quickly they notice you, and their armour.
##
## A level's enemies come from a mix (MissionLevel.rank_mix, DEFAULT_MIX until factions
## set their own) plus `leaders` promoted after everyone's spawned (one by default).
## Leaders are the hard ones: high stats, quick, sharp-eyed, and in good plates.

const RANKS := {
	thug = {name = "Thug", levels = Vector2(0, 8), aim = 1.45, react = 1.4, notice = 0.8, armor = 0.15, plates = ["plate_iiia", "plate_iii"]},
	regular = {name = "Regular", levels = Vector2(6, 18), aim = 1.0, react = 1.0, notice = 1.0, armor = 0.35, plates = []},
	veteran = {name = "Veteran", levels = Vector2(18, 32), aim = 0.75, react = 0.8, notice = 1.15, armor = 0.65, plates = ["plate_iii", "plate_iiip", "plate_iv"]},
	leader = {name = "Leader", levels = Vector2(32, 48), aim = 0.6, react = 0.65, notice = 1.3, armor = 1.0, plates = ["plate_iiip", "plate_iv"]},
}
## Weights for the ordinary hostiles of a level (leaders are promoted separately).
const DEFAULT_MIX := {thug = 30, regular = 50, veteran = 20}


static func info(rank: String) -> Dictionary:
	return RANKS.get(rank, RANKS.regular)


static func pick(rng: RandomNumberGenerator, mix: Dictionary = DEFAULT_MIX) -> String:
	var total := 0
	for k: String in mix:
		total += int(mix[k])
	var roll := rng.randi() % maxi(1, total)
	for k: String in mix:
		roll -= int(mix[k])
		if roll < 0:
			return k
	return "regular"


## Their stats: each one somewhere in the rank's range, so two regulars aren't twins.
static func roll_skills(rank: String, rng: RandomNumberGenerator) -> Skills:
	var r: Vector2 = info(rank).levels
	var s := Skills.new()
	for st: String in Skills.STATS:
		s.level[st] = rng.randf_range(r.x, r.y)
	return s


## Plates for their carrier ("random" = the usual spread for the rank).
static func plate(rank: String, rng: RandomNumberGenerator) -> String:
	var list: Array = info(rank).plates
	return "random" if list.is_empty() else String(list[rng.randi() % list.size()])
