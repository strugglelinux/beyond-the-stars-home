extends SceneTree

const Dock = preload("res://dock.gd")
const PREFERENCES := "user://preferences.cfg"
var dock: Dock
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if not ProjectSettings.get_setting("application/config/name").ends_with(" [validation]"):
		push_error("Run the test in a copy of the project with a validation-only save directory.")
		quit(1)
		return
	if FileAccess.file_exists(Dock.SAVE_PATH):
		DirAccess.remove_absolute(Dock.SAVE_PATH)
	var language := root.get_node("Language")
	if FileAccess.file_exists(PREFERENCES):
		DirAccess.remove_absolute(PREFERENCES)
	language.load_preferences()
	dock = load("res://dock.tscn").instantiate()
	root.add_child(dock)
	var explosions: Array[bool] = []
	dock.combat.exploded.connect(func(_at: Vector2, heavy: bool) -> void: explosions.append(heavy))
	await frames(10)
	check(dock.stage == 0 and not dock.gate_collision.disabled, "starts with closed gate")
	check(background_music_is_looping(),
		"dock music is selected and looped")
	var source: AudioStreamWAV = dock.sound.BACKGROUND_MUSIC
	check(source.resource_path == "res://audio/TechTalk.wav" and source.get_length() > 90,
		"the dock uses the supplied TechTalk track")
	check(background_music_is_looping(), "chapter music loops from the beginning")
	check(TranslationServer.get_locale() == "en" and dock.goal.text.begins_with("Pick up"), "first launch defaults to English")
	dock.language_picker.item_selected.emit(1)
	check(TranslationServer.get_locale() == "zh_CN" and dock.goal.text.begins_with("拾取"), "selecting Chinese immediately updates the objective")
	check(dock.checkpoint_labels[0].text == "检查点 01", "formatted world markers update too")
	TranslationServer.set_locale("en")
	language.load_preferences()
	check(TranslationServer.get_locale() == "zh_CN" and dock.language_picker.selected == 1, "preferences reload the saved locale")
	dock.language_picker.item_selected.emit(0)
	check(TranslationServer.get_locale() == "en" and dock.goal.text.begins_with("Pick up"), "language can switch back to English")
	check(dock.player.portrait.animation == &"idle", "standing starts the idle clip")
	Input.action_press("move_right")
	await frames(14)
	var first_walk_frame := dock.player.portrait.frame
	await frames(12)
	check(dock.player.portrait.animation == &"walk" and dock.player.portrait.frame != first_walk_frame, "walking changes sprite frames")
	check(dock.sound.boots.stream != null and dock.sound.boots.stream.resource_path.contains("walk_"), "walking animation triggers the recorded walk samples")
	Input.action_press("sprint")
	await frames(12)
	check(dock.player.portrait.animation == &"run" and dock.player.velocity.x > dock.player.WALK_SPEED, "sprint switches clip and increases speed")
	await frames(7)
	check(dock.sound.boots.stream.resource_path.contains("run_"), "sprinting triggers different boot samples")
	Input.action_release("sprint")
	Input.action_release("move_right")
	await move_to(405)
	Input.action_press("sprint")
	await leap_to(660)
	Input.action_release("sprint")
	check(dock.player.position.x > 575 and dock.player.is_on_floor(), "sprint jump clears the first gap")
	check(dock.weapon == 1, "walking through the maintenance shelf equips the pulse tool")
	dock._restore("NOTICE_RESTORE")
	await frames(3)
	var left := InputEventKey.new()
	left.physical_keycode = KEY_A
	left.pressed = true
	Input.parse_input_event(left)
	await frames(155)
	left = InputEventKey.new()
	left.physical_keycode = KEY_A
	left.pressed = false
	Input.parse_input_event(left)
	await frames(6)
	check(dock.player.position.x >= 40.0 and dock.player.is_on_floor(), "holding A stops inside the left camera edge")
	await move_to(405)
	var jump_audio: Array[StringName] = []
	dock.player.jumped.connect(func() -> void:
		if dock.sound.takeoff.playing:
			jump_audio.append(&"takeoff"))
	dock.player.landed.connect(func(_impact: float) -> void:
		if dock.sound.landing.playing:
			jump_audio.append(&"landing"))
	var jump_clips := await leap_to(640)
	for clip in [&"takeoff", &"rise", &"fall", &"land"]:
		check(jump_clips.has(clip), "jump plays %s clip" % clip)
	check(dock.player.position.x > 575 and dock.player.is_on_floor(), "first gap can be jumped")
	check(jump_audio == [&"takeoff", &"landing"], "one takeoff and one landing sound play during a full jump")
	check(dock.sound.hazard.stream == null, "clearing the pit does not trigger trap audio")
	await move_to(698)
	await leap_to(880)
	check(absf(dock.player.position.y - 482) < 3, "upper service platform is reachable")
	await repair()
	check(dock.stage == 1 and not dock.gate_collision.disabled, "A repair advances objective")
	jump_audio.clear()
	await move_to(1265)
	check(jump_audio == [&"landing"], "stepping off the service platform plays only the landing sound")
	check(dock.checkpoint == 1 and FileAccess.file_exists(Dock.SAVE_PATH), "first checkpoint is written to disk")
	jump_audio.clear()
	await move_to(1550)
	await frames(42)
	check(dock.stage == 1 and absf(dock.player.position.x - 1265) < 5, "fall restores checkpoint and repair progress")
	check(dock.sound.hazard.stream.resource_path.ends_with("trap_pit.wav"), "falling into the pit selects its falling impact sound")
	check(jump_audio.is_empty(), "falling into the pit and respawning do not play normal jump sounds")
	await move_to(1460)
	await leap_to(1685)
	await move_to(1815)
	await repair()
	check(dock.stage == 1, "the scout blocks the power console until disabled")
	check(background_music_is_looping(), "entering combat retains the chapter loop")
	await fight_wave([1815], true)
	check(explosions.count(false) == 2 and blast_active("enemy_explosion"), "both scouts trigger an audible explosion")
	check(dock.sound.music.playing, "clearing combat retains the chapter loop")
	await repair()
	await frames(2)
	check(dock.stage == 3 and dock.gate_collision.disabled, "B repair opens the gate without a second hold")
	await move_to(2085)
	await frames(40)
	check(dock.stage == 3 and dock.gate_collision.disabled and dock.shutter.position.y < -300, "gate opens and removes collision")
	await move_to(2420)
	check(dock.checkpoint == 2, "passed gate activates second checkpoint")
	check(not dock.bulkheads[0].get_child(0).disabled, "freight bulkhead is locked")
	await fight_wave([2420, 2750, 2950, 3080])
	await at_console(3390)
	check(dock.stage == 3, "freight door stays closed until the upper breaker is repaired")
	check(dock.combat.enemies.size() == 1 and dock.combat.enemies[0].get("ceiling", false),
		"clearing the floor leaves the freight cannon active")
	await repair_relay(3)
	check(dock.combat.enemies.is_empty() and dock.combat.disabled_cannon != Vector2.ZERO,
		"the freight breaker powers down the overhead cannon")
	await at_console(3390)
	check(dock.stage == 4 and dock.checkpoint == 3, "freight battle releases bulkhead and creates a checkpoint")
	check(dock.scrap >= 3, "disabled security units award upgrade parts")
	var before_parts: int = dock.scrap
	await at_console(3665)
	check(paused and dock.pulse_bench.overlay.visible and dock.weapon == 1 and dock.scrap == before_parts,
		"the dock workbench pauses the game and previews before spending parts")
	dock.pulse_bench.close.pressed.emit()
	check(not paused and dock.weapon == 1 and dock.scrap == before_parts, "canceling the preview leaves the purchase untouched")
	await at_console(3665)
	var confirm := InputEventJoypadButton.new()
	confirm.button_index = JOY_BUTTON_X
	confirm.pressed = true
	dock.pulse_bench._input(confirm)
	dock.pulse_bench._input(confirm)
	check(not paused and dock.scrap == before_parts - 3, "one controller confirmation pays the upgrade price once")
	check(dock.weapon == 2, "upgrade bench increases pulse power")
	dock._restore("NOTICE_RESTORE")
	await frames(4)
	check(dock.weapon == 2 and dock.stage == 4, "checkpoint remembers the purchased upgrade")
	# Place the pilot in the live warning lanes and advance normal physics.
	var prior_health := dock.health
	dock.player.respawn(Vector2(3710, 508))
	await frames(32)
	check(dock.health == prior_health - 1 and dock.sound.hazard.stream.resource_path.ends_with("trap_spikes.wav"),
		"landing on spikes plays the metal hit and damage is not retriggered every frame")
	dock.player.respawn(Vector2(3820, 590))
	dock.combat.age = 2.2
	dock.hit_protection = 0
	await frames(10)
	check(dock.health == prior_health - 2 and dock.sound.hazard.stream.resource_path.ends_with("trap_flame.wav"),
		"entering a live jet plays the flame sound")
	await test_prone_shot()
	await fight_wave([3940, 4225, 4745])
	dock.combat.bolts.clear()
	dock.health = Dock.MAX_HEALTH
	await test_upper_arc()
	await repair_relay(4)
	check(not dock.combat.overhead_power, "repairing the coolant relay disables the gantry arc")
	await at_console(5070)
	check(dock.stage == 5 and dock.checkpoint == 4, "coolant interlock releases with the wave cleared")
	await fight_wave([5300, 5610, 5880, 6150])
	await repair_relay(5)
	await at_console(6440)
	check(dock.stage == 5 and dock.relay_online, "the lift is online but the live overhead cannon holds the launch interlock")
	await fight_ceiling_cannon()
	await at_console(6440)
	check(dock.stage == 6 and dock.checkpoint == 5, "security interlock reaches the boss checkpoint")
	await at_console(6845)
	dock.pulse_bench.confirm.pressed.emit()
	check(dock.weapon == 3, "enough salvage is available for the third tier")
	test_drill_turns()
	test_ceiling_jet()
	check(dock.combat.boss_hp == Dock.Combat.BOSS_HEALTH and int(dock.boss_meter.max_value) == Dock.Combat.BOSS_HEALTH,
		"the drill and its health bar start at the increased maximum")
	dock.player.respawn(Vector2(7100, 590))
	dock.player.portrait.flip_h = false
	Input.action_press("fire")
	var phases: Dictionary = {}
	var drill_cues: Array[StringName] = []
	dock.combat.drill_sound.connect(func(_at: Vector2, cue: StringName) -> void:
		drill_cues.append(cue)
		check(blast_active("drill_" + cue), "boss " + cue + " triggers its assigned audio"))
	var phase_music: Dictionary = {}
	var phase_health: Dictionary = {}
	var seen_wreck_before_clearance := false
	var heard_pause_for_blast := false
	var saw_ground_shock := false
	var saw_double_shock := false
	var saw_right_entrance := false
	var jumping_wave := false
	for frame in range(3600):
		phases[dock.combat.boss_phase] = true
		if dock.combat.boss_playing and not dock.combat.boss_gone:
			saw_right_entrance = saw_right_entrance or (dock.combat.boss_x > Dock.Combat.BOSS_HOME.x and dock.combat.boss_clock == 0.0)
			if not phase_health.has(dock.combat.boss_phase):
				phase_health[dock.combat.boss_phase] = dock.combat.boss_hp
			if background_music_is_looping():
				phase_music[dock.combat.boss_phase] = true
			if dock.combat.boss_phase == 2 and dock.combat.boss_clock >= 1.36 and dock.combat.boss_clock < 1.46 and not jumping_wave:
				jumping_wave = true
				Input.action_press("jump")
			if jumping_wave and (dock.combat.boss_clock >= 2.62 or dock.combat.boss_clock < 1.36):
				jumping_wave = false
				Input.action_release("jump")
		if dock.combat.boss_gone and dock.stage == 6 and not dock.bulkheads[3].get_child(0).disabled:
			seen_wreck_before_clearance = true
			heard_pause_for_blast = heard_pause_for_blast or not dock.sound.music.playing
		var shocks := 0
		for bolt in dock.combat.bolts:
			if bolt.get("ground_shock", false):
				shocks += 1
				saw_ground_shock = saw_ground_shock or (bolt["pos"].y == Dock.FLOOR - 17 and bolt["velocity"].x < 0)
		saw_double_shock = saw_double_shock or shocks == 2
		if dock.stage == 7 or dock.stage < 6:
			break
		await physics_frame
	Input.action_release("fire")
	Input.action_release("jump")
	check(dock.stage == 7 and dock.combat.boss_gone and dock.checkpoint == 6, "pulse shots defeat the drill and unlock the boarding bay")
	check(seen_wreck_before_clearance and dock.combat.wreck_time >= Dock.Combat.Wreck.CLEARANCE, "the blast plays before the berth opens")
	check(phases.size() == 3, "the drill requires all three combat phases")
	check(phase_health == {0: 216, 1: 144, 2: 72}, "each drill phase starts with its full health segment")
	for cue in [&"windup", &"ram", &"column", &"low", &"high"]:
		check(drill_cues.has(cue), "actual boss pattern includes " + cue)
	check(drill_cues.count(&"low") == drill_cues.count(&"high"), "each third-phase pair emits one low sound and one high sound")
	check(saw_ground_shock, "the Security Drill's low shot becomes a moving floor shock")
	check(saw_right_entrance and saw_double_shock, "the Dock Drill enters from the right and releases a second shock in its final phase")
	check(explosions.count(true) == 1 and blast_active("drill_explosion"), "the final drill defeat plays one heavy explosion")
	check(phase_music == {0: true, 1: true, 2: true},
		"all boss phases retain the same chapter loop")
	check(not heard_pause_for_blast and background_music_is_looping(),
		"music continues through the explosion and victory")
	dock.player.respawn(Vector2(8880, 590))
	await frames(5)
	Input.action_press("move_right")
	await frames(125)
	Input.action_release("move_right")
	await frames(6)
	check(dock.player.position.x <= Dock.WORLD_WIDTH - 40.0 and dock.player.is_on_floor(), "holding right stops inside the right camera edge")
	dock._restore("NOTICE_RESTORE")
	await frames(3)
	check(absf(dock.player.position.x - 8370.0) < 5, "victory restores at the fight checkpoint before boarding")
	await repair()
	check(dock.finished and is_instance_valid(dock.departure) and not is_instance_valid(dock.arrival), "boarding in place starts the cutscene before completion")
	check(background_music_is_looping(),
		"boarding retains the chapter loop")
	check(dock.departure.engines.playing and absf(dock.departure.engines.stream.get_length() - dock.departure.DURATION) < .03,
		"engine effects start with the cutscene and are timed to its duration")
	var boarded_at := dock.player.position
	Input.action_press("move_right")
	await frames(40)
	Input.action_release("move_right")
	check(dock.player.position.is_equal_approx(boarded_at), "cutscene locks movement")
	for shot in [[4.65, "SHOT_ASCENT"], [9.0, "SHOT_ORBIT"], [15.35, "SHOT_APPROACH"], [19.45, "SHOT_LANDING"]]:
		while dock.departure.elapsed < shot[0]:
			await physics_frame
		check(dock.departure.location_label.text == shot[1], "flight plays " + shot[1])
		if shot[1] == "SHOT_ORBIT":
			check(TranslationServer.translate(dock.departure.dialogue.text).begins_with("Main thrusters"), "orbital subtitle resolves in English")
	await frames(205)
	check(dock.finished and not is_instance_valid(dock.departure) and is_instance_valid(dock.arrival), "flight loads the playable arrival scene")
	check(background_music_is_looping(),
		"landing retains the chapter loop")
	var landing_pilot: Dock.Pilot = dock.arrival.pilot
	jump_audio.clear()
	landing_pilot.jumped.connect(func() -> void:
		if dock.sound.takeoff.playing:
			jump_audio.append(&"takeoff"))
	landing_pilot.landed.connect(func(_impact: float) -> void:
		if dock.sound.landing.playing:
			jump_audio.append(&"landing"))
	check(landing_pilot.is_on_floor(), "arrival pilot settles on its own landing pad")
	Input.action_press("move_right")
	await frames(17)
	Input.action_release("move_right")
	check(landing_pilot.position.x > 545.0 and dock.player.position.is_equal_approx(boarded_at), "arrival responds to player input while the dock stays behind")
	Input.action_press("move_right")
	for frame in range(35):
		if landing_pilot.position.x >= 609.0:
			break
		await physics_frame
	await frames(40)
	check(landing_pilot.position.x > 745.0, "arrival ground route passes below the optional cargo ledge")
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	for frame in range(62):
		if landing_pilot.position.x >= 1001.0:
			break
		await physics_frame
	Input.action_release("move_right")
	for frame in range(60):
		if landing_pilot.is_on_floor():
			break
		await physics_frame
	check(jump_audio == [&"takeoff", &"landing"], "an optional arrival jump plays one takeoff and landing sound")
	Input.action_press("interact")
	await frames(4)
	Input.action_release("interact")
	check(dock.arrival.terminal_read, "player can use the power station entrance terminal")
	dock._restore("NOTICE_RESTORE")
	await frames(3)
	await repair()
	var skipped_departure := dock.departure
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	Input.parse_input_event(escape)
	await frames(3)
	check(dock.finished and not is_instance_valid(dock.departure) and is_instance_valid(dock.arrival), "Escape skips to the same playable arrival")
	check(dock.sound.music.playing, "skipping retains the chapter loop")
	check(not skipped_departure.visible and skipped_departure.engines.volume_db < -9, "skipping fades out engine sounds")
	await frames(14)
	check(not is_instance_valid(skipped_departure), "skipped cutscene releases the engine player")
	dock.sound.music.seek(12.0)
	var restore := InputEventKey.new()
	restore.physical_keycode = KEY_R
	restore.pressed = true
	Input.parse_input_event(restore)
	await frames(3)
	check(not dock.finished and dock.stage == 7 and absf(dock.player.position.x - 8370) < 5, "physical R restores after boarding")
	check(background_music_is_looping() and dock.sound.music.get_playback_position() >= 11.9,
		"physical R preserves the music playback position")
	dock.queue_free()
	await process_frame
	dock = load("res://dock.tscn").instantiate()
	root.add_child(dock)
	await frames(3)
	check(dock.stage == 7 and dock.checkpoint == 6 and dock.gate_collision.disabled and dock.weapon == 3, "reloaded scene reads persistent save and open gate")
	check(dock.combat.boss_gone and dock.combat.boss_playing and dock.combat.wreck_time >= Dock.Combat.Wreck.RESTED,
		"loading the post-boss checkpoint shows the settled wreck")
	check(background_music_is_looping(),
		"reloading the cleared berth plays its chapter loop")
	dock._restart()
	check(dock.stage == 0 and dock.checkpoint == 0 and not FileAccess.file_exists(Dock.SAVE_PATH), "restart clears checkpoint")
	DirAccess.remove_absolute(PREFERENCES)
	await frames(2)
	quit(1 if failures else 0)

