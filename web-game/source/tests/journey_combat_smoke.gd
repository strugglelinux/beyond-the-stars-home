extends SceneTree

const Journey = preload("res://journey.gd")
const Progress = preload("res://journey_progress.gd")
const Route = preload("res://journey_route.gd")
const Colossus = preload("res://colossus.gd")
const Archive = preload("res://archive_defense.gd")

var scene: Journey


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Progress.test_record = ConfigFile.new()
	change_scene_to_file("res://journey.tscn")
	await scene_changed
	scene = current_scene
	scene.set_physics_process(false)
	await physics_frame
	var roles := {}
	for encounter: Array in Route.ENCOUNTERS.values():
		for placement: Array in encounter:
			roles[placement[0]] = true
	for placement: Array in Route.SCANNER_REINFORCEMENTS:
		roles[placement[0]] = true
	for waves: Array in Route.WAVES.values():
		for wave: Array in waves:
			for placement: Array in wave[2]:
				roles[placement[0]] = true
	check(roles.size() == 15 and roles.has(&"cargo_turret"),
		"campaign encounters retain the existing roles and add the linked cargo cannon")

	# Use the existing open coral corridor for isolated projectile fixtures.
	await load_room("02-2")
	var guard := deploy(&"guard")
	scene.combat._attack(guard)
	guard["clock"] = .73
	scene.combat._tick_enemies(.02)
	check(scene.combat.bolts.size() == 2 and scene.combat.bolts[1]["velocity"].y == 0,
		"company guards fire two horizontal pulses")

	var drone := deploy(&"diver_drone")
	drone["target"] = Vector2(675, 548)
	scene.combat._tick_lunge(drone, .15, .016)
	check(drone["pos"].y > drone["start"].y and drone["pos"].x < drone["start"].x,
		"mining drones dive diagonally toward the locked target")

	var diver := deploy(&"deep_diver")
	scene.combat._attack(diver)
	var arc: Dictionary = scene.combat.bolts[0]
	var initial_y: float = arc["velocity"].y
	scene.combat._tick_bolts(.08)
	check(scene.combat.bolts.size() == 2 and initial_y < 0.0 and arc["velocity"].y > initial_y,
		"deep-diver projectiles rise and then arc down")

	var pressure := deploy(&"pressure_turret")
	scene.combat._attack(pressure)
	check(scene.combat.bolts[0]["shell"] and scene.combat.bolts[0]["power"] == 2,
		"the refinery turret fires a high-damage pressure shell")
	check(scene.sound.get_children().any(func(child: Node) -> bool:
		return child is AudioStreamPlayer2D and child.stream == scene.sound.CANNON and child.playing),
		"the pressure shell triggers the cannon cue")

	var gunner := deploy(&"scatter_pirate")
	scene.combat._attack(gunner)
	var bolts: Array = scene.combat.bolts
	check(bolts.size() == 3 and bolts[0]["velocity"].y != bolts[2]["velocity"].y,
		"Iron Crown gunners fire a three-way spread")
	var raider := deploy(&"boarding_raider")
	raider["target"] = Vector2(700, 470)
	check(scene.combat._lunge_target(raider).y == 558.0, "boarding raiders keep their charge low")

	var frost := deploy(&"frost_guard")
	frost["clock"] = .93
	scene.pilot.respawn(Vector2(740, 590))
	scene.combat._tick_enemies(.016)
	scene._physics_process(.016)
	check(scene.frost_time > 0.0 and scene.pilot.speed_scale < 1.0,
		"frost spray applies a real movement penalty")

	var relay := deploy(&"relay_pod")
	scene.combat._attack(relay)
	scene.combat._attack(relay)
	check(scene.combat.bolts[0]["pos"].y < scene.combat.bolts[1]["pos"].y,
		"relay units alternate high and low bolts")

	var shield := deploy(&"shield_guard")
	var center: Vector2 = shield["pos"]
	scene.combat._hit_enemy(center - Vector2(24, 0), 5)
	check(shield["hp"] == 30, "a raised shield stops a frontal shot")
	scene.combat._hit_enemy(center + Vector2(24, 0), 5)
	shield["clock"] = 1.0
	scene.combat._hit_enemy(center - Vector2(24, 0), 5)
	check(shield["hp"] == 20, "flanking and firing during the shield opening both work")
	await test_expedition()

	var arena_shapes: Dictionary = {}
	var machines := {"01-4": &"drill", "02-4": &"serpent", "03-4": &"twins",
		"04-3": &"archive", "05-4": &"skull", "06-3": &"command", "06-4": &"hydra"}
	for i in Route.ROOMS.size():
		var id: String = Route.ROOMS[i]["id"]
		if id in machines:
			scene._load_room(i)
			var kind: StringName = machines[id]
			var hull := "twins_chassis" if kind == &"twins" else String(kind)
			check(scene.machine_kind == kind and scene.landmark.texture.resource_path == "res://art/bosses/%s.png" % hull,
				"%s loads its own mechanical hull" % id)
			var hp := scene.boss_health
			check(scene.combat._hit_enemy(scene.combat.arena_target.get_center(), 4), "%s registers shots on its chassis" % id)
			check(scene.boss_health == hp, "%s cannot take damage before combat starts" % id)
			await test_flat_arena(kind)
			if kind == &"drill":
				arm_drill()
			if kind != &"hydra":
				await test_ground_attack(kind)
			var tasks: Array = scene.room["tasks"]
			scene.objective = tasks.size() - 1
			scene.pilot.respawn(tasks.back()[0])
			scene._tick_interaction(.016)
			check(scene.prompt.text == "JOURNEY_DEFEAT_CORE", "%s must be defeated before using the exit console" % id)
			if Journey.CORE_WINDOWS.has(kind):
				scene.colossus_clock = Journey.CORE_WINDOWS[kind].x + .03
			elif kind == &"drill":
				scene.sweep_clock = Journey.SWEEP_STOP + .03
			scene._hit_arena_boss(scene.combat.arena_target.get_center(), hp)
			check(scene._victory_pending() and scene.landmark.modulate == Color("#6f8290"),
				"%s makes departure available once the boss is defeated" % id)
		if id == "06-4" or "strike" not in Route.ROOMS[i].get("flags", ""):
			continue
		scene._load_room(i)
		scene.clock = 2.71
		var shape := str(scene._arena_zones())
		if Colossus.available(scene.machine_kind):
			scene.colossus_clock = Colossus.PERIOD * 2.0 + 2.71
			shape += str(scene._arena_zones())
		check(not arena_shapes.has(shape), "%s has a distinct attack zone" % scene.room["id"])
		arena_shapes[shape] = true
		if scene.room["id"] == "04-3":
			scene.objective = 1
			check(scene._archive_attack() == Archive.Attack.WAVE and str(scene._arena_zones()) != shape,
				"Siheng opens the main fight with a moving floor scan after the relay")
	check(arena_shapes.size() == 5, "every modified arena was checked")
	await test_blockade()
	await test_drill_entrance()
	await test_returning_cutter()
	await test_drill_cutters()
	await test_drill_vents()
	await test_drill_overdrive(false)
	await test_drill_overdrive(true)
	await test_full_width_laser("02-4")
	await test_serpent_backwash()
	await test_serpent_pressure_burst(false)
	await test_serpent_pressure_burst(true)
	await test_twin_mortar_landing()
	await test_archive()
	await test_skull()
	await test_skull_patrol()
	await test_molten_crest()
	await test_gate_warden()
	await test_rift_gates()
	await test_hydra_durability()
	await test_hydra_salvo(Colossus.HydraAttack.FAN, -1.0, false)
	await test_hydra_salvo(Colossus.HydraAttack.FAN, -1.0, true)
	await test_hydra_salvo(Colossus.HydraAttack.FAN, 1.0, true)
	await test_hydra_salvo(Colossus.HydraAttack.HIGH, 1.0, false)
	await test_hydra_salvo(Colossus.HydraAttack.HIGH, 1.0, true)
	await test_hydra_salvo(Colossus.HydraAttack.LOW, -1.0, true)
	await test_hydra_retreat()
	await test_hydra_repeated_fan()
	await test_crossfire_turrets()
	await test_crossfire_damage()
	await test_twin_crossfire()
	await test_manual_aim()
	await test_tall_and_overhead_jets()
	await test_elite_weapons()
	await test_boss_checkpoint_and_hud()
	await test_supplies_and_tuning()
	await test_stage_platforms()
	await test_engagement_ranges()
	await test_active_boss_arena()
	await test_review_pump()
	await test_review_midpoint()
	await test_review_emp()
	await test_review_tracking()
	await test_review_escape_retry()
	await test_cargo_relay_routes()
	await test_salvage_return_deck()
	await test_mirror_power_route()
	await test_heater_convoy()
	await test_port_defense()
	await test_countdown_checkpoint()
	await test_module_comparisons()
	await test_independent_aim()
	await test_low_gravity_chambers()
	await test_twin_arms()
	await test_buffer_capacitor()
	await test_corona_consequences()
	quit()


func load_room(id: String) -> void:
	for i in Route.ROOMS.size():
		if Route.ROOMS[i]["id"] == id:
			scene._load_room(i)
			await physics_frame
			if id == "01-4":
				arm_drill()
				await physics_frame
			if scene.machine_kind not in [&"", &"drill"]:
				scene.pilot.respawn(Vector2(Journey.ARENA_ENTRY, Journey.FLOOR))
				scene._tick_boss_entry(Journey.BOSS_ENTRY_TIME)
				scene.pilot.respawn(Journey.START)
				scene.combat.arena_target = scene._boss_target()
			return


func arm_drill() -> void:
	scene.pilot.respawn(scene.room["tasks"][0][0])
	Input.action_press("interact")
	scene._tick_interaction(.8)
	Input.action_release("interact")
	scene.pilot.respawn(Journey.START)


func test_flat_arena(kind: StringName) -> void:
	var solids := 0
	for node in scene.world.get_children():
		if node is StaticBody2D:
			solids += 1
	check(scene.field_hazards.is_empty() and scene.combat.enemies.is_empty(), "%s starts as a duel" % kind)
	if kind == &"drill":
		check(scene.room_width == 2850 and solids == 11 and not scene.section_gates[0].disabled and not scene.section_gates[1].disabled,
			"the drill arena has three shooting platforms and independently gated entry and service bridge")
		return
	if scene.room.has("victory_gate"):
		check(scene.room_width > scene.battle_right and scene.battle_right == Journey.ARENA_WIDTH
			and not scene.section_gates[0].disabled and scene.floor_gaps[0].x > scene.battle_right,
			"%s keeps an open battle floor with a sealed traversal hall behind it" % kind)
	else:
		check(scene.room_width == Journey.ARENA_WIDTH and scene.extension.is_empty(),
			"%s uses its original combat floor for the duel and in-place departure" % kind)
	var start_x := scene.landmark.position.x
	check(start_x > scene.pilot.position.x + 1400, "%s starts beyond the right edge of the initial view" % kind)
	scene.pilot.respawn(Vector2(600, Journey.FLOOR))
	scene._physics_process(Journey.BOSS_ENTRY_TIME * .50)
	check(scene.landmark.position.x < start_x and scene.landmark.position.x > scene.landmark_home.x
		and scene.colossus_clock == 0.0 and scene.combat.bolts.is_empty(),
		"%s drives in from the right before it starts charging attacks" % kind)
	scene._physics_process(Journey.BOSS_ENTRY_TIME * .50)
	check(scene.landmark.position.x == scene.landmark_home.x and scene.camera.position.x > 850.0,
		"%s settles in the arena while the camera keeps the entrance visible" % kind)
	if kind == &"hydra":
		return
	scene.pilot.respawn(Vector2(650, Journey.FLOOR))
	scene.colossus_clock = .12
	var start := scene.landmark.position.x
	scene._physics_process(.32)
	var left := scene.landmark.position.x
	var period := Archive.PERIOD if kind == &"archive" else Colossus.PERIOD
	scene.colossus_clock = period + .12
	scene._physics_process(.32)
	var right := scene.landmark.position.x
	check(left < start - 60 and right > left + 60, "%s advances and reverses on the same floor" % kind)
	check(scene._boss_target() == scene.combat.arena_target, "%s hitbox follows its chassis" % kind)
	scene.colossus_clock = scene._arena_warning() + .02
	var warning := scene._arena_zones()
	scene._physics_process(.12)
	check(scene.landmark.position.x == right and scene._arena_zones() == warning,
		"%s holds position through its telegraph" % kind)
	await physics_frame


func test_ground_attack(kind: StringName) -> void:
	scene.set_physics_process(false)
	var lane: Rect2
	if kind == &"drill":
		scene.sweep_clock = (Journey.SWEEP_START + Journey.SWEEP_STOP) * .5
		scene._tick_sweep(.01)
		lane = scene._sweep_rect()
	else:
		scene.colossus_clock = Journey.ARENA_START + .1
		scene.strike_x = 700.0
		match kind:
			&"archive":
				scene.objective = 1
				scene.colossus_clock = Archive.PERIOD * 3 + Archive.FIRST_WINDOW.y + .1
			&"twins":
				scene.colossus_clock += Colossus.PERIOD
		lane = scene._arena_zones()[1 if kind == &"command" else 0]
	scene.pilot.respawn(Vector2(lane.get_center().x, Journey.FLOOR))
	scene.health = Journey.MAX_HP
	scene.protection = 0.0
	scene._tick_hazards(.016)
	check(scene.health < Journey.MAX_HP, "%s ground attack hits a standing player" % kind)
	scene.health = Journey.MAX_HP
	scene.protection = 0.0
	for frame in range(4):
		await physics_frame
	Input.action_press("jump")
	for frame in range(18):
		await physics_frame
	Input.action_release("jump")
	scene._tick_hazards(.016)
	check(scene.pilot.position.y < lane.position.y and scene.health == Journey.MAX_HP,
		"%s ground attack can be cleared with a real jump from the floor" % kind)
	scene.set_physics_process(true)


