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
var water_mat: StandardMaterial3D
var glass_mat: StandardMaterial3D
var substrate: MeshInstance3D
var light: OmniLight3D
var light_strip: MeshInstance3D
var info_label: Label3D
var warn_label: Label3D
var equip_root: Node3D
var fish_nodes := []
var plant_nodes := []
var decor_nodes := []
var food_bits := []
var wiggles := {}
var body: StaticBody3D

func setup(p_main, p_fdata: Dictionary) -> void:
	main = p_main
	fdata = p_fdata
	td = fdata.tank
	spec = Data.FIXTURES[fdata.type]
	W = spec.w
	D = spec.d
	H = spec.h
	water_h = H * 0.88
	_build()
	rebuild_contents()

func is_salt() -> bool:
	return spec.water == "salt"

func _build() -> void:
	var wood := Color(0.22, 0.15, 0.1) if not is_salt() else Color(0.12, 0.13, 0.16)
	Mk.box(self, Vector3(W + 0.08, STAND_H, D + 0.08), wood, Vector3(0, STAND_H * 0.5, 0))
	Mk.box(self, Vector3(W + 0.02, 0.02, 0.01), Color(0.7, 0.6, 0.3), Vector3(0, STAND_H - 0.08, D * 0.5 + 0.041))
	# glass
	glass_mat = Mk.clear_mat(Color(0.75, 0.9, 0.95, 0.12))
	var gy := STAND_H + H * 0.5 + 0.01
	Mk.box(self, Vector3(W, H, 0.008), glass_mat, Vector3(0, gy, D * 0.5))
	Mk.box(self, Vector3(W, H, 0.008), glass_mat, Vector3(0, gy, -D * 0.5))
	Mk.box(self, Vector3(0.008, H, D), glass_mat, Vector3(W * 0.5, gy, 0))
	Mk.box(self, Vector3(0.008, H, D), glass_mat, Vector3(-W * 0.5, gy, 0))
	Mk.box(self, Vector3(W, 0.012, D), Color(0.1, 0.1, 0.1), Vector3(0, STAND_H + 0.006, 0))
	# black background on the back pane
	Mk.box(self, Vector3(W - 0.01, H - 0.01, 0.003), Color(0.03, 0.06, 0.1) if not is_salt() else Color(0.02, 0.05, 0.2),
		Vector3(0, gy, -D * 0.5 - 0.006))
	water_root = Node3D.new()
	water_root.position = Vector3(0, STAND_H + 0.012, 0)
	add_child(water_root)
	water_mat = StandardMaterial3D.new()
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_mat.roughness = 0.05
	water_mat.metallic_specular = 0.9
	var water := Mk.box(water_root, Vector3(W - 0.012, water_h, D - 0.012), water_mat, Vector3(0, water_h * 0.5, 0))
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	substrate = Mk.box(water_root, Vector3(W - 0.014, 0.05, D - 0.014), Color.WHITE, Vector3(0, 0.025, 0))
	# hood + light
	Mk.box(self, Vector3(W + 0.03, 0.05, D + 0.03), Color(0.08, 0.08, 0.09), Vector3(0, STAND_H + H + 0.035, 0))
	light_strip = Mk.box(self, Vector3(W * 0.9, 0.006, 0.05), Color.WHITE, Vector3(0, STAND_H + H + 0.007, 0))
	light = OmniLight3D.new()
	light.position = Vector3(0, STAND_H + H - 0.05, 0.05)
	light.omni_range = maxf(W, 0.9) * 1.1
	light.shadow_enabled = false
	add_child(light)
	equip_root = Node3D.new()
	add_child(equip_root)
	info_label = Mk.label(self, "", 13, Vector3(0, STAND_H * 0.62, D * 0.5 + 0.045))
	info_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	warn_label = Mk.label(self, "", 40, Vector3(0, STAND_H + H + 0.25, 0), Color(1, 0.5, 0.3), true)
	body = Mk.collider(self, Vector3(W + 0.1, STAND_H + H + 0.06, D + 0.1), Vector3(0, (STAND_H + H) * 0.5, 0))
	body.set_meta("interact", self)

# ------------------------------------------------------------------ geometry helpers (water-local space)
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
	return clamp_point(Vector3(randf_range(-W * 0.5, W * 0.5), y, randf_range(-D * 0.5, D * 0.5)), m)

func get_hide_point(fish_len: float):
	var pts := []
	for d in decor_nodes:
		var s: float = d.get_meta("size", 0.1)
		if fish_len > s * 0.9:
			continue  # too big to fit inside
		for hp in d.get_meta("hide", []):
			pts.append(d.transform * hp)
	if pts.is_empty():
		return null
	return pts[randi() % pts.size()]

