extends SceneTree
## Breakable doors: a hollow-core door gives way after a lot of pistol fire, a solid one
## takes a lot more rifle fire, a steel door shrugs off 120 rifle rounds. A blast close
## by breaks a wood door but not a steel one; a C4 charge stuck on the steel door does.
## Broken: out of the door/interactable groups, no panel, pieces on the debris layer.
## Also the blast curve: overpressure at 1 m and 3 m from the 4 oz charge.
## Run: godot --headless --fixed-fps 60 -s tools/tests/door_break_test.gd

var f := 0
var fails := 0
var world: Node3D
var doors := {}
var shots := {hollow = 0, solid = 0, steel = 0}
var phase := "hollow"
var rng := RandomNumberGenerator.new()
var charge
var EX     # Explosion / BreachCharge: loaded at run time (they use the Ballistics autoload)
var BC


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	rng.seed = 7
	world = Node3D.new()
	root.add_child(world)
	var cam := Camera3D.new()
	world.add_child(cam)
	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(80, 0.2, 40)
	cs.shape = bs
	floor_body.add_child(cs)
	floor_body.position = Vector3(0, -0.1, 0)
	world.add_child(floor_body)
	var x := -20.0
	for k in ["hollow", "solid", "steel", "blast_wood", "blast_steel", "charge_steel"]:
		var d := Door.new()
		d.ballistic = {hollow = "hollow_door", solid = "solid_door", steel = "steel_door", blast_wood = "hollow_door",
			blast_steel = "steel_door", charge_steel = "steel_door"}[k]
		d.position = Vector3(x, 0, 0)
		world.add_child(d)
		doors[k] = d
		x += 8.0


func _shoot(d: Door, ammo_id: String) -> void:
	var target := d.global_position + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.3, 1.8), 0.0)
	var from := d.global_position + Vector3(rng.randf_range(-0.2, 0.2), 1.2, 3.0)
	var ex: Array[RID] = []
	root.get_node("/root/Ballistics").fire(from, target - from, AmmoDB.get_ammo(ammo_id), RID(), 1.0, ex, 1.0, false)


func _pieces_near(d: Door) -> int:
	var n := 0
	for c in world.get_children():
		if c is RigidBody3D and c.collision_layer == Door.DEBRIS_LAYER and (c as Node3D).global_position.distance_to(d.global_position) < 8.0:
			n += 1
	return n


func _process(_d: float) -> bool:
	f += 1
	if f < 5:
		return false
	if EX == null:
		EX = load("res://scripts/combat/explosion.gd")
		BC = load("res://scripts/weapons/breach_charge.gd")
	match phase:
		"hollow":
			var d: Door = doors.hollow
			if not d.broken and shots.hollow < 200:
				_shoot(d, "9_1_fmj124")
				shots.hollow += 1
			elif f > 5:
				check(d.broken and shots.hollow >= 18 and shots.hollow <= 50, "hollow-core door gives way after a lot of 9 mm (%d rounds)" % shots.hollow)
				check(not d.is_in_group("door") and not d.is_in_group("interactable") and d.panel() == null, "broken: no panel, out of the door groups")
				phase = "solid"
		"solid":
			var d: Door = doors.solid
			if not d.broken and shots.solid < 300:
				_shoot(d, "556_1_m193")
				shots.solid += 1
			else:
				check(d.broken and shots.solid >= 25 and shots.solid <= 80, "solid door takes a lot more, of 5.56 (%d rounds)" % shots.solid)
				phase = "steel"
		"steel":
			var d: Door = doors.steel
			if shots.steel < 120:
				_shoot(d, "556_1_m193")
				shots.steel += 1
			else:
				phase = "steel_wait"
				f = 1000
		"steel_wait":
			if f == 1010:
				check(not doors.steel.broken, "steel door shrugs off 120 rifle rounds")
				check(_pieces_near(doors.hollow) >= 8, "the hollow door lies in pieces (%d)" % _pieces_near(doors.hollow))
				var kpa1: float = EX.overpressure_kpa(1.0, BC.KG * EX.RE_C4)
				var kpa3: float = EX.overpressure_kpa(3.0, BC.KG * EX.RE_C4)
				check(kpa1 > 150.0 and kpa1 < 300.0, "4 oz of C4 at 1 m: %d kPa (badly hurt, lungs)" % roundi(kpa1))
				check(kpa3 > 12.0 and kpa3 < 40.0, "at 3 m: %d kPa (ringing ears)" % roundi(kpa3))
				var bw: Door = doors.blast_wood
				EX.detonate(world, bw.global_position + Vector3(0, 1.0, 0.8), Vector3(0, 0, 1), BC.KG)
				var bs: Door = doors.blast_steel
				EX.detonate(world, bs.global_position + Vector3(0, 1.0, 0.5), Vector3(0, 0, 1), BC.KG)
				var cs: Door = doors.charge_steel
				charge = BC.place(cs, cs.global_position + Vector3(0, 1, 2), InvItem.create("c4_charge"), null)
				check(charge != null and charge.get_parent() == cs.panel(), "a charge sticks to the steel door")
			if f == 1030:
				check(doors.blast_wood.broken, "a blast 0.8 m off blows a wood door in")
				check(not doors.blast_steel.broken, "the same blast 0.5 m off a steel door doesn't")
				check(_pieces_near(doors.blast_wood) >= 8, "the blown door is in pieces (%d)" % _pieces_near(doors.blast_wood))
				charge.fire()
			if f == 1050:
				check(doors.charge_steel.broken, "the charge on the steel door takes it off its hinges")
				check(_pieces_near(doors.charge_steel) == 1, "a steel door comes off whole (%d piece)" % _pieces_near(doors.charge_steel))
				var moved: float = 0.0
				for c in world.get_children():
					if c is RigidBody3D and (c as Node3D).global_position.distance_to(doors.charge_steel.global_position) < 8.0:
						moved = (c as RigidBody3D).linear_velocity.length() + ((c as Node3D).global_position - doors.charge_steel.global_position).length()
				check(moved > 0.3, "and it's thrown (%.2f)" % moved)
				print("FAILS: %d" % fails)
				quit(1 if fails > 0 else 0)
	return false
