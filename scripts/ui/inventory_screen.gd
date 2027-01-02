class_name InventoryScreen
extends Control
## Tarkov-style inventory: worn gear on the left, the storage your gear gives you
## (rig, pockets, backpack) in the middle, and on the right whatever you're
## searching: a container, a body (its worn gear and pockets), or the ground.
## Anything put on the Ground panel is dropped at your feet when you close.
##
## Controller:  D-pad / left stick move the cursor
##              A  pick up / put down (down on another item: swap, and hold that one)
##              Y  rotate (or unload a magazine; on something medical: use it)
##              X  quick-move to the other side (or equip / take off)
##              B or Select  close
## Touch/mouse: drag an item and let go where you want it; or tap to pick up, tap to drop.
##              Drag on empty space (or the wheel) to scroll a column that's taller than the screen;
##              with a controller the cursor scrolls it.
## Drop loose rounds on a magazine to load it; drop rounds on rounds to stack them.
##
## Weapons: Primary / Holster / Sheath slots under your gear (and on bodies).
## Drop a magazine or an attachment on a gun to fit it (a magazine swaps with
## the one inside). Y on a gun opens it up: every attachment slot as a tree
## (a threaded barrel brings a muzzle slot, a rail brings a tactical slot), with
## the stats it adds up to. Parts go in and out there; required parts (barrel,
## grips, sights) can only be swapped, not left empty.

signal changed

const CELL := 52
const SLOT_SIZE := Vector2(170, 84)
const COL_EQUIP := 40.0
const COL_STORAGE := 440.0
const COL_LOOT := 1190.0
const TOP := 110.0
const BG := Color(0.07, 0.08, 0.07, 0.94)
const CELL_BG := Color(0.13, 0.14, 0.13)
const CELL_LINE := Color(0.24, 0.26, 0.23)
const ACCENT := Color(0.85, 0.78, 0.45)

const GROUND_RADIUS := 2.5

var player: Player
var source: Node                  ## LootContainer, Npc (body) or null (= the ground)
var at_bench := false              ## Opened at a workbench: any gun part can be swapped.
const FIELD_SWAP_TIME := 3.0       ## Seconds of fiddling for a rail part or suppressor on a mission.
var busy := 0.0                    ## Working on a gun: no other moves until it's done.
var container: LootContainer      ## Set when the source is a container.
var _ground: InvGrid
var _ground_nodes := {}           ## InvItem -> WorldItem already lying there

var _targets: Array = []          ## {kind: "cell"/"slot", rect, grid, cell, slot}
var _grid_rects: Array = []       ## {grid, origin, label}
var _labels: Array = []           ## {text, pos, size, color}
var _cursor := 0
var _held: InvItem
var _held_from := {}
var _mod_gun: InvItem              ## Gun opened for modding (null = panel closed).
var _dragging := false
var _press_target := -1
var _message := ""
var _message_time := 0.0
var _repeat := {}
var _busy_text := "Working on the gun..."
var _icons := {}
var _font: Font
## Each column scrolls on its own when it's taller than the screen (equipment, your
## storage, the right-hand panel). Layout positions are unscrolled ("base"); the
## cursor pulls its column along, and the wheel or a drag on empty space scrolls it.
var _scroll: Array[float] = [0.0, 0.0, 0.0]
var _content_bottom: Array[float] = [0.0, 0.0, 0.0]
var _pan_col := -1                 ## Touch/mouse drag on empty space: the column being scrolled.
var _pan_y := 0.0
var _panned := false


func _ready() -> void:
	add_to_group("inventory_screen")
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font = ThemeDB.fallback_font


func is_open() -> bool:
	return visible


func open(target: Node = null, bench := false) -> void:
	at_bench = bench
	source = target
	container = target as LootContainer
	if target == null:
		_build_ground()
	visible = true
	player.ui_locked = true
	player.sprinting = false
	_cursor = 0
	_mod_gun = null
	_scroll = [0.0, 0.0, 0.0]
	_layout()
	queue_redraw()


func close() -> void:
	if busy > 0.0:
		return
	if _held and not _return_held():
		_flash("No room to put that back. Find it a spot first.")
		return
	visible = false
	if container:
		container.closed_up()
	if source == null:
		_sync_ground()
	container = null
	source = null
	player.ui_locked = false
	changed.emit()


func _body() -> Npc:
	return source as Npc


## Grids on the other side (container, body storage, or the ground).
func _other_grids() -> Array:
	if container:
		return [container.grid]
	if _body():
		return _body().model.equipment.grids()
	if source == null and _ground:
		return [_ground]
	return []


func _build_ground() -> void:
	_ground = InvGrid.new(12, 14, "Ground")
	_ground_nodes.clear()
	for n in get_tree().get_nodes_in_group("world_item"):
		var w := n as WorldItem
		if w.is_queued_for_deletion() or w.global_position.distance_to(player.global_position) > GROUND_RADIUS:
			continue
		if _ground.auto_place(w.item):
			_ground_nodes[w.item] = w


## Make the world match the Ground panel: new items are dropped at your feet,
## items you took are removed from the floor.
func _sync_ground() -> void:
	var still := {}
	var i := 0
	for e in _ground.entries:
		var it: InvItem = e.item
		still[it] = true
		if not _ground_nodes.has(it):
			var a := TAU * (i / 7.0) + randf() * 0.4
			var r := 0.45 + (i % 3) * 0.18
			var fwd := -player.global_transform.basis.z
			var at := player.global_position + fwd * 0.35 + Vector3(cos(a), 0.0, sin(a)) * r
			WorldItem.spawn(it, at, player.get_parent())
			i += 1
	for it: InvItem in _ground_nodes:
		if not still.has(it) and is_instance_valid(_ground_nodes[it]):
			_ground_nodes[it].queue_free()
	_ground_nodes.clear()
	_ground = null


# ------------------------------------------------------------------ layout

func _equipment() -> Equipment:
	return player.character.equipment


func _layout() -> void:
	_targets.clear()
	_grid_rects.clear()
	_labels.clear()
	_label("EQUIPMENT", Vector2(COL_EQUIP, TOP - 34), 26, ACCENT)
	_layout_slots(_equipment(), Vector2(COL_EQUIP, TOP), SLOT_SIZE, 2, 14)
	var wy := TOP + 6 * (SLOT_SIZE.y + 22) + 6
	_label("WEAPONS", Vector2(COL_EQUIP, wy), 18, ACCENT)
	_layout_weapon_slots(_equipment(), Vector2(COL_EQUIP, wy + 22), Vector2(SLOT_SIZE.x * 2 + 12, 52), Vector2(SLOT_SIZE.x, 52), 13)
	_label("YOUR STORAGE", Vector2(COL_STORAGE, TOP - 34), 26, ACCENT)
	var y := _layout_storage(_equipment(), COL_STORAGE, COL_LOOT - 40, TOP)
	if y < 0:
		_label("No pockets. Wear pants, a jacket, a rig or a backpack to carry things.", Vector2(COL_STORAGE, TOP), 18, Color(0.7, 0.6, 0.5))
	if _mod_gun:
		_layout_mod_panel()
	elif _shop():
		_label("%s   -   you have $%d" % [container.title.to_upper(), _shop().money()], Vector2(COL_LOOT, TOP - 34), 26, Color(0.55, 0.9, 0.5))
		_label("Take it to buy (price on the tag). Put yours in to sell: they pay %d%% of what it's worth." % roundi(ShopCounter.sell_rate() * 100.0),
			Vector2(COL_LOOT, TOP - 8), 14, Color(0.6, 0.62, 0.57))
		_add_grid(container.grid, Vector2(COL_LOOT, TOP + 8), "")
	elif container:
		_label(container.title.to_upper(), Vector2(COL_LOOT, TOP - 34), 26, ACCENT)
		_add_grid(container.grid, Vector2(COL_LOOT, TOP), "")
	elif _body():
		_label("BODY", Vector2(COL_LOOT, TOP - 34), 26, Color(0.9, 0.5, 0.4))
		var small := Vector2(104, 66)
		_layout_slots(_body().model.equipment, Vector2(COL_LOOT, TOP), small, 4, 12)
		var bw := TOP + 3 * (small.y + 22)
		_layout_weapon_slots(_body().model.equipment, Vector2(COL_LOOT, bw + 4), Vector2(small.x * 2 + 12, 46), Vector2(small.x, 46), 12)
		var by := bw + 46 + 30 + 46 + 22
		if _layout_storage(_body().model.equipment, COL_LOOT, size.x - 20, by) < 0:
			_label("Nothing to carry things in.", Vector2(COL_LOOT, by + 10), 18, Color(0.55, 0.57, 0.52))
	elif _ground:
		_label("GROUND", Vector2(COL_LOOT, TOP - 34), 26, Color(0.7, 0.72, 0.6))
		_label("Put things here to drop them. Items lying nearby show up here.", Vector2(COL_LOOT, TOP - 8), 14, Color(0.55, 0.57, 0.52))
		_add_grid(_ground, Vector2(COL_LOOT, TOP + 8), "")
	_cursor = clampi(_cursor, 0, _targets.size() - 1)
	_scroll_bases()


