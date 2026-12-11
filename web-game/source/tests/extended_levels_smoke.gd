extends "res://tests/branch_grayboxes_smoke.gd"

# Baseline read from the final native v0.30.4 PCK (ZIP 8bb754ba...842eede).
const BASE_WIDTHS := {
	"01-2": 1690,
	"01-3": 2620,
	"01-4": 2850,
	"02-1": 2480,
	"02-1A": 3120,
	"02-2": 2520,
	"02-3": 2580,
	"02-3A": 2050,
	"02-4": 2940,
	"03-1": 3240,
	"03-1A": 3180,
	"03-2": 2820,
	"03-3": 2630,
	"03-3A": 3130,
	"03-4": 2950,
	"04-1": 2740,
	"04-1A": 2230,
	"04-2": 3340,
	"04-2A": 3150,
	"04-3": 2900,
	"04-4": 3280,
	"05-1": 2820,
	"05-1A": 3370,
	"05-2": 3100,
	"05-3": 2960,
	"05-3A": 2290,
	"05-4": 2960,
	"06-1": 3260,
	"06-2": 2940,
	"06-3": 2240,
	"06-3A": 3410,
	"06-4": 2240,
	"06-5": 3160,
	"E-00": 2970,
	"E-01": 1600,
}


func _run() -> void:
	if "[validation]" not in str(ProjectSettings.get_setting("application/config/name")) or "[validation]" not in OS.get_user_data_dir():
		quit(2)
		return
	Progress.test_record = null
	var restart := "--resume-extension-loadout" in OS.get_cmdline_user_args()
	log_file = FileAccess.open("user://extended_levels_loadout_restart.jsonl" if restart else "user://extended_levels.jsonl", FileAccess.WRITE)
	if restart:
		await test_extension_loadout_restart()
		await finish()
		return
	await test_route_widths()
	await test_extension_water_cycle()
	await test_extension_heaters()
	for id in ["02-2", "03-2", "05-1A", "06-5"]:
		await test_extension_route(id)
	await test_old_victory()
	await test_magnet_retry_scope()
	await test_no_midpoint_extension_upgrade()
	await test_optical_return_after_extension()
	await test_serpent_second_geyser()
	await finish()


func test_route_widths() -> void:
	scenario = "all-room-width-contract"
	for room: Dictionary in Route.ROOMS:
		var id: String = room.id
		Progress.store(room_index(id), 2, 9)
		await reload_scene()
		if id == "E-01":
			check(is_instance_valid(scene.epilogue) and scene.extension.is_empty(), "E-01 keeps its epilogue presentation")
			continue
		var old_left: float = float(roundi(scene.HYDRA_RETREAT)) if id == "06-4" else 0.0
		var retained: bool = room.chapter == 0 or Route.MACHINES.has(id)
		var expected: float = (float(BASE_WIDTHS[id]) - old_left) * (1 if retained else 2)
		check(is_equal_approx(scene.room_width - scene.room_left, expected),
			id + (" retains its original physical span" if retained else " doubles its original physical span"))
		if not retained:
			check(scene.extension.gaps.size() == 2 and scene.extension.ledges.size() >= 4
				and is_instance_valid(scene.extension_gate), id + " has two real tail crossings and an entry gate")
			record("loaded_width", {"id": id, "left": scene.room_left, "right": scene.room_width,
				"expected_span": expected, "entry": scene.extension.entry})


func test_extension_water_cycle() -> void:
	scenario = "extension-water-cycle"
	Progress.store(room_index("02-2"), 2, 9, 0, -1, 0,
		{"step": Route.ROOMS[room_index("02-2")].tasks.size(), "extension": true})
	await reload_scene()
	var water: Array = scene.extension.hazards[0]
	var warning := false
	var firing := false
	for i in range(270):
		var state: int = scene._field_water_state(water, float(i) / 60.0)
		warning = warning or state == scene.WaterJet.WARNING
		firing = firing or state == scene.WaterJet.FIRING
	check(warning and firing, "completed water-room tail still has warning and firing phases")


