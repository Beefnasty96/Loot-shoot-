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
## Pose: worked out every frame, no recorded animations. The feet stay where they're
## planted (walking, or stepping round to turn), the hips ride over them, the shoulders turn
## against the hips, the head stays level. A gun (GunHold) goes where the body puts it: in
## the shoulder, at the ready, across the chest at a run, or down at the thigh, and two-bone
## IK takes the hands to it. Reloads, recoil, throws and knife lunges are laid on top.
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
var readiness := 0.0                 ## Their gun: 0 at ease, 0.5 ready (muzzle down), 1 aimed. Eased in the pose.
var hold: GunHold                  ## The gun in their hands (take_gun): the pose places it.
var knife: Node3D                  ## A blade in the right fist (its handle at the node's origin): the pose holds it up in a guard.
var in_hand: Node3D                ## Something in the right hand during a throw (a grenade).
var grip_right: Node3D             ## World-space wrist targets, for things the model doesn't place itself.
var grip_left: Node3D
var grip_point: Node3D             ## What the hands wrap around.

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
# Feet: [left, right].
var _walking := false
var _planted := false              ## _plant is where they're standing
var _settle := false               ## Just stopped: step back into a proper stance
var _foot_k := 0.0                 ## 0 standing on the plants .. 1 following the gait
var _plant: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]         ## World: ankles, foot flat
var _plant_yaw := [0.0, 0.0]
var _step_t := [1.0, 1.0]          ## 0..1 through a step on the spot
var _step_from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _step_yaw := [0.0, 0.0]
var _step_far := [0.0, 0.0]
var _lift := [0.0, 0.0]
var _off_lift := [0.0, 0.0]        ## Lift and pitch each foot had when they set off
var _off_pitch := [0.0, 0.0]
var _ankle: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]         ## Skeleton space, foot flat
var _foot_pitch := [0.0, 0.0]
var _foot_yaw := [0.0, 0.0]
var _leg_len := 0.85
# Hands.
var _ready_k := 0.0
var _kick := 0.0                   ## Recoil: 0 at rest, ~1 a rifle's shove
var _kick_v := 0.0
var _trigger := 0.0
var _curl_was := [-1.0, -1.0, -1.0]   ## Finger curl as last posed: left hand, right hand, trigger finger
var _reload_t := -1.0              ## 0..1 through a reload
var _reload_len := 0.0
var _reload_rounds := 0
var _hand_off := false             ## The support hand's away from its place on the gun
var _acts := {}                    ## Movements under way: name -> [seconds in, seconds long]
var _own := randf()                ## Their own habits: nobody breathes or shifts in step
var _lead := 1.0 if randf() < 0.5 else -1.0
## Where a butt plate goes: the front of the right shoulder (rest pose, skeleton space).
var _pocket := Vector3(-0.108, 1.405, 0.085)
var _bulk := 0.0                   ## How much further out what they're wearing keeps a gun (plates, pouches).

# ---- wounded body language (set by Npc from its DamageModel; all 0..1)
var hurt := {leg_l = 0.0, leg_r = 0.0, arm_l = 0.0, arm_r = 0.0, torso = 0.0, head = 0.0}
var pain := 0.0                    ## Fast breathing, hunching, trembling.
var shock := 0.0                   ## Blood loss: head droops, skin goes pale.
var kneel := 0.0                   ## Down on one knee (the hurt leg).
var sit := 0.0                     ## Down on the ground, propped on one arm.
var clutch: Node3D                 ## A wound to press a hand on (world position), or null.
var _clutch_k := 0.0
var _t := randf() * 40.0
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
	if slot in CHEST_SLOTS:
		_bulk = 0.0
		for s: String in CHEST_SLOTS:
			var worn := equipment.get_slot(s)
			if worn:
				_bulk = maxf(_bulk, _chest_front(worn.item.id, _visuals.get(s, [])))
	var hidden := equipment.hidden_regions()
	for r: String in regions:
		regions[r].visible = not hidden.has(r)


const CHEST_SLOTS := ["torso_inner", "torso_outer", "vest", "accessory"]
static var _front := {}            ## item id -> how far it stands out over the chest (m)


## How far a piece stands out in front of a T-shirt, so a gun held across it clears it.
func _chest_front(id: String, nodes: Array) -> float:
	if not _front.has(id):
		var z := 0.14
		for node: Node in nodes:
			for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false) + ([node] if node is MeshInstance3D else []):
				if mi.skin == null:
					continue
				for i in mi.mesh.get_surface_count():
					for v: Vector3 in mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
						if v.y > 1.15 and v.y < 1.42 and absf(v.x) < 0.15:
							z = maxf(z, v.z)
		_front[id] = clampf(z - 0.14, 0.0, 0.09)
	return _front[id]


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
	# Night vision helmets: the goggles flipped up (their own model) while they're off.
	var scene_path := item.scene_path
	var tex_path := item.texture_path
	if item.nvg_gen > 0 and not g.nvg_on:
		scene_path = "res://assets/gear/%s_up/%s_up.glb" % [item.id, item.id]
		tex_path = "res://assets/gear/%s_up/%s_up_detail.png" % [item.id, item.id]
	if ResourceLoader.exists(tex_path):
		mat.set_shader_parameter("detail", load(tex_path))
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
	var scene: Node = (load(scene_path) as PackedScene).instantiate()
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
	_is_index.resize(n)
	_link_hand.resize(n)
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
		elif name == "Neck":
			_role[i] = R_NECK
		elif name.ends_with("Shoulder"):
			_role[i] = R_SHOULDER
		elif name.ends_with("UpperLeg"):
			_role[i] = R_LEG
			_link_a[i] = _b(name.replace("Upper", "Lower"))
			_link_b[i] = _b(name.replace("UpperLeg", "Foot"))
		elif name.ends_with("UpperArm"):
			_role[i] = R_ARM
			_link_a[i] = _b(name.replace("Upper", "Lower"))
			_link_b[i] = _b(name.replace("UpperArm", "Hand"))
			_link_hand[_link_a[i]] = _link_b[i]
		elif name.contains("Index") or name.contains("Middle") or name.contains("Ring") or name.contains("Little") or name.contains("Thumb"):
			_role[i] = R_FINGER
			_link_a[i] = _b(("Left" if _side[i] > 0 else "Right") + "Hand")
			_is_index[i] = 1 if name.contains("Index") else 0
			_curl_k[i] = 0.35 if name.contains("Thumb") else (0.8 if name.ends_with("Proximal") else 1.0)
		else:
			_role[i] = R_OTHER
	_i_hips = _b("Hips")
	_i_lul = _b("LeftUpperLeg")
	_i_lfoot = _b("LeftFoot")
	_i_lua = _b("LeftUpperArm")
	_i_rua = _b("RightUpperArm")
	_toes = [_b("LeftToes"), _b("RightToes")]
	_leg_len = (_rest_local[_b("LeftLowerLeg")].origin.length() + _rest_local[_i_lfoot].origin.length()) * 0.9975


