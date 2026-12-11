extends SceneTree

const Journey = preload("res://journey.gd")
const Route = preload("res://journey_route.gd")
const Progress = preload("res://journey_progress.gd")

var journey: Journey
var traveling := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if not ProjectSettings.get_setting("application/config/name").ends_with(" [validation]"):
		push_error("Use a project copy with a validation-only save directory.")
		quit(1)
		return
	Progress.clear()
	DirAccess.remove_absolute("user://dock9.json")
	change_scene_to_file("res://dock.tscn")
	await scene_changed
	var dock := current_scene
	var jump_profile := await held_jump(dock.player)
	check(absf(jump_profile.x - 237.0) < 4.0 and absf(jump_profile.y - 90.0) < 4.0,
		"Dock Nine uses the gantry's full-height jump and hang time")
	dock.weapon = 2
	dock.scrap = 3
	dock._show_completion()
	var arrival_jump := await held_jump(dock.arrival.pilot)
	check(arrival_jump.distance_to(jump_profile) < 2.0, "the Foundry landing uses the same jump as Dock Nine")
	dock.arrival.pilot.respawn(Vector2(1015, 518))
	await frames(8)
	await interact(4)
	check(dock.arrival.terminal_read and Progress.checkpoint() == -1, "the landing terminal explains how to enter the station")
	Input.action_press("interact")
	await scene_changed
	Input.action_release("interact")
	journey = current_scene
	physics_frame.connect(_keep_route_test_alive)
	check(journey.weapon == 2 and journey.scrap == 3 and Progress.checkpoint() == 0,
		"entering the station starts a journey and carries equipment forward")
	await test_floor_flame()
	await frames(6)
	await walk_to(journey.exit_point.x)
	await interact(4)
	check(journey.index == 0 and journey.objective == 0, "the exit stays locked until objectives are complete")
	journey.pilot.respawn(Journey.START)
	await frames(6)

	for room_index in range(Route.ROOMS.size() - 1):
		var room: Dictionary = Route.ROOMS[room_index]
		var boss_room: bool = Route.MACHINES.has(room["id"])
		var victory_position := Vector2.ZERO
		traveling = false
		var room_jump := await held_jump(journey.pilot)
		check(room_jump.distance_to(jump_profile) < 2.0, "%s uses the same jump and hang time" % room["id"])
		if room["id"] == "02-2":
			await test_floor_flame()
		if room["id"] == "04-1":
			await test_live_electrodes()
		if room["id"] == "02-3":
			await test_refinery_jets()
			await test_low_deck()
		traveling = true
		if room["id"] == "06-3A" and journey.weapon < 3:
			await walk_to(Journey.ROUTE_BENCH.x)
			await interact(3)
			journey.pulse_bench.confirm.pressed.emit()
			check(journey.weapon == 3, "the power gallery bench can buy the final upgrade")
		if journey.boss_health > 0:
			await fight_boss()
			var final_step: int = room["tasks"].size() - 1
			check(Progress.checkpoint() == room_index and Progress.post_boss_step() == final_step,
				"%s saves after victory" % room["id"])
			var victory_scrap := journey.scrap
			journey._recover()
			await frames(6)
			check(journey.boss_health == 0 and journey.post_boss_step >= 0 and journey.scrap == victory_scrap,
				"%s retry retains the defeated boss and banked salvage" % room["id"])
			check(journey._victory_pending() and journey.prompt.text == "BOSS_VICTORY_NEXT",
				"%s advertises an explicit in-place victory exit" % room["id"])
			if room["id"] == "02-4":
				# A previous version could save the completed room's walking section.
				Progress.store(room_index, journey.weapon, journey.scrap, journey.loadout, final_step,
					journey.tuned_modules, {"step": room["tasks"].size(), "extension": true}, journey.operations)
				change_scene_to_file(Progress.SCENE)
				await scene_changed
				journey = current_scene
				await frames(5)
				check(journey.room["id"] == room["id"] and journey.boss_health == 0
					and journey.post_boss_step >= 0 and journey.scrap == victory_scrap
					and journey.pilot.is_on_floor() and not journey._in_arena(),
					"an old post-boss walking save restores a safe victory state without replaying the boss")
			victory_position = journey.pilot.position
			await frames(4)
			check(journey.pilot.position.distance_to(victory_position) < 3,
				"%s victory waits in place for an explicit exit input" % room["id"])
		var task_limit: int = journey.objective if boss_room else room["tasks"].size()
		for step in range(journey.objective, task_limit):
			var task: Array = room["tasks"][step]
			if room["id"] == "02-1A" and step == 3:
				await cross_lower_route(room["tide_low_decks"])
			if room["id"] == "04-2" and step == 3:
				await walk_to(room["midpoint"][1].x + 24.0)
				await frames(35)
			if journey.combat.required_enemies() > 0 and not journey._pump_cut_available():
				if room.has("width"):
					await clear_expanded_defenders()
				else:
					await clear_defenders()
			if room["id"] == "04-2" and step == 3:
				await walk_to(room["optical_switch"].x)
				await interact(3)
				check(journey.optical_suppression, "the archive splitter opens the safe lower route")
				var opening: Vector2 = room["gaps"][0]
				await cross_lower_route(room["one_way_ledges"].filter(
					func(tread: Vector3) -> bool: return tread.x < opening.y and tread.y > opening.x))
			if room["id"] == "03-2" and journey.objective == 1:
				await walk_to(478)
				await jump_to(831, true)
				check(journey.pilot.position.y < Journey.FLOOR - 20, "the magnetic platform catches the first jump")
				await jump_to(1210, true)
			if room["id"] == "E-00" and journey.objective == 2:
				await reach(Vector2(1900, Journey.FLOOR), false)
				if not journey.port_signal_cut:
					if journey.pilot.position.y < Journey.FLOOR - 60.0:
						Input.action_press("aim_down")
					Input.action_press("fire")
					await frames(38)
					Input.action_release("fire")
					Input.action_release("aim_down")
				check(journey.port_signal_cut, "the quarantine signal lock can be shot from the crossing")
				await clear_expanded_defenders()
			var before := journey.objective
			var target: Vector2 = room["alternate"][0] if room["id"] == "06-1" and before == 1 else task[0]
			await reach(target, "gap" in room["flags"])
			if room["id"] == "05-3A" and before == 2 and journey.stage_platform.stalled:
				journey.pilot.portrait.flip_h = true
				Input.action_press("fire")
				for frame in range(160):
					if not journey.stage_platform.stalled:
						break
					await physics_frame
				Input.action_release("fire")
				check(not journey.stage_platform.stalled, "flanking the crawler restarts the heater")
			if room["id"] == "03-1A" and before == 3:
				check(Progress.middle_checkpoint().get("far_bank", false), "crossing the safe landing records the far bank")
				var bank := Progress.scrap_count()
				change_scene_to_file(Progress.SCENE)
				await scene_changed
				journey = current_scene
				await frames(5)
				check(journey.objective == 3 and journey.scrap == bank and journey.stage_platform.powered
					and absf(journey.pilot.position.x - room["salvage_landing"].x) < 2.0,
					"relaunch restores the far bank, active basket and banked scrap")
				await reach(target, false)
			check(journey._near(target), "%s objective is reachable" % room["name"])
			if room["id"] == "03-3" and before == 0:
				check(journey.alarm_raised, "walking through the scanner summons a patrol without locking the route")
			if room["id"] == "04-4" and before == 1:
				Input.action_press("fire")
				await frames(2)
				Input.action_release("fire")
			if before in room.get("auto_tasks", []):
				for frame in range(90):
					if journey.objective > before:
						break
					await physics_frame
				check(journey.objective > before, "%s advances automatically on a safe landing" % room["id"])
			elif journey._has("mirrors") and before < journey.mirror_steps.size():
				for rotation in journey.mirror_steps[before]:
					await interact(3)
					if rotation + 1 < journey.mirror_steps[before]:
						check(journey.objective == before, "a mirror rejects the wrong angle")
				if room["id"] == "04-2A" and before == 2:
					check(journey.mirror_angles.size() == 3 and journey.mirror_angles[2] == 1,
						"the cold vault routes the beam through all three mirrors")
			else:
				if room.has("evacuation") and before == journey._escort_step():
					for frame in range(420):
						if journey._evacuated() == journey.evacuees.size():
							break
						await physics_frame
					check(journey._evacuated() == room["evacuation"][1], "all marked evacuation groups reach the ship")
				Input.action_press("interact")
				for frame in range(390):
					await physics_frame
					if journey.objective > before:
						break
				Input.action_release("interact")
				await frames(4)
			check(journey.objective > before, "%s objective advances through interaction" % room["name"])
			var gates: Array = room.get("gates", [])
			for gate_index in gates.size():
				check(journey.section_gates[gate_index].disabled == (journey.objective >= gates[gate_index].y),
					"%s opens each bulkhead only when its control is complete" % room["id"])
			if room["id"] == "04-4" and before == 1:
				check(journey.radio_key == "JOURNEY_EARTH_REPLY_B", "the alternate message changes Earth's reply")
			if room["id"] == "06-1" and before == 1:
				check(journey.radio_key == room["alternate"][3], "the upper route advances the same chapter")
		if boss_room:
			check(journey.pilot.position.distance_to(victory_position) < 3,
				"%s can leave without walking to the old terminal or crossing its former tail" % room["id"])
		else:
			await reach(journey.exit_point, "gap" in room["flags"])
		for frame in range(60):
			if journey.pilot.is_on_floor():
				break
			await physics_frame
		if room["id"] == "05-3":
			for frame in range(240):
				if journey._evacuated() == 4:
					break
				await physics_frame
			check(journey._evacuated() == 4, "all four groups must reach the boarding gate")
		await interact(4)
		if journey.flying:
			check(journey.flight.arrival_chapter == Route.ROOMS[room_index + 1]["chapter"]
				and journey.flight.engines.stream == Journey.Departure.ENGINE_EFFECTS,
				"the chapter flight shares Dock Nine's engine effects and targets the next destination")
			if room["id"] == "06-5":
				check(not journey.sound.music.playing,
					"background music stops as the fleet leaves for Earth")
			if room["id"] == "01-4":
				for frame in range(1390):
					if not journey.flying:
						break
					await physics_frame
				check(not journey.flying, "the first trip plays to completion")
			else:
				await frames(27)
				journey.flight.skip_button.pressed.emit()
		elif room.has("exit_lift"):
			for frame in range(90):
				if not journey.moving_room:
					break
				await physics_frame
		await frames(7)
		check(Progress.checkpoint() == room_index + 1, "checkpoint stores the next room")
		if room["id"] == "03-1A":
			check(Progress.middle_checkpoint().is_empty(), "the midpoint never leaks into the next area")
		if room["id"] == "02-4":
			check(Progress.post_boss_step() == -1, "advancing clears the previous boss victory snapshot")
		if room_index + 1 < Route.ROOMS.size():
			check(journey.index == room_index + 1, "the next room loads")
		if room["id"] == "02-4":
			change_scene_to_file("res://prologue.tscn")
			await scene_changed
			current_scene.skip_button.pressed.emit()
			await scene_changed
			journey = current_scene
			await frames(6)
			check(journey.room["id"] == "03-1" and journey.objective == 0, "relaunching resumes in the next chapter")

	var epilogue := journey.epilogue
	check(is_instance_valid(epilogue) and not is_instance_valid(journey.pilot) and not epilogue.finished,
		"reaching Earth starts the cinematic without gameplay controls")
	check(Progress.checkpoint() == Route.ROOMS.size() - 1, "the epilogue checkpoint is kept until the animation finishes")
	var silent := true
	for frame in range(4600):
		silent = silent and not journey.sound.music.playing
		if epilogue.finished:
			break
		await process_frame
	check(silent and epilogue.shot == 5 and epilogue.finished, "the full six-shot epilogue plays without background music")
	check(journey.finished and Progress.checkpoint() == Route.ROOMS.size(), "the epilogue saves the completed journey")
	Progress.clear()
	quit()


