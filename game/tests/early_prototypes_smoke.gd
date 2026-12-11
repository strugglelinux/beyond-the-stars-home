extends SceneTree

const Progress = preload("res://journey_progress.gd")
const Route = preload("res://journey_route.gd")
var level

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	Progress.test_record = ConfigFile.new()
	change_scene_to_file("res://journey.tscn")
	await scene_changed
	level = current_scene
	level.set_physics_process(false)
	load_area("01-4")
	level.pilot.respawn(Vector2(800, 590))
	level._physics_process(.5)
	check(level.sweep_entry == 0 and level.objective == 0, "drill stays dormant before the feeder is held")
	level.pilot.respawn(level.room["tasks"][0][0])
	press_control()
	check(level.objective == 1 and level.get_meta("early_chapter")["armed"], "held input arms the drill")
	level._recover()
	check(level.objective == 0 and not level.get_meta("early_chapter")["armed"], "failed drill attempt restores the feeder and dormant boss")
	load_area("02-3A")
	check(not level.get_meta("early_chapter")["board"], "pump bridge starts suspended")
	# Functional checkpoint fixture: campaign smoke covers traversal and real shooting.
	for step in range(2):
		for enemy in level.combat.enemies.duplicate():
			level.combat._damage_enemy(enemy, enemy["pos"], 99)
		level.pilot.respawn(level.room["tasks"][step][0])
		press_control()
	check(level.objective == 2 and level.get_meta("early_chapter")["board"], "second valve deploys the collision bridge")
	check(level.middle_snapshot.get("step", -1) == 2, "second valve saves the first half")
	level._recover()
	check(level.objective == 2 and level.get_meta("early_chapter")["board"] and level.section_gates[0].disabled and not level.section_gates[1].disabled,
		"retry restores the bridge, first gate and remaining locked third-stage gate")
	check(level.combat.required_enemies() == 0 and level.pilot.position.distance_to(Vector2(1050, 590)) < 1,
		"retry restores cleared first-half defenders and the documented landing point")
	load_area("02-4")
	level.objective = level.room["tasks"].size()
	level.EarlyChapter.tick(level, .5)
	check(level.get_meta("early_chapter")["sealed_age"] == .5, "final control lights the isolated supply line progressively")
	quit()

func load_area(id: String) -> void:
	for i in Route.ROOMS.size():
		if Route.ROOMS[i]["id"] == id:
			level._load_room(i)
			return

func press_control() -> void:
	Input.action_press("interact")
	level._tick_interaction(.8)
	Input.action_release("interact")

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error("FAIL " + message)
		quit(1)
		assert(ok, message)
	print("PASS ", message)