func blast_active(clip: String) -> bool:
	for voice in dock.sound.get_children():
		if voice is AudioStreamPlayer2D and voice.playing and voice.stream.resource_path.ends_with(clip + ".wav"):
			return true
	return false

func background_music_is_looping() -> bool:
	var track := dock.sound.music.stream as AudioStreamWAV
	return dock.sound.music.playing and track == dock.sound.BACKGROUND_MUSIC and track.loop_mode == AudioStreamWAV.LOOP_FORWARD and track.loop_begin == 0

func check(condition: bool, description: String) -> void:
	if condition:
		print("PASS ", description)
	else:
		failures += 1
		push_error("FAIL %s at %s, stage %s" % [description, dock.player.position, dock.stage])
		quit(1)
		assert(false, description)

func frames(count: int) -> void:
	for frame in range(count):
		await physics_frame

func move_to(x: float) -> void:
	var direction := "move_right" if dock.player.position.x < x else "move_left"
	Input.action_press(direction)
	for frame in range(480):
		if absf(dock.player.position.x - x) < 7.0:
			break
		await physics_frame
	Input.action_release(direction)
	await frames(8)

func leap_to(x: float) -> Array[StringName]:
	var clips: Array[StringName] = []
	Input.action_press("jump")
	Input.action_press("move_right")
	for frame in range(110):
		if frame == 34:
			Input.action_release("jump")
		if dock.player.position.x >= x - 8:
			Input.action_release("move_right")
		await physics_frame
		var clip := dock.player.portrait.animation
		if not clips.has(clip):
			clips.append(clip)
		if clips.has(&"rise") and dock.player.is_on_floor():
			break
	Input.action_release("jump")
	Input.action_release("move_right")
	return clips

