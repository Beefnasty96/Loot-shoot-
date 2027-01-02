extends SceneTree
## Zombies mode on every map type: the run sets itself up (boards, guns on the walls, the
## box, the machines), and the dead really do get to you - round 1's shamblers and a later
## round's runners - without piling up somewhere on the way.
## Run: godot --headless --fixed-fps 60 -s tools/tests/zombies_maps_test.gd
## ONLY=<map id> runs one map (each takes a minute or two; all of them is a long run).

const WATCH := 60 * 75        ## frames to give a round to reach you

var f := 0
var fails := 0
var maps: Array = []
var lv
var zr
var state := "load"
var t := 0
var reached := 0
var clawed := 0
var hp0 := 0.0
var peak := 0
var win
var climber
var vaults0 := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _process(_d: float) -> bool:
	f += 1
	if f < 3:
		return false
	if f == 3:
		var only := OS.get_environment("ONLY")
		for m: Dictionary in MapTypes.available():
			if only == "" or only == String(m.id):
				maps.append(m)
	match state:
		"load":
			if maps.is_empty():
				print("FAILS: %d" % fails)
				quit(1 if fails else 0)
				return false
			var m: Dictionary = maps[0]
			print("--- %s" % m.name)
			lv = (load(String(m.scene)) as PackedScene).instantiate()
			lv.layout_seed = 4242
			lv.zombies = true
			root.add_child(lv)
			t = 0
			state = "setup"
		"setup":
			t += 1
			if lv.is_loaded and lv.zombie_run and lv.zombie_run._panel != null:
				zr = lv.zombie_run
				var pl = lv.player
				var name := String(maps[0].name)
				check(lv.enemies.is_empty(), "%s: nobody's home" % name)
				check(lv.indoor_zones().is_empty() or lv.is_indoor_point(pl.global_position + Vector3(0, 1.0, 0)), "%s: you start inside" % name)
				check(zr.barricades.size() >= 2, "%s: the ways in are boarded (%d: %d doorways, %d windows)" % [name, zr.barricades.size(),
					zr.barricades.filter(func(b): return not b.is_window).size(), zr.barricades.filter(func(b): return b.is_window).size()])
				check(zr.wall_buys.size() >= 6, "%s: guns on the walls (%d)" % [name, zr.wall_buys.size()])
				var kinds: Array = zr.machines.map(func(m): return m.kind)
				check(zr.box != null and kinds.has("upgrade") and kinds.size() >= 5, "%s: the box and the machines (%s)" % [name, ", ".join(kinds)])
				var on_map := true
				for b in zr.barricades:
					if not zr._walkable(b.global_position + b.out_dir * 0.8) or not zr._walkable(b.global_position - b.out_dir * 0.8):
						on_map = false
				check(on_map and zr._on_map(zr.start_at), "%s: every boarded way in, and where you start, is ground the dead can walk" % name)
				var far := 0.0
				var inside := true
				for n in zr.wall_buys + zr.machines + ([zr.box] if zr.box else []):
					far = maxf(far, (n as Node3D).global_position.distance_to(zr.start_at))
					var front: Vector3 = (n as Node3D).global_position + (n as Node3D).global_transform.basis.z * 0.9
					if not lv.indoor_zones().is_empty() and not lv.is_indoor_point(Vector3(front.x, (n as Node3D).global_position.y + 0.3, front.z)):
						inside = false
				check(far <= zr.BUY_RADIUS + 12.0 and inside, "%s: all of it indoors, within a walk of the start (furthest %d ft)" % [name, roundi(far * 3.28084)])
				pl.vitals.damage.immortal = true
				zr.phase_t = 0.05
				t = 0
				reached = 0
				clawed = 0
				peak = 0
				hp0 = -1.0
				state = "round1"
			elif t > 60 * 120:
				check(false, "%s: the run never set up" % String(maps[0].name))
				_next()
		"round1", "round6":
			t += 1
			var pl = lv.player
			peak = maxi(peak, zr.zombies.size())
			for z in zr.zombies:
				if z.global_position.distance_to(pl.global_position) < 2.2:
					reached = maxi(reached, 1)
			if pl.vitals._hp_missing() > 1.0:
				clawed += 1
				pl.vitals.damage.reset()
			if state == "round1" and (clawed >= 3 or t > WATCH):
				var name := String(maps[0].name)
				if clawed == 0:
					for z in zr.zombies:
						var nb = null
						for b in zr.barricades:
							if nb == null or b.global_position.distance_to(z.global_position) < nb.global_position.distance_to(z.global_position):
								nb = b
						print("      (one at %s, %d ft from you, tearing %s, stuck %d; nearest boards %s, %.1f m wide, %d on, %.1f m away)" % [z.global_position.snapped(Vector3.ONE * 0.1), roundi(z.global_position.distance_to(pl.global_position) * 3.28),
							z.tearing != null, z._stuck_n, nb.global_position.snapped(Vector3.ONE * 0.1) if nb else Vector3.ZERO, nb.width if nb else 0.0, nb.boards if nb else 0, nb.global_position.distance_to(z.global_position) if nb else 0.0])
				check(zr.round_no == 1 and reached > 0 and clawed >= 1, "%s: round 1's shamblers reach you and claw (%d hits in %d s, %d sent round again)" % [name, clawed, t / 60, zr.requeued])
				var torn := 0
				for b in zr.barricades:
					torn += b.torn
				print("      boards torn off: %d, most up at once: %d" % [torn, peak])
				# On to a round of runners: clear these, and start round 6.
				zr.to_spawn = 0
				for z in zr.zombies.duplicate():
					z.damage._kill("wound")
					z.die()
				zr.round_no = 5
				zr.requeued = 0
				zr.start_round()
				t = 0
				reached = 0
				clawed = 0
				peak = 0
				state = "round6"
			elif state == "round6" and (clawed >= 8 or t > WATCH):
				var name := String(maps[0].name)
				var total: int = zr.count_for(6)
				check(reached > 0 and clawed >= 3, "%s: round 6's come faster (%d hits in %d s; %d of %d out, %d sent round again)" % [name, clawed, t / 60, total - zr.to_spawn, total, zr.requeued])
				check(peak >= 6 and peak <= zr.MAX_ALIVE, "%s: up to %d up at once" % [name, peak])
				check(zr.requeued <= 6, "%s: few get stuck (%d sent round again)" % [name, zr.requeued])
				print("      climbed in through windows: %d" % zr.vaults)
				# One window, watched: boards off, in over the sill, and on to you.
				var windows: Array = zr.barricades.filter(func(b): return b.is_window)
				if windows.is_empty():
					_next()
					return false
				zr.set_physics_process(false)
				for z in zr.zombies.duplicate():
					z.damage._kill("wound")
					z.die()
				win = windows[0]
				win.fill()
				pl.global_position = win.global_position - win.out_dir * 2.6 + Vector3(0, 0.05, 0)
				pl.velocity = Vector3.ZERO
				var at: Vector3 = zr._staging(win)
				climber = zr.spawn(at if at != Vector3.INF else win.global_position + win.out_dir * 3.0)
				vaults0 = zr.vaults
				t = 0
				state = "window"
		"window":
			t += 1
			var pl = lv.player
			if t % 300 == 0 and is_instance_valid(climber) and OS.get_environment("WATCH") != "":
				print("      t=%d at %s vel %s pace %d stuck_n %d nudge %.1f knocked %.1f rising %s state %d want %s next %s" % [t / 60, climber.global_position.snapped(Vector3.ONE * 0.01), climber.velocity.snapped(Vector3.ONE * 0.01), climber.pace, climber._stuck_n,
					climber._nudge_t, climber.knocked_t, climber.rising(), climber.state, climber.tearing != null, climber.agent.get_next_path_position().snapped(Vector3.ONE * 0.01)])
			var got_in: bool = is_instance_valid(climber) and zr.vaults > vaults0 and climber._vault.is_empty() and lv.is_indoor_point(climber.global_position + Vector3(0, 1.0, 0))
			if (got_in and climber.global_position.distance_to(pl.global_position) < 2.2) or t > 60 * 40:
				var name := String(maps[0].name)
				if not got_in and is_instance_valid(climber):
					var path: PackedVector3Array = climber.agent.get_current_navigation_path()
					print("      (window %s out %s; it's at %s, dead %s, tearing %s, boards %d, path to %s in %d points; you're at %s)" % [win.global_position, win.out_dir, climber.global_position, climber.dead,
						climber.tearing != null, win.boards, path[path.size() - 1] if path.size() > 0 else Vector3.ZERO, path.size(), pl.global_position])
				check(win.boards == 0 and win.torn >= win.max_boards, "%s: at a window it pulls every board off (%d)" % [name, win.max_boards])
				check(got_in, "%s: climbs in over the sill" % name)
				check(got_in and climber.global_position.distance_to(pl.global_position) < 2.2, "%s: and comes on to you (%d s)" % [name, t / 60])
				_next()
	return false


func _next() -> void:
	lv.queue_free()
	lv = null
	zr = null
	win = null
	climber = null
	maps.pop_front()
	state = "load"
