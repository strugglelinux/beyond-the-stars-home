extends CanvasLayer

signal completed

const DURATION := 22.4
const LAUNCH := 3.55
const ORBIT := 7.4
const APPROACH := 13.7
const LANDING := 17.8
const CUTS := [LAUNCH, ORBIT, APPROACH, LANDING]
const OrbitArt = preload("res://orbit_art.gd")
const ENGINE_EFFECTS := preload("res://audio/swallow_departure.wav")
const SHIP := preload("res://art/SH_SWALLOW.png")
const EARTH := preload("res://earth_globe.gdshader")
const WORLD_TINTS := [Color("#dedce8"), Color("#88e7e1"), Color("#acbbc9"),
	Color("#a9c8f5"), Color("#d3eafd"), Color("#e8b0ad"), Color.WHITE]
const SIZE := Vector2(1280, 720)
const AMBER := Color("#f6bc76")
const MINT := Color("#a4e2d7")
const TEXT := Color("#e8eeed")
const DARK := Color("#0c1118")

var elapsed := 0.0
var ending := false
var frame_art: Node2D
var fade: ColorRect
var dialogue: Label
var location_label: Label
var skip_button: Button
var engines := AudioStreamPlayer.new()
var origin_chapter := -1
var arrival_chapter := -1
var arrival_title := ""
var cargo_summary := ""
var earth_view: SubViewport
var earth_material: ShaderMaterial


func _ready() -> void:
	if arrival_chapter == 6:
		earth_view = SubViewport.new()
		earth_view.size = Vector2i(512, 512)
		earth_view.transparent_bg = true
		add_child(earth_view)
		var disk := ColorRect.new()
		disk.size = Vector2(512, 512)
		earth_material = ShaderMaterial.new()
		earth_material.shader = EARTH
		disk.material = earth_material
		earth_view.add_child(disk)
	frame_art = Node2D.new()
	add_child(frame_art)
	frame_art.draw.connect(_draw_shot)
	_bar(Rect2(0, 0, 1280, 104), DARK)
	_bar(Rect2(0, 595, 1280, 125), DARK)
	_bar(Rect2(40, 84, 1200, 1), Color("#334650"))
	_bar(Rect2(40, 610, 1200, 1), Color("#334650"))
	location_label = _label(Vector2(42, 25), 26, TEXT)
	var speaker := _label(Vector2(42, 630), 19, MINT)
	speaker.text = "BEACON"
	dialogue = _label(Vector2(42, 664), 23, TEXT)

	fade = _bar(Rect2(Vector2.ZERO, SIZE), DARK)
	skip_button = Button.new()
	skip_button.text = "SKIP"
	skip_button.position = Vector2(1102, 47)
	skip_button.size = Vector2(135, 34)
	skip_button.focus_mode = Control.FOCUS_NONE
	skip_button.pressed.connect(skip)
	add_child(skip_button)
	engines.stream = ENGINE_EFFECTS
	engines.bus = &"SFX"
	engines.volume_db = -9.0
	add_child(engines)
	engines.play()
	_process(0.0)


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= DURATION:
		_finish()
		return
	if elapsed < LAUNCH:
		location_label.text = "SHOT_DOCK"
		dialogue.text = "LINE_BOARD" if elapsed < 1.55 else "LINE_THRUST"
	elif elapsed < ORBIT:
		location_label.text = "SHOT_ASCENT"
		dialogue.text = "LINE_ASCENT"
	elif elapsed < APPROACH:
		location_label.text = "SHOT_ORBIT"
		dialogue.text = "LINE_CORE" if elapsed < ORBIT + 2.6 else "LINE_TRANSIT"
	elif elapsed < LANDING:
		location_label.text = "SHOT_APPROACH"
		dialogue.text = "LINE_APPROACH"
	else:
		location_label.text = "SHOT_LANDING"
		dialogue.text = "LINE_LANDING"
	if arrival_chapter >= 0:
		var stage := "TRIP_DEPART"
		if elapsed < LAUNCH:
			dialogue.text = cargo_summary
		elif elapsed < ORBIT:
			stage = "TRIP_ASCENT_STAGE"
			dialogue.text = "TRIP_ASCENT"
		elif elapsed < APPROACH:
			stage = "TRIP_CRUISE_STAGE"
			dialogue.text = "TRIP_CRUISE"
		elif elapsed < LANDING:
			stage = "TRIP_APPROACH_STAGE"
			dialogue.text = "TRIP_APPROACH"
		else:
			stage = "TRIP_DOCKING" if arrival_chapter in [2, 3, 5] else "TRIP_REACHED"
			dialogue.text = "TRIP_ARRIVAL"
		location_label.text = tr(arrival_title) + "  ·  " + tr(stage)
	if is_instance_valid(earth_view):
		earth_material.set_shader_parameter("turn", elapsed * .014)
	var alpha := 1.0 - smoothstep(0.0, .59, elapsed)
	for cut in CUTS:
		alpha = maxf(alpha, 1.0 - smoothstep(0.03, .31, absf(elapsed - cut)))
	fade.color.a = maxf(alpha, smoothstep(21.57, DURATION, elapsed))
	var fullscreen := get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	skip_button.text = "SKIP_BUTTON" if fullscreen else "SKIP"
	skip_button.disabled = elapsed < 0.4
	frame_art.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("skip_departure", false):
		get_viewport().set_input_as_handled()
		if event is InputEventKey and get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]:
			get_window().mode = Window.MODE_WINDOWED
		else:
			skip()


