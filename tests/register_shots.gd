extends Node
## Screenshots: customers holding items, and each stage of the 3D register. Run with xvfb-run.
var main
var f := 0
var stage := 0
var cust = null
var shots_dir := ""

func _ready() -> void:
	shots_dir = OS.get_environment("SHOTS_DIR")
	if shots_dir == "":
		shots_dir = "user://"
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	Game.minutes = 9 * 60
	Game.sec_per_game_min = 0.08
	Game.set_open(true)
	main.hud.help_panel.visible = false

func _shot(n: String) -> void:
	get_viewport().get_texture().get_image().save_png(shots_dir.path_join(n + ".png"))
	print("saved ", n)

func _click_at(world: Vector3) -> void:
	var reg = main.register
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = reg.cam.unproject_position(world)
	reg._unhandled_input(ev)

func _process(_d: float) -> void:
	f += 1
	match stage:
		0:
			# wait for a customer with a mixed cart heading to the queue
			for c in main.customers:
				if is_instance_valid(c) and c.cart.size() >= 1 and c.state in ["to_queue", "queue", "thinking", "to_item", "browse"]:
					var has_fish := false
					for it in c.cart:
						if it.kind == "fish":
							has_fish = true
					if has_fish or f > 2500:
						cust = c
						stage = 1
						f = 0
						break
		1:
			if not is_instance_valid(cust):
				stage = 0
				return
			# camera in front of the customer
			var fwd: Vector3 = -cust.global_basis.z
			var p: Vector3 = cust.global_position + fwd * 1.3 + Vector3(0.5, 0, 0)
			main.player.global_position = p
			main.player.look_at(cust.global_position + Vector3(0, 1.0, 0))
			main.player.rotation.x = 0
			main.player.rotation.z = 0
			main.player.cam.look_at(cust.global_position + Vector3(0, 0.95, 0))
			if f == 3:
				Engine.time_scale = 0.0001
			if f == 6:
				_shot("held_items")
				Engine.time_scale = 1.0
				stage = 2
				f = 0
		2:
			var c = main.register.front_waiting()
			if c != null and main.register.cust == c and main.register.phase == "scan":
				cust = c
				if OS.get_environment("FORCE_CARD") != "":
					c.pays_cash = false
				main.register.enter_player_mode()
				stage = 3
				f = 0
		3:
			if f == 30:
				main.register._update_hover(Vector2(1100, 520))
				_shot("reg_scan")
			if f == 35:
				var u0: Dictionary = main.register.units[0]
				_click_at(u0.node.global_position + Vector3(0, 0.08, 0))
				print("CLICK scan item -> scanned=", u0.scanned)
			if f == 40:
				for k in range(main.register.units.size()):
					main.register.scan_unit(k)
			if f == 80:
				_shot("reg_paytype")
				if main.register.phase == "pay_cash":
					main.register.take_cash()
					stage = 4
				else:
					main.register.take_card()
					stage = 5
				f = 0
		4:
			if f == 4:
				# click the $1 compartment in the open drawer
				_click_at(main.register.drawer.to_global(Vector3(0.1, -0.01, 0.1875)))
				print("CLICK drawer $1 -> counted=", main.register.change_counted())
				main.register.clear_tray()
			if f == 5:
				main.register.add_change(5.0)
				main.register.add_change(1.0)
				main.register.add_change(1.0)
				main.register.add_change(0.25)
				main.register.add_change(0.10)
				main.register.add_change(0.01)
			if f == 40:
				_shot("reg_cash")
				main.register.clear_tray()
				for v in ItemVis.breakdown(main.register.change_due(), false):
					main.register.add_change(v)
				main.register.give_change()
				stage = 6
				f = 0
		5:
			if f == 5:
				main.register.key_press("1")
				var a: Area3D = main.register.key_areas[1]
				_click_at(a.global_position)
				print("CLICK key 2 -> entry=", main.register.card_entry)
			if f == 40:
				_shot("reg_card")
				main.register.card_entry = str(int(round(main.register.cust.total() * 100.0)))
				main.register.key_press("OK")
				stage = 6
				f = 0
		6:
			if f == 60:
				main.hud.close_panel()
				# look at the customer leaving with their bags
				stage = 7
				f = 0
		7:
			if is_instance_valid(cust):
				var p2: Vector3 = cust.global_position + Vector3(1.2, 0, 1.2)
				main.player.global_position = p2
				main.player.cam.look_at(cust.global_position + Vector3(0, 0.9, 0))
			if f == 20:
				_shot("leaving")
				stage = 8
				f = 0
		8:
			# want the other payment type too
			var c2 = main.register.front_waiting()
			if c2 != null and main.register.cust == c2 and main.register.phase == "scan":
				main.register.enter_player_mode()
				for k in range(main.register.units.size()):
					main.register.scan_unit(k)
				stage = 9
				f = 0
		9:
			if f == 30:
				if main.register.phase == "pay_cash":
					main.register.take_cash()
				else:
					main.register.take_card()
					main.register.key_press("3")
					main.register.key_press("5")
			if f == 70:
				_shot("reg_second")
				get_tree().quit()
	if f > 9000:
		print("timeout at stage ", stage)
		get_tree().quit()
