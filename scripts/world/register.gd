extends Node3D
## Checkout counter with a customer queue.
## The front customer puts their items on the counter. The player (or a hired cashier) scans them,
## then takes cash and counts change from the drawer, or types the amount on the card terminal.
## Layout (local space): counter runs along Z; customers stand on +X, the cashier on -X.
## From the cashier's camera, +Z is screen-right.

const CLICK_LAYER := 16
const ITEMS_X := 0.18
const SCAN_POS := Vector3(ITEMS_X, 1.0, -0.02)
const BAG_POS := Vector3(ITEMS_X, 0.9755, -0.42)
const BAG_IN_X := 0.0                      # open bag's centre, along x from BAG_POS
const BAG_W := Vector2(0.21, 0.3)          # its footprint (x, z)
const BAG_H := 0.24
const TRAY_POS := Vector3(-0.24, 1.0, 0.12)
const TERM_POS := Vector3(-0.26, 1.0, 0.62)
const DRAWER_CLOSED_X := -0.22
const DRAWER_OPEN_X := -0.6
const DRAWER_Z := -0.38
const DRAWER_Y := 0.86
const DENOMS := [20.0, 10.0, 5.0, 1.0, 0.25, 0.10, 0.05, 0.01]

var main
var queue := []
var cashier = null
var cashier_t := 0.0
var player_busy := false   # true while the player is standing at the register
var screen: Label3D

# counter state for the front customer
var cust = null
var units := []            # [{name, price, node, area, scanned}]
var phase := "idle"        # idle, scan, pay_cash, change, pay_card, card, done
var given := 0.0
var change_given := []     # [{v, node}]
var cash_nodes := []
var card_node: Node3D
var card_entry := ""
var done_t := 0.0

# 3D pieces
var cam: Camera3D
var drawer: Node3D
var drawer_areas := []
var tray_root: Node3D
var items_root: Node3D
var crt: Node3D            # the screen and what's written on it
var pole: Node3D           # the customer's display
var crt_names: Label3D
var crt_prices: Label3D
var crt_head: Label3D
var crt_foot: Label3D
var crt_total: Label3D
var term_display: Label3D
var term_node: Node3D      # the card terminal (tilted); the card slides into a slot on its near end
var key_areas := []
var beep_player: AudioStreamPlayer3D
var cam_tween: Tween

# player mode UI
var overlay: Control
var ov_info: RichTextLabel
var ov_hint: Label
var ov_give: Button
var ov_clear: Button
var hover_area: Area3D

func setup(p_main) -> void:
	main = p_main
	_build_counter()
	_build_till()
	_build_drawer()
	_build_terminal()
	_build_printer()
	# change tray
	tray_root = Node3D.new()
	tray_root.position = TRAY_POS
	add_child(tray_root)
	Mk.box(tray_root, Vector3(0.2, 0.006, 0.42), Color(0.12, 0.12, 0.12), Vector3.ZERO)
	ItemVis.flat_label(tray_root, "CHANGE", 26, Vector3(-0.085, 0.004, 0), Color(0.6, 0.6, 0.6))
	items_root = Node3D.new()
	add_child(items_root)
	Mk.lit_label(self, "CHECKOUT", 48, Vector3(0.034, 2.6, 0), 0.0028).rotation.y = PI * 0.5
	Mk.box(self, Vector3(0.05, 0.25, 1.0), Mk.mat(Color(0.62, 0.47, 0.24), 0.35, 0.5), Vector3(0, 2.6, 0))
	Mk.box(self, Vector3(0.056, 0.22, 0.97), Mk.mat(Color(0.075, 0.08, 0.085), 0.4), Vector3(0, 2.6, 0))
	# hang the sign from the ceiling on two thin rods
	var top := 2.6 + 0.125
	for z in [-0.4, 0.4]:
		Mk.cyl(self, 0.008, 0.008, 3.4 - top, Color(0.55, 0.56, 0.58), Vector3(0, top + (3.4 - top) * 0.5, z), 6)
		Mk.cyl(self, 0.03, 0.03, 0.015, Color(0.55, 0.56, 0.58), Vector3(0, 3.34, z), 10)
	# the counter, till, drawer and terminal are built from hundreds of small shapes: merge what moves together
	StaticBatch.fuse(self, [drawer, term_node, printer, tray_root, items_root, crt, pole])
	StaticBatch.fuse(drawer)
	StaticBatch.fuse(term_node)
	StaticBatch.fuse(printer)
	Surf.dress(self, 1.6, [tray_root, items_root, crt])
	if Game.upgrade_level("comfy_queue") > 0:
		add_lounge()
	var body := Mk.collider(self, Vector3(0.8, 1.1, 2.4), Vector3(0, 0.55, 0))
	body.set_meta("interact", self)
	beep_player = AudioStreamPlayer3D.new()
	beep_player.stream = _make_beep()
	beep_player.volume_db = -18.0
	beep_player.bus = "SFX"
	beep_player.unit_size = 2.0
	beep_player.max_distance = 20.0
	beep_player.position = Vector3(ITEMS_X, 1.1, 0)
	add_child(beep_player)
	_update_displays()