func skip() -> void:
	if elapsed >= 0.4:
		_finish()


func _finish() -> void:
	if ending:
		return
	ending = true
	set_process(false)
	set_process_unhandled_input(false)
	hide()
	completed.emit()
	if elapsed < DURATION and engines.playing:
		var release := create_tween()
		release.tween_property(engines, "volume_db", -54.0, 0.16)
		release.tween_callback(queue_free)
	else:
		queue_free()


func _bar(rect: Rect2, color: Color) -> ColorRect:
	var bar := ColorRect.new()
	bar.position = rect.position
	bar.size = rect.size
	bar.color = color
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	return bar


func _label(at: Vector2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.position = at
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	add_child(label)
	return label


func _draw_shot() -> void:
	if elapsed < LAUNCH:
		_draw_hangar()
	elif elapsed < ORBIT:
		_draw_ascent()
	elif elapsed < APPROACH:
		_draw_orbit()
	elif elapsed < LANDING:
		_draw_approach()
	else:
		_draw_landing()


func _draw_world(chapter: int, fallback: Texture2D, at: Vector2, radius: float) -> void:
	if chapter == 6 and is_instance_valid(earth_view):
		frame_art.draw_circle(at, radius + 5, Color("#9ad7ff51"), true)
		frame_art.draw_texture_rect(earth_view.get_texture(), Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2), false)
	elif chapter in [2, 5]:
		OrbitArt.ringed(frame_art, at, radius, -.32 if chapter == 2 else .43, WORLD_TINTS[chapter])
	elif chapter >= 0:
		var texture := OrbitArt.FOUNDRY if chapter in [0, 4] else OrbitArt.X17
		OrbitArt.planet(frame_art, texture, at, radius, WORLD_TINTS[chapter])
	else:
		OrbitArt.planet(frame_art, fallback, at, radius)


func _draw_hangar() -> void:
	var ignition := smoothstep(1.45, 2.0, elapsed)
	var motion := smoothstep(2.10, LAUNCH, elapsed)
	frame_art.draw_rect(Rect2(Vector2.ZERO, SIZE), Color("#141d27"))
	for x in [0, 285, 570, 855, 1140]:
		frame_art.draw_rect(Rect2(x, 125, 250, 300), Color("#192731"))
		frame_art.draw_rect(Rect2(x + 16, 130, 16, 340), Color("#2a3941"))
		frame_art.draw_line(Vector2(x + 28, 377), Vector2(x + 214, 165), Color("#1e3039"), 24.0)
	for z in [175, 475, 550]:
		frame_art.draw_line(Vector2(0, z), Vector2(1280, z), Color("#344952"), 4.0)
	frame_art.draw_rect(Rect2(0, 477, 1280, 115), Color("#242d35"))
	for x in range(0, 1280, 72):
		frame_art.draw_line(Vector2(x, 541), Vector2(x + 26, 541), Color("#895e41"), 7.0)
	for x in [148, 493, 840, 1176]:
		frame_art.draw_rect(Rect2(x, 200, 65, 6), Color("#755e4c").lerp(AMBER, ignition))
		frame_art.draw_circle(Vector2(x + 31, 203), 32.0, Color(1.0, 0.66, 0.32, 0.055 * ignition))
	var at := Vector2(310 + 606 * motion, 468 - 110 * motion + sin(elapsed * 21.0) * ignition * 1.1)
	_draw_ship(at, 1.39, ignition, motion)


