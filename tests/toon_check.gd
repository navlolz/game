extends Node
## Builds lots of random cartoon people and checks that every one is whole: joints, hands, feet on the
## floor, under the door frames, same person for the same seed, blinking and talking.
var bad := 0
func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)

func one(sd: int, staff: bool) -> Node3D:
	seed(sd)
	var c := Node3D.new()
	c.set_script(load("res://scripts/world/walker.gd"))
	add_child(c)
	c.set_process(false)
	c.build_person(Color.from_hsv(randf(), randf(), randf()), Color.from_hsv(randf(), randf(), randf()),
		Color("ffdbac").lerp(Color("6b4226"), randf()), Color.from_hsv(randf() * 0.12, randf(), randf()), staff)
	return c

func size_of(c: Node3D) -> Array:
	var n := 0
	var box := AABB()
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			ok(false, "an empty piece")
			continue
		var b: AABB = mi.global_transform * mi.mesh.get_aabb()
		box = b if n == 0 else box.merge(b)
		n += 1
		ok(mi.material_override == ToonPerson.paint(), "a piece without the cartoon paint")
		ok(b.is_finite(), "broken shape")
	return [n, box]

func _ready() -> void:
	var tallest := 0.0
	for i in range(240):
		var c := one(i, i % 4 == 0)
		var q := size_of(c)
		var b: AABB = q[1]
		ok(q[0] == 13, "%d pieces in person %d" % [q[0], i])
		ok(c.legs.size() == 2 and c.knees.size() == 2 and c.arms.size() == 2 and c.elbows.size() == 2 and c.holds.size() == 2, "joints")
		ok(absf(b.position.y) < 0.05, "feet at %.3f, person %d" % [b.position.y, i])
		ok(b.end.y > 1.6 and b.end.y < 2.36, "%.2f m tall, person %d" % [b.end.y, i])
		ok(b.size.x < 0.95 and b.size.z < 0.75, "size %s, person %d" % [b.size, i])
		ok(c.bubble.position.y > c.tall, "words in the hair")
		tallest = maxf(tallest, b.end.y)
		c.free()
	var a := size_of(one(77, false))
	ok(str(a) == str(size_of(one(77, false))), "same seed, other person")
	var w := one(5, false)
	var shut := 0
	var open := 0
	w.say("Hello there, any guppies?", 4.0)
	for k in range(1200):
		w._animate(k % 400 < 200, 1.0 / 60.0)
		shut += int(w.lids.visible)
		open += int(w.talk.visible)
	ok(shut > 10 and shut < 150, "eyes shut %d frames of 1200" % shut)
	ok(open > 20 and open < 130, "mouth open %d frames" % open)
	ok(not w.talk.visible, "still talking")
	print("tallest %.2f" % tallest)
	print("TOON OK" if bad == 0 else "TOON FAIL %d" % bad)
	get_tree().quit(1 if bad else 0)
