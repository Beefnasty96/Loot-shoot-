extends "res://tools/tests/perk_case.gd"
## The 51 newer perks (Enforcer, Tactician, Gunslinger, four quirks, two Ironman perks),
## each tried the way you'd use it: real guns, real hostiles, real hits, in a yard.
## Run: godot --headless --fixed-fps 60 -s tools/tests/perk_more_test.gd

var hud
var v                                    ## Vitals.
var m                                    ## PerkMoves.
var s                                    ## PerkSenses.
var eq


func run() -> void:
	await yard()
	hud = load("res://scripts/hud.gd").new()
	hud.player = p
	world.add_child(hud)
	v = p.vitals
	m = p.moves
	s = p.senses
	eq = p.character.equipment
	eq.equip(GearInstance.create("chest_rig" if GearDB.get_item("chest_rig") else "plate_carrier"))
	await ticks(3)
	_list()
	await _aim()
	await _guns()
	await _hostiles()
	await _kills()
	await _body()
	await _moving()
	await _senses()
	await _fanning()
	_pay()
	await _charm()


func _near(a: float, b: float, tol := 0.02) -> bool:
	return absf(a - b) <= tol


func _ratio(r: Array, want: float, tol := 0.02) -> bool:
	return float(r[0]) != 0.0 and absf(float(r[1]) / float(r[0]) - want) <= tol


func _arm(gun: InvItem) -> Object:
	eq.arm(gun)
	var long_gun := String(WeaponDB.weapon(gun.def.weapon_id).slot) == "primary"
	p._set_weapon("rifle" if long_gun else "pistol")
	var fa = p.primary_fa if long_gun else p.sidearm_fa
	fa.stop_reload()
	fa.bloom = 0.0
	return fa


## Fire one round now, `gap` seconds after the last.
func _shot(fa, gap := 1.0, auto := false) -> bool:
	fa._clock = fa._last_shot + gap
	fa._charge = 1.0
	fa._pump = 1.0
	if fa.viewmodel:
		fa.viewmodel._sprint = 0.0
		fa.viewmodel._wall = 0.0
	return fa._try_fire(fa._clock, auto)


## One of your rounds into a hostile.
func _hit_foe(e, zone: String, dmg: float, extra := {}) -> void:
	var info := {ammo = AmmoDB.get_ammo("45_1_fmj230"), zone = zone, damage = dmg, result = "stopped", bone = "", organs = [],
		wound = {zone = zone, bone = "", rate = 0.2, heavy = false, through = false, lost = 0.0}, position = e.global_position + Vector3(0, 1.2, 0), exit_pos = null,
		normal = Vector3.UP, collider = e.find_children("*", "Hitbox", true, false)[0], direction = Vector3.FORWARD, shooter = p.get_rid(), distance = 12.0, bullet = 1}
	info.merge(extra, true)
	e.take_hit(info)


## A hit on you.
func _hit(zone: String, dmg: float, extra := {}) -> void:
	var info := {ammo = AmmoDB.get_ammo("45_1_fmj230"), zone = zone, damage = dmg, result = "stopped", bone = "", organs = [],
		wound = {zone = zone, bone = "", rate = 0.0, heavy = false, through = false, lost = 0.0}, position = p.global_position, exit_pos = null,
		normal = Vector3.UP, collider = p.hitboxes[0], direction = Vector3.FORWARD}
	info.merge(extra, true)
	p.take_hit(info)


func _mend(e) -> void:
	e.damage.reset()
	e.dead = false
	e.awareness = 0.0
	e.knocked_t = 0.0
	e.stunned = 0.0
	e._flinch = 0.0
	e.panicked = false
	e.fleeing_t = 0.0


# ------------------------------------------------------------------ the list

func _list() -> void:
	var by := {}
	for id: String in PerkDB.PERKS:
		var t := String(PerkDB.PERKS[id].tree)
		by[t] = int(by.get(t, 0)) + 1
	check(PerkDB.PERKS.size() == 216 and by.enforcer == 15 and by.tactician == 15 and by.gunslinger == 15 and by.quirks == 20 and by.ironman == 10,
		"216 perks: 15 each for the Enforcer, the Tactician and the Gunslinger, 20 quirks, 10 for Ironman")
	var pk := Perks.new()
	pk.xp = Perks.xp_for(50)
	for id in ["walking_fire", "hip_shooter", "pin_down"]:
		pk.buy(id)
	check(pk.why_not("kneecapper") == "" and pk.why_not("point_blank").contains("3 more Enforcer") and pk.why_not("unstoppable").contains("7 more"),
		"the new trees open by tier like the old ones (%s)" % pk.why_not("point_blank"))
	check(pk.why_not("lucky_charm").contains("Ironman") and Perks.cost("hazard_pay") == 2, "the two new Ironman perks are Ironman's, 2 points each")
	pk.charm_used = true
	check(Perks.from_dict(JSON.parse_string(JSON.stringify(pk.to_dict()))).charm_used, "a spent Lucky Charm is saved with the character")
	var page = load("res://scripts/ui/perk_page.gd").new()
	root.add_child(page)
	page.open(p)
	var counts := []
	for t in ["enforcer", "tactician", "gunslinger", "quirks", "ironman"]:
		page.show_tree(t)
		counts.append(page.buttons.size())
	check(counts == [15, 15, 15, 20, 10] and page._tabs.size() == 15, "the perk screen has fifteen tabs, and lists them all %s" % [counts])
	page.close()
	page.queue_free()


