extends SceneTree
## Writes the game catalog (scripts/autoload/data.gd) to JSON for the Unreal Engine 5 version, so both
## versions share the same fish, products, fixtures, upgrades and prices.
##   godot --headless --path . --script res://tools/export_catalog.gd
## Output: unreal/FishStore/Content/Data/catalog.json

const OUT := "res://unreal/FishStore/Content/Data/catalog.json"

func _ser(v):
	if v is Color:
		return "#" + v.to_html(false)
	if v is Vector3:
		return [v.x, v.y, v.z]
	if v is Dictionary:
		var d := {}
		for k in v:
			d[str(k)] = _ser(v[k])
		return d
	if v is Array:
		var a := []
		for x in v:
			a.append(_ser(x))
		return a
	return v

func _init() -> void:
	var data = load("res://scripts/autoload/data.gd").new()
	var out := {
		"licenses": data.LICENSES, "products": data.PRODUCTS, "categories": data.CATEGORIES,
		"fish": data.FISH, "plants": data.PLANTS, "decor": data.DECOR, "fixtures": data.FIXTURES,
		"upgrades": data.UPGRADES, "expansions": data.EXPANSIONS, "staff": data.STAFF,
		"staff_names": data.STAFF_NAMES, "substrate_colors": data.SUBSTRATE_COLORS,
		"light_tiers": data.LIGHT_TIERS, "reef_lights": data.REEF_LIGHTS, "achievements": data.ACHIEVEMENTS,
		"breed": data.BREED, "wall_paints": data.WALL_PAINTS, "trims": data.TRIMS, "floors": data.FLOORS,
		"posters": data.POSTERS,
	}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(_ser(out), "\t", false))
	f.close()
	print("catalog written: %d products, %d fish, %d plants, %d decor" % [data.PRODUCTS.size(),
		data.FISH.size(), data.PLANTS.size(), data.DECOR.size()])
	data.free()
	quit()
