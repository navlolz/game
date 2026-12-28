class_name Fun
extends RefCounted
## The playful part of every window: colour pixel pictures, chunky buttons, cream cards, gauges that fill up,
## key caps and price tags. Each program has its own colour.

const PAPER := Color(1.0, 0.95, 0.85)
const PAPER2 := Color(0.95, 0.87, 0.74)
const INK := Color(0.24, 0.12, 0.2)
const SOFT := Color(0.5, 0.37, 0.38)          # small print on paper
const GREEN := Color(0.24, 0.66, 0.38)
const BLUE := Color(0.2, 0.5, 0.82)
const RED := Color(0.88, 0.28, 0.3)
const ORANGE := Color(0.95, 0.54, 0.2)
const YELLOW := Color(1.0, 0.8, 0.3)
const PURPLE := Color(0.54, 0.36, 0.8)
const PINK := Color(0.92, 0.38, 0.6)
const TEAL := Color(0.12, 0.62, 0.62)
const GREY := Color(0.56, 0.5, 0.52)

const APP := {
	"Shop": Color(0.18, 0.5, 0.82), "Prices": Color(0.2, 0.62, 0.4), "Upgrades": Color(0.54, 0.36, 0.8),
	"Staff": Color(0.9, 0.52, 0.18), "Bills": Color(0.86, 0.3, 0.32), "Decorate": Color(0.88, 0.38, 0.6),
	"FinFeed": Color(0.12, 0.6, 0.74), "Achievements": Color(0.86, 0.62, 0.14), "Store": Color(0.12, 0.6, 0.54),
}
const DEPT := {"Fish": Color(0.2, 0.56, 0.86), "Equipment": Color(0.5, 0.42, 0.78), "Supplies": Color(0.92, 0.52, 0.2),
	"Scenery": Color(0.26, 0.64, 0.36), "Furniture": Color(0.7, 0.42, 0.26)}

# ------------------------------------------------------------------ pixel pictures
const PAL := {"k": Color(0.2, 0.1, 0.17), "w": Color(1, 1, 0.97), "c": Color(1.0, 0.9, 0.7), "y": Color(1.0, 0.82, 0.25), "Y": Color(0.9, 0.62, 0.14),
	"o": Color(0.98, 0.55, 0.18), "O": Color(0.82, 0.38, 0.12), "r": Color(0.93, 0.27, 0.28), "R": Color(0.7, 0.14, 0.22), "p": Color(1.0, 0.56, 0.7),
	"P": Color(0.85, 0.3, 0.55), "g": Color(0.42, 0.8, 0.36), "G": Color(0.18, 0.54, 0.3), "b": Color(0.34, 0.66, 0.96), "B": Color(0.16, 0.38, 0.74),
	"l": Color(0.74, 0.92, 1.0), "t": Color(0.25, 0.8, 0.76), "n": Color(0.68, 0.42, 0.24), "N": Color(0.45, 0.26, 0.16), "s": Color(0.82, 0.84, 0.88),
	"S": Color(0.52, 0.55, 0.62), "v": Color(0.68, 0.48, 0.94), "V": Color(0.44, 0.26, 0.7)}

