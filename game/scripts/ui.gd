class_name UI
extends CanvasLayer
## All 2D: menus, HUD and the marks drawn over the sea.

signal play_level(i: int)
signal play_endless
signal begin
signal retry
signal next
signal to_menu
signal to_chart
signal paused(on: bool)
signal red_pressed
signal buoy_pressed
signal quality_changed(q: int)

const GOLD := Color("e9c27c")
const PALE := Color("ece6d6")
const DIM := Color(0.93, 0.90, 0.84, 0.62)
const INK := Color(0.016, 0.03, 0.05)
const BAD := Color("ef6a4c")

var root := Control.new()
var overlay := ColorRect.new()
var black := ColorRect.new()
var marks: Marks
var overlay_mat := ShaderMaterial.new()
var screen: Control
var screen_name := ""
var hud: Control
var hud_saved: Label
var hud_lives: Pips
var hud_hint: Label
var red_btn: Tool
var buoy_btn: Tool
var toast_label: Label
var _toast: Tween
var font: FontVariation
var font_bold: FontVariation
var _swap: Tween

func _init() -> void:
	var base: FontFile = load("res://fonts/Cormorant.ttf")
	font = _face(base, 600)
	font_bold = _face(base, 700)

func _face(base: Font, w: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = base
	var ts := TextServerManager.get_primary_interface()
	f.variation_opentype = {ts.name_to_tag("wght"): w}
	f.opentype_features = {ts.name_to_tag("lnum"): 1}
	return f

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	overlay_mat.shader = preload("res://shaders/overlay.gdshader")
	overlay.material = overlay_mat
	marks = Marks.new()
	marks.ui = self
	for c in [overlay, marks, root, black]:
		add_child(c)
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.color = Color(0.008, 0.014, 0.024)
	_build_hud()

func tick(w: World) -> void:
	overlay_mat.set_shader_parameter("wtime", w.wtime)
	overlay_mat.set_shader_parameter("rain", w.rain * (1.0 - w.dawn))
	overlay_mat.set_shader_parameter("flash", w.flash)
	overlay_mat.set_shader_parameter("vignette", 0.62 - 0.4 * w.dawn)
	overlay_mat.set_shader_parameter("size", overlay.size)

func fade(to: float, secs: float) -> Tween:
	black.mouse_filter = Control.MOUSE_FILTER_STOP if to > 0.5 else Control.MOUSE_FILTER_IGNORE
	var t := create_tween()
	t.tween_property(black, "color:a", to, secs).set_trans(Tween.TRANS_SINE)
	return t

## Margins that keep clear of notches and rounded corners.
func safe() -> Vector2:
	var m := Vector2(64, 40)
	if OS.has_feature("mobile"):
		var s := DisplayServer.get_display_safe_area()
		var win := Vector2(DisplayServer.window_get_size())
		var k := root.size.x / maxf(1.0, win.x)
		m.x = maxf(m.x, maxf(s.position.x, win.x - s.end.x) * k + 24.0)
		m.y = maxf(m.y, s.position.y * k + 16.0)
	return m

# ------------------------------------------------------------ building blocks

func label(text: String, size: int, col := PALE, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font_bold if bold else font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func para(text: String, size: int, width: float, col := PALE) -> Label:
	var l := label(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l

func _box(bg: Color, border: Color, w := 1, pad := 26.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(w)
	s.set_corner_radius_all(4)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = 10
	s.content_margin_bottom = 12
	return s

func button(text: String, action: Callable, primary := false, size := 34) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(250, 76)
	b.add_theme_font_override("font", font_bold)
	b.add_theme_font_size_override("font_size", size)
	var fg := INK if primary else PALE
	for s in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(s, fg)
	b.add_theme_color_override("font_disabled_color", Color(PALE, 0.35))
	var bg := GOLD if primary else Color(0.03, 0.055, 0.085, 0.72)
	var line := GOLD if primary else Color(GOLD, 0.45)
	b.add_theme_stylebox_override("normal", _box(bg, line))
	b.add_theme_stylebox_override("hover", _box(bg.lightened(0.14), GOLD))
	b.add_theme_stylebox_override("pressed", _box(bg.darkened(0.15), GOLD))
	b.add_theme_stylebox_override("disabled", _box(Color(0.03, 0.05, 0.07, 0.5), Color(PALE, 0.15)))
	b.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), PALE, 2))
	b.pressed.connect(func() -> void:
		Sound.play("click", 0.7)
		action.call())
	return b

func _col(sep := 18) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

func _row(sep := 18) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	return c

func show_screen(n: String, c: Control) -> void:
	if screen != null: screen.queue_free()
	screen = c
	screen_name = n
	if c == null: return
	root.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.modulate.a = 0.0
	if _swap != null: _swap.kill()
	_swap = create_tween()
	_swap.tween_property(c, "modulate:a", 1.0, 0.45)

func close() -> void: show_screen("", null)

## Full screen page with a dark gradient behind the content on the left.
func _page(shade := 0.8, across := 0.75) -> Control:
	var p := Control.new()
	var g := TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.gradient = Gradient.new()
	gt.gradient.set_color(0, Color(INK, shade))
	gt.gradient.set_color(1, Color(INK, 0.0 if across < 1.0 else shade))
	gt.fill_to = Vector2(across, 0)
	g.texture = gt
	g.stretch_mode = TextureRect.STRETCH_SCALE
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.add_child(g)
	g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return p

func _place(page: Control, c: Control, preset: int) -> void:
	var m := MarginContainer.new()
	var s := safe()
	m.add_theme_constant_override("margin_left", int(s.x))
	m.add_theme_constant_override("margin_right", int(s.x))
	m.add_theme_constant_override("margin_top", int(s.y))
	m.add_theme_constant_override("margin_bottom", int(s.y))
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.add_child(c)
	var hz := {0: Control.SIZE_SHRINK_BEGIN, 1: Control.SIZE_SHRINK_CENTER, 2: Control.SIZE_SHRINK_END}
	c.size_flags_horizontal = hz[preset % 3]
	c.size_flags_vertical = hz[preset / 3]

# ------------------------------------------------------------ screens

func menu() -> void:
	var p := _page(0.55, 0.6)
	var v := _col(16)
	v.add_child(label("LIGHTHOUSE", 116, PALE, true))
	var k := label("KEEPER", 116, GOLD, true)
	v.add_theme_constant_override("separation", 8)
	v.add_child(k)
	v.add_child(label("Bring them home.", 38, DIM))
	v.add_child(_gap(38))
	var n := Save.next_level()
	var fresh := Save.stars(0) == 0
	var go := button("Begin" if fresh else "Continue", func() -> void: play_level.emit(n), true, 40)
	go.custom_minimum_size = Vector2(360, 88)
	go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(go)
	v.add_child(_gap(4))
	for e in [["Sea Chart", chart], ["Workshop", workshop], ["Settings", settings.bind("menu")]]:
		var b := button(e[0], e[1])
		b.custom_minimum_size.x = 360
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		v.add_child(b)
	if not OS.has_feature("mobile"):
		var q := button("Quit", func() -> void: get_tree().quit())
		q.custom_minimum_size.x = 360
		q.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		v.add_child(q)
	_place(p, v, 3)
	if int(Save.data.rescued) > 0:
		_place(p, label("%d souls brought home" % int(Save.data.rescued), 32, DIM), 8)
	show_screen("menu", p)
	go.grab_focus.call_deferred()

func _header(title: String, back: Callable) -> Control:
	var h := _row(28)
	var b := button("Back", back)
	b.custom_minimum_size = Vector2(150, 70)
	h.add_child(b)
	h.add_child(label(title, 66, PALE, true))
	return h

func _purse() -> Label:
	return label("%d crowns" % int(Save.data.coins), 42, GOLD, true)

func chart() -> void:
	var p := _page(0.86, 1.0)
	var c := Chart.new()
	c.ui = self
	p.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_place(p, _header("Sea Chart", menu), 0)
	var e := button("The Long Night", func() -> void: play_endless.emit())
	e.custom_minimum_size = Vector2(330, 76)
	e.disabled = Save.stars(3) == 0
	var v := _col(6)
	v.add_child(e)
	var t := "Finish chapter 4 to unlock" if e.disabled else ("Best watch: %d ships" % int(Save.data.best))
	var l := label(t, 28, DIM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	_place(p, v, 2)
	show_screen("chart", p)

func workshop() -> void:
	var p := _page(0.86, 1.0)
	_place(p, _header("Workshop", menu), 0)
	_place(p, _purse(), 2)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 28)
	for id in Levels.UPGRADES:
		var u: Dictionary = Levels.UPGRADES[id]
		var lv := Save.upgrade(id)
		var costs: Array = u.costs
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _box(Color(0.035, 0.06, 0.09, 0.82), Color(GOLD, 0.3), 1, 32))
		for side in ["content_margin_top", "content_margin_bottom"]: card.get_theme_stylebox("panel").set(side, 24)
		var v := _col(10)
		v.custom_minimum_size = Vector2(600, 250)
		var h := _row()
		var name_l := label(u.name, 44, PALE, true)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(name_l)
		var pips := Pips.new()
		pips.total = costs.size()
		pips.count = lv
		pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(pips)
		v.add_child(h)
		var d := para(u.desc, 32, 560, DIM)
		d.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(d)
		var b: Button
		if lv >= costs.size():
			b = button("Complete", func() -> void: pass)
			b.disabled = true
		else:
			b = button("%s for %d" % ["Fit" if lv == 0 else "Improve", costs[lv]], func() -> void:
				if Save.buy(id):
					Sound.play("dock", 0.5)
					workshop(), true)
			if Save.data.coins < costs[lv]:
				b = button("%d crowns" % costs[lv], func() -> void: pass)
				b.disabled = true
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		v.add_child(b)
		card.add_child(v)
		grid.add_child(card)
	_place(p, grid, 4)
	show_screen("workshop", p)

