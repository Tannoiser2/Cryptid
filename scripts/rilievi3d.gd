class_name Rilievi3D
extends Node3D
## Gli elementi in rilievo della mappa 3D:
## - montagne (diorama Meshy), foreste (gli alberi procedurali di Ambush), acqua e palude animate (con canne),
## - orso e puma sui loro territori, delimitati da recinti (palizzata rossiccia per il puma, staccionata scura
##   a tratti per l'orso, come i bordi stampati sulle tessere),
## - pietre erette (menhir Meshy) e capanne abbandonate (capanna con il teschio, Meshy) con base e bandierina del loro colore.
## Gli elementi restano dentro un raggio di circa mezza casella: cubi e dischi stanno sull'anello esterno.

const DIR_TRAME := "res://assets/trame3d/"

var _trame := {}
var _mesh_alberi: Array = []
var _mesh_ciuffo: Mesh
var _mat_acqua: ShaderMaterial
var _mat_palude: ShaderMaterial

var _centrale := {}   # caselle dove stanno gli animali (niente montagne o alberi sopra)
var _nasc := {}       # caselle escluse dalla deduzione (diventano trasparenti)
var _passo_escluse := false
var strato_t: Node3D  # tutto ciò che sta sulle caselle escluse
var _mat_t := {}      # materiali trasparenti (per id del materiale originale)
var _mesh_t := {}
var _alfa := 1.0
var _seme := 0
var montagne := {}    # caselle con la montagna
var _alt: PackedFloat32Array = PackedFloat32Array()   # quota della roccia della montagna su una griglia 32 x 32

func costruisci(S: Dictionary, escluse := {}) -> void:
	_nasc = escluse
	for n in get_children():
		n.queue_free()
	strato_t = null
	_animali = []
	_mat_t = {}
	_mesh_t = {}
	var celle := Regole.celle(S)
	var rng := RandomNumberGenerator.new()
	_seme = int(hash(JSON.stringify(S["mappa"])))
	rng.seed = _seme
	_centrale = {}
	montagne = {}
	# due passate: prima le caselle possibili (opache), poi le escluse in uno strato a parte reso trasparente
	for passo in 2:
		_passo_escluse = passo == 1
		var dest: Node3D = self
		if _passo_escluse:
			strato_t = Node3D.new()
			add_child(strato_t)
			dest = strato_t
		_dest = dest
		_terreno(celle)
		_territori(celle, rng)
		_montagne(celle, rng)
		_foreste(celle, rng)
		_acque(celle, rng)
		_strutture(celle, rng)
	_dest = self
	_trasparente(strato_t)
	imposta_trasparenza(1.0 - _alfa)

var _dest: Node3D
var _animali: Array = []

## orso e puma passeggiano dentro il loro recinto: vanno verso un punto a caso di una casella del territorio,
## si fermano un po' e ripartono; si girano dolcemente nella direzione in cui camminano
func _process(d: float) -> void:
	for a in _animali:
		var n: Node3D = a["n"]
		if not is_instance_valid(n):
			continue
		var ap: AnimationPlayer = a["ap"]
		if float(a["pausa"]) > 0.0:
			a["pausa"] = float(a["pausa"]) - d
			if ap and ap.is_playing():
				ap.pause()
			if float(a["pausa"]) <= 0.0:
				# nuova meta: il centro di una casella vicina dello stesso territorio
				var r: RandomNumberGenerator = a["rng"]
				var vicine := []
				for l in 6:
					var v := vicino(int(a["cella"]), l)
					if v in a["celle"]:
						vicine.append(v)
				if vicine.is_empty():
					a["pausa"] = 3.0
					continue
				a["cella"] = vicine[r.randi() % vicine.size()]
				a["meta"] = centro(int(a["cella"]))
			continue
		var meta: Vector3 = a["meta"]
		var delta := meta - n.position
		delta.y = 0
		if delta.length() < 0.02:
			n.position = Vector3(meta.x, n.position.y, meta.z)
			a["pausa"] = (a["rng"] as RandomNumberGenerator).randf_range(1.0, 3.5)
			continue
		var dir := delta.normalized()
		var voluto := atan2(dir.x, dir.z)
		n.rotation.y = lerp_angle(n.rotation.y, voluto, minf(1.0, d * 4.0))
		if ap and not ap.is_playing():
			ap.play()
		# cammina solo quando è girato verso la meta: va da centro a centro, quindi non esce dalle sue caselle
		if absf(angle_difference(n.rotation.y, voluto)) < 0.35:
			n.position += dir * minf(delta.length(), float(a["vel"]) * d)