# ------------------------------------------------------------------ aim

func _aim() -> void:
	var fa = _arm(InvItem.rifle(AmmoDB.get_ammo("556_1_m193"), 30))
	await ticks(20)
	fa.bloom = 0.0
	var spread := func() -> float:
		fa.bloom = 0.0
		return fa.spread_degrees()
	var hip: float = float(fa.rig.get("hip_spread", 1.6)) / float(fa._handling())
	var hold: float = float(fa.rig.sight_hold) / float(fa._handling())
	p.aiming = false
	p.velocity = Vector3.ZERO
	var r := await both("hip_shooter", spread)
	check(_near(r[0] - r[1], 0.35 * hip, 0.005), "Hip Shooter: from the hip %.2f deg, not %.2f" % [r[1], r[0]])
	r = await both("tunnel_vision", spread)
	check(_near(r[1] - r[0], hip, 0.005), "Tunnel Vision: hip fire twice as wild (%.2f, not %.2f)" % [r[1], r[0]])
	p.velocity = Vector3(3.2, 0, 0)
	r = await both("walking_fire", spread)
	check(_near(r[0] - r[1], 0.5, 0.005), "Walking Fire: walking costs %.2f deg less" % (r[0] - r[1]))
	r = await both("pistolero", spread)
	check(_near(r[0], r[1], 0.001), "Pistolero does nothing for a rifle")
	p.velocity = Vector3.ZERO
	# Aimed.
	p.aiming = true
	check(String(fa.sight.get("kind", "")) == "irons", "the carbine's on iron sights")
	r = await both("peep_sight", spread)
	check(_near(r[0] - r[1], 0.3 * hold, 0.005), "Peep Sight: the sights settle %.2f deg tighter" % (r[0] - r[1]))
	r = await both("tunnel_vision", spread)
	check(_ratio(r, 0.8), "Tunnel Vision: aimed, 20%% tighter (%.3f, not %.3f)" % [r[1], r[0]])
	fa._still_t = 2.0
	r = await both("hold_your_breath", spread)
	check(_ratio(r, 0.5), "Hold Your Breath: still for a second and a half, half the wobble (%.3f, not %.3f)" % [r[1], r[0]])
	fa._still_t = 0.5
	r = await both("hold_your_breath", spread)
	check(_near(r[0], r[1], 0.001), "not before")
	m.engaged = 1
	r = await both("showdown", spread)
	check(_ratio(r, 0.7), "Showdown: one hostile onto you, 30%% tighter")
	m.engaged = 2
	r = await both("showdown", spread)
	check(_near(r[0], r[1], 0.001), "two, and it's just a fight")
	m.engaged = 0
	# On a Roll: only the gun's own accuracy, for one shot.
	own("on_a_roll")
	var loose: float = spread.call()
	m.roll_t = 3.0
	p.aiming = true
	var tight: float = spread.call()
	check(tight < loose - hold * 0.9, "On a Roll: dead on (%.3f deg, not %.3f)" % [tight, loose])
	p.aiming = true
	_shot(fa, 1.0)
	check(m.roll_t == 0.0, "for the one shot")
	own("on_a_roll", false)
	# The timer for Hold Your Breath runs while you aim and stand still.
	press("aim", true)
	await seconds(1.7)
	check(fa._still_t >= 1.5, "aiming and standing still for 1.7 s counts (%.1f s)" % fa._still_t)
	press("aim", false)
	await ticks(4)
	check(fa._still_t == 0.0, "let go and it starts again")
	# With a pistol.
	var pistol = _arm(InvItem.pistol(AmmoDB.get_ammo("45_1_fmj230"), 7))
	await ticks(20)
	p.aiming = false
	p.velocity = Vector3(3.2, 0, 0)
	r = await both("pistolero", func() -> float:
		pistol.bloom = 0.0
		return pistol.spread_degrees())
	check(_near(r[0] - r[1], 1.0, 0.005), "Pistolero: walking with a pistol costs your aim nothing (%.2f, not %.2f)" % [r[1], r[0]])
	p.velocity = Vector3.ZERO


# ------------------------------------------------------------------ guns

