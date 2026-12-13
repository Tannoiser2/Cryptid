class_name Mappa2D
extends Control
## La mappa vista dall'alto con le tessere originali: strutture, cubi, dischi, segnaposto, evidenziazioni.
## Mouse: trascina = sposta, rotella = zoom, tasto destro trascinato = ruota.
## Tocco: un dito sposta, due dita zoom e rotazione (nel verso delle dita).

signal cella_toccata(c: int)

const R := 100.0
const LARGH := 18.5 * R
const ALT := 9.5 * 1.7320508 * R

var S: Dictionary = {}
var tessere: Array = []
var escluse: Array = [0, 0]       # maschera caselle escluse da sbiadire
var sbiadisci := 0.55
var evidenzia: Dictionary = {}    # casella -> Color
var selezionata := -1
var segnaposto := -1
var mostra_coord := false
var lampeggio := {}               # casella -> tempo d'inizio (pezzo appena messo)

var zoom := 1.0
var offset := Vector2.ZERO
var rotazione := 0.0
var _adattata := false
var _trascina := false
var _ruota := false
var _premuto := Vector2.ZERO
var _mosso := false
var tocco := ToccoMappa.new()
var font: Font

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	for i in 6:
		tessere.append(load("res://assets/img/tessere/tessera_%d.webp" % (i + 1)))
	resized.connect(func(): adatta())

func imposta(stato: Dictionary) -> void:
	S = stato
	queue_redraw()

func adatta() -> void:
	if size.x < 10 or size.y < 10:
		return
	rotazione = 0.0
	zoom = minf(size.x / (LARGH + 60.0), size.y / (ALT + 60.0))
	offset = size / 2.0
	_adattata = true
	queue_redraw()

static func centro(c: int) -> Vector2:
	var x := c / 9
	var y := c % 9
	return Vector2(R + 1.5 * R * x, 1.7320508 * R * (y + 0.5 + 0.5 * (x & 1)))

func _trasf() -> Transform2D:
	var t := Transform2D(rotazione, Vector2(zoom, zoom), 0.0, offset)
	return t * Transform2D(0.0, -Vector2(LARGH, ALT) / 2.0)

func cella_in(p: Vector2) -> int:
	var b := _trasf().affine_inverse() * p
	var meglio := -1
	var dmin := R * 0.95
	for c in 108:
		var d := b.distance_to(centro(c))
		if d < dmin:
			dmin = d
			meglio = c
	return meglio

## punto dello schermo (coordinate del controllo) del centro della casella
func punto(c: int) -> Vector2:
	return _trasf() * centro(c)

