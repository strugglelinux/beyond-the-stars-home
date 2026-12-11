extends "res://tests/branch_grayboxes_smoke.gd"

const Selector = preload("res://level_select.gd")


func _run() -> void:
	if "[validation]" not in OS.get_user_data_dir():
		quit(2)
		return
	Progress.test_record = null
	log_file = FileAccess.open("user://drill_service_bridge.jsonl", FileAccess.WRITE)
	scenario = "drill-practice"
	var drill := room_index("01-4")
	Progress.store(room_index("01-3"), 2, 3)
	var normal_save := FileAccess.get_file_as_bytes(Progress.PATH)
	var selector: Selector = root.get_node("LevelSelect")
	selector._launch(Vector2i(Selector.Entry.BOSS_JOURNEY, drill))
	await scene_changed
	scene = current_scene
	await frames(6)
	check(scene.room_width == 2850 and scene.section_gates.size() == 2
		and not scene.section_gates[0].disabled and not scene.section_gates[1].disabled,
		"the extended practice opens with entrance and victory hatches sealed")
	await walk_to(700)
	check(scene.pilot.position.x < 520 and scene.objective == 0 and scene.prompt.text != "EARLY_DRILL_START",
		"the unopened entrance blocks actual movement without a remote actionable E prompt")
	await walk_to(scene.room["tasks"][0][0].x)
	await interact()
	check(scene.objective == 1 and scene.section_gates[0].disabled, "holding the physical feeder switch arms the drill")
	await walk_to(685)
	for frame in range(130):
		if scene.objective == 2:
			break
		await frames(1)
	check(scene.objective == 2 and scene.boss_health > 0 and not scene.section_gates[1].disabled,
		"entering active combat does not open the victory hatch")
	await restore_key()
	check(scene.objective == 0 and not scene.get_meta("early_chapter")["armed"] and not scene.section_gates[0].disabled,
		"combat R restores the feeder side and seals the hatch")

	await walk_to(scene.room.tasks[0][0].x)
	await interact()
	await walk_to(685)
	await frames(130)
	# Isolate the victory transition. The campaign and combat suites cover shooting the full boss.
	record("fixture", "place the armed drill in a vulnerability window and apply one finishing hit")
	scene.sweep_clock = scene.SWEEP_STOP + .09
	scene.objective = 2
	scene.combat.arena_target = scene._boss_target()
	scene._hit_arena_boss(scene.combat.arena_target.get_center(), 1000)
	await frames(6)
	check(scene.boss_health == 0 and scene.section_gates[0].disabled and scene.section_gates[1].disabled and Progress.post_boss_step() == 2,
		"victory opens the hatch and commits the defeated boss")
	check(await walk_to(2070), "the physical hatch lets the player approach the broken bridge after victory")
	Input.action_press("move_right")
	await frames(23)
	Input.action_release("move_right")
	await frames(45)
	check(scene.boss_health == 0 and scene.pilot.is_on_floor() and scene.pilot.position.distance_to(Vector2(2070, 590)) < 3
		and scene.section_gates[0].disabled, "falling off the bridge recovers at the safe bank without refighting")
	await cross_bridge()
	for frame in range(20):
		if paused:
			break
		await frames(1)
	check(paused and selector.overlay.visible and selector.group_index == selector.boss_group,
		"actual exit E returns to the boss practice list")
	check(FileAccess.get_file_as_bytes(Progress.PATH) == normal_save,
		"practice victory and exit leave the normal save byte-for-byte unchanged")
	selector._return_to_save()
	await scene_changed
	scene = current_scene
	await frames(5)

	scenario = "existing-victory-save"
	Progress.store(drill, 2, 3, 0, 2)
	await reload_scene()
	check(scene.boss_health == 0 and scene.objective == 2 and scene.section_gates[0].disabled and scene.section_gates[1].disabled,
		"a pre-extension victory save restores the defeated drill and open gate")
	await restore_key()
	check(scene.pilot.position.distance_to(Vector2(2070, 590)) < 3 and scene.pilot.is_on_floor()
		and scene.section_gates[0].disabled and scene.section_gates[1].disabled,
		"actual R from a previous victory save restores the launch side of the bridge")
	await finish()


func cross_bridge() -> void:
	var tread: Vector3 = scene.room["one_way_ledges"].back()
	await jump_to((tread.x + tread.y) * .5)
	check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - tread.z) < 4,
		"an actual jump lands on the service bridge tread")
	var control: Vector2 = scene.room["tasks"].back()[0]
	await jump_to(scene.room.gaps[0].y + 30)
	check(scene.pilot.is_on_floor() and scene.pilot.position.y > 580,
		"the second real jump clears the gap onto the far ground bank")
	await walk_to(control.x)
	check(scene.pilot.is_on_floor() and scene._near(control), "the next jump reaches the outer gate feeder")
	await interact()
	check(scene.objective == 3, "the outer gate unlocks through actual held interaction")
	await walk_to(scene.exit_point.x)
	await interact(4)
