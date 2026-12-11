extends "res://tests/branch_grayboxes_smoke.gd"

var bank_parts := 3
var bank_tool := 2
var bank_slot := 0

func _run() -> void:
	if "[validation]" not in str(ProjectSettings.get_setting("application/config/name")):
		quit(2)
		return
	Progress.test_record = null
	log_file = FileAccess.open("user://mine_rescue.jsonl", FileAccess.WRITE)
	if "--resume-mine" in OS.get_cmdline_user_args():
		await restore_preparation_file()
		check_preparation("new process")
		await finish()
		return
	scenario = "mine-entry"
	Progress.store(room_index("01-3"), 2, 3)
	record("fixture", "room entrance S2/3parts; no damage protection, enemy removal or objective injection")
	await reload_scene()
	check(scene.room_width == 2620 and scene.room.get("exit_lift", false)
		and not is_instance_valid(scene.stage_platform),
		"the mine has one exit lift and no cycling in-room traversal vehicle")
	# Probe the actual exit button before doing objectives, then return with real R.
	scene.pilot.respawn(scene.exit_point)
	record("fixture", "place the player at the locked exit for an early-use probe")
	await frames(6)
	await interact(4)
	check(scene.room.id == "01-3" and scene.objective == 0
		and Progress.checkpoint() == room_index("01-3") and not scene.moving_room,
		"actual early exit E cannot leave or commit the next room")
	await restore_key()
	check(scene.objective == 0 and scene.pilot.position.distance_to(Vector2(150, 590)) < 15,
		"actual entry R restores the starting ground")
	var hidden_miners: Array = scene.get_meta("early_chapter").miners
	check(hidden_miners.size() == 3 and hidden_miners.all(func(miner): return not miner.visible),
		"the three miners start behind the closed rescue-side room")
	await walk_to(440, true)
	var ledges: Array = scene.room.get("one_way_ledges", [Vector3(492, 585, 544)])
	var first: Vector3 = ledges[0]
	await jump_to((first.x + first.y) * .5)
	check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - first.z) < 4,
		"actual first jump lands on the fixed approach tread")
	var control: Vector2 = scene.room.tasks[0][0]
	await jump_to(control.x)
	check(scene._near(control) and scene.pilot.is_on_floor(),
		"actual next jump reaches the upper power control")
	await interact(100)
	check(scene.objective == 1 and scene.middle_snapshot.get("step", -1) == 1,
		"actual control E saves the preparation stage on safe ground")
	var miners: Array = scene.get_meta("early_chapter").miners
	var before: Vector2 = miners[0].position
	await frames(12)
	check(miners.size() == 3 and miners.all(func(miner): return miner.visible)
		and miners[0].position.x > before.x and is_equal_approx(miners[0].position.y, before.y),
		"opening the side room reveals three miners moving horizontally on the ground")
	bank_parts = scene.scrap
	bank_tool = scene.weapon
	bank_slot = scene.loadout
	write_preparation_file()
	await restore_key()
	check_preparation("R")
	scene.health = 0
	record("fixture", "health0 tests normal death recovery without damage protection")
	await frames(6)
	check_preparation("death")
	await probe_collapse_pit()
	check_preparation("actual collapse-pit fall")
	await complete_route("ground")
	await restore_preparation_file()
	check_preparation("saved preparation scene reload")
	await complete_route("upper")
	await finish()

func check_preparation(context: String) -> void:
	var landing: Vector2 = scene.room.get("midpoint", [1, scene.room.tasks[0][0]])[1]
	check(scene.room.id == "01-3" and scene.objective == 1 and scene.pilot.is_on_floor()
		and scene.pilot.position.distance_to(landing) < 15,
		context + " restores the safe upper control checkpoint")
	check(scene.weapon == bank_tool and scene.scrap == bank_parts and scene.loadout == bank_slot,
		context + " preserves saved equipment and resources")
	check(Progress.middle_checkpoint().get("step", -1) == 1,
		context + " retains the actual disk preparation snapshot")
	var miners: Array = scene.get_meta("early_chapter").miners
	check(miners.size() == 3 and miners.all(func(miner): return miner.visible),
		context + " restores exactly three visible rescued miners")