func _guns() -> void:
	# Wood and Steel.
	var ak = _arm(InvItem.ak(AmmoDB.get_ammo("762_1_ps"), 30))
	await ticks(20)
	var r := await both("wood_and_steel", func() -> float: return ak._perk_kick())
	check(_near(r[0], 1.0) and _near(r[1], 0.9), "Wood and Steel: the AK kicks 10% less")
	var m4 = _arm(InvItem.rifle(AmmoDB.get_ammo("556_1_m193"), 30))
	await ticks(20)
	r = await both("wood_and_steel", func() -> float: return m4._perk_kick())
	check(_near(r[0], r[1]), "the M4 doesn't")
	# Mag Dump: a long burst to empty, and the reload that follows.
	give(InvItem.magazine(AmmoDB.get_ammo("556_1_m193"), 30, String(m4.mag_item.def.id)))
	var dump := func(n: int) -> bool:
		m4.stop_reload()
		m4.mode = "auto"
		m4.mag_count = n - 1
		m4.chambered = AmmoDB.get_ammo("556_1_m193")
		m4.slide_locked = false
		m4.hammer_down = false
		m4._shots_in_burst = 0
		m4._dumped = false
		for i in n:
			_shot(m4, 0.08, true)
		return m4._dumped and m4.chambered == null
	check(dump.call(9) and not dump.call(5), "Mag Dump: nine in one squeeze to empty counts, five doesn't")
	var reload := func(fa, dumped: bool) -> float:
		fa.stop_reload()
		fa.reloading = false
		fa._dumped = dumped
		fa._start_reload()
		var t: float = fa._reload_len
		var was: bool = fa.reloading
		fa.stop_reload()
		return t if was else -1.0
	r = await both("mag_dump", reload.bind(m4, true))
	check(r[0] > 0.0 and _ratio(r, 0.7), "the reload after it takes %.2f s, not %.2f" % [r[1], r[0]])
	r = await both("mag_dump", reload.bind(m4, false))
	check(_near(r[0], r[1]), "any other reload is as it was")
	m4.mode = "semi"
	# Quick Hands.
	var pistol = _arm(InvItem.pistol(AmmoDB.get_ammo("45_1_fmj230"), 3))
	await ticks(20)
	give(InvItem.magazine(AmmoDB.get_ammo("45_1_fmj230"), 7))
	r = await both("quick_hands", reload.bind(pistol, false))
	check(r[0] > 0.0 and _ratio(r, 0.75), "Quick Hands: a pistol magazine in %.2f s, not %.2f" % [r[1], r[0]])
	# Last Round.
	own("last_round")
	m.hot.clear()
	pistol.stop_reload()
	pistol.mag_count = 2
	pistol.chambered = AmmoDB.get_ammo("45_1_fmj230")
	pistol.slide_locked = false
	_shot(pistol, 1.0)
	_shot(pistol, 1.0)
	check(m.hot.is_empty() and pistol.mag_count == 0 and pistol.chambered != null, "Last Round: two out of three, nothing special")
	_shot(pistol, 1.0)
	check(m.hot.size() == 1 and pistol.chambered == null, "the last one out is marked")
	var e = foe(Vector3(0, 0, -6), "pistol")
	e.awareness = 1.0
	check(_near(m.hit_mult({bullet = m.hot.keys()[0], distance = 6.0}, e), 1.3) and _near(m.hit_mult({bullet = 99, distance = 6.0}, e), 1.0), "and does 30% more")
	own("last_round", false)
	e.queue_free()
	# Clip Fed: the Garand.
	var garand = _arm(InvItem.garand(AmmoDB.get_ammo("3006_1_m2ball"), 2))
	await ticks(20)
	give(InvItem.magazine(AmmoDB.get_ammo("3006_1_m2ball"), 8, "clip_garand"))
	r = await both("clip_fed", reload.bind(garand, false))
	check(r[0] > 0.0 and _ratio(r, 0.65), "Clip Fed: a Garand clip in %.2f s, not %.2f" % [r[1], r[0]])
	# Mad Minute: a bolt's stroke, and not a pump's.
	var stroke := func(fa) -> float:
		fa._pump = 0.0
		fa._pump_stage = 0
		fa._advance_pump(0.05)
		var at: float = fa._pump
		fa._pump = 1.0
		return at
	var k98 = _arm(InvItem.k98k(AmmoDB.get_ammo("792_1_ss"), 5))
	await ticks(20)
	r = await both("mad_minute", stroke.bind(k98))
	check(k98.bolt_gun and _ratio(r, 1.25), "Mad Minute: the Kar98k's bolt goes 25% faster")
	r = await both("slam_fire_all", func() -> bool: return k98.slam_fire)
	check(r == [false, false], "Slam Fire is no use to a bolt action")
	var pump = _arm(InvItem.shotgun(AmmoDB.get_ammo("12_1_00buck"), 5))
	await ticks(20)
	r = await both("mad_minute", stroke.bind(pump))
	check(_near(r[0], r[1], 0.0001), "a pump's is as it was")
	# Slam Fire.
	r = await both("slam_fire_all", func() -> bool: return pump.slam_fire)
	check(r == [false, true], "Slam Fire: the Mossberg slam-fires once you've learned it")
	var gas = _arm(InvItem.benelli(AmmoDB.get_ammo("12_1_00buck"), 5))
	await ticks(20)
	r = await both("slam_fire_all", func() -> bool: return gas.slam_fire)
	check(r == [false, false], "the Benelli cycles itself: nothing to slam")
	var old = _arm(InvItem.m1897(AmmoDB.get_ammo("12_1_00buck"), 5))
	await ticks(20)
	check(old.slam_fire, "the 1897 always could")


# ------------------------------------------------------------------ hostiles

