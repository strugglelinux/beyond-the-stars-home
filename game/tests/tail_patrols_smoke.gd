extends "res://tests/branch_grayboxes_smoke.gd"

const Extension = preload("res://journey_extension.gd")
# Independent room inventory prevents a production profile deletion from hiding a missing case.
const EXPECTED_TAIL_ROOMS := [
	"02-1", "02-1A", "02-2", "02-3", "02-3A", "03-1", "03-1A", "03-2", "03-3", "03-3A",
	"04-1", "04-1A", "04-2", "04-2A", "04-4", "05-1", "05-1A", "05-2", "05-3", "05-3A",
	"06-1", "06-2", "06-3A", "06-5", "E-00",
]
const BOSS_WIDTHS := {"01-4": 2850, "02-4": 2940, "03-4": 2950, "04-3": 2900,
	"05-4": 2960, "06-3": 2240, "06-4": 2240}



func _run() -> void:
	if "[validation]" not in str(ProjectSettings.get_setting("application/config/name")) or "[validation]" not in OS.get_user_data_dir():
		quit(2)
		return
	Progress.test_record = null
	log_file = FileAccess.open("user://tail_patrols.jsonl", FileAccess.WRITE)
	create_timer(300).timeout.connect(func() -> void: quit(2))
	var configured: Array = Extension.PROFILES.keys().filter(func(id: String) -> bool: return not Route.MACHINES.has(id))
	configured.sort()
	var expected: Array = EXPECTED_TAIL_ROOMS.duplicate()
	expected.sort()
	check(configured == expected, "every ordinary extended room is covered by the independent25room inventory")
	for id: String in EXPECTED_TAIL_ROOMS:
		await test_old_tail(id)
	for id: String in BOSS_WIDTHS:
		await test_old_victory(id)
	await test_twins_durability()
	await test_warden_durability()
	await test_scanner_platforms("high")
	await test_scanner_platforms("low")
	await test_relay_middle_tread()
	await test_port_cargo_width()
	await test_warm_stations()
	await test_convoy_thermal()
	await test_old_magnet()
	await test_arrived_npcs_hide()
	await finish()


func load_old_tail(id: String) -> void:
	var index := room_index(id)
	var last_step: int = Route.ROOMS[index].tasks.size()
	Progress.store(index, 2, 9, 0, -1, 0,
		{"step": last_step, "extension": true, "defeated": cleared_ids(index, 99), "platform_cache": true})
	await reload_scene()


func tail_actors() -> Array:
	var result: Array = scene.combat.enemies.filter(func(enemy: Dictionary) -> bool:
		return enemy.pos.x >= scene.extension.entry.x)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.get("home", a.pos).x < b.get("home", b.pos).x)
	return result


func test_old_tail(id: String) -> void:
	scenario = id + "-old-tail-patrols"
	await load_old_tail(id)
	record("fixture", "old-format completed extension snapshot, main enemies cleared; normal AI/hazards; no immunity")
	var actors := tail_actors()
	if not check(actors.size() == 3, id + " instantiates exactly three ordinary tail enemies"):
		return
	var gaps: Array = scene.extension.gaps
	var banks := [Vector2(scene.extension.entry.x + 64, gaps[0].x - 64),
		Vector2(gaps[0].y + 64, gaps[1].x - 64), Vector2(gaps[1].y + 64, scene.exit_point.x - 64)]
	for i in range(3):
		var enemy: Dictionary = actors[i]
		var home: Vector2 = enemy.get("home", enemy.pos)
		var swing: float = enemy.get("swing", 0.0)
		check(scene.combat.KINDS.has(enemy.kind) and not enemy.turret and enemy.max_hp <= 24,
			id + " bank " + str(i) + " has its intended ordinary enemy")
		check(home.x - swing >= banks[i].x and home.x + swing <= banks[i].y
			and enemy.pos.x > banks[i].x and enemy.pos.x < banks[i].y,
			id + " bank " + str(i) + " patrol stays on its actual safe bank")
		if i > 0:
			check(home.x - actors[i - 1].get("home", actors[i - 1].pos).x >= (scene.room_width - scene.extension.entry.x) * .20,
				id + " successive patrols are separated by at least20percent of the tail span")
	check(actors.all(func(enemy: Dictionary) -> bool: return not enemy.required) and scene.combat.required_enemies() == 0,
		id + " tail patrols do not become mandatory objective defenders")
	record("patrol_instances", {"id": id, "gaps": gaps, "actors": actors.map(func(enemy: Dictionary) -> Dictionary:
		return {"kind": enemy.kind, "home": enemy.get("home", enemy.pos), "position": enemy.pos, "swing": enemy.get("swing", 0.0), "required": enemy.required})})
	var disk := FileAccess.get_file_as_bytes(Progress.PATH)
	for attempt in range(3):
		await restore_key()
		check(scene.pilot.position.distance_to(scene.extension.entry) < 10 and scene.middle_snapshot.get("extension", false)
			and tail_actors().size() == 3 and scene.combat.required_enemies() == 0,
			id + " repeatedR " + str(attempt) + " restores the tail without mandatory objective guards")
	check(scene.scrap == 9 and scene.weapon == 2 and FileAccess.get_file_as_bytes(Progress.PATH) == disk,
		id + " old tail reload keeps saved equipment, resources and disk bytes")


