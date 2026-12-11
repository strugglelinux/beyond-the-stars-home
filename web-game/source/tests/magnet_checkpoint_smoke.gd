extends "res://tests/branch_grayboxes_smoke.gd"

var bank_scrap := 3
var bank_slot := 0
var bank_weapon := 2

func _run() -> void:
	if "[validation]" not in str(ProjectSettings.get_setting("application/config/name")):
		quit(2)
		return
	log_file = FileAccess.open("user://magnet_checkpoint.jsonl", FileAccess.WRITE)
	Progress.test_record = null
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--resume-magnet-"):
			var kind = argument.trim_prefix("--resume-magnet-")
			var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://magnet_" + kind + ".json"))
			bank_scrap = int(expected.scrap)
			bank_slot = int(expected.slot)
			bank_weapon = int(expected.weapon)
			var file = FileAccess.open(Progress.PATH, FileAccess.WRITE)
			file.store_string(FileAccess.get_file_as_string("user://magnet_" + kind + ".cfg"))
			file.close()
			await reload_scene()
			check_preparation("new process " + kind)
			finish()
			return
	scenario = "magnet-entrance"
	seed(291077)
	Progress.store(room_index("03-2"), 2, 3)
	record("fixture", "S2 and3parts at entrance; real enemies/hazards, no protection or objective injection")
	await reload_scene()
	await walk_to(405)
	await interact(90)
	check(scene.objective == 1 and scene.magnet_ready, "actual E completes traction and places the cargo")
	bank_scrap = scene.scrap
	bank_slot = scene.loadout
	check(Progress.middle_checkpoint().get("step", -1) == 1, "traction writes a real stage1 preparation checkpoint")
	await key(KEY_3)
	check(scene.loadout == 2, "actual KEY3 equips the newly unlocked rail module")
	await walk_to(478)
	await first_jump()
	await walk_to(835)
	record("before_short_second_jump", state())
	var original = scene.pilot.get_instance_id()
	Input.action_press("move_right")
	Input.action_press("jump")
	await frames(3)
	Input.action_release("jump")
	for i in range(180):
		await frames(1)
		if scene.pilot.get_instance_id() != original:
			break
	Input.action_release("move_right")
	await frames(5)
	check(scene.pilot.get_instance_id() != original, "a real three-frame second jump naturally falls and restores")
	check_preparation("natural fall", 2)
	await restore_key()
	check_preparation("R", 2)
	write_restart("normal")
	await runtime_slots()
	scene.health = 0
	record("fixture", "set health0 to exercise the normal death restore")
	await frames(6)
	check_preparation("death", 2)
	await correct_two_jumps()
	await paid_saved_slot()
	await other_checkpoint_semantics()
	await legacy_without_preparation()
	finish()

func key(code: int) -> void:
	var event = InputEventKey.new()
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

func first_jump() -> void:
	var saved := FileAccess.get_file_as_string(Progress.PATH)
	Input.action_press("move_right")
	Input.action_press("jump")
	await frames(14)
	check(not scene.pilot.is_on_floor() and not scene.magnet_boarded,
		"first jump in midair does not activate the second landing marker")
	for i in range(130):
		if i == 30:
			Input.action_release("jump")
		await frames(1)
		if scene.pilot.is_on_floor() and scene.pilot.position.x > 741:
			break
	Input.action_release("move_right")
	Input.action_release("jump")
	await frames(5)
	check(scene.pilot.is_on_floor() and scene.pilot.position.x >= 741 and scene.pilot.position.x <= 932
		and scene.magnet_boarded, "first real landing on the cargo activates the second marker")
	check(FileAccess.get_file_as_string(Progress.PATH) == saved,
		"first jump and cargo landing create no extra checkpoint")

func check_preparation(context: String, live_slot := -1) -> void:
	record("preparation_" + context, state())
	check(scene.objective == 1 and scene.magnet_ready, context + " keeps traction complete and cargo ready")
	check(scene.pilot.is_on_floor() and absf(scene.pilot.position.x - scene.room.get("midpoint", [1, Vector2(478, 590)])[1].x) < 20.0,
		context + " restores safe near-bank ground")
	check(scene.unlocked_modules == 2, context + " retains exactly the two unlocked modules")
	var expected_slot := bank_slot if live_slot < 0 else live_slot
	check(scene.scrap == bank_scrap and scene.loadout == expected_slot and scene.weapon == bank_weapon,
		context + " restores resources and upgrades while retaining the expected session slot")
	check(Progress.equipped_module() == bank_slot and Progress.scrap_count() == bank_scrap
		and Progress.tool_level() == bank_weapon, context + " keeps disk values separate from the session slot")
	check(not scene.magnet_boarded, context + " requires a new actual cargo landing before the second marker")

