extends "res://tests/branch_grayboxes_smoke.gd"


func _run() -> void:
	if "[validation]" not in OS.get_user_data_dir():
		quit(2)
		return
	Progress.test_record = null
	log_file = FileAccess.open("user://arena_exit_extension.jsonl", FileAccess.WRITE)
	for id in ["02-4", "03-4", "04-3", "05-4"]:
		await cross_arena_exit(id)
	await finish()


func cross_arena_exit(id: String) -> void:
	scenario = id
	var index := room_index(id)
	Progress.store(index, 2, 5)
	await reload_scene()
	var gate: int = scene.room["victory_gate"]
	var gap: Vector2 = scene.floor_gaps[0]
	check(not scene.section_gates[gate].disabled and scene.boss_health > 0
		and scene.battle_right < gap.x, id + " keeps its combat floor separate from the victory crossing")

	# Load a previous victory record. The campaign suite fights the full boss.
	Progress.store(index, 2, 5, 0, 1)
	await reload_scene()
	var spawn: Vector2 = scene.room["victory_spawn"]
	check(scene.boss_health == 0 and scene.objective == 1 and scene.section_gates[gate].disabled
		and scene.pilot.position.distance_to(spawn) < 3, id + " restores the old victory at the safe bank")
	await walk_to(gap.x + 20)
	await frames(70)
	check(scene.boss_health == 0 and scene.objective == 1 and scene.pilot.position.distance_to(spawn) < 3,
		id + " recovers from a real fall without respawning the boss")

	check(scene._victory_pending() and scene.prompt.text == "BOSS_VICTORY_NEXT"
		and not scene._near(scene.exit_point, 92), id + " offers departure before the old service crossing")
	await interact(4)
	check(scene.index == index + 1 or scene.flying, id + " exits in place toward the original next area")
