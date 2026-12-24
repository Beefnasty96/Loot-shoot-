class_name HouseFurniture
extends RefCounted
## What a generated house's furniture looks like. The plain catalogue (Furniture) still
## decides everything that matters to play: which pieces, how big, and their colliders.
## dress() then takes the plain boxes' pictures off a piece and hangs modelled ones
## (HouseKit) on it, stretched to its size, so layouts, cover and paths stay as they were.
##
## Each house has its own woods, fabrics, bedding, cabinets and appliances, picked to match
## what the plain catalogue picked. Everything here is chosen with its own dice (`_dice`),
## never the generator's, so a seed keeps its house.

const SKIN := 0.02            ## The floors' finish stands this far above the storey's height.
const WOODS := {f_oak = "wood_oak", f_cherry = "wood_cherry", f_pine = "wood_pine", f_walnut = "wood_walnut", f_whitewash = "wood_white"}
const CLOTH := {"405247": "green", "d9ccad": "cream", "4d4d73": "navy", "8c6b52": "brown", "803338": "burgundy"}
const DARK_LACQUER := Color("#1c1512")

var kit: HouseKit
var plain: Furniture
var far := 1.0                ## Neighbours' things stop drawing sooner.
var roles := {}
var _dice := RandomNumberGenerator.new()
var _beds := "a"
var _chairs := "a"
var _lamps := "a"
var _tables := "a"
var _sofas := "a"
var _room_cloth := {}         ## Room -> its upholstery: one suite, not a jumble.
var _last_poster := 0
var _last_picture := 0
var _dryer := {}
var _deck: Array = []         ## Things for the worktops, each at most once a house.
var _box := AABB()
var _none := true


func _init(house_kit: HouseKit, catalogue: Furniture, seed_v: int, is_main: bool) -> void:
	kit = house_kit
	plain = catalogue
	_dice.seed = seed_v
	far = 1.0 if is_main else 0.55
	var w1 := _wood(plain.wood)
	var w2 := _wood(plain.wood2)
	if w2 == w1:
		w2 = CabinKit.material("wood_walnut" if w1 != CabinKit.material("wood_walnut") else "wood_oak")
	roles = {wood1 = w1, wood2 = w2}
	roles.cab = w1 if _dice.randf() < 0.5 else HouseKit.tinted("satin", [Color("#ece8dd"), Color("#e9dfc6"), Color("#dfe3dc")][_dice.randi() % 3])
	var ac := (plain.appliance as StandardMaterial3D).albedo_color
	roles.appl = HouseKit.tinted("satin", Color("#26272a") if ac.v < 0.3 else ac)
	var c1 := _cloth(plain.fabrics[_dice.randi() % plain.fabrics.size()])
	roles.fab = c1
	roles.fab2 = _other_cloth(c1)
	roles.sheet = HouseKit.tinted("quilted", Color("#dcd6c6"))
	roles.curtain = HouseKit.tinted("weave", [Color("#e9e4d6"), Color("#b9cdd0"), Color("#d9c3b4"), Color("#c6d0b4")][_dice.randi() % 4], true)
	roles.brick = HouseKit.tinted("brick", [Color("#b5674f"), Color("#a9785c"), Color("#c98a6c"), Color("#efeae0")][_dice.randi() % 4])
	roles.rug = CabinKit.material("rug_persian")
	_beds = _ab()
	_chairs = _ab()
	_lamps = _ab()
	_tables = _ab()
	_sofas = _ab()
	_last_poster = _dice.randi() % 6
	_last_picture = _dice.randi() % 8


func _ab() -> String:
	return "a" if _dice.randf() < 0.5 else "b"


# ------------------------------------------------------------------ what things are made of

func _name_of(m: Material) -> String:
	return String(plain.k._mats.find_key(m)) if m in plain.k._mats.values() else ""


func _wood(m: Material) -> Material:
	var n: String = WOODS.get(_name_of(m), "")
	return CabinKit.material(n) if n != "" else HouseKit.uploaded(m, 0.9)


func _cloth(m: Material) -> Material:
	var n := _name_of(m)               # "fab_1_405247ff" / "plaid_0_803338ff"
	if n == "":
		return HouseKit.uploaded(m, 0.4)
	return CabinKit.material("fab_%s_%s" % ["plaid" if n.begins_with("plaid") else "floral", CLOTH.get(n.get_slice("_", 2).left(6), "cream")])


func _other_cloth(c: Material) -> Material:
	for f: Material in plain.fabrics:
		var o := _cloth(f)
		if o != c:
			return o
	return CabinKit.material("fab_plaid_cream" if c != CabinKit.material("fab_plaid_cream") else "fab_plaid_navy")


## The upholstery of a room: whatever its first piece was covered in.
func _suite(r: Dictionary, n: Node3D) -> Dictionary:
	if not _room_cloth.has(r.name):
		var c: Material = roles.fab
		for mi in _plain_meshes(n):
			if mi.material_override in plain.fabrics:
				c = _cloth(mi.material_override)
		_room_cloth[r.name] = {fab = c, fab2 = _other_cloth(c)}
	return _room_cloth[r.name]