## A realistic checkout counter: laminate cabinet with a stainless kick plate and corner trim, an
## overhanging stone-look countertop with a rounded edge, an inset mat for the shopping, a flatbed scanner with a glass window and laser lines, a paper bag standing open and an
## impulse-buy rack on the customer side.
func _build_counter() -> void:
	var lam := AquaBuild.wood_mat(Color(0.4, 0.23, 0.12), 1)
	var steel := Mk.mat(Color(0.74, 0.71, 0.66), 0.35, 0.35)
	var dark := Mk.mat(Color(0.1, 0.1, 0.11), 0.6)
	Mk.box(self, Vector3(0.76, 0.84, 2.36), lam, Vector3(0, 0.52, 0))                    # cabinet
	Mk.box(self, Vector3(0.7, 0.1, 2.3), dark, Vector3(0, 0.05, 0))                      # recessed toe kick
	Mk.box(self, Vector3(0.005, 0.1, 2.32), steel, Vector3(0.356, 0.05, 0))               # kick plate
	for z in [-1.18, 1.18]:                                                               # corner trims
		for x in [-0.38, 0.38]:
			Mk.box(self, Vector3(0.03, 0.84, 0.03), steel, Vector3(x, 0.52, z))
	# customer-side panel: two inset panels with a pinstripe
	for z in [-0.6, 0.6]:
		Mk.box(self, Vector3(0.008, 0.6, 1.06), Mk.mat(Color(0.10, 0.075, 0.06), 0.4), Vector3(0.384, 0.51, z))
		for k in range(3):
			Mk.box(self, Vector3(0.004, 0.05, 1.06), Mk.mat(Mk.STRIPES[k], 0.45, 0.0, 0.25), Vector3(0.389, 0.62 - k * 0.057, z))
	Mk.box(self, Vector3(0.006, 0.02, 2.3), Mk.mat(Color(0.85, 0.7, 0.3), 0.4, 0.6), Vector3(0.385, 0.86, 0))
	# countertop: stone-look slab with a rounded front edge and a slight overhang
	var stone := Mk.mat(Color(0.87, 0.81, 0.68), 0.22, 0.05)
	Mk.box(self, Vector3(0.86, 0.04, 2.46), stone, Vector3(0, 0.955, 0))
	for x in [-0.43, 0.43]:
		var e := Mk.cyl(self, 0.02, 0.02, 2.46, Color(0.87, 0.81, 0.68), Vector3(x, 0.955, 0), 12)
		e.rotation.x = PI * 0.5
	# where customers set their shopping down: a thin inset rubber mat with a steel edge, flat on the counter
	Mk.box(self, Vector3(0.4, 0.004, 0.98), steel, Vector3(ITEMS_X, 0.976, 0.68))
	Mk.box(self, Vector3(0.38, 0.005, 0.96), Mk.mat(Color(0.13, 0.14, 0.16), 0.92), Vector3(ITEMS_X, 0.9775, 0.68))
	# flatbed scanner: glass window with crossing red lines, and a scanner tower behind it
	Mk.box(self, Vector3(0.32, 0.014, 0.18), steel, SCAN_POS)
	Mk.box(self, Vector3(0.22, 0.016, 0.11), Mk.clear_mat(Color(0.25, 0.1, 0.1, 0.7)), SCAN_POS + Vector3(0, 0.001, 0))
	for a in [-0.5, 0.0, 0.5]:
		var ln := Mk.box(self, Vector3(0.2, 0.0025, 0.004), Mk.mat(Color(1.0, 0.1, 0.05), 0.3, 0.0, 3.0), SCAN_POS + Vector3(0, 0.0095, 0))
		ln.rotation.y = a
	Mk.box(self, Vector3(0.3, 0.17, 0.04), dark, SCAN_POS + Vector3(0, 0.09, -0.09))
	Mk.box(self, Vector3(0.2, 0.08, 0.004), Mk.clear_mat(Color(0.3, 0.08, 0.08, 0.75)), SCAN_POS + Vector3(0, 0.1, -0.068))
	# bagging: an open paper bag stands at the end of the counter, with a stack of flat ones beside it
	var bag := ItemVis.paper_bag(BAG_W, BAG_H, true)
	bag.position = BAG_POS + Vector3(BAG_IN_X, 0, 0)
	add_child(bag)
	for k in range(5):
		var flat := Mk.box(self, Vector3(0.15, 0.0035, 0.24), Mk.mat(ItemVis.KRAFT.darkened(0.03 * (k % 2)), 0.95),
			Vector3(-0.27, 0.977 + k * 0.0038, -0.42) + Vector3((k % 3) * 0.003, 0, (k % 2) * 0.004))
		flat.rotation.y = (k - 2) * 0.012
	# impulse rack on the customer side: little tubs of fish food and water conditioner
	var rack := Node3D.new()
	rack.position = Vector3(0.43, 0.3, -0.75)
	add_child(rack)
	var rack_mat := Mk.mat(Color(0.12, 0.12, 0.13), 0.6)
	Mk.box(rack, Vector3(0.016, 0.53, 0.45), rack_mat, Vector3(0.008, 0.265, 0))
	for side in [-1.0, 1.0]:
		Mk.box(rack, Vector3(0.115, 0.53, 0.012), rack_mat, Vector3(0.0735, 0.265, side * 0.231))
	var treats := ["flakes", "snack_choco", "marine_food", "snack_peanut", "cichlid_pellets"]
	treats = treats.filter(func(q): return Data.PRODUCTS.has(q))
	var facing := Node3D.new()
	facing.rotation.y = PI * 0.5
	rack.add_child(facing)
	for row in range(3):
		Mk.box(rack, Vector3(0.12, 0.008, 0.44), steel, Vector3(0.07, 0.06 + row * 0.16, 0))
		for k in range(5):
			var pid: String = treats[(row * 2 + k) % treats.size()]
			var big: Vector3 = ItemArt.snack_size(pid) if pid.begins_with("snack") else Vector3(0.056, 0.082, 0.056)
			var spot := Node3D.new()
			spot.position = Vector3(0.17 - k * 0.085, 0.064 + row * 0.16, 0.085)
			spot.scale = Vector3.ONE * minf(1.0, minf(0.072 / big.x, 0.125 / big.y))
			facing.add_child(spot)
			ItemArt.build(spot, pid, Data.PRODUCTS[pid], big, Vector3.ZERO)
	# a pendant light over the till
	Mk.cyl(self, 0.004, 0.004, 0.9, Color(0.2, 0.2, 0.2), Vector3(-0.35, 2.95, -0.75), 4)
	Mk.cyl(self, 0.03, 0.16, 0.14, Mk.mat(Color(0.85, 0.36, 0.12), 0.4, 0.1), Vector3(-0.35, 2.45, -0.75), 16)
	Mk.sphere(self, 0.05, Mk.mat(Color(1, 0.95, 0.85), 0.5, 0.0, 3.0), Vector3(-0.35, 2.39, -0.75), Vector3.ONE, 10)

const TILL_POS := Vector3(-0.13, 0.975, -0.82)
const CRT_YAW := 0.62                     # turned towards whoever is standing at the till
const CRT_LINES := 7
const CRT_SHADER := preload("res://shaders/crt.gdshader")
const TUBE_FONT := preload("res://assets/vt323.woff2")
const PHOSPHOR := Color(0.45, 1.0, 0.6)

## An eighties cash register: cream housing with wood sides and sunset stripes, rows of chunky
## coloured keys, and a green-screen monitor on top that lists what's being bought.
func _build_till() -> void:
	var cream := Color(0.85, 0.79, 0.66)
	var wood := Color(0.36, 0.2, 0.1)
	var g := Pen.new()
	var keys := Pen.new()
	var base := Transform3D(Basis(Vector3.UP, -PI * 0.5), TILL_POS)      # +z of the pens faces the cashier
	g.at = base
	keys.at = base
	g.box(Vector3(0.38, 0.05, 0.36), Vector3(0, 0.025, 0.0), cream.darkened(0.12), 0.008)
	g.box(Vector3(0.38, 0.11, 0.2), Vector3(0, 0.1, -0.08), cream, 0.012)
	var tilt := Basis(Vector3.RIGHT, 0.42)
	g.box(Vector3(0.38, 0.05, 0.19), Vector3(0, 0.077, 0.095), cream, 0.01, tilt)
	for sx in [-1.0, 1.0]:
		g.box(Vector3(0.016, 0.15, 0.35), Vector3(sx * 0.196, 0.077, -0.002), wood, 0.005)
	for k in range(3):       # stripes along the front lip
		g.box(Vector3(0.36, 0.006, 0.004), Vector3(0, 0.03 - k * 0.008, 0.181), Mk.STRIPES[k], 0.001)
	# keys: numbers in ivory, departments in colour, one big red TOTAL
	var bed := base * Transform3D(tilt, Vector3(0, 0.077, 0.095))
	keys.at = bed
	var dept := [Color(0.9, 0.48, 0.16), Color(0.93, 0.72, 0.24), Color(0.2, 0.52, 0.54), Color(0.6, 0.28, 0.16)]
	for r in range(4):
		for c in range(8):
			if c >= 6 and r >= 2:
				continue
			var col: Color = Color(0.95, 0.92, 0.84) if c < 4 else (dept[r] if c < 6 else Color(0.35, 0.33, 0.32))
			keys.box(Vector3(0.032, 0.014, 0.03), Vector3(-0.152 + c * 0.041 + (0.015 if c >= 4 else 0.0), 0.031, -0.062 + r * 0.039), col, 0.005)
	keys.box(Vector3(0.073, 0.016, 0.069), Vector3(0.1295, 0.032, 0.0355), Color(0.78, 0.16, 0.12), 0.007)
	keys.commit(self, Pen.mat(0.35))
	for q in [["TOTAL", Vector3(0.1295, 0.0405, 0.0355), 30, Color(1, 0.95, 0.85)]]:
		var kl := ItemVis.flat_label(self, q[0], q[2], Vector3.ZERO, q[3])
		kl.transform = bed * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), q[1])
		kl.pixel_size = 0.0005
	# the monitor, on a swivel foot
	var turn := Transform3D(Basis(Vector3.UP, -PI * 0.5 + CRT_YAW) * Basis(Vector3.RIGHT, -0.12), TILL_POS + Vector3(0.09, 0.36, 0.0))
	g.at = Transform3D(turn.basis, turn.origin)
	g.box(Vector3(0.46, 0.38, 0.05), Vector3(0, 0, 0.115), cream, 0.018)
	g.box(Vector3(0.44, 0.36, 0.13), Vector3(0, 0, 0.035), cream.darkened(0.06), 0.02)
	g.box(Vector3(0.34, 0.28, 0.13), Vector3(0, -0.01, -0.08), cream.darkened(0.12), 0.03)
	for k in range(6):       # cooling slots
		g.box(Vector3(0.24, 0.003, 0.012), Vector3(0, 0.1305, -0.13 + k * 0.018), Color(0.15, 0.13, 0.11), 0.0)
	var dark := Color(0.09, 0.085, 0.08)
	g.box(Vector3(0.41, 0.012, 0.012), Vector3(0, 0.166, 0.139), dark, 0.004)
	g.box(Vector3(0.41, 0.012, 0.012), Vector3(0, -0.136, 0.139), dark, 0.004)
	for sx in [-1.0, 1.0]:
		g.box(Vector3(0.012, 0.314, 0.012), Vector3(sx * 0.2, 0.015, 0.139), dark, 0.004)
	for k in range(3):
		g.box(Vector3(0.1, 0.005, 0.004), Vector3(-0.145, -0.154 - k * 0.007, 0.1405), Mk.STRIPES[k], 0.001)
	g.box(Vector3(0.024, 0.014, 0.01), Vector3(0.18, -0.162, 0.14), dark, 0.003)
	g.at = Transform3D(Basis(Vector3.UP, -PI * 0.5 + CRT_YAW), TILL_POS + Vector3(0.09, 0.0, 0.0))
	g.lathe([[0.11, 0.15], [0.11, 0.166], [0.05, 0.178], [0.05, 0.2]], cream.darkened(0.2), 20)
	# the customer's display on a post
	g.at = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.24, 0.975, -1.08))
	g.lathe([[0.05, 0.0], [0.05, 0.01], [0.013, 0.02], [0.013, 0.42]], cream.darkened(0.2), 14)
	g.box(Vector3(0.24, 0.09, 0.05), Vector3(0, 0.45, 0), cream, 0.014)
	g.box(Vector3(0.2, 0.055, 0.006), Vector3(0, 0.45, 0.024), Color(0.02, 0.05, 0.05), 0.002)
	g.commit(self, Pen.mat(0.5))
	Mk.box(self, Vector3(0.006, 0.006, 0.006), Mk.mat(Color(0.3, 1.0, 0.4), 0.3, 0.0, 2.0), turn * Vector3(0.15, -0.162, 0.141))
	crt = Node3D.new()
	add_child(crt)
	crt.transform = turn * Transform3D(Basis.IDENTITY, Vector3(0, 0.015, 0.1405))
	var glass := Mk.quad(crt, Vector2(0.392, 0.294), Color.WHITE, Vector3.ZERO)
	var m := ShaderMaterial.new()
	m.shader = CRT_SHADER
	glass.material_override = m
	crt_head = _tube(crt, Vector3(-0.182, 0.137, 0.002), 44, PHOSPHOR.lightened(0.35))
	crt_names = _tube(crt, Vector3(-0.182, 0.105, 0.002), 44, PHOSPHOR)
	crt_prices = _tube(crt, Vector3(0.182, 0.105, 0.002), 44, PHOSPHOR, HORIZONTAL_ALIGNMENT_RIGHT)
	crt_foot = _tube(crt, Vector3(-0.182, -0.087, 0.002), 44, PHOSPHOR.lightened(0.35))
	crt_total = _tube(crt, Vector3(0.182, -0.087, 0.002), 44, PHOSPHOR.lightened(0.35), HORIZONTAL_ALIGNMENT_RIGHT)
	pole = Node3D.new()
	add_child(pole)
	screen = Mk.label(pole, "OPEN", 48, Vector3(0.2685, 1.425, -1.08), Color(0.35, 1.0, 0.9))
	screen.rotation.y = PI * 0.5
	screen.font = TUBE_FONT
	screen.pixel_size = 0.0009
	screen.outline_size = 0

