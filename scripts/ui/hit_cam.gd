class_name HitCam
extends PanelContainer
## War Thunder-style hit camera: when one of your bullets hits someone, a box on the
## right shows an x-ray of the body (in its rest pose) with the bullet's path drawn in:
## in at the entry, through the organs and bones it reached (they light up as it gets
## there), and out the far side or stopped where it stopped. Underneath: where it hit,
## KILL / DOWN, the round and its speed in and out, how far it went through, what it
## went through first (walls, doors), and the organs and bones it hit.
##
## Pellets of one shot, or one bullet through an arm and into the chest, are gathered
## into the same view for a moment before it shows. It stays up a few seconds, then fades.
## Built from Ballistics' impact reports; the 3D view is its own small world, rendered
## only while the box is up. Settings.hit_cam turns the box off.
##
## Every hit this round is also kept in `history` (whether or not the box is on), for the
## hit log on the pause menu: another HitCam there, `docked` off, replays them with `replay`.

const SHOW_TIME := 4.0      ## s on screen after the last hit
const FADE := 0.35
const DRAW_TIME := 0.6      ## s for the path to draw in
const GATHER := 0.12        ## s to collect the rest of a shot before showing it
const VIEW := Vector2i(420, 290)
const TAIL_IN := 0.45       ## m of path drawn before the entry
const TAIL_OUT := 0.35      ## m drawn past an exit

const C_BG := Color(0.035, 0.05, 0.075)
const C_BODY := Color(0.45, 0.65, 0.85)
const C_PATH := Color(1.0, 0.78, 0.2)
const C_STOP := Color(1.0, 0.35, 0.1)
const KIND_NAMES := {cns = "brain", cord = "spine", heart = "heart", vessel = "artery", lung = "lung", organ = "organ", bone = "bone", joint = "joint"}

var shooter: RID            ## Whose hits to show (the player's, found when unset).
var docked := true          ## Sits at the right edge of the screen (off: placed by its parent).
var hold := false           ## Stays up (no fade): the hit log's replay.
var history: Array = []     ## Every hit this round: {segs, title, color, body, line, n}.
const HISTORY_MAX := 300
signal logged(rec: Dictionary)

var _vp: SubViewport
var _cam: Camera3D
var _world: Node3D
var _organs := {}           ## id -> MeshInstance3D
var _paths: Array = []      ## per drawn piece: {mi, a, b, start, len, color, width}
var _marks: Array = []      ## stop / entry markers: {mi, at}
var _total := 1.0           ## m of path, all pieces (for the draw-in)
var _lit: Array = []        ## [organ id, path distance at which it lights]
var _title: Label
var _text: RichTextLabel
var _t := 99.0              ## s since the current view went up
var _pending := {}
var _pending_t := -1.0
var _barriers := {}         ## bullet id -> [[material, thickness mm, result], ...] before it hit a person
var _barrier_age := {}
var _center := Vector3.ZERO
var _side := Vector3.RIGHT
var _dist := 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.03, 0.045, 0.88)
	sb.border_color = Color(0.45, 0.65, 0.85, 0.7)
	sb.set_border_width_all(2)
	sb.set_content_margin_all(8)
	add_theme_stylebox_override("panel", sb)
	if docked:
		set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		grow_horizontal = Control.GROW_DIRECTION_BEGIN
		grow_vertical = Control.GROW_DIRECTION_BOTH
		position += Vector2(-24, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	var svc := SubViewportContainer.new()
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	svc.custom_minimum_size = Vector2(VIEW)
	svc.stretch = true
	box.add_child(svc)
	_vp = SubViewport.new()
	_vp.size = VIEW
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	svc.add_child(_vp)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 24)
	_title.add_theme_color_override("font_outline_color", Color.BLACK)
	_title.add_theme_constant_override("outline_size", 4)
	box.add_child(_title)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.custom_minimum_size = Vector2(VIEW.x, 0)
	_text.add_theme_font_size_override("normal_font_size", 17)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_text)
	_build_world()
	visible = false


# ------------------------------------------------------------------ the x-ray figure

