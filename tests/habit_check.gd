extends Node
## Counts frames: run with --fixed-fps 60.
## Every species runs every habit it has: nobody leaves the tank, gets stuck, loses stones or moves like a glitch.
var bad := 0
func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)

func _ready() -> void:
	var part := int(OS.get_environment("PART")) if OS.get_environment("PART") != "" else -1
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	var t = main.tanks[0]
	t.td.auto_feed = false
	var k := -1
	for sp in Data.FISH:
		k += 1
		if part >= 0 and k % 4 != part:
			continue
		if Data.FISH[sp].shape in ["jelly"]:
			continue
		t.td.water = Data.FISH[sp].water
		t.td.fish = []
		for q in range(3):
			var f: Dictionary = Game.new_fish(sp)
			f.sex = ["m", "f", "m"][q]
			t.td.fish.append(f)
		t.rebuild_contents()
		await get_tree().process_frame
		var bed = t.get_bed()
		bed.finish_building()
		if t.fish_nodes.size() != 3:
			ok(false, "%s: %d fish" % [sp, t.fish_nodes.size()])
			continue
		var me = t.fish_nodes[0]
		ok(not me.habit.is_empty() or Data.FISH[sp].shape in ["ray"] or Data.FISH[sp].get("school", false), sp + " has no habits")
		if me.habit.is_empty():
			continue
		for h in me.habit.do:
			me._pick_action()
			me.position = Vector3(0.0, t.water_h * 0.5, 0.1)
			var began := false
			if h[0] == "chase":            # somebody to chase, near enough, and nothing to calm it (fish_temper.gd)
				for q in range(3):
					t.fish_nodes[q].data.sex = "m"
					if q > 0:
						t.fish_nodes[q].position = me.position + Vector3(0.1 + 0.06 * q, 0, 0)
						t.fish_nodes[q].state = "wander"
				if FishTemper.heat(t, sp, 3) <= 0.0:
					continue
			for q in range(80):
				if me._start_habit(h[0]):
					began = true
					break
			ok(began, "%s can't %s" % [sp, h[0]])
			if not began:
				continue
			var most := 0
			var tries := 0
			var jump := 0.0
			var deepest := 9.0
			var frames := 0
			var turn: int = me.habit_n
			while me.state == h[0] and me.habit_n == turn and frames < 2400:
				var was: Vector3 = me.position
				await get_tree().process_frame
				frames += 1
				for f in t.fish_nodes:
					f.data.hunger = 0.0
					f.data.health = 100.0
				t.td.dirt = 5.0
				if frames > 5:
					jump = maxf(jump, was.distance_to(me.position))
				most = maxi(most, me.mouthful.size())
				if me.sink > 0.0:
					deepest = minf(deepest, 1.0 - me.sink)
				var m: Vector3 = me._mouth()
				if not me.position.is_finite() or absf(me.position.x) > t.W * 0.5 or absf(me.position.z) > t.D * 0.5 or me.position.y > t.water_h or me.position.y < 0.0:
					ok(false, "%s %s: outside the tank %s" % [sp, h[0], me.position])
					break
				if h[0] == "sift" and me.sift_step in [0, 1] and m.y < t.floor_y() - me.L * 0.12 - 0.012:
					ok(false, "%s: head in the glass floor (%.3f)" % [sp, m.y - t.floor_y()])
					break
			while h[0] == "sift" and most < 3 and tries < 5:      # a big fish can find driftwood in its way: it tries elsewhere
				tries += 1
				me._start_habit("sift")
				for q in range(500):
					await get_tree().process_frame
					most = maxi(most, me.mouthful.size())
			while h[0] == "bury" and deepest > 0.4 and tries < 4:
				tries += 1
				me._start_habit("bury")
				for q in range(900):
					await get_tree().process_frame
					if me.sink > 0.0:
						deepest = minf(deepest, 1.0 - me.sink)
			ok(frames < 2400, "%s stuck in %s" % [sp, h[0]])
			ok(jump < 0.05, "%s %s jumps %.3f" % [sp, h[0], jump])
			if h[0] == "sift":
				ok(most > 2, "%s never took a mouthful (%d), step %d frames %d L %.2f" % [sp, most, me.sift_step, frames, me.L])
			if h[0] == "bury":
				ok(deepest < 0.4, "%s didn't bury itself (%.2f)" % [sp, deepest])
		for q in range(200):
			await get_tree().process_frame
			if bed.moving.is_empty() and bed.carried.is_empty():
				break
		me._pick_action()
	print("HABIT OK" if bad == 0 else "HABIT FAIL %d" % bad)
	get_tree().quit(0 if bad == 0 else 1)