func test_old_victory(id: String) -> void:
	scenario = id + "-legacy-victory-in-place"
	var index := room_index(id)
	var final_step: int = Route.ROOMS[index].tasks.size() - 1
	for legacy_tail in [false, true]:
		var middle: Dictionary = {"step": final_step + 1, "extension": true, "defeated": cleared_ids(index, 99)} if legacy_tail else {}
		Progress.store(index, 2, 9, 0, final_step, 0, middle)
		await reload_scene()
		record("fixture", {"id": id, "old_tail_snapshot": legacy_tail, "note": "legitimate old defeated-boss or old earned-tail save; subsequentR/E are actual input"})
		var left: float = float(roundi(scene.HYDRA_RETREAT)) if id == "06-4" else 0.0
		check(scene.extension.is_empty() and is_equal_approx(scene.room_width - scene.room_left, BOSS_WIDTHS[id] - left),
			id + " keeps its original boss span without a new tail")
		check(scene.boss_health == 0 and scene._victory_pending() and scene.pilot.is_on_floor(),
			id + " old save restores defeated boss ready for in-place departure: old_tail=" + str(legacy_tail))
		await restore_key()
		check(scene.boss_health == 0 and scene._victory_pending() and Progress.checkpoint() == index and scene.scrap == 9,
			id + " actualR preserves old victory and resources before departure")
		var before: Vector2 = scene.pilot.position
		await victory_interact(legacy_tail)
		check(Progress.checkpoint() == index + 1,
			id + " actual in-placeE/X commits the next room without walking to a distant control: old_tail=" + str(legacy_tail))
		record("boss_in_place_departure", {"id": id, "legacy_tail": legacy_tail, "from": before, "stored_next": Progress.checkpoint()})


func test_twins_durability() -> void:
	scenario = "twins-new-durability"
	Progress.store(room_index("03-4"), 2, 9)
	await reload_scene()
	check(scene.boss_health == 344 and scene.twin_arm_health == [68, 68], "twins core344 and independent arms68 each are actually instantiated")
	check(is_equal_approx(scene.ARENA_WARNING, 1.55) and is_equal_approx(scene.ARENA_START, 2.55)
		and is_equal_approx(scene.ARENA_STOP, 3.17), "twins durability increase keeps original warning and attack windows")
	record("fixture", "pause arena simulation and apply declared direct damage in normal arena phase to isolate health/save semantics; not a shooting fight")
	scene.set_physics_process(false)
	scene.objective = scene.room.tasks.size() - 1
	scene.boss_entry = scene.BOSS_ENTRY_TIME
	scene.colossus_clock = scene.ARENA_STOP + .10
	scene._hit_twin_arm(0, scene._twin_arm_rect(0).get_center(), 1)
	check(scene.twin_arm_health == [67, 68] and scene.boss_health == 344, "left-arm damage does not subtract core or right-arm durability")
	scene._hit_arena_boss(scene._boss_target().get_center(), 344)
	check(scene.boss_health == 0 and scene.twin_arm_health == [0, 0]
		and Progress.post_boss_step() == scene.room.tasks.size() - 1, "defeating the stronger core retires surviving arms and saves victory")
	await restore_key()
	check(scene.boss_health == 0 and scene.twin_arm_health == [0, 0], "stronger twins stay defeated after actualR")


