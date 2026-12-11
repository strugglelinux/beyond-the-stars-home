extends SceneTree

const Progress = preload("res://journey_progress.gd")
const Route = preload("res://journey_route.gd")
const ACTIONS := ["move_left", "move_right", "jump", "sprint", "prone", "fire", "aim_up", "aim_down", "interact"]

var scene: Node
var frames_elapsed := 0
var checks := 0
var failures := 0
var scenario := ""
var log_file: FileAccess
var resume_name := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if "[validation]" not in str(ProjectSettings.get_setting("application/config/name")) or "[validation]" not in OS.get_user_data_dir():
		push_error("Use a temporary project and isolated [validation] user directory.")
		quit(2)
		return
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--resume-"):
			resume_name = argument.trim_prefix("--resume-")
	var suffix := "_resume_" + resume_name if not resume_name.is_empty() else ""
	log_file = FileAccess.open("user://branch_grayboxes_smoke" + suffix + ".jsonl", FileAccess.WRITE)
	create_timer(900.0).timeout.connect(func() -> void:
		push_error("Branch grayboxes test timed out.")
		quit(2))
	Progress.test_record = null
	record("environment", {"user_directory": OS.get_user_data_dir(), "engine": Engine.get_version_info()})
	if not resume_name.is_empty():
		await resume_process_fixture()
		finish()
		return
	if "--convoy" not in OS.get_cmdline_user_args():
		await test_optical_routes()
	if "--mirror" not in OS.get_cmdline_user_args():
		await test_convoy_routes()
	finish()


func test_optical_routes() -> void:
	scenario = "mirror-setup"
	var index := room_index("04-2")
	var middle := {"step": 3, "defeated": cleared_ids(index, 3), "platform_cache": false,
		"optical_suppression": false}
	record("fixture", "isolated checkpoint after optical calibration and prerequisite defenders; crossfire guns remain live")
	Progress.store(index, 2, 3, 0, -1, 0, middle)
	await reload_scene()
	if not check(scene.room["midpoint"][1].x < scene.room["gaps"][0].x,
		"candidate optical checkpoint is on safe ground before the crossing"):
		return
	check(await walk_to(scene.room["optical_switch"].x), "the checkpoint can walk back to its splitter")
	var in_flight: Dictionary = {}
	for i in range(360):
		await frames(1)
		for bolt: Dictionary in scene.combat.bolts:
			if bolt.has("crossfire_lane"):
				in_flight = bolt
				break
		if not in_flight.is_empty():
			break
	check(not in_flight.is_empty(), "live guns actually fire before suppression is selected")
	var phase_before: float = scene.stage_platform.elapsed
	await interact(3)
	await frames(3)
	check(scene.optical_suppression and not scene.stage_platform.powered,
		"first actual E redirects light from bridge to guns")
	check(not in_flight.is_empty() and scene.combat.bolts.has(in_flight),
		"switching power does not magically erase an already fired shell")
	await interact(3)
	await frames(3)
	check(not scene.optical_suppression and scene.stage_platform.powered,
		"second actual E restores bridge power")
	check(fposmod(scene.stage_platform.elapsed - phase_before, scene.stage_platform.period) < .5,
		"two quick switches preserve the bridge cycle instead of restarting its safe window")
	await test_extinguished_bridge()
	for route in ["suppression", "bridge"]:
		scenario = "mirror-" + route
		Progress.store(index, 2, 3, 0, -1, 0, middle)
		await reload_scene()
		await walk_to(scene.room["optical_switch"].x)
		if route == "suppression":
			await interact(3)
		check(scene.optical_suppression == (route == "suppression"), "splitter selects route with actual E: " + route)
		await optical_retries(route)
		write_process_fixture("mirror-" + route)
		if await cross_optical_route(route):
			await finish_optical_route()


func test_extinguished_bridge() -> void:
	scenario = "mirror-extinguish"
	var bridge: Node2D = scene.stage_platform
	var gap: Vector2 = scene.room["gaps"][0]
	await walk_to(gap.x - 65.0)
	await wait_bridge_phase(.10, .20)
	await jump_to(gap.x + 65.0)
	if not check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - bridge.position.y) < 5.0,
		"the extinction sample lands on the physical light bridge"):
		return
	for i in range(330):
		await frames(1)
		if bridge.deck.disabled and scene.pilot.is_on_floor() and scene.pilot.position.y > bridge.position.y + 20.0:
			break
	check(scene.objective == 3 and scene.pilot.is_on_floor() and scene.pilot.position.y > bridge.position.y + 20.0,
		"an extinguishing bridge drops the real rider onto a solid fallback tread")
	await jump_to(scene.room["optical_switch"].x)
	check(scene._near(scene.room["optical_switch"], 58.0), "a fallen rider can jump back to the splitter without a reset")


