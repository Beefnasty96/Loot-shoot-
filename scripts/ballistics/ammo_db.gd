class_name AmmoDB
extends RefCounted
## Ammunition catalogue. Figures are typical factory / published gel-test values
## (sources noted per load): .45 ACP from a 5" barrel, 5.56 NATO from a 20" barrel
## (a 14.5" M4 loses ~35 fps per inch of that), 12 gauge from a 30" barrel,
## 9x19mm from a 4" pistol barrel (an 8.9" MP5 adds ~28 fps an inch: ~1,290 fps for NATO ball),
## .308 Winchester from the 24" SAAMI test barrel (a 20" Remington 700 loses ~25 fps an inch),
## 7.62x39mm from the AKM's own 16.3" (415 mm) barrel, the usual test length for it,
## .357 Magnum and .38 Special from a 4" revolver barrel (a revolver's cylinder gap
## costs it a little against the same length of auto pistol barrel), .44 Magnum and
## .44 Special likewise, .50 AE from the Desert Eagle's 6" barrel, 5.7x28mm from the P90's
## 10.4" and 4.6x30mm from the MP7's 7.1".
## A gun takes its own calibre and any in FITS (a .357 chambers .38 Special: same rim
## and diameter, shorter case).
## Add new calibers the same way.

static var _cache: Dictionary = {}

## Shorter cartridges that chamber in a longer one's gun.
const FITS := {".357 Magnum": [".38 Special"], ".44 Magnum": [".44 Special"]}


## Every load a gun of this calibre takes (its own, then the ones that fit it).
static func all_fitting(caliber: String) -> Array[AmmoType]:
	var out := all_for(caliber)
	for c: String in FITS.get(caliber, []):
		out.append_array(all_for(c))
	return out


## Does a round of `round_caliber` go in a gun (or cylinder) of `gun_caliber`?
static func fits(gun_caliber: String, round_caliber: String) -> bool:
	return round_caliber == gun_caliber or round_caliber in FITS.get(gun_caliber, [])


static func all_for(caliber: String) -> Array[AmmoType]:
	_ensure()
	var out: Array[AmmoType] = []
	for a: AmmoType in _cache.values():
		if a.caliber == caliber:
			out.append(a)
	out.sort_custom(func(x: AmmoType, y: AmmoType): return x.id < y.id)
	return out


static func get_ammo(id: String) -> AmmoType:
	_ensure()
	return _cache.get(id)


