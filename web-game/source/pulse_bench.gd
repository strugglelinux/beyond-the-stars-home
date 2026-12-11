extends CanvasLayer

signal purchased(specialized: bool)

const Combat = preload("res://journey_combat.gd")
const Route = preload("res://journey_route.gd")
const INK := Color("#111e2a")
const BORDER := Color("#446579")
const MINT := Color("#9ce7d9")

var overlay := ColorRect.new()
var sample := Control.new()
var confirm := Button.new()
var close := Button.new()
var mode := Button.new()
var condition: Label
var title: Label
var explanation: Label
var target_caption: Label
var cards: Array[Label] = []
var current_level := 1
var next_level := 2
var module := 0
var tuned := false
var specialized := false
var basic_cost := 3
var price := 0
var balance := 0
var pulse_preview := 0.0
var preview_shots := 0


func _ready() -> void:
	layer = 21
	process_mode = Node.PROCESS_MODE_ALWAYS
	overlay.color = Color(0.023, 0.044, 0.065, .79)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	overlay.hide()

	var panel := Panel.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -376
	panel.offset_right = 376
	panel.offset_top = -220
	panel.offset_bottom = 220
	var style := StyleBoxFlat.new()
	style.bg_color = INK
	style.border_color = BORDER
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", style)
	overlay.add_child(panel)
	title = _label(panel, Rect2(26, 17, 510, 39), 28)
	explanation = _label(panel, Rect2(26, 62, 700, 29), 17)
	mode.position = Vector2(524, 22)
	mode.size = Vector2(202, 32)
	mode.pressed.connect(_toggle_mode)
	panel.add_child(mode)

	sample.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sample.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sample.draw.connect(_draw_samples)
	panel.add_child(sample)
	for i in range(2):
		var x := 46 + i * 362
		cards.append(_label(panel, Rect2(x, 108, 312, 26), 19))
		cards.append(_label(panel, Rect2(x, 267, 312, 27), 16))
	condition = _label(panel, Rect2(28, 319, 690, 30), 18)
	target_caption = _label(panel, Rect2(28, 350, 690, 22), 15)

	var demo := Button.new()
	demo.text = "PULSE_BENCH_FIRE"
	demo.position = Vector2(26, 378)
	demo.size = Vector2(236, 38)
	panel.add_child(demo)
	demo.pressed.connect(_fire_preview)

	close.text = "PULSE_BENCH_CLOSE"
	close.position = Vector2(374, 378)
	close.size = Vector2(152, 38)
	panel.add_child(close)
	close.pressed.connect(_close)
	confirm.text = "PULSE_BENCH_CONFIRM"
	confirm.position = Vector2(538, 378)
	confirm.size = Vector2(188, 38)
	panel.add_child(confirm)
	confirm.pressed.connect(_confirm)
	set_process(false)


func start(level: int, parts: int, cost: int, slot := 0, already_tuned := false) -> void:
	if overlay.visible or get_tree().paused:
		return
	current_level = level
	module = slot
	tuned = already_tuned
	specialized = module > 0 and (not tuned or level == 3)
	balance = parts
	basic_cost = cost
	pulse_preview = 0.0
	preview_shots = 0
	_refresh_comparison()
	get_tree().paused = true
	overlay.show()
	close.grab_focus()
	sample.queue_redraw()


func _toggle_mode() -> void:
	if module > 0 and current_level < 3:
		specialized = not specialized
		pulse_preview = 0.0
		_refresh_comparison()
		sample.queue_redraw()


