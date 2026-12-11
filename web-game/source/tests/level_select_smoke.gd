extends SceneTree

const Progress = preload("res://journey_progress.gd")
const Selector = preload("res://level_select.gd")
const DOCK_SAVE := "user://dock9.json"
const DOCK_FIXTURE := '{"checkpoint":3,"stage":4,"weapon":2,"scrap":5}'


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if not ProjectSettings.get_setting("application/config/name").ends_with(" [validation]"):
		push_error("Use a project copy with a validation-only save directory.")
		quit(1)
		return
	var save := FileAccess.open(DOCK_SAVE, FileAccess.WRITE)
	save.store_string(DOCK_FIXTURE)
	save.close()
	var legacy := ConfigFile.new()
	legacy.set_value("route", "room", 15)
	legacy.save(Progress.PATH)
	check(Progress.checkpoint() == Selector.Route.ROOMS.size(), "a completed legacy journey stays completed")
	legacy.set_value("route", "room", 14)
	legacy.save(Progress.PATH)
	check(Selector.Route.ROOMS[Progress.checkpoint()]["id"] == "E-01",
		"the historical Earth epilogue checkpoint bypasses the new quarantine pier")
	legacy.set_value("route", "room", 8)
	legacy.set_value("route", "weapon", 3)
	legacy.set_value("route", "scrap", 9)
	legacy.save(Progress.PATH)
	check(Selector.Route.ROOMS[Progress.checkpoint()]["id"] == "04-3",
		"legacy progress keeps the same area after new rooms are inserted")
	legacy.set_value("route", "room_id", "05-3A")
	legacy.save(Progress.PATH)
	check(Selector.Route.ROOMS[Progress.checkpoint()]["id"] == "05-3A",
		"the expanded route can resume from a new area identifier")
	legacy.erase_section_key("route", "room_id")
	legacy.save(Progress.PATH)
	check(Progress.operations().is_empty(), "older saves default to no buffer or route-specific defenses")
	var journey_fixture := FileAccess.get_file_as_bytes(Progress.PATH)
	var selector: Selector = root.get_node("LevelSelect")
	change_scene_to_file(Selector.PROLOGUE)
	await scene_changed
	shortcut(KEY_F9)
	check(paused and selector.overlay.visible, "F9 opens the selector and pauses the current scene")
	shortcut(KEY_ESCAPE)
	check(not paused and not selector.overlay.visible, "Escape closes the selector without changing scenes")

	selector._select_group(0)
	var dock_entries := selector.targets.duplicate()
	check(dock_entries.size() == 10, "the prologue, eight dock stages and landing are listed")
	for target in dock_entries:
		selector._launch(target)
		await scene_changed
		check(selector.active and selector.badge.visible, "the test session is clearly marked")
		match target.x:
			Selector.Entry.PROLOGUE:
				check(current_scene.scene_file_path == Selector.PROLOGUE, "the prologue opens on demand")
				current_scene.skip_button.pressed.emit()
				await scene_changed
				check(current_scene.stage == 0, "skipping the test prologue starts a fresh test dock")
			Selector.Entry.DOCK:
				check(current_scene.stage == target.y and current_scene.checkpoint == Selector.DOCK_CHECKPOINTS[target.y],
					"Dock Nine stage %d opens at its matching checkpoint" % target.y)
				current_scene._store_checkpoint()
			Selector.Entry.LANDING:
				check(is_instance_valid(current_scene.arrival) and current_scene.finished, "the landing area opens directly")

	var count := 0
	for group in range(1, selector.boss_group):
		selector._select_group(group)
		for target in selector.targets.duplicate():
			selector._launch(target)
			await scene_changed
			check(current_scene.index == target.y, "Journey area %d opens directly" % target.y)
			if current_scene.room["id"] == "01-4":
				check(current_scene.landmark.position.x > current_scene.pilot.position.x and not current_scene.landmark.flip_h,
					"the Blockade Drill begins its left-facing entrance from the right in test mode")
			elif current_scene.room["id"] == "E-01":
				check(is_instance_valid(current_scene.epilogue) and not current_scene.sound.music.playing,
					"selecting E-01 opens the silent cinematic directly")
			elif current_scene.room["id"] == "E-00":
				check(is_instance_valid(current_scene.pilot) and not is_instance_valid(current_scene.epilogue),
					"the quarantine pier opens separately as a playable area")
			elif current_scene.machine_kind != &"":
				check(current_scene.landmark.position.x > current_scene.landmark_home.x and current_scene.boss_entry == 0.0,
					"%s begins at the right entrance in test mode" % current_scene.room["id"])
			count += 1
	check(count == 35, "all 34 playable journey areas and the epilogue are listed")

	var movie = current_scene.epilogue
	var previous_locale: int = movie.language_picker.selected
	var timestamp: float = movie.elapsed
	movie.language_picker.item_selected.emit(1)
	check(String(tr(movie.title.text)) == "尾声 · 海岸上的小树"
		and String(tr(movie.heading.text)) == "太阳系边缘"
		and String(tr(movie.captions.text)).begins_with("船队抵达太阳系")
		and String(tr(movie.skip_button.text)) == "跳过尾声 · Esc",
		"switching to Chinese translates the epilogue title, heading, caption, and skip control")
	movie.language_picker.item_selected.emit(0)
	check(String(tr(movie.title.text)) == "Epilogue · The Little Tree by the Sea"
		and String(tr(movie.heading.text)) == "The Solar System"
		and String(tr(movie.captions.text)).begins_with("The fleet reached")
		and String(tr(movie.skip_button.text)) == "Skip epilogue · Esc"
		and movie.elapsed == timestamp,
		"switching back to English preserves the current shot and refreshes its text")
	movie.language_picker.item_selected.emit(previous_locale)
	movie.skip_button.pressed.emit()
	check(current_scene.finished and Progress.checkpoint() == Selector.Route.ROOMS.size(),
		"skipping the epilogue reaches the end card and updates the in-memory checkpoint")
	selector._select_group(selector.boss_group)
	var boss_entries := selector.targets.duplicate()
	check(boss_entries.size() == 8, "the boss group lists Dock Nine and the seven journey arenas")
	for target in boss_entries:
		selector._launch(target)
		await scene_changed
		if target.x == Selector.Entry.BOSS_DOCK:
			check(current_scene.stage == 6, "the dock practice opens directly at the drill checkpoint")
		else:
			var id: String = Selector.Route.ROOMS[target.y]["id"]
			check(current_scene.index == target.y and current_scene.machine_kind == Selector.Route.MACHINES[id],
				"boss practice opens the dedicated arena for " + id)
		current_scene._advance()
		check(paused and selector.overlay.visible and selector.group_index == selector.boss_group
			and selector.targets[selector.areas.get_selected_items()[0]] == target,
			"completing a boss practice returns with that fight selected for replay")
		if target.x == Selector.Entry.BOSS_JOURNEY:
			check(Progress.checkpoint() == target.y, "boss practice completion does not advance the journey")
	selector._launch(Vector2i(Selector.Entry.DOCK, 6))
	await scene_changed
	current_scene._restart()
	check(current_scene.stage == 0, "restart only clears the current test")
	check(FileAccess.get_file_as_string(DOCK_SAVE) == DOCK_FIXTURE
		and FileAccess.get_file_as_bytes(Progress.PATH) == journey_fixture, "both regular save files are byte-for-byte unchanged")

	selector._return_to_save()
	await scene_changed
	check(not selector.active and current_scene.room["id"] == "04-3" and current_scene.weapon == 3
		and current_scene.scrap == 9, "exiting test mode resumes the regular checkpoint and equipment")
	var walkway := -1
	for i in Selector.Route.ROOMS.size():
		if Selector.Route.ROOMS[i]["id"] == "03-1A":
			walkway = i
			break
	Progress.store(walkway, 3, 9, 1, -1, 2, {"step": 3}, {"buffer": true, "corona_route": "uplink"})
	var midpoint_file := FileAccess.get_file_as_bytes(Progress.PATH)
	selector._launch(Vector2i(Selector.Entry.JOURNEY, walkway))
	await scene_changed
	check(current_scene.objective == 0 and Progress.middle_checkpoint().is_empty(),
		"selecting a test area starts its own fresh run even when the main save is mid-area")
	check(not current_scene.pilot.buffer_installed and Progress.operations().is_empty(), "the test begins without the main save's operations")
	Progress.store(walkway, 2, 4, 0, -1, 0, {"step": 3}, {"buffer": false, "corona_route": "perimeter"})
	check(FileAccess.get_file_as_bytes(Progress.PATH) == midpoint_file, "a test midpoint never writes the main save file")
	selector._return_to_save()
	await scene_changed
	check(current_scene.objective == 3 and current_scene.stage_platform.powered and current_scene.scrap == 9,
		"leaving F9 mode restores the real midpoint, basket and parts")
	check(current_scene.pilot.buffer_charged and Progress.operations()["corona_route"] == "uplink",
		"leaving F9 mode restores the real buffer and route choice")
	DirAccess.remove_absolute(DOCK_SAVE)
	Progress.clear()
	quit()


func shortcut(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	root.push_input(key)
	key = InputEventKey.new()
	key.keycode = code
	root.push_input(key)


func check(condition: bool, description: String) -> void:
	if condition:
		print("PASS ", description)
	else:
		push_error("FAIL " + description)
		quit(1)
		assert(false, description)