static func _ensure() -> void:
	if not _cache.is_empty():
		return
	var T := AmmoType.Construction

	# 1. Military ball. ~830-840 fps, 30"+ in gel, no expansion, ricochets readily.
	_add({id = "45_1_fmj230", display_name = "230gr FMJ (ball)", short_name = "FMJ",
		construction = T.FMJ, mass_grains = 230.0, muzzle_fps = 835.0, bc_g1 = 0.17,
		gel_unexpanded_in = 30.0, ricochet_factor = 1.0, hard_barrier_factor = 1.0,
		notes = "Round-nose full metal jacket. Deep, narrow wound; overpenetrates; best on hard barriers."})

	# 2. Bonded duty JHP (HST-class): 890 fps, G1 .19, ~12-13.5" / .87-.98" in gel,
	#    17.5" / .51" after steel (nose crushed shut), still expands after wallboard.
	_add({id = "45_2_jhp230", display_name = "230gr JHP (bonded)", short_name = "JHP",
		construction = T.JHP, mass_grains = 230.0, muzzle_fps = 890.0, bc_g1 = 0.19,
		expanded_in = 0.87, expand_min_fps = 700.0, gel_expanded_in = 13.0, gel_unexpanded_in = 17.5,
		clog_chance = 0.15, hard_barrier_factor = 1.2, ricochet_factor = 0.75,
		notes = "Modern bonded hollow point. Expands to ~.87\", stays in the target. Hard barriers crush it shut."})

	# 3. Light +P JHP (Gold Dot-class): ~1050 fps, ~15" / .72".
	_add({id = "45_3_jhp185p", display_name = "185gr JHP +P", short_name = "JHP+P",
		construction = T.JHP, mass_grains = 185.0, muzzle_fps = 1050.0, bc_g1 = 0.13, plus_p = true,
		expanded_in = 0.72, expand_min_fps = 800.0, gel_expanded_in = 15.0, gel_unexpanded_in = 19.0,
		clog_chance = 0.25, hard_barrier_factor = 1.5, ricochet_factor = 0.75,
		notes = "Fast, flat-shooting +P. More recoil, needs speed to open."})

	# 4. Solid copper HP (Barnes TAC-XP): 1000 fps, G1 .167, ~12-14.7" / .68-.81", 100% weight retention.
	_add({id = "45_4_cu185p", display_name = "185gr Solid Copper HP +P", short_name = "Cu HP",
		construction = T.SOLID_COPPER, mass_grains = 185.0, muzzle_fps = 1000.0, bc_g1 = 0.167, plus_p = true,
		expanded_in = 0.76, expand_min_fps = 750.0, gel_expanded_in = 13.9, gel_unexpanded_in = 22.0,
		clog_chance = 0.08, hard_barrier_factor = 1.1, ricochet_factor = 0.8,
		notes = "Monolithic copper: holds together through barriers, rarely plugs."})

	# 5. Lead semi-wadcutter target load: ~850 fps, blunt (low BC), cuts a full-caliber hole.
	_add({id = "45_5_lswc200", display_name = "200gr Lead SWC", short_name = "LSWC",
		construction = T.LEAD, mass_grains = 200.0, muzzle_fps = 850.0, bc_g1 = 0.10,
		gel_unexpanded_in = 24.0, hard_barrier_factor = 1.6, ricochet_factor = 0.7,
		notes = "Cheap practice load. Soft lead smears on hard targets; sharp shoulder cuts clean holes."})

	# 6. Frangible (copper-polymer): ~1100 fps, turns to dust on hard surfaces, shallow in gel.
	_add({id = "45_6_frang155", display_name = "155gr Frangible", short_name = "Frang",
		construction = T.FRANGIBLE, mass_grains = 155.0, muzzle_fps = 1100.0, bc_g1 = 0.09,
		expanded_in = 0.75, expand_min_fps = 300.0, gel_expanded_in = 8.0, gel_unexpanded_in = 10.0,
		disintegrates_on_hard = true, hard_barrier_factor = 1.0, ricochet_factor = 0.0,
		notes = "Breaks into powder on steel/masonry: no ricochets, no hard-barrier penetration."})


	# ---------------------------------------------------------------- 5.56x45mm NATO
	# Rifle bullets behave differently from pistol bullets: they go in nose-first
	# for 3-5" ("the neck"), then turn sideways. If they are still fast enough when
	# they turn, the jacket breaks at the cannelure and the bullet fragments - a
	# much bigger wound that stops sooner. Slow (long range, short barrel, through a
	# wall) and they just tumble. A thin arm or a grazing hit never gets past the
	# neck: a small "icepick" hole straight through. (Fackler/WDTL gel work.)

	# Fragmentation is decided by IMPACT velocity: above frag_min_fps it breaks up,
	# between split_min_fps and that it breaks in two (the core and jacket part),
	# below split_min_fps it only yaws. Distance to 2700 fps from a 14.5" barrel:
	# M193 ~95-100 m; M855 anywhere from ~45 to ~125 m depending on the source's
	# muzzle velocity and threshold. With the Army's M4 velocities and published BCs
	# the simulation gives M193 ~95 m, M855 ~75 m (then it splits out to ~165 m).
	# Accuracy: each load has its own dispersion (dispersion_moa, extreme spread),
	# combined with the gun's (WeaponDB moa) as sqrt(gun^2 + ammo^2), and a muzzle
	# velocity spread (vel_sd_fps) that opens groups vertically at range.

	# 7. M193 ball: 55gr FMJBT, 3240 fps / 20", ~2990 fps from an M4 (Army figure 2,986),
	#    G1 ~.243. Yaws at ~4.7" (12 cm), fragments above 2700 fps impact.
	_add({id = "556_1_m193", display_name = "M193 55gr ball", short_name = "M193", caliber = "5.56 NATO",
		construction = T.FMJ, mass_grains = 55.0, muzzle_fps = 3240.0, reference_barrel_in = 20.0, fps_per_inch = 46.2,
		dispersion_moa = 2.0, vel_sd_fps = 25.0, split_min_fps = 2500.0,
		bc_g1 = 0.243, diameter_in = 0.224, gel_unexpanded_in = 11.0, gel_nose_in = 90.0, hard_ref_in = 30.0,
		yaw_neck_in = 4.7, frag_min_fps = 2700.0, gel_frag_in = 8.0, frag_wound_ratio = 2.7, tumble_wound_ratio = 1.7,
		frag_retained = 0.55, hard_barrier_factor = 1.0, ricochet_factor = 1.1,
		notes = "Fast, light, fragments violently up close. Fragmentation range shrinks fast with a short barrel. Mild steel to ~1/4 in."})

	# 8. M855 / SS109 "green tip": 62gr with a 7gr steel penetrator, ~3100 fps / 20",
	#    2,887 fps from an M4 (Army figure), G1 ~.304. Yaws later (~5") and less predictably;
	#    fragments above 2700 fps impact, breaks in two down to 2500 fps (NDIA / Roberts).
	#    The off-centre steel core costs accuracy: ~3 MOA from a service M4.
	#    Steel tip punches 3.5 mm mild steel at 1300 m (the NATO spec plate).
	_add({id = "556_2_m855", display_name = "M855 62gr green tip", short_name = "M855", caliber = "5.56 NATO",
		construction = T.PENETRATOR, mass_grains = 62.0, muzzle_fps = 3100.0, reference_barrel_in = 20.0, fps_per_inch = 38.7,
		dispersion_moa = 3.0, vel_sd_fps = 30.0, split_min_fps = 2500.0,
		bc_g1 = 0.304, diameter_in = 0.224, gel_unexpanded_in = 13.0, gel_nose_in = 100.0, hard_ref_in = 36.0,
		yaw_neck_in = 5.0, frag_min_fps = 2700.0, gel_frag_in = 9.0, frag_wound_ratio = 2.3, tumble_wound_ratio = 1.6,
		frag_retained = 0.65, hard_barrier_factor = 0.65, ricochet_factor = 0.9,
		notes = "Steel penetrator: much better through steel and car bodies. Flies flatter. Inconsistent fragmentation."})

	# 9. M856 tracer: 63.7gr, ~3050 fps / 20", orange tip. Trace visible to ~800 m.
	#    Lead-light base full of tracer compound: tends to yaw and break up less, and
	#    groups about twice as big as ball.
	_add({id = "556_3_m856", display_name = "M856 63.7gr tracer", short_name = "M856", caliber = "5.56 NATO",
		construction = T.FMJ, mass_grains = 63.7, muzzle_fps = 3050.0, reference_barrel_in = 20.0, fps_per_inch = 35.0,
		dispersion_moa = 4.0, vel_sd_fps = 35.0, split_min_fps = 2550.0,
		bc_g1 = 0.29, diameter_in = 0.224, gel_unexpanded_in = 12.0, gel_nose_in = 90.0, hard_ref_in = 32.0,
		yaw_neck_in = 5.5, frag_min_fps = 2750.0, gel_frag_in = 9.0, frag_wound_ratio = 2.0, tumble_wound_ratio = 1.6,
		frag_retained = 0.7, hard_barrier_factor = 1.0, ricochet_factor = 1.0, tracer = true, tracer_range_m = 800.0,
		notes = "Glowing trail shows where your rounds go - and where you are. Burns out at ~800 m."})


	# ---------------------------------------------------------------- 12 gauge (2 3/4 in shells)
	# Box velocities are from a 30 in test barrel; shotshells lose about 9 fps per
	# inch shorter (an 18.5 in barrel: ~100 fps). Each pellet is simulated as its
	# own projectile: a lead ball with sphere drag (G1-equivalent BC ~.03), its own
	# gel penetration and wound. Gel figures are per pellet at box velocity, set so an
	# 18.5 in barrel gives the published FBI-protocol depths (00 buck ~15 in, #1 ~13,
	# #4 ~9-10, a 1 oz Foster slug ~15 in).
	# Patterns from a cylinder bore open about 1 in per yard (~95 MOA); a
	# tight-pattern wad holds about half that. Hardened lead balls flatten on hard
	# targets and skip off them easily.

	# 10. 00 buck, 9 pellets: .33 in, 53.8gr each, 1325 fps. ~15 in of gel per pellet from 18.5 in.
	_add({id = "12_1_00buck", display_name = "00 buck, 9 pellets", short_name = "00 Buck", caliber = "12 gauge",
		construction = T.LEAD, mass_grains = 53.8, diameter_in = 0.33, pellets = 9, pattern_moa = 95.0,
		muzzle_fps = 1325.0, reference_barrel_in = 30.0, fps_per_inch = 9.0, vel_sd_fps = 25.0, bc_g1 = 0.035,
		gel_unexpanded_in = 17.5, hard_barrier_factor = 1.6, ricochet_factor = 1.3, hull_color = Color(0.7, 0.1, 0.1),
		notes = "The classic: nine .33 in balls, each about a 9mm's worth. Opens about an inch per yard."})

	# 11. Reduced-recoil 00 buck, 8 pellets in a tight-pattern wad: 1145 fps, about half the spread.
	_add({id = "12_2_00rr", display_name = "Reduced-recoil 00 buck, 8 pellets", short_name = "00 RR", caliber = "12 gauge",
		construction = T.LEAD, mass_grains = 53.8, diameter_in = 0.33, pellets = 8, pattern_moa = 48.0,
		muzzle_fps = 1145.0, reference_barrel_in = 30.0, fps_per_inch = 8.0, vel_sd_fps = 20.0, bc_g1 = 0.035,
		gel_unexpanded_in = 16.0, hard_barrier_factor = 1.6, ricochet_factor = 1.3, hull_color = Color(0.15, 0.25, 0.55),
		notes = "Softer kick, and the wad keeps the pattern tight: about half an inch per yard. Duty load."})

	# 12. #1 buck, 16 pellets: .30 in, 40gr each, 1250 fps. ~13 in per pellet.
	_add({id = "12_3_1buck", display_name = "#1 buck, 16 pellets", short_name = "#1 Buck", caliber = "12 gauge",
		construction = T.LEAD, mass_grains = 40.0, diameter_in = 0.30, pellets = 16, pattern_moa = 100.0,
		muzzle_fps = 1250.0, reference_barrel_in = 30.0, fps_per_inch = 9.0, vel_sd_fps = 25.0, bc_g1 = 0.032,
		gel_unexpanded_in = 15.0, hard_barrier_factor = 1.6, ricochet_factor = 1.3, hull_color = Color(0.12, 0.42, 0.2),
		notes = "More, smaller balls: still about 12 in deep each, and more holes in the pattern."})

	# 13. #4 buck, 27 pellets: .24 in, 20.7gr each, 1325 fps. ~9.5 in per pellet (short of 12 in).
	_add({id = "12_4_4buck", display_name = "#4 buck, 27 pellets", short_name = "#4 Buck", caliber = "12 gauge",
		construction = T.LEAD, mass_grains = 20.7, diameter_in = 0.24, pellets = 27, pattern_moa = 105.0,
		muzzle_fps = 1325.0, reference_barrel_in = 30.0, fps_per_inch = 9.0, vel_sd_fps = 25.0, bc_g1 = 0.027,
		gel_unexpanded_in = 11.0, hard_barrier_factor = 1.7, ricochet_factor = 1.4, hull_color = Color(0.85, 0.65, 0.1),
		notes = "A cloud of small balls. Shallow on people and stopped by most walls: less risk next door."})

	# 14. 1 oz rifled (Foster) slug: 437.5gr, .715 in, 1560 fps, G1 ~.09. Flattens to ~.95 in,
	#     ~15 in of gel; about 4-5 in groups at 100 yd from a smoothbore with a bead.
	_add({id = "12_5_slug", display_name = "1 oz rifled slug", short_name = "Slug", caliber = "12 gauge",
		construction = T.LEAD, mass_grains = 437.5, diameter_in = 0.715, pellets = 1,
		muzzle_fps = 1560.0, reference_barrel_in = 30.0, fps_per_inch = 10.0, vel_sd_fps = 30.0, bc_g1 = 0.09, dispersion_moa = 4.5,
		expanded_in = 0.95, expand_min_fps = 900.0, gel_expanded_in = 17.5, gel_unexpanded_in = 24.0,
		hard_barrier_factor = 1.3, ricochet_factor = 0.8, hull_color = Color(0.1, 0.1, 0.1),
		notes = "One big soft lead slug: hits like a truck, goes through car doors and walls. Good to about 100 yd."})


	# ---------------------------------------------------------------- 9x19mm Parabellum
	# Pistol bullets (no yaw/fragment model): expansion and gel depth as for .45.
	# Reference barrel 4"; 9mm picks up ~25-30 fps per extra inch out to ~9" (BBTI's
	# barrel-length tests), so the MP5's 8.9" adds ~140 fps. 147gr stays subsonic
	# (~1,120 fps) even from the MP5 - quiet behind a suppressor.

	# 15. NATO ball (M882-class): 124gr FMJ, ~1,150 fps / 4", G1 ~.15, 24-28" in gel.
	_add({id = "9_1_fmj124", display_name = "124gr FMJ (NATO)", short_name = "FMJ", caliber = "9x19mm",
		construction = T.FMJ, mass_grains = 124.0, muzzle_fps = 1150.0, reference_barrel_in = 4.0, fps_per_inch = 28.0,
		bc_g1 = 0.15, diameter_in = 0.355, gel_unexpanded_in = 26.0, hard_barrier_factor = 1.0, ricochet_factor = 1.0, vel_sd_fps = 15.0,
		notes = "Round-nose ball. Deep and narrow, overpenetrates, the best of the 9s through hard cover."})

	# 16. Bonded +P duty JHP (Gold Dot-class): 124gr, ~1,220 fps / 4", .55-.62" / 12-14" in gel.
	_add({id = "9_2_jhp124p", display_name = "124gr JHP +P (bonded)", short_name = "JHP+P", caliber = "9x19mm",
		construction = T.JHP, mass_grains = 124.0, muzzle_fps = 1220.0, reference_barrel_in = 4.0, fps_per_inch = 28.0, plus_p = true,
		bc_g1 = 0.15, diameter_in = 0.355, expanded_in = 0.6, expand_min_fps = 850.0, gel_expanded_in = 13.5, gel_unexpanded_in = 22.0,
		clog_chance = 0.12, hard_barrier_factor = 1.2, ricochet_factor = 0.75, vel_sd_fps = 15.0,
		notes = "Police duty load. Opens to about .60 in and stays in the target; faster from a carbine barrel, opens harder."})

	# 17. 147gr subsonic JHP (HST-class): ~990 fps / 4", .62-.68" / 14-16" in gel, G1 ~.2.
	_add({id = "9_3_jhp147", display_name = "147gr JHP (subsonic)", short_name = "JHP 147", caliber = "9x19mm",
		construction = T.JHP, mass_grains = 147.0, muzzle_fps = 990.0, reference_barrel_in = 4.0, fps_per_inch = 24.0,
		bc_g1 = 0.2, diameter_in = 0.355, expanded_in = 0.65, expand_min_fps = 800.0, gel_expanded_in = 15.0, gel_unexpanded_in = 24.0,
		clog_chance = 0.12, hard_barrier_factor = 1.15, ricochet_factor = 0.75, vel_sd_fps = 12.0,
		notes = "Heavy and slow: stays below the speed of sound even from the MP5. Big hollow point, deep, soft recoil."})

	# 18. 115gr FMJ practice ball: ~1,180 fps / 4", G1 ~.125, ~24" in gel.
	_add({id = "9_4_fmj115", display_name = "115gr FMJ (range)", short_name = "FMJ 115", caliber = "9x19mm",
		construction = T.FMJ, mass_grains = 115.0, muzzle_fps = 1180.0, reference_barrel_in = 4.0, fps_per_inch = 28.0,
		bc_g1 = 0.125, diameter_in = 0.355, gel_unexpanded_in = 24.0, hard_barrier_factor = 1.0, ricochet_factor = 1.05, vel_sd_fps = 20.0,
		notes = "Cheap range ammunition. Like NATO ball, a little lighter and a little less consistent."})

	# 19. Frangible (copper-polymer): 100gr, ~1,250 fps / 4", turns to dust on steel, ~9-10" in gel.
	_add({id = "9_5_frang100", display_name = "100gr Frangible", short_name = "Frang", caliber = "9x19mm",
		construction = T.FRANGIBLE, mass_grains = 100.0, muzzle_fps = 1250.0, reference_barrel_in = 4.0, fps_per_inch = 28.0,
		bc_g1 = 0.09, diameter_in = 0.355, expanded_in = 0.45, expand_min_fps = 300.0, gel_expanded_in = 9.0, gel_unexpanded_in = 10.0,
		disintegrates_on_hard = true, hard_barrier_factor = 1.0, ricochet_factor = 0.0,
		notes = "Breaks into powder on steel and masonry: no ricochets in close quarters, no hard-cover penetration."})
	_add_308()
	_add_3006()
	_add_762x39()
	_add_792k()
	_add_792x57()
	_add_762x25()
	_add_357()
	_add_magnums()
	_add_pdw()