func test_expedition() -> void:
	await load_room("02-1")
	check(scene.unlocked_modules == 0, "an old checkpoint before Lan begins with the original pulse tool")
	scene._finish_objective(scene.room["tasks"][0], false)
	check(scene.unlocked_modules == 1 and scene.combat.required_enemies() == 1, "Sumi unlocks spread fire and starts with one training target")
	check(scene._nearest_defender() == Vector2(777, 538)
		and scene._offscreen_direction(-32) == -1 and scene._offscreen_direction(1300) == 1
		and scene._offscreen_direction(670) == 0, "navigation prioritizes the nearest required defender and indicates offscreen sides")
	# Phase transition fixture; campaign smoke clears both phases with real shots.
	scene.combat._damage_enemy(scene.combat.enemies[0], Vector2(777, 538), 99)
	scene.EarlyChapter.tick(scene, .016)
	check(scene.combat.required_enemies() == 2, "defeating the trial target releases the two reinforced defenders")
	TranslationServer.set_locale("zh_CN")
	await process_frame
	check(scene.advice.text.contains("剩余"), "the live defender count switches to Chinese")
	TranslationServer.set_locale("en")
	await process_frame
	check(scene.advice.text.begins_with("Clear"), "the live defender count switches back to English")
	scene.pilot.respawn(Vector2(1080, Journey.FLOOR))
	scene._tick_interaction(.016)
	check(scene.prompt.text == "JOURNEY_DEFENDERS_BLOCK", "the submarine waits for the marked defenders")
	await load_room("05-3")
	var key := InputEventKey.new()
	key.keycode = KEY_5
	key.pressed = true
	scene._unhandled_input(key)
	check(scene.unlocked_modules == 4 and scene.combat.loadout == 4, "later checkpoints inherit the full arsenal and keyboard switching works")
	Progress.store(scene.index, 2, 3, scene.loadout)
	check(Progress.equipped_module() == 4, "the equipped module persists in the checkpoint")
	scene.pilot.respawn(Vector2(510, Journey.FLOOR))
	scene.pilot.portrait.flip_h = false
	scene.combat.aim = Vector2.RIGHT
	scene.combat.loadout = 1
	scene.combat._fire(2)
	check(scene.combat.bolts.size() == 5 and scene.combat.bolts[2]["velocity"].y == 0
		and scene.combat.bolts[0]["velocity"].y < scene.combat.bolts[1]["velocity"].y
		and scene.combat.bolts[4]["velocity"].y > scene.combat.bolts[3]["velocity"].y,
		"the scatter module fires five shots in a fan around the aim")
	var first := deploy(&"guard")
	scene.combat.deploy([[&"guard", 925, 0, 30]])
	var second := scene.combat.enemies[-1]
	scene.combat.loadout = 2
	scene.combat._fire(2)
	var rail := scene.combat.bolts[-1]
	check(not scene.combat._friendly_impact(rail, first["pos"]), "the magnetic rail continues through its first target")
	scene.combat._friendly_impact(rail, first["pos"])
	check(first["hp"] == 19 and scene.combat._friendly_impact(rail, second["pos"]) and second["hp"] == 19,
		"the rail damages two targets once each")
	var shield := deploy(&"shield_guard")
	scene.combat.loadout = 3
	scene.combat._fire(2)
	scene.combat._friendly_impact(scene.combat.bolts[-1], Vector2(shield["pos"]) - Vector2(12, 0))
	check(shield["hp"] == 24 and shield["stun"] > 0.0 and scene.combat._shield_open(shield),
		"EMP interrupts and opens a guarded target")
	first = deploy(&"guard")
	scene.combat.deploy([[&"guard", 913, 0, 30]])
	second = scene.combat.enemies[-1]
	scene.combat.loadout = 4
	scene.combat._fire(2)
	var shell := scene.combat.bolts[-1]
	scene.combat._bolt_blocked(shell, Vector2(890, Journey.FLOOR))
	check(float(shell["gravity"]) > 0 and first["hp"] == 20 and second["hp"] == 20,
		"the arcing mortar deals area damage on impact")

	var torpedo := deploy(&"torpedo_drone")
	scene.combat._attack(torpedo)
	check(scene.combat.bolts[0]["shell"] and scene.combat.bolts[0]["pos"].y == 564
		and scene.combat.bolts.size() == 2, "torpedo drones fire a low heavy round and a second aimed round")
	var prism := deploy(&"prism_sentry")
	scene.combat._attack(prism)
	check(scene.combat.bolts.size() == 3 and scene.combat.bolts[0]["velocity"].y < 0,
		"prism sentries split fire into three elevations")
	var crawler := deploy(&"repair_crawler")
	scene.combat.deploy([[&"guard", 920, 0, 30]])
	var ally := scene.combat.enemies[-1]
	ally["hp"] = 24
	scene.combat._attack(crawler)
	check(ally["hp"] == 28, "repair crawlers heal nearby damaged enemies")
	var lancer := deploy(&"rift_lancer")
	lancer["target"] = Vector2(697, 518)
	check(scene.combat._lance_zone(lancer).get_center().x == 697, "rift lancers strike their locked marker")

	await load_room("05-2")
	scene._finish_objective(scene.room["tasks"][0], false)
	var evacuee := scene.evacuees[0]
	var start := evacuee.position.x
	scene._tick_evacuation(.5)
	check(evacuee.position.x == start, "the escort waits under cover while required defenders are alive")
	for enemy in scene.combat.enemies.duplicate():
		scene.combat._damage_enemy(enemy, enemy["pos"], 99)
	scene._tick_evacuation(.5)
	check(evacuee.position.x > start, "the escort resumes after the ambush is cleared")


func test_blockade() -> void:
	await load_room("01-4")
	# Let the feeder's input edge expire before stepping the fight directly.
	await physics_frame
	await physics_frame
	scene.sweep_clock = Journey.SWEEP_PERIOD - .008
	scene._tick_sweep(.002)
	var edge := scene.landmark.position.x
	scene._tick_sweep(.016)
	check(scene.landmark.position.x == edge and edge == Journey.SWEEP_LIMITS.x,
		"the drill finishes the first charge on the left and holds its position for the cutters")
	scene.sweep_clock = Journey.SWEEP_PERIOD * Journey.DrillAttack.OVERDRIVE + Journey.SWEEP_START
	scene._tick_sweep(.60)
	check(scene.landmark.position.x > edge and scene.landmark.flip_h, "the overdrive charge crosses the lane to the right")

	scene.sweep_clock = 3.20
	scene._tick_sweep(.001)
	var hp := scene.boss_health
	shoot_blockade(-1)
	check(scene.boss_health == hp - 4, "a real pulse from the left hits the drill")
	shoot_blockade(1)
	check(scene.boss_health == hp - 8, "a real pulse from the right hits the drill")
	scene.boss_health = 4
	shoot_blockade(1)
	var wreck := scene.landmark.position
	for i in range(600):
		scene._physics_process(1.0 / 60)
	check(scene.boss_health == 0 and not scene.combat.arena_target.has_area() and scene.landmark.position == wreck,
		"the defeated drill remains at the impact position and stays inactive")
	check(scene._victory_pending() and not scene.moving_room and scene.prompt.text == "BOSS_VICTORY_NEXT",
		"the cleared drill waits for an in-place departure")


func shoot_blockade(side: int) -> void:
	var body := scene._boss_target().get_center()
	scene.pilot.respawn(Vector2(body.x + side * 215, Journey.FLOOR))
	scene.pilot.portrait.flip_h = side > 0
	scene.combat.cooldown = 0.0
	Input.action_press("fire")
	scene._physics_process(1.0 / 60)
	Input.action_release("fire")
	for i in range(30):
		scene._physics_process(1.0 / 60)


func test_drill_entrance() -> void:
	await load_room("01-4")
	scene.set_physics_process(false)
	var spawn := scene.landmark.position.x
	check(spawn == Journey.SWEEP_ENTRY_X and not scene.landmark.flip_h, "the drill starts offscreen on the right facing left")
	scene.pilot.respawn(Vector2(565, Journey.FLOOR))
	scene._physics_process(.60)
	check(scene.landmark.position.x < spawn and scene.landmark.position.x > Journey.SWEEP_LIMITS.y
		and not scene._sweep_engaged() and scene.combat.bolts.is_empty(), "the drill drives in before it can attack")
	scene._physics_process(.60)
	check(scene.landmark.position.x == Journey.SWEEP_LIMITS.y and scene.camera.position.x > 950.0,
		"the camera frames the drill's arrival at the right edge of the arena")
	scene._physics_process(Journey.SWEEP_START + .12)
	check(scene.landmark.position.x < Journey.SWEEP_LIMITS.y and not scene.landmark.flip_h and scene._sweep_direction() < 0,
		"the first attack charges from right to left")
	var hp := scene.boss_health
	scene._hit_arena_boss(scene.combat.arena_target.get_center(), 9)
	check(scene.boss_health == hp - 2, "the drill's armor absorbs most damage during the charge")
	scene.sweep_clock = Journey.SWEEP_STOP + .03
	scene._hit_arena_boss(scene.combat.arena_target.get_center(), 9)
	check(scene.boss_health == hp - 11, "the vent exposes the drill to full damage in recovery")
	scene._recover()
	check(scene.landmark.position.x == spawn and scene.sweep_entry == 0.0 and scene.sweep_clock == 0.0,
		"the checkpoint restores the right-side approach")
	scene.set_physics_process(true)


func test_returning_cutter() -> void:
	await load_room("01-4")
	for run in [0, Journey.DrillAttack.size()]:
		scene.combat.bolts.clear()
		scene.sweep_clock = run * Journey.SWEEP_PERIOD + Journey.SWEEP_STOP - .012
		var direction := scene._sweep_direction()
		scene._tick_sweep(.024)
		var bolt := scene.combat.bolts[0]
		check(scene.combat.bolts.size() == 1 and bolt["disc"] and signf(bolt["velocity"].x) == -direction,
			"the Blockade Drill sends one spinning cutter back after the charge")
		var pos: Vector2 = bolt["pos"]
		scene.pilot.respawn(pos + Vector2(-direction * 110.0, 19))
		scene.protection = 0.0
		scene.health = Journey.MAX_HP
		for frame in range(30):
			scene.combat._tick_bolts(1.0 / 60.0)
		check(scene.health == Journey.MAX_HP - 2, "the returning cutter can hit a grounded pilot")


func test_drill_cutters() -> void:
	await load_room("01-4")
	scene.landmark.position.x = Journey.SWEEP_LIMITS.x
	scene.landmark.flip_h = true
	scene.sweep_clock = Journey.SWEEP_PERIOD * Journey.DrillAttack.CUTTERS + Journey.SWEEP_START - .018
	scene._tick_sweep(.027)
	check(scene.combat.bolts.size() == 1 and scene.combat.bolts[0]["disc"],
		"the drill fires only one cutter at the first release")
	scene._tick_sweep(.30)
	check(scene.combat.bolts.size() == 2 and scene.combat.bolts[0]["pos"].y > scene.combat.bolts[1]["pos"].y,
		"the high attack throws two cutters in succession at different heights")
	scene.pilot.respawn(Vector2(Journey.SWEEP_LIMITS.x + 465, Journey.FLOOR))
	scene.pilot.prone = true
	for frame in range(38):
		scene.combat._tick_bolts(1.0 / 60.0)
	check(scene.health == Journey.MAX_HP, "going prone safely clears both high cutters")


func test_drill_vents() -> void:
	await load_room("01-4")
	scene.strike_x = 1100.0
	var cycle := Journey.SWEEP_PERIOD * Journey.DrillAttack.VENTS
	for vent in range(3):
		var zone := scene._sweep_vent(vent)
		scene.pilot.respawn(Vector2(zone.get_center().x, Journey.FLOOR))
		scene.sweep_clock = cycle + Journey.SWEEP_START + Journey.SWEEP_VENT_SPACING * vent - .09
		scene._tick_hazards(.016)
		check(scene.health == Journey.MAX_HP, "vent %d has a warning before it heats the lane" % (vent + 1))
		scene.sweep_clock += .16
		scene._tick_hazards(.016)
		check(scene.health == Journey.MAX_HP - 2, "vent %d erupts at its own marked beat" % (vent + 1))
		scene.health = Journey.MAX_HP
		scene.protection = 0.0


func test_drill_overdrive(dodge: bool) -> void:
	await load_room("01-4")
	scene.set_physics_process(false)
	scene.pilot.respawn(Vector2(1450, Journey.FLOOR))
	for frame in range(6):
		await physics_frame
	scene.sweep_clock = Journey.SWEEP_PERIOD * Journey.DrillAttack.OVERDRIVE + Journey.SWEEP_START - .02
	var waves := 0
	for frame in range(82):
		if dodge and frame == 17:
			Input.action_press("jump")
		scene._physics_process(1.0 / 60.0)
		waves = maxi(waves, scene.combat.bolts.size())
		await physics_frame
	Input.action_release("jump")
	if dodge:
		check(waves == 3 and scene.health == Journey.MAX_HP, "one full jump clears all three overdrive shocks and the charging drill")
	else:
		check(scene.health < Journey.MAX_HP, "the overdrive pulse train threatens a standing player")
	scene.set_physics_process(true)