func wait_bridge_phase(from: float, to: float) -> void:
	for i in range(360):
		var phase: float = scene.stage_platform.elapsed / scene.stage_platform.period
		if phase >= from and phase < to:
			return
		await frames(1)


func optical_retries(route: String) -> void:
	var expected: bool = scene.optical_suppression
	check(Progress.middle_checkpoint().get("optical_suppression", false) == expected,
		"splitter mode is persisted at the safe crossing checkpoint: " + route)
	await restore_key()
	check_optical_state(expected, route + "/R")
	scene.health = 0
	record("fixture", "set health to zero to exercise normal death recovery")
	await frames(5)
	check_optical_state(expected, route + "/death")
	await reload_scene()
	check_optical_state(expected, route + "/disk scene reload")


func check_optical_state(suppression: bool, context: String) -> void:
	check(scene.objective == 3 and scene.combat.required_enemies() == 0
		and scene.mirror_angles == [1, 2, 1] and scene.optical_suppression == suppression
		and scene.stage_platform.powered != suppression and scene.pilot.is_on_floor()
		and scene.pilot.position.x < scene.room["gaps"][0].x,
		"safe checkpoint restores mirrors, mode, cleared wave and solid ground: " + context)
	check(scene.combat.supplies.is_empty() and scene.scrap == 3,
		"checkpoint recovery does not duplicate previous enemy loot: " + context)


func cross_optical_route(route: String) -> bool:
	var gap: Vector2 = scene.room["gaps"][0]
	await walk_to(gap.x - 65.0)
	if route == "suppression":
		for tread: Vector3 in scene.room["one_way_ledges"]:
			if tread.x >= gap.y or tread.y <= gap.x:
				continue
			await jump_to((tread.x + tread.y) * .5)
			if not check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - tread.z) < 5.0,
				"suppression route lands on its physical lower tread: " + str(tread)):
				return false
		await jump_to(gap.y + 65.0, true)
	else:
		await wait_bridge_phase(.10, .20)
		await jump_to(gap.x + 170.0, true)
		if not check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - scene.stage_platform.position.y) < 5.0,
			"bridge route actually lands on the powered solid light deck"):
			return false
		Input.action_press("sprint")
		await walk_to(gap.y + 65.0)
		Input.action_release("sprint")
	for i in range(90):
		if scene.pilot.is_on_floor():
			break
		await frames(1)
	return check(scene.pilot.position.x >= gap.y and scene.pilot.is_on_floor() and scene.objective == 3,
		"actual route movement reaches the common archive bank: " + route)


func finish_optical_route() -> void:
	var terminal: Vector2 = scene.room["tasks"].back()[0]
	scene.pilot.respawn(scene.exit_point)
	record("fixture", "place the player at the exit without crossing the automatic contract trigger")
	await frames(6)
	await interact(3)
	check(scene.room["id"] == "04-2" and scene.objective == 3, "the archive exit requires reading the contract")
	check(not scene.extension_gate.disabled, "the extension stays sealed until the contract is read")
	scene.pilot.respawn(scene.extension["entry"] - Vector2(20, 0))
	record("fixture", "return to the near side of the sealed extension after checking the final door")
	await frames(6)
	check(await walk_to(terminal.x), "the player can return from the sealed hatch to read the contract")
	check(scene.objective == scene.room["tasks"].size(), "arriving at the contract automatically reads it after crossing")
	await walk_to(scene.exit_point.x)
	await interact(3)
	check(scene.room["id"] == "04-2A", "actual optical route leaves for the next area")


func test_convoy_routes() -> void:
	for method in ["repair", "shoot"]:
		scenario = "convoy-" + method
		Progress.store(room_index("05-3A"), 2, 3)
		await reload_scene()
		if not await prepare_convoy(method):
			continue
		await convoy_prepare_retries(method)
		write_process_fixture("convoy-" + method + "-prepare")
		if not await evacuate_convoy():
			continue
		await convoy_arrival_retries()
		write_process_fixture("convoy-" + method + "-arrival")
		await finish_convoy()


