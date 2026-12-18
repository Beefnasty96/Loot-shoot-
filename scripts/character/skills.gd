class_name Skills
extends RefCounted
## A character's four stats. Each runs from level 0 to MAX_LEVEL and gets better with
## use; at MAX_LEVEL it's EFFECT_AT_MAX (30%) better than a fresh character.
##
##   strength      carry more before a load slows you down; knife hits land harder
##                 (trained by moving under a load, and by knife hits)
##   stamina       a bigger stamina meter that refills faster
##                 (trained by sprinting, jumping and vaulting)
##   agility       faster on your feet: walking, sprinting, crouching, vaulting
##                 (trained by moving, more for sprinting and vaulting)
##   marksmanship  less recoil, a steadier aim, faster reloads
##                 (trained by hitting people and targets, a little by every shot and reload)
##
## Training is in "practice" units; a level takes BASE[stat] x (1 + 10% per level) of
## them, so the first levels come in a few missions and the last take many hours.
## Saved with the character (Profile.skills) and kept when a standard character dies.

signal leveled(stat: String, level: int)

const STATS := ["strength", "stamina", "agility", "marksmanship"]
const NAMES := {strength = "Strength", stamina = "Stamina", agility = "Agility", marksmanship = "Marksmanship"}
const MAX_LEVEL := 50
const EFFECT_AT_MAX := 0.30
## Practice for the first level (each next one needs 10% more of the first's).
const BASE := {strength = 120.0, stamina = 60.0, agility = 120.0, marksmanship = 40.0}

var level := {strength = 0.0, stamina = 0.0, agility = 0.0, marksmanship = 0.0}   ## Whole level + progress.


func lvl(stat: String) -> int:
	return int(floorf(float(level[stat])))


## Progress through the current level, 0..1.
func progress(stat: String) -> float:
	return float(level[stat]) - float(lvl(stat)) if lvl(stat) < MAX_LEVEL else 1.0


## 0 for a fresh character, 1 at the top.
func k(stat: String) -> float:
	return clampf(float(level[stat]) / float(MAX_LEVEL), 0.0, 1.0)


## How much better than a fresh character: 1.0 .. 1.3.
func bonus(stat: String) -> float:
	return 1.0 + EFFECT_AT_MAX * k(stat)


## Practice towards the next level (across levels if it's a lot).
func train(stat: String, practice: float) -> void:
	if practice <= 0.0 or not level.has(stat):
		return
	var before := lvl(stat)
	var lv := float(level[stat])
	while practice > 0.0 and lv < MAX_LEVEL:
		var need: float = float(BASE[stat]) * (1.0 + 0.1 * floorf(lv))
		var room := (floorf(lv) + 1.0 - lv) * need     # practice left in this level
		if practice < room:
			lv += practice / need
			practice = 0.0
		else:
			lv = floorf(lv) + 1.0
			practice -= room
	level[stat] = minf(lv, float(MAX_LEVEL))
	if lvl(stat) > before:
		leveled.emit(stat, lvl(stat))


# ---------------------------------------------------------------- effects

## Carried weight as it feels: what slows you down at 25 kg slows a strong character at 32.5.
func felt_kg(kg: float) -> float:
	return kg / bonus("strength")


func melee_mult() -> float:
	return bonus("strength")


func stamina_max() -> float:
	return Stamina.BASE_MAX * bonus("stamina")


func stamina_regen_mult() -> float:
	return bonus("stamina")


func speed_mult() -> float:
	return bonus("agility")


## Recoil, aim spread and reload time are divided by this.
func handling_mult() -> float:
	return bonus("marksmanship")


# ---------------------------------------------------------------- saving

func to_dict() -> Dictionary:
	return level.duplicate()


static func from_dict(d: Dictionary) -> Skills:
	var s := Skills.new()
	for st: String in STATS:
		s.level[st] = clampf(float(d.get(st, 0.0)), 0.0, float(MAX_LEVEL))
	return s
