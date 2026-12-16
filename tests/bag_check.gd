extends Node
## Headless check: fish inside a customer's fish bag move around.
func _ready() -> void:
	var bag = ItemVis.fish_bag("guppy", 3)
	add_child(bag)
	var f: Node3D = bag.swimmers[0].node
	var p0 := f.position
	for i in range(30):
		await get_tree().process_frame
	var moved := f.position.distance_to(p0)
	var inside := Vector2(f.position.x, f.position.z).length() < 0.06
	print("moved %.3f inside %s" % [moved, inside])
	print("BAG OK" if moved > 0.002 and inside else "BAG FAIL")
	get_tree().quit()