func _draw_ascent() -> void:
	var t := (elapsed - LAUNCH) / (ORBIT - LAUNCH)
	var flight := smoothstep(0.0, 1.0, t)
	OrbitArt.deep_field(frame_art, elapsed * .9, .78 + flight * .2)
	_draw_world(origin_chapter, OrbitArt.X17, Vector2(275 - 360 * flight, 907 + 174 * flight), 678.0 - 71.0 * flight)
	_draw_world(arrival_chapter, OrbitArt.FOUNDRY, Vector2(1075 - 178 * flight, 218), 26.0 + 17 * flight)
	# Thin streaks give scale to the climb as the ship clears the dust layer.
	for index in range(35):
		var y := 125.0 + fposmod(index * 31.73 + elapsed * 38.0, 470.0)
		var x := fposmod(index * 83.627 - elapsed * (105.0 + 3.9 * index), 1390.0) - 55.0
		frame_art.draw_line(Vector2(x, y), Vector2(x + 22 + index % 8 * 6, y - 9),
			Color(.96, .69, .53, .26 * (1.0 - flight)), 1.35, true)
	var size := lerpf(.90, .43, flight)
	_draw_ship(Vector2(310 + 512 * flight, 441 - 169 * flight), size, 1.0, .95, -.33, false)


func _draw_orbit() -> void:
	var t := (elapsed - ORBIT) / (APPROACH - ORBIT)
	var cruise := smoothstep(0.0, 1.0, t)
	OrbitArt.deep_field(frame_art, elapsed, .34)
	var origin := Vector2(143 - 214 * cruise, 460 + 60 * cruise)
	var origin_radius := 151.0 - 31 * cruise
	if origin_chapter < 0:
		OrbitArt.planet(frame_art, OrbitArt.X17, origin, origin_radius, Color("#d2c4cb"))
	else:
		_draw_world(origin_chapter, OrbitArt.X17, origin, origin_radius)
	OrbitArt.ringed(frame_art, Vector2(872 - 114 * cruise, 318 - 17 * cruise), 217.0 + 24 * cruise, -.29)
	OrbitArt.planet(frame_art, OrbitArt.X17, Vector2(301 - 95 * cruise, 189), 36.0, Color("#8b9cab"))
	_draw_world(arrival_chapter, OrbitArt.FOUNDRY, Vector2(1007 - 74 * cruise, 480 - 38 * cruise), 40.0 + 34.0 * cruise)
	var plot := PackedVector2Array([
		Vector2(219, 495), Vector2(378, 462), Vector2(532, 459), Vector2(667, 474), Vector2(763, 494), Vector2(904, 472)
	])
	for segment in range(plot.size() - 1):
		var step := plot[segment + 1] - plot[segment]
		for mark in range(0, 10, 2):
			frame_art.draw_line(plot[segment] + step * (mark / 10.0),
				plot[segment] + step * ((mark + 1) / 10.0), Color(.50, .86, .89, .36 * cruise), 1.25, true)
	_draw_beacon(Vector2(1007 - 74 * cruise, 480 - 38 * cruise), 47.0 + 34.0 * cruise, .65 * cruise)
	_draw_ship(Vector2(213 + 558 * cruise, 473 + sin(t * PI) * 22), .56 - .18 * cruise, .92, .36, -.04, false)


func _draw_approach() -> void:
	var t := (elapsed - APPROACH) / (LANDING - APPROACH)
	var descent := smoothstep(0.0, 1.0, t)
	OrbitArt.deep_field(frame_art, elapsed * 1.2, .13)
	OrbitArt.ringed(frame_art, Vector2(295 - 114 * descent, 222), 89.0 - 27 * descent, -.23, Color("#a4b7cb"))
	var moon := Vector2(897 - 249 * descent, 460 + 200 * descent)
	var radius := 179.0 + 306.0 * descent
	_draw_world(arrival_chapter, OrbitArt.FOUNDRY, moon, radius)
	var beacon := moon + Vector2(-.31 * radius, -.80 * radius)
	_draw_beacon(beacon, 22.0 - 7 * descent, 1.0)
	OrbitArt.star(frame_art, beacon, 6.2, Color("#b5faef"))
	_draw_ship(Vector2(296 + 192 * descent, 354 - 49 * sin(t * PI)), .69 - .32 * descent, .83, .43, .14, false)


