extends RefCounted
## Drives the real app. Switches after "--":
##   --auto-shots=<dir> [--auto-only=menu,l5,...]   screenshots
##   --auto-play=<1..12|endless>                    bot plays a whole level through the UI
##   --auto-specks                                  looks for broken (black) pixels inside bright glow
##   --auto-input                                   checks touch, mouse, buoy, filter, pause, saving
var m: Node
var args: Dictionary
var fails := 0

func check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok: fails += 1

func wait(s: float) -> void: await m.get_tree().create_timer(s, true).timeout

func run(main: Node, a: Dictionary) -> void:
	m = main
	args = a
	if a.has("auto-size"):
		var wh: PackedStringArray = str(a["auto-size"]).split("x")
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(int(wh[0]), int(wh[1])))
		await wait(0.5)
		print("window ", m.get_viewport().get_visible_rect().size)
	if a.has("auto-quality"): m.world.set_quality(int(a["auto-quality"]))
	if a.has("auto-fps"): DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	m.ui.black.color.a = 0.0
	m.get_tree().create_timer(70.0, true, false, true).timeout.connect(func() -> void:
		print("FAIL  timed out")
		m.get_tree().quit(1))
	if a.has("auto-play"): await _play(a["auto-play"])
	elif a.has("auto-input"): await _input()
	elif a.has("auto-specks"): await _specks()
	else: await _shots()
	m.get_tree().quit(1 if fails else 0)

func _open(i: int) -> void:
	await m.open_level(i, true)

func _play(which: String) -> void:
	Engine.time_scale = 4.0
	if which == "endless": m.ui.play_endless.emit()
	else: m.ui.play_level.emit(int(which) - 1)
	while m.state != "story" or m._busy: await m.get_tree().process_frame
	m.ui.begin.emit()
	var bot: RefCounted = load("res://tests/bot.gd").new(m.sim)
	m._bot = bot
	var t := 0
	while m.state in ["play", "ending"] and t < 5000:
		t += 1
		await m.get_tree().process_frame
	if m.state == "epilogue":
		while m.ui.screen_name != "epilogue": await m.get_tree().process_frame
	check(m.ui.screen_name in ["result", "epilogue"], "%s ends on %s, lanterns %s, crowns %d" % [which, m.ui.screen_name, Save.data.stars, Save.data.coins])
	if which != "endless": check(Save.stars(int(which) - 1) > 0, "progress recorded")
	Engine.time_scale = 1.0

