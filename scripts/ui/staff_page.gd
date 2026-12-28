class_name StaffPage
extends Control
## The Staff app on the computer: the applicants, the job ad and your team.

const R := preload("res://assets/ui_head.tres")
const EmployeeScript := preload("res://scripts/world/employee.gd")
const INK := Fun.INK
const SOFT := Fun.SOFT
const PAPER := Fun.PAPER
const GOOD := Color(0.1, 0.58, 0.27)
const BAD := Fun.RED
const MID := Color(0.86, 0.5, 0.02)
const ROLE := {"cashier": Fun.PINK, "aquarist": Fun.TEAL, "stocker": Fun.PURPLE}
const ROLE_PIC := {"cashier": "coin", "aquarist": "fish", "stocker": "box"}
const W := 1222.0
const H := 566.0
const CARD := 396.0             # three cards and the gaps between them
const STEP := 413.0

static var section := "APPLICANTS"
static var ad_role := "cashier"
var sure := -1             # "Let go" asks once more
var page: Control
var drawn := ""            # what is on the page now; time passing doesn't redraw it

func _ready() -> void:
	custom_minimum_size = Vector2(W, H)
	Game.state_changed.connect(_maybe)
	draw_page()

func _maybe() -> void:
	if _state() != drawn:
		draw_page()

func _state() -> String:
	return str([section, ad_role, sure, Game.employees, Game.applicants, Game.money >= Staff.AD_COST, Game.expansion])

func _rect(at: Control, p: Vector2, s: Vector2, c: Color, rad := 0) -> Panel:
	var n := Panel.new()
	n.position = p
	n.size = s
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.add_theme_stylebox_override("panel", Fun.flat(c, rad, 0.0))
	at.add_child(n)
	return n

func _card(p: Vector2, s: Vector2) -> Panel:
	var n := _rect(page, p, s, PAPER)
	n.add_theme_stylebox_override("panel", Fun.card(PAPER, 0.0))
	return n

