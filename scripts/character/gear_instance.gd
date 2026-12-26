class_name GearInstance
extends RefCounted
## One physical copy of a GearItem: its colour, wear and (for bags/vests) contents.

var item: GearItem
var color_index := 0
var number := 0                   ## The number on a football jersey (1 to 99; 0 on everything else).
var condition := 1.0              ## 0..1, for wear and armour damage (a helmet wears like a plate).
var nvg_on := false               ## Night vision goggles flipped down and on (not saved: off when you load).
var grids: Array = []             ## InvGrid per pocket / pouch / compartment.


static func create(item_id: String, color := 0) -> GearInstance:
	var g := GearInstance.new()
	g.item = GearDB.get_item(item_id)
	g.color_index = color
	if g.item.numbered:
		g.number = 1 + randi() % 99
	var names := GearDB.grid_names(item_id)
	var only: Dictionary = GearDB.GRID_ACCEPTS.get(item_id, {})
	for i in g.item.grid_layout.size():
		var s: Vector2i = g.item.grid_layout[i]
		var gr := InvGrid.new(s.x, s.y, names[i] if i < names.size() else "")
		gr.accepts = only.get(i, "")
		g.grids.append(gr)
	return g


func color() -> Color:
	if item.colors.is_empty():
		return Color(0.5, 0.5, 0.5)
	return item.colors[color_index % item.colors.size()]


## The second colour: the item's, or this colour choice's own (team clothes).
func accent() -> Color:
	return item.accents[color_index % item.accents.size()] if not item.accents.is_empty() else item.accent


## The pattern of this colour choice (GearDB.PATTERNS), or "" for plain.
func pattern() -> String:
	if item.patterns.is_empty():
		return ""
	return item.patterns[color_index % item.patterns.size()]


func color_name() -> String:
	var p := pattern()
	if p != "":
		return GearDB.PATTERNS[p].name
	return GearDB.color_name(color())
