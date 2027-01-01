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

## id -> {name, tier (1 easy, 2 hard, 3 brutal), text (on the laptop), kinds (what kind
## of weapon every kill must be made with), guns (or which guns: WeaponDB ids)}.
const ALL := {
	marksman = {name = "Marksman", tier = 1, text = "Make at least 3 of your kills headshots."},
	rifleman = {name = "Rifleman", tier = 1, text = "Every kill with a rifle.", kinds = ["rifle"]},
	travel_light = {name = "Travel light", tier = 1, text = "No armour: no plates and nothing armoured on you, the whole way."},
	sharp = {name = "Sharpshooter", tier = 1, text = "Put at least half of your shots into a hostile."},
	no_sprint = {name = "Steady pace", tier = 1, text = "Never sprint."},
	double = {name = "One-two", tier = 1, text = "Kill two hostiles within 3 seconds of each other."},
	first_blade = {name = "Icebreaker", tier = 1, text = "Make your first kill with the knife."},
	loot_all = {name = "Finders keepers", tier = 1, text = "Open every supply cache in the place."},
	semi_only = {name = "Trigger discipline", tier = 1, text = "Never fire on full auto or burst."},
	one_gun = {name = "Old faithful", tier = 1, text = "Every kill with the same weapon."},
	sidearm = {name = "Sidearm only", tier = 2, text = "Every kill with a pistol.", kinds = ["pistol"]},
	smg = {name = "Bullet hose", tier = 2, text = "Every kill with a submachine gun.", kinds = ["smg"]},
	scattergun = {name = "Scattergun", tier = 2, text = "Every kill with a shotgun.", kinds = ["shotgun"]},
	irons = {name = "Old school", tier = 2, text = "Iron sights: never fire a gun with an optic on it."},
	quiet = {name = "Quiet professional", tier = 2, text = "Every shot through a suppressor."},
	thrifty = {name = "Make them count", tier = 2, text = "Fire no more than 3 rounds per hostile."},
	no_meds = {name = "Walk it off", tier = 2, text = "Use no medical supplies."},
	quick = {name = "In and out", tier = 2, text = "Clear it and extract within %s."},
	deadeye = {name = "Deadeye", tier = 2, text = "Put at least three quarters of your shots into a hostile."},
	close = {name = "Up close", tier = 2, text = "Every kill from within 25 feet. Blasts don't count."},
	period = {name = "Period piece", tier = 2, text = "Every kill with a gun from WWII or before: 1911, Garand, Thompson, 1897...", guns = PERIOD_GUNS},
	wheelgun = {name = "Cowboy up", tier = 2, text = "Every kill with the Python or the Marlin.", guns = ["python", "marlin1894"]},
	bolt = {name = "One at a time", tier = 2, text = "Every kill with a bolt or lever action: Remington, Kar98k or Marlin.", guns = ["r700", "k98k", "marlin1894"]},
	hipfire = {name = "From the hip", tier = 2, text = "Never fire while aiming down your sights."},
	leader_first = {name = "Decapitation", tier = 2, text = "Kill their leader before anyone else."},
	leader_last = {name = "Best for last", tier = 2, text = "Kill their leader last."},
	leader_head = {name = "Message sent", tier = 2, text = "Kill their leader with a headshot."},
	triple = {name = "Hat trick", tier = 2, text = "Kill three hostiles within 5 seconds."},
	boom = {name = "Fire in the hole", tier = 2, text = "Make at least 3 kills with explosives."},
	mixed = {name = "Variety pack", tier = 2, text = "Kills with three different kinds of weapon (the knife and explosives count)."},
	light = {name = "Featherweight", tier = 2, text = "Carry no more than 30 lb, the whole way."},
	clean = {name = "Clean work", tier = 2, text = "Make at least half of your kills headshots."},
	untouched = {name = "Untouchable", tier = 3, text = "Don't get hit. Not once."},
	blade = {name = "Blade work", tier = 3, text = "Every kill with a knife (thrown counts).", kinds = ["knife"]},
	ghost = {name = "Ghost", tier = 3, text = "Never be spotted: kill them all before anyone sees you."},
	bare = {name = "Bare minimum", tier = 3, text = "Every kill with a pistol, and no armour.", kinds = ["pistol"]},
	headhunter = {name = "Headhunter", tier = 3, text = "Every kill a headshot."},
	blitz = {name = "Blitz", tier = 3, text = "Clear it and extract within %s."},
	demolition = {name = "Demolition", tier = 3, text = "Every kill with explosives.", kinds = ["explosive"]},
	surgeon = {name = "Surgeon", tier = 3, text = "Every kill a headshot with a pistol.", kinds = ["pistol"]},
	one_shot = {name = "One shot, one kill", tier = 3, text = "Fire no more rounds than there are hostiles."},
	iron_will = {name = "Iron will", tier = 3, text = "No armour, and no medical supplies."},
}
## Guns from 1945 or before (Period piece, and the Old Iron perk).
const PERIOD_GUNS := ["m1911", "m1911_ww1", "garand", "k98k", "thompson", "mp40", "ppsh41", "stg44", "m1897", "m1897_riot", "marlin1894"]
const NO_ARMOUR := ["travel_light", "bare", "iron_will"]
const NO_MEDS := ["no_meds", "iron_will"]
const TIMED := {quick = 1.0, blitz = 0.6}            ## the share of In and out's time you get
const ON_TARGET := {sharp = 0.5, deadeye = 0.75}
const CLOSE := 25.0 * 0.3048        ## Up close: this far, m
const LIGHT := 30.0 * 0.45359237    ## Featherweight: this much, kg
const BOOMS := 3
const STREAK := {double = [2, 3.0], triple = [3, 5.0]}      ## how many kills within how many seconds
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
var on_target := 0.0                ## of them, how many hit a hostile (a pellet counts for its share of the shell)
var deaths := 0                     ## hostiles down so far, yours or not (the order they died in)
var clock := 0.0
var _hit_bullets := {}
var _died := {}                     ## hostile -> [which death it was (0 = the first), when (the clock)]
var player: Node
var level: Node
var _armour_t := 0.0