func _salta(c: int) -> bool:
	return _nasc.has(c) != _passo_escluse

## generatore casuale stabile per casella (gli alberi non si spostano quando cambiano le escluse)
func _rng_c(c: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = _seme + c * 7919
	return r

## trasparenza delle caselle escluse: 0 = come le altre, 1 = invisibili
func imposta_trasparenza(t: float) -> void:
	_alfa = clampf(1.0 - t, 0.0, 1.0)
	for m in _mat_t.values():
		if m is ShaderMaterial:
			m.set_shader_parameter("opacita", _alfa)
		elif m is BaseMaterial3D:
			var col: Color = m.albedo_color
			col.a = _alfa
			m.albedo_color = col
	if strato_t:
		strato_t.visible = _alfa > 0.02

func _mat_trasp(m: Material) -> Material:
	if m == null:
		return null
	var id := m.get_instance_id()
	if _mat_t.has(id):
		return _mat_t[id]
	var d: Material = m.duplicate()
	if d is BaseMaterial3D:
		var b := d as BaseMaterial3D
		b.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		b.emission_enabled = false
	_mat_t[id] = d
	return d

func _mesh_trasp(mesh: Mesh) -> Mesh:
	var id := mesh.get_instance_id()
	if _mesh_t.has(id):
		return _mesh_t[id]
	var d: Mesh = mesh.duplicate()
	if d is PrimitiveMesh:
		(d as PrimitiveMesh).material = _mat_trasp((mesh as PrimitiveMesh).material)
	else:
		for i in d.get_surface_count():
			d.surface_set_material(i, _mat_trasp(mesh.surface_get_material(i)))
	_mesh_t[id] = d
	return d

func _trasparente(radice: Node) -> void:
	if radice == null:
		return
	for g in radice.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if gi is MultiMeshInstance3D:
			var mm: MultiMesh = (gi as MultiMeshInstance3D).multimesh
			mm.mesh = _mesh_trasp(mm.mesh)
		elif gi is MeshInstance3D:
			var mi := gi as MeshInstance3D
			if mi.material_override:
				mi.material_override = _mat_trasp(mi.material_override)
			elif mi.mesh:
				for i in mi.mesh.get_surface_count():
					var m := mi.get_surface_override_material(i)
					if m == null:
						m = mi.mesh.surface_get_material(i)
					mi.set_surface_override_material(i, _mat_trasp(m))

static func centro(c: int) -> Vector3:
	return Mappa3D.centro(c)

# ------------------------------------------------------------------ terreno (al posto della grafica delle tessere)

const TINTE_TERRENO := {"F": Color(0.27, 0.42, 0.19), "D": Color(0.66, 0.55, 0.32), "W": Color(0.13, 0.28, 0.42),
	"S": Color(0.29, 0.27, 0.17), "M": Color(0.47, 0.45, 0.4)}
var _mat_terreno := {}

func _materiale_terreno(t: String) -> StandardMaterial3D:
	if _mat_terreno.has(t):
		return _mat_terreno[t]
	var m := StandardMaterial3D.new()
	m.albedo_color = TINTE_TERRENO[t]
	m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rum := NoiseTexture2D.new()
	rum.width = 256
	rum.height = 256
	rum.seamless = true
	var fn := FastNoiseLite.new()
	fn.frequency = 0.03 if t != "D" else 0.05
	fn.fractal_octaves = 4
	rum.noise = fn
	var grad := Gradient.new()
	grad.set_color(0, Color(0.78, 0.78, 0.78))
	grad.set_color(1, Color(1.0, 1.0, 1.0))
	rum.color_ramp = grad
	m.albedo_texture = rum
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.6, 0.6, 0.6)
	if t == "F":
		m.albedo_texture = _trama("erba")
		m.uv1_scale = Vector3(1.4, 1.4, 1.4)
		m.albedo_color = Color(0.55, 0.7, 0.42)
	_mat_terreno[t] = m
	return m