func test_serpent_pressure_burst(dodge: bool) -> void:
	await load_room("02-4")
	scene.set_physics_process(false)
	scene.pilot.respawn(Vector2(750, Journey.FLOOR))
	for frame in range(6):
		await physics_frame
	scene.strike_x = 750
	scene.colossus_clock = Colossus.PERIOD * 3 + Journey.ARENA_START - .14
	if dodge:
		Input.action_press("jump")
	for frame in range(9):
		scene._physics_process(1.0 / 60.0)
		await physics_frame
	check(scene.combat.bolts.size() == 3 and scene.combat.bolts[0]["pressure_shell"]
		and scene.combat.bolts[0]["velocity"].x > scene.combat.bolts[2]["velocity"].x,
		"the Tidemaw fires a cluster of three pressure shells with different arcs")
	for frame in range(37):
		scene._physics_process(1.0 / 60.0)
		await physics_frame
	Input.action_release("jump")
	check(scene.health == (Journey.MAX_HP if dodge else Journey.MAX_HP - 2),
		"an actual jump clears the Tidemaw burst" if dodge else "the Tidemaw burst hits a grounded player")
	scene.set_physics_process(true)


func test_twin_mortar_landing() -> void:
	await load_room("03-4")
	scene.pilot.respawn(Journey.START)
	scene.strike_x = 780.0
	scene.colossus_clock = Journey.ARENA_START - .012
	var zones := scene._arena_zones()
	var impacts: Array[Vector2] = []
	scene.combat.exploded.connect(func(at: Vector2, _boss: bool) -> void: impacts.append(at))
	scene._physics_process(.025)
	check(scene.combat.bolts.size() == 2 and scene.combat.bolts[0]["pos"].x > scene.combat.bolts[1]["pos"].x,
		"the Twin Sentinel crosses both mortar shots in the air")
	for frame in range(46):
		scene.combat._tick_bolts(1.0 / 60.0)
	check(impacts.size() == 2 and absf(impacts[0].x - zones[0].get_center().x) < 6.0
		and absf(impacts[1].x - zones[1].get_center().x) < 6.0,
		"both shells explode at the marked spots in sequence")
	scene.colossus_clock = Journey.TWIN_SECOND_VOLLEY - .012
	scene._physics_process(.025)
	check(scene.combat.bolts.size() == 2, "the Twin Sentinel launches a second pair on the follow-up beat")
	for frame in range(46):
		scene.combat._tick_bolts(1.0 / 60.0)
	var followup := Colossus.mortar_followup(zones)
	check(impacts.size() == 4 and absf(impacts[2].x - followup[0].get_center().x) < 6.0
		and absf(impacts[3].x - followup[1].get_center().x) < 6.0,
		"the second mortar pair lands on the blue marks with a clear space between the strikes")


func test_full_width_laser(id: String) -> void:
	await load_room(id)
	var age := Colossus.PERIOD * 2 + Journey.ARENA_WARNING + .15
	scene.colossus_clock = age
	var warning := scene._arena_zones()
	check(warning.size() == 1 and warning[0].position.x == 0 and warning[0].end.x == scene.battle_right,
		"%s warns from wall to wall" % id)
	for x in [64.0, scene.battle_right - 64.0]:
		scene.pilot.respawn(Vector2(x, Journey.FLOOR))
		scene.colossus_clock = age
		scene.health = 7
		scene.protection = 0
		scene._tick_hazards(.016)
		check(scene.health == 7, "%s laser warning is safe near x=%d" % [id, x])
		scene.colossus_clock = Colossus.PERIOD * 2 + Journey.ARENA_START + .16
		scene._tick_hazards(.016)
		check(scene.health == 5 and warning == scene._arena_zones(), "%s laser hits near x=%d" % [id, x])
		scene.protection = 0
		scene.pilot.prone = true
		scene._tick_hazards(.016)
		check(scene.health == 5, "%s laser can be ducked near x=%d" % [id, x])
		scene.pilot.prone = false


func test_serpent_backwash() -> void:
	await load_room("02-4")
	scene.set_physics_process(false)
	scene.pilot.respawn(Vector2(660, Journey.FLOOR))
	for frame in range(5):
		await physics_frame
	scene.strike_x = 660.0
	scene.colossus_clock = Colossus.PERIOD * 7 + Journey.SERPENT_BACKWASH - .025
	check(not scene._striking(), "the waterline stays safe until the high laser has ended")
	Input.action_press("jump")
	for frame in range(28):
		scene._physics_process(1.0 / 60.0)
		await physics_frame
	Input.action_release("jump")
	var wave := scene.combat.bolts[0]
	check(wave["tidal_wave"] and wave["pos"].x < scene.pilot.position.x and scene.health == Journey.MAX_HP,
		"jumping after the beam ends clears the moving tidal backwash")
	scene.set_physics_process(true)


func test_archive() -> void:
	await load_room("04-3")
	scene._finish_objective(scene.room["tasks"][0], false)
	scene.pilot.respawn(scene.room["tasks"][1][0])
	scene.colossus_clock = Journey.ARENA_START + .1
	scene._tick_interaction(.016)
	check(scene.prompt.text == "JOURNEY_DEFEAT_CORE", "the archive terminal stays locked until the core is destroyed")
	var attacks := {}
	for cycle in Archive.VOLLEYS.size():
		for volley_window: Vector3 in [Archive.FIRST_WINDOW, Archive.SECOND_WINDOW]:
			scene.colossus_clock = cycle * Archive.PERIOD + volley_window.x + .05
			var move := scene._archive_attack()
			attacks[move] = true
			check(not scene._striking() and scene._threat_key() == Archive.TIPS[move],
				"archive move %d displays its warning before damage" % move)
			scene.colossus_clock = cycle * Archive.PERIOD + volley_window.y + .05
			check(scene._striking() and not scene._core_open(), "the archive shields itself while move %d fires" % move)
	check(attacks.size() == 7, "the archive uses seven moves in two-part volleys")
	scene.strike_x = 490.0
	scene.colossus_clock = Archive.FIRST_WINDOW.y + .06
	var wave_origin := scene._arena_zones()[0].position.x
	scene.colossus_clock += .23
	check(scene._arena_zones()[0].position.x > wave_origin + 480, "the floor scan's damage lane moves across the room")
	scene.colossus_clock = Archive.PERIOD + Archive.SECOND_WINDOW.y + .04
	var barriers := scene._arena_zones()
	scene.colossus_clock += .185
	var next := scene._arena_zones()
	check(absf(next[2].position.x - barriers[2].position.x) > 39.0 and next[2].size == barriers[2].size,
		"the prism lattice slides without closing the gaps")
	barriers = next
	var gap := (barriers[1].end.x + barriers[2].position.x) * .5
	scene.health = 7
	scene.protection = 0
	scene.pilot.respawn(Vector2(gap, Journey.FLOOR))
	scene._tick_hazards(.016)
	check(scene.health == 7, "the marked gap between lockdown columns is safe")
	scene.colossus_clock = 2.0 * Archive.PERIOD + Archive.FIRST_WINDOW.y + .09
	check(scene._arena_zones().size() == 2, "the cascade hits the two side lanes first")
	scene.colossus_clock += .24
	check(scene._arena_zones().size() == 1, "the cascade lights the center lane second")

	scene.combat.enemies.clear()
	scene.combat.bolts.clear()
	scene.colossus_clock = Archive.SECOND_WINDOW.y - .015
	scene._physics_process(.04)
	check(scene.combat.bolts.size() == 3, "the prism fan launches three real projectiles")
	if scene.combat.bolts.size() == 3:
		var origin := scene._archive_emitter()
		var aim := Archive.prism_vectors(origin, scene.strike_x)
		for i in range(3):
			var bolt := scene.combat.bolts[i]
			check(bolt["archive_prism"] and bolt["pos"] == origin and bolt["velocity"].is_equal_approx(aim[i] * Archive.PRISM_SPEED),
				"prism projectile %d follows its telegraphed direction" % i)
			var preview_end := Archive.prism_preview_end(origin, aim[i], Journey.FLOOR, scene.room_width)
			check(preview_end.y <= Journey.FLOOR + .01 and preview_end.x >= 28.0 and preview_end.x <= scene.room_width - 24.0,
				"prism warning %d ends inside the room" % i)
		var middle_ray := scene.combat.bolts[1]
		scene.pilot.respawn(Journey.START)
		for frame in range(41):
			scene.combat._tick_bolts(1.0 / 60.0)
		check(middle_ray["reflections"] == 0 and middle_ray["velocity"].y < 0.0
			and middle_ray["pos"].y < Journey.FLOOR,
			"Siheng's middle prism ray reflects off the real floor")
	var target := scene.combat.arena_target.get_center()
	var hp := scene.boss_health
	scene.colossus_clock = Archive.SECOND_WINDOW.z + .12
	scene.combat._hit_enemy(target, 7)
	check(scene.boss_health == hp - 7, "the archive core takes damage during recovery")
	scene.combat._hit_enemy(target, hp)
	check(not scene._striking() and scene.boss_health == 0 and scene.combat.bolts.is_empty(),
		"destroying the archive core stops the scans and clears the prism fan")


func test_skull() -> void:
	await load_room("05-4")
	check(scene.pilot.z_index > scene.hazards.z_index, "the pilot draws in front of heaters and their effect layers")
	scene.pilot.respawn(Vector2(710, Journey.FLOOR))
	scene.colossus_clock = Colossus.PERIOD + 1.8
	check(scene._arena_zones().size() == 3, "the initial furnace uses three flame pillars")
	scene._finish_objective(scene.room["tasks"][0], false)
	scene.colossus_clock = Colossus.PERIOD + 1.8
	check(scene._arena_zones().size() == 4 and not scene._core_open(), "venting the furnace adds a pillar and preserves the closed core during windup")
	scene.pilot.respawn(scene.room["tasks"][1][0])
	scene._tick_interaction(.016)
	check(scene.prompt.text == "JOURNEY_DEFEAT_CORE", "the crystal stays locked until the Skull is disabled")
	scene.colossus_clock = Colossus.PERIOD + Journey.ARENA_STOP + .15
	var target := scene.combat.arena_target.get_center()
	var half := floori(Journey.BOSS_HEALTH[&"skull"] * .5)
	scene.combat._hit_enemy(target, half - 1)
	check(scene.boss_health == half + 1 and not scene._boss_half_health(), "the furnace stays in phase above half health")
	scene.combat._hit_enemy(target, 1)
	check(scene.boss_health == half and scene._boss_half_health(), "the furnace reaches its final phase at half health")
	scene.colossus_clock = Colossus.PERIOD + 1.8
	check(scene._arena_zones().size() == 5, "the final phase uses five pillars")
	var before := scene.colossus_clock
	scene._physics_process(.1)
	check(scene.colossus_clock > before + .13, "the damaged furnace cycles attacks faster")


func test_gate_warden() -> void:
	await load_room("06-3")
	scene._finish_objective(scene.room["tasks"][0], false)
	scene.pilot.respawn(scene.room["tasks"][1][0])
	scene._tick_interaction(.016)
	check(scene.prompt.text == "JOURNEY_DEFEAT_CORE", "Beacon transfer waits for the Rift Warden to fall")
	var attacks := {}
	for cycle in range(3):
		scene.colossus_clock = cycle * Colossus.PERIOD + Journey.ARENA_START + .2
		attacks[str(scene._arena_zones())] = true
		check(scene._striking() and not scene._core_open(), "the Warden seals its core during attack %s" % (cycle + 1))
	check(attacks.size() == 3, "the Warden has distinct shrapnel, closing gates and laser patterns")


func test_skull_patrol() -> void:
	await load_room("05-4")
	scene.pilot.respawn(Vector2(455, Journey.FLOOR))
	scene.colossus_clock = .22
	var start := scene.landmark.position.x
	scene._physics_process(.36)
	var left := scene.landmark.position.x
	check(left < start - 55 and is_equal_approx(scene.combat.arena_target.get_center().x, left),
		"the Skull advances toward the player and its projectile hitbox moves with it")
	scene.colossus_clock = Colossus.PERIOD + .27
	scene._physics_process(.36)
	var right := scene.landmark.position.x
	check(right > left + 55, "the Skull reverses between attacks")
	scene.colossus_clock = Journey.ARENA_WARNING + .05
	scene.strike_x = 465.0
	var warning := scene._arena_zones()
	check(warning[0].end.x < right, "the Skull telegraphs its left-facing attack from its new position")
	scene.pilot.respawn(Vector2(1750, Journey.FLOOR))
	scene._physics_process(.10)
	check(scene.landmark.position.x == right and scene._arena_zones() == warning,
		"the Skull holds its position and aim once the attack is marked")
	scene.colossus_clock = .30
	scene._physics_process(.10)
	check(scene._arena_zones()[0].position.x > scene.landmark.position.x,
		"the next attack can track the player on the other side")


func test_molten_crest() -> void:
	await load_room("05-4")
	var volley := Colossus.PERIOD * 2
	scene.strike_x = 600.0
	scene.colossus_clock = volley + Journey.ARENA_START + .04
	var starting := scene._arena_zones()
	var leading := starting[0]
	scene.colossus_clock += .25
	var crest := scene._arena_zones()[0]
	check(crest.position.x < leading.position.x - 240 and crest.size == leading.size,
		"the Skull sends a compact molten crest across the floor")
	check(scene._arena_zones()[1].position.x > starting[1].position.x + 240,
		"the second molten crest bursts out in the opposite direction")
	scene.pilot.respawn(Vector2(crest.get_center().x, Journey.FLOOR))
	scene._tick_hazards(.016)
	check(scene.health == Journey.MAX_HP - 2, "the molten crest hits at its current position")
	scene.protection = 0
	scene.pilot.respawn(Vector2(crest.get_center().x, Journey.FLOOR - 65))
	scene._tick_hazards(.016)
	check(scene.health == Journey.MAX_HP - 2, "jump height clears the molten crest")