static func _add_357() -> void:
	var T := AmmoType.Construction
	# ---------------------------------------------------------------- .357 Magnum / .38 Special
	# From a 4" revolver barrel. The magnum picks up ~45-50 fps an inch out to 6" and
	# beyond (BBTI), so a 6" Python adds ~100 fps; the .38 gains less (~20-25).
	# Same .357 in bullet; the .38's case is 1/8 in shorter, so it chambers in a .357.

	# 125gr JHP: the classic magnum duty load. ~1,450 fps / 4", .65-.70 in, 12-13 in of gel.
	_add({id = "357_1_jhp125", display_name = ".357 Mag 125gr JHP", short_name = "357 JHP", caliber = ".357 Magnum",
		construction = T.JHP, mass_grains = 125.0, muzzle_fps = 1450.0, reference_barrel_in = 4.0, fps_per_inch = 48.0,
		bc_g1 = 0.13, diameter_in = 0.357, expanded_in = 0.68, expand_min_fps = 900.0, gel_expanded_in = 12.5, gel_unexpanded_in = 20.0,
		clog_chance = 0.1, hard_barrier_factor = 1.2, ricochet_factor = 0.75, vel_sd_fps = 20.0,
		notes = "Fast and violent: opens wide and fast. Loud, a big flash, a stout kick."})
	# 158gr JSP: heavier, deeper, opens less. ~1,235 fps / 4", .55 in, 15-17 in.
	_add({id = "357_2_jsp158", display_name = ".357 Mag 158gr JSP", short_name = "357 JSP", caliber = ".357 Magnum",
		construction = T.JHP, mass_grains = 158.0, muzzle_fps = 1235.0, reference_barrel_in = 4.0, fps_per_inch = 45.0,
		bc_g1 = 0.2, diameter_in = 0.357, expanded_in = 0.55, expand_min_fps = 1000.0, gel_expanded_in = 16.0, gel_unexpanded_in = 24.0,
		hard_barrier_factor = 1.05, ricochet_factor = 0.85, vel_sd_fps = 18.0,
		notes = "Soft point: mushrooms less than a hollow point but goes deeper and through cover. Hunting load."})
	# 158gr FMJ flat nose (range): ~1,235 fps, no expansion, deep.
	_add({id = "357_3_fmj158", display_name = ".357 Mag 158gr FMJ", short_name = "357 FMJ", caliber = ".357 Magnum",
		construction = T.FMJ, mass_grains = 158.0, muzzle_fps = 1235.0, reference_barrel_in = 4.0, fps_per_inch = 45.0,
		bc_g1 = 0.18, diameter_in = 0.357, gel_unexpanded_in = 28.0, hard_barrier_factor = 0.95, ricochet_factor = 1.0, vel_sd_fps = 20.0,
		notes = "Flat-nosed ball: no expansion, the deepest of the magnums through people and walls."})
	# .38 Special 158gr LRN ("police service"): ~755 fps / 4", round-nose lead, ~18 in.
	_add({id = "38_1_lrn158", display_name = ".38 Spl 158gr LRN", short_name = "38 LRN", caliber = ".38 Special",
		construction = T.LEAD, mass_grains = 158.0, muzzle_fps = 755.0, reference_barrel_in = 4.0, fps_per_inch = 22.0,
		bc_g1 = 0.15, diameter_in = 0.357, gel_unexpanded_in = 18.0, hard_barrier_factor = 1.5, ricochet_factor = 1.2, vel_sd_fps = 15.0,
		notes = "The old police service round: soft lead, round nose, mild. Fits the .357's cylinder."})
	# .38 Special +P 125gr JHP: ~945 fps / 4", .55 in when it opens, ~12 in.
	_add({id = "38_2_jhp125p", display_name = ".38 Spl +P 125gr JHP", short_name = "38 JHP+P", caliber = ".38 Special",
		construction = T.JHP, mass_grains = 125.0, muzzle_fps = 945.0, reference_barrel_in = 4.0, fps_per_inch = 22.0, plus_p = true,
		bc_g1 = 0.13, diameter_in = 0.357, expanded_in = 0.55, expand_min_fps = 850.0, gel_expanded_in = 12.0, gel_unexpanded_in = 17.0,
		clog_chance = 0.15, hard_barrier_factor = 1.25, ricochet_factor = 0.75, vel_sd_fps = 15.0,
		notes = "A hotter .38 hollow point: opens when it's fast enough, kicks a little harder. Fits the .357."})
	# .38 Special 148gr wadcutter: ~700 fps, target load, a full-diameter flat front; ~14 in.
	_add({id = "38_3_wc148", display_name = ".38 Spl 148gr wadcutter", short_name = "38 WC", caliber = ".38 Special",
		construction = T.LEAD, mass_grains = 148.0, muzzle_fps = 700.0, reference_barrel_in = 4.0, fps_per_inch = 20.0,
		bc_g1 = 0.06, diameter_in = 0.357, gel_unexpanded_in = 14.0, hard_barrier_factor = 1.6, ricochet_factor = 0.7, vel_sd_fps = 12.0,
		dispersion_moa = 1.5, notes = "Target ammunition: slow, gentle, very accurate, punches clean round holes. Fits the .357."})