enum { R_OTHER, R_HIPS, R_SPINE, R_CHEST, R_HEAD, R_LEG, R_ARM, R_FINGER, R_NECK, R_SHOULDER }
var _role := PackedInt32Array()
var _side := PackedFloat32Array()
var _link_a := PackedInt32Array()     # leg: knee, arm: forearm, finger: hand
var _link_b := PackedInt32Array()     # leg: foot, arm: hand
var _curl_k := PackedFloat32Array()
var _is_index := PackedByteArray()
var _link_hand := PackedInt32Array()  # forearm: its hand
var _toes: Array[int] = [-1, -1]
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
	_tick_acts(dt)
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
	_g_amp = move_toward(_g_amp, clampf((s - 0.08) / 0.5, 0.0, 1.0), delta * 4.5)
	_g_run = move_toward(_g_run, clampf((s - 2.0) / 1.7, 0.0, 1.0) * (1.0 - crouch), delta * 3.0)
	# Strides per second. Walkers speed up mostly by stepping quicker, runners by reaching further.
	var cadence := lerpf(0.88 + 0.27 * s, 1.3 + 0.085 * s, _g_run) * lerpf(1.0, 1.12, crouch)
	var across := absf(_g_dir.x)
	cadence /= 1.0 - 0.48 * across              # side-steps: quicker, shorter, so the legs don't cross
	cadence = clampf(cadence, 0.8, lerpf(2.2, 2.8, across))
	_g_beta = lerpf(lerpf(0.62, 0.52, across), 0.36, _g_run)
	_g_stroke = minf(s * _g_beta / cadence, lerpf(0.98, 0.56, crouch))
	if _g_amp > 0.0:
		_phase = fmod(_phase + delta * cadence, 1.0)
	_feet(delta, s, xf, scale)


## Pelvis turn: the hip of the leg swinging forward comes forward with it.
func _hip_yaw() -> float:
	return -cos(TAU * _phase) * lerpf(0.13, 0.17, _g_run) * lerpf(1.0, 0.6, crouch) * _g_amp * absf(_g_dir.z) * signf(_g_dir.z + 0.001)


## One leg's place in the gait: [offset along travel, lift, foot pitch (+ = toes up)].
## The offset and lift are the flat foot's; the pitch then rolls it on its heel or its toes.
func _leg_cycle(u: float) -> Array:
	var off: float
	var lift := 0.0
	var pitch: float
	var off_toe := lerpf(0.85, 1.0, _g_run)      # how far the heel's up as the toes leave the ground
	var strike := lerpf(0.32, 0.12, _g_run) * (1.0 - crouch * 0.6)
	if u < _g_beta:   # stance: planted, sliding back under the body; heel strike, then roll onto the toes
		var t := u / _g_beta
		off = lerpf(0.44, -0.56, t)
		pitch = strike * (1.0 - smoothstep(0.0, 0.2, t)) - off_toe * smoothstep(0.52, 1.0, t) * smoothstep(0.52, 1.0, t)
	else:             # swing: toe off, knee up, reach forward, toes up for the next heel strike
		var w := (u - _g_beta) / (1.0 - _g_beta)
		# It leaves the ground still going back and comes down already coming back, or the
		# leg would jerk at each end.
		var flow := (1.0 - _g_beta) / _g_beta
		off = _hermite(-0.56, -flow * 0.85, 0.44, -flow * 0.4, w)
		lift = lerpf(sin(PI * w) * 0.05, _bump(w, 0.0, 0.42, 1.0) * 0.2, _g_run) * lerpf(1.0, 1.3, crouch)
		pitch = lerpf(-off_toe, strike, smoothstep(0.0, 0.9, w))
	return [off * _g_stroke, lift, pitch]


static func _hermite(a: float, va: float, b: float, vb: float, t: float) -> float:
	var t2 := t * t
	var t3 := t2 * t
	return (2.0 * t3 - 3.0 * t2 + 1.0) * a + (t3 - 2.0 * t2 + t) * va + (3.0 * t2 - 2.0 * t3) * b + (t3 - t2) * vb


## The smaller of two, rounded off where they cross (within k).
static func _smin(a: float, b: float, k: float) -> float:
	var h := maxf(k - absf(a - b), 0.0) / k
	return minf(a, b) - h * h * k * 0.25


## Where the ankle goes when the foot pitches: over the ball of the foot with the heel up,
## over the back of the heel with the toes up. Returns [forward, up].
static func _foot_roll(pitch: float) -> Vector2:
	var y := 0.06 if pitch < 0.0 else 0.085
	var z := -0.11 if pitch < 0.0 else 0.055
	var c := cos(pitch)
	var s := sin(pitch)
	return Vector2(z * c - y * s - z, y * c + z * s - y)


## Where each foot stands when they're not going anywhere (skeleton space, off the hips'
## centre line) and which way it points: [x, z, yaw, heel up].
func _stand(k: int) -> Array:
	var side := 1.0 if k == 0 else -1.0
	var up := clampf(readiness * 2.0, 0.0, 1.0) if pose_mode != PoseMode.IDLE else 0.0
	# At ease: hip width, one foot a little ahead, toes out.
	var out := [side * 0.125, 0.03 * _lead * side, side * 0.16, 0.0]
	# Ready to shoot: support-side foot forward, the other back and turned out.
	var fight := [0.135, 0.13, 0.05, 0.0] if k == 0 else [-0.165, -0.15, -0.55, 0.12]
	for i in 4:
		out[i] = lerpf(out[i], fight[i], up)
	# Crouched and still: down on the back knee, on that foot's toes.
	var low := [0.15, 0.25, 0.06, 0.0] if k == 0 else [-0.15, -0.33, -0.12, 1.0]
	for i in 4:
		out[i] = lerpf(out[i], low[i], crouch)
	return out


