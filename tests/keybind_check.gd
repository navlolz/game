extends Node
## Rebinding: new key works, conflicts swap, prompts follow, reset restores defaults.
func _ready() -> void:
	Game.reset_keybinds()
	assert(Game.key_name("interact") == "E")
	Game.rebind("interact", KEY_G)
	assert(Game.bound_key("interact") == KEY_G)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_G
	ev.pressed = true
	assert(ev.is_action_pressed("interact"))
	# G was free; now bind drop to G: interact should take drop's old key (Q)
	Game.rebind("drop", KEY_G)
	assert(Game.bound_key("drop") == KEY_G)
	assert(Game.bound_key("interact") == KEY_Q)
	assert(Game.localize_keys("[E] Use computer") == "[Q] Use computer")
	Game.reset_keybinds()
	assert(Game.bound_key("interact") == KEY_E and Game.bound_key("drop") == KEY_Q)
	assert(Game.bound_key("move_forward") == KEY_W)
	print("KEYBIND OK")
	get_tree().quit()
