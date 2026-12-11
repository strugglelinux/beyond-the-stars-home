extends RefCounted

const SAFE := Color("#9ce7d9")
const DIM := Color("#526a7b")
const PAPER := Color("#eadbb5")


static func draw_background(scene: Node2D) -> void:
	if scene.room["id"] == "04-1":
		_counter(scene.world, scene.room["tasks"][0][0], scene.objective > 0)
		_counter(scene.world, scene.room["tasks"][2][0], scene.objective > 2)


static func draw(scene: Node2D) -> void:
	var canvas: Node2D = scene.hazards
	var step: int = scene.objective
	var tasks: Array = scene.room["tasks"]
	match str(scene.room["id"]):
		"03-1":
			for i in [0, 2]:
				var at: Vector2 = tasks[i][0] - Vector2(0, 78)
				var complete: bool = step > i
				var end := at + Vector2(168, -96 if i == 0 else -58)
				var cable := PackedVector2Array([at, at + Vector2(50, -46), end])
				canvas.draw_polyline(cable, DIM if complete else PAPER, 3, true)
				canvas.draw_circle(at, 10, SAFE if complete else PAPER, false, 2, true)
				if complete:
					_tick(canvas, at, SAFE)
			var relay: Vector2 = tasks[1][0] - Vector2(0, 100)
			canvas.draw_line(relay, relay + Vector2(93, -43), SAFE if step > 1 else DIM, 3, true)
			for ring in 3:
				canvas.draw_arc(relay, 14 + ring * 12, -1.4, -.3, 14, Color(SAFE if step > 1 else DIM, .65), 2, true)
		"03-1A":
			if step >= 3:
				var crossing: Vector2 = scene.room["gaps"][1]
				var launch: Vector2 = scene.room["platform"][1]
				_sign(canvas, Vector2(launch.x - 120, 270), "MIDDLE_ANCHOR_BASKET", SAFE)
				var saved: bool = scene.middle_snapshot.get("far_bank", false) or scene.middle_snapshot.get("extension", false)
				_sign(canvas, Vector2(crossing.y + 24, 260), "MIDDLE_ANCHOR_SAFE", SAFE if saved else PAPER)
				var low_sign := false
				for tread: Vector3 in scene.room["one_way_ledges"]:
					if tread.y > crossing.x and tread.x < crossing.y:
						canvas.draw_line(Vector2(tread.x + 4, tread.z - 1), Vector2(tread.y - 4, tread.z - 1), PAPER, 3, true)
						if not low_sign:
							_sign(canvas, Vector2(tread.x - 20, tread.z - 170), "MIDDLE_ANCHOR_LOW", PAPER)
							low_sign = true
				for tread: Vector3 in scene.room["ledges"]:
					canvas.draw_line(Vector2(tread.x, tread.z), Vector2(tread.y, tread.z), PAPER, 3, true)
		"03-2":
			if scene.magnet_ready and step == 1:
				var at := Vector2(831, 515)
				canvas.draw_circle(at, 15, SAFE, false, 2, true)
				if scene.magnet_boarded:
					_tick(canvas, at, SAFE)
				else:
					canvas.draw_string(ThemeDB.fallback_font, at + Vector2(-4, 5), "1", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, SAFE)
				if scene.magnet_boarded:
					var next_landing := Vector2(1194, 433)
					canvas.draw_circle(next_landing, 15, SAFE, false, 2, true)
					canvas.draw_string(ThemeDB.fallback_font, next_landing + Vector2(-5, 5), "2", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, SAFE)
		"03-3":
			_sign(canvas, Vector2(1715, 371), "MIDDLE_ROSTER_NAMES", SAFE if step >= 3 else PAPER)
			for i in 3:
				var at := Vector2(1753 + i * 48, 426)
				canvas.draw_rect(Rect2(at, Vector2(32, 47)), Color("#1b2b39"))
				canvas.draw_circle(at + Vector2(16, 12), 6, SAFE if step >= 2 else DIM)
				canvas.draw_line(at + Vector2(8, 29), at + Vector2(24, 29), PAPER if step >= 3 else DIM, 3, true)
				canvas.draw_line(at + Vector2(8, 37), at + Vector2(18, 37), PAPER if step >= 3 else DIM, 2, true)
		"03-3A":
			var lock: Vector2 = tasks[3][0] - Vector2(0, 76)
			canvas.draw_line(lock - Vector2(28, 0), lock + Vector2(28, 0), DIM, 5, true)
			var open := 5.0 if step >= 4 else 24.0
			canvas.draw_line(lock - Vector2(open, 18), lock - Vector2(open, -18), SAFE if step >= 4 else PAPER, 6, true)
			canvas.draw_line(lock + Vector2(open, -18), lock + Vector2(open, 18), SAFE if step >= 4 else PAPER, 6, true)
			if step >= 3:
				canvas.draw_line(Vector2(1510, 402), Vector2(1880, 402), SAFE, 3, true)
				_arrow(canvas, Vector2(1850, 402), SAFE)
			for ledge: Vector3 in scene.room["one_way_ledges"]:
				canvas.draw_line(Vector2(ledge.x, ledge.z), Vector2(ledge.y, ledge.z), PAPER, 3, true)
		"03-4":
			_sign(canvas, Vector2(355, 337), "MIDDLE_TWIN_TARGETS", PAPER)
			var cage := Vector2(330, 443)
			canvas.draw_rect(Rect2(cage - Vector2(35, 27), Vector2(70, 54)), Color("#243746"))
			canvas.draw_rect(Rect2(cage - Vector2(35, 27), Vector2(70, 54)), SAFE if step > 0 else PAPER, false, 3)
			for bar in [-18, 0, 18]:
				canvas.draw_line(cage + Vector2(bar, -23), cage + Vector2(bar, 23), DIM, 2, true)
			if step > 0:
				_tick(canvas, cage + Vector2(49, 0), SAFE)
		"04-1":
			_sign(canvas, tasks[0][0] - Vector2(117, 173), "MIDDLE_HOTEL_SHIP", SAFE if step == 0 else DIM)
			_sign(canvas, tasks[2][0] - Vector2(117, 173), "MIDDLE_HOTEL_BOOK", SAFE if step == 2 else DIM)
			for ledge: Vector3 in scene.room["one_way_ledges"]:
				canvas.draw_line(Vector2(ledge.x, ledge.z), Vector2(ledge.y, ledge.z), PAPER, 3, true)
		"04-1A":
			_sign(canvas, Vector2(661, 315), "MIDDLE_INDEX", SAFE if step == 1 else PAPER)
			_sign(canvas, Vector2(1347, 401), "MIDDLE_PAPER", SAFE if step == 2 else PAPER)
			for at in [Vector2(800, 391), Vector2(1490, 484)]:
				var points := PackedVector2Array([at - Vector2(46, 0), at - Vector2(16, 17), at + Vector2(14, 5), at + Vector2(44, -12)])
				for segment in 3:
					var color := SAFE if step >= 3 or segment != 1 else DIM
					canvas.draw_line(points[segment], points[segment + 1], color, 3, true)
					canvas.draw_circle(points[segment], 4, PAPER, true)
		"04-2A":
			_arrow(canvas, Vector2(515, 541), PAPER)
			var target: Vector2 = tasks[3][0] - Vector2(0, 86)
			canvas.draw_rect(Rect2(target - Vector2(37, 26), Vector2(74, 52)), Color("#1b2b39"))
			for row in 3:
				canvas.draw_line(target + Vector2(-24, -12 + row * 12), target + Vector2(18, -12 + row * 12), PAPER if step > 3 else DIM, 3, true)
			if step >= 3:
				canvas.draw_line(tasks[2][0] - Vector2(0, 86), target, SAFE, 2, true)
			_draw_archive_lift(scene, step >= tasks.size())
		"04-3":
			if step == 1 and scene.boss_health > 0:
				var at := Vector2(1090, 233)
				var phase: float = fposmod(scene.colossus_clock, scene.Archive.PERIOD)
				_sign(canvas, at - Vector2(103, 54), "MIDDLE_ARCHIVE_PAIR", PAPER)
				for i in 2:
					var tick := at + Vector2(i * 47, 0)
					canvas.draw_rect(Rect2(tick - Vector2(15, 15), Vector2(30, 30)), DIM, false, 2)
					if phase >= (scene.Archive.FIRST_WINDOW.z if i == 0 else scene.Archive.SECOND_WINDOW.z):
						_tick(canvas, tick, SAFE)
				var core := at + Vector2(103, 0)
				if scene._core_open():
					canvas.draw_circle(core, 15, SAFE, true)
				else:
					canvas.draw_circle(core, 15, DIM, false, 2, true)
		"04-4":
			var at: Vector2 = tasks[1][0] - Vector2(112, 185)
			_sign(canvas, at, "MIDDLE_MESSAGE_PEOPLE" if scene.message_choice else "MIDDLE_MESSAGE_HOME", SAFE)
			if step >= 2:
				_tick(canvas, at + Vector2(252, 12), SAFE)
				_sign(canvas, at + Vector2(0, 29), "MIDDLE_MESSAGE_SENT", PAPER)
			var aerial: Vector2 = tasks[2][0] - Vector2(0, 125)
			canvas.draw_line(aerial, aerial - Vector2(0, 45), PAPER, 4, true)
			canvas.draw_arc(aerial, 37, -2.8, -.35, 20, SAFE if step >= 3 else DIM, 3, true)

		"06-1":
			if step == 1:
				canvas.draw_polyline(PackedVector2Array([Vector2(626, 540), Vector2(651, 564), Vector2(695, 564)]), SAFE, 4, true)
				canvas.draw_polyline(PackedVector2Array([Vector2(685, 555), Vector2(695, 564), Vector2(685, 573)]), SAFE, 4, true)


