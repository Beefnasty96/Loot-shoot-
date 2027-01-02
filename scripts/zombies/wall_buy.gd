class_name WallBuy
extends Node3D
## A gun hanging on the wall (Zombies mode): A buys it for points. If you already hold
## that gun, A buys ammunition for it at half the price. The node is on the wall's
## face, its +Z pointing into the room.

var gun_id := "m500"
var cost := 500
var run: ZombieRun
var _label: Label3D


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("wall_buy")
	var def := ItemDB.get_def(gun_id)
	var long_gun := def != null and String(def.weapon_slot) == "primary"
	var w := 1.15 if long_gun else 0.5
	# A dark board behind it, so it reads against any wall.
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w + 0.1, 0.46, 0.02)
	board.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.1, 0.11, 0.12)
	m.roughness = 0.9
	board.material_override = m
	board.position = Vector3(0, 0, 0.012)
	board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(board)
	if def and def.scene_path != "" and ResourceLoader.exists(def.scene_path):
		var item := InvItem.create(gun_id)
		var model: Node3D = (load(def.scene_path) as PackedScene).instantiate()
		add_child(model)
		WeaponDB.assemble(item, model)
		# Flat against the wall, muzzle to the left as you face it.
		model.basis = Basis(Vector3.UP, PI / 2.0)
		model.position = Vector3(0.12 if long_gun else 0.0, 0.0, 0.05)
	_label = Label3D.new()
	_label.font_size = 40
	_label.outline_size = 10
	_label.pixel_size = 0.0022
	_label.modulate = Color(1.0, 0.9, 0.55)
	_label.position = Vector3(0, 0.33, 0.03)
	_label.text = "%s   %d" % [ZombieKit.name_of(gun_id), cost]
	add_child(_label)
	Interact.zone(self, Vector3(w + 0.1, 0.6, 0.3), Vector3(0, 0.05, 0.12))


func interact_point() -> Vector3:
	return global_position - Vector3(0, 0.35, 0)


func ammo_cost() -> int:
	return int(cost / 2.0 / 50.0 + 0.5) * 50


func prompt() -> String:
	var p := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	var have: bool = p != null and ZombieKit.held(p, gun_id) != null
	var price := ammo_cost() if have else cost
	var text := ("A: ammunition for the %s - %d points" if have else "A: buy the %s - %d points") % [ZombieKit.name_of(gun_id), price]
	if run and run.points < price:
		text += "   (you have %d)" % run.points
	return text


func use(p: Player) -> void:
	if run:
		run.buy_wall(self, p)
