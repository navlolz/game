class_name RepairBuild
## The things people bring in for repair, part by part. Every part is modelled round its own middle; `home` is where that
## middle sits when it is put together (y = 0 is the bench). The list runs in the order the parts come off; the last one
## is the body, which stays where it is.

const PART := preload("res://shaders/repair_part.gdshader")
const GLASS := preload("res://shaders/repair_glass.gdshader")

## name, item it is sold as (what the customer carries home), base pay, what can be wrong: [part, complaint, spare part]
const GEAR := {
	"hob": {"name": "hang-on-back filter", "item": "filter_hob", "pay": 40.0, "day": 3, "faults": [
		["impeller", "My filter hums, but no water comes out.", "repair_kit"],
		["media", "The water comes out of my filter browner than it goes in.", "filter_media"],
		["", "My filter still runs, but it hasn't been cleaned in three years.", ""]]},
	"pump": {"name": "air pump", "item": "air_pump", "pay": 34.0, "day": 3, "faults": [
		["diaphragm", "My air pump buzzes like an angry bee and makes no bubbles.", "repair_kit"],
		["stone", "My air pump makes one sad bubble a minute.", "air_stone"],
		["", "My cat knocked the air pump into the pond.", ""]]},
	"heater": {"name": "heater", "item": "heater_150", "pay": 32.0, "day": 3, "faults": [
		["core", "My aquarium heater stays ice cold.", "repair_kit"],
		["", "You can't see the glass of my heater any more, it's all limescale.", ""]]},
	"canister": {"name": "canister filter", "item": "filter_canister", "pay": 60.0, "day": 5, "faults": [
		["impeller", "My canister filter rattles and nothing comes out.", "repair_kit"],
		["media", "My canister filter smells like a swamp.", "filter_media"],
		["", "I found this canister filter at a flea market. Can you get it going?", ""]]},
	"tank": {"name": "old aquarium", "item": "kit_10", "pay": 60.0, "day": 6, "faults": [
		["lamp", "This was my grandpa's aquarium. The light is dead. Can you save it?", "led_basic"],
		["", "This aquarium sat in a shed for 20 years. Can it be saved?", ""]]},
}
## The old aquariums come in sizes; the bigger ones bring in more, once people know you.
const TANKS := [
	{"name": "7 gallon aquarium", "size": Vector3(0.42, 0.26, 0.24), "item": "kit_10", "pay": 60.0, "day": 6},
	{"name": "20 gallon aquarium", "size": Vector3(0.76, 0.31, 0.31), "item": "kit_29", "pay": 72.0, "day": 10},
	{"name": "29 gallon aquarium", "size": Vector3(0.76, 0.46, 0.31), "item": "kit_29", "pay": 86.0, "day": 13}]
## colours of the dirt, dark and light, and which kind it is for the shader
const DIRT := {"brown": [Color(0.155, 0.125, 0.03), Color(0.37, 0.305, 0.1), 0.0], "green": [Color(0.13, 0.23, 0.05), Color(0.36, 0.43, 0.13), 1.0],
	"lime": [Color(0.72, 0.73, 0.71), Color(0.90, 0.885, 0.84), 2.0], "dust": [Color(0.27, 0.245, 0.165), Color(0.50, 0.475, 0.36), 3.0]}

## what a thing is made of, kept in the alpha of its colour (repair_dirt.gdshaderinc draws it)
const RUBBER := 0.9
const METAL := 0.8
const COPPER := 0.7
const FOAM := 0.6
const FLOSS := 0.5
const WOOD := 0.4
const CERAMIC := 0.35
const STONE := 0.3
const STEEL := Color(0.72, 0.74, 0.76, METAL)
const DARK := Color(0.1, 0.11, 0.125)

## What a repair job is about, with the size it has.
static func of(j: Dictionary) -> Dictionary:
	var g: Dictionary = GEAR[j.gear]
	return g.merged(TANKS[int(j.get("size", 0))], true) if j.gear == "tank" else g

static func big(j: Dictionary) -> bool:
	return j.gear == "tank" and int(j.get("size", 0)) > 0

