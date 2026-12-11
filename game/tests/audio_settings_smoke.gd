extends SceneTree

const Settings = preload("res://audio_settings.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if not ProjectSettings.get_setting("application/config/name").ends_with(" [validation]"):
		push_error("Run this in a copy with a validation-only save directory.")
		quit(1)
		return
	var settings: Settings = root.get_node("AudioSettings")
	DirAccess.remove_absolute(Settings.PATH)
	settings.load_preferences()
	var music := AudioServer.get_bus_index(&"Music")
	var sfx := AudioServer.get_bus_index(&"SFX")
	if not _check(music > 0 and sfx > 0 and settings.sliders[&"Master"].value == 100,
		"audio buses default to full volume"):
		return

	settings.open_button.pressed.emit()
	settings.sliders[&"Music"].value = 40
	settings.toggles[&"Music"].button_pressed = false
	if not _check(paused and settings.overlay.visible and AudioServer.is_bus_mute(music)
		and not AudioServer.is_bus_mute(sfx) and is_equal_approx(AudioServer.get_bus_volume_db(music), linear_to_db(.4)),
		"the menu pauses gameplay and music can be adjusted and muted separately"):
		return

	settings.sliders[&"SFX"].value = 0
	if not _check(AudioServer.is_bus_mute(sfx), "zero volume is silent"):
		return
	settings.close_button.pressed.emit()
	if not _check(not paused and not settings.overlay.visible, "closing resumes gameplay"):
		return
	settings.sliders[&"Music"].set_value_no_signal(100)
	settings.toggles[&"Music"].set_pressed_no_signal(true)
	settings.load_preferences()
	if not _check(settings.sliders[&"Music"].value == 40 and not settings.toggles[&"Music"].button_pressed,
		"the selected volume and mute state survive reloading preferences"):
		return

	settings.toggles[&"Music"].button_pressed = true
	if not _check(not AudioServer.is_bus_mute(music) and AudioServer.is_bus_mute(sfx)
		and is_equal_approx(AudioServer.get_bus_volume_db(music), linear_to_db(.4)),
		"turning music back on restores the selected volume"):
		return
	settings.open_button.pressed.emit()
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	if not _check(not paused, "Escape also closes the audio menu"):
		return
	DirAccess.remove_absolute(Settings.PATH)
	quit()


func _check(condition: bool, description: String) -> bool:
	if condition:
		print("PASS ", description)
	else:
		push_error("FAIL " + description)
		quit(1)
	return condition
