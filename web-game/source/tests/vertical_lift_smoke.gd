extends "res://tests/branch_grayboxes_smoke.gd"

func _run() -> void:
	if "[validation]" not in str(ProjectSettings.get_setting("application/config/name")):
		quit(2)
		return
	Progress.test_record = null
	log_file = FileAccess.open("user://vertical_lift.jsonl", FileAccess.WRITE)
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--resume-lift-"):
			var id := argument.trim_prefix("--resume-lift-")
			var file := FileAccess.open(Progress.PATH, FileAccess.WRITE)
			file.store_string(FileAccess.get_file_as_string("user://lift_" + id + ".cfg"))
			file.close()
			await reload_scene()
			check(scene.index == room_index(id) + 1 and Progress.checkpoint() == scene.index,
				"a new process resumes the next room from a mid-lift disk commit: " + id)
			finish()
			return
	for plan in [["01-3", 1, "01-4"], ["04-2A", -1, "04-3"]]:
		await test_lift(plan[0], plan[1], plan[2])
	finish()

func test_lift(id: String, direction: int, destination: String) -> void:
	scenario = "lift-" + id
	Progress.store(room_index(id), 2, 3)
	await reload_scene()
	check(int(scene.room.get("exit_lift", 0)) == direction,
		"the route declares the correct vertical direction: " + id)
	# Isolate the transition; route traversal has its own real-input tests.
	scene.objective = scene.room.tasks.size()
	scene._update_objective()
	scene.pilot.respawn(scene.exit_point)
	record("fixture", "all tasks complete and player placed at final lift; no damage protection")
	await frames(8)
	check(scene.pilot.is_on_floor() and scene._near(scene.exit_point, 54),
		"the transition sample stands on real ground at the exit")
	var door_start: float = scene.door.position.y
	var player_start: float = scene.pilot.position.y
	await interact(4)
	check(scene.room.id == id and scene.moving_room and scene.pilot.locked
		and Progress.checkpoint() == room_index(destination),
		"actual E commits the next room and locks controls before motion: " + id)
	var file := FileAccess.open("user://lift_" + id + ".cfg", FileAccess.WRITE)
	file.store_string(FileAccess.get_file_as_string(Progress.PATH))
	file.close()
	await restore_key()
	check(scene.room.id == id and scene.moving_room and Progress.checkpoint() == room_index(destination),
		"actual R cannot cancel the mid-lift disk commit: " + id)
	await frames(20)
	check(scene.room.id == id and (scene.door.position.y - door_start) * direction > 10
		and (scene.pilot.position.y - player_start) * direction > 10,
		"door and pilot actually move together in the declared direction: " + id)
	for i in range(120):
		if scene.room.id != id:
			break
		await frames(1)
	check(scene.room.id == destination and not scene.moving_room and Progress.checkpoint() == scene.index,
		"the vertical lift reaches the intended playable room once: " + id)
	check(scene.weapon == 2 and scene.scrap == Progress.scrap_count(),
		"the destination preserves committed equipment and parts: " + id)