static func parts(gear: String, size := 0) -> Array:
	match gear:
		"hob": return [
			{"id": "lid", "name": "Lid", "home": Vector3(-0.0325, 0.198, 0), "dirt": "green"},
			{"id": "tube", "name": "Intake tube", "home": Vector3(0.082, 0.118, 0.0355), "dirt": "green", "lay": Vector3(90, 0, 0)},
			{"id": "media", "name": "Filter cartridge", "home": Vector3(-0.03, 0.105, 0.02), "dirt": "brown", "lay": Vector3(90, 0, 0)},
			{"id": "impeller", "name": "Impeller", "home": Vector3(0.082, 0.05, -0.012), "dirt": "brown", "lay": Vector3(0, 0, 90)},
			{"id": "body", "name": "Housing", "home": Vector3(0, 0.095, 0), "dirt": "green"}]
		"canister": return [
			{"id": "head", "name": "Pump head", "home": Vector3(0, 0.221, 0), "dirt": "brown", "lay": Vector3(180, 0, 0), "clamps": true},
			{"id": "impeller", "name": "Impeller", "home": Vector3(0, 0.196, 0), "turn": Vector3(180, 0, 0), "in": "head", "dirt": "brown", "lay": Vector3(0, 0, 90)},
			{"id": "media", "name": "Filter sponge", "home": Vector3(0, 0.143, 0), "dirt": "brown"},
			{"id": "basket", "name": "Media basket", "home": Vector3(0, 0.068, 0), "dirt": "green"},
			{"id": "body", "name": "Canister", "home": Vector3(0, 0.1, 0), "dirt": "green"}]
		"pump": return [
			{"id": "stone", "name": "Air stone and hose", "home": Vector3(0.15, 0.02, 0.0), "dirt": "green"},
			{"id": "cover", "name": "Cover", "home": Vector3(0, 0.055, 0), "dirt": "dust", "screws": [Vector3(-0.055, 0.0785, 0.033), Vector3(0.055, 0.0785, 0.033), Vector3(-0.055, 0.0785, -0.033), Vector3(0.055, 0.0785, -0.033)]},
			{"id": "diaphragm", "name": "Diaphragm", "home": Vector3(0.03, 0.052, 0), "dirt": "brown"},
			{"id": "body", "name": "Base", "home": Vector3(0, 0.02, 0), "dirt": "brown"}]
		"heater": return [
			{"id": "guard", "name": "Heat guard", "home": Vector3(0.0, 0.034, 0), "dirt": "green"},
			{"id": "clip", "name": "Suction cup holder", "home": Vector3(-0.115, 0.034, 0), "dirt": "green"},
			{"id": "core", "name": "Heating element", "home": Vector3(-0.022, 0.034, 0), "dirt": "brown"},
			{"id": "body", "name": "Glass tube", "home": Vector3(0.0, 0.034, 0), "dirt": "lime", "glass": true}]
		"tank":
			var s: Vector3 = TANKS[size].size
			var wide := size > 0
			var out := [
			{"id": "hood", "name": "Hood", "home": Vector3(0, s.y + 0.027, 0), "dirt": "dust", "slot": Vector3(0.58, 0, -0.17) if wide else Vector3(0.34, 0, -0.17)},
			{"id": "lamp", "name": "Lamp and reflector", "home": Vector3(0, s.y + 0.01, 0), "dirt": "dust", "slot": Vector3(0.58, 0, 0.05) if wide else Vector3(0.34, 0, 0.04)},
			{"id": "ornament", "name": "Castle", "home": Vector3(-0.06, 0.0775, 0), "dirt": "green", "slot": Vector3(0.5, 0, 0.2) if wide else Vector3(0.28, 0, 0.2)},
			{"id": "body", "name": "Aquarium", "home": Vector3(0, s.y * 0.5, 0), "dirt": "lime", "glass": true}]
			for d in out:
				d["size"] = s
			return out
	return []

static func _ring(n: int, r: float, y: float) -> Array:
	var out := []
	for k in range(n):
		var a := TAU * (k + 0.5) / n
		out.append(Vector3(sin(a) * r, y, cos(a) * r))
	return out