func get_random_plant():
	if plant_nodes.is_empty():
		return null
	return plant_nodes[randi() % plant_nodes.size()]

func plant_touch_point(pl: Node3D, fish_len: float, crawl: bool) -> Vector3:
	var h: float = pl.get_meta("h", 0.1)
	var a := randf() * TAU
	var r := 0.03 + fish_len * 0.5
	var y := floor_y() + 0.01 if crawl else pl.position.y + randf_range(0.2, 0.9) * h
	return clamp_point(pl.position + Vector3(cos(a) * r, 0, sin(a) * r) + Vector3(0, y - pl.position.y, 0), fish_len * 0.5)

func wiggle_plant(pl: Node3D) -> void:
	wiggles[pl] = 1.0

func school_leader(sp: String, me):
	for f in fish_nodes:
		if is_instance_valid(f) and f.data.sp == sp and not f.data.dead and not f.data.sick:
			return f
	return me

# ------------------------------------------------------------------ contents
func rebuild_contents() -> void:
	for n in fish_nodes + plant_nodes + decor_nodes + food_bits:
		if is_instance_valid(n):
			n.queue_free()
	fish_nodes.clear()
	plant_nodes.clear()
	decor_nodes.clear()
	food_bits.clear()
	for d in td.decor:
		_spawn_decor(d)
	for p in td.plants:
		_spawn_plant(p)
	for f in td.fish:
		_spawn_fish(f)
	refresh_visuals()
	refresh_equipment()

func _spawn_fish(f: Dictionary) -> void:
	var n := Node3D.new()
	n.set_script(FishScript)
	water_root.add_child(n)
	n.setup(self, f)
	fish_nodes.append(n)

func _spawn_plant(p: Dictionary) -> void:
	var n := AquaBuild.plant(p.id, float(p.growth))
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

func _free_spot(radius: float, prefer_back: bool) -> Vector2:
	var best := Vector2.ZERO
	var best_d := -1.0
	for i in range(24):
		var x := randf_range(-W * 0.5 + radius + 0.02, W * 0.5 - radius - 0.02)
		var z := randf_range(-D * 0.5 + radius * 0.6 + 0.02, (0.0 if prefer_back else D * 0.25))
		var md := 10.0
		for d in td.decor:
			md = minf(md, Vector2(x, z).distance_to(Vector2(d.x, d.z)) - Data.DECOR[d.id].size * 0.6)
		for p in td.plants:
			md = minf(md, Vector2(x, z).distance_to(Vector2(p.x, p.z)) - 0.04)
		if md > best_d:
			best_d = md
			best = Vector2(x, z)
	return best

func max_items() -> int:
	return int(W * 9.0)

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
			s += Data.FISH[f.sp].size
	return s

func dead_count() -> int:
	var n := 0
	for f in td.fish:
		if f.dead:
			n += 1
	return n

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
		if f.dead or (healthy_only and f.sick):
			continue
		out[f.sp] = out.get(f.sp, 0) + 1
	return out

func can_add_fish(sp: String) -> String:
	if Data.FISH[sp].water != spec.water:
		return "%s needs a %s tank!" % [Data.FISH[sp].name, "saltwater" if Data.FISH[sp].water == "salt" else "freshwater"]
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
	if bioload() > spec.cap:
		Game.emit_signal("notify", "Tank is overstocked - fish will get stressed!", Color(1, 0.7, 0.3))
	refresh_visuals()
	return true

## Removes up to n healthy fish of a species (customer purchase). Returns how many were taken.
func take_fish(sp: String, n: int) -> int:
	var taken := 0
	for i in range(td.fish.size() - 1, -1, -1):
		if taken >= n:
			break
		var f: Dictionary = td.fish[i]
		if f.sp == sp and not f.dead and not f.sick:
			_remove_fish_index(i)
			taken += 1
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
	if td.plants.size() + td.decor.size() >= max_items():
		Game.emit_signal("notify", "No room left in this tank.", Color(1, 0.6, 0.4))
		return false
	if Data.PLANTS[id].salt != is_salt():
		Game.emit_signal("notify", "%s can't live in %s water." % [Data.PLANTS[id].name, "salt" if is_salt() else "fresh"],
			Color(1, 0.6, 0.4))
		return false
	var s := _free_spot(0.04, true)
	var p := {"id": id, "x": s.x, "z": s.y, "growth": 0.3}
	td.plants.append(p)
	_spawn_plant(p)
	refresh_visuals()
	return true

