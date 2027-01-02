class_name Crew
extends RefCounted
## The people you hire for 2v2 and 3v3 duels. One of them is a plain dictionary in the
## save (Profile.crew; Profile.hires are the ones for hire this time):
##   {id, seed (his looks), name, shoot, fit, tactics, gun, armour (upgrade levels),
##    points (to spend), wins, kills, going (picked for the next one)}
## They have one life, like you. The ones who walk out of a duel you won get upgrade
## points; each upgrade takes one and some cash. The ones who don't are gone.

const MAX := 4                     ## How many you can keep.
const FOR_HIRE := 3                ## How many are looking for work at a time.
const UPGRADES := ["shoot", "fit", "tactics", "gun", "armour"]
const INFO := {
	shoot = {name = "Shooting", max = 5, cash = 200, text = "aims better, reacts faster"},
	fit = {name = "Fitness", max = 5, cash = 150, text = "quicker on his feet, runs longer"},
	tactics = {name = "Tactics", max = 2, cash = 400, text = "more patient, and dresses his own wounds more often"},
	gun = {name = "Gun", max = 5, cash = 500, text = ""},
	armour = {name = "Armor", max = 4, cash = 400, text = ""},
}
const GUNS := ["m9", "uzi", "mp5a4", "akm", "m4a1", "scar_l"]
const PLATES := ["", "plate_iiia", "plate_iii", "plate_iiip", "plate_iv"]
const PLATE_NAMES := ["none", "Level IIIA", "Level III", "Level III+", "Level IV"]
const RANK := ["thug", "regular", "regular", "veteran", "veteran", "leader"]     ## Shooting level -> how he aims and reacts (EnemyRank).
const NAMES := ["Mike", "Dana", "Ray", "Tito", "Walt", "Cole", "Nate", "Boone", "Rico", "Hank", "Dez", "Otis", "Vince", "Clay", "Jonah", "Marcus",
	"Eddie", "Sal", "Travis", "Luther", "Gus", "Wes", "Andre", "Kurt", "Omar", "Pete", "Lyle", "Frank", "Shane", "Roy"]


static func _lv(c: Dictionary, k: String) -> int:
	return clampi(int(c.get(k, 0)), 0, int(INFO[k].max))


## Someone looking for work. `grade` 0 cheap, 1 decent, 2 good.
static func roll(rng: RandomNumberGenerator, grade: int, taken: Array) -> Dictionary:
	var free: Array = NAMES.filter(func(n): return not taken.has(n))
	var c := {id = "%08x" % rng.randi(), seed = int(rng.randi()), name = String(free[rng.randi() % free.size()]), points = 0, wins = 0, kills = 0, going = false}
	var low := [0, 1, 2][clampi(grade, 0, 2)] as int
	c.shoot = low + rng.randi_range(0, 1)
	c.fit = low + rng.randi_range(0, 1)
	c.tactics = [0, rng.randi_range(0, 1), 1][clampi(grade, 0, 2)]
	c.gun = clampi(grade + rng.randi_range(0, 1), 0, 5)
	c.armour = [0, rng.randi_range(0, 1), rng.randi_range(1, 2)][clampi(grade, 0, 2)]
	return c


## What hiring him costs: a base, and what he comes with.
static func fee(c: Dictionary) -> int:
	return 250 + 200 * _lv(c, "shoot") + 100 * _lv(c, "fit") + 200 * _lv(c, "tactics") + 250 * _lv(c, "gun") + 250 * _lv(c, "armour")


## What he asks you for (Good Terms: a quarter less).
static func price(p: Profile, c: Dictionary) -> int:
	return roundi(fee(c) * p.perks.pick("good_terms", 0.75, 1.0) / 10.0) * 10


## What an upgrade costs you (Fast Learners: a quarter less). -1: he's as good as he gets.
static func upgrade_price(p: Profile, c: Dictionary, k: String) -> int:
	var n := cost(c, k)
	return n if n < 0 else roundi(n * p.perks.pick("fast_learners", 0.75, 1.0) / 10.0) * 10


## How many you can keep (Deep Bench: six).
static func room(p: Profile) -> int:
	return 6 if p.perks.has("deep_bench") else MAX


## Talent Scout: make this one a real pro.
static func make_pro(c: Dictionary) -> void:
	c.shoot = maxi(int(c.shoot), 4)
	c.fit = maxi(int(c.fit), 4)
	c.tactics = 2
	c.gun = maxi(int(c.gun), 4)
	c.armour = maxi(int(c.armour), 2)


## What the next level of `k` costs in cash (-1: he's as good as he gets).
static func cost(c: Dictionary, k: String) -> int:
	var n := _lv(c, k)
	return -1 if n >= int(INFO[k].max) else int(INFO[k].cash) * (n + 1)


static func gun_name(c: Dictionary, step := 0) -> String:
	return String(WeaponDB.weapon(GUNS[mini(_lv(c, "gun") + step, GUNS.size() - 1)]).get("short", WeaponDB.weapon(GUNS[mini(_lv(c, "gun") + step, GUNS.size() - 1)]).get("name", "?")))


