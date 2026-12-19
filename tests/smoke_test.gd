extends Node
## Headless smoke test: starts a new game, fast-forwards through days, exercises systems.
## Run: godot --headless --path . res://tests/smoke_test.tscn

var main
var frames := 0
var phase := 0
var placed := false
var checkouts := 0
var keys_clicked := false
var keys_typed := false

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	Game.achievement_unlocked.connect(_on_ach)
	Game.sec_per_game_min = 0.01
	print("started; fixtures=", Game.fixtures.size(), " tanks=", main.tanks.size(), " shelves=", main.shelves.size())

var _rewards := 0.0
func _on_ach(a: Dictionary) -> void:
	_rewards += float(a.reward)
	print("ACHIEVEMENT ", a.name)

func _process(_d: float) -> void:
	if not main.world_ready:
		return
	frames += 1
	if frames == 5:
		Game.set_open(true)
		# order a bit of everything
		Game.money = 50000
		Game.place_order([{"type": "product", "id": "flakes", "count": 2}, {"type": "fish", "id": "guppy", "count": 1},
			{"type": "fixture", "id": "shelf_small", "count": 1}, {"type": "product", "id": "decor_castle", "count": 1}])
		for l in Data.LICENSES:
			Game.licenses[l] = true
		print("ordered; pending=", Game.pending_orders.size())
	if frames == 60:
		var t = main.tanks[0]
		t.add_decor("skull")
		t.add_decor("castle")
		t.add_plant("java_fern")
		t.add_fish("cory")
		t.add_fish("pleco")
		t.feed()
		t.install("led_rgb")
		t.install("air_pump")
		print("tank stuff ok; fish=", t.td.fish.size())
	if Game.day == 2 and Game.employees.is_empty():
		# place a fixture box if one arrived
		for b in main.box_root.get_children():
			if b.content.type == "fixture":
				main.player.pick_up(b)
				main.place_fixture("isl_0_0_f", b)
				break
		print("fixtures now ", Game.fixtures.size(), " boxes=", main.box_root.get_child_count(), " customers=", main.customers.size())
		Game.xp = 0   # staff can be hired right away, no earnings needed
		assert(Game.hire("cashier") and Game.hire("aquarist") and Game.hire("stocker"), "couldn't hire staff")
		Game.backstock["flakes"] = 30
		Game.backstock["medicine"] = 5
	if not placed and main.box_root != null:
		for b in main.box_root.get_children():
			if b.content.type == "fixture":
				main.player.pick_up(b)
				main.place_fixture("isl_0_0_f", b)
				placed = true
				print("placed fixture; fixtures=", Game.fixtures.size(), " shelves=", main.shelves.size())
				break
	if Game.employees.is_empty():
		var reg = main.register
		var c = reg.front_waiting()
		if c != null and reg.cust == c and reg.phase == "scan":
			reg.enter_player_mode()
			var money_before: float = Game.money - _rewards
			var tot: float = c.total()
			if not keys_clicked or not keys_typed:
				c.pays_cash = false   # test the card terminal by mouse, then by keyboard (before payment is shown)
			for k in range(reg.units.size()):
				reg.scan_unit(k)
			assert(absf(reg.scanned_total() - tot) < 0.01, "scanned total mismatch")
			if c.pays_cash:
				reg.take_cash()
				assert(reg.phase == "change")
				for v in ItemVis.breakdown(reg.change_due(), false):
					reg.add_change(v)
				assert(absf(reg.change_counted() - reg.change_due()) < 0.005, "change mismatch")
				reg.give_change()
			elif keys_clicked:
				# keyboard only: just start typing the amount (the card gets taken automatically)
				var card_ref2 = reg.card_node
				for ch in str(int(round(tot * 100.0))):
					var ev := InputEventKey.new()
					ev.pressed = true
					ev.unicode = ch.unicode_at(0)
					ev.keycode = KEY_0 + int(ch)
					reg._input(ev)
				var en := InputEventKey.new()
				en.pressed = true
				en.keycode = KEY_ENTER
				reg._input(en)
				assert(reg.phase == "done", "keyboard card entry failed, phase " + reg.phase)
				keys_typed = true
				reg.done_t = 0.0
				reg._process(0.016)
				assert(card_ref2 == null or card_ref2.is_queued_for_deletion(), "card left in the terminal")
			else:
				reg.take_card()
				assert(reg.card_node.get_parent() == reg.term_node, "card not moved into the terminal")
				var card_ref = reg.card_node
				# every key on the terminal can be clicked with the card sitting in the slot
				reg._view("card", true)
				for ka in reg.key_areas:
					var sp: Vector2 = reg.cam.unproject_position(ka.global_position)
					assert(reg._pick(sp) == ka, "keypad key not clickable: " + str(ka.get_meta("hint")))
					# hovering a key must not move anything (it used to grow the terminal and flicker)
					for k2 in range(3):
						reg._update_hover(sp)
						assert(reg.hover_area == ka, "hover flickered off key " + str(ka.get_meta("hint")))
					assert(ka.get_meta("hi").visible and reg.term_node.scale.is_equal_approx(Vector3.ONE), "hover moved the terminal")
				keys_clicked = true
				reg.key_press("9")
				reg.key_press("OK")   # wrong amount: should be rejected
				assert(reg.phase == "card")
				for ch in str(int(round(tot * 100.0))):
					reg.key_press(ch)
				reg.key_press("OK")
				assert(reg.phase == "done")
				reg.done_t = 0.0
				reg._process(0.016)
				assert(card_ref.is_queued_for_deletion(), "card left in the terminal")
			assert(reg.cust == null, "customer not finished")
			assert(absf(Game.money - _rewards - money_before - tot) < 0.01, "money mismatch %f vs %f" % [Game.money - money_before, tot])
			assert(c.hands_mode == "paid")
			main.hud.close_panel()
			assert(not reg.player_busy)
			checkouts += 1
			print("player checkout ok cash=", c.pays_cash, " total=", c.total())
	if Game.day == 3 and Game.expansion == 0:
		Game.buy_expansion()
		print("expansion ", Game.expansion, " staff nodes ", main.staff_nodes.size())
	if Game.minutes >= Game.CLOSE_MIN and not Game.closing:
		Game.set_open(false)   # closing is manual now: flip the sign at 8 PM
	if main.hud.report_open and phase < 3:
		phase += 1
		print("REPORT day ", Game.day, " revenue=", Game.today.revenue, " customers=", Game.today.customers,
			" died=", Game.today.fish_died, " complaints=", Game.today.complaints)
		main.hud.report_open = false
		main.hud.close_panel()
		main.sleep_and_start_next_day()
		Game.set_open(true)
	if phase >= 3:
		Game.load_game()
		print("save/load ok; day=", Game.day, " fixtures=", Game.fixtures.size(), " bills=", Game.bills.size())
		assert(keys_clicked, "no card checkout happened, keypad clicks untested")
		assert(keys_typed, "keyboard card entry untested")
		print("SMOKE OK")
		get_tree().quit()
	if frames > 60000:
		print("TIMEOUT minutes=", Game.minutes, " closing=", Game.closing, " customers=", main.customers.size())
		get_tree().quit()