static func _add_magnums() -> void:
	var T := AmmoType.Construction
	# ---------------------------------------------------------------- .44 Magnum / .44 Special
	# From a 4" revolver barrel; the magnum gains ~45 fps an inch, so the Model 29's 6.5"
	# gives about 1,340 fps with 240 grains: twice the energy of a .45. Same .429 in bullet;
	# the Special's case is 1/8 in shorter, so it chambers in a magnum.

	# 240gr JHP: the standard. ~1,230 fps / 4", opens to .70-.75 in, 15-17 in of gel.
	_add({id = "44_1_jhp240", display_name = ".44 Mag 240gr JHP", short_name = "44 JHP", caliber = ".44 Magnum",
		construction = T.JHP, mass_grains = 240.0, muzzle_fps = 1230.0, reference_barrel_in = 4.0, fps_per_inch = 45.0,
		bc_g1 = 0.17, diameter_in = 0.429, expanded_in = 0.72, expand_min_fps = 950.0, gel_expanded_in = 16.0, gel_unexpanded_in = 30.0,
		clog_chance = 0.1, hard_barrier_factor = 1.15, ricochet_factor = 0.75, vel_sd_fps = 22.0,
		notes = "The most powerful handgun load here but one: opens wide, goes deep. A heavy kick and a long flash."})
	# 240gr JSP: a soft point for deer and car doors. Opens to ~.60 in, 20 in and more.
	_add({id = "44_2_jsp240", display_name = ".44 Mag 240gr JSP", short_name = "44 JSP", caliber = ".44 Magnum",
		construction = T.JHP, mass_grains = 240.0, muzzle_fps = 1230.0, reference_barrel_in = 4.0, fps_per_inch = 45.0,
		bc_g1 = 0.19, diameter_in = 0.429, expanded_in = 0.6, expand_min_fps = 1050.0, gel_expanded_in = 21.0, gel_unexpanded_in = 32.0,
		hard_barrier_factor = 1.0, ricochet_factor = 0.85, vel_sd_fps = 20.0,
		notes = "Soft point: mushrooms less than the hollow point and keeps going, through people and through cover."})
	# .44 Special 246gr LRN: the old mild load, ~755 fps / 4".
	_add({id = "44s_1_lrn246", display_name = ".44 Spl 246gr LRN", short_name = "44S LRN", caliber = ".44 Special",
		construction = T.LEAD, mass_grains = 246.0, muzzle_fps = 755.0, reference_barrel_in = 4.0, fps_per_inch = 20.0,
		bc_g1 = 0.15, diameter_in = 0.429, gel_unexpanded_in = 20.0, hard_barrier_factor = 1.5, ricochet_factor = 1.2, vel_sd_fps = 15.0,
		notes = "A big, slow, soft lead bullet: an easy push instead of a magnum's slap. Fits the .44 Magnum's cylinder."})
	# .44 Special 200gr JHP: ~870 fps / 4", opens to ~.65 in when it's going fast enough, ~13 in.
	_add({id = "44s_2_jhp200", display_name = ".44 Spl 200gr JHP", short_name = "44S JHP", caliber = ".44 Special",
		construction = T.JHP, mass_grains = 200.0, muzzle_fps = 870.0, reference_barrel_in = 4.0, fps_per_inch = 22.0,
		bc_g1 = 0.13, diameter_in = 0.429, expanded_in = 0.65, expand_min_fps = 780.0, gel_expanded_in = 13.0, gel_unexpanded_in = 19.0,
		clog_chance = 0.15, hard_barrier_factor = 1.3, ricochet_factor = 0.75, vel_sd_fps = 15.0,
		notes = "A defensive .44 Special: a wide hollow point at modest speed. Fits the .44 Magnum."})

	# ---------------------------------------------------------------- .50 Action Express
	# From the Desert Eagle's 6" barrel (a gas-operated auto: no cylinder gap). Half an inch
	# across, 300 grains, about 1,450 ft-lb: a third more than the .44 from a revolver.

	# 300gr JHP (XTP-class): 1,475 fps / 6", opens to ~.78 in, 16-18 in of gel.
	_add({id = "50_1_jhp300", display_name = ".50 AE 300gr JHP", short_name = "50 JHP", caliber = ".50 AE",
		construction = T.JHP, mass_grains = 300.0, muzzle_fps = 1475.0, reference_barrel_in = 6.0, fps_per_inch = 30.0,
		bc_g1 = 0.12, diameter_in = 0.5, expanded_in = 0.78, expand_min_fps = 1000.0, gel_expanded_in = 17.0, gel_unexpanded_in = 32.0,
		clog_chance = 0.1, hard_barrier_factor = 1.1, ricochet_factor = 0.75, vel_sd_fps = 22.0,
		notes = "Half an inch of hollow point at rifle-ish energy. Deafening, a fireball, and the gun comes back at you."})
	# 325gr JSP: 1,400 fps / 6", a bonded soft point: ~.66 in, well past 20 in.
	_add({id = "50_2_jsp325", display_name = ".50 AE 325gr JSP", short_name = "50 JSP", caliber = ".50 AE",
		construction = T.JHP, mass_grains = 325.0, muzzle_fps = 1400.0, reference_barrel_in = 6.0, fps_per_inch = 28.0,
		bc_g1 = 0.15, diameter_in = 0.5, expanded_in = 0.66, expand_min_fps = 1100.0, gel_expanded_in = 23.0, gel_unexpanded_in = 34.0,
		hard_barrier_factor = 0.95, ricochet_factor = 0.85, vel_sd_fps = 20.0,
		notes = "Heavier and harder: opens less, drives deeper, shrugs off car doors and block walls better than any pistol round."})