const PIX := {
	"coin": ["..yyyyyy..", ".ywwyyyyY.", "ywyyYYyyyY", "ywyYyyyyyY", "yyyYYYyyyY", "yyyyyyYyyY", "yyyYYYYyyY", "yyyyYYyyYY", ".yyyyyyYY.", "..YYYYYY.."],
	"sun": ["y...yy...y", ".y......y.", "...yyyy...", "..yywyyy..", "y.ywyyyy.y", "y.yyyyyy.y", "..yyyyyY..", "...yyYY...", ".y......y.", "y...yy...y"],
	"moon": ["...ccc....", ".ccc......", ".cc.......", "ccc.......", "ccc.......", "ccc.......", "cccc.....c", ".cccc..ccc", "..ccccccc.", "....ccc..."],
	"star": ["....yy....", "....yy....", "...ywyy...", "yyywyyyyyy", ".yyyyyyyY.", "..yyyyyY..", "..yyyyyY..", ".yyyYYyyY.", ".yyY..YyY.", ".Y......Y."],
	"heart": [".rr....rr.", "rwwr..rrrr", "rwrrrrrrrr", "rrrrrrrrrR", "rrrrrrrrrR", ".rrrrrrrR.", "..rrrrrR..", "...rrrR...", "....rR....", ".........."],
	"drop": ["....bb....", "....bb....", "...bbbb...", "..bbbbbb..", "..blbbbb..", ".bllbbbbB.", ".blbbbbbB.", ".bbbbbbBB.", "..bbbbBB..", "...BBBB..."],
	"leaf": [".......ggg", "....gggggg", "..gggggGg.", ".gggggGgg.", ".ggggGggg.", "ggggGgggg.", "gggGggGg..", ".gGggGg...", ".GgGG.....", "G........."],
	"dirt": ["..........", "...nn.....", "..nnNn....", ".nnnnn....", "..nnn..nn.", "......nnNn", ".nn...nnnn", "nnNn...nn.", "nnnn......", ".nn......."],
	"food": ["..wwwwww..", ".wwwwwwww.", ".oooooooo.", ".oowwwwoo.", ".owrryggo.", ".owyrrgwo.", ".oowwwwoo.", ".oooooooO.", ".oooooooO.", "..OOOOOO.."],
	"sponge": ["..........", ".yyyyyyyy.", "yyYyyyyyYy", "yyyyyYyyyy", "yyYyyyyyyy", "yyyyyyYyyY", "GGGGGGGGGG", "GGGGGGGGGG", ".GGGGGGGG.", ".........."],
	"siphon": ["........bb", ".......bb.", "......bb..", ".....bb...", "..llbb....", ".llll.....", ".lwll.....", "lllll.....", "nlnln.n...", "nNnnNnNnnn"],
	"medicine": ["...wwww...", "...ssss...", "..rrrrrr..", ".rrrwwrrR.", ".rrrwwrrR.", ".rwwwwwwR.", ".rwwwwwwR.", ".rrrwwrrR.", ".rrrwwrrR.", "..RRRRRR.."],
	"bulb": ["...yyyy...", "..ywyyyy..", ".ywyyyyyy.", ".yyyyyyyY.", ".yyyyyyyY.", "..yyyyyY..", "...yyYY...", "...ssss...", "...SSSS...", "....SS...."],
	"heater": ["....ss....", "....SS....", "...llll...", "...lrrl...", "...lool...", "...lrrl...", "...lool...", "...lrrl...", "...lool...", "....ll...."],
	"bolt": ["......yy..", ".....yyy..", "....yyy...", "...yyy....", "..yyyyyyy.", ".yyyyyyy..", "....yyY...", "...yyY....", "..yyY.....", "..Y......."],
	"house": ["....rr....", "...rrrr...", "..rrrrrr..", ".rrrrrrrr.", "rrrrrrrrrR", ".cccccccc.", ".cbbccnnc.", ".cbbccnnc.", ".ccccccnn.", ".cccccnnc."],
	"truck": ["..........", "wwwwww....", "wwwwwwrrr.", "wbwwbwrllr", "wwbbwwrllr", "wbwwbwrrrr", "wwwwwwrrrr", "RRRRRRRRRR", ".kSk..kSk.", ".kkk..kkk."],
	"box": ["..........", ".nnnccnnn.", "nnnnccnnnn", "nnnnccnnnn", "NNNNYYNNNN", "nnnnccnnnn", "nnnnccnnnn", "nnnnnnnnww", "nnnnnnnnww", "NNNNNNNNNN"],
	"person": ["...nnnn...", "..nnnnnn..", "..nccccn..", "..ckckcc..", "...cccc...", "....cc....", "..tttttt..", ".tttttttt.", ".tttttttt.", ".tttttttt."],
	"bag": ["...S..S...", "..S....S..", ".pppppppp.", ".pppppppP.", ".pwpppppP.", ".ppppwwpP.", ".pppwwwwP.", ".pwppwwpP.", ".pppppppP.", ".PPPPPPPP."],
	"skull": ["..wwwwww..", ".wwwwwwww.", "wwwwwwwwww", "wkkwwwkkww", "wkkkwkkkww", "wwkwwwkwws", ".wwwkwwws.", "..wwwwws..", "..wswsws..", "..w.w.w..."],
	"plant": ["....g.....", ".g..g...g.", ".gg.g..gg.", "..g.gG.g..", ".Gg.gg.gG.", "..ggggGg..", ".G.gGgg.G.", "..Gggggg..", "...ngnn...", "..nnNnnn.."],
	"fern": [".....g....", "..g..g..g.", ".g.g.g.g.g", "g..ggggg..", "...gGgGg..", ".gggGgGggg", "g..gGgGg..", "..ggGgGgg.", "...nnnn...", "..nNnnNn.."],
	"coral": [".p...p..p.", ".pp.pp..p.", "..p.p..pp.", "p.ppp..p..", "pp.pP.pp..", ".pppP.p...", "..ppPpp...", "...pPp....", "..nPPnn...", ".nnnnNnn.."],
	"castle": [".s.s..s.s.", ".sss..sss.", ".sSs..sSs.", ".sssssssss", ".sSsssssSs", ".sss.kksss", ".sSskkkkSs", ".ssskkkksS", ".sSskkkkSS", "gGgnnnnGgG"],
	"gravel": ["..........", "..........", "...nn.....", "..ncNn.ss.", ".nnnnNscsS", ".cNnssssSn", "nccnnSnnnN", "ncnNccNncn", "NnnncnNNnn", "NNNNNNNNNN"],
	"tank": ["SSSSSSSSSS", "lbbbbbbbbl", "lbbbbbbgbl", "lbooobbgbl", "lboookbgbl", "lbbbbgbgbl", "lcccccgccl", "SSSSSSSSSS", "NnnnnnnnnN", "NnnnnnnnnN"],
	"shelf": ["nnnnnnnnnn", "n.oo.rr.bn", "n.oo.rr.bn", "nnnnnnnnnn", "ngg.yy.ppn", "ngg.yy.ppn", "nnnnnnnnnn", "n.tt.oo.rn", "n.tt.oo.rn", "nnnnnnnnnn"],
	"vending": [".PPPPPPPP.", ".PwwwwwwP.", ".PlrlylPk.", ".PlrlylPy.", ".PwwwwwPk.", ".PlglolPk.", ".PlglolPk.", ".PwwwwwPk.", ".PkkkkkPP.", ".PPPPPPPP."],
	"trophy": ["yyyyyyyyyy", "y.yywyyy.y", "y.ywyyyY.y", ".yywyyyYy.", "...yyyY...", "....yY....", "....yY....", "...nnnn...", "..nnnnNN..", ".........."],
	"lock": ["...SSSS...", "..S....S..", "..S....S..", ".yyyyyyyy.", ".yyyyyyyY.", ".yyykkyyY.", ".yyykkyyY.", ".yyyykyyY.", ".yyyyyyyY.", ".YYYYYYYY."],
	"check": ["..........", "........gg", ".......ggg", "......ggg.", "gg...ggg..", "ggg.ggg...", ".ggggg....", "..ggg.....", "...g......", ".........."],
	"cross": ["rr......rr", "rrr....rrr", ".rrr..rrr.", "..rrrrrr..", "...rrrr...", "...rrrr...", "..rrrrrr..", ".rrr..rrr.", "rrr....rrr", "rr......rr"],
	"happy": ["..yyyyyy..", ".yyyyyyyy.", "yyyyyyyyyy", "yykyyyykyy", "yykyyyykyy", "yyyyyyyyyy", "ykyyyyyyky", "yykkkkkkyy", ".yyyyyyyy.", "..yyyyyy.."],
	"ok": ["..yyyyyy..", ".yyyyyyyy.", "yyyyyyyyyy", "yykyyyykyy", "yykyyyykyy", "yyyyyyyyyy", "yyyyyyyyyy", "yykkkkkkyy", ".yyyyyyyy.", "..yyyyyy.."],
	"unsure": ["..oooooo..", ".oooooooo.", "oooooooooo", "ookooookoo", "ookooookoo", "oooooooooo", "oooookkkoo", "ookkkooooo", ".oooooooo.", "..oooooo.."],
	"angry": ["..rrrrrr..", ".rkrrrrkr.", "rrrkrrkrrr", "rrkrrrrkrr", "rrkrrrrkrr", "rrrrrrrrrr", "rrrkkkkrrr", "rrkrrrrkrr", ".rrrrrrrr.", "..rrrrrr.."],
	"brush": [".......rr.", "......rrrr", ".....rrrr.", "....nrrr..", "...nnn....", "..nnn.....", ".nnn......", "nnn.......", "nn........", ".........."],
	"roller": [".pppppppp.", ".ppppppppS", ".PPPPPPPPS", "........SS", "....SSSSS.", "....S.....", "...nnn....", "...nnn....", "...nnn....", "...nnn...."],
	"camera": ["...SSSS...", ".kkkkkkkk.", "kkkkllkkrk", "kkklwblkkk", "kkklbbBkkk", "kkkkBBkkkk", "kkkkkkkkkk", "ooooyyyggg", "kkkkkkkkkk", ".........."],
	"music": ["...kkkkkkk", "...kkkkkkk", "...k.....k", "...k.....k", "...k.....k", ".kkk...kkk", "kkkk..kkkk", "kkkk..kkkk", ".kk....kk.", ".........."],
	"gear": ["....SS....", ".SS.SS.SS.", ".SSSSSSSS.", "..SSssSS..", "SSSs..sSSS", "SSSs..sSSS", "..SSssSS..", ".SSSSSSSS.", ".SS.SS.SS.", "....SS...."],
	"door": [".nnnnnnnn.", ".nNNnnNNn.", ".nNNnnNNn.", ".nNNnnNNn.", ".nnnnnnnn.", ".nnnnnnyn.", ".nNNnnNNn.", ".nNNnnNNn.", ".nNNnnNNn.", ".nnnnnnnn."],
	"save": ["BBBBBBBBB.", "BBwwwwsBBB", "BBwwwwsBBB", "BBwwwwwBBB", "BBBBBBBBBB", "BwwwwwwwwB", "BwrrrrrrwB", "BwwwwwwwwB", "BwrrrrrrwB", "BBBBBBBBBB"],
	"bank": ["....yy....", "..yyyyyy..", "yyyyyyyyyy", "YYYYYYYYYY", ".cc.cc.cc.", ".cc.cc.cc.", ".cc.cc.cc.", ".cc.cc.cc.", "YYYYYYYYYY", "yyyyyyyyyy"],
	"calendar": [".rr....rr.", "rrrrrrrrrr", "rrrrrrrrrr", "wwwwwwwwww", "wkwkwkwkww", "wwwwwwwwww", "wkwkwrrwww", "wwwwwrrwww", "wkwkwkwkww", "wwwwwwwwww"],
	"net": ["......nnn.", ".....n....", "...SSSS...", "..S....S..", ".SlslslsS.", ".SslslslS.", "..lslsls..", "..slslsl..", "...slsl...", "....ls...."],
	"quick": ["rr...rr...", "rrr..rrr..", ".rrr..rrr.", "..rrr..rrr", "...rrr..rr", "...rrr..rr", "..rrr..rrr", ".rrr..rrr.", "rrr..rrr..", "rr...rr..."],
	"megaphone": [".......rr.", ".....rrwr.", "...rrwwwr.", "wwrwwwwwrr", "wwrwwwwwrr", "wwrwwwwwrr", "...rrwwwr.", "..SS.rrwr.", "..SS...rr.", "..SS......"],
	"cold": ["....l.....", ".l..l..l..", "..l.l.l...", "...lll....", "lllllllll.", "...lll....", "..l.l.l...", ".l..l..l..", "....l.....", ".........."],
	"fish": ["....oooo..", "o..oooooo.", "oo.oowoooo", "ooooowookk", "oooooowooo", "oooooowooo", "oo.oowoooo", "o..oooooo.", "....oooo..", ".........."],
}

