class_name Sim
extends RefCounted
## Pure game rules. No nodes, no rendering, so it can be run headless by tests.
## Positions are Vector2(x, z) on the sea plane.

const BOUNDS := Rect2(-33, -35, 66, 44)
const LAMP := Vector2(-14, 11)
const HEADLAND_R := 6.5
const HARBOUR := Vector2(10, 7)
const HARBOUR_R := 4.2
const RUN_IN := 14.0 # ships start this far beyond their listed spot, out of sight
const AIM_SPEED := 55.0
const BUOY_LIFE := 12.0
const BUOY_COOLDOWN := 16.0

const TYPES := {
	"fishing": {"speed": 3.1, "turn": 1.5, "r": 0.9, "crew": 4, "label": "Fishing boat"},
	"cargo": {"speed": 2.3, "turn": 0.62, "r": 1.4, "crew": 12, "label": "Steamer"},
	"pirate": {"speed": 2.5, "turn": 0.95, "r": 1.2, "crew": 0, "label": "Wrecker"},
	"ghost": {"speed": 2.1, "turn": 0.75, "r": 1.3, "crew": 40, "label": "The Halcyon"},
}

class Ship:
	var id := 0
	var type := "fishing"
	var pos := Vector2.ZERO
	var heading := 0.0 # radians, Vector2.from_angle
	var speed := 0.0
	var state := "sailing" # sailing, docked, wrecked
	var lit := false
	var entered := false
	var turn_rate := 0.0
	func dir() -> Vector2: return Vector2.from_angle(heading)
	func spec() -> Dictionary: return Sim.TYPES[type]

var level: Dictionary
var ships: Array[Ship] = []
var events: Array[Dictionary] = []
var time := 0.0
var aim := Vector2(0, -8)
var pool_r := 5.0
var reach := 60.0
var red_on := false
var red_level := 0 # 0 = not owned
var red_charge := 1.0
var buoy_level := 0
var buoy_pos := Vector2.ZERO
var buoy_time := 0.0
var buoy_cd := 0.0
var saved := 0
var crew := 0
var lost := 0
var sunk_pirates := 0
var max_lost := 3
var over := false
var won := false
var halcyon_lost := false
var endless := false
var _spawn_i := 0
var _next_id := 1
var _endless_t := 2.0
var _rng := RandomNumberGenerator.new()

func setup(lv: Dictionary, upgrades: Dictionary = {}, seed_value := 1) -> void:
	level = lv
	_rng.seed = seed_value
	pool_r = 5.0 + 0.7 * int(upgrades.get("lens", 0))
	reach = float(lv.get("reach", 60.0)) + 5.0 * int(upgrades.get("oil", 0))
	red_level = int(upgrades.get("red", 0))
	buoy_level = int(upgrades.get("buoy", 0))
	max_lost = int(lv.get("max_lost", 3))
	endless = bool(lv.get("endless", false))

func total_ships() -> int:
	return (level.get("spawns", []) as Array).size()

func remaining() -> int:
	var n := total_ships() - _spawn_i
	for s in ships:
		if s.state == "sailing": n += 1
	return n

func stars() -> int:
	return 3 if lost == 0 else (2 if lost == 1 else 1)

func place_buoy(p: Vector2) -> bool:
	if buoy_level <= 0 or buoy_cd > 0.0: return false
	buoy_pos = p
	buoy_time = BUOY_LIFE + 5.0 * (buoy_level - 1)
	buoy_cd = buoy_time + BUOY_COOLDOWN
	events.append({"t": "buoy", "pos": p})
	return true

func buoy_r() -> float:
	return pool_r * 0.75

func step(dt: float, want: Vector2) -> void:
	if over: return
	time += dt
	aim = aim.move_toward(clamp_aim(want), AIM_SPEED * dt)
	if red_on and red_level > 0:
		red_charge -= dt / (3.0 + 2.0 * red_level)
		if red_charge <= 0.0:
			red_charge = 0.0
			red_on = false
	else:
		red_on = false
		red_charge = minf(1.0, red_charge + dt / 11.0)
	buoy_time = maxf(0.0, buoy_time - dt)
	buoy_cd = maxf(0.0, buoy_cd - dt)
	_spawn(dt)
	for s in ships:
		if s.state == "sailing": _move(s, dt)
	_ship_collisions()
	ships = ships.filter(func(s: Ship) -> bool: return s.state == "sailing")
	_check_end()

func clamp_aim(p: Vector2) -> Vector2:
	p = p.clamp(BOUNDS.position, BOUNDS.end)
	var d := p - LAMP
	return LAMP + d.limit_length(reach)

func add_ship(type: String, pos: Vector2, toward: Vector2) -> Ship:
	var s := Ship.new()
	s.id = _next_id
	_next_id += 1
	s.type = type
	s.pos = pos
	s.heading = (toward - pos).angle()
	s.speed = TYPES[type].speed
	ships.append(s)
	events.append({"t": "spawn", "ship": s})
	return s

static func approach(pos: Vector2, toward: Vector2) -> Vector2:
	return pos - (toward - pos).normalized() * RUN_IN