static func _add_pdw() -> void:
	var T := AmmoType.Construction
	# ---------------------------------------------------------------- 5.7x28mm
	# From the P90's 10.4" barrel. A small-bore bottlenecked round: light bullets at
	# 2,000-2,350 fps that tumble early instead of expanding. Light recoil, flat to 150 m.

	# SS190: 31gr, steel penetrator over an aluminium core, 2,350 fps (716 m/s) from the P90.
	# Yaws within 2 in and goes 11-13 in base-first; through soft armour and helmets.
	_add({id = "57_1_ss190", display_name = "SS190 31gr AP", short_name = "57 SS190", caliber = "5.7x28mm",
		construction = T.PENETRATOR, mass_grains = 31.0, muzzle_fps = 2350.0, reference_barrel_in = 10.4, fps_per_inch = 38.0,
		dispersion_moa = 2.5, vel_sd_fps = 25.0,
		bc_g1 = 0.14, diameter_in = 0.224, gel_unexpanded_in = 12.0, gel_nose_in = 40.0, hard_ref_in = 18.0,
		yaw_neck_in = 2.0, tumble_wound_ratio = 1.6, hard_barrier_factor = 0.6, ricochet_factor = 0.9,
		notes = "The duty load: a steel tip at 2,350 fps. Goes through soft armour, tumbles in the target. Light kick."})
	# SS197SR: 40gr polymer-tipped (V-Max), ~2,030 fps from the P90. Breaks up: 10-11 in.
	_add({id = "57_2_ss197", display_name = "SS197SR 40gr V-Max", short_name = "57 SS197", caliber = "5.7x28mm",
		construction = T.JHP, mass_grains = 40.0, muzzle_fps = 2030.0, reference_barrel_in = 10.4, fps_per_inch = 32.0,
		dispersion_moa = 2.0, vel_sd_fps = 22.0,
		bc_g1 = 0.2, diameter_in = 0.224, expanded_in = 0.4, expand_min_fps = 1400.0, gel_expanded_in = 10.5, gel_unexpanded_in = 15.0,
		hard_barrier_factor = 1.4, ricochet_factor = 0.6,
		notes = "The sporting load: a blue plastic tip over lead. Comes apart in the target; poor against armour and hard cover."})

	# ---------------------------------------------------------------- 4.6x30mm
	# From the MP7's 7.1" barrel. Smaller still: a 31 grain bullet at 2,360 fps.

	# DM11 Penetrator: 31gr (2.0 g) copper-plated steel, 2,360 fps (720 m/s). Through the
	# CRISAT plate (titanium and Kevlar) at 200 m; yaws early, ~11 in of gel.
	_add({id = "46_1_dm11", display_name = "DM11 31gr steel", short_name = "46 DM11", caliber = "4.6x30mm",
		construction = T.PENETRATOR, mass_grains = 31.0, muzzle_fps = 2360.0, reference_barrel_in = 7.1, fps_per_inch = 45.0,
		dispersion_moa = 2.5, vel_sd_fps = 25.0,
		bc_g1 = 0.14, diameter_in = 0.183, gel_unexpanded_in = 11.0, gel_nose_in = 38.0, hard_ref_in = 18.0,
		yaw_neck_in = 2.0, tumble_wound_ratio = 1.7, hard_barrier_factor = 0.55, ricochet_factor = 0.9,
		notes = "A solid steel bullet: the armour load. A needle of a hole unless it tumbles, which it usually does."})
	# Action: 31gr solid copper hollow point, ~2,300 fps. Opens to about .30 in, ~11 in.
	_add({id = "46_2_action", display_name = "Action 31gr copper HP", short_name = "46 Action", caliber = "4.6x30mm",
		construction = T.SOLID_COPPER, mass_grains = 31.0, muzzle_fps = 2300.0, reference_barrel_in = 7.1, fps_per_inch = 45.0,
		dispersion_moa = 2.0, vel_sd_fps = 22.0,
		bc_g1 = 0.13, diameter_in = 0.183, expanded_in = 0.3, expand_min_fps = 1500.0, gel_expanded_in = 11.0, gel_unexpanded_in = 15.0,
		hard_barrier_factor = 1.1, ricochet_factor = 0.7,
		notes = "The police load: solid copper, opens up and stays in the target. Weaker than the steel one against armour."})
	# Ball: 40gr (2.6 g) FMJ at ~2,000 fps (620 m/s): the training round.
	_add({id = "46_3_fmj40", display_name = "40gr FMJ (ball)", short_name = "46 FMJ", caliber = "4.6x30mm",
		construction = T.FMJ, mass_grains = 40.0, muzzle_fps = 2000.0, reference_barrel_in = 7.1, fps_per_inch = 40.0,
		dispersion_moa = 2.5, vel_sd_fps = 25.0,
		bc_g1 = 0.17, diameter_in = 0.183, gel_unexpanded_in = 13.0, gel_nose_in = 36.0, hard_ref_in = 14.0,
		yaw_neck_in = 2.5, tumble_wound_ratio = 1.5, hard_barrier_factor = 0.9, ricochet_factor = 1.0,
		notes = "Plain ball: heavier and slower than the steel load, cheap, less through armour."})