## One part as a mesh node with its own dirt material.
static func part(gear: String, d: Dictionary, broken: bool) -> MeshInstance3D:
	var g := Pen.new()
	var tk: Vector3 = d.get("size", Vector3.ONE)       # of the aquarium it belongs to
	match gear + "_" + d.id:
		"hob_lid":
			var c := Color(0.2, 0.23, 0.27)
			g.box(Vector3(0.158, 0.01, 0.124), Vector3(0, 0, 0), c, 0.003)
			g.box(Vector3(0.146, 0.008, 0.106), Vector3(0, -0.0085, 0), c.darkened(0.25), 0.002)
			for k in range(7):
				g.box(Vector3(0.004, 0.003, 0.09), Vector3(-0.054 + k * 0.018, 0.006, 0), c.lightened(0.12), 0.001)
			g.box(Vector3(0.05, 0.008, 0.012), Vector3(0, 0.004, 0.066), c.lightened(0.08), 0.003)
		"hob_tube":
			var c := Color(0.24, 0.27, 0.31)
			g.tube([Vector3(0, 0.02, -0.0475), Vector3(0, 0.088, -0.0475), Vector3(0, 0.098, -0.043), Vector3(0, 0.103, -0.032), Vector3(0, 0.103, 0.032), Vector3(0, 0.098, 0.043), Vector3(0, 0.088, 0.0475), Vector3(0, -0.055, 0.0475)], 0.0095, c, 16)
			g.at = Transform3D(Basis.IDENTITY, Vector3(0, -0.116, 0.0475))
			g.lathe([[0, 0], [0.013, 0.002], [0.0155, 0.008], [0.0155, 0.058], [0.0105, 0.066], [0.0105, 0.075]], c.darkened(0.35), 28, 1.0, 14, 0.0028)
		"hob_media", "canister_media":
			var worn := Color(0.36, 0.27, 0.15)
			worn.a = FLOSS if gear == "hob" else FOAM
			var pad := worn if broken else Color(0.86, 0.92, 0.97, FLOSS)
			if gear == "hob":
				var fr := Color(0.16, 0.42, 0.66)
				for s in [-1.0, 1.0]:
					g.box(Vector3(0.008, 0.15, 0.014), Vector3(s * 0.066, 0, 0), fr, 0.002)
					g.box(Vector3(0.14, 0.008, 0.014), Vector3(0, s * 0.071, 0), fr, 0.002)
				g.box(Vector3(0.005, 0.14, 0.012), Vector3.ZERO, fr, 0.001)
				for sx in [-1.0, 1.0]:
					for k in range(9):      # soft quilted floss
						g.rock(Vector3(0.033, 0.0095, 0.0066), Vector3(sx * 0.032, -0.06 + k * 0.015, 0), pad.darkened(0.05 * (k % 2)), k + sx, 0.12, 10)
				if broken:
					g.rock(Vector3(0.02, 0.026, 0.0085), Vector3(0.03, -0.02, 0), Color(0.07, 0.05, 0.03), 3.0, 0.5, 12)
					g.rock(Vector3(0.016, 0.014, 0.0082), Vector3(-0.034, 0.035, 0), Color(0.09, 0.06, 0.03), 7.0, 0.5, 12)
			else:
				var blue := worn if broken else Color(0.16, 0.45, 0.78, FOAM)
				g.lathe([[0.017, -0.021], [0.063, -0.021], [0.067, -0.017], [0.067, 0.017], [0.063, 0.021], [0.017, 0.021], [0.017, -0.021]], blue, 40, 1.0, 20, 0.0016)
				if broken:
					for k in range(5):
						g.rock(Vector3(0.016, 0.0036, 0.012), Vector3(sin(k * 1.3) * 0.042, 0.021, cos(k * 1.3) * 0.042), Color(0.06, 0.045, 0.03), k * 2.0, 0.5, 12)
		"hob_impeller", "canister_impeller":
			g.lathe([[0, -0.028], [0.0025, -0.028], [0.0025, -0.024], [0.0115, -0.024], [0.0125, -0.022], [0.0125, 0.002], [0.0115, 0.004], [0.004, 0.004], [0.004, 0.026], [0.0022, 0.026], [0.0022, 0.03], [0, 0.03]], Color(0.2, 0.21, 0.24), 28,
				1.0, 0, 0.0, [STEEL, STEEL, DARK, DARK, Color(0.24, 0.25, 0.28), DARK, DARK, Color(0.9, 0.42, 0.1), Color(0.9, 0.42, 0.1), STEEL, STEEL])
			for k in range(6):
				if broken and k in [1, 2, 4]:
					if k == 2:      # a stump of the blade
						g.box(Vector3(0.0055, 0.011, 0.0022), Vector3(0.0062, 0.013, 0), Color(0.95, 0.5, 0.15), 0.0004, Basis.IDENTITY)
					continue
				g.at = Transform3D(Basis(Vector3.UP, TAU * k / 6.0), Vector3.ZERO)
				g.box(Vector3(0.0125, 0.017, 0.0022), Vector3(0.0096, 0.015, 0), Color(0.95, 0.46, 0.12), 0.0006)
		"hob_body":
			var c := Color(0.15, 0.18, 0.22)
			_tray(g, Vector3(0.22, 0.19, 0.12), 0.005, c)
			g.box(Vector3(0.004, 0.15, 0.108), Vector3(0.052, -0.018, 0), c.lightened(0.06))                 # wall of the pump chamber
			g.box(Vector3(0.156, 0.012, 0.03), Vector3(-0.0325, 0.074, 0.073), c.lightened(0.05), 0.003)      # the lip the water runs over
			for s in [-1.0, 1.0]:
				g.box(Vector3(0.005, 0.026, 0.03), Vector3(-0.0325 + s * 0.078, 0.084, 0.073), c.lightened(0.05), 0.002)
			# the sealed motor sits low on the back of the pump side
			g.at = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.082, -0.06, -0.058))
			g.lathe([[0.024, 0], [0.024, 0.016], [0.0215, 0.0185], [0, 0.0185]], c.darkened(0.3), 32, 1.0, 16, 0.0009)
			g.at = Transform3D(Basis.IDENTITY, Vector3(0.082, -0.088, -0.012))
			g.lathe([[0.022, 0], [0.022, 0.03], [0.0165, 0.03], [0.0165, 0.004], [0, 0.004]], c.lightened(0.1), 24)
			g.at = Transform3D.IDENTITY
		"canister_head":
			var c := Color(0.2, 0.22, 0.25)
			g.lathe([[0.0725, -0.034], [0.0725, -0.022], [0.09, -0.022], [0.092, -0.018], [0.092, 0.006], [0.088, 0.012], [0.05, 0.022], [0.044, 0.024], [0, 0.024]], c, 48)
			# underneath: the well the impeller spins in, and the sealing ring
			g.lathe([[0, 0.006], [0.0165, 0.006], [0.0165, -0.03]], c.darkened(0.35), 32)
			g.lathe([[0.0165, -0.03], [0.0165, -0.034], [0.0205, -0.034], [0.0205, -0.022]], c.lightened(0.12), 32)
			g.lathe([[0.0205, -0.0225], [0.0725, -0.0225]], c.darkened(0.2), 48)
			for k in range(6):
				g.box(Vector3(0.05, 0.006, 0.0025), Basis(Vector3.UP, TAU * k / 6.0) * Vector3(0.046, 0, 0) + Vector3(0, -0.0255, 0), c.lightened(0.05), 0.0005, Basis(Vector3.UP, TAU * k / 6.0))
			var seal := []
			for k in range(41):
				seal.append(Vector3(sin(TAU * k / 40.0) * 0.0735, -0.0275, cos(TAU * k / 40.0) * 0.0735))
			g.tube(seal, 0.0022, Color(0.72, 0.2, 0.12, RUBBER), 8)
			for a in [0.0, PI]:            # the lips the clamps hook over
				g.box(Vector3(0.008, 0.008, 0.034), Basis(Vector3.UP, a) * Vector3(0.0925, -0.004, 0), c.lightened(0.12), 0.002, Basis(Vector3.UP, a))
			for s in [-1.0, 1.0]:                  # hose connectors
				g.tube([Vector3(s * 0.026, 0.015, -0.012), Vector3(s * 0.026, 0.05, -0.012), Vector3(s * 0.03, 0.062, -0.02), Vector3(s * 0.034, 0.066, -0.04)], [0.0105, 0.0105, 0.01, 0.01], Color(0.5, 0.53, 0.56), 14)
				g.at = Transform3D(Basis.IDENTITY, Vector3(s * 0.026, 0.024, -0.012))
				g.lathe([[0.015, 0], [0.015, 0.012], [0.01, 0.014]], Color(0.1, 0.55, 0.5), 20, 1.0, 10, 0.0012)
				g.at = Transform3D.IDENTITY
			g.tube([Vector3(-0.045, 0.018, 0.034), Vector3(-0.045, 0.036, 0.034), Vector3(-0.03, 0.043, 0.034), Vector3(0.03, 0.043, 0.034), Vector3(0.045, 0.036, 0.034), Vector3(0.045, 0.018, 0.034)], 0.0055, Color(0.1, 0.55, 0.5), 10)
		"canister_basket":
			var c := Color(0.55, 0.6, 0.62)
			for y in [-0.047, -0.016, 0.016, 0.047]:
				g.at = Transform3D(Basis.IDENTITY, Vector3(0, y, 0))
				g.lathe([[0.064, -0.004], [0.068, -0.004], [0.068, 0.004], [0.064, 0.004], [0.064, -0.004]], c, 36)
			g.at = Transform3D.IDENTITY
			for k in range(20):
				var a := TAU * k / 20.0
				g.box(Vector3(0.0045, 0.094, 0.0035), Vector3(sin(a) * 0.066, 0, cos(a) * 0.066), c.darkened(0.08), 0.0008, Basis(Vector3.UP, a))
			for k in range(9):
				var x := -0.056 + k * 0.014
				var l := 2.0 * sqrt(0.064 * 0.064 - x * x)
				g.box(Vector3(0.004, 0.004, l), Vector3(x, -0.047, 0), c.darkened(0.1))
			g.box(Vector3(0.128, 0.005, 0.005), Vector3(0, -0.047, 0), c.darkened(0.1))
			g.lathe([[0.0085, -0.047], [0.0085, 0.047], [0.006, 0.047], [0.006, -0.044]], c, 16)
		"canister_body":
			var c := Color(0.13, 0.145, 0.165)
			g.lathe([[0, -0.1], [0.084, -0.1], [0.088, -0.095], [0.082, -0.09], [0.082, 0.082], [0.09, 0.086], [0.09, 0.099], [0.074, 0.099], [0.074, 0.092], [0.0765, 0.088], [0.0765, -0.092], [0, -0.092]], c, 48)
			for k in range(3):
				g.at = Transform3D(Basis.IDENTITY, Vector3(0, -0.07 + k * 0.012, 0))
				g.lathe([[0.082, 0], [0.0838, 0.002], [0.0838, 0.004], [0.082, 0.006]], c.lightened(0.12), 48)
			g.at = Transform3D.IDENTITY
		"pump_stone":
			var hose := Color(0.62, 0.74, 0.76, RUBBER)
			var pts := [Vector3(-0.078, 0.004, 0.0), Vector3(-0.06, 0.0, 0.004)]
			for k in range(20):
				var a := -PI * 0.5 + k * 0.42
				pts.append(Vector3(-0.012 + sin(a) * 0.036, -0.012 + k * 0.0007, -0.005 + cos(a) * 0.036))
			pts.append(Vector3(0.036, -0.004, 0.012))
			pts.append(Vector3(0.046, -0.006, 0.012))
			g.tube(pts, 0.0032, hose, 9)
			g.at = Transform3D(Basis(Vector3(0, 0, 1), -PI * 0.5), Vector3(0.044, -0.006, 0.012))
			g.lathe([[0.0028, 0], [0.0045, 0.002], [0.0125, 0.004], [0.0135, 0.007], [0.0135, 0.037], [0.0115, 0.04], [0, 0.04]], (Color(0.28, 0.27, 0.2, STONE) if broken else Color(0.28, 0.52, 0.82, STONE)), 24)
			for k in range(60):
				var a := k * 2.4
				g.box(Vector3.ONE * 0.0018, Vector3(sin(a) * 0.0134, 0.008 + fmod(k * 0.618, 1.0) * 0.028, cos(a) * 0.0134), Color(0.5, 0.72, 0.95) if k % 2 and not broken else Color(0.12, 0.2, 0.3))
			if broken:
				for k in range(6):
					g.rock(Vector3(0.007, 0.007, 0.0026), Vector3(sin(k * 1.1) * 0.0132, 0.01 + k * 0.0045, cos(k * 1.1) * 0.0132), Color(0.86, 0.84, 0.76, STONE), k, 0.5, 10, Basis(Vector3.UP, k * 1.1))
		"pump_cover":
			var c := Color(0.24, 0.42, 0.58)
			g.box(Vector3(0.15, 0.005, 0.1), Vector3(0, 0.0195, 0), c, 0.002)
			for s in [-1.0, 1.0]:
				g.box(Vector3(0.15, 0.042, 0.005), Vector3(0, -0.001, s * 0.0475), c, 0.0015)
				g.box(Vector3(0.005, 0.042, 0.09), Vector3(s * 0.0725, -0.001, 0), c, 0.0015)
			for k in range(7):
				g.box(Vector3(0.05, 0.002, 0.003), Vector3(0.0, 0.0225, -0.024 + k * 0.008), c.darkened(0.4), 0.0005)
		"pump_diaphragm":
			var rub := Color(0.13, 0.13, 0.14, RUBBER)
			g.at = Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(0.012, 0, 0))
			g.lathe([[0, -0.006], [0.009, -0.006], [0.012, -0.003], [0.0175, -0.003], [0.019, 0], [0.0175, 0.004], [0.013, 0.004], [0.008, 0.007], [0, 0.007]], rub, 32)
			g.at = Transform3D.IDENTITY
			g.box(Vector3(0.05, 0.005, 0.012), Vector3(-0.022, 0, 0), STEEL.darkened(0.1), 0.001)
			g.box(Vector3(0.016, 0.014, 0.022), Vector3(-0.05, 0, 0), Color(0.34, 0.33, 0.33, METAL), 0.0012)
			if broken:      # torn right through
				g.box(Vector3(0.0035, 0.03, 0.003), Vector3(0.0195, 0.0, 0.002), Color(0.02, 0.02, 0.02), 0.0, Basis(Vector3.RIGHT, 0.5))
				g.box(Vector3(0.0035, 0.018, 0.0028), Vector3(0.0195, 0.004, -0.004), Color(0.02, 0.02, 0.02), 0.0, Basis(Vector3.RIGHT, -0.7))
		"pump_body":
			var c := Color(0.17, 0.2, 0.24)
			_tray(g, Vector3(0.144, 0.026, 0.094), 0.004, c)
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					g.at = Transform3D(Basis.IDENTITY, Vector3(sx * 0.056, -0.02, sz * 0.034))
					g.lathe([[0, 0], [0.01, 0], [0.0085, 0.008], [0, 0.008]], Color(0.07, 0.07, 0.075, RUBBER), 16)
			g.at = Transform3D.IDENTITY
			# the electromagnet: copper wound on a bobbin round a core of steel plates; it makes the arm swing
			g.at = Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(-0.016, 0.004, -0.024))
			g.lathe([[0.004, 0], [0.0112, 0], [0.0112, 0.028], [0.004, 0.028]], Color(0.8, 0.42, 0.17, COPPER), 28)
			for y in [-0.0012, 0.028]:
				g.lathe([[0, y], [0.0132, y], [0.0132, y + 0.0014], [0, y + 0.0014]], Color(0.86, 0.84, 0.74), 24)
			g.at = Transform3D.IDENTITY
			for k in range(9):
				for z in [-0.037, -0.011]:
					g.box(Vector3(0.046, 0.0011, 0.004), Vector3(-0.03, -0.0025 + k * 0.0016, z), STEEL.darkened(0.25 + 0.12 * (k % 2)))
				g.box(Vector3(0.005, 0.0011, 0.03), Vector3(-0.0505, -0.0025 + k * 0.0016, -0.024), STEEL.darkened(0.25 + 0.12 * (k % 2)))
			for z in [-0.028, -0.02]:        # its two wires
				g.tube([Vector3(-0.044, 0.006, z), Vector3(-0.056, 0.008, z), Vector3(-0.06, -0.004, z * 0.5), Vector3(-0.069, -0.007, 0)], 0.0011, Color(0.75, 0.1, 0.08) if z < -0.024 else Color(0.9, 0.9, 0.88), 6)
			g.box(Vector3(0.036, 0.0025, 0.022), Vector3(-0.03, -0.0085, 0.024), Color(0.78, 0.76, 0.68, FLOSS), 0.001)      # felt that filters the air
			g.box(Vector3(0.03, 0.02, 0.05), Vector3(0.052, 0.004, 0), c.lightened(0.12), 0.002)
			g.tube([Vector3(0.066, 0.004, 0), Vector3(0.079, 0.004, 0)], 0.0028, Color(0.8, 0.82, 0.84), 10)
		"heater_guard":
			var c := Color(0.12, 0.13, 0.145)
			g.at = Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3.ZERO)
			for y in [-0.095, -0.05, 0.0, 0.05, 0.095]:
				g.lathe([[0.0205, y - 0.003], [0.0235, y - 0.003], [0.0235, y + 0.003], [0.0205, y + 0.003], [0.0205, y - 0.003]], c, 28)
			for k in range(10):
				var a := TAU * k / 10.0
				g.box(Vector3(0.0035, 0.19, 0.003), Vector3(sin(a) * 0.022, 0, cos(a) * 0.022), c.lightened(0.08), 0.0006, Basis(Vector3.UP, a))
		"heater_clip":
			var c := Color(0.12, 0.13, 0.145)
			g.at = Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3.ZERO)
			g.lathe([[0.0175, -0.006], [0.0205, -0.006], [0.0205, 0.006], [0.0175, 0.006], [0.0175, -0.006]], c, 28)
			for s in [-1.0, 1.0]:
				g.at = Transform3D(Basis(Vector3.RIGHT, s * PI * 0.5), Vector3(0, 0, s * 0.02))
				g.lathe([[0, 0], [0.005, 0], [0.005, 0.009], [0.009, 0.011], [0.0165, 0.018], [0.0155, 0.0185], [0, 0.013]], Color(0.4, 0.43, 0.44, RUBBER), 24)
		"heater_core":
			g.at = Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3.ZERO)
			# cap with the dial, at the left end (+y of the lathe is -x)
			g.lathe([[0, 0.118], [0.0185, 0.118], [0.0195, 0.121], [0.0195, 0.15], [0.017, 0.153], [0.012, 0.153], [0.012, 0.166], [0.0105, 0.168], [0, 0.168]], Color(0.09, 0.095, 0.105), 28)
			g.lathe([[0.0122, 0.155], [0.0132, 0.156], [0.0132, 0.164], [0.0122, 0.165]], Color(0.8, 0.2, 0.12), 28, 1.0, 14, 0.001)
			g.at = Transform3D.IDENTITY
			var cer := Color(0.86, 0.84, 0.78, CERAMIC) if not broken else Color(0.2, 0.17, 0.15, CERAMIC)
			g.tube([Vector3(-0.056, 0, 0), Vector3(0.1, 0, 0)], 0.0055, cer, 18)
			for x in [-0.056, 0.1]:
				g.tube([Vector3(x - 0.002, 0, 0), Vector3(x + 0.002, 0, 0)], 0.0095, cer.darkened(0.06), 20)
			# rubber plug that keeps the water out
			g.tube([Vector3(-0.119, 0, 0), Vector3(-0.112, 0, 0)], 0.0146, Color(0.12, 0.12, 0.125, RUBBER), 24)
			# the thermostat: a strip of two metals that bends when it is warm enough and opens the contact
			g.box(Vector3(0.05, 0.0014, 0.008), Vector3(-0.086, -0.006, 0), Color(0.72, 0.6, 0.4), 0.0003)
			g.box(Vector3(0.044, 0.0007, 0.0055), Vector3(-0.088, 0.0012, 0), Color(0.84, 0.66, 0.32, METAL), 0.0, Basis(Vector3(0, 0, 1), 0.05))
			g.box(Vector3(0.044, 0.0006, 0.0055), Vector3(-0.088, 0.0019, 0), STEEL, 0.0, Basis(Vector3(0, 0, 1), 0.05))
			g.box(Vector3(0.006, 0.0062, 0.007), Vector3(-0.107, -0.002, 0), Color(0.3, 0.3, 0.31, METAL), 0.0006)
			for y in [-0.0032, 0.0004]:       # silver contacts
				g.tube([Vector3(-0.0705, y, 0), Vector3(-0.0705, y + 0.0018, 0)], 0.0019, Color(0.86, 0.87, 0.88, METAL), 12)
			g.tube([Vector3(-0.098, -0.0085, 0.0045), Vector3(-0.086, -0.0085, 0.0045)], [0.0021, 0.0021], Color(1.0, 0.45, 0.16), 10)      # pilot light
			g.tube([Vector3(-0.106, 0.001, -0.005), Vector3(-0.09, 0.008, -0.007), Vector3(-0.066, 0.006, -0.006), Vector3(-0.05, 0.0076, 0)], 0.0007, STEEL, 6)
			g.tube([Vector3(-0.0705, -0.0045, 0), Vector3(-0.062, -0.0088, 0.002), Vector3(-0.05, -0.0075, 0.002)], 0.0007, STEEL, 6)
			var turns := []
			for k in range(150):
				var t := k / 149.0
				if broken and t > 0.44 and t < 0.56:
					if turns.size() > 1:
						g.tube(turns, 0.0011, Color(0.16, 0.12, 0.1), 5)
					turns = []
					continue
				var a := t * TAU * 18.0
				turns.append(Vector3(-0.05 + t * 0.14, sin(a) * 0.0072, cos(a) * 0.0072))
			g.tube(turns, 0.0009, Color(0.76, 0.62, 0.5, METAL) if not broken else Color(0.16, 0.12, 0.1), 5)
			if broken:
				g.rock(Vector3(0.012, 0.0075, 0.0075), Vector3(0.02, 0, 0), Color(0.05, 0.045, 0.045), 4.0, 0.4, 12)
		"heater_body":
			g.at = Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3.ZERO)
			g.lathe([[0, -0.135], [0.009, -0.1335], [0.0145, -0.128], [0.0165, -0.118], [0.0165, 0.14]], Color(0.75, 0.9, 0.95, 0.16), 30)
		"tank_hood":
			var c := Color(0.66, 0.44, 0.22, WOOD)
			g.box(Vector3(tk.x + 0.004, 0.006, tk.z + 0.004), Vector3(0, 0.0235, 0), c, 0.002)
			for e in [-1.0, 1.0]:
				g.box(Vector3(tk.x + 0.004, 0.05, 0.006), Vector3(0, -0.002, e * (tk.z * 0.5 - 0.001)), c, 0.002)
				g.box(Vector3(0.006, 0.05, tk.z - 0.008), Vector3(e * (tk.x * 0.5 - 0.001), -0.002, 0), c, 0.002)
			g.box(Vector3(tk.x * 0.48, 0.004, 0.07), Vector3(0, 0.0275, tk.z * 0.5 - 0.06), c.lightened(0.12), 0.001)
			g.box(Vector3(0.05, 0.007, 0.01), Vector3(0, 0.031, tk.z * 0.5 - 0.032), Color(0.8, 0.66, 0.34, METAL), 0.002)
			g.box(Vector3(tk.x + 0.004, 0.007, 0.0015), Vector3(0, -0.012, tk.z * 0.5 + 0.0025), Color(0.8, 0.68, 0.38, METAL))
		"tank_lamp":
			g.box(Vector3(tk.x - 0.016, 0.012, 0.034), Vector3(0, 0.004, 0), Color(0.82, 0.83, 0.84, METAL), 0.002)
			g.tube([Vector3(0.04 - tk.x * 0.5, -0.004, 0), Vector3(tk.x * 0.5 - 0.04, -0.004, 0)], 0.0085, Color(0.95, 0.97, 1.0) if not broken else Color(0.35, 0.33, 0.32), 16)
			for e in [-1.0, 1.0]:
				g.box(Vector3(0.016, 0.02, 0.024), Vector3(e * (tk.x * 0.5 - 0.034), -0.002, 0), Color(0.9, 0.9, 0.88), 0.002)
				if broken:      # burnt ends
					g.tube([Vector3(e * (tk.x * 0.5 - 0.09), -0.004, 0), Vector3(e * (tk.x * 0.5 - 0.041), -0.004, 0)], 0.0088, Color(0.05, 0.045, 0.045), 16)
		"tank_ornament":
			var st := Color(0.62, 0.6, 0.56, STONE)
			g.rock(Vector3(0.062, 0.018, 0.05), Vector3(0, -0.047, 0), st.darkened(0.25), 5.0, 0.3, 18)
			for q in [[-0.032, 0.022, 0.09, 0.0], [0.034, 0.018, 0.066, 0.004], [0.004, 0.016, 0.055, -0.022]]:
				g.at = Transform3D(Basis.IDENTITY, Vector3(q[0], -0.045, q[3]))
				var r: float = q[1]
				var h: float = q[2]
				g.lathe([[r, 0], [r * 0.92, h * 0.8], [r * 1.12, h * 0.86], [r * 1.12, h], [0, h]], st, 22)
				for k in range(7):
					var a := TAU * k / 7.0
					g.box(Vector3(r * 0.5, 0.008, 0.005), Vector3(sin(a) * r, h + 0.003, cos(a) * r), st.darkened(0.08), 0.001, Basis(Vector3.UP, a))
				g.lathe([[r * 0.75, h], [0, h + r * 1.4]], Color(0.62, 0.24, 0.2, STONE), 20)
			g.at = Transform3D.IDENTITY
			g.box(Vector3(0.05, 0.036, 0.014), Vector3(0.002, -0.026, 0.006), st.lightened(0.04), 0.002)
			g.box(Vector3(0.016, 0.024, 0.004), Vector3(0.004, -0.028, 0.0135), Color(0.56, 0.36, 0.17, WOOD), 0.002)
		"tank_body":
			var glass := Color(0.72, 0.9, 0.93, 0.1)
			# a stainless steel frame of angle bars with a slate bottom, the way they were built then
			for sz in [-1.0, 1.0]:
				for y in [-1.0, 1.0]:
					g.box(Vector3(tk.x, 0.017, 0.0022), Vector3(0, y * (tk.y * 0.5 - 0.0085), sz * (tk.z * 0.5 - 0.0011)), STEEL, 0.0008)
					g.box(Vector3(tk.x - 0.004, 0.0022, 0.013), Vector3(0, y * (tk.y * 0.5 - 0.0011), sz * (tk.z * 0.5 - 0.0065)), STEEL, 0.0008)
				for sx in [-1.0, 1.0]:
					g.box(Vector3(0.015, tk.y - 0.004, 0.0022), Vector3(sx * (tk.x * 0.5 - 0.0075), 0, sz * (tk.z * 0.5 - 0.0009)), STEEL.darkened(0.04), 0.0008)
			for sx in [-1.0, 1.0]:
				for y in [-1.0, 1.0]:
					g.box(Vector3(0.0022, 0.017, tk.z - 0.004), Vector3(sx * (tk.x * 0.5 - 0.0011), y * (tk.y * 0.5 - 0.0085), 0), STEEL, 0.0008)
					g.box(Vector3(0.013, 0.0022, tk.z - 0.024), Vector3(sx * (tk.x * 0.5 - 0.0065), y * (tk.y * 0.5 - 0.0011), 0), STEEL, 0.0008)
				for sz in [-1.0, 1.0]:
					g.box(Vector3(0.0022, tk.y - 0.004, 0.015), Vector3(sx * (tk.x * 0.5 - 0.0009), 0, sz * (tk.z * 0.5 - 0.0075)), STEEL.darkened(0.04), 0.0008)
			g.box(Vector3(tk.x - 0.014, 0.007, tk.z - 0.014), Vector3(0, -tk.y * 0.5 + 0.006, 0), Color(0.24, 0.26, 0.28, STONE), 0.0005)
			# the panes last: glass that is drawn first would hide what is behind it
			for sx in [-1.0, 1.0]:
				g.box(Vector3(0.0045, tk.y - 0.014, tk.z - 0.022), Vector3(sx * (tk.x * 0.5 - 0.0055), 0, 0), glass)
			for sz in [-1.0, 1.0]:
				g.box(Vector3(tk.x - 0.012, tk.y - 0.014, 0.0045), Vector3(0, 0, sz * (tk.z * 0.5 - 0.0055)), glass)
	var m := ShaderMaterial.new()
	m.shader = GLASS if d.get("glass", false) else PART
	var dirt: Array = DIRT[d.dirt]
	m.set_shader_parameter("slime", dirt[0])
	m.set_shader_parameter("crust", dirt[1])
	m.set_shader_parameter("rough", 0.12 if d.get("glass", false) else 0.38)
	m.set_shader_parameter("kind", dirt[2])
	m.set_shader_parameter("whole", 0.0)
	# the maker's plate: [which one, middle, size, how far to the front]
	var pl: Array = {"hob_body": [0, Vector2(-0.03, -0.02), Vector2(0.104, 0.026), 0.055], "canister_body": [1, Vector2(0, 0.022), Vector2(0.116, 0.029), 0.03],
		"pump_cover": [2, Vector2(0, -0.002), Vector2(0.104, 0.026), 0.045], "tank_hood": [3, Vector2(0, 0.006), Vector2(0.104, 0.026), tk.z * 0.5 - 0.01]}.get(gear + "_" + d.id, [])
	if not pl.is_empty():
		m.set_shader_parameter("plates", preload("res://assets/repair_plates.webp"))
		m.set_shader_parameter("plate", float(pl[0]))
		m.set_shader_parameter("plate_at", pl[1])
		m.set_shader_parameter("plate_size", pl[2])
		m.set_shader_parameter("plate_z", pl[3])
	var mi := g.commit(null, m)
	m.set_shader_parameter("span", mi.mesh.get_aabb().size.length())
	if gear == "tank" and d.id == "body":
		m.set_shader_parameter("rise", Vector2(-tk.y * 0.5, tk.y * 0.5))
	return mi

