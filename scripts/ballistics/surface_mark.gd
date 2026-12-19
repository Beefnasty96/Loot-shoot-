class_name SurfaceMark
extends MeshInstance3D
## A mark laid flat on a surface: bullet holes, blood drops, splatter, puddles, ceiling
## stains. It's a thin textured square 1.5 mm off the surface it's on, so it only ever
## shows on that surface.
##
## Why not Decal: a decal projects through a box, so on a thin wall it showed on the far
## side too; and on the Thor's GPU (Mobile renderer) decals share each object's light
## slots, so a wall lit by several lights could read a decal wrong and draw it as a solid
## black square ("black squares through walls, near lights").
##
## It takes the same settings the decals did: `size` (x across, y ignored, z along),
## `modulate`, `texture_albedo`, with its Y along the surface normal.

const LIFT := 0.0015

var size := Vector3(0.05, 0.05, 0.05):
	set(v):
		size = v
		if _plane:
			_plane.size = Vector2(v.x, v.z)
var modulate := Color.WHITE:
	set(v):
		modulate = v
		if _mat:
			_mat.albedo_color = v
var texture_albedo: Texture2D:
	set(v):
		texture_albedo = v
		if _mat:
			_mat.albedo_texture = v
## Kept so old decal code still reads; a mark only touches its own surface anyway.
var cull_mask := 0xFFFFF
var normal_fade := 0.0
var distance_fade_enabled := false:
	set(v):
		distance_fade_enabled = v
		_fade()
var distance_fade_begin := 40.0:
	set(v):
		distance_fade_begin = v
		_fade()
var distance_fade_length := 10.0:
	set(v):
		distance_fade_length = v
		_fade()

var _plane: PlaneMesh
var _mat: StandardMaterial3D


func _init() -> void:
	_plane = PlaneMesh.new()
	_plane.size = Vector2(size.x, size.z)
	_plane.center_offset = Vector3(0, LIFT, 0)
	_mat = StandardMaterial3D.new()
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.roughness = 1.0
	_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_mat.albedo_color = modulate
	_plane.material = _mat
	mesh = _plane
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _fade() -> void:
	visibility_range_end = distance_fade_begin + distance_fade_length if distance_fade_enabled else 0.0
	visibility_range_end_margin = distance_fade_length if distance_fade_enabled else 0.0
	visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF if distance_fade_enabled else GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