## Feet. Walking, they follow the gait. Standing, each one stays exactly where it is on the
## ground until the body has turned or shifted too far from it, and then it takes a step.
func _feet(delta: float, s: float, xf: Transform3D, scale: float) -> void:
	var was := _walking
	_walking = s > (0.12 if _walking else 0.25)
	if climb > 0.3 or sit > 0.3:
		_planted = false
	if was and not _walking:
		_settle = true               # just stopped: bring the feet back under them, a step at a time
	elif _walking and not was:       # off from wherever each foot is, in the air or not
		for k in 2:
			_off_lift[k] = _lift[k]
			_off_pitch[k] = _foot_pitch[k]
	_foot_k = move_toward(_foot_k, 1.0 if _walking else 0.0, delta * (5.0 if _walking else 100.0))
	var inv := xf.affine_inverse()
	var body_yaw := atan2(xf.basis.z.x, xf.basis.z.z)
	var rest_y := _rest_global[_i_lfoot].origin.y
	var err := [0.0, 0.0]
	for k in 2:
		var side := 1.0 if k == 0 else -1.0
		var st := _stand(k)
		var goal := Vector3(st[0], rest_y, st[1])
		if not _planted:
			_plant[k] = xf * goal
			_plant_yaw[k] = body_yaw + float(st[2])
			_step_t[k] = 1.0
			_foot_pitch[k] = -float(st[3])
		if _walking:
			var cyc := _leg_cycle(fmod(_phase + (0.0 if k == 0 else 0.5), 1.0))
			var at := Vector3(side * lerpf(lerpf(0.115, 0.075, _g_run), 0.15, crouch), rest_y, -0.01)
			at.x += side * absf(_g_dir.x) * 0.09            # side-stepping: a wider base
			at += _g_dir * float(cyc[0])
			at.y += float(cyc[1])
			var from := inv * _plant[k]
			from.y = rest_y + float(_off_lift[k])
			var into := smoothstep(0.0, 1.0, _foot_k)
			_ankle[k] = from.lerp(at, into)
			_foot_pitch[k] = lerpf(_off_pitch[k], float(cyc[2]) * _g_dir.z * _g_amp, into)
			_foot_yaw[k] = lerp_angle(wrapf(_plant_yaw[k] - body_yaw, -PI, PI), side * lerpf(0.09, 0.03, _g_run), _foot_k)
			if _foot_k >= 1.0:
				var p := _ankle[k]
				p.y = rest_y
				_plant[k] = xf * p
				_plant_yaw[k] = body_yaw + _foot_yaw[k]
				_step_t[k] = 1.0
				_lift[k] = _ankle[k].y - rest_y
			continue
		# Standing.
		var here := inv * _plant[k]
		var off := Vector2(goal.x - here.x, goal.z - here.z)
		var turn := wrapf(body_yaw + float(st[2]) - _plant_yaw[k], -PI, PI)
		err[k] = off.length() + absf(turn) * 0.16
		if off.length() > 0.9:            # moved without walking (teleported, thrown, a lift)
			_plant[k] = xf * goal
			_plant_yaw[k] = body_yaw + float(st[2])
			_step_t[k] = 1.0
			err[k] = 0.0
		elif off.length() > 0.26:         # shoved (a shot, a blast): the foot's dragged along until it can step
			_plant[k] = xf * (goal - Vector3(off.x, 0.0, off.y).normalized() * 0.26)
			_step_from[k] = _plant[k]
		if _step_t[k] < 1.0:
			_step_t[k] = minf(1.0, _step_t[k] + delta / lerpf(0.34, 0.17, clampf(_step_far[k] * 2.0, 0.0, 1.0)))
			var w := smoothstep(0.12, 0.9, _step_t[k])         # up first, then across, then down
			_plant[k] = _step_from[k].lerp(xf * goal, w)
			_plant_yaw[k] = lerp_angle(_step_yaw[k], body_yaw + float(st[2]), w)
			_lift[k] = maxf(_lift[k] * (1.0 - w), sin(PI * smoothstep(0.0, 1.0, _step_t[k])) * (0.035 + minf(_step_far[k], 0.4) * 0.16))
			_foot_pitch[k] = lerpf(_foot_pitch[k], -float(st[3]) - sin(PI * _step_t[k]) * 0.35, 0.5)
			here = inv * _plant[k]
		else:
			_lift[k] = move_toward(_lift[k], 0.0, delta * 1.2)
			_foot_pitch[k] = move_toward(_foot_pitch[k], -float(st[3]), delta * 4.0)
		_ankle[k] = Vector3(here.x, rest_y + _lift[k], here.z)
		_foot_yaw[k] = wrapf(_plant_yaw[k] - body_yaw, -PI, PI)
	_planted = climb <= 0.3 and sit <= 0.3
	if _walking:
		return
	# One foot at a time, the worse one first (the other can start once the first is nearly down).
	var limit := 0.02 if _settle else 0.075
	var k := 0 if err[0] >= err[1] else 1
	if err[k] > limit and _step_t[k] >= 1.0 and (_step_t[1 - k] >= 1.0 or (err[k] > 0.25 and _step_t[1 - k] > 0.55)):
		_step_t[k] = 0.0
		_step_from[k] = _plant[k]
		_step_yaw[k] = _plant_yaw[k]
		_step_far[k] = err[k]
	elif maxf(err[0], err[1]) <= limit:
		_settle = false


## How high the hips can be with both ankles where they are and the legs not quite locked.
func _hip_limit(x: float) -> float:
	var out := INF
	for k in 2:
		var side := 1.0 if k == 0 else -1.0
		var r := _foot_roll(_foot_pitch[k])
		var a := _ankle[k] + Vector3(sin(_foot_yaw[k]) * r.x, r.y, cos(_foot_yaw[k]) * r.x)
		var d := Vector2(a.x - x - side * 0.095, a.z)
		var h := a.y + sqrt(maxf(_leg_len * _leg_len - d.length_squared(), 0.01))
		out = h if out == INF else _smin(out, h, 0.05)
	return out


