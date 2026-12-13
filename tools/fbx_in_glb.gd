extends SceneTree
## Converte in GLB gli FBX di Meshy messi in res://m di un progetto Godot vuoto (godot --headless --script).
func _init():
	var d = DirAccess.open("res://m")
	for f in d.get_files():
		if not f.ends_with(".fbx"):
			continue
		var sc = load("res://m/" + f)
		if sc == null:
			print("NON CARICATO ", f); continue
		var n = sc.instantiate()
		var doc = GLTFDocument.new()
		var st = GLTFState.new()
		var err = doc.append_from_scene(n, st)
		err = doc.write_to_filesystem(st, OS.get_environment("USCITA") + "/" + f.get_basename() + ".glb")
		print(f, " -> ", err)
	quit()
