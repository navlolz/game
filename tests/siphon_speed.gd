extends Node
## Counts frames: run with --fixed-fps 60.
## How long a normal hand takes to clean the big first tank: back and forth, 0.45 m a second.
func _ready() -> void:
	seed(4)
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	for tk in [0]:
		var t = main.tanks[tk]
		t.td.dirt = 60.0
		main.start_siphon(t)
		var g = main.siphon_game
		var out := ""
		var most := 0
		var up := 0
		var half: float = t.W * 0.5 - 0.05
		var x := -half
		var z: float = -t.D * 0.5 + 0.06
		var dir := 1.0
		var f := 0
		var last := 0.0
		while is_instance_valid(g) and not g.finished and f < 60 * 45:
			x += dir * 0.45 / 60.0
			if absf(x) > half:
				dir = -dir
				x = clampf(x, -half, half)
				z += 0.12
				if z > t.D * 0.5 - 0.04:
					z = -t.D * 0.5 + 0.06
			g.target = Vector3(x, g.floor_top, z)
			g.pressing = true
			await get_tree().process_frame
			f += 1
			if is_instance_valid(g) and not g.finished:
				last = g.cleaned_fraction()
				var inside := 0
				for i in g.bed.moving:
					if g.bed.pos[i].y > g.floor_top + 0.012:
						inside += 1
				most = maxi(most, inside)
				up += inside
				if f % 300 == 0:
					out += "%ds %d%%  " % [f / 60, last * 100]
				if last >= 0.995:
					break
		print("OK cleaning: ", out, "end %.1f s at %d%%, bucket %d%%; stones off the ground: %.1f on average, %d at most" % [f / 60.0, last * 100, (g.bucket_fill if is_instance_valid(g) else 1.0) * 100, up / float(f), most])
	get_tree().quit()
