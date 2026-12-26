class_name Kit
extends RefCounted
## Small procedural mesh builder. Everything goes into one mesh with two surfaces:
## painted (vertex colours) and glowing (lamps, windows).

static var _paint: StandardMaterial3D
static var _glow: StandardMaterial3D
static var _cache := {}

var xf := Transform3D.IDENTITY
var _s := [[PackedVector3Array(), PackedVector3Array(), PackedColorArray()], [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]]
var glow := false

static func paint_mat() -> StandardMaterial3D:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.roughness = 0.62
		_paint.rim_enabled = true
		_paint.rim = 0.25
	return _paint

static func glow_mat() -> StandardMaterial3D:
	if _glow == null:
		_glow = StandardMaterial3D.new()
		_glow.vertex_color_use_as_albedo = true
		_glow.vertex_color_is_srgb = true
		_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glow.albedo_color = Color(3.2, 3.2, 3.2)
	return _glow

func tri(a: Vector3, b: Vector3, c: Vector3, col: Color, center: Vector3, na := Vector3.ZERO, nb := Vector3.ZERO, nc := Vector3.ZERO) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-12: return
	n = n.normalized()
	if n.dot((a + b + c) / 3.0 - center) < 0.0:
		n = -n
		var t := b; b = c; c = t
		t = nb; nb = nc; nc = t
	var s: Array = _s[1 if glow else 0]
	for e in [[a, na], [c, nc], [b, nb]]: # clockwise is front-facing in Godot
		s[0].append(xf * (e[0] as Vector3))
		s[1].append((xf.basis * (n if e[1] == Vector3.ZERO else e[1])).normalized())
		s[2].append(col)

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, center: Vector3) -> void:
	tri(a, b, c, col, center)
	tri(a, c, d, col, center)

func box(p: Vector3, size: Vector3, col: Color, taper := 1.0) -> Kit:
	var h := size * 0.5
	var v: Array[Vector3] = []
	for y in [-1.0, 1.0]:
		var k := taper if y > 0.0 else 1.0
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			v.append(p + Vector3(q.x * h.x * k, y * h.y, q.y * h.z * k))
	quad(v[0], v[1], v[2], v[3], col, p)
	quad(v[4], v[5], v[6], v[7], col, p)
	for i in 4:
		var j := (i + 1) % 4
		quad(v[i], v[j], v[j + 4], v[i + 4], col, p)
	return self

## Surface of revolution. profile: [[radius, y, Color], ...]
func lathe(p: Vector3, profile: Array, sides := 20) -> Kit:
	for i in profile.size() - 1:
		var r0: float = profile[i][0]
		var y0: float = profile[i][1]
		var r1: float = profile[i + 1][0]
		var y1: float = profile[i + 1][1]
		var slope := Vector2(y1 - y0, r0 - r1).normalized() # radial, vertical
		for k in sides:
			var a := TAU * k / sides
			var b := TAU * (k + 1) / sides
			var da := Vector3(cos(a), 0, sin(a))
			var db := Vector3(cos(b), 0, sin(b))
			var na := (da * slope.x + Vector3.UP * slope.y).normalized()
			var nb := (db * slope.x + Vector3.UP * slope.y).normalized()
			var up0 := Vector3.UP * y0
			var up1 := Vector3.UP * y1
			var mid := (da + db) * 0.5
			# reference point just inside the surface
			var inside := p + mid * (r0 + r1) * 0.5 + (up0 + up1) * 0.5 - (mid * slope.x + Vector3.UP * slope.y)
			var col: Color = profile[i + 1][2]
			tri(p + da * r0 + up0, p + db * r0 + up0, p + db * r1 + up1, col, inside, na, nb, nb)
			tri(p + da * r0 + up0, p + db * r1 + up1, p + da * r1 + up1, col, inside, na, nb, na)
	return self

func cyl(p: Vector3, r0: float, r1: float, h: float, col: Color, sides := 10) -> Kit:
	return lathe(p, [[r0, 0.0, col], [r1, h, col], [0.0, h, col]], sides)

func bar(a: Vector3, b: Vector3, r: float, col: Color) -> Kit:
	var keep := xf
	var y := (b - a).normalized()
	var x := y.cross(Vector3(0.31, 0.12, 0.94)).normalized()
	xf = keep * Transform3D(Basis(x, y, x.cross(y)), a)
	cyl(Vector3.ZERO, r, r, a.distance_to(b), col, 6)
	xf = keep
	return self