func _hostiles() -> void:
	_arm(InvItem.rifle(AmmoDB.get_ammo("556_1_m193"), 30))
	await ticks(10)
	var e = foe(Vector3(0, 0, -6), "pistol")
	e.rotation.y = PI                    # facing you
	# Ambush.
	var loss := func(zone: String, extra: Dictionary, aware: float) -> float:
		_mend(e)
		e.awareness = aware
		var was: float = e.damage.hp[zone]
		_hit_foe(e, zone, 10.0, extra)
		return was - float(e.damage.hp[zone])
	var r := await both("ambush", loss.bind("thorax", {}, 0.0))
	check(_near(r[0], 10.0, 0.01) and _near(r[1], 15.0, 0.01), "Ambush: a round into someone who hasn't noticed you does %.0f, not %.0f" % [r[1], r[0]])
	r = await both("ambush", loss.bind("thorax", {}, 1.0))
	check(_near(r[0], r[1], 0.01), "once he's onto you it's an ordinary round")
	# Point Blank.
	r = await both("point_blank", loss.bind("thorax", {distance = 2.0}, 1.0))
	check(_near(r[1], 12.5, 0.01), "Point Blank: 25% more from 6 ft")
	r = await both("point_blank", loss.bind("thorax", {distance = 5.0}, 1.0))
	check(_near(r[1], 10.0, 0.01), "not from 16 ft")
	own("ambush")
	_mend(e)
	e.take_hit({ammo = AmmoDB.get_ammo("45_1_fmj230"), zone = "thorax", damage = 10.0, result = "stopped", bone = "", organs = [],
		wound = {zone = "thorax", bone = "", rate = 0.2, heavy = false, through = false, lost = 0.0}, position = e.global_position, exit_pos = null,
		normal = Vector3.UP, collider = e.find_children("*", "Hitbox", true, false)[0], direction = Vector3.FORWARD})
	check(_near(float(DamageModel.ZONES.thorax.max) - float(e.damage.hp.thorax), 10.0, 0.01), "somebody else's round gets nothing from your perks")
	own("ambush", false)
	# Stopping Power.
	var flinch := func() -> float:
		_mend(e)
		e.awareness = 1.0
		_hit_foe(e, "thorax", 12.0)
		return e._flinch
	r = await both("stopping_power", flinch)
	check(_ratio(r, 2.0), "Stopping Power: he flinches for %.2f s, not %.2f" % [r[1], r[0]])
	# Kneecapper.
	var down := func(zone: String) -> float:
		_mend(e)
		e.awareness = 1.0
		_hit_foe(e, zone, 8.0)
		return e.knocked_t
	r = await both("kneecapper", down.bind("leg_l"))
	check(r[0] == 0.0 and r[1] > 2.0, "Kneecapper: a round in the leg puts him on his back for %.1f s" % r[1])
	r = await both("kneecapper", down.bind("arm_l"))
	check(r[1] == 0.0, "one in the arm doesn't")
	# Pin Down.
	var pinned := func(mine: bool) -> float:
		_mend(e)
		e._suppressed = 0.0
		e._on_impact({position = e.global_position + Vector3(0.6, 1.0, 0), collider = null, shooter = p.get_rid() if mine else e.get_rid()})
		return e._suppressed
	r = await both("pin_down", pinned.bind(true))
	check(r == [2.5, 5.0], "Pin Down: a round past his ear keeps his head down 5 s, not 2.5")
	# Hard Target.
	_mend(e)
	var err := func(running: bool) -> float:
		p.sprinting = running
		var d: float = e.aim_error_deg()
		p.sprinting = false
		return d
	r = await both("hard_target", err.bind(true))
	check(_ratio(r, 1.25), "Hard Target: he's 25%% further off while you sprint (%.2f deg, not %.2f)" % [r[1], r[0]])
	r = await both("hard_target", err.bind(false))
	check(_near(r[0], r[1], 0.0001), "standing still you're as easy as ever")
	# Low Profile: crouched in plain view, how fast he makes you out.
	var notice := func() -> float:
		_mend(e)
		e.state = 0
		p.crouching = true
		e._lit_t = 1.0
		e._target_lit = 1.0
		e._perceive(0.1)
		p.crouching = false
		return e.awareness
	r = await both("low_profile", notice)
	check(r[0] > 0.02 and _ratio(r, 0.35 / 0.6, 0.03), "Low Profile: crouched, he's %.0f%% as quick to make you out" % (r[1] / maxf(r[0], 0.001) * 100.0))
	# Stare Down: his first shot, with the same luck both times.
	p._set_weapon("pistol")
	var react := func() -> float:
		_mend(e)
		e.state = 0
		e.awareness = 0.99
		e._rng.seed = 11
		e._lit_t = 1.0
		e._target_lit = 1.0
		p.aiming = true
		e._perceive(0.2)
		return e._react
	r = await both("stare_down", react)
	check(r[0] > 0.0 and _ratio(r, 1.5), "Stare Down: looking down your pistol, his first shot takes %.2f s, not %.2f" % [r[1], r[0]])
	p.aiming = false
	p.spotted = false
	e.queue_free()
	await ticks(2)


# ------------------------------------------------------------------ what a kill does

