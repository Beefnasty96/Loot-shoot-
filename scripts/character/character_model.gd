class_name CharacterModel
extends Node3D
## A person: the shared base body + Appearance (skin, hair, eyes, height) +
## Equipment (worn gear). Faces -Z like the player.
##
## Gear visuals:
## - SKINNED items: their meshes are moved onto this character's Skeleton3D.
##   Skin binds are by bone name, so any item built on the base rig fits.
## - RIGID items: mounted on a BoneAttachment3D (offset by the bone's rest pose,
##   since they were modelled in rest-pose space).
## Body regions an item covers are hidden.
##
## Pose: procedural until we have animations. Two-bone IK for arms and legs
## (hands to a pistol grip or hanging, feet planted with a simple walk cycle),
## crouch, aim pitch through the spine and head, finger curl.
##
## Physics: every human has a mass (from height) plus the weight of what they
## wear and carry, spread over 14 ragdoll bodies by real body-segment
## proportions. Hits make the struck part flinch (alive) or push the ragdoll
## (dead); start_ragdoll() hands the body over to physics.

const BODY_SCENE := preload("res://assets/characters/base/body.glb")
const BODY_SHADER := preload("res://shaders/body.gdshader")
const CLOTH_SHADER := preload("res://shaders/cloth.gdshader")
const JERSEY_SHADER := preload("res://shaders/jersey.gdshader")
const DIGITS := preload("res://assets/gear/football_jersey/digits.png")
const MASKS_A := preload("res://assets/characters/base/textures/body_masks_a.png")
const MASKS_B := preload("res://assets/characters/base/textures/body_masks_b.png")

enum PoseMode { IDLE, PISTOL, KNIFE, RIFLE }   ## RIFLE: right hand on the pistol grip, left under the handguard.

var equipment := Equipment.new()
var appearance := Appearance.new()
var skeleton: Skeleton3D
var regions: Dictionary = {}       ## region name -> MeshInstance3D
var layers := 1:
	set(v):
		layers = v
		_apply_layers(self)

# Pose inputs (set every frame by whoever drives this character).
var pose_mode: PoseMode = PoseMode.IDLE
var aim_pitch := 0.0               ## Radians, positive = looking up.
var move_speed := 0.0              ## m/s
var move_velocity := Vector3.ZERO  ## World-space ground velocity (m/s). Gives the gait its direction: strafing, backing up.
var crouch := 0.0                  ## 0..1
var climb := 0.0                   ## 0..1: on a ladder, hands and feet on the rungs (the ladder is ahead, +Z)
var climb_rate := 0.0              ## m/s up (+) or down (-) the ladder
var _climb_phase := 0.0
var grip_right: Node3D             ## World-space wrist targets for PoseMode.PISTOL.
var grip_left: Node3D
var grip_point: Node3D             ## What the hands wrap around (pistol grip centre).

var _root: Node3D
var _body_mat: ShaderMaterial
var _visuals: Dictionary = {}      ## slot -> Array[Node]
var _bone: Dictionary = {}
var _rest_local: Array[Transform3D] = []
var _rest_global: Array[Transform3D] = []
var _parent: PackedInt32Array = []
var _child_dir: Array[Vector3] = []
var _phase := 0.0                  ## Gait cycle, 0..1. Left heel strikes at 0, right at 0.5.
# Gait, worked out each frame from the move velocity (skeleton space).
var _g_vel := Vector3.ZERO         ## Smoothed velocity
var _g_dir := Vector3.BACK         ## Travel direction (skeleton +Z is forward)
var _g_amp := 0.0                  ## 0 standing still .. 1 full gait, eased in and out
var _g_run := 0.0                  ## 0 walking .. 1 running
var _g_stroke := 0.0               ## How far a planted foot travels under the body in one stance
var _g_beta := 0.6                 ## Share of the cycle a foot spends on the ground

# ---- wounded body language (set by Npc from its DamageModel; all 0..1)
var hurt := {leg_l = 0.0, leg_r = 0.0, arm_l = 0.0, arm_r = 0.0, torso = 0.0, head = 0.0}
var pain := 0.0                    ## Fast breathing, hunching, trembling.
var shock := 0.0                   ## Blood loss: head droops, skin goes pale.
var kneel := 0.0                   ## Down on one knee (the hurt leg).
var sit := 0.0                     ## Down on the ground, propped on one arm.
var clutch: Node3D                 ## A wound to press a hand on (world position), or null.
var _clutch_k := 0.0
var _t := 0.0
var _pale := -1.0

# ---- ragdoll / mass
## Body-segment share of mass (Dempster / Winter tables), collision radius, cone swing, twist.
## Bones not listed (Chest, Neck, hands, fingers, toes) ride on their parent.
const RAGDOLL := [
	["Hips", 0.142, 0.11, 0.0, 0.0],
	["Spine", 0.139, 0.12, 20.0, 15.0],
	["UpperChest", 0.216, 0.14, 20.0, 15.0],
	["Head", 0.081, 0.10, 40.0, 30.0],
	["LeftUpperArm", 0.028, 0.045, 80.0, 40.0],
	["LeftLowerArm", 0.022, 0.04, 75.0, 5.0],
	["RightUpperArm", 0.028, 0.045, 80.0, 40.0],
	["RightLowerArm", 0.022, 0.04, 75.0, 5.0],
	["LeftUpperLeg", 0.100, 0.07, 60.0, 15.0],
	["LeftLowerLeg", 0.0465, 0.055, 75.0, 5.0],
	["LeftFoot", 0.0145, 0.045, 25.0, 5.0],
	["RightUpperLeg", 0.100, 0.07, 60.0, 15.0],
	["RightLowerLeg", 0.0465, 0.055, 75.0, 5.0],
	["RightFoot", 0.0145, 0.045, 25.0, 5.0],
]
## Which ragdoll bodies carry the weight of gear in each slot.
const GEAR_LOAD := {
	head = ["Head"], face = ["Head"], torso_inner = ["Spine", "UpperChest"], torso_outer = ["Spine", "UpperChest"],
	vest = ["UpperChest"], back = ["UpperChest"], belt = ["Hips"], hands = ["LeftLowerArm", "RightLowerArm"],
	legs = ["Hips", "LeftUpperLeg", "RightUpperLeg"], feet = ["LeftFoot", "RightFoot"], accessory = ["LeftLowerArm"],
}
const RAGDOLL_LAYER := 16   ## Physics layer 5: ragdolls collide with the world and each other, bullets use hitboxes.
var ragdoll_active := false
var _sim: PhysicalBoneSimulator3D
var _pbones: Dictionary = {}      ## bone name -> PhysicalBone3D
## Hit reaction springs: region -> [axis (rig space), angle, angular velocity]
var _react: Dictionary = {}