func _keep_route_test_alive() -> void:
	# The combat suite tests actual damage and dodges. The campaign suite exercises every route and exit.
	if traveling and is_instance_valid(journey):
		journey.protection = .8


func clear_defenders() -> void:
	await walk_to(560)
	Input.action_press("fire")
	for frame in range(720 if journey.room["id"] == "02-1" else 360):
		if journey.combat.required_enemies() == 0 or journey.objective == 0:
			break
		await physics_frame
	Input.action_release("fire")
	check(journey.combat.required_enemies() == 0 and journey.objective > 0, "defeating marked defenders releases the objective")


func clear_expanded_defenders() -> void:
	var step := journey.objective
	for attempt in range(8):
		check(journey.objective == step, "the player stays in the active defense encounter")
		var defenders := journey.combat.enemies.filter(func(enemy: Dictionary) -> bool: return enemy["required"])
		if defenders.is_empty():
			return
		if journey.room["id"] == "02-1" and step == 2 and journey.pilot.position.x < journey.floor_gaps[0].x:
			await reach(Vector2(1810, Journey.FLOOR), false)
		if journey.room["id"] == "05-2" and step == 3 and journey.pilot.position.x < journey.floor_gaps[1].x:
			await reach(Vector2(2210, Journey.FLOOR), false)
		var target: Vector2 = defenders[0]["pos"]
		var firing_distance := 565.0 if journey.room["id"] == "06-3A" else 270.0
		var approach := maxf(journey.pilot.position.x, target.x - firing_distance)
		for opening: Vector2 in journey.room.get("gaps", []):
			if approach > opening.x - 55.0 and approach < opening.y + 45.0:
				approach = opening.x - 60.0 if journey.pilot.position.x < opening.x else opening.y + 50.0
		if journey.room["id"] == "05-2" and step == 2:
			await reach(Vector2(1840, Journey.FLOOR), false)
		else:
			await reach(Vector2(approach, Journey.FLOOR), false)
		journey.pilot.portrait.flip_h = journey.pilot.position.x > target.x
		if not (journey.room["id"] == "04-1" and step == 3):
			Input.action_press("prone")
		Input.action_press("fire")
		for frame in range(300):
			if journey.combat.required_enemies() < defenders.size():
				break
			await physics_frame
		Input.action_release("fire")
		Input.action_release("prone")
		await frames(6)
	check(journey.combat.required_enemies() == 0, "defeating the expanded area's defense wave releases the next control")


