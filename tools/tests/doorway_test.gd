extends SceneTree
## Nothing blocks a doorway: across schools, banks and houses, no piece of furniture (solid
## or not) reaches into the space a door or opening needs, and a body-sized box can be
## swept straight through every doorway without hitting anything solid.
## Run: godot --headless --fixed-fps 60 -s tools/tests/doorway_test.gd

const LEVELS := [
	["res://scenes/school.tscn", 4], ["res://scenes/school.tscn", 8], ["res://scenes/school.tscn", 11],
	["res://scenes/school.tscn", 21], ["res://scenes/school.tscn", 30], ["res://scenes/school.tscn", 3],
	["res://scenes/suburban_house.tscn", 1], ["res://scenes/suburban_house.tscn", 2], ["res://scenes/suburban_house.tscn", 3],
	["res://scenes/suburban_house.tscn", 4], ["res://scenes/suburban_house.tscn", 5], ["res://scenes/suburban_house.tscn", 6],
	["res://scenes/bank.tscn", 1], ["res://scenes/bank.tscn", 3], ["res://scenes/bank.tscn", 4], ["res://scenes/bank.tscn", 7],
	["res://scenes/theater.tscn", 1], ["res://scenes/theater.tscn", 2], ["res://scenes/theater.tscn", 7], ["res://scenes/theater.tscn", 12],
	["res://scenes/mall.tscn", 1], ["res://scenes/mall.tscn", 2], ["res://scenes/mall.tscn", 7],
	["res://scenes/department_store.tscn", 1], ["res://scenes/department_store.tscn", 4], ["res://scenes/department_store.tscn", 5],
	["res://scenes/hotel.tscn", 1], ["res://scenes/hotel.tscn", 5], ["res://scenes/hotel.tscn", 13],
]
var fails := 0
var li := -1
var rs
var wait := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _process(_d: float) -> bool:
	wait += 1
	if rs == null:
		li += 1
		if li >= LEVELS.size():
			print("%d failure(s)" % fails)
			quit(1 if fails else 0)
			return true
		rs = load(LEVELS[li][0]).instantiate()
		rs.layout_seed = LEVELS[li][1]
		rs.spawn_enemies = false
		root.add_child(rs)
		wait = 0
	elif wait == 3:
		_check_level()
		rs.queue_free()
		rs = null
	return false


func _normal(side: String) -> Vector3:
	return {xmin = Vector3.RIGHT, xmax = Vector3.LEFT, zmin = Vector3.BACK, zmax = Vector3.FORWARD}[side]   # into the room


func _check_level() -> void:
	var tag := "%s #%d" % [String(LEVELS[li][0]).get_file().get_basename(), LEVELS[li][1]]
	var rooms: Array = rs.plan
	var log: Array = rs.furniture_log
	# 1. Furniture bounds vs every doorway zone.
	var clashes: Array = []
	var zones := 0
	for r: Dictionary in rooms:
		for z: AABB in rs.doorway_zones(r):
			zones += 1
			for e: Dictionary in log:
				if (e.aabb as AABB).intersects(z):
					clashes.append("%s in %s over a doorway of %s" % [e.fn, e.room.name, r.name])
	for c in clashes.slice(0, 5):
		print("      " + c)
	check(clashes.is_empty(), "%s: %d pieces, %d doorways, none blocked by furniture (%d clashes)" % [tag, log.size(), zones, clashes.size()])
	# 2. Sweep a body-sized box through each doorway (solid things only: walls, furniture with collision).
	var space: PhysicsDirectSpaceState3D = rs.get_world_3d().direct_space_state
	var blocked: Array = []
	var swept := 0
	for r: Dictionary in rooms:
		for o: Dictionary in r.openings:
			if o.kind in ["window", "rail", "ladder", "shut"] or o.w < 0.7:
				continue
			var nrm := _normal(o.side)
			var line: float = {xmin = r.x0, xmax = r.x1, zmin = r.z0, zmax = r.z1}[o.side]
			var at := Vector3(o.c, 0.0, line) if o.side in ["zmin", "zmax"] else Vector3(line, 0.0, o.c)
			var start := at + nrm * 0.6 + Vector3(0, r.floor * rs.storey_h + 0.25 + 0.75, 0)
			var shape := BoxShape3D.new()
			var wide := minf(o.w - 0.25, 0.5)
			shape.size = Vector3(wide, 1.5, 0.2) if o.side in ["zmin", "zmax"] else Vector3(0.2, 1.5, wide)
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = shape
			q.transform = Transform3D(Basis(), start)
			q.motion = -nrm * 0.6        # from 0.6 m inside the room to the middle of the wall
			q.collision_mask = 1
			var res := space.cast_motion(q)
			swept += 1
			if res[0] < 0.999:
				q.transform = Transform3D(Basis(), start - nrm * 0.6 * res[1])
				var first := space.intersect_shape(q, 1)
				if not first.is_empty() and (first[0].collider as Node).has_meta("garage_door"):
					continue      # the overhead garage door is shut on purpose
				q.transform = Transform3D(Basis(), start - nrm * 0.6 * res[1])
				var hit := space.intersect_shape(q, 1)
				var what := ""
				if not hit.is_empty():
					var c: Node = hit[0].collider
					what = "%s %s mat %s" % [c.name, c.get_class(), c.get_meta("material", "?")]
					var p: Node = c.get_parent()
					what += " in " + (p.name if p else "?")
				blocked.append("%s %s %s at %.1f (stopped at %.0f%%: %s)" % [r.name, o.kind, o.side, o.c, res[0] * 100.0, what])
	for b in blocked.slice(0, 5):
		print("      " + b)
	check(blocked.is_empty(), "%s: you can walk up to and into all %d doorways (%d blocked)" % [tag, swept, blocked.size()])
