class_name MissionBonus
extends Node
## Each job on the laptop comes with a bonus objective, shown there so you can kit up
## for it: only one kind of gun, no armour, iron sights only, never be seen... Do it and
## extract for extra cash and XP; miss it and nothing happens, you just don't get paid
## the bonus. Some are harder than others (and pay more).
##
## On a mission the level adds one of these as a node: it watches your shots, what your
## hits and blasts were made with, your wounds, your kit and the clock. The HUD shows the
## bonus under the objective, and a note pops up the moment it's lost.

## id -> {name, tier (1 easy, 2 hard, 3 brutal), text (on the laptop), kinds (kill-kind
## challenges: what every kill must be made with)}.
const ALL := {
	marksman = {name = "Marksman", tier = 1, text = "Make at least 3 of your kills headshots."},
	rifleman = {name = "Rifleman", tier = 1, text = "Every kill with a rifle.", kinds = ["rifle"]},
	travel_light = {name = "Travel light", tier = 1, text = "No armour: no plates and nothing armoured on you, the whole way."},
	sidearm = {name = "Sidearm only", tier = 2, text = "Every kill with a pistol.", kinds = ["pistol"]},
	smg = {name = "Bullet hose", tier = 2, text = "Every kill with a submachine gun.", kinds = ["smg"]},
	scattergun = {name = "Scattergun", tier = 2, text = "Every kill with a shotgun.", kinds = ["shotgun"]},
	irons = {name = "Old school", tier = 2, text = "Iron sights: never fire a gun with an optic on it."},
	quiet = {name = "Quiet professional", tier = 2, text = "Every shot through a suppressor."},
	thrifty = {name = "Make them count", tier = 2, text = "Fire no more than 3 rounds per hostile."},
	no_meds = {name = "Walk it off", tier = 2, text = "Use no medical supplies."},
	quick = {name = "In and out", tier = 2, text = "Clear it and extract within %s."},
	untouched = {name = "Untouchable", tier = 3, text = "Don't get hit. Not once."},
	blade = {name = "Blade work", tier = 3, text = "Every kill with a knife (thrown counts).", kinds = ["knife"]},
	ghost = {name = "Ghost", tier = 3, text = "Never be spotted: kill them all before anyone sees you."},
	bare = {name = "Bare minimum", tier = 3, text = "Every kill with a pistol, and no armour.", kinds = ["pistol"]},
}
const TIER_NAMES := {1: "EASY", 2: "HARD", 3: "BRUTAL"}
const TIER_CASH := {1: 300, 2: 600, 3: 1200}
const TIER_XP := {1: 150, 2: 300, 3: 600}
const TIER_ODDS := [0.45, 0.8]      ## the roll: under 0.45 easy, under 0.8 hard, else brutal
const SHOTS_PER := 3                ## Make them count: rounds per hostile (reinforcements too)
const HEADSHOTS := 3

var id := ""
var type := ""                      ## the map type (for the time limit and the pay)
var failed := false
var why := ""                       ## why it was lost
var shots := 0
var clock := 0.0
var player: Node
var level: Node
var _armour_t := 0.0


## The bonus for a job (rolled with the job; the same for a layout every time).
static func roll(rng: RandomNumberGenerator) -> String:
	var r := rng.randf()
	var tier := 1 if r < TIER_ODDS[0] else (2 if r < TIER_ODDS[1] else 3)
	var ids: Array = ALL.keys().filter(func(k): return int(ALL[k].tier) == tier)
	return ids[rng.randi() % ids.size()]


## A job saved before bonuses existed gets one now, from its layout seed ("bonus" set to
## "" means a job with none).
static func ensure(offer: Dictionary) -> void:
	if not offer.has("bonus"):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("bonus%d" % int(offer.get("seed", 0)))
		offer.bonus = roll(rng)


static func info(bonus_id: String) -> Dictionary:
	return ALL.get(bonus_id, {})


## In and out: how long you get (a bit over a minute a hostile, rounded to 30 s).
static func time_limit(map_type: String) -> float:
	var h: Array = load("res://scripts/save/profiles.gd").HOSTILES.get(map_type, [6, 14])
	var avg := (float(h[0]) + float(h[1])) / 2.0
	return snappedf(150.0 + 50.0 * avg, 30.0)


static func clock_text(s: float) -> String:
	return "%d:%02d" % [int(s) / 60, int(s) % 60]


static func text_for(bonus_id: String, map_type: String) -> String:
	var t := String(info(bonus_id).get("text", ""))
	return t % clock_text(time_limit(map_type)) if bonus_id == "quick" else t


## The bonus pay on a map: {cash, xp}. Bigger places pay a quarter more a tier.
static func pay(bonus_id: String, map_type: String) -> Dictionary:
	var tier := int(info(bonus_id).get("tier", 1))
	var t := float(load("res://scripts/save/profiles.gd").TIER.get(map_type, 1))
	var k := 1.0 + 0.25 * (t - 1.0)
	return {cash = roundi(TIER_CASH[tier] * k / 10.0) * 10, xp = roundi(TIER_XP[tier] * k)}


## The laptop's line: "BONUS (HARD)  Sidearm only: every kill with a pistol.  +$600, +300 XP"
static func board_line(offer: Dictionary) -> String:
	var b := String(offer.get("bonus", ""))
	if not ALL.has(b):
		return ""
	var p := pay(b, String(offer.type))
	return "BONUS (%s)   %s: %s   +$%d, +%d XP" % [TIER_NAMES[int(ALL[b].tier)], ALL[b].name, text_for(b, String(offer.type)), p.cash, p.xp]