# ------------------------------------------------------------------ scrolling

## Column of something laid out at x: 0 equipment, 1 your storage, 2 the right-hand panel.
static func _col_of(x: float) -> int:
	return 0 if x < COL_STORAGE - 10.0 else (1 if x < COL_LOOT - 20.0 else 2)


## Lowest y a column may show content at (above the info box, messages and hints).
func _view_bottom(col: int) -> float:
	return [size.y - 20.0, 880.0, size.y - 110.0][col]


## How far down a column can scroll.
func _max_scroll(col: int) -> float:
	return maxf(0.0, _content_bottom[col] + 12.0 - _view_bottom(col))


## Remember where everything sits unscrolled, measure each column, then scroll.
func _scroll_bases() -> void:
	_content_bottom = [0.0, 0.0, 0.0]
	for t: Dictionary in _targets:
		var r: Rect2 = t.rect
		t.base = r
		t.col = _col_of(r.position.x)
		_content_bottom[t.col] = maxf(_content_bottom[t.col], r.end.y)
	for g: Dictionary in _grid_rects:
		g.base = g.origin
		g.col = _col_of((g.origin as Vector2).x)
	for l: Dictionary in _labels:
		l.base = l.pos
		l.col = _col_of((l.pos as Vector2).x)
		l.fixed = (l.pos as Vector2).y < TOP - 6.0    # column titles and their notes stay put
		if not l.fixed:
			_content_bottom[l.col] = maxf(_content_bottom[l.col], (l.pos as Vector2).y + 8.0)
	_apply_scroll()


func _apply_scroll() -> void:
	for c in 3:
		_scroll[c] = clampf(_scroll[c], 0.0, _max_scroll(c))
	for t: Dictionary in _targets:
		var b: Rect2 = t.base
		t.rect = Rect2(b.position - Vector2(0, _scroll[t.col]), b.size)
	for g: Dictionary in _grid_rects:
		g.origin = (g.base as Vector2) - Vector2(0, _scroll[g.col])
	for l: Dictionary in _labels:
		l.pos = l.base if l.fixed else (l.base as Vector2) - Vector2(0, _scroll[l.col])
	queue_redraw()


## Scroll the cursor's column just enough to show the cursor (and the label over it).
func _follow_cursor() -> void:
	if _targets.is_empty():
		return
	var t: Dictionary = _targets[_cursor]
	var b: Rect2 = t.base
	var c: int = t.col
	var top := b.position.y - 24.0 - (TOP + 4.0)
	var bottom := b.end.y + 12.0 - _view_bottom(c)
	var want := _scroll[c]
	if top - want < 0.0:
		want = top
	elif bottom - want > 0.0:
		want = bottom
	if want != _scroll[c]:
		_scroll[c] = want
		_apply_scroll()


## The band of y a column shows content in: below the titles when scrolled, above the
## info box and hints when there's more below.
func _band(c: int) -> Vector2:
	var top := TOP + 2.0 if _scroll[c] > 0.5 else -100000.0
	var bottom := _view_bottom(c) if _scroll[c] < _max_scroll(c) - 0.5 else 100000.0
	return Vector2(top, bottom)


func _shown(r: Rect2, c: int) -> bool:
	var b := _band(c)
	return r.position.y >= b.x - 0.5 and r.end.y <= b.y + 0.5


func _scroll_by(col: int, dy: float) -> void:
	_scroll[col] += dy
	_apply_scroll()


func _layout_slots(eq: Equipment, origin: Vector2, slot_size: Vector2, cols: int, label_size: int) -> void:
	for i in Equipment.SLOTS.size():
		var slot: String = Equipment.SLOTS[i]
		var pos := origin + Vector2((i % cols) * (slot_size.x + 12), (i / cols) * (slot_size.y + 22))
		_label(Equipment.SLOT_NAMES[slot].to_upper(), pos + Vector2(0, -4), label_size, Color(0.7, 0.72, 0.66))
		_targets.append({kind = "slot", slot = slot, eq = eq, rect = Rect2(pos + Vector2(0, 4), slot_size)})


## Primary (wide) on one row, holster + sheath on the next.
func _layout_weapon_slots(eq: Equipment, origin: Vector2, wide: Vector2, small: Vector2, label_size: int) -> void:
	var rows := [[["primary", wide]], [["sidearm", small], ["melee", small]]]
	var y := origin.y
	for row: Array in rows:
		var x := origin.x
		for cell: Array in row:
			var r := Rect2(Vector2(x, y + 14), cell[1])
			_label(Equipment.WEAPON_SLOT_NAMES[cell[0]].to_upper(), Vector2(x, y + 10), label_size, Color(0.7, 0.72, 0.66))
			_targets.append({kind = "wslot", slot = cell[0], eq = eq, rect = r})
			x += (cell[1] as Vector2).x + 12
		y += (row[0][1] as Vector2).y + 22


## The gun's attachment tree, one row per slot (children indented), plus its stats.
func _layout_mod_panel() -> void:
	var g := _mod_gun
	_label("%s - MODIFY" % g.full_name().to_upper(), Vector2(COL_LOOT, TOP - 34), 26, ACCENT)
	_label("Drop parts in the slots. Y closes (on a folding stock: folds it).", Vector2(COL_LOOT, TOP - 8), 14, Color(0.55, 0.57, 0.52))
	var y := TOP + 14
	y = _layout_mod_slots(g, g, 0, y)
	var st := WeaponDB.stats(g)
	var loads := AmmoDB.all_for(st.caliber)
	var vel_text := ""
	if not loads.is_empty():
		var l0: AmmoType = loads[0]
		vel_text = "%s %d fps" % [l0.short_name, roundi(l0.muzzle_fps * l0.velocity_factor(st.barrel_in))]
	var lines := [
		"Weight %s    Ergonomics %d    Recoil %d%%" % [Units.pounds(st.weight + (g.wpn_mag.weight() if g.wpn_mag else 0.0)), roundi(st.ergo), roundi(st.recoil * 100.0)],
		"Barrel %.1f in (%s)    Loudness %d%%%s" % [st.barrel_in, vel_text, roundi(st.loudness * 100.0), "    Light" if not st.light.is_empty() else ""],
	]
	if not st.working:
		lines.append("WON'T FIRE: missing " + ", ".join(st.missing))
	for i in lines.size():
		_label(lines[i], Vector2(COL_LOOT, y + 26 + i * 26), 18, Color(1, 0.45, 0.35) if i == 2 else Color(0.85, 0.87, 0.8))


