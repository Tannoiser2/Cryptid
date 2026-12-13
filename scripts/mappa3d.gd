class_name Mappa3D
extends SubViewportContainer
## La mappa in 3D: tessere originali sul tavolo, pietre erette e capanne in rilievo, cubi e dischi dei
## cercatori, il segnaposto. I pezzi restano fermi con il loro orientamento (niente "cartonati" girati verso
## la camera). Luce morbida: niente bianchi bruciati.
## Mouse: trascina = sposta, tasto destro = ruota e inclina, rotella = zoom.
## iPad: un dito sposta, due dita zoom, rotazione (nel verso delle dita) e inclinazione.

signal cella_toccata(c: int)

const R := 1.0   # 1 unità = raggio di una casella

var S: Dictionary = {}
var escluse: Array = [0, 0]
var sbiadisci := 0.55
var evidenzia: Dictionary = {}
var selezionata := -1
var segnaposto := -1

var vp: SubViewport
var mondo: Node3D
var cam: Camera3D
var radice_tessere: Node3D
var radice_str: Node3D
var radice_pezzi: Node3D
var sopra: MeshInstance3D
var sel_mesh: MeshInstance3D
var pedina: Node3D
var mesh_capanna: Mesh
var mesh_pietra: Mesh
var mesh_disco: Mesh
var _chiave_mappa := ""
var rilievi := true
var trasparenza := 0.6       # caselle escluse dalla deduzione: 0 = come le altre, 1 = invisibili
var _mat_tessere_t: Array = []
var nodo_rilievi: Rilievi3D
var _chiave_pezzi := ""

var bersaglio := Vector3.ZERO
var yaw := 0.0
var pitch := deg_to_rad(52.0)
var dist := 17.0
var tocco := ToccoMappa.new()
var _trascina := false
var _ruota := false
var _premuto := Vector2.ZERO
var _mosso := false

func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	vp = SubViewport.new()
	vp.msaa_3d = Viewport.MSAA_4X
	vp.handle_input_locally = false
	add_child(vp)
	mondo = Node3D.new()
	vp.add_child(mondo)
	var amb := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("141711")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.76, 0.7)
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.4
	amb.environment = env
	mondo.add_child(amb)
	var sole := DirectionalLight3D.new()
	sole.light_energy = 0.5
	sole.light_color = Color(1.0, 0.96, 0.88)
	sole.rotation_degrees = Vector3(-58, -35, 0)
	sole.shadow_enabled = true
	sole.shadow_opacity = 0.55
	mondo.add_child(sole)
	cam = Camera3D.new()
	cam.fov = 42
	mondo.add_child(cam)
	# tavolo
	var tavolo := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	tavolo.mesh = pm
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color("2a2418")
	mt.roughness = 0.95
	tavolo.material_override = mt
	tavolo.position.y = -0.06
	mondo.add_child(tavolo)
	radice_tessere = Node3D.new()
	radice_str = Node3D.new()
	radice_pezzi = Node3D.new()
	nodo_rilievi = Rilievi3D.new()
	mondo.add_child(nodo_rilievi)
	mondo.add_child(radice_tessere)
	mondo.add_child(radice_str)
	mondo.add_child(radice_pezzi)
	sopra = MeshInstance3D.new()
	mondo.add_child(sopra)
	sel_mesh = MeshInstance3D.new()
	mondo.add_child(sel_mesh)
	pedina = _crea_pedina()
	mondo.add_child(pedina)
	mesh_capanna = load("res://assets/modelli/capanna.obj")
	mesh_pietra = load("res://assets/modelli/pietra.obj")
	mesh_disco = load("res://assets/modelli/disco.obj")
	_camera()

static func centro(c: int) -> Vector3:
	var p := Mappa2D.centro(c) / 100.0
	return Vector3(p.x - 9.25, 0.0, p.y - 8.2272)

func imposta(stato: Dictionary) -> void:
	S = stato
	aggiorna()