func _pose() -> void:
	var n := _rest_local.size()
	var G: Array[Transform3D] = []
	G.resize(n)
	var to_skel := skeleton.global_transform.affine_inverse()
	var pending := {}   # bone -> desired direction (or whole basis), computed by IK at the chain root
	var gun_up := hold != null and is_instance_valid(hold.gun)      # the model holds the gun
	var two_hand := pose_mode == PoseMode.PISTOL or pose_mode == PoseMode.RIFLE
	var drop := crouch * 0.42
	# Wounded: favour the worse leg, hunch over torso wounds, breathe hard, go down.
	var hips_y := _rest_global[_i_hips].origin.y
	var limp: float = maxf(hurt.leg_l, hurt.leg_r)
	var bad := 1.0 if hurt.leg_l >= hurt.leg_r else -1.0       # side of the worse leg (+1 = their left)
	var standing := (1.0 - kneel) * (1.0 - sit)
	var still := 1.0 - _g_amp
	drop += limp * 0.03 * standing
	drop -= crouch * 0.08 * _g_amp      # crouch-walking rides a little higher than a still crouch
	drop += crouch * 0.05 * still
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

	# How the gun's being carried, all eased: at ease -> ready -> in the shoulder, and across
	# the chest at a run.
	var aim_k := smoothstep(0.0, 1.0, clampf(_ready_k * 2.0 - 1.0, 0.0, 1.0)) if two_hand else 0.0
	var up_k := smoothstep(0.0, 1.0, clampf(_ready_k * 2.0, 0.0, 1.0)) if two_hand or pose_mode == PoseMode.KNIFE else 0.0
	var run_k := smoothstep(0.35, 1.0, _g_run) * (1.0 - aim_k) * _g_amp
	var long := pose_mode == PoseMode.RIFLE and gun_up and hold.stocked
	# Stand side-on behind a long gun, squarer behind a pistol: the longer it is, the more.
	var blade := 0.0
	if gun_up:
		blade = lerpf(0.24, 0.74, hold.stretch) if long else 0.12
	var hip_blade := lerpf(0.0, 0.32, up_k) * lerpf(1.0, 0.25, _g_amp) * standing * (1.0 - climb)
	var chest_yaw := -blade * lerpf(lerpf(0.35, 0.7, hold.stretch) if long else 0.35, 1.0, up_k) * (1.0 - run_k * 0.7) * standing
	var swing_k := _act_t("throw")              # 0..1 through a throw (or a blow with the knife), -1 if not
	var stab_k := _act_t("stab")
	if swing_k >= 0.0:         # wind up away from it, whip round after it
		chest_yaw += -0.55 * _bump(swing_k, 0.0, 0.42, 0.62) + 0.42 * _bump(swing_k, 0.5, 0.7, 1.0)
	if stab_k >= 0.0:
		chest_yaw += -0.35 * _bump(stab_k, 0.0, 0.32, 0.45) + 0.55 * _bump(stab_k, 0.32, 0.5, 1.0)
	# Standing about: the weight goes from one leg to the other, and they look round.
	var ease := still * standing * (1.0 - up_k) * (1.0 - crouch) * (1.0 - climb)
	var weight := sin(_t * 0.31 + _own * 5.0) * ease
	var glance := (sin(_t * 0.43 + _own * 9.0) + sin(_t * 0.71 + _own * 3.0) * 0.6) * 0.16 * (1.0 - aim_k) * (1.0 - up_k * 0.5) * standing
	# Fingers turn with the hand by themselves: they're only posed again when the grip changes.
	var curl := [_curl(1.0, two_hand, gun_up, long, up_k, false), _curl(-1.0, two_hand, gun_up, long, up_k, false), _curl(-1.0, two_hand, gun_up, long, up_k, true)]
	var grip_new := [false, false, false]
	for j in 3:
		if absf(float(curl[j]) - float(_curl_was[j])) > 0.02:
			_curl_was[j] = curl[j]
			grip_new[j] = true
	var limit_x := 0.0
	var C := Transform3D.IDENTITY              # chest: rest-pose points -> where they are now

	for i in n:
		var role := _role[i]
		var side := _side[i]
		var k := 0 if side > 0 else 1
		var finger := (2 if _is_index[i] == 1 else 1) if side < 0 else 0
		if role == R_FINGER and not grip_new[finger]:
			continue
		var p := _parent[i]
		var pg: Transform3D = G[p] if p >= 0 else Transform3D.IDENTITY
		var neutral: Transform3D = pg * _rest_local[i]
		var want := neutral

		if role == R_HIPS:
			var buckle := (_react_angle("leg_l") + _react_angle("leg_r")) * 0.25
			# Low as a foot lands, high over the planted one (running it's the other way about:
			# they sink into each landing and fly between), sway onto the planted leg, and the
			# pelvis turns and tips with the swinging leg.
			var bob := lerpf(0.018, 0.034, _g_run) * lerpf(1.0, 0.45, crouch) * _g_amp * standing * lerpf(1.0, 0.45, up_k * (1.0 - _g_run))
			var ph := TAU * 2.0 * (_phase - lerpf(0.05, 0.17, _g_run))
			want.origin.x += (sin(TAU * _phase) * lerpf(0.02, 0.008, _g_run) * _g_amp + weight * 0.028) * standing
			want.origin.x -= bad * limp * 0.05 * standing         # weight onto the good leg
			want.origin.z += (0.02 * up_k * still + 0.02 * _g_run) * standing
			limit_x = want.origin.x
			want.origin.y -= drop + absf(buckle) + bob * cos(ph)
			want.origin.y -= (lerpf(0.02, 0.07, _g_run) * _g_amp + (-0.004 + 0.022 * up_k * (1.0 - _g_run)) * (1.0 - crouch)) * standing
			if standing > 0.0 and climb < 1.0:
				want.origin.y = lerpf(want.origin.y, _smin(want.origin.y, maxf(_hip_limit(limit_x), want.origin.y - 0.1), 0.03), standing * (1.0 - climb))
			want = _rot(want, Vector3.UP, _hip_yaw() * standing - hip_blade)
			want.origin += Vector3(0.0, -0.04 + sin(TAU * _climb_phase * 2.0) * 0.02, 0.02) * climb
			want = _rot(want, Vector3.BACK, (sin(TAU * _phase) * 0.045 * _g_amp * lerpf(1.0, 0.5, crouch) + weight * 0.05) * standing)
			want = _rot(want, Vector3.FORWARD, bad * limp * 0.07 * standing)
			want = _rot(want, Vector3.RIGHT, -0.25 * sit)          # sitting: pelvis rolls back
		elif role == R_SPINE:
			# Lean into the travel: more when running, a lot when crouch-walking.
			var lean := (0.03 + 0.17 * _g_run + 0.12 * crouch) * _g_amp * standing
			var untwist := 1.0 if two_hand else 1.5
			want = _rot(neutral, Vector3.UP, (-_hip_yaw() * untwist * standing + hip_blade + chest_yaw) * 0.55)
			want = _rot(want, Vector3.BACK, -(sin(TAU * _phase) * 0.045 * _g_amp * lerpf(1.0, 0.5, crouch) + weight * 0.05) * standing * 0.8)
			var fwd := crouch * lerpf(0.12, 0.25, _g_amp) + hunch * 0.55 + sit * 0.2 + lean * _g_dir.z + 0.09 * up_k * standing
			if swing_k >= 0.0:
				fwd += -0.16 * _bump(swing_k, 0.0, 0.42, 0.62) + 0.22 * _bump(swing_k, 0.5, 0.68, 1.0)
			if stab_k >= 0.0:
				fwd += 0.18 * _bump(stab_k, 0.3, 0.5, 1.0)
			want = _rot(want, Vector3.RIGHT, fwd)
			want = _rot(want, Vector3.BACK, -lean * _g_dir.x * 0.5)
			want = _apply_react(want, "torso", 0.4)
		elif role == R_CHEST:
			var pitch := aim_pitch * (0.4 if two_hand else 0.15)
			want = _rot(neutral, Vector3.UP, (-_hip_yaw() * (1.0 if two_hand else 1.5) * standing + hip_blade + chest_yaw) * 0.45)
			want = _rot(want, Vector3.LEFT, pitch - hunch * 0.45 - breath + _kick * 0.05)
			if clutch_side != 0.0:
				want = _rot(want, Vector3.FORWARD, -clutch_side * 0.12 * _clutch_k * (hurt.torso + 0.3))   # curl toward the wound
			want = _apply_react(want, "torso", 0.6)
			C = want * _rest_global[i].affine_inverse()
			if gun_up:
				_place_gun(C, up_k, aim_k, run_k, long)
			if knife and is_instance_valid(knife):
				_place_knife(C, up_k, run_k, stab_k)
		elif role == R_NECK:
			want = _rot(neutral, Vector3.RIGHT, (0.2 if long else 0.1) * aim_k + 0.05 * up_k)
		elif role == R_HEAD:
			# The eyes stay on what they're looking at, whatever the shoulders are doing.
			var look := Basis(Vector3.UP, glance) * Basis(Vector3.RIGHT, -aim_pitch * 0.9 + 0.05 * up_k)
			look = look * Basis(Vector3.BACK, 0.2 * aim_k if long else 0.0) * _rest_global[i].basis
			var level := 0.9 * standing * (1.0 - climb * 0.5)
			want = Transform3D(neutral.basis.get_rotation_quaternion().slerp(look.get_rotation_quaternion(), level), neutral.origin)
			want = _rot(want, Vector3.LEFT, -shock * 0.55 - hurt.head * 0.2 - hunch * 0.35 + tremble)
			want = _rot(want, Vector3.FORWARD, hurt.head * 0.15 + tremble)
			want = _apply_react(want, "head", 1.0)
		elif role == R_LEG:
			var hip := neutral.origin
			var knee_i := _link_a[i]
			var foot_i := _link_b[i]
			var rest_ankle := _rest_global[foot_i].origin
			var foot_pitch: float = _foot_pitch[k]
			var foot_yaw: float = _foot_yaw[k]
			var roll := _foot_roll(foot_pitch)
			var ankle := _ankle[k] + Vector3(sin(foot_yaw) * roll.x, roll.y, cos(foot_yaw) * roll.x)
			if climb > 0.0:   # on the rungs: one foot a rung or two above the other, toes on the bar
				var up := 0.2 + 0.16 * sin(TAU * _climb_phase + (0.0 if side > 0 else PI))
				ankle = ankle.lerp(rest_ankle + Vector3(side * 0.02, up, 0.17), climb)
				foot_pitch *= 1.0 - climb
				foot_yaw *= 1.0 - climb
			var pole := Vector3(side * 0.1 + sin(foot_yaw) * 0.55, 0.0, 1.0)
			pole = pole.lerp(Vector3(side * 0.4, 0.3, 1.0), climb)
			var mine: float = hurt.leg_l if side > 0 else hurt.leg_r
			# Favour a hurt leg: weight off it, foot lifted onto the toes and a little forward.
			ankle += Vector3(0.0, 0.05, 0.06) * mine * standing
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
			var flat := (1.0 - kneel) * (1.0 - sit)
			pending[knee_i] = ankle - knee
			pending[foot_i] = Basis(Vector3.UP, foot_yaw * flat) * Basis(Vector3.RIGHT, -foot_pitch * flat) * _rest_global[foot_i].basis
			if _toes[k] >= 0:      # the toes stay flat on the floor while the heel comes up
				pending[_toes[k]] = Basis(Vector3.UP, foot_yaw * flat) * Basis(Vector3.RIGHT, -maxf(foot_pitch, foot_pitch * 0.25 if _walking else 0.0) * flat) * _rest_global[_toes[k]].basis
		elif role == R_SHOULDER:
			# The collarbone goes with the arm: forward and up to reach out to a gun.
			var reach := 0.0
			if two_hand and gun_up:
				reach = lerpf(0.05 + (0.22 * hold.stretch if long and side > 0 else 0.0), (lerpf(0.18, 0.42, hold.stretch) if side > 0 else 0.06) if long else 0.2, up_k)
			if swing_k >= 0.0 and side < 0:
				reach = 0.3 * _bump(swing_k, 0.45, 0.66, 1.0) - 0.25 * _bump(swing_k, 0.0, 0.42, 0.6)
			want = _rot(neutral, Vector3.UP, -side * reach)
			want = _rot(want, Vector3.BACK, side * (reach * 0.45 + 0.05 * _g_run * _g_amp))
		elif role == R_ARM:
			var sh := neutral.origin
			var low_i := _link_a[i]
			var hand_i := _link_b[i]
			var l1 := _child_dir[i].length()
			var l2 := _child_dir[low_i].length()
			var target: Vector3
			var pole: Vector3
			var hand: Variant        # the fingers' direction, or the hand's whole basis
			var free := []
			if not (long and gun_up) and not (side < 0 and two_hand and gun_up):
				free = _free_arm(sh, side, l1, l2, run_k if gun_up and pose_mode == PoseMode.PISTOL else _g_run)
			var grip: Node3D = grip_left if side > 0 else grip_right
			if pose_mode == PoseMode.KNIFE and side < 0 and grip_right:
				target = to_skel * grip_right.global_position
				pole = Vector3(side * 0.8, -1.0, -0.3)
				hand = to_skel.basis * (grip_right.global_transform.basis * Vector3.UP)
			elif pose_mode == PoseMode.KNIFE and side > 0:
				# The free hand's up as a guard.
				target = sh + C.basis * Vector3(-0.06, -0.14, 0.27)
				target = free[0].lerp(target, up_k * (1.0 - run_k))
				pole = (free[1] as Vector3).lerp(Vector3(0.7, -1.0, -0.1), up_k * (1.0 - run_k))
				hand = (free[2] as Basis).get_rotation_quaternion().slerp(_hand_basis(Vector3(-0.35, 0.8, 0.5), Vector3(-0.5, -0.1, 0.8)).get_rotation_quaternion(), up_k * (1.0 - run_k))
				hand = Basis(hand as Quaternion)
			elif two_hand and gun_up:
				var w := to_skel * (hold.grip_left if side > 0 else hold.grip_right).global_transform
				target = w.origin
				hand = w.basis.orthonormalized()
				if long:
					pole = Vector3(-0.55, -1.0, -0.25) if side < 0 else Vector3(0.45, -1.0, 0.0)
				else:
					pole = Vector3(side * 0.75, -1.0, -0.15)
				pole = pole.lerp(Vector3(side * 0.7, -0.7, -0.8), 1.0 - up_k)
				if side > 0:
					if long:
						# Arms only so long: the hand comes back along the handguard until it reaches.
						var over := (target - sh).length() - (l1 + l2) * 0.985
						if over > 0.0:
							var back := to_skel.basis * (hold.gun.global_transform.basis.z)
							target += back.normalized() * minf(over * 1.6, 0.16)
					elif not long and pose_mode == PoseMode.PISTOL:
						# At ease or at a run a pistol's carried in one hand, and this one swings free.
						var on := smoothstep(0.1, 0.8, up_k) * (1.0 - run_k)
						if _reload_t >= 0.0 or swing_k >= 0.0:
							on = 1.0
						target = (free[0] as Vector3).lerp(target, on)
						pole = (free[1] as Vector3).lerp(pole, on)
						hand = Basis((free[2] as Basis).get_rotation_quaternion().slerp((hand as Basis).get_rotation_quaternion(), on))
			elif two_hand and grip:
				target = to_skel * grip.global_position
				pole = Vector3(side * 0.7, -1.0, -0.2)
				var centre := to_skel * (grip_point.global_position if grip_point else grip.global_position)
				hand = (centre - target) + (centre - sh).normalized() * 0.04
			else:
				var limp_arm: float = hurt.arm_l if side > 0 else hurt.arm_r
				target = free[0]
				pole = free[1]
				hand = free[2]
				if limp_arm > 0.0:
					target = target.lerp(sh + Vector3(side * 0.03, -0.54, -0.03), clampf(limp_arm * 1.5, 0.0, 1.0))  # hangs dead
				if (sit > 0.0 and side != clutch_side) or side == clutch_side:
					var dir := Vector3(side * 0.1, -1.0, 0.15)
					if side != clutch_side:                 # propped up on this hand
						target = target.lerp(Vector3(side * 0.32, 0.04, -0.22), sit)
						dir = dir.lerp(Vector3(side * 0.2, -0.3, -1.0), sit)
					else:                                   # pressing on the wound
						var press := clutch_skel + (clutch_skel - Vector3(0.0, clutch_skel.y, 0.0)).normalized() * 0.03
						target = target.lerp(press, _clutch_k)
						pole = pole.lerp(Vector3(side * 0.8, -0.6, -0.6), _clutch_k)
						dir = dir.lerp((Vector3(0.0, clutch_skel.y, 0.0) - clutch_skel).normalized() + Vector3(0, -0.3, 0), _clutch_k)
					hand = dir
				target += Vector3(tremble, tremble * 0.5, 0.0)
			if swing_k >= 0.0:
				if side < 0:       # up behind the ear, over the top, and down across
					target = sh + C.basis * _key(swing_k, [[0.0, Vector3(-0.05, -0.38, 0.12)], [0.2, Vector3(-0.2, -0.1, 0.0)], [0.42, Vector3(-0.2, 0.2, -0.2)],
						[0.55, Vector3(-0.1, 0.42, 0.05)], [0.63, Vector3(0.0, 0.36, 0.34)], [0.78, Vector3(0.16, -0.12, 0.42)], [1.0, Vector3(0.05, -0.36, 0.2)]])
					pole = Vector3(-1.0, 0.1, -0.5).lerp(Vector3(-0.6, -1.0, -0.1), smoothstep(0.6, 0.85, swing_k))
					hand = Vector3(0.0, 0.7, 0.1).lerp(Vector3(0.1, -0.4, 1.0), smoothstep(0.5, 0.75, swing_k))
				elif not gun_up:     # the other arm points the way
					target = target.lerp(sh + C.basis * Vector3(-0.05, 0.12, 0.44), _bump(swing_k, 0.05, 0.4, 0.7))
			if climb > 0.0:   # hands on the rungs, opposite hand to foot
				var reach := 0.32 + 0.15 * sin(TAU * _climb_phase + (PI if side > 0 else 0.0))
				target = target.lerp(sh + Vector3(-side * 0.02, reach, 0.3), climb)
				pole = pole.lerp(Vector3(side * 0.8, -0.6, -0.2), climb)
				if climb > 0.5:
					hand = Vector3(0.0, 0.5, 1.0)
			var elbow := _two_bone(sh, target, l1, l2, pole)
			want = _aim(neutral, i, elbow - sh)
			want = _apply_react(want, "arm_l" if side > 0 else "arm_r", 1.0)
			pending[low_i] = target - elbow
			pending[hand_i] = hand
			if hand is Basis:
				pending[-low_i] = hand       # the forearm turns part of the way with the hand
		elif pending.has(i):
			var v = pending[i]
			if v is Basis:
				want = Transform3D(v, neutral.origin)
			else:
				want = _aim(neutral, i, v)
				if pending.has(-i):
					want = _twist(want, i, pending[-i])
		elif role == R_FINGER:
			var hi := _link_a[i]
			var hand_t := G[hi]
			var palm_down := (hand_t.basis * (_rest_global[hi].basis.inverse() * Vector3.DOWN)).normalized()
			var d := (neutral.basis * _child_dir[i]).normalized()
			var axis := d.cross(palm_down)
			if axis.length() > 0.01:
				want = _rot(neutral, axis, float(curl[finger]) * _curl_k[i] * 0.75)
		G[i] = want
		var local := pg.affine_inverse() * want
		skeleton.set_bone_pose_position(i, local.origin)
		skeleton.set_bone_pose_rotation(i, local.basis.get_rotation_quaternion())
	_carry_extras(G, to_skel, swing_k)