func test_prone_shot() -> void:
	# Recreate the reported case: player on the coolant relay shelf and a drone below.
	var saved_enemies := dock.combat.enemies.duplicate(true)
	var saved_parts := dock.scrap
	var target: Dictionary = dock.combat.enemies.back()
	target["home"] = 4820.0
	target["swing"] = 0.0
	dock.combat.enemies = [target]
	dock.player.respawn(Vector2(4585, 476))
	dock.player.portrait.flip_h = false
	await frames(6)
	var base_hp: int = target["hp"]
	Input.action_press("fire")
	await frames(12)
	check(dock.sound.pulse.playing, "an actual pulse shot triggers the weapon sound")
	await frames(43)
	Input.action_release("fire")
	check(target["hp"] == base_hp, "standing shots pass above the low drone")
	Input.action_press("prone")
	await frames(13)
	check(dock.player.prone and dock.player.portrait.animation == &"prone" and dock.player.hurt_box().size.y < 40,
		"holding prone lowers the stance and hurtbox")
	check(dock.combat.aim.y > 0.12, "prone aim points down from the shelf")
	Input.action_press("fire")
	await frames(62)
	Input.action_release("fire")
	check(target["hp"] < base_hp, "prone shots from the same shelf hit the low drone")
	dock.combat.bolts.clear()
	# Same pose mirrored on the same platform.
	target["home"] = 4350.0
	target["hp"] = base_hp
	if dock.combat.enemies.is_empty():
		dock.combat.enemies.append(target)
	dock.player.portrait.flip_h = true
	await frames(7)
	check(dock.combat.aim.x < 0.0 and dock.combat.aim.y > 0.12, "mirrored prone aim points down and left")
	Input.action_press("fire")
	await frames(62)
	Input.action_release("fire")
	check(target["hp"] < base_hp, "mirrored prone shots reach the enemy on the left")
	dock.combat.bolts.clear()
	var hp := dock.health
	dock.hit_protection = 0.0
	var emitter_index := dock.sound.next_laser
	dock.combat._spawn_bolt(Vector2(4680, 420), Vector2(-480, 0), false, 1)
	check(dock.sound.lasers[emitter_index].playing and dock.sound.lasers[emitter_index].global_position == Vector2(4680, 420),
		"enemy laser audio originates at the shot position")
	await frames(24)
	check(dock.health == hp, "prone pilot avoids a high projectile")
	dock.combat._spawn_bolt(Vector2(4680, 458), Vector2(-480, 0), false, 1)
	await frames(24)
	check(dock.health == hp - 1, "a low projectile can still hit the prone pilot")
	Input.action_release("prone")
	await frames(8)
	check(not dock.player.prone and dock.player.portrait.animation == &"idle", "releasing prone restores standing")
	dock.combat.enemies = saved_enemies
	dock.combat.bolts.clear()
	dock.scrap = saved_parts
	dock.health = hp
	dock.hit_protection = 0.0


