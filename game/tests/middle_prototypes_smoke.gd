extends SceneTree

const Journey = preload("res://journey.gd")
const Progress = preload("res://journey_progress.gd")
const Route = preload("res://journey_route.gd")
var scene: Journey
var failures := 0
var checks := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL " + note)
	else:
		print("PASS ", note)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func load_room(id: String) -> void:
	for i in Route.ROOMS.size():
		if Route.ROOMS[i]["id"] == id:
			scene._load_room(i)
			scene.set_physics_process(false)
			await frames(2)
			return
	check(false, "room exists: " + id)


func clear_required() -> void:
	for enemy in scene.combat.enemies.duplicate():
		if enemy["required"]:
			scene.combat._damage_enemy(enemy, enemy["pos"], 999)


func live_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for enemy in scene.combat.enemies:
		ids.append(enemy["id"])
	ids.sort()
	return ids


func settle(at: Vector2) -> void:
	scene.pilot.respawn(at)
	await frames(8)


func jump_to(x: float, sprint := false) -> void:
	if sprint:
		Input.action_press("sprint")
	Input.action_press("move_right")
	Input.action_press("jump")
	for frame in 130:
		if frame == 39:
			Input.action_release("jump")
		if scene.pilot.position.x >= x - 8:
			Input.action_release("move_right")
		await physics_frame
		if frame == 12 and scene.room["id"] == "03-2" and not scene.magnet_boarded:
			scene._tick_interaction(0.0)
			check(not scene.pilot.is_on_floor() and scene.prompt.text == "MAGNET_LAND_FIRST",
				"03-2 actual first-jump air frame requests landing before showing the second marker")
		if frame > 24 and scene.pilot.is_on_floor():
			break
	Input.action_release("move_right")
	Input.action_release("jump")
	Input.action_release("sprint")
	await frames(4)


func checkpoint_case(id: String) -> void:
	await load_room(id)
	scene.weapon = 2
	scene.saved_weapon = 2
	scene.scrap = 12
	scene.saved_scrap = 12
	var step: int = scene.room["midpoint"][0]
	for stage in step:
		clear_required()
		if id == "04-4" and stage == 1:
			scene.message_choice = true
		scene._finish_objective(scene.room["tasks"][stage], false)
	check(scene.middle_snapshot.get("step", -1) == step, id + " saves completed preparation before the next wave")
	var before := live_ids()
	var paid := false
	if scene.machine_kind == &"":
		scene._buy_upgrade(false)
		paid = true
	var balance := scene.scrap
	var restore := InputEventAction.new()
	restore.action = "restore_checkpoint"
	restore.pressed = true
	scene._unhandled_input(restore)
	check(scene.objective == step and scene.pilot.position.distance_to(scene.room["midpoint"][1]) < 1.0,
		id + " R restores the exact objective and real landing")
	check(scene.scrap == balance and scene.weapon == (3 if paid else 2), id + " R retains paid equipment and parts")
	check(live_ids() == before, id + " R rebuilds exactly one copy of the pending enemies")
	for i in scene.section_gates.size():
		var open: bool = step >= scene.room["gates"][i].y and i != scene.room.get("victory_gate", -1)
		check(scene.section_gates[i].disabled == open, id + " restores gate %d" % i)
	if id == "03-3A":
		check(scene.objective > 0 and not scene.alarm_raised and scene.pilot.in_low_gravity() == false,
			"03-3A resumes after the lock, with scanning no longer active and normal gravity")
	if id == "04-2A":
		check(scene.mirror_angles.slice(0, 2) == [1, 2] and scene.stage_platform.powered,
			"04-2A restores both completed mirrors and the bridge supply")
	if id == "04-4":
		check(scene.message_choice and bool(Progress.middle_checkpoint().get("message_choice", false)),
			"04-4 retains the selected colonies message across retry")
	if id in ["03-4", "04-3"]:
		check(scene.boss_health == Journey.BOSS_HEALTH[scene.machine_kind], id + " resets the full boss instead of preserving partial damage")
		if id == "03-4":
			check(scene.twin_arm_health == [Journey.TWIN_ARM_HEALTH, Journey.TWIN_ARM_HEALTH], "03-4 restores both arms")
	scene.health = 0
	scene._physics_process(.016)
	await frames(3)
	scene.set_physics_process(false)
	check(scene.health == Journey.MAX_HP and scene.objective == step and live_ids() == before,
		id + " actual death recovery restores the same encounter and objective")
	# Simulate a fresh scene read from the stored ConfigFile rather than passing the snapshot directly.
	var record := Progress.test_record
	scene.queue_free()
	await process_frame
	Progress.test_record = record
	change_scene_to_file("res://journey.tscn")
	await scene_changed
	scene = current_scene
	scene.set_physics_process(false)
	check(scene.room["id"] == id and scene.objective == step and live_ids() == before,
		id + " fresh scene rebuilds the saved objective and enemy IDs")