# ------------------------------------------------------------------ on the mission

func _init(bonus_id := "", map_type := "") -> void:
	id = bonus_id
	type = map_type
	name = "MissionBonus"


func _ready() -> void:
	level = get_parent()
	player = level.get("player")
	var bal := get_node_or_null("/root/Ballistics")
	if bal:
		bal.gunshot.connect(_on_gunshot)
		bal.impact.connect(_on_impact)
		bal.melee_impact.connect(_on_melee)
	if is_instance_valid(player):
		player.vitals.hurt.connect(func(_i):
			if id == "untouched":
				lose("you got hit"))
		player.vitals.treated.connect(func(t: String):
			if id == "no_meds" and t != "NOT TODAY.":
				lose("you patched yourself up"))
	_check_armour()


func lose(reason: String) -> void:
	if failed:
		return
	failed = true
	why = reason
	if is_instance_valid(player) and player.has_method("_med_note"):
		player._med_note("Bonus lost: %s (%s)" % [String(info(id).name), reason])


func _process(delta: float) -> void:
	if not is_instance_valid(player) or player.vitals.dead:
		return
	clock += delta
	if id == "quick" and clock > time_limit(type):
		lose("out of time")
	if id == "ghost" and player.spotted:
		lose("you were seen")
	_armour_t -= delta
	if _armour_t <= 0.0:
		_armour_t = 0.5
		_check_armour()


func _check_armour() -> void:
	if (id == "travel_light" or id == "bare") and is_instance_valid(player) and armoured(player.character.equipment):
		lose("you've got armour on")


## Plates in the carrier, or anything worn that's armoured.
static func armoured(eq: Equipment) -> bool:
	var pl := Armor.plates_of(eq)
	if pl.front != null or pl.back != null:
		return true
	for g: GearInstance in eq.worn.values():
		if g.item.armor_class > 0:
			return true
	return false


## What your gun is right now: {kind, optic, quiet}.
func _gun_tag() -> Dictionary:
	var fa = player.firearm if is_instance_valid(player) else null
	if fa == null or fa.gun == null:
		return {kind = "other", optic = false, quiet = false}
	var gun: InvItem = fa.gun
	return {kind = String(WeaponDB.weapon(gun.def.weapon_id).get("kind", "other")), id = gun.def.weapon_id,
		optic = String(WeaponDB.sight(gun).kind) == "optic", quiet = float(WeaponDB.stats(gun).loudness) < 1.0}


func _is_mine(shooter) -> bool:
	return is_instance_valid(player) and shooter is RID and shooter == player.get_rid()


func _on_gunshot(_origin: Vector3, shooter: RID, loudness: float) -> void:
	if not _is_mine(shooter):
		return
	shots += 1
	var tag := _gun_tag()
	if id == "quiet" and loudness >= 1.0:
		lose("an unsuppressed shot")
	if id == "irons" and tag.optic:
		lose("you fired with an optic")


## Whoever you hit remembers what with: the last thing to hit them is what killed them
## (bleeding out included).
func _tag(collider: Object, tag: Dictionary) -> void:
	var hb := collider as Hitbox
	if hb == null or hb.receiver == null or not (hb.receiver as Node).is_in_group("enemy"):
		return
	hb.receiver.set_meta("bonus_by", tag)


func _on_impact(i: Dictionary) -> void:
	if _is_mine(i.get("shooter")):
		_tag(i.get("collider"), _gun_tag())


func _on_melee(i: Dictionary) -> void:
	# Only you knife hostiles (they knife you).
	_tag(i.get("collider"), {kind = "knife", optic = false, quiet = true})


## Your kills: dead hostiles that something of yours hit last.
func kills() -> Array:
	var out := []
	for e in level.get("enemies"):
		if is_instance_valid(e) and e.dead and e.has_meta("bonus_by"):
			out.append(e)
	return out


## At extraction: {done: bool, why: String}.
func result() -> Dictionary:
	if failed:
		return {done = false, why = why}
	var mine := kills()
	var b := info(id)
	if b.has("kinds"):
		if mine.is_empty():
			return {done = false, why = "no kills of yours"}
		for e in mine:
			var k := String((e.get_meta("bonus_by") as Dictionary).get("kind", ""))
			if not (k in b.kinds):
				return {done = false, why = "a kill with a %s" % ("blast" if k == "explosive" else k)}
	match id:
		"marksman":
			var heads := mine.filter(func(e): return e.killed_zone == "head").size()
			if heads < HEADSHOTS:
				return {done = false, why = "%d headshot kill%s of %d" % [heads, "" if heads == 1 else "s", HEADSHOTS]}
		"thrifty":
			var allowed: int = SHOTS_PER * (level.get("enemies") as Array).size()
			if shots > allowed:
				return {done = false, why = "%d rounds for %d allowed" % [shots, allowed]}
		"quick":
			if clock > time_limit(type):
				return {done = false, why = "out of time"}
		"ghost":
			if is_instance_valid(player) and player.spotted:
				return {done = false, why = "you were seen"}
	return {done = true, why = ""}


## The HUD line under the objective.
func hud_text() -> String:
	var t := "Bonus: %s" % String(info(id).name)
	if failed:
		return t + " - lost"
	match id:
		"quick":
			t += "  (%s left)" % clock_text(maxf(0.0, time_limit(type) - clock))
		"thrifty":
			t += "  (%d / %d rounds)" % [shots, SHOTS_PER * (level.get("enemies") as Array).size()]
		"marksman":
			t += "  (%d / %d)" % [mini(kills().filter(func(e): return e.killed_zone == "head").size(), HEADSHOTS), HEADSHOTS]
	return t