func test_drill_turns() -> void:
	var combat := dock.combat
	combat.reset(6)
	combat.boss_entry = combat.BOSS_ENTRY_TIME
	combat.boss_x = combat.BOSS_HOME.x
	combat.boss_phase = 2
	for side: float in [-1.0, 1.0]:
		dock.player.respawn(Vector2(combat.BOSS_HOME.x + side * 356.0, Dock.FLOOR - 200.0))
		combat.boss_clock = .43
		combat.active_volley = -1
		combat.bolts.clear()
		combat._tick_boss(.03)
		check(combat.boss_side == side and signf(combat.boss_charge_x - combat.BOSS_HOME.x) == side,
			"the drill locks its chassis and charge toward the player before attacking")
		dock.player.respawn(Vector2(combat.BOSS_HOME.x - side * 350.0, Dock.FLOOR - 200.0))
		for frame in range(146):
			combat._tick_boss(1.0 / 60.0)
			if frame == 80:
				check(signf(combat.boss_x - combat.BOSS_HOME.x) == side and combat.boss_side == side,
					"crossing the drill during windup does not redirect the committed charge")
			if frame == 81:
				dock.health = Dock.MAX_HEALTH
				dock.hit_protection = 0.0
				dock.player.respawn(combat._boss_point(113, 0))
			if frame == 82:
				check(dock.health == Dock.MAX_HEALTH - 2, "the moving drill damages a player ahead of the nose on either side")
				dock.player.respawn(Vector2(combat.BOSS_HOME.x - side * 350.0, Dock.FLOOR - 200.0))
		check(combat.bolts.size() == 3 and combat.bolts.all(func(bolt: Dictionary) -> bool:
			return signf(bolt["velocity"].x) == side), "all three third-phase projectiles mirror their firing direction")
	combat.reset(6)
	dock.health = Dock.MAX_HEALTH
	dock.hit_protection = 0.0