func _bedding(n: Node3D, w: float) -> Dictionary:
	var c := Color("#dcd6c6")
	for mi in _plain_meshes(n):
		if mi.material_override in plain.sheets:
			c = (mi.material_override as StandardMaterial3D).albedo_color
	var p := _dice.randf()
	if w < 1.2 and p < 0.45:
		return {sheet = CabinKit.material("sheet_kid")}
	if p < 0.60:
		return {sheet = HouseKit.tinted("quilted", c.lerp(Color.WHITE, 0.15))}
	if p < 0.78:
		return {sheet = HouseKit.tinted("sheet_stripe", c.lerp(Color.WHITE, 0.45))}
	return {sheet = _cloth(plain.fabrics[_dice.randi() % plain.fabrics.size()])}


# ------------------------------------------------------------------ taking the plain look off

func _plain_meshes(n: Node3D) -> Array:
	return n.find_children("*", "MeshInstance3D", true, false).filter(func(m: Node) -> bool: return not (m.get_parent() is GlassPane or m.get_parent().get_parent() is GlassPane))


## The colour of the plain mesh whose material's name starts with `prefix`.
func _colour(n: Node3D, prefix: String, or_else := Color.WHITE) -> Color:
	for mi: MeshInstance3D in _plain_meshes(n):
		if _name_of(mi.material_override).begins_with(prefix):
			return (mi.material_override as StandardMaterial3D).albedo_color
	return or_else


func _has(n: Node3D, m: Material) -> bool:
	return m != null and _plain_meshes(n).any(func(mi: MeshInstance3D) -> bool: return mi.material_override == m)


func _has_named(n: Node3D, mat_name: String) -> bool:
	return _has(n, plain.k._mats.get(mat_name))


func _bodies(n: Node3D) -> Array:
	return n.get_children().filter(func(c: Node) -> bool: return c is StaticBody3D and not c is LightFixture)


## Is there a window in the wall a piece w wide stands against?
func _window_behind(r: Dictionary, n: Node3D, w: float) -> bool:
	var back := -n.basis.z
	var side := ("xmin" if back.x < 0.0 else "xmax") if absf(back.x) > 0.5 else ("zmin" if back.z < 0.0 else "zmax")
	var along := n.position.x if absf(back.z) > 0.5 else n.position.z
	return r.openings.any(func(o: Dictionary) -> bool: return o.kind == "window" and o.side == side and absf(o.c - along) < (o.w + w) / 2.0 - 0.05)


## Is something tall standing in front of a picture about to go up?
func _behind_something(r: Dictionary, n: Node3D, w: float) -> bool:
	var spot := n.global_transform * AABB(Vector3(-w / 2.0, 1.25, -0.02), Vector3(w, 0.6, 0.10))
	return kit.kit.furniture_log.any(func(e: Dictionary) -> bool: return e.room == r and e.fn not in ["poster", "picture"] and (e.aabb as AABB).intersects(spot))


func _strip(n: Node3D) -> void:
	for mi in _plain_meshes(n):
		if is_instance_valid(mi):      # a poster's title goes with the poster
			mi.free()


## Other colliders than the plain catalogue's: [[size or hull points, middle, what it is to a bullet], ...]
func _solids(n: Node3D, list: Array) -> void:
	for b: Node in _bodies(n):
		b.free()
	for s: Array in list:
		var shape: Shape3D
		if s[0] is Vector3:
			shape = BoxShape3D.new()
			(shape as BoxShape3D).size = s[0]
		else:
			shape = ConvexPolygonShape3D.new()
			(shape as ConvexPolygonShape3D).points = PackedVector3Array(s[0])
		var body := StaticBody3D.new()
		body.set_meta("material", s[2])
		body.position = s[1]
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		n.add_child(body)


func _hang(n: Node3D, name: String, at := Vector3.ZERO, rot := 0.0, scale := Vector3.ONE, extra := {}, counts := true) -> void:
	var b := kit.hang(n, name, at, rot, scale, roles if extra.is_empty() else roles.merged(extra, true), far)
	if counts:
		_box = b if _none else _box.merge(b)
		_none = false


# ------------------------------------------------------------------ the pieces

## Take over a piece the catalogue has just built on `n` (w along its wall, d deep).
## Leaves on it, as "look_box", the space it takes (world): what the plain one took, so the
## generator keeps or drops it as it always has.
func dress(r: Dictionary, n: Node3D, fn: String, args: Array) -> void:
	if not has_method("_" + fn):
		return
	_box = AABB()
	_none = true
	var was := _plain_box(n)
	var first := kit.hung_count()
	var w: float = args[1] if args.size() > 1 else 0.0
	var d: float = args[2] if args.size() > 2 and args[2] is float else 0.0
	call("_" + fn, r, n, w, d, args.slice(3))
	if not _none and fn != "car":          # (its door mirrors stick out of its box: let them)
		_fit(n, was, first)
	n.set_meta("look_box", n.global_transform * was)
	if not fn in ["rug", "picture", "poster", "ceiling_fan"]:
		n.position.y += SKIN               # stood on the floor's finish, colliders and all


