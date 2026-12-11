extends Control

const Backdrop = preload("res://title_backdrop.gd")
const Dock = preload("res://dock.gd")
const Language = preload("res://language.gd")
const Progress = preload("res://journey_progress.gd")
const Route = preload("res://journey_route.gd")
const TITLE_FONT := preload("res://art/prologue/NotoSansSC-Prologue.woff2")

var launch := Button.new()
var new_game := Button.new()
var languages := OptionButton.new()
var summary := Label.new()
var restart_confirm := ConfirmationDialog.new()
var help := AcceptDialog.new()
var save_error := AcceptDialog.new()
var audio: CanvasLayer


func _ready() -> void:
	for action: StringName in [&"ui_accept", &"ui_cancel"]:
		var event := InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_A if action == &"ui_accept" else JOY_BUTTON_B
		if not InputMap.action_has_event(action, event):
			InputMap.action_add_event(action, event)
	var level_select = get_node("/root/LevelSelect")
	if level_select.active:
		level_select.clear_test()
	var backdrop := Node2D.new()
	add_child(backdrop)
	backdrop.draw.connect(Backdrop.draw.bind(backdrop))
	audio = get_node("/root/AudioSettings")
	audio.open_button.hide()
	var language = get_node("/root/Language")

	var title := Label.new()
	title.text = "TITLE_BRAND"
	title.position = Vector2(80, 100)
	title.add_theme_font_override("font", TITLE_FONT)
	title.add_theme_font_size_override("font_size", 66)
	add_child(title)
	var subtitle := Label.new()
	subtitle.text = "TITLE_SUBTITLE"
	subtitle.position = Vector2(83, 175)
	subtitle.add_theme_font_override("font", TITLE_FONT)
	subtitle.add_theme_font_size_override("font_size", 32)
	add_child(subtitle)
	summary.position = Vector2(82, 218)
	summary.size.x = 490
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.add_theme_font_size_override("font_size", 22)
	summary.add_theme_color_override("font_color", Color("#a4c5cd"))
	add_child(summary)

	var actions := VBoxContainer.new()
	actions.position = Vector2(80, 276)
	actions.size.x = 430
	actions.add_theme_constant_override("separation", 10)
	add_child(actions)
	var checkpoint := Progress.checkpoint()
	var dock_save := Dock.read_checkpoint()
	var has_save := checkpoint >= 0 or not dock_save.is_empty()
	launch.text = "TITLE_COMPLETION" if checkpoint == Route.ROOMS.size() else ("TITLE_CONTINUE" if has_save else "TITLE_START")
	launch.pressed.connect(_continue.bind(checkpoint) if has_save else _start_new)
	_add_button(actions, launch, true)

	new_game.text = "TITLE_NEW"
	new_game.pressed.connect(func() -> void:
		restart_confirm.popup_centered(Vector2i(610, 210))
		restart_confirm.get_cancel_button().grab_focus())
	_add_button(actions, new_game)
	new_game.visible = has_save

	var settings := Button.new()
	settings.text = "AUDIO_SETTINGS"
	settings.pressed.connect(audio._open)
	_add_button(actions, settings)
	var controls := Button.new()
	controls.text = "TITLE_CONTROLS"
	controls.pressed.connect(func() -> void: help.popup_centered(Vector2i(620, 335)))
	_add_button(actions, controls)
	if not OS.has_feature("web"):
		var quit_game := Button.new()
		quit_game.text = "TITLE_QUIT"
		quit_game.pressed.connect(get_tree().quit)
		_add_button(actions, quit_game)

	for language_name: String in Language.NAMES:
		languages.add_item(language_name)
	languages.select(maxi(0, Language.LOCALES.find(TranslationServer.get_locale())))
	languages.item_selected.connect(language.select)
	languages.item_selected.connect(func(_index: int) -> void: _show_progress(checkpoint, has_save))
	languages.position = Vector2(1033, 32)
	languages.size = Vector2(201, 44)
	languages.add_theme_font_size_override("font_size", 20)
	add_child(languages)

	restart_confirm.title = "TITLE_NEW"
	restart_confirm.dialog_text = "TITLE_NEW_CONFIRM"
	restart_confirm.get_label().autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	restart_confirm.get_label().add_theme_font_size_override("font_size", 20)
	restart_confirm.get_ok_button().text = "TITLE_NEW"
	restart_confirm.get_cancel_button().text = "RESTART_CANCEL"
	restart_confirm.confirmed.connect(_start_new)
	restart_confirm.canceled.connect(new_game.grab_focus)
	add_child(restart_confirm)
	help.title = "TITLE_CONTROLS"
	help.dialog_text = "TITLE_CONTROLS_BODY"
	help.get_label().autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.get_label().add_theme_font_size_override("font_size", 20)
	help.get_ok_button().text = "AUDIO_CLOSE"
	help.confirmed.connect(controls.grab_focus)
	help.canceled.connect(controls.grab_focus)
	add_child(help)
	save_error.title = "TITLE_NEW"
	save_error.dialog_text = "TITLE_SAVE_ERROR"
	save_error.get_ok_button().text = "AUDIO_CLOSE"
	add_child(save_error)

	_show_progress(checkpoint, has_save)
	launch.grab_focus()


func _exit_tree() -> void:
	if is_instance_valid(audio):
		audio.open_button.show()


func _show_progress(checkpoint: int, has_save: bool) -> void:
	if checkpoint == Route.ROOMS.size():
		summary.text = "TITLE_COMPLETE"
	elif checkpoint >= 0:
		var room: Dictionary = Route.ROOMS[checkpoint]
		summary.text = "%s · %s" % [room["id"], tr(room["name"])]
	elif has_save:
		summary.text = "DOCK_TITLE"


func _add_button(actions: VBoxContainer, button: Button, primary := false) -> void:
	button.custom_minimum_size.y = 58 if primary else 44
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 25 if primary else 20)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#a6e4d8") if primary else Color("#152630")
	normal.border_color = Color("#4e6d78")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 19
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#c4f3e5") if primary else Color("#243d49")
	var focus := normal.duplicate() as StyleBoxFlat
	focus.draw_center = false
	focus.border_color = Color("#edf9fa")
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("focus", focus)
	if primary:
		for color_key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(color_key, Color("#10232b"))
	actions.add_child(button)


func _continue(checkpoint: int) -> void:
	get_tree().change_scene_to_file(Progress.SCENE if checkpoint >= 0 else "res://dock.tscn")


func _start_new() -> void:
	var moved: Array[String] = []
	for path: String in [Dock.SAVE_PATH, Progress.PATH]:
		if not FileAccess.file_exists(path):
			continue
		if DirAccess.rename_absolute(path, path + ".previous") != OK:
			for previous: String in moved:
				if DirAccess.rename_absolute(previous + ".previous", previous) != OK:
					push_error("Could not restore " + previous)
			save_error.popup_centered(Vector2i(530, 150))
			return
		moved.append(path)
	get_tree().change_scene_to_file("res://prologue.tscn")