func fight_boss() -> void:
	if journey.room.get("manual_start", false):
		await reach(journey.room["tasks"][0][0], false)
		await interact(52)
		check(journey.objective == 1, "holding E cuts the feeder and starts the drill")
	await walk_to(780)
	var task: int = journey.room["tasks"].size() - 1
	Input.action_press("fire")
	for frame in range(4200):
		if journey.boss_health == 0:
			break
		# Keep the route test focused on landing shots and unlocking the exit.
		# The combat smoke test checks damage and dodge timing separately.
		journey.protection = .8
		var x := journey.pilot.position.x
		var core := journey._boss_target().get_center()
		var target := clampf(core.x - 360.0, Journey.ARENA_ENTRY + 30.0, journey.battle_right - 250)
		journey.pilot.portrait.flip_h = core.x < x
		Input.action_release("move_left")
		Input.action_release("move_right")
		if target < x - 16:
			Input.action_press("move_left")
		elif target > x + 16:
			Input.action_press("move_right")
		await physics_frame
	Input.action_release("fire")
	Input.action_release("move_left")
	Input.action_release("move_right")
	check(journey.boss_health == 0 and journey.post_boss_step == task,
		"shooting the moving %s records victory for the in-place exit" % journey.machine_kind)


func held_jump(player: CharacterBody2D) -> Vector2:
	await frames(8)
	var start := player.position.y
	var apex := start
	var flight := 0
	Input.action_press("jump")
	for frame in range(110):
		await physics_frame
		apex = minf(apex, player.position.y)
		flight = frame
		if frame > 5 and player.is_on_floor():
			break
	Input.action_release("jump")
	return Vector2(start - apex, flight)