func test_ceiling_jet() -> void:
	var combat := dock.combat
	var vent: Vector3 = combat.JETS.filter(func(nozzle: Vector3) -> bool: return nozzle.z > 0.0)[0]
	var previous_age := combat.age
	dock.player.respawn(Vector2(vent.x, Dock.FLOOR))
	combat.age = combat.JET_WARNING + .05 - vent.y
	combat._tick_hazards()
	check(dock.health == Dock.MAX_HEALTH, "the Dock Nine overhead nozzle flashes before it damages")
	combat.age = combat.JET_START + .05 - vent.y
	combat._tick_hazards()
	check(dock.health == Dock.MAX_HEALTH - 1, "the Dock Nine overhead nozzle hits a standing pilot")
	dock.hit_protection = 0.0
	dock.player.prone = true
	combat._tick_hazards()
	check(dock.health == Dock.MAX_HEALTH - 1, "the Dock Nine overhead nozzle can be crawled under")
	combat.age = previous_age
	dock.health = Dock.MAX_HEALTH

func repair_relay(room: int) -> void:
	var relay: Vector2 = Dock.SERVICE_RELAYS[room]
	var steps := {3: relay, 4: Vector2(4615, 476), 5: Vector2(6130, 493)}
	var first: Vector2 = steps[room]
	var launch_x: float = {3: 2655.0, 4: 4505.0, 5: 6056.0}[room]
	dock.player.respawn(Vector2(launch_x, Dock.FLOOR))
	await frames(4)
	if room != 3:
		await leap_to(first.x)
		check(absf(dock.player.position.y - first.y) < 3, "lower gantry is reachable at stage %d" % room)
		await frames(3)
	await leap_to(relay.x)
	check(absf(dock.player.position.y - relay.y) < 3, "upper relay platform can be jumped to at stage %d" % room)
	Input.action_press("interact")
	await frames(62)
	Input.action_release("interact")
	await frames(3)
	check(dock.relay_online, "upper service relay restores at stage %d" % room)

