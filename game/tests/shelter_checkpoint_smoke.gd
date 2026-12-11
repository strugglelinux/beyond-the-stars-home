extends "res://tests/branch_grayboxes_smoke.gd"

var bank_scrap := 0
var bank_loadout := 0
var bank_tuned := 0

func _run() -> void:
	if "[validation]" not in str(ProjectSettings.get_setting("application/config/name")):
		quit(2)
		return
	log_file = FileAccess.open("user://shelter_checkpoint.jsonl", FileAccess.WRITE)
	Progress.test_record = null
	seed(29077)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--resume-shelter-"):
			var bank = arg.trim_prefix("--resume-shelter-")
			var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://shelter_" + bank + ".json"))
			bank_scrap = int(data.scrap)
			bank_loadout = int(data.loadout)
			bank_tuned = int(data.tuned)
			var target = FileAccess.open(Progress.PATH, FileAccess.WRITE)
			target.store_string(FileAccess.get_file_as_string("user://shelter_" + bank + ".cfg"))
			target.close()
			await reload_scene()
			if bank == "near":
				check_near_bank("new process")
			else:
				check_far_bank("new process")
			finish()
			return
	scenario = "shelter-real-entrance"
	Progress.store(room_index("05-2"), 2, 3)
	record("fixture", "S2 and three parts at room entrance; no health protection, enemy removal or objective injection")
	await reload_scene()
	Input.action_press("fire")
	await walk_to(404)
	Input.action_release("fire")
	await interact(85)
	check(scene.objective == 1, "actual E finishes the first shelter objective")
	await walk_to(560)
	Input.action_press("fire")
	for i in range(650):
		await frames(1)
		if scene.combat.required_enemies() == 0:
			break
	Input.action_release("fire")
	check(scene.combat.required_enemies() == 0, "actual pulse fire clears the first required wave")
	await walk_to(750)
	await jump_to(945)
	await walk_to(1120, true)
	await interact(115)
	check(scene.objective == 2, "actual E finishes the second terminal before the gap")
	bank_scrap = scene.scrap
	bank_loadout = scene.loadout
	bank_tuned = scene.tuned_modules
	check(not Progress.middle_checkpoint().is_empty(), "second terminal writes a real pre-gap checkpoint")
	var original = scene.pilot.get_instance_id()
	Input.action_press("move_right")
	for i in range(180):
		await frames(1)
		if scene.pilot.get_instance_id() != original:
			break
	Input.action_release("move_right")
	await frames(5)
	check(scene.pilot.get_instance_id() != original, "walking off the first gap causes natural fall recovery")
	check_near_bank("natural fall")
	await restore_key()
	check_near_bank("R")
	await restore_key()
	check_near_bank("second R")
	write_restart("near")
	await cross_and_upgrade()
	await legacy_far_bank()
	finish()

func check_near_bank(context: String) -> void:
	check(scene.objective == 2, context + " preserves second-terminal progress")
	check(scene.pilot.is_on_floor() and absf(scene.pilot.position.x - scene.room.get("shelter_prepare", [2, Vector2(1180, 590)])[1].x) < 45.0,
		context + " restores solid near-bank ground immediately before the gap")
	check(scene.middle_snapshot.get("near_bank", false), context + " persists the near-bank location tag")
	check(scene.section_gates[0].disabled and scene.section_gates[1].disabled and not scene.section_gates[2].disabled,
		context + " keeps previous gates open and shelter exit locked")
	var first = scene.combat.enemies.filter(func(enemy: Dictionary) -> bool:
		return enemy.get("wave", 0) == 1 and enemy.get("required", false))
	var second = scene.combat.enemies.filter(func(enemy: Dictionary) -> bool:
		return enemy.get("wave", 0) == 2 and enemy.get("required", false))
	check(first.is_empty() and second.size() == 2, context + " keeps first wave cleared and exactly two second-wave defenders")
	check(scene.weapon == 2 and scene.loadout == bank_loadout and scene.tuned_modules == bank_tuned,
		context + " preserves equipment")
	check(scene.scrap == bank_scrap, context + " preserves banked parts without duplicate loot")

func write_restart(bank: String) -> void:
	var target = FileAccess.open("user://shelter_" + bank + ".cfg", FileAccess.WRITE)
	target.store_string(FileAccess.get_file_as_string(Progress.PATH))
	target.close()
	target = FileAccess.open("user://shelter_" + bank + ".json", FileAccess.WRITE)
	target.store_string(JSON.stringify({"scrap": bank_scrap, "loadout": bank_loadout, "tuned": bank_tuned}))
	target.close()

func cross_and_upgrade() -> void:
	record("fixture", "refill starting health once at near-bank approach; real enemies and hazards remain active")
	scene.health = 7
	await jump_to(1495, true)
	check(scene.pilot.is_on_floor() and scene.pilot.position.x > scene.room.gaps[0].y,
		"actual sprint jump crosses the gap onto the far-side ledge")
	check(scene.middle_snapshot.get("near_bank", false), "landing before clearing wave two cannot upgrade the checkpoint")
	await jump_to(1720)
	await walk_to(1850)
	Input.action_press("move_left")
	await frames(1)
	Input.action_release("move_left")
	Input.action_press("fire")
	for i in range(360):
		await frames(1)
		if scene.combat.required_enemies() == 0 or scene.pilot.position.x < 1260:
			break
	Input.action_release("fire")
	check(scene.objective == 2 and scene.combat.required_enemies() == 0,
		"actual high-flank pulse fire clears both second-wave defenders")
	await jump_to(1510, true)
	await walk_to(1438)
	await frames(65)
	await walk_to(1450)
	await frames(65)
	bank_scrap = scene.scrap
	check_far_bank("real far-bank upgrade")
	write_restart("far")
	await restore_key()
	check_far_bank("far-bank R")

func check_far_bank(context: String) -> void:
	check(scene.objective == 2 and scene.pilot.is_on_floor()
		and scene.pilot.position.distance_to(scene.room.midpoint[1]) < 15.0,
		context + " restores the original far-bank midpoint at the same stage")
	check(not scene.middle_snapshot.has("near_bank") and scene.combat.required_enemies() == 0,
		context + " removes the near-bank tag and preserves cleared defenders")
	check(scene.scrap == bank_scrap and scene.weapon == 2 and scene.loadout == bank_loadout
		and scene.tuned_modules == bank_tuned, context + " preserves banked rewards and equipment")

func legacy_far_bank() -> void:
	var index = room_index("05-2")
	var legacy = {"step": 2, "defeated": cleared_ids(index, 2), "platform_cache": false}
	bank_scrap = 13
	bank_loadout = 4
	bank_tuned = 16
	Progress.store(index, 2, bank_scrap, bank_loadout, -1, bank_tuned, legacy)
	record("fixture", "legacy v0.29.0 far-bank step2 snapshot without a location field, all prior defenders cleared, mortar equipped and tuned")
	await reload_scene()
	check_far_bank("legacy far-bank snapshot")
	await restore_key()
	check_far_bank("legacy far-bank R")
	write_restart("legacy")