func _kills() -> void:
	var lead = foe(Vector3(3, 0, -6), "pistol", "leader")
	var a = foe(Vector3(-3, 0, -6), "pistol")
	var b = foe(Vector3(0, 0, -45), "pistol")
	await ticks(2)
	# Confirmed Kill, On a Roll, Unstoppable, Adrenaline Rush.
	only(["confirmed_kill", "on_a_roll", "unstoppable", "adrenaline_rush"])
	p.med_notice = ""
	v.pain = 0.8
	p.on_kill(a)
	check(p.med_notice == "One down", "Confirmed Kill: '%s'" % p.med_notice)
	check(m.roll_t == 3.0 and m.unstoppable_t == 5.0, "On a Roll for 3 s, Unstoppable for 5")
	check(v.rush_t == 10.0 and v.felt_pain() == 0.0 and v.pain > 0.5, "Adrenaline Rush: the pain's still there, you just can't feel it")
	await seconds(0.5)
	check(m.unstoppable_t < 5.0 and v.rush_t < 10.0, "and they run down")
	v.rush_t = 0.0
	check(v.felt_pain() > 0.5, "when it wears off it all comes back")
	v.pain = 0.0
	only([])
	p.med_notice = ""
	p.on_kill(a)
	check(p.med_notice == "" and m.roll_t < 3.0, "without them a kill is just a kill")
	m.roll_t = 0.0
	m.unstoppable_t = 0.0
	# Cut the Head Off.
	var r := await both("cut_the_head_off", func() -> bool:
		a.panicked = false
		a.fleeing_t = 0.0
		p.on_kill(lead)
		return a.panicked)
	check(r == [false, true], "Cut the Head Off: their leader down, the rest lose their nerve")
	own("cut_the_head_off")
	a.panicked = false
	p.on_kill(b)
	check(not a.panicked, "anyone else going down doesn't do it")
	own("cut_the_head_off", false)
	own("confirmed_kill")
	p.on_kill(lead)
	check(p.med_notice == "Their leader's down", "Confirmed Kill names the leader: '%s'" % p.med_notice)
	own("confirmed_kill", false)
	# What a kill's worth.
	_arm(InvItem.rifle(AmmoDB.get_ammo("556_1_m193"), 30))
	await ticks(10)
	var worth := func(e, zone: String) -> float:
		e.killed_zone = zone
		p.on_kill(e)
		return e.xp_mult
	r = await both("dead_eye", worth.bind(b, ""))
	check(r == [1.0, 1.5], "Dead Eye: a kill from 150 ft is worth half as much again")
	r = await both("dead_eye", worth.bind(a, ""))
	check(r == [1.0, 1.0], "one from 20 ft isn't")
	r = await both("old_iron", worth.bind(a, ""))
	check(r == [1.0, 1.0], "Old Iron: nothing for an M4")
	_arm(InvItem.garand(AmmoDB.get_ammo("3006_1_m2ball"), 7))
	await ticks(10)
	r = await both("old_iron", worth.bind(a, ""))
	check(r == [1.0, 1.25], "a quarter more with the Garand")
	r = await both("showoff", worth.bind(a, "head"))
	check(r == [1.0, 1.5], "Show-Off: a headshot kill is worth half as much again")
	r = await both("showoff", worth.bind(a, "thorax"))
	check(r == [1.0, 0.75], "anything else a quarter less")
	for e in [lead, a, b]:
		e.queue_free()
	await ticks(2)


# ------------------------------------------------------------------ your body

