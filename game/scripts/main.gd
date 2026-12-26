extends Node3D
## Runs the game: screens, input, and feeding the simulation to the world.

const STEP := 1.0 / 60.0
var world := World.new()
var ui := UI.new()
var sim: Sim
var level_i := 0 # -1 is endless
var state := "boot" # boot, menu, story, play, ending, result, epilogue
var pointer := Vector2(800, 450)
var touch := -1
var aiming := false # true once the player has pointed at the sea this level
var arming := false
var _acc := 0.0
var _want := Vector2(0, -8)
var _bot: RefCounted
var _args := {}
var _busy := false

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--auto"): continue
		var kv := a.trim_prefix("--").split("=")
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	get_tree().root.close_requested.connect(Save.write)
	add_child(ui)
	ui.play_level.connect(open_level)
	ui.play_endless.connect(open_level.bind(-1))
	ui.begin.connect(begin)
	ui.retry.connect(func() -> void: open_level(level_i, true))
	ui.next.connect(func() -> void: open_level(level_i + 1))
	ui.to_menu.connect(go_menu)
	ui.to_chart.connect(go_menu.bind(true))
	ui.paused.connect(set_paused)
	ui.red_pressed.connect(toggle_red)
	ui.buoy_pressed.connect(func() -> void: arming = sim != null and sim.buoy_cd <= 0.0 and not arming)
	ui.quality_changed.connect(world.set_quality)
	world.ready_to_show.connect(_on_world_ready)
	add_child(world)
	ui.marks.world = world

func _on_world_ready() -> void:
	_menu_scene()
	for i in 6: await get_tree().process_frame # let shaders settle behind the black
	if not _args.is_empty() and ResourceLoader.exists("res://tests/auto.gd"):
		var driver: RefCounted = load("res://tests/auto.gd").new() # not part of exported builds
		await driver.run(self, _args)
		return
	ui.menu()
	ui.fade(0.0, 1.8)

func _menu_scene() -> void:
	state = "menu"
	sim = null
	ui.marks.sim = null
	ui.hud.visible = false
	world.cam_mode = "menu"
	world.load_level({"name": "menu", "rocks": [[22, 1, 1.8], [-5, -3, 1.3]], "storm": 0.35, "fog": 0.3, "rain": 0.0})
	world.refresh_village()
	Sound.music(0.85)

func go_menu(to_chart := false) -> void:
	if _busy: return
	_busy = true
	get_tree().paused = false
	await ui.fade(1.0, 0.45).finished
	_menu_scene()
	if to_chart: ui.chart()
	else: ui.menu()
	ui.fade(0.0, 0.7)
	_busy = false

func open_level(i: int, skip_story := false) -> void:
	if _busy: return
	_busy = true
	get_tree().paused = false
	await ui.fade(1.0, 0.4).finished
	level_i = i
	var lv: Dictionary = Levels.endless() if i < 0 else Levels.LIST[i]
	sim = null
	ui.marks.sim = null
	ui.hud.visible = false
	ui.close()
	world.cam_mode = "play"
	world.load_level(lv)
	state = "story"
	_busy = false
	if skip_story: begin()
	else: ui.story(i, lv)
	ui.fade(0.0, 0.6)

func begin() -> void:
	if state != "story": return
	ui.close()
	var lv: Dictionary = Levels.endless() if level_i < 0 else Levels.LIST[level_i]
	sim = Sim.new()
	sim.setup(lv, Save.data.upgrades, randi())
	sim.aim = world.aim
	ui.marks.sim = sim
	arming = false
	aiming = false
	touch = -1
	_acc = 0.0
	_want = world.aim
	state = "play"
	ui.start_hud(sim)
	Sound.music(0.45)
	Sound.play("horn", 0.5)

func set_paused(on: bool) -> void:
	if on and state != "play": return
	get_tree().paused = on
	if on: ui.pause_menu()
	else: ui.close()

func toggle_red() -> void:
	if state != "play" or sim.red_level <= 0: return
	if not sim.red_on and sim.red_charge < 0.15: return
	sim.red_on = not sim.red_on
	Sound.play("red", 0.6)

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if state == "play" and _args.is_empty() and not get_tree().paused: set_paused(true)
			if what == NOTIFICATION_APPLICATION_PAUSED: Save.write()
		NOTIFICATION_WM_GO_BACK_REQUEST: _back()