func test_rift_gates() -> void:
	await load_room("06-3")
	scene.strike_x = 800.0
	scene.colossus_clock = Colossus.PERIOD + Journey.ARENA_START + .04
	var opening := scene._arena_zones()
	scene.colossus_clock += .42
	var lanes := scene._arena_zones()
	check(lanes[0].position.x > opening[0].position.x + 200
		and lanes[1].position.x < opening[1].position.x - 200,
		"the Rift Warden sweeps its high and low gates toward one another")
	scene.pilot.respawn(Vector2(lanes[0].get_center().x, Journey.FLOOR))
	scene._tick_hazards(.016)
	check(scene.health == Journey.MAX_HP - 2, "the high gate hits an upright player")
	scene.protection = 0
	scene.pilot.prone = true
	scene._tick_hazards(.016)
	check(scene.health == Journey.MAX_HP - 2, "prone clears the upper gate")
	scene.pilot.respawn(Vector2(lanes[1].get_center().x, Journey.FLOOR - 55))
	scene._tick_hazards(.016)
	check(scene.health == Journey.MAX_HP - 2, "jump height clears the lower gate")
	scene.colossus_clock = Colossus.PERIOD + Journey.ARENA_START + (Colossus.RIFT_PAUSE.x + Colossus.RIFT_PAUSE.y) * .5
	check(not scene._striking() and not scene._core_open(), "the two rift passes give the player a brief pause")
	scene.colossus_clock = Colossus.PERIOD + Journey.ARENA_START + Colossus.RIFT_PAUSE.y + .09
	var reversed := scene._arena_zones()
	check(scene._striking() and reversed[0].position.y > reversed[1].position.y,
		"the second rift pass swaps the high and low paths")
	check(scene._threat_key() == "COLOSSUS_RIFT",
		"the dodge instruction stays visible beyond the first rift pass")
	scene.colossus_clock = Colossus.PERIOD + Journey.ARENA_START + Colossus.RIFT_DURATION + .01
	scene.objective = 1
	check(scene._threat_key() == "JOURNEY_ARCHIVE_OPEN",
		"the rift instruction yields to the exposed core after the second pass")


func test_hydra_salvo(attack: Colossus.HydraAttack, side: float, dodge: bool) -> void:
	await load_room("06-4")
	var cycle := Colossus.PERIOD * attack
	var high := attack == Colossus.HydraAttack.HIGH
	scene.pilot.respawn(Vector2(scene.landmark.position.x + side * 500.0, Journey.FLOOR))
	scene.hydra_side = side
	scene.colossus_clock = cycle + Journey.HYDRA_VOLLEY.y - .24
	for frame in range(8):
		await physics_frame
	check(scene.combat.bolts.is_empty() and scene._threat_key().is_empty(),
		"the Hydra winds up without firing or showing an attack label")
	if dodge:
		Input.action_press("prone" if high else "jump")
	while scene.combat.bolts.is_empty() and scene._arena_phase() < Journey.HYDRA_VOLLEY.y + .08:
		await physics_frame
	check(scene.combat.bolts.size() == 9, "all nine Hydra heads launch their shells on the same tick")
	var velocities := {}
	for i in scene.combat.bolts.size():
		var bolt := scene.combat.bolts[i]
		var muzzle := Colossus.hydra_muzzle(scene._boss_foot(), i, attack, side)
		var velocity: Vector2 = bolt["velocity"]
		var step: Vector2 = bolt["pos"] - muzzle
		velocities[velocity] = true
		check(bolt["hydra_shell"] and signf(velocity.x) == side
			and step.is_equal_approx(velocity / 60.0),
			"Hydra shell %d follows its own muzzle on the launch tick" % (i + 1))
	check(velocities.size() == (9 if attack == Colossus.HydraAttack.FAN else 1),
		"the Hydra fan has nine distinct angles and the straight salvos share one angle")
	for frame in range(37):
		await physics_frame
	Input.action_release("jump")
	Input.action_release("prone")
	check(scene.health == (Journey.MAX_HP if dodge else Journey.MAX_HP - 1),
		"Hydra attack %d from the %s %s" % [attack, "left" if side > 0 else "right",
			"is safe when dodged" if dodge else "hits a standing player"])
	if high and dodge:
		var hp := scene.boss_health
		scene.colossus_clock = cycle + Journey.CORE_WINDOWS[&"hydra"].x + .03
		scene.objective = 1
		scene._hit_arena_boss(scene.combat.arena_target.get_center(), hp)
		check(scene.combat.bolts.is_empty() and scene.boss_health == 0, "Hydra defeat clears its remaining shells")


func test_hydra_retreat() -> void:
	await load_room("06-4")
	check(is_instance_valid(scene.retreat_barrier) and scene.camera.limit_left == 0, "the retreat opens with the encounter")
	check(is_instance_valid(scene.retreat_lock) and not scene.retreat_lock.disabled,
		"the outer retreat deck is closed before shooting its lock")
	check(scene.combat._friendly_impact({"power": 4}, scene.combat.relay_target.get_center()),
		"the basic shot can release the retreat lock without damaging the Hydra")
	await physics_frame
	await physics_frame
	check(scene.retreat_lock.disabled and scene.boss_health == 192, "the lock opens the far deck without harming the boss")
	scene.pilot.respawn(Vector2(620, Journey.FLOOR))
	var cycle := Colossus.PERIOD * 2
	scene.colossus_clock = cycle + Journey.HYDRA_RUSH.y - .20
	for frame in range(6):
		await physics_frame
	var start := scene.landmark.position.x
	check(scene.combat.bolts.is_empty() and start == 1120, "head and body windup precedes the charge")
	scene.pilot.respawn(Vector2(650, Journey.FLOOR))
	Input.action_press("move_left")
	Input.action_press("sprint")
	for frame in range(96):
		await physics_frame
	check(scene.health == Journey.MAX_HP and scene.landmark.position.x < start - 590
		and scene.pilot.position.x < 80.0 and scene.camera.get_screen_center_position().x < 240.0,
		"sprinting back during a charge avoids damage and scrolls into the retreat bay")
	check(scene.combat.arena_target == scene._boss_target(), "the hitbox travels with the charging chassis")
	var before := scene.pilot.position.x
	for frame in range(245):
		scene.protection = .8
		await physics_frame
	Input.action_release("move_left")
	Input.action_release("sprint")
	var screen_left := scene.camera.get_screen_center_position().x - 640.0 / scene.camera.zoom.x
	check(scene.pilot.is_on_floor() and scene.pilot.position.x < before - 1000.0
		and absf(scene.pilot.position.x - (scene.room_left + 44)) < 2.0,
		"the player can retreat along solid ground up to the far wall")
	check(absf(screen_left - scene.room_left) < 2.0 and absf(screen_left * scene.camera.zoom.x + 1280) < 2.0,
		"the camera retreat stops exactly one viewport beyond the original limit")
	scene._recover()
	check(scene.camera.limit_left == 0 and is_instance_valid(scene.retreat_barrier)
		and not scene.retreat_lock.disabled and scene.colossus_clock == 0.0 and scene.boss_health == 192 and scene.combat.bolts.is_empty(),
		"checkpoint recovery resets the retreat, boss, and projectiles")


func test_hydra_repeated_fan() -> void:
	await load_room("06-4")
	scene.set_physics_process(false)
	scene.pilot.respawn(Vector2(620, Journey.FLOOR))
	for frame in range(6):
		await physics_frame
	scene.boss_health = Journey.BOSS_HEALTH[&"hydra"] / 2
	scene.objective = 1
	scene.colossus_clock = Journey.HYDRA_VOLLEY.y - .19
	var shells := 0
	for frame in range(65):
		if frame == 5:
			Input.action_press("jump")
		scene._physics_process(1.0 / 60.0)
		shells = maxi(shells, scene.combat.bolts.size())
		await physics_frame
	Input.action_release("jump")
	check(shells >= 16, "the damaged Hydra launches the second fan before the first fades")
	check(scene.health == Journey.MAX_HP, "a full jump can pass through both fans")
	scene.set_physics_process(true)


func test_hydra_durability() -> void:
	await load_room("06-4")
	scene._finish_objective(scene.room["tasks"][0], false)
	scene.combat.enemies.clear()
	scene.colossus_clock = .25
	scene.pilot.respawn(Vector2(630, Journey.FLOOR))
	scene.pilot.portrait.flip_h = false
	scene.combat.loadout = 2
	scene.combat.aim = Vector2.RIGHT
	var core := scene.combat.arena_target.get_center()
	for i in range(7):
		scene.combat._fire(3)
		check(scene.combat._friendly_impact(scene.combat.bolts[-1], core), "an upgraded rail shot connects to the exposed Hydra")
		if i == 5:
			check(scene.boss_health == 108 and not scene._boss_half_health(), "the Hydra stays above half health after six upgraded rail shots")
	check(scene.boss_health == 94 and scene._boss_half_health(), "the Hydra reaches its faster phase below half health")


func test_crossfire_turrets() -> void:
	await load_room("01-3")
	scene.set_physics_process(false)
	var trap: Array = scene.field_hazards[0]
	var zone: Rect2 = trap[0]
	scene.pilot.respawn(Vector2(zone.get_center().x, Journey.FLOOR))
	for i in range(2):
		var shot := Journey.CROSSFIRE_FIRE + Journey.CROSSFIRE_HALF_PERIOD * i - float(trap[2])
		scene.clock = shot - .06
		scene._tick_hazards(.016)
		check(scene.combat.bolts.is_empty(), "crossfire trap remains safe as its turret lights up")
		scene.clock = shot + .006
		scene._tick_hazards(.016)
		check(scene.combat.bolts.size() == 1, "crossfire trap fires one actual bolt per charge")
		var bolt := scene.combat.bolts[0]
		check(bolt["pos"] == scene._crossfire_muzzle(zone, i == 1)
			and signf(bolt["velocity"].x) == (-1.0 if i == 0 else 1.0),
			"crossfire trap alternates between its low and high cannon")
		for frame in range(38):
			scene.combat._tick_bolts(1.0 / 60)
		check(scene.health == Journey.MAX_HP - 1 and scene.combat.bolts.is_empty(),
			"a standing pilot gets hit by the traversing bolt")
		scene.health = Journey.MAX_HP
		scene.protection = 0.0


func test_crossfire_damage() -> void:
	for id in ["01-3", "03-3", "06-2"]:
		await load_room(id)
		var trap: Array = scene.field_hazards.filter(func(hazard: Array) -> bool: return hazard[1] == &"crossfire")[0]
		var zone: Rect2 = trap[0]
		for enemy in scene.combat.enemies.duplicate():
			if enemy["kind"] != &"crossfire_turret":
				scene.combat.enemies.erase(enemy)
		for high: bool in [true, false]:
			var muzzle := scene._crossfire_muzzle(zone, high)
			var turret := scene.combat.crossfire_turrets[muzzle]
			var housing: Vector2 = turret["pos"]
			var side := -1.0 if high else 1.0
			scene.pilot.respawn(Vector2(housing.x + side * 178, Journey.FLOOR))
			scene.pilot.portrait.flip_h = side > 0.0
			scene.combat.loadout = 0
			if not high:
				Input.action_press("prone")
			for frame in range(15):
				await physics_frame
			check(scene.pilot.prone != high, "%s fires from the intended stance" % id)
			for shot in range(3):
				scene.combat.cooldown = 0.0
				Input.action_press("fire")
				scene.combat.tick(1.0 / 60, -1, 2)
				Input.action_release("fire")
				for frame in range(24):
					scene.combat._tick_bolts(1.0 / 60)
			Input.action_release("prone")
			check(turret["hp"] <= 0 and turret not in scene.combat.enemies,
				"%s destroys the %s turret with real pulse shots" % [id, "high" if high else "low"])
			scene.combat.bolts.clear()
			var shot_time := Journey.CROSSFIRE_FIRE + (Journey.CROSSFIRE_HALF_PERIOD if high else 0.0) - float(trap[2])
			scene.clock = shot_time + .005
			scene._tick_hazards(.016)
			check(scene.combat.bolts.is_empty(), "%s stops firing from the destroyed turret" % id)
			if high:
				scene.clock -= Journey.CROSSFIRE_HALF_PERIOD
				scene._tick_hazards(.016)
				check(scene.combat.bolts.size() == 1 and scene.combat.bolts[0]["pos"] == scene._crossfire_muzzle(zone, false),
					"%s keeps the other turret active until it is hit" % id)
				scene.combat.bolts.clear()
		scene._recover()
		await physics_frame
		for turret in scene.combat.crossfire_turrets.values():
			check(turret["hp"] == turret["max_hp"], "%s restores the turret on checkpoint retry" % id)


