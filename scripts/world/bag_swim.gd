extends Node3D
## Animates the little fish inside a fish bag: they circle around, dart, bob and wiggle.

var swimmers := []   # [{node, ang, spd, r, y, ph, crawl}]
var t := 0.0

func add_swimmer(n: Node3D, ang: float, y: float, crawl: bool) -> void:
	swimmers.append({"node": n, "ang": ang, "spd": randf_range(0.8, 1.6) * (0.25 if crawl else 1.0) * (1.0 if randf() < 0.5 else -1.0),
		"r": randf_range(0.018, 0.032), "y": y, "ph": randf() * TAU, "crawl": crawl, "dart": 0.0})

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	t += delta
	for s in swimmers:
		var n: Node3D = s.node
		if not is_instance_valid(n):
			continue
		# now and then a fish darts the other way
		if not s.crawl and randf() < delta * 0.25:
			s.spd = -s.spd * randf_range(0.9, 1.4)
			s.spd = clampf(s.spd, -2.2, 2.2)
			s.dart = 0.4
		s.dart = maxf(0.0, s.dart - delta)
		var sp: float = s.spd * (2.2 if s.dart > 0.0 else 1.0)
		s.ang += sp * delta
		var r: float = s.r + sin(t * 0.7 + s.ph) * 0.006
		var y: float = s.y if s.crawl else s.y + sin(t * 1.3 + s.ph) * 0.015
		n.position = Vector3(cos(s.ang) * r, y, sin(s.ang) * r)
		# face along the direction of travel, with a tail wiggle
		var heading: float = -s.ang + (PI if sp > 0.0 else 0.0)
		s["beat"] = float(s.get("beat", s.ph)) + delta * (13.0 if s.dart > 0.0 else 7.0)
		var wig: float = 0.0 if s.crawl else sin(s.beat) * 0.12
		n.rotation = Vector3(0, heading + wig, 0)