## un prisma esagonale basso per casella, del colore del suo terreno, con un filo di bordo scuro fra le caselle
func _terreno(celle: Array) -> void:
	var per_t := {}
	for c in Regole.NC:
		if _salta(c):
			continue
		var t: String = celle[c]["t"]
		if not per_t.has(t):
			per_t[t] = SurfaceTool.new()
			per_t[t].begin(Mesh.PRIMITIVE_TRIANGLES)
		var st: SurfaceTool = per_t[t]
		var cc := centro(c)
		var r := 0.955
		var basso := -0.07
		for i in 6:
			var a1 := deg_to_rad(60.0 * i)
			var a2 := deg_to_rad(60.0 * (i + 1))
			var p1 := cc + Vector3(cos(a1), 0, sin(a1)) * r
			var p2 := cc + Vector3(cos(a2), 0, sin(a2)) * r
			for v in [cc, p1, p2]:
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
			var nrm := Vector3(cos((a1 + a2) / 2.0), 0, sin((a1 + a2) / 2.0))
			for v in [p1, p1 + Vector3(0, basso, 0), p2, p2, p1 + Vector3(0, basso, 0), p2 + Vector3(0, basso, 0)]:
				st.set_normal(nrm)
				st.add_vertex(v)
	for t in per_t:
		var mi := MeshInstance3D.new()
		mi.mesh = per_t[t].commit()
		mi.material_override = _materiale_terreno(t)
		_dest.add_child(mi)

# ------------------------------------------------------------------ montagne

func _montagne(celle: Array, rng: RandomNumberGenerator) -> void:
	var scena: PackedScene = load("res://assets/modelli/montagna.glb")
	for c in Regole.NC:
		if celle[c]["t"] != "M" or celle[c]["st"] != "N" or _centrale.has(c) or _salta(c):
			continue
		var n := scena.instantiate()
		n.position = centro(c)
		_dest.add_child(n)
		_morbido(n)
		montagne[c] = true
		if _alt.is_empty():
			_griglia_montagna(n)

## quota della roccia della montagna (modello largo quanto l'esagono, tutte uguali) sopra il punto p
func _griglia_montagna(n: Node) -> void:
	_alt.resize(32 * 32)
	_alt.fill(0.0)
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for sidx in mi.mesh.get_surface_count():
			var v: PackedVector3Array = mi.mesh.surface_get_arrays(sidx)[Mesh.ARRAY_VERTEX]
			var tr: Transform3D = mi.transform
			for q in v:
				var w := tr * q
				var gx := clampi(int((w.x + 1.0) / 2.0 * 32), 0, 31)
				var gz := clampi(int((w.z + 1.0) / 2.0 * 32), 0, 31)
				_alt[gz * 32 + gx] = maxf(_alt[gz * 32 + gx], w.y)

func altezza_montagna(p: Vector2) -> float:
	if _alt.is_empty():
		return 0.0
	var gx := clampi(int((p.x + 1.0) / 2.0 * 32), 0, 31)
	var gz := clampi(int((p.y + 1.0) / 2.0 * 32), 0, 31)
	var h := 0.0
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			h = maxf(h, _alt[clampi(gz + dz, 0, 31) * 32 + clampi(gx + dx, 0, 31)])
	return h

## i modelli Meshy escono un po' lucidi: niente riflessi bruciati
func _morbido(n: Node) -> void:
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i)
			if mat is BaseMaterial3D:
				var b: BaseMaterial3D = mat.duplicate()
				b.metallic = 0.0
				b.roughness = 0.9
				b.metallic_specular = 0.2
				b.albedo_color = Color(0.9, 0.9, 0.88)
				mi.set_surface_override_material(i, b)

# ------------------------------------------------------------------ foreste (alberi di Ambush)

