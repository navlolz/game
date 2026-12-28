class_name StaffPage
extends Control
## The Staff app on the computer: a ring-bound notebook with the job ad, the applicants and your team.

const R := preload("res://assets/righteous.woff2")
const L := preload("res://assets/lobster.woff2")
const EmployeeScript := preload("res://scripts/world/employee.gd")
const INK := Color("241a2c")
const SOFT := Color("6b5a66")
const PAPER := Color("fbf5e8")
const LINE := Color("7a6a78")
const GOOD := Color("1f8f56")
const BAD := Color("c22f4e")
const MID := Color("c98a1c")
const ROLE := {"cashier": Color(0.84, 0.12, 0.46), "aquarist": Color(0.03, 0.5, 0.54), "stocker": Color(0.42, 0.18, 0.78)}
const W := 1070.0
const H := 650.0

static var section := "APPLICANTS"
static var ad_role := "cashier"
var sure := -1             # "Let go" asks once more
var page: Panel
var drawn := ""            # what is on the page now; time passing doesn't redraw it

func _ready() -> void:
	custom_minimum_size = Vector2(1250, H + 16)
	Game.state_changed.connect(_maybe)
	draw_page()

func _maybe() -> void:
	if _state() != drawn:
		draw_page()

func _state() -> String:
	return str([section, ad_role, sure, Game.employees, Game.applicants, Game.money >= Staff.AD_COST, Game.expansion])

func _rect(at: Control, p: Vector2, s: Vector2, c: Color, rad := 0, border := 0, bc := Color.BLACK) -> Panel:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.set_corner_radius_all(rad)
	b.set_border_width_all(border)
	b.border_color = bc
	var n := Panel.new()
	n.position = p
	n.size = s
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.add_theme_stylebox_override("panel", b)
	at.add_child(n)
	return n

