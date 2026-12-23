extends SceneTree
## Clothing: every new piece has its model, detail texture, icon, slot, stored size and
## short name; patterns (camo, plaid, stripes, heather) are palette entries the cloth
## shader draws from the rest-pose position baked into each model's vertex colours;
## everything can be put on a person; outfits vary (civilian vs hostile styles) while
## the level's generator makes exactly the draws it always did; patterns save.
## Run: godot --headless --fixed-fps 60 -s tools/tests/clothing_test.gd

const NEW := ["longsleeve", "tank_top", "flannel", "buttonup", "combat_shirt", "hoodie", "windbreaker", "puffer",
	"softshell", "work_jacket", "coveralls", "hivis", "jeans", "shorts", "sweatpants", "combat_pants", "sneakers",
	"tac_boots", "balaclava", "bandana", "belt", "battle_belt", "boonie", "hardhat", "sunglasses", "shooting_glasses",
	# round two
	"polo", "sweater", "dress_shirt", "jersey", "denim_jacket", "leather_jacket", "parka", "fleece", "bomber", "rain_jacket",
	"blazer", "chinos", "dress_pants", "overalls", "hiking_boots", "dress_shoes", "cowboy_boots", "neck_gaiter", "med_mask",
	"work_gloves", "fingerless_gloves", "bucket_hat", "cowboy_hat", "gas_mask", "ear_pro",
	"sling_bag", "bookbag", "assault_pack", "hiking_pack", "hydration_pack", "rucksack"]
const PACKS := ["backpack", "sling_bag", "bookbag", "assault_pack", "hiking_pack", "hydration_pack", "rucksack"]

var fails := 0
var f := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


## The old random_outfit's draws on rng (before the catalogue grew), to show the new one makes the same.
func _old_draws(rng: RandomNumberGenerator) -> void:
	var sizes := {tshirt = 7, jacket = 6, pants = 6, boots = 4, gloves = 4, beanie = 6, cap = 5, vest = 4, backpack = 5}
	if rng.randf() < 0.9:
		rng.randi()
	if rng.randf() < 0.4:
		rng.randi()
	rng.randi()
	if rng.randf() < 0.95:
		rng.randi()
	if rng.randf() < 0.25:
		rng.randi()
	var h := rng.randf()
	if h < 0.45:
		rng.randi()
	if rng.randf() < 0.15:
		rng.randi()
	if rng.randf() < 0.3:
		rng.randi()