func test_extension_route(id: String) -> void:
	scenario = id + "-tail-input"
	var index := room_index(id)
	var room: Dictionary = Route.ROOMS[index]
	var step: int = room.midpoint[0]
	Progress.store(index, 2, 9, 0, -1, 0,
		{"step": step, "defeated": cleared_ids(index, 99), "platform_cache": true})
	await reload_scene()
	check(scene.objective == step and not scene.middle_snapshot.get("extension", false),
		id + " accepts its old-format checkpoint before the new tail")
	record("fixture", "old legal midpoint snapshot, then inject completed original objectives and place80px before tail entry; all tail movement/enemies/hazards use real input without immunity")
	scene.objective = room.tasks.size()
	for i in scene.evacuees.size():
		scene.evacuees[i].position.x = scene.evac_goals[i]
	var original_defeated: PackedStringArray = scene.combat.defeated_ids.duplicate()
	var original_cache: bool = is_instance_valid(scene.stage_platform) and scene.stage_platform.cache_released
	var entry: Vector2 = scene.extension.entry
	scene.pilot.respawn(entry - Vector2(80, 0))
	await frames(6)
	await walk_to(entry.x + 4)
	check(Progress.middle_checkpoint().get("extension", false) and scene.extension_gate.disabled,
		id + " grounded real entry opens the tail gate and saves its checkpoint")
	var disk := FileAccess.get_file_as_bytes(Progress.PATH)
	await restore_key()
	check(scene.objective == room.tasks.size() and scene.pilot.position.distance_to(entry) < 10
		and scene.scrap == 9 and scene.loadout == 0 and scene.weapon == 2,
		id + " actual R restores tail entry and saved resources")
	check(FileAccess.get_file_as_bytes(Progress.PATH) == disk, id + " R keeps the tail disk snapshot unchanged")
	check(scene.combat.defeated_ids == original_defeated
		and bool(scene.middle_snapshot.get("platform_cache", false)) == original_cache,
		id + " tail R retains previously cleared enemies and consumed moving-platform cache")
	var original = scene.pilot.get_instance_id()
	var ledges: Array = scene.extension.ledges
	for crossing in range(2):
		var left: Vector3 = ledges[crossing * 2]
		var right: Vector3 = ledges[crossing * 2 + 1]
		await walk_to(left.x - 85, true)
		Input.action_press("fire")
		await jump_to((left.x + left.y) * .5)
		Input.action_release("fire")
		check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - left.z) < 5,
			id + " actual jump reaches tail launch tread " + str(crossing))
		Input.action_press("fire")
		await jump_to((right.x + right.y) * .5)
		Input.action_release("fire")
		check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - right.z) < 5,
			id + " actual follow-up jump clears tail gap " + str(crossing))
		record("tail_landing", {"id": id, "crossing": crossing, "position": scene.pilot.position, "health": scene.health})
	await walk_to(scene.exit_point.x, true)
	check(scene.pilot.get_instance_id() == original and scene.health > 0 and scene._near(scene.exit_point, 54),
		id + " reaches the far exit without an automatic retry")


func test_old_victory() -> void:
	scenario = "old-serpent-victory"
	var index := room_index("02-4")
	Progress.store(index, 2, 9, 0, 1)
	await reload_scene()
	check(scene.boss_health == 0 and scene.post_boss_step >= 0 and scene.extension.is_empty() and scene._victory_pending(),
		"old serpent victory save restores the defeated boss for in-place departure")
	await restore_key()
	check(scene.boss_health == 0 and scene.post_boss_step >= 0 and not scene.middle_snapshot.get("extension", false),
		"old victory R retains defeat without creating a phantom tail checkpoint")


func serpent_phase(phase: float, x: float) -> void:
	scene.colossus_clock = scene.Colossus.PERIOD + phase
	scene.strike_x = 1000.0
	scene.pilot.respawn(Vector2(x, scene.FLOOR))
	scene.health = scene.MAX_HP
	scene.protection = 0.0
	scene._tick_hazards(0.0)


func test_serpent_second_geyser() -> void:
	scenario = "serpent-two-rounds"
	Progress.store(room_index("02-4"), 2, 9)
	await reload_scene()
	scene.set_physics_process(false)
	scene.combat.set_physics_process(false)
	scene.combat.enemies.clear()
	scene.combat.bolts.clear()
	scene.objective = 1
	scene.boss_health = int(scene.BOSS_HEALTH[&"serpent"] / 2)
	scene.boss_entry = scene.BOSS_ENTRY_TIME
	record("fixture", "half-health geyser slot1; phase/position fixtures call real hazard collision, then actual movement during second warning; no protection")
	serpent_phase(scene.SERPENT_SECOND_WARNING + .18, 1080)
	check(scene.health == scene.MAX_HP, "the second water-column warning is harmless in its future lane")
	serpent_phase(scene.SERPENT_SECOND_START + .04, 920)
	check(scene.health < scene.MAX_HP, "the second eruption damages a former first-round gap on the left")
	serpent_phase(scene.SERPENT_SECOND_START + .04, 1080)
	check(scene.health < scene.MAX_HP, "the second eruption damages a former first-round gap on the right")
	serpent_phase(scene.SERPENT_SECOND_START + .04, 1000)
	check(scene.health == scene.MAX_HP, "the central channel is safe during the second eruption")
	serpent_phase(scene.ARENA_START + .05, 1080)
	check(scene.health == scene.MAX_HP, "the right gap is safe during the first eruption")
	serpent_phase(scene.ARENA_START + .05, 1000)
	check(scene.health < scene.MAX_HP, "the same center is dangerous during the first eruption")
	serpent_phase(2.90, 1080)
	Input.action_press("move_left")
	for i in range(40):
		await frames(1)
		scene.colossus_clock += 1.0 / 60.0
		scene._tick_hazards(1.0 / 60.0)
		if scene.pilot.position.x <= 1005:
			Input.action_release("move_left")
		if scene._arena_phase() >= scene.SERPENT_SECOND_END - .02:
			break
	Input.action_release("move_left")
	check(scene.health == scene.MAX_HP and absf(scene.pilot.position.x - 1000) < 25,
		"actual warning-time movement changes from first-round gap into second-round safe center without damage")
	record("second_geyser_dodge", {"position": scene.pilot.position, "health": scene.health, "phase": scene._arena_phase()})