static var _tex := {}
## A small picture with a dark outline, sharp at any size. `tint` recolours what is green (plants) or pink (corals).
static func pix(id: String, tint := Color.TRANSPARENT) -> ImageTexture:
	var key := [id, tint.to_rgba32()]
	if _tex.has(key):
		return _tex[key]
	var art: Array = PIX.get(id, PIX.box)
	var n := 12
	var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in range(art.size()):
		var row: String = art[y]
		for x in range(mini(row.length(), 10)):
			var ch := row[x]
			if PAL.has(ch):
				var c: Color = PAL[ch]
				if tint.a > 0.0 and ch in "gGpP":
					c = tint if ch in "gp" else tint.darkened(0.35)
				im.set_pixel(x + 1, y + 1, c)
	var out := im.duplicate()
	for y in range(n):
		for x in range(n):
			if im.get_pixel(x, y).a > 0.0:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + (d as Vector2i)
				if q.x >= 0 and q.y >= 0 and q.x < n and q.y < n and im.get_pixelv(q).a > 0.0:
					out.set_pixel(x, y, Color(0.2, 0.08, 0.15))
					break
	_tex[key] = ImageTexture.create_from_image(out)
	return _tex[key]

static func pic(id: String, size := 36.0, tint := Color.TRANSPARENT) -> TextureRect:
	return tex_rect(pix(id, tint), Vector2(size, size), true)