func _refresh_comparison() -> void:
	title.text = "PULSE_BENCH_TITLE" if module == 0 else tr("MODULE_BENCH_TITLE") % tr(Combat.GEAR_KEYS[module])
	next_level = current_level if specialized else current_level + 1
	price = Combat.TUNING_COST if specialized else basic_cost
	mode.visible = module > 0 and current_level < 3
	mode.text = "BENCH_SHOW_BASIC" if specialized else "BENCH_SHOW_TUNING"
	explanation.text = "BENCH_PULSE_SHARED" if module == 0 else ("PULSE_BENCH_EFFECT" if not specialized else "BENCH_TUNING_EFFECT")
	target_caption.visible = module == 0
	target_caption.text = tr("BENCH_PULSE_TARGET") % _target_hp()
	cards[0].text = tr("PULSE_BENCH_NOW") % current_level + (" +" if tuned else "")
	cards[2].text = tr("PULSE_BENCH_NEXT") % next_level + (" +" if tuned or specialized else "")
	if module == 0:
		for i in range(2):
			var damage := Combat.module_power(0, current_level if i == 0 else next_level)
			cards[i * 2 + 1].text = tr("BENCH_PULSE_DAMAGE_HITS") % [damage, ceili(float(_target_hp()) / damage)]
	elif specialized:
		cards[1].text = _module_description(tuned)
		cards[3].text = _module_description(true)
	else:
		var damage_key := "BENCH_PELLET_DAMAGE" if module == 1 else "BENCH_DAMAGE"
		cards[1].text = tr(damage_key) % Combat.module_power(module, current_level)
		cards[3].text = tr(damage_key) % Combat.module_power(module, next_level)
	var own := specialized and tuned
	condition.text = tr("BENCH_ALREADY_TUNED") if own else tr(
		"PULSE_BENCH_COST" if balance >= price else "PULSE_BENCH_POOR") % [price, balance]
	condition.modulate = MINT if own or balance >= price else Color("#ffc28c")
	confirm.disabled = own or balance < price


func _module_description(with_tuning: bool) -> String:
	var state := int(with_tuning)
	match module:
		1: return tr("BENCH_SCATTER_RANGE") % Combat.SCATTER_RANGE[state]
		2: return tr("BENCH_RAIL_LIMIT") % Combat.RAIL_LIMIT[state]
		3: return tr("BENCH_EMP_STUN") % Combat.EMP_DURATION[state]
		4: return tr("BENCH_MORTAR_RADIUS") % Combat.MORTAR_RADIUS[state]
	return ""


func _label(parent: Control, box: Rect2, font_size: int) -> Label:
	var label := Label.new()
	label.position = box.position
	label.size = box.size
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _draw_samples() -> void:
	for i in range(2):
		var x := 26 + i * 362
		var level := current_level if i == 0 else next_level
		sample.draw_rect(Rect2(x, 94, 338, 211), Color("#1b3040"))
		sample.draw_rect(Rect2(x, 94, 338, 211), BORDER, false)
		var anchor := Vector2(x + 130, 222)
		var scale := 1.95 if module == 0 else 2.08
		var gun := Combat.PULSE_RECT if module == 0 else Combat.GEAR_RECT
		var frame := Rect2(anchor + gun.position * scale, gun.size * scale)
		var with_tuning := tuned or (specialized and i == 1)
		sample.draw_texture_rect(Combat.gear_texture(module, level), frame, false)
		if module > 0 and with_tuning:
			sample.draw_texture_rect(Combat.GEAR_TUNED[module - 1], frame, false)
		if level > 1:
			sample.draw_texture_rect(Combat.PACK_LEVELS[level - 1], Rect2(x + 15, 154, 77, 77), false)
		var muzzle := anchor + Vector2(Combat.MUZZLE_FORWARD, -Combat.MUZZLE_RISE) * scale
		var target := Vector2(x + 286, muzzle.y)
		if module == 0:
			_draw_target(target, level)
		if pulse_preview > 0.0:
			_draw_preview(muzzle, level, with_tuning, target)


func _target_hp() -> int:
	return int(Route.ENCOUNTERS["01-2"][1][3])