func hull(length: float, width: float, height: float, col: Color, stripe: Color, deck: Color) -> Kit:
	var n := 16
	var rings: Array = []
	for i in n + 1:
		var t := float(i) / n
		var w := width * 0.5 * minf(1.0, 0.72 + t * 0.9) * pow(maxf(0.0, 1.0 - pow(t, 3.2)), 0.65)
		var d := height * (1.0 + 0.18 * pow(1.0 - t, 3.0) + 0.55 * pow(t, 3.0))
		var x := (t - 0.5) * length
		var rake := 0.10 * length * t * t
		rings.append([Vector3(x + rake, d, w), Vector3(x + rake * 0.85, d * 0.72, w * 0.98), Vector3(x + rake * 0.3, 0.02, w * 0.84), Vector3(x, -0.45, w * 0.3)])
	var flip := Vector3(1, 1, -1)
	for i in n:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		var c := Vector3((a[0].x + b[0].x) * 0.5, height * 0.2, 0)
		for k in 3:
			var cc: Color = [stripe, col, col.darkened(0.45)][k]
			quad(a[k], b[k], b[k + 1], a[k + 1], cc, c)
			quad(a[k] * flip, b[k] * flip, b[k + 1] * flip, a[k + 1] * flip, cc, c)
		var dn := Vector3(0, -height * 0.16, 0)
		var inn := Vector3(1, 1, 0.9)
		var below := c - Vector3(0, 9, 0)
		quad(a[0] * inn + dn, b[0] * inn + dn, b[0] * inn * flip + dn, a[0] * inn * flip + dn, deck, below)
		# bulwark inner side and rail
		for f in [Vector3.ONE, flip]:
			quad(a[0] * f, b[0] * f, b[0] * inn * f, a[0] * inn * f, stripe.lightened(0.15), below)
			quad(a[0] * inn * f, b[0] * inn * f, b[0] * inn * f + dn, a[0] * inn * f + dn, stripe.darkened(0.3), c + Vector3(0, 0, 9 * f.z))
	var s: Array = rings[0]
	for k in 3: quad(s[k], s[k + 1], s[k + 1] * flip, s[k] * flip, col.darkened(0.1), Vector3.ZERO)
	return self

## Billowed square sail facing +X.
func sail(p: Vector3, w: float, h: float, belly: float, col: Color) -> Kit:
	var n := 6
	var f := func(i: int, j: int) -> Vector3:
		var u := float(i) / n
		var v := float(j) / n
		return p + Vector3(belly * sin(u * PI) * sin(v * PI * 0.9 + 0.2), -v * h, (u - 0.5) * w * (0.86 + 0.14 * v))
	for i in n:
		for j in n:
			var a: Vector3 = f.call(i, j)
			var b: Vector3 = f.call(i + 1, j)
			var c: Vector3 = f.call(i + 1, j + 1)
			var d: Vector3 = f.call(i, j + 1)
			var shade := col.darkened(0.12 * (j % 2))
			quad(a, b, c, d, shade, p + Vector3(-50, 0, 0))
			quad(a, b, c, d, shade.darkened(0.2), p + Vector3(50, 0, 0))
	return self

func lamp(p: Vector3, r: float, col: Color) -> Kit:
	glow = true
	lathe(p, [[0.0, -r, col], [r * 0.8, -r * 0.5, col], [r, 0.0, col], [r * 0.8, r * 0.5, col], [0.0, r, col]], 8)
	glow = false
	return self

func mesh() -> ArrayMesh:
	var m := ArrayMesh.new()
	for i in 2:
		if _s[i][0].is_empty(): continue
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _s[i][0]
		a[Mesh.ARRAY_NORMAL] = _s[i][1]
		a[Mesh.ARRAY_COLOR] = _s[i][2]
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(m.get_surface_count() - 1, glow_mat() if i == 1 else paint_mat())
	return m

# ---------------------------------------------------------------- ships

const WARM := Color(1.0, 0.72, 0.36)

static func ship(type: String) -> ArrayMesh:
	if _cache.has(type): return _cache[type]
	var k := Kit.new()
	match type:
		"fishing": _fishing(k)
		"cargo": _cargo(k)
		"pirate": _galleon(k, Color("1b1a20"), Color("5a1a18"), Color("7a1f1c"), Color(1.0, 0.25, 0.12))
		"ghost": _galleon(k, Color.WHITE, Color.WHITE, Color.WHITE, Color(0.7, 0.95, 1.0))
	_cache[type] = k.mesh()
	return _cache[type]

