class_name DirtMap
extends RefCounted
## How dirty a part is, in a grid of little cells round its mesh. Scrubbing takes dirt out of the cells near the brush;
## the shader (repair_dirt.gdshaderinc) reads the same grid. It also finds where a ray hits the part.

const SOFT := 0.6           # how much of a stroke counts on soaked gunk, and on dry gunk
const DRY := 0.24
const SOAP := 178
const WET := 126
const ACROSS := 8            # slices next to each other in the picture

var cell := 0.005
var origin := Vector3.ZERO
var nx := 1
var ny := 1
var nz := 1
var wide := 1
var data := PackedByteArray()          # dirt, foam, dirt, foam...
var solid := PackedByteArray()         # 1 = part of the surface, 2 = and reachable from outside
var total := 0.0
var left := 0.0
var foam := {}
var soaked := PackedByteArray()        # 1 = sprayed: the gunk is soft
var suds := {}                         # soap that stays until it is rinsed off: how much of it is left there, 0..1
var soap := 0.0                        # all of it together
var tex: ImageTexture
var _changed := false
var _t := 0.0

func _init(mesh: Mesh, amount: float, sd: int, most := 30) -> void:      # most = cells along the longest side
	var b := mesh.get_aabb()
	cell = maxf(b.get_longest_axis_size() / most, 0.0012)
	origin = b.position - Vector3.ONE * cell * 1.5
	nx = int(ceil(b.size.x / cell)) + 3
	ny = int(ceil(b.size.y / cell)) + 3
	nz = int(ceil(b.size.z / cell)) + 3
	solid.resize(nx * ny * nz)
	_mark(mesh)
	_reach()
	wide = nx * ACROSS
	data.resize(wide * ny * int(ceil(nz / float(ACROSS))) * 2)
	soaked.resize(data.size())
	var noise := FastNoiseLite.new()
	noise.seed = sd
	noise.frequency = 1.0
	var i := 0
	for z in range(nz):
		for y in range(ny):
			for x in range(nx):
				var p := Vector3(x, y, z) * cell * 16.0
				var d := clampf((amount + 0.5 * noise.get_noise_3dv(p)) * 1.1, 0.0, 1.0)
				data[_at(x, y, z)] = int(d * 255.0)
				if solid[i] == 2:
					total += d
				i += 1
	left = total
	tex = ImageTexture.create_from_image(_image())

func _at(x: int, y: int, z: int) -> int:
	return (((z / ACROSS) * ny + y) * wide + (z % ACROSS) * nx + x) * 2

func _image() -> Image:
	return Image.create_from_data(wide, data.size() / 2 / wide, false, Image.FORMAT_RG8, data)

func _mark(mesh: Mesh) -> void:
	var f := mesh.get_faces()
	for t in range(0, f.size(), 3):
		var a := f[t]
		var ab := f[t + 1] - a
		var ac := f[t + 2] - a
		var n := int(ceil(maxf(ab.length(), maxf(ac.length(), (ac - ab).length())) / (cell * 0.7))) + 1
		for i in range(n + 1):
			for j in range(n + 1 - i):
				var q := (a + ab * (float(i) / n) + ac * (float(j) / n) - origin) / cell
				solid[(int(q.z) * ny + int(q.y)) * nx + int(q.x)] = 1

## Fills the empty space from outside in; only surface it touches can be scrubbed, so only that counts.
func _reach() -> void:
	var seen := PackedByteArray()
	seen.resize(solid.size())
	var todo := PackedInt32Array([0])
	seen[0] = 1
	var steps := PackedInt32Array([1, -1, nx, -nx, nx * ny, -nx * ny])
	while not todo.is_empty():
		var i := todo[todo.size() - 1]
		todo.remove_at(todo.size() - 1)
		var x := i % nx
		var y := (i / nx) % ny
		var z := i / (nx * ny)
		for k in range(6):
			if (k == 0 and x == nx - 1) or (k == 1 and x == 0) or (k == 2 and y == ny - 1) or (k == 3 and y == 0) or (k == 4 and z == nz - 1) or (k == 5 and z == 0):
				continue
			var j := i + steps[k]
			if seen[j] == 1:
				continue
			if solid[j] > 0:
				solid[j] = 2
				continue
			seen[j] = 1
			todo.append(j)

func apply(m: ShaderMaterial) -> void:
	m.set_shader_parameter("mask", tex)
	m.set_shader_parameter("origin", origin)
	m.set_shader_parameter("dims", Vector3(nx, ny, nz))
	m.set_shader_parameter("cell", cell)
	m.set_shader_parameter("across", float(ACROSS))
	m.set_shader_parameter("whole", 0.0)

func cleaned() -> float:
	return 1.0 if total < 0.001 else clampf(1.0 - left / total, 0.0, 1.0)

## Where a ray (in the part's space) first meets the part; Vector3.INF if it goes past.
func hit(from: Vector3, dir: Vector3) -> Vector3:
	var box := AABB(origin, Vector3(nx, ny, nz) * cell)
	var at := from
	if not box.has_point(from):
		var e = box.intersects_ray(from, dir)
		if e == null:
			return Vector3.INF
		at = e
	var step := dir.normalized() * cell * 0.45
	at += step * 0.1
	for k in range(int(sqrt(nx * nx + ny * ny + nz * nz) / 0.45) + 2):
		var q := (at - origin) / cell
		var x := int(floor(q.x))
		var y := int(floor(q.y))
		var z := int(floor(q.z))
		if x >= 0 and y >= 0 and z >= 0 and x < nx and y < ny and z < nz:
			if solid[(z * ny + y) * nx + x] > 0:
				return at
		elif k > 3:
			return Vector3.INF
		at += step
	return Vector3.INF

