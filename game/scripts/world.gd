class_name World
extends Node3D
## Everything you see in 3D: sea, sky, shore, lighthouse, ships and effects.

const LAMP_Y := 3.2 + 11.85
const WARM := Color(1.0, 0.86, 0.6)
const RED := Color(1.0, 0.12, 0.07)
const HOUSES := [[3.0, 18.5], [6.6, 20.2], [10.2, 19.6], [13.9, 20.3], [17.6, 18.6], [21.4, 17.6], [25.2, 18.8], [0.2, 22.2], [4.6, 24.6], [8.6, 25.0], [12.6, 24.6], [16.4, 24.0], [20.2, 22.6], [24.2, 23.6], [28.8, 21.5], [2.4, 28.8], [6.8, 29.6], [11.2, 29.4], [15.6, 28.8], [19.8, 27.6]]

var cam := Camera3D.new()
var env := Environment.new()
var sea_mat := ShaderMaterial.new()
var sky_mat := ShaderMaterial.new()
var rock_mat := ShaderMaterial.new()
var land_mat := ShaderMaterial.new()
var leaf_mat := ShaderMaterial.new()
var beam_mat := ShaderMaterial.new()
var noise_tex: NoiseTexture2D
var nrm_tex: NoiseTexture2D
var foam_tex: NoiseTexture2D
var wakes := Wakes.new()
var spot := SpotLight3D.new()
var pool_light := SpotLight3D.new()
var beam := MeshInstance3D.new()
var halo_mat: StandardMaterial3D # phone renderer only
var moon := DirectionalLight3D.new()
var bolt := DirectionalLight3D.new()
var buoy_node := MeshInstance3D.new()
var buoy_light := OmniLight3D.new()
var rocks := Node3D.new()
var houses: Array[MeshInstance3D] = []
var views: Array[ShipView] = []
var wtime := 0.0
var swell := 0.8
var storm := 0.2
var fog := 0.2
var rain := 0.0
var flash := 0.0
var dawn := 0.0
var shake := 0.0
var red_mix := 0.0
var beam_on := 1.0
var aim := Vector2(0, -8)
var pool_r := 5.0
var whirls: Array = []
var cam_mode := "menu"
var _cam_fit := Vector2.ZERO
var _cam_pos := Vector3.ZERO
var _next_flash := 6.0
var _flash_t := 9.0
var _thunder := -1.0
var _berth := 0
var _coast := FastNoiseLite.new()
var quality := 2
signal ready_to_show

func _ready() -> void:
	_coast.seed = 11
	_coast.frequency = 0.045
	_coast.fractal_octaves = 5
	_textures()
	_environment()
	_sea()
	_shore()
	_lamp()
	add_child(rocks)
	add_child(cam)
	cam.current = true
	cam.far = 400.0
	set_quality(int(Save.data.quality) if not OS.has_feature("mobile") else mini(1, int(Save.data.quality)))
	var waited := 0
	while waited < 600 and [noise_tex, nrm_tex, foam_tex].any(func(t: NoiseTexture2D) -> bool: return t.get_image() == null):
		waited += 1
		await get_tree().process_frame
	ready_to_show.emit()

func _noise(seed_value: int, freq: float, type: int, normal: bool) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = freq
	n.noise_type = type
	n.fractal_octaves = 5
	var t := NoiseTexture2D.new()
	t.width = 512
	t.height = 512
	t.seamless = true
	t.seamless_blend_skirt = 0.3
	t.generate_mipmaps = true
	t.as_normal_map = normal
	t.bump_strength = 7.0
	t.noise = n
	return t

func _textures() -> void:
	noise_tex = _noise(3, 0.008, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, false)
	nrm_tex = _noise(5, 0.014, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, true)
	foam_tex = _noise(9, 0.022, FastNoiseLite.TYPE_CELLULAR, false)
	(foam_tex.noise as FastNoiseLite).cellular_return_type = FastNoiseLite.RETURN_DISTANCE

## True on the desktop renderer, false on the lighter one phones use.
func _full() -> bool: return RenderingServer.get_current_rendering_method() == "forward_plus"