## The space the plain piece's meshes take, on `n`.
func _plain_box(n: Node3D) -> AABB:
	var inv := n.global_transform.affine_inverse()
	var out := AABB()
	var none := true
	for v: VisualInstance3D in n.find_children("*", "VisualInstance3D", true, false):
		var b := inv * v.global_transform * v.get_aabb()
		out = b if none else out.merge(b)
		none = false
	return out


## Handles, mouldings and chair backs that reach past the plain piece's box: draw the whole
## thing in by that centimetre or two. A doorway may be right beside it.
func _fit(n: Node3D, was: AABB, first: int) -> void:
	var s := Vector3.ONE
	var o := Vector3.ZERO
	for a in [0, 2]:
		s[a] = clampf(was.size[a] / _box.size[a], 0.9, 1.0) if _box.size[a] > 0.0 else 1.0
		var lo: float = _box.position[a] * s[a]
		var hi: float = _box.end[a] * s[a]
		if lo < was.position[a] and hi > was.end[a]:
			o[a] = was.get_center()[a] - (lo + hi) / 2.0
		elif lo < was.position[a]:
			o[a] = was.position[a] - lo
		elif hi > was.end[a]:
			o[a] = was.end[a] - hi
	if s == Vector3.ONE and o == Vector3.ZERO:
		return
	var xf := Transform3D(Basis.from_scale(s), o)
	kit.rework(first, xf)
	for c: Node in n.get_children():
		if c is LightFixture:
			(c as Node3D).position = xf * (c as Node3D).position


func _sofa(r: Dictionary, n: Node3D, w: float, d: float, _a: Array) -> void:
	var suite := _suite(r, n)
	_strip(n)
	if w >= 1.8:
		_hang(n, "sofa3_" + _sofas, Vector3.ZERO, 0.0, Vector3(w / 2.1, 1.0, d / 0.92), suite)
	else:
		_hang(n, "sofa2_" + _sofas, Vector3.ZERO, 0.0, Vector3(w / 1.55, 1.0, d / 0.89), suite)


func _recliner(r: Dictionary, n: Node3D, _w: float, _d: float, _a: Array) -> void:
	var suite := _suite(r, n)
	_strip(n)
	_hang(n, "recliner", Vector3.ZERO, 0.0, Vector3(0.96, 0.98, 0.95), suite)


func _beanbag(_r: Dictionary, n: Node3D, _w: float, _d: float, _a: Array) -> void:
	var c := _colour(n, "beanbag_")
	_strip(n)
	_hang(n, "beanbag", Vector3.ZERO, _dice.randf_range(0, 360), Vector3.ONE * 0.95, {col = HouseKit.tinted("satin", c.lightened(0.08))})


func _coffee_table(_r: Dictionary, n: Node3D, w: float, d: float, _a: Array) -> void:
	_strip(n)
	_hang(n, "coffee_" + _tables, Vector3.ZERO, 0.0, Vector3(w / 1.11, 1.0, d / 0.61))


func _lamp(n: Node3D, at: Vector3) -> void:
	var c: Color = [Color("#4d6f8f"), Color("#e6e0cf"), Color("#7a3a30"), Color("#54705a")][_dice.randi() % 4]
	_hang(n, "lamp_" + _lamps, at, 0.0, Vector3.ONE, {col = HouseKit.tinted("satin", c)})
	_shade(n, "lamp_" + _lamps, at)


## A lamp's shade: some are on.
func _shade(n: Node3D, name: String, at: Vector3) -> void:
	if _dice.randf() < 0.45:
		kit.lit_shade(n, name, at)
	else:
		_hang(n, name + CabinKit.LAMP, at, 0.0, Vector3.ONE, {shade = HouseKit.part_material("shade_off")})


func _end_table(_r: Dictionary, n: Node3D, w: float, d: float, _a: Array) -> void:
	_strip(n)
	_hang(n, "end_" + _tables, Vector3.ZERO, 0.0, Vector3(w / 0.51, 1.0, d / 0.53))
	_lamp(n, Vector3(0, 0.6, -0.03))


func _nightstand(_r: Dictionary, n: Node3D, w: float, d: float, _a: Array) -> void:
	var radio := _has_named(n, "clock_radio")
	_strip(n)
	_hang(n, "nightstand", Vector3.ZERO, 0.0, Vector3(w / 0.482, 1.0, d / 0.43))
	_lamp(n, Vector3(0.07 if radio else 0.0, 0.6, -0.04))
	if radio:
		_hang(n, "clock_radio", Vector3(-w * 0.24, 0.6, 0.09), 12.0)


