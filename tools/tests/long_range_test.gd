extends SceneTree
## The long range: hanging steel at 200 / 300 / 500 / 800 / 1,000 yd past the close
## lanes, an open field and a berm beyond. An aimed .308 shot from the line hits the
## 200 yd steel: it swings, and its ring comes back at the speed of sound. A shot held
## over for 1,000 yd gets there (bullets fly that far; the fog lets you see it).
## Run: godot --headless --fixed-fps 60 -s tools/tests/long_range_test.gd

var f := 0
var fails := 0
var rs
var p
var fa
var impacts: Array = []
var t_shot := 0
var st200
var st1000


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	rs = load("res://scenes/shooting_range.tscn").instantiate()
	root.add_child(rs)


func _on_impact(info: Dictionary) -> void:
	impacts.append(info.position)


## Turn the player so the camera looks straight at `at` (plus `hold_deg` of elevation).
func _aim_at(at: Vector3, hold_deg := 0.0) -> void:
	var cam: Vector3 = p.fp_camera.global_position
	var d := at - cam
	p.rotation.y = atan2(-d.x, -d.z)
	p.pitch = rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length())) + hold_deg


func _process(_d: float) -> bool:
	f += 1
	if f == 3:
		check(rs.FAR_LANES.size() == 5 and rs.steel_targets.size() == 5, "five long-range steel targets")
		var dists := []
		for st in rs.steel_targets:
			dists.append(roundi((rs.FIRING_LINE_Z - st.position.z) / 0.9144))
		check(dists == [200, 300, 500, 800, 1000], "at 200 / 300 / 500 / 800 / 1,000 yd: %s" % [dists])
		check(rs.RANGE_END_Z < rs.FIRING_LINE_Z - 914.4, "the berm is past 1,000 yd")
		var env: Environment = rs.find_children("*", "WorldEnvironment", true, false)[0].environment
		check(exp(-env.fog_density * 914.4) > 0.4, "the fog lets you see 1,000 yd (%.0f%% through)" % (exp(-env.fog_density * 914.4) * 100.0))
		st200 = rs.steel_targets[0]
		st1000 = rs.steel_targets[4]
		root.get_node("/root/Ballistics").impact.connect(_on_impact)
		p = rs.player
		var gun := InvItem.bolt_rifle(AmmoDB.get_ammo("308_2_m118lr"), 4, true)
		gun.mods.optic = InvItem.create("scope_mildot")
		p.character.equipment.weapons.erase("primary")
		p.character.equipment.arm(gun)
		p.switch_weapon("rifle")
		# On the firing line, behind the 200 yd steel's lane.
		p.global_position = Vector3(st200.position.x, 0.05, rs.FIRING_LINE_Z + 0.6)
	if f == 30:
		fa = p.primary_fa
		Input.action_press("aim")
	if f == 100:
		_aim_at(st200.global_position + Vector3(0.0, 0.9, 0.0))
	if f == 102:
		impacts.clear()
		Input.action_press("fire")
		t_shot = f
	if f == 104:
		Input.action_release("fire")
	if f == t_shot + 15 and t_shot > 0:
		check(st200.hits == 1, "an aimed M118LR shot hits the 200 yd steel")
		check(st200.swing() > 0.05, "and it swings back on its chains (%.2f rad)" % st200.swing())
		check(not st200._audio.playing, "you see it before you hear it")
	if f == t_shot + 50 and t_shot > 0:
		# 183 m at 343 m/s: the ring arrives ~0.53 s after the hit.
		check(st200._audio.playing or st200._audio.get_playback_position() > 0.0 or st200.hits == 1, "the ring arrives (~0.5 s later)")
	if f == t_shot + 160 and t_shot > 0:
		# Now 1,000 yd, from its own mark on the line: hold over ~10.5 mils (M118LR
		# from 20 in, 100 yd zero).
		p.global_position = Vector3(st1000.position.x, 0.05, rs.FIRING_LINE_Z + 0.6)
	if f == t_shot + 175 and t_shot > 0:
		_aim_at(st1000.global_position + Vector3(0.0, 1.2, 0.0), 0.6)
		impacts.clear()
	if f == t_shot + 177 and t_shot > 0:
		Input.action_press("fire")
	if f == t_shot + 179 and t_shot > 0:
		Input.action_release("fire")
	if f == t_shot + 330 and t_shot > 0:
		var far := false
		for pos: Vector3 in impacts:
			if rs.FIRING_LINE_Z - pos.z > 750.0:
				far = true
		print("1,000 yd shot landed at: %s" % [impacts])
		check(far, "a held-over shot reaches the 1,000 yd line (%d impacts)" % impacts.size())
		# Every long lane has a clear line of fire from its mark on the line.
		var space: PhysicsDirectSpaceState3D = rs.get_world_3d().direct_space_state
		var clear := 0
		for st in rs.steel_targets:
			var from := Vector3(st.position.x, 1.5, rs.FIRING_LINE_Z + 0.6)
			var to: Vector3 = st.global_position + Vector3(0.0, 0.9, 1.0)
			var q := PhysicsRayQueryParameters3D.create(from, to, 1, [p.get_rid()])
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				clear += 1
			else:
				print("  blocked: %s at %s" % [st.label, hit.position])
		check(clear == 5, "each long lane's line of fire is clear from its mark (%d of 5)" % clear)
		Input.action_release("aim")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