func _ready() -> void:
	_root = Node3D.new()
	_root.rotation.y = PI          # the rig faces +Z; the game faces -Z
	add_child(_root)
	var body := BODY_SCENE.instantiate()
	_root.add_child(body)
	skeleton = body.find_children("*", "Skeleton3D", true, false)[0]
	for c in skeleton.get_children():
		if c is MeshInstance3D and String(c.name).begins_with("Body_"):
			regions[String(c.name).substr(5)] = c
	_body_mat = ShaderMaterial.new()
	_body_mat.shader = BODY_SHADER
	_body_mat.set_shader_parameter("masks_a", MASKS_A)
	_body_mat.set_shader_parameter("masks_b", MASKS_B)
	for mi: MeshInstance3D in regions.values():
		mi.material_override = _body_mat
	equipment.changed.connect(_on_equipment_changed)
	_cache_skeleton()
	_build_ragdoll()
	apply_appearance()
	_apply_layers(self)


# ------------------------------------------------------------------ appearance + gear

func apply_appearance() -> void:
	if _body_mat == null:
		return
	update_ragdoll_masses()
	_body_mat.set_shader_parameter("skin_tone", appearance.skin_tone)
	_pale = -1.0
	_body_mat.set_shader_parameter("hair_color", appearance.hair_color)
	_body_mat.set_shader_parameter("eye_color", appearance.eye_color)
	_body_mat.set_shader_parameter("underwear_color", appearance.underwear_color)
	_body_mat.set_shader_parameter("scalp_hair", appearance.scalp_hair)
	_body_mat.set_shader_parameter("beard", appearance.beard)
	_body_mat.set_shader_parameter("brows", appearance.brows)
	_root.scale = Vector3.ONE * appearance.height


## What people wear, by style: per piece, weighted choices (ids from GearDB).
## face / belt: how often they wear one.
const OUTFITS := {
	civilian = {
		top = [["tshirt", 30], ["longsleeve", 14], ["tank_top", 6], ["flannel", 12], ["buttonup", 10], ["combat_shirt", 2],
			["polo", 10], ["sweater", 10], ["dress_shirt", 7], ["jersey", 6]],
		outer = [["jacket", 10], ["hoodie", 24], ["windbreaker", 12], ["puffer", 12], ["work_jacket", 10], ["softshell", 6], ["coveralls", 4],
			["denim_jacket", 12], ["leather_jacket", 8], ["parka", 8], ["fleece", 12], ["bomber", 8], ["rain_jacket", 8], ["blazer", 6]],
		legs = [["pants", 14], ["jeans", 40], ["shorts", 12], ["sweatpants", 12], ["combat_pants", 3], ["chinos", 16], ["dress_pants", 6], ["overalls", 4]],
		feet = [["boots", 24], ["sneakers", 50], ["tac_boots", 6], ["hiking_boots", 12], ["dress_shoes", 8], ["cowboy_boots", 5]],
		head = [["beanie", 30], ["cap", 46], ["boonie", 8], ["hardhat", 8], ["bucket_hat", 10], ["cowboy_hat", 5]],
		hands = [["gloves", 30], ["work_gloves", 45], ["fingerless_gloves", 25]],
		vest = [["vest", 40], ["hivis", 60]],
		back = [["backpack", 30], ["bookbag", 25], ["sling_bag", 15], ["hiking_pack", 10], ["hydration_pack", 10], ["assault_pack", 5], ["rucksack", 5]],
		face = [["sunglasses", 50], ["shooting_glasses", 8], ["bandana", 14], ["balaclava", 6], ["neck_gaiter", 10], ["med_mask", 10], ["gas_mask", 2]],
		belt = [["belt", 92], ["battle_belt", 8]],
		accessory = [["ear_pro", 100]],
		face_chance = 0.15, belt_chance = 0.35, accessory_chance = 0.03,
	},
	hostile = {
		top = [["combat_shirt", 30], ["tshirt", 25], ["longsleeve", 18], ["flannel", 12], ["tank_top", 5], ["sweater", 6], ["jersey", 4]],
		outer = [["jacket", 20], ["softshell", 24], ["hoodie", 24], ["windbreaker", 8], ["puffer", 5], ["work_jacket", 8],
			["fleece", 12], ["bomber", 8], ["parka", 8], ["leather_jacket", 6], ["denim_jacket", 4]],
		legs = [["combat_pants", 35], ["pants", 25], ["jeans", 28], ["sweatpants", 8], ["chinos", 6]],
		feet = [["tac_boots", 42], ["boots", 30], ["sneakers", 16], ["hiking_boots", 12]],
		head = [["beanie", 30], ["cap", 30], ["boonie", 30], ["bucket_hat", 10]],
		hands = [["gloves", 60], ["fingerless_gloves", 30], ["work_gloves", 10]],
		vest = [["vest", 100]],
		back = [["assault_pack", 35], ["backpack", 20], ["rucksack", 20], ["sling_bag", 10], ["hydration_pack", 10], ["hiking_pack", 5]],
		face = [["balaclava", 32], ["shooting_glasses", 20], ["sunglasses", 12], ["bandana", 14], ["neck_gaiter", 16], ["gas_mask", 6]],
		belt = [["battle_belt", 60], ["belt", 40]],
		accessory = [["ear_pro", 100]],
		face_chance = 0.4, belt_chance = 0.4, accessory_chance = 0.1,
	},
}


static func _weighted(table: Array, rng: RandomNumberGenerator) -> String:
	var total := 0
	for e: Array in table:
		total += int(e[1])
	var roll := rng.randi() % total
	for e: Array in table:
		roll -= int(e[1])
		if roll < 0:
			return e[0]
	return table[0][0]