func _body() -> void:
	heal()
	# Unstoppable: a third less, no jolt, nothing interrupted.
	var take := func(unstoppable: bool) -> Array:
		heal()
		m.unstoppable_t = 5.0 if unstoppable else 0.0
		v.using = "ifak"
		v.use_left = 3.0
		p.pitch = 0.0
		var was: float = v.damage.hp.thorax
		_hit("thorax", 20.0)
		var out := [was - float(v.damage.hp.thorax), p.pitch != 0.0, v.using]
		m.unstoppable_t = 0.0
		return out
	var plain: Array = take.call(false)
	var hard: Array = take.call(true)
	check(_near(plain[0], 20.0, 0.01) and plain[1] and plain[2] == "", "a hit: 20 HP, your view jolts, the dressing's dropped")
	check(_near(hard[0], 13.4, 0.01) and not hard[1] and hard[2] == "ifak", "Unstoppable: %.1f HP, no jolt, and you keep working" % hard[0])
	# Stand Your Ground.
	var r := await both("stand_your_ground", func() -> String:
		heal()
		v.using = "ifak"
		v.use_left = 3.0
		_hit("arm_l", 5.0)
		return v.using)
	check(r == ["", "ifak"], "Stand Your Ground: a hit doesn't stop you patching up")
	heal()
	# Dug In: half the jolt in cover (the same luck both times), and your breath back twice as fast.
	var jolt := func() -> float:
		heal()
		p.pitch = 0.0
		seed(77)
		p.cover.active = true
		_hit("arm_l", 20.0)
		p.cover.active = false
		return p.pitch
	r = await both("dug_in", jolt)
	check(r[0] != 0.0 and _ratio(r, 0.5), "Dug In: in cover a hit jolts your view %.2f deg, not %.2f" % [r[1], r[0]])
	var breath := func() -> float:
		heal()
		p.stamina.value = 20.0
		p.stamina._since = 99.0
		p.velocity = Vector3.ZERO
		p.cover.active = true
		p._exert(0.5)
		p.cover.active = false
		return p.stamina.value - 20.0
	r = await both("dug_in", breath)
	check(r[0] > 1.0 and _ratio(r, 2.0), "and your breath comes back twice as fast (%.1f, not %.1f, in half a second)" % [r[1], r[0]])
	heal()
	# Brace for It.
	var blast := func() -> float:
		heal()
		v.take_blast(90.0)
		var lost := 0.0
		for z: String in DamageModel.ZONES:
			lost += float(DamageModel.ZONES[z].max) - float(v.damage.hp[z])
		return lost
	r = await both("brace_for_it", blast)
	check(r[0] > 0.0 and r[1] < r[0] * 0.95, "Brace for It: a blast costs you %.0f HP, not %.0f" % [r[1], r[0]])
	heal()
	# Head on a Swivel: a round travelling -X came from your right.
	p.rotation.y = 0.0
	_hit("arm_l", 3.0, {direction = Vector3(-1, 0, 0)})
	check(m.hit_t == 0.0, "no mark without the perk")
	heal()
	own("head_on_a_swivel")
	_hit("arm_l", 3.0, {direction = Vector3(-1, 0, 0)})
	p.rotation.y = 0.0                  # (the hit jolted your view round a little)
	check(m.hit_t > 1.0 and _near(m.hit_angle(), PI / 2.0, 0.01), "Head on a Swivel: hit from the right, the mark's at %d deg" % roundi(rad_to_deg(m.hit_angle())))
	await ticks(3)
	var mid: Vector2 = hud.get_viewport().get_visible_rect().size / 2.0
	check(hud._hit_mark.visible and hud._hit_mark.position.x + 32.0 > mid.x + 80.0, "and the HUD draws it right of the crosshair")
	heal()
	_hit("arm_l", 3.0, {direction = Vector3(0, 0, -1)})
	p.rotation.y = 0.0
	check(_near(absf(m.hit_angle()), PI, 0.01), "a round going the way you face came from behind you")
	await seconds(1.8)
	check(not hud._hit_mark.visible, "it fades")
	own("head_on_a_swivel", false)
	heal()
	await ticks(5)


# ------------------------------------------------------------------ getting about

func _moving() -> void:
	heal()
	_arm(InvItem.pistol(AmmoDB.get_ammo("45_1_fmj230"), 7))
	await put(Vector3(0, 0, 20))
	# Duck Walk.
	var pace := func(crouched: bool, sprint: bool) -> float:
		await put(Vector3(0, 0, 20))
		heal()
		p._set_crouch(crouched)
		press("move_forward", true)
		await ticks(10)
		for i in 50:
			p.sprinting = sprint
			await physics_frame
		var at := Vector2(p.velocity.x, p.velocity.z).length()
		press("move_forward", false)
		p.sprinting = false
		p._set_crouch(false)
		await ticks(5)
		return at
	var r := await both("duck_walk", pace.bind(true, false))
	check(r[0] > 0.5 and _ratio(r, 1.3, 0.03), "Duck Walk: crouched at %.2f m/s, not %.2f" % [r[1], r[0]])
	r = await both("sprinter", pace.bind(false, true))
	check(r[0] > 4.0 and _ratio(r, 1.15, 0.03), "Sprinter: flat out at %.2f m/s, not %.2f" % [r[1], r[0]])
	own("sprinter")
	p._exert(0.016)
	check(p.stamina.drain_k == 1.4, "and it burns stamina 40% faster")
	own("sprinter", false)
	p._exert(0.016)
	check(p.stamina.drain_k == 1.0, "drop the quirk and it doesn't")
	# Flank Speed.
	m.seen_by = 0
	r = await both("flank_speed", func() -> float: return m.speed_mult())
	check(_ratio(r, 1.1, 0.001), "Flank Speed: unseen, 10% faster")
	own("flank_speed")
	var e = foe(Vector3(0, 0, 14), "pistol")
	var e2 = foe(Vector3(4, 0, 14), "pistol")
	e.can_see_target = true
	e.awareness = 1.0
	e2.awareness = 0.4
	m._watch()
	check(m.seen_by == 1 and m.engaged == 1 and _near(m.speed_mult(), 1.0, 0.001), "one of two hostiles looking right at you: %d sees you, %d knows where you are, and you're no faster" % [m.seen_by, m.engaged])
	e.dead = true
	m._watch()
	check(m.seen_by == 0 and m.engaged == 0, "the dead don't count")
	e2.queue_free()
	own("flank_speed", false)
	e.queue_free()
	await ticks(3)
	# Iron Shoulders.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	Armor.dress(eq, rng, "plate_iii_steel" if Armor.PLATES.has("plate_iii_steel") else "random", "random")
	var plates := Armor.plates_of(eq)
	var kg := 0.0
	for side in ["front", "back"]:
		if plates[side] != null:
			kg += plates[side].weight()
	r = await both("iron_shoulders", func() -> float: return p.free_kg())
	check(kg > 1.0 and _near(r[1] - r[0], kg * 0.5, 0.001), "Iron Shoulders: %.1f lb of plates feel like %.1f" % [kg / 0.45359237, kg * 0.5 / 0.45359237])
	eq.unequip("vest")
	eq.equip(GearInstance.create("chest_rig" if GearDB.get_item("chest_rig") else "plate_carrier"))
	await put(Vector3.ZERO)