func test_floor_flame() -> void:
	journey.combat.enemies.clear()
	journey.combat.bolts.clear()
	journey.health = Journey.MAX_HP
	journey.protection = 0.0
	var vent := journey._jet_rect()
	journey.pilot.respawn(Vector2(vent.get_center().x, Journey.FLOOR))
	journey.clock = Journey.JET_WARNING + .04
	await frames(3)
	check(journey.health == Journey.MAX_HP, "the flashing flame vent warning is safe")
	journey.clock = Journey.JET_START + .04
	await frames(3)
	check(journey.health == Journey.MAX_HP - 1, "standing in the firing flame vent causes damage")
	journey.protection = 0.0
	journey.clock = Journey.JET_STOP + .04
	await frames(3)
	check(journey.health == Journey.MAX_HP - 1, "the vent is safe as soon as the flame stops")
	journey._recover()


func test_live_electrodes() -> void:
	journey.combat.enemies.clear()
	journey.combat.bolts.clear()
	journey.health = Journey.MAX_HP
	journey.protection = 0.0
	var arc := journey._arc_rect()
	journey.pilot.respawn(Vector2(arc.get_center().x, Journey.FLOOR))
	journey.clock = Journey.ARC_WARNING + .04
	await frames(4)
	check(journey.health == Journey.MAX_HP, "the electrode warning is safe while standing")
	journey.clock = Journey.ARC_START + .04
	await frames(3)
	check(journey.health == Journey.MAX_HP - 1, "the live discharge hits a standing player")
	Input.action_press("prone")
	await frames(5)
	journey.protection = 0.0
	await frames(3)
	Input.action_release("prone")
	check(journey.pilot.prone and journey.health == Journey.MAX_HP - 1,
		"the player can crawl under the electrode discharge")
	journey._recover()


