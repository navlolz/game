class_name TownArt
## The shops along the street: a late-80s / 90s strip of brick and tile fronts with lit signs, neon,
## posters in the windows and rooms you can look into. Pictures come from assets/town.webp
## (drawn by tools/town_art/make_town.js), so tile order here must match that file.

const ART := preload("res://assets/town.webp")
const SHADER := preload("res://shaders/shopfront.gdshader")
const IW := 682.0
const IH := 213.0
const SH := 128.0
const SIZE := 2048.0
const IDS := ["donut", "video", "arcade", "hardware", "market", "pizza", "photo", "barber", "records", "cinema",
	"wok", "laundry", "computer", "lanes", "marquee"]
enum { GUPPY, NEON, KARATE, VINYL, SLICE, SCORE, PRINTS, DOZEN, FARM, LEAGUE, WEB, OPEN }

## front: awning (striped canvas), metal (mansard roof), flat (sign band with neon), theatre (marquee)
const SHOPS := {
	"donut": {"trim": "ff7fa3", "tile": "fff1e0", "front": "awning", "neon": "ff5a9a", "post": [DOZEN, OPEN, DOZEN], "prop": "bench"},
	"video": {"trim": "1c2fb0", "tile": "20307a", "front": "flat", "neon": "ffd21a", "neon2": "ff3f7a", "post": [GUPPY, NEON, KARATE, GUPPY], "prop": "drop"},
	"arcade": {"trim": "2a1050", "tile": "1a0c38", "front": "flat", "neon": "1cd8ff", "neon2": "ff2fb8", "post": [SCORE, NEON, SCORE], "prop": "gumball"},
	"hardware": {"trim": "8a1812", "tile": "5a3a24", "front": "metal", "neon": "ffb03a", "post": [OPEN], "prop": "barrow"},
	"market": {"trim": "2f8f3f", "tile": "e8efd8", "front": "awning", "neon": "5aff7a", "post": [FARM, FARM, OPEN], "prop": "crates"},
	"pizza": {"trim": "c81e14", "tile": "f4ead2", "front": "awning", "neon": "ff3a2a", "post": [SLICE, OPEN, SLICE], "prop": "tables"},
	"photo": {"trim": "f2b81a", "tile": "e8402a", "front": "metal", "neon": "ffc81a", "post": [PRINTS, PRINTS], "prop": "news"},
	"barber": {"trim": "1a2a5a", "tile": "f2efe4", "front": "awning", "neon": "ff4a4a", "post": [OPEN], "prop": "pole"},
	"records": {"trim": "7a1a3a", "tile": "ec6a1c", "front": "flat", "neon": "ff8a1c", "neon2": "ffd24a", "post": [VINYL, NEON, VINYL], "prop": "bench"},
	"cinema": {"trim": "8a0f20", "tile": "c8a24a", "front": "theatre", "neon": "ffb21a", "neon2": "ff2f4a", "post": [GUPPY, KARATE, NEON, GUPPY], "prop": ""},
	"wok": {"trim": "8a100c", "tile": "2a1410", "front": "metal", "neon": "ffb21a", "post": [OPEN], "prop": "lions"},
	"laundry": {"trim": "2aa8c8", "tile": "d8f2f6", "front": "flat", "neon": "3ad8ff", "neon2": "ff7a2a", "post": [OPEN], "prop": "gumball"},
	"computer": {"trim": "0f4a48", "tile": "c8c2b4", "front": "flat", "neon": "2aff9a", "post": [WEB, SCORE, WEB], "prop": "phone"},
	"lanes": {"trim": "3a1a6a", "tile": "141c5a", "front": "flat", "neon": "ff3fc0", "neon2": "1cb8ff", "post": [LEAGUE, OPEN, LEAGUE], "prop": "pin"},
}

static var _mat: ShaderMaterial
static var _neon := {}

static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
		_mat.set_shader_parameter("art", ART)
	return _mat

static func neon(col: Color) -> StandardMaterial3D:
	var k := col.to_html(false)
	if not _neon.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = col.lerp(Color.WHITE, 0.25)
		m.emission_enabled = true
		m.emission = col
		m.roughness = 0.3
		_neon[k] = m
		Mk.glowing(m)
	return _neon[k]

## Signs and shop rooms glow once it gets dark.
static func set_dark(dark: bool) -> void:
	material().set_shader_parameter("night", 1.0 if dark else 0.0)
	for k in _neon:
		_neon[k].emission_energy_multiplier = (1.9 if dark else 0.7) * Mk.glow

static func sign_rect(id: String) -> Rect2:
	var i := IDS.find(id)
	return Rect2((i % 3 * IW + 1.0) / SIZE, (IH * 5.0 + i / 3 * SH + 1.0) / SIZE, (IW - 2.0) / SIZE, (SH - 2.0) / SIZE)