func _bookshelf(_r: Dictionary, n: Node3D, w: float, d: float, _a: Array) -> void:
	_strip(n)
	var big := w > 0.98
	_hang(n, "bookshelf_l" if big else "bookshelf_s", Vector3.ZERO, 0.0, Vector3(w / (1.12 if big else 0.85), 1.0, d / 0.32))


func _dresser(r: Dictionary, n: Node3D, w: float, d: float, _a: Array) -> void:
	var glass := _has(n, plain.mirror) and not _window_behind(r, n, w)
	var tv := _tv(n)
	_strip(n)
	var kind := "s" if w < 1.1 else ("m" if w < 1.42 else "l")
	_hang(n, "dresser_" + kind, Vector3.ZERO, 0.0, Vector3(w / {s = 0.99, m = 1.26, l = 1.59}[kind], 1.0, d / 0.50))
	if tv > 0.0:
		_crt(n, tv, Vector3(0, 0.85, 0))
		return
	if glass:
		_hang(n, "dresser_mirror", Vector3(0, 0.85, -d / 2.0 + 0.004), 0.0, Vector3(minf(w - 0.12, 1.15) / 0.95, 1.0, 1.0))
	_hang(n, "dresser_things", Vector3(0, 0.85, 0.05), 0.0, Vector3.ONE * minf(1.0, w))


func _armoire(_r: Dictionary, n: Node3D, w: float, _d: float, _a: Array) -> void:
	_strip(n)
	_hang(n, "armoire", Vector3(0, 0, -0.012), 0.0, Vector3(w / 1.06, 1.0, 0.96))


func _hutch(_r: Dictionary, n: Node3D, w: float, d: float, _a: Array) -> void:
	_strip(n)
	_hang(n, "hutch", Vector3.ZERO, 0.0, Vector3(w / 1.37, 1.0, d / 0.47))


func _sideboard(_r: Dictionary, n: Node3D, w: float, d: float, _a: Array) -> void:
	_strip(n)
	var big := w > 1.18
	_hang(n, "sideboard_l" if big else "sideboard_s", Vector3.ZERO, 0.0, Vector3(w / (1.41 if big else 0.96), 1.0, d / (0.47 if big else 0.44)))


func _toy_chest(_r: Dictionary, n: Node3D, w: float, _d: float, _a: Array) -> void:
	var c := _colour(n, "toy_")
	_strip(n)
	_hang(n, "toy_chest", Vector3.ZERO, 0.0, Vector3(w / 0.82, 1.0, 0.97), {col = HouseKit.tinted("satin", c)})


## A built-in: its drywall box stays, panelled doors in place of the mirrors.
func _closet(_r: Dictionary, n: Node3D, w: float, d: float, _a: Array) -> void:
	var inset := 0.034            # the doors and their casing stand out this far, to the front of its collider
	for mi: MeshInstance3D in _plain_meshes(n):
		if mi.material_override == plain.mirror:
			mi.free()
		else:
			mi.position += Vector3(0, -SKIN, -inset / 2.0)
			var m := BoxMesh.new()
			m.size = (mi.mesh as BoxMesh).size - Vector3(0, 0, inset)
			mi.mesh = m
			_box = AABB(Vector3(-w / 2.0, 0, -d / 2.0), Vector3(w, LevelKit.CEILING - 0.02, d))
			_none = false
	var big := w > 1.44
	_hang(n, "closet_l" if big else "closet_s", Vector3(0, 0, d / 2.0 - inset), 0.0, Vector3((w - 0.06) / (1.70 if big else 1.20), 1.0, 1.0))


func _filing_cabinet(_r: Dictionary, n: Node3D, _w: float, _d: float, _a: Array) -> void:
	_strip(n)
	_hang(n, "filing_cabinet")


func _gun_safe(_r: Dictionary, n: Node3D, _w: float, _d: float, _a: Array) -> void:
	_strip(n)
	_hang(n, "gun_safe")


## The width of the plain television in this piece, 0 if it hasn't one.
func _tv(n: Node3D) -> float:
	for b: Node in _bodies(n):
		if b.get_meta("material", "") == "crt":
			return ((b.get_child(0) as MeshInstance3D).mesh as BoxMesh).size.x
	return 0.0


func _crt(n: Node3D, size: float, at: Vector3, ears := true) -> void:
	_hang(n, "crt", at, 0.0, Vector3.ONE * (size / 0.64))
	if ears and _dice.randf() < 0.5:
		_hang(n, "rabbit_ears", at + Vector3(0, size * 0.85, 0))


func _tv_stand(_r: Dictionary, n: Node3D, w: float, d: float, _a: Array) -> void:
	var tv := _tv(n)
	_strip(n)
	_hang(n, "tvstand", Vector3.ZERO, 0.0, Vector3(w / 1.21, 1.0, d / 0.46))
	_crt(n, tv, Vector3(0, 0.55, 0))


