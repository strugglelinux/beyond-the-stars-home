extends "res://tests/branch_grayboxes_smoke.gd"

var bank_parts := 3
var bank_tool := 2

func _run() -> void:
	if "[validation]" not in str(ProjectSettings.get_setting("application/config/name")):
		quit(2)
		return
	Progress.test_record = null
	log_file = FileAccess.open("user://cargo_crossing.jsonl", FileAccess.WRITE)
	if "--resume-cargo" in OS.get_cmdline_user_args():
		var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://cargo_preparation.json"))
		bank_parts = int(expected.parts)
		bank_tool = int(expected.tool)
		var file := FileAccess.open(Progress.PATH, FileAccess.WRITE)
		file.store_string(FileAccess.get_file_as_string("user://cargo_preparation.cfg"))
		file.close()
		await reload_scene()
		check_preparation("new process")
		finish()
		return
	scenario = "cargo-entry"
	Progress.store(room_index("01-2"), 2, 3)
	record("fixture", "room entrance S2/3parts; no damage protection, enemy removal, objective injection or teleport")
	await reload_scene()
	await walk_to(scene.room.tasks[0][0].x)
	await interact(60)
	if not check(scene.objective == 1 and scene.middle_snapshot.get("step", -1) == 1,
		"actual uninterrupted power-control E saves cargo preparation without pre-clearing enemies"):
		finish()
		return
	bank_parts = scene.scrap
	bank_tool = scene.weapon
	write_preparation()
	await restore_key()
	check_preparation("R")
	await probe_direct_jump()
	await short_jump_failure()
	check_preparation("actual short-jump fall")
	var route_pilot = scene.pilot.get_instance_id()
	await board_cargo()
	var treads: Array = scene.room.get("cargo_treads", [])
	check(treads.size() == 2, "the route contains two fixed intermediate cargo treads")
	for i in range(treads.size()):
		var tread: Vector3 = treads[i]
		Input.action_press("fire")
		await jump_to((tread.x + tread.y) * .5)
		Input.action_release("fire")
		check(scene.pilot.is_on_floor() and scene.pilot.position.x >= tread.x
			and scene.pilot.position.x <= tread.y and absf(scene.pilot.position.y - tread.z) < 4,
			"actual jump lands on fixed cargo tread %d" % i)
		record("landing", {"tread": i, "position": scene.pilot.position, "health": scene.health})
	var goal: Vector2 = scene.room.tasks.back()[0]
	Input.action_press("fire")
	await jump_to(goal.x)
	Input.action_release("fire")
	check(scene.pilot.is_on_floor() and scene._near(goal) and scene.pilot.position.x > scene.room.gaps[0].y,
		"actual final jump reaches the high control on the far bank")
	check(scene.pilot.get_instance_id() == route_pilot and scene.health > 0,
		"the unprotected three-platform input route survives without an automatic retry")
	await interact(100)
	check(scene.objective == scene.room.tasks.size(), "actual far control E completes the cargo route")
	await walk_to(scene.exit_point.x, true)
	for i in range(80):
		if scene.pilot.is_on_floor():
			break
		await frames(1)
	record("before_exit", state())
	await interact(4)
	check(scene.room.id == "01-3" and Progress.checkpoint() == room_index("01-3"),
		"actual exit E reaches the next playable mine")
	finish()

