extends Node3D
## A display aquarium on a stand. Owns its fish, plants, decorations and water simulation.

const FishScript := preload("res://scripts/world/fish.gd")
const STAND_H := 0.8

var main
var fdata: Dictionary
var td: Dictionary        # tank state (fdata.tank)
var spec: Dictionary
var W := 1.0
var D := 0.4
var H := 0.5
var water_h := 0.45
var water_root: Node3D
var water_mat: ShaderMaterial
var back_mat: ShaderMaterial
var glass_mat: ShaderMaterial
var front_glass: MeshInstance3D
var substrate: MeshInstance3D
var light: SpotLight3D          # the tank light, shining straight down through the water
var spill: OmniLight3D          # soft glow the lit tank throws on the room around it
var rays: Array = []            # light shafts in the water
const RAYS_SHADER := preload("res://shaders/light_rays.gdshader")
var light_strip: MeshInstance3D
var hood_pivot: Node3D           # hinge at the back of the lid
var _hood_tw: Tween
var info_label: Label3D
var warn_label: Label3D
var equip_root: Node3D
var fish_nodes := []
var plant_nodes := []
var decor_nodes := []
var food_bits := []
var _food_turn := 0
const WATER_LAYER := 1 << 11
const GLASS_LAYER := 1 << 12
var rings := []              # [where, when, how strong] the last touches of the surface, for what floats on it
var skin: MultiMeshInstance3D
var water_t := 0.0           # seconds, for the gusts of the current
var wiggles := {}
var plants_move := PlantMotion.new(self)   # how the plants lean, rock and part around fish
var body: StaticBody3D
var egg_nodes := []
var courtship := Courtship.new(self)      # leads the pairs that are courting, spawning or minding eggs
var broods := BroodCare.new(self)       # parents and their fry
var _eggs_seen := []

func setup(p_main, p_fdata: Dictionary) -> void:
	main = p_main
	fdata = p_fdata
	td = fdata.tank
	spec = Data.FIXTURES[fdata.type]
	W = spec.w
	D = spec.d
	H = spec.h
	water_h = H - 0.04   # filled to just under the rim
	_build()
	rebuild_contents()

func _build_stand() -> void:
	StandBuild.make(self, W + 0.08, STAND_H, D + 0.08, is_salt())

## The bead of silicone in each corner that holds the panes together: smoothed with a thumb, so it is hollow and a bit
## uneven. Clear and slightly milky; black on the reef tanks.
func _build_silicone() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(W * 1000.0) + int(D * 77.0)
	var low := STAND_H + 0.012
	var tall := H - 0.004
	var rows := int(tall / 0.02)
	const ARC := 5
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var corner := Vector3(sx * (W * 0.5 - 0.0035), 0, sz * (D * 0.5 - 0.0035))
			var grid := []
			var leg := 0.0075
			for j in range(rows + 1):
				leg = clampf(leg + rng.randf_range(-0.0006, 0.0006), 0.0066, 0.0086)
				var row := []
				for k in range(ARC + 1):
					var a := PI * 0.5 * k / ARC                       # hollow: a quarter of a circle, seen from the water
					var mid := Vector2(leg, leg)
					var q := mid - Vector2(cos(a), sin(a)) * leg
					row.append([corner + Vector3(-sx * q.x, low + tall * j / rows, -sz * q.y), Vector3(-sx * cos(a), 0, -sz * sin(a))])
				grid.append(row)
			for j in range(rows):
				for k in range(ARC):
					var quad := [grid[j][k], grid[j][k + 1], grid[j + 1][k + 1], grid[j + 1][k]]
					for i in [0, 1, 2, 0, 2, 3]:
						st.set_normal(quad[i][1])
						st.add_vertex(quad[i][0])
	var m := StandardMaterial3D.new()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.03, 0.03, 0.035) if is_salt() else Color(0.55, 0.63, 0.65, 0.34)
	m.roughness = 0.32
	m.metallic_specular = 0.45
	if not is_salt():
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.render_priority = 1
	var mi := Mk._mi(st.commit(), m, Vector3.ZERO, self)
	mi.name = "Silicone"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func is_salt() -> bool:
	return spec.water == "salt"

func _build() -> void:
	_build_stand()
	# glass
	var gy := STAND_H + H * 0.5 + 0.01
	glass_mat = ShaderMaterial.new()
	glass_mat.shader = GLASS_SHADER
	glass_mat.set_shader_parameter("half_size", Vector3(W * 0.5, H * 0.5, D * 0.5))
	glass_mat.set_shader_parameter("center_y", gy)
	front_glass = Mk.box(self, Vector3(W, H, 0.008), glass_mat, Vector3(0, gy, D * 0.5))
	front_glass.layers = GLASS_LAYER
	Mk.box(self, Vector3(W, H, 0.008), glass_mat, Vector3(0, gy, -D * 0.5))
	Mk.box(self, Vector3(0.008, H, D), glass_mat, Vector3(W * 0.5, gy, 0))
	Mk.box(self, Vector3(0.008, H, D), glass_mat, Vector3(-W * 0.5, gy, 0))
	Mk.box(self, Vector3(W, 0.012, D), Color(0.1, 0.1, 0.1), Vector3(0, STAND_H + 0.006, 0))
	_build_silicone()
	# painted background on the back pane
	back_mat = ShaderMaterial.new()
	back_mat.shader = preload("res://shaders/tank_back.gdshader")
	back_mat.set_shader_parameter("color", Color(0.035, 0.045, 0.055) if not is_salt() else Color(0.03, 0.045, 0.075))
	Mk.box(self, Vector3(W - 0.01, H - 0.01, 0.003), back_mat, Vector3(0, gy, -D * 0.5 - 0.006))
	water_root = Node3D.new()
	water_root.position = Vector3(0, STAND_H + 0.012, 0)
	add_child(water_root)
	water_mat = ShaderMaterial.new()
	water_mat.shader = preload("res://shaders/water_body.gdshader")
	water_mat.set_shader_parameter("half_size", Vector3(W - 0.012, water_h, D - 0.012) * 0.5)
	if is_salt():
		water_mat.set_shader_parameter("deep", Color(0.02, 0.07, 0.15))
	var tint := ShaderMaterial.new()
	tint.shader = preload("res://shaders/water_tint.gdshader")
	tint.set_shader_parameter("half_size", Vector3(W - 0.012, water_h, D - 0.012) * 0.5)
	if Sfx.can_smooth():           # the Compatibility renderer draws this far too dark
		water_mat.next_pass = tint
	var water := Mk.box(water_root, Vector3(W - 0.012, water_h, D - 0.012), water_mat, Vector3(0, water_h * 0.5, 0))
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.layers = WATER_LAYER
	var bm := BoxMesh.new()        # finely divided on top, so it can sink and pile up
	bm.size = Vector3(W - 0.014, 0.05, D - 0.014)
	bm.subdivide_width = int(W / 0.013)
	bm.subdivide_depth = int(D / 0.013)
	substrate = Mk._mi(bm, Mk.mat(Color.WHITE), Vector3(0, 0.025, 0), water_root)
	_build_mirrors()
	# hood + light
	var before := get_child_count()
	_build_hood()
	light_strip = Mk.box(self, Vector3(W * 0.86, 0.004, D * 0.5), Color.WHITE, Vector3(0, STAND_H + H + 0.009, 0.0))
	# the lid and its light panel hang on a hinge along the back edge so it can flip open for feeding
	hood_pivot = Node3D.new()
	hood_pivot.position = Vector3(0, STAND_H + H + 0.04, -D * 0.5 - 0.012)
	var parts := []
	for i in range(before, get_child_count()):
		parts.append(get_child(i))
	add_child(hood_pivot)
	for c in parts:
		if c is Node3D and c.get_meta("hood_part", true):
			remove_child(c)
			hood_pivot.add_child(c)
			c.position -= hood_pivot.position
	StaticBatch.fuse(hood_pivot, [light_strip])
	Surf.dress(hood_pivot, 2.4, [light_strip])
	light = SpotLight3D.new()
	light.position = Vector3(0, STAND_H + H - 0.01, 0.0)
	light.rotation.x = -PI * 0.5
	light.spot_range = H + STAND_H * 0.5
	light.spot_angle = clampf(rad_to_deg(atan(W * 0.6 / (H * 0.85))), 35.0, 75.0)
	light.spot_angle_attenuation = 0.6
	light.spot_attenuation = 0.6
	light.shadow_enabled = false
	light.shadow_bias = 0.006              # everything here is small: the usual settings swallow the shadow of a leaf
	light.shadow_normal_bias = 0.25
	light.shadow_blur = 0.8
	light.light_size = 0.012               # crisp next to the leaf, softer further away
	light.light_cull_mask = 0xFFFFF & ~WATER_LAYER
	add_child(light)
	spill = OmniLight3D.new()
	spill.light_cull_mask = 0xFFFFF & ~GLASS_LAYER & ~WATER_LAYER       # algae on the glass would burn out into a white-green spot
	spill.position = Vector3(0, STAND_H + H * 0.5, D * 0.5 + 0.15)
	spill.omni_range = maxf(W, 0.8) * 1.4
	spill.omni_attenuation = 1.6
	spill.shadow_enabled = false
	spill.light_specular = 0.0   # only a soft wash: no bright highlight dot on the front glass
	add_child(spill)
	# shafts of light hanging in the water
	for k in range(3):
		var q := QuadMesh.new()
		q.size = Vector2(W * 0.94, water_h - 0.06)
		var rm := ShaderMaterial.new()
		rm.shader = RAYS_SHADER
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = rm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(0, 0.05 + (water_h - 0.06) * 0.5, D * (0.25 - 0.25 * k))
		mi.rotation.y = (k - 1) * 0.12
		water_root.add_child(mi)
		rays.append(mi)
	equip_root = Node3D.new()
	add_child(equip_root)
	info_label = Mk.label(self, "", 48, Vector3(0, StandBuild.BOARD_Y, D * 0.5 + 0.04 + StandBuild.BOARD_OUT))
	info_label.font = preload("res://assets/vt323.woff2")
	info_label.outline_size = 0
	info_label.modulate = Color(1.0, 0.86, 0.5)
	warn_label = Mk.label(self, "", 40, Vector3(0, STAND_H + H + 0.25, 0), Color(1, 0.5, 0.3), true)
	body = Mk.collider(self, Vector3(W + 0.1, STAND_H + H + 0.06, D + 0.1), Vector3(0, (STAND_H + H) * 0.5, 0))
	body.set_meta("interact", self)

# ------------------------------------------------------------------ geometry helpers (water-local space)
## Hood: satin black plastic with a lip over the glass rim, rounded top edges, a hinged feeding
## flap with a handle, vents, and a power cord running down the back. The frosted light panel
## underneath is the light_strip.
func _build_hood() -> void:
	var y0 := STAND_H + H + 0.01
	var shell := _matte(Color(0.07, 0.07, 0.08))        # satin plastic: no glaring white patch under the shop lights
	var trim := Mk.mat(Color(0.03, 0.03, 0.035), 0.6)
	Mk.box(self, Vector3(W + 0.036, 0.02, D + 0.036), shell, Vector3(0, y0 + 0.01, 0))            # lip over the rim
	Mk.box(self, Vector3(W + 0.012, 0.03, D - 0.012), shell, Vector3(0, y0 + 0.032, 0))         # body
	for z in [-1.0, 1.0]:                                                                         # rounded long edges
		var e := Mk.cyl(self, 0.012, 0.012, W + 0.012, shell, Vector3(0, y0 + 0.035, z * (D * 0.5 - 0.006)), 10)
		e.rotation.z = PI * 0.5
	Mk.box(self, Vector3(W + 0.012, 0.012, D - 0.012), shell, Vector3(0, y0 + 0.041, 0))         # top
	# hinged feeding flap at the front, with its seam and a little pull handle
	var fw := minf(W * 0.38, 0.32)
	var fz := D * 0.18
	Mk.box(self, Vector3(fw, 0.003, D * 0.3), _matte(Color(0.09, 0.09, 0.1)), Vector3(0, y0 + 0.048, fz))
	for sx in [-1.0, 1.0]:
		Mk.box(self, Vector3(0.002, 0.004, D * 0.3), trim, Vector3(sx * fw * 0.5, y0 + 0.048, fz))
	Mk.box(self, Vector3(fw, 0.004, 0.002), trim, Vector3(0, y0 + 0.048, fz - D * 0.15))
	var hinge := Mk.cyl(self, 0.003, 0.003, fw * 0.9, Mk.mat(Color(0.5, 0.5, 0.52), 0.3, 0.7), Vector3(0, y0 + 0.05, fz - D * 0.15), 6)
	hinge.rotation.z = PI * 0.5
	var handle := Mk.box(self, Vector3(0.04, 0.006, 0.01), Mk.mat(Color(0.12, 0.12, 0.13), 0.3, 0.2), Vector3(0, y0 + 0.052, fz + D * 0.14))
	handle.rotation.x = -0.25
	# vents at the back corners and the power cord
	for sx in [-1.0, 1.0]:
		for k in range(4):
			Mk.box(self, Vector3(0.05, 0.002, 0.003), trim, Vector3(sx * (W * 0.5 - 0.06), y0 + 0.048, -D * 0.3 + k * 0.012))
	var cord_x := W * 0.5 - 0.1
	var cord := Mk.cyl(self, 0.003, 0.003, H * 0.9, Color(0.05, 0.05, 0.05), Vector3(cord_x, y0 - H * 0.45, -D * 0.5 - 0.02), 6)
	cord.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cord.set_meta("hood_part", false)     # the cord stays put when the lid opens

static var _matte_mats := {}
static func _matte(c: Color) -> StandardMaterial3D:
	if not _matte_mats.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.78
		m.metallic_specular = 0.22
		_matte_mats[c] = m
	return _matte_mats[c]

