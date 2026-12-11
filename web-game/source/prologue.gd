extends Control

const JourneyProgress = preload("res://journey_progress.gd")
const Dock := preload("res://dock.tscn")
const OrbitArt = preload("res://orbit_art.gd")
const LanguageSettings = preload("res://language.gd")
const SUBTITLE_FONT := preload("res://art/prologue/NotoSansSC-Prologue.woff2")
const PLATES := [
	preload("res://art/prologue/rain.jpg"),
	preload("res://art/prologue/ocean.jpg"),
	preload("res://art/prologue/chip.jpg"),
	preload("res://art/prologue/dock.jpg"),
]
const SIZE := Vector2(1280, 720)
const DARK := Color("#0b121b")
const INK := Color("#111d28")
const PAPER := Color("#edf3f3")
const MINT := Color("#a0eadf")
const DURATION := 38.5
const CUTS := [0.0, 4.5, 9.5, 15.5, 30.0, DURATION]
# Start time, subtitle heading, subtitle.
const CUES := [
	[0.0, "PRO_X17", "PRO_COLONY"],
	[4.5, "PRO_CHILDHOOD", "PRO_RAIN"],
	[9.5, "PRO_CHILDHOOD", "PRO_OCEAN"],
	[15.5, "PRO_INHERITANCE", "PRO_PROMISE"],
	[19.0, "PRO_REPAIR", "PRO_CHIP"],
	[22.0, "PRO_SIGNAL", "PRO_RADIO"],
	[30.0, "PRO_DOCK_LOCATION", "PRO_COORDINATES"],
	[34.5, "PRO_DOCK_LOCATION", "PRO_ENTRY"],
]

var elapsed := 0.0
var shot := 0
var cue := -1
var leaving := false
var picture := Node2D.new()
var heading: Label
var dialogue: Label
var title: Label
var fade: ColorRect
var languages := OptionButton.new()
var skip_button := Button.new()


func _ready() -> void:
	theme = Theme.new()
	theme.default_font = SUBTITLE_FONT
	add_child(picture)
	picture.draw.connect(_draw_shot)

	_panel(Rect2(0, 0, 1280, 88), Color(DARK, .88))
	_panel(Rect2(0, 556, 1280, 164), Color(DARK, .97))
	_panel(Rect2(0, 556, 1280, 1), Color("#405263"))
	_label("PRO_GAME", Rect2(42, 22, 570, 43), 28, PAPER)
	heading = _label("", Rect2(54, 576, 1160, 26), 17, MINT)
	dialogue = _label("", Rect2(54, 609, 1160, 87), 28, PAPER)
	dialogue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue.vertical_alignment = VERTICAL_ALIGNMENT_TOP

	title = _label("PRO_TITLE", Rect2(66, 294, 770, 91), 48, PAPER)
	title.add_theme_color_override("font_shadow_color", Color(DARK, .75))
	title.add_theme_constant_override("shadow_offset_y", 3)

	var settings: LanguageSettings = get_node("/root/Language")
	for name in LanguageSettings.NAMES:
		languages.add_item(name)
	languages.select(LanguageSettings.LOCALES.find(TranslationServer.get_locale()))
	languages.item_selected.connect(settings.select)
	_place_button(languages, Rect2(885, 23, 135, 42))

	skip_button.pressed.connect(_leave)
	_place_button(skip_button, Rect2(1035, 23, 202, 42))
	fade = _panel(Rect2(Vector2.ZERO, SIZE), DARK)
	_process(0.0)


func _process(delta: float) -> void:
	elapsed = minf(elapsed + delta, DURATION)
	if elapsed >= DURATION:
		_enter_dock()
		return

	while elapsed >= CUTS[shot + 1]:
		shot += 1
	if cue + 1 < CUES.size() and elapsed >= CUES[cue + 1][0]:
		while cue + 1 < CUES.size() and elapsed >= CUES[cue + 1][0]:
			cue += 1
		heading.text = CUES[cue][1]
		dialogue.text = CUES[cue][2]

	title.modulate.a = smoothstep(.7, 1.65, elapsed) * (1.0 - smoothstep(3.8, 4.5, elapsed))
	var local: float = elapsed - CUTS[shot]
	var remaining: float = CUTS[shot + 1] - elapsed
	fade.color.a = maxf(1.0 - smoothstep(0.0, .53, local), 1.0 - smoothstep(0.0, .39, remaining))
	var fullscreen := get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	skip_button.text = "PRO_SKIP_BUTTON" if fullscreen else "PRO_SKIP"
	picture.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_action_pressed("ui_cancel", false):
		get_viewport().set_input_as_handled()
		if get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]:
			get_window().mode = Window.MODE_WINDOWED
		else:
			_leave()
	elif event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START:
		get_viewport().set_input_as_handled()
		_leave()


