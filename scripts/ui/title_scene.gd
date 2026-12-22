extends Node3D
## The aquarium behind the main menu: a real, planted tank in a dark room, with the camera drifting along the glass.

const FAR_DOWN := Vector3(0, -40, 0)       # well away from where the store gets built
var main
var tank
var cam: Camera3D
var t := 0.0

func setup(p_main) -> void:
	main = p_main
	position = FAR_DOWN
	Game.power_out = false
	main.lights_on = true
	main.sun.visible = false
	var room := Mk.box(self, Vector3(9, 6, 7), Mk.mat(Color(0.05, 0.13, 0.15), 1.0), Vector3(0, 1.2, 1.5))
	(room.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_FRONT
	var td: Dictionary = Game.showpiece_tank()
	td.dirt = 0.0
	td.light = 1
	for sp in ["angelfish", "angelfish", "dwarf_gourami", "dwarf_gourami", "cherry_barb", "cherry_barb", "cherry_barb"]:
		if Data.FISH.has(sp):
			td.fish.append(Game.new_fish(sp))
	for f in td.fish:
		f.hunger = 0.0
	tank = Node3D.new()
	tank.set_script(preload("res://scripts/world/tank.gd"))
	add_child(tank)
	tank.setup(main, {"uid": -1, "type": "tank_125", "slot": "", "tank": td})
	for l in tank.find_children("*", "Label3D", true, false):
		l.visible = false
	# soft light from the camera's side, so the fish and plants facing us aren't in the shade of the hood
	for q in [[Vector3(-0.9, 1.75, 1.5), Color(1.0, 0.93, 0.8), 1.5], [Vector3(1.1, 1.7, 1.4), Color(0.75, 0.95, 1.0), 1.4]]:
		var l := OmniLight3D.new()
		l.position = q[0]
		l.light_color = q[1]
		l.light_energy = q[2]
		l.omni_range = 3.6
		l.light_specular = 0.0
		l.shadow_enabled = false
		add_child(l)
	cam = Camera3D.new()
	cam.fov = 46
	cam.near = 0.03
	add_child(cam)
	cam.make_current()
	_process(0.0)

func _process(delta: float) -> void:
	t += delta
	var mid: Vector3 = tank.water_root.position + Vector3(0, tank.water_h * 0.5, 0)
	# the menu covers the left, so the tank sits a little to the right of the middle
	cam.position = mid + Vector3(-0.17 + sin(t * 0.07) * 0.3, 0.03 + sin(t * 0.11) * 0.04, 1.02 + cos(t * 0.09) * 0.06)
	cam.look_at(global_position + mid + Vector3(-0.2 + sin(t * 0.07) * 0.2, 0.0, -0.1))

func leave() -> void:
	main.sun.visible = true
	queue_free()