func _text(at: Control, p: Vector2, w: float, t: String, sz: int, c: Color, bold := false, al := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = al
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	if bold:
		l.add_theme_font_override("font", R)
	l.position = p
	l.size = Vector2(w, 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	at.add_child(l)
	return l

func _button(at: Control, p: Vector2, s: Vector2, t: String, c: Color, ink: Color, cb: Callable, off := false, sz := 15) -> Button:
	var b := Button.new()
	b.text = t
	b.disabled = off
	b.focus_mode = Control.FOCUS_NONE
	Fun.key(b, c, ink, 2.0)
	b.add_theme_font_override("font", R)
	b.add_theme_font_size_override("font_size", sz)
	b.position = p
	b.size = s
	b.pressed.connect(cb)
	Fun.juice(b)
	at.add_child(b)
	return b

const QUIET := Color(0.87, 0.875, 0.895)

func draw_page() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	drawn = _state()
	page = Control.new()
	page.size = Vector2(W, H)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(page)
	var x := 0.0
	for t in [["Applicants", "APPLICANTS", 128.0], ["Job ad", "JOB AD", 96.0], ["Your team", "YOUR TEAM", 118.0]]:
		var id: String = t[1]
		var here := id == section
		_button(page, Vector2(x, 0), Vector2(t[2], 42), t[0], PAPER if here else Color(1, 1, 1, 0.14), INK if here else Color.WHITE, func():
			section = id
			sure = -1
			draw_page())
		x += t[2] + 10.0
	var say := ""
	match section:
		"APPLICANTS":
			say = "Nobody left today. New people ask every morning." if Game.applicants.is_empty() \
				else "%d %s asking for work today" % [Game.applicants.size(), "person is" if Game.applicants.size() == 1 else "people are"]
			_applicants()
		"JOB AD":
			say = "Looking for somebody in particular?"
			_job_ad()
		_:
			var total := 0.0
			for e in Game.employees:
				total += Game.employee_wage(e)
			say = "Paid at closing: %s a day in all" % Mk.money(total) if total > 0.0 else "Nobody works here yet"
			_team()
	_text(page, Vector2(x + 10.0, 11), 600, say, 15, Color(1, 1, 1, 0.8))

func _bars(at: Control, e: Dictionary, p: Vector2, w: float, gap: float) -> void:
	for i in range(2):
		var lv := Staff.skill(e, i)
		var col: Color = BAD if lv < 3 else (GOOD if lv > 3 else MID)
		var y := p.y + i * gap
		_text(at, Vector2(p.x, y), w, Staff.SKILLS[e.type][i], 14, INK)
		_text(at, Vector2(p.x, y), w, Staff.words(e.type, i, lv), 14, col, true, HORIZONTAL_ALIGNMENT_RIGHT)
		var bw := (w - 16.0) / 5.0
		for k in range(5):
			_rect(at, Vector2(p.x + k * (bw + 4.0), y + 23), Vector2(bw, 6), col if k < lv else QUIET, 3)

func _applicants() -> void:
	if Game.applicants.is_empty():
		_text(page, Vector2(200, 250), W - 400, "That was everybody for today. Put up a job ad, or see who walks in tomorrow morning.", 19, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
	for i in range(Game.applicants.size()):
		var e: Dictionary = Game.applicants[i]
		var c := _card(Vector2(i * STEP, 56), Vector2(CARD, 506))
		_portrait(c, e, Vector2(12, 12), Vector2(CARD - 24.0, 150))
		_text(c, Vector2(18, 170), 220, e.name, 21, INK, true)
		_role(c, e.type, Vector2(CARD - 18.0, 172))
		_bars(c, e, Vector2(18, 206), CARD - 36.0, 42)
		var y := 298.0
		if e.traits.is_empty():
			_text(c, Vector2(18, y), 300, "No traits that stand out", 14, SOFT)
		for t in e.traits:
			var tr: Dictionary = Staff.TRAITS[t]
			_rect(c, Vector2(18, y + 7), Vector2(9, 9), GOOD if tr.good else BAD, 5)
			_text(c, Vector2(36, y), 330, tr.name, 15, INK, true)
			_text(c, Vector2(36, y + 21), CARD - 54.0, tr.desc, 13, SOFT)
			y += 64
		_text(c, Vector2(18, 459), 150, "$%d" % int(Game.employee_wage(e)), 23, INK, true)
		_text(c, Vector2(76 if Game.employee_wage(e) < 100.0 else 90, 467), 100, "a day", 14, SOFT)
		var full: bool = Game.staff_count(e.type) >= int(Data.STAFF[e.type].max)
		_button(c, Vector2(CARD - 168.0, 452), Vector2(150, 42), "Job taken" if full else "Hire", Fun.GREEN, Color.WHITE, func(): Game.hire_applicant(i), full, 16) \
			.tooltip_text = "You already have %d. Let somebody go first (Your team)." % int(Data.STAFF[e.type].max) if full else ""

## The name of the job on a coloured pill that ends at `right`.
func _role(at: Control, type: String, right: Vector2) -> void:
	var chip := Fun.chip(Data.STAFF[type].name, ROLE[type], Color.WHITE, ROLE_PIC[type], 13)
	chip.position = right - Vector2(130, 0)
	chip.size = Vector2(130, 28)
	at.add_child(chip)

func _job_ad() -> void:
	var x := 0.0
	for type in Data.STAFF:
		var id: String = type
		var s: Dictionary = Data.STAFF[type]
		var on := ad_role == id
		var c := _card(Vector2(x, 56), Vector2(CARD, 340))
		if on:
			var sb: StyleBoxFlat = c.get_theme_stylebox("panel")
			sb.set_border_width_all(3)
			sb.border_color = ROLE[id]
		var b := Fun.badge(ROLE_PIC[id], ROLE[id], 56)
		b.position = Vector2(18, 18)
		c.add_child(b)
		_text(c, Vector2(88, 19), 260, s.name, 22, INK, true)
		_text(c, Vector2(88, 48), 260, "%d of %d hired" % [Game.staff_count(id), s.max], 14, SOFT)
		_text(c, Vector2(18, 92), CARD - 36.0, s.desc, 15, INK)
		_text(c, Vector2(18, 254), CARD - 36.0, "Usually about $%d a day" % int(Game.staff_wage(id)), 14, SOFT, true)
		_button(c, Vector2(18, 284), Vector2(CARD - 36.0, 42), "Looking for this one" if on else "Pick", ROLE[id] if on else QUIET, Color.WHITE if on else INK, func():
			ad_role = id
			draw_page())
		x += STEP
	_text(page, Vector2(4, 416), 740, "One person for each job asks for work every morning, for free. An ad brings in three people for the job you picked, right away, and they tend to be better at it. They take the place of today's applicants.", 15, Color(1, 1, 1, 0.85))
	_button(page, Vector2(STEP * 2.0, 418), Vector2(CARD, 54), "Put up the ad  ($%d)" % int(Staff.AD_COST), Fun.BLUE, Color.WHITE, func():
		if Game.post_ad(ad_role):
			Sfx.play("kaching", -8.0)
			section = "APPLICANTS"
			draw_page(), Game.money < Staff.AD_COST, 18)

func _team() -> void:
	if Game.employees.is_empty():
		_text(page, Vector2(200, 250), W - 400, "You run the whole place yourself. Have a look at the applicants when the work piles up.", 19, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
	for i in range(Game.employees.size()):
		var e: Dictionary = Game.employees[i]
		var c := _card(Vector2(0, 54 + i * 102), Vector2(W, 96))
		_portrait(c, e, Vector2(8, 8), Vector2(112, 80))
		_text(c, Vector2(136, 10), 190, e.name, 19, INK, true)
		_text(c, Vector2(136, 36), 190, Data.STAFF[e.type].name, 14, (ROLE[e.type] as Color).darkened(0.1), true)
		_text(c, Vector2(136, 60), 190, "$%d a day" % int(Game.employee_wage(e)), 14, SOFT)
		_bars(c, e, Vector2(330, 11), 280, 40)
		for k in range(e.get("traits", []).size()):
			var tr: Dictionary = Staff.TRAITS[e.traits[k]]
			_rect(c, Vector2(642, 16 + k * 42), Vector2(8, 8), GOOD if tr.good else BAD, 4)
			_text(c, Vector2(658, 9 + k * 42), 270, tr.name, 14, INK, true)
			_text(c, Vector2(658, 27 + k * 42), 300, tr.desc, 12, SOFT)
		if e.has("offer"):
			var k := int(e.offer)
			_text(c, Vector2(962, 9), 250, "Ready for %s: %s" % [Staff.SKILLS[e.type][k].to_lower(), Staff.words(e.type, k, mini(5, Staff.skill(e, k) + 1)).to_lower()], 12, GOOD, true)
			_button(c, Vector2(962, 46), Vector2(130, 40), "Raise +$%d" % int(roundf(Game.staff_wage(e.type) * Staff.RAISE)), Fun.GREEN, Color.WHITE, func(): Game.answer_raise(i, true), false, 14)
			_button(c, Vector2(1100, 46), Vector2(106, 40), "Not now", QUIET, INK, func(): Game.answer_raise(i, false), false, 14)
		else:
			_button(c, Vector2(1080, 28), Vector2(126, 40), "Really?" if sure == i else "Let go", BAD if sure == i else QUIET, Color.WHITE if sure == i else INK, func():
				if sure == i:
					sure = -1
					Game.fire(i)
				else:
					sure = i
					draw_page(), false, 14)

## Their picture: the same person you will meet in the store.
func _portrait(at: Control, e: Dictionary, p: Vector2, s: Vector2) -> void:
	var fr := _rect(at, p, s, INK, 14)
	var tex := TextureRect.new()
	tex.position = Vector2.ZERO
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex.size = s
	tex.material = ShaderMaterial.new()
	tex.material.shader = preload("res://shaders/round_photo.gdshader")
	tex.material.set_shader_parameter("size", s)
	tex.material.set_shader_parameter("rad", 14.0)
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fr.add_child(tex)
	if not e.has("look"):
		e.look = randi() % 1000000
	var sv := SubViewport.new()
	sv.size = Vector2i(s * 1.5)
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
	we.environment.background_color = ROLE[e.type].lerp(Color(0.95, 0.96, 1.0), 0.45)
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
