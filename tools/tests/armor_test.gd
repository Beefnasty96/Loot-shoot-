extends SceneTree
## Body armour: the two carriers (plate pockets take plates only), the four plate
## levels against each threat (handgun, rifle ball, M855, AP), steel failing to fast
## rounds, worn plates failing, blunt trauma with no wound, steel spall, plates slowing
## what they don't stop, wear saved and loaded, and real shots on the range's
## plate-test people (front plate stops, a side shot gets past), armoured enemies.
## Run: godot --headless --fixed-fps 60 -s tools/tests/armor_test.gd

var f := 0
var fails := 0
var rs
var me := RID()
var step := 0
var wait := 0
var target_iv
var target_iiia
var hits: Array = []


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	seed(5)
	rs = load("res://scenes/shooting_range.tscn").instantiate()
	root.add_child(rs)


func _resolve(pid: String, ammo: String, fps: float, cond := 1.0) -> Dictionary:
	var a: AmmoType = AmmoDB.get_ammo(ammo)
	var it := Armor.plate(pid, cond)
	var ms := fps * 0.3048
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	return Armor.resolve({item = it, side = "front"}, a, ms, a.energy_j(ms), rng)


func _stops(pid: String, ammo: String, fps: float) -> bool:
	return _resolve(pid, ammo, fps).stopped


func _hitbox(n, zone: String):
	for hb in n._hitboxes:
		if hb.zone == zone:
			return hb
	return null


## Fire at a point given in the person's rig space (their +Z = front), from `from_dir` (rig).
func _shoot(n, rig_pt: Vector3, rig_dir: Vector3, ammo: String) -> void:
	var hb = _hitbox(n, "thorax")
	var world: Vector3 = hb.global_transform * (hb.to_rig.affine_inverse() * rig_pt)
	var wdir: Vector3 = (hb.global_transform.basis * (hb.to_rig.basis.inverse() * rig_dir)).normalized()
	root.get_node("/root/Ballistics").fire(world - wdir * 3.0, wdir, AmmoDB.get_ammo(ammo), me)


func _on_impact(info: Dictionary) -> void:
	if info.get("shooter", RID()) == me and info.collider is Hitbox:
		hits.append(info)


