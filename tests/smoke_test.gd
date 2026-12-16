extends Node
## Headless smoke test: starts a new game, fast-forwards through days, exercises systems.
## Run: godot --headless --path . res://tests/smoke_test.tscn

var main
var frames := 0
var phase := 0
var placed := false
var checkouts := 0

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	Game.sec_per_game_min = 0.01
	print("started; fixtures=", Game.fixtures.size(), " tanks=", main.tanks.size(), " shelves=", main.shelves.size())

func _process(_d: float) -> void:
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
		Game.xp = 20000
		Game.hire("cashier")
		Game.hire("aquarist")
		Game.hire("stocker")
		Game.backstock["flakes"] = 30
		Game.backstock["medicine"] = 5
	if not placed:
		for b in main.box_root.get_children():
			if b.content.type == "fixture":
				main.player.pick_up(b)
				main.place_fixture("isl_0_0_f", b)
				placed = true
				print("placed fixture; fixtures=", Game.fixtures.size(), " shelves=", main.shelves.size())
				break
	if Game.employees.is_empty():
		var c = main.register.front_waiting()
		if c != null:
			main.hud.open_checkout(c)
			for k in range(main.hud.co_scanned.size()):
				main.hud.co_scanned[k] = true
			main.hud._refresh_checkout()
			var due: float = snappedf(main.hud.co_given - c.total(), 0.01) if c.pays_cash else 0.0
			main.hud.co_change = due
			main.register.finish(c, c.total())
			main.hud.close_panel()
			checkouts += 1
			print("player checkout ok cash=", c.pays_cash, " total=", c.total())
	if Game.day == 3 and Game.expansion == 0:
		Game.buy_expansion()
		print("expansion ", Game.expansion, " staff nodes ", main.staff_nodes.size())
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
		print("SMOKE OK")
		get_tree().quit()
	if frames > 60000:
		print("TIMEOUT minutes=", Game.minutes, " closing=", Game.closing, " customers=", main.customers.size())
		get_tree().quit()