## The bonus for a job (rolled with the job; the same for a layout every time).
## The bonuses that make sense against one man: nothing that needs several kills, a
## leader, or the place's size for a clock.
const DUEL := ["rifleman", "travel_light", "sharp", "no_sprint", "semi_only",
	"sidearm", "smg", "scattergun", "irons", "quiet", "thrifty", "no_meds", "deadeye", "close", "period", "wheelgun", "bolt", "hipfire", "light",
	"untouched", "blade", "ghost", "bare", "headhunter", "surgeon", "one_shot", "iron_will", "demolition"]


## A duel's bonus: the same odds of easy, hard and brutal, from the list above.
static func roll_duel(rng: RandomNumberGenerator) -> String:
	var r := rng.randf()
	var tier := 1 if r < TIER_ODDS[0] else (2 if r < TIER_ODDS[1] else 3)
	var ids: Array = DUEL.filter(func(k): return int(ALL[k].tier) == tier)
	return ids[rng.randi() % ids.size()]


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
static func time_limit(map_type: String, bonus_id := "quick") -> float:
	var h: Array = load("res://scripts/save/profiles.gd").HOSTILES.get(map_type, [6, 14])
	var avg := (float(h[0]) + float(h[1])) / 2.0
	return snappedf((150.0 + 50.0 * avg) * float(TIMED.get(bonus_id, 1.0)), 30.0)


static func clock_text(s: float) -> String:
	return "%d:%02d" % [int(s) / 60, int(s) % 60]