## Flips the lid up on its back hinge (feeding) or lowers it again.
var _lid_open := false
func set_hood_open(open: bool, angle := -1.35) -> void:
	_lid_open = open
	_light_surface()
	if hood_pivot == null:
		return
	if _hood_tw:
		_hood_tw.kill()
	_hood_tw = create_tween()
	_hood_tw.tween_property(hood_pivot, "rotation:x", angle if open else 0.0, 0.45 if open else 0.35) \
		.set_trans(Tween.TRANS_BACK if not open else Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	Sfx.play_3d("drop", global_position + Vector3(0, STAND_H + H, 0), -22.0, 1.6 if open else 1.3)

func floor_y() -> float:
	return 0.05

func clamp_point(p: Vector3, m: float) -> Vector3:
	var mx := maxf(W * 0.5 - 0.02 - m, 0.01)
	var mz := maxf(D * 0.5 - 0.02 - m * 0.4, 0.01)
	return Vector3(clampf(p.x, -mx, mx), clampf(p.y, floor_y() + 0.01 + m * 0.3, water_h - 0.015 - m * 0.2),
		clampf(p.z, -mz, mz))

func random_point(zone: String, m: float) -> Vector3:
	var y := randf_range(floor_y() + 0.03, water_h - 0.03)
	if zone == "top":
		y = randf_range(water_h * 0.55, water_h - 0.03)
	elif zone == "bottom":
		y = randf_range(floor_y() + 0.01, floor_y() + 0.06)
	var pt := clamp_point(Vector3(randf_range(-W * 0.5, W * 0.5), y, randf_range(-D * 0.5, D * 0.5)), m)
	for i in range(6):
		if not inside_decor(pt, m * 0.4):
			break
		pt = clamp_point(Vector3(randf_range(-W * 0.5, W * 0.5), y, randf_range(-D * 0.5, D * 0.5)), m)
	return clamp_point(push_out_of_decor(pt, m * 0.4), m)

## A hiding spot inside a decoration: {"pt", "door", "node"} in water space, or null.
func get_hide_point(fish_len: float, crawler := false):
	var opts := []
	for d in decor_nodes:
		if crawler:
			continue  # bottom crawlers graze the gravel instead of squeezing into decorations
		var s: float = d.get_meta("size", 0.1)
		if fish_len > float(d.get_meta("max_fish", s * 0.9)):
			continue  # too big to fit inside
		var hs: Array = d.get_meta("hide", [])
		var ds: Array = d.get_meta("doors", [])
		for i in range(hs.size()):
			var door: Vector3 = d.transform * (ds[i] if i < ds.size() else hs[i] + Vector3(0, 0, s))
			if crawler and door.y - floor_y() > fish_len * 0.6:
				continue  # bottom crawlers stay on the gravel: only doorways they can reach
			door = clamp_point(door, fish_len * 0.5)
			if push_out_of_decor(door, fish_len * 0.3, d).distance_to(door) > 0.003:
				continue  # another decoration is in the way of this opening
			opts.append({"pt": d.transform * hs[i], "door": door, "node": d})
	if opts.is_empty():
		return null
	return opts.pick_random()

## Pushes a point (fish centre, radius r) out of every decoration's solid shape, except `skip`
## (the decoration a fish is hiding in). Returns the corrected point.
func push_out_of_decor(p: Vector3, r: float, skip = null, flat := false) -> Vector3:
	# a few passes: being pushed out of one decoration can land the fish inside a neighbouring one
	for pass_i in range(6):
		var q := _push_once(p, r, skip, flat)
		if q == p:
			return q            # touching nothing
		if q.distance_squared_to(p) < 0.0000001 and _is_clear(q, r, skip):
			return q
		p = q
	# still wedged between decorations, or one and the glass: the nearest open water
	for ring in range(1, 41):
		var reach := ring * 0.01
		for k in range(17):
			var dir := Vector3.UP
			if k < 16:
				var a := TAU * (k % 8) / 8.0
				dir = Vector3(cos(a), 0.0 if k < 8 else 1.0, sin(a)).normalized()
			if flat and k >= 8:
				break
			var c := p + dir * reach
			if _is_clear(c, r, skip) and clamp_point(c, r).distance_squared_to(c) < 0.0000001:
				return c
	# packed solid at this size (tight gaps in a crowded tank): settle for the roomiest spot a slimmer
	# body fits in, so it never ends up inside something
	return p if r < 0.004 else push_out_of_decor(p, r * 0.6, skip, flat)

## Really outside every decoration? (Between two that overlap, one can push a fish into the other and back
## again, so "the pushes cancel out" isn't proof of being clear.)
func _is_clear(p: Vector3, r: float, skip) -> bool:
	for d in decor_nodes:
		if d == skip or not is_instance_valid(d):
			continue
		var s: float = d.get_meta("size", 0.1)
		if absf(p.x - d.position.x) > s * 1.6 + r or absf(p.z - d.position.z) > s * 1.6 + r:
			continue
		for cap in d.get_meta("solids", []):
			var a: Vector3 = d.transform * cap[0]
			var b: Vector3 = d.transform * cap[1]
			var c := Geometry3D.get_closest_point_to_segment(p, a, b) if a != b else a
			if p.distance_to(c) < float(cap[2]) + r - 0.0004:
				return false
	return true

## `flat`: for fish crawling on the gravel, push sideways only (never down into the floor).
## The same for small things that only bump into it.
func push_off_decor(p: Vector3, r: float) -> Vector3:
	return _push_once(_push_once(p, r, null), r, null)

func _push_once(p: Vector3, r: float, skip, flat := false) -> Vector3:
	for d in decor_nodes:
		if d == skip or not is_instance_valid(d):
			continue
		var s: float = d.get_meta("size", 0.1)
		if absf(p.x - d.position.x) > s * 1.6 + r or absf(p.z - d.position.z) > s * 1.6 + r:
			continue
		for cap in d.get_meta("solids", []):
			var a: Vector3 = d.transform * cap[0]
			var b: Vector3 = d.transform * cap[1]
			var ab := b - a
			var t := 0.0
			if ab.length_squared() > 0.000001:
				t = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
			var q := a + ab * t
			var off := p - q
			var need: float = cap[2] + r
			var dist := off.length()
			if dist < need:
				if flat:
					var h := Vector2(off.x, off.z)
					if h.length() < 0.0001:
						h = Vector2(p.x - d.position.x, p.z - d.position.z)
					if h.length() < 0.0001:
						h = Vector2(1, 0)
					# slide out sideways until clear of the capsule at this height
					var dy := off.y
					var need_h := sqrt(maxf(0.0, need * need - dy * dy))
					var hq := Vector2(q.x, q.z) + h.normalized() * need_h
					p = Vector3(hq.x, p.y, hq.y)
				else:
					var n := off / dist if dist > 0.0001 else Vector3.UP
					p = q + n * need
	return p

## True if a point is inside any decoration's solid shape.
func inside_decor(p: Vector3, r: float) -> bool:
	return push_out_of_decor(p, r).distance_to(p) > 0.0005

## The plant a leaf at this spot belongs to.
func _plant_at(p: Vector3):
	var best = null
	var bd := 0.02
	for pl in plant_nodes:
		if is_instance_valid(pl) and not pl.is_queued_for_deletion():
			var d := Vector2(pl.position.x - p.x, pl.position.z - p.z).length()
			if d < bd + float(pl.get_meta("h", 0.1)) * 0.6 and p.y < pl.position.y + float(pl.get_meta("h", 0.1)) * 1.3:
				bd = d - float(pl.get_meta("h", 0.1)) * 0.6
				best = pl
	return best

## Eggs laid on a leaf go wherever it goes.
func _eggs_on_leaves() -> void:
	for n in egg_nodes:
		if is_instance_valid(n) and n.has_meta("leaf"):
			var pl = n.get_meta("leaf")
			if is_instance_valid(pl):
				var home: Vector3 = n.get_meta("home")
				n.position = home + plants_move.moved(pl, home.y - pl.position.y)

## Among the leaves of a plant close by, on the far side of whatever is coming. INF: nothing suitable.
func cover_from(p: Vector3, from: Vector3, fish_len: float) -> Vector3:
	var best := Vector3.INF
	var bd := 0.4
	for pl in plant_nodes:
		if not is_instance_valid(pl) or pl.is_queued_for_deletion() or not pl.get_meta("motion", "") in ["ribbon", "stem", "sword", "fern"]:
			continue
		var h: float = pl.get_meta("h", 0.1)
		var q: Vector3 = clamp_point(pl.position + Vector3(0, h * 0.4, 0), fish_len)
		var d := q.distance_to(p)
		if h > 0.08 and d < bd and q.distance_to(from) > p.distance_to(from) and not inside_decor(q, fish_len * 0.4):
			bd = d
			best = q
	return best

## A green plant, or a coral if that's what it wants.
func get_random_plant(coral := false):
	var some := plant_nodes.filter(func(p): return is_instance_valid(p) and not p.is_queued_for_deletion() and p.has_meta("coral") == coral and not p.has_meta("anemone"))
	return some.pick_random() if not some.is_empty() else null

## In among the leaves of a tall plant, not too far away. INF: there is none.
func leafy_spot(from: Vector3, fish_len: float) -> Vector3:
	var best := Vector3.INF
	var bs := 1.2
	for pl in plant_nodes:
		if not is_instance_valid(pl) or pl.is_queued_for_deletion() or not pl.get_meta("motion", "") in ["ribbon", "stem", "sword", "fern"]:
			continue
		var h: float = pl.get_meta("h", 0.1)
		if h < maxf(0.08, fish_len * 1.2):
			continue
		var a := randf() * TAU
		var q: Vector3 = clamp_point(pl.position + Vector3(cos(a) * 0.03, h * randf_range(0.35, 0.7), sin(a) * 0.03), fish_len)
		var s := q.distance_to(from) * randf_range(0.5, 1.5)
		if s < bs and not inside_decor(q, fish_len * 0.4):
			bs = s
			best = q
	return best

func plant_touch_point(pl: Node3D, fish_len: float, crawl: bool) -> Vector3:
	var h: float = pl.get_meta("h", 0.1)
	var a := randf() * TAU
	var r := 0.03 + fish_len * 0.5
	var y := floor_y() + 0.01 if crawl else pl.position.y + randf_range(0.2, 0.9) * h
	return clamp_point(pl.position + Vector3(cos(a) * r, 0, sin(a) * r) + Vector3(0, y - pl.position.y, 0), fish_len * 0.5)

## A spot on a plant's leaves for a fish to bite, on the side facing the fish.
## Returns [bite point, outward direction (horizontal, away from the stem)].
func plant_bite_point(pl: Node3D, from: Vector3) -> Array:
	var h: float = pl.get_meta("h", 0.1)
	var y_rel := randf_range(0.3, 0.9) * h
	var toward := Vector2(from.x - pl.position.x, from.z - pl.position.z)
	var a := (toward.angle() if toward.length() > 0.001 else randf() * TAU) + randf_range(-0.9, 0.9)
	var r := clampf(0.012 + 0.3 * y_rel, 0.012, 0.055)   # leaves spread wider higher up
	var out := Vector3(cos(a), 0, sin(a))
	var pt := clamp_point(pl.position + out * r + Vector3(0, y_rel, 0), 0.0)
	if pl.has_meta("mat"):
		pt += plants_move.moved(pl, y_rel)          # where the leaning plant has that leaf now
	return [clamp_point(pt, 0.0), out]

func wiggle_plant(pl: Node3D, way := Vector3.ZERO, power := 0.4) -> void:
	wiggles[pl] = 1.0
	plants_move.tug(pl, way, power)

var _shoals := {}
func shoal(sp: String) -> Shoal:
	if not _shoals.has(sp):
		_shoals[sp] = Shoal.new(self, sp)
	return _shoals[sp]

# ------------------------------------------------------------------ contents
func rebuild_contents() -> void:
	for n in fish_nodes + plant_nodes + decor_nodes + food_bits + egg_nodes:
		if is_instance_valid(n):
			n.queue_free()
	fish_nodes.clear()
	plant_nodes.clear()
	decor_nodes.clear()
	food_bits.clear()
	egg_nodes.clear()
	_eggs_seen.clear()
	courtship.dates.clear()
	broods.reset()
	if not td.has("eggs"):
		td.eggs = []
	for d in td.decor:
		_spawn_decor(d)
	for p in td.plants:
		_spawn_plant(p)
	_settle_plants()
	for f in td.fish:
		_spawn_fish(f)
	_refresh_eggs()
	refresh_visuals()
	refresh_equipment()

func _spawn_fish(f: Dictionary) -> void:
	var n := Node3D.new()
	n.set_script(FishScript)
	water_root.add_child(n)
	n.setup(self, f)
	fish_nodes.append(n)
	if BroodCare.still(f):          # not swimming yet: still where the eggs were
		n.position = clamp_point(Vector3(f.nx, f.ny, f.nz), 0.01)

func _spawn_plant(p: Dictionary) -> void:
	var n := AquaBuild.plant(p.id, float(p.growth), float(p.get("bleach", 0.0)))
	n.position = Vector3(p.x, floor_y(), p.z)
	n.rotation.y = hash(p.id) % 6
	water_root.add_child(n)
	plant_nodes.append(n)

func _spawn_decor(d: Dictionary) -> void:
	var n := AquaBuild.decor(d.id, water_h)
	n.position = Vector3(d.x, floor_y(), d.z)
	n.rotation.y = float(d.rot)
	water_root.add_child(n)
	decor_nodes.append(n)

## Rough outline of a full-grown plant: rings of points from base to tip, relative to its root.
static func plant_outline(id: String) -> Array:
	var p: Dictionary = Data.PLANTS[id]
	var h: float = p.height
	var r0 := 0.05      # reach at the gravel
	var r1 := 0.06      # reach at the top
	match p.kind:
		"grass":
			r0 = 0.05 if id != "hairgrass" else 0.08
			r1 = r0 + h * 0.3
		"stem":
			r0 = 0.05
			r1 = 0.06
		"sword", "fern":
			r0 = 0.02
			r1 = h * 0.42 + 0.01
		"broad":
			r0 = 0.03
			r1 = h * 0.75
			h *= 0.7
		"moss":
			r0 = 0.07
			r1 = 0.05
		"ball":
			r0 = 0.028
			r1 = 0.02
	var pts := []
	for lv in range(5):
		var t := lv / 4.0
		var r := lerpf(r0, r1, t)
		pts.append(Vector3(0, h * t, 0))
		for k in range(8):
			var a := k * TAU / 8.0
			pts.append(Vector3(cos(a) * r, h * t, sin(a) * r))
	return pts

## How much a full-grown plant at (x, z) would poke into the decorations: 0 = clear of all of them.
func plant_overlap(id: String, x: float, z: float) -> float:
	var total := 0.0
	var pts := plant_outline(id)
	var reach := 0.0
	for o in pts:
		reach = maxf(reach, Vector2(o.x, o.z).length())
	for d in decor_nodes:
		if not is_instance_valid(d) or d.is_queued_for_deletion():
			continue
		var s: float = d.get_meta("size", 0.1)
		if Vector2(d.position.x - x, d.position.z - z).length() > s * 1.7 + reach:
			continue
		var solids: Array = d.get_meta("solids", []).duplicate()
		if not d.get_meta("hide", []).is_empty():
			# hollow ones: a plant shouldn't grow inside them either
			solids.append([Vector3(0, s * 0.1, 0), Vector3(0, s * 0.5, 0), s * 0.55])
		var inv: Transform3D = d.transform.affine_inverse()
		var base := Vector3(x, floor_y(), z)
		for o in pts:
			var q: Vector3 = inv * (base + o)
			var deepest := 0.0
			for cap in solids:
				var c := Geometry3D.get_closest_point_to_segment(q, cap[0], cap[1]) if cap[0] != cap[1] else (cap[0] as Vector3)
				deepest = maxf(deepest, float(cap[2]) + 0.004 - q.distance_to(c))
			total += deepest
	return total

## Best place for a plant: clear of every decoration (even once it's full grown), then with the most
## room around it. If the tank is too packed for that, the spot that overlaps least.
func _plant_spot(id: String, skip = null) -> Vector2:
	var cands := []
	for i in range(70):
		var c := Vector2(randf_range(-W * 0.5 + 0.055, W * 0.5 - 0.055), randf_range(-D * 0.5 + 0.045, D * 0.5 - 0.055))
		var room := 0.25
		for p in td.plants:
			if not is_same(p, skip):
				room = minf(room, c.distance_to(Vector2(p.x, p.z)) - 0.04)
		var in_gear := 0.0
		for zn in equipment_zones():
			in_gear += maxf(0.0, float(zn[1]) + 0.04 - c.distance_to(zn[0]))
		cands.append([room - c.y * 0.15 - in_gear * 60.0, c])   # a little toward the back
	cands.sort_custom(func(a, b): return a[0] > b[0])
	# nicest spots first: take the first one that is clear
	var best: Vector2 = cands[0][1]
	var best_score := -INF
	for e in cands:
		var ov := plant_overlap(id, e[1].x, e[1].y)
		if ov <= 0.0:
			return e[1]
		var score: float = e[0] - ov * 60.0
		if score > best_score:
			best_score = score
			best = e[1]
	return best

## Moves plants that poke into a decoration to a clear spot (new decorations, and older saves).
func _settle_plants() -> void:
	for i in range(mini(td.plants.size(), plant_nodes.size())):
		var p: Dictionary = td.plants[i]
		var now := plant_overlap(p.id, p.x, p.z)
		if now <= 0.0:
			continue
		var c := _plant_spot(p.id, p)
		if plant_overlap(p.id, c.x, c.y) < now * 0.7:
			p.x = c.x
			p.z = c.y
			if is_instance_valid(plant_nodes[i]):
				plant_nodes[i].position = Vector3(c.x, floor_y(), c.y)

func _free_spot(radius: float, prefer_back: bool, door_room := 0.0) -> Vector2:
	var best := Vector2.ZERO
	var best_d := -1.0
	for i in range(90):
		var x := randf_range(-W * 0.5 + radius + 0.02, W * 0.5 - radius - 0.02)
		var z := randf_range(-D * 0.5 + radius * 0.6 + 0.02, (0.0 if prefer_back else D * 0.25))
		if door_room > 0.0:
			# hide-outs: leave enough water in front and behind for fish to reach the way in
			var zr := maxf(D * 0.5 - door_room, 0.012)
			z = randf_range(-zr, zr)
		var md := 10.0
		for d in td.decor:
			md = minf(md, Vector2(x, z).distance_to(Vector2(d.x, d.z)) - Data.DECOR[d.id].size * 0.6)
		for p in td.plants:
			# plants matter less for a decoration: they get replanted out of its way
			md = minf(md, Vector2(x, z).distance_to(Vector2(p.x, p.z)) - 0.04 + (0.0 if prefer_back else 0.12))
		if not prefer_back:
			for d in decor_nodes:
				if is_instance_valid(d) and not d.is_queued_for_deletion():
					for dr in d.get_meta("doors", []):
						var w: Vector3 = d.transform * dr
						md = minf(md, Vector2(x, z).distance_to(Vector2(w.x, w.z)) - radius)
		for zn in equipment_zones():
			md = minf(md, Vector2(x, z).distance_to(zn[0]) - float(zn[1]) - radius)
		if md > best_d:
			best_d = md
			best = Vector2(x, z)
	return best

## Floor areas taken by equipment (sponge filter, heater) that plants and decor must stay out of.
func equipment_zones() -> Array:
	var z := []
	if int(td.filter) == 1:
		z.append([Vector2(W * 0.5 - 0.07, -D * 0.5 + 0.065), 0.05])
	if td.get("heater", false):
		z.append([Vector2(-W * 0.5 + 0.03, -D * 0.5 + 0.03), 0.025])
	return z

## Moves any plant that sits inside a piece of equipment to a free spot.
func _clear_equipment_zones() -> void:
	var zones := equipment_zones()
	for i in range(td.plants.size()):
		var p: Dictionary = td.plants[i]
		for zn in zones:
			if Vector2(p.x, p.z).distance_to(zn[0]) < float(zn[1]) + 0.035:
				var sp := _plant_spot(p.id, p)
				p.x = sp.x
				p.z = sp.y
				if i < plant_nodes.size() and is_instance_valid(plant_nodes[i]):
					plant_nodes[i].position = Vector3(p.x, floor_y(), p.z)
				break

## How many plants / corals and how many decorations fit (counted separately).
func max_items() -> int:
	return int(W * 14.0) + 2

func max_decor() -> int:
	return int(W * 6.0) + 2

func living_fish() -> Array:
	var out := []
	for f in td.fish:
		if not f.dead:
			out.append(f)
	return out

func bioload() -> float:
	var s := 0.0
	for f in td.fish:
		if not f.dead:
			s += Data.FISH[f.sp].size * (0.3 if Game.is_fry(f) else 1.0)
	return s

## bioload once every fry has grown up
func grown_bioload() -> float:
	var s := 0.0
	for f in td.fish:
		if not f.dead:
			s += Data.FISH[f.sp].size
	return s

func dead_count() -> int:
	var n := 0
	for f in td.fish:
		if f.dead:
			n += 1
	return n

## A random anemone in this tank (for clownfish to host in), or null.
func get_anemone():
	var out := []
	for n in plant_nodes:
		if is_instance_valid(n) and n.get_meta("anemone", false):
			out.append(n)
	return null if out.is_empty() else out.pick_random()

func coral_count() -> int:
	var n := 0
	for p in td.plants:
		if Data.PLANTS[p.id].kind == "coral":
			n += 1
	return n

## True when the light can keep corals alive (a reef light that has power).
func reef_lit() -> bool:
	return int(td.light) in Data.REEF_LIGHTS and not Game.power_out and not td.get("lamp_off", false)

## Is the tank's own light shining right now?
func lamp_on() -> bool:
	return int(td.light) > 0 and not td.get("lamp_off", false) and not Game.power_out and main != null and main.lights_on

func set_lamp(on: bool) -> void:
	td.lamp_off = not on
	refresh_visuals()

func sick_count() -> int:
	var n := 0
	for f in td.fish:
		if f.sick and not f.dead:
			n += 1
	return n

func avg_hunger() -> float:
	var l := living_fish()
	if l.is_empty():
		return 0.0
	var s := 0.0
	for f in l:
		s += f.hunger
	return s / l.size()

func quality() -> float:
	var q: float = 100.0 - td.dirt * 0.9 - td.algae * 0.25
	if not td.heater:
		q -= 8.0
	if td.air:
		q += 4.0
	return clampf(q, 0.0, 100.0)

func species_counts(healthy_only := false) -> Dictionary:
	var out := {}
	for f in td.fish:
		if f.dead or (healthy_only and f.sick) or Game.is_fry(f):
			continue
		out[f.sp] = out.get(f.sp, 0) + 1
	return out

func fry_counts() -> Dictionary:
	var out := {}
	for f in td.fish:
		if not f.dead and Game.is_fry(f):
			out[f.sp] = out.get(f.sp, 0) + 1
	return out

var _told := ""
## Says it once, when a tank gets rough.
func _tell_bullying(alive: Array) -> void:
	var by := ""
	for f in alive:
		if FishTemper.suffers(f):
			by = f.bully
			break
	if by != "" and by != _told:
		Game.emit_signal("notify", "%s is bullying other fish: %s." % [Data.FISH[by].name, FishTemper.advice(self, by)], Color(1, 0.7, 0.3))
	_told = by

func can_add_fish(sp: String) -> String:
	if Data.FISH[sp].water != spec.water:
		return "%s needs a %s tank!" % [Data.FISH[sp].name, "saltwater" if Data.FISH[sp].water == "salt" else "freshwater"]
	var fsp: Dictionary = Data.FISH[sp]
	if fsp.get("shark", false) and not spec.get("shark", false):
		return "%s needs the big 300 Gallon Shark Tank!" % fsp.name
	if fsp.get("jelly", false) and not spec.get("jelly", false):
		return "Jellyfish need a Jellyfish Tank - normal filters would suck them in!"
	if spec.get("jelly", false) and not fsp.get("jelly", false):
		return "Only jellyfish can live in the Jellyfish Tank."
	if W < float(fsp.get("min_w", 0.0)) - 0.001:
		return "%s needs a bigger tank (90 gallons or more)." % fsp.name
	if bioload() + Data.FISH[sp].size > spec.cap * 1.5:
		return "This tank is way too crowded!"
	return ""

func add_fish(sp: String) -> bool:
	var err := can_add_fish(sp)
	if err != "":
		Game.emit_signal("notify", err, Color(1, 0.5, 0.4))
		return false
	var f := Game.new_fish(sp)
	f.hunger = 30.0
	td.fish.append(f)
	_spawn_fish(f)
	fish_nodes[-1].position = Vector3(randf_range(-0.05, 0.05), water_h - 0.03, D * 0.3)
	_sfx("splash", -14.0, 1.2)
	if bioload() > spec.cap:
		Game.emit_signal("notify", "Tank is overstocked - fish will get stressed!", Color(1, 0.7, 0.3))
	refresh_visuals()
	return true

## Removes up to n healthy fish of a species (customer purchase). Returns how many were taken.
## A fish a customer put back (they gave up waiting in line): straight back in, no checks or messages.
func return_fish(sp: String) -> void:
	var f := Game.new_fish(sp)
	f.hunger = 30.0
	td.fish.append(f)
	_spawn_fish(f)
	fish_nodes[-1].position = Vector3(randf_range(-0.05, 0.05), water_h - 0.03, D * 0.3)
	refresh_visuals()

func take_fish(sp: String, n: int) -> int:
	var taken := 0
	for i in range(td.fish.size() - 1, -1, -1):
		if taken >= n:
			break
		var f: Dictionary = td.fish[i]
		if f.sp == sp and not f.dead and not f.sick and not Game.is_fry(f):
			_remove_fish_index(i)
			taken += 1
			if not td.has("kept"):
				td.kept = {}
			td.kept[sp] = true          # sold here: worth ordering again when it runs out (main.low_stock)
	if taken > 0:
		refresh_visuals()
	return taken

func _remove_fish_index(i: int) -> void:
	var f: Dictionary = td.fish[i]
	for n in fish_nodes:
		if is_instance_valid(n) and n.data == f:
			n.queue_free()
			fish_nodes.erase(n)
			break
	td.fish.remove_at(i)

func remove_dead() -> int:
	var n := 0
	for i in range(td.fish.size() - 1, -1, -1):
		if td.fish[i].dead:
			_remove_fish_index(i)
			n += 1
	refresh_visuals()
	return n

func add_plant(id: String) -> bool:
	if td.plants.size() >= max_items():
		Game.emit_signal("notify", "No room left in this tank.", Color(1, 0.6, 0.4))
		return false
	if Data.PLANTS[id].salt != is_salt():
		Game.emit_signal("notify", "%s can't live in %s water." % [Data.PLANTS[id].name, "salt" if is_salt() else "fresh"],
			Color(1, 0.6, 0.4))
		return false
	var s := _plant_spot(id)
	var p := {"id": id, "x": s.x, "z": s.y, "growth": 0.3}
	td.plants.append(p)
	_spawn_plant(p)
	refresh_visuals()
	_thump(p.x, p.z, 0.03)
	Game.track("plants_planted")
	if Data.PLANTS[id].kind == "coral" and not (int(td.light) in Data.REEF_LIGHTS):
		Game.emit_signal("notify", "Corals need a reef light (Reef LED, Actinic or Pro Reef) or they'll bleach!",
			Color(1, 0.75, 0.4))
	_sfx("splash", -14.0)
	return true

## Something was just set down in the gravel: stones hop aside and a little silt drifts up.
func _thump(x: float, z: float, r: float) -> void:
	if bed:
		bed.push(Vector3(x, floor_y(), z), r + 0.02, 0.13)
		bed.cloud(Vector3(x, floor_y() + 0.01, z))

func add_decor(id: String) -> bool:
	if td.decor.size() >= max_decor():
		Game.emit_signal("notify", "No room left in this tank.", Color(1, 0.6, 0.4))
		return false
	var sz: float = Data.DECOR[id].size
	if sz > W * 0.45:
		Game.emit_signal("notify", "That decoration is too big for this tank.", Color(1, 0.6, 0.4))
		return false
	var s := _free_spot(sz * 0.6, false, sz * 0.8 + 0.03 if Data.DECOR[id].hide else 0.0)
	var d := {"id": id, "x": s.x, "z": s.y, "rot": randf_range(-0.5, 0.5)}
	td.decor.append(d)
	_spawn_decor(d)
	_settle_plants()
	refresh_visuals()
	_thump(d.x, d.z, sz * 0.55)
	Game.track("decor_placed")
	_sfx("splash", -14.0, 0.9)
	return true

func remove_last_item() -> String:
	if td.decor.size() > 0:
		var d: Dictionary = td.decor.pop_back()
		var n = decor_nodes.pop_back()
		if is_instance_valid(n):
			n.queue_free()
		_to_backstock("decor_" + d.id)
		return Data.DECOR[d.id].name
	if td.plants.size() > 0:
		var p: Dictionary = td.plants.pop_back()
		var n2 = plant_nodes.pop_back()
		if is_instance_valid(n2):
			n2.queue_free()
		_to_backstock("plant_" + p.id)
		return Data.PLANTS[p.id].name
	return ""

## Grown, healthy plants in this tank that a customer could buy (plant ids).
func sellable_plants() -> Array:
	var out := []
	for p in td.plants:
		if not p.get("keep", false) and float(p.growth) >= 0.6 and float(p.get("bleach", 0.0)) < 0.5 and not out.has(p.id):
			out.append(p.id)
	return out

## Display plants are part of the scenery: shoppers leave them alone.
func plants_kept() -> bool:
	return not td.plants.is_empty() and td.plants.all(func(p): return p.get("keep", false))

func keep_plants(on: bool) -> void:
	for p in td.plants:
		p.keep = on

## A customer takes one grown plant; its spot is remembered so staff can replant it.
func take_plant(id: String) -> bool:
	for i in range(td.plants.size()):
		var p: Dictionary = td.plants[i]
		if p.id != id or p.get("keep", false) or float(p.growth) < 0.6 or float(p.get("bleach", 0.0)) >= 0.5:
			continue
		if not td.has("sold_spots"):
			td["sold_spots"] = []
		if td.sold_spots.size() < max_items():
			td.sold_spots.append({"id": p.id, "x": p.x, "z": p.z})
		if i < plant_nodes.size():
			var n = plant_nodes[i]
			plant_nodes.remove_at(i)
			if is_instance_valid(n):
				n.queue_free()
		td.plants.remove_at(i)
		refresh_visuals()
		_sfx("splash", -18.0)
		return true
	return false

## A sold plant's spot that can be refilled from the storage rack, or {}.
func replant_spot() -> Dictionary:
	for sp in td.get("sold_spots", []):
		if int(Game.backstock.get("plant_" + sp.id, 0)) > 0 and td.plants.size() < max_items():
			return sp
	return {}

## Staff replant a sold spot with a young plant from storage. Returns the plant id or "".
func replant_sold() -> String:
	var sp := replant_spot()
	if sp.is_empty():
		return ""
	var pid: String = "plant_" + sp.id
	Game.backstock[pid] = int(Game.backstock[pid]) - 1
	if Game.backstock[pid] <= 0:
		Game.backstock.erase(pid)
	td.sold_spots.erase(sp)
	var p := {"id": sp.id, "x": sp.x, "z": sp.z, "growth": 0.3}
	td.plants.append(p)
	_spawn_plant(p)
	_settle_plants()
	refresh_visuals()
	_sfx("splash", -16.0)
	return sp.id

func _to_backstock(pid: String) -> void:
	Game.backstock[pid] = Game.backstock.get(pid, 0) + 1

# ------------------------------------------------------------------ care actions
func feed(pid := "") -> void:
	# part of the meal counts straight away (so feeding also works when nobody watches),
	# the rest comes from the flakes each fish actually catches
	var chunky := pid == "shark_food"
	var sharks_snub := false
	for f in td.fish:
		if not f.dead:
			if Data.FISH[f.sp].get("shark", false) and pid != "" and not chunky:
				f.hunger = maxf(0.0, f.hunger - 12.0)   # flakes barely count for a shark
				sharks_snub = true
			else:
				f.hunger = maxf(0.0, f.hunger - (60.0 if chunky else 40.0))
	if sharks_snub:
		Game.emit_signal("notify", "Sharks barely notice flakes - feed them Shark Food.", Color(1, 0.8, 0.4))
	td.fed += 1.0
	_sfx("feed", -6.0)
	var cx := randf_range(-W * 0.2, W * 0.2)
	var cz := randf_range(-D * 0.15, D * 0.15)
	for i in range(clampi(living_fish().size() * 4, 8, 40)):
		drop_flake(Vector3(clampf(cx + randf_range(-0.08, 0.08), -W * 0.45, W * 0.45), water_h - 0.004,
				clampf(cz + randf_range(-0.06, 0.06), -D * 0.4, D * 0.4)), chunky)
	for fn in fish_nodes:
		if is_instance_valid(fn) and fn.has_method("on_food"):
			fn.on_food()
	refresh_visuals()

# fish flakes: paper-thin, crinkled, ragged sheets in the usual mix of colours (flake.gdshader does the surface)
const FLAKE_VARIANTS := 14
const FLAKE_COLORS := [Color(0.6, 0.2, 0.1), Color(0.72, 0.38, 0.13), Color(0.7, 0.54, 0.25),
	Color(0.34, 0.44, 0.13), Color(0.52, 0.29, 0.14), Color(0.84, 0.62, 0.18)]
static var _flake_mesh_cache := []
static var _flake_mat_cache := []

static func _flake_meshes() -> Array:
	if _flake_mesh_cache.is_empty():
		for k in range(FLAKE_VARIANTS):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_smooth_group(0)
			var n := 14
			var size := lerpf(0.0035, 0.0085, pow(randf(), 1.4))
			var bend := Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized()
			var curl := randf_range(12.0, 55.0) * (1.0 if randf() < 0.75 else -0.5)        # dry edges mostly turn up
			var long := randf_range(0.62, 1.0)
			var ph := [randf() * TAU, randf() * TAU, randf() * TAU]
			var pts := []
			for r: float in [0.0, 0.4, 0.75, 1.0]:
				var ring := []
				for i in range(n):
					var a := TAU * i / n
					# a broken-off shape: a few lobes and corners, no two sides alike
					var out: float = 0.86 + 0.16 * sin(a * 2.0 + float(ph[0])) + 0.13 * sin(a * 3.0 + ph[1]) + 0.08 * sin(a * 5.0 + ph[2])
					var q: Vector2 = Vector2(cos(a), sin(a) * long) * out * size * r
					var along := q.dot(bend)
					var y: float = curl * along * along + sin(q.x * 900.0 + ph[0]) * sin(q.y * 1100.0 + ph[1]) * 0.00032 * minf(1.0, r * 2.0)
					ring.append(Vector3(q.x, y, q.y))
				pts.append(ring)
			var rims := [0.0, 0.4, 0.75, 1.0]
			for r in range(3):
				for i in range(n):
					var i2 := (i + 1) % n
					for q in [[r, i], [r + 1, i], [r + 1, i2], [r, i], [r + 1, i2], [r, i2]]:
						if r == 0 and q[0] == 0:
							q = [0, 0]
						st.set_uv(Vector2(float(k) / FLAKE_VARIANTS, rims[q[0]]))
						st.add_vertex(pts[q[0]][q[1]])
			st.index()
			st.generate_normals()
			_flake_mesh_cache.append(st.commit())
	return _flake_mesh_cache

static func _flake_mats() -> Array:
	if _flake_mat_cache.is_empty():
		for c in FLAKE_COLORS:
			var m := ShaderMaterial.new()
			m.shader = preload("res://shaders/flake.gdshader")
			m.set_shader_parameter("albedo", c)
			_flake_mat_cache.append(m)
	return _flake_mat_cache

## The same flake once it has soaked: darker, and shiny with water.
static var _wet_mats := {}
static func wet_mat(m: Material) -> Material:
	if not m is ShaderMaterial:
		return m
	if not _wet_mats.has(m):
		var w: ShaderMaterial = m.duplicate()
		w.set_shader_parameter("wet", 1.0)
		_wet_mats[m] = w
		_wet_mats[w] = w
	return _wet_mats[m]

static func food_col(b: MeshInstance3D) -> Color:
	var m = b.material_override
	if m is ShaderMaterial:
		return m.get_shader_parameter("albedo")
	return m.albedo_color if m is StandardMaterial3D else Color(0.8, 0.5, 0.3)

## One flake (or chunk of meat) landing on the water at `at` (water_root space).
func drop_flake(at: Vector3, chunky := false, hand := false) -> MeshInstance3D:
	var b: MeshInstance3D
	if chunky:
		# chunks of fish / shrimp meat: soft, irregular and pinkish
		b = Mk.sphere(water_root, 0.008, Color(0.85, 0.6, 0.6).lerp(Color(0.95, 0.85, 0.8), randf() * 0.5), at,
			Vector3(randf_range(0.9, 1.4), randf_range(0.45, 0.7), randf_range(0.8, 1.2)), 6)
	else:
		b = MeshInstance3D.new()
		b.mesh = _flake_meshes()[randi() % FLAKE_VARIANTS]
		b.material_override = _flake_mats()[randi() % FLAKE_COLORS.size()]
		b.position = at
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		water_root.add_child(b)
	b.rotation = Vector3(randf() * 0.6, randf() * TAU, randf() * 0.6)
	if at.y > water_h - 0.02:
		splash(at, 0.014, 0.12 if chunky else 0.045)
	b.set_meta("life", randf_range(55.0, 70.0))
	b.set_meta("float", randf_range(0.5, 1.4) if chunky else (randf_range(2.0, 6.0) if randf() < 0.35 else randf_range(6.0, 15.0)))     # some are soaked sooner than others
	b.set_meta("sink", randf_range(0.04, 0.06) if chunky else randf_range(0.012, 0.024))   # m/s: flakes flutter, chunks drop
	b.set_meta("landed", false)
	if hand:
		b.set_meta("hand", true)
	food_bits.append(b)
	return b

## A flake too big for a small mouth: it bites a piece out and the rest comes off in crumbs that drift on.
func _tear(bit: MeshInstance3D, fish) -> void:
	if cam_d > 3.5 or bit.has_meta("worth") or not bit.material_override is ShaderMaterial or food_bits.size() > 70:
		return
	var across: float = bit.mesh.get_aabb().size.x * bit.scale.x
	if across < fish.L * 0.16 or randf() < 0.35:
		return
	for i in range(randi_range(1, 2)):
		var off := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * across * 0.4
		var c := drop_flake(bit.position + off - Vector3(0, 0.0211, 0), false)       # (under the surface: no splash)
		c.position = bit.position + off
		c.mesh = bit.mesh
		c.material_override = wet_mat(bit.material_override)
		c.scale = bit.scale * randf_range(0.28, 0.45)
		c.set_meta("worth", 1.0)
		c.set_meta("float", minf(float(bit.get_meta("float", 0.0)), randf_range(0.3, 2.5)))
		c.set_meta("life", randf_range(18.0, 30.0))
		if float(c.get_meta("float")) > 0.0:
			FlakeFloat.start(c, false)
			(c.get_meta("surf") as Dictionary).v = Vector2(off.x, off.z).normalized() * 0.03

func eat_food(bit, fish) -> void:
	if is_instance_valid(bit):
		var hand: bool = bit.get_meta("hand", false)
		var worth: float = bit.get_meta("worth", 12.0 if hand else 6.0)
		food_bits.erase(bit)
		if fish != null and is_instance_valid(fish):
			_tear(bit, fish)
		bit.queue_free()
		if fish != null and is_instance_valid(fish) and fish.data.has("hunger"):
			# hand-fed flakes are the whole meal, so each one counts for more
			fish.data.hunger = maxf(0.0, float(fish.data.hunger) - worth)

# ---- algae eaten off the glass: a small picture of the front, right and left panes, white where it's clean
const EAT_W := 256
const EAT_H := 64
var _eat_img: Image
var _eat_tex: ImageTexture
var _eat_dirty := false
var _eat_grow := 0
var eaten := 0.0           # how much algae the fish have had

## Which pane a spot in the water belongs to, and where on it: [row, u, v].
func _pane_at(p: Vector3) -> Array:
	var y := (p.y + water_root.position.y - (STAND_H + 0.01)) / H
	if D * 0.5 - p.z < W * 0.5 - absf(p.x):
		return [0, p.x / W + 0.5, y]
	return [1 if p.x > 0.0 else 2, p.z / D + 0.5, y]

## 0..1: how much there is to eat at this spot (algae starts along the gravel, the corners and the waterline).
func algae_left(p: Vector3) -> float:
	var q := _pane_at(p)
	var hw := W * 0.5 if q[0] == 0 else D * 0.5
	var edge := minf(hw * (1.0 - absf(q[1] * 2.0 - 1.0)), q[2] * H)
	var g := clampf(float(td.algae) / 60.0, 0.0, 1.0) * 0.6 + 0.4 * exp(-edge / 0.06)
	if _eat_img != null:
		g *= 1.0 - _eat_img.get_pixel(clampi(int(q[1] * EAT_W), 0, EAT_W - 1), q[0] * EAT_H + clampi(int(q[2] * EAT_H), 0, EAT_H - 1)).r
	return g

func eat_algae(from: Vector3, to: Vector3, r: float, appetite: float) -> void:
	if td.algae < 1.0:
		return
	var bite := minf(float(td.algae), 0.05 * appetite * minf(1.0, from.distance_to(to) / 0.01))
	td.algae -= bite
	eaten += bite
	ensure_wipe_map()
	var a := _pane_at(from)
	var b := _pane_at(to)
	if a[0] != b[0]:
		a = b
	var wide := W if b[0] == 0 else D
	var rx := maxf(r / wide * EAT_W, 0.8)
	var ry := maxf(r / H * EAT_H, 0.8)
	var n := maxi(1, int(from.distance_to(to) / maxf(r * 0.6, 0.002)))
	for k in range(mini(n, 12)):
		var f := float(k + 1) / n
		var cx := lerpf(a[1], b[1], f) * EAT_W
		var cy := lerpf(a[2], b[2], f) * EAT_H
		for y in range(maxi(0, int(cy - ry)), mini(EAT_H - 1, int(cy + ry) + 1) + 1):
			for x in range(maxi(0, int(cx - rx)), mini(EAT_W - 1, int(cx + rx) + 1) + 1):
				var d := Vector2((x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry).length()
				var v := clampf(1.35 - d, 0.0, 1.0)
				var old := _eat_img.get_pixel(x, b[0] * EAT_H + y).r
				if v > old:
					_eat_img.set_pixel(x, b[0] * EAT_H + y, Color(v, v, v))
	_eat_dirty = true

func ensure_wipe_map() -> void:
	if _eat_img == null:
		_eat_img = Image.create(EAT_W, EAT_H * 3, false, Image.FORMAT_L8)
		_eat_tex = ImageTexture.create_from_image(_eat_img)
		glass_mat.set_shader_parameter("eaten", _eat_tex)

func clear_wipe_map() -> void:
	if _eat_img != null:
		_eat_img.fill(Color.BLACK)
		_eat_dirty = true

## How clean the front glass is here (0..1), for the scrubbing game.
func wiped_at(p: Vector3) -> float:
	if _eat_img == null:
		return 0.0
	var y := (p.y + water_root.position.y - (STAND_H + 0.01)) / H
	return _eat_img.get_pixel(clampi(int((p.x / W + 0.5) * EAT_W), 0, EAT_W - 1), clampi(int(y * EAT_H), 0, EAT_H - 1)).r

## A sponge of half-size `half` wipes the front glass from a to b (low / high: also right down to the
## bottom edge / up to the waterline).
func wipe_glass(a: Vector3, b: Vector3, half: Vector2, low: bool, high: bool) -> void:
	ensure_wipe_map()
	var y0 := water_root.position.y - (STAND_H + 0.01)
	var r := Vector2(half.x / W * EAT_W, half.y / H * EAT_H)
	var n := clampi(int(ceil(Vector2((b.x - a.x) / half.x, (b.y - a.y) / half.y).length() * 2.0)), 1, 24)
	for k in range(n):
		var p := a.lerp(b, float(k + 1) / n)
		var c := Vector2((p.x / W + 0.5) * EAT_W, (p.y + y0) / H * EAT_H)
		var top := (c.y + r.y) if not high else (water_h + y0) / H * EAT_H + 2.0
		var bottom := (c.y - r.y) if not low else 0.0
		for y in range(maxi(0, int(bottom)), mini(EAT_H - 1, int(top)) + 1):
			var fy := 1.0 if (low and y < c.y) or (high and y > c.y) else clampf((r.y - absf(y + 0.5 - c.y)) + 0.5, 0.0, 1.0)
			for x in range(maxi(0, int(c.x - r.x)), mini(EAT_W - 1, int(c.x + r.x)) + 1):
				var v := minf(fy, clampf((r.x - absf(x + 0.5 - c.x)) + 0.5, 0.0, 1.0))
				if v > _eat_img.get_pixel(x, y).r:
					_eat_img.set_pixel(x, y, Color(v, v, v))
	_eat_dirty = true

## The finishing gleam takes the last wisps with it, from left to right.
func wipe_columns(k: float) -> void:
	var w := clampi(int(k * EAT_W), 0, EAT_W)
	if w > 0:
		_eat_img.fill_rect(Rect2i(0, 0, w, EAT_H), Color.WHITE)
		_eat_dirty = true

## It grows back over a day or so, a few rows at a time.
func _regrow_algae(hours: float) -> void:
	if _eat_img == null:
		return
	_eat_owed += hours
	if _eat_owed < 0.05:
		return
	var rows := 12
	var part := _eat_img.get_region(Rect2i(0, _eat_grow, EAT_W, rows)).get_data()
	var less := maxi(1, int(255.0 * _eat_owed * (EAT_H * 3.0 / rows) / 30.0))
	for i in range(part.size()):
		if part[i] > 0:
			part[i] = maxi(0, part[i] - less)
	_eat_img.blit_rect(Image.create_from_data(EAT_W, rows, false, Image.FORMAT_L8, part), Rect2i(0, 0, EAT_W, rows), Vector2i(0, _eat_grow))
	_eat_grow = (_eat_grow + rows) % (EAT_H * 3)
	_eat_owed = 0.0
	_eat_dirty = true
var _eat_owed := 0.0

func scrub() -> void:
	if _eat_img != null:
		_eat_img.fill(Color.BLACK)
		_eat_dirty = true
	td.algae = td.algae * 0.1
	Game.track("cleanings")
	_sfx("scrub", -17.0)
	refresh_visuals()

func water_change() -> bool:
	if Game.water_off:
		Game.emit_signal("notify", "Water is shut off! Pay the water bill.", Color(1, 0.4, 0.4))
		return false
	td.dirt = td.dirt * 0.3
	td.bloom = float(td.get("bloom", 0.0)) * 0.3
	td.algae = td.algae * 0.85
	Game.today.water_changes += 1
	Game.track("cleanings")
	_sfx("siphon", -17.0)
	refresh_visuals()
	return true

## Sick fish that get better right away under good hands (after the medicine went in).
func nurse(chance: float) -> void:
	for f in td.fish:
		if f.sick and not f.dead and randf() < chance:
			f.sick = false
	refresh_visuals()

func tend_plants(by: float) -> void:
	for p in td.plants:
		p.growth = minf(1.0, float(p.growth) + by)

var med_tint := 0.0:          # the faint colour of the medicine, fades as it wears off
	set(v):
		med_tint = v
		if water_mat:
			water_mat.set_shader_parameter("med", v)

var dye_cloud: Node3D          # medicine that is still swirling about
## colour: false when the dye is still swirling about (dye_cloud.gd adds it bit by bit).
func treat(hours := 24.0, colour := true) -> bool:
	td.medicated = maxf(td.medicated, hours)
	if colour:
		td["dye"] = maxf(td.get("dye", 0.0), hours / 24.0)
	refresh_visuals()
	return true

func install(pid: String) -> String:
	var p: Dictionary = Data.PRODUCTS[pid]
	match p.install:
		"filter":
			if int(td.filter) >= int(p.tier):
				return "This tank already has an equal or better filter."
			td.filter = p.tier
		"light":
			if int(td.light) == int(p.tier):
				return "That light is already installed."
			td.light = p.tier
		"heater":
			if td.heater:
				return "This tank already has a heater."
			td.heater = true
		"thermo":
			if td.get("thermo", false):
				return "This tank already has a thermometer."
			td.thermo = true
		"air":
			if td.air:
				return "This tank already has an air pump."
			td.air = true
		"co2":
			if td.co2:
				return "This tank already has CO2."
			td.co2 = true
		"substrate":
			if td.substrate == pid:
				return "That substrate is already in the tank."
			if bool(Data.PRODUCTS[pid].get("salt", false)) != is_salt():
				return "That substrate isn't right for this water type."
			td.substrate = pid
		"medicine":
			if sick_count() == 0:
				return "No sick fish in this tank."
			treat()
		"bacteria":
			td.dirt = maxf(0.0, td.dirt - 20.0)
		"conditioner":
			td.dirt = maxf(0.0, td.dirt - 8.0)
		"fertilizer":
			td.fert = 48.0
		"skimmer":
			if not is_salt():
				return "Protein skimmers are for saltwater tanks."
			if td.get("skimmer", false):
				return "This tank already has a protein skimmer."
			td.skimmer = true
		"wave":
			if not is_salt():
				return "Wavemakers are for saltwater tanks."
			if td.get("wave", false):
				return "This tank already has a wavemaker."
			td.wave = true
		"coral_food":
			if coral_count() == 0:
				return "There are no corals in this tank to feed."
			td.coral_fed = 48.0
		"supplement":
			if not is_salt():
				return "Reef supplements are for saltwater tanks."
			td.supp = 72.0
		_:
			return "Can't install that."
	refresh_visuals()
	refresh_equipment()
	return ""

# ------------------------------------------------------------------ simulation
## Advance the tank by `hours` of game time.
var owed := 0.0       # hours that have passed since its water and fish were last worked out

func sim(hours: float, night := false) -> void:
	if hours <= 0.0:
		return
	var alive := living_fish()
	var bio := bioload() / float(spec.cap)
	var filt_mult: float = [1.6, 1.0, 0.7, 0.5][clampi(int(td.filter), 0, 3)]
	if Game.upgrade_level("better_filtration") > 0:
		filt_mult *= 0.75
	if Game.power_out:
		filt_mult *= 2.0
	# a full tank with the starter filter wants its water changed about twice in a week, a lightly stocked one hardly ever.
	# A dead fish rots, and that spoils the water fast.
	var dirt_rate := (0.1 + 0.45 * bio + 1.5 * dead_count()) * filt_mult
	if td.get("skimmer", false) and not Game.power_out:
		dirt_rate *= 0.6
	if night:
		dirt_rate *= 0.4
	td.dirt = clampf(td.dirt + dirt_rate * hours, 0.0, 100.0)
	var light_g: float = Data.LIGHT_TIERS[clampi(int(td.light), 0, Data.LIGHT_TIERS.size() - 1)].growth
	if night or Game.power_out or td.get("lamp_off", false):
		light_g = 0.15
	var eaters := 0.0
	for f in alive:
		eaters += Data.FISH[f.sp].algae
	# Film on the glass: it settles slowly on clean glass, then spreads faster (a lag of days in the studies, the peak
	# after weeks). Light and waste feed it, live plants take that food away.
	var shade := maxf(0.25, 1.0 - td.plants.size() * 0.07)
	var uv: bool = Game.upgrade_level("uv_sterilizers") > 0
	var algae_rate: float = (light_g + td.dirt * 0.015) * lerpf(0.22, 0.45, clampf(td.algae / 25.0, 0.0, 1.0)) * shade * maxf(0.2, 1.0 - eaters)
	if uv:
		algae_rate *= 0.7
	# Green water is something else: algae drifting in the water. They only bloom when there is plenty of waste AND
	# light, double again and again, and fade when either runs out. UV light kills them.
	var bloom := float(td.get("bloom", 0.0))
	var food := clampf((td.dirt - 35.0) / 40.0, 0.0, 1.0) * clampf(light_g, 0.0, 1.3) * shade
	if food > 0.1 and not uv:
		bloom = maxf(bloom, 1.0)
		bloom += bloom * (1.0 - bloom / 100.0) * 0.12 * food * hours
	else:
		bloom *= exp(-(0.2 if uv else 0.03) * hours)
	td.bloom = clampf(bloom if bloom > 0.05 else 0.0, 0.0, 100.0)
	td.algae = clampf(td.algae + algae_rate * hours, 0.0, 100.0)
	_regrow_algae(hours)
	var q := quality()
	var sick_n := sick_count()
	var died := []
	FishTemper.settle(self, alive, hours)
	_tell_bullying(alive)
	for f in alive:
		var fsp: Dictionary = Data.FISH[f.sp]
		f.hunger = clampf(f.hunger + (2.0 if night else 5.0) * hours, 0.0, 100.0)
		if f.has("gravid") and f.sp in BroodCare.MOUTH:       # lives on its reserves meanwhile
			f.hunger = minf(f.hunger, 60.0)
		var dmg := 0.0
		if q < 55.0:
			dmg += (55.0 - q) * 0.12
		if f.hunger > 75.0:
			dmg += (f.hunger - 75.0) * 0.15
		if f.sick:
			dmg += 2.5 * (0.3 if td.medicated > 0.0 else 1.0)
		if bio > 1.2:
			dmg += (bio - 1.2) * 5.0
		if is_salt() != (fsp.water == "salt"):
			dmg += 30.0
		if Game.power_out and fsp.water == "salt":
			dmg += 2.0
		if dmg <= 0.0 and FishTemper.suffers(f) and f.health > 55.0:       # wears it down, but doesn't kill it
			f.health = maxf(55.0, f.health - 2.0 * f.bullied * hours)
		elif dmg > 0.0:
			f.health -= dmg * hours * (1.2 - fsp.hardy * 0.6)
		elif f.health < 100.0:
			f.health = minf(100.0, f.health + 4.0 * hours)
		if not f.sick:
			# dirty water (below 50% quality) causes disease; a sick tankmate can pass it on,
			# but medicine stops it spreading
			var p := maxf(0.0, 50.0 - q) / 500.0
			if td.medicated <= 0.0:
				p += sick_n * 0.006
			p *= (1.3 - fsp.hardy)
			if Game.upgrade_level("uv_sterilizers") > 0:
				p *= 0.5
			if randf() < p * hours:
				f.sick = true
		elif td.medicated > 0.0:
			f.health = minf(100.0, f.health + 2.0 * hours)
			if randf() < 0.25 * hours:
				f.sick = false
		if f.health <= 0.0:
			f.health = 0.0
			f.dead = true
			f.sick = false
			died.append(f)
	_sim_breeding(hours, q, bio)
	if float(td.get("dye", 0.0)) > 0.0:         # the blue goes long before the medicine does: light and the filter take it
		var fade := 0.12 + (0.1 if lamp_on() and not night else 0.0) + (0.05 * int(td.filter) if not Game.power_out else 0.0)
		td.dye = float(td.dye) * exp(-fade * hours)
		if td.dye < 0.03 and not is_instance_valid(dye_cloud):
			td.erase("dye")
	if td.medicated > 0.0:
		td.medicated = maxf(0.0, td.medicated - hours)
	if td.fert > 0.0:
		td.fert = maxf(0.0, td.fert - hours)
	var grow := 0.02 * light_g * (1.5 if td.fert > 0.0 else 1.0) * (1.5 if td.co2 else 1.0) * \
		(1.3 if td.substrate == "aqua_soil" else 1.0)
	# corals: need a reef light, like steady flow, and grow faster with supplements and coral food
	var lit := reef_lit() or night   # corals rest at night; that's not a lack of light
	var coral_grow := 0.006 * (1.6 if td.get("supp", 0.0) > 0.0 else 1.0) * \
		(1.5 if td.get("coral_fed", 0.0) > 0.0 else 1.0) * (1.25 if td.get("wave", false) else 1.0)
	if q < 60.0:
		coral_grow *= 0.3
	var regrow := false
	var lost_corals := []
	for p in td.plants:
		var before := int(float(p.growth) * 5.0)
		if Data.PLANTS[p.id].kind == "coral":
			var bl := float(p.get("bleach", 0.0))
			var bad := not lit or q < 40.0
			bl = clampf(bl + (6.0 if bad else -3.0) * hours, 0.0, 100.0)
			if int(bl / 25.0) != int(float(p.get("bleach", 0.0)) / 25.0):
				regrow = true
			p.bleach = bl
			if bl >= 100.0:
				lost_corals.append(p)
			if not bad and not night:
				p.growth = minf(1.0, float(p.growth) + coral_grow * hours)
		else:
			p.growth = minf(1.0, float(p.growth) + grow * hours)
		if int(float(p.growth) * 5.0) != before:
			regrow = true
	for p in lost_corals:
		td.plants.erase(p)
		regrow = true
		Game.emit_signal("notify", "A %s bleached completely and died. Corals need a reef light and clean water." %
			Data.PLANTS[p.id].name, Color(1, 0.4, 0.4))
	if td.get("supp", 0.0) > 0.0:
		td.supp = maxf(0.0, float(td.supp) - hours)
	if td.get("coral_fed", 0.0) > 0.0:
		td.coral_fed = maxf(0.0, float(td.coral_fed) - hours)
	for f in died:
		Game.today.fish_died += 1
		Game.emit_signal("notify", "A %s died in a tank! Clean up and check the water." % Data.FISH[f.sp].name,
			Color(1, 0.35, 0.35))
	if regrow and (not night or not lost_corals.is_empty()):
		for n in plant_nodes:
			n.queue_free()
		plant_nodes.clear()
		for p in td.plants:
			_spawn_plant(p)

func needs() -> Array:
	var out := []
	if dead_count() > 0:
		out.append("DEAD FISH")
	if sick_count() > 0:
		out.append("SICK")
	if quality() < 50.0:
		out.append("DIRTY")
	if td.algae > 45.0:
		out.append("ALGAE")
	if avg_hunger() > 60.0:
		out.append("HUNGRY")
	for p in td.plants:
		if float(p.get("bleach", 0.0)) > 50.0:
			out.append("BLEACHING")
			break
	return out

func refresh_visuals() -> void:
	if not is_inside_tree():
		return
	var dirt: float = clampf(td.dirt / 100.0, 0.0, 1.0)
	var alg: float = clampf(td.algae / 100.0, 0.0, 1.0)
	var green := clampf(float(td.get("bloom", 0.0)) / 100.0, 0.0, 1.0)
	water_mat.set_shader_parameter("murk", clampf(dirt * 0.62 + green * 0.55, 0.0, 1.0))
	water_mat.set_shader_parameter("green", green)
	water_mat.set_shader_parameter("lamp", 1.0 if lamp_on() else 0.0)
	if not cared_for:
		med_tint = minf(1.0, td.get("dye", 0.0))
	back_mat.set_shader_parameter("lamp", 1.0 if lamp_on() else 0.0)
	glass_mat.set_shader_parameter("algae", alg)
	glass_mat.set_shader_parameter("inv_tank", Projection(global_transform.affine_inverse()) if is_inside_tree() else Projection.IDENTITY)
	glass_mat.set_shader_parameter("water_top", water_root.position.y + water_h)
	_update_substrate(dirt)
	_update_sponge()
	var lt: Dictionary = Data.LIGHT_TIERS[clampi(int(td.light), 0, Data.LIGHT_TIERS.size() - 1)]
	var on := lamp_on()
	_update_heat()
	_light_surface()
	light.visible = on
	light.light_color = lt.color
	light.light_energy = lt.energy * 1.35
	_want_shadow = on and bool(Sfx.gfx.get("shadows", false)) and bool(Sfx.gfx.get("glow", false))
	light.shadow_enabled = _want_shadow and _near
	spill.visible = on and bool(Sfx.gfx.get("lights", true))
	spill.light_color = lt.color
	spill.light_energy = lt.energy * 0.35
	# murky water swallows the light: weaker ripples and shafts
	var clarity := 1.0 - clampf(dirt * 0.6 + green * 0.4 + alg * 0.2, 0.0, 0.85)
	# clean water scatters next to nothing; what floats in it makes the shafts show, until there is so much that it swallows them
	# and only a lamp that is close to a point, over a moving surface, draws shafts and a web of light at all; the simple
	# ones are frosted panels: soft, even light
	var chop := _chop(float(lt.get("point", 0.0)))
	var ray_s: float = minf(chop.w * 1.5, 1.0) * minf(chop.z * 3.0, 1.0) * (lt.energy * (0.19 + 0.16 * dirt) * clarity) if on else 0.0
	var soft: float = lt.get("soft", 0.4)
	var top: float = water_root.global_position.y + water_h
	for r in rays:
		r.visible = ray_s > 0.0
		r.material_override.set_shader_parameter("color", lt.color)
		r.material_override.set_shader_parameter("strength", ray_s)
		r.material_override.set_shader_parameter("murk", dirt)
		r.material_override.set_shader_parameter("soft", soft)
		r.material_override.set_shader_parameter("surface_y", top)
		r.material_override.set_shader_parameter("mid", Vector2(water_root.global_position.x, water_root.global_position.z))
		r.material_override.set_shader_parameter("reach", water_h)
		r.material_override.set_shader_parameter("chop", chop)
	# pale reef sand already reflects most of the light: keep its ripples from blowing out to white
	var sub_c: Color = Data.SUBSTRATE_COLORS.get(td.substrate, Color(0.6, 0.55, 0.45))
	var pale := clampf((sub_c.get_luminance() - 0.55) / 0.4, 0.0, 1.0)
	_sub_set("caustic", (lt.energy * 1.1 * clarity * (1.0 - 0.6 * pale)) if on else 0.0)
	_sub_set("caustic_color", lt.color)
	_sub_set("surface_y", top)
	_sub_set("lamp_soft", soft)
	_sub_set("chop", chop)
	# frosted diffuser panel under the hood: milky when off, glowing in the light's colour when on
	if not light_strip.material_override is ShaderMaterial:
		var pm := ShaderMaterial.new()
		pm.shader = preload("res://shaders/lamp_panel.gdshader")
		pm.set_shader_parameter("half_size", Vector2(W * 0.43, D * 0.25))
		light_strip.material_override = pm
	light_strip.material_override.set_shader_parameter("color", lt.color)
	light_strip.material_override.set_shader_parameter("on", 1.0 if on else 0.0)
	_update_labels()
	_update_mirrors(true)

const GLASS_SHADER := preload("res://shaders/glass_algae.gdshader")
const HEAT_SHADER := preload("res://shaders/heat_glow.gdshader")
const SUBSTRATE_SHADER := preload("res://shaders/substrate.gdshader")
var _sub_mat: ShaderMaterial
var _pebble_sub := "?"

## Gravel / sand look: textured stones on the floor plus a scatter of loose 3D pebbles on top.
func _update_substrate(dirt: float) -> void:
	var sub := String(td.substrate)
	var col: Color = Data.SUBSTRATE_COLORS.get(sub, Color(0.6, 0.5, 0.4))
	if _sub_mat == null:
		_sub_mat = ShaderMaterial.new()
		_sub_mat.shader = SUBSTRATE_SHADER
		substrate.material_override = _sub_mat
	_sub_set("dirt", dirt)
	if sub == _pebble_sub:
		return
	_pebble_sub = sub
	var sandy := 1.0 if sub in ["live_sand", "aragonite"] else 0.0
	var grain := 0.008
	var mixed := 0.55
	match sub:
		"aqua_soil":
			grain = 0.0045
			mixed = 0.3
		"crushed_coral":
			grain = 0.006
			mixed = 0.35
		"live_sand":
			mixed = 1.0            # bits of shell, rust and dark mineral
		"aragonite":
			mixed = 0.25           # nearly all the same pale little balls
		"gravel_black", "gravel_white", "gravel_pink", "gravel_blue":
			mixed = 0.3
	_sub_mat.set_shader_parameter("color", col)
	_sub_mat.set_shader_parameter("grain", grain)
	_sub_mat.set_shader_parameter("sandy", sandy)
	_sub_mat.set_shader_parameter("mixed", mixed)
	if bed:
		bed.queue_free()
		bed = null
		_sub_mat.set_shader_parameter("bumpy", 0.0)
		_sub_mat.set_shader_parameter("loose", 0.0)
		_sub_mat.set_shader_parameter("deep", 0.0)

var feeding := false            # somebody is holding the food over the water
var feed_spot := Vector3.ZERO

func feeding_time(on: bool) -> void:
	feeding = on
	for f in fish_nodes:
		if is_instance_valid(f) and not f.data.dead:
			if on:
				f.food_alert = randf_range(0.2, 1.4)       # they notice one after another
			elif f.state == "beg":
				f._pick_action()

## Fish take turns at the surface: a few places round the food, everyone else waits below.
var _front := [null, null, null, null, null]

func feed_middle(size: float) -> Vector3:
	var mx := maxf(W * 0.5 - 0.02 - size, 0.0)
	var mz := maxf(D * 0.5 - 0.02 - size, 0.0)
	return Vector3(clampf(feed_spot.x, -mx, mx), feed_spot.y, clampf(feed_spot.z, -mz, mz))

func front_width() -> float:
	var w := 0.0
	for f in _front:
		if f != null and is_instance_valid(f):
			w = maxf(w, f._bw)
	return w

## Which place it has (0-4), or -1 while there's no room.
func front_place(fish) -> int:
	var used := 0.0
	var free := []
	var mine := -1
	for i in range(_front.size()):
		var f = _front[i]
		if f == null or not is_instance_valid(f) or f.state != "beg" or f.data.dead:
			_front[i] = null
			free.append(i)
		else:
			used += f.L
			if f == fish:
				mine = i
	if mine >= 0:
		return mine
	if free.is_empty() or fish.beg_rest > 0.0 or (used > 0.0 and used + fish.L > 0.42):
		return -1
	var best: int = free[0]
	var best_d := INF
	for i in free:                                       # the place nearest to it
		var a: float = i * TAU / 5.0 + 0.6
		var d: float = (feed_spot + Vector3(cos(a), 0, sin(a)) * fish.L).distance_squared_to(fish.position)
		if d < best_d:
			best_d = d
			best = i
	_front[best] = fish
	fish.beg_turn = randf_range(1.6, 3.2)
	return best

func leave_front(fish) -> void:
	for i in range(_front.size()):
		if is_instance_valid(_front[i]) and _front[i] == fish:
			_front[i] = null

## Nobody swims through anybody else. Every fish is a rounded body as long, wide and tall as it really is; when
## two touch they shoulder each other aside, the smaller one giving way more.
const NO_SPACE := ["hiding", "go_hide", "leave_hide", "go_door", "bury", "graze", "dead"]

func body_overlap(a, b) -> Vector3:      # which way and how far a has to move to be clear of b
	var off: Vector3 = a.position - b.position
	var ga: float = a.grow_scale
	var gb: float = b.grow_scale
	var reach: float = (a.L * ga + b.L * gb) * 0.5
	if off.length_squared() > reach * reach * 1.7:
		return Vector3.ZERO
	var r: float = (a._bw * ga + b._bw * gb) * 0.5
	var k: float = r / maxf((a._bh * ga + b._bh * gb) * 0.5, 0.0001)      # squash upright so a tall thin fish is round
	var sq := Vector3(1, k, 1)
	var da: Vector3 = -a.transform.basis.z.normalized() * maxf(a.L * ga * 0.46 - a._bw * ga * 0.5, 0.001) * sq
	var db: Vector3 = -b.transform.basis.z.normalized() * maxf(b.L * gb * 0.46 - b._bw * gb * 0.5, 0.001) * sq
	off *= sq
	# closest points of the two centre lines
	var aa := da.length_squared()
	var bb := db.length_squared()
	var ab := da.dot(db)
	var ao := da.dot(off)
	var bo := db.dot(off)
	var den := aa * bb - ab * ab
	var s := clampf((ab * bo - bb * ao) / den, -1.0, 1.0) if den > 1e-12 else 0.0
	var u := clampf((ab * s + bo) / bb, -1.0, 1.0)
	s = clampf((ab * u - ao) / aa, -1.0, 1.0)
	var gap: Vector3 = off + da * s - db * u
	var d := gap.length()
	if d >= r:
		return Vector3.ZERO
	var way := gap / d if d > 0.0005 else Vector3(-da.z, 0, da.x).normalized()
	way.y *= 0.5 * k                      # sideways rather than up and down
	if way.length_squared() < 0.0001:
		way = Vector3(-da.z, 0, da.x)
	return way.normalized() * (r - d)

## A snail's shell: hard and round, and it doesn't move for anybody. How far fish f has to go to be clear of snail s.
func shell_overlap(f, s) -> Vector3:
	var r: float = s.L * s.grow_scale * 0.46
	var g: float = f.grow_scale
	var mid: Vector3 = s.transform * (s.body_root.transform * Vector3(0, s.L * 0.45, s.L * 0.05))
	var off: Vector3 = f.position - mid
	if off.length() > r + f.L * g * 0.75:
		return Vector3.ZERO
	var w: float = maxf(f._bw, f.L * 0.1) * g * 0.5
	var h: float = maxf(f._bh, f.L * 0.1) * g * 0.5
	var line: Vector3 = -f.transform.basis.z.normalized() * f.L * g * 0.46
	var at := off + line * clampf(-off.dot(line) / line.length_squared(), -1.0, 1.0)
	var d := at.length()
	var way := at / d if d > 0.0005 else Vector3.UP
	var clear := r + lerpf(w, h, absf(way.y))
	return way * (clear - d) if d < clear else Vector3.ZERO

func _clear_of_shells(delta: float) -> void:
	if cam_d > 8.0:                       # too far off to see
		return
	var shells := []
	for f in fish_nodes:
		if is_instance_valid(f) and f.sp.shape == "snail" and not f.is_queued_for_deletion():
			shells.append(f)
	if shells.is_empty():
		return
	for f in fish_nodes:
		if not is_instance_valid(f) or f.crawler or f.state in ["hiding", "go_hide", "leave_hide", "mate"]:
			continue
		for s in shells:
			var push := shell_overlap(f, s)
			if push == Vector3.ZERO:
				continue
			f.position = clamp_point(f.position + push.limit_length(delta * maxf(0.35, f.vel.length() * 1.6)), f._edge if f._edge >= 0.0 else f.L * 0.5)
			var way := push.normalized()                      # it slides along the shell, not on into it
			var into: float = f.vel.dot(way)
			if into < 0.0:
				f.vel -= way * into

func _spread_fish(delta: float) -> void:
	_clear_of_shells(delta)
	var live := []
	for f in fish_nodes:
		if is_instance_valid(f) and not f.data.dead and not f.state in NO_SPACE and f._bw > 0.0:
			live.append(f)
	var pace := minf(1.0, delta * 9.0)
	for i in range(live.size()):
		var a = live[i]
		for j in range(i + 1, live.size()):
			var b = live[j]
			var push := body_overlap(a, b)
			if push == Vector3.ZERO:
				continue
			if a.state == "mate" and b.state == "mate":      # those two want to be this close
				continue
			if a.state == "brood" or b.state == "brood":      # a parent and its swarm
				continue
			if a.crawler or b.crawler:
				push.y = 0.0
			var ma: float = pow(a.L * a.grow_scale, 1.5)
			var mb: float = pow(b.L * b.grow_scale, 1.5)
			if a.state == "mate":                 # everyone else makes room
				ma *= 60.0
			elif b.state == "mate":
				mb *= 60.0
			push = (push * pace).limit_length(0.25 * delta)
			a.position += push * (mb / (ma + mb))
			b.position -= push * (ma / (ma + mb))
			for x in [a, b]:          # making room never lifts a fin out of the water
				if not x.crawler and x.position.y + x.L * 1.2 > water_h:
					x.position.y = minf(x.position.y, x._highest())

var debris: TankDebris          # crumbs, droppings and floating gunk
var _intakes := []              # where the filter pulls things in (water_root space)

func get_debris() -> TankDebris:
	if debris == null:
		debris = TankDebris.new()
		water_root.add_child(debris)
		debris.setup(self)
		debris.intakes = _intakes
	return debris

func _add_intake(world: Vector3, r: float, reach: float, spongy: bool) -> void:
	_intakes.append([world - water_root.position, r, reach, spongy])

## The filter just swallowed something: a tiny swirl of the sponge's own dust.
func filter_gulp(n: Array, _p: Vector3) -> void:
	td["filter_ate"] = int(td.get("filter_ate", 0)) + 1
	if n[3] and is_instance_valid(_sponge):
		var tw := _sponge.create_tween()
		tw.tween_property(_sponge, "scale", Vector3(1.03, 0.985, 1.03), 0.08)
		tw.tween_property(_sponge, "scale", Vector3.ONE, 0.2)

var bed: GravelBed              # the loose stones on top (made the first time you come near)

## A look shared by the bed and the loose stones on it.
func _sub_set(key: String, v) -> void:
	_sub_mat.set_shader_parameter(key, v)
	if bed:
		bed.look(key, v)

func get_bed() -> GravelBed:
	if bed == null and _sub_mat != null:
		bed = GravelBed.new()
		water_root.add_child(bed)
		bed.setup(self, _pebble_sub, _sub_mat.get_shader_parameter("color"), _sub_mat.get_shader_parameter("grain"),
			float(_sub_mat.get_shader_parameter("sandy")) > 0.5, _sub_mat.get_shader_parameter("mixed"))
		_sub_mat.set_shader_parameter("hmap", bed.htex)
		_sub_mat.set_shader_parameter("half_size", Vector2(W - 0.014, D - 0.014) * 0.5)
		_sub_mat.set_shader_parameter("bumpy", 1.0)
		bed.set_far(cam_d + W)
		for k in ["dirt", "caustic", "caustic_color", "surface_y", "lamp_soft", "chop", "heat", "heat_pos"]:
			var v = _sub_mat.get_shader_parameter(k)
			if v != null:
				bed.look(k, v)
	return bed

const FLOW_SHADER := preload("res://shaders/water_flow.gdshader")
const SURFACE_SHADER := preload("res://shaders/water_surface.gdshader")
var _powered := true
var heater_heating := true
var _heater_glass: MeshInstance3D
var _heater_elem: MeshInstance3D
var _heater_led: MeshInstance3D
var _heater_cap: MeshInstance3D       # the black top with its dial, and the cord
var _heater_glow: Node3D       # warm light on the glass and in the water; the gravel's part is in its shader
# filter current, in water-local space (same space as the fish)
var flow_src := Vector3.ZERO
var flow_dir := Vector3.FORWARD
var flow_power := 0.0       # metres/second right at the outflow
var flow_halfw := 0.0       # half-length of a spray bar (line-shaped outflow)

func refresh_equipment() -> void:
	for c in equip_root.get_children():
		c.queue_free()
	_clear_equipment_zones()
	_powered = not Game.power_out
	var top := STAND_H + H
	if td.heater:
		# glass heater tube with a black cap, a glowing element inside and a red LED that's lit while powered
		var hp: Vector3 = water_root.position + Vector3(-W * 0.5 + 0.03, H * 0.45, -D * 0.5 + 0.03)
		var hl := H * 0.6
		# the thermostat clicks the heater on and off; while on, the LED, element, glass and a warm glow light up
		# a clear tube you can look into: a ceramic core with the heating wire wound round it
		_heater_glass = Mk.cyl(equip_root, 0.0125, 0.0125, hl, Color(0.85, 0.92, 0.95, 0.22), hp, 16)
		Mk.sphere(equip_root, 0.0125, Color(0.85, 0.92, 0.95, 0.3), hp - Vector3(0, hl * 0.5, 0), Vector3(1, 0.8, 1), 14)
		Mk.cyl(equip_root, 0.0052, 0.0052, hl * 0.66, Color(0.86, 0.84, 0.78), hp - Vector3(0, hl * 0.12, 0), 10)
		var wire := Pen.new()
		var turns := int(hl * 0.62 / 0.0085)
		var wind := []
		for k in range(turns * 8 + 1):
			var an := TAU * k / 8.0
			wind.append(Vector3(cos(an) * 0.0072, (float(k) / (turns * 8) - 0.5) * hl * 0.62, sin(an) * 0.0072))
		wire.tube(wind, 0.0013, Color.WHITE, 4)
		# both ends run on as straight leads: one up from the top turn, one from the bottom turn up through
		# the hollow core, into the thermostat block under the cap
		var top_y := hl * 0.31
		var into := hl * 0.5
		wire.tube([wind[-1], Vector3(0.0066, top_y + 0.004, 0.0), Vector3(0.0045, top_y + 0.014, 0.0), Vector3(0.0045, into, 0.0)], 0.0012, Color.WHITE, 5)
		wire.tube([wind[0], Vector3(0.0066, -top_y - 0.005, 0.0), Vector3(0.0, -top_y - 0.012, 0.0), Vector3(-0.0062, -top_y - 0.006, 0.0),
			Vector3(-0.0062, -top_y, 0.0)], 0.0012, Color.WHITE, 5)
		wire.tube([Vector3(-0.0045, hl * 0.33, 0.0), Vector3(-0.0045, into, 0.0)], 0.0012, Color.WHITE, 5)
		Mk.box(equip_root, Vector3(0.014, 0.022, 0.006), Color(0.16, 0.34, 0.2), hp + Vector3(0, hl * 0.41, 0))         # thermostat board
		Mk.cyl(equip_root, 0.0075, 0.0075, 0.006, Color(0.72, 0.6, 0.35), hp + Vector3(0, hl * 0.215, 0), 12)            # brass collar on the core
		_heater_elem = wire.commit(equip_root, null)
		_heater_elem.position = hp - Vector3(0, hl * 0.12, 0)
		Mk.box(equip_root, Vector3(0.012, 0.03, 0.001), Color(0.9, 0.9, 0.88), hp + Vector3(0, hl * 0.33, 0.0125))     # printed scale
		for k in range(4):
			Mk.box(equip_root, Vector3(0.007, 0.0012, 0.0006), Color(0.15, 0.15, 0.15), hp + Vector3(0, hl * 0.33 - 0.01 + k * 0.0065, 0.0133))
		for sy in [-0.3, 0.42]:                # suction-cup clips holding it to the back glass
			Mk.cyl(equip_root, 0.0148, 0.0148, 0.007, Color(0.1, 0.1, 0.11), hp + Vector3(0, hl * sy, 0), 14)
			var cup := Mk.cyl(equip_root, 0.013, 0.007, 0.008, Color(0.13, 0.14, 0.15), hp + Vector3(0, hl * sy, -0.018), 14)
			cup.rotation.x = -PI * 0.5
		_heater_top(hp + Vector3(0, hl * 0.5, 0))
		_heater_led = Mk.sphere(equip_root, 0.0035, Color(0.25, 0.05, 0.05), hp + Vector3(0, hl * 0.5, 0.0142), Vector3.ONE, 8)
		_heater_glow = Node3D.new()
		_heater_glow.position = hp
		equip_root.add_child(_heater_glow)
		var reach := 0.24
		var tall := hl + reach * 1.6
		# [quad size, position, turned to the side glass, strength]
		for g in [[Vector2(reach * 2.0, tall), Vector3(0, 0, -0.022), false, 0.17], [Vector2(reach * 2.0, tall), Vector3(-0.021, 0, 0), true, 0.13],
				[Vector2(0.075, hl + 0.05), Vector3(0, -hl * 0.06, 0.0), false, 0.2]]:
			var gm := ShaderMaterial.new()
			gm.shader = HEAT_SHADER
			gm.set_shader_parameter("tube", hl * 0.8 / g[0].y)
			gm.set_shader_parameter("strength", g[3])
			gm.render_priority = 1
			var gq := _clipped_quad(g[0], hp + g[1], g[2])
			gq.material_override = gm
			gq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_heater_glow.add_child(gq)
		_apply_heater_lit()
	if is_instance_valid(thermo_root):
		thermo_root.queue_free()
		thermo_root = null
	if td.get("thermo", false):
		_build_thermometer()
		StaticBatch.fuse(thermo_root, [_thermo_col])
	if td.air and _powered:
		AquaBuild.bubbles(equip_root, water_root.position + Vector3(-W * 0.3, floor_y() + 0.01, -D * 0.3), water_h - 0.06, 24, 0.012)
	if td.co2:
		Mk.cyl(equip_root, 0.04, 0.04, 0.35, Color(0.15, 0.15, 0.15), Vector3(W * 0.5 - 0.05, 0.2, D * 0.5 + 0.1), 10)
	if td.get("skimmer", false):
		# protein skimmer hanging on the back glass: a tall body with a foam-filled collection cup
		var sx := -W * 0.5 + 0.12
		var sz := -D * 0.5 - 0.06
		Mk.cyl(equip_root, 0.045, 0.045, H * 0.75, Color(0.1, 0.12, 0.15), Vector3(sx, STAND_H + H * 0.45, sz), 12)
		Mk.cyl(equip_root, 0.05, 0.05, 0.08, Mk.clear_mat(Color(0.9, 0.95, 1.0, 0.35)), Vector3(sx, STAND_H + H * 0.88, sz), 12)
		Mk.cyl(equip_root, 0.045, 0.045, 0.05, Color(0.55, 0.48, 0.25), Vector3(sx, STAND_H + H * 0.86, sz), 12)
		Mk.box(equip_root, Vector3(0.03, 0.06, 0.08), Color(0.1, 0.12, 0.15), Vector3(sx, STAND_H + H - 0.02, sz + 0.05))
		if _powered:
			AquaBuild.bubbles(equip_root, Vector3(sx, STAND_H + H * 0.15, sz), H * 0.65, 30, 0.02)
	if td.get("wave", false):
		# wavemaker powerhead stuck to the side glass, pushing a strong sideways current
		var wx := W * 0.5 - 0.035
		var wy := water_root.position.y + water_h * 0.65
		var wz := -D * 0.25
		var wm := Mk.cyl(equip_root, 0.03, 0.03, 0.05, Color(0.12, 0.12, 0.14), Vector3(wx, wy, wz), 12)
		wm.rotation.z = PI * 0.5
		Mk.cyl(equip_root, 0.034, 0.03, 0.015, Color(0.2, 0.22, 0.25), Vector3(wx - 0.03, wy, wz), 12).rotation.z = PI * 0.5
	_intakes.clear()
	var src := Vector2(0.5, 0.1)
	var strength := 0.0
	flow_power = 0.0
	flow_halfw = 0.0
	match int(td.filter):
		1:
			src = _build_sponge_filter()
			strength = 0.55
		2:
			src = _build_hob_filter(top)
			strength = 1.0
		3:
			src = _build_canister_filter(top)
			strength = 0.75
	if not _powered:
		strength = 0.0
		flow_power = 0.0
	if td.get("wave", false) and _powered:
		# the wavemaker dominates the current: a strong sweep along the tank
		var wp := Vector3(W * 0.5 - 0.06, water_root.position.y + water_h * 0.65, -D * 0.25)
		_flow_specks(wp, Vector3(-1, 0, 0.15), 0.12, 24, Vector3(0.01, 0.02, 0.02))
		_set_flow(wp, Vector3(-1, 0, 0.15), maxf(flow_power, 0.11), 0.0)
		strength = maxf(strength, 0.8)
	# merge the fixed bits of equipment; the parts that change (heater glow, sponge, thermometer column) stay
	StaticBatch.fuse(equip_root, [_heater_glass, _heater_elem, _heater_led, _sponge, _thermo_col].filter(
		func(m): return is_instance_valid(m)))
	# bubbling / trickling sound near the tank while the filter or air pump runs
	if _powered and (int(td.filter) > 0 or td.air):
		var kind: String = ["bubbles", "bubbles", "trickle", "soft"][clampi(int(td.filter), 0, 3)]
		var bp := Sfx.bubble_player(strength if strength > 0.0 else 0.4, kind)
		bp.position = water_root.position + Vector3(src.x, water_h, src.y)
		equip_root.add_child(bp)
	# animated water surface (ripples from the outflow + waves carried by the current)
	var q := QuadMesh.new()
	q.size = Vector2(W - 0.014, D - 0.014)
	var sm := ShaderMaterial.new()
	sm.shader = SURFACE_SHADER
	sm.render_priority = 1
	sm.set_shader_parameter("src", Vector2((src.x + W * 0.5) / W, (src.y + D * 0.5) / D))
	sm.set_shader_parameter("size", Vector2(W, D))
	sm.set_shader_parameter("flow", Vector2(0.0, 1.0))
	sm.set_shader_parameter("strength", strength)
	q.subdivide_width = 60
	q.subdivide_depth = 20
	_surf_mat = sm
	_light_surface()
	var surf := Mk._mi(q, sm, water_root.position + Vector3(0, water_h + 0.001, 0), equip_root)
	surf.rotation.x = -PI * 0.5
	surf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

var _surf_mat: ShaderMaterial
func _light_surface() -> void:
	if _surf_mat:
		_surf_mat.set_shader_parameter("lid", 0.0 if _lid_open or hood_pivot == null else 1.0)
		_surf_mat.set_shader_parameter("lamp", 1.0 if lamp_on() else 0.0)
		_surf_mat.set_shader_parameter("lamp_col", Data.LIGHT_TIERS[clampi(int(td.light), 0, Data.LIGHT_TIERS.size() - 1)].color)
		_surf_mat.set_shader_parameter("lamp_box", Vector4(W * 0.42, minf(0.07, D * 0.2), 0.12, 0.0))

## Something touches the surface: real ripples if this is the tank in front of you.
func splash(p: Vector3, r: float, power: float) -> bool:
	if absf(power) > 0.004:
		if rings.size() > 12:
			rings.pop_front()
		rings.append([Vector2(p.x, p.z), water_t, power])
	if main == null or main.water == null or main.water.tank != self:
		return false
	main.water.splash(self, p, r, power)
	return true

## Water-local Y (relative to the tank node) of the water surface.
func _surf_y() -> float:
	return water_root.position.y + water_h

func _clear_tube_mat() -> StandardMaterial3D:
	return Mk.clear_mat(Color(0.85, 0.95, 1.0, 0.35))

## Sponge filter: air lifts water up the tube, bubbles stream out at the surface.
var _sponge: MeshInstance3D

## The sponge clogs up with gunk as the tank gets dirty and is rinsed clean by a water change.
func _update_sponge() -> void:
	if _sponge == null or not is_instance_valid(_sponge):
		return
	if not _sponge.material_override is ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/foam.gdshader")
		_sponge.material_override = m
	_sponge.material_override.set_shader_parameter("gunk", clampf(float(td.dirt) / 80.0, 0.0, 1.0))

func _build_sponge_filter() -> Vector2:
	var x := W * 0.5 - 0.07
	var z := -D * 0.5 + 0.065
	var base_y := water_root.position.y + floor_y()
	Mk.cyl(equip_root, 0.045, 0.045, 0.012, Color(0.1, 0.1, 0.1), Vector3(x, base_y + 0.006, z), 12)
	_sponge = Mk.cyl(equip_root, 0.036, 0.041, 0.09, Color(0.28, 0.3, 0.33), Vector3(x, base_y + 0.057, z), 28)
	(_sponge.mesh as CylinderMesh).rings = 26
	_update_sponge()
	_add_intake(Vector3(x, base_y + 0.057, z), 0.04, 0.15, true)
	var tube_bot := base_y + 0.1
	var tube_top := _surf_y() - 0.015
	Mk.cyl(equip_root, 0.009, 0.009, tube_top - tube_bot, _clear_tube_mat(), Vector3(x, (tube_top + tube_bot) * 0.5, z), 8)
	Mk.cyl(equip_root, 0.012, 0.009, 0.02, Color(0.1, 0.1, 0.1), Vector3(x, tube_top, z), 8)
	var air_top := STAND_H + H + 0.06
	Mk.cyl(equip_root, 0.0025, 0.0025, air_top - tube_top, Color(0.15, 0.15, 0.15), Vector3(x + 0.012, (air_top + tube_top) * 0.5, z), 4)
	if _powered:
		var b := AquaBuild.bubbles(equip_root, Vector3(x, tube_bot, z), tube_top - tube_bot, 45, 0.003)
		b.initial_velocity_min = 0.28
		b.initial_velocity_max = 0.34
		b.lifetime = (tube_top - tube_bot) / 0.31
		# water spilling out of the top of the tube, pushing a gentle current
		_flow_specks(Vector3(x, tube_top - 0.01, z + 0.01), Vector3(-0.3, -0.1, 1), 0.07, 20, Vector3(0.01, 0.005, 0.01))
		_set_flow(Vector3(x, tube_top - 0.01, z + 0.01), Vector3(-0.3, -0.1, 1), 0.045, 0.0)
		var pop := _particles(Vector3(x, tube_top, z), Vector3(0, 1, 0), 0.05, 0.25, 14, 60.0, Vector3(0, -0.3, 0), 0.003,
			Color(0.95, 0.98, 1.0, 0.7), Vector3(0.006, 0.002, 0.006))
		pop.initial_velocity_max = 0.09
	return Vector2(x, z)

## Hang-on-back filter: a waterfall pours from the lip back into the tank.
func _build_hob_filter(top: float) -> Vector2:
	var x := W * 0.3
	var back := -D * 0.5
	var surf := _surf_y()
	Mk.box(equip_root, Vector3(0.15, 0.17, 0.08), Color(0.12, 0.14, 0.18), Vector3(x, top - 0.05, back - 0.045))
	Mk.box(equip_root, Vector3(0.155, 0.015, 0.085), Color(0.2, 0.22, 0.27), Vector3(x, top + 0.04, back - 0.045))
	var lip_y := minf(top - 0.012, surf + 0.07)
	Mk.box(equip_root, Vector3(0.12, 0.01, 0.055), Color(0.14, 0.16, 0.2), Vector3(x, lip_y, back + 0.022))
	Mk.box(equip_root, Vector3(0.12, 0.03, 0.006), Color(0.14, 0.16, 0.2), Vector3(x, lip_y + 0.015, back + 0.004))
	# intake tube with strainer
	var ix := x - 0.1
	var in_bot := water_root.position.y + floor_y() + 0.08
	Mk.cyl(equip_root, 0.012, 0.012, top - in_bot, Color(0.15, 0.17, 0.2), Vector3(ix, (top + in_bot) * 0.5, back + 0.03), 10)
	var strainer := Mk.cyl(equip_root, 0.017, 0.017, 0.07, Color(0.08, 0.08, 0.08), Vector3(ix, in_bot - 0.02, back + 0.03), 10)
	strainer.name = "Strainer"
	_add_intake(Vector3(ix, in_bot - 0.02, back + 0.03), 0.017, 0.16, false)
	if _powered:
		var fall := lip_y - surf + 0.035   # pours on below the surface line
		var mid_y := lip_y - fall * 0.5
		var q := QuadMesh.new()
		q.size = Vector2(0.11, fall)
		var fm := ShaderMaterial.new()
		fm.shader = FLOW_SHADER
		fm.render_priority = 2
		fm.set_shader_parameter("opacity", 0.85)
		var sheet := Mk._mi(q, fm, Vector3(x, mid_y, back + 0.05), equip_root)
		sheet.rotation.x = -0.25
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# second, slightly offset sheet so it looks thick from any angle
		var sheet2 := Mk._mi(q, fm, Vector3(x, mid_y, back + 0.054), equip_root)
		sheet2.rotation = Vector3(-0.25, 0.5, 0)
		sheet2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# plunging bubbles: driven down by the falling water, then float back up
		var plunge := _particles(Vector3(x, surf - 0.01, back + 0.055), Vector3(0, -1, 0.25), 0.22, 1.1, 45, 22.0,
			Vector3(0, 0.45, 0), 0.0035, Color(0.9, 0.97, 1.0, 0.65), Vector3(0.05, 0.004, 0.008))
		plunge.damping_min = 0.1
		plunge.damping_max = 0.2
		# splash droplets at the surface
		_particles(Vector3(x, surf + 0.004, back + 0.06), Vector3(0, 1, 0.3), 0.18, 0.3, 18, 40.0, Vector3(0, -2.0, 0), 0.003,
			Color(0.95, 0.98, 1.0, 0.8), Vector3(0.05, 0.002, 0.01))
		# current carried across the tank, and specks drifting into the intake
		_flow_specks(Vector3(x, surf - 0.05, back + 0.08), Vector3(0, -0.15, 1), 0.14, 40, Vector3(0.05, 0.03, 0.01))
		_set_flow(Vector3(x, surf - 0.04, back + 0.07), Vector3(0, -0.35, 1), 0.1, 0.03)
		var suck := _particles(Vector3(ix, in_bot - 0.02, back + 0.12), Vector3(0, 0, -1), 0.05, 1.6, 12, 35.0,
			Vector3.ZERO, 0.0025, Color(1, 1, 1, 0.4), Vector3(0.04, 0.04, 0.02))
		suck.damping_min = 0.0
	return Vector2(x, back + 0.055)

## Canister filter: canister beside the stand, hoses over the rim, spray bar pushing a strong current.
func _build_canister_filter(top: float) -> Vector2:
	var cx := W * 0.5 + 0.17
	var cz := -D * 0.5 + 0.12
	var surf := _surf_y()
	Mk.cyl(equip_root, 0.095, 0.1, 0.38, Color(0.1, 0.11, 0.13), Vector3(cx, 0.19, cz), 16)
	Mk.cyl(equip_root, 0.1, 0.1, 0.05, Color(0.22, 0.24, 0.28), Vector3(cx, 0.4, cz), 16)
	Mk.box(equip_root, Vector3(0.05, 0.03, 0.12), Color(0.3, 0.32, 0.36), Vector3(cx, 0.44, cz))
	Mk.label(equip_root, "CANISTER", 18, Vector3(cx, 0.25, cz + 0.101), Color(0.7, 0.8, 0.9))
	var hose := Mk.mat(Color(0.35, 0.5, 0.45, 0.85), 0.4)
	var hy := top + 0.085
	var in_x := W * 0.5 - 0.05
	var out_z := -D * 0.5 + 0.04
	var in_z := -D * 0.5 + 0.1
	for hz in [out_z, in_z]:
		Mk.cyl(equip_root, 0.008, 0.008, hy - 0.45, hose, Vector3(cx, (hy + 0.45) * 0.5, hz), 8)
		var hb := Mk.cyl(equip_root, 0.008, 0.008, cx - in_x, hose, Vector3((cx + in_x) * 0.5, hy, hz), 8)
		hb.rotation.z = PI * 0.5
	# outflow: down into the water, then a spray bar along the back glass
	var bar_y := surf - 0.05
	Mk.cyl(equip_root, 0.008, 0.008, hy - bar_y, Color(0.15, 0.17, 0.2), Vector3(in_x, (hy + bar_y) * 0.5, out_z), 8)
	var bar_len := W * 0.4
	var bar := Mk.cyl(equip_root, 0.008, 0.008, bar_len, Color(0.15, 0.17, 0.2), Vector3(in_x - bar_len * 0.5, bar_y, out_z), 8)
	bar.rotation.z = PI * 0.5
	for k in range(6):
		Mk.box(equip_root, Vector3(0.006, 0.006, 0.004), Color(0.05, 0.05, 0.05),
			Vector3(in_x - bar_len * (k + 0.5) / 6.0, bar_y, out_z + 0.008))
	# intake with strainer
	var in_bot := water_root.position.y + floor_y() + 0.09
	Mk.cyl(equip_root, 0.01, 0.01, hy - in_bot, Color(0.15, 0.17, 0.2), Vector3(in_x, (hy + in_bot) * 0.5, in_z), 8)
	Mk.cyl(equip_root, 0.016, 0.016, 0.07, Color(0.08, 0.08, 0.08), Vector3(in_x, in_bot - 0.02, in_z), 10)
	_add_intake(Vector3(in_x, in_bot - 0.02, in_z), 0.016, 0.18, false)
	if _powered:
		var center := Vector3(in_x - bar_len * 0.5, bar_y, out_z + 0.012)
		var jets := _particles(center, Vector3(0, -0.05, 1), 0.28, D / 0.22, 70, 6.0, Vector3(0, 0.05, 0), 0.0028,
			Color(0.95, 0.98, 1.0, 0.6), Vector3(bar_len * 0.5, 0.002, 0.002))
		jets.damping_min = 0.08
		jets.damping_max = 0.12
		_flow_specks(center + Vector3(0, -0.04, 0.02), Vector3(0, -0.3, 1), 0.12, 50, Vector3(bar_len * 0.5, 0.05, 0.01))
		_set_flow(center, Vector3(0, -0.12, 1), 0.13, bar_len * 0.5)
		_particles(Vector3(in_x, in_bot - 0.02, in_z + 0.08), Vector3(0, 0, -1), 0.05, 1.6, 12, 35.0, Vector3.ZERO, 0.0025,
			Color(1, 1, 1, 0.4), Vector3(0.04, 0.04, 0.02))
	return Vector2(in_x - bar_len * 0.5, out_z + 0.02)

func _sfx(snd: String, vol := 0.0, pitch := 1.0) -> void:
	if is_inside_tree():
		Sfx.play_3d(snd, global_position + Vector3(0, STAND_H + H * 0.6, D * 0.5), vol, pitch)

func _set_flow(tank_local: Vector3, dir: Vector3, power: float, halfw: float) -> void:
	flow_src = tank_local - water_root.position
	flow_dir = dir.normalized()
	flow_power = power
	flow_halfw = halfw

## How much the surface moves, and from where: the filter's outflow, bubbles that burst, a wavemaker.
func _chop(point: float) -> Vector4:
	var hard := 0.0
	var from := Vector3(flow_src.x, 0, flow_src.z)
	if _powered:
		hard = minf(flow_power / 0.13, 1.0)
		if int(td.filter) == 1:              # the sponge filter's bubbles break at the top
			hard = 0.5
		if td.get("wave", false):
			hard = 1.0
		if td.air:
			if hard < 0.05:
				from = Vector3(-W * 0.3, 0, -D * 0.3)
			hard = minf(hard + 0.3, 1.0)
	var w := water_root.to_global(from) if is_inside_tree() else from
	return Vector4(w.x, w.z, hard, point)

## Current velocity at a water-local point: a jet from the outflow that spreads and weakens
## as it crosses the tank, plus a slow return flow along the bottom.
func flow_at(p: Vector3) -> Vector3:
	if flow_power <= 0.0:
		return Vector3.ZERO
	var rel := p - flow_src
	if flow_halfw > 0.0:   # spray bar runs along X
		rel.x = signf(rel.x) * maxf(absf(rel.x) - flow_halfw, 0.0)
	var along := rel.dot(flow_dir)
	if along < -0.04:
		return Vector3(0, 0, -0.12 * flow_power) if p.y < water_h * 0.3 else Vector3.ZERO
	var lateral := (rel - flow_dir * along).length()
	var width := 0.05 + maxf(along, 0.0) * 0.35          # the jet widens as it travels
	var fade := exp(-maxf(along, 0.0) / maxf(D * 0.9, 0.2))
	var v := flow_dir * flow_power * fade * exp(-pow(lateral / width, 2.0))
	if p.y < water_h * 0.3:
		v += Vector3(0, 0, -0.12 * flow_power)
	return v

# ------------------------------------------------------------------ breeding
func _hide_decor_count() -> int:
	var n := 0
	for d in td.decor:
		if Data.DECOR[d.id].get("hide", false):
			n += 1
	return n

## Why a species can't breed here right now ("" = it can).
func breed_block(sp: String) -> String:
	var b: Dictionary = Data.BREED.get(sp, {})
	if b.is_empty():
		return "doesn't breed in aquariums"
	var males := 0
	var females := 0
	for f in td.fish:
		if f.sp == sp and not f.dead and not f.sick and not Game.is_fry(f):
			if Game.fish_sex(f) == "f":
				females += 1
			else:
				males += 1
	if males == 0 or females == 0:
		return "needs a male and a female"
	if quality() < float(b.q):
		return "water quality must be %d%%+" % int(b.q)
	if b.needs == "plants" and td.plants.size() < 2:
		return "needs live plants"
	if b.needs == "cave" and _hide_decor_count() == 0:
		return "needs a cave or hiding decoration"
	if bioload() >= float(spec.cap):
		return "tank is too full"
	if avg_hunger() > 60.0:
		return "too hungry"
	return ""

func _sim_breeding(hours: float, q: float, bio: float) -> void:
	if not td.has("eggs"):
		td.eggs = []
	var cover := maxf(0.15, 1.0 - td.plants.size() * 0.12 - _hide_decor_count() * 0.1)
	var big_fish := 0
	for f in td.fish:
		if not f.dead and not Game.is_fry(f) and float(Data.FISH[f.sp].size) >= 1.5:
			big_fish += 1
	var births := {}
	var eaten := 0
	var grown := 0
	# fry grow up, or get eaten if there's nowhere to hide
	for i in range(td.fish.size() - 1, -1, -1):
		var f: Dictionary = td.fish[i]
		if f.dead or not Game.is_fry(f):
			continue
		var grow_h: float = Data.BREED.get(f.sp, {}).get("grow", 48.0)
		f.age = float(f.age) + hours
		if f.age >= grow_h:
			for k in ["age", "kin", "nx", "ny", "nz", "ox", "oy", "oz"]:
				f.erase(k)
			grown += 1
			continue
		var risk := 0.012 * minf(big_fish, 6) * cover * hours * (BroodCare.SAFER if broods.guarded(f) else 1.0)
		if randf() < risk:
			_remove_fish_index(i)
			eaten += 1
	# pregnancies
	for f in td.fish.duplicate():
		if f.dead or not f.has("gravid"):
			continue
		f.gravid = float(f.gravid) - hours
		if f.gravid <= 0.0:
			f.erase("gravid")
			var b: Dictionary = Data.BREED[f.sp]
			var n := randi_range(int(b.brood[0]), int(b.brood[1]))
			var fnode = _node_for(f)
			var at: Vector3 = fnode.position if fnode != null else random_point("bottom", 0.03)
			births[f.sp] = births.get(f.sp, 0) + _add_fry(f.sp, n, at)
	# new pregnancies / egg clutches: a ready pair courts for a few hours, then spawns on its own
	if not td.has("court"):
		td.court = {}
	for sp in species_counts(true):
		var b: Dictionary = Data.BREED.get(sp, {})
		if b.is_empty():
			continue
		if breed_block(sp) != "" or Game.power_out or _breeding_busy(sp):
			td.court.erase(sp)
			continue
		var need := court_hours(sp, q)
		td.court[sp] = float(td.court.get(sp, 0.0)) + hours
		if float(td.court[sp]) < need:
			continue
		td.court.erase(sp)
		if b.kind == "live":
			for f in td.fish:
				if f.sp == sp and not f.dead and not f.sick and not Game.is_fry(f) and Game.fish_sex(f) == "f" \
						and not f.has("gravid"):
					f.gravid = float(b.gest)
					f.gest_total = float(b.gest)
					Game.emit_signal("notify", ("A %s is holding eggs in her mouth! She won't eat until the fry are out." if sp in BroodCare.MOUTH else ("A %s is carrying eggs under her tail!" if sp == "cherry_shrimp" else "A %s is pregnant! Fry are on the way.")) % Data.FISH[sp].name,
						Color(1, 0.85, 0.6))
					if cam_d < 5.0 and Courtship.STYLE.has(sp):
						courtship.start(sp, "lay")
					break
		else:
			var place := egg_place(String(b.get("spot", "floor")))
			var pos: Vector3 = place[0]
			var face: Vector3 = place[1]
			td.eggs.append({"sp": sp, "n": randi_range(int(b.brood[0]), int(b.brood[1])), "t": float(b.gest),
				"x": pos.x, "y": pos.y, "z": pos.z, "ox": face.x, "oy": face.y, "oz": face.z, "n0": 0})
			td.eggs[-1].n0 = td.eggs[-1].n
			if cam_d < 5.0 and not night_now():
				courtship.start(sp, "lay", td.eggs[-1])
			Game.emit_signal("notify", "%s laid eggs in a tank! Keep the water clean." % Data.FISH[sp].name,
				Color(1, 0.85, 0.6))
	# egg clutches: dirty water makes eggs go bad, otherwise they hatch
	for e in td.eggs.duplicate():
		e.t = float(e.t) - hours
		if q < 50.0 and randf() < 0.1 * hours:
			e.n = int(e.n) - 1
		# a clutch that should have a guard and has none gets picked at
		if BroodCare.abandoned(self, e.sp) and randf() < 0.02 * minf(big_fish, 6) * cover * hours:
			e.n = int(e.n) - 1
		if int(e.n) <= 0:
			td.eggs.erase(e)
		elif e.t <= 0.0:
			td.eggs.erase(e)
			births[e.sp] = births.get(e.sp, 0) + _add_fry(e.sp, int(e.n), Vector3(e.x, e.y, e.z), e)
	for sp in births:
		Game.track("fry_born", births[sp])
		if births[sp] > 0:
			var minders := broods.who(sp)
			Game.emit_signal("notify", "Your %s had %d babies! %s" % [Data.FISH[sp].name, births[sp],
				"Fry can be sold once they grow up." if minders == "" else "Watch %s guard them." % minders], Color(0.6, 1, 0.75))
	if eaten > 0:
		Game.emit_signal("notify", "%d fry got eaten! Add plants and caves so babies can hide." % eaten, Color(1, 0.7, 0.4))
	if grown > 0:
		Game.track("fry_grown", grown)
		Game.emit_signal("notify", "%d fry grew up and are ready to sell." % grown, Color(0.6, 1, 0.75))
	_refresh_eggs()

func _add_fry(sp: String, n: int, at: Vector3, egg := {}) -> int:
	var added := 0
	var kin := Game.next_uid()
	for k in range(n):
		# only as many fry survive as the tank can hold once they're grown
		if grown_bioload() + Data.FISH[sp].size > spec.cap * 1.1:
			break
		var f := Game.new_fish(sp)
		f.age = 0.0
		f.hunger = 20.0
		if BroodCare.OF.has(sp):       # brothers and sisters stay together, with their parents
			f.kin = kin
			for q in [["nx", at.x], ["ny", at.y], ["nz", at.z], ["ox", egg.get("ox", 0.0)], ["oy", egg.get("oy", 1.0)], ["oz", egg.get("oz", 0.0)]]:
				f[q[0]] = q[1]
		td.fish.append(f)
		_spawn_fish(f)
		fish_nodes[-1].position = clamp_point(at + Vector3(randf_range(-0.03, 0.03), randf_range(-0.01, 0.02),
			randf_range(-0.03, 0.03)), 0.02)
		added += 1
	return added

func _node_for(f: Dictionary):
	for n in fish_nodes:
		if is_instance_valid(n) and n.data == f:
			return n
	return null

func night_now() -> bool:
	return Game.minutes >= 19 * 60 and not lamp_on()

## Where a species puts its eggs: [point, the way that surface faces].
func egg_place(spot: String) -> Array:
	match spot:
		"glass_top":
			return [Vector3(randf_range(-W * 0.35, W * 0.35), water_h + 0.03, -D * 0.5 + 0.012), Vector3.BACK]
		"glass":
			return [Vector3(randf_range(-W * 0.4, W * 0.4), randf_range(floor_y() + 0.05, water_h * 0.6), D * 0.5 - 0.012), Vector3.FORWARD]
		"plant":
			var leaf := _leaf_spot()
			if not leaf.is_empty():
				return leaf
		"nest":
			for k in range(20):
				var p := Vector3(randf_range(-W * 0.38, W * 0.38), water_h - 0.003, randf_range(-D * 0.2, D * 0.25))
				if not inside_decor(p - Vector3(0, 0.07, 0), 0.05) and flow_at(p).length() < maxf(flow_power * 0.3, 0.004):
					return [p, Vector3.DOWN]
			return [Vector3(-W * 0.3, water_h - 0.003, 0), Vector3.DOWN]
		"cave":
			for d in td.decor:
				if Data.DECOR[d.id].get("hide", false):
					return [clamp_point(Vector3(d.x, floor_y() + 0.004, d.z + Data.DECOR[d.id].size * 0.62), 0.0) * Vector3(1, 0, 1) + Vector3(0, floor_y() + 0.004, 0), Vector3.UP]
	var best := Vector3(0, floor_y() + 0.004, D * 0.2)
	for k in range(12):
		var q := Vector3(randf_range(-W * 0.35, W * 0.35), floor_y() + 0.004, randf_range(-D * 0.1, D * 0.3))
		if not inside_decor(q + Vector3(0, 0.02, 0), 0.05):
			best = q
			break
	return [best, Vector3.UP]

## A leaf that stands up, halfway or higher on a plant, on the side you can see it from.
func _leaf_spot() -> Array:
	var best := []
	var bs := -INF
	for pl in plant_nodes:
		if not is_instance_valid(pl) or not pl.has_meta("mat"):
			continue
		var h: float = pl.get_meta("h", 0.1)
		for mi in pl.find_children("*", "MeshInstance3D", true, false):
			if not mi.mesh is ArrayMesh or mi.mesh.get_surface_count() == 0:
				continue
			var to_water: Transform3D = pl.transform * (pl.global_transform.affine_inverse() * mi.global_transform)
			var faces: PackedVector3Array = mi.mesh.get_faces()
			for i in range(0, faces.size() - 2, 3):
				var a := to_water * faces[i]
				var b := to_water * faces[i + 1]
				var c := to_water * faces[i + 2]
				var mid := (a + b + c) / 3.0
				var up := (mid.y - floor_y()) / h
				if up < 0.4 or up > 0.85 or mid.y < floor_y() + 0.05 or mid.y > water_h - 0.06 or absf(mid.x) > W * 0.5 - 0.09 or absf(mid.z) > D * 0.5 - 0.03:
					continue
				var n := (b - a).cross(c - a)
				var area := n.length()
				if area < 1e-7:
					continue
				n /= area
				if n.z < 0.0:
					n = -n
				if absf(n.y) > 0.6:
					continue
				var score := n.z + area * 3000.0 + mid.z * 2.0 + (mid.y - floor_y()) * 9.0 + randf() * 0.4      # high up on a broad leaf
				if score > bs and not inside_decor(mid + n * 0.05, 0.03):
					bs = score
					best = [mid + n * 0.002, Vector3(n.x, 0, n.z).normalized()]
	return best

const EGG_LOOK := {"mystery_snail": Color(1.0, 0.72, 0.76), "clownfish": Color(1.0, 0.5, 0.15), "black_clown": Color(1.0, 0.5, 0.15),
	"kribensis": Color(0.75, 0.45, 0.3), "angelfish": Color(0.98, 0.85, 0.55), "discus": Color(0.95, 0.72, 0.5), "cory": Color(0.95, 0.88, 0.72)}

## The clutches: a neat patch of rows on a leaf or a stone, loose grains on the gravel, or eggs among the bubbles of a nest.
func _refresh_eggs() -> void:
	var sees := []
	for e in td.get("eggs", []):
		var k: float = courtship.fresh.shown if courtship.fresh.get("egg") == e else 1.0
		sees.append([e.sp, int(e.n), snappedf(k, 0.05), e.x])
	var hatched := {}           # larvae hang in their bubble nest until they can swim
	for f in td.fish:
		if BroodCare.still(f) and Data.BREED[f.sp].spot == "nest":
			hatched[int(f.kin)] = Vector3(f.nx, f.ny, f.nz)
	sees.append_array(hatched.values())
	if sees == _eggs_seen:
		return
	_eggs_seen = sees
	for n in egg_nodes:
		if is_instance_valid(n):
			n.queue_free()
	egg_nodes.clear()
	for id in hatched:
		var foam := Node3D.new()
		foam.position = hatched[id]
		foam.basis = Basis(Vector3.RIGHT, Vector3.DOWN, Vector3.FORWARD)
		water_root.add_child(foam)
		egg_nodes.append(foam)
		var dice := RandomNumberGenerator.new()
		dice.seed = id
		_bubble_nest(foam, dice)
	for i in range(td.get("eggs", []).size()):
		var e: Dictionary = td.eggs[i]
		var out := Vector3(e.get("ox", 0.0), e.get("oy", 1.0), e.get("oz", 0.0)).normalized()
		var root := Node3D.new()
		root.position = Vector3(e.x, e.y, e.z)
		var side := Vector3.RIGHT if absf(out.y) > 0.7 else out.cross(Vector3.UP).normalized()
		root.basis = Basis(side, out, side.cross(out))        # y points away from the surface
		root.set_meta("home", root.position)
		if Data.BREED.get(e.sp, {}).get("spot", "floor") == "plant":
			root.set_meta("leaf", _plant_at(root.position))
		water_root.add_child(root)
		egg_nodes.append(root)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(e.sp) + int(absf(float(e.x)) * 100000.0)
		var spot: String = Data.BREED.get(e.sp, {}).get("spot", "floor")
		var loose: bool = e.sp in ["zebra_danio", "cherry_barb"]
		var r := 0.0021 if Data.FISH[e.sp].size >= 1.5 else 0.0014
		if e.sp == "mystery_snail":
			r = 0.003
		var many := int(e.n) * (5 if not e.sp in ["cory", "zebra_danio", "cherry_barb"] else 2)
		if spot == "nest":
			_bubble_nest(root, rng)
			r = 0.0012
		var count := int(ceil(many * float(sees[i][2])))
		if count <= 0:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var ball := SphereMesh.new()
		ball.radius = r
		ball.height = r * 2.0
		ball.radial_segments = 8
		ball.rings = 4
		mm.mesh = ball
		mm.instance_count = count
		var cols := 5 if spot == "plant" else 8
		for q in range(count):
			var at := Vector3((q % cols - (cols - 1) * 0.5) * r * 2.3 + rng.randf_range(-0.4, 0.4) * r, r * 0.6, ((q / cols) - many / cols * 0.5) * r * 2.2 + rng.randf_range(-0.4, 0.4) * r)
			if loose:
				at = Vector3(rng.randf_range(-1, 1) * 0.035, r * 0.5, rng.randf_range(-1, 1) * 0.03)
			elif spot == "nest":
				at = Vector3(rng.randf_range(-1, 1) * 0.02, rng.randf_range(0.0, 0.003), rng.randf_range(-1, 1) * 0.014)
			mm.set_instance_transform(q, Transform3D(Basis.IDENTITY, at))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var m := StandardMaterial3D.new()
		m.albedo_color = EGG_LOOK.get(e.sp, Color(0.97, 0.92, 0.76))
		m.roughness = 0.12
		m.rim_enabled = true
		m.rim = 0.5
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)

## A raft of foam at the surface (betta and gourami males build one).
func _bubble_nest(root: Node3D, rng: RandomNumberGenerator) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var ball := SphereMesh.new()
	ball.radius = 0.0028
	ball.height = 0.0056
	ball.radial_segments = 8
	ball.rings = 4
	mm.mesh = ball
	mm.instance_count = 110
	for q in range(110):
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf())
		mm.set_instance_transform(q, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rng.randf_range(0.5, 1.2)),
			Vector3(cos(a) * d * 0.036, -0.003 - (1.0 - d) * rng.randf() * 0.005, sin(a) * d * 0.026)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = Mk.clear_mat(Color(0.93, 0.98, 1.0, 0.55))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