func _build_world() -> void:
	_world = Node3D.new()
	_vp.add_child(_world)
	_cam = Camera3D.new()
	_cam.fov = 34.0
	_cam.near = 0.01
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = C_BG
	_cam.environment = env
	_world.add_child(_cam)
	# The body: a faint box per zone, with bright edges (angular, like the hitboxes).
	var fill := _mat(Color(C_BODY.r, C_BODY.g, C_BODY.b, 0.07), 0)
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_LINES, _mat(Color(C_BODY.r, C_BODY.g, C_BODY.b, 0.55), 0))
	for z: String in Anatomy.ZONE_BOXES:
		var zb: Array = Anatomy.ZONE_BOXES[z]
		var c: Vector3 = zb[0]
		var s: Vector3 = zb[1]
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = s
		mi.mesh = bm
		mi.material_override = fill
		mi.position = c
		_world.add_child(mi)
		var h := s / 2.0
		for e in [[0, 1], [1, 3], [3, 2], [2, 0], [4, 5], [5, 7], [7, 6], [6, 4], [0, 4], [1, 5], [2, 6], [3, 7]]:
			for i: int in e:
				lines.surface_add_vertex(c + Vector3(h.x * (1 if i & 1 else -1), h.y * (1 if i & 2 else -1), h.z * (1 if i & 4 else -1)))
	lines.surface_end()
	var lm := MeshInstance3D.new()
	lm.mesh = lines
	_world.add_child(lm)
	# Organs and bones, dim until the bullet reaches them.
	var sph := SphereMesh.new()
	sph.radius = 1.0
	sph.height = 2.0
	sph.radial_segments = 10
	sph.rings = 5
	for id: String in Anatomy.ORGANS:
		var o: Array = Anatomy.ORGANS[id]
		var mi := MeshInstance3D.new()
		mi.mesh = sph
		mi.transform = Transform3D(Basis.from_scale(o[4]), o[3])
		mi.material_override = _mat(_organ_color(o[1], false), 1)
		_world.add_child(mi)
		_organs[id] = mi
	# The skull is drawn as a wire shell, so the brain shows through.
	(_organs["skull"] as MeshInstance3D).material_override = _mat(Color(0.95, 0.93, 0.85, 0.06), 1)


func _organ_color(kind: String, hit: bool) -> Color:
	var c: Color = Anatomy.XRAY_COLORS.get(kind, Color.WHITE)
	return Color(c.r, c.g, c.b, 1.0) if hit else Color(c.r * 0.6, c.g * 0.6, c.b * 0.6, 0.14)


