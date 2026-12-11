extends CanvasLayer

signal completed
signal return_requested

const Orbit = preload("res://orbit_art.gd")
const LanguageSettings = preload("res://language.gd")
const SUBTITLE_FONT := preload("res://art/epilogue/NotoSansSC-Epilogue.woff2")
const GLOBE := preload("res://earth_globe.gdshader")
const WATCH := preload("res://art/journey/IT_WATCH.png")
const SWALLOW := preload("res://art/SH_SWALLOW.png")
const ESCORT := preload("res://art/journey/SH_FIGHTER.png")
const FREIGHT := preload("res://art/journey/SH_TRANSPORT.png")
const PLATES := [
	preload("res://art/epilogue/first-shore.png"),
	preload("res://art/epilogue/relief-station.png"),
	preload("res://art/epilogue/planting.png"),
	preload("res://art/epilogue/one-year-later.png"),
	preload("res://art/epilogue/cockpit.png"),
]
const PLATE_PANS := [
	Vector2(396, 317), Vector2(339, 330), Vector2(374, 270),
	Vector2(376, 353), Vector2(350, 340),
]

const SIZE := Vector2(1280, 720)
const DARK := Color("#0b121b")
const INK := Color("#111d28")
const PAPER := Color("#edf3f3")
const MINT := Color("#a0eadf")
const DURATION := 74.0
const CUTS := [0.0, 9.0, 22.0, 32.0, 48.0, 57.0, DURATION]
const HEADINGS := [
	"EPILOGUE_SHOT_ARRIVAL", "EPILOGUE_SHOT_SHORE", "EPILOGUE_SHOT_RELIEF",
	"EPILOGUE_SHOT_PLANTING", "EPILOGUE_SHOT_YEAR", "EPILOGUE_SHOT_SWALLOW",
]
const CUES := [
	[0.0, "EPILOGUE_ARRIVE"], [4.5, "EPILOGUE_SETTLE"], [9.0, "EPILOGUE_FIRST_SEA"],
	[15.0, "EPILOGUE_SISTER"], [22.0, "EPILOGUE_SUMI"], [27.0, "EPILOGUE_KAEN"],
	[32.0, "EPILOGUE_SEEDS"], [37.0, "EPILOGUE_SAPLING"], [42.0, "EPILOGUE_MARKER"],
	[48.0, "EPILOGUE_YEAR"], [52.5, "EPILOGUE_RETURN_PLAN"], [57.0, "EPILOGUE_BEACON"],
	[63.0, "EPILOGUE_ALI"], [67.0, "EPILOGUE_LIN"], [71.0, "EPILOGUE_LAST_LINE"],
]

var elapsed := 0.0
var shot := 0
var cue := -1
var finished := false
var picture := Node2D.new()
var interface := Control.new()
var language_picker := OptionButton.new()
var skip_button := Button.new()
var title: Label
var heading: Label
var captions: Label
var shade: ColorRect
var audio_button: Button
var globe: ViewportTexture
var globe_material := ShaderMaterial.new()


