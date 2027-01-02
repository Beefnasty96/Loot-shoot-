class_name Perks
extends RefCounted
## A character's XP, level, and the perks they've bought. Each level (up to 50) gives one
## point; a perk costs 1, 2 or 3 by tier and 5 for a tree's capstone, and the higher tiers
## open once you own enough in that tree. Saved with the character (Profile.perks) and kept
## when a standard character dies. The perks themselves are listed in PerkDB.
##
## Quirks are free, at most two, and can be dropped again (at the cabin). Ironman perks cost
## two points and are only for Ironman characters.
##
## XP comes from missions (Profiles.mission_xp): kills by rank, half again for a headshot,
## clearing the place, getting out, and a tenth of what the loot's worth.

signal leveled(level: int)

const MAX_LEVEL := 50
## Points by tier, and how many perks you need in the tree before the tier opens.
const COST := {1: 1, 2: 2, 3: 3, 4: 5}
const NEEDS := {1: 0, 2: 3, 3: 6, 4: 10}
const IRON_COST := 2
const MAX_QUIRKS := 2
const AFTER_DEATH := ["rainy_day_kit", "insurance"]        ## No use with one life.
const POUND := 0.45359237

var xp := 0
var owned: Array[String] = []
var ironman := false              ## Whose perks these are (Profile sets it).
var sandbox := false              ## Test levels: Ironman perks for anyone.
var extracts := 0                 ## How many times they've got out (Reputation).
var scars := 0                    ## Scar Tissue: a scar and 1% more stamina each.
var streak := 0                   ## Extractions in a row (War Stories).
var pint := -1                    ## The mission count when the last pint of blood was put by.
var charm_used := false           ## Lucky Charm: it's saved their life once already.
## Made after the Basics perks came in: they have to learn sprinting, the crosshair, the ammo
## counter and the rest. Older characters (and test levels, and tests) know them already.
var fresh := false
const BASICS := ["basic_sprint", "basic_crosshair", "basic_ammo", "basic_stamina", "basic_body", "basic_head_count"]
## Perks that are no use without sprinting.
const NEEDS_SPRINT := ["shoulder_check", "baseball_slide", "linebacker", "run_and_gun"]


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


## What a perk costs in points.
static func cost(id: String) -> int:
	var p := PerkDB.info(id)
	if p.get("tree", "") == "ironman":
		return IRON_COST
	return int(COST.get(int(p.get("tier", 0)), 0))


func points_spent() -> int:
	var n := 0
	for id in owned:
		n += cost(id)
	return n


## What XP is multiplied by for this character.
func xp_mult() -> float:
	return pick("trust_fund", 0.75, 1.0) * pick("old_school", 1.3, 1.0) * pick("mercenary", 0.85, 1.0) * pick("bookworm", 1.2, 1.0) * (1.0 + (0.05 * mini(streak, 10) if has("war_stories") else 0.0))


## What a hit's damage to you is multiplied by (Hard to Kill).
func toughness() -> float:
	return 1.0 - 0.01 * mini(extracts, 20) if has("hard_to_kill") else 1.0


## What a bonus objective's pay is multiplied by: Double or Nothing (duels), Legend.
func bonus_mult(duel: bool) -> float:
	return (2.0 if duel and has("double_or_nothing") else 1.0) * pick("legend", 1.5, 1.0)


## Thugs have heard of you.
func reputation() -> bool:
	return extracts >= 10 and has("reputation")


func points_left() -> int:
	return maxi(0, level() - points_spent())


func has(id: String) -> bool:
	return id in owned or (not fresh and id in BASICS)


## `with` if they have the perk, otherwise `without`.
func pick(id: String, with: float, without: float) -> float:
	return with if has(id) else without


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
	if p.tree == "quirks":
		if id == "trust_fund":
			return "Only when you make a character"
		return "Two quirks at most: drop one first" if count_in("quirks") >= MAX_QUIRKS else ""
	if p.tree == "ironman" and not ironman and not sandbox:
		return "Only for Ironman characters"
	if id in NEEDS_SPRINT and not has("basic_sprint"):
		return "Learn Sprint (Basics) first"
	if ironman and id in AFTER_DEATH:
		return "No use to an Ironman character: there's no coming back"
	var need := int(NEEDS.get(int(p.tier), 0)) - count_in(p.tree)
	if need > 0:
		return "Needs %d more %s perk%s first" % [need, PerkDB.TREE_NAMES[p.tree], "" if need == 1 else "s"]
	var c := cost(id)
	if points_left() < c:
		return "Costs %d point%s, you have %d" % [c, "" if c == 1 else "s", points_left()]
	return ""


func buy(id: String) -> bool:
	if why_not(id) != "":
		return false
	owned.append(id)
	apply_items()
	return true


## Drop a quirk (nothing else can be handed back, and a trust fund's spent).
func drop(id: String) -> bool:
	if not has(id) or PerkDB.info(id).tree != "quirks" or id == "trust_fund":
		return false
	owned.erase(id)
	return true


## Perks that change an item for whoever's playing. Call before loading what a character
## owns (their grenades may be stacked two to a square).
func apply_items() -> void:
	ItemDB.get_def("m67").max_stack = 2 if has("grenade_pockets") else 1


# ---------------------------------------------------------------- saving

func to_dict() -> Dictionary:
	return {xp = xp, owned = owned.duplicate(), scars = scars, streak = streak, pint = pint, fresh = fresh, charm_used = charm_used}


static func from_dict(d: Dictionary) -> Perks:
	var p := Perks.new()
	p.xp = maxi(0, int(d.get("xp", 0)))
	p.scars = maxi(0, int(d.get("scars", 0)))
	p.streak = maxi(0, int(d.get("streak", 0)))
	p.pint = int(d.get("pint", -1))
	p.fresh = bool(d.get("fresh", false))        # older saves: they know the basics
	p.charm_used = bool(d.get("charm_used", false))
	for id in d.get("owned", []):
		if PerkDB.PERKS.has(String(id)) and not p.has(String(id)):
			p.owned.append(String(id))
	return p
