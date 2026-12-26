class_name ShipView
extends Node3D

const SCALE := 1.6
var ship: Sim.Ship
var body := MeshInstance3D.new()
var light := OmniLight3D.new()
var smoke: GPUParticles3D
var ghost_mat: ShaderMaterial
var phase := "sail" # sail, sink, dock
var t := 0.0
var glow := 0.0
var pos2 := Vector2.ZERO
var head := 0.0
var berth := Vector2.ZERO

func setup(s: Sim.Ship, world: World) -> void:
	ship = s
	body.mesh = Kit.ship(s.type)
	add_child(body)
	scale = Vector3.ONE * SCALE
	light.light_color = Color(1.0, 0.3, 0.15) if s.type == "pirate" else Color(1.0, 0.7, 0.38)
	light.omni_range = 7.0
	light.light_energy = 1.4
	light.light_volumetric_fog_energy = 0.4
	light.position = Vector3(0.3, 2.4, 0)
	add_child(light)
	pos2 = s.pos
	head = s.heading
	if s.type == "ghost":
		ghost_mat = ShaderMaterial.new()
		ghost_mat.shader = preload("res://shaders/ghost.gdshader")
		ghost_mat.set_shader_parameter("noise", world.noise_tex)
		body.material_override = ghost_mat
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		light.light_color = Color(0.45, 0.85, 1.0)
	if s.type == "cargo":
		smoke = world.make_smoke(0.55, 26)
		smoke.position = Vector3(-2.0, 2.85, 0)
		add_child(smoke)

## Returns false once the view has finished and can be freed.
func tick(dt: float, w: World) -> bool:
	t += dt
	var sink := 0.0
	var fade := 1.0
	match phase:
		"sail":
			pos2 = ship.pos
			head = ship.heading
			w.wakes.feed(ship.id, pos2 - Vector2.from_angle(head) * 1.2, Vector2.from_angle(head), float(ship.spec().r), clampf(ship.speed / 2.4, 0.0, 1.0))
		"dock":
			var to := berth - pos2
			if to.length() > 0.3:
				head = rotate_toward(head, to.angle(), dt * 1.6)
				pos2 += Vector2.from_angle(head) * minf(2.2, 0.5 + to.length() * 0.6) * dt
			if t > 5.0: fade = 1.0 - smoothstep(5.0, 6.5, t)
			if t > 6.5: return false
		"sink":
			sink = t
			pos2 += Vector2.from_angle(head) * maxf(0.0, 1.2 - t) * dt
			if t > 5.0: return false
	var d := Vector2.from_angle(head)
	var h0 := w.wave_height(pos2)
	var hf := w.wave_height(pos2 + d * 1.6)
	var hs := w.wave_height(pos2 + d.orthogonal() * 0.8)
	position = Vector3(pos2.x, h0 * 0.8 - sink * 0.55, pos2.y)
	var roll := (hs - h0) * 0.7 - ship.turn_rate * 0.16 + sin(w.wtime * 1.3 + ship.id) * 0.045
	var pitch := (hf - h0) * 0.5 + sin(w.wtime * 1.7 + ship.id * 2.0) * 0.03
	rotation = Vector3.ZERO
	basis = (Basis(Vector3.UP, -head) * Basis(Vector3.BACK, pitch + sink * 0.22) * Basis(Vector3.RIGHT, roll + sink * 0.3)).scaled(Vector3.ONE * SCALE * maxf(0.01, fade))
	glow = move_toward(glow, 1.0 if ship.lit and phase == "sail" else 0.0, dt * 1.6)
	light.light_energy = (1.3 + glow * 0.8 + 0.12 * sin(w.wtime * 9.0 + ship.id)) * (1.0 if phase != "sink" else maxf(0.0, 1.0 - t)) * fade
	if ghost_mat != null:
		var v := 0.07 + 0.9 * glow if phase == "sail" else (1.0 if phase == "dock" else maxf(0.0, 1.0 - t * 0.4))
		ghost_mat.set_shader_parameter("vis", v * fade)
		ghost_mat.set_shader_parameter("wtime", w.wtime)
		light.light_energy = 0.15 + glow * 2.0
	if smoke != null: smoke.emitting = phase == "sail"
	return true