## How far the fingers close: round a grip, round a handguard, or loose.
func _curl(side: float, two_hand: bool, gun_up: bool, long: bool, up_k: float, index: bool) -> float:
	if side < 0:
		if index and two_hand and gun_up:
			return lerpf(0.3, 0.95, clampf(_trigger, 0.0, 1.0))      # along the frame until they mean it
		return 1.25 if two_hand or pose_mode == PoseMode.KNIFE else 0.5
	if long:
		return 0.95
	if two_hand:
		return lerpf(0.5, 1.15, smoothstep(0.1, 0.8, up_k))
	return 1.25 if pose_mode == PoseMode.KNIFE and up_k > 0.5 else 0.5


## A hand from where its fingers point and its palm faces (skeleton space).
static func _hand_basis(fingers: Vector3, palm: Vector3) -> Basis:
	var y := fingers.normalized()
	var z := -(palm - y * palm.dot(y)).normalized()
	return Basis(y.cross(z), y, z)


## An arm with nothing in it: hanging loose, swinging against the legs, elbows bent and
## pumping at a run. Returns [wrist, elbow pole, hand basis].
func _free_arm(sh: Vector3, side: float, l1: float, l2: float, run: float) -> Array:
	var c := cos(TAU * (_phase - 0.03)) * side          # +1: this side's leg is forward, so the arm's back
	var amp := _g_amp * absf(_g_dir.z) * lerpf(1.0, 0.5, crouch)
	var fwd := -c * signf(_g_dir.z + 0.001)
	var a := lerpf(0.0, lerpf(0.03 + fwd * 0.3, -0.04 + fwd * 0.52, run), amp) + crouch * 0.15          # upper arm, forward of straight down
	var e := lerpf(0.2, lerpf(0.3 + maxf(fwd, 0.0) * 0.16, 1.38 + fwd * 0.16, run), amp) + crouch * 0.5  # the elbow's bend
	var out := side * lerpf(0.13, 0.2, run * amp)
	var up_dir := Vector3(out, -cos(a), sin(a)).normalized()
	var low_dir := Vector3(-side * lerpf(-0.06, 0.28, run * amp), -cos(a + e), sin(a + e)).normalized()
	var wrist := sh + up_dir * l1 + low_dir * l2
	var hand := _hand_basis(low_dir + Vector3(-side * 0.05, 0.0, 0.06), Vector3(-side, 0.0, -0.3))
	return [wrist, up_dir * l1 - (wrist - sh) * 0.5 + Vector3(0.0, 0.0, -0.02), hand]


