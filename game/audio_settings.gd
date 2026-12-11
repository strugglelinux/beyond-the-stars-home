extends CanvasLayer

const PATH := "user://audio_settings.cfg"
const CHANNELS := {&"Master": "AUDIO_MASTER", &"Music": "AUDIO_MUSIC", &"SFX": "AUDIO_EFFECTS"}

var preferences := ConfigFile.new()
var save_delay := Timer.new()
var overlay := ColorRect.new()
var open_button := Button.new()
var close_button := Button.new()
var return_focus: Control
var toggles: Dictionary[StringName, CheckButton] = {}
var sliders: Dictionary[StringName, HSlider] = {}
var amounts: Dictionary[StringName, Label] = {}


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	save_delay.one_shot = true
	save_delay.wait_time = .3
	save_delay.timeout.connect(_save)
	add_child(save_delay)
	_build_interface()
	load_preferences()


func load_preferences() -> void:
	preferences.clear()
	preferences.load(PATH)
	for channel in CHANNELS:
		var enabled := bool(preferences.get_value(channel, "enabled", true))
		var percent := clampi(int(preferences.get_value(channel, "volume", 100)), 0, 100)
		toggles[channel].set_pressed_no_signal(enabled)
		sliders[channel].set_value_no_signal(percent)
		_apply(channel)


func _apply(channel: StringName) -> void:
	var index := AudioServer.get_bus_index(channel)
	var percent := int(sliders[channel].value)
	var enabled := toggles[channel].button_pressed
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(percent / 100.0, .0001)))
	AudioServer.set_bus_mute(index, not enabled or percent == 0)
	amounts[channel].text = "%d%%" % percent


func _changed(channel: StringName) -> void:
	preferences.set_value(channel, "enabled", toggles[channel].button_pressed)
	preferences.set_value(channel, "volume", int(sliders[channel].value))
	_apply(channel)
	save_delay.start()


func _save() -> void:
	var error := preferences.save(PATH)
	if error != OK:
		push_warning("Could not save audio settings: %s" % error_string(error))


func _build_interface() -> void:
	open_button.text = "AUDIO_SETTINGS"
	open_button.position = Vector2(1056, 151)
	open_button.size = Vector2(199, 34)
	open_button.focus_mode = Control.FOCUS_NONE
	open_button.pressed.connect(_open)
	add_child(open_button)

	overlay.color = Color(0.025, 0.045, 0.065, .76)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	overlay.hide()

	var panel := Panel.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -280
	panel.offset_right = 280
	panel.offset_top = -145
	panel.offset_bottom = 145
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#15212b")
	style.border_color = Color("#526975")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", style)
	overlay.add_child(panel)

	var title := Label.new()
	title.text = "AUDIO_SETTINGS"
	title.position = Vector2(24, 17)
	title.add_theme_font_size_override("font_size", 27)
	panel.add_child(title)

	var row_y := 71
	for channel in CHANNELS:
		var toggle := CheckButton.new()
		toggle.text = CHANNELS[channel]
		toggle.position = Vector2(23, row_y)
		toggle.size = Vector2(217, 39)
		panel.add_child(toggle)
		toggles[channel] = toggle
		var slider := HSlider.new()
		slider.position = Vector2(260, row_y + 9)
		slider.size = Vector2(202, 22)
		slider.max_value = 100
		slider.step = 1
		slider.tooltip_text = CHANNELS[channel]
		panel.add_child(slider)
		sliders[channel] = slider
		var amount := Label.new()
		amount.position = Vector2(475, row_y + 7)
		amount.size.x = 58
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		panel.add_child(amount)
		amounts[channel] = amount
		toggle.toggled.connect(func(_enabled: bool) -> void: _changed(channel))
		slider.value_changed.connect(func(_percent: float) -> void: _changed(channel))
		row_y += 51

	var credits := HBoxContainer.new()
	credits.name = "MusicCredits"
	credits.position = Vector2(24, 245)
	credits.add_theme_constant_override("separation", 10)
	panel.add_child(credits)
	for credit: Array in [
		["Tech Talk · Jason Shaw (Audionautix)", "https://audionautix.com/free-music/techno"],
		["CC BY 4.0", "https://creativecommons.org/licenses/by/4.0/"],
	]:
		var link := LinkButton.new()
		link.text = credit[0]
		link.uri = credit[1]
		link.add_theme_font_size_override("font_size", 14)
		link.add_theme_color_override("font_color", Color("#a4c5cd"))
		credits.add_child(link)

	close_button.text = "AUDIO_CLOSE"
	close_button.position = Vector2(407, 235)
	close_button.size = Vector2(130, 36)
	close_button.pressed.connect(_close)
	panel.add_child(close_button)


func _open() -> void:
	if get_tree().paused:
		return
	return_focus = get_viewport().gui_get_focus_owner()
	get_tree().paused = true
	overlay.show()
	toggles[&"Master"].grab_focus()


func _close() -> void:
	if not save_delay.is_stopped():
		save_delay.stop()
		_save()
	overlay.hide()
	get_tree().paused = false
	if is_instance_valid(return_focus):
		return_focus.grab_focus()
	return_focus = null


func _input(event: InputEvent) -> void:
	if overlay.visible and event.is_action_pressed("ui_cancel", false):
		get_viewport().set_input_as_handled()
		_close()
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		if overlay.visible and event.keycode == KEY_F10:
			get_viewport().set_input_as_handled()
			_close()
		elif event.keycode == KEY_F10 and not get_tree().paused:
			get_viewport().set_input_as_handled()
			_open()
