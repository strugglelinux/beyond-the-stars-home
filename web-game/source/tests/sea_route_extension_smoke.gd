extends "res://tests/branch_grayboxes_smoke.gd"

func _run() -> void:
	if "[validation]" not in str(ProjectSettings.get_setting("application/config/name")) or "[validation]" not in OS.get_user_data_dir():
		quit(2)
		return
	Progress.test_record = ConfigFile.new()
	log_file = FileAccess.open("user://sea_route_extension_smoke.jsonl", FileAccess.WRITE)
	record("environment", {"user_directory": OS.get_user_data_dir(), "engine": Engine.get_version_info()})
	create_timer(240).timeout.connect(func() -> void: quit(2))
	await test_harbor_preparation()
	await test_refinery_preparation()
	for id in ["02-1", "02-3"]:
		for route in ["lower", "upper"]:
			await test_extension(id, route)
	await finish()


func test_harbor_preparation() -> void:
	scenario = "02-1-original-and-auto"
	Progress.store(room_index("02-1"), 2, 3)
	await reload_scene()
	record("fixture", "fresh entrance; old tasks use real input; defenders are cleared by damage fixture to isolate progression, not combat skill")
	await walk_to(435)
	await frames(20)
	check(scene.objective == 0, "clinic task still requires E")
	await interact(100)
	check(scene.objective == 1, "actual E retains original module teaching")
	for batch in range(3):
		for enemy in scene.combat.enemies.duplicate():
			scene.combat._damage_enemy(enemy, enemy["pos"], 999)
		await frames(5)
	check(scene.combat.required_enemies() == 0, "old teaching waves cleared by labelled damage fixture")
	await walk_to(1080)
	check(scene.objective == 2 and not Input.is_action_pressed("interact"), "submarine station auto-confirms without E")
	check(Progress.middle_checkpoint().get("step", -1) == 2, "automatic submarine arrival saves stage2")
	check(scene.combat.required_enemies() == 3, "automatic arrival deploys the three new rear defenders")
	await restore_key()
	check(scene.objective == 2 and scene.section_gates[0].disabled, "R restores completed submarine task and open supply gate")
	check(scene.combat.required_enemies() == 3 and not scene.combat.enemies.any(func(enemy: Dictionary) -> bool: return enemy.get("wave", 0) == 1), "R restores only rear wave, never teaching wave")
	check(scene.get_meta("early_chapter")["pending_wave"].is_empty(), "R has no delayed teaching reinforcement")


func test_refinery_preparation() -> void:
	scenario = "02-3-original-and-auto"
	Progress.store(room_index("02-3"), 2, 3)
	await reload_scene()
	record("fixture", "damage-clear defenders to isolate three real E valves and automatic chip; hazards remain active")
	for enemy in scene.combat.enemies.duplicate():
		scene.combat._damage_enemy(enemy, enemy["pos"], 999)
	for step in range(3):
		var target: Vector2 = scene.room["tasks"][step][0]
		if target.y < 590:
			await walk_to(target.x - 100)
			await jump_to(target.x)
		else:
			await walk_to(target.x)
		await frames(20)
		check(scene.objective == step, "valve %d never auto-confirms" % (step + 1))
		await interact(180)
		check(scene.objective == step + 1, "valve %d completes with actual E" % (step + 1))
	await walk_to(1130)
	check(scene.objective == 4 and not Input.is_action_pressed("interact"), "refinery chip auto-collects without fourth E")
	check(Progress.middle_checkpoint().get("step", -1) == 4, "automatic chip saves stage4")
	await restore_key()
	check(scene.objective == 4 and scene.section_gates[0].disabled and scene.pilot.position.x > 1130, "R preserves three valves, chip and rear gate")

func test_extension(id: String, route: String) -> void:
	scenario = id + "-" + route
	var index := room_index(id)
	var step := 2 if id == "02-1" else 4
	var middle := {"step": step, "defeated": cleared_ids(index, step), "platform_cache": false}
	Progress.store(index, 2, 3, 0, -1, 0, middle)
	await reload_scene()
	record("fixture", "old objectives completed and enemies/waves cleared; normal damage/time; geometry-only input replay")
	check(scene.objective == step and scene.pilot.is_on_floor(), "safe post-original checkpoint restores")
	check(scene.section_gates[0].disabled, "previous-objective gate restores open")
	if route == "lower":
		await walk_to(scene.room["gaps"][0].x - 32)
		record("input", {"action": "walk into gap without jump", "frames": 24, "state": state()})
		Input.action_press("move_right")
		await frames(24)
		Input.action_release("move_right")
		await frames(110)
		check(scene.objective == step and scene.pilot.position.x < 1250 and scene.pilot.is_on_floor(), "actual walking fall restores safe completed checkpoint")
		check(scene.section_gates[0].disabled, "natural fall preserves completed section gate")
	await walk_to(1380)
	if route == "lower":
		await low_jump(1585)
		check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - (551 if id == "02-1" else 553)) < 6, "first lower tread actually landed")
		await low_jump(1735)
		check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - (537 if id == "02-1" else 540)) < 6, "second lower tread actually landed")
		await jump_to(2000)
	else:
		await jump_to(1490)
		check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - 410) < 6, "first upper tread actually landed")
		await jump_to(1710)
		check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - 395) < 6, "second upper tread actually landed")
		await jump_to(1910)
		check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - (485 if id == "02-1" else 490)) < 6, "upper rear firing position actually landed")
	check(scene.objective == step and scene.health > 0, "crossing completed without reset")
	await restore_key()
	check(scene.objective == step and scene.pilot.position.x < 1250 and scene.section_gates[0].disabled, "real R preserves original objectives and gate")
	await walk_to(1380)
	await low_jump(1585)
	await low_jump(1735)
	await jump_to(2000)
	var target: Vector2 = scene.room["tasks"].back()[0]
	await jump_to(target.x)
	check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - 482) < 6, "final control has physical landing")
	await frames(10)
	check(not Input.is_action_pressed("interact") and scene.objective == scene.room["tasks"].size(), "landing automatically delivers final task without E")
	await walk_to(scene.exit_point.x)
	await interact(3)
	check(scene.room["id"] == ("02-1A" if id == "02-1" else "02-3A"), "actual exit preserves route order")

func low_jump(x: float) -> bool:
	for i in range(90):
		if scene.pilot.is_on_floor():
			break
		await frames(1)
	var action := "move_right" if x > scene.pilot.position.x else "move_left"
	Input.action_press(action)
	Input.action_press("jump")
	for i in range(170):
		if i == 8:
			Input.action_release("jump")
		if absf(scene.pilot.position.x - x) < 13.0:
			Input.action_release(action)
		await frames(1)
		if i > 22 and scene.pilot.is_on_floor():
			break
	Input.action_release(action)
	Input.action_release("jump")
	Input.action_release("sprint")
	await frames(5)
	return absf(scene.pilot.position.x - x) < 30.0