## Put the gun where it belongs: in the shoulder and level with their eyes when they aim,
## muzzle down when they're ready, across them or down at the thigh when they aren't.
func _place_gun(C: Transform3D, up_k: float, aim_k: float, run_k: float, long: bool) -> void:
	var h := hold
	var scale := maxf(skeleton.global_transform.basis.get_scale().x, 0.01)
	var CB := C.basis
	var at: Vector3        # where the grip goes (skeleton space)
	var q: Quaternion      # and how the gun lies
	var sway := Vector3(sin(_t * 0.9 + _own), sin(_t * 1.3 + _own * 2.0), 0.0) * 0.004
	if long:
		# Held by the butt plate: the grip's that much further along the gun.
		var back := (h.butt_z - h.grip.z) / scale
		var rise := (h.grip.y - h.butt_y) / scale
		var held := Vector3(0.0, rise, -back + 0.03 * h.stretch * up_k)      # (a long one's pulled right in)
		if aim_k < 1.0:
			q = _gun_q(Vector3(0.1, sin(aim_pitch * 0.6 - 0.62), cos(aim_pitch * 0.6 - 0.62)))
			at = C * (_pocket + Vector3(0.0, -0.01, _bulk * 0.6)) + q * held
			if up_k < 1.0:
				var ease_q := Quaternion(CB.orthonormalized()) * _gun_q(Vector3(0.62, -0.68, 0.42 + _bulk), 0.25)
				at = (C * (_pocket + Vector3(-0.045, -0.03, _bulk)) + ease_q * held).lerp(at, up_k)
				q = ease_q.slerp(q, up_k)
		if aim_k > 0.0:
			var aim_q := _gun_q(Vector3(sway.x, sin(aim_pitch) + sway.y, cos(aim_pitch)))
			var aim_at := C * (_pocket + Vector3(0.012, 0.03, _bulk * 0.35)) + aim_q * held
			at = at.lerp(aim_at, aim_k) if aim_k < 1.0 else aim_at
			q = q.slerp(aim_q, aim_k) if aim_k < 1.0 else aim_q
		if run_k > 0.0:        # low across the chest, rocking with the stride
			var rock := sin(TAU * _phase) * 0.06
			var run_q := Quaternion(CB.orthonormalized()) * _gun_q(Vector3(0.8, -0.18 + rock, 0.38), 0.15)
			at = at.lerp(C * Vector3(-0.13, 1.17 + absf(rock) * 0.2, 0.2 + _bulk), run_k)
			q = q.slerp(run_q, run_k)
	else:
		# A pistol (or anything without a stock): out in front at eye level; pulled in low when
		# ready; in one hand by the thigh otherwise.
		var c := C * Vector3(0.0, 1.435, 0.0)
		if aim_k < 1.0:
			q = _gun_q(Vector3(0.04, sin(aim_pitch * 0.5 - 0.6), cos(aim_pitch * 0.5 - 0.6)))
			at = c + CB * Vector3(-0.01, -0.2, 0.33)
		if aim_k > 0.0:
			var aim_q := _gun_q(Vector3(sway.x, sin(aim_pitch) + sway.y, cos(aim_pitch)))
			var aim_at := c + Basis(Vector3.RIGHT, -aim_pitch) * Vector3(-0.015, 0.125 + h.grip.y * 0.2, 0.46)
			at = at.lerp(aim_at, aim_k) if aim_k < 1.0 else aim_at
			q = q.slerp(aim_q, aim_k) if aim_k < 1.0 else aim_q
		var free_k := maxf(1.0 - up_k, run_k)
		if free_k > 0.0 and h.pistol:
			var sh := C * _rest_global[_i_rua].origin
			var arm := _free_arm(sh, -1.0, _child_dir[_i_rua].length(), _child_dir[_link_a[_i_rua]].length(), run_k)
			var hb: Basis = arm[2]
			# Turn the gun so the hand that's on it points the way the arm hangs.
			var hand_in_gun := h.right_hand()
			var free_q := (hb * hand_in_gun.basis.inverse()).get_rotation_quaternion() * Quaternion(Vector3.RIGHT, -0.55 * run_k)      # (muzzle down at a run)
			var free_at: Vector3 = (arm[0] as Vector3) - free_q * ((hand_in_gun.origin - h.grip) / scale)
			at = at.lerp(free_at, free_k)
			q = q.slerp(free_q, free_k)
	if _reload_t >= 0.0:
		var rk := smoothstep(0.0, 0.12, _reload_t) * (1.0 - smoothstep(0.88, 1.0, _reload_t))
		var r_q := _gun_q(Vector3(0.22, 0.2, 0.95) if not long else Vector3(0.3, 0.06, 0.95), -0.5)
		var r_at := C * Vector3(-0.07, 1.3, 0.3)
		if long:             # the butt stays in against the ribs
			r_at = C * (_pocket + Vector3(-0.03, -0.1, _bulk * 0.6)) + r_q * Vector3(0.0, (h.grip.y - h.butt_y) / scale, (h.grip.z - h.butt_z) / scale)
		at = at.lerp(r_at, rk)
		q = q.slerp(r_q, rk)
	var tk := _act_t("throw")
	if tk >= 0.0:            # the other hand keeps the gun, low and out of the way
		var hk := smoothstep(0.0, 0.15, tk) * (1.0 - smoothstep(0.85, 1.0, tk))
		var t_q := Quaternion(CB.orthonormalized()) * _gun_q(Vector3(0.25, -0.8, 0.5), 0.2)
		at = at.lerp(C * (Vector3(0.02, 1.2, 0.2 + _bulk) if long else Vector3(0.1, 1.12, 0.2 + _bulk)), hk)
		q = q.slerp(t_q, hk)
	if climb > 0.0:          # slung across the back
		at = at.lerp(C * Vector3(-0.06, 1.3, -0.17), climb)
		q = q.slerp(Quaternion(CB.orthonormalized()) * _gun_q(Vector3(0.45, -0.85, 0.0), 1.5), climb)
	if _kick > 0.0 or _kick_v != 0.0:
		q = q * Quaternion(Vector3.RIGHT, _kick * (0.05 if long else 0.16))
		at -= q * Vector3(0.0, 0.0, -1.0) * _kick * 0.022
	# Out of skeleton space (which is scaled by how tall they are) into the world.
	var xf := skeleton.global_transform
	var gb := (xf.basis.orthonormalized() * Basis(q)).orthonormalized()
	h.gun.global_transform = Transform3D(gb, xf * at - gb * h.grip)
	if h.pistol:
		h.gun.visible = climb < 0.5
	if _hand_off:            # (back from a reload)
		_hand_off = false
		h.grip_left.transform = h.left_hand()
	if h.forend:
		var pk := _act_t("pump")
		var slide := h.forend.position.z - h.forend_rest.z
		if not h.driven:
			slide = 0.085 * _bump(pk, 0.25, 0.5, 0.85) if pk >= 0.0 else 0.0
			h.forend.position = h.forend_rest + Vector3(0.0, 0.0, slide)
		h.grip_left.transform = h.left_hand(slide)
	if _reload_t >= 0.0:
		_hand_off = true
		_reload_hand(C, xf, gb)


