extends Node
## Headless check of saltwater setups, corals and the shark tank.
## Run: godot --headless --path . res://tests/salt_check.tscn

var main

func _free_slot() -> String:
	for s in Data.get_slots(Game.expansion):
		if not main.slot_taken(s.id):
			return s.id
	return ""

func _build(type: String) -> Node3D:
	var f := {"uid": Game.next_uid(), "type": type, "slot": _free_slot(), "tank": Game.new_tank_data(type)}
	Game.fixtures.append(f)
	return main._spawn_fixture(f)

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	for i in range(5):
		await get_tree().process_frame
	for l in Data.LICENSES:
		Game.licenses[l] = true
	var ok := true
	# every product / plant / fish / fixture referenced is valid
	for k in Data.PRODUCTS:
		var p: Dictionary = Data.PRODUCTS[k]
		if p.has("plant") and not Data.PLANTS.has(p.plant):
			print("bad plant ref ", k); ok = false
		if p.has("decor") and not Data.DECOR.has(p.decor):
			print("bad decor ref ", k); ok = false
		if not p.cat in Data.CATEGORIES:
			print("bad category ", k, " ", p.cat); ok = false
		if p.lic != "" and not Data.LICENSES.has(p.lic):
			print("bad license ", k); ok = false
	for k in Data.FISH:
		if Data.FISH[k].lic != "" and not Data.LICENSES.has(Data.FISH[k].lic):
			print("bad fish license ", k); ok = false
	# every coral builds, fresh and bleached
	var coral_ids := []
	for k in Data.PLANTS:
		if Data.PLANTS[k].kind == "coral":
			coral_ids.append(k)
			for bl in [0.0, 100.0]:
				var n := AquaBuild.plant(k, 0.8, bl)
				if n.get_child_count() < 2:
					print("coral too empty ", k); ok = false
				n.free()
	print("corals built: ", coral_ids.size())
	# reef tank: salt fish yes, fresh fish no, sharks no
	var reef = _build("reef_90")
	await get_tree().process_frame
	if reef.add_fish("guppy"):
		print("guppy went into salt tank!"); ok = false
	if reef.add_fish("bamboo_shark"):
		print("shark went into reef tank!"); ok = false
	for sp in ["clownfish", "clownfish", "green_chromis", "coral_beauty", "turbo_snail"]:
		if not reef.add_fish(sp):
			print("couldn't add ", sp); ok = false
	for pid in ["skimmer", "wavemaker", "reef_supplement", "led_reef_pro"]:
		var e: String = reef.install(pid)
		if e != "":
			print("install ", pid, " failed: ", e); ok = false
	if reef.install("live_sand") != "":
		print("live sand refused in salt tank"); ok = false
	for c in ["anemone_bta", "coral_acro", "coral_brain", "coral_zoa"]:
		if not reef.add_plant(c):
			print("couldn't add coral ", c); ok = false
	if reef.install("coral_food") != "":
		print("coral food refused"); ok = false
	if reef.flow_power < 0.1:
		print("wavemaker gave no current: ", reef.flow_power); ok = false
	# clownfish find the anemone
	var hosting := {}
	for i in range(1800):
		await get_tree().physics_frame
		for fn in reef.fish_nodes:
			if fn.data.sp == "clownfish" and fn.state == "host":
				hosting[fn] = true
	print("clownfish that hosted in the anemone: ", hosting.size())
	if hosting.is_empty():
		ok = false
	# a day under the reef light: corals stay colorful and grow
	var g0: float = reef.td.plants[1].growth
	reef.sim(10.0)
	print("under reef light: bleach %.1f growth %.2f -> %.2f" % [reef.td.plants[1].get("bleach", 0.0), g0, reef.td.plants[1].growth])
	if float(reef.td.plants[1].get("bleach", 0.0)) > 0.0 or reef.td.plants[1].growth <= g0:
		ok = false
	# weak light: corals bleach and eventually die
	reef.install("led_basic") if Data.PRODUCTS.has("led_basic") else null
	reef.td.light = 1
	reef.sim(10.0)
	var bl: float = reef.td.plants[1].get("bleach", 0.0)
	print("weak light 10h: bleach %.1f needs %s" % [bl, reef.needs()])
	if bl < 40.0:
		ok = false
	var before: int = reef.coral_count()
	reef.sim(12.0)
	print("corals before/after long bleach: ", before, " -> ", reef.coral_count())
	if reef.coral_count() >= before:
		ok = false
	# freshwater tank refuses reef gear
	if main.tanks[0].install("skimmer") == "":
		print("skimmer went on a freshwater tank"); ok = false
	# shark tank
	var st = _build("shark_300")
	await get_tree().process_frame
	for sp in ["bamboo_shark", "epaulette_shark", "blacktip_shark", "coral_catshark"]:
		if not st.add_fish(sp):
			print("couldn't add shark ", sp); ok = false
	for i in range(120):
		await get_tree().physics_frame
	for fn in st.fish_nodes:
		if fn.position.y < st.floor_y() - 0.01 or fn.position.y > st.water_h + 0.01:
			print("shark outside water: ", fn.data.sp, " ", fn.position); ok = false
	for f in st.td.fish:
		f.hunger = 80.0
	st.feed("flakes")
	var after_flakes: float = st.td.fish[0].hunger
	st.feed("shark_food")
	print("shark hunger: 80 -> flakes %.0f -> shark food %.0f" % [after_flakes, st.td.fish[0].hunger])
	if after_flakes < 60.0 or st.td.fish[0].hunger > 20.0:
		ok = false
	# stingrays: big tanks only; cownose rays only in the shark tank
	if not reef.add_fish("blue_spotted_ray"):
		print("ray refused in 90 gal reef"); ok = false
	var nano = _build("nano_reef_20")
	await get_tree().process_frame
	if nano.add_fish("yellow_ray"):
		print("ray went into a nano tank!"); ok = false
	if reef.add_fish("cownose_ray") or not st.add_fish("cownose_ray"):
		print("cownose ray placement wrong"); ok = false
	# jellyfish: only in the jellyfish tank, and nothing else goes in it
	var jt = _build("jelly_30")
	await get_tree().process_frame
	if reef.add_fish("moon_jelly"):
		print("jelly went into a reef tank!"); ok = false
	if jt.add_fish("clownfish"):
		print("clownfish went into the jelly tank!"); ok = false
	for sp in ["moon_jelly", "moon_jelly", "blue_blubber", "spotted_lagoon_jelly", "pacific_nettle"]:
		if not jt.add_fish(sp):
			print("couldn't add jelly ", sp); ok = false
	var y0: Array = jt.fish_nodes.map(func(n): return n.position)
	for i in range(300):
		await get_tree().physics_frame
	var moved := 0
	for i in range(jt.fish_nodes.size()):
		var n = jt.fish_nodes[i]
		if n.position.distance_to(y0[i]) > 0.005:
			moved += 1
		if n.position.y < jt.floor_y() or n.position.y > jt.water_h:
			print("jelly out of water ", n.position); ok = false
	print("jellies drifting: %d of %d, ray state %s" % [moved, jt.fish_nodes.size(), reef.fish_nodes[-1].state])
	if moved < 3:
		ok = false
	# bioluminescence: dark with the lights on, glowing once the tank goes dark, flashing when fed
	var jf = jt.fish_nodes[0]
	if jf.glow > 0.05:
		print("jelly glowing with the lights on"); ok = false
	jf.on_food()
	for i in range(3):
		await get_tree().process_frame
	if jf.glow_flash < 0.5 or not jf.glow_spots[0][0].visible:
		print("jelly didn't flash when fed"); ok = false
	main.lights_on = false
	jt.refresh_visuals()
	for i in range(200):
		await get_tree().process_frame
	jt.refresh_visuals()
	print("jelly glow in the dark: %.2f" % jf.glow)
	if jf.glow < 0.5:
		ok = false
	main.lights_on = true
	jt.refresh_visuals()
	# save / load keeps the new fields
	reef.add_plant("coral_monti")
	reef.td.plants[-1].bleach = 10.0
	main.save_now()
	var txt := FileAccess.get_file_as_string(Game.SAVE_PATH)
	for key in ["skimmer", "shark_300", "bleach", "blacktip_shark"]:
		if not key in txt:
			print("save missing ", key); ok = false
	print("SALT OK" if ok else "SALT FAIL")
	get_tree().quit(0 if ok else 1)