func _foreste(celle: Array, rng: RandomNumberGenerator) -> void:
	if _mesh_alberi.is_empty():
		var mf := _mat_foglie("foglie")
		var mc := _mat_trama("corteccia", Color(0.9, 0.88, 0.85), 0.95)
		for f in 3:
			_mesh_alberi.append(_mesh_albero(f, mc, mf))
	var liste := [[], [], []]
	for c in Regole.NC:
		if celle[c]["t"] != "F" or _centrale.has(c) or _salta(c):
			continue
		var cc := centro(c)
		rng = _rng_c(c)
		var n := 6 if celle[c]["st"] == "N" else 3
		for k in n:
			var a := TAU * k / n + rng.randf_range(-0.4, 0.4)
			var r := 0.18 + rng.randf() * 0.3 if k > 0 else 0.0
			if celle[c]["st"] != "N":
				r = 0.42 + rng.randf() * 0.08
			var h := rng.randf_range(0.55, 0.8)
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(h, h, h))
			liste[rng.randi() % 3].append(Transform3D(b, cc + Vector3(cos(a) * r, 0, sin(a) * r)))
	for f in 3:
		if liste[f].is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _mesh_alberi[f]
		mm.instance_count = liste[f].size()
		for i in liste[f].size():
			mm.set_instance_transform(i, liste[f][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		_dest.add_child(mi)

func _trama(nome: String) -> Texture2D:
	if not _trame.has(nome):
		var p := DIR_TRAME + nome + ".png"
		_trame[nome] = load(p) if ResourceLoader.exists(p) else null
	return _trame[nome]

func _mat_trama(nome: String, tinta := Color.WHITE, ruvido := 0.92) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _trama(nome + "_c")
	m.albedo_color = tinta
	m.roughness = ruvido
	var n := _trama(nome + "_n")
	if n != null:
		m.normal_enabled = true
		m.normal_texture = n
		m.normal_scale = 0.8
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func _mat_foglie(nome: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _trama(nome)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.45
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.85
	m.albedo_color = Color(0.82, 0.9, 0.72)
	m.backlight_enabled = true
	m.backlight = Color(0.25, 0.32, 0.12)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m

## albero alto 1 (chioma larga circa 0.84): tronco e rami con corteccia, chioma di ciuffi (come in Ambush)
func _mesh_albero(forma: int, mat_c: Material, mat_f: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 700 + forma * 31
	var legno := SurfaceTool.new()
	legno.begin(Mesh.PRIMITIVE_TRIANGLES)
	var chioma_c := Vector3(rng.randf_range(-0.03, 0.03), [0.62, 0.66, 0.58][forma], rng.randf_range(-0.03, 0.03))
	var raggi: Vector3 = [Vector3(0.42, 0.34, 0.42), Vector3(0.36, 0.38, 0.36), Vector3(0.46, 0.3, 0.44)][forma]
	var cima_tronco := Vector3(chioma_c.x * 0.5, 0.5, chioma_c.z * 0.5)
	_ramo(legno, Vector3.ZERO, cima_tronco, 0.05, 0.03, 7)
	for k in 5:
		var a := TAU * k / 5.0 + rng.randf_range(-0.4, 0.4)
		var da := cima_tronco.lerp(Vector3.ZERO, rng.randf_range(0.05, 0.3))
		var verso := chioma_c + Vector3(cos(a) * raggi.x * 0.7, rng.randf_range(-0.05, 0.15), sin(a) * raggi.z * 0.7)
		_ramo(legno, da, verso, 0.022, 0.008, 5)
	var foglie := SurfaceTool.new()
	foglie.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 46:
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.7, 1), rng.randf_range(-1, 1)).normalized()
		var r := pow(rng.randf(), 0.35)
		var pos := chioma_c + Vector3(dir.x * raggi.x, dir.y * raggi.y, dir.z * raggi.z) * r
		var lato := rng.randf_range(0.24, 0.34)
		var quad := rng.randi() % 4
		var uv0 := Vector2((quad % 2) * 0.5, (quad / 2) * 0.5)
		for piano in 2:
			var asse_u := Vector3(cos(rng.randf() * TAU), 0, sin(rng.randf() * TAU)).normalized()
			var asse_v := asse_u.cross(Vector3(rng.randf_range(-0.6, 0.6), 1, rng.randf_range(-0.6, 0.6)).normalized()).normalized()
			if piano == 1:
				asse_v = Vector3(rng.randf_range(-0.3, 0.3), 0.0, rng.randf_range(-0.3, 0.3)) + asse_u.cross(Vector3.UP).normalized()
				asse_v = asse_v.normalized()
				asse_u = asse_u.rotated(asse_v, PI / 2.0)
			var vs := [pos - asse_u * lato / 2 - asse_v * lato / 2, pos + asse_u * lato / 2 - asse_v * lato / 2,
					pos + asse_u * lato / 2 + asse_v * lato / 2, pos - asse_u * lato / 2 + asse_v * lato / 2]
			var uvs := [uv0, uv0 + Vector2(0.5, 0), uv0 + Vector2(0.5, 0.5), uv0 + Vector2(0, 0.5)]
			for t in [[0, 1, 2], [0, 2, 3]]:
				for q in t:
					var vtx: Vector3 = vs[q]
					foglie.set_normal(((vtx - chioma_c) / raggi + Vector3(0, 0.35, 0)).normalized())
					foglie.set_uv(uvs[q])
					foglie.add_vertex(vtx)
	legno.generate_tangents()
	var mesh := legno.commit()
	mesh.surface_set_material(0, mat_c)
	foglie.commit(mesh)
	mesh.surface_set_material(1, mat_f)
	return mesh

func _ramo(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, lati: int) -> void:
	var asse := (b - a).normalized()
	var u := asse.cross(Vector3.FORWARD if absf(asse.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var v := asse.cross(u)
	var lung := a.distance_to(b)
	for i in lati:
		var a0 := TAU * i / lati
		var a1 := TAU * (i + 1) / lati
		var d0 := u * cos(a0) + v * sin(a0)
		var d1 := u * cos(a1) + v * sin(a1)
		var p00 := a + d0 * r0
		var p01 := a + d1 * r0
		var p10 := b + d0 * r1
		var p11 := b + d1 * r1
		var u0 := float(i) / lati
		var u1 := float(i + 1) / lati
		var verts := [[p00, d0, Vector2(u0, 0)], [p10, d0, Vector2(u0, -lung * 3.0)], [p11, d1, Vector2(u1, -lung * 3.0)],
				[p00, d0, Vector2(u0, 0)], [p11, d1, Vector2(u1, -lung * 3.0)], [p01, d1, Vector2(u1, 0)]]
		if (p10 - p00).cross(p11 - p00).dot(d0 + d1) > 0:
			verts = [verts[0], verts[2], verts[1], verts[3], verts[5], verts[4]]
		for vv in verts:
			st.set_normal(vv[1])
			st.set_uv(vv[2])
			st.add_vertex(vv[0])

## ciuffo d'erba alta / canne: tre piani incrociati
func _ciuffo() -> Mesh:
	if _mesh_ciuffo:
		return _mesh_ciuffo
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var a := PI * k / 3.0
		var u := Vector3(cos(a), 0, sin(a)) * 0.08
		var vs := [-u, u, u + Vector3(0, 0.2, 0), -u + Vector3(0, 0.2, 0)]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for t in [[0, 1, 2], [0, 2, 3]]:
			for q in t:
				st.set_normal(Vector3.UP)
				st.set_uv(uvs[q])
				st.add_vertex(vs[q])
	_mesh_ciuffo = st.commit()
	var m := _mat_foglie("erba")
	m.albedo_color = Color(0.62, 0.66, 0.4)
	_mesh_ciuffo.surface_set_material(0, m)
	return _mesh_ciuffo

# ------------------------------------------------------------------ acqua e palude

func _acque(celle: Array, rng: RandomNumberGenerator) -> void:
	if _mat_acqua == null:
		_mat_acqua = ShaderMaterial.new()
		_mat_acqua.shader = load("res://scripts/acqua3d.gdshader")
		_mat_acqua.set_shader_parameter("palude", 0.0)
		_mat_palude = ShaderMaterial.new()
		_mat_palude.shader = load("res://scripts/acqua3d.gdshader")
		_mat_palude.set_shader_parameter("palude", 1.0)
	for tipo in ["W", "S"]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 0
		var canne := []
		for c in Regole.NC:
			if celle[c]["t"] != tipo or _salta(c):
				continue
			n += 1
			var cc := centro(c) + Vector3(0, 0.025, 0)
			for i in 6:
				var a1 := deg_to_rad(60.0 * i)
				var a2 := deg_to_rad(60.0 * (i + 1))
				for v in [cc, cc + Vector3(cos(a2), 0, sin(a2)) * 0.985, cc + Vector3(cos(a1), 0, sin(a1)) * 0.985]:
					st.set_normal(Vector3.UP)
					st.set_uv(Vector2(v.x, v.z))
					st.add_vertex(v)
			if tipo == "S":
				rng = _rng_c(c)
				for k in 7:
					var a := rng.randf() * TAU
					var r := 0.15 + rng.randf() * 0.32
					var s := rng.randf_range(0.8, 1.5)
					canne.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 1.4, s)), cc + Vector3(cos(a) * r, 0, sin(a) * r)))
		if n == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = _mat_acqua if tipo == "W" else _mat_palude
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_dest.add_child(mi)
		if not canne.is_empty():
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = _ciuffo()
			mm.instance_count = canne.size()
			for i in canne.size():
				mm.set_instance_transform(i, canne[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			_dest.add_child(mmi)

# ------------------------------------------------------------------ territori: recinti e animali

const VICINI_PARI := [Vector2i(1, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1)]
const VICINI_DISPARI := [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(0, -1)]

## i sei vicini nello stesso ordine dei lati (lato i tra gli angoli i e i+1, angolo i a 60*i gradi)
static func vicino(c: int, lato: int) -> int:
	var x := c / 9
	var y := c % 9
	# angoli a 0, 60, 120... gradi (z verso il basso): lato 0 = in basso a destra, 1 = in basso, 2 = in basso a sinistra,
	# 3 = in alto a sinistra, 4 = in alto, 5 = in alto a destra
	var d: Vector2i
	var dispari := (x & 1) == 1
	match lato:
		0: d = Vector2i(1, 1) if dispari else Vector2i(1, 0)
		1: d = Vector2i(0, 1)
		2: d = Vector2i(-1, 1) if dispari else Vector2i(-1, 0)
		3: d = Vector2i(-1, 0) if dispari else Vector2i(-1, -1)
		4: d = Vector2i(0, -1)
		5: d = Vector2i(1, 0) if dispari else Vector2i(1, -1)
	var nx := x + d.x
	var ny := y + d.y
	if nx < 0 or nx >= 12 or ny < 0 or ny >= 9:
		return -1
	return nx * 9 + ny

func _territori(celle: Array, rng: RandomNumberGenerator) -> void:
	var visti := {}
	for c in Regole.NC:
		var an: String = celle[c]["a"]
		if an == "N" or visti.has(c):
			continue
		# gruppo di caselle collegate dello stesso animale
		var gruppo := [c]
		visti[c] = true
		var i := 0
		while i < gruppo.size():
			for l in 6:
				var v := vicino(gruppo[i], l)
				if v >= 0 and not visti.has(v) and celle[v]["a"] == an:
					visti[v] = true
					gruppo.append(v)
			i += 1
		_recinto(gruppo, an, celle)
		# l'animale sulla casella più centrale del gruppo, se possibile senza strutture
		var media := Vector3.ZERO
		for g in gruppo:
			media += centro(g)
		media /= gruppo.size()
		var meglio: int = gruppo[0]
		var dmin := INF
		for g in gruppo:
			var d := centro(g).distance_to(media) + (1.0 if celle[g]["st"] != "N" else 0.0)
			if d < dmin:
				dmin = d
				meglio = g
		_centrale[meglio] = true
		if _salta(meglio):
			continue
		var scena: PackedScene = load("res://assets/modelli/%s.glb" % ("orso_cammina" if an == "B" else "puma_cammina"))
		var n := scena.instantiate()
		var s := 0.72 if an == "B" else 0.7
		n.scale = Vector3(s, s, s)
		n.rotation.y = _rng_c(meglio).randf() * TAU
		var alt := 0.0
		n.position = centro(meglio) + Vector3(0, alt, 0)
		_dest.add_child(n)
		_morbido(n)
		# caselle del recinto dove può camminare (senza montagne né strutture)
		var giro := []
		for g in gruppo:
			if celle[g]["st"] == "N" and (celle[g]["t"] != "M" or g == meglio) and _salta(g) == _salta(meglio):
				giro.append(g)
		if not meglio in giro:
			giro.append(meglio)
		var ap: AnimationPlayer = null
		var aps := n.find_children("*", "AnimationPlayer", true, false)
		if not aps.is_empty():
			ap = aps[0]
			var nome_an: String = ap.get_animation_list()[0]
			ap.get_animation(nome_an).loop_mode = Animation.LOOP_LINEAR
			ap.play(nome_an)
			ap.seek(_rng_c(meglio).randf() * ap.current_animation_length, true)
			ap.pause()
		_animali.append({"n": n, "ap": ap, "celle": giro, "cella": meglio, "meta": n.position, "pausa": 0.5 + _rng_c(meglio).randf() * 2.0,
			"vel": 0.34 if an == "B" else 0.42, "rng": _rng_c(meglio + 500)})

func _recinto(gruppo: Array, an: String, celle: Array) -> void:
	var legno := StandardMaterial3D.new()
	legno.albedo_texture = _trama("corteccia_c")
	legno.albedo_color = Color(0.72, 0.36, 0.26) if an == "C" else Color(0.32, 0.27, 0.22)
	legno.roughness = 0.95
	legno.uv1_triplanar = true
	var pali := []
	var travi := []
	var dentro := {}
	for g in gruppo:
		dentro[g] = true
	for g in gruppo:
		if _salta(g):
			continue
		var cc := centro(g)
		for l in 6:
			var v := vicino(g, l)
			if v >= 0 and dentro.has(v):
				continue
			var a1 := deg_to_rad(60.0 * l)
			var a2 := deg_to_rad(60.0 * (l + 1))
			var p1 := cc + Vector3(cos(a1), 0, sin(a1)) * 0.9
			var p2 := cc + Vector3(cos(a2), 0, sin(a2)) * 0.9
			var tratti := 3
			for k in tratti + 1:
				pali.append(p1.lerp(p2, float(k) / tratti))
			if an == "B":
				# staccionata a tratti, come il bordo tratteggiato dell'orso
				for k in tratti:
					if k % 2 == 0:
						travi.append([p1.lerp(p2, float(k) / tratti), p1.lerp(p2, float(k + 1) / tratti)])
			else:
				travi.append([p1, p2])
	var mpali := MultiMesh.new()
	mpali.transform_format = MultiMesh.TRANSFORM_3D
	var palo := BoxMesh.new()
	palo.size = Vector3(0.045, 0.2, 0.045)
	palo.material = legno
	mpali.mesh = palo
	mpali.instance_count = pali.size()
	for i in pali.size():
		mpali.set_instance_transform(i, Transform3D(Basis.IDENTITY, pali[i] + Vector3(0, 0.1, 0)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mpali
	_dest.add_child(mi)
	var mtravi := MultiMesh.new()
	mtravi.transform_format = MultiMesh.TRANSFORM_3D
	var trave := BoxMesh.new()
	trave.size = Vector3(1.0, 0.025, 0.025)
	trave.material = legno
	mtravi.mesh = trave
	mtravi.instance_count = travi.size() * 2
	for i in travi.size():
		var a: Vector3 = travi[i][0]
		var b: Vector3 = travi[i][1]
		var dir := b - a
		var bas := Basis(Vector3.UP, atan2(-dir.z, dir.x)).scaled(Vector3(dir.length(), 1, 1))
		for h in 2:
			mtravi.set_instance_transform(i * 2 + h, Transform3D(bas, (a + b) / 2.0 + Vector3(0, 0.08 + 0.07 * h, 0)))
	var mt := MultiMeshInstance3D.new()
	mt.multimesh = mtravi
	_dest.add_child(mt)

# ------------------------------------------------------------------ strutture

func _strutture(celle: Array, rng: RandomNumberGenerator) -> void:
	var menhir: PackedScene = load("res://assets/modelli/menhir.glb")
	var capanna: PackedScene = load("res://assets/modelli/capanna_teschio.glb")
	for c in Regole.NC:
		var ce: Dictionary = celle[c]
		if ce["st"] == "N" or _salta(c):
			continue
		var n: Node3D
		if ce["st"] == "O":
			n = menhir.instantiate()
			n.scale = Vector3(1.45, 1.45, 1.45)
		else:
			n = capanna.instantiate()
			n.scale = Vector3(1.15, 1.15, 1.15)
		n.rotation.y = rng.randf() * TAU
		n.position = centro(c)
		_dest.add_child(n)
		_colora(n, ce["sc"])

## tinge il modello del colore della struttura (bianco, blu, verde o nero), luce morbida
func _colora(n: Node, sc: String) -> void:
	var tinte := {"W": Color(1.0, 0.98, 0.94), "B": Color(0.3, 0.5, 1.0), "G": Color(0.35, 0.9, 0.38), "D": Color(0.22, 0.22, 0.24)}
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i)
			if mat is BaseMaterial3D:
				var b: BaseMaterial3D = mat.duplicate()
				b.metallic = 0.0
				b.roughness = 0.85
				b.metallic_specular = 0.2
				b.albedo_color = tinte[sc]
				if sc == "W":
					# il bianco: si schiarisce la trama invece di tingerla
					b.emission_enabled = true
					b.emission = Color(0.18, 0.18, 0.17)
				mi.set_surface_override_material(i, b)