func prepare_convoy(method: String) -> bool:
	await walk_to(scene.room["tasks"][0][0].x, true)
	await interact()
	if not check(scene.objective == 1, "actual inlet E starts the outer-deck setup: " + method):
		return false
	var sensor: Vector2 = scene.room["tasks"][1][0]
	await walk_to(sensor.x - 115.0, true)
	await jump_to(sensor.x)
	Input.action_press("prone")
	Input.action_press("interact")
	for i in range(300):
		await frames(1)
		if scene.objective != 1:
			break
	Input.action_release("interact")
	Input.action_release("prone")
	await frames(4)
	if not check(scene.objective == 2 and scene.stage_platform.powered,
		"actual upper sensor E starts the heater: " + method):
		return false
	scene.health = 7
	record("fixture", "start repair choice at full health; no invulnerability or direct enemy damage")
	var deck: Vector3 = scene.room["convoy_shooting_deck"]
	await walk_to(deck.x - 75.0)
	await jump_to((deck.x + deck.y) * .5)
	if not check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - deck.z) < 5.0,
		"the player physically reaches the shooting-side platform: " + method):
		return false
	var car: Node2D = scene.stage_platform
	for i in range(180):
		if car.stalled:
			break
		await frames(1)
	if not check(car.stalled, "the actual surviving blocker stops the heater: " + method):
		return false
	if method == "repair":
		await jump_to(car.position.x)
		if not check(scene._near(car.position, 83.0), "the player physically boards the stalled heater"):
			return false
		Input.action_press("prone")
		Input.action_press("interact")
		for i in range(300):
			await frames(1)
			if scene.convoy_repaired or scene.objective != 2:
				break
		Input.action_release("interact")
		Input.action_release("prone")
		await frames(3)
		if not check(scene.convoy_repaired and not car.stalled and blocker_alive(),
			"held E restarts the heater while the blocking crawler stays alive"):
			return false
	else:
		Input.action_press("prone")
		Input.action_press("fire")
		for i in range(540):
			await frames(1)
			if not blocker_alive() or scene.objective != 2:
				break
		Input.action_release("fire")
		Input.action_release("prone")
		await frames(3)
		if not check(not blocker_alive() and not car.stalled and not scene.convoy_repaired,
			"actual J from the shooting deck destroys the blocker without an E repair"):
			return false
		var landing: Vector3 = scene.room["one_way_ledges"][0]
		await jump_to((landing.x + landing.y) * .5, true)
	for i in range(300):
		if car.elapsed >= car.period:
			break
		await frames(1)
	check(car.position.is_equal_approx(car.berth), "the restarted heater reaches its real berth: " + method)
	await jump_to(scene.room["convoy_prepare"][1].x)
	for i in range(120):
		await frames(1)
		if scene.middle_snapshot.get("step", -1) == 2:
			break
	return check(scene.objective == 2 and scene.middle_snapshot.get("step", -1) == 2
		and scene.evacuees.is_empty(), "safe ground saves preparations before broadcasting: " + method)


func blocker_alive() -> bool:
	return scene.combat.enemies.any(func(enemy: Dictionary) -> bool:
		return enemy.get("wave", 0) == 2 and is_equal_approx(enemy.get("home", Vector2.INF).x, scene.room["convoy_blocker"]))


func convoy_prepare_retries(method: String) -> void:
	var repaired: bool = scene.convoy_repaired
	var blocker: bool = blocker_alive()
	var parts: int = scene.scrap
	await restore_key()
	check_convoy_prepare(repaired, blocker, parts, method + "/R")
	scene.health = 0
	record("fixture", "set health to zero at the preparation save")
	await frames(5)
	check_convoy_prepare(repaired, blocker, parts, method + "/death")
	await reload_scene()
	check_convoy_prepare(repaired, blocker, parts, method + "/disk reload")


func check_convoy_prepare(repaired: bool, blocker: bool, parts: int, context: String) -> void:
	check(scene.objective == 2 and scene.evacuees.is_empty() and scene.convoy_repaired == repaired
		and blocker_alive() == blocker and scene.scrap == parts and scene.stage_platform.powered
		and scene.stage_platform.position.is_equal_approx(scene.stage_platform.berth) and not scene.stage_platform.stalled,
		"prepare checkpoint keeps the chosen repair, berth, blocker and no premature groups: " + context)