## The knife: up in front where you can see it, blade leaning out; drawn back and driven
## home on a lunge.
func _place_knife(C: Transform3D, up_k: float, run_k: float, stab_k: float) -> void:
	var at := Vector3(-0.17, 1.2, 0.33).lerp(Vector3(-0.16, 1.27, 0.38), up_k)
	at.y += sin(TAU * 2.0 * _phase) * 0.02 * _g_amp + run_k * 0.04
	var q := Basis.from_euler(Vector3(-0.314, 1.309 + PI, -0.384)).get_rotation_quaternion()      # its flat to the front: pointed at you it showed end-on
	if stab_k >= 0.0:
		var back := _bump(stab_k, 0.0, 0.32, 0.45)
		var out := _bump(stab_k, 0.33, 0.48, 0.95)
		at = at.lerp(Vector3(-0.27, 1.22, 0.12), back).lerp(Vector3(-0.03, 1.36, 0.6), out)
		q = q.slerp(Basis.from_euler(Vector3(-0.1, 0.35 + PI, -0.2)).get_rotation_quaternion(), maxf(back * 0.6, out))
	var xf := skeleton.global_transform
	knife.global_transform = Transform3D((xf.basis * C.basis).orthonormalized() * Basis(q), xf * (C * at))


## A gun pointing along `dir` (skeleton space: +Z ahead, +X their left), rolled over by `roll`.
static func _gun_q(dir: Vector3, roll := 0.0) -> Quaternion:
	return (Basis.looking_at(dir.normalized(), Vector3.UP) * Basis(Vector3.BACK, roll)).get_rotation_quaternion()