func test_extension_heaters() -> void:
	scenario = "extension-real-heat"
	for id in ["05-1", "05-1A"]:
		var index := room_index(id)
		Progress.store(index, 2, 9, 0, -1, 0,
			{"step": Route.ROOMS[index].tasks.size(), "extension": true})
		await reload_scene()
		record("fixture", "legal tail save; reset warmth40 and place on each actual warm point for30 normal physics frames; no immunity")
		for x: float in scene.extension.heaters:
			check(scene.heat_sources.has(x), id + " registers actual tail heat at " + str(x))
			scene.pilot.respawn(Vector2(x, scene.FLOOR))
			scene.warmth = 40.0
			await frames(30)
			check(scene.warmth > 50.0, id + " actual tail heat restores warmth at " + str(x))
			record("tail_warming", {"id": id, "x": x, "warmth_after": scene.warmth, "health": scene.health})


func module_key_input(slot: int) -> void:
	await physical_key_input(KEY_1 + slot)


func physical_key_input(code: int) -> void:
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
	await frames(2)


func test_magnet_retry_scope() -> void:
	scenario = "magnet-near-versus-extension-retry"
	var index := room_index("03-2")
	Progress.store(index, 2, 9, 0, -1, 0,
		{"step": 1, "defeated": cleared_ids(index, 99), "platform_cache": false})
	await reload_scene()
	record("fixture", "legal near-bank step1 save; subsequent module keys andR use actual input")
	await module_key_input(2)
	await restore_key()
	check(scene.objective == 1 and scene.loadout == 2 and scene.unlocked_modules >= 2,
		"magnet near-bank R retains the newly equipped unlocked magnet slot")
	await module_key_input(0)
	await restore_key()
	check(scene.objective == 1 and scene.loadout == 0,
		"magnet near-bank R also retains a deliberate switch back to pulse0")
	var entry: Vector2 = scene.extension.entry
	record("fixture", "inject completed original tasks and place80px before tail; actual grounded entry creates the extension save")
	scene.objective = scene.room.tasks.size()
	scene.pilot.respawn(entry - Vector2(80, 0))
	await frames(6)
	await walk_to(entry.x + 4)
	check(scene.middle_snapshot.get("extension", false) and Progress.equipped_module() == 0,
		"the actual new extension checkpoint saves pulse0")
	for saved_slot in [0, 2]:
		if saved_slot == 2:
			record("fixture", "same earned extension snapshot with legal saved magnet slot2 to cover both checkpoint loadouts")
			Progress.store(index, 2, 9, 2, -1, 0, scene.middle_snapshot)
			await reload_scene()
		var file := FileAccess.open("user://extension_loadout_" + str(saved_slot) + ".cfg", FileAccess.WRITE)
		file.store_string(FileAccess.get_file_as_string(Progress.PATH))
		file.close()
		var disk := FileAccess.get_file_as_bytes(Progress.PATH)
		await module_key_input(2 if saved_slot == 0 else 0)
		await restore_key()
		check(scene.loadout == saved_slot and scene.objective == scene.room.tasks.size(),
			"extension R follows saved slot" + str(saved_slot) + " instead of the near-bank session exception")
		check(FileAccess.get_file_as_bytes(Progress.PATH) == disk and scene.scrap == 9 and scene.weapon == 2,
			"extension R keeps resources and disk snapshot for saved slot" + str(saved_slot))
		await module_key_input(2 if saved_slot == 0 else 0)
		await walk_to(scene.extension.gaps[0].x - 45)
		var previous = scene.pilot.get_instance_id()
		var void_seen := false
		Input.action_press("move_right")
		for i in range(240):
			void_seen = void_seen or scene.pilot.position.y > 730
			if scene.pilot.get_instance_id() != previous:
				break
			await frames(1)
		release_keys()
		await frames(4)
		check(void_seen and scene.pilot.get_instance_id() != previous and scene.loadout == saved_slot
			and scene.pilot.position.distance_to(entry) < 15,
			"natural tail pit fall restores saved slot" + str(saved_slot) + " at extension bank")