func _layout_mod_slots(gun: InvItem, owner: InvItem, depth: int, y: float) -> float:
	var sl := WeaponDB.slots_of(owner)
	for sn: String in sl:
		var x := COL_LOOT + depth * 36
		var req: bool = sl[sn].get("required", false)
		var note := ""
		if owner.mods.has(sn) and WeaponDB.part(owner.mods[sn].def.part_id).has("fold"):
			note = "   (pulled out - Y folds it)" if WeaponDB.is_extended(owner.mods[sn]) else "   (folded - Y pulls it out)"
		_label(sn.to_upper() + (" *" if req else "") + note, Vector2(x, y + 12), 13, Color(0.7, 0.72, 0.66))
		_targets.append({kind = "mod", gun = gun, owner = owner, slot = sn, rect = Rect2(Vector2(x, y + 16), Vector2(300, 50))})
		y += 76
		if owner.mods.has(sn):
			y = _layout_mod_slots(gun, owner.mods[sn], depth + 1, y)
	return y


## Rig / pockets / backpack grids of `eq`, flowing between x0 and x1. Returns the next y, or -1 if none.
func _layout_storage(eq: Equipment, x0: float, x1: float, y0: float) -> float:
	var y := y0
	var sections := [["RIG", ["vest"]], ["POCKETS", ["legs", "torso_outer", "torso_inner", "belt", "accessory"]], ["BACKPACK", ["back"]]]
	var any := false
	for sec: Array in sections:
		var grids: Array = []
		for slot: String in sec[1]:
			var g: GearInstance = eq.get_slot(slot)
			if g:
				grids.append_array(g.grids)
		if grids.is_empty():
			continue
		any = true
		_label(sec[0], Vector2(x0, y), 18, Color(0.8, 0.82, 0.75))
		y += 24
		var x := x0
		var row_h := 0.0
		for grid: InvGrid in grids:
			var w := grid.size.x * CELL
			var h := grid.size.y * CELL
			if x + w > x1 and x > x0:
				x = x0
				y += row_h + 22
				row_h = 0.0
			_add_grid(grid, Vector2(x, y + 16), grid.label)
			x += w + 12
			row_h = maxf(row_h, h + 16)
		y += row_h + 26
	if eq.pouch:
		any = true
		_label("SECURE POUCH", Vector2(x0, y), 18, Color(0.8, 0.82, 0.75))
		_label("kept if you die", Vector2(x0 + eq.pouch.size.x * CELL + 14, y + 40), 14, Color(0.6, 0.62, 0.57))
		_add_grid(eq.pouch, Vector2(x0, y + 24), "")
		y += 24 + eq.pouch.size.y * CELL + 26
	return y if any else -1.0


func _label(text: String, pos: Vector2, size: int, color: Color) -> void:
	_labels.append({text = text, pos = pos, size = size, color = color})


func _add_grid(grid: InvGrid, origin: Vector2, label: String) -> void:
	_grid_rects.append({grid = grid, origin = origin, label = label})
	for y in grid.size.y:
		for x in grid.size.x:
			_targets.append({kind = "cell", grid = grid, cell = Vector2i(x, y), rect = Rect2(origin + Vector2(x, y) * CELL, Vector2(CELL, CELL))})


func _grid_origin(grid: InvGrid) -> Vector2:
	for g in _grid_rects:
		if g.grid == grid:
			return g.origin
	return Vector2(-9999, -9999)


func _is_player_grid(grid: InvGrid) -> bool:
	return grid in _equipment().grids()


# ------------------------------------------------------------------ drawing

