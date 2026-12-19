extends Node
## Check: the loading screen covers the start, and the help window fits inside a small window.
var main

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	await get_tree().process_frame
	var covered := false
	for c in main.hud.get_children():
		if c is ColorRect and c.visible and c.modulate.a > 0.9:
			covered = true
	for i in range(300):
		await get_tree().process_frame
	var left := 0
	for c in main.hud.get_children():
		if c is ColorRect and is_instance_valid(c):
			left += 1
	var hp: Control = main.hud.help_panel
	hp.visible = true
	await get_tree().process_frame
	await get_tree().process_frame
	var vr := get_viewport().get_visible_rect()
	var r := hp.get_global_rect()
	var fits := vr.encloses(r)
	print("loading screen shown %s, still up after load %d; window %s, help %s, fits %s" % [covered, left, vr.size, r, fits])
	var ok := covered and left == 0 and fits
	print("HELP FIT OK" if ok else "HELP FIT FAIL")
	get_tree().quit(0 if ok else 1)