func test_extension_loadout_restart() -> void:
	scenario = "magnet-extension-new-process"
	for slot in [0, 2]:
		var path := "user://extension_loadout_" + str(slot) + ".cfg"
		if not check(FileAccess.file_exists(path), "the previous run produced the earned slot" + str(slot) + " snapshot"):
			continue
		var file := FileAccess.open(Progress.PATH, FileAccess.WRITE)
		file.store_string(FileAccess.get_file_as_string(path))
		file.close()
		await reload_scene()
		check(scene.room.id == "03-2" and scene.middle_snapshot.get("extension", false)
			and scene.loadout == slot and scene.pilot.position.distance_to(scene.extension.entry) < 10,
			"new process restores slot" + str(slot) + " and the earned extension bank")
		check(scene.scrap == 9 and scene.weapon == 2 and scene.unlocked_modules >= 2,
			"new-process slot" + str(slot) + " restore retains resources and unlocked magnet")


func test_no_midpoint_extension_upgrade() -> void:
	scenario = "no-midpoint-tail-upgrade"
	var index := room_index("03-1")
	Progress.store(index, 2, 9, 0, -1, 0,
		{"step": Route.ROOMS[index].tasks.size(), "extension": true, "defeated": cleared_ids(index, 99)})
	await reload_scene()
	record("fixture", "legal completed extension snapshot; all return movement and upgrade UI keys are actual input, normal hazards/no immunity")
	var original = scene.pilot.get_instance_id()
	await walk_to(2700)
	await jump_to(2440, true)
	await walk_to(1780)
	await jump_to(1435, true)
	await walk_to(840)
	await jump_to(600, true)
	await walk_to(scene.BENCH.x)
	check(scene.pilot.get_instance_id() == original and scene._near(scene.BENCH, 50) and not scene.room.has("midpoint"),
		"actual return reaches a no-midpoint room upgrade bench from its extension without retry")
	await interact(2)
	if not check(scene.pulse_bench.overlay.visible, "actualE opens the no-midpoint room upgrade shop"):
		return
	for i in range(8):
		if scene.get_viewport().gui_get_focus_owner() == scene.pulse_bench.confirm:
			break
		await physical_key_input(KEY_TAB)
	await physical_key_input(KEY_ENTER)
	if not check(not scene.pulse_bench.overlay.visible and scene.weapon == 3 and scene.scrap == 4,
		"actual keyboard purchase upgrades2to3 and pays5parts after a no-midpoint tail save"):
		scene.pulse_bench._close()
		return
	check(Progress.tool_level() == 3 and Progress.scrap_count() == 4 and Progress.middle_checkpoint().get("extension", false),
		"the upgrade commits equipment and balance while retaining the earned extension snapshot")
	await restore_key()
	check(scene.weapon == 3 and scene.scrap == 4 and scene.middle_snapshot.get("extension", false),
		"actualR retains purchased upgrade and balance at the no-midpoint extension bank")


func test_optical_return_after_extension() -> void:
	scenario = "optical-return-after-earned-tail"
	var index := room_index("04-2")
	Progress.store(index, 2, 9, 0, -1, 0,
		{"step": 4, "extension": true, "defeated": cleared_ids(index, 99), "optical_suppression": false})
	await reload_scene()
	record("fixture", "legal earned extension snapshot; actual reverse movement over the old live bridge to the splitter, normal hazards/no immunity")
	var original = scene.pilot.get_instance_id()
	await walk_to(scene.room.gaps[0].y + 35)
	var platform = scene.stage_platform
	for i in range(400):
		var phase: float = platform.elapsed / platform.period
		if not platform.deck.disabled and phase > .24 and phase < .34:
			break
		await frames(1)
	await jump_to(1930, true)
	await jump_to(scene.room.optical_switch.x, true)
	if not check(scene.pilot.get_instance_id() == original and scene._near(scene.room.optical_switch, 58),
		"actual return from the earned tail crosses the original light bridge and reaches its splitter"):
		return
	await interact(2)
	var saved := Progress.middle_checkpoint()
	check(scene.optical_suppression and saved.get("optical_suppression", false)
		and saved.get("extension", false) and saved.get("step", -1) == 4,
		"late actual splitterE saves its new mode without erasing the earned extension or completed task4")
	await restore_key()
	check(scene.objective == 4 and scene.middle_snapshot.get("extension", false)
		and scene.pilot.position.distance_to(scene.extension.entry) < 10,
		"actualR after the late bridge toggle restores the earned tail rather than replaying task4")
	check(scene.optical_suppression and not scene.stage_platform.powered and scene.scrap == 9 and scene.weapon == 2,
		"late bridge mode and saved resources survive actualR together")