func test_refinery_jets() -> void:
	journey.combat.enemies.clear()
	journey.combat.bolts.clear()
	journey.health = Journey.MAX_HP
	journey.protection = 0.0
	var nozzle := Journey.VALVE_JETS[0]
	journey.pilot.respawn(Vector2(nozzle.get_center().x, Journey.FLOOR))
	journey.clock = Journey.WATER_WARNING + .04
	await frames(3)
	check(journey.health == Journey.MAX_HP, "refinery warning droplets do not deal damage")
	journey.clock = Journey.WATER_START + .04
	await frames(3)
	check(journey.health == Journey.MAX_HP - 1, "the refinery water column damages the player")
	journey.protection = 0.0
	journey.clock = Journey.WATER_STOP + .04
	await frames(3)
	check(journey.health == Journey.MAX_HP - 1, "the refinery nozzle is safe as soon as firing stops")
	journey._finish_objective(journey.room["tasks"][0], false)
	journey.clock = Journey.WATER_START + .04
	await frames(3)
	check(journey.health == Journey.MAX_HP - 1, "closing the first valve shuts its nozzle even during its normal firing window")
	var next := Journey.VALVE_JETS[1]
	journey.pilot.respawn(Vector2(next.get_center().x, Journey.FLOOR))
	journey.clock = Journey.WATER_START + .07 - 1.14
	await frames(3)
	check(journey.health == Journey.MAX_HP - 2, "the next open refinery line still fires on its own cycle")
	journey._recover()