func write_preparation_file() -> void:
	var file := FileAccess.open("user://mine_preparation.cfg", FileAccess.WRITE)
	file.store_string(FileAccess.get_file_as_string(Progress.PATH))
	file.close()
	file = FileAccess.open("user://mine_preparation.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"parts": bank_parts, "tool": bank_tool, "slot": bank_slot}))
	file.close()

func restore_preparation_file() -> void:
	var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://mine_preparation.json"))
	bank_parts = int(expected.parts)
	bank_tool = int(expected.tool)
	bank_slot = int(expected.slot)
	var file := FileAccess.open(Progress.PATH, FileAccess.WRITE)
	file.store_string(FileAccess.get_file_as_string("user://mine_preparation.cfg"))
	file.close()
	await reload_scene()

func complete_route(route_name: String) -> void:
	scenario = "mine-" + route_name
	var preparation := FileAccess.get_file_as_string(Progress.PATH)
	var route_pilot = scene.pilot.get_instance_id()
	var upper: Vector3 = scene.room.one_way_ledges[1]
	var bonus = scene.combat.supplies.filter(func(item):
		return (item.kind == scene.combat.Supply.CHARGE and item.origin.x >= upper.x
			and item.origin.x <= upper.y and item.origin.y < upper.z))
	check(bonus.size() == 1, "the optional upper-route overload pickup exists: " + route_name)
	if route_name == "upper":
		var ledges: Array = scene.room.get("one_way_ledges", [])
		check(ledges.size() >= 3, "the early optional upper route retains its two actual landing treads")
		for i in range(1, 3):
			var tread: Vector3 = ledges[i]
			Input.action_press("fire")
			await jump_to((tread.x + tread.y) * .5)
			Input.action_release("fire")
			check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - tread.z) < 4,
				"actual upper-route jump lands on tread %d" % i)
			if i == 1:
				check(bonus[0] not in scene.combat.supplies and scene.combat.charge_shots > 0,
					"the actual upper route collects the optional overload pickup")
	else:
		await walk_to(1120, true)
	await cross_extension(route_name)
	var gate_control: Vector2 = scene.room.tasks[1][0]
	await walk_to(gate_control.x, true)
	for i in range(90):
		if scene.pilot.is_on_floor():
			break
		await frames(1)
	check(scene.pilot.get_instance_id() == route_pilot and scene.health > 0,
		"the unprotected " + route_name + " input sample survives without an automatic retry")
	if route_name == "ground":
		check(bonus[0] in scene.combat.supplies,
			"the ground route reaches the exit control without collecting the upper-route bonus")
	check(scene.objective == 2 and scene._near(gate_control),
		"continuous " + route_name + " movement reaches the evacuation control without waiting for a lift")
	check(FileAccess.get_file_as_string(Progress.PATH) == preparation,
		"route traversal does not duplicate or overwrite the preparation reward snapshot")
	check(scene.objective == 2 and scene.pilot.is_on_floor(),
		"grounded approach automatically completes rescue without holding E: " + route_name)
	await walk_to(scene.exit_point.x, true)
	check(scene._near(scene.exit_point, 54) and scene.pilot.is_on_floor(),
		"actual movement enters the final lift on the ground: " + route_name)
	var departure_parts: int = scene.scrap
	var departure_tool: int = scene.weapon
	var departure_slot: int = scene.loadout
	var door_start: float = scene.door.position.y
	var pilot_start: float = scene.pilot.position.y
	await interact(4)
	check(scene.room.id == "01-3" and scene.moving_room
		and Progress.checkpoint() == room_index("01-4"),
		"exit E commits the next room before the visible lift transition: " + route_name)
	var committed_parts := Progress.scrap_count()
	check(committed_parts >= departure_parts,
		"departure commit banks collected and recovered loose parts: " + route_name)
	record("departure_commit", {"before_parts": departure_parts, "committed_parts": committed_parts})
	await restore_key()
	check(scene.room.id == "01-3" and scene.moving_room
		and Progress.checkpoint() == room_index("01-4"),
		"R cannot interrupt or roll back the committed lift transition: " + route_name)
	await frames(20)
	check(scene.room.id == "01-3" and scene.door.position.y > door_start + 10
		and scene.pilot.position.y > pilot_start + 10,
		"the real door and player visibly travel down together: " + route_name)
	for i in range(120):
		if scene.room.id != "01-3":
			break
		await frames(1)
	check(scene.room.id == "01-4" and not scene.moving_room
		and Progress.checkpoint() == room_index("01-4"),
		"the short final lift reaches the next playable room once: " + route_name)
	check(scene.scrap == committed_parts and scene.weapon == departure_tool and scene.loadout == departure_slot
		and Progress.scrap_count() == committed_parts,
		"cross-room arrival preserves the actual departure equipment and collected parts: " + route_name)