func _entertainment_centre(_r: Dictionary, n: Node3D, w: float, d: float, _a: Array) -> void:
	var tv := _tv(n)
	_strip(n)
	_hang(n, "entertainment", Vector3.ZERO, 0.0, Vector3(w / 1.63, 1.0, d / 0.52))
	_crt(n, tv, Vector3(0, 0.52, -0.03), false)


func _desk(_r: Dictionary, n: Node3D, w: float, d: float, _a: Array) -> void:
	var pc := _has_named(n, "beige_plastic")
	_strip(n)
	var dd := d - 0.35
	var back := -d / 2.0
	var big := w > 1.28
	_hang(n, "desk_l" if big else "desk_s", Vector3(0, 0, back), 0.0, Vector3(w / (1.45 if big else 1.15), 1.0, dd / (0.68 if big else 0.62)))
	if pc:
		_hang(n, "desk_pc", Vector3(-0.1, 0.765, back + 0.215))
	else:
		_hang(n, "desk_things", Vector3(-0.08, 0.765, back + dd / 2.0))
	_hang(n, "chair_office", Vector3(-0.1, 0, d / 2.0 - 0.29), 180.0 + _dice.randf_range(-14, 14), Vector3(0.92, 1.0, 0.92))


func _floor_lamp(_r: Dictionary, n: Node3D, _w: float, _d: float, _a: Array) -> void:
	_strip(n)
	_hang(n, "floor_lamp")
	_shade(n, "floor_lamp", Vector3.ZERO)


func _plant(r: Dictionary, n: Node3D, _w: float, _d: float, _a: Array) -> void:
	_strip(n)
	# Leaves reach further than the pot: lean them out of the corner it stands in.
	var at := n.position
	var away := Vector3.ZERO
	away.x = 0.09 if at.x - r.x0 < 0.5 else (-0.09 if r.x1 - at.x < 0.5 else 0.0)
	away.z = 0.09 if at.z - r.z0 < 0.5 else (-0.09 if r.z1 - at.z < 0.5 else 0.0)
	_hang(n, "plant_" + _ab(), n.basis.inverse() * away, _dice.randf_range(0, 360), Vector3(0.88, 1.0, 0.88))


func _piano(_r: Dictionary, n: Node3D, _w: float, _d: float, _a: Array) -> void:
	var black := _has_named(n, "piano")
	_strip(n)
	_hang(n, "piano", Vector3.ZERO, 0.0, Vector3.ONE, {wood2 = HouseKit.tinted("satin", DARK_LACQUER) if black else roles.wood1})


func _fireplace(_r: Dictionary, n: Node3D, w: float, d: float, _a: Array) -> void:
	_strip(n)
	_hang(n, "fireplace", Vector3(0, -SKIN, 0))
	_hang(n, "hearth", Vector3.ZERO, 0.0, Vector3.ONE, {}, false)
	# Its box with the opening left out, and the grate.
	var ow := 0.86
	var h := LevelKit.CEILING
	var side := (w - ow) / 2.0
	_solids(n, [
		[Vector3(side, h, d), Vector3(-(ow + side) / 2.0, h / 2.0, 0), "brick"],
		[Vector3(side, h, d), Vector3((ow + side) / 2.0, h / 2.0, 0), "brick"],
		[Vector3(ow, h - 0.8, d), Vector3(0, (h + 0.8) / 2.0, 0), "brick"],
		[Vector3(ow, 0.1, d), Vector3(0, 0.05, 0), "brick"],
		[Vector3(ow, 0.7, 0.05), Vector3(0, 0.45, -d / 2.0 + 0.025), "brick"],
		[Vector3(0.5, 0.2, 0.26), Vector3(0, 0.2, -0.02), "wood"],
	])


func _rug(_r: Dictionary, n: Node3D, w: float, d: float, _a: Array) -> void:
	var c := _colour(n, "rug_")
	_strip(n)
	var kind := "rug_navy" if c.b > c.r else ("rug_persian" if c.r > c.g + 0.15 else ("rug_geo" if _dice.randf() < 0.6 else "rug_persian"))
	# The weave runs the long way.
	if w >= d:
		_hang(n, "rug", Vector3(0, SKIN, 0), 0.0, Vector3(w, 1.0, d), {rug = CabinKit.material(kind)})
	else:
		_hang(n, "rug", Vector3(0, SKIN, 0), 90.0, Vector3(d, 1.0, w), {rug = CabinKit.material(kind)})
	kit.rug(n, Vector2(w, d))


func _poster(r: Dictionary, n: Node3D, w: float, _d: float, _a: Array) -> void:
	_strip(n)
	if _behind_something(r, n, w):
		return
	_last_poster = (_last_poster + 1) % 6
	_hang(n, "poster_%d" % _last_poster, Vector3(0, 0, -0.004))