func _spawn(dt: float) -> void:
	if endless:
		_endless_t -= dt
		if _endless_t <= 0.0:
			_endless_t = maxf(4.2, 11.0 - time * 0.028) * _rng.randf_range(0.8, 1.2)
			var roll := _rng.randf()
			var type := "fishing"
			if time > 40.0 and roll > 0.82: type = "pirate"
			elif time > 20.0 and roll > 0.55: type = "cargo"
			for attempt in 8:
				var p := _edge_point()
				if _clear_of_ships(p, 9.0):
					var to := Vector2(_rng.randf_range(-16, 16), _rng.randf_range(-22, -6))
					add_ship(type, approach(p, to), to)
					break
		return
	var list: Array = level.spawns
	while _spawn_i < list.size() and float(list[_spawn_i][0]) <= time:
		var e: Array = list[_spawn_i]
		_spawn_i += 1
		var to := Vector2(e[4], e[5])
		add_ship(e[1], approach(Vector2(e[2], e[3]), to), to)

func _edge_point() -> Vector2:
	match _rng.randi() % 3:
		0: return Vector2(_rng.randf_range(-26, 26), -39)
		1: return Vector2(-37, _rng.randf_range(-30, -10))
		_: return Vector2(37, _rng.randf_range(-30, -10))

func _clear_of_ships(p: Vector2, d: float) -> bool:
	for s in ships:
		if s.pos.distance_to(p) < d: return false
	return true

func _move(s: Ship, dt: float) -> void:
	var sp: Dictionary = TYPES[s.type]
	var target := Vector2.INF
	var was := s.lit
	var in_main := s.pos.distance_to(aim) < pool_r
	s.lit = in_main
	if in_main:
		target = aim
	elif buoy_time > 0.0 and s.pos.distance_to(buoy_pos) < buoy_r():
		s.lit = true
		target = buoy_pos
	if s.lit and not was: events.append({"t": "lit", "ship": s})
	var stopped := in_main and red_on
	var turn: float = sp.turn
	if BOUNDS.has_point(s.pos): s.entered = true
	if target == Vector2.INF:
		if s.entered and _leaving(s) and s.pos.distance_to(HARBOUR) > 7.0:
			target = Vector2(0, -12) # tide pushes strays back in
			turn *= 0.8
		elif s.type == "pirate":
			target = HARBOUR # wreckers know the way
			turn *= 0.3
	var before := s.heading
	if target != Vector2.INF and s.pos.distance_to(target) > 0.7:
		s.heading = rotate_toward(s.heading, (target - s.pos).angle(), turn * dt)
	s.turn_rate = lerpf(s.turn_rate, angle_difference(before, s.heading) / dt, minf(1.0, dt * 4.0))
	var want: float = 0.0 if stopped else float(sp.speed)
	for b in level.get("bars", []):
		if s.pos.distance_to(Vector2(b[0], b[1])) < b[2]: want *= 0.4
	s.speed = move_toward(s.speed, want, 2.5 * dt)
	var vel := s.dir() * s.speed
	for w in level.get("whirls", []):
		var c := Vector2(w[0], w[1])
		var d := s.pos.distance_to(c)
		if d < w[2]:
			var k: float = 1.0 - d / float(w[2])
			var inward := (c - s.pos).normalized()
			vel += inward * (0.5 + 1.7 * k) + inward.orthogonal() * (0.6 + 1.4 * k)
			if d < 0.9:
				_wreck(s, "whirlpool")
				return
	s.pos += vel * dt
	if s.pos.distance_to(HARBOUR) < HARBOUR_R:
		_dock(s)
		return
	for r in hazards():
		if s.pos.distance_to(Vector2(r[0], r[1])) < r[2] + float(sp.r) * 0.6:
			_wreck(s, "rocks")
			return

## All solid circles: rocks, hidden reefs and the headland.
func hazards() -> Array:
	return level.get("rocks", []) + level.get("reefs", []) + [[LAMP.x, LAMP.y, HEADLAND_R]]

## Past the edge and not already heading back in.
func _leaving(s: Ship) -> bool:
	var inner := BOUNDS.grow(-2.0)
	var out := s.pos - s.pos.clamp(inner.position, inner.end)
	return out != Vector2.ZERO and out.normalized().dot(s.dir()) > -0.3

func _ship_collisions() -> void:
	for i in ships.size():
		for j in range(i + 1, ships.size()):
			var a := ships[i]
			var b := ships[j]
			if a.state != "sailing" or b.state != "sailing": continue
			if a.pos.distance_to(b.pos) < (float(a.spec().r) + float(b.spec().r)) * 0.8:
				_wreck(a, "collision")
				_wreck(b, "collision")

func _dock(s: Ship) -> void:
	s.state = "docked"
	if s.type == "pirate":
		lost += 1
		events.append({"t": "raid", "ship": s})
	else:
		saved += 1
		crew += int(s.spec().crew)
		events.append({"t": "dock", "ship": s})

func _wreck(s: Ship, cause: String) -> void:
	s.state = "wrecked"
	if s.type == "pirate":
		sunk_pirates += 1
		crew += 5 # bounty
	else:
		lost += 1
	events.append({"t": "wreck", "ship": s, "cause": cause})
	if s.type == "ghost":
		lost = max_lost
		halcyon_lost = true

func _check_end() -> void:
	if lost >= max_lost:
		over = true
		won = false
	elif not endless and remaining() == 0:
		over = true
		won = true
	if over: events.append({"t": "end", "won": won})