func test_twin_crossfire() -> void:
	await load_room("03-4")
	scene.colossus_clock = 2 * Colossus.PERIOD + Journey.ARENA_START + .15
	var lanes := scene._arena_zones()
	check(lanes.size() == 2 and lanes[0].end.x < lanes[1].position.x
		and lanes[0].end.y < lanes[1].position.y, "the Twin Sentinel fires high left and low right")
	for lane in lanes:
		scene.pilot.respawn(Vector2(lane.get_center().x, Journey.FLOOR))
		scene._tick_hazards(.016)
		check(scene.health == Journey.MAX_HP - 2, "the Twin Sentinel's sweep hits a standing pilot")
		scene.health = Journey.MAX_HP
		scene.protection = 0.0
	scene.pilot.respawn(Vector2(lanes[0].get_center().x, Journey.FLOOR))
	scene.pilot.prone = true
	scene._tick_hazards(.016)
	check(scene.health == Journey.MAX_HP, "prone clears the Twin Sentinel's high sweep")
	scene.pilot.respawn(Vector2(lanes[1].get_center().x, Journey.FLOOR - 42.0))
	scene._tick_hazards(.016)
	check(scene.health == Journey.MAX_HP, "jump height clears the Twin Sentinel's low sweep")


func test_manual_aim() -> void:
	await load_room("01-3")
	scene.pilot.respawn(Vector2(250, Journey.FLOOR - 60.0))
	scene.pilot.portrait.flip_h = false
	for action: StringName in [&"aim_up", &"aim_down"]:
		scene.combat.bolts.clear()
		Input.action_press(action)
		scene.combat.aim = scene.combat._aim_direction()
		scene.combat._fire(2)
		Input.action_release(action)
		var velocity: Vector2 = scene.combat.bolts[0]["velocity"]
		check(velocity.x > 0 and signf(velocity.y) == (-1.0 if action == &"aim_up" else 1.0),
			"manual %s tilts the actual projectile while airborne" % action)
	scene.pilot.respawn(Vector2(250, Journey.FLOOR))
	scene.pilot.prone = true
	scene.pilot.drop_time = 0.0
	scene.combat.bolts.clear()
	Input.action_press("aim_down")
	scene.combat.aim = scene.combat._aim_direction()
	scene.combat._fire(2)
	Input.action_release("aim_down")
	var velocity: Vector2 = scene.combat.bolts[0]["velocity"]
	check(velocity.x > 0.0 and velocity.y > 0.0, "manual downward aim overrides prone aim assist")


func test_tall_and_overhead_jets() -> void:
	await load_room("01-2")
	var floor_jet := scene._jet_rect()
	check(floor_jet.size.y >= 260, "a floor jet now reaches well above the old plume")
	scene.pilot.respawn(Vector2(floor_jet.get_center().x, Journey.FLOOR - 208))
	scene.clock = Journey.JET_START + .02
	scene._tick_hazards(.016)
	check(scene.health == Journey.MAX_HP - 1, "the taller floor jet hits a player in the air")
	for id in ["01-3", "02-3", "03-1A", "04-1A", "05-3A", "06-3A"]:
		await load_room(id)
		scene.set_physics_process(false)
		var vent: Array = scene.field_hazards.filter(func(hazard: Array) -> bool:
			return String(hazard[1]).begins_with("ceiling_"))[0]
		var zone: Rect2 = vent[0]
		var pressure: bool = vent[1] == &"ceiling_pressure"
		if pressure:
			scene.objective = int(vent[3]) - 1
		scene.field_hazards = [vent]
		scene.pilot.respawn(Vector2(zone.get_center().x, Journey.FLOOR))
		scene.clock = (Journey.WATER_WARNING if pressure else Journey.FIELD_WARNING) + .05 - float(vent[2])
		scene._tick_hazards(.016)
		check(scene.health == Journey.MAX_HP, "%s overhead jet warns without causing damage" % id)
		scene.clock = (Journey.WATER_START if pressure else Journey.FIELD_START) + .05 - float(vent[2])
		scene._tick_hazards(.016)
		check(scene.health == Journey.MAX_HP - 1, "%s overhead jet reaches a standing player" % id)
		scene.protection = 0.0
		if zone.end.y <= Journey.FLOOR - 34.0:
			scene.pilot.prone = true
		else:
			scene.pilot.respawn(Vector2(zone.end.x + 70, Journey.FLOOR))
		scene._tick_hazards(.016)
		check(scene.health == Journey.MAX_HP - 1, "%s has a safe dodge during the overhead jet" % id)
		scene.pilot.respawn(Vector2(zone.get_center().x, Journey.FLOOR))
		scene.clock = (Journey.WATER_STOP if pressure else Journey.FIELD_END) + .05 - float(vent[2])
		scene._tick_hazards(.016)
		check(scene.health == Journey.MAX_HP - 1, "%s stays safe through the clear interval" % id)


func test_elite_weapons() -> void:
	await load_room("02-1A")
	scene._finish_objective(scene.room["tasks"][0], false)
	scene._finish_objective(scene.room["tasks"][1], false)
	check(scene.combat.required_enemies() == 2, "the tide gallery deploys its first marked wave after isolating the return pipe")
	for enemy in scene.combat.enemies.duplicate():
		if enemy["required"]:
			scene.combat._damage_enemy(enemy, enemy["pos"], 999)
	scene._finish_objective(scene.room["tasks"][2], false)
	check(scene.combat.required_enemies() == 2 and scene.combat.enemies.any(func(enemy: Dictionary) -> bool:
		return enemy["required"] and enemy["weapon"] == 4), "the reservoir counterattack is a second wave with a mortar elite")
	await load_room("02-1")
	for weapon_id in range(1, 5):
		scene.combat.enemies.clear()
		scene.combat.bolts.clear()
		scene.combat.deploy([[&"guard", 850.0, 0.0, 25, weapon_id]])
		var enemy: Dictionary = scene.combat.enemies.back()
		enemy["target"] = Vector2(580, 540)
		scene.combat._attack(enemy)
		var bolt: Dictionary = scene.combat.bolts[0]
		check(not bolt["friendly"] and bolt["pos"] == scene.combat._elite_muzzle(enemy),
			"elite module %d fires an actual hostile shot at the visible muzzle" % weapon_id)
		match weapon_id:
			1:
				check(scene.combat.bolts.size() == 5, "elite scatter launches five rounds")
			2:
				check(bolt["velocity"] == Vector2(-660, 0), "elite rail shot stays on the announced lane")
			3:
				check(bolt["power"] == 2 and bolt["pressure_shell"], "elite ion shot carries a visible hot core")
			4:
				check(bolt["gravity"] > 0.0 and bolt["impact_radius"] > 0.0, "elite mortar arcs and explodes on impact")


func test_boss_checkpoint_and_hud() -> void:
	await load_room("04-3")
	scene.set_physics_process(false)
	scene.pilot.respawn(Vector2(Journey.ARENA_ENTRY + 160, Journey.FLOOR))
	scene._finish_objective(scene.room["tasks"][0], false)
	scene.colossus_clock = 1.5
	scene._update_boss_hud()
	check(scene.boss_panel.visible and scene.boss_status.text == "JOURNEY_BOSS_ARMOR"
		and scene.boss_meter.value == scene.boss_health, "the fixed boss meter displays the active armor state")
	scene.colossus_clock = Journey.CORE_WINDOWS[&"archive"].x + .05
	scene._hit_arena_boss(scene.combat.arena_target.get_center(), 7)
	scene._update_boss_hud()
	check(scene.boss_status.text == "JOURNEY_BOSS_EXPOSED" and scene.boss_meter.value == scene.boss_health
		and scene.boss_meter.value < scene.boss_meter.max_value, "the fixed meter shows the exposed window and damage")
	scene._hit_arena_boss(scene.combat.arena_target.get_center(), scene.boss_health)
	scene._recover()
	check(scene.boss_health == 0 and scene.objective == 1 and scene.stations[0] == null
		and not scene.boss_panel.visible and scene.health == Journey.MAX_HP
		and scene.advice.text == "BOSS_VICTORY_NEXT", "retry restores victory and offers an in-place departure")

	await load_room("01-4")
	var hp := scene.boss_health
	scene._hit_arena_boss(scene.combat.arena_target.get_center(), scene.boss_health)
	scene._recover()
	check(scene.boss_health == hp and scene.objective == 0 and scene.pilot.position == Journey.START,
		"firing at the blockade entrance cannot create an early victory checkpoint")


func test_supplies_and_tuning() -> void:
	await load_room("05-3A")
	Progress.store(scene.index, 2, 12, 1)
	Progress.test_record.erase_section_key("route", "tuned_modules")
	check(Progress.tuned_modules() == 0, "an older checkpoint starts with untuned modules")
	scene.weapon = 2
	scene.saved_weapon = 2
	scene.scrap = 12
	scene.saved_scrap = 12
	scene.loadout = 1
	scene.saved_loadout = 1
	scene.combat.loadout = 1
	scene.combat.enemies.clear()
	scene.pilot.respawn(Vector2(330, Journey.FLOOR))
	scene.combat.deploy([[&"frost_guard", 500.0, 0.0, 16, 3], [&"repair_crawler", 510.0, 0.0, 16]])
	for enemy in scene.combat.enemies.duplicate():
		scene.combat._damage_enemy(enemy, enemy["pos"], 25)
	check(scene.combat.supplies.size() == 4 and scene.scrap == 12,
		"elite and second defender drop two parts, an overcharge and a repair pack into the world")
	for tick in range(60):
		scene.combat._tick_supplies(1.0 / 60.0)
	check(scene.combat.supplies.size() == 4, "distant supplies remain available on the deck")
	scene.pilot.respawn(Vector2(500, Journey.FLOOR))
	for tick in range(40):
		scene.combat._tick_supplies(1.0 / 60.0)
	check(scene.scrap == 14 and scene.combat.charge_shots == 6 and scene.combat.supplies.size() == 1,
		"nearby loot collects and the repair pack stays at full health")
	scene.health = Journey.MAX_HP - 3
	scene.combat.can_repair = true
	for tick in range(40):
		scene.combat._tick_supplies(1.0 / 60.0)
	check(scene.health == Journey.MAX_HP - 1 and scene.combat.supplies.is_empty(), "field repair restores two health once")
	scene.combat.drop_supply(Vector2(610, 540), scene.combat.Supply.CHARGE)
	for tick in range(40):
		scene.combat._tick_supplies(1.0 / 60.0)
	check(scene.combat.charge_shots == 6 and scene.combat.supplies.size() == 1, "a sealed bulkhead blocks supply pickup")
	scene.pilot.respawn(Vector2(390, Journey.FLOOR))
	scene.combat._fire(2)
	check(scene.combat.charge_shots == 5 and scene.combat.bolts.size() == 5 and scene.combat.bolts[0]["power"] == 4,
		"a charged scatter volley spends one capacitor shot and boosts its pellets")
	scene.pilot.respawn(Journey.ROUTE_BENCH)
	scene.set_physics_process(true)
	Input.action_press("interact")
	for frame in range(3):
		await physics_frame
	Input.action_release("interact")
	scene.set_physics_process(false)
	check(scene.pulse_bench.overlay.visible and scene.pulse_bench.specialized and scene.scrap == 14,
		"specialized upgrades open an unpaid comparison first")
	scene.pulse_bench.confirm.pressed.emit()
	check(scene.scrap == 9 and Progress.tuned_modules() == 2 and Progress.scrap_count() == 7,
		"the route bench buys and saves only the equipped scatter upgrade")
	scene._recover()
	await physics_frame
	scene.pilot.respawn(Vector2(385, Journey.FLOOR))
	scene.combat._fire(2)
	check(scene.combat.tuned_modules == 2 and is_equal_approx(scene.combat.bolts[-1]["full_range"], 385.0)
		and scene.combat.charge_shots == 0, "a retry preserves tuned scatter range and clears temporary overcharge")
	scene.combat.enemies.clear()
	scene.combat.deploy([[&"guard", 690.0, 0.0, 30], [&"guard", 780.0, 0.0, 30], [&"guard", 870.0, 0.0, 30]])
	scene.combat.loadout = 2
	scene.combat.tuned_modules = 4
	scene.combat._fire(2)
	var rail: Dictionary = scene.combat.bolts.back()
	var guards := scene.combat.enemies.duplicate()
	check(not scene.combat._friendly_impact(rail, guards[0]["pos"])
		and not scene.combat._friendly_impact(rail, guards[1]["pos"])
		and scene.combat._friendly_impact(rail, guards[2]["pos"]), "tuned rail pierces three separate targets")
	scene.combat.loadout = 3
	scene.combat.tuned_modules = 8
	scene.combat._fire(2)
	scene.combat._friendly_impact(scene.combat.bolts.back(), guards[0]["pos"])
	check(is_equal_approx(guards[0]["stun"], 2.20), "tuned EMP gives a longer opening")
	var at := Vector2(guards[2]["pos"]) + Vector2(104, 4)
	var hp: int = guards[2]["hp"]
	scene.combat._mortar_burst(at, 7)
	check(guards[2]["hp"] == hp, "standard mortar cannot hit outside its blast radius")
	scene.combat._mortar_burst(at, 7, true)
	check(guards[2]["hp"] == hp - 7, "tuned mortar reaches targets 104 pixels from impact")
	scene.combat.drop_supply(Vector2(1090, 540), scene.combat.Supply.PART)
	scene.combat.recover_parts()
	check(scene.scrap == 8, "leaving an area banks any uncollected parts")


