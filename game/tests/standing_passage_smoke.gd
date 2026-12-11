extends "res://tests/branch_grayboxes_smoke.gd"


func _run() -> void:
	if "[validation]" not in str(ProjectSettings.get_setting("application/config/name")) or "[validation]" not in OS.get_user_data_dir():
		quit(2)
		return
	Progress.test_record = null
	log_file = FileAccess.open("user://standing_passage.jsonl", FileAccess.WRITE)
	for spec in [["01-3", 0], ["02-3", 1], ["03-1A", 1], ["04-1", 1], ["06-1", 2]]:
		await test_console_passage(spec[0], spec[1])
	await test_shelter_cover()
	await test_locked_gate()
	await test_moving_platform()
	await test_dock_passage()
	await finish()


func isolate_geometry(id: String) -> void:
	Progress.store(room_index(id), 2, 3)
	await reload_scene()
	scene.set_physics_process(false)
	scene.combat.set_physics_process(false)
	scene.combat.enemies.clear()
	scene.combat.bolts.clear()
	record("fixture", "room geometry unchanged; pause scene/combat simulation to isolate player collisions; actual player physics and input remain active")


func actual_standing_crossing(start: Vector2, target_x: float, description: String) -> void:
	release_keys()
	scene.pilot.respawn(start)
	await frames(6)
	var reached := await walk_to(target_x, false, 180)
	record("standing_crossing", {"description": description, "position": scene.pilot.position,
		"prone": scene.pilot.prone, "floor": scene.pilot.is_on_floor()})
	check(reached and not scene.pilot.prone and scene.pilot.is_on_floor()
		and absf(scene.pilot.position.y - start.y) < 4, description)


func test_console_passage(id: String, task_index: int) -> void:
	scenario = id + "-console-standing-passage"
	await isolate_geometry(id)
	var control: Vector2 = scene.room.tasks[task_index][0]
	await actual_standing_crossing(Vector2(control.x - 145, scene.FLOOR), control.x + 145,
		"actual rightward standing movement passes the ordinary console platform without prone")
	await actual_standing_crossing(Vector2(control.x + 145, scene.FLOOR), control.x - 145,
		"actual leftward standing movement passes the ordinary console platform without prone")
	scene.pilot.respawn(Vector2(control.x, scene.FLOOR))
	Input.action_press("prone")
	await frames(6)
	check(scene.pilot.prone, "manual prone remains available below the console")
	Input.action_release("prone")
	await frames(8)
	check(not scene.pilot.prone, "releasing manual prone below the console restores standing")
	scene.pilot.respawn(Vector2(control.x, scene.FLOOR))
	await frames(6)
	Input.action_press("jump")
	var rose_above := false
	for i in range(150):
		rose_above = rose_above or scene.pilot.position.y < control.y - 5
		if i == 38:
			Input.action_release("jump")
		await frames(1)
		if i > 25 and scene.pilot.is_on_floor():
			break
	Input.action_release("jump")
	check(rose_above and scene.pilot.is_on_floor() and absf(scene.pilot.position.y - control.y) < 4,
		"an actual jump passes up through and lands on the upper console without falling through")


func test_shelter_cover() -> void:
	scenario = "shelter-cover-standing-passage"
	await isolate_geometry("05-2")
	var cover: Rect2 = scene.room.prototype_cover
	await actual_standing_crossing(Vector2(cover.position.x - 65, scene.FLOOR), cover.end.x + 65,
		"actual rightward standing movement passes shelter cover without prone or a jump button")
	await actual_standing_crossing(Vector2(cover.end.x + 65, scene.FLOOR), cover.position.x - 65,
		"actual leftward standing movement passes shelter cover without prone or a jump button")
	scene.pilot.respawn(Vector2(cover.get_center().x, scene.FLOOR))
	Input.action_press("prone")
	await frames(6)
	Input.action_release("prone")
	await frames(8)
	check(not scene.pilot.prone, "manual prone release below shelter cover restores standing")
	scene.pilot.respawn(Vector2(cover.position.x - 65, scene.FLOOR))
	await frames(6)
	await jump_to(cover.get_center().x)
	check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - cover.position.y) < 4,
		"actual jump lands on the shelter cover upper surface")
	var ray_y := cover.get_center().y
	var wall: Dictionary = scene.combat._wall_between(Vector2(cover.position.x - 30, ray_y), Vector2(cover.end.x + 30, ray_y))
	check(not wall.is_empty(), "the shelter cover still blocks the actual combat terrain ray")

	Progress.store(room_index("05-2"), 2, 9, 0, -1, 0,
		{"step": 2, "defeated": cleared_ids(room_index("05-2"), 2), "platform_cache": false})
	await reload_scene()
	var disk := FileAccess.get_file_as_bytes(Progress.PATH)
	await walk_to(cover.position.x - 30)
	await restore_key()
	check(scene.objective == 2 and scene.weapon == 2 and scene.scrap == 9 and scene.loadout == 0,
		"actual shelter R preserves saved stage, resources and equipment")
	check(FileAccess.get_file_as_bytes(Progress.PATH) == disk,
		"actual shelter R leaves the persisted checkpoint unchanged")