func _touch(p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = m.get_viewport().get_final_transform() * p
	e.pressed = down
	Input.parse_input_event(e)
	await wait(0.1)

func _drag(p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.position = m.get_viewport().get_final_transform() * p
	Input.parse_input_event(e)
	await wait(0.1)

func _tap(c: Control) -> void:
	var p := c.get_global_rect().get_center()
	await _touch(p, true)
	await _touch(p, false)

func _find(text: String) -> Button:
	for b in m.ui.root.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree(): return b
	return null

var stray := 0 # real mouse events that reached the test window
var sent := 0

func _input() -> void:
	m.get_window().window_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouse and e.device != InputEvent.DEVICE_ID_EMULATION: stray += 1)
	Save.data.upgrades = {"red": 1, "buoy": 1}
	m.ui.menu()
	await wait(0.6)
	await _tap(_find("Begin"))
	await wait(1.4)
	check(m.state == "story", "tapping Begin opens the story")
	await _tap(_find("Light the lamp"))
	await wait(0.3)
	check(m.state == "play", "tapping Light the lamp starts play")
	var size: Vector2 = m.ui.root.size
	await _touch(size * 0.4, true)
	await _drag(size * Vector2(0.7, 0.5))
	await wait(1.0)
	var want: Vector2 = m.world.sea_point(size * Vector2(0.7, 0.5) - Vector2(0, 70))
	print("      aim ", m.sim.aim, " want ", want, " sim time ", m.sim.time, " fps ", Engine.get_frames_per_second(), " real mouse events ", stray)
	check(m.sim.aim.distance_to(want) < 0.4, "light follows the finger, just above it")
	await _touch(size * Vector2(0.7, 0.5), false)
	var held: Vector2 = m._want
	print("      filter at ", m.ui.red_btn.get_global_rect(), " screen ", size, " charge ", m.sim.red_charge, " over ", m.sim.over)
	m.ui.red_btn.pressed.connect(func() -> void: print("      filter pressed, on=", m.sim.red_on))
	await _tap(m.ui.red_btn)
	check(m.sim.red_on, "filter button turns the light red")
	check(m._want.distance_to(held) < 0.5, "pressing a button leaves the light where it was")
	await _tap(m.ui.red_btn)
	check(not m.sim.red_on, "and back")
	await _tap(m.ui.buoy_btn)
	check(m.arming, "buoy button arms")
	await _touch(size * Vector2(0.55, 0.4), true)
	await _touch(size * Vector2(0.55, 0.4), false)
	check(m.sim.buoy_time > 0.0 and m.sim.buoy_pos.distance_to(m.world.sea_point(size * Vector2(0.55, 0.4))) < 1.5, "next tap sets the buoy there")
	var mm := InputEventMouseMotion.new()
	mm.position = m.get_viewport().get_final_transform() * (size * Vector2(0.4, 0.3))
	Input.parse_input_event(mm)
	await wait(1.0)
	check(m.sim.aim.distance_to(m.world.sea_point(size * Vector2(0.4, 0.3))) < 1.5, "light follows the mouse")
	m._back()
	await wait(0.3)
	var before: float = m.sim.time
	await wait(0.4)
	check(m.get_tree().paused and m.sim.time == before, "Escape / back pauses")
	await _tap(_find("Settings"))
	await _tap(_find("Back"))
	check(m.ui.screen_name == "pause", "settings returns to the pause menu")
	await _tap(_find("Resume"))
	await wait(0.3)
	check(not m.get_tree().paused and m.sim.time > before, "Resume continues")
	m.set_paused(true)
	await wait(0.2)
	await _tap(_find("Start again"))
	await wait(1.0)
	check(m.state == "play" and m.sim.time < before, "Start again restarts")
	m.sim.lost = m.sim.max_lost
	await wait(3.0)
	check(m.ui.screen_name == "result" and _find("Try again") != null and m.world.beam_on < 0.01, "losing puts the lamp out and offers another try")
	await _tap(_find("Sea chart"))
	await wait(1.6)
	check(m.ui.screen_name == "chart", "back to the chart")
	Save.data.coins = 100
	Save.data.upgrades = {}
	check(Save.buy("lens") and Save.data.coins == 60 and not Save.buy("lens"), "workshop charges and refuses when short")
	check(not Save.unlocked(1), "next chapter locked until won")
	Save.finish_level(0, 2, 12)
	check(Save.unlocked(1) and Save.data.coins == 92, "winning unlocks and pays")
	# round trip through a throwaway file
	var again: Variant = JSON.parse_string(JSON.stringify(Save.data))
	check(again is Dictionary and int(again.stars["0"]) == 2, "save data survives a round trip")
	print("      real mouse events in total: ", stray - 1) # one is the test's own
	print("RESULT fails=", fails)

func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	m.get_viewport().get_texture().get_image().save_png(str(args["auto-shots"]).path_join(n + ".png"))
	print("shot ", n, "  fps=", Engine.get_frames_per_second())

func _shots() -> void:
	for n in str(args.get("auto-only", "menu,l1")).split(","):
		if n.begins_with("l") and n.substr(1).is_valid_int():
			await _open(int(n.substr(1)) - 1)
			m._bot = load("res://tests/bot.gd").new(m.sim)
			await wait(33.0 if n == "l12" else (12.0 if n == "l10" else 20.0))
			await _shot(n)
			m._bot = null
			continue
		match n:
			"menu":
				m.ui.menu()
				await wait(2.5)
			"chart", "workshop", "settings":
				Save.data.stars = {"0": 3, "1": 2, "2": 3, "3": 1}
				Save.data.coins = 95
				Save.data.rescued = 120
				if n == "settings": m.ui.settings("menu")
				else: m.ui.call(n)
				await wait(1.0)
			"story":
				await m.open_level(1)
				await wait(1.5)
			"pause":
				await _open(1)
				m.set_paused(true)
				await wait(1.0)
			"gameover", "endlessover":
				await m.open_level(-1 if n == "endlessover" else 2, true)
				m.sim.saved = 4
				m.sim.crew = 24
				Save.data.best = 9
				m.sim.lost = m.sim.max_lost
				await wait(4.0)
			"dawn":
				Save.data.rescued = 312
				m._dawn()
				await wait(14.0)
			"icon":
				m.ui.visible = false
				m.world.cam_mode = "icon"
				await wait(3.0)
				await RenderingServer.frame_post_draw
				var img: Image = m.get_viewport().get_texture().get_image()
				var h := img.get_height()
				img = img.get_region(Rect2i((img.get_width() - h) / 2, 0, h, h))
				img.resize(1024, 1024, Image.INTERPOLATE_LANCZOS)
				img.save_png("res://icon.png")
				m.ui.visible = true
		await _shot(n)

func _count_specks(n: int, r: Rect2) -> int:
	var found := 0
	for k in n:
		await wait(0.1)
		await RenderingServer.frame_post_draw
		var img: Image = m.get_viewport().get_texture().get_image()
		var box := Rect2i(r.position * Vector2(img.get_size()), r.size * Vector2(img.get_size()))
		for y in range(box.position.y, box.end.y):
			for x in range(box.position.x, box.end.x):
				if img.get_pixel(x, y).v < 0.02 and img.get_pixel(x - 3, y).v > 0.6 and img.get_pixel(x + 3, y).v > 0.6: found += 1
	return found

func _specks() -> void:
	m.ui.menu()
	await wait(2.0)
	var a: int = await _count_specks(60, Rect2(0.52, 0.06, 0.42, 0.44)) # right of the title
	check(a == 0, "menu glow has no broken pixels (%d found)" % a)
	await _open(0)
	m._bot = load("res://tests/bot.gd").new(m.sim)
	var b: int = await _count_specks(40, Rect2(0.2, 0.25, 0.6, 0.4))
	check(b == 0, "beam in play has no broken pixels (%d found)" % b)