func test_stage_platforms() -> void:
	for id in ["01-2", "02-1A", "03-1A", "04-2A", "05-1A", "06-3A"]:
		await load_room(id)
		var platform := scene.stage_platform
		check(is_instance_valid(platform) and not platform.powered, "%s has a traversal device waiting for power" % id)
		for step in range(platform.required_step):
			scene._finish_objective(scene.room["tasks"][step], false)
		check(platform.powered, "%s powers its traversal device after the linked objective" % id)
		var foot := platform.launch
		if platform.kind == &"light":
			check(platform.deck.disabled, "the light bridge has a safe charging interval before becoming solid")
			platform.elapsed = platform.period * .39
			await physics_frame
			await physics_frame
			check(not platform.deck.disabled, "the light bridge forms a solid one-way deck")
			foot.x += platform.width * .32
		scene.pilot.respawn(foot - Vector2(0, 3))
		for frame in range(220):
			await physics_frame
			if scene.pilot.is_on_floor() and platform.position.distance_to(platform.berth) < 2.0:
				break
		check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - platform.position.y) < 5.0,
			"%s supports the player above the main deck" % id)
		if id == "02-1A":
			check(platform.position == platform.launch and platform.launch == platform.berth,
				"the inlet tread holds its position while the player stands on it")
		elif platform.kind != &"light":
			check(scene.pilot.position.distance_to(platform.berth) < 22.0,
				"%s physically carries the rider to the far stop" % id)
		if platform.kind == &"heater":
			scene.warmth = 50.0
			scene._tick_hazards(.1)
			check(scene.warmth > 50.0, "the heated shuttle replenishes warmth while crossing the rift")
		scene._physics_process(.016)
		check(platform.cache_released and scene.combat.supplies.size() == 1,
			"%s releases a capacitor after reaching the far side" % id)
		scene._physics_process(.016)
		check(scene.combat.supplies.size() == 1, "%s cannot award the same capacitor twice" % id)
		if platform.kind == &"light":
			platform.elapsed = platform.period * .9
			await physics_frame
			await physics_frame
			check(platform.deck.disabled, "the light bridge becomes passable again when its light fades")


func test_engagement_ranges() -> void:
	await load_room("02-1")
	scene.set_physics_process(false)
	scene.combat.enemies.clear()
	scene.combat.deploy([[&"torpedo_drone", 1075, 25, 25]])
	scene.pilot.respawn(Vector2(465, Journey.FLOOR))
	for frame in range(84):
		scene.combat._tick_enemies(1.0 / 60)
	check(scene.combat.bolts.size() >= 2 and scene.combat.enemies[0]["pos"].x < 1075,
		"visible torpedo units advance and fire beyond their old close trigger")
	await load_room("05-1A")
	scene.combat.enemies.clear()
	scene.combat.deploy([[&"frost_guard", 1060, 0, 24]])
	scene.pilot.respawn(Vector2(465, Journey.FLOOR))
	for frame in range(95):
		scene.combat._tick_enemies(1.0 / 60)
	# The first bulkhead is still sealed.
	check(scene.combat.bolts.is_empty(), "hostile units respect a closed bulkhead")
	scene._finish_objective(scene.room["tasks"][0], false)
	await physics_frame
	await physics_frame
	scene.pilot.respawn(Vector2(680, Journey.FLOOR))
	for frame in range(110):
		scene.combat._tick_enemies(1.0 / 60)
	check(scene.combat.bolts.any(func(bolt: Dictionary) -> bool: return bolt.get("chill", false)),
		"cold guards fire through the open ground route instead of waiting for fog range")
	await load_room("03-2")
	scene.combat.enemies.clear()
	scene.combat.deploy([[&"repair_crawler", 1415, 0, 24]])
	scene.pilot.respawn(Vector2(120, Journey.FLOOR))
	scene.pilot.portrait.flip_h = false
	scene.combat.loadout = 0
	scene.combat.aim = Vector2.RIGHT
	scene.combat._fire(3)
	for frame in range(56):
		scene.combat._tick_bolts(1.0 / 60)
	check(scene.combat.bolts.size() == 1, "a pulse remains live beyond its old range")
	for frame in range(45):
		scene.combat._tick_bolts(1.0 / 60)
	check(scene.combat.enemies[0]["hp"] == 14, "a pulse can damage a crawler across the screen")
	scene.pilot.respawn(Vector2(1375, Journey.FLOOR))
	scene.combat._fire(3)
	check(scene.combat.enemies[0]["hp"] == 4, "the same crawler can be hit inside the length of the barrel")
	scene.pilot.respawn(Vector2(450, Journey.FLOOR))
	scene.combat._spawn_bolt(Vector2(205, 549), Vector2(1650, 0), false, 2)
	scene.combat._tick_bolts(.3)
	check(scene.health == Journey.MAX_HP - 2, "a fast round damages the player even when it crosses the entire hitbox in one step")


func test_active_boss_arena() -> void:
	await load_room("04-3")
	scene.set_physics_process(false)
	scene.pilot.respawn(Vector2(440, Journey.FLOOR))
	var health := scene.boss_health
	scene._hit_arena_boss(scene.combat.arena_target.get_center(), 1000)
	check(scene.boss_health == health and scene.stations[0] == null and scene.objective == 0,
		"the archive cannot be destroyed from its entry lane and has no prep console")
	scene.pilot.respawn(Vector2(654, Journey.FLOOR))
	scene._physics_process(.016)
	check(scene.objective == 1 and scene._boss_fighting(), "walking into the archive arena starts the duel automatically")
	scene._tick_tracking_strike(Journey.TRACK_DELAY)
	check(scene.strike_zone.intersects(scene.pilot.hurt_box()) and scene.strike_time == 0.0,
		"the boss warns before striking a stationary player")
	scene._tick_tracking_strike(Journey.TRACK_WARNING + .02)
	check(scene.health == Journey.MAX_HP - 2, "standing in the locked column takes damage")
	scene.health = Journey.MAX_HP
	scene.protection = 0.0
	scene._tick_tracking_strike(Journey.TRACK_END)
	scene._tick_tracking_strike(Journey.TRACK_DELAY)
	scene.pilot.respawn(Vector2(802, Journey.FLOOR))
	scene._tick_tracking_strike(Journey.TRACK_WARNING + .02)
	check(scene.health == Journey.MAX_HP, "moving after the warning escapes the column")
	await load_room("02-4")
	scene.colossus_clock = Colossus.PERIOD + Journey.ARENA_START
	var fields := scene._arena_zones()
	check(fields.size() == 3 and fields[1].size.y > 300 and fields[0].end.x < fields[1].position.x,
		"Tidemaw pressure jets reach the air and leave clear lanes")
	scene.colossus_clock = 4 * Colossus.PERIOD + Journey.ARENA_START
	var first := scene._arena_zones()[0]
	scene.colossus_clock += .5
	check(first.size.x == scene.battle_right and first.position.y < scene._arena_zones()[0].position.y,
		"Tidemaw's laser travels across the arena while descending")
	await load_room("03-4")
	scene.colossus_clock = 4 * Colossus.PERIOD + Journey.ARENA_START
	scene._fire_colossus_shells()
	check(scene.combat.bolts.size() == 6 and scene.combat.bolts[0]["pos"].x < scene.combat.bolts[3]["pos"].x,
		"both Twin Sentinel heads emit separate three-shot fans")


func test_review_pump() -> void:
	await load_room("02-1A")
	scene.set_physics_process(false)
	for task in range(2):
		scene._finish_objective(scene.room["tasks"][task], false)
	var wave := scene.combat.enemies.filter(func(enemy: Dictionary) -> bool: return enemy.get("wave", 0) == 2)
	var turret: Dictionary = wave[1]
	turret["target"] = Vector2(1000, 540)
	scene.combat._attack(turret)
	check(scene.combat.required_enemies() == 2 and scene.combat.bolts.back()["source"] == turret["id"],
		"tide gallery starts with a live linked turret and two marked defenders")
	var control: Vector2 = scene.room["tasks"][2][0]
	scene.pilot.respawn(control)
	Input.action_press("interact")
	scene._tick_interaction(.50)
	check(scene.hold > 0.0 and scene.objective == 2, "the pump is usable while its defensive wave remains alive")
	scene._damage(1, &"")
	scene._tick_interaction(.5)
	check(scene.objective == 2 and scene.hold == 0.0, "being hit interrupts the bypass hold")
	scene.protection = 0.0
	var amount := scene.scrap
	scene._tick_interaction(.8)
	Input.action_release("interact")
	await physics_frame
	await physics_frame
	check(scene.objective == 3 and scene.section_gates[1].disabled and turret["offline"]
		and scene.combat.required_enemies() == 2 and not wave[0]["required"],
		"the bypass powers down the linked turret, opens the gate, and leaves the next wave's rules intact")
	var upper_jet: Array = scene.field_hazards.back()
	check(scene.tide_relieved and not scene.pressure_float.powered
		and scene._field_water_state(upper_jet, Journey.WATER_START) == Journey.WaterJet.CLOSED,
		"venting closes the linked pressure jet and parks the float for lower-route shooting")
	check(scene.combat.bolts.is_empty() and scene.combat.supplies.is_empty() and scene.scrap == amount,
		"cutting power clears turret fire without granting a kill reward")
	var high_tread: Vector3 = scene.room["tide_high_deck"]
	var check_x := (high_tread.x + high_tread.y) * .5
	var landing := scene.combat._wall_between(Vector2(check_x, high_tread.z - 8), Vector2(check_x, high_tread.z + 12))
	check(not landing.is_empty() and is_equal_approx(landing["position"].y, high_tread.z),
		"the high catwalk has a real landing surface")
	scene._recover()
	await physics_frame
	check(scene.objective == 2 and not scene.section_gates[1].disabled and scene.stage_platform.powered
		and not scene.tide_relieved and not scene.pressure_float.powered
		and scene.combat.required_enemies() == 2,
		"retry restores the pump choice, closed gate and a single defender wave")
	for enemy in scene.combat.enemies.duplicate():
		if enemy["required"]:
			scene.combat._damage_enemy(enemy, enemy["pos"], 99)
	check(scene.combat.required_enemies() == 0 and scene.combat.supplies.size() >= 2,
		"shooting both defenders stays viable and pays the regular battle loot")
	scene.pilot.respawn(control)
	Input.action_press("interact")
	scene._tick_interaction(.8)
	Input.action_release("interact")
	await physics_frame
	await physics_frame
	check(scene.objective == 3 and scene.section_gates[1].disabled
		and not scene.combat._wall_between(Vector2(check_x, high_tread.z - 8), Vector2(check_x, high_tread.z + 12)).is_empty(),
		"the combat route reaches the same open passage")
	check(scene.pressure_float.powered and not scene.tide_relieved
		and scene._field_water_state(upper_jet, Journey.WATER_START) == Journey.WaterJet.FIRING,
		"clearing the defenders retains the current and supplies the moving high-side float")
	var float_deck := scene.pressure_float
	scene.pilot.respawn(float_deck.launch + Vector2(20, -3))
	for frame in range(135):
		await physics_frame
		if float_deck.position.is_equal_approx(float_deck.berth):
			break
	check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - float_deck.berth.y) < 5.0,
		"the pressure-fed upper float carries a real rider above the defending wave")


func test_review_midpoint() -> void:
	await load_room("03-1A")
	scene.set_physics_process(false)
	scene.weapon = 2
	scene.scrap = 8
	scene._finish_objective(scene.room["tasks"][0], false)
	var extra := scene.combat.enemies[0]
	var prior := scene.combat.enemies.filter(func(enemy: Dictionary) -> bool: return enemy["required"])
	check(prior.size() == 3, "the first marked wave must still be cleared")
	scene.combat._damage_enemy(extra, extra["pos"], 99)
	var emplacement: Dictionary = scene.combat.crossfire_turrets.values()[0]
	scene.combat._damage_enemy(emplacement, emplacement["pos"], 99)
	for enemy in prior:
		scene.combat._damage_enemy(enemy, enemy["pos"], 99)
	scene._finish_objective(scene.room["tasks"][1], false)
	scene._finish_objective(scene.room["tasks"][2], false)
	check(scene.middle_snapshot.is_empty(), "finishing the third objective alone cannot save an unsafe position")
	scene.pilot.respawn(scene.room["midpoint"][1])
	for frame in range(5):
		await physics_frame
	scene.protection = 1.0
	scene._tick_middle_checkpoint()
	check(scene.middle_snapshot.is_empty(), "the checkpoint waits after a fresh hit")
	scene.protection = 0.0
	scene._tick_middle_checkpoint()
	check(scene.objective == 3 and Progress.middle_checkpoint()["defeated"].size() == 5
		and Progress.scrap_count() == 13 and scene.radio_key == "REVIEW_MIDPOINT_SAVED",
		"the safe midpoint stores the stage, all cleared defenders and reserved scrap")
	scene.pilot.respawn(Journey.ROUTE_BENCH)
	scene.set_physics_process(true)
	Input.action_press("interact")
	for frame in range(3):
		await physics_frame
	Input.action_release("interact")
	scene.set_physics_process(false)
	check(scene.pulse_bench.overlay.visible and paused and scene.scrap == 13,
		"previewing the final upgrade holds the midpoint resources until confirmation")
	scene.pulse_bench.confirm.pressed.emit()
	check(scene.weapon == 3 and scene.scrap == 8 and Progress.scrap_count() == 8,
		"a later upgrade debits midpoint resources without erasing the saved stage")
	scene.combat.charge_shots = 6
	scene.health = 1
	scene._recover()
	await physics_frame
	check(scene.objective == 3 and scene.weapon == 3 and scene.scrap == 8 and scene.health == Journey.MAX_HP
		and scene.combat.charge_shots == 0 and scene.stage_platform.powered and scene.section_gates[1].disabled
		and not scene.section_gates[2].disabled and scene.combat.supplies.is_empty(),
		"retry restores the midpoint and routing, keeps paid upgrades and resets temporary power")
	check(not scene.combat.enemies.any(func(enemy: Dictionary) -> bool: return enemy["id"] == extra["id"])
		and scene.combat.crossfire_turrets.values().any(func(enemy: Dictionary) -> bool: return enemy["hp"] == 0),
		"cleared patrols and emplacements cannot be farmed from the saved midpoint")
	var resume := Progress.middle_checkpoint()
	scene._load_room(scene.index, -1, {"step": 1})
	check(scene.objective == 0 and scene.pilot.position == Journey.START and not scene.stage_platform.powered,
		"an absent or mismatched phase falls back to the entrance")
	scene._load_room(scene.index, -1, resume)
	check(scene.objective == 3 and scene.pilot.position == scene.room["midpoint"][1],
		"the snapshot rebuilds the checkpoint state from scratch")


