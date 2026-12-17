extends RigidBody3D
## A carryable delivery box. content = {type: product|fish|fixture, id, count}

var content: Dictionary
var main
var label: Label3D
var size := Vector3(0.45, 0.32, 0.35)

func setup(p_main, c: Dictionary) -> void:
	main = p_main
	content = {"type": c.type, "id": c.id, "count": int(c.count)}
	if c.get("delivery", false):
		content.delivery = true   # fresh off the truck: a stocker may carry it to storage
	collision_layer = 4
	collision_mask = 1 | 4
	mass = 4.0
	var col := Color(0.72, 0.55, 0.35)
	var stripe := Color(0.9, 0.85, 0.7)
	match content.type:
		"fish":
			size = Vector3(0.42, 0.3, 0.42)
			col = Color(0.95, 0.96, 0.98)
			stripe = Color(0.2, 0.5, 0.95)
		"fixture":
			size = Vector3(1.0, 0.25, 0.6)
			col = Color(0.62, 0.48, 0.3)
			stripe = Color(0.25, 0.25, 0.25)
		"product":
			stripe = Data.PRODUCTS[content.id].color
	Mk.box(self, size, col)
	Mk.box(self, Vector3(size.x + 0.004, size.y * 0.25, size.z + 0.004), stripe)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	add_child(cs)
	label = Mk.label(self, "", 20, Vector3(0, size.y * 0.5 + 0.002, 0), Color.WHITE)
	label.rotation.x = -PI * 0.5
	set_meta("interact", self)
	refresh()

func title() -> String:
	match content.type:
		"fish":
			return "LIVE FISH: %s x%d" % [Data.FISH[content.id].name, content.count]
		"fixture":
			return Data.FIXTURES[content.id].name
	return "%s x%d" % [Data.PRODUCTS[content.id].name, content.count]

func refresh() -> void:
	label.text = title()

func consume(n: int) -> void:
	content.count -= n
	if content.count <= 0:
		queue_free()
		if main.player.held == self:
			main.player.held = null
			main.on_held_changed()
	else:
		refresh()

func add_units(n: int) -> void:
	content.count += n
	refresh()

func get_prompt(player, _hit := Vector3.ZERO) -> String:
	if player.held != null:
		return title()
	return "[E] Pick up: " + title()

func interact(player, action: String, _hit := Vector3.ZERO) -> void:
	if action == "interact" and player.held == null:
		player.pick_up(self)

func to_save() -> Dictionary:
	return {"type": content.type, "id": content.id, "count": content.count, "delivery": content.get("delivery", false),
		"pos": [global_position.x, global_position.y, global_position.z]}