static func tex_rect(t: Texture2D, size: Vector2, sharp := false) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if sharp else CanvasItem.TEXTURE_FILTER_LINEAR
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = size
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

# ------------------------------------------------------------------ boxes
static func flat(col: Color, rad := 9, margin := 8.0, lip := 4, edge := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(rad)
	s.border_width_bottom = lip
	s.border_color = edge if edge.a > 0.0 else col.darkened(0.28)
	s.set_content_margin_all(margin)
	s.content_margin_bottom = margin + lip * 0.5
	s.anti_aliasing_size = 0.7
	return s

## A cream card that seems to lie on the page.
static func card(col := PAPER, margin := 10.0) -> StyleBoxFlat:
	var s := flat(col, 11, margin, 4, col.lerp(Color(0.5, 0.28, 0.24), 0.42))
	s.shadow_color = Color(0.08, 0.02, 0.06, 0.28)
	s.shadow_size = 3
	s.shadow_offset = Vector2(0, 3)
	return s

## Dress a button as a chunky coloured key that goes down when you press it.
static func key(b: Button, col: Color, text_col := Color.WHITE, margin := 6.0) -> Button:
	var up := flat(col, 9, margin, 5)
	up.content_margin_left = margin + 6
	up.content_margin_right = margin + 6
	var over := up.duplicate()
	over.bg_color = col.lightened(0.14)
	var down := up.duplicate()
	down.border_width_bottom = 1
	down.border_width_top = 3
	down.border_color = Color(0, 0, 0, 0)
	down.bg_color = col.darkened(0.12)
	down.content_margin_top = margin + 4
	var off := up.duplicate()
	off.bg_color = Color(0.6, 0.53, 0.52)
	off.border_color = Color(0.45, 0.39, 0.4)
	for q in [["normal", up], ["hover", over], ["pressed", down], ["disabled", off]]:
		b.add_theme_stylebox_override(q[0], q[1])
	for q in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(q, text_col)
	b.add_theme_color_override("font_disabled_color", Color(0.86, 0.8, 0.78))
	return b

static var _bigs := {}
static func _big(id: String, times: int) -> ImageTexture:
	var key := [id, times]
	if not _bigs.has(key):
		var im := pix(id).get_image()
		im.resize(12 * times, 12 * times, Image.INTERPOLATE_NEAREST)
		_bigs[key] = ImageTexture.create_from_image(im)
	return _bigs[key]

static func with_icon(b: Button, id: String, size := 26) -> Button:
	b.icon = _big(id, maxi(2, roundi(size / 12.0)))
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.add_theme_constant_override("h_separation", 8)
	b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, size + 14)
	return b

