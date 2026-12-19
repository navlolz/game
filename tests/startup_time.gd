extends Node
func _ready() -> void:
	print("STARTUP first scene ready at ", Time.get_ticks_msec(), " ms")
	get_tree().quit()