func run() -> void:
	Progress.test_record = ConfigFile.new()
	change_scene_to_file("res://journey.tscn")
	await scene_changed
	scene = current_scene
	scene.set_physics_process(false)
	for id in ["03-3A", "03-4", "04-1", "04-2A", "04-3", "04-4"]:
		await checkpoint_case(id)
	await load_room("03-2")
	scene._finish_objective(scene.room["tasks"][0], false)
	await frames(40)
	await settle(Vector2(478, Journey.FLOOR))
	scene._tick_interaction(0.0)
	check(scene.prompt.text == "MAGNET_FIRST_HOLD" and not scene.magnet_boarded, "03-2 initially requests a held first jump onto the real cargo deck")
	await jump_to(831, true)
	scene._tick_interaction(0.0)
	check(scene.pilot.is_on_floor() and scene.magnet_boarded and scene.prompt.text == "MAGNET_NEXT_JUMP",
		"03-2 actual first landing switches the prompt to the far bank")
	await jump_to(1210, true)
	check(scene.pilot.is_on_floor() and scene.pilot.position.x > Journey.MAGNET_GAP.y,
		"03-2 completes the second jump with unchanged movement")
	await load_room("04-1")
	scene._finish_objective(scene.room["tasks"][0], false)
	await settle(Vector2(600, 590))
	for target in [724.0, 900.0, 1090.0]:
		await jump_to(target)
		check(scene.pilot.is_on_floor() and absf(scene.pilot.position.x - target) < 20.0,
			"04-1 real maintenance stair landing at %d" % target)
	check(scene.pilot.position.y <= 483, "04-1 maintenance steps reach the original high relay")
	for step in range(1, 3):
		clear_required()
		scene._finish_objective(scene.room["tasks"][step], false)
	clear_required()
	var low_turret: Dictionary = scene.combat.crossfire_turrets[Vector2(2055, 571)]
	var stair: Vector3 = scene.room["one_way_ledges"][2]
	await settle(Vector2(stair.x + 60, stair.z - 1))
	check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - stair.z) < 1.0,
		"04-1 right stair supports a standing shot")
	Input.action_press("move_left")
	await frames(2)
	Input.action_release("move_left")
	scene.combat.loadout = 0
	Input.action_press("fire")
	for frame in 85:
		scene.combat.tick(1.0 / 60.0, -1, 1)
		await physics_frame
	Input.action_release("fire")
	check(low_turret["hp"] <= 0, "04-1 default pulse can defeat the low turret from the right stair")
	for target in [2275.0, 2415.0]:
		await jump_to(target)
		check(scene.pilot.is_on_floor() and absf(scene.pilot.position.x - target) < 20.0,
			"04-1 real rooftop stair landing at %d" % target)
	check(scene.pilot.position.y <= 483, "04-1 right stairs reach the original rooftop terminal")
	await load_room("04-4")
	for step in 3:
		clear_required()
		scene._finish_objective(scene.room["tasks"][step], false)
	check(scene.combat.required_enemies() == 0, "04-4 antenna activation no longer deploys another compulsory wave over the reply")
	check(not scene.field_hazards.any(func(hazard: Array) -> bool: return hazard[0].has_point(Vector2(2425, 570))),
		"04-4 the final reply terminal is clear of its former floor arc")
	print("MIDDLE PROTOTYPES: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)