func _mat(c: Color, prio: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = true
	m.render_priority = prio
	m.albedo_color = c
	return m


# ------------------------------------------------------------------ hits in

## Ballistics.impact. World hits by our bullets are remembered (a person hit later by the
## same bullet shows "through drywall"); hits on a person start (or add to) a view.
func on_impact(info: Dictionary) -> void:
	if shooter == RID():
		var pl := get_tree().get_first_node_in_group("player") as CollisionObject3D
		if pl:
			shooter = pl.get_rid()
	if shooter == RID() or info.get("shooter", RID()) != shooter:
		return
	var bid: int = info.get("bullet", 0)
	var hb := info.collider as Hitbox
	if hb == null or not is_instance_valid(hb) or not hb.has_anatomy:
		if bid != 0 and info.result in ["penetrated", "ricochet"]:
			if not _barriers.has(bid):
				_barriers[bid] = []
			_barriers[bid].append([String(info.material), info.thickness_mm, info.result])
			_barrier_age[bid] = 0.0
		return
	var inv := hb.global_transform.affine_inverse()
	var p: Vector3 = info.position
	var dir: Vector3 = info.direction
	var end := p
	match info.result:
		"penetrated":
			end = info.exit_pos
		"stopped":
			end = p + dir * (info.depth_mm / 1000.0)
	var a: Vector3 = hb.to_rig * (inv * p)
	var b: Vector3 = hb.to_rig * (inv * end)
	var rdir: Vector3 = (hb.to_rig.basis * (inv.basis * dir)).normalized()
	if a.distance_to(b) < 0.002:
		b = a + rdir * 0.002
	var receiver: Node = hb.receiver
	if _pending.is_empty() or _pending.receiver != receiver:
		if not _pending.is_empty():
			_show(_pending)      # a different person: show what we had first
		_pending = {receiver = receiver, segs = []}
	_pending.segs.append({a = a, b = b, dir = rdir, bullet = bid, result = info.result, zone = info.zone,
		ammo = info.ammo, speed_in = info.speed_in, speed_out = info.get("speed_out", 0.0), distance = info.distance,
		thickness_mm = info.thickness_mm, depth_mm = info.depth_mm, organs = info.get("organs", []),
		damage = info.damage, expanded = info.expanded, fragmented = info.fragmented, yaw = info.yaw,
		deformed = info.deformed, barriers = _barriers.get(bid, []).duplicate(), armor = info.get("armor", {}).duplicate()})
	_pending_t = GATHER


func _process(delta: float) -> void:
	if _pending_t >= 0.0:
		_pending_t -= delta
		if _pending_t < 0.0:
			_show(_pending)
			_pending = {}
	for bid in _barrier_age.keys():
		_barrier_age[bid] += delta
		if _barrier_age[bid] > 2.0:
			_barrier_age.erase(bid)
			_barriers.erase(bid)
	if not visible:
		return
	_t += delta
	if not hold:
		if _t > SHOW_TIME + FADE or not Settings.hit_cam:
			visible = false
			return
		modulate.a = clampf((SHOW_TIME + FADE - _t) / FADE, 0.0, 1.0)
	_animate()


# ------------------------------------------------------------------ the view

## Show one hit from the history (the hit log), held on screen.
func replay(rec: Dictionary) -> void:
	hold = true
	_show({segs = rec.segs, rec = rec})


func _show(shot: Dictionary) -> void:
	var segs: Array = shot.segs
	if segs.is_empty():
		return
	var rec: Dictionary = shot.get("rec", {})
	if rec.is_empty():
		# A new hit: into the history, then onto the screen if the box is on.
		rec = _text_for(shot)
		rec.segs = segs
		rec.n = (history[-1].n + 1) if not history.is_empty() else 1
		history.append(rec)
		if history.size() > HISTORY_MAX:
			history.pop_front()
		logged.emit(rec)
		if not Settings.hit_cam:
			return
	for p in _paths:
		(p.mi as Node).queue_free()
	for m in _marks:
		(m.mi as Node).queue_free()
	_paths.clear()
	_marks.clear()
	_lit.clear()
	for id: String in _organs:
		var o: Array = Anatomy.ORGANS[id]
		if id != "skull":
			((_organs[id] as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = _organ_color(o[1], false)
	# Each bullet: tail in, its pieces through the body (an arm, then the chest), tail out.
	var by_bullet := {}
	var order: Array = []
	for s: Dictionary in segs:
		var k: int = s.bullet if s.bullet != 0 else order.size() + 100000
		if not by_bullet.has(k):
			by_bullet[k] = []
			order.append(k)
		by_bullet[k].append(s)
	var dist := 0.0
	var pts: Array[Vector3] = []
	var dsum := Vector3.ZERO
	for k in order:
		var list: Array = by_bullet[k]
		var first: Dictionary = list[0]
		var last: Dictionary = list[-1]
		var start := dist
		_add_path(first.a - first.dir * TAIL_IN, first.a, start, Color(C_PATH.r, C_PATH.g, C_PATH.b, 0.45), 0.006)
		var at := start + TAIL_IN
		for i in list.size():
			var s: Dictionary = list[i]
			if i > 0:
				var prev: Dictionary = list[i - 1]
				var gap := (prev.b as Vector3).distance_to(s.a)
				_add_path(prev.b, s.a, at, Color(C_PATH.r, C_PATH.g, C_PATH.b, 0.45), 0.006)
				at += gap
			var len := (s.a as Vector3).distance_to(s.b)
			_add_path(s.a, s.b, at, C_PATH, 0.011)
			for h: Dictionary in s.organs:
				_lit.append([h.id, at + float(h.at_mm) / 1000.0])
			at += len
			pts.append(s.a)
			pts.append(s.b)
			dsum += s.dir
		if last.result == "penetrated":
			_add_path(last.b, last.b + last.dir * TAIL_OUT, at, Color(C_PATH.r, C_PATH.g, C_PATH.b, 0.35), 0.006)
			at += TAIL_OUT
		else:
			_add_mark(last.b, at, C_STOP, 0.022)
		_add_mark(first.a, start + TAIL_IN, Color(1, 1, 1, 0.9), 0.014)
		dist = at
	_total = maxf(dist, 0.01)
	# Camera: side-on to the path, so it crosses the picture; far enough to see it all.
	_center = Vector3.ZERO
	for p in pts:
		_center += p
	_center /= pts.size()
	var d := dsum.normalized() if dsum.length() > 0.01 else Vector3.FORWARD
	_side = d.cross(Vector3.UP)
	if _side.length() < 0.25:
		_side = d.cross(Vector3.RIGHT)
	_side = _side.normalized()
	var ext := 0.18
	for p in pts:
		ext = maxf(ext, p.distance_to(_center) + 0.12)
	for s: Dictionary in segs:
		ext = maxf(ext, (s.a - s.dir * TAIL_IN * 0.6).distance_to(_center))
	_dist = ext / tan(deg_to_rad(_cam.fov / 2.0)) * 1.4
	_t = 0.0
	modulate.a = 1.0
	_title.text = rec.title
	_title.add_theme_color_override("font_color", rec.color)
	_text.text = rec.body
	visible = true
	_animate()


func _add_path(a: Vector3, b: Vector3, start: float, c: Color, w: float) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	mi.mesh = bm
	mi.material_override = _mat(c, 3)
	mi.visible = false
	_world.add_child(mi)
	_paths.append({mi = mi, a = a, b = b, start = start, len = a.distance_to(b), w = w})


func _add_mark(p: Vector3, at: float, c: Color, s: float) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * s
	mi.mesh = bm
	mi.material_override = _mat(c, 4)
	mi.position = p
	mi.rotation = Vector3(0.6, 0.8, 0.0)
	mi.visible = false
	_world.add_child(mi)
	_marks.append({mi = mi, at = at})


func _animate() -> void:
	var drawn := clampf(_t / DRAW_TIME, 0.0, 1.0) * _total
	for p: Dictionary in _paths:
		var mi: MeshInstance3D = p.mi
		var l := clampf(drawn - p.start, 0.0, p.len)
		mi.visible = l > 0.0005
		if not mi.visible:
			continue
		var a: Vector3 = p.a
		var dir: Vector3 = ((p.b as Vector3) - a).normalized()
		var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
		var x := up.cross(dir).normalized()
		var y := dir.cross(x)
		mi.transform = Transform3D(Basis(x * p.w, y * p.w, dir * l), a + dir * l / 2.0)
	for m: Dictionary in _marks:
		(m.mi as MeshInstance3D).visible = drawn >= m.at
	for e: Array in _lit:
		if drawn >= e[1]:
			var o: Array = Anatomy.ORGANS[e[0]]
			var c := _organ_color(o[1], true)
			if e[0] == "skull":
				c.a = 0.5
			((_organs[e[0]] as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = c
	# A slow swing round the hit while it's up.
	var swing := sin(_t * 0.5) * 0.35
	var side := _side.rotated(Vector3.UP, swing) if absf(_side.y) < 0.9 else _side
	_cam.look_at_from_position(_center + (side + Vector3.UP * 0.22).normalized() * _dist, _center, Vector3.UP if absf(side.y) < 0.9 else Vector3.FORWARD)


## The words for a hit, worked out when it happens (the person may be gone by the replay):
## title, its color, the body text and a one-line summary for the hit log's list.
func _text_for(shot: Dictionary) -> Dictionary:
	var segs: Array = shot.segs
	var r: Node = shot.receiver
	var zones: Array[String] = []
	var dmg := 0.0
	var organs: Array[String] = []
	var bullets := {}
	for s: Dictionary in segs:
		var z: String = (s.zone as String).replace("_l", " (L)").replace("_r", " (R)").to_upper()
		if not z in zones:
			zones.append(z)
		dmg += s.damage
		bullets[s.bullet] = true
		for h: Dictionary in s.organs:
			var o: Array = Anatomy.ORGANS[h.id]
			var c: Color = Anatomy.XRAY_COLORS.get(o[1], Color.WHITE)
			var tag := "[color=#%s]%s[/color]" % [c.to_html(false), h.name]
			if not tag in organs:
				organs.append(tag)
	var status := "HIT"
	var col := Color(0.95, 0.95, 0.9)
	if is_instance_valid(r):
		var dm = r.get("damage") if r.get("damage") is DamageModel else r.get("model")
		var dead: bool = r.get("dead") == true or (dm is DamageModel and dm.dead)
		if dead:
			status = "KILL"
			col = Color(1.0, 0.25, 0.2)
		elif r.has_method("downed") and r.downed():
			status = "DOWN"
			col = Color(1.0, 0.6, 0.15)
	var f: Dictionary = segs[0]
	var last: Dictionary = segs[-1]
	for s: Dictionary in segs:
		if s.bullet == f.bullet:
			last = s
	var plate_held := true            # every hit this time was stopped by a plate
	for s: Dictionary in segs:
		plate_held = plate_held and s.result == "plate"
	if plate_held and status == "HIT":
		status = "PLATE"
		col = Color(0.55, 0.78, 1.0)
	var title := "%s  —  %s" % [" / ".join(zones), status]
	var a: AmmoType = f.ammo
	var lines: Array[String] = []
	var spd := "%s ft/s" % _n(AmmoType.ms_to_fps(f.speed_in))
	if last.result == "penetrated":
		spd += " → %s ft/s" % _n(AmmoType.ms_to_fps(last.speed_out))
	lines.append("[b]%s[/b]   %s   at %s" % [a.short_name if a else "?", spd, Units.feet(f.distance)])
	if bullets.size() > 1:
		lines.append("%d pellets hit" % bullets.size())
	var through := 0.0
	for s: Dictionary in segs:
		if s.bullet == f.bullet:
			through += s.thickness_mm if s.result == "penetrated" else s.depth_mm
	match last.result:
		"penetrated":
			lines.append("Through and through: %s of body" % Units.inches(through))
		"stopped":
			lines.append("Stopped inside after %s" % Units.inches(through))
		"ricochet":
			lines.append("Glanced off")
		"plate":
			lines.append("Stopped by the plate")
	var ar: Dictionary = f.get("armor", {})
	if not ar.is_empty():
		var plate := "Level %s %s plate (%s)" % [ar.level, {aramid = "soft", steel = "steel", pe = "polyethylene", ceramic = "ceramic"}[ar.material], ar.side]
		var wear := "%d%% → %d%%" % [roundi(ar.cond_before * 100.0), roundi(ar.cond_after * 100.0)]
		if ar.stopped:
			lines.append("[color=#8cf]%s held: blunt trauma only[/color]  [color=#aab]plate %s[/color]" % [plate, wear])
			if not (ar.spall as Dictionary).is_empty():
				lines.append("[color=#fa6]Spall off the steel into the %s[/color]" % String(ar.spall.zone).replace("_l", " (L)").replace("_r", " (R)").replace("arm", "arm"))
		else:
			lines.append("[color=#f96]Through the %s%s[/color]  [color=#aab]plate %s[/color]" % [plate, ": worn out" if ar.worn_out else "", wear])
	var flags: Array[String] = []
	if f.expanded:
		flags.append("expanded")
	if f.fragmented:
		flags.append("fragmented")
	if f.yaw != "":
		flags.append("tumbled")
	if f.deformed:
		flags.append("deformed")
	if not flags.is_empty():
		lines[-1] += "  [color=#aab]%s[/color]" % ", ".join(flags)
	if not (f.barriers as Array).is_empty():
		var bs: Array[String] = []
		for e: Array in f.barriers:
			bs.append(("%s (%s)" % [String(e[0]).replace("_", " "), Units.inches(e[1])]) if e[2] == "penetrated" else "a ricochet off %s" % String(e[0]).replace("_", " "))
		lines.append("[color=#aab]First through:[/color] " + ", ".join(bs))
	if not plate_held:
		lines.append(", ".join(organs) if not organs.is_empty() else "[color=#aab]No organs or bones hit[/color]")
	lines.append("[color=#aab]Damage: %d HP[/color]" % roundi(dmg))
	var line := "%s  —  %s   %s at %s" % [" / ".join(zones), status, a.short_name if a else "?", Units.feet(f.distance)]
	if not ar.is_empty():
		line += "   [%s %s]" % [ar.level, "held" if ar.stopped else "through"]
	return {title = title, color = col, body = "\n".join(lines), line = line}


static func _n(v: float) -> String:
	var s := str(roundi(v))
	return s.substr(0, s.length() - 3) + "," + s.substr(s.length() - 3) if s.length() > 3 else s