func _leave() -> void:
	if leaving:
		return
	leaving = true
	set_process(false)
	skip_button.disabled = true
	var transition := create_tween()
	transition.tween_property(fade, "color:a", 1.0, .22)
	transition.tween_callback(_enter_dock)


func _enter_dock() -> void:
	set_process(false)
	set_process_unhandled_input(false)
	if JourneyProgress.checkpoint() >= 0:
		get_tree().change_scene_to_file(JourneyProgress.SCENE)
	else:
		get_tree().change_scene_to_packed(Dock)


func _draw_shot() -> void:
	var phase := smoothstep(0.0, 1.0, inverse_lerp(CUTS[shot], CUTS[shot + 1], elapsed))
	if shot == 3:
		phase = smoothstep(15.5, 22.0, elapsed)
	if shot == 0:
		OrbitArt.deep_field(picture, elapsed * .45, .0)
		OrbitArt.planet(picture, OrbitArt.X17, Vector2(968 - 43 * phase, 385 - 18 * phase), 285 + 47 * phase)
		picture.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(DARK, .17))
		return

	var texture: Texture2D = PLATES[shot - 1]
	var scale := maxf(SIZE.x / texture.get_width(), 550.0 / texture.get_height())
	var extent := texture.get_size() * scale * (1.03 + .08 * phase)
	var center := Vector2(640, 270 if shot == 4 else 318) + Vector2(22, -9) * phase
	var bounds := Rect2(center - extent * .5, extent)
	picture.draw_texture_rect(texture, bounds, false)
	match shot:
		1:
			_draw_rain(bounds)
		2:
			for y in range(155, 515, 6):
				picture.draw_line(Vector2(468, y), Vector2(942, y), Color(.65, .89, 1.0, .017))
		3:
			if elapsed >= 22.0:
				_draw_signal()
		4:
			_draw_dust()


func _draw_rain(bounds: Rect2) -> void:
	var pipe := bounds.position + bounds.size * Vector2(.629, .125)
	for index in range(23):
		var distance := fposmod(index * 82.3 + elapsed * (205.0 + index % 5 * 18.0), bounds.size.y * .72)
		var x := pipe.x + fposmod(index * 19.77, 53.0) - 21.0 + distance * .016
		var at := Vector2(x, pipe.y + distance)
		picture.draw_line(at, at + Vector2(.6, 7 + index % 12),
			Color(.74, .88, .96, .15 + (index % 5) * .018), 1.1, true)


func _draw_signal() -> void:
	var strength := smoothstep(22.0, 23.0, elapsed)
	var bounds := Rect2(885, 129, 313, 88)
	picture.draw_rect(bounds, Color(DARK, .72 * strength))
	picture.draw_rect(bounds, Color(MINT, .40 * strength), false, 1.0)
	var wave := PackedVector2Array()
	for index in range(100):
		var x := index / 99.0
		var envelope := pow(maxf(0.0, sin(PI * x)), .85) * (.46 + .54 * sin(x * 24.0 - minf(elapsed, 23.0) * 3.2) ** 2)
		var y := (sin(x * 115.0 - minf(elapsed, 23.0) * 17.0) + .32 * sin(x * 248.0 + minf(elapsed, 23.0) * 10.0)) * envelope
		wave.append(Vector2(905.0 + 273.0 * x, 173.0 + 24.0 * y))
	picture.draw_polyline(wave, Color(MINT, .86 * strength), 1.5, true)


func _draw_dust() -> void:
	for index in range(37):
		var x := fposmod(index * 105.4 + elapsed * (48.0 + index % 7 * 10.0), 1380.0) - 50.0
		var y := 285.0 + fposmod(index * 37.83, 270.0)
		picture.draw_line(Vector2(x, y), Vector2(x + 15 + index % 19, y - 2),
			Color(.96, .69, .42, .07 + index % 8 * .013), 1.1, true)


func _panel(rect: Rect2, tint: Color) -> ColorRect:
	var panel := ColorRect.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.color = tint
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	return panel


func _label(text_key: String, rect: Rect2, font_size: int, tint: Color) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.text = text_key
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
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
	add_child(button)