func _process(_d: float) -> bool:
	f += 1
	if f < 3:
		return false
	# --- the catalogue
	var ok := true
	var slots_ok := true
	for id: String in NEW:
		var g := GearDB.get_item(id)
		if g == null or not ResourceLoader.exists(g.scene_path) or not ResourceLoader.exists(g.texture_path):
			ok = false
			print("  missing model/texture: " + id)
			continue
		var d := ItemDB.get_def(id)
		if d == null or not ResourceLoader.exists(d.icon_path) or not GearDB.STORED.has(id) or not GearDB.SHORTS.has(id):
			ok = false
			print("  missing item/icon/size: " + id)
		slots_ok = slots_ok and g.slot in Equipment.SLOTS
	check(ok, "%d new pieces, each with a model, detail texture, icon, stored size and short name" % NEW.size())
	check(slots_ok, "all in real slots")
	check(GearDB.all().size() >= 68, "%d pieces of clothing and gear in all" % GearDB.all().size())
	# Backpacks: seven sizes, from a sling bag to a 60 L hiking pack.
	var cells := []
	for id: String in PACKS:
		var g := GearDB.get_item(id)
		var n := 0
		for sz: Vector2i in g.grid_layout:
			n += sz.x * sz.y
		cells.append(n)
		check(g.slot == "back" and g.attach_bone == "UpperChest", "%s: on the back (%d cells)" % [id, n])
	check(cells.min() <= 6 and cells.max() >= 40, "from %d cells (sling bag) to %d (hiking pack)" % [cells.min(), cells.max()])
	var acc := 0
	for g: GearItem in GearDB.all():
		acc += 1 if g.slot == "accessory" else 0
	check(acc >= 1, "the accessory slot has hearing protection")
	var face := 0
	var belt := 0
	for g: GearItem in GearDB.all():
		face += 1 if g.slot == "face" else 0
		belt += 1 if g.slot == "belt" else 0
	check(face == 7 and belt == 2, "the face and belt slots have plenty to wear (%d, %d)" % [face, belt])
	var n_pat := 0
	for g: GearItem in GearDB.all():
		if g.patterns.size() != g.colors.size():
			check(false, "%s: a pattern entry per colour" % g.id)
		for p: String in g.patterns:
			n_pat += 1 if p != "" else 0
	check(n_pat >= 30, "patterns all over the catalogue (%d pattern variants)" % n_pat)
	var camo := GearInstance.create("combat_pants", 1)
	check(camo.pattern() == "woodland" and camo.color_name() == "Woodland camo", "combat pants come in woodland (%s)" % camo.color_name())
	check(GearInstance.create("flannel", 0).color_name() == "Red plaid", "flannel in red plaid")
	check(GearInstance.create("jeans", 0).pattern() == "" and GearInstance.create("jeans", 0).color_name() == "Denim", "jeans: plain denim")
	# --- models carry their rest position
	for id: String in ["flannel", "boonie"]:
		var scene: Node = (load(GearDB.get_item(id).scene_path) as PackedScene).instantiate()
		var mi := scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var arr := mi.mesh.surface_get_arrays(0)
		var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var good := cols.size() == verts.size() and cols.size() > 0
		if good:
			# Godot is Y-up, -Z forward of Blender's -Y: rest.z (height) = colour b * 2 = vertex y.
			var worst := 0.0
			for i in range(0, verts.size(), 7):
				worst = maxf(worst, absf(cols[i].b * 2.0 - verts[i].y))
			good = worst < 0.02
		check(good, "%s carries its rest-pose position in its vertex colours" % id)
		scene.free()
	# --- dressing people
	var model := CharacterModel.new()
	root.add_child(model)
	var all_on := true
	for id: String in NEW:
		var g := GearDB.get_item(id)
		model.equipment.equip(GearInstance.create(id, 1))
		var vis: Array = model._visuals.get(g.slot, [])
		if vis.is_empty():
			all_on = false
			print("  no visual: " + id)
	check(all_on, "every new piece goes on a person")
	model.equipment.equip(GearInstance.create("combat_shirt", 0))
	var mi2: MeshInstance3D = null
	for n in model._visuals.torso_inner:
		mi2 = n if n is MeshInstance3D else mi2
	var mat := mi2.material_override as ShaderMaterial
	check(mat.get_shader_parameter("pattern") == 2, "a multi-terrain combat shirt tells the shader its pattern")
	model.equipment.equip(GearInstance.create("coveralls", 0))
	var hid := model.equipment.hidden_regions()
	check(hid.has("shins") and hid.has("torso"), "coveralls cover arms, body and legs")
	# --- outfits
	var rng := RandomNumberGenerator.new()
	var seen := {}
	var tac := {civilian = 0, hostile = 0}
	var faces := 0
	var belts := 0
	var same_draws := true
	for style in ["civilian", "hostile"]:
		for i in 150:
			var m := CharacterModel.new()
			rng.seed = 1000 + i
			var ref := RandomNumberGenerator.new()
			ref.seed = 1000 + i
			m.random_outfit(rng, style)
			_old_draws(ref)
			same_draws = same_draws and rng.state == ref.state
			for s: String in Equipment.SLOTS:
				var g := m.equipment.get_slot(s)
				if g:
					seen[g.item.id + "/" + g.color_name()] = true
					if g.item.id in ["combat_shirt", "combat_pants", "tac_boots", "battle_belt", "balaclava"]:
						tac[style] += 1
					faces += 1 if s == "face" else 0
					belts += 1 if s == "belt" else 0
			m.free()
	check(same_draws, "outfits draw from the level's generator exactly as before (layouts don't change)")
	var packs := {}
	for style in ["civilian", "hostile"]:
		for i in 300:
			var m := CharacterModel.new()
			rng.seed = 5000 + i
			m.random_outfit(rng, style)
			var b := m.equipment.get_slot("back")
			if b:
				packs[b.item.id] = true
			m.free()
	check(packs.size() >= 6, "people carry all sorts of bags (%d kinds)" % packs.size())
	check(seen.size() > 150, "lots of variety: %d different piece/colour combinations on 300 people" % seen.size())
	check(tac.hostile > tac.civilian * 3, "hostiles dress tactical, civilians mostly don't (%d vs %d tactical pieces)" % [tac.hostile, tac.civilian])
	check(faces > 30 and belts > 60, "some wear glasses, masks and belts (%d faces, %d belts)" % [faces, belts])
	# --- saves
	var item := InvItem.create("flannel")
	item.gear.color_index = 2
	var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(item))))
	check(back.gear.pattern() == "plaid_green", "a green plaid flannel saves as green plaid")
	# --- every skinned piece is bound to the skeleton (a belt without skin weights stood
	#     where a dead man had been while his ragdoll fell)
	var unbound: Array[String] = []
	for gi: GearItem in GearDB.all():
		if gi.kind != GearItem.Kind.SKINNED or not ResourceLoader.exists(gi.scene_path):
			continue
		var sc: Node = (load(gi.scene_path) as PackedScene).instantiate()
		for mi: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false):
			if mi.skin == null:
				unbound.append(gi.id)
		sc.free()
	check(unbound.is_empty(), "every skinned piece follows the bones (unbound: %s)" % ", ".join(unbound))
	model.free()
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)
	return true