func _tube(at: Node3D, pos: Vector3, size: int, col: Color, side := HORIZONTAL_ALIGNMENT_LEFT) -> Label3D:
	var l := Mk.label(at, "", size, pos, col)
	l.font = TUBE_FONT
	l.pixel_size = 0.00062
	l.outline_size = 0
	l.line_spacing = 0
	l.horizontal_alignment = side
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	return l

## The till's screen: a line for every item rung up (same things together), and what's to pay.
func _update_crt() -> void:
	var rows := []           # [name, how many, price of all of them]
	for u in units:
		if u.scanned:
			if not rows.is_empty() and rows[-1][0] == u.name and is_equal_approx(rows[-1][2] / rows[-1][1], u.price):
				rows[-1][1] += 1
				rows[-1][2] += u.price
			else:
				rows.append([u.name, 1, u.price])
	var names := []
	var prices := []
	for r in rows.slice(maxi(0, rows.size() - CRT_LINES)):
		var count := " x%d" % r[1] if r[1] > 1 else ""
		names.append(String(r[0]).to_upper().left(20 - count.length()) + count)
		prices.append(Mk.money(r[2]))
	var n := 0
	for u in units:
		n += int(u.scanned)
	crt_names.text = "\n".join(names)
	crt_prices.text = "\n".join(prices)
	if cust == null:
		crt_head.text = Game.store_name.to_upper().left(26)
		crt_names.text = "REGISTER 1\n\n%s" % ("NEXT CUSTOMER PLEASE" if Game.store_open else "CLOSED")
		crt_foot.text = "READY_"
		crt_total.text = ""
		return
	crt_head.text = "SALE          ITEMS %d/%d" % [n, units.size()]
	var foot := ["TOTAL"]
	var sums := [Mk.money(scanned_total())]
	match phase:
		"scan":
			foot.append("SCAN ITEMS_")
			sums.append("")
		"pay_cash", "change":
			foot.append("CASH %s" % Mk.money(given) if phase == "change" else "CASH")
			sums.append("CHANGE %s" % Mk.money(change_due()) if phase == "change" else "")
		"pay_card", "card":
			foot.append("CARD")
			sums.append(_entry_text() if phase == "card" else "")
		"done":
			foot.append("PAID - THANK YOU")
			sums.append("")
	crt_foot.text = "\n".join(foot)
	crt_total.text = "\n".join(sums)

func _build_drawer() -> void:
	drawer = Node3D.new()
	drawer.position = Vector3(DRAWER_CLOSED_X, DRAWER_Y, DRAWER_Z)
	add_child(drawer)
	Mk.box(drawer, Vector3(0.36, 0.01, 0.5), Color(0.15, 0.15, 0.16), Vector3(0, -0.04, 0))
	Mk.box(drawer, Vector3(0.02, 0.1, 0.52), Color(0.22, 0.22, 0.24), Vector3(-0.19, 0.0, 0))  # front panel
	Mk.box(drawer, Vector3(0.02, 0.012, 0.12), Color(0.6, 0.6, 0.62), Vector3(-0.205, 0.0, 0))  # handle
	for s in [-1, 1]:
		Mk.box(drawer, Vector3(0.36, 0.08, 0.01), Color(0.2, 0.2, 0.22), Vector3(0, 0.0, s * 0.25))
	Mk.box(drawer, Vector3(0.008, 0.07, 0.5), Color(0.2, 0.2, 0.22), Vector3(0.02, 0.0, 0))
	for i in range(DENOMS.size()):
		var v: float = DENOMS[i]
		var row := 0 if i < 4 else 1   # bills at the back, coins at the front
		var col := i % 4
		var cz := -0.1875 + col * 0.125
		var cx := 0.1 if row == 0 else -0.085
		if col > 0:
			Mk.box(drawer, Vector3(0.17, 0.07, 0.006), Color(0.2, 0.2, 0.22), Vector3(cx, 0.0, cz - 0.0625))
		for k in range(3):
			var piece := ItemVis.money_piece(v)
			if row == 0:
				piece.position = Vector3(cx + k * 0.006, -0.034 + k * 0.0015, cz)
				piece.rotation.y = PI * 0.5 + (k - 1) * 0.03   # long side front-to-back, like a real till
			else:
				piece.position = Vector3(cx - 0.03 + k * 0.03, -0.034, cz + (k % 2) * 0.02 - 0.01)
			drawer.add_child(piece)
		# value tag: on the bill clip for notes, leaning on the divider behind the coins, so the
		# drawer's own walls never hide it
		var tag := Node3D.new()
		tag.position = Vector3(0.1, -0.012, cz) if row == 0 else Vector3(-0.012, -0.004, cz)
		tag.rotation.z = 0.35 if row == 0 else 0.8
		drawer.add_child(tag)
		var tag_col: Color = ItemVis.BILL_COLORS[v].darkened(0.45) if row == 0 else Color(0.13, 0.14, 0.17)
		Mk.box(tag, Vector3(0.046, 0.003, 0.1), Mk.mat(tag_col, 0.6), Vector3.ZERO)
		var lab := ItemVis.flat_label(tag, ItemVis.denom_text(v), 56, Vector3(0, 0.0025, 0), Color(1, 1, 1))
		var a := _clickable(drawer, Vector3(0.16, 0.08, 0.115), Vector3(cx, -0.01, cz), add_change.bind(v),
			"Take %s for change" % ItemVis.denom_text(v))
		drawer_areas.append(a)
	_set_areas(drawer_areas, false)

