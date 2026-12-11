extends "res://tests/branch_grayboxes_smoke.gd"


func _run() -> void:
	if "[validation]" not in str(ProjectSettings.get_setting("application/config/name")) or "[validation]" not in OS.get_user_data_dir():
		push_error("Use isolated [validation] project.")
		quit(2)
		return
	Progress.test_record = ConfigFile.new()
	log_file = FileAccess.open("user://old_city_extension_smoke.jsonl", FileAccess.WRITE)
	record("environment", {"user_directory": OS.get_user_data_dir(), "engine": Engine.get_version_info()})
	create_timer(240).timeout.connect(func() -> void: quit(2))
	await test_pump()
	await test_pressure()
	for route in ["upper", "lower"]:
		await test_route(route)
	await finish()

func test_pump() -> void:
	scenario = "pump-live-entry"
	Progress.store(room_index("02-2"), 2, 3)
	await reload_scene()
	record("fixture", "fresh room, live enemies and hazards, no protection; real movement to pump")
	await walk_to(320, true)
	await jump_to(430)
	check(scene.room_width == 5040 and scene.pilot.is_on_floor() and absf(scene.pilot.position.y - 482) < 6, "actual jump reaches pump platform")
	await interact(180)
	record("pump_after_hold", {"prompt": scene.prompt.text, "state": state()})
	check(scene.objective == 1, "actual E closes near surge and advances pump objective")
	check(Progress.middle_checkpoint().get("step", -1) == 1, "pump commits checkpoint")
	await restore_key()
	check(scene.objective == 1 and absf(scene.pilot.position.x - 430) < 20, "R restores pump-complete checkpoint")
	var early = load("res://early_chapter.gd")
	check(early.hazard_off(scene, scene.field_hazards[0]), "near surge remains closed after R")
	check(not early.hazard_off(scene, scene.field_hazards[1]), "far pressure jet is not disabled by pump")

func checkpoint_fixture() -> void:
	var index := room_index("02-2")
	Progress.store(index, 2, 3, 0, -1, 0, {"step": 1, "defeated": cleared_ids(index, 1), "platform_cache": false})
	await reload_scene()
	record("fixture", "pump-complete checkpoint with encounter IDs cleared; route geometry/hazards remain normal; no immunity or time change")

func test_pressure() -> void:
	scenario = "far-pressure-state-fixture"
	await checkpoint_fixture()
	scene.pilot.position = Vector2(1690, 590)
	scene.pilot.velocity = Vector2.ZERO
	record("fixture", "place grounded actor inside far jet for real warning/firing and damage cycle, not traversal evidence")
	var health_before: int = scene.health
	var warning_seen := false
	var firing_seen := false
	for i in range(300):
		var h: Array = scene.field_hazards[1]
		var stamp: float = scene.clock + float(h[2])
		var water: int = scene._field_water_state(h, fposmod(stamp, 4.5))
		warning_seen = warning_seen or water == scene.WaterJet.WARNING
		firing_seen = firing_seen or water == scene.WaterJet.FIRING
		await frames(1)
	check(warning_seen, "far pressure jet has warning phase after pump")
	check(firing_seen, "far pressure jet has firing phase after pump")
	check(scene.health < health_before, "normal damage occurs inside far pressure jet")

func test_route(route: String) -> void:
	scenario = "route-" + route
	await checkpoint_fixture()
	await walk_to(600)
	await jump_to(850)
	check(scene.pilot.is_on_floor() and scene.pilot.position.x > 805, "actual jump crosses preserved old gap: " + route)
	await walk_to(1280)
	await jump_to(1434)
	if not check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - 551) < 6, "actual jump lands on new low tread: " + route):
		return
	await jump_to(1570)
	if not check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - 544) < 6, "actual jump reaches far bank tread: " + route):
		return
	if route == "upper":
		await jump_to(1700)
		check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - 493) < 6, "upper route physically lands above pressure jet")
		await walk_to(1775)
	else:
		await walk_to(1605)
		for i in range(300):
			var h: Array = scene.field_hazards[1]
			if scene._field_water_state(h, fposmod(scene.clock + float(h[2]), 4.5)) == scene.WaterJet.READY:
				break
			await frames(1)
		await walk_to(1775)
		check(scene.pilot.is_on_floor() and scene.pilot.position.y > 580, "lower route physically passes beneath upper platform")
	check(scene.objective == 1 and scene.pilot.position.x > 1742, "route reaches common bank without reset: " + route)
	var final_control: Vector2 = scene.room.tasks.back()[0]
	var spikes = scene.field_hazards.filter(func(hazard): return hazard[1] == &"spikes" and hazard[0].position.x > 2000)
	check(spikes.size() == 1, "the extended ground route has a visible final spike strip: " + route)
	if not spikes.is_empty():
		await walk_to(spikes[0][0].position.x - 60)
		await jump_to(spikes[0][0].end.x + 48)
		check(scene.pilot.position.x > spikes[0][0].end.x and scene.health > 0,
			"actual jump clears the final spike strip: " + route)
	await walk_to(final_control.x + 45)
	for i in range(90):
		if scene.pilot.is_on_floor() and scene.pilot.position.y > 580:
			break
		await frames(1)
	await walk_to(final_control.x)
	record("final_station_landing", state())
	check(scene.objective == 2 and scene.pilot.is_on_floor(), "grounded arrival automatically submits the final station without E: " + route)
	await walk_to(scene.exit_point.x)
	record("route_complete", state())
	await interact(3)
	check(scene.room["id"] == "02-3", "actual E exits to 02-3: " + route)


func state() -> Dictionary:
	return {"room": scene.room["id"], "objective": scene.objective, "position": scene.pilot.position,
		"health": scene.health, "required": scene.combat.required_enemies(), "middle": scene.middle_snapshot}
