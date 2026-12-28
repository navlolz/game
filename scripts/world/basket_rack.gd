extends Node3D
## The stack of shopping baskets just inside the door. Shoppers take the top one on the way in and drop it back
## on the way out. How high the stack stands is simply how many aren't in somebody's hand.

const BASKETS := 12
const NEST := 0.034                       # how much each basket adds to the stack
const BASE := 0.13
const STAND := Vector3(0.62, 0, -0.12)    # where a shopper stands, on the door side
var main
var stack := []

func setup(m) -> void:
	main = m
	var steel := Mk.mat(Color(0.62, 0.64, 0.67), 0.35, 0.6)
	var dark := Mk.mat(Color(0.1, 0.1, 0.11), 0.7)
	var board := Mk.mat(Color(0.8, 0.1, 0.12), 0.45)
	# a low trolley on four castors, with a back frame that keeps the stack straight and carries the sign
	for x in [-0.15, 0.15]:
		for z in [-0.2, 0.2]:
			Mk.cyl(self, 0.022, 0.022, 0.018, dark, Vector3(x, 0.022, z), 12).rotation.x = PI * 0.5
			Mk.cyl(self, 0.009, 0.009, 0.07, steel, Vector3(x, 0.072, z), 8)
	for x in [-0.15, 0.15]:
		_rod(Vector3(x, 0.108, -0.21), Vector3(x, 0.108, 0.21), 0.011, steel)
	for k in range(7):
		_rod(Vector3(-0.15, 0.119, -0.18 + k * 0.06), Vector3(0.15, 0.119, -0.18 + k * 0.06), 0.005, steel)
	for z in [-0.215, 0.215]:
		_rod(Vector3(-0.19, 0.1, z), Vector3(-0.19, 1.16, z), 0.011, steel)
		_rod(Vector3(-0.19, 0.108, z), Vector3(-0.15, 0.108, z), 0.009, steel)
	for y in [0.4, 0.68, 0.96]:
		_rod(Vector3(-0.19, y, -0.215), Vector3(-0.19, y, 0.215), 0.007, steel)
	Mk.box(self, Vector3(0.02, 0.24, 0.47), board, Vector3(-0.19, 1.17, 0))
	Mk.box(self, Vector3(0.014, 0.21, 0.44), Color(0.97, 0.93, 0.82), Vector3(-0.185, 1.17, 0))
	for l in [["BASKETS", 60, 1.2, Color(0.8, 0.1, 0.12)], ["Grab one & go fish!", 26, 1.115, Color(0.1, 0.3, 0.45)]]:
		var t := Mk.label(self, l[0], l[1], Vector3(-0.176, l[2], 0), l[3])
		t.pixel_size = 0.0013
		t.outline_size = 0
		t.rotation.y = PI * 0.5
	StaticBatch.fuse(self)
	Surf.dress(self)
	for i in range(BASKETS):
		var b := ItemVis.basket(true)
		b.rotation.y = PI * 0.5 + (0.03 if i % 2 == 0 else -0.025)
		b.position = Vector3(0.0, BASE + i * NEST, 0.0)
		add_child(b)
		stack.append(b)
	Mk.collider(self, Vector3(0.44, 1.2, 0.5), Vector3(-0.02, 0.6, 0))

func _rod(a: Vector3, b: Vector3, r: float, m: Material) -> void:
	var c := Mk.cyl(self, r, r, a.distance_to(b), m, (a + b) * 0.5, 8)
	c.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))

func stand_point() -> Vector3:
	return to_global(STAND)

func left() -> int:
	var out := 0
	for c in main.customers:
		if is_instance_valid(c) and c.has_basket and not c.is_queued_for_deletion():
			out += 1
	return maxi(0, BASKETS - out)

func top() -> Vector3:
	return to_global(Vector3(0, BASE + maxi(0, left() - 1) * NEST + 0.15, 0))

func refresh() -> void:
	var n := left()
	for i in range(stack.size()):
		stack[i].visible = i < n