func _build_terminal() -> void:
	var t := Node3D.new()
	t.position = TERM_POS + Vector3(0, 0.045, 0)
	t.rotation.z = 0.45   # tilted toward the cashier
	add_child(t)
	term_node = t
	# it sits on a wedge-shaped stand with a weighted foot, wired to the till
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := [Vector2(-0.07, 0.0), Vector2(0.078, 0.0), Vector2(0.078, 0.083), Vector2(-0.07, 0.0125)]
	for z in [-0.07, 0.07]:
		for tri in ([[0, 1, 2], [0, 2, 3]] if z > 0.0 else [[0, 2, 1], [0, 3, 2]]):
			for q in [tri[0], tri[2], tri[1]]:
				st.set_normal(Vector3(0, 0, signf(z)))
				st.add_vertex(Vector3(side[q].x, side[q].y, z))
	for e in [[1, 2, Vector3.RIGHT], [3, 0, Vector3.LEFT]]:
		var a: Vector2 = side[e[0]]
		var b: Vector2 = side[e[1]]
		var z0: float = 0.07
		for v in [Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(b.x, b.y, -z0), Vector3(a.x, a.y, z0), Vector3(b.x, b.y, -z0), Vector3(a.x, a.y, -z0)]:
			st.set_normal(e[2])
			st.add_vertex(v)
	var stand := MeshInstance3D.new()
	stand.mesh = st.commit()
	var grey := Mk.mat(Color(0.17, 0.17, 0.185), 0.55)
	grey.cull_mode = BaseMaterial3D.CULL_DISABLED
	stand.material_override = grey
	stand.position = TERM_POS
	add_child(stand)
	Mk.box(self, Vector3(0.18, 0.008, 0.18), Color(0.1, 0.1, 0.11), TERM_POS + Vector3(0.004, 0.004, 0))
	var wire := [Vector3(0.078, 0.012, -0.03), Vector3(0.13, 0.004, -0.12), Vector3(0.16, 0.004, -0.42), Vector3(0.15, 0.004, -0.95), Vector3(0.1, 0.02, -1.27)]
	for k in range(wire.size() - 1):
		var from: Vector3 = TERM_POS + wire[k]
		var to: Vector3 = TERM_POS + wire[k + 1]
		var c := Mk.cyl(self, 0.0035, 0.0035, from.distance_to(to) + 0.004, Color(0.06, 0.06, 0.065), (from + to) * 0.5, 6)
		c.basis = Basis(Quaternion(Vector3.UP, (to - from).normalized()))
	# chip-card slot on the near end, facing the cashier
	Mk.box(t, Vector3(0.012, 0.012, 0.075), Color(0.2, 0.2, 0.22), Vector3(-0.092, 0.016, 0))
	Mk.box(t, Vector3(0.004, 0.0045, 0.062), Color(0.01, 0.01, 0.01), Vector3(-0.0985, 0.016, 0))
	Mk.box(t, Vector3(0.18, 0.03, 0.2), Color(0.12, 0.12, 0.13), Vector3(0, 0.015, 0))
	Mk.box(t, Vector3(0.05, 0.002, 0.16), Color(0.05, 0.12, 0.08), Vector3(0.055, 0.031, 0))
	term_display = ItemVis.flat_label(t, "", 22, Vector3(0.055, 0.033, 0), Color(0.4, 1, 0.6))
	term_display.pixel_size = 0.0006
	var keys := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "C", "0", "OK"]
	for k in range(keys.size()):
		@warning_ignore("integer_division")
		var r := k / 3
		var c := k % 3
		var kx := 0.012 - r * 0.026
		var kz := -0.045 + c * 0.045
		var col := Color(0.85, 0.85, 0.85)
		if keys[k] == "C":
			col = Color(0.9, 0.35, 0.3)
		elif keys[k] == "OK":
			col = Color(0.35, 0.8, 0.4)
		Mk.box(t, Vector3(0.02, 0.008, 0.036), col, Vector3(kx, 0.033, kz))
		var lab := ItemVis.flat_label(t, keys[k], 24, Vector3(kx, 0.038, kz), Color(0.05, 0.05, 0.05))
		lab.pixel_size = 0.0005
		key_areas.append(_clickable(t, Vector3(0.024, 0.02, 0.04), Vector3(kx, 0.035, kz), key_press.bind(keys[k]),
			"Press %s" % keys[k]))
	_set_areas(key_areas, false)

func add_lounge() -> void:
	if has_node("Lounge"):
		return
	var l := Node3D.new()
	l.name = "Lounge"
	add_child(l)
	# waiting bench: padded seat and back on steel legs, facing the counter
	var p := Pen.new()
	var o := Vector3(2.6, 0, 2.4)
	var teal := Color(0.1, 0.42, 0.45)
	for k in range(3):
		var z := (k - 1) * 0.55
		p.box(Vector3(0.48, 0.09, 0.53), o + Vector3(0, 0.44, z), teal, 0.035)
		p.box(Vector3(0.08, 0.4, 0.53), o + Vector3(0.24, 0.72, z), teal, 0.035, Basis(Vector3.BACK, -0.14))
	p.commit(l, Pen.mat(0.55))
	var st := Pen.new()
	for sz in [-1.0, 1.0]:
		for sx in [-1.0, 1.0]:
			st.tube([o + Vector3(sx * 0.2, 0.02, sz * 0.7), o + Vector3(sx * 0.18, 0.4, sz * 0.7)], 0.014, Color(0.75, 0.76, 0.78), 10)
		st.tube([o + Vector3(-0.2, 0.39, sz * 0.7), o + Vector3(0.2, 0.39, sz * 0.7), o + Vector3(0.26, 0.86, sz * 0.7)], 0.013, Color(0.75, 0.76, 0.78), 10)
	st.commit(l, Pen.mat(0.25, 0.85))
	# TV on the wall behind the counter
	Mk.box(l, Vector3(0.05, 0.78, 1.3), Color(0.04, 0.04, 0.045), Vector3(-1.95, 2.42, -1.75))
	Mk.box(l, Vector3(0.004, 0.72, 1.24), Mk.mat(Color(0.08, 0.35, 0.62), 0.2, 0.0, 0.9), Vector3(-1.923, 2.42, -1.75))
	var t := Mk.label(l, "RELAX...\nyou're next!", 60, Vector3(-1.918, 2.42, -1.75), Color(0.95, 1, 1))
	t.rotation.y = PI * 0.5

# ------------------------------------------------------------------ queue
func customer_spot() -> Vector3:
	return global_position + Vector3(0.75, 0, 0.6)

func cashier_spot() -> Vector3:
	return global_position + Vector3(-0.8, 0, 0.0)

func queue_spot(i: int) -> Vector3:
	if i == 0:
		return customer_spot()
	return global_position + Vector3(0.75 + (i - 1) * 0.8, 0, 1.6)

func join(c) -> int:
	queue.append(c)
	return queue.size() - 1

func leave(c) -> void:
	if c == cust:
		_clear_counter()
	var i := queue.find(c)
	if i >= 0:
		queue.remove_at(i)
		for k in range(queue.size()):
			queue[k].move_in_queue(k)