func _ready() -> void:
	layer = 8
	var planet_view := SubViewport.new()
	planet_view.size = Vector2i(512, 512)
	planet_view.transparent_bg = true
	planet_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(planet_view)
	globe_material.shader = GLOBE
	var disk := ColorRect.new()
	disk.size = Vector2(512, 512)
	disk.material = globe_material
	planet_view.add_child(disk)
	globe = planet_view.get_texture()
	add_child(picture)
	picture.draw.connect(_draw_shot)

	interface.size = SIZE
	interface.theme = Theme.new()
	interface.theme.default_font = SUBTITLE_FONT
	add_child(interface)
	_panel(Rect2(0, 0, 1280, 88), Color(DARK, .88))
	_panel(Rect2(0, 556, 1280, 164), Color(DARK, .97))
	_panel(Rect2(0, 556, 1280, 1), Color("#405263"))
	_label("PRO_GAME", Rect2(42, 22, 570, 43), 28, PAPER)
	heading = _label("", Rect2(54, 576, 1160, 26), 17, MINT)
	captions = _label("", Rect2(54, 609, 1160, 87), 28, PAPER)
	captions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	captions.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	title = _label("JOURNEY_R14", Rect2(66, 294, 1070, 91), 46, PAPER)
	title.add_theme_color_override("font_shadow_color", Color(DARK, .75))
	title.add_theme_constant_override("shadow_offset_y", 3)

	var settings: LanguageSettings = get_node("/root/Language")
	for language_name in LanguageSettings.NAMES:
		language_picker.add_item(language_name)
	language_picker.select(maxi(0, LanguageSettings.LOCALES.find(TranslationServer.get_locale())))
	language_picker.item_selected.connect(settings.select)
	_place_button(language_picker, Rect2(885, 23, 135, 42))

	skip_button.text = "EPILOGUE_SKIP"
	skip_button.pressed.connect(func() -> void:
		if finished:
			return_requested.emit()
		else:
			finish())
	_place_button(skip_button, Rect2(1035, 23, 202, 42))
	shade = _panel(Rect2(Vector2.ZERO, SIZE), DARK)

	audio_button = get_node("/root/AudioSettings").open_button
	audio_button.hide()
	_process(0.0)


func _exit_tree() -> void:
	if is_instance_valid(audio_button):
		audio_button.show()


func _process(delta: float) -> void:
	if finished:
		return
	elapsed = minf(elapsed + delta, DURATION)
	if elapsed >= DURATION:
		finish()
		return
	while elapsed >= CUTS[shot + 1]:
		shot += 1
	while cue + 1 < CUES.size() and elapsed >= CUES[cue + 1][0]:
		cue += 1
		heading.text = HEADINGS[shot]
		captions.text = CUES[cue][1]
	var local: float = elapsed - CUTS[shot]
	var remaining: float = CUTS[shot + 1] - elapsed
	var fade_out := 0.0 if shot == CUTS.size() - 2 else 1.0 - smoothstep(0.0, .39, remaining)
	shade.color.a = maxf(1.0 - smoothstep(0.0, .53, local), fade_out)
	title.modulate.a = smoothstep(.7, 1.65, elapsed) * (1.0 - smoothstep(4.4, 7.6, elapsed))
	globe_material.set_shader_parameter("turn", elapsed * .012)
	var fullscreen := get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	skip_button.text = "SKIP_BUTTON" if fullscreen else "EPILOGUE_SKIP"
	picture.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("skip_departure", false):
		return
	get_viewport().set_input_as_handled()
	var window := get_window()
	if event is InputEventKey and window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]:
		window.mode = Window.MODE_WINDOWED
	elif not finished:
		finish()


func finish() -> void:
	if finished:
		return
	finished = true
	elapsed = DURATION
	shot = CUTS.size() - 2
	globe_material.set_shader_parameter("turn", elapsed * .012)
	shade.color.a = 0.0
	title.text = "JOURNEY_END"
	title.modulate.a = 1.0
	heading.text = "JOURNEY_R14"
	captions.text = "EPILOGUE_LAST_LINE"
	skip_button.text = "TITLE_MENU"
	picture.queue_redraw()
	completed.emit()


func _draw_shot() -> void:
	var t: float = elapsed - CUTS[shot]
	if shot == 0:
		_arrival(t)
		return

	var texture: Texture2D = PLATES[shot - 1]
	var phase := smoothstep(0.0, 1.0, inverse_lerp(CUTS[shot], CUTS[shot + 1], elapsed))
	var scale := maxf(SIZE.x / texture.get_width(), 550.0 / texture.get_height())
	var extent := texture.get_size() * scale * (1.03 + .08 * phase)
	var pan: Vector2 = PLATE_PANS[shot - 1]
	var center := Vector2(640 + 22 * phase, lerpf(pan.x, pan.y, phase))
	var bounds := Rect2(center - extent * .5, extent)

	var orbit := smoothstep(13.6, 15.5, t) if shot == 5 else 0.0
	if orbit > 0.0:
		Orbit.deep_field(picture, elapsed * .58, .0)
		_planet(Vector2(947 - t, 383), 314.0)
	if orbit < 1.0:
		picture.draw_texture_rect(texture, bounds, false, Color(1.0, 1.0, 1.0, 1.0 - orbit))
		if shot == 1:
			var memory := smoothstep(4.8, 5.5, t) * (1.0 - smoothstep(10.0, 11.0, t))
			picture.draw_circle(Vector2(1040, 422), 62, Color(DARK, memory * .48))
			picture.draw_texture_rect(WATCH, Rect2(996, 378, 88, 88), false, Color(1, 1, 1, memory))
		if shot == 3 and t >= 10.0:
			var marker := bounds.position + bounds.size * Vector2(.617, .719)
			picture.draw_string(SUBTITLE_FONT, marker, "X—17", HORIZONTAL_ALIGNMENT_LEFT,
				-1.0, 16, Color("#3e291d", smoothstep(10.0, 10.8, t)))
		elif shot == 5:
			_draw_terminal(bounds, t, 1.0 - orbit)


