class_name Recycling
extends Node3D
## The cardboard bin in the back room, and the flattened cartons on their way to it. The stocker does the
## carrying: it never becomes a chore for the player.

const W := 0.86
const D := 0.66
const H := 0.92
const MAX_LOOSE := 10         # flat cartons lying about; more than that just fold away
var main
var loose := []               # flat cartons on the floor of the shop
var pile: Node3D
var in_bin := 0

static var _flat_mesh: Node3D

func setup(p_main) -> void:
	main = p_main
	var g := Pen.new()
	var teal := Color(0.08, 0.36, 0.38)
	var rim := Color(0.05, 0.25, 0.27)
	for sx in [-1.0, 1.0]:
		g.box(Vector3(0.03, H - 0.12, D), Vector3(sx * (W * 0.5 - 0.015), 0.12 + (H - 0.12) * 0.5, 0), teal, 0.008)
		g.box(Vector3(0.05, 0.05, D + 0.03), Vector3(sx * (W * 0.5 - 0.01), H, 0), rim, 0.016)
	for sz in [-1.0, 1.0]:
		g.box(Vector3(W - 0.06, H - 0.12, 0.03), Vector3(0, 0.12 + (H - 0.12) * 0.5, sz * (D * 0.5 - 0.015)), teal, 0.008)
		g.box(Vector3(W + 0.03, 0.05, 0.05), Vector3(0, H, sz * (D * 0.5 - 0.01)), rim, 0.016)
	g.box(Vector3(W - 0.05, 0.03, D - 0.05), Vector3(0, 0.135, 0), rim)
	g.commit(self, Surf.textured(Pen.mat(0.55)))
	var w := Pen.new()
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			w.at = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(sx * (W * 0.5 - 0.1) + 0.018, 0.055, sz * (D * 0.5 - 0.1)))
			w.lathe([[0.0, 0.0], [0.05, 0.0], [0.055, 0.008], [0.055, 0.028], [0.05, 0.036], [0.0, 0.036]], Color(0.07, 0.07, 0.08), 16)
	w.commit(self, Surf.textured(Pen.mat(0.7)))
	var t := Mk.label(self, "CARDBOARD", 44, Vector3(0, 0.6, D * 0.5 + 0.003), Color(0.98, 0.9, 0.72))
	t.outline_size = 0
	t.pixel_size = 0.0022
	_arrows(Vector3(0, 0.4, D * 0.5 + 0.002))
	pile = Node3D.new()
	add_child(pile)
	Mk.collider(self, Vector3(W, H, D), Vector3(0, H * 0.5, 0))

## Three chasing arrows.
func _arrows(at: Vector3) -> void:
	var g := Pen.new()
	var c := Color(0.98, 0.9, 0.72)
	for k in range(3):
		g.at = Transform3D(Basis(Vector3.BACK, TAU * k / 3.0), at)
		g.box(Vector3(0.1, 0.026, 0.002), Vector3(-0.012, 0.062, 0), c)
		var a := Vector3(0.035, 0.092, 0.001)
		var b := Vector3(0.035, 0.032, 0.001)
		var tip := Vector3(0.078, 0.062, 0.001)
		g.tri([a, Vector3.BACK], [b, Vector3.BACK], [tip, Vector3.BACK], c)
	g.commit(self, Surf.textured(Pen.mat(0.55)))

## A carton folded flat, flaps out.
static func flat_carton() -> Node3D:
	if _flat_mesh == null:
		_flat_mesh = Node3D.new()
		var g := Pen.new()
		var c := Color(0.68, 0.5, 0.31)
		g.box(Vector3(0.45, 0.012, 0.35), Vector3.ZERO, c, 0.003)
		for sz in [-1.0, 1.0]:
			g.box(Vector3(0.44, 0.006, 0.15), Vector3(0, 0.0, sz * 0.253), c.lightened(0.07), 0.002)
		for sx in [-1.0, 1.0]:
			g.box(Vector3(0.14, 0.006, 0.33), Vector3(sx * 0.298, -0.001, 0), c.darkened(0.06), 0.002)
		g.box(Vector3(0.452, 0.0015, 0.05), Vector3(0, 0.0068, 0), Color(0.78, 0.64, 0.42))
		g.commit(_flat_mesh, Pen.mat(0.9))
	return _flat_mesh.duplicate()

func _exit_tree() -> void:
	if _flat_mesh != null:
		_flat_mesh.free()
		_flat_mesh = null

## Is there anybody to pick cartons up?
func wanted() -> bool:
	loose = loose.filter(func(f): return is_instance_valid(f))
	return Game.staff_count("stocker") > 0 and loose.size() < MAX_LOOSE

func lay_down(pos: Vector3, from: Transform3D) -> void:
	var f := flat_carton()
	main.add_child(f)
	f.global_transform = from.orthonormalized()
	loose.append(f)
	var goal := Vector3(pos.x, 0.05 + 0.013 * (loose.size() % MAX_LOOSE), pos.z)
	var tw := f.create_tween().set_parallel()
	tw.tween_property(f, "position", goal, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(f, "quaternion", Quaternion(Vector3.UP, randf() * TAU), 0.3)
	tw.chain().tween_callback(func(): Sfx.play_3d("place", goal, -12.0, 0.7))

## The nearest carton nobody is after yet.
func next_loose(from: Vector3):
	var best = null
	for f in loose:
		if is_instance_valid(f) and not f.has_meta("claimed") and (best == null or from.distance_to(f.global_position) < from.distance_to(best.global_position)):
			best = f
	return best

func drop_point() -> Vector3:
	return global_position + Vector3(0, 0, D * 0.5 + 0.5)

## Into the bin with it.
func toss(f: Node3D) -> void:
	f.reparent(pile)
	in_bin += 1
	var n := mini(in_bin, 14)
	var end := Transform3D(Basis(Vector3.UP, PI * 0.5 * (n % 2) + randf_range(-0.12, 0.12)) * Basis(Vector3.RIGHT, randf_range(-0.12, 0.12)), Vector3(randf_range(-0.05, 0.05), 0.17 + n * 0.045, randf_range(-0.03, 0.03)))
	end.basis = end.basis.scaled(Vector3(0.8, 1.0, 0.8))
	var start := f.transform
	var tw := f.create_tween()
	tw.tween_method(func(k: float):
		var x := start.interpolate_with(end, k)
		x.origin.y += sin(k * PI) * 0.35
		f.transform = x, 0.0, 1.0, 0.4)
	tw.tween_callback(func():
		Sfx.play_3d("carton", global_position + Vector3(0, 0.6, 0), -12.0, 0.9)
		if pile.get_child_count() > 14:
			pile.get_child(0).queue_free())

## Overnight the bin gets emptied and the floor swept.
func empty() -> void:
	in_bin = 0
	for c in pile.get_children():
		c.queue_free()
	for f in loose:
		if is_instance_valid(f):
			f.queue_free()
	loose.clear()