func _back() -> void:
	match state:
		"play": set_paused(true)
		"story", "result": go_menu(true)
		"menu":
			if ui.screen_name == "menu": get_tree().quit()
			else: ui.menu()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE:
				if state != "menu" or ui.screen_name != "menu": _back()
			KEY_R, KEY_SPACE: toggle_red()
			KEY_B: ui.buoy_pressed.emit()
			KEY_F11:
				var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	if state != "play": return
	if e is InputEventScreenTouch:
		if e.pressed and touch < 0:
			touch = e.index
			_point(e.position, true)
			_try_buoy()
		elif not e.pressed and e.index == touch: touch = -1
	elif e is InputEventScreenDrag and e.index == touch:
		_point(e.position, true)
	elif e is InputEventMouse and e.device != InputEvent.DEVICE_ID_EMULATION and touch < 0: # a finger outranks the mouse
		_point(e.position, false)
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: _try_buoy()
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT: toggle_red()

func _point(p: Vector2, finger: bool) -> void:
	# lift the light clear of the fingertip, except while placing a buoy
	pointer = p - Vector2(0, 70 if finger and not arming else 0)
	aiming = true
	_want = world.sea_point(pointer)

func _try_buoy() -> void:
	if arming and sim.place_buoy(sim.clamp_aim(_want)):
		arming = false
		Sound.play("lit", 0.8, 0.7)

func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	if state == "play":
		if _bot != null: _want = _bot.act(dt)
		elif aiming: _want = world.sea_point(pointer) # the camera leans, so keep re-aiming
		_acc += dt
		while _acc >= STEP and not sim.over:
			_acc -= STEP
			sim.step(STEP, _want)
		_events()
		if state == "play": ui.update_hud(sim, arming)
	elif state == "menu" or state == "epilogue":
		var t := world.wtime * 0.22
		world.aim = Vector2(5.0 + sin(t) * 17.0, -8.0 + cos(t * 1.3) * 5.0)
		world.pool_r = 5.0
	world.tick(dt, sim)
	ui.tick(world)

func buzz(ms: int) -> void:
	if Save.data.vibrate and OS.has_feature("mobile"): Input.vibrate_handheld(ms)

func _events() -> void:
	for e in sim.events:
		match e.t:
			"spawn":
				world.add_ship(e.ship)
				if e.ship.type == "pirate":
					ui.toast("Black sails", UI.BAD)
					Sound.play("raid", 0.45, 1.25)
				elif e.ship.type == "ghost":
					ui.toast("A bell, out in the dark", Color(0.65, 0.9, 1.0))
					Sound.play("dock", 0.7, 0.5)
				elif e.ship.type == "cargo": Sound.play("horn", 0.3, 1.3)
			"lit": Sound.play("lit", 0.35, randf_range(0.95, 1.1))
			"dock":
				world.dock(e.ship)
				Sound.play("dock", 0.8)
				ui.toast("%s safe. %d souls ashore" % [e.ship.spec().label, e.ship.spec().crew])
				buzz(25)
			"raid":
				world.dock(e.ship)
				world.shake = 0.8
				Sound.play("raid")
				ui.toast("Wreckers in the harbour", UI.BAD)
				buzz(250)
			"wreck":
				world.wreck(e.ship)
				Sound.play("wreck")
				buzz(200)
				if e.ship.type == "pirate": ui.toast("Wrecker sunk")
				else: ui.toast("%s lost" % e.ship.spec().label, UI.BAD)
			"end": _finish()
	sim.events.clear()

func _finish() -> void:
	state = "ending"
	Sound.music(0.8)
	var s := sim
	var earned := 0
	var best := false
	if s.endless:
		best = s.saved > int(Save.data.best)
		Save.data.best = maxi(s.saved, int(Save.data.best))
		Save.data.coins += s.crew
		Save.data.rescued += s.crew
		earned = s.crew
		Save.write()
	elif s.won: earned = Save.finish_level(level_i, s.stars(), s.crew)
	sim.red_on = false
	if not s.won: create_tween().tween_property(world, "beam_on", 0.0, 1.8).set_trans(Tween.TRANS_BOUNCE)
	await get_tree().create_timer(2.0).timeout
	if sim != s: return
	if s.won and s.level.get("finale", false):
		_dawn()
		return
	create_tween().tween_property(ui.hud, "modulate:a", 0.0, 0.4)
	Sound.play("win" if s.won else "lose", 0.7)
	state = "result"
	ui.result(s, level_i, earned, best)

func _dawn() -> void:
	Save.data.ended = true
	Save.write()
	await ui.fade(1.0, 1.2).finished
	ui.hud.visible = false
	sim = null
	ui.marks.sim = null
	world.clear_ships()
	world.load_level({"name": "dawn", "rocks": [[-4, -4, 1.5]], "storm": 0.0, "fog": 0.1, "rain": 0.0})
	world.refresh_village()
	world.cam_mode = "dawn"
	state = "epilogue"
	Sound.music(1.0)
	ui.fade(0.0, 2.0)
	Sound.play("win", 0.6)
	var t := create_tween()
	t.tween_property(world, "dawn", 1.0, 9.0).set_trans(Tween.TRANS_SINE)
	await t.finished
	ui.epilogue()
