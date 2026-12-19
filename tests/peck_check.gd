extends Node
## Headless check: nibbling fish actually bring their mouths to the plant leaves.
var main
var tank
var f := 0
var touches := 0
var min_gap := INF
var peckers := {}

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	for i in range(5):
		await get_tree().process_frame
	tank = main.tanks[0]
	for i in range(3):
		tank.add_plant("java_fern")
	for sp in ["guppy", "guppy", "guppy", "guppy"]:
		tank.add_fish(sp)
	f = 1

func _physics_process(_d: float) -> void:
	if f == 0:
		return
	f += 1
	if false:
		for fn in tank.fish_nodes:
			if is_instance_valid(fn) and fn.state == "peck" and not fn.crawler and fn.peck_phase in ["lunge", "bite"]:
				var tch: Vector3 = fn.bite_pt + fn.bite_out * fn._mouth_off()
				print("%d %s %s d=%.4f t=%.2f clampd=%.4f" % [f, fn.get_instance_id() % 1000, fn.peck_phase, fn.position.distance_to(tch), fn.peck_t, tank.clamp_point(tch, fn.L * 0.5).distance_to(tch)])
				break
	for fn in tank.fish_nodes:
		if is_instance_valid(fn) and fn.state == "peck" and not fn.crawler:
			peckers[fn] = true
			if fn.peck_phase == "bite":
				var mouth: Vector3 = fn.position - fn.transform.basis.z.normalized() * fn._mouth_off()
				var gap: float = mouth.distance_to(fn.bite_pt)
				min_gap = minf(min_gap, gap)
				if false:
					var touch: Vector3 = fn.bite_pt + fn.bite_out * fn._mouth_off()
					print("pos-touch %.4f facing %.3f state %s" % [fn.position.distance_to(touch), (-fn.transform.basis.z.normalized()).dot(-fn.bite_out), fn.peck_phase])
				if gap < 0.012:
					touches += 1
	if f == 60 * 90:
		print("peckers %d, bite frames with mouth on the leaf %d, closest %.4f" % [peckers.size(), touches, min_gap])
		var ok := touches > 10 and min_gap < 0.002
		print("PECK OK" if ok else "PECK FAIL")
		get_tree().quit(0 if ok else 1)