func _text(at: Control, p: Vector2, w: float, t: String, sz: int, c: Color, f: Font = null, al := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = al
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	if f:
		l.add_theme_font_override("font", f)
	l.position = p
	l.size = Vector2(w, 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	at.add_child(l)
	return l

func _button(at: Control, p: Vector2, s: Vector2, t: String, c: Color, ink: Color, cb: Callable, off := false, sz := 19) -> Button:
	var b := Button.new()
	b.text = t
	b.disabled = off
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", R)
	b.add_theme_font_size_override("font_size", sz)
	for q in [["normal", c], ["hover", c.lightened(0.18)], ["pressed", c.darkened(0.15)], ["disabled", Color("cfc6bd")]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = q[1]
		sb.set_corner_radius_all(5)
		sb.set_border_width_all(2)
		sb.border_color = Color(0.118, 0.0682, 0.0863, 0.55)
		b.add_theme_stylebox_override(q[0], sb)
	for n in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(n, ink)
	b.add_theme_color_override("font_disabled_color", Color("7d7470"))
	b.position = p
	b.size = s
	b.pressed.connect(cb)
	at.add_child(b)
	return b

func draw_page() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	drawn = _state()
	# index tabs down the left side
	var y := 60.0
	for t in [["JOB AD", ROLE.cashier], ["APPLICANTS", Color("f0b23c")], ["YOUR TEAM", ROLE.aquarist]]:
		var id: String = t[0]
		var here := id == section
		_button(self, Vector2(0 if here else 14, y), Vector2(190 if here else 176, 52), id, t[1], INK if id == "APPLICANTS" else PAPER, func():
			section = id
			sure = -1
			draw_page())
		y += 66
	_rect(self, Vector2(174, 14), Vector2(W, H), Color("cfc4b2"), 8)
	page = _rect(self, Vector2(168, 8), Vector2(W, H), Color("efe7d6"), 8, 1, Color("b9ab98"))
	for i in range(21):
		_rect(page, Vector2(24 + i * 50.0, 8), Vector2(13, 13), INK, 7)
		_rect(page, Vector2(26.5 + i * 50.0, -8), Vector2(8, 24), Color("9a9ca6"), 4, 1, Color("50525a"))
	var ban := _rect(page, Vector2(22, 32), Vector2(W - 44, 84), INK, 4)
	var st := ColorRect.new()
	st.position = Vector2(3, 3)
	st.size = Vector2(W - 50, 78)
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/staff_banner.gdshader")
	m.set_shader_parameter("size", st.size)
	st.material = m
	ban.add_child(st)
	match section:
		"APPLICANTS":
			_head(ban, "Applicants", "HELP WANTED: %s" % ("nobody left today, new people ask every morning" if Game.applicants.is_empty()
				else "%d %s asking for work today" % [Game.applicants.size(), "person is" if Game.applicants.size() == 1 else "people are"]))
			_applicants()
		"JOB AD":
			_head(ban, "Job ad", "Looking for somebody in particular?")
			_job_ad()
		_:
			var total := 0.0
			for e in Game.employees:
				total += Game.employee_wage(e)
			_head(ban, "Your team", "Paid at closing: %s a day in all" % Mk.money(total) if total > 0.0 else "Nobody works here yet")
			_team()

func _head(ban: Control, big: String, small: String) -> void:
	_text(ban, Vector2(20, -4), 500, big, 42, Color("ffd36b"), L)
	_text(ban, Vector2(22, 54), 520, small, 15, PAPER, R)

func _bars(at: Control, e: Dictionary, p: Vector2, w: float, gap: float) -> void:
	for i in range(2):
		var lv := Staff.skill(e, i)
		var col: Color = BAD if lv < 3 else (GOOD if lv > 3 else MID)
		var y := p.y + i * gap
		_text(at, Vector2(p.x, y), w, Staff.SKILLS[e.type][i], 16, INK)
		_text(at, Vector2(p.x, y), w, Staff.words(e.type, i, lv), 16, col.darkened(0.15), R, HORIZONTAL_ALIGNMENT_RIGHT)
		var bw := (w - 16.0) / 5.0
		for k in range(5):
			_rect(at, Vector2(p.x + k * (bw + 4.0), y + 26), Vector2(bw, 9), col if k < lv else Color("ddd2c2"), 2, 1, Color(0.294, 0.223, 0.249, 0.45))

func _applicants() -> void:
	if Game.applicants.is_empty():
		_text(page, Vector2(60, 300), W - 120, "That was everybody for today. Put up a job ad, or see who walks in tomorrow morning.", 22, SOFT, R, HORIZONTAL_ALIGNMENT_CENTER)
	for i in range(Game.applicants.size()):
		var e: Dictionary = Game.applicants[i]
		var c := _rect(page, Vector2(22 + i * 345, 130), Vector2(336, 502), PAPER, 5, 2, LINE)
		_rect(c, Vector2.ZERO, Vector2(336, 40), ROLE[e.type], 5, 2, LINE)
		_text(c, Vector2(14, 6), 180, e.name, 23, PAPER, R)
		_text(c, Vector2(130, 9), 192, Data.STAFF[e.type].name.to_upper(), 18, PAPER, R, HORIZONTAL_ALIGNMENT_RIGHT)
		_portrait(c, e, Vector2(14, 50), Vector2(308, 142))
		_bars(c, e, Vector2(16, 200), 304, 44)
		_text(c, Vector2(16, 292), 300, "TRAITS", 14, SOFT, R)
		var y := 314.0
		if e.traits.is_empty():
			_text(c, Vector2(16, y), 300, "None that stand out", 16, SOFT)
		for t in e.traits:
			var tr: Dictionary = Staff.TRAITS[t]
			_rect(c, Vector2(16, y + 3), Vector2(8, 46), GOOD if tr.good else BAD, 2)
			_text(c, Vector2(34, y - 2), 290, tr.name, 18, INK, R)
			_text(c, Vector2(34, y + 23), 296, tr.desc, 15, SOFT)
			y += 60
		_rect(c, Vector2(14, 446), Vector2(156, 44), INK, 4)
		_text(c, Vector2(14, 456), 156, "$%d / day" % int(Game.employee_wage(e)), 20, Color("ffd36b"), R, HORIZONTAL_ALIGNMENT_CENTER)
		var full: bool = Game.staff_count(e.type) >= int(Data.STAFF[e.type].max)
		_button(c, Vector2(180, 446), Vector2(142, 44), "JOB TAKEN" if full else "HIRE", Color("f0b23c"), INK, func(): Game.hire_applicant(i), full, 17 if full else 22) \
			.tooltip_text = "You already have %d. Let somebody go first (Your team)." % int(Data.STAFF[e.type].max) if full else ""

func _job_ad() -> void:
	var x := 22.0
	for type in Data.STAFF:
		var id: String = type
		var s: Dictionary = Data.STAFF[type]
		var on := ad_role == id
		var c := _rect(page, Vector2(x, 140), Vector2(336, 330), PAPER, 5, 4 if on else 2, ROLE[id] if on else LINE)
		_rect(c, Vector2.ZERO, Vector2(336, 44), ROLE[id], 5)
		_text(c, Vector2(14, 8), 200, s.name, 24, PAPER, R)
		_text(c, Vector2(130, 11), 192, "%d of %d hired" % [Game.staff_count(id), s.max], 17, PAPER, R, HORIZONTAL_ALIGNMENT_RIGHT)
		_text(c, Vector2(16, 58), 304, s.desc, 17, INK)
		_text(c, Vector2(16, 232), 304, "Usually about $%d a day" % int(Game.staff_wage(id)), 16, SOFT, R)
		_button(c, Vector2(16, 270), Vector2(304, 44), "LOOKING FOR THIS ONE" if on else "PICK", ROLE[id] if on else Color("e3d8c6"), PAPER if on else INK, func():
			ad_role = id
			draw_page(), false, 18)
		x += 345
	_text(page, Vector2(30, 492), 600, "One person for each job asks for work every morning, for free. An ad brings in three people for the job you picked, right away, and they tend to be better at it. They take the place of today's applicants.", 17, INK)
	_button(page, Vector2(700, 500), Vector2(340, 60), "PUT UP THE AD  ($%d)" % int(Staff.AD_COST), Color("f0b23c"), INK, func():
		if Game.post_ad(ad_role):
			Sfx.play("kaching", -8.0)
			section = "APPLICANTS"
			draw_page(), Game.money < Staff.AD_COST, 22)

func _team() -> void:
	if Game.employees.is_empty():
		_text(page, Vector2(60, 300), W - 120, "You run the whole place yourself. Have a look at the applicants when the work piles up.", 22, SOFT, R, HORIZONTAL_ALIGNMENT_CENTER)
	for i in range(Game.employees.size()):
		var e: Dictionary = Game.employees[i]
		var c := _rect(page, Vector2(22, 126 + i * 102), Vector2(W - 44, 96), PAPER, 5, 2, LINE)
		_rect(c, Vector2.ZERO, Vector2(10, 96), ROLE[e.type], 3)
		_portrait(c, e, Vector2(18, 6), Vector2(112, 84))
		_text(c, Vector2(142, 8), 170, e.name, 22, INK, R)
		_text(c, Vector2(142, 36), 170, Data.STAFF[e.type].name, 16, ROLE[e.type], R)
		_text(c, Vector2(142, 60), 170, "$%d / day" % int(Game.employee_wage(e)), 17, INK, R)
		_bars(c, e, Vector2(300, 6), 250, 42)
		var names := []
		for t in e.get("traits", []):
			names.append(Staff.TRAITS[t].name)
		for k in range(names.size()):
			var tr: Dictionary = Staff.TRAITS[e.traits[k]]
			_rect(c, Vector2(568, 8 + k * 42), Vector2(7, 34), GOOD if tr.good else BAD, 2)
			_text(c, Vector2(582, 3 + k * 42), 220, names[k], 15, INK, R)
			_text(c, Vector2(582, 22 + k * 42), 300, tr.desc, 13, SOFT)
		if e.has("offer"):
			var k := int(e.offer)
			_text(c, Vector2(806, 4), 212, "Ready for %s: %s" % [Staff.SKILLS[e.type][k].to_lower(), Staff.words(e.type, k, mini(5, Staff.skill(e, k) + 1)).to_lower()], 13, GOOD.darkened(0.2), R)
			_button(c, Vector2(806, 42), Vector2(120, 44), "RAISE +$%d" % int(roundf(Game.staff_wage(e.type) * Staff.RAISE)), Color("f0b23c"), INK, func(): Game.answer_raise(i, true), false, 15)
			_button(c, Vector2(932, 42), Vector2(84, 44), "NOT NOW", Color("e3d8c6"), INK, func(): Game.answer_raise(i, false), false, 13)
		else:
			_button(c, Vector2(886, 26), Vector2(130, 44), "REALLY?" if sure == i else "LET GO", BAD if sure == i else Color("e3d8c6"), PAPER if sure == i else INK, func():
				if sure == i:
					sure = -1
					Game.fire(i)
				else:
					sure = i
					draw_page(), false, 17)

## Their picture: the same person you will meet in the store.
func _portrait(at: Control, e: Dictionary, p: Vector2, s: Vector2) -> void:
	var fr := _rect(at, p, s, INK, 3)
	var tex := TextureRect.new()
	tex.position = Vector2(3, 3)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex.size = s - Vector2(6, 6)
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fr.add_child(tex)
	if not e.has("look"):
		e.look = randi() % 1000000
	var sv := SubViewport.new()
	sv.size = Vector2i((s - Vector2(6, 6)) * 1.5)
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE      # a photo, not a film
	fr.add_child(sv)
	var who := Node3D.new()
	who.set_script(EmployeeScript)
	sv.add_child(who)
	who.set_process(false)
	who.dress(e.type, int(e.look))
	who.rotation.y = PI + 0.2 * (1.0 if int(e.look) % 2 else -1.0)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = ROLE[e.type].lerp(Color(0.95, 0.85, 0.75), 0.35)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(1, 0.92, 0.85)
	we.environment.ambient_light_energy = 0.6
	sv.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, 0.6, 0)
	sun.light_energy = 0.9
	sv.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 31
	cam.position = Vector3(0, minf(who.tall - 0.2, 1.72 * who.body_root.scale.y), 1.35)
	sv.add_child(cam)
	cam.make_current()
	tex.texture = sv.get_texture()
