extends Node3D
## Delivery truck: drives to the loading dock, unloads, drives away.

signal unloaded

var stop_x := 4.5
var state := "arriving"
var t := 0.0
var speed := 9.0
var wheels := []

func setup(z: float, p_stop_x: float) -> void:
	stop_x = p_stop_x
	position = Vector3(-45, 0, z)
	rotation.y = -PI * 0.5   # faces +X
	var body_col := Color(0.95, 0.95, 0.95)
	Mk.box(self, Vector3(2.3, 2.4, 4.6), body_col, Vector3(0, 1.75, 1.0))
	Mk.box(self, Vector3(2.32, 0.5, 4.62), Color(0.1, 0.55, 0.8), Vector3(0, 2.2, 1.0))
	Mk.box(self, Vector3(2.2, 1.6, 1.6), Color(0.1, 0.55, 0.8), Vector3(0, 1.35, -2.1))
	Mk.box(self, Vector3(2.0, 0.7, 0.05), Color(0.15, 0.2, 0.25), Vector3(0, 1.75, -2.91))
	Mk.box(self, Vector3(2.4, 0.3, 6.4), Color(0.15, 0.15, 0.15), Vector3(0, 0.55, 0.1))
	for z2 in [-2.0, 2.2]:
		for x in [-1.1, 1.1]:
			var w := Mk.cyl(self, 0.42, 0.42, 0.3, Color(0.08, 0.08, 0.08), Vector3(x, 0.42, z2), 14)
			w.rotation.z = PI * 0.5
			wheels.append(w)
	var l := Mk.label(self, "FINS EXPRESS", 120, Vector3(1.17, 1.9, 1.0), Color(0.1, 0.4, 0.7))
	l.rotation.y = PI * 0.5
	var l2 := Mk.label(self, "FINS EXPRESS", 120, Vector3(-1.17, 1.9, 1.0), Color(0.1, 0.4, 0.7))
	l2.rotation.y = -PI * 0.5
	for x in [-0.7, 0.7]:
		Mk.box(self, Vector3(0.3, 0.15, 0.05), Color(1, 1, 0.8), Vector3(x, 0.95, -2.92)).material_override = \
			Mk.mat(Color(1, 1, 0.8), 0.5, 0.0, 3.0)

func _process(delta: float) -> void:
	match state:
		"arriving":
			var d := stop_x - position.x
			var v := clampf(d * 0.8, 1.0, speed)
			position.x = move_toward(position.x, stop_x, v * delta)
			_spin(v * delta)
			if absf(position.x - stop_x) < 0.01:
				state = "unloading"
				t = 1.5
		"unloading":
			t -= delta
			if t <= 0.0:
				emit_signal("unloaded")
				state = "leaving"
				t = 0.0
		"leaving":
			t = minf(t + delta * 4.0, speed)
			position.x += t * delta
			_spin(t * delta)
			if position.x > 80.0:
				queue_free()

func _spin(dist: float) -> void:
	for w in wheels:
		w.rotate_object_local(Vector3.UP, dist / 0.42)
