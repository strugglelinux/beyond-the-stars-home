extends SceneTree

const Prologue = preload("res://prologue.gd")
const Dock = preload("res://dock.gd")
const LanguageSettings = preload("res://language.gd")
const OPENING := "res://prologue.tscn"
const Progress = preload("res://journey_progress.gd")
const TITLE_SCENE := Progress.TITLE_SCENE


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if not ProjectSettings.get_setting("application/config/name").ends_with(" [validation]"):
		push_error("Run this in a copy of the project with a validation-only save directory.")
		quit(1)
		return
	Progress.test_record = null
	Progress.clear()
	DirAccess.remove_absolute(Dock.SAVE_PATH)
	DirAccess.remove_absolute(LanguageSettings.PATH)
	root.get_node("Language").load_preferences()

	var main: String = ProjectSettings.get_setting("application/run/main_scene")
	if not _check(main == TITLE_SCENE, "project starts with the title screen"):
		return
	change_scene_to_file(main)
	await scene_changed
	var title_screen = current_scene
	if not _check(title_screen.launch.text == "TITLE_START", "clean title screen offers the first playthrough"):
		return
	title_screen.launch.pressed.emit()
	await scene_changed
	var opening: Prologue = current_scene
	var has_audio_player := opening.get_children().any(func(child: Node) -> bool: return child is AudioStreamPlayer)
	if not _check(opening.dialogue.tr(opening.dialogue.text).begins_with("On X–17") and not has_audio_player,
		"opening starts in English with no score"):
		return
	opening.languages.item_selected.emit(1)
	if not _check(opening.dialogue.tr(opening.dialogue.text).begins_with("X—17 从不下雨")
		and opening.theme.default_font.has_char("远".unicode_at(0)),
		"subtitles respond to the language selector and render the Chinese character set"):
		return

	await create_timer(26.1).timeout
	if not _check(opening.shot == 3 and opening.dialogue.text == "PRO_RADIO",
		"the chip shot reveals the outer Solar System message"):
		return
	await scene_changed
	var dock: Dock = current_scene
	if not _check(dock.stage == 0 and not dock.player.locked and dock.goal.tr("GOAL_A").begins_with("拾取"),
		"the complete prologue enters the playable dock in the chosen language"):
		return
	if not _check(dock.sound.music.playing,
		"the dock score starts when the prologue ends"):
		return

	var save := FileAccess.open(Dock.SAVE_PATH, FileAccess.WRITE)
	save.store_string('{"checkpoint":2,"stage":3,"weapon":2,"scrap":4}')
	save.close()
	change_scene_to_file(OPENING)
	await scene_changed
	opening = current_scene
	if not _check(opening.languages.selected == 1, "language persists when the opening is replayed"):
		return
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	Input.parse_input_event(escape)
	await scene_changed
	dock = current_scene
	if not _check(dock.checkpoint == 2 and dock.stage == 3 and dock.weapon == 2,
		"Escape skips the opening and resumes the saved checkpoint"):
		return

	change_scene_to_file(OPENING)
	await scene_changed
	opening = current_scene
	opening.skip_button.pressed.emit()
	await scene_changed
	dock = current_scene
	if not _check(dock.checkpoint == 2 and not dock.player.locked, "the skip button also resumes gameplay"):
		return
	if not _check(dock.sound.music.playing,
		"skipping into the dock also starts its score"):
		return
	DirAccess.remove_absolute(Dock.SAVE_PATH)
	DirAccess.remove_absolute(LanguageSettings.PATH)
	quit()


func _check(condition: bool, description: String) -> bool:
	if condition:
		print("PASS ", description)
	else:
		push_error("FAIL " + description)
		quit(1)
	return condition