func at_console(x: float) -> void:
	dock.player.respawn(Vector2(x, 590))
	await frames(4)
	await repair()

func fight_wave(positions: Array, left := false) -> void:
	for x in positions:
		dock.player.respawn(Vector2(x, 590))
		dock.player.portrait.flip_h = left
		Input.action_press("fire")
		for frame in range(260):
			if not dock.combat.enemies.any(func(enemy: Dictionary) -> bool: return not enemy.get("ceiling", false)):
				break
			await physics_frame
		Input.action_release("fire")
	check(not dock.combat.enemies.any(func(enemy: Dictionary) -> bool: return not enemy.get("ceiling", false)),
		"pulse shots clear the floor encounter at stage %d" % dock.stage)

func test_upper_arc() -> void:
	var hp := dock.health
	dock.health = Dock.MAX_HEALTH
	dock.hit_protection = 0.0
	dock.combat.age = Dock.Combat.ARC_WARN + .04
	dock.player.respawn(Vector2(4270, 450))
	await frames(8)
	check(dock.health == Dock.MAX_HEALTH, "the overhead arc warning gives time to react")
	dock.combat.age = Dock.Combat.ARC_FIRE + .02
	await frames(5)
	check(dock.health == Dock.MAX_HEALTH - 1 and dock.sound.hazard.stream.resource_path.ends_with("drill_column.wav"),
		"the live arc hits an upright player and sounds an electrical crack")
	Input.action_press("prone")
	dock.combat.age = Dock.Combat.ARC_FIRE + .02
	await frames(6)
	dock.hit_protection = 0.0
	await frames(16)
	check(dock.player.prone and dock.health == Dock.MAX_HEALTH - 1, "prone stance clears the live overhead arc")
	dock.combat.age = 0.0
	Input.action_release("prone")
	await frames(3)
	dock.health = hp