func evacuate_convoy() -> bool:
	Input.action_press("prone")
	Input.action_press("interact")
	for i in range(300):
		await frames(1)
		if scene.objective != 2:
			break
	Input.action_release("interact")
	Input.action_release("prone")
	if not check(scene.objective == 3 and scene.evacuees.size() == 3,
		"real broadcast E starts exactly three evacuation groups"):
		return false
	await walk_to(scene.exit_point.x)
	await interact(3)
	check(scene.room["id"] == "05-3A" and scene.objective == 3 and scene._evacuated() < 3,
		"reaching the exit early cannot abandon groups still blocked by defenders")
	await walk_to(scene.room["tasks"].back()[0].x)
	await interact(3)
	check(scene.objective == 3, "early boarding confirmation cannot complete before all three groups")
	for attempt in range(10):
		if scene.combat.required_enemies() == 0:
			break
		var defenders: Array = scene.combat.enemies.filter(func(enemy: Dictionary) -> bool: return enemy["required"])
		var target: Vector2 = defenders[0]["pos"]
		var direction := "move_left" if target.x < scene.pilot.position.x else "move_right"
		Input.action_press(direction)
		await frames(1)
		Input.action_release(direction)
		Input.action_press("prone")
		Input.action_press("fire")
		await frames(150)
		Input.action_release("fire")
		Input.action_release("prone")
		if scene.objective != 3:
			return check(false, "the real firing sample survives in the evacuation phase")
	if not check(scene.combat.required_enemies() == 0, "actual J clears the blocking evacuation wave"):
		return false
	await walk_to(scene.room["midpoint"][1].x)
	for i in range(420):
		await frames(1)
		if scene._evacuated() == 3 and scene.middle_snapshot.get("step", -1) == 3:
			break
	return check(scene._evacuated() == 3 and scene.middle_snapshot.get("step", -1) == 3,
		"all three groups reach their actual goals before the arrival checkpoint saves")


func convoy_arrival_retries() -> void:
	var parts: int = scene.scrap
	await restore_key()
	check_convoy_arrival(parts, "R")
	await restore_key()
	check_convoy_arrival(parts, "second R")
	await reload_scene()
	check_convoy_arrival(parts, "disk reload")


func check_convoy_arrival(parts: int, context: String) -> void:
	check(scene.objective == 3 and scene.evacuees.size() == 3 and scene._evacuated() == 3
		and scene.combat.required_enemies() == 0 and scene.scrap == parts and scene.combat.supplies.is_empty(),
		"arrival recovery keeps exactly three arrived groups and no duplicate loot: " + context)


func finish_convoy() -> void:
	await walk_to(scene.room["tasks"].back()[0].x)
	await interact()
	check(scene.objective == scene.room["tasks"].size(), "actual E confirms all three groups boarded")
	await walk_to(scene.exit_point.x)
	await interact(3)
	check(scene.room["id"] == "05-4", "actual convoy route leaves for the next playable area")


func write_process_fixture(name: String) -> void:
	var config := FileAccess.open("user://branch_" + name + "_restart.cfg", FileAccess.WRITE)
	config.store_string(FileAccess.get_file_as_string(Progress.PATH))
	config.close()
	var expected := FileAccess.open("user://branch_" + name + "_expected.json", FileAccess.WRITE)
	expected.store_string(JSON.stringify(state()))
	expected.close()


func resume_process_fixture() -> void:
	scenario = "process-" + resume_name
	var path := "user://branch_" + resume_name + "_restart.cfg"
	if not check(FileAccess.file_exists(path), "the prior process wrote a real isolated checkpoint fixture"):
		return
	var config := FileAccess.open(Progress.PATH, FileAccess.WRITE)
	config.store_string(FileAccess.get_file_as_string(path))
	config.close()
	var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://branch_" + resume_name + "_expected.json"))
	await reload_scene()
	if resume_name.begins_with("mirror-"):
		check_optical_state(expected["suppression"], scenario)
		check(await walk_to(scene.room["optical_switch"].x), "restarted optical route can return to the actual splitter")
	elif resume_name.ends_with("-prepare"):
		check_convoy_prepare(expected["repaired"], expected["blocker"], expected["scrap"], scenario)
		for attempt in range(2):
			Input.action_press("prone")
			Input.action_press("interact")
			for i in range(300):
				await frames(1)
				if scene.objective != 2:
					break
			Input.action_release("interact")
			Input.action_release("prone")
			check(scene.objective == 3 and scene.evacuees.size() == 3,
				"broadcast after process restart creates only three groups: " + str(attempt))
			await restore_key()
			check(scene.objective == 2 and scene.evacuees.is_empty(), "broadcast retry clears the old group instances")
	else:
		check_convoy_arrival(expected["scrap"], scenario)


