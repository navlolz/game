extends Node3D
## Delivery truck: drives to the loading dock, unloads, drives away.

signal unloaded

var stop_x := 4.5
var state := "arriving"
var t := 0.0
var speed := 9.0
var wheels := []
var parts := {}
var blink := 0.0

func setup(z: float, p_stop_x: float) -> void:
	stop_x = p_stop_x
	position = Vector3(-45, 0, z)
	rotation.y = -PI * 0.5   # faces +X
	parts = TruckBuild.build(self)
	wheels = parts.wheels

func _process(delta: float) -> void:
	# brake lights while slowing down, hazard flashers at the dock
	var slowing := state == "unloading" or (state == "arriving" and stop_x - position.x < speed / 0.8)
	parts.brake.emission_energy_multiplier = 3.0 if slowing else 0.4
	blink = fmod(blink + delta, 0.8)
	parts.amber.emission_energy_multiplier = 3.0 if slowing and blink < 0.4 else 0.15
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
		w.rotation.x += dist / TruckBuild.WHEEL_R