func front_waiting():
	if queue.is_empty():
		return null
	var c = queue[0]
	if is_instance_valid(c) and c.state == "waiting":
		return c
	return null

## Completes payment for the front customer. received = money actually kept by the store.
const PRINTER_POS := Vector3(-0.2, 1.0, -1.125)
var printer: Node3D

## Thermal receipt printer next to the register.
func _build_printer() -> void:
	printer = Node3D.new()
	printer.position = PRINTER_POS
	add_child(printer)
	Mk.box(printer, Vector3(0.15, 0.09, 0.15), Color(0.16, 0.16, 0.18), Vector3(0, 0.045, 0))
	Mk.box(printer, Vector3(0.15, 0.02, 0.12), Color(0.24, 0.24, 0.27), Vector3(-0.01, 0.1, 0))  # lid
	Mk.box(printer, Vector3(0.012, 0.004, 0.1), Color(0.05, 0.05, 0.05), Vector3(0.055, 0.112, 0))  # paper slot
	Mk.box(printer, Vector3(0.008, 0.008, 0.008), Mk.mat(Color(0.2, 1.0, 0.3), 0.3, 0.0, 2.0), Vector3(0.076, 0.07, 0.05))
	Mk.box(printer, Vector3(0.004, 0.01, 0.03), Color(0.3, 0.3, 0.32), Vector3(0.076, 0.05, -0.03))   # feed button

## Prints the customer's receipt: the paper feeds out of the slot line by line, tears off and
## goes to the customer.
func _print_receipt(c) -> void:
	if printer == null:
		return
	var lines := ["%s" % Game.store_name.to_upper(), "Day %d  %s" % [Game.day, Game.fmt_time(Game.minutes)], "--------------"]
	var total := 0.0
	for it in c.cart:
		var price: float = it.price * it.qty
		total += price
		lines.append("%s x%d  %s" % [Data.item_name(it.id).left(16), it.qty, Mk.money(price)])
	lines.append("--------------")
	lines.append("TOTAL  %s" % Mk.money(total))
	lines.append("PAID: %s" % ("CASH" if c.pays_cash else "CARD"))
	lines.append("Thank you!")
	var length := 0.06 + lines.size() * 0.012
	var paper := Node3D.new()
	paper.position = Vector3(0.055, 0.112, 0)
	printer.add_child(paper)
	var strip := Mk.box(paper, Vector3(0.002, length, 0.08), Color(0.97, 0.97, 0.94), Vector3(0, length * 0.5, 0))
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var txt := Label3D.new()
	txt.text = "\n".join(lines)
	txt.font_size = 22
	txt.pixel_size = 0.00045
	txt.modulate = Color(0.1, 0.1, 0.1)
	txt.outline_size = 0
	txt.position = Vector3(0.0015, length * 0.5, 0)
	txt.rotation.y = PI * 0.5
	paper.add_child(txt)
	paper.scale = Vector3(1, 0.02, 1)
	Sfx.play_3d("printer", global_position + PRINTER_POS, -15.0 if player_busy else -23.0)
	var tw := paper.create_tween()
	tw.tween_property(paper, "scale", Vector3.ONE, 0.9)   # feeding out
	tw.tween_interval(0.35)
	var dest: Vector3 = (c.global_position + Vector3(0, 1.0, 0)) if is_instance_valid(c) else global_position + Vector3(0.6, 1.1, 0)
	tw.tween_callback(func():
		if is_instance_valid(paper):
			paper.reparent(get_parent(), true))
	tw.tween_property(paper, "global_position", dest, 0.45).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(paper, "scale", Vector3.ONE * 0.4, 0.45)
	tw.tween_callback(paper.queue_free)

func finish(c, received: float) -> void:
	_print_receipt(c)
	Game.earn(received)
	Game.today.customers += 1
	Game.track("customers")
	Sfx.play_3d("kaching", global_position + Vector3(0, 1.2, 0), -16.0 if player_busy else -22.0)
	for it in c.cart:
		if it.kind == "fish":
			Game.today.fish_sold += it.qty
			Game.track("fish_sold", it.qty)
			if Data.FISH[it.id].water == "salt":
				Game.track("salt_sold", it.qty)
		else:
			Game.today.items_sold += it.qty
			Game.track("items_sold", it.qty)
	leave(c)
	c.finish_checkout()

# ------------------------------------------------------------------ counter
func _put_items_on_counter(c) -> void:
	_clear_counter()
	cust = c
	c.set_hands("counter")
	var n := 0
	for it in c.cart:
		var reps := 1 if it.kind == "fish" else int(it.qty)
		for _q in range(reps):
			var price: float = it.price * (it.qty if it.kind == "fish" else 1)
			var nm: String = Data.item_name(it.id)
			if it.kind == "fish" and int(it.qty) > 1:
				nm = "%s x%d" % [nm, it.qty]
			var node := ItemVis.cart_item(it)
			var sc := 0.75 if (it.kind == "product" and Data.PRODUCTS[it.id].size in ["l", "xl"]) else 1.0
			node.scale = Vector3.ONE * sc
			node.position = _counter_slot(n)
			node.rotation.y = -PI * 0.5 + randf_range(-0.3, 0.3)      # labels towards the cashier
			items_root.add_child(node)
			var u := {"name": nm, "price": price, "node": node, "scanned": false}
			u["area"] = _clickable(node, Vector3(0.16, 0.24, 0.14) / sc, Vector3(0, 0.1, 0) / sc,
				scan_unit.bind(units.size()), "Scan %s (%s)" % [nm, Mk.money(price)])
			units.append(u)
			n += 1
	phase = "scan"
	_update_displays()

func _counter_slot(n: int) -> Vector3:
	@warning_ignore("integer_division")
	var row := n / 6         # six zig-zag along the mat, the next six fill the gaps, more go on top
	var side := 1.0 if (n + row) % 2 == 0 else -1.0
	return Vector3(ITEMS_X + side * 0.095, 0.98 + (row / 2) * 0.1, 0.28 + (n % 6) * 0.158)

func _clear_counter() -> void:
	_taken()
	for ch in items_root.get_children():
		ch.queue_free()
	units.clear()
	cash_nodes.clear()
	if card_node != null and is_instance_valid(card_node) and card_node.get_parent() == term_node:
		card_node.queue_free()   # it was moved into the terminal, so clearing the counter misses it
	card_node = null
	_clear_tray()
	_close_drawer()
	_set_areas(key_areas, false)
	card_entry = ""
	given = 0.0
	cust = null
	phase = "idle"
	hover_area = null
	if player_busy:
		_view("overview")
	_update_displays()

func scanned_total() -> float:
	var t := 0.0
	for u in units:
		if u.scanned:
			t += u.price
	return snappedf(t, 0.01)

func all_scanned() -> bool:
	for u in units:
		if not u.scanned:
			return false
	return not units.is_empty()

func scan_unit(i: int) -> void:
	if phase != "scan" or i < 0 or i >= units.size() or units[i].scanned:
		return
	var u: Dictionary = units[i]
	u.scanned = true
	_set_areas([u.area], false)
	_beep()
	var node: Node3D = u.node
	var k := 0
	for w in units:
		if w.scanned:
			k += 1
	# into the open bag: six to a layer (2 across, 3 along), smaller so they sit inside its walls
	@warning_ignore("integer_division")
	var layer := (k - 1) / 6
	var slot := (k - 1) % 6
	var dest := BAG_POS + Vector3(BAG_IN_X + (slot % 2 - 0.5) * 0.09, 0.07 + mini(layer, 1) * 0.08,
		(int(slot / 2) - 1) * 0.085)
	var tw := node.create_tween()
	tw.tween_property(node, "position", SCAN_POS + Vector3(0, 0.08, 0), 0.18)
	tw.tween_property(node, "position", dest, 0.22)
	tw.parallel().tween_property(node, "scale", node.scale * 0.72, 0.22)
	_update_displays()
	if all_scanned():
		_start_payment()

