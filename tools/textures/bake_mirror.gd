extends SceneTree
## Takes the picture the bedroom mirror shows (shaders/mirror.gdshader), from the mirror
## into the room: run it again if the bedroom changes. Needs a renderer:
##   xvfb-run godot --rendering-driver vulkan --rendering-method mobile -s tools/textures/bake_mirror.gd

var f := 0
var lv


func _process(_d: float) -> bool:
	f += 1
	if f == 2:
		root.size = Vector2i(1024, 1024)
		lv = load("res://scenes/stash_house.tscn").instantiate()
		root.add_child(lv)
	if f == 4:
		for c in lv.find_children("*", "CanvasLayer", true, false):
			c.visible = false
		lv.player.process_mode = Node.PROCESS_MODE_DISABLED
		lv.player.visible = false
		var cam := Camera3D.new()
		cam.name = "Bake"
		cam.fov = rad_to_deg(atan(lv.MIRROR_TAN)) * 2.0
		cam.near = 0.12
		cam.cull_mask = 0xFFFFF & ~4
		root.add_child(cam)
		cam.global_position = lv.MIRROR_AT
	if f > 4:
		root.get_node("Bake").current = true
	if f == 60:
		var img := root.get_texture().get_image()
		img.resize(512, 512, Image.INTERPOLATE_LANCZOS)
		img.save_png("res://assets/textures/cabin/mirror_bedroom.png")
		print("mirror_bedroom.png")
		quit()
	return false