## caselle escluse dalla deduzione (diventano trasparenti)
func nascoste() -> Dictionary:
	var r := {}
	for c in 108:
		if Regole.m_ha(escluse, c):
			r[c] = true
	return r

## 0 = le escluse come le altre, 1 = invisibili (senza ricostruire nulla)
func imposta_trasparenza(t: float) -> void:
	trasparenza = clampf(t, 0.0, 1.0)
	var a := 1.0 - trasparenza
	for m in _mat_tessere_t:
		var col: Color = m.albedo_color
		col.a = a
		m.albedo_color = col
	for n in radice_tessere.get_children():
		if n.has_meta("esclusa"):
			n.visible = a > 0.02
	if nodo_rilievi:
		nodo_rilievi.imposta_trasparenza(trasparenza)

func imposta_rilievi(v: bool) -> void:
	rilievi = v
	_chiave_mappa = ""
	_chiave_pezzi = ""
	aggiorna()

func adatta() -> void:
	bersaglio = Vector3.ZERO
	yaw = 0.0
	pitch = deg_to_rad(52.0)
	dist = 17.0
	_camera()

func aggiorna() -> void:
	if S.is_empty() or mondo == null or not visible:
		return
	var ch := JSON.stringify(S["mappa"]) + str(rilievi) + str(escluse)
	if ch != _chiave_mappa:
		_chiave_mappa = ch
		_costruisci_mappa()
		_chiave_pezzi = ""
	var cp := str(S["pezzi"].size())
	if cp != _chiave_pezzi:
		_chiave_pezzi = cp
		_costruisci_pezzi()
	_costruisci_sopra()

func _costruisci_mappa() -> void:
	for n in radice_tessere.get_children():
		n.queue_free()
	for n in radice_str.get_children():
		n.queue_free()
	var mappa: Dictionary = S["mappa"]
	var dim := Vector2(9.5, 3.5 * 1.7320508)
	var nasc := nascoste()
	_mat_tessere_t = []
	for slot in (0 if rilievi else 6):
		# la tessera è fatta di esagoni: quelli esclusi stanno in una mesh a parte, trasparente
		for esclusa in [false, true]:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var o := Vector2(9.0 * (slot % 2), 3.0 * 1.7320508 * (slot / 2))
			var giro := bool(mappa["giro"][slot])
			var n := 0
			for c in 108:
				if (c % 9) / 3 * 2 + (c / 9) / 6 != slot or nasc.has(c) != esclusa:
					continue
				n += 1
				var p2 := Mappa2D.centro(c) / 100.0
				var cc := centro(c)
				var punti := [cc]
				var uvp := [p2]
				for i in 7:
					var a := deg_to_rad(60.0 * (i % 6))
					punti.append(cc + Vector3(cos(a), 0, sin(a)))
					uvp.append(p2 + Vector2(cos(a), sin(a)))
				for i in 6:
					for j in [0, i + 1, i + 2]:
						var uv: Vector2 = (uvp[j] - o) / dim
						if giro:
							uv = Vector2.ONE - uv
						st.set_normal(Vector3.UP)
						st.set_uv(uv)
						st.add_vertex(punti[j])
			if n == 0:
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = st.commit()
			var m := StandardMaterial3D.new()
			m.albedo_texture = load("res://assets/img/tessere/tessera_%d.webp" % int(mappa["ordine"][slot]))
			m.roughness = 0.95
			m.albedo_color = Color(0.86, 0.85, 0.82)
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			if esclusa:
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_mat_tessere_t.append(m)
				mi.set_meta("esclusa", true)
			mi.material_override = m
			radice_tessere.add_child(mi)
	imposta_trasparenza(trasparenza)
	if rilievi:
		nodo_rilievi.costruisci(S, nasc)
		return
	for n in nodo_rilievi.get_children():
		n.queue_free()
	var celle := Regole.celle(S)
	for c in 108:
		var ce: Dictionary = celle[c]
		if ce["st"] == "N":
			continue
		var mi := MeshInstance3D.new()
		var m := StandardMaterial3D.new()
		m.albedo_color = Dati.TINTA_STR[ce["sc"]].darkened(0.08) if ce["sc"] != "W" else Color(0.86, 0.85, 0.82)
		m.roughness = 0.6
		mi.material_override = m
		if ce["st"] == "T":
			mi.mesh = mesh_capanna
			mi.scale = Vector3(0.55, 0.62, 0.9)
			mi.position = centro(c) + Vector3(0, 0.2, 0)
		else:
			mi.mesh = mesh_pietra
			mi.scale = Vector3(0.62, 0.3, 0.62)
			mi.position = centro(c) + Vector3(0, 0.15, 0)
		radice_str.add_child(mi)
		if ce["sc"] == "D":
			var cont := MeshInstance3D.new()
			cont.mesh = mi.mesh
			var mc := StandardMaterial3D.new()
			mc.albedo_color = Color(0.9, 0.9, 0.9)
			mc.cull_mode = BaseMaterial3D.CULL_FRONT
			mc.grow = true
			mc.grow_amount = 0.025
			cont.material_override = mc
			cont.scale = mi.scale
			cont.position = mi.position
			radice_str.add_child(cont)