func _draw_landing() -> void:
	var t := (elapsed - LANDING) / (DURATION - LANDING)
	var descent := smoothstep(0.0, .78, t)
	if arrival_chapter == 6:
		OrbitArt.deep_field(frame_art, elapsed, .1)
		_draw_world(6, OrbitArt.X17, Vector2(1035 - 94 * descent, 452), 341 + 43 * descent)
		_draw_ship(Vector2(280 + 322 * descent, 455 - 91 * descent), .83 - .27 * descent, .9, .28, -.14, false)
		return
	if arrival_chapter in [2, 3, 5]:
		OrbitArt.deep_field(frame_art, elapsed, .1)
		_draw_world(arrival_chapter, OrbitArt.X17, Vector2(960, 790), 479)
		frame_art.draw_rect(Rect2(0, 519, 1280, 76), Color("#1c2632"))
		frame_art.draw_line(Vector2(0, 518), Vector2(1280, 518), WORLD_TINTS[arrival_chapter], 2, true)
		for x in range(205, 940, 165):
			OrbitArt.star(frame_art, Vector2(x, 520), 6, MINT)
	else:
		OrbitArt.foundry_surface(frame_art, elapsed, WORLD_TINTS[arrival_chapter] if arrival_chapter >= 0 else Color.WHITE)
	OrbitArt.station(frame_art)
	for i in range(4):
		frame_art.draw_circle(Vector2(398 + i * 45, 515), (115 + 17.0 * i) * smoothstep(.25, .78, t),
			Color(.78, .65, .50, (1 - smoothstep(.74, 1.0, t)) * .035), true)
	_draw_ship(Vector2(170 + 148 * descent, 339 + 174 * descent), .77 + .17 * descent,
		lerpf(1.0, .58, descent), .52 * (1 - descent), .11 * (1 - descent))


func _draw_beacon(at: Vector2, radius: float, intensity: float) -> void:
	var tint := Color(.53, .90, .89, intensity)
	var pulse := fposmod(elapsed * .5, 1.0)
	frame_art.draw_arc(at, radius + 9.0 * pulse, 0.0, TAU, 48, Color(tint, intensity * (1.0 - pulse) * .55), 1.0, true)
	for ix in range(4):
		var dir := Vector2.from_angle(PI * .5 * ix)
		frame_art.draw_line(at + dir * (radius + 4), at + dir * (radius + 15), tint, 2.0, true)


func _draw_ship(at: Vector2, scale_factor: float, ignition: float, thrust: float, pitch := 0.0, shadow := true) -> void:
	if shadow:
		frame_art.draw_set_transform(at - Vector2(1, 1), 0.0, Vector2(1.0, 0.19))
		frame_art.draw_circle(Vector2.ZERO, 224.0 * scale_factor, Color(.03, .05, .08, .30))
	var sprite := Rect2(-Vector2(269.75, 206.25) * scale_factor, SHIP.get_size() * scale_factor)
	frame_art.draw_set_transform(at, pitch)
	if ignition > 0.01:
		for y in [128.0, 164.0]:
			var nozzle := sprite.position + Vector2(43.0, y) * scale_factor
			var plume := (21.0 + 235.0 * thrust + 9 * sin(elapsed * 55.0 + y)) * ignition
			for outer in range(2, -1, -1):
				var breadth := (5.0 + outer * 4.0) * maxf(.4, scale_factor)
				var tint := Color(.76, .99, 1.0, .8).lerp(Color(.18, .54, 1.0, .11), outer / 2.0)
				frame_art.draw_colored_polygon(PackedVector2Array([
					nozzle + Vector2(4, -breadth), nozzle + Vector2(-plume * (.48 + outer * .27), 0),
					nozzle + Vector2(4, breadth)
				]), tint)
			frame_art.draw_circle(nozzle, 16.5 * ignition, Color(.36, .85, 1.0, .16), true)
	frame_art.draw_texture_rect(SHIP, sprite, false, Color("#b4bac8").lerp(Color.WHITE, ignition))
	frame_art.draw_set_transform(Vector2.ZERO)
