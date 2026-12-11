extends SceneTree

const Progress = preload("res://journey_progress.gd")
const Route = preload("res://journey_route.gd")
const Dock = preload("res://dock.gd")
const Language = preload("res://language.gd")
const Audio = preload("res://audio_settings.gd")
const TITLE_SCENE := Progress.TITLE_SCENE

var menu: Control
var checks := 0
var failures := 0
var log_file: FileAccess


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if "[validation]" not in str(ProjectSettings.get_setting("application/config/name")) or "[validation]" not in OS.get_user_data_dir():
		quit(2)
		return
	Progress.test_record = null
	log_file = FileAccess.open("user://title_screen.jsonl", FileAccess.WRITE)
	clear_game_saves()
	for path in [Language.PATH, Audio.PATH]:
		DirAccess.remove_absolute(path)
	root.get_node("Language").load_preferences()
	root.get_node("AudioSettings").load_preferences()
	check(ProjectSettings.get_setting("application/run/main_scene") == TITLE_SCENE, "production entry is the title screen")
	await test_fresh_input_settings_language()
	await test_dock_continue()
	await test_journey_continue_and_restart()
	await test_completed_return()
	await test_bad_saves()
	await test_backup_failure()
	record("summary", {"checks": checks, "failures": failures})
	print("Title screen checks: ", checks, " failures: ", failures)
	if is_instance_valid(current_scene):
		current_scene.queue_free()
		await process_frame
		await process_frame
	quit(1 if failures else 0)


func frames(count: int) -> void:
	for i in range(count):
		await physics_frame


func key(code: int) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await frames(2)
	event = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	Input.parse_input_event(event)
	await frames(3)


func joy(button: int) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	record("controller_event", {"button": button, "ui_accept": event.is_action_pressed("ui_accept"),
		"accept_map": str(InputMap.action_get_events("ui_accept")), "scene": current_scene.get_script().resource_path})
	Input.parse_input_event(event)
	await frames(2)
	event = InputEventJoypadButton.new()
	event.button_index = button
	Input.parse_input_event(event)
	await frames(3)


func boot_title() -> void:
	change_scene_to_file(TITLE_SCENE)
	await scene_changed
	menu = current_scene
	await frames(4)


func check(value: bool, description: String) -> bool:
	checks += 1
	record("check", {"pass": value, "description": description})
	if value:
		print("PASS ", description)
	else:
		failures += 1
		push_error("FAIL " + description)
	return value


func record(kind: String, detail: Variant) -> void:
	log_file.store_line(JSON.stringify({"kind": kind, "detail": detail}))
	log_file.flush()


func clear_game_saves() -> void:
	Progress.clear()
	for path in [Dock.SAVE_PATH, Progress.PATH, Dock.SAVE_PATH + ".previous", Progress.PATH + ".previous"]:
		if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
			DirAccess.remove_absolute(path)


func write_dock_save() -> void:
	var file := FileAccess.open(Dock.SAVE_PATH, FileAccess.WRITE)
	file.store_string('{"checkpoint":2,"stage":3,"weapon":2,"scrap":4}')
	file.close()