func approach_extension() -> void:
	await walk_to(1240, true)
	var vents = scene.field_hazards.filter(func(hazard):
		return hazard[1] == &"ceiling_flame" and hazard[0].position.x < scene.room.gaps[0].x)
	if not vents.is_empty():
		Input.action_press("prone")
		Input.action_press("fire")
		for i in range(360):
			await frames(1)
			var phase: float = fposmod(scene.clock + float(vents[0][2]), scene.FIELD_PERIOD)
			if phase > scene.FIELD_END + .10 and phase < 3.5:
				break
		release_keys()
	await walk_to(scene.room.gaps[0].x - 100, true)
	record("extension_approach", {"position": scene.pilot.position, "health": scene.health})

func probe_collapse_pit() -> void:
	scenario = "mine-collapse-fall"
	await approach_extension()
	var original = scene.pilot.get_instance_id()
	var saw_void := false
	Input.action_press("prone")
	Input.action_press("move_right")
	Input.action_press("fire")
	for i in range(300):
		if scene.pilot.get_instance_id() != original:
			break
		saw_void = saw_void or (scene.pilot.position.y > 730 and scene.health > 0)
		await frames(1)
	release_keys()
	await frames(6)
	check(saw_void and scene.pilot.get_instance_id() != original,
		"actual crawl off the collapse edge falls into the pit and restores preparation")

func cross_extension(route_name: String) -> void:
	await approach_extension()
	var ledges: Array = scene.room.one_way_ledges
	check(ledges.size() >= 7, "the extension has distinct high and low landing geometry")
	if route_name == "upper":
		for i in [3, 4, 5]:
			var tread: Vector3 = ledges[i]
			Input.action_press("fire")
			await jump_to((tread.x + tread.y) * .5)
			Input.action_release("fire")
			check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - tread.z) < 4
				and scene.pilot.position.x >= tread.x and scene.pilot.position.x <= tread.y,
				"actual extended high-route jump lands on tread %d" % i)
			record("extension_landing", {"route": route_name, "tread": i,
				"position": scene.pilot.position, "health": scene.health})
	else:
		var low: Vector3 = ledges[6]
		Input.action_press("fire")
		await short_jump_to((low.x + low.y) * .5)
		Input.action_release("fire")
		check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - low.z) < 4
			and scene.pilot.position.x >= low.x and scene.pilot.position.x <= low.y,
			"actual short jump uses the low tread rather than landing on the high route")
		record("extension_landing", {"route": route_name, "tread": 6,
			"position": scene.pilot.position, "health": scene.health})
		var landing: Vector3 = ledges[5]
		Input.action_press("fire")
		await jump_to((landing.x + landing.y) * .5)
		Input.action_release("fire")
		check(scene.pilot.is_on_floor() and scene.pilot.position.x > scene.room.gaps[0].y,
			"actual low-route follow-up jump exits the collapse pit to the right")

func short_jump_to(x: float) -> void:
	var action := "move_right" if x > scene.pilot.position.x else "move_left"
	Input.action_press(action)
	Input.action_press("jump")
	for i in range(160):
		if i == 5:
			Input.action_release("jump")
		if absf(scene.pilot.position.x - x) < 10:
			Input.action_release(action)
		await frames(1)
		if i > 16 and scene.pilot.is_on_floor():
			break
	Input.action_release(action)
	Input.action_release("jump")
	await frames(5)
