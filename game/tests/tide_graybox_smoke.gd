extends SceneTree

const Progress = preload("res://journey_progress.gd")
const Route = preload("res://journey_route.gd")
const ACTIONS := ["move_left", "move_right", "jump", "sprint", "prone", "fire", "aim_up", "aim_down", "interact"]

var scene: Node
var elapsed_frames := 0
var checks := 0
var failures := 0
var log_file: FileAccess
var scenario := ""
var room_index := -1
var route_start: Dictionary = {}
var resume_route := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if "[validation]" not in str(ProjectSettings.get_setting("application/config/name")) or "[validation]" not in OS.get_user_data_dir():
		push_error("Run in a temporary project with an isolated [validation] user directory.")
		quit(2)
		return
	for argument in OS.get_cmdline_user_args():
		if argument in ["--resume-choice", "--resume-low", "--resume-high"]:
			resume_route = argument.trim_prefix("--resume-")
	var suffix := "_resume_" + resume_route if not resume_route.is_empty() else ""
	log_file = FileAccess.open("user://tide_graybox_smoke" + suffix + ".jsonl", FileAccess.WRITE)
	create_timer(600.0).timeout.connect(func() -> void:
		push_error("Tide graybox test timed out.")
		quit(2))
	record("environment", {"user_directory": OS.get_user_data_dir(), "engine": Engine.get_version_info()})
	for i in Route.ROOMS.size():
		if Route.ROOMS[i]["id"] == "02-1A":
			room_index = i
	if not check(room_index >= 0, "02-1A is available"):
		finish()
		return
	Progress.test_record = null
	if not resume_route.is_empty():
		await resume_process_fixture()
		finish()
		return
	Progress.store(room_index, 2, 3)
	await reload_saved_scene()
	record("candidate", {"room": scene.room, "position": scene.pilot.position})
	if not await reach_choice_checkpoint():
		finish()
		return
	route_start = saved_record()
	write_process_fixture("choice")
	await check_choice_retries()
	await check_cache_revisit()
	await check_purchase_keeps_choice()
	for route in ["low", "high"]:
		await restore_record(route_start)
		scenario = route
		if not await choose_route(route):
			continue
		if not await cross_route(route):
			continue
		await check_merge_retries(route)
		write_process_fixture(route)
		await check_exit_gate()
	finish()


func reach_choice_checkpoint() -> bool:
	scenario = "approach"
	var first: Vector2 = scene.room["tasks"][0][0]
	if not check(await walk_to(first.x, true), "first inlet control is reached by movement"):
		return false
	await interact()
	if not check(scene.objective == 1, "E restores the inlet without directly completing a task"):
		return false
	var gap: Vector2 = scene.room["gaps"][0]
	await walk_to(gap.x - 34.0)
	var first_tread: Vector3 = scene.room["one_way_ledges"][0]
	await jump_to((first_tread.x + first_tread.y) * .5)
	if not check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - first_tread.z) < 3.0,
		"the first fixed tread is reachable without waiting"):
		return false
	var platform: Node2D = scene.stage_platform
	await jump_to(platform.launch.x)
	if not check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - platform.launch.y) < 3.0
		and platform.launch == platform.berth, "the far tread catches the next jump and stays fixed"):
		return false
	var second: Vector2 = scene.room["tasks"][1][0]
	await jump_to(second.x)
	if not check(scene._near(second), "the fixed treads lead to the upper control"):
		return false
	await interact()
	await frames(3)
	check(scene.objective == 2, "second real E interaction opens the pump choice")
	return check(scene.middle_snapshot.get("step", -1) == 2,
		"the candidate saves before deploying the pump defense wave")


func check_choice_retries() -> void:
	scenario = "choice-retry"
	var expected := state()
	await restore_key()
	check_choice_state(expected, "R")
	scene.health = 0
	record("fixture", "set health to zero to exercise the normal death recovery")
	await frames(5)
	check_choice_state(expected, "death")
	await reload_saved_scene()
	check_choice_state(expected, "fresh scene from disk")
	if not scene.room.get("gaps", []).size() >= 2:
		check(false, "candidate includes a separate route crossing rather than the old floor")


func check_choice_state(expected: Dictionary, context: String) -> void:
	check(scene.objective == 2 and scene.health > 0 and scene.combat.required_enemies() == expected["required"]
		and scene.weapon == expected["weapon"] and scene.scrap == expected["scrap"]
		and scene.stage_platform.cache_released == expected["cache"],
		"choice restores the same phase, one wave, paid resources and cache: " + context)
	check(not scene.tide_relieved, "choice retry has not committed either pressure route: " + context)


