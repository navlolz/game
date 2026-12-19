extends Node
var e
var f := 0
var plays := 0
var s2
func _ready() -> void:
	e = Sfx.bubble_player(0.6)
	add_child(e)
	s2 = Sfx.bubble_player(0.4, "bubbles")
	add_child(s2)
func _process(_d: float) -> void:
	f += 1
	for p in e.pool:
		if p.playing and p.get_playback_position() < 0.02:
			plays += 1
	if f == 600:
		assert(e.bed.playing, "bed not playing")
		assert(Sfx._bubble_stream.data.size() > 22050 * 2 * 8, "bed too short")
		assert(plays > 3, "no random bubbles")
		assert(s2.bed == null, "sponge filter should have no water bed")
		print("BUBBLE OK plays=", plays)
		get_tree().quit()