func _start_payment() -> void:
	var c = cust
	var total: float = c.total()
	if c.pays_cash:
		if not c.has_meta("given"):
			var opts := [ceilf(total), ceilf(total / 5.0) * 5.0, ceilf(total / 10.0) * 10.0, ceilf(total / 20.0) * 20.0,
				ceilf(total / 50.0) * 50.0, ceilf(total / 100.0) * 100.0]
			var g: float = opts[randi() % opts.size()]
			if g < total:
				g += 1.0
			c.set_meta("given", g)
		given = c.get_meta("given")
		phase = "pay_cash"
		var pieces := ItemVis.breakdown(given)
		var root := Node3D.new()
		items_root.add_child(root)
		_offer(root)
		cash_nodes = [root]
		var nb := 0
		var nc := 0
		for v in pieces:
			var p := ItemVis.money_piece(v)
			if ItemVis.is_coin(v):
				@warning_ignore("integer_division")
				p.position = Vector3(0.012 - (nc / 4) * 0.04, 0.004 + nb * 0.003, -0.06 + (nc % 4) * 0.042)
				nc += 1
			else:
				p.position = Vector3(-nb * 0.024, nb * 0.003, nb * 0.006)   # fanned toward you, values showing
				p.rotation.y = nb * 0.06
				nb += 1
			root.add_child(p)
		_clickable(root, Vector3(0.24, 0.08, 0.26), Vector3(-0.04, 0.02, 0.0), take_cash, "Take the customer's %s" % Mk.money(given))
		c.say("Here's %s." % Mk.money(given), 2.5)
	else:
		phase = "pay_card"
		card_node = Node3D.new()
		items_root.add_child(card_node)
		_offer(card_node)
		card_node.scale = Vector3.ONE * 1.4
		Mk.box(card_node, Vector3(0.054, 0.003, 0.086), Color(0.15, 0.35, 0.8), Vector3(0, 0.0015, 0))
		Mk.box(card_node, Vector3(0.012, 0.0035, 0.016), Color(0.9, 0.8, 0.3), Vector3(0.008, 0.0015, -0.02))
		_clickable(card_node, Vector3(0.12, 0.05, 0.14), Vector3.ZERO, take_card, "Take the card and use the terminal")
		c.say("Card, please.", 2.0)
	_update_displays()

## The customer holds their card or cash out over the counter; it stays in their hand until it's taken.
var offered: Node3D
func _offer(n: Node3D) -> void:
	offered = n
	n.rotation = Vector3(0, 0, 0.55)   # tipped toward the cashier
	cust.reaching = true
	_follow_hand()

func _follow_hand() -> void:
	if offered == null or not is_instance_valid(offered) or cust == null or cust.holds.size() < 2:
		return
	offered.global_position = cust.holds[1].global_position + global_basis * Vector3(-0.045, 0.025, 0)

func _taken() -> void:
	offered = null
	if cust != null and is_instance_valid(cust):
		cust.reaching = false

## Cash: the customer's money goes into the drawer and the drawer opens.
func take_cash() -> void:
	if phase != "pay_cash":
		return
	_snd("bill", -14.0)
	_taken()
	for n in cash_nodes:
		var tw: Tween = n.create_tween()
		tw.tween_property(n, "position", Vector3(DRAWER_OPEN_X, DRAWER_Y + 0.05, DRAWER_Z), 0.3)
		tw.tween_callback(n.queue_free)
	cash_nodes.clear()
	phase = "change"
	_open_drawer()
	if player_busy:
		_view("cash")
	_update_displays()

func change_due() -> float:
	if cust == null:
		return 0.0
	return snappedf(given - cust.total(), 0.01)

func change_counted() -> float:
	var t := 0.0
	for c in change_given:
		t += c.v
	return snappedf(t, 0.01)

func add_change(v: float) -> void:
	if phase != "change":
		return
	_snd("coin" if ItemVis.is_coin(v) else "bill", -15.0 if ItemVis.is_coin(v) else -13.0, randf_range(0.95, 1.08))
	var p := ItemVis.money_piece(v)
	var nb := 0
	var nc := 0
	for c in change_given:
		if ItemVis.is_coin(c.v):
			nc += 1
		else:
			nb += 1
	if ItemVis.is_coin(v):
		@warning_ignore("integer_division")
		p.position = Vector3(-0.045 + (nc / 6) * 0.045, 0.004, -0.16 + (nc % 6) * 0.05)
	else:
		p.position = Vector3(0.045, 0.004 + nb * 0.0025, -0.12 + nb * 0.035)
	tray_root.add_child(p)
	var start := tray_root.to_local(drawer.to_global(Vector3(0, 0, 0)))
	var end_pos := p.position
	p.position = start
	p.create_tween().tween_property(p, "position", end_pos, 0.15)
	var entry := {"v": v, "node": p}
	change_given.append(entry)
	_clickable(p, Vector3(0.07, 0.03, 0.14) if not ItemVis.is_coin(v) else Vector3(0.05, 0.03, 0.05), Vector3.ZERO,
		remove_change.bind(p), "Put %s back" % ItemVis.denom_text(v))
	_update_displays()

func remove_change(node: Node3D) -> void:
	for i in range(change_given.size()):
		if change_given[i].node == node:
			change_given.remove_at(i)
			node.queue_free()
			break
	_relayout_tray()
	_update_displays()

func _relayout_tray() -> void:
	var nb := 0
	var nc := 0
	for c in change_given:
		var p: Node3D = c.node
		if ItemVis.is_coin(c.v):
			@warning_ignore("integer_division")
			p.position = Vector3(-0.045 + (nc / 6) * 0.045, 0.004, -0.16 + (nc % 6) * 0.05)
			nc += 1
		else:
			p.position = Vector3(0.045, 0.004 + nb * 0.0025, -0.12 + nb * 0.035)
			nb += 1

func _clear_tray() -> void:
	for c in change_given:
		if is_instance_valid(c.node):
			c.node.queue_free()
	change_given.clear()

func clear_tray() -> void:
	_clear_tray()
	_update_displays()

## Hands the counted change to the customer and completes the sale.
func give_change() -> void:
	if phase != "change" or cust == null:
		return
	var c = cust
	var due := change_due()
	var counted := change_counted()
	var diff := snappedf(counted - due, 0.01)
	if absf(diff) < 0.005:
		Game.emit_signal("notify", "Perfect change!", Color(0.5, 1, 0.6))
		Game.track("perfect_change")
		c.set_meta("perfect_change", true)
	elif diff > 0:
		Game.emit_signal("notify", "You gave %s too much change!" % Mk.money(diff), Color(1, 0.7, 0.4))
	else:
		Game.emit_signal("notify", "You short-changed the customer by %s! They're annoyed." % Mk.money(-diff),
			Color(1, 0.5, 0.4))
		c.complaints.append("Wrong change")
		Game.change_rep(-2.0)
		Game.complain("Wrong change")
		c.happy = false
	_beep(1500.0)
	finish(c, given - counted)

const CARD_OUT := Vector3(-0.16, 0.016, 0.0)    # lined up in front of the slot (terminal space)
const CARD_IN := Vector3(-0.072, 0.016, 0.0)     # pushed in: about a third still sticks out

## The card flies over to the terminal, lines up chip-first and slides into the slot.
func _insert_card() -> void:
	card_node.reparent(term_node, true)
	# the card's own click zone would now sit over the keypad and swallow clicks on the number keys
	for a in card_node.find_children("*", "Area3D", false, false):
		a.collision_layer = 0
		a.set_meta("base_scale", Vector3.ONE)
		if a.has_meta("hi"):
			a.get_meta("hi").visible = false
	if hover_area != null and is_instance_valid(hover_area) and hover_area.get_parent() == card_node:
		hover_area = null
	var tw := card_node.create_tween()
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(card_node, "position", CARD_OUT, 0.3)
	tw.parallel().tween_property(card_node, "rotation", Vector3(0, -PI * 0.5, 0), 0.3)
	tw.parallel().tween_property(card_node, "scale", Vector3.ONE, 0.3)
	tw.tween_property(card_node, "position", CARD_IN, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): _beep(1500.0, 0.03))