## Random clothes from the catalogue, in a style (OUTFITS). Which piece is worn comes
## from a generator of its own, seeded from `rng` without drawing from it, and `rng`
## makes exactly the draws it always did, so generated levels don't change.
## A themed faction's name as the style dresses them in one of its looks (Faction.LOOKS).
## team: which team's colours, for a faction that plays for one.
func random_outfit(rng: RandomNumberGenerator, style := "civilian", team := 0) -> void:
	if Faction.themed(style):
		var frng := RandomNumberGenerator.new()
		frng.seed = hash(str(rng.state) + "outfit")
		for chance: float in [0.9, 0.4, 1.0, 0.95, 0.25, 0.45, 0.15, 0.3]:     # the draws below
			if chance >= 1.0 or rng.randf() < chance:
				rng.randi()
		Faction.dress(equipment, style, frng, false, team)
		return
	var table: Dictionary = OUTFITS.get(style, OUTFITS.civilian)
	var vrng := RandomNumberGenerator.new()
	vrng.seed = hash(str(rng.state) + "outfit")
	var pick := func(kind: String, colour_rng: RandomNumberGenerator) -> GearInstance:
		var id := _weighted(table[kind], vrng) if table.has(kind) else kind
		var it := GearDB.get_item(id)
		return GearInstance.create(id, colour_rng.randi() % maxi(1, it.colors.size()))
	if rng.randf() < 0.9:
		equipment.equip(pick.call("top", rng))
	if rng.randf() < 0.4:
		equipment.equip(pick.call("outer", rng))
	equipment.equip(pick.call("legs", rng))
	if rng.randf() < 0.95:
		equipment.equip(pick.call("feet", rng))
	if rng.randf() < 0.25:
		equipment.equip(pick.call("hands", rng))
	if rng.randf() < 0.45:
		equipment.equip(pick.call("head", rng))
	if rng.randf() < 0.15:
		equipment.equip(pick.call("vest", rng))
	if rng.randf() < 0.3:
		equipment.equip(pick.call("back", rng))
	if vrng.randf() < float(table.face_chance):
		equipment.equip(pick.call("face", vrng))
	if vrng.randf() < float(table.belt_chance):
		equipment.equip(pick.call("belt", vrng))
	if vrng.randf() < float(table.get("accessory_chance", 0.0)):
		equipment.equip(pick.call("accessory", vrng))


func _on_equipment_changed(slot: String) -> void:
	update_ragdoll_masses()
	for n: Node in _visuals.get(slot, []):
		if is_instance_valid(n):
			n.queue_free()
	_visuals.erase(slot)
	var g := equipment.get_slot(slot)
	if g:
		_visuals[slot] = _build_visual(g)
	var hidden := equipment.hidden_regions()
	for r: String in regions:
		regions[r].visible = not hidden.has(r)


func refresh_slot(slot: String) -> void:
	_on_equipment_changed(slot)


func _build_visual(g: GearInstance) -> Array[Node]:
	var item := g.item
	var mat := ShaderMaterial.new()
	mat.shader = JERSEY_SHADER if item.numbered else CLOTH_SHADER
	if item.numbered:
		mat.set_shader_parameter("digits", DIGITS)
		mat.set_shader_parameter("number", g.number)
		mat.set_shader_parameter("number_color", g.accent())
	if ResourceLoader.exists(item.texture_path):
		mat.set_shader_parameter("detail", load(item.texture_path))
	mat.set_shader_parameter("main_color", g.color())
	var pat := g.pattern()
	if pat != "":
		var pd: Dictionary = GearDB.PATTERNS[pat]
		mat.set_shader_parameter("pattern", int(pd.kind))
		for i in 3:
			mat.set_shader_parameter("pat%d" % (i + 1), pd.c[i])
	mat.set_shader_parameter("accent_color", g.accent())
	if item.trim.a > 0.0:
		mat.set_shader_parameter("trim_color", item.trim)
		mat.set_shader_parameter("trim_metal", item.trim_metal)
	mat.set_shader_parameter("roughness", item.roughness)
	var out: Array[Node] = []
	var scene: Node = (load(item.scene_path) as PackedScene).instantiate()
	if item.kind == GearItem.Kind.SKINNED:
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			mi.get_parent().remove_child(mi)
			skeleton.add_child(mi)
			mi.transform = Transform3D.IDENTITY
			mi.skeleton = mi.get_path_to(skeleton)
			mi.material_override = mat
			out.append(mi)
		scene.free()
	else:
		var att := BoneAttachment3D.new()
		att.bone_name = item.attach_bone
		skeleton.add_child(att)
		var holder := Node3D.new()
		holder.transform = skeleton.get_bone_global_rest(skeleton.find_bone(item.attach_bone)).affine_inverse()
		att.add_child(holder)
		holder.add_child(scene)
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = mat
		out.append(att)
	for n in out:
		_apply_layers(n)
	return out


## Other people's bodies also sit on CHAR_LAYER, the only layer wound decals project
## onto (so a wound never stains a wall behind someone; the player's own body is layer 2).
const CHAR_LAYER := 1 << 11


func _apply_layers(node: Node) -> void:
	if node is VisualInstance3D and not node is Decal:
		node.layers = layers | (CHAR_LAYER if layers & 1 else 0)
	for c in node.get_children():
		_apply_layers(c)


# ------------------------------------------------------------------ pose

# ------------------------------------------------------------------ scars

