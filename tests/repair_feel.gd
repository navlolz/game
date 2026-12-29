extends Node
## Run with --fixed-fps 60. How a repair feels at the pace of a person: GEAR=hob:fault:size. Prints how long it takes,
## how much of the scrubbing visibly gets somewhere, and how long you hunt for the last bits.
const Robot := preload("res://tests/repair_robot.gd")
var main
var r
var now := {}
var over := false
var wet := 0.0          # spraying before scrubbing, and rinsing after it
var rinse := 0.0

func _ready() -> void:
	seed(11)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	main.spawn_t = 1e9
	RenderingServer.render_loop_enabled = false
	Sfx.set_volumes(0.0 if OS.has_environment("FILM") else Sfx.music_volume, Sfx.sfx_volume)
	Game.day = 14
	Game.backstock = {"repair_kit": 3, "filter_media": 3, "air_stone": 2, "led_basic": 2}
	var a := OS.get_environment("GEAR").split(":")
	var j: Dictionary = main.jobs.new_repair(a[0], a[1])
	if a[0] == "tank":
		j["size"] = int(a[2])
	main.job_bench.start_repair(j)
	r = main.job_bench.repair
	Robot.PX = 12.0
	_watch()
	var note := {}
	var f0 := Engine.get_physics_frames()
	var fine: bool = await Robot.play(self, r, note)
	over = true
	var secs := (Engine.get_physics_frames() - f0) / 60.0 - 9.0
	var scrub := 0.0
	var dull := 0.0
	var last := 0.0
	var line := ""
	for id in now:
		scrub += now[id].t
		dull += now[id].dull
		last += now[id].last
		line += " %s %.0f/%.0f/%.0f" % [id, now[id].t, now[id].dull, now[id].last]
	print("FEEL %-20s %s  whole %3.0f s, spraying %3.0f s, scrubbing %3.0f s, rinsing %3.0f s, nothing coming off %3.0f s (%2.0f%%), last tenth %3.0f s (%2.0f%%), pay %.2f = %.2f a minute |%s" % [OS.get_environment("GEAR"), "" if fine else str(note), secs,
		wet, scrub, rinse, dull, dull / scrub * 100.0, last, last / scrub * 100.0, float(j.pay), float(j.pay) / secs * 60.0, line])
	get_tree().quit()

func _watch() -> void:
	var was := {}
	while not over:
		await get_tree().physics_frame
		if not is_instance_valid(r) or r.held == null or r.held.done or r.held.broken:
			continue
		if r.held.has("rinse"):
			rinse += 1.0 / 60.0
			continue
		if r.spraying:
			wet += 1.0 / 60.0
			continue
		var id: String = r.held.d.id
		if not now.has(id):
			now[id] = {"t": 0.0, "dull": 0.0, "last": 0.0}
			was[id] = [0.0, 0.0]
		var c: float = r.held.map.cleaned()
		now[id].t += 1.0 / 60.0
		if c - float(was[id][0]) > 0.002:
			was[id] = [c, now[id].t]
		elif float(now[id].t) - float(was[id][1]) > 0.5:
			now[id].dull += 1.0 / 60.0
		if c > 0.9 * r.ENOUGH:
			now[id].last += 1.0 / 60.0