func _draw_target(at: Vector2, level: int) -> void:
	var hp := maxi(0, _target_hp() - preview_shots * Combat.module_power(0, level))
	var tint := Color.WHITE if hp > 0 else Color("#607281")
	sample.draw_line(at + Vector2(0, 34), at + Vector2(0, 49), BORDER, 3, true)
	sample.draw_line(at + Vector2(-16, 49), at + Vector2(16, 49), BORDER, 3, true)
	sample.draw_texture_rect(Combat.GUARD, Rect2(at - Vector2(28, 36), Vector2(56, 72)), false, tint)
	sample.draw_arc(at, 12, 0, TAU, 24, MINT if hp > 0 else BORDER, 1.5, true)
	sample.draw_rect(Rect2(at + Vector2(-24, -46), Vector2(48, 5)), BORDER)
	sample.draw_rect(Rect2(at + Vector2(-24, -46), Vector2(48.0 * hp / _target_hp(), 5)), MINT)
	sample.draw_string(ThemeDB.fallback_font, at + Vector2(-24, -52), "%d / %d" % [hp, _target_hp()], HORIZONTAL_ALIGNMENT_CENTER, 48, 14, MINT)
	if hp == 0:
		sample.draw_line(at + Vector2(-14, -14), at + Vector2(14, 14), MINT, 2, true)
		sample.draw_line(at + Vector2(-14, 14), at + Vector2(14, -14), MINT, 2, true)


func _draw_preview(muzzle: Vector2, level: int, with_tuning: bool, target: Vector2) -> void:
	var progress := 1.0 - pulse_preview
	var state := int(with_tuning)
	var color: Color = MINT if module == 0 else Combat.GEAR[module - 1][1]
	match module:
		1:
			for angle in [-.26, -.13, 0.0, .13, .26]:
				var ray := Vector2.from_angle(angle)
				var end: Vector2 = muzzle + ray * Combat.SCATTER_RANGE[state] * .28 * progress
				sample.draw_line(end - ray * 12, end, color, 2, true)
				sample.draw_circle(end, 2, color, true)
		2:
			var limit: int = Combat.RAIL_LIMIT[state]
			sample.draw_line(muzzle, muzzle + Vector2(31 * limit * progress, 0), color, 2 + level, true)
			for i in range(3):
				var at := muzzle + Vector2(29 + i * 27, 0)
				sample.draw_circle(at, 7, Color(color, .30) if i >= limit else color, false, 2, true)
		3:
			var at := muzzle + Vector2(83, 0)
			var remaining := clampf(Combat.EMP_DURATION[state] / Combat.EMP_DURATION[1] - progress * .8, 0.0, 1.0)
			sample.draw_arc(at, 13.0, -PI * .5, TAU * maxf(.001, remaining) - PI * .5, 24, color, 2.5, true)
			sample.draw_line(muzzle, at, Color(color, .44 * pulse_preview), 3, true)
		4:
			var points := PackedVector2Array()
			for i in range(13):
				var t := i / 12.0
				points.append(muzzle + Vector2(94 * t, -118.0 * t * (1.0 - t) + 8 * t))
			sample.draw_polyline(points, Color(color, .56), 2, true)
			sample.draw_circle(points[-1], Combat.MORTAR_RADIUS[state] * .19, Color(color, .21), true)
			sample.draw_circle(points[roundi(progress * 12)], 4, color, true)
		_:
			var head := muzzle.lerp(target, progress)
			sample.draw_line(head - Vector2(20 * (level - .25), 0), head, Color(color, pulse_preview * .75), 2 + level, true)
			sample.draw_circle(head, 2 + level * .65, color)


func _input(event: InputEvent) -> void:
	if not overlay.visible or event.is_echo() or not event.is_pressed():
		return
	if event.is_action_pressed("skip_departure") or event.is_action_pressed("prone") or event.is_action_pressed("ui_cancel"):
		_close()
	elif event.is_action_pressed("interact"):
		_confirm()
	elif event.is_action_pressed("fire"):
		_fire_preview()
	elif event.is_action_pressed("sprint") and mode.visible:
		_toggle_mode()
	else:
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	pulse_preview = maxf(0.0, pulse_preview - delta * 2.7)
	sample.queue_redraw()
	set_process(pulse_preview > 0.0)


func _fire_preview() -> void:
	if module == 0:
		if preview_shots * Combat.module_power(0, current_level) >= _target_hp():
			preview_shots = 0
		preview_shots += 1
	pulse_preview = 1.0
	set_process(true)
	sample.queue_redraw()


func _confirm() -> void:
	if not overlay.visible or confirm.disabled:
		return
	_close()
	purchased.emit(specialized)


func _close() -> void:
	if not overlay.visible:
		return
	overlay.hide()
	set_process(false)
	get_tree().paused = false