## Line for the tank panel: breeding status of one species.
## Game hours a ready pair courts before spawning (faster in excellent water).
func court_hours(sp: String, q := -1.0) -> float:
	var b: Dictionary = Data.BREED.get(sp, {})
	if b.is_empty():
		return 0.0
	if q < 0.0:
		q = quality()
	return clampf(0.12 / float(b.rate), 4.0, 14.0) * (0.7 if q > 85.0 else 1.0)

## True while a pregnancy or a clutch of this species is already under way (one at a time).
func _breeding_busy(sp: String) -> bool:
	for f in td.fish:
		if f.sp == sp and not f.dead and f.has("gravid"):
			return true
	for e in td.get("eggs", []):
		if e.sp == sp:
			return true
	return broods.busy(sp)          # and not while they're raising the last ones

func breeding_text(sp: String) -> String:
	if not Data.BREED.has(sp):
		return ""
	var preg := 0
	for f in td.fish:
		if f.sp == sp and not f.dead and f.has("gravid"):
			preg += 1
	var eggs := 0
	for e in td.get("eggs", []):
		if e.sp == sp:
			eggs += int(e.n)
	var fry: int = fry_counts().get(sp, 0)
	var parts := []
	if preg > 0:
		parts.append(("%d with a mouthful of eggs" if sp in BroodCare.MOUTH else ("%d carrying eggs" if sp == "cherry_shrimp" else "%d pregnant")) % preg)
	if eggs > 0:
		parts.append("%d eggs" % eggs)
	if fry > 0:
		parts.append("%d fry growing" % fry)
		if broods.who(sp) != "":
			parts.append("guarded by " + broods.who(sp))
	var block := breed_block(sp)
	if parts.is_empty():
		if block == "":
			var pr := clampf(float(td.get("court", {}).get(sp, 0.0)) / maxf(court_hours(sp), 0.1), 0.0, 0.99)
			parts.append("pairing up (%d%%) - they'll spawn on their own" % int(pr * 100.0))
		else:
			parts.append("won't breed: " + block)
	return ", ".join(parts)