func _costruisci_pezzi() -> void:
	for n in radice_pezzi.get_children():
		n.queue_free()
	var nk := Regole.ncolori(S)
	var conta := {}
	for p in S["pezzi"]:
		var c := int(p["c"])
		var k := int(p["k"])
		var pos2 := Mappa2D.posto_pezzo(Vector2.ZERO, k, nk) / 100.0 * (1.15 if rilievi else 1.0)
		var base := centro(c) + Vector3(pos2.x, 0, pos2.y)
		if rilievi and Regole.celle(S)[c]["t"] == "M" and nodo_rilievi.montagne.has(c):
			base.y = nodo_rilievi.altezza_montagna(Vector2(pos2.x, pos2.y))
		var mi := MeshInstance3D.new()
		var m := StandardMaterial3D.new()
		m.albedo_color = Dati.COLORI[k]
		m.roughness = 0.55
		mi.material_override = m
		if p["cubo"]:
			var bm := BoxMesh.new()
			bm.size = Vector3(0.34, 0.34, 0.34)
			mi.mesh = bm
			mi.position = base + Vector3(0, 0.17, 0)
			mi.rotation.y = 0.2 * k
		else:
			mi.mesh = mesh_disco
			mi.scale = Vector3(0.5, 0.75, 0.5)
			mi.position = base + Vector3(0, 0.06, 0)
		radice_pezzi.add_child(mi)

func _costruisci_sopra() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for c in 108:
		var col := Color(0.04, 0.05, 0.03, sbiadisci)
		var h := 0.05
		if evidenzia.has(c):
			var e: Color = evidenzia[c]
			col = Color(e.r, e.g, e.b, 0.38)
			h = 0.055
		else:
			continue
		var cc := centro(c) + Vector3(0, h, 0)
		for i in 6:
			var a1 := deg_to_rad(60.0 * i)
			var a2 := deg_to_rad(60.0 * (i + 1))
			st.set_color(col)
			st.add_vertex(cc)
			st.set_color(col)
			st.add_vertex(cc + Vector3(cos(a2), 0, sin(a2)) * 0.96)
			st.set_color(col)
			st.add_vertex(cc + Vector3(cos(a1), 0, sin(a1)) * 0.96)
		n += 1
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.render_priority = 2
	m.no_depth_test = false
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	sopra.mesh = st.commit() if n > 0 else null
	sopra.material_override = m
	# selezione
	if selezionata >= 0:
		var s2 := SurfaceTool.new()
		s2.begin(Mesh.PRIMITIVE_TRIANGLES)
		var cc := centro(selezionata) + Vector3(0, 0.06, 0)
		for i in 6:
			var a1 := deg_to_rad(60.0 * i)
			var a2 := deg_to_rad(60.0 * (i + 1))
			var p1 := Vector3(cos(a1), 0, sin(a1))
			var p2 := Vector3(cos(a2), 0, sin(a2))
			for v in [cc + p1 * 0.86, cc + p2 * 0.86, cc + p2 * 0.98, cc + p1 * 0.86, cc + p2 * 0.98, cc + p1 * 0.98]:
				s2.set_color(Color("ffdc55"))
				s2.add_vertex(v)
		sel_mesh.mesh = s2.commit()
		sel_mesh.material_override = m
	else:
		sel_mesh.mesh = null
	pedina.visible = segnaposto >= 0
	if segnaposto >= 0:
		pedina.position = centro(segnaposto)