static func text_for(bonus_id: String, map_type: String) -> String:
	var t := String(info(bonus_id).get("text", ""))
	return t % clock_text(time_limit(map_type, bonus_id)) if TIMED.has(bonus_id) else t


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
			if id in NO_MEDS and t != "NOT TODAY.":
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
	if TIMED.has(id) and clock > time_limit(type, id):
		lose("out of time")
	if id == "ghost" and player.spotted:
		lose("you were seen")
	if id == "no_sprint" and player.sprinting:
		lose("you sprinted")
	_note_deaths()
	_armour_t -= delta
	if _armour_t <= 0.0:
		_armour_t = 0.5
		_check_armour()


func _check_armour() -> void:
	if not is_instance_valid(player):
		return
	if id in NO_ARMOUR and armoured(player.character.equipment):
		lose("you've got armour on")
	if id == "light" and player.carried_weight() > LIGHT + 0.005:
		lose("you're carrying %d lb" % roundi(player.carried_weight() / 0.45359237))


## Who's died since the last look: when, and in what order (the leader bonuses, the quick
## kills, Icebreaker).
func _note_deaths() -> void:
	for e in level.get("enemies"):
		if not is_instance_valid(e) or not e.dead or _died.has(e):
			continue
		_died[e] = [deaths, clock]
		deaths += 1
		var lead: bool = e.rank == "leader"
		match id:
			"leader_first":
				if not lead and not _leader_down(e):
					lose("someone else went down first")
			"leader_last":
				if lead and _anyone_left():
					lose("there were others still standing")
			"first_blade":
				if _mine().size() == 1 and e.has_meta("bonus_by") and String((e.get_meta("bonus_by") as Dictionary).get("kind", "")) != "knife":
					lose("your first kill wasn't with the knife")


## Their leader's already down (before `e`, who just died)?
func _leader_down(e: Node) -> bool:
	for o in level.get("enemies"):
		if is_instance_valid(o) and o != e and o.rank == "leader" and _died.has(o):
			return true
	return false


func _anyone_left() -> bool:
	for o in level.get("enemies"):
		if is_instance_valid(o) and not o.dead:
			return true
	return false


func _leader() -> Node:
	for o in level.get("enemies"):
		if is_instance_valid(o) and o.rank == "leader":
			return o
	return null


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
		return {kind = "other", id = "", optic = false, quiet = false}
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
	if id == "semi_only" and player.firearm and String(player.firearm.mode) in ["auto", "burst"]:
		lose("you fired on %s" % ("full auto" if player.firearm.mode == "auto" else "burst"))
	if id == "hipfire" and player.aiming:
		lose("you fired down the sights")


## Whoever you hit remembers what with: the last thing to hit them is what killed them
## (bleeding out included).
func _tag(collider: Object, tag: Dictionary) -> void:
	var hb := collider as Hitbox
	if hb == null or hb.receiver == null or not (hb.receiver as Node).is_in_group("enemy"):
		return
	if is_instance_valid(player) and hb.receiver is Node3D:
		tag.dist = player.global_position.distance_to((hb.receiver as Node3D).global_position)
	hb.receiver.set_meta("bonus_by", tag)


func _on_impact(i: Dictionary) -> void:
	if not _is_mine(i.get("shooter")):
		return
	_tag(i.get("collider"), _gun_tag())
	# On target: each bullet once (it can go through an arm and into the chest), a pellet
	# for its share of the shell.
	var hb := i.get("collider") as Hitbox
	var b = i.get("bullet", 0)
	if hb and hb.receiver and (hb.receiver as Node).is_in_group("enemy") and not _hit_bullets.has(b):
		_hit_bullets[b] = true
		var ammo := i.get("ammo") as AmmoType
		on_target += 1.0 / float(maxi(1, ammo.pellets if ammo else 1))


func _on_melee(i: Dictionary) -> void:
	# Only you knife hostiles (they knife you).
	_tag(i.get("collider"), {kind = "knife", id = "knife", optic = false, quiet = true})