func fight_ceiling_cannon() -> void:
	var cannon: Dictionary = dock.combat.enemies[0]
	dock.player.respawn(Vector2(6260, 396))
	dock.player.portrait.flip_h = false
	dock.hit_protection = 12.0
	cannon["clock"] = 0.0
	await frames(5)
	check(dock.combat.aim.y < -0.5, "standing aim reaches the raised overhead cannon")
	var hp: int = cannon["hp"]
	Input.action_press("fire")
	await frames(24)
	check(cannon["hp"] == hp, "the ceiling cannon repels shots while its core is closed")
	await frames(12)
	var locked_target: Vector2 = cannon["target"]
	Input.action_press("move_right")
	await frames(12)
	Input.action_release("move_right")
	check(cannon["target"] == locked_target, "the cannon warning locks its shot direction so the player can dodge")
	var launches: Array[Vector2] = []
	dock.combat.cannon_fired.connect(func(at: Vector2) -> void:
		launches.append(at)
		check(blast_active("security_cannon"), "fire from the overhead mount has its own sound"),
		CONNECT_ONE_SHOT)
	var health_before_shot := dock.health
	dock.hit_protection = 0.0
	Input.action_press("prone")
	await frames(66)
	check(not launches.is_empty() and dock.health == health_before_shot, "moving and dropping low avoids the locked cannon shot")
	Input.action_release("prone")
	for frame in range(320):
		if dock.combat.enemies.is_empty():
			break
		await physics_frame
	Input.action_release("fire")
	check(dock.combat.enemies.is_empty() and dock.combat.disabled_cannon != Vector2.ZERO,
		"standing shots from the gantry destroy the exposed cannon core")

func repair() -> void:
	Input.action_press("interact")
	await frames(43)
	Input.action_release("interact")
	await frames(3)