func write_preparation() -> void:
	var file := FileAccess.open("user://cargo_preparation.cfg", FileAccess.WRITE)
	file.store_string(FileAccess.get_file_as_string(Progress.PATH))
	file.close()
	file = FileAccess.open("user://cargo_preparation.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"parts": bank_parts, "tool": bank_tool}))
	file.close()

func check_preparation(context: String) -> void:
	var point: Vector2 = scene.room.midpoint[1]
	check(scene.room.id == "01-2" and scene.objective == 1 and scene.pilot.is_on_floor()
		and scene.pilot.position.distance_to(point) < 15,
		context + " restores the near-bank landing with power already connected")
	check(not scene._jet_rect().intersects(scene.pilot.hurt_box()),
		context + " restores outside the original flame-column collision")
	check(scene.stage_platform.powered and scene.stage_platform.cache_released == scene.middle_snapshot.get("platform_cache", false),
		context + " restores the moving cargo and saved cache state")
	check(scene.weapon == bank_tool and scene.scrap == bank_parts
		and Progress.middle_checkpoint().get("step", -1) == 1,
		context + " preserves saved equipment, resources and disk stage")

func probe_direct_jump() -> void:
	scenario = "cargo-direct-jump"
	var gap: Vector2 = scene.room.gaps[0]
	check(gap.y - gap.x > 600, "the whole pit exceeds a normal single-jump span")
	await approach_takeoff()
	var original = scene.pilot.get_instance_id()
	var far_landing := false
	var was_airborne := false
	var farthest_x: float = scene.pilot.position.x
	Input.action_press("move_right")
	Input.action_press("sprint")
	Input.action_press("jump")
	for i in range(220):
		if i == 45:
			Input.action_release("jump")
		await frames(1)
		if scene.pilot.get_instance_id() != original:
			break
		was_airborne = was_airborne or not scene.pilot.is_on_floor()
		farthest_x = maxf(farthest_x, scene.pilot.position.x)
		if i > 20 and scene.pilot.is_on_floor():
			far_landing = scene.pilot.position.x >= gap.y
			break
	release_keys()
	record("direct_jump_end", {"position": scene.pilot.position, "far_landing": far_landing})
	check(was_airborne and farthest_x > gap.x + 200 and not far_landing,
		"an actual full sprint jump enters the pit but cannot skip it entirely")
	await restore_key()
	check_preparation("direct-jump R")

func short_jump_failure() -> void:
	scenario = "cargo-short-jump"
	await approach_takeoff()
	var original = scene.pilot.get_instance_id()
	var saw_void := false
	Input.action_press("move_right")
	Input.action_press("jump")
	await frames(3)
	Input.action_release("jump")
	for i in range(210):
		if scene.pilot.get_instance_id() != original:
			break
		saw_void = saw_void or (scene.pilot.position.y > 730 and scene.health > 0)
		await frames(1)
	release_keys()
	await frames(6)
	check(saw_void and scene.pilot.get_instance_id() != original,
		"actual short takeoff falls into the pit and invokes normal recovery")

func board_cargo() -> void:
	scenario = "cargo-three-platform-route"
	await approach_takeoff()
	Input.action_press("jump")
	for i in range(150):
		var ferry = scene.stage_platform
		var dx: float = ferry.position.x - scene.pilot.position.x
		if dx > 8:
			Input.action_press("move_right")
		else:
			Input.action_release("move_right")
		if dx < -8:
			Input.action_press("move_left")
		else:
			Input.action_release("move_left")
		if i == 8:
			Input.action_press("fire")
		if i == 32:
			Input.action_release("fire")
		if i == 40:
			Input.action_release("jump")
		await frames(1)
		if i > 25 and scene.pilot.is_on_floor() and absf(scene.pilot.position.y - ferry.position.y) < 5:
			break
	release_keys()
	await frames(3)
	check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - scene.stage_platform.position.y) < 5,
		"actual tracked jump boards the moving cargo deck")
	record("cargo_boarded", {"position": scene.pilot.position, "platform": scene.stage_platform.position, "health": scene.health})

func approach_takeoff() -> void:
	# Use the existing flame cycle and real fire; neither hazards nor damage are disabled.
	Input.action_press("prone")
	Input.action_press("fire")
	for i in range(360):
		await frames(1)
		var phase: float = scene._sector()
		if i > 40 and phase > scene.JET_STOP + .10 and phase < 3.4:
			break
	release_keys()
	await walk_to(scene.room.gaps[0].x - 14, true)
	record("takeoff_approach", {"position": scene.pilot.position, "health": scene.health,
		"flame_live": scene._jet_live(scene._sector()), "phase": scene._sector()})