func _icon(item: InvItem) -> Texture2D:
	var path := item.def.icon_path
	if not _icons.has(path):
		_icons[path] = load(path) if ResourceLoader.exists(path) else null
	return _icons[path]


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	# Header: load.
	var kg := player.carried_weight()
	var status := Encumbrance.status(player.felt_weight())
	var col := Color(0.85, 0.9, 0.8) if status == "" else (Color(1, 0.8, 0.3) if status == "HEAVY" else Color(1, 0.35, 0.3))
	var str_k: float = player.skills.bonus("strength")     # your Strength raises both limits
	var mule: float = player.free_kg()                      # and so does Pack Mule
	var head := "INVENTORY      Load %s / %s comfortable, %s max   %s   Storage %d squares" % [
		Units.pounds(kg), Units.pounds(Encumbrance.COMFORT_KG * str_k + mule), Units.pounds(Encumbrance.OVERWEIGHT_KG * str_k + mule), status, _equipment().storage_cells()]
	for l in _labels:
		if not l.get("fixed", false) and _shown(Rect2(l.pos - Vector2(0, l.size * 0.8), Vector2(1, l.size * 0.8)), l.get("col", 0)):
			draw_string(_font, l.pos, l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.size, l.color)
	# Slots.
	for t in _targets:
		if t.kind != "slot" or not _shown(t.rect, t.col):
			continue
		draw_rect(t.rect, CELL_BG)
		draw_rect(t.rect, CELL_LINE, false, 2.0)
		var g: GearInstance = (t.eq as Equipment).get_slot(t.slot)
		if g:
			var it := InvItem.from_gear(g)
			_draw_item_in(it, t.rect, true)
		elif GearDB.for_slot(t.slot).is_empty():
			draw_string(_font, t.rect.position + Vector2(8, t.rect.size.y - 10), "-", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.4, 0.4, 0.38))
	for t in _targets:
		if (t.kind != "wslot" and t.kind != "mod") or not _shown(t.rect, t.col):
			continue
		draw_rect(t.rect, CELL_BG)
		draw_rect(t.rect, CELL_LINE if t.kind == "wslot" or t.owner.mods.has(t.slot) else Color(0.45, 0.4, 0.25), false, 2.0)
		var it := _item_at_target(t)
		if it:
			_draw_item_in(it, t.rect, true)
		elif t.kind == "mod":
			draw_string(_font, t.rect.position + Vector2(8, t.rect.size.y - 18), "empty", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.45, 0.45, 0.42))
	# Grids.
	for g in _grid_rects:
		var grid: InvGrid = g.grid
		var o: Vector2 = g.origin
		var band := _band(g.get("col", 0))
		# Only the rows inside the column's visible band (it may be scrolled).
		var r0 := clampi(ceili((band.x - o.y) / CELL - 0.01), 0, grid.size.y)
		var r1 := clampi(floori((band.y - o.y) / CELL + 0.01), 0, grid.size.y)    # one past the last row
		if r1 <= r0:
			continue
		if g.label != "" and r0 == 0 and o.y - 16.0 >= band.x:
			draw_string(_font, o + Vector2(0, -4), g.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.6, 0.62, 0.57))
		var top := o + Vector2(0, r0 * CELL)
		draw_rect(Rect2(top, Vector2(grid.size.x, r1 - r0) * CELL), CELL_BG)
		for y in range(r0, r1 + 1):
			draw_line(o + Vector2(0, y * CELL), o + Vector2(grid.size.x * CELL, y * CELL), CELL_LINE, 1.0)
		for x in grid.size.x + 1:
			draw_line(o + Vector2(x * CELL, r0 * CELL), o + Vector2(x * CELL, r1 * CELL), CELL_LINE, 1.0)
		var tags: bool = _shop() != null and grid == _shop().grid
		for e in grid.entries:
			var it: InvItem = e.item
			var ep: Vector2i = e.pos
			if ep.y < r0 or ep.y + it.footprint().y > r1:
				continue
			var r := Rect2(o + Vector2(ep) * CELL, Vector2(it.footprint()) * CELL)
			_draw_item_in(it, r, false)
			if tags:          # the shop's price tag
				var txt := ("FOR YOU  $%d" if it.get_meta("held", false) else "$%d") % _shop().buy_price(it)
				var w := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 8
				var tr := Rect2(r.end - Vector2(w + 2, 20), Vector2(w, 18))
				draw_rect(tr, Color(0.95, 0.88, 0.45, 0.92))
				draw_string(_font, tr.position + Vector2(4, 14), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.1, 0.08, 0.02))
	# Scrolled columns: arrows where there's more, then the fixed titles.
	var col_x1 := [COL_STORAGE - 10.0, COL_LOOT - 20.0, size.x]
	for c in 3:
		var x1: float = col_x1[c]
		if _scroll[c] > 0.5:
			_scroll_arrow(Vector2(x1 - 40.0, TOP - 12.0), true)
		if _scroll[c] < _max_scroll(c) - 0.5:
			_scroll_arrow(Vector2(x1 - 40.0, _view_bottom(c) + 2.0), false)
	draw_string(_font, Vector2(COL_EQUIP, 44), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, col)
	for l in _labels:
		if l.get("fixed", false):
			draw_string(_font, l.pos, l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.size, l.color)
	if at_bench:
		draw_string(_font, Vector2(COL_STORAGE, size.y - 96), "WORKBENCH: any gun part can come off or go on here", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.55, 0.9, 1.0))
	elif _rules_on() and not _bench_here():
		draw_string(_font, Vector2(COL_STORAGE, size.y - 96), "Field: optics, sights, lights and suppressors only (barrels, stocks, handguards... at a workbench)", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.6, 0.62, 0.57))
	# Cursor + held item.
	if _targets.is_empty():
		return
	var t: Dictionary = _targets[_cursor]
	if _held:
		var r: Rect2
		var ok := false
		if t.kind == "cell":
			r = Rect2(t.rect.position, Vector2(_held.footprint()) * CELL)
			ok = _can_drop_at(t)
		else:
			r = t.rect
			ok = _fits_slot(t, _held) or (t.kind == "wslot" and _item_at_target(t) != null and not _slot_for(_item_at_target(t), _held).is_empty())
		draw_rect(r, Color(0.2, 0.8, 0.3, 0.25) if ok else Color(0.9, 0.2, 0.2, 0.25))
		_draw_item_in(_held, r, t.kind != "cell", 0.8)
	draw_rect(t.rect.grow(1), ACCENT, false, 3.0)
	# Info for whatever is under the cursor.
	var info := ""
	var hover := _item_at_target(t)
	if _held:
		info = "Holding: " + _held.info()
	elif hover:
		info = hover.info()
	if _shop():
		var it2 := _held if _held else hover
		var tag := ""
		if it2 and (_in_shop(it2) or (it2 == _held and _held_from_shop())):
			tag = "Price: $%d   (you have $%d)" % [_shop().buy_price(it2), _shop().money()]
		elif it2:
			tag = ("The shop would pay: $%d" % _shop().sell_price(it2)) if _shop().wants(it2) else "They don't buy these here"
		if tag != "":
			var parts := info.split("\n", true, 1)
			info = parts[0] + "\n" + tag + ("\n" + parts[1] if parts.size() > 1 else "")
	elif t.kind == "slot":
		info = Equipment.SLOT_NAMES[t.slot] + ": empty"
	elif t.kind == "wslot":
		info = Equipment.WEAPON_SLOT_NAMES[t.slot] + ": empty"
	elif t.kind == "mod":
		info = "%s slot: empty\nTakes: %s" % [t.slot.capitalize(), ", ".join(WeaponDB.slots_of(t.owner)[t.slot].accepts)]
	var ib := Rect2(COL_STORAGE, 890, COL_LOOT - COL_STORAGE - 40, 150)
	draw_rect(ib, Color(0.04, 0.05, 0.04, 0.9))
	var lines := info.split("\n")
	for i in mini(lines.size(), 6):
		draw_string(_font, ib.position + Vector2(10, 24 + i * 22), lines[i], HORIZONTAL_ALIGNMENT_LEFT, ib.size.x - 20, 17 if i else 20,
			ACCENT if i == 0 else Color(0.85, 0.87, 0.8))
	var hints := "A pick up/put down    Y rotate / unload mag / open a gun / use medicine    X quick move    B close    Rounds on a mag = load it    Mags & parts on a gun = fit them"
	draw_string(_font, Vector2(COL_STORAGE, size.y - 24), hints, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.6, 0.62, 0.57))
	if _message_time > 0.0:
		draw_string(_font, Vector2(COL_STORAGE, size.y - 60), _message, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.7, 0.4))


## "More this way": a small triangle at a scrolled column's edge.
func _scroll_arrow(at: Vector2, up: bool) -> void:
	var s := 9.0 if up else -9.0
	draw_colored_polygon(PackedVector2Array([at + Vector2(-12, s * 0.5), at + Vector2(12, s * 0.5), at + Vector2(0, -s)]), ACCENT)


func _draw_item_in(it: InvItem, r: Rect2, fit_box: bool, alpha := 1.0) -> void:
	var gilt: Color = WeaponDB.FINISHES[it.finish()].color if WeaponDB.FINISHES.has(it.finish()) else Color(0, 0, 0, 0)
	draw_rect(r.grow(-1), Color(0.2, 0.22, 0.2, 0.9 * alpha) if gilt.a == 0.0 else Color(gilt.darkened(0.45), 0.9 * alpha))
	var tex := _icon(it)
	if tex:
		var tsize := Vector2(tex.get_size())
		var area := r.grow(-3)
		if it.rotated and not fit_box:
			# Draw rotated 90 degrees into the rotated footprint.
			var c := area.get_center()
			draw_set_transform(c, PI / 2.0, Vector2.ONE)
			var rs := Vector2(area.size.y, area.size.x)
			var sc := minf(rs.x / tsize.x, rs.y / tsize.y)
			draw_texture_rect(tex, Rect2(-tsize * sc / 2.0, tsize * sc), false, Color(1, 1, 1, alpha))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			var sc := minf(area.size.x / tsize.x, area.size.y / tsize.y)
			var s := tsize * sc
			draw_texture_rect(tex, Rect2(area.position + (area.size - s) / 2.0, s), false, Color(1, 1, 1, alpha))
	draw_string(_font, r.position + Vector2(3, 13), it.def.short_name, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 6, 12, Color(0.92, 0.92, 0.88, alpha))
	var lab := it.label()
	if lab != "":
		draw_string(_font, r.position + Vector2(3, r.size.y - 5), lab, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 6, 14,
			Color(1, 0.9, 0.5, alpha) if it.def.is_mag() and it.mag_count > 0 else Color(0.9, 0.9, 0.86, alpha))
	draw_rect(r, Color(0.35, 0.37, 0.33, alpha), false, 1.0)


# ------------------------------------------------------------------ input

