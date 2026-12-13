extends SceneTree
## Uso: in un progetto Godot qualsiasi, godot --headless --script tools/animali_animati.gd (percorsi in LAVORI).
## Alleggerisce orso e puma animati (FBX Meshy): meno triangoli senza toccare scheletro e pesi
## (si tolgono solo triangoli, i vertici rimasti tengono i loro pesi), solo la texture del colore a 512.
const LAVORI := [
	["/mnt/user-data/uploads/Meshy_AI_Braunb_R_20261213_animated_leopard_walk_fight_forward.fbx", "orso_cammina", 1400],
	["/mnt/user-data/uploads/Meshy_AI_Cougar_20261213_animated_leopard_walk_forward.fbx", "puma_cammina", 1400],
]
func _init():
	for l in LAVORI:
		var doc = FBXDocument.new()
		var st = FBXState.new()
		doc.append_from_file(l[0], st)
		for gm in st.get_meshes():
			var im: ImporterMesh = gm.mesh
			im.generate_lods(25.0, 60.0, [])
			var nuovo := ImporterMesh.new()
			for s in im.get_surface_count():
				var a: Array = im.get_surface_arrays(s)
				var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
				var meglio := idx
				for k in im.get_surface_lod_count(s):
					var li: PackedInt32Array = im.get_surface_lod_indices(s, k)
					if li.size() / 3 >= l[2]:
						meglio = li
				# vertici usati soltanto
				var mappa := {}
				var nuovi_idx := PackedInt32Array()
				for i in meglio:
					if not mappa.has(i):
						mappa[i] = mappa.size()
					nuovi_idx.append(mappa[i])
				var ordine := []
				ordine.resize(mappa.size())
				for k in mappa:
					ordine[mappa[k]] = k
				var b := []
				b.resize(Mesh.ARRAY_MAX)
				for t in Mesh.ARRAY_MAX:
					var src = a[t]
					if src == null or t == Mesh.ARRAY_INDEX:
						continue
					var per := 1
					if t == Mesh.ARRAY_TANGENT:
						per = 4
					elif t == Mesh.ARRAY_BONES or t == Mesh.ARRAY_WEIGHTS:
						per = src.size() / a[Mesh.ARRAY_VERTEX].size()
					var dst = src.duplicate()
					dst.resize(ordine.size() * per)
					for j in ordine.size():
						for q in per:
							dst[j * per + q] = src[ordine[j] * per + q]
					b[t] = dst
				b[Mesh.ARRAY_INDEX] = nuovi_idx
				var fl := im.get_surface_format(s)
				var mat: Material = im.get_surface_material(s)
				if mat is BaseMaterial3D:
					var m: BaseMaterial3D = mat
					m.normal_enabled = false
					m.normal_texture = null
					m.metallic_texture = null
					m.roughness_texture = null
					m.emission_enabled = false
					m.metallic = 0.0
					m.roughness = 0.9
					if m.albedo_texture:
						var img: Image = m.albedo_texture.get_image()
						if img.is_compressed():
							img.decompress()
						img.resize(512, 512, Image.INTERPOLATE_LANCZOS)
						m.albedo_texture = ImageTexture.create_from_image(img)
				nuovo.add_surface(im.get_surface_primitive_type(s), b, [], {}, mat, im.get_surface_name(s), fl)
				print(l[1], " triangoli ", idx.size() / 3, " -> ", nuovi_idx.size() / 3, "  vertici ", a[Mesh.ARRAY_VERTEX].size(), " -> ", ordine.size())
			gm.mesh = nuovo
		var scena: Node = doc.generate_scene(st)
		var d2 := GLTFDocument.new()
		d2.image_format = "JPEG"
		d2.lossy_quality = 0.85
		var s2 := GLTFState.new()
		d2.append_from_scene(scena, s2)
		var out := "/home/claude/cryptid/assets/modelli/%s.glb" % l[1]
		print("scrittura ", d2.write_to_filesystem(s2, out), " animazioni ", s2.get_animations().size(), " ", FileAccess.get_file_as_bytes(out).size() / 1024, " kB")
	quit()
