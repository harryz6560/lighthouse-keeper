extends SceneTree
## godot --headless --path game -s tests/run_sim.gd [-- first last]
## Unit checks, then the bot plays each level with no upgrades, and also with nobody at the light.

var fails := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL  ", what)

func play(lv: Dictionary, use_bot: bool, seed_value := 1, limit := 400.0) -> Sim:
	var s := Sim.new()
	s.setup(lv, {}, seed_value)
	var b := Bot.new(s)
	while not s.over and s.time < limit:
		s.step(1.0 / 30.0, b.act(1.0 / 30.0) if use_bot else Vector2(-33, 9))
		s.events.clear()
	return s

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var first := int(a[0]) if a.size() > 0 else 1
	var last := int(a[1]) if a.size() > 1 else Levels.LIST.size()
	if first == 1: _units()
	for i in range(first - 1, last):
		var lv: Dictionary = Levels.LIST[i]
		var bot := play(lv, true)
		var idle := play(lv, false)
		print("%2d %-26s bot won=%s lost=%d saved=%d %3ds | idle won=%s lost=%d saved=%d" % [i + 1, lv.name, bot.won, bot.lost, bot.saved, bot.time, idle.won, idle.lost, idle.saved])
		check(bot.won, "level %d is winnable without upgrades" % (i + 1))
		check(not idle.won, "level %d needs the player" % (i + 1))
	if last == Levels.LIST.size():
		var e := play(Levels.endless(), true, 7, 600.0)
		print("endless: bot saved %d in %ds, ended=%s" % [e.saved, e.time, e.over])
		check(e.saved > 5, "endless is playable")
	print("RESULT fails=", fails)
	quit(1 if fails else 0)

func _blank() -> Sim:
	var s := Sim.new()
	s.setup({"rocks": [], "spawns": [[9999, "fishing", 0, 0, 0, 0]]}, {"red": 1, "buoy": 1})
	return s

func _run(s: Sim, secs: float, aim: Vector2) -> void:
	for i in int(secs * 60): s.step(1.0 / 60.0, aim)

func _units() -> void:
	var s := _blank()
	var b := s.add_ship("fishing", Vector2(0, -20), Vector2(10, -20))
	_run(s, 2.0, Vector2(-30, 0))
	check(absf(b.heading) < 0.001 and b.pos.x > 5.0, "unlit ship holds its heading")
	s = _blank()
	b = s.add_ship("fishing", Vector2(0, -20), Vector2(10, -20))
	s.aim = Vector2(0, -16)
	_run(s, 0.7, Vector2(0, -16))
	check(b.lit and b.heading > 0.3, "lit ship turns toward the light")
	s = _blank()
	b = s.add_ship("fishing", Vector2(0, -20), Vector2(10, -20))
	s.aim = b.pos
	s.red_on = true
	_run(s, 2.5, b.pos)
	check(b.speed < 0.1 and s.red_charge < 0.6, "red light stops a ship and drains")
	s = _blank()
	b = s.add_ship("fishing", Vector2(10, -2), Vector2(10, 7))
	_run(s, 4.0, Vector2(-30, 0))
	check(b.state == "docked" and s.saved == 1 and s.crew == 4, "ship docks in the harbour")
	s = _blank()
	s.level.rocks = [[0, -20, 2.0]]
	b = s.add_ship("pirate", Vector2(-6, -20), Vector2(0, -20))
	_run(s, 4.0, Vector2(-30, 0))
	check(b.state == "wrecked" and s.lost == 0 and s.sunk_pirates == 1, "wrecked pirate is not a loss")
	s = _blank()
	b = s.add_ship("pirate", Vector2(10, -2), Vector2(10, 7))
	_run(s, 4.0, Vector2(-30, 0))
	check(s.lost == 1 and s.saved == 0, "pirate in harbour is a loss")
	s = _blank()
	s.add_ship("fishing", Vector2(-5, -20), Vector2(5, -20))
	s.add_ship("fishing", Vector2(5, -20), Vector2(-5, -20))
	_run(s, 3.0, Vector2(-30, 0))
	check(s.lost == 2, "colliding ships both sink")
	s = _blank()
	check(s.place_buoy(Vector2(0, -20)) and not s.place_buoy(Vector2.ZERO), "buoy has a cooldown")
	s = _blank()
	b = s.add_ship("fishing", Vector2(20, -30), Vector2(40, -30))
	_run(s, 14.0, Vector2(-30, 0))
	check(Sim.BOUNDS.grow(4).has_point(b.pos), "stray ship is brought back")
	s = _blank()
	b = s.add_ship("fishing", Vector2(4, -44), Vector2(8, -20))
	var h := b.heading
	_run(s, 6.0, Vector2(-30, 0))
	check(b.entered and absf(b.heading - h) < 0.001, "arriving ship keeps its course")