# ------------------------------------------------------------------ what you see

func _senses() -> void:
	heal()
	var fa = _arm(InvItem.rifle(AmmoDB.get_ammo("556_1_m193"), 30))
	await put(Vector3.ZERO)
	await ticks(20)
	var e = foe(Vector3(0, 0, -10), "pistol")
	e.rotation.y = PI
	await ticks(2)
	press("aim", true)
	await ticks(6)
	var read := func() -> String:
		look_at_point(e.global_position + Vector3(0, 1.25, 0))
		s._read_aim()
		return s.text
	# Range Finder.
	var r := await both("range_finder", read)
	check(r[0] == "" and String(r[1]).ends_with(" ft") and absi(int(String(r[1]).replace(" ft", "")) - 33) <= 2, "Range Finder: '%s' to a man 10 m off" % r[1])
	own("range_finder")
	look_at_point(Vector3(8, 0, -18))
	s._read_aim()
	var ground := roundi(p.fp_camera.global_position.distance_to(Vector3(8, 0, -18)) / 0.3048)
	check(s.text.ends_with(" ft") and absi(int(s.text.replace(" ft", "")) - ground) <= 2, "and to a spot on the ground %d ft off: '%s'" % [ground, s.text])
	press("aim", false)
	await ticks(4)
	s._read_aim()
	check(s.text == "", "only while you aim")
	press("aim", true)
	await ticks(6)
	# Count Their Rounds.
	own("count_their_rounds")
	e.reloading = 1.2
	check(read.call() == "reloading   33 ft" or String(read.call()).begins_with("reloading"), "Count Their Rounds: '%s'" % read.call())
	e.reloading = 0.0
	check(not String(read.call()).contains("reloading") and not String(read.call()).contains("empty"), "a loaded gun says nothing")
	e.weapon_item.wpn_chamber = null
	if e.weapon_item.wpn_mag:
		e.weapon_item.wpn_mag.mag_count = 0
	check(String(read.call()).begins_with("empty"), "run dry: '%s'" % read.call())
	only([])
	# Wound Tracker.
	own("wound_tracker")
	check(read.call() == "", "Wound Tracker: nothing to say about a man with no holes in him")
	e.awareness = 1.0
	_hit_foe(e, "arm_l", 6.0, {wound = {zone = "arm_l", bone = "", rate = 0.0, heavy = false, through = false, lost = 0.0}})
	check(read.call() == "hurt", "grazed: '%s'" % read.call())
	_hit_foe(e, "arm_l", 6.0, {wound = {zone = "arm_l", bone = "", rate = 2.0, heavy = false, through = false, lost = 0.0}})
	check(read.call() in ["bleeding", "bleeding out"], "a real hole: '%s'" % read.call())
	only([])
	_mend(e)
	# Spotter.
	own("spotter")
	s.marks.clear()
	for i in 6:
		read.call()
	check(not s.marks.has(e), "Spotter: half a second on him isn't enough")
	for i in 8:
		read.call()
	check(s.marks.has(e) and _near(float(s.marks[e]), 8.0, 0.2), "a second is: marked for 8")
	only([])
	s.marks.clear()
	press("aim", false)
	await ticks(4)
	# The Plan.
	var far = foe(Vector3(15, 0, -25), "pistol")
	await ticks(2)
	s._planned = false
	s._age = 1.0
	s._plan()
	check(s._planned and s.marks.is_empty(), "no Plan without the perk")
	only(["the_plan"])
	s._planned = false
	s._plan()
	check(s.marks.size() == 2 and _near(float(s.marks[far]), 12.0, 0.01), "The Plan: everyone in the place marked for 12 s as you arrive")
	s._plan()
	s.marks.clear()
	s._plan()
	check(s.marks.is_empty(), "once")
	only([])
	# Read the Room.
	var d = door_wall(-4.0)
	await ticks(3)
	e.global_position = Vector3(1.5, 0, -8)
	await put(Vector3(0, 0, -3.2))
	var open := func() -> int:
		s.marks.clear()
		if d.is_open:
			d.toggle(p.global_position)
		d.use(p)
		return s.marks.size()
	r = await both("read_the_room", open)
	check(r == [0, 1] and d.is_open, "Read the Room: the door opens, and the man 13 ft behind it is marked (the one 90 ft off isn't)")
	own("read_the_room")
	s.marks.clear()
	d.use(p)
	check(s.marks.is_empty() and not d.is_open, "shutting it marks nobody")
	only([])
	await put(Vector3.ZERO)
	# Fire in the Hole.
	var nade := Node3D.new()
	nade.add_to_group("grenade")
	world.add_child(nade)
	nade.global_position = Vector3(3.05, 0, 0)
	s._warn()
	check(s.alert == "", "no warning without the perk")
	own("fire_in_the_hole")
	s._warn()
	check(s.alert == "GRENADE  10 ft", "Fire in the Hole: '%s'" % s.alert)
	await ticks(8)
	check(hud._alert.visible and hud._alert.text == s.alert, "on the HUD, above the crosshair")
	nade.global_position = Vector3(30, 0, 0)
	s._warn()
	check(s.alert == "", "100 ft off isn't your problem")
	nade.queue_free()
	only([])
	# Hair on Your Neck, High Noon.
	p.med_notice = ""
	p.spotted = false
	p.spotted_by(e)
	check(p.spotted and p.med_notice == "", "spotted: nothing tells you")
	own("hair_on_your_neck")
	p.spotted_by(e)
	check(p.med_notice == "You've been seen", "Hair on Your Neck: '%s'" % p.med_notice)
	only(["high_noon"])
	p.spotted_by(e)
	check(Engine.time_scale == 1.0, "High Noon: not with a rifle in your hands")
	_arm(InvItem.pistol(AmmoDB.get_ammo("45_1_fmj230"), 7))
	p.spotted_by(e)
	check(_near(Engine.time_scale, 0.35, 0.001) and m.noon_wait == 45.0, "with a pistol, time slows the moment you're seen")
	m._end_zone()
	p.spotted_by(e)
	check(Engine.time_scale == 1.0, "not again for 45 s")
	m.noon_wait = 0.0
	only([])
	p.spotted = false
	e.queue_free()
	far.queue_free()
	d.queue_free()
	await ticks(3)


