extends SceneTree

const Journey = preload("res://journey.gd")
const Progress = preload("res://journey_progress.gd")
const Route = preload("res://journey_route.gd")

var scene: Node
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if "[validation]" not in str(ProjectSettings.get_setting("application/config/name")) or "[validation]" not in OS.get_user_data_dir():
		push_error("Run in a copied project with a validation-only user directory.")
		quit(1)
		return
	print("Validation user directory: ", OS.get_user_data_dir())
	if "--resume-checkpoint" in OS.get_cmdline_user_args():
		await test_disk_resume()
		return
	Progress.test_record = ConfigFile.new()
	await restart_scene()
	await test_array_retry()
	if "--save-checkpoint" in OS.get_cmdline_user_args():
		quit(1 if failures else 0)
		return
	await test_relay_checkpoint()
	await test_anchor_routes()
	await test_mirror_order()
	await test_convoy_hud()
	await test_evacuation_retry()
	print("Review regression failures: ", failures)
	quit(1 if failures else 0)


func restart_scene() -> void:
	change_scene_to_file("res://journey.tscn")
	await scene_changed
	scene = current_scene
	scene.set_physics_process(false)
	scene.set_process(false)
	await physics_frame


func load_room(id: String) -> void:
	for i in Route.ROOMS.size():
		if Route.ROOMS[i]["id"] == id:
			scene._load_room(i)
			await physics_frame
			return
	check(false, "room exists: " + id)


func clear_defenders() -> void:
	for enemy in scene.combat.enemies.duplicate():
		if enemy["required"]:
			scene.combat._damage_enemy(enemy, enemy["pos"], 99)


func settle(at: Vector2, crouched := false) -> void:
	scene.pilot.respawn(at)
	if crouched:
		Input.action_press("prone")
		scene.pilot._set_prone(true)
	for frame in range(8):
		await physics_frame
	Input.action_release("prone")
	scene.protection = 0.0


func test_array_retry() -> void:
	await load_room("06-3A")
	scene.weapon = 2
	scene.scrap = 12
	scene.saved_weapon = 2
	scene.saved_scrap = 12
	for step in range(3):
		clear_defenders()
		scene._finish_objective(scene.room["tasks"][step], false)
	await physics_frame
	check(scene.middle_snapshot.get("step", -1) == 3,
		"06-3A saves immediately after the third feeder, before its new battle")
	if scene.middle_snapshot.is_empty():
		scene._recover()
		check(scene.objective == 3, "06-3A retry skips the first three feeder operations")
		return
	var wave_ids: Array = []
	for enemy in scene.combat.enemies:
		if enemy["required"]:
			wave_ids.append(enemy["id"])
	check(not wave_ids.is_empty(), "06-3A checkpoint opens its defensive wave")
	scene._buy_upgrade(false)
	var balance: int = scene.scrap
	scene.health = 1
	scene._recover()
	await physics_frame
	check_array_state(wave_ids, balance, "manual retry")
	scene.health = 0
	scene._physics_process(.016)
	await physics_frame
	await physics_frame
	check_array_state(wave_ids, balance, "death retry")
	var stored: Dictionary = Progress.middle_checkpoint()
	check(stored.get("step", -1) == 3 and Progress.tool_level() == 3
		and Progress.scrap_count() == balance, "06-3A stores paid equipment with the retry point")
	var memory_record: ConfigFile = Progress.test_record
	Progress.test_record = null
	Progress.store(scene.index, scene.weapon, scene.scrap, scene.loadout, -1,
		scene.tuned_modules, stored, scene.operations)
	check(FileAccess.file_exists(Progress.PATH) and Progress.middle_checkpoint().get("step", -1) == 3,
		"06-3A retry snapshot is written to the isolated disk save")
	if "--save-checkpoint" in OS.get_cmdline_user_args():
		var fixture := FileAccess.open("user://review_restart.json", FileAccess.WRITE)
		fixture.store_string(JSON.stringify({"wave_ids": wave_ids, "balance": balance}))
		fixture.close()
		return
	await restart_scene()
	check_array_state(wave_ids, balance, "fresh scene from disk save")
	Progress.clear()
	Progress.test_record = memory_record
	for step in range(3, scene.room["tasks"].size()):
		clear_defenders()
		scene._finish_objective(scene.room["tasks"][step], false)
	await physics_frame
	check(scene.objective == scene.room["tasks"].size() and scene.door.modulate == scene.SAFE,
		"06-3A restored wave can be cleared and its exit unlocked")


