class_name Perks
extends RefCounted
## A character's XP, level, and the perks they've bought. Each level (up to 50) gives one
## point; a perk costs 1, 2 or 3 by tier and 5 for a tree's capstone, and the higher tiers
## open once you own enough in that tree. Saved with the character (Profile.perks) and kept
## when a standard character dies. The perks themselves are listed in PerkDB.
##
## XP comes from missions (Profiles.mission_xp): kills by rank, half again for a headshot,
## clearing the place, getting out, and a tenth of what the loot's worth.

signal leveled(level: int)

const MAX_LEVEL := 50
## Points by tier, and how many perks you need in the tree before the tier opens.
const COST := {1: 1, 2: 2, 3: 3, 4: 5}
const NEEDS := {1: 0, 2: 3, 3: 6, 4: 10}
const POUND := 0.45359237

var xp := 0
var owned: Array[String] = []


## Total XP to reach a level: 100 for the first, 283, 520, 800 ... 35,355 for level 50.
static func xp_for(level: int) -> int:
	return roundi(100.0 * pow(float(level), 1.5))


func level() -> int:
	var lv := clampi(int(pow(maxf(float(xp), 0.0) / 100.0, 2.0 / 3.0)) + 1, 0, MAX_LEVEL)
	while lv > 0 and xp < xp_for(lv):
		lv -= 1
	return lv


## Progress through the current level, 0..1.
func progress() -> float:
	var lv := level()
	if lv >= MAX_LEVEL:
		return 1.0
	var a := xp_for(lv)
	return clampf(float(xp - a) / float(xp_for(lv + 1) - a), 0.0, 1.0)


## Add XP; returns how many levels that was.
func gain(amount: int) -> int:
	if amount <= 0:
		return 0
	var before := level()
	xp += amount
	var now := level()
	if now > before:
		leveled.emit(now)
	return now - before


func points_spent() -> int:
	var n := 0
	for id in owned:
		n += int(COST.get(int(PerkDB.info(id).get("tier", 0)), 0))
	return n


func points_left() -> int:
	return maxi(0, level() - points_spent())


func has(id: String) -> bool:
	return id in owned


## `with` if they have the perk, otherwise `without`.
func pick(id: String, with: float, without: float) -> float:
	return with if id in owned else without


func count_in(tree: String) -> int:
	var n := 0
	for id in owned:
		if PerkDB.info(id).get("tree", "") == tree:
			n += 1
	return n


## Why a perk can't be bought right now, in words ("" = it can).
func why_not(id: String) -> String:
	var p := PerkDB.info(id)
	if p.is_empty():
		return "No such perk"
	if has(id):
		return "You have this one"
	if not p.ready:
		return "Coming soon"
	var need := int(NEEDS.get(int(p.tier), 0)) - count_in(p.tree)
	if need > 0:
		return "Needs %d more %s perk%s first" % [need, PerkDB.TREE_NAMES[p.tree], "" if need == 1 else "s"]
	var cost := int(COST.get(int(p.tier), 0))
	if points_left() < cost:
		return "Costs %d point%s, you have %d" % [cost, "" if cost == 1 else "s", points_left()]
	return ""


func buy(id: String) -> bool:
	if why_not(id) != "":
		return false
	owned.append(id)
	apply_items()
	return true


## Perks that change an item for whoever's playing. Call before loading what a character
## owns (their grenades may be stacked two to a square).
func apply_items() -> void:
	ItemDB.get_def("m67").max_stack = 2 if has("grenade_pockets") else 1


# ---------------------------------------------------------------- saving

func to_dict() -> Dictionary:
	return {xp = xp, owned = owned.duplicate()}


static func from_dict(d: Dictionary) -> Perks:
	var p := Perks.new()
	p.xp = maxi(0, int(d.get("xp", 0)))
	for id in d.get("owned", []):
		if PerkDB.PERKS.has(String(id)) and not p.has(String(id)):
			p.owned.append(String(id))
	return p