func test_fresh_input_settings_language() -> void:
	await boot_title()
	check(menu.launch.text == "TITLE_START" and not menu.new_game.visible,
		"no-save title offers Start without a destructive New game action")
	check(menu.get_viewport().gui_get_focus_owner() == menu.launch and not menu.audio.open_button.visible,
		"title starts focused on Start and hides the separate in-game audio button")
	menu.languages.item_selected.emit(1)
	await frames(3)
	check(TranslationServer.get_locale() == "zh_CN" and menu.tr("TITLE_START") != "TITLE_START",
		"Chinese selector translates the title action")
	await boot_title()
	check(menu.languages.selected == 1, "title language selection survives a scene reload")
	menu.languages.item_selected.emit(0)
	check(TranslationServer.get_locale() == "en" and menu.tr("TITLE_START") != "TITLE_START",
		"English selector translates the title action")
	await joy(JOY_BUTTON_DPAD_DOWN)
	var settings = menu.get_viewport().gui_get_focus_owner()
	if check(is_instance_valid(settings) and settings.text == "AUDIO_SETTINGS",
		"controller Down skips hidden New game and selects Settings"):
		await joy(JOY_BUTTON_A)
		if check(paused and menu.audio.overlay.visible, "controllerA opens Settings and pauses the title"):
			menu.audio.sliders[&"Music"].value = 60
			menu.audio.toggles[&"SFX"].button_pressed = false
			await joy(JOY_BUTTON_B)
			check(not paused and not menu.audio.overlay.visible and menu.get_viewport().gui_get_focus_owner() == settings,
				"controllerB closes Settings and restores visible title focus")
			check(FileAccess.file_exists(Audio.PATH) and AudioServer.is_bus_mute(AudioServer.get_bus_index(&"SFX")),
				"title Settings commits changed volume and effects mute before closing")
	await joy(JOY_BUTTON_DPAD_UP)
	check(menu.get_viewport().gui_get_focus_owner() == menu.launch, "controllerUp returns to Start")
	await joy(JOY_BUTTON_A)
	check(current_scene.get_script().resource_path == "res://prologue.gd",
		"controllerA on clean title launches the original prologue")


func test_dock_continue() -> void:
	clear_game_saves()
	write_dock_save()
	await boot_title()
	check(menu.launch.text == "TITLE_CONTINUE" and menu.new_game.visible and menu.summary.text == "DOCK_TITLE",
		"valid Dock-only save offers Continue and identifies the Dock")
	menu.launch.pressed.emit()
	await scene_changed
	await frames(4)
	check(current_scene.checkpoint == 2 and current_scene.stage == 3 and current_scene.weapon == 2 and current_scene.scrap == 4,
		"Continue loads the saved Dock directly without replaying the prologue")


func test_journey_continue_and_restart() -> void:
	var index := 5
	Progress.store(index, 2, 9, 0, -1, 0, {"step": 1, "defeated": PackedStringArray(), "platform_cache": false})
	await boot_title()
	check(menu.launch.text == "TITLE_CONTINUE" and menu.summary.text == "%s · %s" % [Route.ROOMS[index].id, menu.tr(Route.ROOMS[index].name)],
		"journey save offers Continue with the current room ID and name")
	menu.launch.pressed.emit()
	await scene_changed
	await frames(4)
	check(current_scene.index == index and current_scene.objective == 1 and current_scene.scrap == 9,
		"Continue loads the saved journey room and midpoint")
	await boot_title()
	var dock_bytes := FileAccess.get_file_as_bytes(Dock.SAVE_PATH)
	var journey_bytes := FileAccess.get_file_as_bytes(Progress.PATH)
	var language_bytes := FileAccess.get_file_as_bytes(Language.PATH)
	var audio_bytes := FileAccess.get_file_as_bytes(Audio.PATH) if FileAccess.file_exists(Audio.PATH) else PackedByteArray()
	await joy(JOY_BUTTON_DPAD_DOWN)
	check(menu.get_viewport().gui_get_focus_owner() == menu.new_game,
		"controllerDown selects New journey from Continue")
	await joy(JOY_BUTTON_A)
	if not check(menu.restart_confirm.visible and menu.restart_confirm.get_cancel_button().has_focus(),
		"actualA opens New journey confirmation with Cancel focused by default"):
		return
	await joy(JOY_BUTTON_A)
	if not check(is_instance_valid(menu) and current_scene == menu and not menu.restart_confirm.visible
		and FileAccess.get_file_as_bytes(Dock.SAVE_PATH) == dock_bytes
		and FileAccess.get_file_as_bytes(Progress.PATH) == journey_bytes,
		"second actualA cancels New journey and leaves both saves byte-for-byte unchanged"):
		return

	menu.new_game.pressed.emit()
	await frames(4)
	check(menu.restart_confirm.visible, "New game first requests explicit confirmation")
	await key(KEY_ESCAPE)
	check(not menu.restart_confirm.visible and FileAccess.get_file_as_bytes(Dock.SAVE_PATH) == dock_bytes
		and FileAccess.get_file_as_bytes(Progress.PATH) == journey_bytes,
		"canceling New game leaves both saves byte-for-byte unchanged")
	check(menu.get_viewport().gui_get_focus_owner() == menu.new_game, "cancel restores focus to New game")
	menu.new_game.pressed.emit()
	await frames(3)
	menu.restart_confirm.get_ok_button().pressed.emit()
	await scene_changed
	await frames(4)
	check(current_scene.get_script().resource_path == "res://prologue.gd" and not FileAccess.file_exists(Dock.SAVE_PATH)
		and not FileAccess.file_exists(Progress.PATH), "confirmed New game archives active saves and starts the original prologue")
	check(FileAccess.get_file_as_bytes(Dock.SAVE_PATH + ".previous") == dock_bytes
		and FileAccess.get_file_as_bytes(Progress.PATH + ".previous") == journey_bytes,
		"confirmed New game preserves both exact previous saves in .previous files")
	check(FileAccess.get_file_as_bytes(Language.PATH) == language_bytes
		and (FileAccess.get_file_as_bytes(Audio.PATH) if FileAccess.file_exists(Audio.PATH) else PackedByteArray()) == audio_bytes,
		"confirmed New game preserves language and audio preferences byte-for-byte")