func _environment() -> void:
	sky_mat.shader = preload("res://shaders/sky.gdshader")
	sky_mat.set_shader_parameter("noise", noise_tex)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256 if _full() else Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	env.tonemap_exposure = 1.25
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(1, 0.6)
	env.set_glow_level(3, 1.0)
	env.set_glow_level(5, 0.7)
	env.fog_enabled = true
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.1
	env.volumetric_fog_length = 130.0
	env.volumetric_fog_anisotropy = 0.35
	env.volumetric_fog_ambient_inject = 0.0
	env.volumetric_fog_sky_affect = 0.0
	env.volumetric_fog_albedo = Color(0.8, 0.88, 0.95)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	moon.shadow_enabled = true
	if not _full():
		moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		RenderingServer.directional_shadow_atlas_set_size(2048, true)
	moon.directional_shadow_max_distance = 130.0
	moon.light_volumetric_fog_energy = 0.15
	add_child(moon)
	bolt.light_color = Color(0.75, 0.84, 1.0)
	bolt.light_energy = 0.0
	bolt.rotation_degrees = Vector3(-55, 35, 0)
	bolt.light_volumetric_fog_energy = 0.3
	add_child(bolt)

func set_quality(q: int) -> void:
	quality = q
	var full := _full()
	if not full: # the phone renderer has less headroom above white
		env.glow_hdr_threshold = 0.75
		env.glow_intensity = 1.5
		env.glow_bloom = 0.06
	env.volumetric_fog_enabled = q >= 1 and full
	env.ssao_enabled = q >= 2 and full
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.2
	env.ssil_enabled = q >= 2 and full
	var scale_3d: float = [0.7, 0.9, 1.0][q]
	if OS.has_feature("mobile"): # phones have far more pixels than they can light
		scale_3d = clampf([600.0, 800.0, 1080.0][q] / maxf(1.0, get_window().size.y), 0.35, 1.0)
	get_viewport().scaling_3d_scale = scale_3d
	get_viewport().msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
	spot.shadow_enabled = q >= 1

func _sea() -> void:
	sea_mat.shader = preload("res://shaders/ocean.gdshader")
	sea_mat.set_shader_parameter("nrm_a", nrm_tex)
	sea_mat.set_shader_parameter("foam_tex", foam_tex)
	var vp := SubViewport.new()
	vp.size = Vector2i(1024, 1024)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.size = Vector2(1024, 1024)
	vp.add_child(black)
	vp.add_child(wakes)
	sea_mat.set_shader_parameter("wake_map", vp.get_texture())
	var near := PlaneMesh.new()
	near.size = Vector2(120, 100)
	near.subdivide_width = 260 if _full() else 130
	near.subdivide_depth = 216 if _full() else 108
	_plane(near, Vector3(0, 0, -20))
	# four coarse skirts out to the horizon
	for e in [[Vector2(500, 200), Vector3(0, 0, -170)], [Vector2(500, 120), Vector3(0, 0, 90)], [Vector2(190, 100), Vector3(-155, 0, -20)], [Vector2(190, 100), Vector3(155, 0, -20)]]:
		var far := PlaneMesh.new()
		far.size = e[0]
		var cell := 2.5 if _full() else 5.0
		far.subdivide_width = int(e[0].x / cell)
		far.subdivide_depth = int(e[0].y / cell)
		_plane(far, e[1] + Vector3(0, -0.05, 0))