static func _add_308() -> void:
	var T := AmmoType.Construction
	# .308 Winchester / 7.62x51mm NATO. Velocities from a 24" barrel, ~25 fps per inch
	# (a 20" Remington 700 SPS Tactical gives ~100 fps less). Big, heavy rifle bullets:
	# they yaw later than 5.56 (6-7 in for ball) and keep their speed to long range.
	# 1. M80 ball: 147gr FMJBT, ~2,800 fps / 24" (2,750 from the M14's 22"), G1 ~.40.
	#    Yaws at ~6.3 in (16 cm, Fackler); breaks at the cannelure when fast up close.
	_add({id = "308_1_m80", display_name = "M80 147gr ball", short_name = "M80", caliber = ".308 Win",
		construction = T.FMJ, mass_grains = 147.0, muzzle_fps = 2800.0, reference_barrel_in = 24.0, fps_per_inch = 25.0,
		dispersion_moa = 2.5, vel_sd_fps = 25.0, split_min_fps = 2300.0,
		bc_g1 = 0.40, diameter_in = 0.308, gel_unexpanded_in = 24.0, gel_nose_in = 110.0, hard_ref_in = 46.0,
		yaw_neck_in = 6.3, frag_min_fps = 2600.0, gel_frag_in = 12.0, frag_wound_ratio = 2.4, tumble_wound_ratio = 1.8,
		frag_retained = 0.6, hard_barrier_factor = 0.95, ricochet_factor = 1.0,
		notes = "Military ball. Hits hard and goes deep; through car doors and most walls. About 2.5 MOA."})
	# 2. M118LR: 175gr Sierra MatchKing HPBT, ~2,650 fps / 24", G1 .505. The US sniper load:
	#    flat, wind-bucking, about 1 MOA. Open-tip match bullet: yaws ~5-6 in, often breaks up.
	_add({id = "308_2_m118lr", display_name = "M118LR 175gr match", short_name = "M118LR", caliber = ".308 Win",
		construction = T.FMJ, mass_grains = 175.0, muzzle_fps = 2650.0, reference_barrel_in = 24.0, fps_per_inch = 24.0,
		dispersion_moa = 0.9, vel_sd_fps = 10.0, split_min_fps = 2000.0,
		bc_g1 = 0.505, diameter_in = 0.308, gel_unexpanded_in = 26.0, gel_nose_in = 115.0, hard_ref_in = 44.0,
		yaw_neck_in = 5.5, frag_min_fps = 2300.0, gel_frag_in = 13.0, frag_wound_ratio = 2.3, tumble_wound_ratio = 1.8,
		frag_retained = 0.65, hard_barrier_factor = 1.05, ricochet_factor = 0.95,
		notes = "Long-range match load: the flattest and most accurate (~0.9 MOA), least moved by wind."})
	# 3. 168gr match HPBT (Federal Gold Medal Match class): ~2,650 fps / 24", G1 .462.
	_add({id = "308_3_168smk", display_name = "168gr match HPBT", short_name = "168 SMK", caliber = ".308 Win",
		construction = T.FMJ, mass_grains = 168.0, muzzle_fps = 2650.0, reference_barrel_in = 24.0, fps_per_inch = 24.0,
		dispersion_moa = 1.0, vel_sd_fps = 12.0, split_min_fps = 2000.0,
		bc_g1 = 0.462, diameter_in = 0.308, gel_unexpanded_in = 22.0, gel_nose_in = 105.0, hard_ref_in = 42.0,
		yaw_neck_in = 4.0, frag_min_fps = 2300.0, gel_frag_in = 11.0, frag_wound_ratio = 2.5, tumble_wound_ratio = 1.8,
		frag_retained = 0.6, hard_barrier_factor = 1.05, ricochet_factor = 0.95,
		notes = "Police sniper favourite: about 1 MOA, yaws early and breaks up, so it stops sooner."})
	# 4. 150gr soft point (hunting): ~2,820 fps / 24", G1 ~.31. Expands to ~.6 in, ~18 in deep.
	_add({id = "308_4_sp150", display_name = "150gr soft point", short_name = "SP 150", caliber = ".308 Win",
		construction = T.JHP, mass_grains = 150.0, muzzle_fps = 2820.0, reference_barrel_in = 24.0, fps_per_inch = 25.0,
		dispersion_moa = 1.8, vel_sd_fps = 20.0, bc_g1 = 0.314, diameter_in = 0.308,
		expanded_in = 0.6, expand_min_fps = 1800.0, gel_expanded_in = 18.0, gel_unexpanded_in = 26.0,
		hard_barrier_factor = 1.3, ricochet_factor = 0.8,
		notes = "Hunting load: mushrooms to about .6 in and stays in the target. Soft lead nose: poor through steel."})
	# 5. M61 AP: 150.5gr with a hardened steel core, ~2,750 fps / 22" (~2,800 / 24"), black tip.
	#    Specified to hole 7 mm of armour plate at 500 m; breaks up little in tissue.
	_add({id = "308_5_m61ap", display_name = "M61 150gr AP", short_name = "M61 AP", caliber = ".308 Win",
		construction = T.PENETRATOR, mass_grains = 150.5, muzzle_fps = 2800.0, reference_barrel_in = 24.0, fps_per_inch = 25.0,
		dispersion_moa = 2.5, vel_sd_fps = 25.0, split_min_fps = 0.0,
		bc_g1 = 0.39, diameter_in = 0.308, gel_unexpanded_in = 28.0, gel_nose_in = 120.0, hard_ref_in = 70.0,
		yaw_neck_in = 7.0, frag_min_fps = 0.0, tumble_wound_ratio = 1.7,
		hard_barrier_factor = 0.45, ricochet_factor = 0.85,
		notes = "Armour-piercing, black tip: a hardened steel core punches through steel plate, cars and masonry."})


static func _add_3006() -> void:
	var T := AmmoType.Construction
	# .30-06 Springfield (the M1 Garand's round). Velocities from a 24" barrel (the
	# Garand's), ~25 fps per inch. The same .308 in bullets as the .308 Win, a longer case
	# (63.3 mm) and a little more powder: heavier bullets at the same speed.
	# 1. M2 ball: 152gr flat-base FMJ, ~2,805 fps / 24", G1 ~.39. A thick jacket: yaws
	#    at ~7 in and breaks up less than M80.
	_add({id = "3006_1_m2ball", display_name = "M2 152gr ball", short_name = "M2", caliber = ".30-06",
		construction = T.FMJ, mass_grains = 152.0, muzzle_fps = 2805.0, reference_barrel_in = 24.0, fps_per_inch = 25.0,
		dispersion_moa = 2.5, vel_sd_fps = 25.0, split_min_fps = 2400.0,
		bc_g1 = 0.39, diameter_in = 0.308, gel_unexpanded_in = 26.0, gel_nose_in = 115.0, hard_ref_in = 48.0,
		yaw_neck_in = 7.0, frag_min_fps = 2700.0, gel_frag_in = 12.0, frag_wound_ratio = 2.0, tumble_wound_ratio = 1.8,
		frag_retained = 0.75, hard_barrier_factor = 0.95, ricochet_factor = 1.0,
		notes = "WWII and Korea US ball, the Garand's issue load. Goes deep and through most cover. About 2.5 MOA."})
	# 2. M2 AP: 165.7gr with a hardened steel core, ~2,740 fps / 24", black tip. Made to
	#    hole 0.42 in of armour plate at 100 yd.
	_add({id = "3006_2_m2ap", display_name = "M2 166gr AP", short_name = "M2 AP", caliber = ".30-06",
		construction = T.PENETRATOR, mass_grains = 165.7, muzzle_fps = 2740.0, reference_barrel_in = 24.0, fps_per_inch = 25.0,
		dispersion_moa = 2.5, vel_sd_fps = 25.0, split_min_fps = 0.0,
		bc_g1 = 0.41, diameter_in = 0.308, gel_unexpanded_in = 30.0, gel_nose_in = 125.0, hard_ref_in = 75.0,
		yaw_neck_in = 7.5, frag_min_fps = 0.0, tumble_wound_ratio = 1.7,
		hard_barrier_factor = 0.4, ricochet_factor = 0.85,
		notes = "Armour-piercing, black tip: a hardened steel core punches through steel plate, cars and masonry."})
	# 3. M72 match: 173gr FMJ boat-tail, ~2,640 fps / 24", G1 ~.48. The National Match load.
	_add({id = "3006_3_m72", display_name = "M72 173gr match", short_name = "M72", caliber = ".30-06",
		construction = T.FMJ, mass_grains = 173.0, muzzle_fps = 2640.0, reference_barrel_in = 24.0, fps_per_inch = 24.0,
		dispersion_moa = 1.3, vel_sd_fps = 12.0, split_min_fps = 2400.0,
		bc_g1 = 0.48, diameter_in = 0.308, gel_unexpanded_in = 27.0, gel_nose_in = 118.0, hard_ref_in = 47.0,
		yaw_neck_in = 6.5, frag_min_fps = 2700.0, gel_frag_in = 12.0, frag_wound_ratio = 2.0, tumble_wound_ratio = 1.8,
		frag_retained = 0.75, hard_barrier_factor = 1.0, ricochet_factor = 0.95,
		notes = "Match ball for the Garand: heavier and slipperier than M2, about 1.3 MOA, less wind drift far out."})
	# 4. 150gr soft point (hunting): ~2,910 fps / 24", G1 ~.31. Expands to ~.62 in.
	_add({id = "3006_4_sp150", display_name = "150gr soft point", short_name = "SP 150", caliber = ".30-06",
		construction = T.JHP, mass_grains = 150.0, muzzle_fps = 2910.0, reference_barrel_in = 24.0, fps_per_inch = 25.0,
		dispersion_moa = 1.8, vel_sd_fps = 20.0, bc_g1 = 0.314, diameter_in = 0.308,
		expanded_in = 0.62, expand_min_fps = 1800.0, gel_expanded_in = 19.0, gel_unexpanded_in = 28.0,
		hard_barrier_factor = 1.3, ricochet_factor = 0.8,
		notes = "Deer load: fast and flat, mushrooms to about .6 in and stays in the target. Poor through steel."})
	# 5. 180gr soft point: ~2,700 fps / 24", G1 ~.38. Expands to ~.68 in, goes deeper.
	_add({id = "3006_5_sp180", display_name = "180gr soft point", short_name = "SP 180", caliber = ".30-06",
		construction = T.JHP, mass_grains = 180.0, muzzle_fps = 2700.0, reference_barrel_in = 24.0, fps_per_inch = 24.0,
		dispersion_moa = 1.8, vel_sd_fps = 20.0, bc_g1 = 0.38, diameter_in = 0.308,
		expanded_in = 0.68, expand_min_fps = 1700.0, gel_expanded_in = 23.0, gel_unexpanded_in = 30.0,
		hard_barrier_factor = 1.2, ricochet_factor = 0.8,
		notes = "Elk and bear load: a heavy bullet that opens wide and still goes deep."})