## Buttons swell a little under the mouse and give when pressed.
static func juice(b: Button) -> Button:
	b.mouse_entered.connect(func():
		if not b.disabled:
			_to(b, 1.045)
			Sfx.play("click", -26.0, 1.9))
	b.mouse_exited.connect(func(): _to(b, 1.0))
	b.button_down.connect(func(): _to(b, 0.95))
	b.button_up.connect(func(): _to(b, 1.045 if b.is_hovered() else 1.0))
	return b

static func _to(c: Control, s: float) -> void:
	if c.is_inside_tree():
		c.pivot_offset = c.size * 0.5
		c.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).tween_property(c, "scale", Vector2.ONE * s, 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

static func pop(c: Control) -> void:
	if c.is_inside_tree():
		c.pivot_offset = c.size * 0.5
		c.scale = Vector2.ONE * 1.18
		c.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).tween_property(c, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ------------------------------------------------------------------ words
static func head(text: String, size := 20, col := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Retro.HEAD)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func small(text: String, col := SOFT, size := 20) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Retro.mono())
	l.add_theme_font_size_override("font_size", size + 2)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func wrap(l: Label, w := 0.0) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = w
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func cut(l: Label, w := 0.0) -> Label:
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = true
	l.custom_minimum_size.x = w
	return l