## Your kills: dead hostiles that something of yours hit last.
func kills() -> Array:
	var out := []
	for e in level.get("enemies"):
		if is_instance_valid(e) and e.dead and e.has_meta("bonus_by"):
			out.append(e)
	return out


## Your kills that this frame's look has timed, in the order they died.
func _mine() -> Array:
	var out := kills().filter(func(e): return _died.has(e))
	out.sort_custom(func(a, b): return int(_died[a][0]) < int(_died[b][0]))
	return out


static func _by(e: Node) -> Dictionary:
	return e.get_meta("bonus_by") as Dictionary


func _heads(list: Array) -> int:
	return list.filter(func(e): return e.killed_zone == "head").size()


## The most of your kills that fell within `window` seconds of each other.
func best_streak(window: float) -> int:
	var times: Array = _mine().map(func(e): return float(_died[e][1]))
	var best := 0
	for i in times.size():
		var n := 0
		for j in range(i, times.size()):
			if times[j] - times[i] <= window:
				n += 1
		best = maxi(best, n)
	return best


## How much of what you fired hit someone, 0..1.
func accuracy() -> float:
	return clampf(on_target / float(shots), 0.0, 1.0) if shots > 0 else 0.0


func caches_open() -> Array:
	var all: Array = level.get("caches") if "caches" in level else []
	return [all.filter(func(c): return is_instance_valid(c) and c.searched).size(), all.size()]


static func _plural(n: int, word: String) -> String:
	return "%d %s%s" % [n, word, "" if n == 1 else "s"]


## At extraction: {done: bool, why: String}.
func result() -> Dictionary:
	if failed:
		return {done = false, why = why}
	var mine := kills()
	var b := info(id)
	_note_deaths()
	if b.has("kinds") or b.has("guns") or id in ["one_gun", "close", "headhunter", "surgeon"]:
		if mine.is_empty():
			return {done = false, why = "no kills of yours"}
	if b.has("kinds"):
		for e in mine:
			var k := String(_by(e).get("kind", ""))
			if not (k in b.kinds):
				return {done = false, why = "a kill with a %s" % ("blast" if k == "explosive" else k)}
	if b.has("guns"):
		for e in mine:
			var g := String(_by(e).get("id", ""))
			if not (g in b.guns):
				return {done = false, why = "a kill with %s" % _weapon_words(_by(e))}
	var hostiles: int = (level.get("enemies") as Array).size()
	match id:
		"marksman":
			var heads := _heads(mine)
			if heads < HEADSHOTS:
				return {done = false, why = "%d headshot kill%s of %d" % [heads, "" if heads == 1 else "s", HEADSHOTS]}
		"clean":
			if _heads(mine) * 2 < mine.size() or mine.is_empty():
				return {done = false, why = "%s of %s" % [_plural(_heads(mine), "headshot"), _plural(mine.size(), "kill")]}
		"headhunter", "surgeon":
			if _heads(mine) < mine.size():
				return {done = false, why = "%s of %s" % [_plural(_heads(mine), "headshot"), _plural(mine.size(), "kill")]}
		"thrifty":
			var allowed: int = SHOTS_PER * hostiles
			if shots > allowed:
				return {done = false, why = "%d rounds for %d allowed" % [shots, allowed]}
		"one_shot":
			if shots > hostiles:
				return {done = false, why = "%d rounds for %d hostiles" % [shots, hostiles]}
		"sharp", "deadeye":
			if shots == 0:
				return {done = false, why = "you never fired"}
			if accuracy() + 0.0001 < float(ON_TARGET[id]):
				return {done = false, why = "%d%% on target, it wanted %d%%" % [roundi(accuracy() * 100.0), roundi(float(ON_TARGET[id]) * 100.0)]}
		"quick", "blitz":
			if clock > time_limit(type, id):
				return {done = false, why = "out of time"}
		"ghost":
			if is_instance_valid(player) and player.spotted:
				return {done = false, why = "you were seen"}
		"double", "triple":
			var want: Array = STREAK[id]
			if best_streak(float(want[1])) < int(want[0]):
				return {done = false, why = "never %d within %d seconds" % [want[0], want[1]]}
		"first_blade":
			var ordered := _mine()
			if ordered.is_empty() or String(_by(ordered[0]).get("kind", "")) != "knife":
				return {done = false, why = "your first kill wasn't with the knife"}
		"loot_all":
			var c := caches_open()
			if c[0] < c[1]:
				return {done = false, why = "%d of %s opened" % [c[0], _plural(c[1], "cache")]}
		"one_gun":
			var first := String(_by(mine[0]).get("id", ""))
			for e in mine:
				if String(_by(e).get("id", "")) != first:
					return {done = false, why = "kills with more than one weapon"}
		"close":
			for e in mine:
				if float(_by(e).get("dist", INF)) > CLOSE:
					return {done = false, why = "a kill from too far off"}
		"leader_first", "leader_last", "leader_head":
			var lead := _leader()
			if lead == null or not lead.dead:
				return {done = false, why = "their leader's still alive"}
			if id == "leader_head" and (lead.killed_zone != "head" or not lead.has_meta("bonus_by")):
				return {done = false, why = "it wasn't a headshot"}
		"boom":
			var booms := mine.filter(func(e): return String(_by(e).get("kind", "")) == "explosive").size()
			if booms < BOOMS:
				return {done = false, why = "%s of %d" % [_plural(booms, "kill"), BOOMS]}
		"mixed":
			var kinds := _kinds(mine)
			if kinds.size() < 3:
				return {done = false, why = "only %s" % _plural(kinds.size(), "kind")}
	return {done = true, why = ""}