func test_disk_resume() -> void:
	Progress.test_record = null
	var fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://review_restart.json"))
	await restart_scene()
	check_array_state(fixture["wave_ids"], int(fixture["balance"]), "new engine process from disk save")
	Progress.clear()
	DirAccess.remove_absolute("user://review_restart.json")
	print("Process restart regression failures: ", failures)
	quit(1 if failures else 0)


func check_array_state(wave_ids: Array, balance: int, context: String) -> void:
	var live_ids: Array = []
	for enemy in scene.combat.enemies:
		if enemy["required"]:
			live_ids.append(enemy["id"])
	check(scene.objective == 3 and scene.weapon == 3 and scene.scrap == balance
		and scene.health == Journey.MAX_HP and scene.stage_platform.powered
		and scene.section_gates[0].disabled and scene.section_gates[1].disabled
		and scene.section_gates[2].disabled and not scene.section_gates[3].disabled,
		"06-3A restores feeders, doors, platform and equipment: " + context)
	check(live_ids == wave_ids and scene.combat.supplies.is_empty(),
		"06-3A has one defensive wave and no duplicate loot: " + context)


func test_relay_checkpoint() -> void:
	scene.operations["corona_route"] = "uplink"
	await load_room("06-2")
	scene.weapon = 2
	scene.scrap = 12
	scene._buy_upgrade(false)
	for step in range(2):
		scene._finish_objective(scene.room["tasks"][step], false)
	clear_defenders()
	# Defeat the optional first-wave enemy before aligning the relay.
	var optional: Dictionary = scene.combat.enemies.filter(func(enemy: Dictionary) -> bool:
		return enemy.get("wave", 0) == 1)[0]
	var defeated_id: String = optional["id"]
	scene.combat._damage_enemy(optional, optional["pos"], 99)
	await settle(scene.room["tasks"][2][0])
	Input.action_press("interact")
	scene._tick_interaction(.8)
	Input.action_release("interact")
	var snapshot: Dictionary = Progress.middle_checkpoint()
	check(scene.objective == 3 and snapshot.get("step", -1) == 3,
		"06-2 stores the aligned relay on E before the final wave")
	if snapshot.get("step", -1) != 3:
		return
	var balance: int = scene.scrap
	var wave_ids: Array = scene.combat.enemies.filter(func(enemy: Dictionary) -> bool:
		return enemy["required"]).map(func(enemy: Dictionary) -> String: return enemy["id"])
	check(wave_ids.size() == 2 and defeated_id in snapshot["defeated"],
		"06-2 first pass saves defeated enemies and starts one final wave")
	clear_defenders()
	var event := InputEventAction.new()
	event.action = &"restore_checkpoint"
	event.pressed = true
	scene._unhandled_input(event)
	await physics_frame
	check_relay_state(wave_ids, balance, defeated_id, "manual retry")
	scene.health = 0
	scene._physics_process(.016)
	await physics_frame
	await physics_frame
	check_relay_state(wave_ids, balance, defeated_id, "death retry")
	await restart_scene()
	await physics_frame
	await physics_frame
	check_relay_state(wave_ids, balance, defeated_id, "reopen using the saved record")
	clear_defenders()
	await settle(scene.room["tasks"][3][0])
	Input.action_press("interact")
	scene._tick_interaction(.8)
	Input.action_release("interact")
	check(scene.objective == 4 and scene.door.modulate == scene.SAFE,
		"06-2 restored wave can be cleared and the receiver still unlocks the exit")
	scene._advance()
	check(scene.room["id"] == "06-3", "06-2 exit advances to the next area after recovery")


func check_relay_state(wave_ids: Array, balance: int, defeated_id: String, context: String) -> void:
	var enemies: Array = scene.combat.enemies
	var required: Array = enemies.filter(func(enemy: Dictionary) -> bool:
		return enemy["required"]).map(func(enemy: Dictionary) -> String: return enemy["id"])
	check(scene.objective == 3 and scene.pilot.is_on_floor()
		and scene.pilot.position.distance_to(scene.room["midpoint"][1]) < 3
		and scene.section_gates.all(func(gate: CollisionShape2D) -> bool: return gate.disabled)
		and scene.weapon == 3 and scene.scrap == balance and scene.operations["corona_route"] == "uplink",
		"06-2 restores relay, safe deck, doors, paid equipment and route: " + context)
	check(required == wave_ids and scene.combat.supplies.is_empty()
		and not enemies.any(func(enemy: Dictionary) -> bool: return enemy["id"] == defeated_id),
		"06-2 restores one complete final wave without previously defeated enemies or duplicate salvage: " + context)