static func _fishing(k: Kit) -> void:
	var wood := Color("8b6a48")
	k.hull(3.0, 1.15, 0.52, Color("2f6f78"), Color("e8dfca"), wood)
	k.box(Vector3(-0.45, 0.85, 0), Vector3(0.85, 0.75, 0.68), Color("efe6d2"), 0.94)
	k.box(Vector3(-0.45, 1.27, 0), Vector3(1.02, 0.1, 0.84), Color("b5442f"))
	k.glow = true
	k.box(Vector3(-0.015, 0.98, 0), Vector3(0.03, 0.26, 0.46), WARM)
	for z in [-0.335, 0.335]: k.box(Vector3(-0.45, 0.98, z), Vector3(0.42, 0.24, 0.03), WARM)
	k.glow = false
	k.bar(Vector3(0.35, 0.45, 0), Vector3(0.35, 2.25, 0), 0.045, wood)
	k.bar(Vector3(0.35, 0.95, 0), Vector3(1.35, 1.75, 0), 0.03, wood)
	k.bar(Vector3(0.35, 2.2, 0), Vector3(1.5, 0.85, 0), 0.012, Color("c9bfa6"))
	k.bar(Vector3(0.35, 2.2, 0), Vector3(-1.4, 0.65, 0), 0.012, Color("c9bfa6"))
	k.box(Vector3(0.85, 0.55, 0.2), Vector3(0.3, 0.2, 0.3), Color("a37a45"))
	k.box(Vector3(0.8, 0.55, -0.2), Vector3(0.26, 0.18, 0.26), Color("7d8f6a"))
	k.cyl(Vector3(-1.15, 0.42, 0), 0.2, 0.2, 0.16, Color("cf8a3a"))
	k.lamp(Vector3(0.35, 2.32, 0), 0.1, WARM)

static func _cargo(k: Kit) -> void:
	k.hull(5.6, 1.65, 0.85, Color("26323f"), Color("a63d2c"), Color("6a5a4a"))
	var white := Color("e6e0d0")
	k.box(Vector3(-1.5, 1.2, 0), Vector3(1.3, 0.85, 1.2), white)
	k.box(Vector3(-1.35, 1.85, 0), Vector3(0.85, 0.5, 1.3), white)
	k.box(Vector3(-1.35, 2.13, 0), Vector3(1.0, 0.08, 1.45), Color("26323f"))
	k.glow = true
	k.box(Vector3(-0.91, 1.88, 0), Vector3(0.03, 0.2, 1.1), WARM)
	for i in 3:
		for z in [-0.61, 0.61]: k.box(Vector3(-1.95 + i * 0.42, 1.25, z), Vector3(0.18, 0.2, 0.03), WARM)
	k.glow = false
	k.lathe(Vector3(-2.0, 1.6, 0), [[0.3, 0.0, Color("b5442f")], [0.27, 0.75, Color("b5442f")], [0.27, 0.95, white], [0.26, 1.15, Color("17191d")], [0.0, 1.15, Color("050506")]], 14)
	for x in [0.05, 1.15]:
		k.box(Vector3(x, 0.92, 0), Vector3(0.8, 0.22, 0.95), Color("8d7350"))
		k.box(Vector3(x, 1.05, 0), Vector3(0.7, 0.05, 0.85), Color("55606a"))
	var steel := Color("c9a25a")
	k.bar(Vector3(0.6, 0.8, 0), Vector3(0.6, 2.7, 0), 0.055, steel)
	k.bar(Vector3(0.6, 1.2, 0), Vector3(1.5, 2.2, 0), 0.035, steel)
	k.bar(Vector3(0.6, 1.2, 0), Vector3(-0.35, 2.15, 0), 0.035, steel)
	k.bar(Vector3(0.6, 2.6, 0), Vector3(2.9, 1.3, 0), 0.012, Color("c9bfa6"))
	k.bar(Vector3(0.6, 2.6, 0), Vector3(-1.3, 2.2, 0), 0.012, Color("c9bfa6"))
	k.box(Vector3(1.95, 1.0, 0.2), Vector3(0.34, 0.3, 0.34), Color("7d8f6a"))
	k.lamp(Vector3(0.6, 2.8, 0), 0.11, WARM)
	k.lamp(Vector3(-2.7, 1.25, 0), 0.08, WARM)

