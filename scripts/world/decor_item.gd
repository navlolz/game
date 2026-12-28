extends Node3D
## One decoration standing on the floor, lying on it or hanging on a wall. Can be picked up and moved.

var main
var item: Dictionary      # the entry in Game.decor.items: kind, id, x, y, z, yaw

func setup(p_main, it: Dictionary, ghost := false) -> void:
	set_meta("decor", true)
	main = p_main
	item = it
	StoreDecor.make(self, it.kind, it.id)
	pose()
	if ghost:
		return
	var h := StoreDecor.half(it.kind, it.id)
	if StoreDecor.solid(it.kind):
		var b := Mk.collider(self, h * 2.0, Vector3(0, h.y, 0))
		b.set_meta("interact", self)
	else:
		var a := Area3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = h * 2.0
		cs.shape = sh
		a.add_child(cs)
		a.collision_layer = 2
		a.collision_mask = 0
		a.monitoring = false
		a.set_meta("interact", self)
		add_child(a)

func pose() -> void:
	var x := float(item.x)
	if StoreDecor.on_wall(item.kind):
		if is_equal_approx(float(item.yaw), -PI * 0.5):
			x = main.right_x() - 0.012        # the right-hand wall moves out when the store grows
	position = Vector3(x, float(item.get("y", 0.0)), float(item.z))
	rotation.y = float(item.yaw)

func title() -> String:
	return Data.DECOR_KINDS[item.kind][item.id].name

func get_prompt(player, _hit := Vector3.ZERO) -> String:
	if player.held != null or player.pushing != null:
		return ""
	return "%s   [R] Move or put away" % title()

func interact(player, action: String, _hit := Vector3.ZERO) -> void:
	if action == "pack" and player.held == null:
		main.placer.start(item, self)