func test_completed_return() -> void:
	clear_game_saves()
	Progress.store(Route.ROOMS.size(), 3, 12)
	await boot_title()
	check(menu.launch.text == "TITLE_COMPLETION" and menu.summary.text == "TITLE_COMPLETE",
		"completed save offers View ending instead of ordinary Continue")
	var before := FileAccess.get_file_as_bytes(Progress.PATH)
	menu.launch.pressed.emit()
	await scene_changed
	await frames(4)
	var journey = current_scene
	check(is_instance_valid(journey.epilogue) and not is_instance_valid(journey.pilot),
		"View ending opens the cinematic without a playable actor")
	check(journey.finished and journey.epilogue.finished and Progress.checkpoint() == Route.ROOMS.size(),
		"completed-save View ending presents its final card and retains the completed journey marker")
	journey.epilogue.skip_button.pressed.emit()
	await scene_changed
	menu = current_scene
	await frames(4)
	check(current_scene.get_script().resource_path == TITLE_SCENE.replace(".tscn", ".gd")
		and menu.launch.text == "TITLE_COMPLETION" and FileAccess.get_file_as_bytes(Progress.PATH) == before,
		"finished ending returns to title without erasing or rewriting the completed save")


func test_bad_saves() -> void:
	clear_game_saves()
	for path in [Dock.SAVE_PATH, Progress.PATH]:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string("{ interrupted invalid save")
		file.close()
	await boot_title()
	check(menu.launch.text == "TITLE_START" and not menu.new_game.visible,
		"malformed save files are not presented as a playable Continue")
	menu.launch.pressed.emit()
	await scene_changed
	check(current_scene.get_script().resource_path == "res://prologue.gd"
		and FileAccess.file_exists(Dock.SAVE_PATH + ".previous") and FileAccess.file_exists(Progress.PATH + ".previous"),
		"starting after malformed saves still archives their original bytes")


func test_backup_failure() -> void:
	clear_game_saves()
	write_dock_save()
	Progress.store(0, 2, 3)
	var before_dock := FileAccess.get_file_as_bytes(Dock.SAVE_PATH)
	var before_journey := FileAccess.get_file_as_bytes(Progress.PATH)
	DirAccess.make_dir_absolute(Progress.PATH + ".previous")
	record("fixture", "empty directory at journey.cfg.previous forces second archive rename to fail; only isolated validation files")
	await boot_title()
	menu.new_game.pressed.emit()
	await frames(3)
	menu.restart_confirm.get_ok_button().pressed.emit()
	await frames(6)
	check(current_scene == menu and menu.save_error.visible, "archive failure keeps the title open and displays a save error")
	check(FileAccess.get_file_as_bytes(Dock.SAVE_PATH) == before_dock and FileAccess.get_file_as_bytes(Progress.PATH) == before_journey,
		"second-file archive failure rolls back the first move and preserves both current saves")