func _picture(r: Dictionary, n: Node3D, w: float, _d: float, _a: Array) -> void:
	_strip(n)
	if _behind_something(r, n, w):
		return
	_last_picture = (_last_picture + 1 + _dice.randi() % 2) % 8
	var s := (w + 0.08) / 0.66
	_hang(n, "picture_%d" % _last_picture, Vector3(0, 1.55 * (1.0 - s), -0.007), 0.0, Vector3(s, s, 1.0))


func _ceiling_fan(_r: Dictionary, n: Node3D, _w: float, _d: float, _a: Array) -> void:
	_strip(n)
	_hang(n, "ceiling_fan", Vector3(0, LevelKit.CEILING - 0.016, 0), _dice.randf_range(0, 72))


func _bed(_r: Dictionary, n: Node3D, w: float, d: float, _a: Array) -> void:
	var iron := _has(n, plain.black)
	var cover := _bedding(n, w)
	_strip(n)
	var kind := "twin" if w < 1.2 else ("full" if w < 1.45 else ("queen" if w < 1.7 else "king"))
	var size: Vector2 = {twin = Vector2(0.99, 1.95), full = Vector2(1.37, 1.95), queen = Vector2(1.52, 2.03), king = Vector2(1.93, 2.03)}[kind]
	_hang(n, "bed_%s_%s" % [kind, "b" if iron else "a"], Vector3.ZERO, 0.0, Vector3(w / size.x, 1.0, d / size.y), cover)


func _crib(_r: Dictionary, n: Node3D, _w: float, _d: float, _a: Array) -> void:
	_strip(n)
	_hang(n, "crib", Vector3.ZERO, 0.0, Vector3.ONE, {sheet = CabinKit.material("sheet_kid")})


# ------------------------------------------------------------------ kitchen

func _counter(_r: Dictionary, n: Node3D, w: float, d: float, a: Array) -> void:
	var uppers: bool = a[0] if a.size() > 0 else true
	var sink: bool = a[1] if a.size() > 1 else false
	_strip(n)
	var back := -d / 2.0
	var z := back + 0.29
	if sink:
		var sw := 0.9
		var side := (w - sw) / 2.0
		if side < 0.28:
			sw = w
			side = 0.0
		_hang(n, "base_sink", Vector3(0, 0, z), 0.0, Vector3(sw / 0.9, 1.0, 1.0))
		if side > 0.0:
			_run(n, -w / 2.0, -sw / 2.0, z, 0.0, 1.0)
			_run(n, sw / 2.0, w / 2.0, z, 0.0, 1.0)
		_top(n, w, d, true)
		_hang(n, "sink_bowl", Vector3(0, 0.90, 0))
		if side > 0.45:
			_hang(n, "dishrack", Vector3(0.62, 0.90, 0.0), 0.0, Vector3(0.95, 1, 1))
			_hang(n, "papertowel", Vector3(-0.52, 0.90, back + 0.14))
	else:
		_run(n, -w / 2.0, w / 2.0, z, 0.0, 1.0)
		_top(n, w, d, false)
		_clutter(n, w, back)
	if uppers:
		var k := maxi(1, roundi(w / 0.5))
		for i in k:
			var s := w / k / 0.5
			_hang(n, "upper", Vector3(-w / 2.0 + w * (i + 0.5) / k, 0, back), 0.0, Vector3(s if i % 2 == 0 else -s, 1.0, 1.0))


## Base cabinets side by side from x0 to x1, one of them drawers.
func _run(n: Node3D, x0: float, x1: float, z: float, rot: float, deep: float) -> void:
	var k := maxi(1, roundi((x1 - x0) / 0.5))
	var step := (x1 - x0) / k
	var drawers := _dice.randi() % k if (k > 1 or _dice.randf() < 0.4) else -1
	for i in k:
		var s := step / 0.5
		_hang(n, "base_drawers" if i == drawers else "base_door", Vector3(x0 + step * (i + 0.5), 0, z), rot, Vector3(s if i % 2 == 0 else -s, 1.0, deep))


## The worktop (solid, so bullets meet it where it's drawn) with its upstand; round the sink's hole if there's one.
func _top(n: Node3D, w: float, d: float, hole: bool, upstand := true) -> void:
	var k := kit.kit
	var m := plain.counter_top
	var full := w + 0.02
	if hole:
		var hw := 0.78
		var hd := 0.44
		for s in [-1.0, 1.0]:
			k.box(Vector3((full - hw) / 2.0, 0.04, d), Vector3(s * (full + hw) / 4.0, 0.88, 0), m, "wood", 0.0, true, n)
			k.box(Vector3(hw, 0.04, (d - hd) / 2.0), Vector3(0, 0.88, s * (d + hd) / 4.0), m, "wood", 0.0, true, n)
	else:
		k.box(Vector3(full, 0.04, d), Vector3(0, 0.88, 0), m, "wood", 0.0, true, n)
	if upstand:
		k.box(Vector3(full, 0.09, 0.018), Vector3(0, 0.945, -d / 2.0 + 0.009), m, "wood", 0.0, false, n)
	_box = _box.merge(AABB(Vector3(-full / 2.0, 0, -d / 2.0), Vector3(full, 0.99, d)))