## A little coloured label: a price, a number, a state.
static func chip(text: String, col := YELLOW, text_col := INK, icon := "", size := 18) -> PanelContainer:
	var p := PanelContainer.new()
	var s := flat(col, 8, 2.0, 2)
	s.content_margin_left = 9
	s.content_margin_right = 9
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	if icon != "":
		h.add_child(pic(icon, size + 4))
	var l := head(text, size, text_col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(l)
	p.set_meta("label", l)
	return p

const KEYS := {"E": GREEN, "F": BLUE, "Q": RED, "R": ORANGE, "V": PURPLE}
## A key from the keyboard.
static func keycap(text: String, size := 20, col := Color.TRANSPARENT) -> PanelContainer:
	var p := PanelContainer.new()
	var c: Color = col if col.a > 0.0 else KEYS.get(text, Color(0.98, 0.93, 0.84))
	var s := flat(c, 7, 1.0, 4)
	s.content_margin_left = 9
	s.content_margin_right = 9
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := head(text, size, Color.WHITE if c.get_luminance() < 0.62 else INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = size * 0.8
	p.add_child(l)
	return p

## A number with a picture over a word: "3 customers".
static func tile(icon: String, value: String, word: String, col: Color, w := 0.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", card(PAPER, 8.0))
	p.custom_minimum_size.x = w
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	h.add_child(badge(icon, col, 52))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -5)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	v.add_child(head(value, 24, col.darkened(0.3)))
	v.add_child(small(word))
	return p

## A picture on a coloured square.
static func badge(icon: String, col: Color, size := 56.0, tint := Color.TRANSPARENT) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", flat(col, 10, size * 0.12, 3))
	p.custom_minimum_size = Vector2(size, size)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(pic(icon, size * 0.72, tint))
	return p

## A bar in fat segments that runs up to its value.
class Gauge extends Control:
	var value := 0.0             # 0..1
	var shown := 0.0
	var col := Fun.GREEN
	var parts := 14
	func _init(v := 0.0, c := Fun.GREEN, w := 180.0, h := 22.0, n := 14) -> void:
		value = clampf(v, 0.0, 1.0)
		col = c
		parts = n
		custom_minimum_size = Vector2(w, h)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func put(v: float, c: Color) -> void:
		value = clampf(v, 0.0, 1.0)
		if col != c:
			col = c
			queue_redraw()
	func _process(delta: float) -> void:
		if absf(shown - value) > 0.001:
			shown = lerpf(shown, value, 1.0 - exp(-delta * 7.0))
			queue_redraw()
	func _draw() -> void:
		draw_style_box(Fun.flat(Color(0.3, 0.17, 0.24), 6, 0.0, 0), Rect2(Vector2.ZERO, size))
		var w := (size.x - 6.0) / parts
		for i in range(parts):
			var f := clampf(shown * parts - i, 0.0, 1.0)
			var r := Rect2(3.0 + i * w + 1.0, 4.0, w - 2.0, size.y - 8.0)
			draw_rect(r, Color(0.42, 0.27, 0.34))
			if f > 0.05:
				r.size.x *= f
				draw_rect(r, col)
				draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.35)), col.lightened(0.35))
				draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.8), Vector2(r.size.x, r.size.y * 0.2)), col.darkened(0.2))

## Dots for "2 of 5".
class Pips extends Control:
	var n := 0
	var of := 1
	var col := Fun.YELLOW
	func _init(p_n: int, p_of: int, c := Fun.YELLOW, d := 14.0) -> void:
		n = p_n
		of = p_of
		col = c
		custom_minimum_size = Vector2(of * (d + 4.0), d)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var d := size.y
		for i in range(of):
			var c := Vector2(i * (d + 4.0) + d * 0.5, d * 0.5)
			draw_circle(c, d * 0.5, Color(0.3, 0.17, 0.24))
			draw_circle(c, d * 0.5 - 2.5, col if i < n else Color(0.72, 0.6, 0.56))