func test_anchor_routes() -> void:
	if "--resume-salvage" in OS.get_cmdline_user_args():
		Progress.test_record = null
		var fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://salvage_restart.json"))
		await restart_scene()
		check_salvage_commit(int(fixture["balance"]), fixture["defeated"], "new engine process")
		Progress.clear()
		DirAccess.remove_absolute("user://salvage_restart.json")
		return
	for at in [Vector2(1437, 590), Vector2(3015, 502), Vector2(2950, 590), Vector2(3230, 482)]:
		await load_room("03-1A")
		scene.scrap = 8
		for step in range(3):
			clear_defenders()
			scene._finish_objective(scene.room["tasks"][step], false)
		clear_defenders()
		await settle(Vector2(3230, 310))
		scene._tick_middle_checkpoint()
		check(not scene.pilot.is_on_floor() and scene.middle_snapshot.is_empty(),
			"03-1A does not save while airborne over the far deck")
		await settle(at)
		check(scene.pilot.is_on_floor(), "03-1A route sample is a real safe landing: " + str(at))
		scene._tick_middle_checkpoint()
		check(scene.middle_snapshot.get("step", -1) == 3,
			"03-1A landing saves the same phase: " + str(at))
		check(scene.middle_snapshot.get("far_bank", false) == (at.x >= 2920),
			"03-1A marks only a safe far-bank landing: " + str(at))
		if scene.middle_snapshot.is_empty():
			continue
		var balance: int = scene.scrap
		var defeated: PackedStringArray = scene.combat.defeated_ids.duplicate()
		scene._recover()
		await physics_frame
		check(scene.objective == 3 and scene.scrap == balance
			and scene.combat.defeated_ids == defeated and scene.combat.supplies.is_empty()
			and not scene.section_gates[2].disabled,
			"03-1A keeps anchors and loot cleared, with two tasks still required: " + str(at))
		var restored_at: Vector2 = Vector2(2960, 590) if at.x >= 2920 else Vector2(1437, 590)
		check(scene.pilot.position.distance_to(restored_at) < 3,
			"03-1A recovery uses the saved bank: " + str(at))

	await load_room("03-1A")
	scene.scrap = 8
	for step in range(3):
		clear_defenders()
		scene._finish_objective(scene.room["tasks"][step], false)
	clear_defenders()
	await settle(Vector2(1437, 590))
	scene._tick_middle_checkpoint()
	check(scene.middle_snapshot.get("step", -1) == 3 and not scene.middle_snapshot.get("far_bank", false),
		"03-1A first saves the near bank at phase three")
	await settle(Vector2(2960, 310))
	scene._tick_middle_checkpoint()
	check(not scene.pilot.is_on_floor() and not scene.middle_snapshot.get("far_bank", false),
		"03-1A existing near-bank save does not advance during flight")
	var enemy: Dictionary = scene.combat.enemies[0]
	var defeated_id: String = enemy["id"]
	scene.combat._damage_enemy(enemy, enemy["pos"], 99)
	scene.weapon = 3
	await settle(Vector2(2960, 590))
	scene._tick_middle_checkpoint()
	var far_balance: int = scene.scrap
	check(scene.middle_snapshot.get("step", -1) == 3 and scene.middle_snapshot.get("far_bank", false),
		"03-1A safe landing advances an existing save without changing phase")
	for retry in range(2):
		scene._recover()
		await physics_frame
		check(scene.pilot.position.distance_to(Vector2(2960, 590)) < 3
			and scene.objective == 3 and scene.weapon == 3 and scene.scrap == far_balance,
			"03-1A far-bank retry preserves equipment and collected currency: " + str(retry))
		check(scene.combat.supplies.is_empty()
			and not scene.combat.enemies.any(func(item: Dictionary) -> bool: return item["id"] == defeated_id),
			"03-1A far-bank retry cannot farm the cleared enemy or its salvage: " + str(retry))
	scene.middle_snapshot.erase("far_bank")
	scene._recover()
	await physics_frame
	check(scene.objective == 3 and scene.pilot.position.distance_to(Vector2(1437, 590)) < 3,
		"03-1A legacy phase-three saves without a bank flag remain on the near bank")
	# State fixture: use the real cache-release path at the moving platform's berth.
	scene.stage_platform.elapsed = scene.stage_platform.period * .5
	scene.stage_platform._physics_process(0.0)
	await physics_frame
	await physics_frame
	check(scene.stage_platform.release_cache(scene.stage_platform.position),
		"03-1A phase-four fixture consumes the actual powered platform cache")
	scene._finish_objective(scene.room["tasks"][3], false)
	await settle(Vector2(3720, 590))
	scene._tick_middle_checkpoint()
	check(scene.combat.required_enemies() > 0 and scene.middle_snapshot.get("step", -1) == 3,
		"03-1A live final defenders prevent a premature phase-four checkpoint")
	clear_defenders()
	scene._tick_middle_checkpoint()
	var commit_balance: int = scene.scrap
	var commit_defeated: Array = Array(scene.combat.defeated_ids)
	check(scene.middle_snapshot.get("step", -1) == 4 and scene.middle_snapshot.get("far_bank", false),
		"03-1A cleared final wave commits phase four before the small pit")
	var restore := InputEventKey.new()
	restore.physical_keycode = KEY_R
	restore.keycode = KEY_R
	restore.pressed = true
	scene._unhandled_input(restore)
	await physics_frame
	check_salvage_commit(commit_balance, commit_defeated, "manual R input")
	var memory_record: ConfigFile = Progress.test_record
	Progress.test_record = null
	Progress.store(scene.index, scene.weapon, scene.scrap, scene.loadout, -1,
		scene.tuned_modules, scene.middle_snapshot, scene.operations)
	if "--save-salvage" in OS.get_cmdline_user_args():
		var fixture := FileAccess.open("user://salvage_restart.json", FileAccess.WRITE)
		fixture.store_string(JSON.stringify({"balance": commit_balance, "defeated": commit_defeated}))
		fixture.close()
		return
	await restart_scene()
	check_salvage_commit(commit_balance, commit_defeated, "fresh scene from disk")
	Progress.clear()
	Progress.test_record = memory_record