func add_decor(id: String) -> bool:
	if td.plants.size() + td.decor.size() >= max_items():
		Game.emit_signal("notify", "No room left in this tank.", Color(1, 0.6, 0.4))
		return false
	var sz: float = Data.DECOR[id].size
	if sz > W * 0.45:
		Game.emit_signal("notify", "That decoration is too big for this tank.", Color(1, 0.6, 0.4))
		return false
	var s := _free_spot(sz * 0.6, false)
	var d := {"id": id, "x": s.x, "z": s.y, "rot": randf_range(-0.5, 0.5)}
	td.decor.append(d)
	_spawn_decor(d)
	refresh_visuals()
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

func _to_backstock(pid: String) -> void:
	Game.backstock[pid] = Game.backstock.get(pid, 0) + 1

# ------------------------------------------------------------------ care actions
func feed() -> void:
	for f in td.fish:
		if not f.dead:
			f.hunger = maxf(0.0, f.hunger - 65.0)
	td.fed += 1.0
	for i in range(clampi(living_fish().size() * 2, 4, 24)):
		var b := Mk.box(water_root, Vector3(0.007, 0.002, 0.007), Color(0.9, 0.55, 0.2),
			Vector3(randf_range(-W * 0.3, W * 0.3), water_h - 0.005, randf_range(-D * 0.3, D * 0.3)))
		b.rotation.y = randf() * TAU
		b.set_meta("life", 20.0)
		food_bits.append(b)
	refresh_visuals()

func eat_food(bit, _fish) -> void:
	if is_instance_valid(bit):
		food_bits.erase(bit)
		bit.queue_free()

func scrub() -> void:
	td.algae = td.algae * 0.1
	refresh_visuals()

func water_change() -> bool:
	if Game.water_off:
		Game.emit_signal("notify", "Water is shut off! Pay the water bill.", Color(1, 0.4, 0.4))
		return false
	td.dirt = td.dirt * 0.3
	td.algae = td.algae * 0.85
	Game.today.water_changes += 1
	refresh_visuals()
	return true

func treat() -> bool:
	td.medicated = 24.0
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
			if (pid == "aragonite") != is_salt():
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
		_:
			return "Can't install that."
	refresh_visuals()
	refresh_equipment()
	return ""

# ------------------------------------------------------------------ simulation
## Advance the tank by `hours` of game time.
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
	var dirt_rate := (0.6 + 4.0 * bio + 3.0 * dead_count()) * filt_mult
	if night:
		dirt_rate *= 0.6
	td.dirt = clampf(td.dirt + dirt_rate * hours, 0.0, 100.0)
	var light_g: float = Data.LIGHT_TIERS[clampi(int(td.light), 0, 4)].growth
	if night or Game.power_out:
		light_g = 0.15
	var eaters := 0.0
	for f in alive:
		eaters += Data.FISH[f.sp].algae
	var algae_rate: float = (1.0 * light_g + td.dirt * 0.02) * maxf(0.25, 1.0 - td.plants.size() * 0.07) * maxf(0.2, 1.0 - eaters)
	if Game.upgrade_level("uv_sterilizers") > 0:
		algae_rate *= 0.7
	td.algae = clampf(td.algae + algae_rate * hours, 0.0, 100.0)
	var q := quality()
	var sick_n := sick_count()
	var died := []
	for f in alive:
		var fsp: Dictionary = Data.FISH[f.sp]
		f.hunger = clampf(f.hunger + (2.0 if night else 5.0) * hours, 0.0, 100.0)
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
		if dmg > 0.0:
			f.health -= dmg * hours * (1.2 - fsp.hardy * 0.6)
		elif f.health < 100.0:
			f.health = minf(100.0, f.health + 4.0 * hours)
		if not f.sick:
			var p := maxf(0.0, 60.0 - q) / 400.0 + sick_n * 0.02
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
	if td.medicated > 0.0:
		td.medicated = maxf(0.0, td.medicated - hours)
	if td.fert > 0.0:
		td.fert = maxf(0.0, td.fert - hours)
	var grow := 0.02 * light_g * (1.5 if td.fert > 0.0 else 1.0) * (1.5 if td.co2 else 1.0) * \
		(1.3 if td.substrate == "aqua_soil" else 1.0)
	var regrow := false
	for p in td.plants:
		var before := int(float(p.growth) * 5.0)
		p.growth = minf(1.0, float(p.growth) + grow * hours)
		if int(float(p.growth) * 5.0) != before:
			regrow = true
	for f in died:
		Game.today.fish_died += 1
		Game.emit_signal("notify", "A %s died in a tank! Clean up and check the water." % Data.FISH[f.sp].name,
			Color(1, 0.35, 0.35))
	if regrow and not night:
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
	return out