static func esagono(cc: Vector2, r: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 6:
		var a := deg_to_rad(60.0 * i)
		p.append(cc + Vector2(cos(a), sin(a)) * r)
	return p

func _process(_d: float) -> void:
	if not lampeggio.is_empty() or selezionata >= 0 or segnaposto >= 0:
		queue_redraw()

func _draw() -> void:
	if not _adattata:
		adatta()
	draw_rect(Rect2(Vector2.ZERO, size), Color("10130d"))
	if S.is_empty():
		return
	draw_set_transform_matrix(_trasf())
	var mappa: Dictionary = S["mappa"]
	# tessere
	for slot in 6:
		var tex: Texture2D = tessere[int(mappa["ordine"][slot]) - 1]
		var o := Vector2(9.0 * R * (slot % 2), 3.0 * 1.7320508 * R * (slot / 2))
		var dim := Vector2(9.5 * R, 3.5 * 1.7320508 * R)
		if bool(mappa["giro"][slot]):
			draw_set_transform_matrix(_trasf() * Transform2D(PI, o + dim))
			draw_texture_rect(tex, Rect2(Vector2.ZERO, dim), false)
			draw_set_transform_matrix(_trasf())
		else:
			draw_texture_rect(tex, Rect2(o, dim), false)
	var t := Time.get_ticks_msec() / 1000.0
	# caselle escluse (sbiadite)
	for c in 108:
		if Regole.m_ha(escluse, c):
			draw_colored_polygon(esagono(centro(c), R * 0.97), Color(0.06, 0.07, 0.05, sbiadisci))
	# evidenziazioni
	for c in evidenzia:
		var col: Color = evidenzia[c]
		draw_colored_polygon(esagono(centro(c), R * 0.9), Color(col.r, col.g, col.b, 0.22 + 0.1 * sin(t * 4.0)))
		_bordo(centro(c), R * 0.9, col, 5.0)
	# strutture
	var celle := Regole.celle(S)
	for c in 108:
		var ce: Dictionary = celle[c]
		if ce["st"] != "N":
			_struttura(centro(c), ce["st"], ce["sc"])
	# pezzi
	var per_cella := {}
	for p in S["pezzi"]:
		var c := int(p["c"])
		if not per_cella.has(c):
			per_cella[c] = []
		per_cella[c].append(p)
	for c in per_cella:
		_pezzi(c, per_cella[c], t)
	if mostra_coord:
		for c in 108:
			_testo(centro(c) + Vector2(0, R * 0.62), Regole.nome_cella(c), 26, Color(1, 1, 1, 0.9))
	if segnaposto >= 0:
		_segnaposto(centro(segnaposto), t)
	if selezionata >= 0:
		var cc := centro(selezionata)
		var pts := esagono(cc, R * 0.94)
		pts.append(pts[0])
		draw_polyline(pts, Color(0, 0, 0, 0.7), 14.0, true)
		draw_polyline(pts, Color("ffdc55"), 8.0 + 2.0 * sin(t * 5.0), true)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _bordo(cc: Vector2, r: float, col: Color, w: float) -> void:
	var pts := esagono(cc, r)
	pts.append(pts[0])
	draw_polyline(pts, col, w, true)

func _testo(p: Vector2, s: String, dim: int, col: Color) -> void:
	if font == null:
		font = ThemeDB.fallback_font
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, dim).x
	draw_string_outline(font, p - Vector2(w / 2.0, -dim * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, dim, 6, Color(0, 0, 0, 0.85))
	draw_string(font, p - Vector2(w / 2.0, -dim * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, dim, col)

static func poligono_struttura(cc: Vector2, tipo: String, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	if tipo == "O":
		for i in 8:
			var a := deg_to_rad(22.5 + 45.0 * i)
			pts.append(cc + Vector2(cos(a), sin(a)) * r)
	else:
		for i in 3:
			var a := deg_to_rad(-90.0 + 120.0 * i)
			pts.append(cc + Vector2(cos(a), sin(a)) * r * 1.18 + Vector2(0, r * 0.18))
	return pts

func _struttura(cc: Vector2, tipo: String, col: String) -> void:
	var r := R * 0.36
	var ombra := poligono_struttura(cc + Vector2(5, 7), tipo, r)
	draw_colored_polygon(ombra, Color(0, 0, 0, 0.45))
	var pts := poligono_struttura(cc, tipo, r)
	draw_colored_polygon(pts, Dati.TINTA_STR[col])
	var b := pts.duplicate()
	b.append(pts[0])
	draw_polyline(b, Color.WHITE if col == "D" else Color(0.05, 0.05, 0.05), 5.0, true)

## posizioni dei pezzi attorno al centro: un posto per colore (fino a 5)
static func posto_pezzo(cc: Vector2, k: int, nk: int) -> Vector2:
	var a := -PI / 2.0 + TAU * k / maxf(nk, 1)
	return cc + Vector2(cos(a), sin(a)) * R * 0.52

func _pezzi(c: int, lista: Array, t: float) -> void:
	var cc := centro(c)
	var nk := Regole.ncolori(S)
	for p in lista:
		var k := int(p["k"])
		var pos := posto_pezzo(cc, k, nk)
		var col: Color = Dati.COLORI[k]
		var nuovo := float(lampeggio.get(int(p["n"]), -10.0))
		var scala := 1.0
		if t - nuovo < 0.6:
			scala = 1.0 + 0.6 * (1.0 - (t - nuovo) / 0.6)
		var s := R * 0.23 * scala
		if p["cubo"]:
			draw_rect(Rect2(pos - Vector2(s, s) + Vector2(4, 5), Vector2(s, s) * 2), Color(0, 0, 0, 0.5))
			draw_rect(Rect2(pos - Vector2(s, s), Vector2(s, s) * 2), col)
			draw_rect(Rect2(pos - Vector2(s, s), Vector2(s, s) * 2), Color(0.05, 0.05, 0.05), false, 4.0)
			draw_rect(Rect2(pos - Vector2(s, s) * 0.62, Vector2(s, s) * 0.5), col.lightened(0.35))
		else:
			draw_circle(pos + Vector2(4, 5), s * 1.08, Color(0, 0, 0, 0.5))
			draw_circle(pos, s * 1.08, col)
			draw_arc(pos, s * 1.08, 0, TAU, 32, Color(0.05, 0.05, 0.05), 4.0, true)
			draw_arc(pos, s * 0.6, PI * 1.1, PI * 1.6, 12, col.lightened(0.45), 4.0, true)
	for k in lampeggio:
		pass

func _segnaposto(cc: Vector2, t: float) -> void:
	var su := 6.0 * sin(t * 3.0)
	var base := cc + Vector2(0, -6 + su)
	draw_circle(base + Vector2(6, 40), 30, Color(0, 0, 0, 0.35))
	var corpo := PackedVector2Array([base + Vector2(-26, 34), base + Vector2(26, 34), base + Vector2(12, -8), base + Vector2(-12, -8)])
	draw_colored_polygon(corpo, Color("f1e7cf"))
	draw_circle(base + Vector2(0, -22), 18, Color("f1e7cf"))
	var b := corpo.duplicate()
	b.append(corpo[0])
	draw_polyline(b, Color(0.1, 0.1, 0.1), 4.0, true)
	draw_arc(base + Vector2(0, -22), 18, 0, TAU, 24, Color(0.1, 0.1, 0.1), 4.0, true)

# ------------------------------------------------------------------ input

func _gui_input(e: InputEvent) -> void:
	var g := tocco.evento(e)
	if not g.is_empty():
		if g["zoom"] != 1.0:
			_zoom_in(g["centro"], g["zoom"])
		if g["ruota"] != 0.0:
			_ruota_in(g["centro"], g["ruota"])
		if g["sposta"] != Vector2.ZERO:
			offset += g["sposta"]
		if g["clic"]:
			var c := cella_in(g["centro"])
			if c >= 0:
				cella_toccata.emit(c)
		queue_redraw()
		accept_event()
		return
	if ToccoMappa.mouse_finto(e) or tocco.attivo():
		return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			_zoom_in(e.position, 1.12)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			_zoom_in(e.position, 1.0 / 1.12)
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
		queue_redraw()
		accept_event()
	elif e is InputEventMouseMotion:
		if _trascina:
			if e.position.distance_to(_premuto) > 8.0:
				_mosso = true
			if _mosso:
				offset += e.relative
				queue_redraw()
		elif _ruota:
			_ruota_in(size / 2.0, e.relative.x * 0.006)
			queue_redraw()
	elif e is InputEventMagnifyGesture:
		_zoom_in(e.position, e.factor)
		queue_redraw()
	elif e is InputEventPanGesture:
		offset -= e.delta * 8.0
		queue_redraw()

func _zoom_in(p: Vector2, f: float) -> void:
	var nz := clampf(zoom * f, 0.15, 3.0)
	f = nz / zoom
	zoom = nz
	offset = p + (offset - p) * f

func _ruota_in(p: Vector2, a: float) -> void:
	rotazione += a
	offset = p + (offset - p).rotated(a)