func _crea_pedina() -> Node3D:
	var n := Node3D.new()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("efe4c8")
	m.roughness = 0.5
	var corpo := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.1
	cm.bottom_radius = 0.24
	cm.height = 0.5
	corpo.mesh = cm
	corpo.position.y = 0.25
	corpo.material_override = m
	n.add_child(corpo)
	var testa := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.15
	sm.height = 0.3
	testa.mesh = sm
	testa.position.y = 0.6
	testa.material_override = m
	n.add_child(testa)
	n.visible = false
	return n

func _process(d: float) -> void:
	if pedina and pedina.visible:
		pedina.position.y = 0.05 + 0.06 * sin(Time.get_ticks_msec() / 300.0)

func _camera() -> void:
	if cam == null:
		return
	pitch = clampf(pitch, deg_to_rad(18), deg_to_rad(89))
	dist = clampf(dist, 4.0, 40.0)
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	cam.position = bersaglio + dir * dist
	cam.look_at(bersaglio, Vector3.UP)

func cella_in(p: Vector2) -> int:
	var sp := p * Vector2(vp.size) / size
	var o := cam.project_ray_origin(sp)
	var dd := cam.project_ray_normal(sp)
	if absf(dd.y) < 0.001:
		return -1
	var t := -o.y / dd.y
	var q := o + dd * t
	var meglio := -1
	var dmin := 0.95
	for c in 108:
		var d := Vector2(q.x, q.z).distance_to(Vector2(centro(c).x, centro(c).z))
		if d < dmin:
			dmin = d
			meglio = c
	return meglio

func _sposta(rel: Vector2) -> void:
	var k := dist / 900.0
	var destra := Vector3(cos(yaw), 0, -sin(yaw))
	var avanti := Vector3(-sin(yaw), 0, -cos(yaw))
	bersaglio += (-destra * rel.x + avanti * rel.y) * k * 1.4
	bersaglio.x = clampf(bersaglio.x, -12, 12)
	bersaglio.z = clampf(bersaglio.z, -11, 11)

func _gui_input(e: InputEvent) -> void:
	var g := tocco.evento(e)
	if not g.is_empty():
		if g["zoom"] != 1.0:
			dist /= g["zoom"]
		# le dita girano in senso orario: la mappa gira con loro
		if g["ruota"] != 0.0:
			yaw += g["ruota"]
		if g["dita"] >= 2:
			pitch += g["inclina"] * 0.006
		elif g["sposta"] != Vector2.ZERO:
			_sposta(g["sposta"])
		if g["clic"]:
			var c := cella_in(g["centro"])
			if c >= 0:
				cella_toccata.emit(c)
		_camera()
		accept_event()
		return
	if ToccoMappa.mouse_finto(e) or tocco.attivo():
		return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			dist /= 1.1
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			dist *= 1.1
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_trascina = true
				_premuto = e.position
				_mosso = false
			else:
				_trascina = false
				if not _mosso:
					var c := cella_in(e.position)
					if c >= 0:
						cella_toccata.emit(c)
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			_ruota = e.pressed
		_camera()
		accept_event()
	elif e is InputEventMouseMotion:
		if _trascina:
			if e.position.distance_to(_premuto) > 8.0:
				_mosso = true
			if _mosso:
				_sposta(e.relative)
		elif _ruota:
			yaw -= e.relative.x * 0.006
			pitch += e.relative.y * 0.005
		_camera()
	elif e is InputEventMagnifyGesture:
		dist /= e.factor
		_camera()