## A few things along the back of the worktop, each at most once a kitchen or so.
func _clutter(n: Node3D, w: float, back: float) -> void:
	var x := -w / 2.0 + 0.10
	while true:
		if _deck.is_empty():
			_deck = [["microwave", 0.52, 0.19], ["canisters", 0.49, 0.10], ["toaster", 0.31, 0.14], ["coffeemaker", 0.21, 0.15], ["counter_clutter", 0.66, 0.17]]
		var pick := -1
		var from := _dice.randi() % _deck.size()
		for i in _deck.size():
			var j := (from + i) % _deck.size()
			if x + _deck[j][1] < w / 2.0 - 0.06:
				pick = j
				break
		if pick < 0:
			return
		var e: Array = _deck.pop_at(pick)
		var b := HouseKit.size_of(e[0])
		_hang(n, e[0], Vector3(x - b.position.x, 0.90, back + e[2] + 0.03), 0.0)
		x += e[1] + _dice.randf_range(0.10, 0.45)


func _island(_r: Dictionary, n: Node3D, w: float, d: float, _a: Array) -> void:
	_strip(n)
	var deep := (d - 0.04) / 2.0
	_run(n, -w / 2.0, w / 2.0, deep / 2.0 - 0.01, 0.0, deep / 0.60)
	_run(n, -w / 2.0, w / 2.0, -deep / 2.0 + 0.01, 180.0, deep / 0.60)
	_top(n, w, d, false, false)
	if w > 1.3:
		_hang(n, "counter_clutter", Vector3(-w * 0.18, 0.90, 0.05), _dice.randf_range(-10, 10))


func _fridge(_r: Dictionary, n: Node3D, _w: float, _d: float, _a: Array) -> void:
	_strip(n)
	_hang(n, "fridge")


func _stove(_r: Dictionary, n: Node3D, _w: float, _d: float, _a: Array) -> void:
	_strip(n)
	_hang(n, "stove")


func _dining_set(_r: Dictionary, n: Node3D, w: float, d: float, _a: Array) -> void:
	var tw := w - 0.9 if w > 2.0 else w - 0.2
	var td := d - 1.1
	var chairs: Array = []
	for c: Node in n.get_children():
		if c is Node3D and not c is CollisionObject3D and not c is VisualInstance3D:
			chairs.append((c as Node3D).transform)
	_strip(n)
	var big := tw > 1.62
	_hang(n, "table_l" if big else "table_s", Vector3.ZERO, 0.0, Vector3(tw / (1.85 if big else 1.38), 1.0, td / (0.95 if big else 0.82)))
	for t: Transform3D in chairs:
		_hang(n, "chair_" + _chairs, t.origin, rad_to_deg(t.basis.get_euler().y) + _dice.randf_range(-5, 5))


# ------------------------------------------------------------------ bath, laundry

## Whether the wall is at the piece's -x end (else it's at +x), and whether it is at both.
func _ends(r: Dictionary, n: Node3D, w: float) -> Array:
	var gap := func(x: float) -> float:
		var p := n.transform * Vector3(x, 0, 0)
		return minf(absf(p.x - r.x0), absf(p.x - r.x1)) if absf(n.basis.x.x) > 0.5 else minf(absf(p.z - r.z0), absf(p.z - r.z1))
	var a: float = gap.call(-w / 2.0)
	var b: float = gap.call(w / 2.0)
	return [a <= b, a < 0.2 and b < 0.2]


func _toilet(_r: Dictionary, n: Node3D, _w: float, _d: float, _a: Array) -> void:
	_strip(n)
	_hang(n, "toilet", Vector3(0, 0, -0.01))


func _tub(r: Dictionary, n: Node3D, w: float, d: float, _a: Array) -> void:
	_strip(n)
	var e := _ends(r, n, w)
	var s: float = (w / 1.50) * (1.0 if e[0] else -1.0)
	_hang(n, "tub", Vector3.ZERO, 0.0, Vector3(s, 1.0, d / 0.76))
	if not e[1]:
		_hang(n, "tub_post", Vector3(signf(s) * (w / 2.0 - 0.03), 0, d / 2.0 - 0.05))


func _shower(_r: Dictionary, n: Node3D, w: float, d: float, _a: Array) -> void:
	_strip(n)
	_hang(n, "shower_fit", Vector3.ZERO, 0.0, Vector3(w / 0.9, 1.0, d / 0.9))
	_box = _box.merge(AABB(Vector3(-w / 2.0, 0, -d / 2.0), Vector3(w, 2.0, d)))