func test_low_deck() -> void:
	journey.set_physics_process(false)
	journey.pilot.respawn(Vector2(560, Journey.FLOOR))
	await frames(5)
	await walk_to(815)
	check(journey.pilot.position.x > 790 and journey.pilot.is_on_floor() and not journey.pilot.prone,
		"ordinary movement crosses below the refinery platform")
	await walk_to(685)
	await held_jump(journey.pilot)
	check(journey.pilot.is_on_floor() and absf(journey.pilot.position.y - 482) < 2,
		"jumping from below still lands on the refinery platform")
	journey._recover()
	journey.set_physics_process(true)


func reach(target: Vector2, gap: bool) -> void:
	if journey.room.has("cargo_treads") and journey.pilot.position.x < journey.floor_gaps[0].y and target.x > journey.floor_gaps[0].y:
		await walk_to(607)
		await jump_to(831, true)
		for tread: Vector3 in journey.room["cargo_treads"]:
			await jump_to((tread.x + tread.y) * .5, true)
			check(journey.pilot.is_on_floor() and absf(journey.pilot.position.y - tread.z) < 4.0,
				"the energy station crosses a physical suspended cargo tread")
		await jump_to(target.x, true)
		return
	if gap and journey.pilot.position.x < 655 and target.x > 805:
		await walk_to(615)
		await jump_to(900, true)
	for opening: Vector2 in journey.room.get("gaps", []) + journey.extension.get("gaps", []):
		if journey.pilot.position.x < opening.x and target.x > opening.y:
			if journey.room["id"] == "03-1A" and opening == journey.room["gaps"][1]:
				await cross_salvage_pit(opening)
				continue
			await walk_to(opening.x - 55.0)
			for frame in range(40):
				if journey.pilot.is_on_floor():
					break
				await physics_frame
			if journey.room.get("heat_ferry", false) and opening == journey.room["gaps"][0]:
				var ferry: Journey.StagePlatform = journey.stage_platform
				await jump_to(ferry.launch.x, false)
				for frame in range(420):
					if journey.pilot.is_on_floor() and ferry.position.distance_to(ferry.berth) < 3.0:
						break
					await physics_frame
				check(journey.pilot.is_on_floor() and ferry.position.distance_to(ferry.berth) < 3.0,
					"boarding the heated ferry carries the player across the main fissure")
				await jump_to(journey.room["midpoint"][1].x, true)
				check(journey.pilot.is_on_floor() and journey.pilot.position.x > opening.y,
					"stepping off the heated ferry reaches the solid warm landing")
			else:
				await jump_to(opening.y + 65.0, true)
	if journey.room["id"] == "05-2" and target == journey.room["tasks"][2][0] and journey.pilot.position.x > target.x:
		await jump_to(target.x, false, -1.0)
		return
	if target.y < Journey.FLOOR and journey.pilot.position.y > target.y + 3:
		await walk_to(target.x - 115.0)
		for frame in range(40):
			if journey.pilot.is_on_floor():
				break
			await physics_frame
		await jump_to(target.x, false)
	else:
		await walk_to(target.x)
		if target.y == Journey.FLOOR and not journey.pilot.is_on_floor():
			for frame in range(40):
				if journey.pilot.is_on_floor():
					break
				await physics_frame


func cross_lower_route(treads: Array) -> void:
	var opening: Vector2 = journey.room["gaps"].back()
	await walk_to(opening.x - 55.0)
	for tread: Vector3 in treads:
		await jump_to((tread.x + tread.y) * .5, false)
		check(journey.pilot.is_on_floor() and absf(journey.pilot.position.y - tread.z) < 4.0,
			"%s uses a physical lower-route tread" % journey.room["id"])
	await jump_to(opening.y + 56.0, false)
	check(journey.pilot.is_on_floor() and journey.pilot.position.x > opening.y,
		"%s reaches the common far bank" % journey.room["id"])