func check_cache_revisit() -> void:
	scenario = "cache-revisit"
	await restore_record(route_start)
	var platform: Node2D = scene.stage_platform
	await walk_to(scene.room["tide_approach"][1].x - 38.0)
	await jump_to(platform.launch.x)
	var landed := false
	for frame in range(40):
		await frames(1)
		if scene.pilot.is_on_floor() and absf(scene.pilot.position.y - platform.berth.y) < 5.0:
			landed = true
			break
	check(landed and platform.cache_released and scene.combat.charge_shots == 0
		and not scene.combat.supplies.any(func(supply: Dictionary) -> bool: return supply["kind"] == 2),
		"landing on the fixed tread again after disk recovery cannot grant a second cache")


func check_purchase_keeps_choice() -> void:
	scenario = "choice-purchase"
	var funded := route_start.duplicate(true)
	funded["scrap"] = 10
	await restore_record(funded)
	record("fixture", "fund isolated step2 save with ten parts; invoke normal upgrade settlement")
	var defenders: int = scene.combat.required_enemies()
	scene._buy_upgrade(false)
	check(scene.weapon == 3 and scene.scrap == 5 and scene.objective == 2
		and scene.middle_snapshot.get("step", -1) == 2 and not scene.tide_relieved
		and scene.combat.required_enemies() == defenders,
		"upgrade settlement cannot promote the approach save to the committed route")
	await restore_key()
	check(scene.weapon == 3 and scene.scrap == 5 and scene.objective == 2
		and scene.combat.required_enemies() == defenders and not scene.tide_relieved,
		"R keeps the paid upgrade while the pump and its wave remain unfinished")
	await reload_saved_scene()
	check(scene.weapon == 3 and scene.scrap == 5 and scene.objective == 2
		and not scene.tide_relieved, "disk reload preserves purchase without committing a pressure route")


func choose_route(route: String) -> bool:
	scene.health = 7
	record("fixture", "start route with full health; no invulnerability, task completion or direct enemy damage")
	var control: Vector2 = scene.room["tasks"][2][0]
	await walk_to(control.x - 370.0)
	if route == "high":
		if not await clear_pump_wave():
			return false
	if not check(await walk_to(control.x), "walk to the actual pressure control: " + route):
		return false
	var before_scrap: int = scene.scrap
	Input.action_press("prone")
	Input.action_press("interact")
	for frame in range(420):
		await frames(1)
		if scene.objective != 2:
			break
	Input.action_release("interact")
	Input.action_release("prone")
	await frames(4)
	if not check(scene.objective == 3, "real E commits the pump choice: " + route):
		return false
	if route == "low":
		var linked_x: float = scene.room["pump_cut"][1]
		var offline: Array = scene.combat.enemies.filter(func(enemy: Dictionary) -> bool:
			return enemy.get("offline", false) and is_equal_approx(enemy.get("home", Vector2.INF).x, linked_x))
		check(offline.size() == 1 and not scene.combat.defeated_ids.has(offline[0]["id"])
			and scene.scrap == before_scrap and not scene.combat.supplies.any(func(supply: Dictionary) -> bool: return supply["kind"] == 0),
			"venting powers down the linked cannon without granting its kill reward")
	return check(scene.tide_relieved == (route == "low")
		and scene.pressure_float.powered == (route == "high"),
		"interaction order selects a different float/pressure state: " + route)


func clear_pump_wave() -> bool:
	for attempt in range(8):
		if scene.combat.required_enemies() == 0:
			return check(true, "J shooting clears the pump defenders before operating it")
		Input.action_press("prone")
		Input.action_press("fire")
		await frames(180)
		Input.action_release("fire")
		Input.action_release("prone")
		if scene.objective != 2:
			return check(false, "the high-route firing sample survives in its choice phase")
	return check(false, "the pump wave can be defeated with actual shots")