## Scar Tissue: old cuts on the face, in the order you get them. Each is seven points down
## its length: where (rig rest space) and which way the skin faces there.
const SCARS := [
	[0.0470, 1.7370, 0.1180, 0.46, 0.20, 0.86, 0.0487, 1.7246, 0.1186, 0.46, -0.14, 0.88, 0.0499, 1.7122, 0.1161, 0.46, -0.14, 0.88, 0.0505, 1.6997, 0.1145, 0.47, 0.36, 0.81, 0.0506, 1.6872, 0.1204, 0.47, 0.36, 0.81, 0.0501, 1.6746, 0.1256, 0.47, 0.36, 0.81, 0.0490, 1.6620, 0.1312, 0.47, 0.36, 0.81],
	[-0.0300, 1.6570, 0.1434, -0.54, -0.20, 0.82, -0.0352, 1.6527, 0.1391, -0.54, -0.20, 0.82, -0.0401, 1.6486, 0.1350, -0.54, -0.20, 0.82, -0.0447, 1.6445, 0.1311, -0.54, -0.20, 0.82, -0.0491, 1.6406, 0.1274, -0.54, -0.20, 0.82, -0.0532, 1.6367, 0.1239, -0.54, -0.20, 0.82, -0.0570, 1.6330, 0.1206, -0.54, -0.20, 0.82],
	[-0.0130, 1.7435, 0.1341, -0.46, 0.20, 0.86, -0.0092, 1.7416, 0.1366, -0.46, 0.20, 0.86, -0.0052, 1.7403, 0.1391, -0.46, 0.20, 0.86, -0.0010, 1.7395, 0.1416, -0.46, 0.20, 0.86, 0.0034, 1.7393, 0.1403, 0.46, 0.20, 0.86, 0.0081, 1.7396, 0.1376, 0.46, 0.20, 0.86, 0.0130, 1.7405, 0.1347, 0.46, 0.20, 0.86],
	[0.0120, 1.6030, 0.1426, 0.54, -0.20, 0.82, 0.0135, 1.5999, 0.1409, 0.54, -0.20, 0.82, 0.0148, 1.5968, 0.1394, 0.54, -0.20, 0.82, 0.0158, 1.5935, 0.1381, 0.54, -0.20, 0.82, 0.0164, 1.5901, 0.1369, 0.54, -0.20, 0.82, 0.0169, 1.5866, 0.1360, 0.54, -0.20, 0.82, 0.0170, 1.5830, 0.1352, 0.54, -0.20, 0.82],
	[-0.0110, 1.6900, 0.1411, -0.47, 0.36, 0.81, -0.0073, 1.6881, 0.1441, -0.47, 0.36, 0.81, -0.0037, 1.6864, 0.1469, -0.47, 0.36, 0.81, 0.0000, 1.6850, 0.1497, -0.47, 0.36, 0.81, 0.0037, 1.6838, 0.1482, 0.47, 0.36, 0.81, 0.0073, 1.6828, 0.1467, 0.47, 0.36, 0.81, 0.0110, 1.6820, 0.1451, 0.47, 0.36, 0.81],
	[0.0280, 1.6340, 0.1380, 0.54, -0.20, 0.82, 0.0312, 1.6305, 0.1351, 0.54, -0.20, 0.82, 0.0342, 1.6268, 0.1322, 0.54, -0.20, 0.82, 0.0370, 1.6227, 0.1294, 0.54, -0.20, 0.82, 0.0396, 1.6184, 0.1267, 0.54, -0.20, 0.82, 0.0419, 1.6139, 0.1240, 0.54, -0.20, 0.82, 0.0440, 1.6090, 0.1213, 0.54, -0.20, 0.82],
	[-0.0540, 1.7480, 0.1115, -0.46, 0.20, 0.86, -0.0524, 1.7429, 0.1137, -0.46, 0.20, 0.86, -0.0509, 1.7378, 0.1158, -0.46, 0.20, 0.86, -0.0495, 1.7325, 0.1178, -0.46, 0.20, 0.86, -0.0482, 1.7271, 0.1193, -0.46, -0.14, 0.88, -0.0471, 1.7216, 0.1190, -0.46, -0.14, 0.88, -0.0460, 1.7160, 0.1187, -0.46, -0.14, 0.88],
	[-0.0100, 1.6220, 0.1476, -0.54, -0.20, 0.82, -0.0112, 1.6173, 0.1459, -0.54, -0.20, 0.82, -0.0121, 1.6127, 0.1443, -0.54, -0.20, 0.82, -0.0127, 1.6080, 0.1430, -0.54, -0.20, 0.82, -0.0131, 1.6033, 0.1418, -0.54, -0.20, 0.82, -0.0132, 1.5987, 0.1409, -0.54, -0.20, 0.82, -0.0130, 1.5940, 0.1402, -0.54, -0.20, 0.82],
]
var _scars: Node3D