## Approved: the card pops back out of the slot.
func _eject_card() -> void:
	if card_node == null or not is_instance_valid(card_node) or card_node.get_parent() != term_node:
		return
	var tw := card_node.create_tween()
	tw.tween_interval(0.15)
	tw.tween_property(card_node, "position", CARD_OUT + Vector3(0.02, 0, 0), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Card: zoom in on the terminal and type the total.
func take_card() -> void:
	if phase != "pay_card":
		return
	_taken()
	if card_node:
		_insert_card()
	phase = "card"
	card_entry = ""
	_set_areas(key_areas, true)
	if player_busy:
		_view("card")
	_update_displays()

func key_press(k: String) -> void:
	if phase != "card":
		return
	_beep(2200.0, 0.04)
	if k == "C":
		card_entry = ""
	elif k == "OK":
		var cents := int(card_entry) if card_entry != "" else -1
		var want := int(round(cust.total() * 100.0))
		if cents == want:
			phase = "done"
			done_t = 0.7
			term_display.text = "APPROVED"
			_beep(1800.0, 0.25)
			_eject_card()
			_set_areas(key_areas, false)
			return
		Game.emit_signal("notify", "Wrong amount entered - the total is %s." % Mk.money(cust.total()), Color(1, 0.6, 0.4))
		card_entry = ""
	elif card_entry.length() < 7:
		card_entry += k
		card_entry = str(int(card_entry))
		if card_entry == "0":
			card_entry = ""
	_update_displays()

func _entry_text() -> String:
	var cents := int(card_entry) if card_entry != "" else 0
	return "$%d.%02d" % [cents / 100, cents % 100]

func _open_drawer() -> void:
	create_tween().tween_property(drawer, "position:x", DRAWER_OPEN_X, 0.4).set_trans(Tween.TRANS_SINE)
	_snd("drawer", -15.0)
	_set_areas(drawer_areas, true)

func _close_drawer() -> void:
	if drawer == null:
		return
	if drawer.position.x > lerpf(DRAWER_CLOSED_X, DRAWER_OPEN_X, 0.5) == (DRAWER_OPEN_X > DRAWER_CLOSED_X):
		_snd("drawer", -18.0, 0.9)
	create_tween().tween_property(drawer, "position:x", DRAWER_CLOSED_X, 0.35).set_trans(Tween.TRANS_SINE)
	_set_areas(drawer_areas, false)

func _update_displays() -> void:
	if crt == null or term_display == null:
		return
	_update_crt()
	match phase:
		"card":
			term_display.text = _entry_text()
		"done":
			pass
		"pay_card":
			term_display.text = "INSERT CARD"
		_:
			term_display.text = "WELCOME"
	_refresh_overlay()

# ------------------------------------------------------------------ cashier & per-frame
func _process(delta: float) -> void:
	if cashier != null and not is_instance_valid(cashier):
		cashier = null
	if cust != null and not is_instance_valid(cust):
		_clear_counter()
	var c = front_waiting()
	if c != null and cust != c:
		_put_items_on_counter(c)
	_follow_hand()
	if player_busy and overlay != null and hover_area != null and Engine.get_process_frames() % 6 == 0:
		_update_hover(get_viewport().get_mouse_position())      # things move out from under a mouse that keeps still
	if phase == "done":
		done_t -= delta
		if done_t <= 0.0 and cust != null:
			finish(cust, cust.total())
	elif cust != null and cashier != null and not player_busy:
		cashier_t += delta * _cashier_pace()
		if cashier_t >= 0.7:
			cashier_t = 0.0
			_cashier_step()
	else:
		cashier_t = 0.0
	# the customer's side shows what they owe
	var say := Mk.money(scanned_total()) if cust != null else ("OPEN" if Game.store_open else "CLOSED")
	if screen.text != say:
		screen.text = say
		if cust == null:
			_update_crt()

func _cashier_pace() -> float:
	if cashier.pause_t > 0.0:
		return 0.0
	var e: Dictionary = cashier.info
	if Staff.has(e, "chatterbox") and phase == "scan" and not cust.has_meta("chatted"):
		cust.set_meta("chatted", true)
		if randf() < 0.3:
			cashier.say(["How are your fish doing?", "I have a goldfish at home, you know!", "Lovely weather, isn't it?"].pick_random(), 3.5)
			cashier.pause_t = 3.5
	return Staff.pace(Staff.skill(e, 0)) * (1.25 if Staff.has(e, "quick_hands") else 1.0)

## A hired cashier works through the same steps automatically.
func _cashier_step() -> void:
	match phase:
		"scan":
			for i in range(units.size()):
				if not units[i].scanned:
					scan_unit(i)
					return
		"pay_cash":
			take_cash()
		"change":
			for v in ItemVis.breakdown(change_due(), false):
				add_change(v)
			give_change()
		"pay_card":
			take_card()
		"card":
			card_entry = str(int(round(cust.total() * 100.0)))
			key_press("OK")

# ------------------------------------------------------------------ player mode
func get_prompt(_player, _hit := Vector3.ZERO) -> String:
	if cashier != null:
		return "[E] Take over the register from %s" % cashier.info.name
	var c = front_waiting()
	if c == null:
		return "[E] Stand at the register (no customers waiting)"
	return "[E] Check out customer (%d items)" % c.item_count()

func interact(player, action: String, _hit := Vector3.ZERO) -> void:
	if action != "interact":
		return
	if player.held != null:
		Game.emit_signal("notify", "Put the box down first (Q).", Color(1, 0.8, 0.4))
		return
	enter_player_mode()

func enter_player_mode() -> void:
	_build_overlay()
	overlay.set_meta("on_close", exit_player_mode)
	main.hud._open(overlay)
	player_busy = true
	if cam == null:
		# created on demand: a camera added at startup would steal the view from the player
		cam = Camera3D.new()
		cam.fov = 60
		cam.near = 0.02
		add_child(cam)
	cam.make_current()
	_view("overview", true)
	if phase == "change":
		_view("cash", true)
	elif phase == "card":
		_view("card", true)
	_update_displays()

func exit_player_mode() -> void:
	player_busy = false
	overlay = null
	hover_area = null
	if main.player and main.player.cam:
		main.player.cam.make_current()

func _view(which: String, instant := false) -> void:
	var from := Vector3(-1.2, 1.85, 0.08)
	var at := Vector3(0.05, 0.95, 0.0)
	match which:
		"cash":
			from = Vector3(-1.05, 1.6, -0.2)
			at = Vector3(-0.35, 0.88, -0.2)
		"card":
			from = Vector3(-0.72, 1.35, TERM_POS.z)
			at = Vector3(-0.22, 0.98, TERM_POS.z)
	var t := Transform3D(Basis.looking_at(at - from, Vector3.UP), from)
	if cam_tween:
		cam_tween.kill()
	if instant:
		cam.transform = t
	else:
		cam_tween = create_tween()
		cam_tween.tween_property(cam, "transform", t, 0.35).set_trans(Tween.TRANS_SINE)

func _build_overlay() -> void:
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := Fun.game_panel("Cash Register", "coin", Fun.PINK, 380, Vector2(1600 - 394, 62))
	overlay.add_child(r[0])
	var v: VBoxContainer = r[1]
	ov_info = RichTextLabel.new()
	ov_info.bbcode_enabled = true
	ov_info.fit_content = true
	ov_info.scroll_active = false
	ov_info.custom_minimum_size = Vector2(360, 0)
	ov_info.add_theme_font_size_override("normal_font_size", 23)
	ov_info.add_theme_font_size_override("bold_font_size", 28)
	v.add_child(ov_info)
	var hb := HBoxContainer.new()
	ov_give = Button.new()
	ov_give.text = "Give change [Enter]"
	ov_give.pressed.connect(give_change)
	ov_clear = Button.new()
	ov_clear.text = "Clear tray"
	ov_clear.pressed.connect(clear_tray)
	var leave_b := Button.new()
	leave_b.text = "Step away [Esc]"
	leave_b.pressed.connect(main.hud.close_panel)
	Fun.key(ov_give, Fun.GREEN)
	Fun.key(ov_clear, Fun.ORANGE)
	Fun.key(leave_b, Color(1, 1, 1, 0.16))
	for b in [ov_give, ov_clear, leave_b]:
		b.focus_mode = Control.FOCUS_NONE
		Fun.juice(b)
		b.add_theme_font_size_override("font_size", 19)
		hb.add_child(b)
	v.add_child(hb)
	var hint_pc := PanelContainer.new()
	hint_pc.position = Vector2(560, 820)
	hint_pc.custom_minimum_size = Vector2(480, 0)
	hint_pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(hint_pc)
	ov_hint = Label.new()
	ov_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov_hint.add_theme_font_size_override("font_size", 23)
	ov_hint.add_theme_color_override("font_color", Fun.INK)
	hint_pc.add_theme_stylebox_override("panel", Fun.card())
	hint_pc.add_child(ov_hint)
	hint_pc.visible = false

func _refresh_overlay() -> void:
	if overlay == null or not is_instance_valid(overlay):
		return
	var t := ""
	if cust == null:
		t = "Waiting for the next customer..."
	else:
		var left := 0
		for u in units:
			if not u.scanned:
				left += 1
		t += "Total: [b]%s[/b]\n" % Mk.money(scanned_total())
		match phase:
			"scan":
				t += "[color=#bfe0ff]Click each item on the counter to scan it (%d left).[/color]" % left
			"pay_cash":
				t += "[color=#a0ffa0]Customer pays CASH. Click their cash.[/color]"
			"change":
				var due := change_due()
				var counted := change_counted()
				var col := "#a0ffa0" if absf(counted - due) < 0.005 else ("#ffd080" if counted < due else "#ff9080")
				t += "Paid: %s\nChange due: [b]%s[/b]\n[color=%s]Change in tray: %s[/color]\n" % [
					Mk.money(given), Mk.money(due), col, Mk.money(counted)]
				t += "[color=#bfe0ff]Click bills and coins in the drawer. Click the tray to put one back.[/color]"
			"pay_card":
				t += "[color=#a0ffa0]Customer pays by CARD. Click their card, or just type the total with your number keys.[/color]"
			"card":
				t += "Typed: [b]%s[/b]\n[color=#bfe0ff]Type the total on the keypad (or your number keys), then OK / Enter.[/color]" \
					% _entry_text()
			"done":
				t += "[color=#a0ffa0]Approved![/color]"
	ov_info.text = t
	ov_give.visible = phase == "change"
	ov_clear.visible = phase == "change"

func _unhandled_input(event: InputEvent) -> void:
	if not player_busy or overlay == null:
		return
	if event is InputEventMouseMotion:
		_update_hover(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var a := _pick(event.position)
		if a != null:
			a.get_meta("act").call()
			get_viewport().set_input_as_handled()
			_update_hover(event.position)

## Keyboard entry for the card terminal (and Enter to hand over change). Handled in _input so a focused
## on-screen button can't swallow the keys. Typing a digit while the card is still on the counter
## takes the card for you, so you can go straight to typing the amount.
func _input(event: InputEvent) -> void:
	if not player_busy or overlay == null or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var kc: int = event.keycode
	var digit := _key_digit(event)
	if phase == "pay_card" and (digit != "" or kc == KEY_ENTER or kc == KEY_KP_ENTER):
		take_card()
		if digit == "":
			get_viewport().set_input_as_handled()
			return
	if phase == "card":
		if digit != "":
			key_press(digit)
		elif kc == KEY_BACKSPACE:
			card_entry = card_entry.left(card_entry.length() - 1)
			_update_displays()
		elif kc == KEY_DELETE or kc == KEY_C:
			key_press("C")
		elif kc == KEY_ENTER or kc == KEY_KP_ENTER:
			key_press("OK")
		else:
			return
		get_viewport().set_input_as_handled()
	elif phase == "change" and (kc == KEY_ENTER or kc == KEY_KP_ENTER):
		give_change()
		get_viewport().set_input_as_handled()

## The digit a key press types ("" if none): number row, numpad, or the typed character on any layout.
static func _key_digit(e: InputEventKey) -> String:
	if e.unicode >= 48 and e.unicode <= 57:
		return char(e.unicode)
	for kc in [e.keycode, e.physical_keycode]:
		if kc >= KEY_0 and kc <= KEY_9:
			return str(kc - KEY_0)
		if kc >= KEY_KP_0 and kc <= KEY_KP_9:
			return str(kc - KEY_KP_0)
	return ""

func _pick(mp: Vector2) -> Area3D:
	var from := cam.project_ray_origin(mp)
	var to := from + cam.project_ray_normal(mp) * 4.0
	var q := PhysicsRayQueryParameters3D.create(from, to, CLICK_LAYER)
	q.collide_with_areas = true
	q.collide_with_bodies = false
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not (hit.collider is Area3D) or not hit.collider.has_meta("act"):
		return null
	return hit.collider

func _update_hover(mp: Vector2) -> void:
	var a := _pick(mp)
	if a != hover_area:
		# highlight with a soft glow box on the hovered button only. (Scaling the object used to grow the
		# whole terminal or drawer, which moved the button out from under the mouse: it flickered.)
		if hover_area != null and is_instance_valid(hover_area) and hover_area.has_meta("hi"):
			hover_area.get_meta("hi").visible = false
		hover_area = a
		if a != null and a.has_meta("hi"):
			a.get_meta("hi").visible = true
		if ov_hint:
			ov_hint.text = a.get_meta("hint") if a != null else ""
			ov_hint.get_parent().visible = a != null

static var _hi_mat: StandardMaterial3D

# ------------------------------------------------------------------ helpers
func _clickable(parent: Node3D, size: Vector3, pos: Vector3, act: Callable, hint: String) -> Area3D:
	var a := Area3D.new()
	a.collision_layer = CLICK_LAYER
	a.collision_mask = 0
	a.monitoring = false
	a.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	a.add_child(cs)
	a.set_meta("act", act)
	a.set_meta("hint", hint)
	a.set_meta("vis", parent)
	a.set_meta("base_scale", parent.scale)
	if _hi_mat == null:
		_hi_mat = StandardMaterial3D.new()
		_hi_mat.albedo_color = Color(1.0, 0.95, 0.5, 0.22)
		_hi_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_hi_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_hi_mat.emission_enabled = true
		_hi_mat.emission = Color(1.0, 0.9, 0.4)
		_hi_mat.emission_energy_multiplier = 0.6
		_hi_mat.no_depth_test = false
	var hi := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = size * 1.04
	hi.mesh = hm
	hi.material_override = _hi_mat
	hi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hi.visible = false
	a.add_child(hi)
	a.set_meta("hi", hi)
	parent.add_child(a)
	return a

func _set_areas(list: Array, on: bool) -> void:
	for a in list:
		if is_instance_valid(a):
			a.collision_layer = CLICK_LAYER if on else 0
			if not on and a.has_meta("hi"):
				a.get_meta("hi").visible = false
				if a == hover_area:
					hover_area = null

func _beep(freq := 1600.0, dur := 0.09) -> void:
	if beep_player == null:
		return
	beep_player.pitch_scale = freq / 1600.0
	beep_player.volume_db = (-18.0 if dur >= 0.08 else -22.0) - (0.0 if player_busy else 8.0)
	beep_player.play()

## Register sounds: full volume when you're working the till, quieter and from the counter when a
## hired cashier is (so it doesn't blast across the whole store all day).
func _snd(name: String, vol: float, pitch := 1.0) -> void:
	if player_busy:
		Sfx.play(name, vol, pitch)
	else:
		Sfx.play_3d(name, global_position + Vector3(ITEMS_X, 1.05, 0), vol - 10.0, pitch)

func _make_beep() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.1)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var env := minf(1.0, float(n - i) / 300.0) * minf(1.0, i / 100.0)
		var s := int(sin(TAU * 1600.0 * i / rate) * 9000.0 * env)
		data.encode_s16(i * 2, s)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w