func _kinds(list: Array) -> Array:
	var kinds := []
	for e in list:
		var k := String(_by(e).get("kind", ""))
		if k != "" and k != "other" and not kinds.has(k):
			kinds.append(k)
	return kinds


static func _weapon_words(tag: Dictionary) -> String:
	var k := String(tag.get("kind", ""))
	if k == "explosive":
		return "a blast"
	if k == "knife":
		return "the knife"
	var w := WeaponDB.weapon(String(tag.get("id", "")))
	return "the %s" % String(w.get("short", w.get("name", "wrong gun"))) if not w.is_empty() else "the wrong gun"


## The HUD line under the objective.
func hud_text() -> String:
	var t := "Bonus: %s" % String(info(id).name)
	if failed:
		return t + " - lost"
	var hostiles: int = (level.get("enemies") as Array).size()
	match id:
		"quick", "blitz":
			t += "  (%s left)" % clock_text(maxf(0.0, time_limit(type, id) - clock))
		"thrifty":
			t += "  (%d / %d rounds)" % [shots, SHOTS_PER * hostiles]
		"one_shot":
			t += "  (%d / %d rounds)" % [shots, hostiles]
		"marksman":
			t += "  (%d / %d)" % [mini(_heads(kills()), HEADSHOTS), HEADSHOTS]
		"clean", "headhunter", "surgeon":
			t += "  (%d of %s)" % [_heads(kills()), _plural(kills().size(), "kill")]
		"sharp", "deadeye":
			t += "  (%d%% on target, needs %d%%)" % [roundi(accuracy() * 100.0), roundi(float(ON_TARGET[id]) * 100.0)] if shots > 0 else ""
		"loot_all":
			var c := caches_open()
			t += "  (%d / %d)" % [c[0], c[1]]
		"boom":
			t += "  (%d / %d)" % [mini(kills().filter(func(e): return String(_by(e).get("kind", "")) == "explosive").size(), BOOMS), BOOMS]
		"mixed":
			t += "  (%d / 3)" % mini(_kinds(kills()).size(), 3)
		"double", "triple":
			var want: Array = STREAK[id]
			if best_streak(float(want[1])) >= int(want[0]):
				t += "  - done"
	return t
