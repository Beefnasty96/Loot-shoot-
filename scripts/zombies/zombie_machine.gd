class_name ZombieMachine
extends Node3D
## A machine against the wall (Zombies mode): one for each of ZombieKit.PERKS, and the
## upgrade bench (`kind` "upgrade"), which makes the gun in your hands hit much harder.
## The node is on the floor at the wall, +Z into the room.

const COLOURS := {
	thick_hide = Color(0.85, 0.2, 0.18), speed_reload = Color(0.25, 0.75, 0.3), last_stand = Color(0.3, 0.55, 1.0),
	long_legs = Color(0.95, 0.8, 0.25), heavy_hitter = Color(0.9, 0.5, 0.15), upgrade = Color(0.75, 0.4, 1.0),
}

var kind := "thick_hide"
var run: ZombieRun


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("zombie_machine")
	var c: Color = COLOURS.get(kind, Color(0.8, 0.8, 0.8))
	var shell := StandardMaterial3D.new()
	shell.albedo_color = c.darkened(0.55)
	shell.roughness = 0.5
	shell.metallic = 0.3
	var glow := StandardMaterial3D.new()
	glow.albedo_color = c
	glow.emission_enabled = true
	glow.emission = c
	glow.emission_energy_multiplier = 1.8
	var upgrade := kind == "upgrade"
	var size := Vector3(1.3, 1.0, 0.6) if upgrade else Vector3(0.75, 1.85, 0.5)
	var cab := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	cab.mesh = bm
	cab.material_override = shell
	cab.position = Vector3(0, size.y / 2.0, size.z / 2.0)
	add_child(cab)
	var panel := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(size.x * 0.8, 0.28, 0.02)
	panel.mesh = pm
	panel.material_override = glow
	panel.position = Vector3(0, size.y - 0.3, size.z + 0.011)
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(panel)
	var l := Label3D.new()
	l.font_size = 40
	l.outline_size = 10
	l.pixel_size = 0.0022
	l.modulate = c.lightened(0.45)
	l.position = Vector3(0, size.y + 0.2, size.z / 2.0)
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.text = "%s   %d" % [title(), cost()]
	add_child(l)
	var sb := StaticBody3D.new()
	sb.collision_layer = ZombieRun.MACHINE_LAYER       # solid to you, not to the dead
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = cab.position
	sb.add_child(cs)
	add_child(sb)
	Interact.zone(self, size + Vector3(0.1, 0.1, 0.15), cab.position + Vector3(0, 0, 0.05))


func interact_point() -> Vector3:
	return global_position + Vector3(0, 0.6, 0)


func title() -> String:
	return "UPGRADE BENCH" if kind == "upgrade" else String(ZombieKit.PERKS[kind].name).to_upper()


func cost() -> int:
	return run.machine_cost(kind) if run else (ZombieKit.UPGRADE_COST if kind == "upgrade" else int(ZombieKit.PERKS[kind].cost))


func prompt() -> String:
	var text := ""
	if kind == "upgrade":
		text = "A: upgrade the gun in your hands (hits %sx as hard, full of ammunition) - %d points" % [str(ZombieKit.UPGRADE_DAMAGE), cost()]
	else:
		if run and run.has_perk(kind) and not (kind == "last_stand" and run.can_rebuy_last_stand()):
			return "You have %s" % ZombieKit.PERKS[kind].name
		text = "A: %s - %s - %d points" % [ZombieKit.PERKS[kind].name, ZombieKit.PERKS[kind].what, cost()]
	if run and run.points < cost():
		text += "   (you have %d)" % run.points
	return text


func use(p: Player) -> void:
	if run == null:
		return
	if kind == "upgrade":
		run.buy_upgrade(p)
	else:
		run.buy_perk(kind, p)
