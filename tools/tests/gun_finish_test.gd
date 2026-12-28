extends SceneTree
## Every gun wears the shared finishes: each material that tools/weapons/apply_finishes.py
## knows by name (assets/weapons/finish/finishes.json) has its class's texture from
## assets/weapons/finish/, its class's roughness and metal, and the parts it is on have
## the UVs to show it. Fails when a gun was rebuilt and the finishes weren't put back on.
## Run: godot --headless --fixed-fps 60 -s tools/tests/gun_finish_test.gd

const DIR := "res://assets/weapons/"
const FINISH := "res://assets/weapons/finish/"
const SKIP := ["steyr_aug_a1_low-poly", "kabar", "dynamite", "c4_charge", "clacker", "m67"]

var fails := 0
var class_of := {}
var classes := {}
var used := {}
var files := 0
var finished := 0
var own := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	classes = JSON.parse_string(FileAccess.get_file_as_string(FINISH + "finishes.json"))
	for cls: String in classes:
		for m: String in classes[cls]["materials"]:
			class_of[m] = cls
	check(class_of.size() > 100, "the finish list names the guns' materials (%d in %d classes)" % [class_of.size(), classes.size()])
	var bad: Array[String] = []
	for sub in DirAccess.get_directories_at(DIR):
		for file in DirAccess.get_files_at(DIR + sub):
			if not file.ends_with(".glb") or SKIP.any(func(s: String) -> bool: return file.contains(s)):
				continue
			files += 1
			var scene: Node = (load(DIR + sub + "/" + file) as PackedScene).instantiate()
			_walk(scene, sub + "/" + file, bad)
			scene.free()
	check(files > 90, "every gun, magazine and part was looked at (%d files)" % files)
	check(bad.is_empty(), "every known material wears its finish (%d surfaces; %d keep their own grip or checkering map)%s" % [finished, own, "" if bad.is_empty() else ": " + ", ".join(bad.slice(0, 12))])
	for tex: String in ["wood", "steel_blued", "steel_matte", "steel_brushed", "polymer", "bakelite"]:
		check(int(used.get(tex, 0)) > 0, "%s is used (%d surfaces)" % [tex, int(used.get(tex, 0))])
	for tex: String in ["wood", "steel_matte", "polymer"]:
		var t := load(FINISH + tex + ".png") as Texture2D
		var n := load(FINISH + tex + "_n.png") as Texture2D
		check(t != null and n != null and t.get_size() == n.get_size(), "%s has its normal map" % tex)
	print("gun_finish_test: %d failures" % fails)
	quit(1 if fails > 0 else 0)


func _walk(n: Node, file: String, bad: Array[String]) -> void:
	if n is MeshInstance3D:
		var mesh := (n as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			var mat := mesh.surface_get_material(s) as StandardMaterial3D
			if mat == null or not class_of.has(mat.resource_name):
				continue
			var cls: Dictionary = classes[class_of[mat.resource_name]]
			var where := "%s %s/%s" % [file, n.name, mat.resource_name]
			var tex := mat.albedo_texture
			if tex == null:
				# Only a part with its own grip texture or checkering may go without.
				if mat.normal_texture != null and not mat.normal_texture.resource_path.begins_with(FINISH):
					own += 1
				else:
					bad.append(where + " has no finish")
				continue
			if not tex.resource_path.begins_with(FINISH):
				continue          # its own colour texture (a 1911 finish, a roll mark)
			var name := tex.resource_path.get_file().get_basename()
			if name != String(cls["texture"]):
				bad.append("%s wears %s, not %s" % [where, name, cls["texture"]])
			elif absf(mat.roughness - float(cls["roughness"])) > 0.01 or absf(mat.metallic - float(cls["metallic"])) > 0.01:
				bad.append(where + " has its own roughness or metal")
			elif mesh.surface_get_arrays(s)[Mesh.ARRAY_TEX_UV] == null:
				bad.append(where + " has no UVs")
			else:
				finished += 1
				used[name] = int(used.get(name, 0)) + 1
	for c in n.get_children():
		_walk(c, file, bad)