func cross_salvage_pit(opening: Vector2) -> void:
	await walk_to(opening.x - 26.0)
	var basket: Journey.StagePlatform = journey.stage_platform
	# Board at the launch end before the basket starts its trip.
	for frame in range(420):
		if basket.position.distance_to(basket.launch) < 20.0 and journey.pilot.is_on_floor():
			break
		await physics_frame
	Input.action_press("jump")
	for frame in range(190):
		var distance := basket.position.x - journey.pilot.position.x
		Input.action_release("move_left")
		Input.action_release("move_right")
		if absf(distance) > 18.0:
			Input.action_press("move_right" if distance > 0.0 else "move_left")
		if frame == 38:
			Input.action_release("jump")
		await physics_frame
		if frame > 22 and journey.pilot.is_on_floor() and absf(journey.pilot.position.y - basket.position.y) < 6.0:
			break
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("jump")
	# Clear the release edge before pressing jump again at an already reached berth.
	await frames(2)
	for frame in range(380):
		if basket.position.distance_to(basket.berth) < 1.0 and journey.pilot.is_on_floor():
			break
		await physics_frame
	check(basket.position.distance_to(basket.berth) < 1.0 and journey.pilot.is_on_floor() and absf(journey.pilot.position.y - basket.position.y) < 6.0,
		"the salvage basket carries the player to its jumping berth")
	for tread: Vector3 in journey.room["one_way_ledges"]:
		if tread.x > basket.berth.x and tread.y < opening.y:
			await jump_to((tread.x + tread.y) * .5, true)
			check(journey.pilot.is_on_floor() and absf(journey.pilot.position.y - tread.z) < 6.0,
				"the salvage crossing lands on a required suspended tread")
	await jump_to(opening.y + 25.0, true)
	check(journey.pilot.is_on_floor() and journey.pilot.position.x > opening.y,
		"the salvage crossing reaches the far bank")


func walk_to(x: float) -> void:
	var action := "move_right" if x > journey.pilot.position.x else "move_left"
	Input.action_press(action)
	Input.action_press("fire")
	var previous_x := journey.pilot.position.x
	var blocked := 0
	for frame in range(660):
		if absf(journey.pilot.position.x - x) < 14.0:
			break
		var current_x := journey.pilot.position.x
		blocked = blocked + 1 if absf(current_x - previous_x) < .4 and journey.pilot.is_on_floor() else 0
		if blocked == 8:
			Input.action_press("prone")
		if journey.pilot.prone and not journey.pilot._standing_clear():
			Input.action_release("prone")
		previous_x = current_x
		await physics_frame
	Input.action_release(action)
	Input.action_release("fire")
	Input.action_release("prone")
	await frames(9)


func jump_to(x: float, sprint: bool, direction := 1.0) -> void:
	if sprint:
		Input.action_press("sprint")
	var action := "move_right" if direction > 0.0 else "move_left"
	Input.action_press(action)
	Input.action_press("jump")
	for frame in range(105):
		if frame == 39:
			Input.action_release("jump")
		if (journey.pilot.position.x - x) * direction >= -12.0:
			Input.action_release(action)
		await physics_frame
		if frame > 23 and journey.pilot.is_on_floor():
			break
	Input.action_release("jump")
	Input.action_release(action)
	Input.action_release("sprint")
	await frames(5)


func interact(duration: int) -> void:
	Input.action_press("interact")
	await frames(duration)
	Input.action_release("interact")
	await frames(4)


func frames(count: int) -> void:
	for frame in range(count):
		await physics_frame


func check(condition: bool, description: String) -> void:
	if condition:
		print("PASS ", description)
	else:
		push_error("FAIL %s pos=%s room=%s objective=%s" % [description,
			journey.pilot.position if is_instance_valid(journey) else Vector2.ZERO,
			journey.index if is_instance_valid(journey) else -1,
			journey.objective if is_instance_valid(journey) else -1])
		quit(1)
		assert(false, description)