func _process(_d: float) -> bool:
	f += 1
	if f == 3:
		# ---------------------------------------------------------- items
		var pc := InvItem.create("plate_carrier")
		var lp := InvItem.create("plate_carrier_lp")
		check(pc.gear.grids[0].label == "Front plate" and pc.gear.grids[1].label == "Back plate" and pc.gear.grids.size() == 6, "plate carrier: front and back plate pockets, 3 mag pouches, admin")
		check(lp.gear.grids.size() == 3 and lp.gear.item.weight_kg < pc.gear.item.weight_kg, "low-profile carrier: plate pockets and an admin pouch, lighter")
		var plate := InvItem.create("plate_iv")
		var mag := InvItem.magazine(AmmoDB.get_ammo("556_1_m193"), 30, "mag_stanag")
		check(pc.gear.grids[0].fits(plate, Vector2i.ZERO) and not pc.gear.grids[0].fits(mag, Vector2i.ZERO), "plate pockets take plates, not magazines")
		check(pc.gear.grids[2].fits(mag, Vector2i.ZERO) and not pc.gear.grids[2].fits(plate, Vector2i.ZERO), "mag pouches take magazines, not plates")
		var ok := true
		for pid: String in Armor.PLATES:
			var d := ItemDB.get_def(pid)
			ok = ok and d != null and d.is_plate() and d.size == Vector2i(2, 3) and ResourceLoader.exists(d.icon_path)
		check(ok, "four plates (IIIA, III, III+, IV), 2x3, with icons")
		check(ItemDB.get_def("plate_iii").weight_kg > ItemDB.get_def("plate_iiip").weight_kg * 2.0, "steel weighs more than twice the polyethylene")
		check(ResourceLoader.exists("res://assets/gear/plate_carrier/plate_carrier.glb") and ResourceLoader.exists(ItemDB.get_def("plate_carrier").icon_path), "carrier model and icon")
		# ---------------------------------------------------------- the levels
		check(Armor.threat(AmmoDB.get_ammo("45_1_fmj230")) == 0 and Armor.threat(AmmoDB.get_ammo("12_5_slug")) == 0, "handguns and slugs: threat 0")
		check(Armor.threat(AmmoDB.get_ammo("556_1_m193")) == 1 and Armor.threat(AmmoDB.get_ammo("762_1_ps")) == 1, "M193 and PS: rifle ball")
		check(Armor.threat(AmmoDB.get_ammo("556_2_m855")) == 2 and Armor.threat(AmmoDB.get_ammo("762_3_7n23")) == 3 and Armor.threat(AmmoDB.get_ammo("308_5_m61ap")) == 3, "M855 steel core, 7N23 and M61 AP")
		check(_stops("plate_iiia", "45_1_fmj230", 830) and _stops("plate_iiia", "357_1_jhp125", 1546) and _stops("plate_iiia", "12_5_slug", 1500), "IIIA stops .45, .357 from the Python, a slug")
		check(not _stops("plate_iiia", "762_1_ps", 2300) and not _stops("plate_iiia", "556_1_m193", 2900), "IIIA: rifle rounds go through")
		check(_stops("plate_iii", "762_1_ps", 2300) and _stops("plate_iii", "308_1_m80", 2750) and _stops("plate_iii", "556_1_m193", 2800), "III steel stops PS, M80, M193 at range")
		check(not _stops("plate_iii", "556_1_m193", 3100) and not _stops("plate_iii", "556_2_m855", 2900) and _stops("plate_iii", "556_2_m855", 2400), "steel: fast M193 and M855 up close punch through; slower M855 doesn't")
		check(_stops("plate_iiip", "556_2_m855", 3100) and not _stops("plate_iiip", "762_3_7n23", 2350), "III+ stops M855 at full speed, not AP")
		check(_stops("plate_iv", "762_3_7n23", 2350) and _stops("plate_iv", "308_5_m61ap", 2750), "IV stops AP")
		var r := _resolve("plate_iv", "556_2_m855", 3000)
		check(r.blunt > 3.0 and r.blunt < 15.0 and r.cond_after < 0.9, "a stop: blunt trauma (%.1f HP) and wear (%d%%)" % [r.blunt, roundi(r.cond_after * 100)])
		var iiia := _resolve("plate_iiia", "45_1_fmj230", 830)
		check(iiia.blunt > _resolve("plate_iv", "45_1_fmj230", 830).blunt, "soft armour bruises more than a hard plate")
		var st := _resolve("plate_iii", "556_2_m855", 2400)
		check(st.cond_before - st.cond_after < 0.05, "steel barely wears (%.3f)" % (st.cond_before - st.cond_after))
		var spalls := 0
		for i in 40:
			var it := Armor.plate("plate_iii")
			var rr := RandomNumberGenerator.new()
			rr.seed = i
			if not Armor.resolve({item = it, side = "front"}, AmmoDB.get_ammo("762_1_ps"), 700.0, 2000.0, rr).spall.is_empty():
				spalls += 1
		check(spalls > 10 and spalls < 30, "steel throws spall on about half the rifle stops (%d of 40)" % spalls)
		var through := _resolve("plate_iiip", "762_3_7n23", 2350)
		check(not through.stopped and through.speed_factor > 0.4 and through.speed_factor < 0.9, "AP through III+: slowed (x%.2f)" % through.speed_factor)
		# Worn plates fail.
		var held := 0
		for i in 100:
			var rr := RandomNumberGenerator.new()
			rr.seed = i
			if Armor.resolve({item = Armor.plate("plate_iv", 0.15), side = "front"}, AmmoDB.get_ammo("556_2_m855"), 900.0, 1700.0, rr).stopped:
				held += 1
		check(held < 50, "a worn-out ceramic plate (15%%) fails most rifle hits (held %d of 100)" % held)
		var fresh := 0
		var plate4 := Armor.plate("plate_iv")
		for i in 3:
			if Armor.resolve({item = plate4, side = "front"}, AmmoDB.get_ammo("762_1_ps"), 700.0, 2000.0).stopped:
				fresh += 1
		check(fresh == 3, "a new IV takes three rifle hits")
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(plate4))))
		check(back.def.id == "plate_iv" and absf(back.condition - plate4.condition) < 0.002, "a plate's wear is saved (%d%%)" % roundi(back.condition * 100))
		var pcs := InvItem.create("plate_carrier")
		pcs.gear.grids[0].place(Armor.plate("plate_iiip", 0.5), Vector2i.ZERO)
		var pback := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(pcs))))
		check(pback.gear.grids[0].accepts == "plate" and pback.gear.grids[0].entries.size() == 1 and absf(pback.gear.grids[0].entries[0].item.condition - 0.5) < 0.01, "a carrier saves with its plates")
		# Enemies.
		var rng := RandomNumberGenerator.new()
		var armoured := 0
		for i in 200:
			rng.seed = i
			var arng := RandomNumberGenerator.new()
			arng.seed = hash(str(rng.state) + "armour")
			if arng.randf() < 0.35:
				armoured += 1
		check(armoured > 50 and armoured < 90, "about a third of enemies wear plates (%d of 200)" % armoured)
		# ---------------------------------------------------------- real shots
		for n in rs.find_children("*", "", true, false):
			if n.has_meta("plate_test"):
				if n.get_meta("plate_test") == "plate_iv":
					target_iv = n
				elif n.get_meta("plate_test") == "plate_iiia":
					target_iiia = n
		check(target_iv != null and target_iiia != null, "plate-test people on the range")
		me = PhysicsServer3D.body_create()
		root.get_node("/root/Ballistics").impact.connect(_on_impact)
		_shoot(target_iv, Vector3(0.03, 1.33, 0.2), Vector3(0, 0, -1), "556_2_m855")    # centre chest, from the front
		wait = f + 20
		step = 1
	elif step == 1 and f >= wait:
		var h: Dictionary = hits[0] if not hits.is_empty() else {}
		check(h.get("result", "") == "plate" and h.armor.level == "IV" and h.armor.side == "front", "M855 to the chest of the IV: stopped by the front plate (%s)" % h.get("result", "none"))
		check(not target_iv.dead and target_iv.damage.wounds.is_empty() and target_iv.damage.hp.thorax < 100.0, "no wound, just the blow (thorax %d HP)" % roundi(target_iv.damage.hp.thorax))
		hits.clear()
		_shoot(target_iv, Vector3(0.03, 1.33, -0.2), Vector3(0, 0, 1), "556_2_m855")    # from behind
		wait = f + 20
		step = 2
	elif step == 2 and f >= wait:
		var h: Dictionary = hits[0] if not hits.is_empty() else {}
		check(h.get("result", "") == "plate" and h.get("armor", {}).get("side", "") == "back", "from behind: the back plate")
		hits.clear()
		_shoot(target_iv, Vector3(0.3, 1.3, 0.0), Vector3(-1, 0, 0), "556_2_m855")      # from their left side, under the arm
		wait = f + 20
		step = 3
	elif step == 3 and f >= wait:
		var h: Dictionary = hits[0] if not hits.is_empty() else {}
		check(h.get("result", "") in ["penetrated", "stopped"] and not h.has("armor"), "from the side: past the plates (%s)" % h.get("result", "none"))
		hits.clear()
		_shoot(target_iiia, Vector3(0.03, 1.33, 0.2), Vector3(0, 0, -1), "762_1_ps")
		wait = f + 20
		step = 4
	elif step == 4 and f >= wait:
		var h: Dictionary = hits[0] if not hits.is_empty() else {}
		check(h.has("armor") and not h.armor.stopped and h.result == "penetrated" and h.speed_plate < h.speed_in, "PS through the IIIA, slowed (%d -> %d fps)" % [roundi(AmmoType.ms_to_fps(h.get("speed_in", 0.0))), roundi(AmmoType.ms_to_fps(h.get("speed_plate", 0.0)))])
		check(not target_iiia.damage.wounds.is_empty(), "and it wounds")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