func _draw_terminal(bounds: Rect2, t: float, opacity: float) -> void:
	var warning := t < 10.0
	var color := Color("#ffd695") if warning else MINT
	var origin := bounds.position + bounds.size * Vector2(.534, .45)
	var message := tr("EPILOGUE_DASH_WARNING" if warning else "EPILOGUE_DASH_ACK")
	picture.draw_string(SUBTITLE_FONT, origin, message, HORIZONTAL_ALIGNMENT_LEFT,
		-1.0, 12, Color(color, opacity))
	for i in range(16):
		var x := i * 5.8
		var height := 6.0 + sin(t * 6.0 + i * .82) * (4.0 if warning else 1.5)
		var tip := origin + Vector2(x, 20)
		picture.draw_line(tip, tip - Vector2(0, height), Color(color, opacity * .6), 1.0, true)


func _arrival(t: float) -> void:
	Orbit.deep_field(picture, t * .58, 0.0)
	var center := Vector2(978 - t * 12, 390 + t * 3)
	var radius := 276.0 + t * 3.1
	_planet(center, radius)
	for i in range(3):
		var position := Vector2(60 + i * 125 + t * (50 - i * 5), 401 - i * 57 - t * (10 + i))
		picture.draw_line(position - Vector2(83.0 - i * 8, -10), position,
			Color("#98d6ff", .40 - i * .075), 4.0 - i * .65, true)
		_ship(SWALLOW if i == 0 else FREIGHT, position, 175 - i * 32)
	var escort := Vector2(985 - t * 32, 184 + t * 14)
	_ship(ESCORT, escort, 102, true)
	picture.draw_circle(escort + Vector2(-31, 3), 4, Color("#b4f2ed", .62 + sin(t * 8.0) * .28), true)


func _planet(center: Vector2, radius: float) -> void:
	picture.draw_circle(center, radius + 13.0, Color("#74bfff12"), true)
	picture.draw_circle(center, radius + 5.0, Color("#85cbff4d"), true)
	picture.draw_texture_rect(globe, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false)


func _ship(texture: Texture2D, center: Vector2, width: float, left := false) -> void:
	var scale := width / texture.get_width()
	picture.draw_set_transform(center, 0.0, Vector2(-scale if left else scale, scale))
	picture.draw_texture(texture, -texture.get_size() * .5)
	picture.draw_set_transform(Vector2.ZERO)


func _panel(rect: Rect2, tint: Color) -> ColorRect:
	var panel := ColorRect.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.color = tint
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	interface.add_child(panel)
	return panel


func _label(text_key: String, rect: Rect2, font_size: int, tint: Color) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.text = text_key
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	interface.add_child(label)
	return label


func _place_button(button: Button, rect: Rect2) -> void:
	button.position = rect.position
	button.size = rect.size
	button.add_theme_font_size_override("font_size", 18)
	var style := StyleBoxFlat.new()
	style.bg_color = INK
	style.border_color = Color("#486375")
	style.set_border_width_all(1)
	style.content_margin_left = 9
	style.content_margin_right = 9
	button.add_theme_stylebox_override("normal", style)
	interface.add_child(button)