## An open box: four walls and a floor.
static func _tray(g: Pen, s: Vector3, t: float, c: Color) -> void:
	g.box(Vector3(s.x, t, s.z), Vector3(0, -s.y * 0.5 + t * 0.5, 0), c, 0.001)
	for k in [-1.0, 1.0]:
		g.box(Vector3(s.x, s.y - t, t), Vector3(0, t * 0.5, k * (s.z - t) * 0.5), c, 0.0012)
		g.box(Vector3(t, s.y - t, s.z - t * 2.0), Vector3(k * (s.x - t) * 0.5, t * 0.5, 0), c, 0.0012)

## Hangs the two clamps on the canister; they stay with it.
static func clamps(can: Node3D) -> Array:
	var out := []
	for a in [0.0, PI]:
		var n := latch()
		n.position = Basis(Vector3.UP, a) * Vector3(0.092, 0.071, 0)
		n.rotation.y = a
		can.add_child(n)
		out.append(n)
	return out

## A hose or a cord that runs smoothly through these places.
static func line(at: Array, r: float, m: Material, c := Color(0.13, 0.13, 0.14, RUBBER), sides := 12) -> MeshInstance3D:
	var pts := []
	for k in range(at.size() - 1):
		var a: Vector3 = at[k]
		var b: Vector3 = at[k + 1]
		var before: Vector3 = at[k - 1] if k > 0 else a * 2.0 - b
		var after: Vector3 = at[k + 2] if k + 2 < at.size() else b * 2.0 - a
		var n := maxi(3, int(a.distance_to(b) / 0.012))
		for q in range(n):
			pts.append(a.cubic_interpolate(b, before, after, float(q) / n))
	pts.append(at[-1])
	var g := Pen.new()
	g.tube(pts, r, c, sides)
	return g.commit(null, m)