func test_review_emp() -> void:
	await load_room("03-3")
	scene.set_physics_process(false)
	scene._finish_objective(scene.room["tasks"][0], false)
	scene.pilot.respawn(Vector2(863, Journey.FLOOR))
	scene._process(.016)
	check(str(scene.gear_tip.text).contains("4") and scene.combat.required_enemies() == 0,
		"EMP tutorial gives a choice of controls and imposes no module gate")
	scene.loadout = 0
	var select := InputEventJoypadButton.new()
	select.button_index = JOY_BUTTON_DPAD_LEFT
	select.pressed = true
	scene._unhandled_input(select)
	check(scene.loadout == 3 and scene.combat.loadout == 3, "the tutorial loadout is reachable with the controller D-pad")
	var guard: Dictionary = scene.combat.enemies.filter(func(enemy: Dictionary) -> bool: return enemy["kind"] == &"shield_guard")[0]
	guard["clock"] = .28
	var hp: int = guard["hp"]
	var front := Vector2(guard["pos"]) - Vector2(21, 0)
	scene.combat._apply_enemy_hit(guard, front, 4)
	check(guard["hp"] == hp, "the raised shield repels a frontal pulse")
	scene.combat._friendly_impact({"gear": 3, "power": 3}, front)
	check(scene.emp_seen and scene.emp_feedback > 0 and scene.combat._shield_open(guard),
		"EMP interrupts the active shield and produces its first-use feedback")
	hp = guard["hp"]
	scene.combat._apply_enemy_hit(guard, front, 4)
	check(guard["hp"] == hp - 4, "switching back to the pulse tool takes advantage of the interrupted defense")
	scene._recover()
	check(scene.emp_seen and scene.emp_feedback == 0, "retry does not repeat the EMP success tutorial")


func test_review_tracking() -> void:
	var scenarios := [
		["02-4", Colossus.PERIOD * 3 + Journey.ARENA_START, Colossus.PERIOD * 4 + .10],
		["05-4", Colossus.PERIOD * 2 + Journey.ARENA_START, Colossus.PERIOD * 2 + Journey.ARENA_STOP + .10],
		["06-3", Colossus.PERIOD + Journey.ARENA_START + .6, Colossus.PERIOD * 2 + .10],
	]
	for scenario: Array in scenarios:
		await load_room(scenario[0])
		scene.set_physics_process(false)
		scene.pilot.respawn(Vector2(850, Journey.FLOOR))
		scene._finish_objective(scene.room["tasks"][0], false)
		scene.colossus_clock = scenario[1]
		scene._tick_tracking_strike(Journey.TRACK_DELAY + .05)
		check(scene.strike_time < 0.0, "%s defers tracking during the primary pattern or its pause" % scenario[0])
		scene.colossus_clock = scenario[2]
		var lingering := scene._arena_shell(Vector2(2000, 515), Vector2(-350, 0), 0, Color.WHITE)
		scene._tick_tracking_strike(.02)
		check(scene.strike_time < 0.0, "%s waits for live boss projectiles" % scenario[0])
		scene.combat.bolts.erase(lingering)
		scene._tick_tracking_strike(.02)
		check(scene.strike_time == 0.0, "%s starts the tracked strike on a clear beat" % scenario[0])
		var phase := scene.colossus_clock
		scene.frost_time = 2.0
		for frame in range(76):
			if frame == 12:
				Input.action_press("move_right")
			scene._physics_process(1.0 / 60.0)
			await physics_frame
		Input.action_release("move_right")
		check(scene.health == Journey.MAX_HP and scene.strike_time < 0.0
			and absf(scene.colossus_clock - phase) < .08 and scene.pilot.position.x > 980,
			"%s reserves an actual unhurt sidestep even at frost speed" % scenario[0])


func test_review_escape_retry() -> void:
	await load_room("06-5")
	for step in range(3):
		scene._finish_objective(scene.room["tasks"][step], false)
	check(scene.escape_timer == 38 and scene.evacuees.size() == 5, "opening the pressure lock starts the evacuation timer")
	scene.escape_timer = .001
	scene._physics_process(.016)
	await physics_frame
	await physics_frame
	check(scene.objective == 2 and scene.escape_timer == -1 and scene.evacuees.is_empty()
		and scene.health == Journey.MAX_HP,
		"running out of pressure restores the airlock checkpoint and permits another attempt")


func test_cargo_relay_routes() -> void:
	await load_room("01-2")
	scene.set_physics_process(false)
	scene.weapon = 1
	scene._finish_objective(scene.room["tasks"][0], false)
	var turret: Dictionary = scene.combat.enemies.filter(func(enemy: Dictionary) -> bool:
		return enemy["kind"] == &"cargo_turret")[0]
	var prior_parts := scene.scrap
	scene.pilot.respawn(Vector2(638, Journey.FLOOR))
	for frame in range(5):
		await physics_frame
	Input.action_press("jump")
	Input.action_press("move_right")
	for frame in range(9):
		await physics_frame
	check(not scene.pilot.is_on_floor(), "the cargo route starts a normal moving jump")
	Input.action_press("fire")
	for frame in range(24):
		scene.combat.tick(1.0 / 60, -1, scene.weapon)
		await physics_frame
		if turret.get("offline", false):
			break
	Input.action_release("jump")
	Input.action_release("move_right")
	Input.action_release("fire")
	check(turret.get("offline", false) and not scene.combat.relay_target.has_area()
		and scene.scrap == prior_parts and scene.combat.supplies.is_empty(),
		"a grade-one pulse shot in mid-air kills power at the relay without granting loot")
	scene._recover()
	scene.set_physics_process(false)
	check(scene.objective == 1 and scene.combat.relay_target == scene.cargo_relay and scene.stage_platform.powered,
		"the near-bank checkpoint resets the relay and restores power to the rail")
	var tread: Vector3 = scene.room["cargo_treads"][0]
	scene.pilot.respawn(Vector2((tread.x + tread.y) * .5, tread.z))
	scene.pilot.portrait.flip_h = false
	Input.action_press("aim_up")
	Input.action_press("fire")
	for frame in range(110):
		scene.combat.tick(1.0 / 60, -1, 1)
		if not scene.combat.enemies.any(func(enemy: Dictionary) -> bool: return enemy["kind"] == &"cargo_turret"):
			break
		await physics_frame
	Input.action_release("aim_up")
	Input.action_release("fire")
	check(not scene.combat.enemies.any(func(enemy: Dictionary) -> bool: return enemy["kind"] == &"cargo_turret")
		and not scene.combat.relay_target.has_area() and not scene.combat.supplies.is_empty(),
		"the lower route can destroy the cargo turret with the basic gun and earn normal loot")


func test_salvage_return_deck() -> void:
	await load_room("03-1A")
	scene.set_physics_process(false)
	for step in range(3):
		scene._finish_objective(scene.room["tasks"][step], false)
	var lane: Rect2 = scene.field_hazards.back()[0]
	var left_post := scene._crossfire_muzzle(lane, true)
	var right_post := scene._crossfire_muzzle(lane, false)
	check(scene.combat.crossfire_turrets.has(left_post) and scene.combat.crossfire_turrets.has(right_post),
		"opposing emplacements cover both banks of the widened salvage crossing")
	var return_deck := scene.combat._wall_between(Vector2(1551, 597), Vector2(1551, 665))
	check(return_deck.is_empty(), "the old catch deck cannot bypass the required moving first platform")
	# Collision/input fixture only: live crossfire and enemy attacks are covered separately.
	scene.combat.set_physics_process(false)
	scene.combat.enemies.clear()
	scene.combat.bolts.clear()
	scene.field_hazards = []
	for action in ["move_left", "move_right", "jump", "sprint", "prone", "fire"]:
		Input.action_release(action)
	scene.pilot.respawn(scene.room["midpoint"][1])
	for frame in range(6):
		await physics_frame
	Input.action_press("jump")
	for frame in range(190):
		var distance: float = scene.stage_platform.position.x - scene.pilot.position.x
		Input.action_release("move_left")
		Input.action_release("move_right")
		if absf(distance) > 18.0:
			Input.action_press("move_right" if distance > 0.0 else "move_left")
		if frame == 38:
			Input.action_release("jump")
		await physics_frame
		if frame > 22 and scene.pilot.is_on_floor() and absf(scene.pilot.position.y - scene.stage_platform.position.y) < 6.0:
			break
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("jump")
	check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - scene.stage_platform.position.y) < 6.0,
		"actual jump boards the original moving first platform")
	for frame in range(380):
		if scene.stage_platform.position.distance_to(scene.stage_platform.berth) < 1.0 and scene.pilot.is_on_floor():
			break
		await physics_frame
	check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - scene.stage_platform.position.y) < 6.0,
		"the first platform physically carries its rider to the far berth")
	for target in [Vector2(2135, 520), Vector2(2540, 535), Vector2(2945, 590)]:
		Input.action_press("move_right")
		Input.action_press("sprint")
		Input.action_press("jump")
		for frame in range(170):
			if frame == 38:
				Input.action_release("jump")
			if absf(scene.pilot.position.x - target.x) < 13.0:
				Input.action_release("move_right")
			await physics_frame
			if frame > 22 and scene.pilot.is_on_floor():
				break
		Input.action_release("move_right")
		Input.action_release("jump")
		Input.action_release("sprint")
		for frame in range(5):
			await physics_frame
		check(scene.pilot.is_on_floor() and absf(scene.pilot.position.x - target.x) < 30.0 and absf(scene.pilot.position.y - target.y) < 6.0,
			"the widened crossing physically lands on the next required tread or bank: " + str(target))


func test_mirror_power_route() -> void:
	await load_room("04-2")
	scene.set_physics_process(false)
	for step in range(3):
		scene._finish_objective(scene.room["tasks"][step], false)
	var bridge := scene.stage_platform
	var lane: Rect2 = scene.field_hazards.back()[0]
	check(bridge.powered and not scene._crossfire_suppressed(lane), "the prism initially powers the bridge while its guns are live")
	bridge.elapsed = bridge.period * .5
	await physics_frame
	await physics_frame
	check(not bridge.deck.disabled, "the powered light bridge forms a physical deck")
	scene.pilot.respawn(scene.room["optical_switch"])
	var bridge_time := bridge.elapsed
	scene.combat._spawn_bolt(Vector2(2000, 552), Vector2(510, 0), false, 1)
	var airborne_shot: Dictionary = scene.combat.bolts.back()
	airborne_shot["crossfire_lane"] = lane
	scene.set_physics_process(true)
	Input.action_press("interact")
	await physics_frame
	await physics_frame
	Input.action_release("interact")
	scene.set_physics_process(false)
	await physics_frame
	await physics_frame
	check(scene.optical_suppression and bridge.deck.disabled and scene._crossfire_suppressed(lane),
		"rotating the local switch stops fire and releases the bridge")
	check(absf(bridge.elapsed - bridge_time) < .09 and scene.combat.bolts.has(airborne_shot),
		"the splitter pauses the bridge phase and lets airborne shots finish")
	for enemy in scene.combat.enemies.duplicate():
		if enemy["required"]:
			scene.combat._damage_enemy(enemy, enemy["pos"], 90)
	scene.pilot.respawn(scene.room["midpoint"][1])
	for frame in range(7):
		await physics_frame
	scene._tick_middle_checkpoint()
	scene._recover()
	check(scene.objective == 3 and scene.optical_suppression and not scene.stage_platform.powered
		and scene.mirror_angles == [1, 2, 1] and scene.combat.required_enemies() == 0,
		"the mirror checkpoint preserves the selected route, completed mirrors and cleared defenders")


func test_heater_convoy() -> void:
	await load_room("05-3A")
	scene.set_physics_process(false)
	for step in range(2):
		scene._finish_objective(scene.room["tasks"][step], false)
	var cart := scene.stage_platform
	cart.elapsed = 1.18
	scene._tick_convoy()
	check(cart.stalled and scene.radio_key == "CONVOY_BLOCKED", "the live repair crawler stalls the heater beside the gap")
	var halted := cart.elapsed
	await physics_frame
	await physics_frame
	check(cart.elapsed == halted and cart.warms(cart.position), "a stalled car holds its position and remains a heat source")
	scene.pilot.respawn(cart.position)
	Input.action_press("interact")
	scene._tick_interaction(.72)
	Input.action_release("interact")
	scene._tick_convoy()
	check(scene.convoy_repaired and not cart.stalled, "holding the maintenance control restarts the car during combat")
	for frame in range(210):
		if cart.elapsed == cart.period:
			break
		await physics_frame
	check(cart.position.is_equal_approx(cart.berth), "the heater reaches the far berth and stays there")
	scene._finish_objective(scene.room["tasks"][2], false)
	for enemy in scene.combat.enemies.duplicate():
		if enemy["required"]:
			scene.combat._damage_enemy(enemy, enemy["pos"], 90)
	scene.pilot.respawn(scene.room["midpoint"][1])
	for frame in range(6):
		await physics_frame
	scene._tick_middle_checkpoint()
	check(scene.middle_snapshot.is_empty(), "passengers must reach safety before the convoy checkpoint saves")
	scene._tick_evacuation(6.0)
	scene._tick_middle_checkpoint()
	scene._recover()
	check(scene.objective == 3 and scene.stage_platform.position.is_equal_approx(cart.berth)
		and scene._evacuated() == 3 and scene.combat.required_enemies() == 0,
		"recovery keeps the heater docked and the three groups evacuated")