func cross_route(route: String) -> bool:
	var gap: Vector2 = scene.room["gaps"][1]
	if not check(await walk_to(gap.x - 55.0), "walk to the route crossing: " + route):
		return false
	if route == "low":
		for tread: Vector3 in scene.room["tide_low_decks"]:
			var target := (tread.x + tread.y) * .5
			await jump_to(target)
			if not check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - tread.z) < 5.0,
				"low route has a real landing on " + str(tread)):
				return false
	else:
		var platform: Node2D = scene.pressure_float
		await jump_to(platform.launch.x, true)
		var rode := false
		for frame in range(390):
			await frames(1)
			if scene.pilot.is_on_floor() and absf(scene.pilot.position.y - platform.berth.y) < 5.0:
				rode = true
				break
		if not check(rode, "the high-route float carries the real rider to its high stop"):
			return false
		var high: Vector3 = scene.room["tide_high_deck"]
		await jump_to(high.x + 48.0, true)
		if not check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - high.z) < 5.0,
			"the high route reaches its physical upper catwalk"):
			return false
		await walk_to(high.y - 22.0)
	await jump_to(gap.y + 65.0, true)
	for frame in range(90):
		if scene.pilot.is_on_floor():
			break
		await frames(1)
	if not check(scene.pilot.position.x >= gap.y and scene.pilot.is_on_floor(),
		"route reaches the common physical far bank: " + route):
		return false
	if not await clear_far_wave():
		return false
	await walk_to(scene.room["midpoint"][1].x)
	await frames(8)
	return check(scene.middle_snapshot.get("step", -1) == 3,
		"safe common ground commits the selected route checkpoint: " + route)


func check_merge_retries(route: String) -> void:
	var expected := state()
	check(Progress.middle_checkpoint().get("tide_relieved", false) == (route == "low"),
		"selected pressure state is written to disk: " + route)
	await restore_key()
	check_merge_state(expected, route + "/R")
	scene.health = 0
	record("fixture", "set health to zero at the committed merge checkpoint")
	await frames(5)
	check_merge_state(expected, route + "/death")
	await reload_saved_scene()
	check_merge_state(expected, route + "/fresh scene")
	await restore_key()
	check_merge_state(expected, route + "/second R (reward duplication)")


func check_merge_state(expected: Dictionary, context: String) -> void:
	check(scene.objective == 3 and scene.combat.required_enemies() == 0
		and scene.tide_relieved == expected["relieved"] and scene.scrap == expected["scrap"]
		and scene.weapon == expected["weapon"] and scene.stage_platform.cache_released == expected["cache"]
		and scene.pressure_float.powered == not expected["relieved"],
		"merge restores route, doors, resources, one cleared wave and cache: " + context)
	check(scene.combat.supplies.is_empty() and scene.combat.charge_shots == 0,
		"merge recovery does not regenerate pickups or temporary charge: " + context)


func check_exit_gate() -> void:
	var tasks: Array = scene.room["tasks"]
	await walk_to(scene.exit_point.x)
	await interact(3)
	check(scene.room["id"] == "02-1A" and scene.objective == 3 and not scene.moving_room,
		"reaching the exit early cannot leave without the common reservoir control")
	check(await walk_to(tasks.back()[0].x), "the early-exit visitor can return to the unfinished control")
	await interact()
	check(scene.objective == tasks.size(), "the real common control completes the route")
	for gap: Vector2 in scene.extension.get("gaps", []):
		check(await walk_to(gap.x - 44.0) and await jump_to(gap.y + 55.0, true),
			"the reservoir outlet leads across a playable section of the new route")
	await walk_to(scene.exit_point.x)
	await interact(3)
	check(scene.room["id"] == "02-2", "the completed route actually leaves for the next playable area")


func write_process_fixture(route: String) -> void:
	var config := FileAccess.open("user://tide_graybox_" + route + "_restart.cfg", FileAccess.WRITE)
	config.store_string(FileAccess.get_file_as_string(Progress.PATH))
	config.close()
	var expected := FileAccess.open("user://tide_graybox_" + route + "_expected.json", FileAccess.WRITE)
	expected.store_string(JSON.stringify(state()))
	expected.close()


func resume_process_fixture() -> void:
	scenario = "process-restart-" + resume_route
	var path := "user://tide_graybox_" + resume_route + "_restart.cfg"
	if not check(FileAccess.file_exists(path), "the previous engine process left an isolated route fixture"):
		return
	var config := FileAccess.open(Progress.PATH, FileAccess.WRITE)
	config.store_string(FileAccess.get_file_as_string(path))
	config.close()
	var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://tide_graybox_" + resume_route + "_expected.json"))
	await reload_saved_scene()
	if resume_route == "choice":
		check_choice_state(expected, "new engine process / approach")
	else:
		check_merge_state(expected, "new engine process / " + resume_route)
		await check_exit_gate()