static func _add_792k() -> void:
	var T := AmmoType.Construction
	# 7.92x33mm Kurz, the StG 44's "short" round: the 7.92 Mauser's bullet size in a 33 mm
	# case. Velocities from the StG 44's 16.5 in barrel, ~20 fps per inch either way.
	# 1. Pistolpatrone 43 m.E.: 124gr (8.1 g) FMJ with a mild steel core, 2,250 fps (685 m/s).
	#    Lacquered steel case. Like the Soviet M43, it stays nose-first a long way in tissue.
	_add({id = "792k_1_pp43", display_name = "PP43 m.E. 124gr ball", short_name = "PP43", caliber = "7.92x33 Kurz",
		construction = T.FMJ, mass_grains = 124.0, muzzle_fps = 2250.0, reference_barrel_in = 16.5, fps_per_inch = 20.0,
		dispersion_moa = 3.5, vel_sd_fps = 30.0, bc_g1 = 0.29, diameter_in = 0.323,
		gel_unexpanded_in = 24.0, gel_nose_in = 80.0, hard_ref_in = 38.0,
		yaw_neck_in = 8.0, tumble_wound_ratio = 1.9, hard_barrier_factor = 0.85, ricochet_factor = 1.0,
		notes = "Wartime German ball, mild steel core, lacquered steel case. Goes deep and through a lot of cover, but stays nose-first for 8 in of tissue."})
	# 2. Modern 124gr FMJ (PPU class): lead core, brass case, ~2,280 fps. Yaws sooner (~5.5 in).
	_add({id = "792k_2_fmj124", display_name = "124gr FMJ", short_name = "FMJ 124", caliber = "7.92x33 Kurz",
		construction = T.FMJ, mass_grains = 124.0, muzzle_fps = 2280.0, reference_barrel_in = 16.5, fps_per_inch = 20.0,
		dispersion_moa = 3.0, vel_sd_fps = 25.0, bc_g1 = 0.28, diameter_in = 0.323,
		gel_unexpanded_in = 22.0, gel_nose_in = 75.0, hard_ref_in = 34.0,
		yaw_neck_in = 5.5, tumble_wound_ratio = 1.9, hard_barrier_factor = 1.0, ricochet_factor = 1.0,
		notes = "Today's commercial ball: a lead core, so it yaws sooner than the wartime round and wounds bigger early. Less through steel."})
	# 3. 125gr soft point (hunting): ~2,250 fps, expands to ~.55 in, ~16 in deep.
	_add({id = "792k_3_sp125", display_name = "125gr soft point", short_name = "SP 125", caliber = "7.92x33 Kurz",
		construction = T.JHP, mass_grains = 125.0, muzzle_fps = 2250.0, reference_barrel_in = 16.5, fps_per_inch = 20.0,
		dispersion_moa = 2.5, vel_sd_fps = 20.0, bc_g1 = 0.27, diameter_in = 0.323,
		expanded_in = 0.55, expand_min_fps = 1700.0, gel_expanded_in = 16.0, gel_unexpanded_in = 22.0,
		hard_barrier_factor = 1.3, ricochet_factor = 0.8,
		notes = "Hunting load: mushrooms to about .55 in and stays in the target. Poor through steel."})


static func _add_792x57() -> void:
	var T := AmmoType.Construction
	# 7.92x57mm Mauser (8mm Mauser), the Kar98k's and the MG 42's round. Velocities from
	# the Kar98k's 600 mm (23.6 in) barrel, ~25 fps per inch either way.
	# 1. s.S. Patrone: the 198gr (12.8 g) heavy boat-tail ball, 2,480 fps (755 m/s), G1 ~.57.
	#    Made for the machine guns' long range; long and heavy, it stays nose-first a while.
	_add({id = "792_1_ss", display_name = "s.S. 198gr ball", short_name = "sS", caliber = "7.92x57 Mauser",
		construction = T.FMJ, mass_grains = 198.0, muzzle_fps = 2480.0, reference_barrel_in = 23.6, fps_per_inch = 25.0,
		dispersion_moa = 2.5, vel_sd_fps = 25.0, split_min_fps = 2400.0,
		bc_g1 = 0.57, diameter_in = 0.323, gel_unexpanded_in = 28.0, gel_nose_in = 130.0, hard_ref_in = 50.0,
		yaw_neck_in = 8.0, frag_min_fps = 2700.0, gel_frag_in = 12.0, frag_wound_ratio = 2.0, tumble_wound_ratio = 1.8,
		frag_retained = 0.75, hard_barrier_factor = 0.9, ricochet_factor = 1.0,
		notes = "The Wehrmacht's ball from 1934: a heavy boat-tail made for the machine guns, flat and steady a long way out. Goes deep and through a lot of cover. About 2.5 MOA."})
	# 2. S.m.K. (Spitzgeschoss mit Kern): 178gr (11.55 g) with a hardened steel core,
	#    2,575 fps (785 m/s). Holed about 12 mm of armour plate at 100 m.
	_add({id = "792_2_smk", display_name = "S.m.K. 178gr steel core", short_name = "SmK", caliber = "7.92x57 Mauser",
		construction = T.PENETRATOR, mass_grains = 178.0, muzzle_fps = 2575.0, reference_barrel_in = 23.6, fps_per_inch = 25.0,
		dispersion_moa = 2.8, vel_sd_fps = 25.0, split_min_fps = 0.0,
		bc_g1 = 0.48, diameter_in = 0.323, gel_unexpanded_in = 30.0, gel_nose_in = 125.0, hard_ref_in = 72.0,
		yaw_neck_in = 7.5, frag_min_fps = 0.0, tumble_wound_ratio = 1.7,
		hard_barrier_factor = 0.45, ricochet_factor = 0.85,
		notes = "Steel-core armour piercing (black primer ring): punches through steel plate, cars and brick."})
	# 3. 196gr soft point (Sellier & Bellot, PPU): ~2,500 fps / 23.6 in, G1 ~.34, opens to ~.65 in.
	_add({id = "792_3_sp196", display_name = "196gr soft point", short_name = "SP 196", caliber = "7.92x57 Mauser",
		construction = T.JHP, mass_grains = 196.0, muzzle_fps = 2500.0, reference_barrel_in = 23.6, fps_per_inch = 25.0,
		dispersion_moa = 1.8, vel_sd_fps = 20.0, bc_g1 = 0.34, diameter_in = 0.323,
		expanded_in = 0.65, expand_min_fps = 1700.0, gel_expanded_in = 21.0, gel_unexpanded_in = 30.0,
		hard_barrier_factor = 1.2, ricochet_factor = 0.8,
		notes = "Hunting load: a heavy soft point that opens wide and still goes deep. Poor through steel."})