func _vanity(r: Dictionary, n: Node3D, w: float, d: float, _a: Array) -> void:
	_strip(n)
	var kind := "s" if w < 0.75 else ("m" if w < 1.2 else "l")
	var s := Vector3(w / {s = 0.60, m = 0.90, l = 1.50}[kind], 1.0, d / 0.55)
	_hang(n, "vanity_" + kind, Vector3.ZERO, 0.0, s)
	if not _window_behind(r, n, w):
		_hang(n, "bath_mirror_" + kind, Vector3(0, 0, -d / 2.0), 0.0, Vector3(s.x, 1.0, 1.0))


func _washer(r: Dictionary, n: Node3D, _w: float, _d: float, _a: Array) -> void:
	_strip(n)
	_hang(n, "dryer" if _dryer.has(r.name) else "washer")
	_dryer[r.name] = true


func _utility_sink(_r: Dictionary, n: Node3D, _w: float, _d: float, _a: Array) -> void:
	_strip(n)
	_hang(n, "utility_sink")


func _water_heater(_r: Dictionary, n: Node3D, _w: float, _d: float, _a: Array) -> void:
	_strip(n)
	_hang(n, "water_heater")


func _shelving(_r: Dictionary, n: Node3D, w: float, d: float, _a: Array) -> void:
	_strip(n)
	_hang(n, "shelving", Vector3.ZERO, 0.0, Vector3(w / 1.05, 1.0, d / 0.44))


# ------------------------------------------------------------------ hall, garage

func _bench(_r: Dictionary, n: Node3D, w: float, d: float, _a: Array) -> void:
	_strip(n)
	_hang(n, "bench_foyer", Vector3.ZERO, 0.0, Vector3(w / 0.95, 1.0, d / 0.40))


func _coat_rack(_r: Dictionary, n: Node3D, _w: float, _d: float, _a: Array) -> void:
	_strip(n)
	_hang(n, "coat_rack", Vector3.ZERO, 0.0, Vector3(0.85, 1.0, 0.95))


func _car(_r: Dictionary, n: Node3D, _w: float, _d: float, _a: Array) -> void:
	var c := _colour(n, "car_", Color("#5a1420"))
	_strip(n)
	_hang(n, "car", Vector3.ZERO, 0.0, Vector3.ONE, {car = HouseKit.tinted("satin", c.lightened(0.06))})
	# Shaped like the car: a sloping bonnet, windscreen and back window.
	var body: Array = []
	for p: Vector2 in [Vector2(-2.30, 0.20), Vector2(2.29, 0.20), Vector2(2.35, 0.46), Vector2(2.29, 0.62), Vector2(2.18, 0.71), Vector2(0.98, 0.90), Vector2(-1.42, 0.93), Vector2(-2.22, 0.88), Vector2(-2.35, 0.46)]:
		for x in [-0.89, 0.89]:
			body.append(Vector3(x, p.y, p.x))
	var cabin: Array = []
	for x in [-1.0, 1.0]:
		cabin.append_array([Vector3(x * 0.79, 0.90, -1.62), Vector3(x * 0.79, 0.90, 1.02), Vector3(x * 0.62, 1.42, -0.98), Vector3(x * 0.62, 1.42, 0.22)])
	_solids(n, [[body, Vector3.ZERO, "car"], [cabin, Vector3.ZERO, "car"]])


func _workbench(_r: Dictionary, n: Node3D, w: float, d: float, _a: Array) -> void:
	_strip(n)
	_hang(n, "workbench", Vector3(0, 0, 0.01), 0.0, Vector3(w / 2.05, 1.0, d / 0.72))


func _tool_chest(_r: Dictionary, n: Node3D, w: float, d: float, _a: Array) -> void:
	_strip(n)
	_hang(n, "tool_chest", Vector3.ZERO, 0.0, Vector3(w / 0.78, 0.9, d / 0.51))
	_solids(n, [[Vector3(w, 1.17, d), Vector3(0, 0.585, 0), "sheet_metal"]])


func _mower(_r: Dictionary, n: Node3D, _w: float, _d: float, _a: Array) -> void:
	_strip(n)
	_hang(n, "mower")


func _chest_freezer(_r: Dictionary, n: Node3D, w: float, _d: float, _a: Array) -> void:
	_strip(n)
	_hang(n, "chest_freezer", Vector3(0, 0, -0.008), 0.0, Vector3(w / 1.11, 1.0, 0.97))


func _boxes(_r: Dictionary, n: Node3D, _w: float, _d: float, _a: Array) -> void:
	var list := _bodies(n)
	_strip(n)
	for i in list.size():
		var b: StaticBody3D = list[i]
		var s: Vector3 = (b.get_children().filter(func(c: Node) -> bool: return c is CollisionShape3D)[0].shape as BoxShape3D).size
		var open: bool = i == list.size() - 1 and _dice.randf() < 0.4
		var name: String = "carton_c" if open else ["carton_a", "carton_b"][_dice.randi() % 2]
		_hang(n, name, b.position - Vector3(0, s.y / 2.0, 0), b.rotation_degrees.y, Vector3(s.x / 0.5, s.y / (0.36 if open else 0.38), s.z / 0.42))