## The support hand through a reload: to the magazine, down to the belt with it, back with a
## full one, and home. A tube or cylinder: to the belt and back once a round.
func _reload_hand(C: Transform3D, xf: Transform3D, gb: Basis) -> void:
	var h := hold
	var t := _reload_t
	var home := h.left_hand()
	var inv := h.gun.global_transform.affine_inverse()
	var belt_w := xf * (C * Vector3(0.17, 1.0, 0.1))
	var belt := GunHold.wrist(inv * belt_w, inv.basis * (xf.basis.orthonormalized() * Vector3(-0.1, -1.0, 0.1)), inv.basis * (xf.basis.orthonormalized() * Vector3(-1.0, 0.0, -0.2)))
	if _reload_rounds > 0:
		var u := clampf((t - 0.08) / 0.86, 0.0, 1.0) * _reload_rounds
		var f := fmod(u, 1.0) if u < _reload_rounds else 1.0
		var port := h.mag_hand(h.port)
		var pose := belt.interpolate_with(port, smoothstep(0.0, 1.0, _bump(f, 0.15, 0.6, 1.0)))
		var on := smoothstep(0.0, 0.1, t) * (1.0 - smoothstep(0.92, 1.0, t))
		h.grip_left.transform = home.interpolate_with(pose, on)
		return
	var at_mag := h.mag_hand(h.mag_at)
	var pulled := h.mag_hand(h.mag_at + Vector3(0.0, -0.12, 0.0))
	var keys := [[0.0, home], [0.16, at_mag], [0.26, pulled], [0.42, belt], [0.5, belt], [0.68, pulled], [0.78, at_mag], [0.84, at_mag], [1.0, home]]
	var out: Transform3D = home
	for i in range(1, keys.size()):
		if t <= float(keys[i][0]):
			var w := smoothstep(float(keys[i - 1][0]), float(keys[i][0]), t)
			out = (keys[i - 1][1] as Transform3D).interpolate_with(keys[i][1], w)
			break
	h.grip_left.transform = out
	if h.mag and not h.driven:       # the magazine goes with the hand: out with the old, in with the new
		if t > 0.17 and t < 0.78:
			h.mag.transform = out * at_mag.affine_inverse() * h.mag_rest
			h.mag.visible = t < 0.42 or t > 0.5
		else:
			h.mag.transform = h.mag_rest
			h.mag.visible = true


## What else is in their hands: a grenade on its way.
func _carry_extras(G: Array[Transform3D], _to: Transform3D, swing_k: float) -> void:
	if in_hand == null or not is_instance_valid(in_hand):
		return
	in_hand.visible = swing_k > 0.08 and swing_k < 0.61
	if in_hand.visible:
		var w := skeleton.global_transform * G[_link_b[_i_rua]]
		var b := w.basis.orthonormalized()
		in_hand.global_transform = Transform3D(b, w.origin + b.y * 0.1 - b.z * 0.035)


## 0 up to 1 at `mid`, back to 0 at `b`, eased.
static func _bump(t: float, a: float, mid: float, b: float) -> float:
	return smoothstep(a, mid, t) * (1.0 - smoothstep(mid, b, t))


## A point along eased keyframes [[time, value], ...].
static func _key(t: float, keys: Array) -> Vector3:
	for i in range(1, keys.size()):
		if t <= float(keys[i][0]):
			return (keys[i - 1][1] as Vector3).lerp(keys[i][1], smoothstep(float(keys[i - 1][0]), float(keys[i][0]), t))
	return keys[-1][1]


## Turn a forearm about its own length most of the way to the hand's roll, so the wrist
## doesn't wring. b: the hand's basis.
func _twist(t: Transform3D, i: int, b: Basis) -> Transform3D:
	var axis := (t.basis * _child_dir[i]).normalized()
	var hand_i := _link_hand[i]
	var now := t.basis * _rest_local[hand_i].basis.z
	var to := b.z
	now = (now - axis * now.dot(axis))
	to = (to - axis * to.dot(axis))
	if now.length() < 0.05 or to.length() < 0.05:
		return t
	var a := now.signed_angle_to(to, axis)
	return Transform3D(Basis(axis, a * 0.55) * t.basis, t.origin)


# ------------------------------------------------------------------ things the hands do

## Take hold of a gun: from now on the model puts it in their hands (null: let go).
func take_gun(h: GunHold) -> void:
	hold = h
	_reload_t = -1.0
	_reload_len = 0.0
	if h:
		grip_right = h.grip_right
		grip_left = h.grip_left


## The gun's gone off: it jumps back and up, and so do they.
func kick(strength: float) -> void:
	_kick_v += 26.0 * clampf(strength, 0.2, 2.2)
	_trigger = 1.4
	if hold and hold.forend:
		_acts["pump"] = [0.0, 0.62]


## Change magazines over `seconds` (rounds > 0: thumb that many in one at a time).
func reload(seconds: float, rounds := 0) -> void:
	_reload_t = 0.0
	_reload_len = maxf(seconds, 0.1)
	_reload_rounds = rounds


## Drive a reload from outside (0..1; -1 = none).
func reload_at(t: float, rounds := 0) -> void:
	_reload_len = 0.0
	_reload_rounds = rounds
	if t < 0.0 and _reload_t >= 0.0:
		_end_reload()
	_reload_t = t


func _end_reload() -> void:
	_reload_t = -1.0
	if hold and not hold.driven and hold.mag and is_instance_valid(hold.mag):
		hold.mag.transform = hold.mag_rest
		hold.mag.visible = true


## An overhand throw taking `seconds` (it leaves the hand 0.61 of the way through).
func throw(seconds: float) -> void:
	_acts["throw"] = [0.0, seconds]


## A lunge with the knife, landing half way through.
func stab(seconds: float) -> void:
	_acts["stab"] = [0.0, seconds]


## How far through one of those they are (0..1), or -1.
func _act_t(what: String) -> float:
	return float(_acts[what][0]) / float(_acts[what][1]) if _acts.has(what) else -1.0


func _tick_acts(dt: float) -> void:
	for a: String in _acts.keys():
		_acts[a][0] += dt
		if _acts[a][0] >= _acts[a][1]:
			_acts.erase(a)
	if _reload_t >= 0.0 and _reload_len > 0.0:
		_reload_t += dt / _reload_len
		if _reload_t >= 1.0:
			_end_reload()
	# Up quickly, down in their own time.
	_ready_k = move_toward(_ready_k, readiness, dt * (3.4 if readiness > _ready_k else 1.6))
	_trigger = maxf(0.0, _trigger - dt * 5.0)
	var left := minf(dt, 0.1)
	while left > 0.0:           # a stiff spring: small steps, whatever the frame rate
		var h := minf(left, 0.012)
		_kick_v += (-_kick * 420.0 - _kick_v * 30.0) * h
		_kick = clampf(_kick + _kick_v * h, -0.4, 2.0)
		left -= h
	if absf(_kick) < 0.002 and absf(_kick_v) < 0.02:
		_kick = 0.0
		_kick_v = 0.0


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