func clear_far_wave() -> bool:
	for attempt in range(8):
		if scene.combat.required_enemies() == 0:
			return check(true, "actual J shots clear the far-bank wave")
		var defenders: Array = scene.combat.enemies.filter(func(enemy: Dictionary) -> bool: return enemy["required"])
		var target: Vector2 = defenders[0]["pos"]
		var direction := "move_right" if target.x >= scene.pilot.position.x else "move_left"
		Input.action_press(direction)
		await frames(1)
		Input.action_release(direction)
		Input.action_press("fire")
		await frames(120)
		Input.action_release("fire")
		if scene.objective != 3:
			return check(false, "the far-bank firing sample stays in the selected route")
	return check(false, "far-bank wave is reachable by ordinary shots")


func saved_record() -> Dictionary:
	return {"index": Progress.checkpoint(), "weapon": Progress.tool_level(), "scrap": Progress.scrap_count(),
		"loadout": Progress.equipped_module(), "tuned": Progress.tuned_modules(),
		"middle": Progress.middle_checkpoint().duplicate(true), "operations": Progress.operations().duplicate(true)}


func restore_record(data: Dictionary) -> void:
	Progress.store(data["index"], data["weapon"], data["scrap"], data["loadout"], -1,
		data["tuned"], data["middle"], data["operations"])
	await reload_saved_scene()


func reload_saved_scene() -> void:
	release_actions()
	change_scene_to_file("res://journey.tscn")
	await scene_changed
	scene = current_scene
	await frames(5)


func frames(count: int) -> void:
	for frame in range(count):
		await physics_frame
		elapsed_frames += 1
		if elapsed_frames % 120 == 0 and is_instance_valid(scene):
			record("state", state())


func release_actions() -> void:
	for action in ACTIONS:
		if InputMap.has_action(action):
			Input.action_release(action)


func restore_key() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_R
	event.keycode = KEY_R
	event.pressed = true
	Input.parse_input_event(event)
	await frames(2)
	event = InputEventKey.new()
	event.physical_keycode = KEY_R
	event.keycode = KEY_R
	Input.parse_input_event(event)
	await frames(4)


func interact(count := 54) -> void:
	Input.action_press("interact")
	await frames(count)
	Input.action_release("interact")
	await frames(4)


func walk_to(x: float, fire := false, limit := 480) -> bool:
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_press("move_right" if x > scene.pilot.position.x else "move_left")
	if fire:
		Input.action_press("fire")
	for frame in range(limit):
		if absf(scene.pilot.position.x - x) < 11.0:
			break
		await frames(1)
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("fire")
	await frames(5)
	return absf(scene.pilot.position.x - x) < 20.0


func jump_to(x: float, sprint := false, limit := 100) -> bool:
	var action := "move_right" if x > scene.pilot.position.x else "move_left"
	if sprint:
		Input.action_press("sprint")
	Input.action_press(action)
	Input.action_press("jump")
	for frame in range(limit):
		if frame == 38:
			Input.action_release("jump")
		if absf(scene.pilot.position.x - x) < 13.0:
			Input.action_release(action)
		await frames(1)
		if frame > 22 and scene.pilot.is_on_floor():
			break
	Input.action_release(action)
	Input.action_release("jump")
	Input.action_release("sprint")
	await frames(5)
	return absf(scene.pilot.position.x - x) < 30.0


func state() -> Dictionary:
	return {"scenario": scenario, "frame": elapsed_frames, "room": scene.room["id"],
		"objective": scene.objective, "position": scene.pilot.position, "health": scene.health,
		"required": scene.combat.required_enemies(), "relieved": scene.tide_relieved,
		"weapon": scene.weapon, "scrap": scene.scrap, "middle": scene.middle_snapshot,
		"cache": scene.stage_platform.cache_released if is_instance_valid(scene.stage_platform) else false}


func check(condition: bool, description: String) -> bool:
	checks += 1
	record("check", {"pass": condition, "description": description})
	if condition:
		print("PASS ", description)
	else:
		failures += 1
		push_error("FAIL " + description)
	return condition


func record(kind: String, detail: Variant) -> void:
	if log_file != null:
		log_file.store_line(JSON.stringify({"kind": kind, "scenario": scenario, "frame": elapsed_frames, "detail": detail}))
		log_file.flush()


func finish() -> void:
	release_actions()
	record("summary", {"checks": checks, "failures": failures})
	print("Tide graybox checks: ", checks, " failures: ", failures)
	if is_instance_valid(current_scene):
		current_scene.queue_free()
		await process_frame
		await process_frame
	scene = null
	quit(1 if failures else 0)
