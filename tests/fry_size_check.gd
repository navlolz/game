extends Node
## Fry stay visibly small while swimming (their turning must not reset their size).
var main
var t
var f := 0

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	for i in range(10):
		await get_tree().process_frame
	t = main.tanks[0]
	t.add_fish("guppy")
	t._add_fry("guppy", 3, Vector3(0, 0.1, 0))

func _physics_process(_d: float) -> void:
	if t == null:
		return
	f += 1
	if f == 300:
		var ok := true
		for n in t.fish_nodes:
			var s: float = n.global_transform.basis.get_scale().x / t.global_transform.basis.get_scale().x
			var fry: bool = Game.is_fry(n.data)
			print("%s fry=%s scale=%.2f" % [n.data.sp, fry, s])
			if fry and s > 0.3: ok = false
			if not fry and s < 0.95: ok = false
		print("FRY OK" if ok else "FRY FAIL")
		get_tree().quit(0 if ok else 1)