func test_port_defense() -> void:
	await load_room("E-00")
	scene.set_physics_process(false)
	check(scene.combat.enemies.size() == 4 and scene.combat.required_enemies() == 0,
		"quarantine entry has dormant installations but no attack wave")
	scene._finish_objective(scene.room["tasks"][0], false)
	var first: Dictionary = scene.combat.enemies.filter(func(enemy: Dictionary) -> bool: return enemy.get("wave", 0) == 1)[0]
	scene.combat._friendly_impact({"power": 4}, scene.combat.relay_target.get_center())
	check(first.get("offline", false) and scene.combat.required_enemies() == 0 and scene.combat.supplies.is_empty(),
		"the power relay neutralizes the first tracker without dropping a kill reward")
	scene._recover()
	scene._finish_objective(scene.room["tasks"][0], false)
	first = scene.combat.enemies.filter(func(enemy: Dictionary) -> bool: return enemy.get("wave", 0) == 1)[0]
	scene.combat._damage_enemy(first, first["pos"], 90)
	check(scene.combat.required_enemies() == 0 and not scene.combat.relay_target.has_area() and not scene.combat.supplies.is_empty(),
		"destroying the first tracker also opens the outer route and drops normal loot")
	scene._finish_objective(scene.room["tasks"][1], false)
	scene.pilot.respawn(scene.room["midpoint"][1])
	for frame in range(8):
		await physics_frame
	scene._tick_middle_checkpoint()
	scene._recover()
	check(scene.objective == 2 and scene.combat.relay_target.has_area() and Progress.checkpoint() == scene.index,
		"the Earth checkpoint restores the signal lock at the new stable area ID")
	scene.combat._friendly_impact({"power": 4}, scene.combat.relay_target.get_center())
	check(scene.port_signal_cut and scene.combat.required_enemies() == 2 and scene._crossfire_suppressed(scene.field_hazards.back()[0]),
		"cutting the signal silences its guns and marks the remaining pursuit drones")


func test_countdown_checkpoint() -> void:
	await load_room("06-5")
	scene.set_physics_process(false)
	for step in range(2):
		scene._finish_objective(scene.room["tasks"][step], false)
		for enemy in scene.combat.enemies.duplicate():
			if enemy["required"]:
				scene.combat._damage_enemy(enemy, enemy["pos"], 90)
	scene.pilot.respawn(scene.room["midpoint"][1])
	for frame in range(6):
		await physics_frame
	scene._tick_middle_checkpoint()
	check(Progress.middle_checkpoint().get("step", -1) == 2 and scene.escape_timer < 0.0,
		"the last rendezvous saves the airlock approach before starting its timer")
	scene._finish_objective(scene.room["tasks"][2], false)
	scene.escape_timer = .001
	scene._physics_process(.016)
	await physics_frame
	await physics_frame
	check(scene.objective == 2 and scene.escape_timer < 0.0 and scene.evacuees.is_empty()
		and scene.section_gates[1].disabled and not scene.section_gates[2].disabled,
		"a failed countdown returns to the saved airlock with the correct doors")


func test_module_comparisons() -> void:
	await load_room("E-00")
	scene.set_physics_process(false)
	scene.weapon = 2
	scene.scrap = 30
	scene.tuned_modules = 0
	scene.saved_scrap = scene.scrap
	for slot in range(1, 5):
		scene.loadout = slot
		scene.combat.loadout = slot
		var base: Texture2D = scene.combat.gear_texture(slot, 1)
		var second: Texture2D = scene.combat.gear_texture(slot, 2)
		var third: Texture2D = scene.combat.gear_texture(slot, 3)
		check(base != second and second != third and base.get_size() == third.get_size()
			and scene.combat.GEAR_TUNED[slot - 1].get_size() == third.get_size(),
			"module %d has three different housings and one registered fitting at the same scale" % slot)
		var bench := scene.pulse_bench
		var before := scene.scrap
		bench.start(scene.weapon, before, 5, slot)
		check(paused and bench.specialized and bench.cards[1].text != bench.cards[3].text,
			"module %d shows different before-and-after tuning effects" % slot)
		bench.mode.pressed.emit()
		check(not bench.specialized and bench.next_level == 3 and bench.cards[1].text != bench.cards[3].text,
			"module %d can also compare its next shared firepower level" % slot)
		bench.mode.pressed.emit()
		bench.confirm.pressed.emit()
		bench.confirm.pressed.emit()
		check(not paused and scene.weapon == 2 and scene.scrap == before - 5 and (Progress.tuned_modules() & (1 << slot)) != 0,
			"module %d tuning costs five parts once and preserves the existing firepower level" % slot)


func test_independent_aim() -> void:
	await load_room("01-2")
	scene.set_physics_process(false)
	scene.combat.enemies.clear()
	scene.pilot.respawn(Vector2(390, Journey.FLOOR))
	scene.pilot.portrait.flip_h = false
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_LEFT
	trigger.axis_value = 1.0
	check(InputMap.event_is_action(trigger, "aim_lock"), "the left trigger is bound to aim lock")
	Input.action_press("aim_lock")
	Input.action_press("move_left")
	for frame in range(20):
		await physics_frame
	check(scene.pilot.position.x < 328 and not scene.pilot.portrait.flip_h and scene.pilot.aim_locked,
		"the pilot walks backward while facing the original direction")
	Input.action_press("aim_up")
	scene.combat.aim = scene.combat._aim_direction()
	scene.combat._fire(1)
	var bolt: Dictionary = scene.combat.bolts.back()
	check(bolt["velocity"].x > 0 and bolt["velocity"].y < 0
		and Vector2(bolt["pos"]).is_equal_approx(scene.combat._muzzle(scene.combat._weapon_position(), scene.combat.aim)),
		"backpedaling with diagonal aim fires from the same main-hand muzzle")
	Input.action_release("aim_up")
	Input.action_press("aim_left")
	await physics_frame
	await physics_frame
	check(scene.pilot.portrait.flip_h and scene.combat._aim_direction().x < 0.0,
		"the right-stick horizontal direction can steer the lock independently")
	Input.action_release("aim_left")
	Input.action_release("aim_lock")
	Input.action_release("move_left")


func measure_chamber_jump(x: float) -> Vector2:
	scene.pilot.respawn(Vector2(x, Journey.FLOOR))
	for frame in range(6):
		await physics_frame
	Input.action_press("jump")
	var duration := 0
	var apex := Journey.FLOOR
	for frame in range(170):
		await physics_frame
		apex = minf(apex, scene.pilot.position.y)
		duration += 1
		if frame > 8 and scene.pilot.is_on_floor():
			break
	Input.action_release("jump")
	await physics_frame
	return Vector2(duration, Journey.FLOOR - apex)


func test_low_gravity_chambers() -> void:
	await load_room("03-3A")
	scene.set_physics_process(false)
	var normal := await measure_chamber_jump(156)
	var chamber := await measure_chamber_jump(408)
	check(chamber.x > normal.x + 18 and absf(chamber.y - normal.y) < 8.0,
		"the marked chamber extends flight time while preserving the ordinary jump height")
	scene.pilot.respawn(Vector2(2124, Journey.FLOOR))
	for frame in range(6):
		await physics_frame
	Input.action_press("move_right")
	Input.action_press("jump")
	for frame in range(105):
		if scene.pilot.position.x > 2460:
			break
		await physics_frame
	Input.action_release("move_right")
	Input.action_release("jump")
	for frame in range(100):
		if scene.pilot.is_on_floor():
			break
		await physics_frame
	check(scene.pilot.is_on_floor() and scene.pilot.position.x > 2448
		and not scene.pilot.in_low_gravity(), "the combat gap can be jumped and gravity returns beyond the marked doors")


func test_twin_arms() -> void:
	await load_room("03-4")
	scene.set_physics_process(false)
	scene.pilot.respawn(Vector2(700, Journey.FLOOR))
	scene._physics_process(.016)
	check(scene.combat.arena_parts.size() == 2 and scene.twin_arm_health == [Journey.TWIN_ARM_HEALTH, Journey.TWIN_ARM_HEALTH],
		"the two visible arm sprites have separate target rectangles and full health")
	var core := scene.boss_health
	var left := scene.combat.arena_parts[0].get_center()
	for shot in range(ceili(Journey.TWIN_ARM_HEALTH / 4.0)):
		scene.combat._friendly_travel({"power": 4}, left - Vector2(145, 0), left)
	check(scene.boss_health == core and scene.twin_arm_health == [0, Journey.TWIN_ARM_HEALTH]
		and scene.twin_arms[0].get_parent() == scene.world and not scene.combat.arena_parts[0].has_area(),
		"a grade-one pulse can sever the arm without draining the core or the opposite side")
	scene.colossus_clock = 3.0 * Colossus.PERIOD + Journey.ARENA_START + .2
	scene.strike_x = scene.landmark.position.x
	check(scene._arena_zones().size() == 1 and scene._arena_zones()[0].get_center().x > scene.landmark.position.x,
		"the surviving right arm supplies the only live pincer lane")
	scene.colossus_clock = Colossus.PERIOD + Journey.ARENA_START + .13
	scene.strike_x = scene.landmark.position.x - 225
	check(scene._arena_zones().is_empty(), "the disabled arm cannot slam its side")
	scene.strike_x = scene.landmark.position.x + 225
	check(scene._arena_zones().size() == 1, "the opposite arm can still slam")
	scene._recover()
	check(scene.twin_arm_health == [Journey.TWIN_ARM_HEALTH, Journey.TWIN_ARM_HEALTH] and scene.boss_health == core,
		"an arena retry restores both factory arms and the original core health")


func test_buffer_capacitor() -> void:
	await load_room("03-3A")
	scene.operations.erase("buffer")
	scene.pilot.buffer_installed = false
	scene.pilot.buffer_charged = false
	scene.pilot.respawn(scene.room["buffer_station"])
	scene.set_physics_process(true)
	Input.action_press("interact")
	await physics_frame
	await physics_frame
	Input.action_release("interact")
	scene.set_physics_process(false)
	check(Progress.operations().get("buffer", false) and scene.pilot.buffer_charged,
		"the optional capacitor is installed and saved with the normal interaction")
	scene._damage(2, &"")
	check(scene.health == Journey.MAX_HP - 1 and not scene.pilot.buffer_charged,
		"one heavy hit consumes the buffer and still deals the remaining damage")
	scene.protection = 0.0
	scene._damage(1, &"")
	check(scene.health == Journey.MAX_HP - 2, "the spent buffer cannot absorb a second hit")
	scene._recover()
	check(scene.pilot.buffer_installed and scene.pilot.buffer_charged and scene.health == Journey.MAX_HP,
		"restoring the checkpoint recharges the saved capacitor")


func test_corona_consequences() -> void:
	for upper in [true, false]:
		await load_room("06-1")
		scene.set_physics_process(false)
		scene._finish_objective(scene.room["tasks"][0], false)
		var chosen: Array = scene.room["alternate"] if upper else scene.room["tasks"][1]
		scene._finish_objective(chosen, upper)
		for enemy in scene.combat.enemies.duplicate():
			if enemy["required"]:
				scene.combat._damage_enemy(enemy, enemy["pos"], 99)
		scene.pilot.respawn(scene.room["midpoint"][1])
		for frame in range(6):
			await physics_frame
		scene._tick_middle_checkpoint()
		scene._recover()
		var choice := "uplink" if upper else "perimeter"
		check(scene.objective == 2 and Progress.operations().get("corona_route") == choice
			and scene.alternate.modulate == (Journey.SAFE if upper else Color.WHITE),
			"%s choice resumes with the corresponding console and gate state" % choice)
		scene._advance()
		check(scene._route_stops_gun(upper) and not scene._route_stops_gun(not upper)
			and scene._route_stops_hazard(&"ceiling_flame" if upper else &"spikes"),
			"%s choice changes the actual gun and trap coverage in the next area" % choice)
		var field: Array = scene.field_hazards[0]
		var lane: Rect2 = field[0]
		for high in [false, true]:
			scene.combat.bolts.clear()
			scene.clock = Journey.CROSSFIRE_FIRE - field[2] + .007
			if high:
				scene.clock += Journey.CROSSFIRE_HALF_PERIOD
			scene._tick_hazards(.016)
			var launched := scene.combat.bolts.any(func(bolt: Dictionary) -> bool:
				return bolt.get("crossfire_lane") == lane)
			check(launched == (high != upper), "%s route leaves only the other cannon firing" % choice)
		await load_room("06-5")
		check(scene._route_stops_hazard(&"ceiling_steam" if upper else &"arc"),
			"%s choice still changes the escape encounter" % choice)


func deploy(kind: StringName) -> Dictionary:
	scene.combat.enemies.clear()
	scene.combat.bolts.clear()
	scene.combat.deploy([[kind, 850.0, 0.0, 30]])
	return scene.combat.enemies[0]


func check(condition: bool, description: String) -> void:
	if condition:
		print("PASS ", description)
	else:
		push_error("FAIL " + description)
		quit(1)
		assert(false, description)