static func _draw_archive_lift(scene: Node2D, ready: bool) -> void:
	var canvas: Node2D = scene.hazards
	var foot: Vector2 = scene.exit_point
	var color := SAFE if ready else DIM
	for side in [-1.0, 1.0]:
		var rail := foot + Vector2(76.0 * side, 0)
		canvas.draw_line(rail, rail - Vector2(0, 310), DIM, 5, true)
		for rung in range(7):
			var at := rail - Vector2(0, 27 + rung * 42)
			canvas.draw_line(at - Vector2(6, 0), at + Vector2(6, 0), DIM, 2, true)
		var lamp: Vector2 = scene.door.position + Vector2(45.0 * side, -60)
		canvas.draw_circle(lamp, 4.5, color, true)
	canvas.draw_line(foot - Vector2(47, 1), foot + Vector2(47, -1), color, 3, true)
	for height in [181, 202]:
		var apex := foot - Vector2(0, height)
		canvas.draw_polyline(PackedVector2Array([apex + Vector2(-13, 8), apex, apex + Vector2(13, 8)]), color, 3, true)


static func _sign(canvas: Node2D, at: Vector2, key: String, color: Color) -> void:
	canvas.draw_rect(Rect2(at, Vector2(240, 26)), Color("#142531"))
	canvas.draw_string(ThemeDB.fallback_font, at + Vector2(10, 19), TranslationServer.translate(key), HORIZONTAL_ALIGNMENT_LEFT, 220, 15, color)


static func _tick(canvas: Node2D, at: Vector2, color: Color) -> void:
	canvas.draw_polyline(PackedVector2Array([at + Vector2(-7, 0), at + Vector2(-1, 7), at + Vector2(10, -8)]), color, 3, true)


static func _arrow(canvas: Node2D, at: Vector2, color: Color) -> void:
	canvas.draw_polyline(PackedVector2Array([at + Vector2(-8, -8), at, at + Vector2(8, -8)]), color, 3, true)


static func _counter(canvas: Node2D, foot: Vector2, complete: bool) -> void:
	canvas.draw_rect(Rect2(foot - Vector2(76, 39), Vector2(152, 39)), Color("#475363"))
	canvas.draw_line(foot - Vector2(80, 40), foot + Vector2(80, -40), DIM, 2, true)
	var at := foot - Vector2(55, 93)
	canvas.draw_rect(Rect2(at, Vector2(42, 40)), Color("#1b2b39"))
	for bar in 3:
		canvas.draw_line(at + Vector2(7, 10 + bar * 10), at + Vector2(33, 10 + bar * 10), SAFE if complete else PAPER, 3, true)