func test_scanner_platforms(route: String) -> void:
	scenario = "03-3A-new-platforms-" + route
	await load_old_tail("03-3A")
	var original = scene.pilot.get_instance_id()
	for i in range(2):
		var gap: Vector2 = scene.extension.gaps[i]
		var middle: Array = scene.extension.ledges.filter(func(tread: Vector3) -> bool:
			return tread.x > gap.x and tread.y < gap.y and tread.z < 480)
		if not check(middle.size() == 1, "scanner tail gap " + str(i) + " has a central elevated physical tread: " + route):
			return
		var high: Vector3 = middle[0]
		var left: Vector3 = scene.extension.ledges[i * 2]
		var right: Vector3 = scene.extension.ledges[i * 2 + 1]
		check(high.y - high.x >= 90 and absf((high.x + high.y - gap.x - gap.y) * .5) < 20,
			"scanner central tread has usable width and is centered in gap " + str(i) + ": " + route)
		await walk_to(left.x - 85, true)
		Input.action_press("fire")
		await jump_to((left.x + left.y) * .5)
		Input.action_release("fire")
		check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - left.z) < 5,
			"actual scanner approach lands on launch tread " + str(i) + ": " + route)
		if route == "high":
			Input.action_press("fire")
			await jump_to((high.x + high.y) * .5)
			Input.action_release("fire")
			check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - high.z) < 5,
				"actual scanner jump lands on the new central high tread " + str(i))
			Input.action_press("fire")
			await jump_to((right.x + right.y) * .5)
			Input.action_release("fire")
		else:
			await walk_to(left.y - 8, true)
			Input.action_press("fire")
			await short_sprint_jump(right.x + 20)
			Input.action_release("fire")
		check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - right.z) < 5,
			"actual scanner route reaches far tread " + str(i) + ": " + route)
		record("scanner_landing", {"route": route, "gap": i, "position": scene.pilot.position, "health": scene.health})
	check(scene.pilot.get_instance_id() == original and scene.health > 0, "scanner two-gap " + route + " sample survives without an automatic retry")


func short_sprint_jump(target: float) -> void:
	Input.action_press("move_right")
	Input.action_press("sprint")
	Input.action_press("jump")
	for i in range(170):
		if i == 5:
			Input.action_release("jump")
		if scene.pilot.position.x > target - 12:
			Input.action_release("move_right")
		await frames(1)
		if i > 16 and scene.pilot.is_on_floor():
			break
	release_keys()
	await frames(5)


func test_warm_stations() -> void:
	scenario = "tail-warm-stations"
	for id in ["05-1", "05-1A"]:
		await load_old_tail(id)
		for x: float in scene.extension.heaters:
			check(scene.heat_sources.has(x), id + " actual tail heat remains registered with added patrols")
			scene.pilot.respawn(Vector2(x, scene.FLOOR))
			scene.warmth = 40.0
			await frames(30)
			check(scene.warmth > 50.0, id + " actual tail warm point still restores warmth")
			record("warming", {"id": id, "x": x, "warmth": scene.warmth, "health": scene.health})


func test_old_magnet() -> void:
	scenario = "old-magnet-near-bank"
	Progress.store(room_index("03-2"), 2, 9, 0, -1, 0,
		{"step": 1, "defeated": PackedStringArray(), "platform_cache": false})
	await reload_scene()
	await restore_key()
	check(scene.objective == 1 and scene.magnet_ready and not scene.middle_snapshot.get("extension", false)
		and scene.pilot.position.distance_to(Vector2(478, 590)) < 10 and scene.weapon == 2 and scene.scrap == 9,
		"old magnet near-bank save still restores its ready deck, equipment and resources")


func test_convoy_thermal() -> void:
	scenario = "warm-convoy-physical-purpose"
	for repaired in [false, true]:
		var index := room_index("05-3A")
		Progress.store(index, 2, 9, 0, -1, 0,
			{"step": 2, "defeated": cleared_ids(index, 99), "platform_cache": true, "convoy_repaired": repaired})
		await reload_scene()
		record("fixture", "legal original pre-radio step2 snapshot for each repair outcome; clear main IDs only, actual jump aboard and normal thermal simulation")
		var cart = scene.stage_platform
		check(cart.kind == &"heater" and cart.powered and cart.position.distance_to(cart.berth) < 3,
			"old convoy preparation restores a powered warm cart: repaired=" + str(repaired))
		check(scene.heat_sources.all(func(x: float) -> bool: return absf(x - scene.room.landmark_x) > 86),
			"the boarding ship no longer has an overlapping fixed heat source")
		check(not scene.room.one_way_ledges.any(func(tread: Vector3) -> bool:
			return (tread.x < cart.position.x + 19 and tread.y > cart.position.x - 19
				and tread.z < cart.position.y and tread.z > cart.position.y - 104)),
			"no fixed overhead tread intercepts the jump onto the warm cart")
		await jump_to(cart.position.x)
		check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - cart.position.y) < 6
			and cart.warms(scene.pilot.position), "actual full jump boards the warm cart rather than an overhead platform")
		check(scene.heat_sources.all(func(x: float) -> bool: return absf(x - scene.pilot.position.x) > 86),
			"the boarded pilot is outside every fixed heat source")
		scene.warmth = 40.0
		await frames(30)
		check(scene.warmth > 50.0, "the actual warm cart independently restores warmth during normal simulation")
		record("convoy_warming", {"repaired": repaired, "cart": cart.position,
			"pilot": scene.pilot.position, "warmth": scene.warmth, "health": scene.health})
		await restore_key()
		check(scene.objective == 2 and scene.convoy_repaired == repaired and scene.escape_timer < 0,
			"thermal boarding andR retain pre-radio convoy state without starting evacuation")