func write_restart(kind: String) -> void:
	var file = FileAccess.open("user://magnet_" + kind + ".cfg", FileAccess.WRITE)
	file.store_string(FileAccess.get_file_as_string(Progress.PATH))
	file.close()
	file = FileAccess.open("user://magnet_" + kind + ".json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"scrap": bank_scrap, "slot": bank_slot, "weapon": bank_weapon}))
	file.close()

func correct_two_jumps() -> void:
	await walk_to(478)
	await first_jump()
	await walk_to(835)
	var saved = FileAccess.get_file_as_string(Progress.PATH)
	await jump_to(1190, true)
	check(scene.pilot.is_on_floor() and scene.pilot.position.x > 1155,
		"a real held second jump reaches the far bank")
	check(scene.objective == 1 and FileAccess.get_file_as_string(Progress.PATH) == saved,
		"successful second landing creates no airborne or far-bank snapshot")
	await restore_key()
	check_preparation("after two successful jumps R", 2)

func paid_saved_slot() -> void:
	Progress.store(room_index("03-2"), 2, 8, 2, -1, 0, {"step": 1})
	record("fixture", "legitimate stage1 snapshot with rail equipped and8parts to test saved slot and paid upgrade; settlement called directly")
	await reload_scene()
	bank_slot = 2
	bank_weapon = 3
	bank_scrap = 3
	await walk_to(221)
	scene._buy_upgrade(false)
	check(scene.weapon == 3 and scene.scrap == 3 and Progress.tool_level() == 3,
		"paid five-part upgrade is stored together with the preparation checkpoint")
	await restore_key()
	check_preparation("paid upgrade R")
	var saved := FileAccess.get_file_as_string(Progress.PATH)
	await key(KEY_1)
	await restore_key()
	check_preparation("paid upgrade with temporary pulse R", 0)
	check(FileAccess.get_file_as_string(Progress.PATH) == saved,
		"temporary pulse and R do not overwrite the paid rail-slot disk snapshot")
	write_restart("paid")

func runtime_slots() -> void:
	var saved := FileAccess.get_file_as_string(Progress.PATH)
	await key(KEY_1)
	await restore_key()
	check_preparation("manual pulse R", 0)
	scene.health = 0
	record("fixture", "health0 tests normal revival after manually selecting pulse0")
	await frames(6)
	check_preparation("manual pulse revival", 0)
	await key(KEY_4)
	await key(KEY_5)
	check(scene.loadout == 0 and scene.unlocked_modules == 2,
		"locked EMP and mortar keys cannot exceed the current module ceiling")
	await key(KEY_3)
	await restore_key()
	check_preparation("manual rail R", 2)
	check(FileAccess.get_file_as_string(Progress.PATH) == saved,
		"session slot switches, R and revival leave the preparation disk snapshot byte-identical")

func other_checkpoint_semantics() -> void:
	var index := room_index("05-2")
	Progress.store(index, 2, 3, 4, -1, 0,
		{"step": 2, "near_bank": true, "defeated": cleared_ids(index, 1)})
	record("fixture", "05-2 legitimate near-bank snapshot with mortar4; same-session retention must remain scoped to03-2")
	await reload_scene()
	var saved := FileAccess.get_file_as_string(Progress.PATH)
	await key(KEY_1)
	check(scene.loadout == 0, "other checkpoint can temporarily select pulse")
	await restore_key()
	check(scene.loadout == 4 and scene.objective == 2 and scene.middle_snapshot.get("near_bank", false),
		"05-2 still restores the saved mortar slot rather than the temporary pulse")
	check(FileAccess.get_file_as_string(Progress.PATH) == saved,
		"other checkpoint retry preserves its existing disk snapshot")

func legacy_without_preparation() -> void:
	var index := room_index("03-2")
	Progress.store(index, 2, 3, 1)
	await reload_scene()
	await walk_to(405)
	await interact(90)
	await key(KEY_3)
	check(scene.objective == 1 and scene.loadout == 2,
		"legacy fixture first reaches traction and selects rail with actual inputs")
	Progress.store(index, 2, 3, 1)
	scene.middle_snapshot = {}
	record("fixture", "simulate a legacy run without a preparation snapshot after actual traction; disk retains entry scatter1")
	var saved := FileAccess.get_file_as_string(Progress.PATH)
	await restore_key()
	check(scene.objective == 0 and not scene.magnet_ready and scene.unlocked_modules == 1
		and scene.loadout == 1 and Progress.middle_checkpoint().is_empty(),
		"legacy retry without preparation does not gain a new rail unlock or retain its temporary slot")
	check(FileAccess.get_file_as_string(Progress.PATH) == saved,
		"legacy no-preparation retry does not manufacture a disk checkpoint")
