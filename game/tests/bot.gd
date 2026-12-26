class_name Bot
extends RefCounted
## Plays the game using only the light, with the same limits as a player.
## Reacts a few times a second and moves the light at the normal speed.

const CELL := 1.0
var sim: Sim
var grid := AStarGrid2D.new()
var focus: Sim.Ship
var think := 0.0
var want := Vector2(0, -8)
var reaction := 0.25

func _init(s: Sim) -> void:
	sim = s
	grid.region = Rect2i(-38, -40, 77, 51)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for y in range(-40, 11):
		for x in range(-38, 39):
			var p := Vector2(x, y)
			var c := Vector2i(x, y)
			for r in sim.hazards():
				var d := p.distance_to(Vector2(r[0], r[1])) - float(r[2])
				if d < 1.6: grid.set_point_solid(c)
				elif d < 4.0: grid.set_point_weight_scale(c, maxf(grid.get_point_weight_scale(c), 5.0 - d))
			for w in sim.level.get("whirls", []):
				var d := p.distance_to(Vector2(w[0], w[1]))
				if d < w[2] * 0.75: grid.set_point_solid(c)
				elif d < w[2] + 1.5: grid.set_point_weight_scale(c, 4.0)

func _free(p: Vector2) -> Vector2i:
	var c := Vector2i(p.round()).clamp(Vector2i(-38, -40), Vector2i(38, 10))
	if not grid.is_point_solid(c): return c
	for rad in range(1, 8):
		for dy in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				var q := (c + Vector2i(dx, dy)).clamp(Vector2i(-38, -40), Vector2i(38, 10))
				if not grid.is_point_solid(q): return q
	return c

func _waypoint(s: Sim.Ship) -> Vector2:
	if s.type == "pirate":
		var best := Vector2.ZERO
		var bd := INF
		for r in sim.level.rocks:
			var p := Vector2(r[0], r[1])
			var off := absf(angle_difference(s.heading, (p - s.pos).angle()))
			var d := s.pos.distance_to(p) + off * 6.0
			if d < bd:
				bd = d
				best = p
		return best
	var path := grid.get_point_path(_free(s.pos), _free(Sim.HARBOUR))
	if path.size() < 2: return Sim.HARBOUR
	return path[mini(path.size() - 1, 5)]

## Seconds until trouble if the ship is left in the dark.
func _danger(s: Sim.Ship) -> float:
	var p := s.pos
	for i in 48:
		var t := i * 0.25
		p = s.pos + s.dir() * float(s.spec().speed) * t
		if s.type == "pirate":
			if s.pos.distance_to(Sim.HARBOUR) < 16.0: return 1.0
			for r in sim.level.rocks:
				if p.distance_to(Vector2(r[0], r[1])) < r[2]: return 20.0
			continue
		if p.distance_to(Sim.HARBOUR) < Sim.HARBOUR_R * 0.8: return 99.0
		for r in sim.hazards():
			if p.distance_to(Vector2(r[0], r[1])) < r[2] + 1.6: return t
		for w in sim.level.get("whirls", []):
			if p.distance_to(Vector2(w[0], w[1])) < w[2]: return t
		for o in sim.ships:
			if o != s and p.distance_to(o.pos + o.dir() * o.speed * t) < 3.4: return t
	return 9.0 + s.pos.distance_to(Sim.HARBOUR) * 0.15

func act(dt: float) -> Vector2:
	think -= dt
	if think > 0.0: return want
	think = reaction
	var best: Sim.Ship = null
	var score := INF
	for s in sim.ships:
		if s.state != "sailing" or s.pos.distance_to(Sim.LAMP) > sim.reach + sim.pool_r * 0.6: continue
		var v := _danger(s)
		if v > 90.0: continue
		if s == focus: v -= 1.5
		if v < score:
			score = v
			best = s
	focus = best
	if focus != null:
		var to := (_waypoint(focus) - focus.pos).normalized()
		want = focus.pos + to * sim.pool_r * 0.75
	return want