func settings(from: String) -> void:
	var p := _page(0.86, 1.0)
	var back := func() -> void:
		Save.write()
		if from == "menu": menu()
		else: pause_menu()
	_place(p, _header("Settings", back), 0)
	var v := _col(34)
	for e in [["Music", "music"], ["Sound", "sfx"]]:
		var r := _row(30)
		var l := label(e[0], 42)
		l.custom_minimum_size.x = 260
		r.add_child(l)
		var s := HSlider.new()
		s.custom_minimum_size = Vector2(520, 64)
		s.max_value = 1.0
		s.step = 0.05
		s.value = Save.data[e[1]]
		var track := _box(Color(PALE, 0.18), Color(0, 0, 0, 0), 0, 0)
		track.content_margin_top = 4
		track.content_margin_bottom = 4
		var fill := track.duplicate()
		fill.bg_color = GOLD
		s.add_theme_stylebox_override("slider", track)
		s.add_theme_stylebox_override("grabber_area", fill)
		s.add_theme_stylebox_override("grabber_area_highlight", fill)
		var knob := _knob()
		for n in ["grabber", "grabber_highlight"]: s.add_theme_icon_override(n, knob)
		s.value_changed.connect(func(x: float) -> void: Save.data[e[1]] = x)
		r.add_child(s)
		v.add_child(r)
	v.add_child(_choice("Detail", ["Low", "Medium", "High"], int(Save.data.quality), func(i: int) -> void:
		Save.data.quality = i
		quality_changed.emit(i)))
	if OS.has_feature("mobile"):
		v.add_child(_choice("Vibration", ["Off", "On"], int(Save.data.vibrate), func(i: int) -> void: Save.data.vibrate = i == 1))
	_place(p, v, 4)
	show_screen("settings", p)