## A sample of paint, floor or mural.
class Swatch extends Control:
	var a := Color.WHITE
	var b := Color.WHITE
	var kind := ""
	func _init(p_a: Color, p_b: Color, p_kind: String, sz := Vector2(120, 70)) -> void:
		a = p_a
		b = p_b
		kind = p_kind
		custom_minimum_size = sz
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, a)
		match kind:
			"floor":
				var s := size.y / 3.0
				for y in range(3):
					for x in range(int(size.x / s) + 1):
						if (x + y) % 2 == 1:
							draw_rect(Rect2(x * s, y * s, s, s), b)
			"planks":
				for y in range(4):
					var h := size.y / 4.0
					draw_rect(Rect2(0, y * h, size.x, h), a.lerp(b, fmod(y * 0.37, 1.0)))
					draw_line(Vector2(0, y * h), Vector2(size.x, y * h), a.darkened(0.4), 2.0)
					draw_line(Vector2(size.x * fmod(0.3 + y * 0.43, 1.0), y * h), Vector2(size.x * fmod(0.3 + y * 0.43, 1.0), (y + 1) * h), a.darkened(0.4), 2.0)
			"confetti":
				for i in range(22):
					var p := Vector2(fmod(i * 47.3, size.x), fmod(i * 29.7, size.y))
					draw_circle(p, 3.0, [Fun.PINK, Fun.YELLOW, Fun.TEAL, Fun.ORANGE][i % 4])
			"trim":
				draw_rect(r, Color(0.2, 0.12, 0.3))
				for i in range(3):
					draw_rect(Rect2(0, size.y * (0.24 + i * 0.2), size.x, size.y * 0.12), a.lightened(i * 0.12))
			"mural":
				for i in range(3):
					var pts := PackedVector2Array()
					for k in range(13):
						var x := size.x * k / 12.0
						pts.append(Vector2(x, size.y * (0.35 + i * 0.2) + sin(k * 0.9 + i) * 5.0))
					draw_polyline(pts, b.lightened(i * 0.15), 5.0, true)
			"rug":
				draw_rect(r, Fun.PAPER2)
				var m := r.grow_individual(-10, -12, -10, -12)
				draw_rect(m, a)
				draw_rect(m.grow(-6), a.lightened(0.3), false, 3.0)
				draw_rect(m.grow(-13), a.darkened(0.3))
				for i in range(9):
					var y := m.position.y + m.size.y * (i + 0.5) / 9.0
					draw_line(Vector2(m.position.x - 5, y), Vector2(m.position.x, y), a.darkened(0.2), 2.0)
					draw_line(Vector2(m.end.x, y), Vector2(m.end.x + 5, y), a.darkened(0.2), 2.0)
			"bench":
				draw_rect(r, Fun.PAPER2)
				var y0 := size.y * 0.42
				draw_style_box(Fun.flat(a, 7, 0.0, 5), Rect2(14, y0, size.x - 28, 20))
				for x in [24.0, size.x - 30.0]:
					draw_rect(Rect2(x, y0 + 20, 6, size.y * 0.26), Color(0.3, 0.2, 0.2))
			"neon":
				draw_rect(r, Color(0.09, 0.06, 0.18))
				var c := size * 0.5
				var pts := PackedVector2Array()
				for k in range(25):
					var t := TAU * k / 24.0
					pts.append(c + Vector2(cos(t) * size.x * 0.2 + 4.0, sin(t) * size.y * 0.24))
				var fin := PackedVector2Array([c + Vector2(-size.x * 0.17, 0), c + Vector2(-size.x * 0.3, -size.y * 0.2), c + Vector2(-size.x * 0.3, size.y * 0.2), c + Vector2(-size.x * 0.17, 0)])
				for q in [[9.0, 0.16], [6.0, 0.3], [2.5, 1.0]]:
					var col := Color(a, q[1]) if q[1] < 1.0 else a.lightened(0.45)
					draw_polyline(pts, col, q[0], true)
					draw_polyline(fin, col, q[0], true)

## The shop from above: what is built, and what could be.
class FloorPlan extends Control:
	var built := 0
	var names := []
	func _init(p_built: int, p_names: Array) -> void:
		built = p_built
		names = p_names
		custom_minimum_size = Vector2(0, 178)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var unit := size.x / (16.0 + 8.0 * names.size())
		var x := 0.0
		for i in range(names.size() + 1):
			var w := (16.0 if i == 0 else 8.0) * unit
			var r := Rect2(x + 3, 4, w - 6, size.y - 8)
			var on := i <= built
			if on:
				draw_style_box(Fun.flat(Color(0.9, 0.7, 0.46), 8, 0.0, 0), r)
				for k in range(1, 7):
					draw_line(r.position + Vector2(4, r.size.y * k / 7.0), r.position + Vector2(r.size.x - 4, r.size.y * k / 7.0), Color(0.78, 0.56, 0.35), 2.0)
				var n := 4 if i == 0 else 2
				for k in range(n):
					var c := r.position + Vector2(r.size.x * (k + 0.5) / n, r.size.y * 0.24)
					draw_texture_rect(Fun.pix("tank" if (k + i) % 2 == 0 else "shelf"), Rect2(c - Vector2(24, 24), Vector2(48, 48)), false)
			else:
				var c := Color(1, 1, 1, 0.55 if i == built + 1 else 0.25)
				draw_style_box(Fun.flat(Color(1, 1, 1, 0.08), 8, 0.0, 0), r)
				for k in range(int(r.size.x / 18.0)):
					for y in [r.position.y, r.end.y - 3]:
						draw_rect(Rect2(r.position.x + k * 18.0 + 4, y, 10, 3), c)
				for k in range(int(r.size.y / 18.0)):
					for xx in [r.position.x, r.end.x - 3]:
						draw_rect(Rect2(xx, r.position.y + k * 18.0 + 4, 3, 10), c)
				draw_texture_rect(Fun.pix("lock"), Rect2(r.get_center() - Vector2(21, 40), Vector2(42, 42)), false, Color(1, 1, 1, c.a + 0.3))
			var t: String = "Your store" if i == 0 else String(names[i - 1])
			var fs := 20 if i == 0 else 16
			draw_string(Retro.HEAD, Vector2(r.position.x, r.end.y - 20), t, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Fun.INK if on else Color.WHITE)
			x += w