func _plane(m: PlaneMesh, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = sea_mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 4.0
	add_child(mi)

func land_h(x: float, z: float) -> float:
	var n := _coast.get_noise_2d(x * 2.0, z * 2.0)
	var c := 12.6 + 2.4 * _coast.get_noise_2d(x * 1.5, 40.0)
	c = lerpf(c, 16.6, smoothstep(6.8, 4.4, absf(x - 10.0)))
	c -= 11.0 * smoothstep(36.0, 62.0, absf(x))
	var d := z - c + n * 1.4
	var h := maxf(-3.0, d * 0.7) if d < 0.0 else 1.9 * smoothstep(0.0, 3.2, d) + d * 0.045
	h += smoothstep(13.0, 48.0, d) * (12.0 + 16.0 * _coast.get_noise_2d(x * 0.8 + 90.0, z * 0.8))
	h += smoothstep(30.0, 60.0, absf(x)) * smoothstep(0.0, 9.0, d) * (3.5 + 5.0 * n)
	var r := Vector2(x, z).distance_to(Sim.LAMP) + n * 2.4
	return maxf(h, lerpf(3.2 + n * 0.3, -3.0, smoothstep(4.2, 7.0, r)))

func _shore() -> void:
	for m in [rock_mat, land_mat]:
		m.shader = preload("res://shaders/rock.gdshader")
		m.set_shader_parameter("noise", noise_tex)
		m.set_shader_parameter("nrm", nrm_tex)
	land_mat.set_shader_parameter("grass", 1.0)
	leaf_mat.shader = preload("res://shaders/foliage.gdshader")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 250
	var nz := 118
	var cell := 0.68
	for j in nz + 1:
		for i in nx + 1:
			var x := (i - nx * 0.5) * cell
			var z := -4.0 + j * cell
			st.add_vertex(Vector3(x, land_h(x, z), z))
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			for k in [a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1]: st.add_index(k)
	st.generate_normals()
	_mesh(st.commit(), Vector3.ZERO, land_mat)
	var img := Image.create(256, 128, false, Image.FORMAT_R8)
	for j in 128:
		for i in 256:
			var h := land_h(-60.0 + 120.0 * (i + 0.5) / 256.0, -10.0 + 60.0 * (j + 0.5) / 128.0)
			img.set_pixel(i, j, Color(clampf((h + 3.0) / 4.0, 0, 1), 0, 0))
	sea_mat.set_shader_parameter("shore_map", ImageTexture.create_from_image(img))

	_mesh(Kit.lighthouse(), Vector3(Sim.LAMP.x, 3.2, Sim.LAMP.y))
	var cottage := _mesh(Kit.house(0, true), Vector3(Sim.LAMP.x - 3.4, 3.25, Sim.LAMP.y + 1.4))
	cottage.rotation.y = 0.5
	_glow_at(Vector3(Sim.LAMP.x - 3.0, 4.6, Sim.LAMP.y - 0.6), 6.0, 0.9)
	for i in HOUSES.size():
		var p := Vector2(HOUSES[i][0], HOUSES[i][1])
		var m := _mesh(Kit.house(i, false), Vector3(p.x, land_h(p.x, p.y) + 0.15, p.y))
		m.rotation.y = sin(i * 5.3) * 0.28
		m.scale = Vector3.ONE * 1.12
		houses.append(m)
	refresh_village()
	for p in [Vector3(5.5, 3.4, 16.6), Vector3(14.6, 3.4, 16.8), Vector3(22.0, 4.2, 16.0)]: _glow_at(p, 8.0, 1.6)
	for i in [1, 3, 5, 8, 11, 14]:
		var sm := make_smoke(0.5, 14)
		sm.position = houses[i].position + Vector3(0.6, 3.6, 0.2)
		add_child(sm)
	for x in [7.6, 12.4]: _mesh(Kit.pier(), Vector3(x, 0, 15.4))
	# harbour arms, each ending in a beacon
	for side in [-1.0, 1.0]:
		for i in 15:
			var f := i / 14.0
			var q := Vector3(10.0 + side * (6.6 + 0.9 * sin(f * 3.0)), 0.05, 8.8 + f * 6.6)
			_rock(self, i % 5, q + Vector3(0.25 * sin(i * 7.0), 0, 0), Vector3(0.95, 0.85, 0.95) * (0.85 + 0.25 * sin(i * 3.7)), i * 1.9)
		var b := Vector3(10.0 + side * 6.6, 0.6, 8.6)
		_mesh(Kit.beacon(Color(0.4, 1.0, 0.6) if side > 0 else Color(1.0, 0.4, 0.25)), b)
		_glow_at(b + Vector3(0, 2.6, -0.3), 8.0, 1.6, Color(0.4, 1.0, 0.6) if side > 0 else Color(1.0, 0.45, 0.25))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 26: # boulders under the headland
		var a := rng.randf() * TAU
		var r := rng.randf_range(5.0, 6.6)
		var p := Sim.LAMP + Vector2.from_angle(a) * r
		if p.y < 14.5: _rock(self, i % 5, Vector3(p.x, 0.1, p.y), Vector3.ONE * rng.randf_range(0.5, 1.25), a * 3.0)
	var trees: Array[Transform3D] = []
	var grass: Array[Transform3D] = []
	while trees.size() < 520:
		var p := Vector2(rng.randf_range(-78, 78), rng.randf_range(12, 72))
		var h := land_h(p.x, p.y)
		if h < 2.2 or p.distance_to(Sim.LAMP) < 7.5 or Rect2(-3, 10, 36, 21).has_point(p) or _coast.get_noise_2d(p.x * 2.5, p.y * 2.5) < -0.12: continue
		trees.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.9)), Vector3(p.x, h, p.y)))
	while grass.size() < (9000 if _full() else 3500):
		var p := Vector2(rng.randf_range(-30, 32), rng.randf_range(5, 32))
		var h := land_h(p.x, p.y)
		if h < 1.7 or p.distance_to(Sim.LAMP) < 2.6: continue
		grass.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.5)), Vector3(p.x, h - 0.03, p.y)))
	_multi(Kit.pine(), trees, true)
	_multi(Kit.tuft(), grass, false)

