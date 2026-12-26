class_name Wakes
extends Node2D
## Draws ship trails into a texture that the ocean shader reads as foam.

const LIFE := 6.0
const PX := 1024.0 / 84.0
var trails := {} # id -> {pts: [[pos, dir, age, strength]], w: width}

func feed(id: int, pos: Vector2, dir: Vector2, width: float, strength: float) -> void:
	if not trails.has(id): trails[id] = {"pts": [], "w": width}
	var pts: Array = trails[id].pts
	if pts.is_empty() or (pts[-1][0] as Vector2).distance_to(pos) > 0.35:
		pts.append([pos, dir, 0.0, strength])

func tick(dt: float) -> void:
	for id in trails.keys():
		var pts: Array = trails[id].pts
		for p in pts: p[2] += dt
		while not pts.is_empty() and pts[0][2] > LIFE: pts.pop_front()
		if pts.is_empty(): trails.erase(id)
	queue_redraw()

func clear() -> void:
	trails.clear()
	queue_redraw()

func _map(p: Vector2) -> Vector2: return (p - Vector2(-42, -46)) * PX

## One stretch of a ribbon. Neighbours share an edge, so no seams or stripes show.
func _band(a: Vector2, na: Vector2, wa: float, ca: float, b: Vector2, nb: Vector2, wb: float, cb: float) -> void:
	for f in [-1.0, 1.0]: # solid in the middle, feathered to nothing at the sides
		var q := PackedVector2Array([_map(a), _map(b), _map(b + nb * wb * f), _map(a + na * wa * f)])
		if absf((q[1] - q[0]).cross(q[3] - q[0])) < 0.05: continue
		draw_primitive(q, PackedColorArray([Color(1, 1, 1, ca), Color(1, 1, 1, cb), Color(1, 1, 1, 0), Color(1, 1, 1, 0)]), PackedVector2Array())

func _draw() -> void:
	for id in trails:
		var pts: Array = trails[id].pts
		var w: float = trails[id].w
		for i in range(1, pts.size()):
			var v := []
			for p in [pts[i - 1], pts[i]]:
				var k: float = 1.0 - float(p[2]) / LIFE
				v.append([p[0], (p[1] as Vector2).orthogonal(), float(p[2]), k * k * float(p[3])])
			var a: Array = v[0]
			var b: Array = v[1]
			_band(a[0], a[1], w * 0.55 + a[2] * 0.2, a[3] * 0.75, b[0], b[1], w * 0.55 + b[2] * 0.2, b[3] * 0.75)
			for f in [-1.0, 1.0]:
				var oa: Vector2 = a[0] + a[1] * f * (w * 0.4 + a[2] * 0.42)
				var ob: Vector2 = b[0] + b[1] * f * (w * 0.4 + b[2] * 0.42)
				_band(oa, a[1], 0.32, a[3], ob, b[1], 0.32, b[3])