## One of the canister's two side clamps, hinged at its own middle; shut it stands upright and hooks over the head.
static func latch() -> MeshInstance3D:
	var g := Pen.new()
	var c := Color(0.1, 0.55, 0.5)
	g.box(Vector3(0.005, 0.052, 0.03), Vector3(0.003, 0.028, 0), c, 0.0022)
	g.box(Vector3(0.012, 0.005, 0.028), Vector3(-0.002, 0.0545, 0), c, 0.0018)
	g.box(Vector3(0.007, 0.012, 0.022), Vector3(0.007, 0.04, 0), c.darkened(0.2), 0.0015)
	for k in range(3):
		g.box(Vector3(0.002, 0.0014, 0.018), Vector3(0.0105, 0.036 + k * 0.004, 0), c.darkened(0.45), 0.0004)
	g.tube([Vector3(0.002, 0, -0.018), Vector3(0.002, 0, 0.018)], 0.0032, STEEL, 12)
	return g.commit(null, clean_mat())

## The same surfaces without any dirt, for tools and fittings.
static func clean_mat(rough := 0.38) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PART
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("whole", 0.0001)
	return m

static func screw() -> MeshInstance3D:
	var g := Pen.new()
	g.lathe([[0, -0.014], [0.0022, -0.012], [0.0022, 0], [0.0058, 0], [0.0062, 0.0015], [0.005, 0.0034], [0, 0.004]], STEEL, 18, 1.0, 0, 0.0)
	for a in [0.0, PI * 0.5]:
		g.box(Vector3(0.0072, 0.0012, 0.0016), Vector3(0, 0.0036, 0), Color(0.12, 0.12, 0.13), 0.0, Basis(Vector3.UP, a))
	return g.commit(null, clean_mat())

## The whole thing put together, as it stands on the bench waiting (or finished).
static func whole(gear: String, dirty: float, size := 0) -> Node3D:
	var n := Node3D.new()
	for d in parts(gear, size):
		var mi := part(gear, d, false)
		mi.position = d.home
		mi.rotation_degrees = d.get("turn", Vector3.ZERO)
		mi.material_override.set_shader_parameter("whole", maxf(dirty * 0.6, 0.0001))
		n.add_child(mi)
		if d.id == "body" and gear == "canister":
			for q in clamps(mi):
				q.material_override = mi.material_override
	return n