## Takes dirt off round a point. Returns how much came off (in cells).
func scrub(p: Vector3, r: float, power: float) -> float:
	var q := (p - origin) / cell
	var rc := r / cell
	var got := 0.0
	for z in range(maxi(0, int(q.z - rc)), mini(nz, int(q.z + rc) + 1)):
		for y in range(maxi(0, int(q.y - rc)), mini(ny, int(q.y + rc) + 1)):
			for x in range(maxi(0, int(q.x - rc)), mini(nx, int(q.x + rc) + 1)):
				var d := Vector3(x + 0.5, y + 0.5, z + 0.5).distance_to(q) / rc
				if d >= 1.0:
					continue
				var a := _at(x, y, z)
				var had := data[a]
				if had == 0:
					continue
				var wet := soaked[a] == 1
				var now := maxi(0, int(had - 255.0 * power * (SOFT if wet else DRY) * (1.0 - d * d * d)))
				if now < 14:
					now = 0
				data[a] = now
				_changed = true
				if solid[(z * ny + y) * nx + x] == 2:
					got += (had - now) / 255.0
				if had - now > (14 if wet else 7):
					data[a + 1] = 255
					foam[a + 1] = true
					if now == 0 and solid[(z * ny + y) * nx + x] == 2 and not suds.has(a + 1):
						suds[a + 1] = 1.0
						soap += 1.0
	left = maxf(0.0, left - got)
	return got

## A squirt from the bottle: gunk soaks it up and goes soft, soap on what is clean already thins out and runs down.
## wash = how much of it goes at once. Returns [cells soaked, cells rinsed].
func spray(p: Vector3, r: float, hard := false, wash := 1.0) -> Vector2i:       # hard = straight from the nozzle
	var q := (p - origin) / cell
	var rc := r / cell
	var n := Vector2i.ZERO
	for z in range(maxi(0, int(q.z - rc)), mini(nz, int(q.z + rc) + 1)):
		for y in range(maxi(0, int(q.y - rc)), mini(ny, int(q.y + rc) + 1)):
			for x in range(maxi(0, int(q.x - rc)), mini(nx, int(q.x + rc) + 1)):
				if solid[(z * ny + y) * nx + x] == 0 or Vector3(x + 0.5, y + 0.5, z + 0.5).distance_to(q) > rc:
					continue
				var a := _at(x, y, z)
				if data[a] > 0:
					if soaked[a] == 0:
						soaked[a] = 1
						n.x += 1
					elif hard and data[a] > 150:         # the jet carries the loose top layer off; the rest wants a brush
						data[a] -= 3
						if solid[(z * ny + y) * nx + x] == 2:
							left = maxf(0.0, left - 3.0 / 255.0)
						_changed = true
					if data[a + 1] < WET:
						data[a + 1] = WET
						_changed = true
				elif suds.has(a + 1):
					var d := Vector3(x + 0.5, y + 0.5, z + 0.5).distance_to(q) / rc
					var was: float = suds[a + 1]
					var now := was - wash * (1.0 - 0.6 * d)
					n.y += 1
					if now > 0.02:
						suds[a + 1] = now
						soap -= was - now
						data[a + 1] = _foamy(now)
					else:
						suds.erase(a + 1)
						soap -= was
						data[a + 1] = WET
						# some of it slides on down before it is gone
						if y > 0 and solid[(z * ny + y - 1) * nx + x] == 2 and was > 0.0 and randf() < 0.35:
							var b := _at(x, y - 1, z)
							if data[b] == 0:
								var more := minf(1.0 - float(suds.get(b + 1, 0.0)), 0.3)
								suds[b + 1] = float(suds.get(b + 1, 0.0)) + more
								soap += more
								foam[b + 1] = true
					foam[a + 1] = true
					_changed = true
				elif data[a + 1] < WET:
					data[a + 1] = WET
					foam[a + 1] = true
					_changed = true
	return n

static func _foamy(k: float) -> int:
	return int(lerpf(WET + 6, SOAP, k))

func dirty(p: Vector3) -> bool:
	var q := (p - origin) / cell
	return data[_at(clampi(int(q.x), 0, nx - 1), clampi(int(q.y), 0, ny - 1), clampi(int(q.z), 0, nz - 1))] > 0

## All the gunk is off; what is left is soap.
func scrubbed() -> void:
	for i in range(0, data.size(), 2):
		data[i] = 0
	left = 0.0
	for a in range(1, data.size(), 2):
		if data[a] > 0:
			foam[a] = true
	_changed = true

func wipe_all() -> void:
	for i in range(0, data.size(), 2):
		data[i] = 0
	left = 0.0
	for a in suds:
		foam[a] = true
	suds.clear()
	soap = 0.0
	_changed = true

## Foam pops within a second; the water under it takes a while to dry.
func process(delta: float) -> void:
	_t += delta
	if not foam.is_empty() and _t > 0.05:
		var pop := int(_t * 330.0)
		var dry := maxi(1, int(_t * 26.0))
		_t = 0.0
		for a in foam.keys():
			var keep := _foamy(suds[a]) if suds.has(a) else (WET if soaked[a - 1] == 1 and data[a - 1] > 0 else 0)
			var v := maxi(keep, data[a] - (pop if data[a] > 130 else dry))
			if keep > 0 and v == keep:       # stays like this until something happens to it
				foam.erase(a)
			elif v <= 0:
				v = 0
				foam.erase(a)
			data[a] = v
		_changed = true
	elif foam.is_empty():
		_t = 0.0
	if _changed:
		_changed = false
		tex.update(_image())