func refresh_visuals() -> void:
	if not is_inside_tree():
		return
	var dirt: float = clampf(td.dirt / 100.0, 0.0, 1.0)
	var alg: float = clampf(td.algae / 100.0, 0.0, 1.0)
	var clean := Color(0.45, 0.75, 0.95, 0.10) if not is_salt() else Color(0.35, 0.65, 1.0, 0.12)
	var murky := Color(0.35, 0.42, 0.18, 0.62)
	water_mat.albedo_color = clean.lerp(murky, clampf(dirt * 0.9 + alg * 0.3, 0.0, 1.0))
	glass_mat.albedo_color = Color(0.75, 0.9, 0.95, 0.10).lerp(Color(0.2, 0.55, 0.12, 0.85), alg * 0.9)
	substrate.material_override = Mk.mat(Data.SUBSTRATE_COLORS.get(td.substrate, Color(0.6, 0.5, 0.4)).lerp(
		Color(0.25, 0.3, 0.1), dirt * 0.5), 0.95)
	var lt: Dictionary = Data.LIGHT_TIERS[clampi(int(td.light), 0, 4)]
	var on: bool = not Game.power_out and main != null and main.lights_on and int(td.light) > 0
	light.visible = on
	light.light_color = lt.color
	light.light_energy = lt.energy * 1.2
	light_strip.material_override = Mk.mat(lt.color, 0.5, 0.0, 2.0 if on else 0.0)
	_update_labels()

func refresh_equipment() -> void:
	for c in equip_root.get_children():
		c.queue_free()
	var top := STAND_H + H
	if int(td.filter) >= 2:
		Mk.box(equip_root, Vector3(0.12, 0.14, 0.07), Color(0.1, 0.12, 0.15), Vector3(W * 0.3, top - 0.04, -D * 0.5 - 0.035))
	if int(td.filter) == 1 or int(td.filter) == 3:
		Mk.cyl(equip_root, 0.025, 0.025, 0.08, Color(0.2, 0.2, 0.2), water_root.position + Vector3(W * 0.5 - 0.05, 0.1, -D * 0.5 + 0.05), 8)
	if td.heater:
		Mk.cyl(equip_root, 0.008, 0.008, H * 0.6, Color(0.6, 0.2, 0.15, 0.8), water_root.position + Vector3(-W * 0.5 + 0.03, H * 0.45, -D * 0.5 + 0.03), 6)
	if td.air and not Game.power_out:
		AquaBuild.bubbles(equip_root, water_root.position + Vector3(-W * 0.3, floor_y() + 0.01, -D * 0.3), water_h - 0.06, 24, 0.012)
	if int(td.filter) >= 1 and not Game.power_out:
		AquaBuild.bubbles(equip_root, water_root.position + Vector3(W * 0.5 - 0.05, water_h - 0.08, -D * 0.5 + 0.05), 0.07, 6, 0.01)
	if td.co2:
		Mk.cyl(equip_root, 0.04, 0.04, 0.35, Color(0.15, 0.15, 0.15), Vector3(W * 0.5 - 0.05, 0.2, D * 0.5 + 0.1), 10)

func _update_labels() -> void:
	var counts := species_counts()
	var lines := PackedStringArray()
	for s in counts:
		if lines.size() >= 7:
			lines.append("+ %d more species..." % (counts.size() - 7))
			break
		lines.append("%s x%d  %s" % [Data.FISH[s].name, counts[s], Mk.money(Game.get_price(s))])
	if lines.is_empty():
		lines.append("(empty %s)" % ("reef tank" if is_salt() else "tank"))
	info_label.text = "\n".join(lines)
	var nd := needs()
	warn_label.text = "\n".join(nd)
	warn_label.visible = not nd.is_empty()

var _vis_timer := 0.0
func _process(delta: float) -> void:
	_vis_timer -= delta
	if _vis_timer <= 0.0:
		_vis_timer = 0.5
		refresh_visuals()
	for b in food_bits.duplicate():
		if not is_instance_valid(b):
			food_bits.erase(b)
			continue
		var life: float = b.get_meta("life") - delta
		b.set_meta("life", life)
		if b.position.y > floor_y() + 0.003:
			b.position.y -= delta * 0.02
			b.position.x += sin(life * 2.0 + b.position.z * 50.0) * delta * 0.005
		if life <= 0.0:
			food_bits.erase(b)
			b.queue_free()
			td.dirt = minf(100.0, td.dirt + 0.3)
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
func approach_point() -> Vector3:
	return global_transform * Vector3(0, 0, D * 0.5 + 0.75)

func get_prompt(player, _hit := Vector3.ZERO) -> String:
	var box = player.held
	var title: String = spec.name
	if box == null:
		return "[E] Open %s   [R] Pack up (if empty)" % title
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
		feed()
		Game.emit_signal("notify", "Fed the fish.", Color(0.6, 1, 0.7))