static func _galleon(k: Kit, hull_c: Color, stripe: Color, sail_c: Color, light: Color) -> void:
	var dark := hull_c.lightened(0.1)
	k.hull(4.3, 1.35, 0.75, hull_c, stripe, dark.lightened(0.12))
	k.box(Vector3(-1.75, 1.05, 0), Vector3(0.85, 0.65, 1.0), hull_c.lightened(0.05), 1.08)
	k.box(Vector3(-1.72, 1.4, 0), Vector3(1.0, 0.07, 1.15), stripe)
	k.glow = true
	for z in [-0.28, 0.0, 0.28]: k.box(Vector3(-2.19, 1.08, z), Vector3(0.03, 0.22, 0.16), light)
	k.glow = false
	k.bar(Vector3(1.9, 1.0, 0), Vector3(3.2, 1.6, 0), 0.045, dark)
	for m in [[-0.65, 3.6, 1.0], [0.85, 3.2, 0.88]]:
		var x: float = m[0]
		var h: float = m[1]
		var s: float = m[2]
		k.bar(Vector3(x, 0.5, 0), Vector3(x, h, 0), 0.06, dark)
		k.bar(Vector3(x + 0.06, h - 0.35, -0.65 * s), Vector3(x + 0.06, h - 0.35, 0.65 * s), 0.03, dark)
		k.bar(Vector3(x + 0.06, h - 1.3, -0.9 * s), Vector3(x + 0.06, h - 1.3, 0.9 * s), 0.035, dark)
		k.sail(Vector3(x + 0.08, h - 0.37, 0), 1.25 * s, 0.86, 0.25, sail_c)
		k.sail(Vector3(x + 0.08, h - 1.32, 0), 1.75 * s, 1.12 * s, 0.34, sail_c.darkened(0.08))
	k.bar(Vector3(0.85, 3.1, 0), Vector3(3.1, 1.58, 0), 0.012, dark)
	k.lamp(Vector3(-2.15, 1.72, 0), 0.11, light)

# ---------------------------------------------------------------- shore

static func lighthouse() -> ArrayMesh:
	var k := Kit.new()
	var white := Color("e9e3d3")
	var red := Color("a5382a")
	var iron := Color("20262c")
	var prof := [[2.5, -1.5, Color("6b675f")], [2.4, 0.5, Color("6b675f")], [2.0, 0.6, white]]
	var bands := 5
	for i in bands:
		var y1 := 0.6 + 9.4 * (i + 1) / bands
		prof.append([lerpf(2.0, 1.22, float(i + 1) / bands), y1, red if i % 2 == 1 else white])
	prof.append_array([[1.25, 10.05, iron], [1.95, 10.35, iron], [1.95, 10.5, iron], [1.1, 10.5, iron], [1.1, 10.95, white]])
	k.lathe(Vector3.ZERO, prof, 32)
	for i in 16: # gallery rail
		var a := TAU * i / 16
		var b := TAU * (i + 1) / 16
		var p := Vector3(cos(a), 0, sin(a)) * 1.86
		var q := Vector3(cos(b), 0, sin(b)) * 1.86
		k.bar(p + Vector3.UP * 10.5, p + Vector3.UP * 11.15, 0.025, iron)
		for y in [10.82, 11.15]: k.bar(p + Vector3.UP * y, q + Vector3.UP * y, 0.022, iron)
	for i in 8: # lantern room glazing bars
		var a := TAU * i / 8
		var p := Vector3(cos(a), 0, sin(a)) * 1.02
		k.bar(p + Vector3.UP * 10.9, p + Vector3.UP * 12.75, 0.035, iron)
	k.lathe(Vector3(0, 12.7, 0), [[1.3, 0.0, iron], [1.25, 0.12, red], [1.0, 0.5, red], [0.6, 0.85, red], [0.16, 1.05, red], [0.14, 1.3, iron], [0.2, 1.42, iron], [0.0, 1.6, iron]], 24)
	k.bar(Vector3(0, 14.2, 0), Vector3(0, 15.3, 0), 0.025, iron)
	k.lamp(Vector3(0, 11.85, 0), 0.5, Color(1.0, 0.87, 0.6))
	k.glow = true # stair windows, seaward and shoreward
	for i in 3:
		for s in [-1.0, 1.0]:
			var y := 2.6 + i * 2.6
			k.box(Vector3(0.25 * s, y, s * (lerpf(2.0, 1.22, (y - 0.6) / 9.4) + 0.0)), Vector3(0.34, 0.6, 0.06), WARM * 0.8)
	k.glow = false
	k.box(Vector3(0, 1.2, 1.95), Vector3(0.9, 1.6, 0.25), Color("3a2a1e"))
	return k.mesh()