# ------------------------------------------------------------------ Fan the Hammer

func _fanning() -> void:
	heal()
	var fa = _arm(InvItem.python(AmmoDB.get_ammo("357_2_jsp158"), 6))
	await put(Vector3.ZERO)
	await ticks(40)
	var hold := func() -> Array:
		fa.stop_reload()
		fa.mag_item.shells.clear()
		fa.mag_item.fired = 0
		for i in 6:
			fa.mag_item.tube_push(AmmoDB.get_ammo("357_2_jsp158"))
		fa._clock += 2.0
		if fa.viewmodel:
			fa.viewmodel._sprint = 0.0
			fa.viewmodel._wall = 0.0
		await ticks(3)
		press("fire", true)
		await seconds(0.5)
		var mid: bool = fa.fanning
		var wild: float = fa.spread_degrees()
		await seconds(0.6)
		press("fire", false)
		await ticks(4)
		return [6 - fa.mag_item.shells.size(), mid, wild]
	own("fan_the_hammer", false)
	var plain: Array = await hold.call()
	own("fan_the_hammer")
	var fan: Array = await hold.call()
	own("fan_the_hammer", false)
	check(plain[0] == 1 and not plain[1], "the trigger held for a second: one round, as ever")
	check(fan[0] == 6 and fan[1], "Fan the Hammer: all six gone in that second")
	check(float(fan[2]) > float(plain[2]) + 3.0, "and wild with it (%.1f deg, not %.1f)" % [fan[2], plain[2]])
	own("fan_the_hammer")
	fa.stop_reload()
	await ticks(3)
	fa.mag_item.shells.clear()
	fa.mag_item.fired = 0
	for i in 6:
		fa.mag_item.tube_push(AmmoDB.get_ammo("357_2_jsp158"))
	fa._clock += 2.0
	press("aim", true)
	await ticks(6)
	check(fa.mag_item.shells.size() == 6 and p.aiming, "(six in, sights up)")
	press("fire", true)
	await seconds(1.0)
	press("fire", false)
	press("aim", false)
	await ticks(4)
	check(fa.mag_item.shells.size() == 5, "aimed, it's one careful round at a time (%d left)" % fa.mag_item.shells.size())
	own("fan_the_hammer", false)


# ------------------------------------------------------------------ pay

func _pay() -> void:
	var P = load("res://scripts/save/profiles.gd")
	var pk := Perks.new()
	check(P.perk_pay(1000, pk, {night = true}, eq) == 1000, "pay: no perks, no change")
	pk.owned.append("graveyard_shift")
	check(P.perk_pay(1000, pk, {night = true}, eq) == 1300 and P.perk_pay(1000, pk, {night = false}, eq) == 900 and P.perk_pay(1000, pk, {}, eq) == 900,
		"Graveyard Shift: $1,300 for a night job, $900 for a day one")
	pk.owned.assign(["hazard_pay"])
	check(P.perk_pay(1000, pk, {}, eq) == 1200, "Hazard Pay: $1,200")


# ------------------------------------------------------------------ Lucky Charm (last: it leaves you on the floor)

func _charm() -> void:
	heal()
	only(["lucky_charm"])
	p.perks.charm_used = false
	for i in 8:                                # (one that misses the brain is capped)
		if p.perks.charm_used or v.dead:
			break
		_hit("head", 500.0)
	check(not v.dead and p.perks.charm_used and v.down_t > 2.0, "Lucky Charm: a round through the head, and you're on the floor alive")
	await seconds(3.7)
	check(p.can_act() and not v.dead, "then you're up")
	for i in 8:
		_hit("head", 500.0)
	check(v.dead, "once in a lifetime")
	only([])
	only(["lucky_charm", "not_today"])
	heal()
	v.cheated = false
	p.perks.charm_used = false
	_hit("thorax", 500.0)
	check(not v.dead and v.cheated and not p.perks.charm_used, "with Not Today as well, a body hit spends that and keeps the charm")
	only([])
	heal()