func check_salvage_commit(balance: int, defeated: Array, context: String) -> void:
	check(scene.room["id"] == "03-1A" and scene.objective == 4
		and scene.pilot.position.distance_to(Vector2(3720, 590)) < 3
		and scene.middle_snapshot.get("far_bank", false) and scene.scrap == balance,
		"03-1A restores the cleared fight and currency beside the final pit: " + context)
	check(scene.combat.required_enemies() == 0 and scene.combat.supplies.is_empty()
		and scene.stage_platform.cache_released
		and defeated.all(func(id: String) -> bool:
			return not scene.combat.enemies.any(func(enemy: Dictionary) -> bool: return enemy["id"] == id)),
		"03-1A keeps actual defeats and consumed cache without duplicate salvage: " + context)


func test_mirror_order() -> void:
	for locale in ["en", "zh_CN"]:
		TranslationServer.set_locale(locale)
		await load_room("04-2")
		clear_defenders()
		scene._finish_objective(scene.room["tasks"][0], false)
		clear_defenders()
		scene._finish_objective(scene.room["tasks"][1], false)
		scene._update_objective()
		check(scene.advice.text == scene.room["tasks"][2][1],
			"04-2 second mirror points to the prism even while defenders remain: " + locale)
		var second: String = scene.tr(scene.radio_key)
		check(scene.objective == 2 and not scene.stage_platform.powered,
			"04-2 second mirror leaves the prism operation pending: " + locale)
		check(("棱镜" in second and "恢复" not in second) if locale == "zh_CN"
			else ("prism" in second.to_lower() and "restored" not in second.to_lower()),
			"04-2 second mirror announces prism power rather than archive access: " + locale)
		clear_defenders()
		scene._finish_objective(scene.room["tasks"][2], false)
		check(scene.objective == 3 and scene.stage_platform.powered
			and scene.radio_key != scene.room["tasks"][1][3],
			"04-2 prism activates the route and gives its own completion feedback: " + locale)
		check(scene.combat.required_enemies() > 0 and scene.radio_key != "EXP_RADIO_PRISM",
			"04-2 live defenders postpone the archive-open announcement: " + locale)
		clear_defenders()
		scene._update_objective()
		check(scene.radio_key == "EXP_RADIO_PRISM",
			"04-2 announces archive access only after its defenders are clear: " + locale)


func test_evacuation_retry() -> void:
	for route in ["uplink", "perimeter"]:
		for touch_beacon in [true, false]:
			for retry in ["manual", "timeout", "death", "success"]:
				await check_evacuation_retry(route, touch_beacon, retry)