static func house(variant: int, lit: bool) -> ArrayMesh:
	var key := "house%d%s" % [variant, lit]
	if _cache.has(key): return _cache[key]
	var k := Kit.new()
	var wall: Color = [Color("d9cfb8"), Color("b9a68c"), Color("8fa3a6"), Color("c08e70")][variant % 4]
	var roof: Color = [Color("4a3b3a"), Color("5b3a2e"), Color("38424a"), Color("443634")][variant % 4]
	var w := 2.0 + 0.25 * (variant % 3)
	var d := 1.6
	var h := 1.35 + 0.45 * (variant % 2)
	k.box(Vector3(0, h * 0.5 - 0.5, 0), Vector3(w, h + 1.0, d), wall)
	k.box(Vector3(0, -0.35, 0), Vector3(w + 0.1, 1.0, d + 0.1), Color("5d5a55"))
	var rh := 0.95
	var ov := 0.16
	for z in [-1.0, 1.0]:
		var e0 := Vector3(-w * 0.5 - ov, h - 0.1, z * (d * 0.5 + ov))
		var e1 := Vector3(w * 0.5 + ov, h - 0.1, z * (d * 0.5 + ov))
		var r0 := Vector3(-w * 0.5 - ov, h + rh, 0)
		var r1 := Vector3(w * 0.5 + ov, h + rh, 0)
		k.quad(e0, e1, r1, r0, roof, Vector3(0, h - 1.0, 0))
		k.quad(e0, e1, r1, r0, roof.darkened(0.4), Vector3(0, h + 6.0, z * 5.0))
	for x in [-1.0, 1.0]:
		k.tri(Vector3(x * w * 0.5, h, -d * 0.5), Vector3(x * w * 0.5, h, d * 0.5), Vector3(x * w * 0.5, h + rh * 0.85, 0), wall, Vector3(0, h, 0))
	k.box(Vector3(w * 0.28, h + 0.75, 0.25), Vector3(0.3, 0.9, 0.3), Color("6f4a3c"))
	k.box(Vector3(0, 0.45, -d * 0.5 - 0.02), Vector3(0.42, 0.9, 0.06), Color("3a2a1e"))
	k.box(Vector3(0, 0.45, d * 0.5 + 0.02), Vector3(0.42, 0.9, 0.06), Color("3a2a1e"))
	k.glow = lit
	var wc := WARM if lit else Color("151a20")
	for z in [-1.0, 1.0]:
		for x in [-0.62, 0.62]:
			k.box(Vector3(x, h * 0.55, z * (d * 0.5 + 0.015)), Vector3(0.36, 0.42, 0.04), wc)
	for x in [-1.0, 1.0]: k.box(Vector3(x * (w * 0.5 + 0.015), h * 0.6, 0), Vector3(0.04, 0.42, 0.36), wc)
	k.glow = false
	_cache[key] = k.mesh()
	return _cache[key]

static func pine() -> ArrayMesh:
	var k := Kit.new()
	k.cyl(Vector3(0, -0.4, 0), 0.12, 0.08, 1.1, Color("2c2119"), 6)
	for i in 4:
		var y := 0.45 + i * 0.55
		var r := 0.85 - i * 0.19
		k.lathe(Vector3(0, y, 0), [[r * 0.15, 0.08, Color("0f1c15")], [r, 0.0, Color("15271c")], [0.0, 0.95, Color("23392a")]], 9)
	return k.mesh()

static func tuft() -> ArrayMesh:
	var k := Kit.new()
	for i in 5:
		var a := i * 2.4
		var o := Vector3(cos(a), 0, sin(a)) * 0.09
		var s := Vector3(-sin(a), 0, cos(a)) * 0.03
		k.tri(o - s, o + s, o * 3.2 + Vector3(0, 0.36 + 0.07 * (i % 3), 0), Color("33421f"), o * 9.0 + Vector3(0, -9, 0))
	return k.mesh()

