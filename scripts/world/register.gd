extends Node3D
## Checkout counter with a customer queue. Player or a hired cashier checks customers out.

var main
var queue := []
var cashier = null
var cashier_t := 0.0
var player_busy := false
var screen: Label3D

func setup(p_main) -> void:
	main = p_main
	# counter runs along Z; customers on +X side, cashier on -X side
	Mk.box(self, Vector3(0.8, 0.95, 2.4), Color(0.18, 0.32, 0.45), Vector3(0, 0.475, 0))
	Mk.box(self, Vector3(0.86, 0.05, 2.46), Color(0.85, 0.85, 0.82), Vector3(0, 0.97, 0))
	Mk.box(self, Vector3(0.4, 0.01, 1.2), Color(0.1, 0.1, 0.1), Vector3(0.1, 1.0, 0.5))
	Mk.box(self, Vector3(0.35, 0.15, 0.4), Color(0.2, 0.2, 0.22), Vector3(-0.15, 1.07, -0.6))
	var mon := Mk.box(self, Vector3(0.05, 0.25, 0.35), Color(0.1, 0.1, 0.1), Vector3(-0.15, 1.3, -0.6))
	mon.rotation.z = 0.2
	screen = Mk.label(self, "OPEN", 24, Vector3(-0.115, 1.31, -0.6), Color(0.4, 1, 0.6))
	screen.rotation = Vector3(0, PI * 0.5, 0.2)
	Mk.box(self, Vector3(0.15, 0.06, 0.15), Color(0.9, 0.3, 0.2), Vector3(0.2, 1.03, -0.15))
	Mk.label(self, "CHECKOUT", 48, Vector3(0.03, 2.6, 0), Color(1, 0.95, 0.6)).rotation.y = PI * 0.5
	Mk.box(self, Vector3(0.05, 0.25, 1.0), Color(0.1, 0.25, 0.4), Vector3(0, 2.6, 0))
	if Game.upgrade_level("comfy_queue") > 0:
		add_lounge()
	var body := Mk.collider(self, Vector3(0.8, 1.1, 2.4), Vector3(0, 0.55, 0))
	body.set_meta("interact", self)

func add_lounge() -> void:
	if has_node("Lounge"):
		return
	var l := Node3D.new()
	l.name = "Lounge"
	add_child(l)
	Mk.box(l, Vector3(0.5, 0.45, 1.6), Color(0.5, 0.3, 0.2), Vector3(2.6, 0.22, 2.4))
	Mk.box(l, Vector3(0.08, 0.9, 1.4), Color(0.05, 0.05, 0.05), Vector3(-0.9, 2.0, 2.6))
	Mk.box(l, Vector3(0.02, 0.8, 1.3), Color(0.2, 0.5, 0.9), Vector3(-0.85, 2.0, 2.6)).material_override = \
		Mk.mat(Color(0.2, 0.5, 0.9), 0.5, 0.0, 1.5)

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
func finish(c, received: float) -> void:
	Game.earn(received)
	Game.today.customers += 1
	for it in c.cart:
		if it.kind == "fish":
			Game.today.fish_sold += it.qty
		else:
			Game.today.items_sold += it.qty
	leave(c)
	c.finish_checkout()

func _process(delta: float) -> void:
	if cashier != null and not is_instance_valid(cashier):
		cashier = null
	var c = front_waiting()
	if cashier != null and c != null and not player_busy:
		cashier_t += delta
		if cashier_t >= 1.5 + 0.5 * c.item_count():
			cashier_t = 0.0
			finish(c, c.total())
	else:
		cashier_t = 0.0
	screen.text = "%d in line" % queue.size() if queue.size() > 0 else "OPEN"

func get_prompt(_player, _hit := Vector3.ZERO) -> String:
	var c = front_waiting()
	if cashier != null:
		return "Register (cashier %s is working)" % cashier.info.name
	if c == null:
		return "Register - no customers waiting"
	return "[E] Check out customer (%d items, %s)" % [c.item_count(), Mk.money(c.total())]

func interact(player, action: String, _hit := Vector3.ZERO) -> void:
	if action != "interact" or cashier != null:
		return
	var c = front_waiting()
	if c != null and player.held == null:
		main.hud.open_checkout(c)
	elif c != null:
		Game.emit_signal("notify", "Put the box down first (Q).", Color(1, 0.8, 0.4))