static func line(c: Dictionary) -> String:
	return "%s   -   shooting %d   fitness %d   tactics %d   -   %s   -   armor: %s" % [c.name, _lv(c, "shoot"), _lv(c, "fit"), _lv(c, "tactics"),
		gun_name(c), PLATE_NAMES[_lv(c, "armour")]]


## Spend a point and the cash on him. False if he can't (or you can't afford it).
static func upgrade(p: Profile, c: Dictionary, k: String) -> bool:
	var price := upgrade_price(p, c, k)
	if price < 0 or int(c.get("points", 0)) < 1 or p.money < price:
		return false
	p.money -= price
	c.points = int(c.points) - 1
	c[k] = _lv(c, k) + 1
	return true


static func hire(p: Profile, c: Dictionary) -> bool:
	if p.crew.size() >= room(p) or p.money < price(p, c) or not p.hires.has(c):
		return false
	p.money -= price(p, c)
	p.hires.erase(c)
	c.going = p.crew.filter(func(m): return m.going).size() < 2
	p.crew.append(c)
	return true


## Who's coming to a `size` v `size`: the ones you've picked, as many as there's room for.
static func going(p: Profile, size: int) -> Array:
	return p.crew.filter(func(m): return bool(m.get("going", false))).slice(0, maxi(0, size - 1))


## Put him in the level next to you, dressed and armed as he is.
static func spawn(c: Dictionary, level: Node3D, at: Vector3, yaw: float) -> Enemy:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c.seed)
	var e := Enemy.new()
	e.position = at
	e.rotation.y = yaw
	level.add_child(e)
	e.remove_from_group("enemy")
	e.add_to_group("crew")
	e.side = 1
	e.post = at
	e.post_facing = yaw
	e._yaw_target = yaw
	e.setup(rng, GUNS[_lv(c, "gun")], "pusher", "regular", Faction.MERCS)
	var eq: Equipment = e.model.equipment
	for slot: String in ["face", "head"]:      # no masks: you want to see it's him
		if eq.get_slot(slot):
			eq.unequip(slot)
	var vest := eq.get_slot("vest")
	if vest and GearDB.GRID_ACCEPTS.get(vest.item.id, {}).values().has("plate"):
		eq.unequip("vest")
	if _lv(c, "armour") > 0:
		var plate: String = PLATES[_lv(c, "armour")]
		Faction.armour(eq, Faction.MERCS, rng, plate, plate)
	e.rank = RANK[_lv(c, "shoot")]
	e.skills.level = {marksmanship = _lv(c, "shoot") * 10.0, agility = _lv(c, "fit") * 9.0, stamina = _lv(c, "fit") * 9.0, strength = _lv(c, "fit") * 6.0}
	e.stamina.max_value = e.skills.stamina_max()
	e.stamina.value = e.stamina.max_value
	e.title = String(c.name)
	e.crew_id = String(c.id)
	e.duelist = true
	e.duel_tier = _lv(c, "tactics")
	e._hold = [1.0, 2.0, 3.0][e.duel_tier]
	e._throw_cd = INF                      # no grenades: not with you in there
	e.set_meta("interact_as", e)           # A on him: follow me / go hunting
	var tag := Label3D.new()               # so you don't shoot him
	tag.name = "NameTag"
	tag.text = String(c.name)
	tag.modulate = Color(0.45, 1.0, 0.55)
	tag.outline_modulate = Color(0, 0.1, 0, 0.9)
	tag.font_size = 48
	tag.outline_size = 14
	tag.pixel_size = 0.0026
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y = 2.08
	e.add_child(tag)
	return e


## After a duel: the dead come off the books, the living get their points if you won.
## Returns the line for the notice.
static func settle(p: Profile, level: Node, won: bool, tier: String) -> String:
	var text := ""
	var saved := not (won and p.perks.has("no_man_left"))       # (No Man Left Behind: one of them)
	if level == null or not "crew" in level:
		return text
	for e: Variant in level.crew:
		if not is_instance_valid(e):
			continue
		var c: Dictionary = {}
		for m: Dictionary in p.crew:
			if String(m.id) == e.crew_id:
				c = m
		if c.is_empty():
			continue
		c.kills = int(c.kills) + e.duel_kills
		if e.dead and not saved:
			saved = true
			text += "\n%s was down, but he pulled through." % c.name
		elif e.dead:
			p.crew.erase(c)
			text += "\n%s didn't make it." % c.name
		elif won:
			var pts := 1 + (1 if e.duel_kills > 0 else 0) + (1 if tier == "brutal" else 0) + (1 if p.perks.has("good_teacher") else 0)
			c.points = int(c.points) + pts
			c.wins = int(c.wins) + 1
			text += "\n%s made it: %d upgrade point%s (the laptop's CREW tab)." % [c.name, pts, "" if pts == 1 else "s"]
		else:
			text += "\n%s got out alive." % c.name
	return text