static func rock(seed_value: int) -> ArrayMesh:
	var key := "rock%d" % seed_value
	if _cache.has(key): return _cache[key]
	var n := FastNoiseLite.new()
	n.seed = seed_value * 77 + 5
	n.frequency = 0.55
	n.fractal_octaves = 5
	var ridge := FastNoiseLite.new()
	ridge.seed = seed_value * 13
	ridge.noise_type = FastNoiseLite.TYPE_CELLULAR
	ridge.frequency = 0.7
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var U := 44
	var V := 24
	for j in V + 1:
		for i in U + 1:
			var a := TAU * (i % U) / U
			var b := PI * j / V
			var p := Vector3(cos(a) * sin(b), cos(b), sin(a) * sin(b))
			var r := 1.0 + n.get_noise_3dv(p * 2.2) * 0.62 + ridge.get_noise_3dv(p * 2.0) * 0.28
			var q := p * r
			q.y = q.y * 1.15 if q.y > 0.0 else q.y * 0.5
			q.y += 0.10 * sin(q.y * 9.0) # broken ledges
			st.add_vertex(q)
	for j in V:
		for i in U:
			var a := j * (U + 1) + i
			for x in [a, a + U + 1, a + 1, a + 1, a + U + 1, a + U + 2]: st.add_index(x)
	st.generate_normals()
	_cache[key] = st.commit()
	return _cache[key]

static func pier() -> ArrayMesh:
	var k := Kit.new()
	var wood := Color("6b543d")
	for i in 22:
		k.box(Vector3(0, 0.95, -4.6 + i * 0.44), Vector3(1.7, 0.09, 0.38), wood.darkened(0.12 * (i % 3)))
	for i in 5:
		for x in [-0.8, 0.8]:
			k.cyl(Vector3(x, -1.5, -4.4 + i * 2.2), 0.1, 0.09, 3.0, wood.darkened(0.35), 8)
	for z in [-4.4, 0.0]:
		k.bar(Vector3(0.8, 1.0, z), Vector3(0.8, 2.5, z), 0.045, Color("20262c"))
		k.lamp(Vector3(0.8, 2.6, z), 0.13, WARM)
	k.box(Vector3(-0.4, 1.2, 2.5), Vector3(0.45, 0.4, 0.45), Color("8d7350"))
	k.box(Vector3(-0.3, 1.18, 3.2), Vector3(0.4, 0.35, 0.4), Color("a37a45"))
	return k.mesh()

static func beacon(col: Color) -> ArrayMesh:
	var k := Kit.new()
	k.lathe(Vector3.ZERO, [[0.5, -0.8, Color("6b675f")], [0.42, 0.7, Color("6b675f")], [0.22, 0.8, Color("e9e3d3")], [0.16, 2.0, Color("e9e3d3")], [0.32, 2.05, Color("20262c")], [0.32, 2.15, Color("20262c")], [0.0, 2.15, Color("20262c")]], 14)
	k.lamp(Vector3(0, 2.42, 0), 0.24, col)
	k.lathe(Vector3(0, 2.66, 0), [[0.34, 0.0, Color("20262c")], [0.0, 0.3, Color("20262c")]], 12)
	return k.mesh()

static func buoy() -> ArrayMesh:
	var k := Kit.new()
	k.lathe(Vector3.ZERO, [[0.3, -0.3, Color("a5382a")], [0.6, 0.0, Color("a5382a")], [0.55, 0.3, Color("e9e3d3")], [0.2, 0.4, Color("a5382a")], [0.0, 0.4, Color("a5382a")]], 16)
	for i in 3:
		var a := TAU * i / 3
		k.bar(Vector3(cos(a) * 0.35, 0.3, sin(a) * 0.35), Vector3(0, 1.4, 0), 0.03, Color("20262c"))
	k.lamp(Vector3(0, 1.4, 0), 0.2, WARM)
	return k.mesh()

## Open cone along -Z, length 1, end radius 1. UV.y runs from tip to end.
static func cone() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 40
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var da := Vector3(cos(a), sin(a), 0)
		var db := Vector3(cos(b), sin(b), 0)
		for e in [[da, 0.0], [db, 0.0], [db, 1.0], [da, 0.0], [db, 1.0], [da, 1.0]]:
			var d: Vector3 = e[0]
			var v: float = e[1]
			st.set_normal(d)
			st.set_uv(Vector2(0, v))
			st.add_vertex(d * lerpf(0.07, 1.0, v) + Vector3(0, 0, -v))
	return st.commit()