func _knob() -> Texture2D:
	var img := Image.create(40, 40, false, Image.FORMAT_RGBA8)
	for y in 40:
		for x in 40:
			var d := Vector2(x - 19.5, y - 19.5).length()
			img.set_pixel(x, y, Color(PALE, clampf(17.0 - d, 0, 1)))
	return ImageTexture.create_from_image(img)

func _choice(title: String, names: Array, now: int, set_to: Callable) -> Control:
	var r := _row(16)
	var l := label(title, 42)
	l.custom_minimum_size.x = 274
	r.add_child(l)
	var made: Array[Button] = []
	for i in names.size():
		var b := button(names[i], func() -> void:
			set_to.call(i)
			for j in made.size(): made[j].modulate = Color(1, 1, 1, 1.0 if j == i else 0.45))
		b.custom_minimum_size = Vector2(160, 70)
		b.modulate.a = 1.0 if i == now else 0.45
		made.append(b)
		r.add_child(b)
	return r

func story(i: int, lv: Dictionary) -> void:
	var p := _page(0.93, 0.8)
	var v := _col(12)
	if i >= 0: v.add_child(label("Chapter %d" % (i + 1), 36, GOLD))
	v.add_child(label(lv.name, 82, PALE, true))
	v.add_child(_gap(10))
	v.add_child(para(lv.story, 39, 700))
	v.add_child(_gap(26))
	var r := _row(16)
	var b := button("Light the lamp", func() -> void: begin.emit(), true, 38)
	b.custom_minimum_size = Vector2(320, 84)
	r.add_child(b)
	r.add_child(button("Back", func() -> void: to_chart.emit()))
	v.add_child(r)
	_place(p, v, 3)
	show_screen("story", p)
	b.grab_focus.call_deferred()