## Tiny suspended particles that drift along with the current, making the flow visible.
func _flow_specks(pos: Vector3, dir: Vector3, speed: float, amount: int, box: Vector3) -> CPUParticles3D:
	var life := clampf((D * 0.9) / maxf(speed, 0.01), 1.0, 9.0)
	var p := _particles(pos, dir, speed, life, amount, 18.0, Vector3(0, -0.004, 0), 0.0022,
		Color(0.95, 0.95, 0.85, 0.45), box)
	p.damping_min = speed * 0.25
	p.damping_max = speed * 0.4
	return p

func _particles(pos: Vector3, dir: Vector3, speed: float, life: float, amount: int, spread: float, grav: Vector3,
		radius: float, color: Color, box: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 5
	m.rings = 3
	m.material = Mk.mat(color, 0.1)
	p.mesh = m
	p.amount = Sfx.fx(amount)
	p.lifetime = life
	p.direction = dir.normalized()
	p.spread = spread
	p.gravity = grav
	p.initial_velocity_min = speed * 0.75
	p.initial_velocity_max = speed * 1.15
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = box
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	p.position = pos
	p.local_coords = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	equip_root.add_child(p)
	return p

var cared_for := false:      # you are busy at this tank: no floating words in the picture
	set(v):
		cared_for = v
		warn_label.visible = not v and warn_label.text != ""

func _update_labels() -> void:
	var counts := species_counts()
	var lines := PackedStringArray()
	for s in counts:
		if lines.size() >= 7:
			lines.append("+ %d more species..." % (counts.size() - 7))
			break
		lines.append("%s x%d  %s" % [Data.FISH[s].name, counts[s], Mk.money(Game.get_price(s))])
	var fry := fry_counts()
	for s2 in fry:
		if lines.size() < 8:
			lines.append("%s fry x%d (growing)" % [Data.FISH[s2].name, fry[s2]])
	if lines.is_empty():
		lines.append("(empty %s)" % ("reef tank" if is_salt() else "tank"))
	info_label.text = "\n".join(lines)
	# as large as the board allows
	var wide := 1.0
	for q in lines:
		wide = maxf(wide, info_label.font.get_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x)
	info_label.pixel_size = minf(minf(0.0013, 0.215 / (lines.size() * info_label.font.get_height(48))), (minf(W * 0.94, 1.5) - 0.10) / wide)
	var nd := needs()
	warn_label.text = "\n".join(nd)
	warn_label.visible = not nd.is_empty() and not cared_for

var _vis_timer := 0.0
var water_temp := randf_range(24.9, 26.1)
var _thermo_col: MeshInstance3D
var thermo_root: Node3D
var _thermo_len := 0.1
var _thermo_base := Vector3.ZERO

## Glass thermometer stuck inside the front glass with a suction cup: a red liquid line on a scale.
func _build_thermometer() -> void:
	thermo_root = Node3D.new()        # on its own, so it can be taken out while the glass is scrubbed
	add_child(thermo_root)
	_thermo_len = minf(H * 0.4, 0.16)
	var pos: Vector3 = water_root.position + Vector3(W * 0.5 - 0.05, water_h * 0.55, D * 0.5 - 0.012)
	var tube := Mk.cyl(thermo_root, 0.0055, 0.0055, _thermo_len, Color(0.9, 0.96, 1.0, 0.35), pos, 8)
	tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Mk.sphere(thermo_root, 0.0075, Mk.mat(Color(0.85, 0.08, 0.06), 0.2, 0.0, 0.3), pos - Vector3(0, _thermo_len * 0.5, 0), Vector3.ONE, 8)
	# scale card behind the tube with tick marks and a green "safe" band
	Mk.box(thermo_root, Vector3(0.016, _thermo_len * 0.95, 0.001), Color(0.97, 0.97, 0.94), pos - Vector3(0, 0, 0.004))
	for k in range(8):
		var ty := -_thermo_len * 0.4 + k * _thermo_len * 0.8 / 7.0
		Mk.box(thermo_root, Vector3(0.006 if k % 2 == 0 else 0.004, 0.0008, 0.001), Color(0.1, 0.1, 0.1),
			pos + Vector3(-0.005, ty, -0.0032))
	var band_lo := _temp_y(24.0)
	var band_hi := _temp_y(28.0)
	Mk.box(thermo_root, Vector3(0.003, band_hi - band_lo, 0.001), Color(0.2, 0.7, 0.3), pos + Vector3(0.006, (band_lo + band_hi) * 0.5, -0.0032))
	# suction cup holding it to the glass
	var cup := Mk.sphere(thermo_root, 0.008, Color(0.85, 0.92, 0.95, 0.5), pos + Vector3(0, _thermo_len * 0.3, 0.006), Vector3(1, 1, 0.35), 8)
	cup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_thermo_base = pos - Vector3(0, _thermo_len * 0.45, 0)
	_thermo_col = Mk.box(thermo_root, Vector3(0.0028, 1.0, 0.0028), Mk.mat(Color(0.85, 0.08, 0.06), 0.2, 0.0, 0.3), _thermo_base)
	_update_thermo()

## Height (relative to the tube centre) of a temperature on the scale, 16..32 °C.
func _temp_y(c: float) -> float:
	return -_thermo_len * 0.4 + clampf((c - 16.0) / 16.0, 0.0, 1.0) * _thermo_len * 0.8

func _update_thermo() -> void:
	if _thermo_col == null or not is_instance_valid(_thermo_col):
		return
	var top := _temp_y(water_temp) + _thermo_len * 0.5
	var hgt := maxf(0.002, top - _thermo_len * 0.05)
	_thermo_col.scale = Vector3(1, hgt, 1)
	_thermo_col.position = _thermo_base + Vector3(0, hgt * 0.5, 0)

## A glow quad at pos (tank space), facing the front or, if side is set, the side glass; cut off at the tank's walls.
func _clipped_quad(size: Vector2, pos: Vector3, side: bool) -> MeshInstance3D:
	var c := Vector2(pos.z if side else pos.x, pos.y)
	var lim := Vector2((D if side else W) * 0.5 - 0.006, 0)
	var x0 := maxf(c.x - size.x * 0.5, -lim.x) - c.x
	var x1 := minf(c.x + size.x * 0.5, lim.x) - c.x
	var y0 := maxf(c.y - size.y * 0.5, STAND_H + 0.02) - c.y
	var y1 := minf(c.y + size.y * 0.5, STAND_H + H - 0.01) - c.y
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in [Vector2(x0, y0), Vector2(x0, y1), Vector2(x1, y1), Vector2(x0, y0), Vector2(x1, y1), Vector2(x1, y0)]:
		st.set_uv(p / size + Vector2(0.5, 0.5))
		st.add_vertex(Vector3(0, p.y, p.x) if side else Vector3(p.x, p.y, 0))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.position = pos - (_heater_glow.position if _heater_glow else Vector3.ZERO)
	return mi

## The top of the heater: a black cap over the end of the glass with a ribbed dial, and the power cord that leaves
## it, climbs out between the glass and the lid and runs down behind the tank. `at` = where the glass ends.
func _heater_top(at: Vector3) -> void:
	var pen := Pen.new()
	var black := Color(0.035, 0.036, 0.04)
	var dial := Color(0.09, 0.1, 0.11)
	pen.at = Transform3D(Basis.IDENTITY, at)
	pen.lathe([[0.0129, -0.014], [0.0148, -0.0125], [0.0148, 0.0125], [0.0138, 0.0145], [0.0112, 0.0152],
		[0.0112, 0.0165], [0.0124, 0.0172], [0.0124, 0.0268], [0.0112, 0.0282], [0.0, 0.0284]], black, 20)
	for k in range(18):                                   # grip on the dial
		var an := TAU * k / 18.0
		var foot := Vector3(cos(an) * 0.0124, 0.0, sin(an) * 0.0124)
		pen.tube([foot + Vector3(0, 0.0175, 0), foot + Vector3(0, 0.0265, 0)], 0.0008, dial, 4)
	pen.lathe([[0.0056, 0.028], [0.0056, 0.0325], [0.0046, 0.034], [0.0046, 0.0375], [0.0036, 0.039], [0.0036, 0.043], [0.0, 0.0432]], black, 12)
	var rim := STAND_H + H + 0.0045 - at.y                # the gap under the lid
	var back := -D * 0.5 - at.z
	var ctl := [Vector3(0, 0.038, 0), Vector3(0, 0.055, 0), Vector3(0.002, lerpf(0.05, rim, 0.6), 0.004), Vector3(0.003, rim - 0.016, 0.002),
		Vector3(0.003, rim - 0.002, -0.009), Vector3(0.003, rim, back + 0.002), Vector3(0.003, rim - 0.003, back - 0.012),
		Vector3(0.002, rim - 0.03, back - 0.017), Vector3(-0.002, rim - H * 0.5, back - 0.018), Vector3(0.0, STAND_H - at.y, back - 0.018)]
	var line := []
	for i in range(ctl.size() - 1):
		var a: Vector3 = ctl[maxi(i - 1, 0)]
		var d: Vector3 = ctl[mini(i + 2, ctl.size() - 1)]
		for k in range(6):
			line.append((ctl[i] as Vector3).cubic_interpolate(ctl[i + 1], a, d, k / 6.0))
	line.append(ctl[-1])
	pen.tube(line, 0.0027, black, 8)
	_heater_cap = pen.commit(equip_root, Pen.mat(0.55))

## Water temperature: the heater warms it while its LED is on, it cools towards room temperature otherwise.
func _sim_temp(delta: float) -> void:
	var room := 21.5
	var target := room
	if td.get("heater", false) and _powered:
		target = 28.0 if heater_heating else room
	var rate := 0.02 if target > water_temp else 0.012
	water_temp = clampf(water_temp + (target - water_temp) * rate * delta, 16.0, 32.0)
	if td.get("heater", false) and _powered:
		# the thermostat keeps it around 25-26 °C
		if heater_heating and water_temp >= 26.2:
			heater_heating = false
			_apply_heater_lit()
		elif not heater_heating and water_temp <= 24.8:
			heater_heating = true
			_apply_heater_lit()
	_update_thermo()

## Shows the heater as heating (LED + glow) or resting, and dark during a power cut.
func _apply_heater_lit() -> void:
	if _heater_elem == null or not is_instance_valid(_heater_elem):
		return
	var on := _powered and heater_heating
	_heater_glass.material_override = Mk.mat(Color(1.0, 0.72, 0.5, 0.16), 0.08, 0.0, 0.25) if on \
		else Mk.mat(Color(0.85, 0.92, 0.95, 0.22), 0.08)
	_heater_elem.material_override = Mk.mat(Color(1.0, 0.26, 0.05), 0.5, 0.0, 1.7) if on \
		else Mk.mat(Color(0.42, 0.3, 0.25), 0.4, 0.7)
	_heater_led.material_override = Mk.mat(Color(1.0, 0.08, 0.05), 0.3, 0.0, 8.0) if on \
		else Mk.mat(Color(0.25, 0.05, 0.05), 0.5)
	_heater_glow.visible = on
	_update_heat()

## The heater's warm light on the gravel around it.
func _update_heat() -> void:
	if _sub_mat == null:
		return
	var on: bool = td.get("heater", false) and _powered and heater_heating and _heater_glow != null and is_instance_valid(_heater_glow)
	_sub_set("heat", 2.4 if on else 0.0)
	if on and is_inside_tree():
		_sub_set("heat_pos", _heater_glow.global_position)
		var hl: Vector3 = to_local(_heater_glow.global_position)
		hl.x = signf(hl.x) * (W - 0.013) - hl.x
		_sub_set("heat_twin", to_global(hl))

var fish_step := 0.0        # how often the fish here need updating (see fish.gd)
var _step_timer := randf() * 0.1
var _want_shadow := false
var cam_d := 0.0            # how far the viewer is from the tank's ends
var _near := true          # close enough to notice the shadows the fish throw on the gravel

func _update_fish_step(delta: float) -> void:
	_step_timer -= delta
	if _step_timer > 0.0:
		return
	_step_timer = 0.1
	if _eat_dirty and cam_d < 6.0:
		_eat_dirty = false
		_eat_tex.update(_eat_img)
	fish_step = 0.0
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var mid := global_transform * Vector3(0, STAND_H + H * 0.5, 0)
	var d := cam.global_position.distance_to(mid)
	var k := clampf((W + MIRROR_FAR - d) / 1.5, 0.0, 1.0) if bool(Sfx.gfx.get("raytrace", true)) else 0.0
	if k != _mirror_k:
		var was := _mirror_k
		_mirror_k = k
		_mirror.visible = k > 0.0
		_mirror_mat.set_shader_parameter("strength", k)
		if was <= 0.0:
			_update_mirrors(true)
	# a lamp's shadows redraw everything in the tank: only the tanks right in front of you get them
	if _near != (d < W + (3.5 if _near else 3.0)):
		_near = not _near
		light.shadow_enabled = _want_shadow and _near
	cam_d = d - W
	if debris == null and d < W + 3.0:
		get_debris()
	if bed == null:
		if d < W + GravelBed.SHOW_FAR:
			get_bed()
	else:
		bed.set_far(d)
	if d < W + 1.5:
		return
	var r := (W + H) * 0.6
	if not (cam.is_position_in_frustum(mid) or cam.is_position_in_frustum(mid + cam.global_basis.x * r)
			or cam.is_position_in_frustum(mid - cam.global_basis.x * r)):
		fish_step = 0.1
	elif d > 7.0:
		fish_step = 0.033

# ------------------------------------------------------------------ ray-traced reflections
const TANK_RAYS := preload("res://shaders/tank_rays.gdshader")
const MIRROR_FAR := 5.0          # metres past the tank's width where the reflections have faded out
var _mirror: MeshInstance3D      # inside faces of the water: glass and surface seen from within
var _mirror_mat: ShaderMaterial
var real_mirror := false         # its reflections show the real fish models (fish_mirror.gd looks after them)
var _mirror_k := 0.0             # how strong they are at this distance (0 = not drawn)

func _build_mirrors() -> void:
	_mirror_mat = ShaderMaterial.new()
	_mirror_mat.shader = TANK_RAYS
	_mirror_mat.render_priority = -1          # behind the water, bubbles and fins
	var size := Vector3(W - 0.013, water_h - 0.002, D - 0.013)
	_mirror = Mk.box(water_root, size, _mirror_mat, Vector3(0, water_h * 0.5, 0))
	_mirror.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mirror.visible = false
	_mirror_mat.set_shader_parameter("half_size", size * 0.5)
	_mirror_mat.set_shader_parameter("floor_h", floor_y() - water_h * 0.5)

## The shapes the reflected rays are tested against: fish every frame, the rest when something changes.
func _update_mirrors(everything: bool) -> void:
	if _mirror_k <= 0.0:
		return
	var up := Vector3(0, -water_h * 0.5, 0)
	var pos := PackedVector4Array()
	var dir := PackedVector4Array()
	var ca := PackedVector3Array()
	var cb := PackedVector3Array()
	for f in ([] if real_mirror else fish_nodes):
		if pos.size() >= 14:
			break
		if not is_instance_valid(f) or f.is_queued_for_deletion():
			continue
		var p: Vector3 = f.position + up
		var h: Vector3 = (f.basis * Vector3.FORWARD).normalized()
		pos.append(Vector4(p.x, p.y, p.z, f.L * 0.5 * f.scale.x))
		dir.append(Vector4(h.x, h.y, h.z, {"slim": 0.27, "loach": 0.2, "eel": 0.1, "shark": 0.24, "angel": 0.7, "disc": 0.85, "tang": 0.6}.get(f.sp.get("shape", ""), 0.42)))
		var c1: Color = Color(f.sp.c1).srgb_to_linear()
		var c2: Color = Color(f.sp.c2).srgb_to_linear()
		ca.append(Vector3(c1.r, c1.g, c1.b))
		cb.append(Vector3(c2.r, c2.g, c2.b))
	if not real_mirror:
		_mirror_mat.set_shader_parameter("fish_n", pos.size())
	if not pos.is_empty():
		_mirror_mat.set_shader_parameter("fish_p", pos)
		_mirror_mat.set_shader_parameter("fish_d", dir)
		if everything:
			_mirror_mat.set_shader_parameter("fish_a", ca)
			_mirror_mat.set_shader_parameter("fish_b", cb)
	if not everything:
		return
	var sp := PackedVector4Array()
	var sq := PackedVector4Array()
	var sc := PackedVector3Array()
	for i in range(decor_nodes.size()):
		var d = decor_nodes[i]
		if not is_instance_valid(d) or not d.visible or i >= td.decor.size():
			continue
		var c: Color = DECOR_TONES.get(td.decor[i].id, Data.DECOR[td.decor[i].id].get("color", Color(0.4, 0.38, 0.35)))
		c = c.srgb_to_linear()
		for cap in d.get_meta("solids", []):
			if sp.size() >= 14:
				break
			var a: Vector3 = d.transform * cap[0] + up
			var b: Vector3 = d.transform * cap[1] + up
			sp.append(Vector4(a.x, a.y, a.z, cap[2] * 0.92))
			sq.append(Vector4(b.x, b.y, b.z, 0))
			sc.append(Vector3(c.r, c.g, c.b))
	_mirror_mat.set_shader_parameter("solid_n", sp.size())
	if not sp.is_empty():
		_mirror_mat.set_shader_parameter("solid_p", sp)
		_mirror_mat.set_shader_parameter("solid_q", sq)
		_mirror_mat.set_shader_parameter("solid_c", sc)
	var pp := PackedVector4Array()
	var pc := PackedVector4Array()
	var order := range(mini(plant_nodes.size(), td.plants.size()))
	order.sort_custom(func(q, r): return absf(td.plants[q].x) > absf(td.plants[r].x))      # the ends are what the side glass shows
	for i in order:
		if pp.size() >= 8:
			break
		var n = plant_nodes[i]
		if not is_instance_valid(n) or n.is_queued_for_deletion():
			continue
		var pl: Dictionary = Data.PLANTS[td.plants[i].id]
		var g := lerpf(0.35, 1.0, float(td.plants[i].growth))
		var h: float = minf(float(pl.height) * g, water_h * 0.9)
		pp.append(Vector4(n.position.x, floor_y() + up.y, n.position.z, clampf(h * (0.16 if pl.kind == "stem" else 0.4), 0.02, 0.12)))
		var c: Color = Color(pl.get("color", Color(0.25, 0.5, 0.2))).srgb_to_linear()
		pc.append(Vector4(c.r, c.g, c.b, h))
	_mirror_mat.set_shader_parameter("plant_n", pp.size())
	if not pp.is_empty():
		_mirror_mat.set_shader_parameter("plant_p", pp)
		_mirror_mat.set_shader_parameter("plant_c", pc)
	var on := lamp_on()
	var lt: Dictionary = Data.LIGHT_TIERS[clampi(int(td.light), 0, Data.LIGHT_TIERS.size() - 1)]
	var lc: Color = lt.color
	var gc: Color = Data.SUBSTRATE_COLORS.get(String(td.substrate), Color(0.6, 0.5, 0.4))
	var bc := Color(0.02, 0.025, 0.03) if not is_salt() else Color(0.015, 0.024, 0.045)
	var green := clampf(float(td.get("bloom", 0.0)) / 100.0, 0.0, 1.0)
	var murk := clampf(float(td.dirt) * 0.0062 + green * 0.55, 0.0, 1.0)
	var wc := (Color(0.1, 0.17, 0.2) if not is_salt() else Color(0.07, 0.15, 0.27)).lerp(Color(0.44, 0.42, 0.32).lerp(Color(0.36, 0.5, 0.2), minf(1.0, green * 1.6)), murk)
	_mirror_mat.set_shader_parameter("lamp", 1.0 if on else 0.0)
	for pair in [["lamp_color", lc], ["gravel", gc], ["back", bc], ["water_col", wc]]:
		_mirror_mat.set_shader_parameter(pair[0], Vector3(pair[1].srgb_to_linear().r, pair[1].srgb_to_linear().g, pair[1].srgb_to_linear().b))
	_mirror_mat.set_shader_parameter("murk", murk)
	for k in ["grain", "sandy", "mixed"]:
		if _sub_mat:
			_mirror_mat.set_shader_parameter(k, _sub_mat.get_shader_parameter(k))

const DECOR_TONES := {"skull": Color(0.72, 0.66, 0.52), "driftwood": Color(0.3, 0.19, 0.11)}

func _process(delta: float) -> void:
	_sim_temp(delta)
	water_t += delta
	_update_fish_step(delta)
	courtship.process(delta)
	if cam_d < 6.0:
		broods.process(delta)
	if cam_d < 6.0 and fish_nodes.size() > 1:
		_spread_fish(delta)
	if not plant_nodes.is_empty():
		plants_move.step(delta)
		_eggs_on_leaves()
	if _mirror_k > 0.0:
		_update_mirrors(false)
	_vis_timer -= delta
	if _vis_timer <= 0.0:
		_vis_timer = 0.5
		refresh_visuals()
		if _powered == Game.power_out:
			refresh_equipment()   # power cut / restored: filters stop or start pumping
	var far_off := cam_d > 5.0                  # nobody is watching closely: a quarter of the steps will do
	_food_turn = (_food_turn + 1) % 4
	var food_k := -1
	var afloat := []
	for b in food_bits.duplicate():
		food_k += 1
		if not is_instance_valid(b):
			food_bits.erase(b)
			continue
		var life: float = b.get_meta("life") - delta
		b.set_meta("life", life)
		var fl: float = b.get_meta("float", 0.0)
		var tug := debris.pull(b.position) if debris and fl <= 0.0 else Vector3.ZERO
		if tug != Vector3.ZERO and FlakePhysics.holds(b, tug):
			tug = Vector3.ZERO
		if tug != Vector3.ZERO:              # drifted too close to the filter
			b.position += tug * delta
			if b.position.y < floor_y() + 0.02:
				b.position.y = maxf(b.position.y, FlakePhysics.surface(self, b.position.x, b.position.z) + 0.001)
			b.rotate_y(delta * 4.0)
			b.set_meta("landed", false)
			var c2 := debris.caught(b.position)
			if c2 >= 0:
				var fc := food_col(b)
				debris.add(TankDebris.CRUMB, b.position, Vector3.ZERO, Vector3(0.004, 0.0008, 0.003), fc, 6.0)
				debris.items[-1][8] = 2.2 if _intakes[c2][3] else 0.15
				filter_gulp(_intakes[c2], b.position)
				food_bits.erase(b)
				b.queue_free()
				continue
		elif fl > 0.0:
			fl -= delta * (3.0 if flow_power > 0.0 and b.position.distance_squared_to(flow_src) < 0.004 else 1.0)     # the filter's stream dunks it
			b.set_meta("float", fl)
			afloat.append(b)
		elif b.has_meta("taken") and is_instance_valid(b.get_meta("taken")):
			pass                              # on its way into a mouth
		elif bed != null and bed.suck_r > 0.0 and b.position.distance_to(bed.suck_at) < 0.045:
			b.position = b.position.move_toward(bed.suck_at + Vector3(0, 0.05, 0), delta * 0.4)     # the gravel vacuum takes it
			b.set_meta("landed", false)
			if b.position.distance_to(bed.suck_at) > 0.044 or b.position.y > bed.suck_at.y + 0.03:
				food_bits.erase(b)
				b.queue_free()
				continue
		else:
			if not far_off:
				FlakePhysics.step(self, b, delta)
			elif food_k % 4 == _food_turn:
				FlakePhysics.step(self, b, delta * 4.0)
			if life < 5.0:                    # soaked through: it goes to pieces instead of vanishing
				if not b.has_meta("whole"):
					b.set_meta("whole", b.scale)
				b.scale = (b.get_meta("whole") as Vector3) * clampf(0.25 + life * 0.15, 0.25, 1.0)
				if debris and cam_d < 3.0 and randf() < delta * 0.9:
					var mush: Color = food_col(b).lerp(Color(0.55, 0.42, 0.3, 0.8), 0.5)
					debris.add(TankDebris.CRUMB, b.position + Vector3(0, 0.002, 0), Vector3(0, 0.006, 0), Vector3(0.0011, 0.0007, 0.0009), mush, randf_range(8.0, 14.0))
		if life <= 0.0:
			food_bits.erase(b)
			b.queue_free()
			td.dirt = minf(100.0, td.dirt + 0.3)
	if not afloat.is_empty() or (is_instance_valid(skin) and skin.visible):
		FlakeFloat.step(self, afloat, delta)
	for pl in wiggles.keys():
		if not is_instance_valid(pl):
			wiggles.erase(pl)
			continue
		var w: float = wiggles[pl] - delta * 1.5
		var m = pl.get_meta("mat")
		if m:
			m.set_shader_parameter("wiggle", maxf(w, 0.0))
		if w <= 0.0:
			wiggles.erase(pl)
		else:
			wiggles[pl] = w

# ------------------------------------------------------------------ interaction
## Stands somewhere else now: what the materials know about the place.
func moved() -> void:
	refresh_visuals()
	_update_heat()

func approach_point() -> Vector3:
	return global_transform * Vector3(0, 0, D * 0.5 + 0.75)

func get_prompt(player, _hit := Vector3.ZERO) -> String:
	var box = player.held
	var title: String = spec.name
	if box == null:
		var sw := "" if int(td.light) <= 0 else "   [F] Light %s" % ("on" if td.get("lamp_off", false) else "off")
		return "[E] Open %s%s   [V] Move   [R] Pack up (if empty)" % [title, sw]
	var c: Dictionary = box.content
	match c.type:
		"fish":
			return "[E] Release 1 %s   [F] Release all (%d)" % [Data.FISH[c.id].name, c.count]
		"product":
			var p: Dictionary = Data.PRODUCTS[c.id]
			if p.has("plant"):
				return "[E] Plant %s in tank" % p.name
			if p.has("decor"):
				return "[E] Place %s in tank" % p.name
			if p.has("install"):
				return "[E] Use / install %s on tank" % p.name
			if p.cat == "Food":
				return "[E] Feed the fish"
	return title

func interact(player, action: String, _hit := Vector3.ZERO) -> void:
	var box = player.held
	if action == "pack":
		if box == null:
			main.pack_fixture(self)
		return
	if box == null:
		if action == "interact":
			main.hud.open_tank(self)
		elif action == "secondary" and int(td.light) > 0:
			set_lamp(td.get("lamp_off", false))
			Sfx.play_3d("click", global_position + Vector3(0, STAND_H + H, 0), -8.0, 1.0)
		return
	var c: Dictionary = box.content
	if c.type == "fish":
		var n := 1 if action == "interact" else int(c.count)
		var added := 0
		for i in range(n):
			if add_fish(c.id):
				added += 1
			else:
				break
		if added > 0:
			box.consume(added)
		return
	if c.type != "product" or action != "interact":
		return
	var p: Dictionary = Data.PRODUCTS[c.id]
	if p.has("plant"):
		if add_plant(p.plant):
			box.consume(1)
	elif p.has("decor"):
		if add_decor(p.decor):
			box.consume(1)
	elif p.has("install"):
		var err := install(c.id)
		if err != "":
			Game.emit_signal("notify", err, Color(1, 0.7, 0.4))
		else:
			Game.emit_signal("notify", "Used %s on the tank." % p.name, Color(0.6, 1, 0.7))
			box.consume(1)
	elif p.cat == "Food":
		feed(c.id)
		Game.emit_signal("notify", "Fed the fish.", Color(0.6, 1, 0.7))
