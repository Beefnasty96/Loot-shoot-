class_name GearItem
extends Resource
## Definition of a wearable item (shared by every copy of it).
##
## SKINNED items are clothes built on the base body's skeleton: they bend with it.
## RIGID items (hats, bags) ride on one bone.

enum Kind { SKINNED, RIGID }

@export var id := ""
@export var display_name := ""
@export var slot := ""                      ## See Equipment.SLOTS.
@export var kind: Kind = Kind.SKINNED
@export var scene_path := ""
@export var texture_path := ""
@export var attach_bone := ""               ## RIGID only.
@export var hides_regions: PackedStringArray = []  ## Body regions covered (hidden) while worn.
@export var weight_kg := 0.0
@export var capacity_l := 0.0               ## Nominal volume (flavour text; real storage is grid_layout).
@export var grid_layout: Array[Vector2i] = [] ## Storage grids (pockets, pouches, main bag) in squares.
@export var colors: Array[Color] = []       ## Main colour choices.
@export var patterns: PackedStringArray = [] ## Per colour choice: a GearDB.PATTERNS name, or "" for plain.
@export var accent: Color = Color(0.08, 0.08, 0.08)
@export var accents: Array[Color] = []      ## Per colour choice: its own second colour (team clothes). Empty = accent.
@export var numbered := false               ## Has the wearer's number on it (GearInstance.number; shaders/jersey.gdshader).
@export var trim := Color(0, 0, 0, 0)       ## Third colour: buckles, cartridges, buttons (alpha 0 = none).
@export var trim_metal := 0.0               ## How metallic the trim is.
@export var roughness := 0.9
@export var description := ""
# Reserved for the armour step: protection class and which body zones it covers.
@export var armor_class := 0
@export var armor_zones: PackedStringArray = []
@export var nvg_gen := 0                     ## Night vision goggles on it: 1-3 (NightVision.GENS), 0 none.
@export var value := 40                      ## What it's worth ($): shop prices start from this.