func pause_menu() -> void:
	var p := _page(0.72, 1.0)
	var v := _col(16)
	var t := label("Paused", 82, PALE, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	v.add_child(_gap(12))
	for e in [["Resume", func() -> void: paused.emit(false), true], ["Start again", func() -> void: retry.emit(), false], ["Settings", settings.bind("pause"), false], ["Leave watch", func() -> void: to_chart.emit(), false]]:
		var b := button(e[0], e[1], e[2])
		b.custom_minimum_size.x = 380
		v.add_child(b)
	_place(p, v, 4)
	show_screen("pause", p)

func result(sim: Sim, i: int, earned: int, best: bool) -> void:
	var p := _page(0.78, 1.0)
	var v := _col(14)
	var lines: Array[Control] = [label("Safe harbour" if sim.won else "GAME OVER", 88 if sim.won else 124, PALE if sim.won else BAD, true)]
	if sim.won:
		var s := Lanterns.new()
		s.count = sim.stars()
		lines.append(s)
	var text := "%d ships brought in, %d souls ashore" % [sim.saved, sim.crew]
	if sim.saved == 1: text = "1 ship brought in, %d souls ashore" % sim.crew
	if not sim.won:
		var why := "The Halcyon is lost again" if sim.halcyon_lost else "%d losses, and the lamp goes dark" % sim.lost
		lines.append(label(why, 46, PALE))
		if sim.endless and not best: text += ". Best: %d" % int(Save.data.best)
	lines.append(label(text, 40, DIM))
	if best: lines.append(label("Your longest watch yet", 40, GOLD))
	if earned > 0: lines.append(label("+%d crowns" % earned, 48, GOLD, true))
	for l in lines:
		if l is Label: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(l)
	v.add_child(_gap(22))
	var r := _row(18)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	if sim.won and i >= 0 and i + 1 < Levels.LIST.size():
		r.add_child(button("Next chapter", func() -> void: next.emit(), true))
		r.add_child(button("Play again", func() -> void: retry.emit()))
	else:
		r.add_child(button("Play again" if sim.won or sim.endless else "Try again", func() -> void: retry.emit(), true))
	r.add_child(button("Sea chart", func() -> void: to_chart.emit()))
	v.add_child(r)
	_place(p, v, 4)
	show_screen("result", p)

func epilogue() -> void:
	var p := _page(0.62, 0.85)
	var v := _col(26)
	v.add_child(label("Morning", 88, PALE, true))
	v.add_child(para(Levels.EPILOGUE, 40, 720))
	v.add_child(label("%d souls brought home" % int(Save.data.rescued), 38, GOLD))
	var b := button("Rest", func() -> void: to_menu.emit(), true)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(b)
	_place(p, v, 3)
	show_screen("epilogue", p)

# ------------------------------------------------------------ HUD

func _build_hud() -> void:
	hud = Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.visible = false
	root.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var left := _col(6)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_saved = label("", 46, PALE, true)
	left.add_child(hud_saved)
	hud_lives = Pips.new()
	hud_lives.col = BAD
	left.add_child(hud_lives)
	_place(hud, left, 0)
	var pause_b := button("", func() -> void: paused.emit(true))
	pause_b.custom_minimum_size = Vector2(84, 76)
	pause_b.focus_mode = Control.FOCUS_NONE
	pause_b.draw.connect(func() -> void:
		var c := pause_b.size * 0.5
		for x in [-9.0, 9.0]: pause_b.draw_rect(Rect2(c + Vector2(x - 4, -14), Vector2(8, 28)), PALE))
	_place(hud, pause_b, 2)
	hud_hint = para("", 38, 900)
	hud_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(hud, hud_hint, 1)
	toast_label = label("", 46, GOLD, true)
	toast_label.modulate.a = 0.0
	var tv := _col(0)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(_gap(120))
	tv.add_child(toast_label)
	_place(hud, tv, 1)
	var tools := _row(20)
	tools.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buoy_btn = Tool.new()
	buoy_btn.kind = "buoy"
	buoy_btn.pressed.connect(func() -> void: buoy_pressed.emit())
	red_btn = Tool.new()
	red_btn.kind = "red"
	red_btn.pressed.connect(func() -> void: red_pressed.emit())
	tools.add_child(buoy_btn)
	tools.add_child(red_btn)
	_place(hud, tools, 8)

func start_hud(sim: Sim) -> void:
	hud.visible = true
	hud.modulate.a = 1.0
	hud_hint.text = sim.level.get("hint", "")
	hud_hint.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(hud_hint, "modulate:a", 1.0, 0.8).set_delay(0.6)
	t.tween_interval(7.0)
	t.tween_property(hud_hint, "modulate:a", 0.0, 1.2)
	red_btn.visible = sim.red_level > 0
	buoy_btn.visible = sim.buoy_level > 0

func update_hud(sim: Sim, arming: bool) -> void:
	hud_saved.text = "%d home" % sim.saved if sim.endless else "%d home, %d at sea" % [sim.saved, sim.remaining()]
	hud_lives.set_state(sim.max_lost, sim.lost)
	red_btn.set_state(sim.red_charge, sim.red_on)
	var cd_total := Sim.BUOY_LIFE + 5.0 * (sim.buoy_level - 1) + Sim.BUOY_COOLDOWN
	buoy_btn.set_state(1.0 - sim.buoy_cd / cd_total, arming)

func toast(text: String, col := GOLD) -> void:
	toast_label.text = text
	toast_label.add_theme_color_override("font_color", col)
	if _toast != null: _toast.kill()
	_toast = create_tween()
	toast_label.modulate.a = 1.0
	_toast.tween_interval(1.5)
	_toast.tween_property(toast_label, "modulate:a", 0.0, 0.7)

# ------------------------------------------------------------ drawn widgets

class Pips extends Control:
	var total := 3
	var count := 0
	var col := UI.GOLD
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(110, 30)
	func set_state(t: int, c: int) -> void:
		if t != total or c != count:
			total = t
			count = c
			queue_redraw()
	func _draw() -> void:
		for i in total:
			var c := Vector2(14 + i * 34, 15)
			draw_arc(c, 10, 0, TAU, 28, Color(UI.PALE, 0.6), 2.0, true)
			if i < count: draw_circle(c, 7, col, true, -1.0, true)

class Lanterns extends Control:
	var count := 0
	var t := 0.0
	func _init() -> void: custom_minimum_size = Vector2(420, 150)
	func _process(dt: float) -> void:
		t += dt
		queue_redraw()
	func _draw() -> void:
		for i in 3:
			var c := Vector2(70 + i * 140, 80)
			var on := smoothstep(0.4 + i * 0.35, 0.8 + i * 0.35, t) if i < count else 0.0
			for k in 6: draw_circle(c, 62.0 - k * 8.0, Color(1.0, 0.7, 0.3, 0.055 * on), true, -1.0, true)
			var body := PackedVector2Array([c + Vector2(-17, -26), c + Vector2(17, -26), c + Vector2(24, 28), c + Vector2(-24, 28)])
			draw_colored_polygon(body, Color(0.12, 0.15, 0.19).lerp(Color(1.0, 0.80, 0.45), on))
			var iron := Color(UI.PALE, 0.55).lerp(UI.GOLD, on)
			body.append(body[0])
			draw_polyline(body, iron, 3.0, true)
			draw_line(c + Vector2(-28, 30), c + Vector2(28, 30), iron, 5.0, true)
			draw_line(c + Vector2(-20, -28), c + Vector2(20, -28), iron, 5.0, true)
			draw_arc(c + Vector2(0, -30), 17, PI, TAU, 20, iron, 3.0, true)

class Tool extends Button:
	var kind := ""
	var level := 1.0
	var on := false
	func _init() -> void:
		custom_minimum_size = Vector2(124, 124)
		focus_mode = Control.FOCUS_NONE
		for s in ["normal", "hover", "pressed", "focus", "disabled"]: add_theme_stylebox_override(s, StyleBoxEmpty.new())
	func set_state(l: float, o: bool) -> void:
		level = clampf(l, 0, 1)
		on = o
		queue_redraw()
	func _draw() -> void:
		var c := size * 0.5
		var tint := Color("ff5a3c") if kind == "red" else UI.GOLD
		draw_circle(c, 58, Color(0.02, 0.04, 0.065, 0.78), true, -1.0, true)
		if on: draw_circle(c, 52, Color(tint, 0.35), true, -1.0, true)
		draw_arc(c, 57, 0, TAU, 64, Color(UI.PALE, 0.22), 3.0, true)
		draw_arc(c, 57, -PI / 2, -PI / 2 + TAU * level, 64, tint, 5.0, true)
		var ink := tint if level > 0.99 or on else Color(UI.PALE, 0.5)
		if kind == "red": # lens with a filter ring
			draw_arc(c, 24, 0, TAU, 40, ink, 4.0, true)
			draw_circle(c, 13, ink, true, -1.0, true)
		else: # lantern buoy
			draw_arc(c + Vector2(0, 12), 22, 0, PI, 24, ink, 4.0, true)
			draw_line(c + Vector2(-25, 12), c + Vector2(25, 12), ink, 4.0, true)
			draw_line(c + Vector2(-13, 11), c + Vector2(-3, -16), ink, 3.0, true)
			draw_line(c + Vector2(13, 11), c + Vector2(3, -16), ink, 3.0, true)
			draw_circle(c + Vector2(0, -22), 8, ink, true, -1.0, true)

class Chart extends Control:
	var ui: UI
	var pts: Array[Vector2] = []
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		for i in Levels.LIST.size():
			var open := Save.unlocked(i)
			var b := Button.new()
			b.custom_minimum_size = Vector2(110, 110)
			b.size = Vector2(110, 110)
			b.disabled = not open
			for s in ["normal", "hover", "pressed", "disabled"]: b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
			var ring := ui._box(Color(0, 0, 0, 0), UI.PALE, 2)
			ring.set_corner_radius_all(60)
			b.add_theme_stylebox_override("focus", ring)
			b.pressed.connect(func() -> void:
				Sound.play("click", 0.7)
				ui.play_level.emit(i))
			b.mouse_entered.connect(queue_redraw)
			b.mouse_exited.connect(queue_redraw)
			add_child(b)
		resized.connect(_lay)
		_lay.call_deferred()
	func _lay() -> void:
		pts.clear()
		var m := ui.safe().x + 90.0
		for i in Levels.LIST.size():
			var row := i / 6
			var u := float(i % 6) / 5.0
			if row == 1: u = 1.0 - u
			pts.append(Vector2(lerpf(m, size.x - m, u), size.y * (0.38 + 0.34 * row) + sin(i * 2.1) * size.y * 0.045))
			(get_child(i) as Control).position = pts[i] - Vector2(55, 55)
		queue_redraw()
	func _draw() -> void:
		if pts.is_empty(): return
		for x in range(0, int(size.x), 160): draw_line(Vector2(x, 0), Vector2(x, size.y), Color(UI.PALE, 0.035), 1.0)
		for y in range(0, int(size.y), 160): draw_line(Vector2(0, y), Vector2(size.x, y), Color(UI.PALE, 0.035), 1.0)
		var curve := Curve2D.new()
		for i in pts.size():
			var a := pts[maxi(0, i - 1)]
			var b := pts[mini(pts.size() - 1, i + 1)]
			var t := (b - a) * 0.17
			curve.add_point(pts[i], -t, t)
		var reached := curve.get_closest_offset(pts[Save.next_level()])
		var o := 0.0
		while o < curve.get_baked_length():
			draw_line(curve.sample_baked(o), curve.sample_baked(o + 11.0), Color(UI.GOLD, 0.8) if o < reached else Color(UI.PALE, 0.2), 3.0, true)
			o += 22.0
		for i in pts.size():
			var open := Save.unlocked(i)
			var hot := (get_child(i) as Button).is_hovered() and open
			var st := Save.stars(i)
			var c := pts[i]
			draw_circle(c, 44, Color(0.03, 0.055, 0.085), true, -1.0, true)
			if st > 0: draw_circle(c, 44, Color(UI.GOLD, 0.16), true, -1.0, true)
			draw_arc(c, 44, 0, TAU, 56, UI.GOLD if open else Color(UI.PALE, 0.22), 4.0 if hot or (open and st == 0) else 2.0, true)
			_text(str(i + 1), c + Vector2(0, 15), 46, UI.PALE if open else Color(UI.PALE, 0.3))
			_text(Levels.LIST[i].name if open else "Uncharted", c + Vector2(0, 84), 28, UI.PALE if open else Color(UI.PALE, 0.32))
			for k in 3:
				if open: draw_circle(c + Vector2((k - 1) * 22, 104), 6, UI.GOLD if k < st else Color(UI.PALE, 0.2), true, -1.0, true)
	func _text(t: String, at: Vector2, s: int, col: Color) -> void:
		var w := ui.font_bold.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
		draw_string(ui.font_bold, at - Vector2(w * 0.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, col)

## Course lines ahead of lit ships and arrows for ships still off screen.
class Marks extends Control:
	var ui: UI
	var world: World
	var sim: Sim
	func _process(_dt: float) -> void: queue_redraw()
	func _draw() -> void:
		if sim == null or world == null or sim.over: return
		var area := Rect2(Vector2.ZERO, size).grow(-46)
		for v in world.views:
			if v.phase != "sail": continue
			var s := v.ship
			var tint := UI.BAD if s.type == "pirate" else UI.GOLD
			if v.glow > 0.02:
				for i in 9:
					var q := s.pos + s.dir() * (2.6 + i * 0.95)
					var at := world.cam.unproject_position(Vector3(q.x, world.wave_height(q) + 0.1, q.y))
					draw_circle(at, 3.4 - i * 0.2, Color(tint, v.glow * (0.85 - i * 0.085)), true, -1.0, true)
			var p := world.cam.unproject_position(v.position)
			if not area.grow(30).has_point(p): _arrow(p, area, tint, 1.0)
		if sim._spawn_i < sim.total_ships():
			var e: Array = sim.level.spawns[sim._spawn_i]
			var wait := float(e[0]) - sim.time
			if wait < 3.0:
				var from := Sim.approach(Vector2(e[2], e[3]), Vector2(e[4], e[5]))
				_arrow(world.cam.unproject_position(Vector3(from.x, 0, from.y)), area, UI.BAD if e[1] == "pirate" else UI.GOLD, 0.5 + 0.5 * sin(wait * 9.0))
	func _arrow(p: Vector2, area: Rect2, col: Color, a: float) -> void:
		var c := p.clamp(area.position, area.end)
		var d := (p - size * 0.5).normalized()
		var n := d.orthogonal()
		draw_circle(c, 26, Color(0.02, 0.04, 0.065, 0.7), true, -1.0, true)
		draw_colored_polygon(PackedVector2Array([c + d * 16, c - d * 9 + n * 12, c - d * 4, c - d * 9 - n * 12]), Color(col, 0.35 + 0.65 * a))