static func _add_762x25() -> void:
	var T := AmmoType.Construction
	# 7.62x25mm Tokarev, the PPSh-41's (and the TT-33's) round: a light .30 bullet in a
	# bottlenecked pistol case, very fast for a handgun round. Velocities from the PPSh's
	# 10.5 in barrel, ~15 fps per inch either way (about 1,450 fps from a 4.6 in TT-33).
	# 1. 57-N-134S "Pst": 85gr (5.5 g) FMJ over a mild steel core, ~1,650 fps (500 m/s).
	#    The steel core goes through soft body armour (Armor.threat: 1 for it); plates stop it.
	_add({id = "762t_1_pst", display_name = "Pst 85gr steel core", short_name = "Pst", caliber = "7.62x25 Tokarev",
		construction = T.PENETRATOR, mass_grains = 85.0, muzzle_fps = 1650.0, reference_barrel_in = 10.5, fps_per_inch = 15.0,
		dispersion_moa = 4.0, vel_sd_fps = 25.0, bc_g1 = 0.17, diameter_in = 0.309,
		gel_unexpanded_in = 24.0, hard_barrier_factor = 0.6, ricochet_factor = 1.0,
		notes = "Soviet steel-core ball, lacquered steel case. Fast and narrow: through soft body armour and a car door, a small wound."})
	# 2. Type P (surplus, lead core): 86gr FMJ, ~1,640 fps. Stopped by IIIA.
	_add({id = "762t_2_fmj86", display_name = "Type P 86gr ball", short_name = "FMJ 86", caliber = "7.62x25 Tokarev",
		construction = T.FMJ, mass_grains = 86.0, muzzle_fps = 1640.0, reference_barrel_in = 10.5, fps_per_inch = 15.0,
		dispersion_moa = 3.5, vel_sd_fps = 25.0, bc_g1 = 0.17, diameter_in = 0.309,
		gel_unexpanded_in = 22.0, hard_barrier_factor = 0.9, ricochet_factor = 1.0,
		notes = "Surplus lead-core ball. As fast as the steel core but soft armour stops it; deep, narrow, overpenetrates."})
	# 3. 85gr JHP (commercial): ~1,700 fps, opens to ~.45 in, ~12 in deep.
	_add({id = "762t_3_jhp85", display_name = "85gr JHP", short_name = "JHP 85", caliber = "7.62x25 Tokarev",
		construction = T.JHP, mass_grains = 85.0, muzzle_fps = 1700.0, reference_barrel_in = 10.5, fps_per_inch = 15.0,
		dispersion_moa = 3.0, vel_sd_fps = 20.0, bc_g1 = 0.15, diameter_in = 0.309,
		expanded_in = 0.45, expand_min_fps = 1000.0, gel_expanded_in = 12.0, gel_unexpanded_in = 20.0,
		clog_chance = 0.1, hard_barrier_factor = 1.25, ricochet_factor = 0.8,
		notes = "Modern hollow point: opens fast at this speed and stays in the target. Poor through steel and glass."})


static func _add_762x39() -> void:
	var T := AmmoType.Construction
	# 7.62x39mm M43. Velocities from the AKM's 415 mm (16.3 in) barrel, ~20 fps per inch
	# either way. Bullets are .310-.311 in. The steel-core M43 is famously stable in
	# tissue: it goes ~10 in (26 cm) before it yaws, and it doesn't fragment.
	# 1. 57-N-231 "PS": 8 g (123gr) FMJ boat-tail, mild steel core, 710 m/s (2,330 fps).
	_add({id = "762_1_ps", display_name = "57-N-231 123gr ball (PS)", short_name = "PS", caliber = "7.62x39",
		construction = T.FMJ, mass_grains = 123.0, muzzle_fps = 2330.0, reference_barrel_in = 16.3, fps_per_inch = 20.0,
		dispersion_moa = 3.0, vel_sd_fps = 30.0, bc_g1 = 0.30, diameter_in = 0.311,
		gel_unexpanded_in = 26.0, gel_nose_in = 80.0, hard_ref_in = 40.0,
		yaw_neck_in = 10.2, tumble_wound_ratio = 1.9, hard_barrier_factor = 0.85, ricochet_factor = 1.0,
		notes = "Soviet ball, mild steel core. Goes deep and through a lot of cover, but it stays nose-first for 10 in of tissue: small wounds up close."})
	# 2. M67 (Yugoslav): 123gr lead core, no steel insert, ~2,360 fps. Shorter and flatter
	#    based: it yaws about 6.7 in (17 cm) sooner than the M43 - big wounds early.
	_add({id = "762_2_m67", display_name = "M67 123gr ball (lead core)", short_name = "M67", caliber = "7.62x39",
		construction = T.FMJ, mass_grains = 123.0, muzzle_fps = 2360.0, reference_barrel_in = 16.3, fps_per_inch = 20.0,
		dispersion_moa = 3.2, vel_sd_fps = 30.0, bc_g1 = 0.28, diameter_in = 0.311,
		gel_unexpanded_in = 22.0, gel_nose_in = 70.0, hard_ref_in = 30.0,
		yaw_neck_in = 3.5, tumble_wound_ratio = 2.1, hard_barrier_factor = 1.0, ricochet_factor = 1.0,
		notes = "Lead-core ball that yaws early: much worse wounds than PS inside a few inches. Softer core: less through steel."})
	# 3. 7N23 "BP": 8 g with a hardened steel penetrator, 730 m/s (2,395 fps).
	_add({id = "762_3_7n23", display_name = "7N23 123gr AP (BP)", short_name = "AP", caliber = "7.62x39",
		construction = T.PENETRATOR, mass_grains = 123.0, muzzle_fps = 2395.0, reference_barrel_in = 16.3, fps_per_inch = 20.0,
		dispersion_moa = 3.0, vel_sd_fps = 30.0, bc_g1 = 0.31, diameter_in = 0.311,
		gel_unexpanded_in = 28.0, gel_nose_in = 90.0, hard_ref_in = 60.0,
		yaw_neck_in = 10.0, tumble_wound_ratio = 1.8, hard_barrier_factor = 0.5, ricochet_factor = 0.85,
		notes = "Armour-piercing: a hardened steel core punches steel plate, car bodies and brick. Wounds like PS."})
	# 4. 57-N-231U "US": 12.5 g (193gr) subsonic, ~300 m/s (985 fps), for the suppressed
	#    AKM (PBS-1). Heavy and slow: no crack through a can, a big arc past 100 m.
	_add({id = "762_4_us", display_name = "US 193gr subsonic", short_name = "US", caliber = "7.62x39",
		construction = T.FMJ, mass_grains = 193.0, muzzle_fps = 985.0, reference_barrel_in = 16.3, fps_per_inch = 6.0,
		dispersion_moa = 3.5, vel_sd_fps = 15.0, bc_g1 = 0.34, diameter_in = 0.311,
		gel_unexpanded_in = 24.0, gel_nose_in = 40.0, hard_ref_in = 18.0,
		yaw_neck_in = 8.0, tumble_wound_ratio = 1.5, hard_barrier_factor = 1.2, ricochet_factor = 1.1,
		notes = "Subsonic: through a suppressor it's just a thump and the action. Drops fast past 100 m; poor through cover."})
	# 5. 123gr soft point (hunting): expands to ~.55 in, ~15 in of gel, ~2,350 fps.
	_add({id = "762_5_sp", display_name = "123gr soft point", short_name = "SP", caliber = "7.62x39",
		construction = T.JHP, mass_grains = 123.0, muzzle_fps = 2350.0, reference_barrel_in = 16.3, fps_per_inch = 20.0,
		dispersion_moa = 2.5, vel_sd_fps = 25.0, bc_g1 = 0.27, diameter_in = 0.311,
		expanded_in = 0.55, expand_min_fps = 1600.0, gel_expanded_in = 15.0, gel_unexpanded_in = 22.0,
		hard_barrier_factor = 1.3, ricochet_factor = 0.8,
		notes = "Hunting load: mushrooms and stays in the target. Soft lead nose: poor through steel and glass."})


static func _add(fields: Dictionary) -> void:
	var a := AmmoType.new()
	for k: String in fields:
		a.set(k, fields[k])
	_cache[a.id] = a