func test_warden_durability() -> void:
	scenario = "warden-doubled-core"
	Progress.store(room_index("05-4"), 2, 9)
	await reload_scene()
	check(scene.boss_health == 288, "warden actual core durability is288")
	check(scene.CORE_WINDOWS[&"skull"] == Vector2(3.19, .94), "warden damage window remains unchanged")


func test_arrived_npcs_hide() -> void:
	scenario = "arrived-npcs-board-ship"
	for id in ["05-3A", "06-5"]:
		var index := room_index(id)
		Progress.store(index, 2, 9, 0, -1, 0,
			{"step": 2, "defeated": cleared_ids(index, 99), "convoy_repaired": true, "platform_cache": true})
		await reload_scene()
		record("fixture", "legal original pre-escort checkpoint with required waves already cleared; actualE starts normal NPC movement; no immunity")
		await walk_to(scene.room.tasks[2][0].x)
		await interact(55)
		var expected: int = scene.room.evacuation[1]
		check(scene.evacuees.size() == expected, id + " real radio or airlockE creates the intended escort count")
		for i in range(420):
			if scene._evacuated() == expected:
				break
			await frames(1)
		check(scene._evacuated() == expected and scene.evacuees.all(func(npc: Sprite2D) -> bool: return not npc.visible),
			id + " arrived NPCs remain counted as safe and hide inside the boarding ship")


func victory_interact(joypad: bool) -> void:
	if joypad:
		var button := InputEventJoypadButton.new()
		button.button_index = JOY_BUTTON_X
		button.pressed = true
		Input.parse_input_event(button)
		await frames(4)
		button = InputEventJoypadButton.new()
		button.button_index = JOY_BUTTON_X
		Input.parse_input_event(button)
	else:
		var key := InputEventKey.new()
		key.keycode = KEY_E
		key.physical_keycode = KEY_E
		key.pressed = true
		Input.parse_input_event(key)
		await frames(4)
		key = InputEventKey.new()
		key.keycode = KEY_E
		key.physical_keycode = KEY_E
		Input.parse_input_event(key)
	await frames(4)


func test_relay_middle_tread() -> void:
	scenario = "06-2-second-tail-gap"
	await load_old_tail("06-2")
	var gap: Vector2 = scene.extension.gaps[1]
	var central: Array = scene.extension.ledges.filter(func(tread: Vector3) -> bool:
		return tread.x > gap.x and tread.y < gap.y)
	if not check(central.size() == 1, "relay second tail gap has one physical middle tread"):
		return
	var middle: Vector3 = central[0]
	check(middle.y - middle.x >= 90 and absf((middle.x + middle.y - gap.x - gap.y) * .5) < 10,
		"relay middle tread has usable width and sits in the gap center")
	var left: Vector3 = scene.extension.ledges[2]
	var right: Vector3 = scene.extension.ledges[3]
	record("fixture", "place on solid ground before second-gap launch tread; subsequent three jumps are actual input, normal damage")
	scene.pilot.respawn(Vector2(left.x - 45, scene.FLOOR))
	await frames(5)
	var original = scene.pilot.get_instance_id()
	for tread: Vector3 in [left, middle, right]:
		Input.action_press("fire")
		await jump_to((tread.x + tread.y) * .5)
		Input.action_release("fire")
		check(scene.pilot.is_on_floor() and absf(scene.pilot.position.y - tread.z) < 6,
			"relay actual jump lands on second-gap tread at " + str(tread.z))
	check(scene.pilot.get_instance_id() == original and scene.health > 0,
		"relay second-gap three-tread input sample survives without automatic retry")
	record("relay_landing", {"pilot": scene.pilot.position, "health": scene.health, "gap": gap})


func test_port_cargo_width() -> void:
	scenario = "E-00-widened-cargo"
	var index := room_index("E-00")
	Progress.store(index, 2, 9)
	await reload_scene()
	var cart = scene.stage_platform
	check(is_equal_approx(cart.width, 176.0) and is_equal_approx(cart.deck.shape.size.x, 176.0),
		"port cargo configured and instantiated collision width are both176")
	var state = scene.get_world_2d().direct_space_state
	for offset in [-83.0, 83.0]:
		var ray := PhysicsRayQueryParameters2D.create(cart.position + Vector2(offset, -8), cart.position + Vector2(offset, 18), 2)
		var hit: Dictionary = state.intersect_ray(ray)
		check(not hit.is_empty() and hit.collider == cart,
			"port cargo outer newly widened edge is physically supported: " + str(offset))
	record("port_cargo", {"position": cart.position, "width": cart.width, "collision_width": cart.deck.shape.size.x})
