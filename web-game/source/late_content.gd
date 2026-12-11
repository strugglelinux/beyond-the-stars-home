extends Node2D

var scene: Node
var phase := -1
var ferry_boarded := false

func configure(host: Node) -> void:
	name = "LateContent"
	scene = host
	process_physics_priority = -20
	ferry_boarded = int(scene.middle_snapshot.get("step", -1)) >= 2
	_sync()

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(scene.pilot):
		return
	if phase != scene.objective:
		_sync()
	if scene.room.has("heat_ferry"):
		var ferry: Node2D = scene.stage_platform
		if scene.pilot.is_on_floor() and absf(scene.pilot.position.y - ferry.position.y) < 6.0 and absf(scene.pilot.position.x - ferry.position.x) < ferry.width * .5:
			ferry_boarded = true
		ferry.stalled = not ferry_boarded
	queue_redraw()

func _sync() -> void:
	phase = scene.objective
	if scene.room.has("warm_stations"):
		scene.heat_sources = scene.extension.get("heaters", []).duplicate()
		for station: Vector2 in scene.room["warm_stations"]:
			if phase >= int(station.y):
				scene.heat_sources.append(station.x)
	if scene.room.has("prototype_cut"):
		var cut: Vector2 = scene.room["prototype_cut"]
		scene.field_hazards = scene.Route.FIELD_HAZARDS.get(scene.room["id"], []).duplicate(true)
		if phase >= int(cut.x):
			scene.field_hazards = scene.field_hazards.filter(func(hazard: Array) -> bool: return not is_equal_approx(hazard[0].position.x, cut.y))
			for enemy: Dictionary in scene.combat.crossfire_turrets.values():
				if enemy["pos"].x >= cut.y - 35.0 and enemy["pos"].x < cut.y + 245.0:
					enemy["offline"] = true
	if scene.room.has("heat_ferry"):
		scene.stage_platform.stalled = not ferry_boarded

func port_clearance() -> Array[bool]:
	return [scene.objective >= 1, scene.port_signal_cut, scene.objective >= scene.room["tasks"].size()]

func retreat_open() -> bool:
	return not is_instance_valid(scene.retreat_lock) or scene.retreat_lock.disabled

func _caption(at: Vector2, key: String, color := Color("#a0eadf")) -> void:
	draw_rect(Rect2(at - Vector2(8, 20), Vector2(300, 29)), Color("#12212e", .9))
	draw_string(ThemeDB.fallback_font, at, tr(key), HORIZONTAL_ALIGNMENT_LEFT, 286, 16, color)

func _lamp(at: Vector2, active: bool) -> void:
	var color := Color("#b5ecda") if active else Color("#536775")
	draw_rect(Rect2(at - Vector2(15, 11), Vector2(30, 22)), Color("#182734"))
	draw_circle(at, 6, color)
	if active:
		draw_circle(at, 12, Color(color, .13))

func _draw() -> void:
	if not is_instance_valid(scene) or not is_instance_valid(scene.pilot):
		return
	var id: String = scene.room["id"]
	if scene.room.has("warm_stations"):
		_draw_warm_route()
	if id == "05-2":
		var cover: Rect2 = scene.room["prototype_cover"]
		draw_rect(Rect2(cover.position, Vector2(cover.size.x, 24)), Color("#43566a"))
		draw_rect(Rect2(cover.position + Vector2(6, 24), Vector2(cover.size.x - 12, cover.size.y - 24)), Color("#43566a80"))
		draw_line(cover.position, cover.position + Vector2(cover.size.x, 0), Color("#b7d8e0"), 3, true)
		if phase == 2 and scene.pilot.position.x >= cover.position.x - 260.0 and scene.pilot.position.x < cover.position.x:
			_caption(cover.position - Vector2(126, 213), "LATE_FLANK_ROUTE")
	if id == "05-3":
		_draw_circuit(scene.room["tasks"][1][0], Vector2(945, 490), phase >= 2)
		for i in range(4):
			_lamp(Vector2(2470 + i * 28, 420), scene._evacuated() > i)
	if id == "06-1" and phase == 1 and absf(scene.pilot.position.x - 1100.0) < 360.0:
		_caption(Vector2(1280, 392), "LATE_ROUTE_PREVIEW")
	if id == "06-2":
		var positions := [Vector2(1100, 430), Vector2(1930, 330), Vector2(2630, 430)]
		for i in range(3):
			_lamp(positions[i], phase >= [2, 3, 4][i])
	if id == "06-3A":
		_draw_circuit(scene.room["tasks"][0][0], Vector2(720, 505), phase >= 1)
		for i in range(3):
			_lamp(Vector2(1320 + i * 34, 440), phase > i)
	if id == "06-4":
		var unlocked := retreat_open()
		var left: float = scene.room_left + 40
		var color := Color("#a0eadf") if unlocked else Color("#72838b")
		draw_line(Vector2(left, 587), Vector2(100, 587), color, 5, true)
		for i in range(12):
			var x: float = lerpf(left, 100, float(i) / 11.0)
			draw_line(Vector2(x, 587), Vector2(x + 13, 598), color, 2, true)
		var lock_at: Vector2 = scene.room["retreat_lock"][0].get_center()
		draw_polyline(PackedVector2Array([lock_at, Vector2(lock_at.x, 463), Vector2(60, 463), Vector2(60, 580)]), color, 3, true)
		_caption(Vector2(30, 400), "LATE_RETREAT_OPEN" if unlocked else "LATE_RETREAT_LOCK", color)
	if id == "06-5":
		for i in range(5):
			_lamp(Vector2(2620 + i * 30, 426), scene._evacuated() > i)
	if id == "E-00":
		var states := port_clearance()
		var names := ["LATE_PORT_SCAN", "LATE_PORT_SIGNAL", "LATE_PORT_BERTH"]
		for i in range(3):
			var at := Vector2(430 + i * 1090, 405)
			_lamp(at, states[i])
			_caption(at + Vector2(-70, -35), names[i])
		for i in range(12):
			_lamp(Vector2(2460 + i * 34, 569), states[2])

func _draw_warm_route() -> void:
	for station: Vector2 in scene.room["warm_stations"]:
		var active: bool = phase >= int(station.y)
		var at := Vector2(station.x, 590)
		var color := Color("#ffd59a") if active else Color("#607481")
		draw_line(at + Vector2(-24, -3), at + Vector2(24, -3), color, 3, true)
	if scene.room.has("heat_ferry") and absf(scene.pilot.position.x - 1025.0) < 210.0:
		_caption(Vector2(900, 386), "LATE_FERRY_WAIT" if not ferry_boarded else "LATE_FERRY_RUNNING")

func _draw_circuit(from: Vector2, to: Vector2, disconnected: bool) -> void:
	var color := Color("#6c7d88") if disconnected else Color("#ffbd81")
	draw_polyline(PackedVector2Array([from - Vector2(0, 60), Vector2(to.x, from.y - 60), to]), color, 3, true)
	_lamp(to, not disconnected)
