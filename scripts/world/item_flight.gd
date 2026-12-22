class_name ItemFlight
extends Node3D
## One product on its way through the air: out of an open box, over to its place on a shelf (or back).

const TIME := 0.34
var from: Transform3D
var lift_a: Vector3          # way out of where it stands (up and out of the box, or off the shelf)
var lift_b: Vector3          # and the way in at the other end
var to: Callable             # () -> Transform3D, asked every frame: the box in your hands moves
var done: Callable
var t := 0.0

static func send(main: Node, pid: String, p_from: Transform3D, a: Vector3, p_to: Callable, b: Vector3, p_done: Callable, wait := 0.0) -> ItemFlight:
	var f := ItemFlight.new()
	f.from = p_from
	f.lift_a = a
	f.to = p_to
	f.lift_b = b
	f.done = p_done
	f.t = -wait / TIME
	f.visible = wait <= 0.0
	main.add_child(f)
	f.top_level = true
	f.global_transform = p_from
	for d in Shelf.item_parts(pid):
		var mi := MeshInstance3D.new()
		mi.mesh = d[0]
		mi.material_override = d[1]
		mi.transform = d[3]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.add_child(mi)
	return f

func _process(delta: float) -> void:
	t += delta / TIME
	if t < 0.0:
		return
	visible = true
	if t >= 1.0:
		set_process(false)
		if done.is_valid():
			done.call()
		queue_free()
		return
	var goal: Transform3D = to.call()
	var e := t * t * (3.0 - 2.0 * t)
	var p0 := from.origin
	var p3 := goal.origin
	var way := p0.bezier_interpolate(p0 + lift_a, p3 + lift_b, p3, e)
	global_transform = from.interpolate_with(goal, e)
	global_position = way