func test_locked_gate() -> void:
	scenario = "real-door-blocking"
	await isolate_geometry("01-4")
	await walk_to(700, false, 150)
	check(scene.pilot.position.x < scene.room.gates[0].x and not scene.section_gates[0].disabled,
		"the actual closed boss entrance still blocks standing movement")


func test_moving_platform() -> void:
	scenario = "moving-platform-one-way"
	await isolate_geometry("01-3")
	var platform = load("res://stage_platform.gd").new()
	platform.configure([&"cargo", Vector2(350, 520), Vector2(440, 520), 180.0, 5.0, 1], 1)
	scene.world.add_child(platform)
	record("fixture", "normal StagePlatform instance over real safe floor; powered normal movement, not a whole cargo route")
	scene.pilot.respawn(Vector2(350, scene.FLOOR))
	await frames(6)
	Input.action_press("jump")
	var ascended_through := false
	for i in range(150):
		ascended_through = ascended_through or (scene.pilot.position.y < platform.position.y and scene.pilot.velocity.y < 0)
		if i == 38:
			Input.action_release("jump")
		await frames(1)
		if i > 25 and scene.pilot.is_on_floor():
			break
	Input.action_release("jump")
	check(ascended_through and scene.pilot.is_on_floor() and absf(scene.pilot.position.y - platform.position.y) < 5,
		"actual jump passes up through the moving platform and is caught from above")
	var before: Vector2 = scene.pilot.position
	await frames(35)
	check(scene.pilot.is_on_floor() and scene.pilot.position.x > before.x + 1,
		"a landed actor remains carried by the actual powered moving platform")


func test_dock_passage() -> void:
	scenario = "dock-standing-passage"
	release_keys()
	change_scene_to_file("res://dock.tscn")
	await scene_changed
	scene = current_scene
	await frames(6)
	scene.set_physics_process(false)
	scene.combat.set_physics_process(false)
	scene.combat.enemies.clear()
	scene.combat.bolts.clear()
	record("fixture", "Dock geometry unchanged, actors/hazards paused; actual player physics/input active")
	for spec in [[620.0, 1040.0], [1040.0, 620.0]]:
		scene.player.respawn(Vector2(spec[0], scene.FLOOR))
		await frames(6)
		await move_dock_actor(spec[1])
		check(absf(scene.player.position.x - spec[1]) < 20 and not scene.player.prone and scene.player.is_on_floor(),
			"actual Dock standing movement crosses the old crate and raised deck in direction " + str(spec[1]))
	scene.player.respawn(Vector2(850, scene.FLOOR))
	Input.action_press("prone")
	await frames(6)
	Input.action_release("prone")
	await frames(8)
	check(not scene.player.prone, "manual prone release below the Dock deck restores standing")
	scene.player.respawn(Vector2(2100, scene.FLOOR))
	await frames(6)
	await move_dock_actor(2310)
	check(scene.player.position.x < scene.gate.position.x and not scene.gate_collision.disabled,
		"the real closed Dock gate still blocks standing movement")


func move_dock_actor(target: float) -> void:
	var action := "move_right" if target > scene.player.position.x else "move_left"
	Input.action_press(action)
	for i in range(180):
		if absf(scene.player.position.x - target) < 11:
			break
		await frames(1)
	Input.action_release(action)
	await frames(5)


func state() -> Dictionary:
	if scene.get_script().resource_path == "res://dock.gd":
		return {"room": "Dock", "position": scene.player.position, "prone": scene.player.prone, "stage": scene.stage}
	return {"room": scene.room.id, "position": scene.pilot.position, "prone": scene.pilot.prone,
		"objective": scene.objective, "health": scene.health, "middle": scene.middle_snapshot}