func finish() -> void:
	release_keys()
	record("summary", {"checks": checks, "failures": failures})
	print("Branch graybox checks: ", checks, " failures: ", failures)
	if is_instance_valid(current_scene):
		current_scene.queue_free()
		await process_frame
		await process_frame
	scene = null
	quit(1 if failures else 0)


func room_index(id: String) -> int:
	for i in Route.ROOMS.size():
		if Route.ROOMS[i]["id"] == id:
			return i
	return -1


func cleared_ids(index: int, through_step: int) -> PackedStringArray:
	var ids := PackedStringArray()
	var id: String = Route.ROOMS[index]["id"]
	for placement: Array in Route.ENCOUNTERS.get(id, []):
		var x: float = placement[1]
		ids.append("0/%s/%s" % [placement[0], x])
	for wave: Array in Route.WAVES.get(id, []):
		if wave[0] > through_step:
			continue
		for placement: Array in wave[2]:
			var x: float = placement[1]
			ids.append("%d/%s/%s" % [wave[0], placement[0], x])
	return ids


func reload_scene() -> void:
	release_keys()
	change_scene_to_file("res://journey.tscn")
	await scene_changed
	scene = current_scene
	if not check(scene.has_method("_tick_interaction"), "the candidate journey script loads successfully"):
		quit(2)
		return
	await frames(5)


func frames(count: int) -> void:
	for i in range(count):
		await physics_frame
		frames_elapsed += 1
		if frames_elapsed % 120 == 0 and is_instance_valid(scene):
			record("state", state())


func release_keys() -> void:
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
	if x == scene.exit_point.x and scene.objective == scene.room["tasks"].size():
		for gap: Vector2 in scene.extension.get("gaps", []):
			if scene.pilot.position.x < gap.x:
				if not (await walk_to(gap.x - 44.0, fire, limit) and await jump_to(gap.y + 55.0, true)):
					return false
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_press("move_right" if x > scene.pilot.position.x else "move_left")
	if fire:
		Input.action_press("fire")
	for i in range(limit):
		if absf(scene.pilot.position.x - x) < 11.0:
			break
		await frames(1)
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("fire")
	await frames(5)
	return absf(scene.pilot.position.x - x) < 20.0


func jump_to(x: float, sprint := false) -> bool:
	for i in range(90):
		if scene.pilot.is_on_floor():
			break
		await frames(1)
	var action := "move_right" if x > scene.pilot.position.x else "move_left"
	if sprint:
		Input.action_press("sprint")
	Input.action_press(action)
	Input.action_press("jump")
	for i in range(170):
		if i == 38:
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


func check(condition: bool, description: String) -> bool:
	checks += 1
	record("check", {"pass": condition, "description": description})
	if condition:
		print("PASS ", description)
	else:
		failures += 1
		push_error("FAIL " + description)
	return condition


func state() -> Dictionary:
	return {"room": scene.room["id"], "objective": scene.objective, "position": scene.pilot.position,
		"health": scene.health, "scrap": scene.scrap, "weapon": scene.weapon,
		"required": scene.combat.required_enemies(), "middle": scene.middle_snapshot,
		"suppression": scene.optical_suppression, "groups": scene._evacuated(),
		"repaired": scene.convoy_repaired, "blocker": blocker_alive() if scene.room.has("convoy_blocker") else false,
		"stalled": scene.stage_platform.stalled if is_instance_valid(scene.stage_platform) else false}


func record(kind: String, detail: Variant) -> void:
	if log_file != null:
		log_file.store_line(JSON.stringify({"kind": kind, "scenario": scenario, "frame": frames_elapsed, "detail": detail}))
		log_file.flush()
