class_name GunHold
extends RefCounted
## How a person holds one gun, worked out from its model and WeaponDB's `tp` points: where
## the hands go, how far back the stock reaches, what comes out of it on a reload.
## CharacterModel puts the gun in the shoulder (or out in front, or down at the thigh) and
## the hands on it, so any new gun is held properly without posing it by hand.
##
## Everything here is in the gun's own space: muzzle -Z, up +Y, right +X, metres.

var gun: Node3D
var pistol := false                ## Fired at arm's length with both hands on one grip.
var stocked := true                ## Has a stock that reaches the shoulder.
var grip := Vector3.ZERO           ## Middle of the pistol grip (or the wrist of the stock).
var support := Vector3.ZERO        ## Underside of the handguard, where the other palm goes.
var butt_z := 0.3                  ## The end of the stock.
var butt_y := -0.05                ## The middle of the butt plate.
var muzzle_z := -0.4
var mag: Node3D                    ## The magazine, if it comes off.
var mag_rest := Transform3D.IDENTITY
var mag_at := Vector3.ZERO         ## Where a hand takes hold of it.
var port := Vector3.ZERO           ## Where loose rounds go in (tubes, cylinders).
var forend: Node3D                 ## A pump's forend: the support hand works it.
var forend_rest := Vector3.ZERO
var stretch := 0.0                 ## How far they have to reach for the handguard: 0 a carbine .. 1 a full-length rifle.
var driven := false                ## Somebody else (Firearm) moves its magazine and forend.
var grip_right: Node3D             ## Wrist markers on the gun (hands go to these).
var grip_left: Node3D


## weapon: the gun's entry in WeaponDB.WEAPONS. tp: its rig's {grip: middle of the pistol grip,
## left: about where the other hand goes}.
static func make(g: Node3D, weapon: Dictionary, tp: Dictionary) -> GunHold:
	var h := GunHold.new()
	h.gun = g
	h.pistol = String(weapon.get("slot", "")) == "sidearm"
	h.grip = tp.grip
	var box := h._bounds(g)
	h.butt_z = box.end.z
	h.muzzle_z = box.position.z
	h.stocked = not h.pistol and h.butt_z - h.grip.z > 0.18
	h.support = Vector3(0.0, float(tp.left.y) - 0.004, float(tp.left.z) - 0.03)
	var action := String(weapon.get("action", ""))
	h.butt_y = h._butt_height(g)
	h.mag = g.find_child("Magazine", true, false) as Node3D
	if h.mag:
		var mb := h._bounds(h.mag)
		h.mag_rest = h.mag.transform
		h.mag_at = Vector3(0.0, mb.position.y + 0.03, mb.get_center().z)
	else:
		h.mag_at = h.grip + Vector3(0.0, -0.05, 0.0)
	h.port = Vector3(0.0, -0.03, h.grip.z - 0.12)
	if action == "pump":
		h.forend = g.find_child("Forend", true, false) as Node3D
		if h.forend:
			h.forend_rest = h.forend.position
			h.support.z = float(tp.left.z) + 0.012        # the near end of it: arms are only so long
	h.stretch = clampf((h.butt_z - h.support.z - 0.5) / 0.26, 0.0, 1.0) if h.stocked else 0.0
	for old in ["HoldRight", "HoldLeft"]:       # (held before: its parts have changed)
		if g.has_node(old):
			g.get_node(old).free()
	h.grip_right = Node3D.new()
	h.grip_left = Node3D.new()
	h.grip_right.name = "HoldRight"
	h.grip_left.name = "HoldLeft"
	g.add_child(h.grip_right)
	g.add_child(h.grip_left)
	h.grip_right.transform = h.right_hand()
	h.grip_left.transform = h.left_hand()
	return h


## A wrist: y = where the fingers point, -z = where the palm faces.
static func wrist(at: Vector3, fingers: Vector3, palm: Vector3) -> Transform3D:
	var y := fingers.normalized()
	var z := -(palm - y * palm.dot(y)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), at)


## Firing hand: knuckles forward round the grip, palm against its right side.
func right_hand() -> Transform3D:
	var f := Vector3(-0.10, -0.14, -1.0).normalized()
	return wrist(grip + Vector3(0.026, 0.006 if pistol else -0.012, 0.0) - f * 0.078, f, Vector3(-1.0, 0.0, -0.12))


## Support hand: under the handguard, fingers round its far side; on a pistol, wrapped
## over the front of the other hand. slide: metres back towards the shoulder (short arms).
func left_hand(slide := 0.0) -> Transform3D:
	if pistol:
		var f := Vector3(0.42, -0.12, -0.9).normalized()
		return wrist(grip + Vector3(-0.034, -0.012, -0.01) - f * 0.082, f, Vector3(0.9, 0.0, 0.35))
	var f2 := Vector3(0.6, 0.12, -0.78).normalized()
	return wrist(support + Vector3(0.0, -0.016, slide) - f2 * 0.075, f2, Vector3(0.12, 1.0, 0.0))


## The other hand at the magazine (pulling it out, or pushing one in).
func mag_hand(at: Vector3) -> Transform3D:
	var f := Vector3(0.62, 0.28, -0.7).normalized()
	return wrist(at + Vector3(-0.02, -0.01, 0.0) - f * 0.07, f, Vector3(0.75, 0.6, 0.2))


func _bounds(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
		if mi.mesh == null or not _shown(mi):
			continue
		var b := _to(mi, gun) * mi.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


## Middle of the last 3 cm of the stock.
func _butt_height(g: Node3D) -> float:
	var lo := INF
	var hi := -INF
	for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not _shown(mi):
			continue
		var x := _to(mi, gun)
		if (x * mi.get_aabb()).end.z < butt_z - 0.03:
			continue
		for s in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var p := x * v
				if p.z > butt_z - 0.03:
					lo = minf(lo, p.y)
					hi = maxf(hi, p.y)
	return (lo + hi) * 0.5 if hi > lo else -0.05


## n's transform relative to `top` (works outside the tree too).
static func _to(n: Node3D, top: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var p: Node = n
	while p != null and p != top:
		if p is Node3D:
			t = (p as Node3D).transform * t
		p = p.get_parent()
	return t


func _shown(n: Node) -> bool:
	var p: Node = n
	while p != null and p != gun:
		if p is Node3D and not (p as Node3D).visible:
			return false
		p = p.get_parent()
	return true