func _multi(mesh: Mesh, xfs: Array[Transform3D], shadow: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size(): mm.set_instance_transform(i, xfs[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = leaf_mat
	if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _mesh(m: Mesh, at: Vector3, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = at
	mi.material_override = mat
	add_child(mi)
	return mi

func _glow_at(p: Vector3, radius: float, energy: float, col := Color(1.0, 0.66, 0.34)) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = p
	l.omni_range = radius
	l.light_energy = energy
	l.light_color = col
	add_child(l)
	return l

func _rock(parent: Node, variant: int, p: Vector3, s: Vector3, yaw: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Kit.rock(variant)
	mi.material_override = rock_mat
	mi.position = p
	mi.scale = s
	mi.rotation.y = yaw
	parent.add_child(mi)

## More windows light up as more sailors are brought home.
func refresh_village() -> void:
	var lit := mini(HOUSES.size(), 8 + int(Save.data.rescued) / 14)
	for i in houses.size():
		houses[(i * 7) % houses.size()].mesh = Kit.house((i * 7) % houses.size() % 12, i < lit)

func _lamp() -> void:
	for l in [spot, pool_light]:
		add_child(l)
		l.light_color = WARM
	spot.position = Vector3(Sim.LAMP.x, LAMP_Y, Sim.LAMP.y)
	spot.spot_range = 95.0
	spot.spot_attenuation = 0.35
	spot.spot_angle_attenuation = 0.8
	spot.shadow_bias = 0.05
	spot.light_cull_mask = 1
	pool_light.spot_range = 30.0
	pool_light.spot_attenuation = 0.2
	pool_light.spot_angle_attenuation = 0.7
	pool_light.light_volumetric_fog_energy = 0.0
	if RenderingServer.get_current_rendering_method() != "forward_plus":
		var halo := _sprite(9.0, true) # stands in for bloom on phones
		halo_mat = halo.material
		halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		var g := (halo_mat.albedo_texture as GradientTexture2D).gradient
		for i in range(1, 8): # soft falloff with no visible edge
			g.add_point(i / 8.0, Color(1, 1, 1, pow(1.0 - i / 8.0, 3.2)))
		_mesh(halo, spot.position).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.mesh = Kit.cone()
	beam_mat.shader = preload("res://shaders/beam.gdshader")
	beam_mat.set_shader_parameter("noise", noise_tex)
	beam.material_override = beam_mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	buoy_node.mesh = Kit.buoy()
	buoy_node.visible = false
	add_child(buoy_node)
	buoy_light.light_color = Color(1.0, 0.62, 0.28)
	buoy_light.omni_range = 9.0
	buoy_light.light_energy = 3.0
	buoy_light.position.y = 2.0
	buoy_node.add_child(buoy_light)

func load_level(lv: Dictionary) -> void:
	beam_on = 1.0
	clear_ships()
	for c in rocks.get_children(): c.queue_free()
	var spots: Array[Vector4] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(lv.name)
	for r in lv.get("rocks", []):
		spots.append(Vector4(r[0], r[1], r[2], 0))
		var rad: float = r[2]
		_rock(rocks, rng.randi() % 5, Vector3(r[0], -0.1, r[1]), Vector3(rad * 0.8, rad * rng.randf_range(0.95, 1.35), rad * 0.8), rng.randf() * TAU)
		for i in rng.randi_range(4, 6):
			var a := rng.randf() * TAU
			var s := rng.randf_range(0.22, 0.45) * rad
			_rock(rocks, rng.randi() % 5, Vector3(r[0] + cos(a) * (rad - s * 0.6), -0.1, r[1] + sin(a) * (rad - s * 0.6)), Vector3(s, s * rng.randf_range(0.9, 1.7), s), a * 5.0)
	for r in lv.get("reefs", []): spots.append(Vector4(r[0], r[1], r[2], 1))
	for r in lv.get("bars", []): spots.append(Vector4(r[0], r[1], r[2], 2))
	whirls = lv.get("whirls", [])
	for r in whirls: spots.append(Vector4(r[0], r[1], r[2], 3))
	sea_mat.set_shader_parameter("spot_count", spots.size())
	spots.resize(32)
	sea_mat.set_shader_parameter("spots", spots)
	storm = lv.get("storm", 0.0)
	fog = lv.get("fog", 0.2)
	rain = lv.get("rain", 0.0)
	dawn = 0.0
	Sound.weather(storm, rain)

func clear_ships() -> void:
	for v in views: v.queue_free()
	views.clear()
	wakes.clear()

func add_ship(s: Sim.Ship) -> void:
	var v := ShipView.new()
	v.setup(s, self)
	add_child(v)
	views.append(v)

func view_of(s: Sim.Ship) -> ShipView:
	for v in views:
		if v.ship == s: return v
	return null

func dock(s: Sim.Ship) -> void:
	var v := view_of(s)
	if v == null: return
	v.phase = "dock"
	v.t = 0.0
	v.berth = Vector2([9.3, 10.7, 6.0, 14.0][_berth % 4], 14.0)
	_berth += 1
	burst(Vector3(s.pos.x, 1.0, s.pos.y), Color(1.0, 0.75, 0.4), 40, 4.0, true)

func wreck(s: Sim.Ship) -> void:
	var v := view_of(s)
	if v == null: return
	v.phase = "sink"
	v.t = 0.0
	shake = 1.0
	burst(Vector3(s.pos.x, 0.4, s.pos.y), Color(0.75, 0.85, 0.92), 90, 7.5, false)
	burst(Vector3(s.pos.x, 0.8, s.pos.y), Color(0.42, 0.30, 0.2), 26, 6.0, false)

func burst(p: Vector3, col: Color, n: int, speed: float, sparks: bool) -> void:
	var g := GPUParticles3D.new()
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.UP
	m.spread = 55.0
	m.initial_velocity_min = speed * 0.35
	m.initial_velocity_max = speed
	m.gravity = Vector3(0, -2.0 if sparks else -9.0, 0)
	m.scale_min = 0.4
	m.scale_max = 1.3
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.9
	m.color_ramp = _ramp(col)
	g.process_material = m
	g.draw_pass_1 = _sprite(0.13 if sparks else 0.34, sparks)
	g.amount = n
	g.lifetime = 1.9
	g.one_shot = true
	g.explosiveness = 0.92
	g.position = p
	add_child(g)
	g.emitting = true
	g.finished.connect(g.queue_free)

func _ramp(col: Color) -> GradientTexture1D:
	var gr := Gradient.new()
	gr.set_color(0, col)
	gr.set_color(1, Color(col, 0.0))
	var t := GradientTexture1D.new()
	t.gradient = gr
	return t

func _sprite(size: float, additive: bool) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(0.5, 0.0)
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color.WHITE)
	g.gradient.set_color(1, Color(1, 1, 1, 0))
	m.albedo_texture = g
	if additive:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(3, 3, 3)
	q.material = m
	return q

func make_smoke(size: float, n: int) -> GPUParticles3D:
	var g := GPUParticles3D.new()
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(0.2, 1, 0.1)
	m.spread = 9.0
	m.initial_velocity_min = 0.6
	m.initial_velocity_max = 1.1
	m.gravity = Vector3(0.45, 0.15, 0.2)
	m.scale_min = 0.8
	m.scale_max = 1.6
	var c := Curve.new()
	c.add_point(Vector2(0, 0.35))
	c.add_point(Vector2(1, 2.2))
	c.max_value = 2.5
	var ct := CurveTexture.new()
	ct.curve = c
	m.scale_curve = ct
	m.color_ramp = _ramp(Color(0.5, 0.52, 0.56, 0.4))
	g.process_material = m
	g.draw_pass_1 = _sprite(size, false)
	g.amount = n
	g.lifetime = 3.2
	return g

func wave_height(p: Vector2) -> float:
	var h := 0.28 * sin((p.x * 0.8 + p.y * 0.6) * 0.22 + wtime * 0.9)
	h += 0.16 * sin((p.x * -0.5 + p.y * 0.866) * 0.37 + wtime * 1.25)
	h += 0.09 * sin((p.x * 0.98 - p.y * 0.17) * 0.61 + wtime * 1.7)
	h += 0.045 * sin((p.x * 0.2 + p.y * 0.98) * 1.05 + wtime * 2.4)
	h *= swell
	for w in whirls:
		var d: float = p.distance_to(Vector2(w[0], w[1])) / float(w[2])
		h -= 2.2 * exp(-d * d * 7.0)
	return h

func strike() -> void:
	_flash_t = 0.0
	_thunder = randf_range(0.5, 1.6)

func tick(dt: float, sim: Sim) -> void:
	wtime += dt
	swell = lerpf(swell, 0.65 + 0.75 * storm * (1.0 - dawn), dt * 0.5)
	if storm > 0.05 and dawn < 0.1:
		_next_flash -= dt
		if _next_flash <= 0.0:
			_next_flash = randf_range(4.0, 9.0) / (0.5 + storm * 0.7)
			strike()
	_flash_t += dt
	flash = 0.0
	if _flash_t < 1.6:
		flash = exp(-_flash_t * 9.0) + 0.75 * exp(-absf(_flash_t - 0.22) * 14.0) + 0.3 * exp(-_flash_t * 2.6)
	if _thunder > 0.0:
		_thunder -= dt
		if _thunder <= 0.0: Sound.play("thunder", 0.35 + 0.5 * storm, randf_range(0.85, 1.1))
	if sim != null:
		aim = sim.aim
		pool_r = sim.pool_r
		red_mix = move_toward(red_mix, 1.0 if sim.red_on else 0.0, dt * 6.0)
		buoy_node.visible = sim.buoy_time > 0.0
		buoy_node.position = Vector3(sim.buoy_pos.x, wave_height(sim.buoy_pos), sim.buoy_pos.y)
		buoy_node.rotation = Vector3(sin(wtime * 1.4) * 0.12, 0, cos(wtime * 1.7) * 0.12)
		buoy_light.light_energy = 3.0 * minf(1.0, sim.buoy_time)
		sea_mat.set_shader_parameter("buoy", Vector3(sim.buoy_pos.x, sim.buoy_pos.y, sim.buoy_r() * minf(1.0, sim.buoy_time)))
	else:
		buoy_node.visible = false
		red_mix = move_toward(red_mix, 0.0, dt * 6.0)
		sea_mat.set_shader_parameter("buoy", Vector3.ZERO)
	var keep: Array[ShipView] = []
	for v in views:
		if v.tick(dt, self): keep.append(v)
		else: v.queue_free()
	views = keep
	wakes.tick(dt)
	_apply(dt)

func _apply(dt: float) -> void:
	var col := WARM.lerp(RED, red_mix)
	var on := beam_on * (1.0 - dawn * 0.9)
	var target := Vector3(aim.x, 0, aim.y)
	var to := target - spot.position
	var dist := to.length()
	spot.look_at(target, Vector3.UP)
	spot.spot_angle = rad_to_deg(atan(pool_r * 0.85 / dist))
	spot.light_color = col
	spot.light_energy = 9.0 * on
	spot.light_volumetric_fog_energy = 5.0
	pool_light.position = target + Vector3(0, 17, 0.01)
	pool_light.look_at(target, Vector3.FORWARD)
	pool_light.spot_angle = rad_to_deg(atan(pool_r * 1.1 / 17.0))
	pool_light.light_color = col
	pool_light.light_energy = 3.4 * on
	if halo_mat != null: halo_mat.albedo_color = Color(0.85, 0.62, 0.34) * on
	beam.position = spot.position
	beam.basis = spot.basis.orthonormalized() * Basis.from_scale(Vector3(pool_r * 0.85, pool_r * 0.85, dist))
	beam_mat.set_shader_parameter("color", col)
	beam_mat.set_shader_parameter("strength", (0.30 if env.volumetric_fog_enabled else 0.40) * on)
	beam_mat.set_shader_parameter("wtime", wtime)
	for m in [sea_mat, sky_mat]:
		m.set_shader_parameter("wtime", wtime)
		m.set_shader_parameter("flash", flash)
		m.set_shader_parameter("dawn", dawn)
	sky_mat.set_shader_parameter("storm", lerpf(0.25 + 0.75 * storm, 0.15, dawn))
	sea_mat.set_shader_parameter("swell", swell)
	sea_mat.set_shader_parameter("rain", rain * (1.0 - dawn))
	sea_mat.set_shader_parameter("aim", target)
	sea_mat.set_shader_parameter("pool_r", pool_r)
	sea_mat.set_shader_parameter("pool_on", on)
	sea_mat.set_shader_parameter("pool_color", col)
	leaf_mat.set_shader_parameter("wtime", wtime)
	leaf_mat.set_shader_parameter("wind", 0.4 + storm)
	bolt.light_energy = flash * 1.5
	moon.light_color = Color(0.55, 0.70, 0.95).lerp(Color(1.0, 0.62, 0.38), dawn)
	moon.light_energy = lerpf(0.75 - 0.2 * storm, 2.1, dawn)
	moon.light_specular = lerpf(0.22, 0.8, dawn)
	moon.look_at_from_position(Vector3.ZERO, -Vector3(0.45, 0.75, -0.55).lerp(Vector3(-0.8, 0.28, -0.4), dawn))
	env.ambient_light_color = Color(0.16, 0.25, 0.38).lerp(Color(0.62, 0.52, 0.55), dawn)
	env.ambient_light_energy = lerpf(0.95, 0.8, dawn)
	env.tonemap_exposure = lerpf(1.25, 0.8, dawn)
	env.fog_light_color = Color(0.028, 0.048, 0.072).lerp(Color(0.10, 0.14, 0.175), fog * fog).lerp(Color(0.85, 0.50, 0.36), dawn)
	env.fog_density = lerpf(0.0012 + 0.0055 * fog, 0.0022, dawn)
	env.volumetric_fog_density = lerpf(0.0035 + 0.009 * fog, 0.002, dawn)
	env.volumetric_fog_emission = Color(0.05, 0.08, 0.11) * (0.12 + 0.4 * fog + 1.5 * fog * fog) * (1.0 - dawn)
	_camera(dt)

func fit_camera() -> float:
	var size := get_viewport().get_visible_rect().size
	if size == _cam_fit and _cam_pos != Vector3.ZERO: return _cam_pos.length()
	_cam_fit = size
	cam.fov = 34.0
	var pts := [Vector3(-32, 0, -20), Vector3(32, 0, -20), Vector3(-20, 0, 8), Vector3(21, 0, 8), Vector3(0, 0, -35), Vector3(10, 0, 17)]
	var keep := cam.transform
	for d in range(44, 130, 2):
		_cam_pos = Vector3(0, 0.735, 0.678) * d
		cam.look_at_from_position(CENTER + _cam_pos, CENTER)
		cam.force_update_transform()
		var ok := true
		for p in pts:
			var s := cam.unproject_position(p)
			if s.x < size.x * 0.02 or s.x > size.x * 0.98 or s.y < size.y * 0.03 or s.y > size.y * 0.99: ok = false
		if ok: break
	cam.transform = keep
	return _cam_pos.length()

const CENTER := Vector3(0, 0, -11.0)

func _camera(dt: float) -> void:
	shake = maxf(0.0, shake - dt * 1.7)
	var pos: Vector3
	var look: Vector3
	var fov := 34.0
	if cam_mode == "play":
		fit_camera()
		var lean := Vector3(aim.x, 0, aim.y + 12.0) * 0.035
		look = CENTER + lean
		pos = CENTER + _cam_pos + lean * 0.5
	elif cam_mode == "icon":
		aim = Vector2(-1, -9)
		pos = Vector3(-15, 9.5, -17)
		look = Vector3(-12.4, 11.2, 11)
		fov = 36.0
	elif cam_mode == "dawn":
		pos = Vector3(18.0 + sin(wtime * 0.05) * 2.0, 5.5, -17)
		look = Vector3(-3.0, 6.5, 14)
		fov = 44.0
	else:
		pos = Vector3(6.0 + sin(wtime * 0.06) * 2.0, 3.4 + sin(wtime * 0.11) * 0.3, -17.0 + cos(wtime * 0.05) * 1.5)
		look = Vector3(2.0, 7.4, 14)
		fov = 46.0
	var jolt := Vector3(sin(wtime * 71.0), sin(wtime * 83.0), sin(wtime * 67.0)) * shake * shake * 0.45
	cam.fov = fov
	cam.look_at_from_position(pos + jolt, look + jolt * 0.5)

func sea_point(screen: Vector2) -> Vector2:
	var o := cam.project_ray_origin(screen)
	var d := cam.project_ray_normal(screen)
	if d.y > -0.01: return aim
	var p := o + d * (-o.y / d.y)
	return Vector2(p.x, p.z)
