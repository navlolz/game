extends Node
var e
var f := 0
var plays := 0
func _ready() -> void:
	e = Sfx.bubble_player(0.6)
	add_child(e)
func _process(_d: float) -> void:
	f += 1
	for p in e.pool:
		if p.playing and p.get_playback_position() < 0.02:
			plays += 1
	if f == 600:
		assert(e.bed.playing, "bed not playing")
		assert(Sfx._bubble_stream.data.size() > 22050 * 2 * 8, "bed too short")
		assert(plays > 3, "no random bubbles")
		print("BUBBLE OK plays=", plays)
		get_tree().quit()