## Show the first `n` of them (there are eight; after that you're out of face).
func set_scars(n: int) -> void:
	if _scars:
		_scars.queue_free()
		_scars = null
	if n <= 0:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: Array in SCARS.slice(0, n):
		var left: Array[Vector3] = []
		var right: Array[Vector3] = []
		var up: Array[Vector3] = []
		for k in 7:
			var p := Vector3(s[k * 6], s[k * 6 + 1], s[k * 6 + 2])
			var nm := Vector3(s[k * 6 + 3], s[k * 6 + 4], s[k * 6 + 5]).normalized()
			var a := maxi(k - 1, 0) * 6
			var b := mini(k + 1, 6) * 6
			var along := Vector3(s[b], s[b + 1], s[b + 2]) - Vector3(s[a], s[a + 1], s[a + 2])
			var side := along.cross(nm).normalized() * 0.0021 * sin(PI * (k + 0.6) / 7.2)
			p += nm * 0.0007
			left.append(p - side)
			right.append(p + side)
			up.append(nm)
		for k in 6:
			for v: Array in [[left[k], k], [right[k + 1], k + 1], [right[k], k], [left[k], k], [left[k + 1], k + 1], [right[k + 1], k + 1]]:
				st.set_normal(up[v[1]])
				st.add_vertex(v[0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = appearance.skin_tone.lerp(Color(0.95, 0.62, 0.56), 0.7)
	m.roughness = 0.45
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var att := BoneAttachment3D.new()
	att.bone_name = "Head"
	skeleton.add_child(att)
	mi.transform = skeleton.get_bone_global_rest(skeleton.find_bone("Head")).affine_inverse()
	att.add_child(mi)
	_scars = att
	_apply_layers(att)


func _cache_skeleton() -> void:
	var n := skeleton.get_bone_count()
	_rest_local.resize(n)
	_rest_global.resize(n)
	_child_dir.resize(n)
	_parent.resize(n)
	for i in n:
		_bone[skeleton.get_bone_name(i)] = i
		_rest_local[i] = skeleton.get_bone_rest(i)
		_parent[i] = skeleton.get_bone_parent(i)
		_rest_global[i] = skeleton.get_bone_global_rest(i)
		_child_dir[i] = Vector3.ZERO
	for i in n:
		var p := _parent[i]
		if p >= 0 and _child_dir[p] == Vector3.ZERO:
			_child_dir[p] = _rest_local[i].origin
	for i in n:
		if _child_dir[i] == Vector3.ZERO:  # leaf: continue the parent's direction
			var p := _parent[i]
			var d := _rest_global[i].origin - _rest_global[p].origin if p >= 0 else Vector3.UP
			_child_dir[i] = _rest_global[i].basis.inverse() * d.normalized() * 0.03
	# What each bone is, worked out once (the pose used to compare names every frame).
	_role.resize(n)
	_side.resize(n)
	_link_a.resize(n)
	_link_b.resize(n)
	_curl_k.resize(n)
	for i in n:
		var name := skeleton.get_bone_name(i)
		_side[i] = 1.0 if name.begins_with("Left") else -1.0
		_link_a[i] = -1
		_link_b[i] = -1
		_curl_k[i] = 0.0
		if name == "Hips":
			_role[i] = R_HIPS
		elif name == "Spine":
			_role[i] = R_SPINE
		elif name == "UpperChest":
			_role[i] = R_CHEST
		elif name == "Head":
			_role[i] = R_HEAD
		elif name.ends_with("UpperLeg"):
			_role[i] = R_LEG
			_link_a[i] = _b(name.replace("Upper", "Lower"))
			_link_b[i] = _b(name.replace("UpperLeg", "Foot"))
		elif name.ends_with("UpperArm"):
			_role[i] = R_ARM
			_link_a[i] = _b(name.replace("Upper", "Lower"))
			_link_b[i] = _b(name.replace("UpperArm", "Hand"))
		elif name.contains("Index") or name.contains("Middle") or name.contains("Ring") or name.contains("Little") or name.contains("Thumb"):
			_role[i] = R_FINGER
			_link_a[i] = _b(("Left" if _side[i] > 0 else "Right") + "Hand")
			_curl_k[i] = 0.35 if name.contains("Thumb") else (0.8 if name.ends_with("Proximal") else 1.0)
		else:
			_role[i] = R_OTHER
	_i_hips = _b("Hips")
	_i_lul = _b("LeftUpperLeg")
	_i_lfoot = _b("LeftFoot")
	_i_lua = _b("LeftUpperArm")
	_i_rua = _b("RightUpperArm")


enum { R_OTHER, R_HIPS, R_SPINE, R_CHEST, R_HEAD, R_LEG, R_ARM, R_FINGER }
var _role := PackedInt32Array()
var _side := PackedFloat32Array()
var _link_a := PackedInt32Array()     # leg: knee, arm: forearm, finger: hand
var _link_b := PackedInt32Array()     # leg: foot, arm: hand
var _curl_k := PackedFloat32Array()
var _i_hips := -1
var _i_lul := -1
var _i_lfoot := -1
var _i_lua := -1
var _i_rua := -1


func _b(name: String) -> int:
	return _bone.get(name, -1)


## Rotate a bone so its rest direction points along `dir` (skeleton space).
func _aim(neutral: Transform3D, i: int, dir: Vector3) -> Transform3D:
	var d := (neutral.basis * _child_dir[i]).normalized()
	var t := dir.normalized()
	if d.dot(t) > 0.99999:
		return neutral
	return Transform3D(Basis(Quaternion(d, t)) * neutral.basis, neutral.origin)


func _rot(neutral: Transform3D, axis: Vector3, angle: float) -> Transform3D:
	return Transform3D(Basis(axis.normalized(), angle) * neutral.basis, neutral.origin)


## Two-bone IK: returns the elbow/knee position.
func _two_bone(a: Vector3, target: Vector3, l1: float, l2: float, pole: Vector3) -> Vector3:
	var d := target - a
	var dist := clampf(d.length(), 0.01, l1 + l2 - 0.001)
	var dn := d.normalized()
	var along := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	var h := sqrt(maxf(l1 * l1 - along * along, 0.0))
	var pp := (pole - dn * pole.dot(dn)).normalized()
	return a + dn * along + pp * h


func _process(delta: float) -> void:
	if skeleton == null or ragdoll_active:
		return
	for k: String in _react:
		var r: Array = _react[k]
		r[2] += (-r[1] * 180.0 - r[2] * 16.0) * delta    # stiff, well-damped spring: a sharp flinch
		r[1] += r[2] * delta
	_t += delta
	_clutch_k = move_toward(_clutch_k, 1.0 if clutch and is_instance_valid(clutch) else 0.0, delta * 2.5)
	if _body_mat and absf(shock - _pale) > 0.02:
		_pale = shock
		var c := appearance.skin_tone
		var lum := c.get_luminance()
		_body_mat.set_shader_parameter("skin_tone", c.lerp(Color(lum * 1.05, lum * 1.02, lum * 1.08), shock * 0.7).lightened(shock * 0.08))
	# Far away or off screen, pose less often (the time adds up, so the gait keeps pace).
	_lod_dt += delta
	_lod_wait -= 1
	if _lod_wait > 0:
		return
	_lod_wait = _lod_interval()
	if _lod_first:      # spread the people who share an interval over different frames
		_lod_first = false
		_lod_wait += randi() % _lod_wait
	var dt := _lod_dt
	_lod_dt = 0.0
	_gait(dt)
	_climb_phase = fmod(_climb_phase + climb_rate * dt / (2.0 * 0.3048) + 1.0, 1.0)   # a hand-over-hand cycle every two rungs
	_pose()


## Pose every frame up close or on screen nearby; every 2nd frame on screen past 25 m;
## every 4th off screen. Off by setting `lod` false (tests, cut-scenes).
var lod := true
var _lod_dt := 0.0
var _lod_wait := 0
var _lod_first := true


func _lod_interval() -> int:
	if not lod:
		return 1
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return 1
	var at := global_position + Vector3(0, 1.0, 0)
	var d := cam.global_position.distance_to(at)
	if d < 8.0:
		return 1
	if cam.is_position_in_frustum(at) or cam.is_position_in_frustum(global_position) or cam.is_position_in_frustum(at + Vector3(0, 0.8, 0)):
		return 1 if d < 25.0 else 2
	return 4


## Foot-planted gait. A planted foot slides back under the body at exactly the travel speed,
## so the cadence and stride come out of the speed: stroke = speed x stance time.
func _gait(delta: float) -> void:
	var xf := skeleton.global_transform
	var scale := maxf(xf.basis.get_scale().x, 0.01)
	var v := Vector3.ZERO
	if move_velocity.length_squared() > 0.0004:
		v = xf.basis.inverse() * move_velocity
	elif move_speed > 0.05:
		v = Vector3(0.0, 0.0, move_speed / scale)   # no direction given: assume forward
	v.y = 0.0
	_g_vel = _g_vel.lerp(v, minf(1.0, delta * 10.0))
	var s := _g_vel.length()
	if s > 0.08:
		_g_dir = _g_dir.slerp(_g_vel / s, minf(1.0, delta * 12.0)).normalized()
	_g_amp = move_toward(_g_amp, clampf((s - 0.08) / 0.7, 0.0, 1.0), delta * 4.0)
	_g_run = clampf((s - 2.4) / 2.2, 0.0, 1.0) * (1.0 - crouch)
	var cadence := (0.9 + 0.25 * s) * lerpf(1.0, 1.08, crouch)       # strides per second (short quick steps crouched)
	cadence /= 1.0 - 0.35 * absf(_g_dir.x)     # side-steps: quicker, shorter, so the legs don't cross
	cadence = clampf(cadence, 0.8, 2.2)
	_g_beta = lerpf(0.62, 0.4, _g_run)
	_g_stroke = minf(s * _g_beta / cadence, lerpf(0.9, 0.5, crouch))
	if _g_amp > 0.0:
		_phase = fmod(_phase + delta * cadence, 1.0)


## Legs are nearly straight standing, so the hips sink a little to let the feet reach
## half a stroke in front and behind (plus a touch of knee bend).
func _stride_drop() -> float:
	var leg := _rest_global[_i_lul].origin.y - _rest_global[_i_lfoot].origin.y
	var half := _g_stroke * 0.5
	return (leg - sqrt(maxf(leg * leg - half * half, 0.0)) + 0.015) * _g_amp * (1.0 - crouch)


## Pelvis turn: the hip of the leg swinging forward comes forward with it.
func _hip_yaw() -> float:
	return -cos(TAU * _phase) * lerpf(0.1, 0.14, _g_run) * lerpf(1.0, 0.6, crouch) * _g_amp * absf(_g_dir.z) * signf(_g_dir.z + 0.001)


## One leg's place in the gait: [offset along travel, lift, foot pitch (+ = toes up)].
func _leg_cycle(u: float) -> Array:
	var off: float
	var lift: float
	var pitch: float
	var heel := 0.06
	if u < _g_beta:   # stance: planted, sliding back under the body; heel strike, then roll onto the toes
		var t := u / _g_beta
		off = lerpf(0.5, -0.5, t)
		pitch = 0.24 * (1.0 - smoothstep(0.0, 0.18, t)) - 0.5 * smoothstep(0.7, 1.0, t)
		lift = heel * smoothstep(0.7, 1.0, t)
	else:             # swing: toe off, knee up, reach forward, toes up for the next heel strike
		var w := (u - _g_beta) / (1.0 - _g_beta)
		off = lerpf(-0.5, 0.5, smoothstep(0.0, 1.0, w))
		var clear := lerpf(0.09, 0.16, _g_run) * lerpf(1.0, 0.65, crouch)
		lift = heel * (1.0 - smoothstep(0.0, 0.3, w)) + sin(PI * w) * clear
		pitch = lerpf(-0.5, 0.24, smoothstep(0.1, 0.85, w))
	return [off * _g_stroke, lift, pitch]


func _pose() -> void:
	var n := _rest_local.size()
	var G: Array[Transform3D] = []
	G.resize(n)
	var to_skel := skeleton.global_transform.affine_inverse()
	var pending := {}   # bone -> desired direction (computed by IK at the chain root)
	var two_hand := pose_mode == PoseMode.PISTOL or pose_mode == PoseMode.RIFLE
	var curl := 1.25 if two_hand or pose_mode == PoseMode.KNIFE else 0.35   # a fist round a grip
	var drop := crouch * 0.42
	# Wounded: favour the worse leg, hunch over torso wounds, breathe hard, go down.
	var hips_y := _rest_global[_i_hips].origin.y
	var limp: float = maxf(hurt.leg_l, hurt.leg_r)
	var bad := 1.0 if hurt.leg_l >= hurt.leg_r else -1.0       # side of the worse leg (+1 = their left)
	var standing := (1.0 - kneel) * (1.0 - sit)
	drop += limp * 0.03 * standing
	drop -= crouch * 0.08 * _g_amp      # crouch-walking rides a little higher than a still crouch
	drop = lerpf(drop, hips_y - 0.55, kneel * (1.0 - sit))
	drop = lerpf(drop, hips_y - 0.17, sit)
	var hunch: float = clampf(hurt.torso * 0.45 + pain * 0.15 + shock * 0.15, 0.0, 0.6) * (1.0 - sit * 0.5)
	var breath := sin(_t * lerpf(1.6, 4.5, maxf(pain, shock))) * 0.03 * (0.3 + pain)
	var tremble := (sin(_t * 31.0) * 0.5 + sin(_t * 47.0) * 0.5) * 0.012 * maxf(pain - 0.3, shock)
	var clutch_skel := to_skel * clutch.global_position if clutch and is_instance_valid(clutch) else Vector3.ZERO
	var clutch_side := 0.0
	if _clutch_k > 0.0:
		clutch_side = 1.0 if clutch_skel.x >= 0.0 else -1.0
		var arm_on := "arm_l" if clutch_side > 0 else "arm_r"
		if hurt[arm_on] > 0.4 or clutch_skel.distance_to(_rest_global[_i_lua if clutch_side > 0 else _i_rua].origin) < 0.45:
			clutch_side = -clutch_side   # use the other hand on a wounded arm or shoulder

	for i in n:
		var p := _parent[i]
		var pg: Transform3D = G[p] if p >= 0 else Transform3D.IDENTITY
		var neutral: Transform3D = pg * _rest_local[i]
		var want := neutral
		var role := _role[i]
		var side := _side[i]

		if role == R_HIPS:
			var buckle := (_react_angle("leg_l") + _react_angle("leg_r")) * 0.25
			# Two bobs a stride (low at heel strike, high over the planted foot), sway onto the
			# planted leg, and the pelvis turns with the swinging leg.
			var bob := lerpf(0.022, 0.035, _g_run) * lerpf(1.0, 0.45, crouch) * _g_amp * standing
			want.origin.y -= drop + absf(buckle) + bob * cos(TAU * 2.0 * _phase) + _stride_drop() * standing
			want.origin.x += sin(TAU * _phase) * lerpf(0.022, 0.008, _g_run) * _g_amp * standing
			want = _rot(want, Vector3.UP, _hip_yaw() * standing)
			want.origin += Vector3(0.0, -0.04 + sin(TAU * _climb_phase * 2.0) * 0.02, 0.02) * climb
			want.origin.x -= bad * limp * 0.05 * standing         # weight onto the good leg
			want = _rot(want, Vector3.FORWARD, bad * limp * 0.07 * standing)
			want = _rot(want, Vector3.RIGHT, -0.25 * sit)          # sitting: pelvis rolls back
		elif role == R_SPINE:
			# Lean into the travel: more when running, a lot when crouch-walking.
			var lean := (0.04 + 0.14 * _g_run + 0.12 * crouch) * _g_amp * standing
			want = _rot(neutral, Vector3.UP, -_hip_yaw() * standing * (1.0 if two_hand else 1.5) * 0.6)
			want = _rot(want, Vector3.RIGHT, crouch * 0.25 + hunch * 0.55 + sit * 0.2 + lean * _g_dir.z)
			want = _rot(want, Vector3.BACK, -lean * _g_dir.x * 0.5)
			want = _apply_react(want, "torso", 0.4)
		elif role == R_CHEST:
			var pitch := aim_pitch * (0.45 if two_hand else 0.15)
			want = _rot(neutral, Vector3.UP, -_hip_yaw() * standing * (1.0 if two_hand else 1.5) * 0.4)
			want = _rot(want, Vector3.LEFT, pitch - hunch * 0.45 - breath)
			if clutch_side != 0.0:
				want = _rot(want, Vector3.FORWARD, -clutch_side * 0.12 * _clutch_k * (hurt.torso + 0.3))   # curl toward the wound
			want = _apply_react(want, "torso", 0.6)
		elif role == R_HEAD:
			want = _rot(neutral, Vector3.LEFT, aim_pitch * 0.4 - shock * 0.55 - hurt.head * 0.2 + tremble)
			want = _rot(want, Vector3.FORWARD, hurt.head * 0.15 + tremble)
			want = _apply_react(want, "head", 1.0)
		elif role == R_LEG:
			var hip := neutral.origin
			var knee_i := _link_a[i]
			var foot_i := _link_b[i]
			var ankle := _rest_global[foot_i].origin
			var cyc := _leg_cycle(fmod(_phase + (0.0 if side > 0 else 0.5), 1.0))
			var gait := _g_amp * standing
			ankle += _g_dir * float(cyc[0]) * gait
			ankle.y += float(cyc[1]) * gait
			var foot_pitch := float(cyc[2]) * gait * _g_dir.z     # backing up lands toes first
			ankle.x += side * (crouch * 0.09 + absf(_g_dir.x) * 0.04 * gait)   # wider base crouched or side-stepping
			if climb > 0.0:   # on the rungs: one foot a rung or two above the other, toes on the bar
				var up := 0.2 + 0.16 * sin(TAU * _climb_phase + (0.0 if side > 0 else PI))
				ankle = ankle.lerp(_rest_global[foot_i].origin + Vector3(side * 0.02, up, 0.17), climb)
				foot_pitch *= 1.0 - climb
			var pole := Vector3(side * 0.15, 0.0, 1.0)
			pole = pole.lerp(Vector3(side * 0.4, 0.3, 1.0), climb)
			var mine: float = hurt.leg_l if side > 0 else hurt.leg_r
			# Favour a hurt leg: weight off it, foot lifted onto the toes and a little forward.
			ankle += Vector3(0.0, 0.05, 0.06) * mine * standing
			var rest_ankle := _rest_global[foot_i].origin
			if kneel > 0.0:   # down on the bad knee, the other foot planted forward
				var k_target := rest_ankle + (Vector3(0.0, 0.06, -0.42) if side == bad else Vector3(side * 0.03, 0.0, 0.34))
				ankle = ankle.lerp(k_target, kneel * (1.0 - sit))
				pole = pole.lerp(Vector3(side * 0.1, 0.6, 1.0), kneel)
			if sit > 0.0:     # on the ground, legs out in front, knees up a bit
				ankle = ankle.lerp(rest_ankle + Vector3(side * 0.08, 0.0, 0.7 if side == bad else 0.55), sit)
				pole = pole.lerp(Vector3(side * 0.3, 1.0, 0.4), sit)
			var l1 := _child_dir[i].length()
			var l2 := _child_dir[knee_i].length()
			var knee := _two_bone(hip, ankle, l1, l2, pole)
			want = _aim(neutral, i, knee - hip)
			pending[knee_i] = ankle - knee
			pending[foot_i] = foot_pitch * (1.0 - kneel) * (1.0 - sit)
		elif role == R_ARM:
			var sh := neutral.origin
			var low_i := _link_a[i]
			var hand_i := _link_b[i]
			var l1 := _child_dir[i].length()
			var l2 := _child_dir[low_i].length()
			var target: Vector3
			var pole: Vector3
			var hand_dir: Vector3
			var grip: Node3D = grip_left if side > 0 else grip_right
			if pose_mode == PoseMode.KNIFE and side < 0 and grip_right:
				target = to_skel * grip_right.global_position
				pole = Vector3(side * 0.8, -1.0, -0.3)
				hand_dir = to_skel.basis * (grip_right.global_transform.basis * Vector3.UP)
			elif pose_mode == PoseMode.RIFLE and grip and side > 0:
				# Support hand under the handguard, fingers forward and up round it.
				target = to_skel * grip.global_position
				pole = Vector3(side * 0.6, -1.0, 0.1)
				hand_dir = to_skel.basis * (grip.global_transform.basis * Vector3(0.25, 0.35, -1.0)).normalized()
			elif two_hand and grip:
				target = to_skel * grip.global_position
				pole = Vector3(side * 0.7, -1.0, -0.2)
				var centre := to_skel * (grip_point.global_position if grip_point else grip.global_position)
				hand_dir = (centre - target) + (centre - sh).normalized() * 0.04
			else:
				# Arms swing against the legs; the elbows bend more the faster they go.
				var arm_k := lerpf(0.09, 0.2, _g_run) * _g_amp * absf(_g_dir.z) * lerpf(1.0, 0.5, crouch)
				var swing := -cos(TAU * _phase) * side * arm_k
				var bend := lerpf(0.0, 0.2, _g_run) * _g_amp + crouch * 0.06
				var limp_arm: float = hurt.arm_l if side > 0 else hurt.arm_r
				target = sh + Vector3(side * 0.07, -0.49 + bend, 0.05 + bend * 0.6 + swing * (1.0 - limp_arm))
				target = target.lerp(sh + Vector3(side * 0.03, -0.54, -0.03), clampf(limp_arm * 1.5, 0.0, 1.0))  # hangs dead
				pole = Vector3(side * 0.3, 0.0, -1.0)
				hand_dir = Vector3(side * 0.1, -1.0, 0.15)
				if sit > 0.0 and side != clutch_side:   # propped up on this hand
					target = target.lerp(Vector3(side * 0.32, 0.04, -0.22), sit)
					hand_dir = hand_dir.lerp(Vector3(side * 0.2, -0.3, -1.0), sit)
				if side == clutch_side:                 # pressing on the wound
					var press := clutch_skel + (clutch_skel - Vector3(0.0, clutch_skel.y, 0.0)).normalized() * 0.03
					target = target.lerp(press, _clutch_k)
					pole = pole.lerp(Vector3(side * 0.8, -0.6, -0.6), _clutch_k)
					hand_dir = hand_dir.lerp((Vector3(0.0, clutch_skel.y, 0.0) - clutch_skel).normalized() + Vector3(0, -0.3, 0), _clutch_k)
				target += Vector3(tremble, tremble * 0.5, 0.0)
			if climb > 0.0:   # hands on the rungs, opposite hand to foot
				var reach := 0.32 + 0.15 * sin(TAU * _climb_phase + (PI if side > 0 else 0.0))
				target = target.lerp(sh + Vector3(-side * 0.02, reach, 0.3), climb)
				pole = pole.lerp(Vector3(side * 0.8, -0.6, -0.2), climb)
				hand_dir = hand_dir.lerp(Vector3(0.0, 0.5, 1.0), climb)
			var elbow := _two_bone(sh, target, l1, l2, pole)
			want = _aim(neutral, i, elbow - sh)
			want = _apply_react(want, "arm_l" if side > 0 else "arm_r", 1.0)
			pending[low_i] = target - elbow
			pending[hand_i] = hand_dir
		elif pending.has(i):
			var v = pending[i]
			if v is float:    # foot level with the ground, pitched for heel strike / toe off
				want = Transform3D(Basis(Vector3.RIGHT, -v) * _rest_global[i].basis, neutral.origin)
			else:
				want = _aim(neutral, i, v)
		elif role == R_FINGER:
			var hi := _link_a[i]
			var hand := G[hi]
			var palm_down := (hand.basis * (_rest_global[hi].basis.inverse() * Vector3.DOWN)).normalized()
			var d := (neutral.basis * _child_dir[i]).normalized()
			var axis := d.cross(palm_down)
			if axis.length() > 0.01:
				var amount := curl * _curl_k[i]
				want = _rot(neutral, axis, amount * 0.75)
		G[i] = want
		var local := pg.affine_inverse() * want
		skeleton.set_bone_pose_position(i, local.origin)
		skeleton.set_bone_pose_rotation(i, local.basis.get_rotation_quaternion())


# ------------------------------------------------------------------ mass, reactions, ragdoll

## Body mass from height (78 kg at 1.0 scale, cube law), without gear.
func body_mass_kg() -> float:
	return 78.0 * pow(appearance.height, 3.0)


## Body plus everything worn and carried.
func total_mass_kg() -> float:
	return body_mass_kg() + equipment.total_weight()


## Mass of the ragdoll body a bone belongs to (kg).
func segment_mass_kg(bone: String) -> float:
	var pb: PhysicalBone3D = _pbones.get(_ragdoll_body_for(bone))
	return pb.mass if pb else 20.0


## Flinch: the hit part rotates away from the shot. `strength` ~0.2 (graze) to ~1.5 (big dump of energy).
func react(zone: String, dir_world: Vector3, strength: float) -> void:
	var region := zone
	if zone == "thorax" or zone == "stomach":
		region = "torso"
	var dir_rig := (skeleton.global_transform.basis.inverse() * dir_world).normalized()
	var axis := Vector3.UP.cross(dir_rig)       # tilt the top of the part along the shot
	if region.begins_with("arm"):
		axis = Vector3.FORWARD.cross(dir_rig) if axis.length() < 0.1 else axis
	if axis.length() < 0.01:
		axis = Vector3.RIGHT
	var r: Array = _react.get(region, [axis.normalized(), 0.0, 0.0])
	r[0] = axis.normalized()
	r[2] += strength * (9.0 if region == "head" else 6.0)
	_react[region] = r


func _react_angle(region: String) -> float:
	return _react[region][1] if _react.has(region) else 0.0


func _apply_react(t: Transform3D, region: String, share: float) -> Transform3D:
	if not _react.has(region):
		return t
	var r: Array = _react[region]
	if absf(r[1]) < 0.0005:
		return t
	return _rot(t, r[0], r[1] * share)


func _build_ragdoll() -> void:
	_sim = PhysicalBoneSimulator3D.new()
	skeleton.add_child(_sim)
	var parent_of := {}
	for row: Array in RAGDOLL:
		parent_of[row[0]] = true
	for row: Array in RAGDOLL:
		var bname: String = row[0]
		var bi := skeleton.find_bone(bname)
		if bi < 0:
			continue
		var d := _child_dir[bi]                    # bone direction in its own space
		var length := maxf(d.length(), 0.08)
		var pb := PhysicalBone3D.new()
		pb.bone_name = bname
		pb.name = "Ragdoll_" + bname
		# Body centred halfway down the bone, its -Z along the bone (Godot's convention).
		var up := Vector3.UP if absf(d.normalized().dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		var body := Transform3D(Basis.looking_at(d.normalized(), up), d * 0.5)
		pb.body_offset = body
		pb.joint_offset = Transform3D(Basis(), Vector3(0, 0, length * 0.5))
		if bname == "Hips":
			pb.joint_type = PhysicalBone3D.JOINT_TYPE_NONE
		else:
			pb.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
			pb.set("joint_constraints/swing_span", row[3])
			pb.set("joint_constraints/twist_span", row[4])
		pb.linear_damp = 0.15
		pb.angular_damp = 2.5
		pb.friction = 0.8
		pb.collision_layer = RAGDOLL_LAYER
		pb.collision_mask = 1 | RAGDOLL_LAYER
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = row[2]
		cap.height = maxf(length + row[2] * 0.5, row[2] * 2.0 + 0.01)
		cs.shape = cap
		cs.rotation.x = PI / 2.0                   # capsule Y -> body Z (along the bone)
		pb.add_child(cs)
		_sim.add_child(pb)
		_pbones[bname] = pb
	update_ragdoll_masses()


## Spread body mass by segment share, then add each worn item's weight (and contents) to the parts that carry it.
func update_ragdoll_masses() -> void:
	var m := body_mass_kg()
	for row: Array in RAGDOLL:
		if _pbones.has(row[0]):
			(_pbones[row[0]] as PhysicalBone3D).mass = m * row[1]
	for slot: String in equipment.worn:
		var g: GearInstance = equipment.worn[slot]
		var kg := g.item.weight_kg
		for grid: InvGrid in g.grids:
			kg += grid.content_weight()
		var parts: Array = GEAR_LOAD.get(slot, ["UpperChest"])
		for part: String in parts:
			if _pbones.has(part):
				(_pbones[part] as PhysicalBone3D).mass += kg / parts.size()


## Hand the body to physics (death). Optionally push the part that was hit.
func start_ragdoll(impulse := Vector3.ZERO, at_world := Vector3.ZERO, bone := "") -> void:
	if ragdoll_active:
		return
	update_ragdoll_masses()
	ragdoll_active = true
	_sim.physical_bones_start_simulation()
	if impulse != Vector3.ZERO:
		# Let the bodies spawn at the current pose first, then push.
		await get_tree().physics_frame
		apply_ragdoll_impulse(impulse, at_world, bone)


func apply_ragdoll_impulse(impulse: Vector3, at_world: Vector3, bone: String) -> void:
	var pb: PhysicalBone3D = _pbones.get(_ragdoll_body_for(bone))
	if pb == null:
		pb = _pbones.get("UpperChest")
	if pb:
		pb.apply_impulse(impulse, at_world - pb.global_position)


## Nearest simulated body for any bone (e.g. Neck -> Head's parent chain).
func _ragdoll_body_for(bone: String) -> String:
	var bi := skeleton.find_bone(bone)
	while bi >= 0:
		var n := skeleton.get_bone_name(bi)
		if _pbones.has(n):
			return n
		bi = skeleton.get_bone_parent(bi)
	return "UpperChest"


## Centre of the body (follows the ragdoll once it's simulating).
func centre_world() -> Vector3:
	var pb: PhysicalBone3D = _pbones.get("Spine")
	return pb.global_position if pb and ragdoll_active else global_position + Vector3.UP * 1.0