## The coloured page behind the cards: the program's colour with tiny shells and fish drifting past.
static func page(col: Color) -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.material = ShaderMaterial.new()
	r.material.shader = preload("res://shaders/app_page.gdshader")
	r.material.set_shader_parameter("col", col)
	r.resized.connect(func(): r.material.set_shader_parameter("size", r.size))
	return r

## A mini-game's panel: title strip in its colour, then room for keys, gauges and a big button.
static func game_panel(title: String, icon: String, col: Color, w: float, at := Vector2(12, 112)) -> Array:
	var pc := PanelContainer.new()
	pc.position = at
	pc.custom_minimum_size.x = w
	var frame := flat(col.darkened(0.55), 12, 4.0, 5, col.darkened(0.75))
	frame.shadow_color = Color(0, 0, 0, 0.4)
	frame.shadow_size = 8
	pc.add_theme_stylebox_override("panel", frame)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 0)
	pc.add_child(all)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", flat(col.lightened(0.08), 8, 6.0, 0))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.add_child(pic(icon, 34))
	h.add_child(head(title, 23, Color.WHITE))
	bar.add_child(h)
	all.add_child(bar)
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 12)
	all.add_child(pad)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pad.add_child(v)
	return [pc, v]

## Rows of key caps with what they do: [[["W", "A"], "move"], ...]
static func keys(rows: Array) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	for q in rows:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 3)
		for k in q[0]:
			h.add_child(keycap(k, 14))
		h.add_child(small(" " + q[1], Color(1, 0.96, 0.88), 19))
		v.add_child(h)
	return v

## Picture, word, gauge and number on one line: [row, gauge, number].
static func meter(icon: String, word: String, col: Color, w := 150.0) -> Array:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.add_child(pic(icon, 32))
	var l := head(word, 17, Color.WHITE)
	l.custom_minimum_size.x = 66
	h.add_child(l)
	var g := Gauge.new(0.0, col, w, 24, 12)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(g)
	var n := head("", 17, YELLOW)
	n.custom_minimum_size.x = 50
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(n)
	return [h, g, n]

static func done(b: Button, icon := "check") -> Button:
	b.focus_mode = Control.FOCUS_NONE
	key(b, GREEN)
	with_icon(b, icon, 24)
	b.add_theme_font_override("font", Retro.HEAD)
	b.add_theme_font_size_override("font_size", 18)
	b.custom_minimum_size.y = 46
	return juice(b)

## Paper behind the words of a rich text.
static func rich(size := 22, col := INK) -> RichTextLabel:
	var t := RichTextLabel.new()
	t.bbcode_enabled = true
	t.fit_content = true
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_font_size_override("normal_font_size", size)
	t.add_theme_font_size_override("bold_font_size", size)
	t.add_theme_color_override("default_color", col)
	return t

## Pictures for tabs and buttons that go by a word.
const WORDS := {"Fish": "fish", "Live Fish": "fish", "Saltwater Fish": "coral", "Equipment": "gear", "Supplies": "food", "Scenery": "plant",
	"Aquariums": "tank", "Filters": "sponge", "Heaters": "heater", "Lighting": "bulb", "Food": "food", "Care": "medicine", "Accessories": "net",
	"Snacks": "vending", "Plants": "plant", "Decor": "castle", "Substrate": "gravel", "Reef": "coral", "Furniture": "shelf",
	"Licenses": "calendar", "Upgrades": "star", "Expansion": "house", "Paint & floor": "roller", "Things to place": "plant",
	"Controls": "gear", "First day": "sun", "Tanks": "tank", "Growing": "star", "Electricity": "bolt", "Water": "drop", "Rent": "house"}