func check_evacuation_retry(route: String, touch_beacon: bool, retry: String) -> void:
	scene.operations["corona_route"] = route
	await load_room("06-5")
	for step in range(2):
		clear_defenders()
		scene._finish_objective(scene.room["tasks"][step], false)
	clear_defenders()
	if touch_beacon:
		await settle(scene.room["midpoint"][1])
		scene._tick_middle_checkpoint()
	check((not scene.middle_snapshot.is_empty()) == touch_beacon,
		"06-5 initial beacon state: %s/%s" % [route, touch_beacon])
	await settle(scene.room["tasks"][2][0])
	Input.action_press("interact")
	scene._tick_interaction(.8)
	Input.action_release("interact")
	var context := "%s/%s/visited=%s" % [route, retry, touch_beacon]
	check(scene.objective == 3 and scene.escape_timer == 38.0 and scene.evacuees.size() == 5,
		"06-5 actual interaction starts a fresh 38-second evacuation: " + context)
	check(scene.middle_snapshot.get("step", -1) == 2 and Progress.middle_checkpoint().get("step", -1) == 2,
		"06-5 airlock guarantees the pre-evacuation snapshot: " + context)
	var balance: int = scene.scrap
	for locale in ["en", "zh_CN"]:
		TranslationServer.set_locale(locale)
		scene.loadout = 4
		scene._process(0.0)
		var panel: Control = scene.get("evacuation_panel")
		var status: Label = scene.get("evacuation_status")
		check(is_instance_valid(panel) and panel.visible and is_instance_valid(status)
			and "5" in status.text and "38" in status.text
			and panel.get_global_rect().end.x <= 1280.0
			and status.get_minimum_size().x <= panel.size.x - 24,
			"06-5 independently displays time and groups with all weapons: " + locale)
	if retry == "success":
		clear_defenders()
		scene._tick_evacuation(10.0)
		check(scene._evacuated() == 5, "06-5 all five groups can reach safety: " + context)
		scene._finish_objective(scene.room["tasks"].back(), false)
		check(scene.escape_timer < 0.0 and scene.door.modulate == scene.SAFE,
			"06-5 successful boarding ends the countdown: " + context)
		await physics_frame
		scene._advance()
		check(scene.flying and Progress.checkpoint() == scene.index + 1,
			"06-5 boarding advances to the Earth chapter: " + context)
		if scene.flying:
			scene.flight.elapsed = scene.flight.DURATION
			scene.flight.skip()
			await physics_frame
			check(scene.room["id"] == "E-00", "06-5 trip arrives at the quarantine pier: " + context)
		return
	if retry == "manual":
		var event := InputEventAction.new()
		event.action = &"restore_checkpoint"
		event.pressed = true
		scene._unhandled_input(event)
	else:
		if retry == "timeout":
			scene.escape_timer = .001
		else:
			scene.health = 0
		scene._physics_process(.016)
	await physics_frame
	await physics_frame
	check(scene.objective == 2 and scene.escape_timer < 0.0 and scene.evacuees.is_empty()
		and scene.operations.get("corona_route", "") == route and scene.scrap == balance
		and scene.combat.required_enemies() == 0
		and absf(scene.pilot.position.x - scene.room["midpoint"][1].x) < 10.0,
		"06-5 retry restores progress, salvage and route before the airlock: " + context)
	if scene.objective == 2:
		await settle(scene.room["tasks"][2][0])
		Input.action_press("interact")
		scene._tick_interaction(.8)
		Input.action_release("interact")
		check(scene.escape_timer == 38.0 and scene.evacuees.size() == 5,
			"06-5 reopening the airlock starts a full countdown: " + context)


func test_convoy_hud() -> void:
	await load_room("05-3A")
	for step in range(3):
		clear_defenders()
		scene._finish_objective(scene.room["tasks"][step], false)
	for locale in ["en", "zh_CN"]:
		TranslationServer.set_locale(locale)
		scene._process(0.0)
		var panel: Control = scene.get("evacuation_panel")
		var status: Label = scene.get("evacuation_status")
		check(is_instance_valid(panel) and panel.visible and is_instance_valid(status)
			and "3" in status.text and "\n" not in status.text
			and status.get_minimum_size().x <= panel.size.x - 24,
			"05-3A uses the shared readable three-group panel without a countdown: " + locale)


func check(condition: bool, description: String) -> void:
	if condition:
		print("PASS ", description)
	else:
		failures += 1
		push_error("FAIL " + description)