static func poster_rect(i: int) -> Rect2:
	return Rect2((i * 170.0 + 1.0) / SIZE, (IH * 5.0 + SH * 5.0 + 1.0) / SIZE, 168.0 / SIZE, 254.0 / SIZE)

## Upright picture facing +z. kind goes in the vertex colour's alpha (see the shader).
static func _pic(g: Pen, x: float, y: float, z: float, w: float, h: float, uv: Rect2, kind: float) -> void:
	g.quad(Vector3(x - w * 0.5, y - h * 0.5, z), Vector3(x + w * 0.5, y - h * 0.5, z), Vector3(x + w * 0.5, y + h * 0.5, z),
		Vector3(x - w * 0.5, y + h * 0.5, z), Vector3(0, 0, 1), Color(1, 1, 1, kind), uv)

## One pane of see-into-the-shop glass from (x0, y0) to (x1, y1), measured from the middle of the shop.
static func _pane(parent: Node3D, cx: float, x0: float, x1: float, y0: float, y1: float, z: float, room: int, hw: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in [[x0, y0], [x1, y1], [x1, y0], [x0, y0], [x0, y1], [x1, y1]]:
		st.set_normal(Vector3(0, 0, 1))
		st.set_color(Color(1, 1, 1, 0.5))
		st.set_uv(Vector2(q[0], q[1]))
		st.set_uv2(Vector2(room, hw))
		st.add_vertex(Vector3(cx + q[0], q[1], z))
	var mi := Mk._mi(st.commit(), material(), Vector3.ZERO, parent)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func build(at: Node3D, x0: float, x1: float, id: String, facade: Material, h: float, paving: Material) -> void:
	var s: Dictionary = SHOPS[id]
	var g := Node3D.new()
	at.add_child(g)
	var w := x1 - x0
	var cx := (x0 + x1) * 0.5
	var fz := 6.1
	var trim := Color(String(s.trim))
	var tile := Color(String(s.tile))
	var alu := Color(0.62, 0.63, 0.65)
	var dark := Color(0.09, 0.09, 0.1)
	Mk.box(g, Vector3(w, h, 12.0), facade, Vector3(cx, h * 0.5, 0.1))
	Mk.collider(g, Vector3(w, h, 12.0), Vector3(cx, h * 0.5, 0.1))
	Mk.box(g, Vector3(w + 0.5, 0.2, 0.95), paving, Vector3(cx, -0.0845, fz + 0.45))        # paved up to the front, 0.5 cm below the sidewalk
	var p := Pen.new()            # everything painted or metal, one mesh
	var a := Pen.new()            # everything printed or lit
	# parapet with a stepped coping
	p.box(Vector3(w + 0.12, 0.14, 0.46), Vector3(cx, h + 0.07, fz - 0.1), Color(0.66, 0.64, 0.6), 0.03)
	p.box(Vector3(w + 0.02, 0.1, 0.1), Vector3(cx, h - 0.18, fz + 0.04), Color(0.58, 0.56, 0.52), 0.02)
	if h > 5.5:
		var nw := maxi(2, int(w / 2.2))
		for k in range(nw):
			_sash(p, x0 + (k + 0.5) * w / nw, 5.35, fz, trim, k)
		if h > 6.0:                 # dentil moulding under the coping of the tall ones
			for k in range(int(w / 0.34)):
				p.box(Vector3(0.14, 0.12, 0.1), Vector3(x0 + 0.17 + k * w / int(w / 0.34), h - 0.32, fz + 0.04), Color(0.62, 0.59, 0.54), 0.01)
	# shopfront: tiled piers and stall riser, the entrance off-centre, glass between
	var hw := w * 0.5 - 0.55
	var top := 2.72
	for sx in [-1.0, 1.0]:
		p.box(Vector3(0.5, 3.05, 0.16), Vector3(cx + sx * (w * 0.5 - 0.27), 1.525, fz + 0.06), tile, 0.015)
		p.box(Vector3(0.54, 0.22, 0.2), Vector3(cx + sx * (w * 0.5 - 0.27), 0.11, fz + 0.06), trim.darkened(0.25), 0.015)
		for k in range(5):
			p.box(Vector3(0.51, 0.012, 0.166), Vector3(cx + sx * (w * 0.5 - 0.27), 0.55 + k * 0.5, fz + 0.06), tile.darkened(0.3))
	var dx := cx + hw * (0.45 if hash(id) % 2 == 0 else -0.45)
	var dw := 1.7 if id in ["market", "cinema", "lanes"] else 1.0
	var room := IDS.find(id)
	for seg in [[cx - hw, dx - dw * 0.5 - 0.1], [dx + dw * 0.5 + 0.1, cx + hw]]:
		var sw: float = seg[1] - seg[0]
		var mx: float = (seg[0] + seg[1]) * 0.5
		p.box(Vector3(sw, 0.5, 0.1), Vector3(mx, 0.25, fz + 0.04), tile, 0.0)
		for k in range(1, int(sw / 0.25)):
			p.box(Vector3(0.012, 0.5, 0.104), Vector3(seg[0] + k * sw / int(sw / 0.25), 0.25, fz + 0.04), tile.darkened(0.3))
		p.box(Vector3(sw, 0.012, 0.106), Vector3(mx, 0.25, fz + 0.04), tile.darkened(0.3))
		p.box(Vector3(sw + 0.04, 0.05, 0.18), Vector3(mx, 0.52, fz + 0.06), alu, 0.01)
		_pane(g, cx, seg[0] - cx, seg[1] - cx, 0.54, top, fz + 0.02, room, w * 0.5)
		var np := maxi(1, int(round(sw / 1.9)))
		for k in range(np + 1):
			p.box(Vector3(0.06, top - 0.5, 0.1), Vector3(clampf(seg[0] + k * sw / np, seg[0] + 0.03, seg[1] - 0.03), 0.52 + (top - 0.5) * 0.5, fz + 0.05), alu, 0.008)
		p.box(Vector3(sw, 0.05, 0.09), Vector3(mx, 2.2, fz + 0.048), alu, 0.008)
		# posters taped inside the glass, low in the corner of each pane
		var po: Array = s.post
		for k in range(np):
			if (k + int(mx * 3.0)) % 4 == 3 and np > 2:
				continue
			var px: float = seg[0] + (k + 0.5) * sw / np - (sw / np * 0.5 - 0.42)
			_pic(a, px, 1.0, fz + 0.034, 0.56, 0.84, poster_rect(po[(k + (0 if seg[0] < dx else 2)) % po.size()]), 1.0)
	_door(g, p, dx, dw, top, fz, cx, room, w * 0.5, alu)
	p.box(Vector3(hw * 2.0, 0.08, 0.12), Vector3(cx, top + 0.02, fz + 0.05), alu, 0.01)
	p.box(Vector3(hw * 2.0 + 0.02, 0.3, 0.1), Vector3(cx, top + 0.2, fz + 0.03), trim.darkened(0.2))
	var glow := Color(String(s.neon))
	var glow2 := Color(String(s.get("neon2", s.neon)))
	# glowing OPEN sign in the window by the door
	var side := -1.0 if dx > cx else 1.0
	_neon_open(g, dx + side * (dw * 0.5 + 0.85), 1.92, fz + 0.045, glow2)
	# sign box above
	var sw2 := minf(w - 1.0, 6.6)
	var shh := sw2 * SH / IW
	var sy := 3.02 + shh * 0.5 + (0.62 if s.front == "awning" else 0.25)
	if s.front != "theatre":
		p.box(Vector3(sw2 + 0.14, shh + 0.14, 0.2), Vector3(cx, sy, fz + 0.1), dark, 0.03)
		_pic(a, cx, sy, fz + 0.204, sw2, shh, sign_rect(id), 0.75)
	match String(s.front):
		"awning": _awning(p, cx, w, fz, trim)
		"metal": _mansard(p, cx, w, fz, trim)
		"flat": _neon_bands(g, p, cx, w, fz, sy, shh, sw2, glow, glow2, trim)
		"theatre": _theatre(g, p, a, cx, w, fz, h, glow, glow2, trim)
	_prop(g, p, a, String(s.prop), cx, dx, hw, fz, trim)
	# roof: air conditioner, vent pipes
	p.box(Vector3(1.4, 0.8, 1.0), Vector3(cx + 1.0, h + 0.4, -2.0), Color(0.7, 0.7, 0.72), 0.03)
	for k in range(5):
		p.box(Vector3(1.2, 0.03, 0.02), Vector3(cx + 1.0, h + 0.18 + k * 0.1, -1.49), Color(0.4, 0.4, 0.42))
	p.commit(g, Pen.mat(0.55))
	a.commit(g, material()).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Upstairs sash window with a sill, a painted lintel and a half-drawn blind.
static func _sash(p: Pen, x: float, y: float, fz: float, trim: Color, k: int) -> void:
	p.box(Vector3(1.16, 1.5, 0.06), Vector3(x, y, fz + 0.02), Color(0.86, 0.83, 0.76), 0.01)
	p.box(Vector3(0.98, 1.32, 0.02), Vector3(x, y, fz + 0.045), Color(0.1, 0.13, 0.18))
	var bl := 0.25 + 0.2 * (k * 7 % 4)
	p.box(Vector3(0.94, bl, 0.012), Vector3(x, y + 0.65 - bl * 0.5, fz + 0.056), Color(0.8, 0.75, 0.62))
	p.box(Vector3(0.98, 0.05, 0.04), Vector3(x, y, fz + 0.06), Color(0.86, 0.83, 0.76))
	p.box(Vector3(0.04, 1.32, 0.03), Vector3(x, y, fz + 0.062), Color(0.86, 0.83, 0.76))
	p.box(Vector3(1.34, 0.1, 0.2), Vector3(x, y - 0.8, fz + 0.08), Color(0.7, 0.67, 0.62), 0.015)
	p.box(Vector3(1.34, 0.2, 0.12), Vector3(x, y + 0.85, fz + 0.05), trim.lerp(Color(0.7, 0.67, 0.62), 0.6), 0.015)

static func _door(g: Node3D, p: Pen, x: float, dw: float, top: float, fz: float, cx: float, room: int, hw: float, alu: Color) -> void:
	for sx in [-1.0, 1.0]:
		p.box(Vector3(0.1, top, 0.14), Vector3(x + sx * (dw * 0.5 + 0.05), top * 0.5, fz + 0.05), alu, 0.01)
	p.box(Vector3(dw, 0.07, 0.12), Vector3(x, 2.2, fz + 0.04), alu, 0.01)
	_pane(g, cx, x - cx - dw * 0.5, x - cx + dw * 0.5, 0.0, top, fz + 0.015, room, hw)
	var n := 2 if dw > 1.3 else 1
	for k in range(n):
		var w1 := dw / n
		var mx := x - dw * 0.5 + (k + 0.5) * w1
		for sx in [-1.0, 1.0]:
			p.box(Vector3(0.07, 2.16, 0.05), Vector3(mx + sx * (w1 * 0.5 - 0.035), 1.08, fz + 0.045), alu, 0.008)
		p.box(Vector3(w1 - 0.14, 0.26, 0.05), Vector3(mx, 0.13, fz + 0.045), alu, 0.008)
		p.box(Vector3(w1 - 0.14, 0.08, 0.05), Vector3(mx, 2.12, fz + 0.045), alu, 0.008)
		p.box(Vector3(w1 - 0.14, 0.05, 0.03), Vector3(mx, 1.05, fz + 0.085), Color(0.8, 0.81, 0.83), 0.01)      # push bar
	p.box(Vector3(dw + 0.3, 0.012, 0.8), Vector3(x, 0.02, fz + 0.5), Color(0.16, 0.13, 0.12))       # doormat

## Striped canvas awning on a frame: rounded front edge and a scalloped valance.
static func _awning(p: Pen, cx: float, w: float, fz: float, trim: Color) -> void:
	var n := int(w / 0.42)
	var sw := w / n
	for k in range(n):
		var c := trim if k % 2 == 0 else Color(0.96, 0.94, 0.88)
		var x := cx - w * 0.5 + (k + 0.5) * sw
		var pts := [Vector3(0, 3.55, fz + 0.09), Vector3(0, 3.3, fz + 0.75), Vector3(0, 3.1, fz + 1.12), Vector3(0, 2.98, fz + 1.2), Vector3(0, 2.8, fz + 1.21)]
		for j in range(4):
			var u: Vector3 = pts[j]
			var v: Vector3 = pts[j + 1]
			var nn := Vector3(0, u.z - v.z, 0).normalized() if u.z == v.z else Vector3(0, v.z - u.z, u.y - v.y).normalized()
			var a := Vector3(x - sw * 0.5, 0, 0)
			var b := Vector3(x + sw * 0.5, 0, 0)
			p.quad(a + v, b + v, b + u, a + u, nn, c)
			p.quad(a + v - nn * 0.006, b + v - nn * 0.006, b + u - nn * 0.006, a + u - nn * 0.006, -nn, c.darkened(0.35))
		for q in range(6):       # scallop
			var a0 := PI * q / 6.0
			var a1 := PI * (q + 1) / 6.0
			for s in [1.0, -1.0]:
				p.tri([Vector3(x, 2.8, fz + 1.21 + s * 0.003), Vector3(0, 0, s)], [Vector3(x + cos(a0) * sw * 0.5, 2.8 - sin(a0) * 0.1, fz + 1.21 + s * 0.003), Vector3(0, 0, s)],
					[Vector3(x + cos(a1) * sw * 0.5, 2.8 - sin(a1) * 0.1, fz + 1.21 + s * 0.003), Vector3(0, 0, s)], c)

## Sloping standing-seam metal roof over the pavement, like every 80s strip mall.
static func _mansard(p: Pen, cx: float, w: float, fz: float, trim: Color) -> void:
	var y0 := 2.86
	var y1 := 3.18
	var z0 := fz + 1.0
	var nn := Vector3(0, 0.95, 0.32).normalized()
	p.quad(Vector3(cx - w * 0.5, y0, z0), Vector3(cx + w * 0.5, y0, z0), Vector3(cx + w * 0.5, y1, fz + 0.09), Vector3(cx - w * 0.5, y1, fz + 0.09), nn, trim)
	p.quad(Vector3(cx - w * 0.5, y0 - 0.01, z0), Vector3(cx + w * 0.5, y0 - 0.01, z0), Vector3(cx + w * 0.5, y0 - 0.01, fz + 0.09), Vector3(cx - w * 0.5, y0 - 0.01, fz + 0.09), Vector3.DOWN, Color(0.75, 0.72, 0.66))
	for sx in [-1.0, 1.0]:
		var x: float = cx + sx * w * 0.5
		p.tri([Vector3(x, y0, z0), Vector3(sx, 0, 0)], [Vector3(x, y0, fz + 0.09), Vector3(sx, 0, 0)], [Vector3(x, y1, fz + 0.09), Vector3(sx, 0, 0)], trim.darkened(0.2))
	var n := int(w / 0.4)
	for k in range(n + 1):
		var x := cx - w * 0.5 + 0.02 + k * (w - 0.04) / n
		p.tube([Vector3(x, y0 + 0.01, z0), Vector3(x, y1 + 0.01, fz + 0.1)], 0.016, trim.lightened(0.1), 4)
	p.box(Vector3(w + 0.02, 0.16, 0.05), Vector3(cx, y0 - 0.02, z0 + 0.02), trim.darkened(0.3), 0.01)

## Flat canopy with neon tubes running along it and a glowing outline round the sign.
static func _neon_bands(g: Node3D, p: Pen, cx: float, w: float, fz: float, sy: float, shh: float, sw: float, c1: Color, c2: Color, trim: Color) -> void:
	p.box(Vector3(w, 0.24, 0.95), Vector3(cx, 2.98, fz + 0.56), trim, 0.03)
	p.box(Vector3(w - 0.3, 0.012, 0.7), Vector3(cx, 2.853, fz + 0.55), Color(0.92, 0.9, 0.84))
	var one := Pen.new()
	var two := Pen.new()
	one.tube([Vector3(cx - w * 0.5 + 0.05, 3.04, fz + 1.06), Vector3(cx + w * 0.5 - 0.05, 3.04, fz + 1.06)], 0.02, Color.WHITE, 6)
	two.tube([Vector3(cx - w * 0.5 + 0.05, 2.94, fz + 1.06), Vector3(cx + w * 0.5 - 0.05, 2.94, fz + 1.06)], 0.02, Color.WHITE, 6)
	var hx := sw * 0.5 + 0.14
	var hy := shh * 0.5 + 0.14
	var z := fz + 0.18
	var ring := []
	for q in [[1, 1], [-1, 1], [-1, -1], [1, -1]]:
		for k in range(5):
			var a := atan2(q[1], q[0]) - PI * 0.25 + PI * 0.125 * k
			ring.append(Vector3(cx + q[0] * (hx - 0.1) + cos(a) * 0.1, sy + q[1] * (hy - 0.1) + sin(a) * 0.1, z))
	ring.append(ring[0])
	one.tube(ring, 0.018, Color.WHITE, 6)
	for e in [[one, c1], [two, c2]]:
		e[0].commit(g, neon(e[1])).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Picture house: a wedge marquee with the film on both faces, rows of bulbs and a tall upright sign.
static func _theatre(g: Node3D, p: Pen, a: Pen, cx: float, w: float, fz: float, h: float, c1: Color, c2: Color, trim: Color) -> void:
	var mw := minf(w - 1.6, 7.2)
	var z := fz + 1.5
	var bulbs := Pen.new()
	p.box(Vector3(mw, 1.35, 1.4), Vector3(cx, 3.62, fz + 0.78), trim, 0.04)
	p.box(Vector3(mw + 0.16, 0.12, 1.56), Vector3(cx, 4.33, fz + 0.8), Color(0.85, 0.65, 0.25), 0.03)
	p.box(Vector3(mw + 0.16, 0.12, 1.56), Vector3(cx, 2.93, fz + 0.8), Color(0.85, 0.65, 0.25), 0.03)
	_pic(a, cx, 3.63, z - 0.014, mw - 0.3, (mw - 0.3) * SH / IW * 0.9, sign_rect("marquee"), 0.75)
	var n := int(mw / 0.24)
	for k in range(n + 1):
		for y in [4.33, 2.93]:
			var x := cx - mw * 0.5 + k * mw / n
			bulbs.box(Vector3(0.06, 0.06, 0.06), Vector3(x, y, z + 0.1), Color.WHITE, 0.025)
	for k in range(int(mw / 0.7)):         # lamps under the canopy
		bulbs.box(Vector3(0.12, 0.02, 0.12), Vector3(cx - mw * 0.5 + 0.35 + k * 0.7, 2.86, fz + 0.8), Color.WHITE)
	bulbs.commit(g, neon(c1)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sw := minf(w - 2.4, 6.4)
	var sh := sw * SH / IW
	p.box(Vector3(sw + 0.16, sh + 0.16, 0.2), Vector3(cx, 5.3, fz + 0.12), Color(0.1, 0.05, 0.06), 0.03)
	_pic(a, cx, 5.3, fz + 0.224, sw, sh, sign_rect("cinema"), 0.75)
	var tubes := Pen.new()
	for sx in [-1.0, 1.0]:                 # art-deco fins climbing past the roof
		for k in range(3):
			var fx: float = cx + sx * (sw * 0.5 + 0.35 + k * 0.3)
			var fh := 1.9 - k * 0.45
			p.box(Vector3(0.14, h - 4.3 + fh * 0.4, 0.3), Vector3(fx, 4.3 + (h - 4.3 + fh * 0.4) * 0.5, fz + 0.12), Color(0.9, 0.78, 0.5), 0.03)
			tubes.tube([Vector3(fx, 4.45, fz + 0.29), Vector3(fx, h + fh * 0.4 - 0.1, fz + 0.29)], 0.02, Color.WHITE, 6)
	tubes.commit(g, neon(c2)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## "OPEN" bent out of neon tube with a ring round it.
static func _neon_open(g: Node3D, x: float, y: float, z: float, col: Color) -> void:
	var t := Pen.new()
	var s := 0.09
	var strokes := []
	var o := []
	for k in range(13):
		o.append(Vector2(-3.4 + 0.62 * cos(TAU * k / 12.0), sin(TAU * k / 12.0)))
	strokes.append(o)
	strokes.append([Vector2(-2.0, -1), Vector2(-2.0, 1), Vector2(-1.1, 0.95), Vector2(-0.8, 0.5), Vector2(-1.1, 0.05), Vector2(-2.0, 0)])
	strokes.append([Vector2(1.3, 1), Vector2(0.2, 1), Vector2(0.2, -1), Vector2(1.3, -1)])
	strokes.append([Vector2(0.2, 0), Vector2(1.1, 0)])
	strokes.append([Vector2(2.2, -1), Vector2(2.2, 1), Vector2(3.5, -1), Vector2(3.5, 1)])
	for st in strokes:
		t.tube(st.map(func(q): return Vector3(x + q.x * s, y + q.y * s, z)), 0.014, Color.WHITE, 6)
	t.commit(g, neon(Color(1.0, 0.16, 0.12))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var back := Pen.new()
	back.box(Vector3(0.98, 0.46, 0.012), Vector3(x, y, z - 0.012), Color(0.03, 0.03, 0.04), 0.004)
	back.commit(g, Pen.mat(0.55))
	var r := Pen.new()
	var ring := []
	for k in range(25):
		ring.append(Vector3(x + cos(TAU * k / 24.0) * 0.46, y + sin(TAU * k / 24.0) * 0.2, z))
	r.tube(ring, 0.008, Color.WHITE, 5)
	r.commit(g, neon(col)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Something on the pavement in front of each shop, close to the wall so people can still walk past.
static func _prop(g: Node3D, p: Pen, a: Pen, kind: String, cx: float, dx: float, hw: float, fz: float, trim: Color) -> void:
	var x := cx - hw * 0.62 if dx > cx else cx + hw * 0.62
	var y := 0.015
	var z := fz + 0.42
	var steel := Color(0.62, 0.64, 0.66)
	var wood := Color(0.45, 0.28, 0.15)
	match kind:
		"bench":
			for k in range(3):
				p.box(Vector3(1.5, 0.04, 0.11), Vector3(x, y + 0.46, z - 0.1 + k * 0.13), wood, 0.01)
				p.box(Vector3(1.5, 0.1, 0.03), Vector3(x, y + 0.6 + k * 0.13, z - 0.2), wood, 0.01)
			for sx in [-0.62, 0.62]:
				p.box(Vector3(0.05, 0.46, 0.4), Vector3(x + sx, y + 0.23, z), Color(0.12, 0.14, 0.13), 0.01)
				p.box(Vector3(0.05, 0.5, 0.04), Vector3(x + sx, y + 0.68, z - 0.225), Color(0.12, 0.14, 0.13), 0.01)
		"drop":        # after-hours tape return
			p.box(Vector3(0.7, 1.15, 0.55), Vector3(x, y + 0.6, z), Color(0.11, 0.18, 0.6), 0.05)
			p.box(Vector3(0.5, 0.1, 0.02), Vector3(x, y + 0.98, z + 0.28), Color(0.05, 0.05, 0.06), 0.0)
			p.box(Vector3(0.56, 0.05, 0.05), Vector3(x, y + 1.05, z + 0.29), steel, 0.01)
			p.box(Vector3(0.6, 0.3, 0.01), Vector3(x, y + 0.62, z + 0.28), Color(1, 0.82, 0.1))
			_pic(a, x, y + 0.62, z + 0.292, 0.56, 0.105, sign_rect("video"), 1.0)
		"gumball":
			for k in range(3):
				p.at = Transform3D(Basis.IDENTITY, Vector3(x + (k - 1) * 0.36, y, z))
				var c: Color = [Color(0.8, 0.08, 0.06), Color(0.95, 0.7, 0.05), Color(0.1, 0.35, 0.75)][k]
				p.lathe([[0.0, 0.0], [0.15, 0.0], [0.14, 0.04], [0.03, 0.07], [0.03, 0.55], [0.12, 0.6], [0.13, 0.84], [0.0, 0.86]], c, 14)
				p.lathe([[0.1, 0.86], [0.15, 0.95], [0.155, 1.03], [0.12, 1.13], [0.0, 1.15]], [Color(0.95, 0.5, 0.6), Color(0.6, 0.85, 0.9), Color(0.95, 0.9, 0.5)][k], 14)
				p.lathe([[0.125, 1.12], [0.12, 1.17], [0.0, 1.2]], c, 14)
				p.box(Vector3(0.07, 0.07, 0.02), Vector3(0, 0.72, 0.13), steel, 0.01)
			p.at = Transform3D.IDENTITY
		"barrow", "crates":
			for k in range(3):
				var bx := x + (k - 1) * 0.62
				for j in range(3):
					p.box(Vector3(0.56, 0.07, 0.02), Vector3(bx, y + 0.42 + j * 0.09, z + 0.24), wood.lightened(0.15), 0.005)
				p.box(Vector3(0.56, 0.24, 0.46), Vector3(bx, y + 0.5, z), wood)
				p.box(Vector3(0.5, 0.38, 0.4), Vector3(bx, y + 0.19, z), wood.darkened(0.3))
				var fc: Color = ([Color(0.82, 0.1, 0.06), Color(0.95, 0.6, 0.08), Color(0.4, 0.68, 0.15)] if kind == "crates" else [Color(0.5, 0.52, 0.55), Color(0.35, 0.22, 0.12), Color(0.75, 0.6, 0.3)])[k]
				for q in range(15):
					p.rock(Vector3.ONE * 0.055, Vector3(bx - 0.2 + q % 5 * 0.1, y + 0.64 + (q % 2) * 0.015, z - 0.14 + q / 5 * 0.14), fc.darkened(0.08 * (q % 3)), q, 0.05, 7)
		"tables":
			for k in range(2):
				p.at = Transform3D(Basis.IDENTITY, Vector3(x + (k - 0.5) * 1.5, y, z + 0.1))
				p.lathe([[0.0, 0.0], [0.2, 0.0], [0.2, 0.03], [0.025, 0.05], [0.025, 0.7], [0.32, 0.71], [0.32, 0.74], [0.0, 0.74]], Color(0.93, 0.93, 0.9), 18)
				for sx in [-1, 1]:
					p.box(Vector3(0.32, 0.03, 0.32), Vector3(sx * 0.48, 0.45, 0), trim, 0.01)
					p.box(Vector3(0.03, 0.42, 0.32), Vector3(sx * 0.63, 0.68, 0), trim, 0.01)
					for lz in [-0.13, 0.13]:
						p.box(Vector3(0.02, 0.45, 0.02), Vector3(sx * 0.35, 0.225, lz), steel)
						p.box(Vector3(0.02, 0.45, 0.02), Vector3(sx * 0.62, 0.225, lz), steel)
			p.at = Transform3D.IDENTITY
		"news":
			for k in range(3):
				var c: Color = [Color(0.8, 0.1, 0.08), Color(0.95, 0.75, 0.1), Color(0.1, 0.35, 0.65)][k]
				var bx := x + (k - 1) * 0.56
				p.box(Vector3(0.48, 0.7, 0.42), Vector3(bx, y + 0.72, z), c, 0.03)
				p.box(Vector3(0.4, 0.34, 0.01), Vector3(bx, y + 0.84, z + 0.212), Color(0.88, 0.87, 0.82))
				p.box(Vector3(0.34, 0.05, 0.01), Vector3(bx, y + 0.94, z + 0.215), Color(0.1, 0.1, 0.1))
				p.box(Vector3(0.14, 0.16, 0.01), Vector3(bx - 0.09, y + 0.81, z + 0.215), Color(0.45, 0.45, 0.45))
				for sx in [-0.18, 0.18]:
					p.box(Vector3(0.04, 0.38, 0.3), Vector3(bx + sx, y + 0.19, z), Color(0.15, 0.15, 0.15))
		"pole":        # barber's pole by the door
			var px := dx + (0.85 if dx < cx else -0.85)
			p.at = Transform3D(Basis.IDENTITY, Vector3(px, 1.75, fz + 0.25))
			p.lathe([[0.0, -0.5], [0.06, -0.48], [0.1, -0.4], [0.1, -0.36]], steel, 14)
			p.lathe([[0.1, 0.36], [0.1, 0.4], [0.08, 0.46], [0.0, 0.5]], steel, 14)
			for j in range(18):
				for q in range(12):
					var c: Color = [Color(0.8, 0.1, 0.12), Color.WHITE, Color(0.12, 0.25, 0.65), Color.WHITE][((q + j) / 3) % 4]
					var a0 := TAU * q / 12.0
					var a1 := TAU * (q + 1) / 12.0
					var y0 := -0.36 + j * 0.04
					p.quad(Vector3(sin(a0) * 0.075, y0, cos(a0) * 0.075), Vector3(sin(a1) * 0.075, y0, cos(a1) * 0.075), Vector3(sin(a1) * 0.075, y0 + 0.04, cos(a1) * 0.075),
						Vector3(sin(a0) * 0.075, y0 + 0.04, cos(a0) * 0.075), Vector3(sin(a0 + 0.26), 0, cos(a0 + 0.26)), c)
			p.at = Transform3D.IDENTITY
			p.box(Vector3(0.06, 0.06, 0.2), Vector3(px, 2.16, fz + 0.16), steel, 0.01)
		"phone":       # pay phone
			p.box(Vector3(0.09, 1.0, 0.09), Vector3(x, y + 0.5, z), steel, 0.01)
			p.box(Vector3(0.62, 0.95, 0.06), Vector3(x, y + 1.45, z - 0.2), Color(0.1, 0.3, 0.6), 0.02)
			for sx in [-0.31, 0.31]:
				p.box(Vector3(0.04, 0.95, 0.42), Vector3(x + sx, y + 1.45, z - 0.01), Color(0.1, 0.3, 0.6), 0.015)
			p.box(Vector3(0.7, 0.18, 0.46), Vector3(x, y + 2.0, z), Color(0.92, 0.93, 0.95), 0.03)
			p.box(Vector3(0.3, 0.55, 0.12), Vector3(x + 0.03, y + 1.45, z - 0.1), Color(0.14, 0.14, 0.15), 0.02)
			for k in range(12):
				p.box(Vector3(0.03, 0.03, 0.01), Vector3(x + 0.02 + k % 3 * 0.045, y + 1.55 - k / 3 * 0.045, z - 0.036), steel, 0.004)
			p.box(Vector3(0.05, 0.24, 0.05), Vector3(x - 0.17, y + 1.5, z - 0.06), Color(0.06, 0.06, 0.07), 0.02)
			p.tube([Vector3(x - 0.17, y + 1.38, z - 0.05), Vector3(x - 0.14, y + 1.05, z + 0.02), Vector3(x - 0.02, y + 1.0, z), Vector3(x + 0.03, y + 1.2, z - 0.05)], 0.009, steel, 5)
		"lions":
			for sx in [-1.0, 1.0]:
				p.at = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.8), Vector3(dx + sx * 0.95, y, z))
				var st := Color(0.62, 0.6, 0.55)
				p.box(Vector3(0.44, 0.3, 0.5), Vector3(0, 0.15, 0), Color(0.5, 0.1, 0.08), 0.03)
				p.rock(Vector3(0.17, 0.24, 0.2), Vector3(0, 0.5, -0.05), st, 3.0, 0.15, 10)
				p.rock(Vector3(0.16, 0.16, 0.15), Vector3(0, 0.8, 0.05), st, 5.0, 0.3, 10)
				p.rock(Vector3(0.08, 0.07, 0.08), Vector3(0, 0.76, 0.18), st.lightened(0.1), 6.0, 0.1, 8)
				for lx in [-0.09, 0.09]:
					p.box(Vector3(0.08, 0.32, 0.08), Vector3(lx, 0.44, 0.15), st, 0.02)
			p.at = Transform3D.IDENTITY
		"pin":         # giant bowling pin
			p.at = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.5), Vector3(x, y, z + 0.05))
			var white := Color(0.96, 0.95, 0.9)
			var red := Color(0.8, 0.06, 0.08)
			p.lathe([[0.0, 0.0], [0.08, 0.0], [0.13, 0.12], [0.155, 0.3], [0.14, 0.46], [0.085, 0.64], [0.065, 0.74], [0.068, 0.78], [0.075, 0.82], [0.088, 0.9], [0.08, 0.99], [0.045, 1.05], [0.0, 1.06]],
				white, 20, 1.0, 0, 0.0, [white, white, white, white, white, red, white, red, white, white, white, white])
			p.at = Transform3D.IDENTITY