func _process(delta: float) -> void:
	if not visible:
		return
	if _message_time > 0.0:
		_message_time -= delta
	if busy > 0.0:
		busy = maxf(0.0, busy - delta)
		_message = "%s %.1f s" % [_busy_text, busy] if busy > 0.0 else "Done."
		_message_time = 1.0
		if busy <= 0.0:
			_busy_text = "Working on the gun..."
	# Held-direction repeat for the cursor.
	for dir_action in ["ui_left", "ui_right", "ui_up", "ui_down"]:
		if Input.is_action_pressed(dir_action):
			_repeat[dir_action] = _repeat.get(dir_action, 0.0) + delta
			if _repeat[dir_action] > 0.35:
				_repeat[dir_action] = 0.27
				_move_cursor(dir_action)
		else:
			_repeat.erase(dir_action)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if busy > 0.0:
		get_viewport().set_input_as_handled()     # hands full: wait for the swap to finish
		return
	if event is InputEventMouseButton and event.pressed and (event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		_scroll_by(_col_of(event.position.x), CELL * (-1.5 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.5))
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var ti := _target_at(event.position)
		if event.pressed and not _held and (ti < 0 or _item_at_target(_targets[ti]) == null):
			# Pressed on empty space: a drag scrolls this column (a tap still moves the cursor).
			_pan_col = _col_of(event.position.x)
			_pan_y = event.position.y
			_panned = false
			if ti >= 0:
				_cursor = ti
			get_viewport().set_input_as_handled()
			return
		if not event.pressed and _pan_col >= 0:
			_pan_col = -1
			get_viewport().set_input_as_handled()
			return
		if event.pressed:
			if ti >= 0:
				_cursor = ti
				if _held:
					_drop()
				else:
					_pick()
					_dragging = _held != null
					_press_target = ti
		else:
			if _dragging and _held and ti >= 0 and ti != _press_target:
				_cursor = ti
				_drop()
			_dragging = false
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		if _pan_col >= 0:
			var dy: float = _pan_y - event.position.y
			if _panned or absf(dy) > 12.0:
				_panned = true
				_pan_y = event.position.y
				_scroll_by(_pan_col, dy)
			get_viewport().set_input_as_handled()
			return
		var ti := _target_at(event.position)
		if ti >= 0 and (_held or _dragging):
			_cursor = ti
		get_viewport().set_input_as_handled()
		return
	var handled := true
	if event.is_action_pressed("inventory") or event.is_action_pressed("crouch") or event.is_action_pressed("pause"):
		close()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right") or event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		for a in ["ui_left", "ui_right", "ui_up", "ui_down"]:
			if event.is_action_pressed(a):
				_move_cursor(a)
				break
	elif event.is_action_pressed("interact"):
		if _held:
			_drop()
		else:
			_pick()
	elif event.is_action_pressed("switch_weapon"):
		if _held:
			_held.rotated = not _held.rotated
		else:
			var t: Dictionary = _targets[_cursor]
			var it := _item_at_target(t)
			if it and _in_shop(it):
				_flash("Buy it first: $%d." % _shop().buy_price(it))
			elif t.kind == "mod" and t.slot == "magazine" and _tube_of(t.gun) and _tube_of(t.gun).mag_count > 0:
				_unload_tube(t.gun, [])          # Y on a shotgun's tube: empty it
			elif t.kind == "mod" and it and WeaponDB.part(it.def.part_id).has("fold"):
				_toggle_fold(t.gun, it)          # Y on a folding stock: fold it / pull it out
			elif t.kind == "mod" or (it and it == _mod_gun):
				_mod_gun = null
				_relayout()
			elif it and it.def.is_firearm():
				_mod_gun = it
				_relayout()
			elif it and it.def.is_plate() and player.perks.has("plate_doctor"):
				_fix_plate(it)
			elif it and MedDB.is_med(it.def.id):
				# Y on something medical you have on you: use it, if it'd do any good.
				var g := _grid_holding(it)
				if g == null or not _is_player_grid(g):
					_flash("Take it with you first.")
				elif player.vitals.no_use_for(it.def.id) != "":
					_flash(player.vitals.no_use_for(it.def.id) + ".")
				else:
					close()
					player._med_note(player.vitals.use_item(it, g))
			elif it and it.def.id == "c4_charge":
				# Y on a C4 charge: its setting - clacker, or a 5 / 10 / 20 s timer.
				var ts: Array = BreachCharge.settings(player.perks)
				var i := ts.find(int(it.get_meta("timer", 0)))
				it.set_meta("timer", ts[(i + 1) % ts.size()])
				_flash("C4 set to %s." % BreachCharge.mode_text(int(it.get_meta("timer", 0))))
			else:
				_unload_mag()
	elif event.is_action_pressed("reload"):
		_quick_move()
	elif event is InputEventAction or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventKey:
		handled = event.is_pressed()
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()
	queue_redraw()


func _target_at(p: Vector2) -> int:
	for i in _targets.size():
		var r: Rect2 = _targets[i].rect
		if r.has_point(p) and _shown(r, _targets[i].get("col", 0)):
			return i
	return -1


func _move_cursor(action: String) -> void:
	var dir := {ui_left = Vector2.LEFT, ui_right = Vector2.RIGHT, ui_up = Vector2.UP, ui_down = Vector2.DOWN}[action] as Vector2
	var from: Vector2 = (_targets[_cursor].rect as Rect2).get_center()
	var best := -1
	var best_score := INF
	for i in _targets.size():
		if i == _cursor:
			continue
		var d: Vector2 = (_targets[i].rect as Rect2).get_center() - from
		var dist := d.length()
		if dist < 1.0:
			continue
		var along := d.dot(dir)
		if along <= 0.0:
			continue
		var cos_a := along / dist
		if cos_a < 0.5:
			continue
		var score := dist * (1.0 + (1.0 - cos_a) * 4.0)
		if score < best_score:
			best_score = score
			best = i
	if best >= 0:
		_cursor = best
		_follow_cursor()


# ------------------------------------------------------------------ actions

func _item_at_target(t: Dictionary) -> InvItem:
	if t.kind == "cell":
		return (t.grid as InvGrid).item_at(t.cell)
	if t.kind == "wslot":
		return (t.eq as Equipment).get_weapon(t.slot)
	if t.kind == "mod":
		return (t.owner as InvItem).mods.get(t.slot)
	var g: GearInstance = (t.eq as Equipment).get_slot(t.slot)
	return InvItem.from_gear(g) if g else null


func _pick() -> void:
	var t: Dictionary = _targets[_cursor]
	if t.kind == "cell":
		var grid: InvGrid = t.grid
		var e := grid.entry_at(t.cell)
		if e.is_empty():
			return
		_held = e.item
		_held_from = {grid = grid, pos = e.pos, rotated = _held.rotated}
		grid.remove(_held)
	elif t.kind == "wslot":
		var eq: Equipment = t.eq
		var w := eq.get_weapon(t.slot)
		if w == null:
			return
		_held = w
		_held_from = {wslot = t.slot, eq = eq}
		eq.disarm(t.slot)
		if _mod_gun == w:
			_mod_gun = null
		_relayout()
	elif t.kind == "mod":
		var owner: InvItem = t.owner
		var part: InvItem = owner.mods.get(t.slot)
		if part == null:
			return
		if WeaponDB.slots_of(owner)[t.slot].get("required", false):
			_flash("The gun needs its %s: drop a replacement on it to swap." % t.slot)
			return
		if not _can_work_on(part):
			_bench_note(part)
			return
		owner.mods.erase(t.slot)
		_held = part
		_held_from = {mod_owner = owner, mod_slot = t.slot}
		_gun_changed(t.gun)
		_did_work(part)
		_relayout()
	else:
		var eq: Equipment = t.eq
		var g: GearInstance = eq.get_slot(t.slot)
		if g == null:
			return
		_held = InvItem.from_gear(g)
		_held_from = {slot = t.slot, eq = eq}
		eq.unequip(t.slot)
		_relayout()
	_changed()


## Playing a character, gun work follows the workbench rule (test levels are free).
func _rules_on() -> bool:
	var pr := get_node_or_null("/root/Profiles")
	return pr != null and pr.current != null


## May you take this part on or off here? (Anything at a workbench; rail parts,
## suppressors and magazines anywhere.)
func _can_work_on(part: InvItem) -> bool:
	return part == null or not _rules_on() or _bench_here() or WeaponDB.field_swappable(part)


## At a workbench, or as good as (Field Armorer).
func _bench_here() -> bool:
	return at_bench or player.perks.has("field_armorer")


## Why a quirk won't have this on your gun or on you ("" = it's fine).
func _quirk_refuses(it: InvItem) -> String:
	if it == null:
		return ""
	var pk := player.perks
	if it.def.is_part():
		var p := WeaponDB.part(it.def.part_id)
		if pk.has("cowboy") and (p.get("type", "") == "optic" or p.get("optic", false)):
			return "A cowboy doesn't need an optic."
		if pk.has("loud_and_proud") and float(p.get("loudness", 1.0)) < 1.0:
			return "Loud and proud: no suppressors."
	if it.gear and pk.has("sunday_best") and load("res://scripts/save/profiles.gd").is_carrier(it.gear):
		return "Not over a suit like yours (Sunday Best): no plate carriers."
	return ""


## Plate Doctor: a new face on a worn plate, for a quarter of what the damage is worth.
func _fix_plate(it: InvItem) -> void:
	if not _bench_here():
		_flash("Plates get fixed at a workbench.")
		return
	if it.condition >= 0.999:
		_flash("Nothing wrong with this one.")
		return
	var price := maxi(5, roundi(float(it.def.value) * 0.25 * (1.0 - it.condition)))
	var pr := get_node_or_null("/root/Profiles")
	if pr and pr.current:
		if int(pr.current.money) < price:
			_flash("The materials cost $%d. You have $%d." % [price, pr.current.money])
			return
		pr.current.money -= price
	it.condition = 1.0
	busy = 3.0
	_busy_text = "Fixing the plate ($%d)..." % price
	_changed()


func _bench_note(part: InvItem) -> void:
	_flash("The %s needs a workbench (the stash house basement). Out here: optics, lights, sights and suppressors only." % part.def.display_name)


## A field swap on a mission takes a few seconds.
func _did_work(part: InvItem) -> void:
	var pr := get_node_or_null("/root/Profiles")
	if part and not part.def.is_mag() and not at_bench and pr and pr.on_mission():
		busy = player.perks.pick("fast_hands", FIELD_SWAP_TIME * 0.5, FIELD_SWAP_TIME)


## Can `it` go in slot-type target `t`?
func _fits_slot(t: Dictionary, it: InvItem) -> bool:
	match t.kind:
		"slot":
			return it.def.is_gear() and GearDB.get_item(it.def.gear_id).slot == t.slot
		"wslot":
			return it.def.is_weapon() and it.def.weapon_slot == t.slot
		"mod":
			return WeaponDB.accepts(t.owner, t.slot, it) and it != t.gun and _quirk_refuses(it) == "" and _can_work_on(it) and _can_work_on(t.owner.mods.get(t.slot))
	return false


## Put `part` into `owner`'s slot inside `gun`; returns {ok, old}. If the gun lies in a grid and
## gets longer, it has to still fit there.
func _install(gun: InvItem, owner: InvItem, slot: String, part: InvItem) -> Dictionary:
	var old: InvItem = owner.mods.get(slot)
	owner.mods[slot] = part
	var grid := _grid_holding(gun)
	if grid and not grid.fits(gun, grid.pos_of(gun), gun):
		if old:
			owner.mods[slot] = old
		else:
			owner.mods.erase(slot)
		return {ok = false}
	_gun_changed(gun)
	_did_work(part)
	return {ok = true, old = old}


## Fold a folding stock or pull it out (the gun gets longer: only if there's room where it's lying).
func _toggle_fold(gun: InvItem, stock: InvItem) -> void:
	var out := WeaponDB.toggle_fold(stock)
	var grid := _grid_holding(gun)
	if grid and not grid.fits(gun, grid.pos_of(gun), gun):
		WeaponDB.toggle_fold(stock)
		_flash("No room for the longer gun where it's lying.")
		return
	_flash("Stock pulled out." if out else "Stock folded.")
	_gun_changed(gun)
	_relayout()
	_changed()


func _grid_holding(it: InvItem) -> InvGrid:
	for g in _grid_rects:
		if (g.grid as InvGrid).pos_of(it) != Vector2i(-1, -1):
			return g.grid
	return null


## First slot anywhere in the gun's tree that takes `part` (empty ones first; a magazine swaps).
func _slot_for(gun: InvItem, part: InvItem) -> Dictionary:
	if _quirk_refuses(part) != "":
		return {}
	var owners: Array = [gun]
	for e: Dictionary in WeaponDB.walk(gun):
		owners.append(e.item)
	var taken := {}
	for owner: InvItem in owners:
		for sn: String in WeaponDB.slots_of(owner):
			if WeaponDB.accepts(owner, sn, part) and _can_work_on(part) and _can_work_on(owner.mods.get(sn)):
				if not owner.mods.has(sn):
					return {owner = owner, slot = sn}
				if taken.is_empty():
					taken = {owner = owner, slot = sn}
	return taken


## Would the part fit somewhere on the gun if the workbench rule didn't apply?
func _slot_for_any(gun: InvItem, part: InvItem) -> bool:
	var owners: Array = [gun]
	for e: Dictionary in WeaponDB.walk(gun):
		owners.append(e.item)
	for owner: InvItem in owners:
		for sn: String in WeaponDB.slots_of(owner):
			if WeaponDB.accepts(owner, sn, part):
				return true
	return false


## It fits, but only by taking off something that needs a workbench.
func _needs_bench_to_swap(gun: InvItem, part: InvItem) -> bool:
	return _rules_on() and not _bench_here() and _slot_for_any(gun, part)


## A gun's parts changed: rebuild the model if it's one of the guns you carry.
func _gun_changed(gun: InvItem) -> void:
	for fa in player.firearms:
		if fa.gun == gun:
			fa.refresh()


func _can_drop_at(t: Dictionary) -> bool:
	var grid: InvGrid = t.grid
	var other := grid.item_at(t.cell)
	if other and _merge_kind(other) != "":
		return true
	return grid.fits(_held, t.cell) or _swap_with(grid, t.cell) != null


## The one item in the way of putting what you're holding down at `cell`, if moving
## just that item would make room (it then becomes what you hold). Null otherwise:
## nothing in the way, two or more things in the way, or it wouldn't fit anyway.
func _swap_with(grid: InvGrid, cell: Vector2i) -> InvItem:
	var r := Rect2i(cell, _held.footprint())
	var in_way: InvItem = null
	for e: Dictionary in grid.entries:
		var it: InvItem = e.item
		if it == _held or not r.intersects(Rect2i(e.pos, it.footprint())):
			continue
		if in_way and in_way != it:
			return null
		in_way = it
	if in_way and grid.fits(_held, cell, in_way):
		return in_way
	return null


func _merge_kind(other: InvItem) -> String:
	if other.def == _held.def and _held.def.max_stack > 1 and other.count < other.def.max_stack:
		return "stack"
	if other.def.is_weapon() and (_held.def.is_mag() or _held.def.is_part()) and not _slot_for(other, _held).is_empty():
		return "fit"
	if _held.def.is_ammo() and _tube_of(other) and AmmoDB.fits(_tube_of(other).def.caliber, _held.def.caliber) and not _tube_of(other).tube_full():
		return "tube"
	if _held.def.is_ammo() and other.def.is_mag() and not other.def.mag_tube and other.def.caliber == _held.def.caliber \
			and other.mag_count < other.def.mag_capacity and (other.mag_count == 0 or other.mag_ammo.id == _held.def.ammo_id):
		return "load"
	return ""


## A gun's tube magazine (a shotgun's tube, a rifle's box, a revolver's cylinder), or a
## speedloader on its own (null for anything else).
func _tube_of(it: InvItem) -> InvItem:
	if it and it.def.is_firearm() and it.wpn_mag and it.wpn_mag.def.mag_tube:
		return it.wpn_mag
	if it and it.def.is_mag() and it.def.mag_tube and it.def.mag_family.begins_with("speedloader"):
		return it
	return null


## Shells dropped on a shotgun: into the tube, one by one, until it's full.
func _load_tube(gun: InvItem) -> void:
	var tube := _tube_of(gun)
	var ammo := AmmoDB.get_ammo(_held.def.ammo_id)
	var n := 0
	while _held.count > 0 and tube.tube_push(ammo):
		_held.count -= 1
		n += 1
	_flash("Loaded %d x %s into the %s." % [n, ammo.display_name, "speedloader" if gun.def.mag_family.begins_with("speedloader") else ("cylinder" if tube.def.mag_family.begins_with("cyl_") else ("barrels" if tube.def.mag_family.begins_with("chambers") else "tube"))])
	if _held.count <= 0:
		_held = null
	_gun_changed(gun)
	_changed()


func _drop() -> void:
	var shop := _shop()
	if shop:
		var t: Dictionary = _targets[_cursor]
		var into_shop: bool = t.kind == "cell" and t.grid == shop.grid
		if _held_from_shop() and not into_shop:
			_shop_buy_drop(shop)
			return
		if into_shop and not _held_from_shop():
			_shop_sell_drop(shop, t)
			return
	_drop_any()


func _drop_any() -> void:
	var t: Dictionary = _targets[_cursor]
	if t.kind == "wslot" and _held.def.is_ammo():
		var gw := (t.eq as Equipment).get_weapon(t.slot)
		var tube := _tube_of(gw)
		if tube and AmmoDB.fits(tube.def.caliber, _held.def.caliber) and not tube.tube_full():
			_load_tube(gw)
			return
	if t.kind == "wslot" and (_held.def.is_mag() or _held.def.is_part()):
		# A magazine or part dropped on the gun in your holster: fit it.
		var w := (t.eq as Equipment).get_weapon(t.slot)
		var where := _slot_for(w, _held) if w else {}
		if where.is_empty():
			if w and _quirk_refuses(_held) != "":
				_flash(_quirk_refuses(_held))
			elif w and _needs_bench_to_swap(w, _held):
				_bench_note(_held)
			else:
				_flash("That doesn't fit this weapon.")
			return
		var pname := _held.def.display_name
		var r := _install(w, where.owner, where.slot, _held)
		_flash(("Swapped in the %s." if r.old else "Fitted the %s.") % pname)
		_held = r.old
		_held_from = {}
		_relayout()
		_changed()
		return
	if t.kind == "wslot" or t.kind == "mod":
		if not _fits_slot(t, _held):
			if _quirk_refuses(_held) != "":
				_flash(_quirk_refuses(_held))
			elif t.kind == "mod" and WeaponDB.accepts(t.owner, t.slot, _held):
				_bench_note(_held if not _can_work_on(_held) else t.owner.mods.get(t.slot))
			else:
				_flash("That doesn't go there.")
			return
		if t.kind == "wslot":
			var eq: Equipment = t.eq
			var old := eq.arm(_held)
			_held = old
			_held_from = {wslot = t.slot, eq = eq} if old else {}
		else:
			var r := _install(t.gun, t.owner, t.slot, _held)
			if not r.ok:
				_flash("No room for the longer gun where it's lying.")
				return
			_held = r.old
			_held_from = {}
		_relayout()
		_changed()
		return
	if t.kind == "slot":
		if not _held.def.is_gear() or GearDB.get_item(_held.def.gear_id).slot != t.slot:
			_flash("That doesn't go there.")
			return
		var eq: Equipment = t.eq
		if eq == _equipment() and _quirk_refuses(_held) != "":
			_flash(_quirk_refuses(_held))
			return
		var old: GearInstance = eq.get_slot(t.slot)
		eq.equip(_held.gear)
		_held = InvItem.from_gear(old) if old else null
		_held_from = {slot = t.slot, eq = eq} if old else {}
		_relayout()
		_changed()
		return
	var grid: InvGrid = t.grid
	var other := grid.item_at(t.cell)
	if other:
		match _merge_kind(other):
			"stack":
				var moved := mini(_held.count, other.def.max_stack - other.count)
				other.count += moved
				_held.count -= moved
				if _held.count <= 0:
					_held = null
				_changed()
				return
			"fit":
				var where := _slot_for(other, _held)
				var pname := _held.def.display_name
				var r := _install(other, where.owner, where.slot, _held)
				if not r.ok:
					_flash("No room for the longer gun where it's lying.")
					return
				_flash(("Swapped in the %s." if r.old else "Fitted the %s.") % pname)
				_held = r.old
				_held_from = {}
				_changed()
				return
			"tube":
				_load_tube(other)
				return
			"load":
				var ammo := AmmoDB.get_ammo(_held.def.ammo_id)
				var n := mini(_held.count, other.def.mag_capacity - other.mag_count)
				other.mag_ammo = ammo
				other.mag_count += n
				_held.count -= n
				_flash("Loaded %d x %s." % [n, ammo.display_name])
				if _held.count <= 0:
					_held = null
				_changed()
				return
	if grid.place(_held, t.cell):
		_held = null
		_changed()
		return
	# Put down on top of something: yours goes in, and you're holding that one now.
	var swap := _swap_with(grid, t.cell)
	if swap:
		var at := grid.pos_of(swap)
		grid.remove(swap)
		if grid.place(_held, t.cell):
			_held = swap
			_held_from = {grid = grid, pos = at, rotated = swap.rotated}
			_changed()
			return
		grid.place(swap, at)
	_flash("Doesn't fit there.")


# ------------------------------------------------------------------ trading (a shop's counter)

## The shop whose stock is on the right (null if it isn't a shop).
func _shop() -> ShopCounter:
	return container as ShopCounter


func _held_from_shop() -> bool:
	return _shop() != null and _held_from.get("grid") == _shop().grid


func _in_shop(it: InvItem) -> bool:
	return _shop() != null and _shop().grid.entries.any(func(e): return e.item == it)


## Something from the stock put down on your side: buy it (only what actually moved:
## part of a stack, rounds into a magazine).
func _shop_buy_drop(shop: ShopCounter) -> void:
	var h := _held
	var n0 := h.count
	var full := shop.buy_price(h)
	if shop.money() < (shop.buy_price(h, 1) if h.def.max_stack > 1 else full):
		_flash("Can't afford the %s: $%d (you have $%d)." % [h.def.display_name, full, shop.money()])
		return
	if h.def.max_stack > 1 and shop.money() < full:
		# Buy as many as you can afford of a stack.
		var can := int(shop.money() / maxf(1.0, float(shop.buy_price(h, 1))))
		var rest := InvItem.create(h.def.id)
		rest.count = n0 - can
		h.count = can
		if not shop.grid.auto_place(rest):
			h.count = n0
			_flash("Can't afford all %d: $%d (you have $%d)." % [n0, full, shop.money()])
			return
		n0 = h.count
	_drop_any()
	var moved := n0 - (h.count if _held == h else 0)
	if _held == h and h.count == n0:
		return                                           # nothing happened
	var price := shop.buy_price(h, moved) if h.def.max_stack > 1 else shop.buy_price(h)
	shop.pay(-price)
	_flash("Bought %s for $%d." % [h.def.display_name if moved <= 1 else "%d x %s" % [moved, h.def.display_name], price])
	if _held == h:
		_held_from = {grid = shop.grid, pos = Vector2i.ZERO, rotated = h.rotated}   # what's left is still theirs
	_relayout()


## Does the shop buy this kind of thing? (Says so if it doesn't.)
func _shop_wants(it: InvItem) -> bool:
	if _shop() == null or _shop().wants(it):
		return true
	_flash("They only buy medical supplies here.")
	return false


## Something of yours put down in the stock: sell it. Only into an empty spot or
## onto a stack of the same thing (no fitting parts to the shop's guns).
func _shop_sell_drop(shop: ShopCounter, t: Dictionary) -> void:
	if not _shop_wants(_held):
		return
	var grid: InvGrid = t.grid
	var other := grid.item_at(t.cell)
	var price := 0
	var name_s := _held.def.display_name
	if other and _merge_kind(other) == "stack":
		var moved := mini(_held.count, other.def.max_stack - other.count)
		price = shop.sell_price(_held, moved)
		other.count += moved
		_held.count -= moved
		name_s = "%d x %s" % [moved, name_s]
		if _held.count <= 0:
			_held = null
	elif other:
		_flash("Put it in an empty spot to sell it.")
		return
	elif grid.fits(_held, t.cell):
		price = shop.sell_price(_held)
		grid.place(_held, t.cell)
		_held = null
	else:
		_flash("Doesn't fit there.")
		return
	shop.pay(price)
	_flash("Sold %s for $%d." % [name_s, price])
	_relayout()
	_changed()


func _return_held() -> bool:
	if _held_from.has("wslot") and (_held_from.eq as Equipment).get_weapon(_held_from.wslot) == null:
		(_held_from.eq as Equipment).arm(_held)
		_held = null
		_relayout()
		return true
	if _held_from.has("mod_owner") and not (_held_from.mod_owner as InvItem).mods.has(_held_from.mod_slot):
		(_held_from.mod_owner as InvItem).mods[_held_from.mod_slot] = _held
		_held = null
		for fa in player.firearms:
			fa.refresh()
		_relayout()
		return true
	if _held_from.has("slot") and (_held_from.eq as Equipment).get_slot(_held_from.slot) == null and _held.gear:
		(_held_from.eq as Equipment).equip(_held.gear)
		_held = null
		_relayout()
		return true
	if _held_from.has("grid"):
		var rot := _held.rotated
		_held.rotated = _held_from.rotated
		if (_held_from.grid as InvGrid).place(_held, _held_from.pos):
			_held = null
			return true
		_held.rotated = rot
	if _held_from_shop():
		if _shop().grid.auto_place(_held):        # the shop's own: back on its shelf, never into your pockets
			_held = null
			return true
		return false
	if _store(_held, true) or _store_in(_other_grids(), _held):
		_held = null
		return true
	return false


## Put an item into the player's storage (rig, pockets, bag). Stacks first.
func _store(item: InvItem, include_back := true) -> bool:
	return _store_in(_equipment().grids(include_back), item)


func _store_in(grids: Array, item: InvItem) -> bool:
	for grid: InvGrid in grids:
		if grid.merge_stacks(item) == 0:
			return true
	for grid: InvGrid in grids:
		if grid.auto_place(item):
			return true
	return false


func _quick_move() -> void:
	if _held:
		return
	var t: Dictionary = _targets[_cursor]
	if t.kind == "mod":
		return
	if t.kind == "wslot":
		var eq: Equipment = t.eq
		var w := eq.get_weapon(t.slot)
		if w == null or (eq == _equipment() and not _shop_wants(w)):
			return
		eq.disarm(t.slot)
		var ok := false
		if eq == _equipment():
			var sale := _shop().sell_price(w) if _shop() else 0
			ok = _store_in(_other_grids(), w) or _store(w)
			if ok and _in_shop(w):
				_shop().pay(sale)
				_flash("Sold %s for $%d." % [w.def.display_name, sale])
				_relayout()
				_changed()
				return
		elif _equipment().get_weapon(t.slot) == null:
			_equipment().arm(w)       # off the body and straight into your holster
			ok = true
		else:
			ok = _store(w)
		if ok:
			_flash("Moved %s." % w.def.display_name)
		else:
			eq.arm(w)
			_flash("No room for it.")
		_relayout()
		_changed()
		return
	if t.kind == "slot":
		var eq: Equipment = t.eq
		var g: GearInstance = eq.get_slot(t.slot)
		if g == null:
			return
		var it := InvItem.from_gear(g)
		if eq == _equipment() and not _shop_wants(it):
			return
		eq.unequip(t.slot)
		var ok := false
		if eq == _equipment():
			var sale := _shop().sell_price(it) if _shop() else 0
			ok = _store_in(_other_grids(), it) or _store(it)
			if ok and _in_shop(it):
				_shop().pay(sale)
				_flash("Sold %s for $%d." % [g.item.display_name, sale])
				_relayout()
				_changed()
				return
		elif _equipment().get_slot(t.slot) == null and _quirk_refuses(it) == "":
			_equipment().equip(g)  # take it off the body and put it straight on
			ok = true
		else:
			ok = _store(it)
		if ok:
			_flash("Moved %s." % g.item.display_name)
		else:
			eq.equip(g)
			_flash("No room for it.")
		_relayout()
		_changed()
		return
	var grid: InvGrid = t.grid
	var it := grid.item_at(t.cell)
	if it == null:
		return
	var from_player := _is_player_grid(grid)
	var shop := _shop()
	var buying := shop != null and grid == shop.grid
	var price := 0
	if buying:
		price = shop.buy_price(it)
		if shop.money() < price:
			_flash("Can't afford the %s: $%d (you have $%d)." % [it.def.display_name, price, shop.money()])
			return
	elif shop and from_player:
		if not _shop_wants(it):
			return
		price = shop.sell_price(it)
	var old_pos := grid.pos_of(it)
	grid.remove(it)
	var ok := false
	if not from_player:
		# Wearables go straight on if that slot is free.
		if it.def.is_gear() and _equipment().get_slot(GearDB.get_item(it.def.gear_id).slot) == null and _quirk_refuses(it) == "":
			_equipment().equip(it.gear)
			_relayout()
			ok = true
		elif it.def.is_weapon() and _equipment().get_weapon(it.def.weapon_slot) == null:
			_equipment().arm(it)
			_relayout()
			ok = true
		else:
			ok = _store(it)
	else:
		ok = _store_in(_other_grids(), it)
	if not ok:
		if not grid.place(it, old_pos):
			grid.auto_place(it)
		_flash("No room on the other side.")
	elif buying:
		shop.pay(-price)
		_flash("Bought %s for $%d." % [it.def.display_name, price])
		_relayout()
	elif shop and from_player and _in_shop(it):
		shop.pay(price)
		_flash("Sold %s for $%d." % [it.def.display_name, price])
		_relayout()
	_changed()


func _unload_mag() -> void:
	var t: Dictionary = _targets[_cursor]
	var it := _item_at_target(t)
	if _tube_of(it) and _tube_of(it).mag_count > 0:
		_unload_tube(it, [t.grid] if t.kind == "cell" else [])
		return
	if it == null or not it.def.is_mag() or it.mag_count <= 0:
		return
	_unload_rounds(t, it)


## Empty a shotgun's tube: the shells go into your gear (then the other side), a stack per load.
func _unload_tube(it: InvItem, first: Array) -> void:
	var tube := _tube_of(it)
	var grids: Array = first.duplicate()
	grids.append_array(_equipment().grids())
	grids.append_array(_other_grids())
	var n := 0
	while tube.mag_count > 0:
		var a := tube.tube_pop()
		if not _store_in(grids, InvItem.rounds(a.id, 1)):
			tube.tube_push(a)
			_flash("No room for the shells.")
			break
		n += 1
	if n > 0:
		_flash("Unloaded %d shells from the tube." % n)
	_gun_changed(it)
	_changed()


func _unload_rounds(t: Dictionary, it: InvItem) -> void:
	var rounds := InvItem.rounds(it.mag_ammo.id, it.mag_count)
	var grids: Array = [t.grid] if t.kind == "cell" else []
	grids.append_array(_equipment().grids())
	grids.append_array(_other_grids())
	if _store_in(grids, rounds):
		_flash("Unloaded %d rounds." % it.mag_count)
		it.mag_count = 0
		it.mag_ammo = null
	else:
		_flash("No room for the rounds.")
	_changed()


func _relayout() -> void:
	var keep: Rect2 = _targets[_cursor].rect if not _targets.is_empty() else Rect2()
	_layout()
	var ti := _target_at(keep.get_center())
	if ti >= 0:
		_cursor = ti
	_follow_cursor()


func _flash(text: String) -> void:
	_message = text
	_message_time = 2.5


func _changed() -> void:
	changed.emit()
	queue_redraw()
